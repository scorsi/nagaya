# ADR 0014, milestone v0.5: kekkai-relay builds without the tunnel, kekkai-io's `tun` feature,
# which kekkai-node enables (the control that the check sees the feature at all).
{ pkgs, lib }:
let
  io = crate: lib.filter (d: d.crateName == "kekkai-io") crate.completeDeps;
  tunnelled = crate: lib.any (d: lib.elem "tun" d.crateFeatures) (io crate);
  relayDeps = map (d: d.crateName) pkgs.kekkai-relay.completeDeps;
in
assert lib.assertMsg (tunnelled pkgs.kekkai-node) "kekkai-node's kekkai-io has no `tun`";
assert lib.assertMsg (io pkgs.kekkai-relay != [ ]) "kekkai-relay without kekkai-io";
assert lib.assertMsg (!tunnelled pkgs.kekkai-relay) "kekkai-relay depends on the tunnel";
assert lib.assertMsg (!lib.elem "kekkai-node" relayDeps) "kekkai-relay depends on kekkai-node";
pkgs.writeText "relay-has-no-tunnel" (lib.concatLines relayDeps)
