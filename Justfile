# List all commands
[private]
default:
  @just --list --unsorted

#
# build
#

# Standard deploy for Linux
[group('build')]
[linux]
deploy:
  systemd-inhibit nixos-rebuild --sudo switch --flake ./nix --impure

# Standard deploy with extended debug enabled
[group('build')]
[linux]
verbose:
  systemd-inhibit nixos-rebuild --sudo switch --flake ./nix --impure --show-trace --verbose

# Dry run. Makes it easy to catch errors without generating a new profile and boot entry
[group('build')]
[linux]
check:
  nixos-rebuild dry-build --flake ./nix --impure

# Standard deploy for MacOS
[group('build')]
[macos]
deploy:
  #!/usr/bin/env bash
  set -euo pipefail
  [ -f nix/corporate.env ] && { set -a; source nix/corporate.env; set +a; }
  sudo -E darwin-rebuild switch --flake ./nix --impure

# Standard deploy with extended debug enabled
[group('build')]
[macos]
verbose:
  #!/usr/bin/env bash
  set -euo pipefail
  [ -f nix/corporate.env ] && { set -a; source nix/corporate.env; set +a; }
  sudo -E darwin-rebuild switch --flake ./nix --impure --show-trace --verbose

# Dry run. Makes it easy to catch errors without generating a new profile
[group('build')]
[macos]
check:
  #!/usr/bin/env bash
  set -euo pipefail
  [ -f nix/corporate.env ] && { set -a; source nix/corporate.env; set +a; }
  sudo -E darwin-rebuild build --flake ./nix --impure

# Boot out the Emacs LaunchAgent
[group('build')]
[macos]
launchctl-stop:
  sudo launchctl bootout gui/$(id -u)/org.nix-community.home.emacs 2>/dev/null || true

# Bootstrap the Emacs LaunchAgent
[group('build')]
[macos]
launchctl-start:
  sudo launchctl bootstrap gui/$(id -u) ~/Library/LaunchAgents/org.nix-community.home.emacs.plist 2>/dev/null || true

#
# info
#

# List all current available generations
[group('info')]
[linux]
list:
  @nixos-rebuild list-generations

# List all current available generations
[group('info')]
[macos]
list:
  sudo darwin-rebuild --list-generations

# Shows a searchable dependency tree
[group('info')]
tree:
  nix-tree

#
# maintenance
#

# Update flake lock file. Remember to redeploy
[group('maintenance')]
up: && up-secrets update-brew
  nix flake update stylix nix-darwin agenix zen-browser emacs-overlay --flake ./nix

# Update brew. The Linux version only updates the flakes
[group('maintenance')]
[private]
[linux]
update-brew:
  nix flake update homebrew-bundle --flake ./nix
  nix flake update homebrew-cask --flake ./nix
  nix flake update homebrew-core --flake ./nix
  nix flake update homebrew-xcodesorg --flake ./nix

# Update brew. Remember to redeploy
[group('maintenance')]
[macos]
update-brew:
  nix flake update homebrew-bundle --flake ./nix
  nix flake update homebrew-cask --flake ./nix
  nix flake update homebrew-core --flake ./nix
  nix flake update homebrew-xcodesorg --flake ./nix
  brew update

# Bump the pinned opencode CLI to the latest version on the npm mirror. Remember to redeploy
[group('maintenance')]
up-opencode:
  bin/opencode-update.sh

# Pin nixpkgs and nixpkgs-unstable to the specified commit. Remember to redeploy. See https://status.nixos.org/ for build status
[group('maintenance')]
up-unstable-to hash:
  nix flake update nixpkgs nixpkgs-unstable --override-input nixpkgs github:nixos/nixpkgs/{{hash}} --override-input nixpkgs-unstable github:nixos/nixpkgs/{{hash}} --flake ./nix

# Update spacemacs to the specific commit. Remember to redeploy
[group('maintenance')]
up-spacemacs-to hash: && emacs-setup
  nix flake update spacemacs --override-input spacemacs github:syl20bnr/spacemacs/{{hash}} --flake ./nix

# Update secrets - macOS version (uses HTTPS via override to bypass SSH blockage)
[group('maintenance')]
[macos]
up-secrets:
  nix flake update secrets --override-input secrets 'git+https://github.com/corintho/nix-secrets.git?ref=main' --flake ./nix

