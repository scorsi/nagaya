# The binary other repositories call: the convention's valid fixtures pass (ADR 0005, 0009).
{ pkgs, lib }:
pkgs.runCommand "validate-metrics" { } ''
  for f in ${../../fixtures/metrics/valid}/*; do
    ${lib.getExe pkgs.masu} validate --metrics "$f"
  done
  touch $out
''
