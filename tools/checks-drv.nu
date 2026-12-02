# Which checks a change invalidates: the checks whose drvPath differs between two states of the
# repository (a check with the same drvPath is not rebuilt). Run from the repo root:
#   nu tools/checks-drv.nu HEAD~1             # HEAD~1 against the working tree
#   nu tools/checks-drv.nu HEAD~3 HEAD        # two revisions
#   nu tools/checks-drv.nu snapshot -o a.json # the working tree's drvPaths, to diff later as a state
#   nu tools/checks-drv.nu a.json             # a snapshot against the working tree
# A state is a git rev, a snapshot file, or "." (the working tree, uncommitted changes included).
# Each product is evaluated on its own, by batches, memory-capped (all at once needs >10 GB). At a
# rev, git-crypt files stay encrypted: sekkeizu does not evaluate there and is reported as such.

# names = null lists the product's checks; a list gives their drvPaths (checks-drv.nix).
def nix-eval [url: string, product: string, names: any] {
  let r = with-env {
    CHECKS_URL: $url, CHECKS_PRODUCT: $product
    CHECKS_NAMES: (if $names == null { "" } else { $names | to json --raw })
  } {
    (^timeout 1200 systemd-run --user --scope --quiet -p MemoryMax=8G -p MemorySwapMax=2G
      nix eval --impure --json --file ($env.FILE_PWD | path join checks-drv.nix)) | complete
  }
  if $r.exit_code != 0 { error make { msg: ($r.stderr | lines | where $it =~ "error:" | prepend "" | last | str trim) } }
  $r.stdout | from json
}

def snapshot-of [state: string, batch: int, only: list<string>] {
  if ($state | str ends-with ".json") { return (open $state) }
  let root = ^git rev-parse --show-toplevel | str trim
  let url = if $state == "." { $"git+file://($root)" } else {
    $"git+file://($root)?rev=(^git rev-parse --verify $"($state)^{commit}" | str trim)"
  }
  let products = glob $"($root)/*/flake.nix" | each { path dirname | path basename } | sort
    | where { |p| ($only | is-empty) or $p in $only }
  $products | reduce --fold {} { |product, acc|
    let names = try { nix-eval $url $product null } catch { |e|
      print --stderr $"($state) ($product): not evaluated: ($e.msg)"
      []
    }
    if ($names | is-empty) and ($product == "sekkeizu") { return ($acc | insert "sekkeizu/*" "not evaluated") }
    $names | chunks $batch | reduce --fold $acc { |chunk, acc|
      print --stderr $"($state) ($product): ($chunk | length) checks"
      let drvs = try { nix-eval $url $product $chunk } catch { |e|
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
