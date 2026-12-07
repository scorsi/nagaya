# Neovim: kanna's module, from the root flake.
# Its home-manager module installs Neovim and owns ~/.config/nvim.
#
#   kanna      the config from the store: frozen, the plugins follow the lockfile pinned by flake.lock.
#   kanna-dev  where the config is worked on: ~/.config/nvim links to kanna's directory in the
#              repository's clone (Lua edits apply without a rebuild, lazy.nvim updates the clone's
#              lockfile), plus the LSP servers and formatters.
{ config, inputs, ... }:
let
  inherit (config.platform) configDir;
in
{
  flake.modules.homeManager.kanna = {
    imports = [ inputs.self.homeModules.kanna ];
  };

  flake.modules.homeManager.kanna-dev =
    { config, ... }:
    {
      programs.kanna = {
        devPath = "${config.home.homeDirectory}/${configDir}/tooling/kanna";
        withDevTools = true;
      };
    };
}
