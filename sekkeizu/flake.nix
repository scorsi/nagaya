{
  description = "sekkeizu — jiban (macOS, nix-darwin) and ishizue (NixOS), dendritic pattern";

  inputs = {
    # Single nixpkgs for the whole repo: the -darwin branch has an up-to-date macOS binary cache.
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";

    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };

    # Auto-loads every .nix file of the trees listed in outputs as a flake-parts module.
    import-tree.url = "github:vic/import-tree";

    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Installs and pins Homebrew itself (casks stay managed by nix-darwin).
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";

    # Catppuccin theme applied to every supported tool (bat, delta, fish, tmux…).
    catppuccin = {
      url = "github:catppuccin/nix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # One base16 palette applied to the whole Sway desktop (features/stylix/stylix.nix).
    stylix = {
      url = "github:nix-community/stylix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Encrypted secrets, decrypted at activation with the host's SSH key (see kiso's modules/base/secrets.nix).
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # Declarative state on an ephemeral root (systemd mounts/tmpfiles, no activation script).
    preservation.url = "github:nix-community/preservation";

    # Partitions a cloud machine's disk when nixos-anywhere installs it (hardware/vultr-guest.nix).
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The owner's own flakes, prefixed `scorsi-` to tell them apart from external inputs, are
    # sibling directories of the monorepo; the root flake makes their inputs follow its lock.

    # Neovim and its config (kiso's `kanna` feature), declared here so that kiso's follows it.
    scorsi-kanna = {
      url = "path:../kanna";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The DNS server of the homelab (features/annai/annai.nix). Not following our nixpkgs: annai
    # pins its own nixpkgs and Zig toolchain (zig2nix) and is built and tested against them.
    scorsi-annai.url = "path:../annai";

    # The observability stores (features/masu/masu.nix, features/nisshi/nisshi.nix). Not following our nixpkgs either:
    # each pins its own and is tested against it.
    scorsi-masu.url = "path:../masu";
    scorsi-nisshi.url = "path:../nisshi";
    # The node agent (features/hikyaku/hikyaku.nix); its masu and nisshi inputs are test-only.
    scorsi-hikyaku.url = "path:../hikyaku";

    # The observability UI (features/yagura/yagura.nix), tested against its own nixpkgs.
    scorsi-yagura.url = "path:../yagura";

    # The certificates (features/hanko/hanko.nix). Not following our nixpkgs: tested against its
    # own; its annai and nisshi inputs are test-only.
    scorsi-hanko.url = "path:../hanko";

    # The object store and the nodes' backups (features/azukari/azukari.nix). Not following our
    # nixpkgs: tested against its own; its masu and nisshi inputs are test-only.
    scorsi-azukari.url = "path:../azukari";

    # The Nix binary cache (features/oroshi/oroshi.nix). Not following our nixpkgs: tested against its
    # own; its masu and nisshi inputs are test-only.
    scorsi-oroshi.url = "path:../oroshi";

    # The overlay network (features/kekkai/kekkai.nix). Not following our nixpkgs: tested against
    # its own; its masu and nisshi inputs are test-only.
    scorsi-kekkai.url = "path:../kekkai";

    # The reverse proxy (features/genkan.nix). Not following our nixpkgs: tested against its
    # own; its masu and nisshi inputs are test-only.
    scorsi-genkan.url = "path:../genkan";

    # The forge (features/kajiba/kajiba.nix). Not following our nixpkgs: tested against its own; its
    # masu and nisshi inputs are test-only.
    scorsi-kajiba.url = "path:../kajiba";

    # The Claude Code status line (features/claude-code/claude-code.nix).
    scorsi-shiori = {
      url = "path:../shiori";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    # The common base (options `kiso.*`, generic features), a flake-parts module. Every input it
    # shares with this repo follows ours: one version of each.
    scorsi-kiso = {
      url = "path:../kiso";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
        nix-darwin.follows = "nix-darwin";
        home-manager.follows = "home-manager";
        nix-homebrew.follows = "nix-homebrew";
        catppuccin.follows = "catppuccin";
        sops-nix.follows = "sops-nix";
        scorsi-kanna.follows = "scorsi-kanna";
      };
    };
  };

  # Everything else lives in the trees below: this file should barely ever change.
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.scorsi-kiso.flakeModules.default
        # private/ and secrets/ directories are git-crypt encrypted (.gitattributes).
        (inputs.import-tree [
          ./features
          ./hosts
          ./hardware
          ./shared
          ./flake
        ])
      ];
    };
}
