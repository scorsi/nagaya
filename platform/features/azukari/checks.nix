{ ... }:
{
  perSystem =
    { pkgs, ... }:
    {
      checks.backup-exports =
        pkgs.runCommand "backup-exports-test"
          {
            nativeBuildInputs = [
              pkgs.nushell
              pkgs.coreutils
              pkgs.openssl
            ];
          }
          ''
            cp ${./observability-export.nu} observability-export.nu
            nu --no-config-file ${./observability-export-test.nu}
            HANKO_ACCOUNT_SCRIPT=${./hanko-account.nu} nu --no-config-file ${./hanko-account-test.nu}
            touch "$out"
          '';
    };
}
