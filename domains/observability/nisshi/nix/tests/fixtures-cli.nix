# `nisshi validate --logs` on every service-line fixture (ADR 0004, 0011): verdict and reason.
{ pkgs, lib }:
pkgs.runCommand "nisshi-fixtures-cli" { nativeBuildInputs = [ pkgs.jq ]; } ''
  n=0
  while IFS= read -r fx; do
    n=$((n + 1))
    want=$(jq -r .reason <<<"$fx")
    if jq -e 'has("input_b64")' >/dev/null <<<"$fx"; then
      jq -j .input_b64 <<<"$fx" | base64 -d >in
    else
      jq -j 'if has("input") then .input else .input_repeat | .prefix + (.repeat * .count) + .suffix end' <<<"$fx" >in
    fi
    echo >>in # a line as journalctl -o cat prints it
    if ${lib.getExe pkgs.nisshi} validate --logs <in 2>err; then got=""; else got=$(sed -n 's/^line 1: //p' err); fi
    [ "$got" = "$want" ] || { echo "service-lines.ndjson:$n: got '$got', want '$want'"; cat err; exit 1; }
  done <${../../fixtures/logs/service-lines.ndjson}
  echo "$n service-line fixtures checked"
  touch $out
''
