# kiso's `nixos-<host>` checks without what changes on every commit: the git revision and the
# zones' serials (`lastModified`, features/annai). A host's check then follows its system only;
# the nixosConfigurations that get deployed keep both.
{ config, lib, ... }:
{
  perSystem =
    { system, ... }:
    {
      checks =
        lib.mapAttrs'
          (
            name: host:
            lib.nameValuePair "nixos-${name}" (
              lib.mkForce
                (host.extendModules {
                  modules = [
                    {
                      system.configurationRevision = lib.mkForce null;
                      services = lib.optionalAttrs (host.config.services.annai.zones or { } != { }) {
                        annai.zones = lib.mapAttrs (_: _: { serial = lib.mkForce 0; }) host.config.services.annai.zones;
                      };
                    }
                  ];
                }).config.system.build.toplevel
            )
          )
          (
            lib.filterAttrs (
              _: host: host.pkgs.stdenv.hostPlatform.system == system
            ) config.flake.nixosConfigurations
          );
    };
}
