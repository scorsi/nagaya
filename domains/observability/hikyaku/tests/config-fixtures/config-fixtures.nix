# `hikyaku check` accepts the ADR 0007 example and rejects each invalid fixture (M0). Ported from
# the root flake's `config-fixtures` check.
{ pkgs, lib }:
pkgs.runCommand "hikyaku-config-fixtures" { } ''
  ${lib.getExe pkgs.hikyaku} check ${../../fixtures/config/valid.toml}
  for f in ${../../fixtures/config}/*.toml; do
    case "$f" in */valid.toml) continue ;; esac
    if ${lib.getExe pkgs.hikyaku} check "$f" 2>err; then
      echo "$f: accepted, should be rejected"; exit 1
    fi
    echo "$(basename "$f"): $(cat err)"
  done
  touch $out
''
