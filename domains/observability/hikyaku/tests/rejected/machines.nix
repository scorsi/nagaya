# M2, ADR 0005: a store that refuses one record (indexed 400). The real stores never refuse a
# record hikyaku builds (same rules, ADR 0003), so the refusal is staged by a test-only proxy in
# front of each real store (hikyaku-testkit's fakestore): it refuses records carrying the marker
# `refuse-me` as told, logs what it refused, and forwards everything else, so the real store
# still validates and stores the replacement. Logs and metrics: the stream continues and the
# store holds the replacement (same seq, raw_b64 = the refused bytes); a restart between the
# refusal and the resend keeps the replacement; a refused replacement stops the stream, which
# retries 5 minutes later. Ported from nix/tests/rejected.nix.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
  inherit (common) certs;
  fakestore = name: listen: upstream: {
    description = "test-only refusing proxy in front of ${name}";
    wantedBy = [ "multi-user.target" ];
    after = [ "${name}.service" ];
    serviceConfig = {
      ExecStart = lib.concatStringsSep " " [
        "${pkgs.hikyaku-testkit}/bin/fakestore"
        (toString listen)
        (toString upstream)
        "${certs}/leaf.pem"
        "${certs}/leaf.key"
        "${certs}/ca.pem"
        "/var/lib/fakestore/${name}"
      ];
      StateDirectory = "fakestore/${name}";
      Restart = "always";
    };
  };
  # A target whose exposition carries the marker, started by the script.
  markerMetrics = pkgs.writeTextDir "metrics" ''
    # HELP marker_info refuse-me
    # TYPE marker_info gauge
    marker_info 1
  '';
in
{
  store = {
    imports = [ common.store ];
    systemd.services.fakestore-masu = fakestore "masu" 9572 9472;
    systemd.services.fakestore-nisshi = fakestore "nisshi" 9573 9473;
    networking.firewall.allowedTCPPorts = [
      9572
      9573
    ];
  };
  machine = {
    imports = [
      (common.agent {
        masuPort = 9572;
        nisshiPort = 9573;
      })
    ];
    services.hikyaku.targets.marker = {
      url = "http://127.0.0.1:9599/metrics";
      interval = "5s";
    };
    systemd.services.marker-target.serviceConfig.ExecStart =
      "${lib.getExe pkgs.darkhttpd} ${markerMetrics} --addr 127.0.0.1 --port 9599";
    # One schema line carrying the marker, as a service writes it.
    systemd.services.marker = {
      serviceConfig.Type = "oneshot";
      script = ''
        echo '{"v":1,"ts":"'"$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)"'","level":"info","event":"tick","tag":"refuse-me"}'
      '';
    };
  };
}
