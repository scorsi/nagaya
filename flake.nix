{
  description = "nagaya (長屋) — the homelab's monorepo: every product, and sekkeizu which deploys them";

  # One lock for the whole repository: every external input is declared here once, and every
  # sub-flake follows it; the sub-flakes reach each other by relative path. Inputs can't be
  # computed, hence the repetition below.
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-26.05-darwin";
    nixpkgs-unstable.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-parts = {
      url = "github:hercules-ci/flake-parts";
      inputs.nixpkgs-lib.follows = "nixpkgs";
    };
    treefmt-nix = {
      url = "github:numtide/treefmt-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    crane.url = "github:ipetkov/crane";
    zig2nix = {
      url = "github:Cloudef/zig2nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    import-tree.url = "github:vic/import-tree";
    nix-darwin = {
      url = "github:nix-darwin/nix-darwin/nix-darwin-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    home-manager = {
      url = "github:nix-community/home-manager/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix-homebrew.url = "github:zhaofengli/nix-homebrew";
    catppuccin = {
      url = "github:catppuccin/nix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    stylix = {
      url = "github:nix-community/stylix/release-26.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sops-nix = {
      url = "github:Mic92/sops-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    preservation.url = "github:nix-community/preservation";
    disko = {
      url = "github:nix-community/disko";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    masu = {
      url = "path:./masu";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        crane.follows = "crane";
      };
    };
    nisshi = {
      url = "path:./nisshi";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        crane.follows = "crane";
      };
    };
    annai = {
      url = "path:./annai";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        zig2nix.follows = "zig2nix";
        masu.follows = "masu";
        nisshi.follows = "nisshi";
      };
    };
    azukari = {
      url = "path:./azukari";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        masu.follows = "masu";
        nisshi.follows = "nisshi";
      };
    };
    genkan = {
      url = "path:./genkan";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        masu.follows = "masu";
        nisshi.follows = "nisshi";
      };
    };
    hanko = {
      url = "path:./hanko";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        annai.follows = "annai";
        nisshi.follows = "nisshi";
      };
    };
    hikyaku = {
      url = "path:./hikyaku";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        crane.follows = "crane";
        masu.follows = "masu";
        nisshi.follows = "nisshi";
      };
    };
    kajiba = {
      url = "path:./kajiba";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        crane.follows = "crane";
        masu.follows = "masu";
        nisshi.follows = "nisshi";
      };
    };
    kekkai = {
      url = "path:./kekkai";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        crane.follows = "crane";
      };
    };
    oroshi = {
      url = "path:./oroshi";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        treefmt-nix.follows = "treefmt-nix";
        crane.follows = "crane";
      };
    };
    yagura = {
      url = "path:./yagura";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        masu.follows = "masu";
        nisshi.follows = "nisshi";
      };
    };
    dandori = {
      url = "path:./dandori";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kanna = {
      url = "path:./kanna";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    kiso = {
      url = "path:./kiso";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
        nix-darwin.follows = "nix-darwin";
        home-manager.follows = "home-manager";
        nix-homebrew.follows = "nix-homebrew";
        catppuccin.follows = "catppuccin";
        sops-nix.follows = "sops-nix";
        kanna.follows = "kanna";
      };
    };
    shiori = {
      url = "path:./shiori";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nuri = {
      url = "path:./nuri";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    rirekisho = {
      url = "path:./rirekisho";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    koseki = {
      url = "path:./koseki";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    sekkeizu = {
      url = "path:./sekkeizu";
      inputs = {
        nixpkgs.follows = "nixpkgs";
        nixpkgs-unstable.follows = "nixpkgs-unstable";
        flake-parts.follows = "flake-parts";
        import-tree.follows = "import-tree";
        nix-darwin.follows = "nix-darwin";
        home-manager.follows = "home-manager";
        nix-homebrew.follows = "nix-homebrew";
        catppuccin.follows = "catppuccin";
        stylix.follows = "stylix";
        sops-nix.follows = "sops-nix";
        preservation.follows = "preservation";
        disko.follows = "disko";
        annai.follows = "annai";
        azukari.follows = "azukari";
        genkan.follows = "genkan";
        hanko.follows = "hanko";
        hikyaku.follows = "hikyaku";
        kajiba.follows = "kajiba";
        kanna.follows = "kanna";
        kekkai.follows = "kekkai";
        kiso.follows = "kiso";
        masu.follows = "masu";
        nisshi.follows = "nisshi";
        oroshi.follows = "oroshi";
        shiori.follows = "shiori";
        yagura.follows = "yagura";
      };
    };
  };

  # One flake (ADR 0003): each product's outputs come from its `nix/flake-module.nix`, a
  # flake-parts module imported below; the products not converted yet are still sub-flakes, whose
  # outputs are merged in under the same names.
  outputs =
    inputs:
    inputs.flake-parts.lib.mkFlake { inherit inputs; } (
      { lib, ... }:
      let
        # The sub-flakes: the inputs named after a directory of this repository.
        products = lib.filterAttrs (name: _: builtins.pathExists ./${name}/flake.nix) inputs;
        # `kekkai`'s `default` becomes `kekkai`, `node` becomes `kekkai-node`; sekkeizu's stay as they are.
        rename =
          product: name:
          if product == "sekkeizu" || lib.hasPrefix product name then
            name
          else if name == "default" then
            product
          else
            "${product}-${name}";
        perSystem =
          flakes: attr:
          lib.zipAttrsWith (_: lib.foldl' (a: b: a // b) { }) (
            lib.mapAttrsToList (
              product: flake:
              lib.mapAttrs (_: lib.mapAttrs' (name: value: lib.nameValuePair (rename product name) value)) (
                flake.${attr} or { }
              )
            ) flakes
          );
        # A product's formatter as the app `fmt` (`<product>-fmt` at the root), run from its directory
        # (`nix run ..#kekkai-fmt`); sekkeizu's is the root's `nix fmt`. The tree root is forced to the
        # product's flake.nix: nixfmt-tree's default, the git root, would format the whole monorepo.
        formatters = lib.mapAttrs (product: flake: {
          apps = lib.mapAttrs (system: formatter: {
            fmt = {
              type = "app";
              program = toString (
                inputs.nixpkgs.legacyPackages.${system}.writeShellScript "${product}-fmt" ''
                  exec ${lib.getExe formatter} --tree-root-file=flake.nix "$@"
                ''
              );
            };
          }) (flake.formatter or { });
        }) (removeAttrs products [ "sekkeizu" ]);
      in
      {
        systems = [
          "aarch64-darwin"
          "aarch64-linux"
          "x86_64-linux"
        ];
        flake = {
          packages = perSystem products "packages";
          checks = perSystem products "checks";
          devShells = perSystem products "devShells";
          apps = lib.recursiveUpdate (perSystem products "apps") (perSystem formatters "apps");
          inherit (inputs.sekkeizu) nixosConfigurations darwinConfigurations formatter;
        };
      }
    );
}
