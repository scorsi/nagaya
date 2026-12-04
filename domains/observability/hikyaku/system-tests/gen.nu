# gen <start> <count> <rate per second, 0 = unbounded> <pad bytes, 0 = none>: schema lines
# with a counter `n` on stdout (ADR 0008), written by batches of rate / 20 lines every 50 ms.
def main [start: int, count: int, rate: int, pad: int] {
  let fill = if $pad > 0 { "" | fill --character x --width $pad } else { "" }
  let batch = if $rate > 0 { [($rate // 20) 1] | math max } else { $count }
  mut done = 0
  while $done < $count {
    let size = [$batch ($count - $done)] | math min
    let first = $start + $done
    let lines = 0..<$size | each {|k|
      let ts = date now | date to-timezone UTC | format date "%Y-%m-%dT%H:%M:%S.%fZ"
      let line = {v: 1, ts: $ts, level: "info", event: "tick", n: ($first + $k)}
      if $pad > 0 { $line | insert pad $fill } else { $line } | to json --raw
    }
    print ($lines | str join "\n")
    $done = $done + $size
    if $rate > 0 { sleep 50ms }
  }
}
