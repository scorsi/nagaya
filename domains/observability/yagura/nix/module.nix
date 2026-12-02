{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.services.yagura;
  storeType = lib.types.submodule {
    options = {
      url = lib.mkOption {
        type = lib.types.str;
        description = "Store HTTPS origin.";
      };
      tokenFile = lib.mkOption {
        type = lib.types.str;
        description = "Reader bearer token file; never put the token in the Nix store.";
      };
      caFile = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        default = null;
        description = "CA certificate file for this store, or null for system trust.";
      };
    };
  };
  storeEnv =
    name: store:
    {
      "YAGURA_${name}_URL" = store.url;
      "YAGURA_${name}_TOKEN_FILE" = "%d/${lib.toLower name}-token";
    }
    // lib.optionalAttrs (store.caFile != null) { "YAGURA_${name}_CA_FILE" = store.caFile; };
in
{
  options.services.yagura = {
    enable = lib.mkEnableOption "yagura observability UI";
    package = lib.mkOption {
      type = lib.types.package;
      description = "yagura package.";
    };
    origin = lib.mkOption {
      type = lib.types.str;
      description = "Public HTTPS origin used for WebAuthn and CSRF checks.";
    };
    host = lib.mkOption {
      type = lib.types.str;
      default = "127.0.0.1";
      description = "HTTP listener behind a TLS reverse proxy.";
    };
    port = lib.mkOption {
      type = lib.types.port;
      default = 9480;
    };
    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/yagura";
      description = "Persistent passkey and session state.";
    };
    silentSeconds = lib.mkOption {
      type = lib.types.ints.positive;
      default = 600;
      description = "Time without a committed receive before a stream is shown as silent.";
    };
    masu = lib.mkOption { type = storeType; };
    nisshi = lib.mkOption { type = storeType; };
  };
  config = lib.mkIf cfg.enable {
    users.groups.yagura = { };
    users.users.yagura = {
      isSystemUser = true;
      group = "yagura";
    };
    systemd.tmpfiles.rules = [ "d ${cfg.dataDir} 0700 yagura yagura -" ];
    systemd.services.yagura = {
      description = "yagura observability UI";
      wantedBy = [ "multi-user.target" ];
      after = [ "network.target" ];
      environment = {
        ORIGIN = cfg.origin;
        HOST = cfg.host;
        PORT = toString cfg.port;
        BODY_SIZE_LIMIT = "65536";
        YAGURA_STATE_DIRECTORY = cfg.dataDir;
        YAGURA_SILENT_SECONDS = toString cfg.silentSeconds;
      }
      // storeEnv "MASU" cfg.masu
      // storeEnv "NISSHI" cfg.nisshi;
      serviceConfig = {
        ExecStart = "${cfg.package}/bin/yagura-server";
        User = "yagura";
        Group = "yagura";
        UMask = "0077";
        LoadCredential = [
          "masu-token:${cfg.masu.tokenFile}"
          "nisshi-token:${cfg.nisshi.tokenFile}"
        ];
        Restart = "on-failure";
        RestartSec = 2;
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ReadWritePaths = [ cfg.dataDir ];
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectControlGroups = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        CapabilityBoundingSet = "";
        RestrictAddressFamilies = [
          "AF_UNIX"
          "AF_INET"
          "AF_INET6"
        ];
      };
    };
    environment.systemPackages = [ cfg.package ];
  };
}