# Update secrets - NixOS version (uses SSH directly)
[group('maintenance')]
[linux]
up-secrets:
  nix flake update secrets --flake ./nix

# Update omp to the latest commits and plugins, commit changes and redeploy
[group('maintenance')]
up-omp: check-git-status omp-update omp-plugins-update omp-commit deploy

# Update omp flake inputs (harness + prebuilt binary) to the latest commits
[private]
omp-update:
  nix flake update omp omp-nix --flake ./nix

# Upgrade every npm-installed omp plugin in the repo-owned plugin root
[private]
omp-plugins-update:
  #!/usr/bin/env bash
  set -euo pipefail
  # omp writes plugin state through ~/.omp/plugins; it must be the repo symlink
  # or the upgrade lands outside git and omp-commit has nothing to record.
  if [ "$(readlink -f "$HOME/.omp/plugins")" != "$PWD/files/omp/plugins" ]; then
    echo "ERROR: ~/.omp/plugins is not linked to $PWD/files/omp/plugins. Run 'just deploy' first." >&2
    exit 1
  fi
  # Bare `omp plugin upgrade` only covers marketplace plugins; name each npm dep.
  while IFS= read -r plugin; do
    [ -n "$plugin" ] || continue
    echo "Upgrading omp plugin: ${plugin}"
    omp plugin upgrade "${plugin}"
  done < <(jq -r '.dependencies // {} | keys[]' files/omp/plugins/package.json)

# Commit after updating omp
[private]
omp-commit:
  git add .
  git commit -m "chore(omp): update version"

# Update opencode and omp together, make a single commit and redeploy
[group('maintenance')]
up-ai: check-git-status up-opencode omp-update omp-plugins-update ai-commit deploy

# Commit after updating opencode and omp
[private]
ai-commit:
  git add .
  git commit -m "chore(ai): update tools"

# Update flake lock file, commit changes and redeploy
[group('maintenance')]
update: check-git-status up update-commit deploy update-comma

# Update comma index information
[group('maintenance')]
update-comma:
  #!/usr/bin/env bash
  filename="index-$(uname -m | sed 's/^arm64$/aarch64/')-$(uname | tr A-Z a-z)"
  mkdir -p ~/.cache/nix-index && cd ~/.cache/nix-index
  wget -q -N https://github.com/nix-community/nix-index-database/releases/latest/download/$filename
  ln -f $filename files

# Commit after updating
[private]
update-commit:
  git add .
  git commit -m "chore: update dependencies"

# Check if git status is clean before deploying
[private]
check-git-status:
  #!/usr/bin/env bash
  changes=$(git status --porcelain | wc -l)
  if [ 0 -eq $changes ]; then
    exit 0
  else
    echo "Git status is not clean. Please commit or stash your changes before deploying."
    exit 1
  fi

# Optimises store usage
[group('maintenance')]
optimise:
  nix store optimise

#
# emacs
#

# Tangle the literate Spacemacs config (init.org) into init.el.
[group('emacs')]
emacs-literate: && validate-spacemacs-layers
  #!/usr/bin/env bash
  set -euo pipefail
  if ! command -v emacs >/dev/null 2>&1; then
    echo "emacs not found on PATH — run 'just emacs-setup' first"
    exit 1
  fi
  emacs --batch \
    --eval '(require (quote org))' \
    --eval '(org-babel-tangle-file "files/spacemacs/init.org")'
  if ! emacs --batch \
    --eval '(setq byte-compile-warnings nil)' \
    --eval '(kill-emacs (if (byte-compile-file "files/spacemacs/init.el") 0 1))'; then
    echo "init.el failed to byte-compile after tangling — inspect files/spacemacs/init.el"
    exit 1
  fi

# Byte-compile all custom Spacemacs layer files and report failures in one pass.
[private]
validate-spacemacs-layers:
  #!/usr/bin/env bash
  set -euo pipefail
  failures=()
  while IFS= read -r -d '' file; do
    if ! emacs --batch \
      --eval '(setq byte-compile-warnings nil)' \
      --eval "(kill-emacs (if (byte-compile-file \"$file\") 0 1))" >/dev/null 2>&1; then
      failures+=("$file")
    fi
  done < <(find files/spacemacs/private/layers -name '*.el' -print0)
  if [ "${#failures[@]}" -gt 0 ]; then
    echo "The following Spacemacs layer file(s) failed to byte-compile:"
    printf '  - %s\n' "${failures[@]}"
    exit 1
  fi

