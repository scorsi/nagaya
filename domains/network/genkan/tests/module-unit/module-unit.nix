# Ported from the root flake's `genkan-module-unit` check: assertions on the unit and the routes
# the module generates from the sample configuration of nix/example.nix (evaluated only).
{ pkgs, lib }:
let
  genkanModule = import ../../nix/module.nix {
    packages.${pkgs.stdenv.hostPlatform.system}.genkan = pkgs.genkan-server;
  };
  systemWith =
    extra:
    (import (pkgs.path + "/nixos/lib/eval-config.nix") {
      system = null;
      modules = [
        genkanModule
        ../../nix/example.nix
        extra
        {
          nixpkgs.pkgs = pkgs;
          boot.loader.grub.enable = false;
          fileSystems."/" = {
            device = "none";
            fsType = "tmpfs";
          };
        }
      ];
    }).config;
  # Unit wiring: start after hanko when it runs here, and restart on any change of the metrics
  # address, whichever option sets it.
  unit = extra: (systemWith extra).systemd.services.genkan;
  withHanko = unit {
    options.services.hanko.enable = lib.mkEnableOption "a stand-in for hanko's module";
    config.services.hanko.enable = true;
  };
  trigger = extra: (unit extra).restartTriggers;
  none = trigger { };
  option = trigger { services.genkan.metrics.listen = "127.0.0.1:9101"; };
  raw = trigger { services.genkan.settings.metrics.listen = "127.0.0.1:9101"; };
  moved = trigger { services.genkan.settings.metrics.listen = "127.0.0.1:9102"; };
  settings = extra: (systemWith extra).services.genkan.settings;
  homelab = settings { };
  forge = settings {
    services.genkan.sites."git.home.example.org" = {
      h2c = true;
      progressTimeout = "10m";
    };
  };
  routeOf = s: name: lib.findFirst (r: r.name == name) null s.routes;
  listenerOf = s: name: lib.findFirst (l: l.name == name) null s.listeners;
  # The edge role of ADR 0002 on top of the sample.
  edge = settings {
    services.genkan.listeners.public-https.address = ":443";
    services.genkan.listeners.public-ssh.address = ":2222";
    services.genkan.passthrough.homelab-https = {
      listener = "public-https";
      sni = [ "cv.home.example.org" ];
      backend = "[fd42::10]:8443";
      sendProxy = true;
    };
    services.genkan.passthrough.git-ssh = {
      listener = "public-ssh";
      backend = "[fd42::10]:2222";
      allow = [
        "fd42::/64"
        "192.0.2.7"
      ];
    };
    services.genkan.httpRedirect.enable = true;
  };
  # ADR 0017: an empty allow-list reaches the TOML, so `genkan validate` refuses it.
  emptyAllow = settings {
    services.genkan.listeners.public-ssh.address = ":2222";
    services.genkan.passthrough.git-ssh = {
      listener = "public-ssh";
      backend = "[fd42::10]:2222";
      allow = [ ];
    };
  };
in
assert lib.assertMsg (
  lib.elem "hanko.service" withHanko.after && lib.elem "hanko.service" withHanko.wants
) "genkan is not ordered after hanko";
assert lib.assertMsg (!lib.elem "hanko.service" (unit { }).after) "hanko ordering without hanko";
assert lib.assertMsg (
  option == raw && none != raw && raw != moved
) "metrics address changes do not all restart genkan";
# G8: a site without `listeners` stays off the PROXY listener; one that names it is there.
assert lib.assertMsg (
  (routeOf homelab "site.home.example.org").listeners == [ "lan" ]
  &&
    (routeOf homelab "cv.home.example.org").listeners == [
      "lan"
      "edge"
    ]
  && (listenerOf homelab "edge").accept_proxy == "required"
  && (listenerOf homelab "edge").trusted_sources == [ "fd42::1/128" ]
) "sites default to the PROXY listener";
# Passthrough: SNI routes on a tls listener, a route without SNI makes its listener tcp,
# and sites stay off tcp listeners.
assert lib.assertMsg (
  (listenerOf edge "public-https").mode == "tls"
  && (listenerOf edge "public-ssh").mode == "tcp"
  &&
    routeOf edge "homelab-https" == {
      name = "homelab-https";
      type = "tcp";
      listeners = [ "public-https" ];
      sni = [ "cv.home.example.org" ];
      backend = "[fd42::10]:8443";
      send_proxy = "v2";
    }
  &&
    routeOf edge "git-ssh" == {
      name = "git-ssh";
      type = "tcp";
      listeners = [ "public-ssh" ];
      backend = "[fd42::10]:2222";
      allow = [
        "fd42::/64"
        "192.0.2.7"
      ];
    }
  &&
    (routeOf edge "site.home.example.org").listeners == [
      "lan"
      "public-https"
    ]
) "passthrough routes or listener modes are wrong";
# ADR 0017: null leaves `allow` out (no filter); an empty list is kept for validate to refuse.
assert lib.assertMsg (
  !(routeOf edge "homelab-https" ? allow) && (routeOf emptyAllow "git-ssh").allow == [ ]
) "passthrough allow does not reach the TOML as set";
# ADR 0016: h2c and progress_timeout reach the TOML only when set.
assert lib.assertMsg (
  (routeOf forge "git.home.example.org").h2c
  && (routeOf forge "git.home.example.org").progress_timeout == "10m"
  && !(routeOf homelab "git.home.example.org" ? h2c)
  && !(routeOf homelab "git.home.example.org" ? progress_timeout)
) "the h2c site options are wrong";
# v1.1: the redirect listener is http on :80, absent unless enabled, and no route uses it.
assert lib.assertMsg (
  listenerOf edge "http-redirect" == {
    name = "http-redirect";
    addr = ":80";
    mode = "http";
  }
  && listenerOf homelab "http-redirect" == null
  && !lib.any (r: lib.elem "http-redirect" r.listeners) edge.routes
) "the redirect listener is wrong";
pkgs.runCommand "genkan-module-unit" { } "touch $out"
