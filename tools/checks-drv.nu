# Which checks a change invalidates: the checks whose drvPath differs between two states of the
# repository (a check with the same drvPath is not rebuilt). Run from the repo root:
#   nu tools/checks-drv.nu HEAD~1             # HEAD~1 against the working tree
#   nu tools/checks-drv.nu HEAD~3 HEAD        # two revisions
#   nu tools/checks-drv.nu snapshot -o a.json # the working tree's drvPaths, to diff later as a state
#   nu tools/checks-drv.nu a.json             # a snapshot against the working tree
# A state is a git rev, a snapshot file, or "." (the working tree, uncommitted changes included).
# Each product is evaluated on its own, by batches, memory-capped (all at once needs >10 GB). At a
# rev, git-crypt files stay encrypted: sekkeizu does not evaluate there and is reported as such.

# Runs one memory-capped `nix eval --impure --json` (arguments in the environment).
def capped-eval [vars: record, ...args: string] {
  let r = with-env $vars {
    (^timeout 1200 systemd-run --user --scope --quiet -p MemoryMax=8G -p MemorySwapMax=2G
      nix eval --impure --json ...$args) | complete
  }
  if $r.exit_code != 0 { error make { msg: ($r.stderr | lines | where $it =~ "error:" | prepend "" | last | str trim) } }
  $r.stdout | from json
}

# No `${…}`: systemd-run would expand it as a variable.
const apply = "c: let n = builtins.getEnv \"CHECKS_NAMES\"; in if n == \"\" then builtins.attrNames c
  else builtins.listToAttrs (map (x: { name = x; value = (builtins.getAttr x c).drvPath; }) (builtins.fromJSON n))"

# names = null lists the checks; a list gives their drvPaths. At a rev: one product, through
# checks-drv.nix. In the working tree: the root flake by its path, the only reference that reads
# the working tree even when it is clean (`git+file://` reads the commit, git-crypt files
# encrypted; `builtins.getFlake` of a bare path copies .git, git-crypt key included, to the store).
def nix-eval [state: string, root: string, product: string, names: any] {
  let json = if $names == null { "" } else { $names | to json --raw }
  if $state == "." {
    capped-eval {CHECKS_NAMES: $json} $"($root)#checks.x86_64-linux" "--apply" $apply
  } else {
    let url = $"git+file://($root)?rev=(^git rev-parse --verify $"($state)^{commit}" | str trim)"
    capped-eval {CHECKS_URL: $url, CHECKS_PRODUCT: $product, CHECKS_NAMES: $json} "--file" ($env.FILE_PWD | path join checks-drv.nix)
  }
}

def snapshot-of [state: string, batch: int, only: list<string>] {
  if ($state | str ends-with ".json") { return (open $state) }
  let root = ^git rev-parse --show-toplevel | str trim
  let products = glob $"($root)/*/flake.nix" | each { path dirname | path basename } | sort
  # The root flake names a check `<product>` or `<product>-…`, sekkeizu's without a prefix.
  let owner = { |n| $products | where { |p| $n == $p or ($n | str starts-with $"($p)-") } | append "sekkeizu" | first }
  let all = if $state == "." { nix-eval $state $root "" null } else { [] }
  $products | where { |p| ($only | is-empty) or $p in $only } | reduce --fold {} { |product, acc|
    let names = if $state == "." { $all | where { |n| (do $owner $n) == $product } } else {
      try { nix-eval $state $root $product null } catch { |e|
        print --stderr $"($state) ($product): not evaluated: ($e.msg)"
        null
      }
    }
    if $names == null { return ($acc | insert $"($product)/*" "not evaluated") }
    $names | chunks $batch | reduce --fold $acc { |chunk, acc|
      print --stderr $"($state) ($product): ($chunk | length) checks"
      let drvs = try { nix-eval $state $root $product $chunk } catch { |e|
        print --stderr $"($state) ($product): ($e.msg)"
        $chunk | each { |n| {$"($product)/($n)": "eval error"} } | into record
      }
      $acc | merge $drvs
    }
  }
}

# Prints the checks whose drvPath differs, and those found on one side only.
# --products: comma-separated, every product when empty.
def main [base: string, target: string = ".", --batch: int = 15, --products: string = ""] {
  let only = $products | split row "," | where $it != ""
  let a = snapshot-of $base $batch $only
  let b = snapshot-of $target $batch $only
  let both = $a | columns | where $it in ($b | columns)
  let changed = $both | where { |n| ($a | get $n) != ($b | get $n) }
  for n in $changed { print $"changed: ($n)" }
  if ($only | is-empty) { # with --products, a snapshot file still holds the other products
    for n in ($a | columns | where $it not-in $both) { print $"only in ($base): ($n)" }
    for n in ($b | columns | where $it not-in $both) { print $"only in ($target): ($n)" }
  }
  print $"($changed | length) of ($both | length) checks changed"
}

def "main snapshot" [state: string = ".", --out (-o): path, --batch: int = 15, --products: string = ""] {
  snapshot-of $state $batch ($products | split row "," | where $it != "") | to json | save --force $out
}
