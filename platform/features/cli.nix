# Command-line toolbox, identical on every machine.
{
  flake.modules.homeManager.cli =
    { pkgs, ... }:
    {
      home.packages = with pkgs; [
        ripgrep
        fd
        jq
        yq-go
        dust # readable du
        duf # readable df
        tree
        just
        curl
        wget
      ];

      programs = {
        # fish enables man-page caching by default; on macOS home-manager doesn't
        # provide `man` (the system one is used), so the cache has no effect.
        man.generateCaches = false;

        eza.enable = true;
        btop.enable = true;
        bat.enable = true;
        fzf.enable = true;
        zoxide.enable = true;

        # `use flake` in a .envrc: per-project dev environment, cached.
        direnv = {
          enable = true;
          nix-direnv.enable = true;
          # A nix-direnv reload runs one `nix build` per flake input to root it: a flake with a few
          # dozen inputs takes just over the 5s default, so the warning fired on every reload.
          config.global.warn_timeout = "15s";
        };
      };
    };
}
