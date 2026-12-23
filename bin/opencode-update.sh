#!/usr/bin/env bash
# Bump the pinned opencode CLI (nix/modules/home/opencode-cli-package.nix) to the
# latest version available on the npm mirror, refreshing both platform hashes.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
pkg="${root}/nix/modules/home/opencode-cli-package.nix"
env_file="${root}/nix/corporate.env"

# The mirror is mandatory behind Zscaler: registry.npmjs.org answers 403 there.
if [[ -z "${DOTFILES_NPM_MIRROR:-}" && -r "${env_file}" ]]; then
  set -a
  # shellcheck disable=SC1090
  . "${env_file}"
  set +a
fi
registry="${DOTFILES_NPM_MIRROR:-https://registry.npmjs.org}"

# Platform packages must stay in lockstep with the nix file's platformPackage map.
darwin_pkg="cli-darwin-arm64"
linux_pkg="cli-linux-x64"

latest_of() {
  curl -fsS -m 60 "${registry}/@opencode/$1" | jq -er '.["dist-tags"].latest'
}

darwin_ver="$(latest_of "${darwin_pkg}")"
linux_ver="$(latest_of "${linux_pkg}")"
if [[ "${darwin_ver}" != "${linux_ver}" ]]; then
  echo "Platform packages out of sync on the mirror: ${darwin_pkg}=${darwin_ver} ${linux_pkg}=${linux_ver}" >&2
  exit 1
fi
new="${darwin_ver}"

current="$(perl -ne 'print $1 if /^\s*version = "([^"]+)";/' "${pkg}")"
if [[ "${current}" == "${new}" ]]; then
  echo "opencode already at ${current}"
  exit 0
fi

hash_of() {
  nix store prefetch-file --unpack --json \
    "${registry}/@opencode/$1/-/$1-${new}.tgz" | jq -er '.hash'
}

darwin_hash="$(hash_of "${darwin_pkg}")"
linux_hash="$(hash_of "${linux_pkg}")"

NEW_VERSION="${new}" DARWIN_HASH="${darwin_hash}" LINUX_HASH="${linux_hash}" \
  perl -0pi -e '
    $n  = s/(^\s*version = ")[^"]+(";)/$1$ENV{NEW_VERSION}$2/m;
    $n += s/(aarch64-darwin = ")sha256-[^"]+(";)/$1$ENV{DARWIN_HASH}$2/;
    $n += s/(x86_64-linux = ")sha256-[^"]+(";)/$1$ENV{LINUX_HASH}$2/;
    die "expected 3 substitutions, got $n\n" unless $n == 3;
  ' "${pkg}"

echo "opencode ${current} -> ${new}"