# Install Spacemacs at the locked revision (copied from the Nix store, offline)
[group('emacs')]
emacs-setup: && emacs-literate
  #!/usr/bin/env bash
  set -euo pipefail
  # Materialize the flake-locked Spacemacs source from the Nix store (offline).
  emacs_dir="$HOME/.config/emacs"
  owner="$(jq -r '.nodes.spacemacs.locked.owner' nix/flake.lock)"
  repo="$(jq -r '.nodes.spacemacs.locked.repo' nix/flake.lock)"
  rev="$(jq -r '.nodes.spacemacs.locked.rev' nix/flake.lock)"
  narHash="$(jq -r '.nodes.spacemacs.locked.narHash' nix/flake.lock)"
  spacemacs_src="$(nix eval --raw --expr "builtins.toString (builtins.fetchTree { type=\"github\"; owner=\"${owner}\"; repo=\"${repo}\"; rev=\"${rev}\"; narHash=\"${narHash}\"; })")"
  if [ -L "${emacs_dir}" ]; then
    rm "${emacs_dir}"
  fi
  # Drop the stale .git from the prior git-managed install (not runtime data).
  if [ -d "${emacs_dir}/.git" ]; then
    rm -rf "${emacs_dir}/.git"
  fi
  # Overlay the locked distribution over the existing install. Preserves all
  # runtime state (elpa/, .cache/, quelpa/, eln-cache/, tree-sitter/) and any
  # untracked files; never deletes. Matches prior `git checkout` behavior.
  cp -r "${spacemacs_src}/." "${emacs_dir}/"
  chmod -R u+w "${emacs_dir}"

#
# cleanup
#

# Remove dirty generations, except the current one
[group('cleanup')]
[linux]
sanitize:
  #!/usr/bin/env bash
  DIRTY_GENS="$(just list |  grep '[0-9]' | grep --invert-match 'True$' | grep 'dirty' | awk '{ print $1; }' | tr '\n' ' ')"
  if [ -z "${DIRTY_GENS}" ];
  then echo "No dirty generations to clean up";
  else
    sudo nix-env --profile /nix/var/nix/profiles/system --delete-generations $DIRTY_GENS;
  fi

# All steps for full sanitization
[group('cleanup')]
[linux]
sanitize-all: check-git-status sanitize keep5 gc deploy

# All steps for full sanitization - as far as Darwin allows
[group('cleanup')]
[macos]
sanitize-all: check-git-status keep5 gc deploy

# Keep only 5 generations
[group('cleanup')]
keep5:
  sudo nix-env --profile /nix/var/nix/profiles/system --delete-generations +5

# Remove all generations older than 7 days
[group('cleanup')]
clean:
  sudo nix profile wipe-history --profile /nix/var/nix/profiles/system  --older-than 7d

# Reclaim unused space after removing older generations. This one is slow to run
[group('cleanup')]
gc:
  #!/usr/bin/env bash
  set -euo pipefail
  # Safeguard: verify home-manager profile is valid before GC to prevent dangling symlinks
  hm_profile="$HOME/.local/state/nix/profiles/home-manager"
  if [[ -L "$hm_profile" ]]; then
    if ! nix-store --verify-path "$(readlink -f "$hm_profile")" 2>/dev/null; then
      echo "ERROR: home-manager profile is dangling/invalid. Run 'just deploy' to fix before gc." >&2
      exit 1
    fi
  fi
  sudo nix store gc
  nix store gc
  echo "\nRemember to run \"deploy\" again to remove old entries from the boot menu\n"

# Prune all other generations and reclaim their space
[group('cleanup')]
[confirm("This will remove all other generations. Are you sure?")]
prune:
  # garbage collect all unused nix store generations
  sudo nix-collect-garbage --delete-old

#
# debug
#

# Loads up the current flake in the repl
[group('debug')]
repl:
  nix repl -f flake:nixpkgs

#
# formatting
#

# Format all Nix files using the flake formatter
[group('formatting')]
fmt:
  cd nix && nix fmt

# Check Nix formatting without modifying files
[group('formatting')]
fmt-check:
  nixfmt --check nix devenv.nix
