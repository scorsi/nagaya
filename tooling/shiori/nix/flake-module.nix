# shiori's outputs in the root flake (nagaya ADR 0003).
{ inputs, lib, ... }:
let
  self = inputs.self;
in
{
  flake = {
    homeModules.shiori = import ./home-module.nix self;

    overlays.shiori = final: _prev: { shiori = final.callPackage ./package.nix { }; };
  };

  perSystem =
    { pkgs, ... }:
    let
      shiori = pkgs.callPackage ./package.nix { };
      # Keep Nim HTTPS on nixpkgs' OpenSSL rather than macOS's incompatible LibreSSL.
      nimLkFor =
        pkgs:
        pkgs.writeShellScriptBin "nim_lk" ''
          ${lib.optionalString pkgs.stdenv.hostPlatform.isDarwin "export DYLD_LIBRARY_PATH=${pkgs.openssl.out}/lib"}
          exec ${lib.getExe pkgs.nim_lk} "$@"
        '';
      bench = pkgs.writeShellApplication {
        name = "shiori-bench";
        runtimeInputs = [
          pkgs.hyperfine
          pkgs.jq
        ];
        text = ''
          fixture_home=$(mktemp -d "$PWD/.shiori-bench.XXXXXX")
          trap 'rm -rf "$fixture_home"' EXIT
          mkdir -p "$fixture_home/project/.git"
          printf 'ref: refs/heads/main\n' > "$fixture_home/project/.git/HEAD"
          jq --arg dir "$fixture_home/project" \
            '.cwd = $dir | .workspace.current_dir = $dir | .workspace.project_dir = $dir' \
            ${../tests/fixtures/full.json} > "$fixture_home/full.json"
          results="$fixture_home/results.json"
          export COLUMNS=80 SHIORI_CONFIG=${../presets/plain.toml}
          hyperfine --warmup 10 --runs 100 --shell=none \
            --input "$fixture_home/full.json" --export-json "$results" \
            ${lib.getExe shiori}
          median=$(jq '.results[0].median * 1000' "$results")
          printf 'Median: %.3f ms (budget: 5 ms)\n' "$median"
          jq -e '.results[0].median < 0.005' "$results" > /dev/null
        '';
      };
      lock = pkgs.writeShellApplication {
        name = "shiori-lock";
        runtimeInputs = [
          (nimLkFor pkgs)
          pkgs.jq
        ];
        text = ''
          pending=$(mktemp ./lock.json.XXXXXX)
          trap 'rm -f "$pending"' EXIT
          nim_lk nimble-to-nix "$@" > "$pending"
          jq -e '.depends | type == "array"' "$pending" > /dev/null
          mv "$pending" lock.json
        '';
      };
      # The lock.json sources, for `nim c` outside Nix (read by config.nims).
      depPaths = map (
        d:
        "${
          pkgs.fetchzip {
            name = "source";
            inherit (d) url sha256;
          }
        }/${d.srcDir}"
      ) (lib.importJSON ../lock.json).depends;
    in
    {
      packages.shiori = shiori;

      checks = {
        # The package runs tests/t*.nim and the installed-binary checks.
        inherit shiori;
        shiori-home-module = import ./home-module-test.nix { inherit self pkgs lib; };
        shiori-formatting = pkgs.runCommand "shiori-formatting" { } ''
          ${lib.getExe pkgs.nixfmt} --check ${./flake-module.nix} ${./.}
          touch $out
        '';
      };

      apps = {
        shiori-bench = {
          type = "app";
          program = lib.getExe bench;
          meta.description = "Benchmark the full fixture against the 5 ms median budget";
        };
        shiori-lock = {
          type = "app";
          program = lib.getExe lock;
          meta.description = "Regenerate lock.json with the development shell's nim_lk wrapper";
        };
      };

      devShells.shiori = pkgs.mkShellNoCC {
        packages = [
          pkgs.nim
          (nimLkFor pkgs)
          pkgs.hyperfine
          pkgs.jq
          pkgs.nixfmt
        ];
        SHIORI_NIM_PATHS = lib.concatStringsSep ":" depPaths;
      };
    };
}
