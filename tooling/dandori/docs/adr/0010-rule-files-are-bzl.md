# ADR 0010 — Rule files are .bzl

Status: Accepted — 2026-12-02

## Context

ADR 0003 names rule files `.star` (`//dandori/rules:rust.star`). Editors read BUILD files as
Bazel's dialect: starpls, the Starlark language server, refuses to `load()` anything but a
`.bzl` file, so a BUILD file knows none of its rules (no completion, no go to definition), and
it knows neither `target` nor `glob`, dandori's builtins. starpls has no way to declare extra
builtins.

## Decision

- Rule files are **`.bzl`** (`load("//dandori/rules:go.bzl", "go_library")`); dandori loads
  nothing else. This supersedes the `.star` of ADR 0003, which stands otherwise.
- **`//dandori/rules:primitive.bzl`** declares `target` and `glob` with their real signatures
  and docs and bodies that only `fail()`. Rule files load them from it; dandori never runs it,
  loading it gives its builtins. BUILD files keep both without a load.
- A **`WORKSPACE`**, comments only, at the repository root marks it for starpls, which resolves
  `//…` labels only inside a Bazel workspace. dandori ignores it: its root is git's.

## Consequences

- starpls resolves every load and checks calls against the primitive's signatures; the file
  documents the primitive for agents too.
- `.bzl` is Bazel's extension; no compatibility with Bazel is sought any more than before
  (ADR 0003).
