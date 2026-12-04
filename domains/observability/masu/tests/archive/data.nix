# The archive test's files, beside the common data.
{ pkgs, lib, ... }:
(import ../common/common.nix { inherit pkgs lib; }).data
// {
  # A push that continues the stream of in-order.json on the next day.
  continue = pkgs.writeText "continue.json" (
    builtins.toJSON {
      name = "continue";
      steps = [
        {
          push = {
            first_seq = 26;
            count = 5;
          };
          expect = {
            status = 200;
            acked_seq = 30;
          };
        }
      ];
    }
  );
  # Selects the log lines that break nisshi's log schema v1: the output must be empty.
  bad_log_lines = pkgs.writeText "bad-log-lines.jq" ''
    select(
      .v != 1
      or ((.ts | test("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}[.][0-9]{9}Z$")) | not)
      or ((.level | IN("debug", "info", "warn", "error")) | not)
      or ((.event | test("^[a-z][a-z0-9]*(-[a-z0-9]+)*$")) | not)
      or (has("err") and ((.level | IN("warn", "error")) | not))
      or (has("msg") and (.msg | type) != "string")
      or ([.node, .service, .stream, .seq, .source, .recv_ts] | any(. != null))
      or (keys | any(startswith("_")))
    )
  '';
  manifest_check = pkgs.writeText "manifest-check.jq" ''
    .v == 1 and .node == "node-a" and .day == "2026-10-19" and .records == 25
    and .services.annai == 25 and .streams == [{"stream": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "first_seq": 1, "last_seq": 25}]
    and .min_ts == "2026-10-19T08:14:30.000000000Z" and .max_ts == "2026-10-19T08:26:30.000000000Z"
    and (.sealed_at | startswith("2026-10-20T00:11"))
  '';
  status_check = pkgs.writeText "status-check.jq" ''
    .streams[0].node == "node-a" and .streams[0].ackedSeq == "30"
    and .streams[0].streamId == "qqqqqqqqqqqqqqqqqqqqqg=="
    and (.streams[0].lastReceiveNs | startswith("17924"))
    and .agents["node-a"].version == "test" and .agents["node-a"].spoolBytes == "1"
    and .diskReserveBytes == "8388608" and (.diskFreeBytes | tonumber) > 8388608
  '';
}
