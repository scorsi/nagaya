"""Nix: no build rule of its own (NixOS modules are `files`, machines are system tests'); the
formatter its files are checked with."""

NIX_FORMATTER = {
    "command": "find . -name '*.nix' -print0 | xargs -0 nixfmt --check",
    "ext": ".nix",
    "tool": "nixfmt",
}
