# Scrape records (ADR 0003): more series than max_series → `series-limit`, a body over 2 MiB →
# `body-too-large`, a missing page → `http-404`, the agent's own /metrics → up. Ported from
# nix/tests/scrapes.nix; the pages are served by darkhttpd.
{ pkgs, lib }:
let
  common = import ../common/common.nix { inherit pkgs lib; };
  pages = pkgs.runCommand "pages" { } ''
    mkdir $out
    for i in $(seq 300); do echo "s_$i 1" >> $out/big; done
    head -c 3145728 /dev/zero | tr '\0' x > $out/huge
  '';
in
{
  machine = {
    imports = [ (common.machine { }) ];
    systemd.services.pages = {
      wantedBy = [ "multi-user.target" ];
      serviceConfig.ExecStart = "${lib.getExe pkgs.darkhttpd} ${pages} --addr 127.0.0.1 --port 8000";
    };
    services.hikyaku.targets = {
      big = {
        url = "http://127.0.0.1:8000/big";
        interval = "1s";
        maxSeries = 100;
      };
      huge = {
        url = "http://127.0.0.1:8000/huge";
        interval = "1s";
      };
      absent = {
        url = "http://127.0.0.1:8000/absent";
        interval = "1s";
      };
      hikyaku = {
        url = "http://127.0.0.1:9471/metrics";
        interval = "1s";
      };
    };
  };
}
