"""dandori's primitive, for editors and agents.

dandori never runs this file: loading it gives its builtins, which BUILD files also get
without a load. The bodies below only fail, the signatures and docs are the real ones.
"""

def target(name, kind, srcs = [], deps = [], visibility = None, inputs = [], builder = None, attrs = {}):
    """Declares a target, //<dir>:<name>: what every rule ends in (ADR 0003, 0004).

    Args:
      name: the target's name; by convention its directory's, so //<dir> is enough.
      kind: the rule's kind, such as "go_library". Rules of one lockfile's language share a
        prefix (go_, rust_, pnpm_), which `dandori affected` uses for the lockfile.
      srcs: files relative to the BUILD file's directory, the only ones the derivation sees.
      deps: labels: //<dir>:<name>, //<dir> or :<name>.
      visibility: None for the product (//<product>/...), else a list of "public", "//<dir>"
        or "//<dir>/...".
      inputs: root flake inputs the target uses, such as "nixpkgs".
      builder: label of the .nix file making the derivation, such as "//tooling/dandori/rules:go.nix".
      attrs: values for the builder: strings, numbers, booleans, None, lists and dicts.
    """
    fail("dandori's builtin, never called")

def glob(include, exclude = []):
    """Lists the files of the BUILD file's directory matching include and not exclude.

    Patterns are relative to the directory; "**" matches any number of directories. A glob
    never enters a subdirectory with its own BUILD file.

    Args:
      include: patterns to list.
      exclude: patterns to leave out.

    Returns:
      The matching files, relative to the directory, sorted.
    """
    fail("dandori's builtin, never called")
