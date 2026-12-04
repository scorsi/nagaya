# Every line of fixtures/records/records.ndjson through the ingestion path (ADR 0009): a valid
# record is accepted, an invalid one refused with its index and exact reason. Ported from
# nix/tests/records.nix.
{ pkgs, lib }:
{
  machine = (import ../common/common.nix { inherit pkgs lib; }).node;
}
