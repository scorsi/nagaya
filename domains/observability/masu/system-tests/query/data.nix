# The query test's files, beside the common data.
{ pkgs, lib, ... }:
(import ../common.nix { inherit pkgs lib; }).data
// {
  request = pkgs.writeText "query.json" (
    builtins.toJSON {
      range = {
        from = "2026-10-19T08:14:00Z";
        to = "2026-10-19T08:28:00Z";
      };
      queries = {
        latest.series = {
          node = "node-a";
          service = "annai";
          name = "annai_queries_total";
          reduce = "LAST";
        };
        health.up = {
          node = "node-a";
          service = "annai";
          limit = 2;
        };
        names.discover = {
          node = "node-a";
          service = "annai";
          prefix = "annai_";
        };
        future.futureOperator = { };
      };
    }
  );
  slow_body = "${./slow-body.py}";
}
