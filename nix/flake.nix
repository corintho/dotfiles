{
  description = "NixOS configuration";

  inputs = {
    # Base packages
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Global styling through stylix
    stylix = {
      url = "github:nix-community/stylix/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Custom pkgs for some modules
    nixpkgs-unstable.url = "github:nixos/nixpkgs/nixos-unstable";
    # Pinned for orca-slicer only: the build from later nixpkgs (glibc 2.44, gcc 16) segfaults in
    # libnvidia-eglcore while rendering plate thumbnails. Remove once a newer build runs again.
    nixpkgs-orca.url = "github:nixos/nixpkgs/a391f95d4557d685fd8e5dc0d4b1f9271aa2f342";
    # Darwin specific packages
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Enable homebrew management through nix
    nix-homebrew.url = "github:zhaofengli-wip/nix-homebrew";
    homebrew-bundle = {
      url = "github:homebrew/homebrew-bundle";
      flake = false;
    };
    homebrew-cask = {
      url = "github:homebrew/homebrew-cask";
      flake = false;
    };
    homebrew-core = {
      url = "github:homebrew/homebrew-core";
      flake = false;
    };
    homebrew-xcodesorg = {
      url = "github:xcodesorg/homebrew-made";
      flake = false;
    };
    # Enable agenix for secrets encryption
    agenix = {
      url = "github:ryantm/agenix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    secrets = {
      url = "git+ssh://git@github.com/corintho/nix-secrets.git?ref=main";
      flake = false;
    };
    # Custom packages for software from other sources
    zen-browser = {
      url = "github:youwen5/zen-browser-flake";

      # optional, but recommended if you closely follow NixOS unstable so it shares
      # system libraries, and improves startup time
      # NOTE: if you experience a build failure with Zen, the first thing to check is to remove this line!
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # herdr terminal workspace manager for AI coding agents
    herdr = {
      url = "github:herdrdev/herdr/v0.9.0";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Rust toolchain overlay (used to trim herdr's rustup profile)
    rust-overlay = {
      url = "github:oxalica/rust-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Spacemacs source (managed in the store, read-only)
    spacemacs = {
      url = "github:syl20bnr/spacemacs/develop";
      flake = false;
    };
    # Emacs variants & packages (emacs-pgtk on Wayland, etc.)
    emacs-overlay = {
      url = "github:nix-community/emacs-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Workaround for absolute path requirements
    paths.url = "path:paths";
    # oh-my-pi ("omp") coding-agent harness (provides the Home Manager module)
    omp = {
      url = "github:can1357/oh-my-pi";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Prebuilt oh-my-pi binary (avoids compiling Rust/Bun from source locally)
    omp-nix = {
      url = "github:yuxqiu/omp-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs@{
      self,
      paths,
      nixpkgs,
      nixpkgs-unstable,
      home-manager,
      nix-darwin,
      homebrew-bundle,
      homebrew-cask,
      homebrew-core,
      homebrew-xcodesorg,
      nix-homebrew,
      secrets,
      herdr,
      rust-overlay,
      ...
    }:
    let
      local_toolchain_path = "$HOME/.toolchain";
      local_flutter_path = "${local_toolchain_path}/flutter-local";
      flutter_version = "latest";
      flutter-local = import ./modules/flutter.nix {
        inherit nixpkgs local_flutter_path flutter_version;
      };
    in
    {
      formatter = {
        x86_64-linux = nixpkgs.legacyPackages.x86_64-linux.nixfmt-tree;
        aarch64-darwin = nixpkgs.legacyPackages.aarch64-darwin.nixfmt-tree;
      };
      nixosConfigurations = (
        import ./hosts {
          inherit
            self
            inputs
            nixpkgs
            nixpkgs-unstable
            home-manager
            paths
            secrets
            herdr
            rust-overlay
            local_flutter_path
            flutter-local
            ;
        }
      );
      darwinConfigurations = (
        import ./darwin {
          inherit
            self
            inputs
            nix-darwin
            nixpkgs
            nixpkgs-unstable
            nix-homebrew
            home-manager
            homebrew-bundle
            homebrew-cask
            homebrew-core
            homebrew-xcodesorg
            paths
            herdr
            rust-overlay
            local_flutter_path
            flutter-local
            ;
        }
      );
    };
}
