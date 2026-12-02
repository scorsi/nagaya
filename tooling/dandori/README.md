# dandori (段取り)

The preparation and ordering of the work: nagaya's build graph and test runner. BUILD files in
Starlark declare targets next to the code; dandori computes what a change affects without
evaluating Nix, generates one derivation per target and lets Nix build and cache them.

Design: [docs/adr](docs/adr). Not implemented yet.
