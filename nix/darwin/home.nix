{
  lcars,
  lib,
  pkgs,
  inputs,
  username,
  local_flutter_path,
  flutter-local,
  files,
  ...
}:

let
  fishModule = ../modules/home/fish.nix;
in
{
  imports = [
    inputs.omp.homeManagerModules.default
    ../modules/home/ghostty.nix
    ../modules/home/gdu.nix
    ../modules/home/gitui.nix
    ../modules/home/helix.nix
    ../modules/home/herdr.nix
    ../modules/home/neovim.nix
    ../modules/home/emacs.nix
    ../modules/home/oh_my_posh.nix
    ../modules/home/opencode.nix
    ../modules/home/oh_my_pi.nix
    ../modules/home/rex.nix
    ../modules/home/models.nix
    # ../modules/home/zed.nix
    ../modules/home/zellij.nix
    ../modules/home/darwin
  ]
  ++ (lib.optional lcars.shell.fish.enable fishModule);
  home.stateVersion = "26.05"; # Please read the comment before changing.

  # Disable stylix GTK theming on macOS (not needed/used)
  stylix.targets.gtk.enable = false;

  # The home.packages option allows you to install Nix packages into your
  # environment.
  home.packages = with pkgs; [
    android-tools
    python3
    fd
    tldr
    # TODO:More nvim
    nixd
    nixfmt
    deadnix
    statix
    wget
    imagemagickBig
    # /nvim
    unstable.kitty
    unstable.obsidian
    unstable.lazygit
    bruno
    bruno-cli
    (pkgs.tesseract.override {
      enableLanguages = [
        "eng"
        "nld"
        "por"
      ];
    })
    # Custom scripts
    (writeShellApplication {
      name = "local-route-fix";
      text = ''
        sudo bash -c '
          set -e
          route delete -net 192.168.2.0/24 2>/dev/null || true
          route add -net 192.168.2.0/24 192.168.2.254
        '
      '';
    })
    (writeShellApplication {
      name = "network-always-on";
      text = ''
        sudo pmset -a networkoversleep 1
      '';
    })
    (import ../modules/home/herdr-package.nix {
      inherit inputs pkgs;
      system = pkgs.stdenv.hostPlatform.system;
    })
  ];

  # Local inference models (engine-agnostic: drives llama-swap, koboldcpp, opencode)
  lcars.models = {
    "ggml-org/gemma-4-E4B-it-GGUF:Q8_0" = {
      modelPath = "/Users/${username}/.cache/huggingface/hub/models--ggml-org--gemma-4-E4B-it-GGUF/snapshots/6d556b1304a00d2a95a62f567bb2df5ff5abb936/gemma-4-E4B-it-Q8_0.gguf";
      mmprojPath = "/Users/${username}/.cache/huggingface/hub/models--ggml-org--gemma-4-E4B-it-GGUF/snapshots/6d556b1304a00d2a95a62f567bb2df5ff5abb936/mmproj-gemma-4-E4B-it-Q8_0.gguf";
      gpuLayers = 0;
      contextSize = 4096;
      flashAttention = false;
      jinja = false;
      name = "Gemma 4 E4B IT Q8";
    };
    "unsloth/Qwen3-14B-GGUF:UD-Q4_K_XL" = {
      modelPath = "/Users/${username}/.cache/huggingface/hub/models--unsloth--Qwen3-14B-GGUF/snapshots/a04a82c4739b3ef5fa6da7d10261db2c67dd1985/Qwen3-14B-UD-Q4_K_XL.gguf";
      gpuLayers = 0;
      contextSize = 4096;
      flashAttention = true;
      jinja = true;
      name = "Qwen3 14B UD Q4_K_XL";
      reasoning = true;
    };
    "unsloth/Qwen2.5-Coder-14B-Instruct-GGUF:Q4_K_M" = {
      modelPath = "/Users/${username}/.cache/huggingface/hub/models--unsloth--Qwen2.5-Coder-14B-Instruct-GGUF/snapshots/388f3f20271ef903bb2dbe7d8236158903e7edb3/Qwen2.5-Coder-14B-Instruct-Q4_K_M.gguf";
      gpuLayers = 0;
      contextSize = 4096;
      flashAttention = true;
      jinja = true;
      name = "Qwen2.5 Coder 14B Q4_K_M";
    };
  };

  home.sessionVariables = {
    EDITOR = "hx";
    PATH = "${local_flutter_path}/flutter/bin:$PATH";
    NODE_EXTRA_CA_CERTS = "/etc/ssl/certs/ca-certificates.crt";
    PI_CONFIG_FILES = "${files}/omp/omp_darwin_config.yml";
  };

  # Tern spawns omp (git-block commit messages) with a filtered environment that
  # drops home.sessionVariables, so omp fails TLS behind the corporate proxy and
  # loads the wrong models. Bake both into the wrapper; --set-default keeps an
  # explicit caller override working.
  programs.omp.package = lib.mkForce (
    pkgs.symlinkJoin {
      name = "omp-wrapped";
      paths = [ inputs.omp-nix.packages.${pkgs.stdenv.hostPlatform.system}.default ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/omp \
          --set-default NODE_EXTRA_CA_CERTS /etc/ssl/certs/ca-certificates.crt \
          --set-default PI_CONFIG_FILES ${files}/omp/omp_darwin_config.yml
      '';
    }
  );

  home.activation = {
    installFlutter = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run mkdir -p ${local_flutter_path}
      # installs flutter locally, if not there already
      run "${flutter-local.unpack_flutter}/bin/unpack_flutter"
    '';
  };
  # Setup programs options
  programs = {
    bash = {
      enable = true;
    };
    direnv = {
      enable = true;
      nix-direnv.enable = true;
    };
    eza = {
      enable = true;
      colors = "auto";
      git = true;
      icons = "auto";
    };
    git = {
      enable = true;
      lfs.enable = true;
      includes = [
        { path = "~/.config/git/local"; }
      ];
      settings = {
        init = {
          defaultBranch = "main";
        };
        user = {
          name = "Corintho Assunção";
        };
        difftool = {
          prompt = false;
        };
        pager = {
          difftool = true;
        };
      };
      signing.format = null;
    };

    man.generateCaches = false;

    opencode = {
      settings = {
        model = "github-copilot/claude-sonnet-4.6";
        agent = {
          plan.model = "github-copilot/claude-sonnet-4.6";
          build.model = "github-copilot/claude-haiku-4.5";
        };
      };
    };
    zed-editor = {
      enable = true;
      package = pkgs.unstable.zed-editor;
    };

    difftastic = {
      enable = true;
      options = {
        enableAsDifftool = true;
        display = "inline";
      };
      package = pkgs.unstable.difftastic;
    };
    zsh = {
      enable = true;
      autocd = true;
      enableCompletion = true;
      history = {
        ignoreDups = true;
        ignoreSpace = true;
      };
      oh-my-zsh = {
        enable = true;
        plugins = [ "git" ];
      };
      syntaxHighlighting = {
        enable = true;
        highlighters = [ "brackets" ];
      };
      initContent = ''
        # Dynamic OPENCODE_API_KEY from the genuine opencode auth store.
        # Runtime-only: nothing is baked into the store at eval time.
        if [[ -z ''${OPENCODE_API_KEY:-} && -r "$HOME/.local/share/opencode/auth.json" ]]; then
          _oc_key="$(python3 -c 'import json,os;print(json.load(open(os.path.expanduser("~/.local/share/opencode/auth.json")))["opencode"]["key"])' 2>/dev/null)" || true
          [[ -n "$_oc_key" ]] && export OPENCODE_API_KEY="$_oc_key"
          unset _oc_key
        fi
      '';
    };
    fzf = {
      enable = true;
    };
    ripgrep = {
      enable = true;
    };
    zoxide = {
      enable = true;
    };
    yazi = {
      enable = true;
      settings = {
        manager = {
          show_hidden = true;
          sort_by = "natural";
        };
        preview = {
          max_width = 1600;
          max_height = 1000;
        };
      };
      package = pkgs.unstable.yazi;
      shellWrapperName = "y";
    };
  };

  # Let Home Manager install and manage itself.
  programs.home-manager.enable = true;
}
