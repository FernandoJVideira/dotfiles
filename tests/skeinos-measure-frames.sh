#!/usr/bin/env bash
# Check the frame-time numbers of skeinos-measure.sh on made-up MangoHud logs. Runs on any system.
set -euo pipefail
cd "$(dirname "$0")"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# log FILE FRAMES EVERY: 10 ms frames with a 50 ms one every 200, writing one frame in EVERY.
log() {
  awk -v n="$2" -v every="$3" 'BEGIN {
    print "os,cpu,gpu,ram,kernel,driver,cpuscheduler"; print "a,b,c,d,e,f,g"; print "fps,frametime,cpu_load,elapsed"
    for (i = 1; i <= n; i++) { ms = i % 200 ? 10 : 50; at += ms
      if (i % every == 0) printf "%.1f,%.4f,5,%.0f\n", 1000 / ms, ms, at * 1e6 } }' > "$1"
}

log "$tmp/steady.csv" 2000 1
# 1990 x 10 ms + 10 x 50 ms = 20.4 s. The slowest 20 frames average 30 ms.
want="steady 2000 98.0 33.3 10.00 10.00 50.00 10"
echo "0.1% Min FPS,1% Min FPS" > "$tmp/steady_summary.csv"
got=$(./skeinos-measure.sh frames "$tmp"/steady*.csv | awk 'NR > 1 { $1 = $1; print }')
[[ $got == "$want" ]] || { printf 'want %s\ngot  %s\n' "$want" "$got" >&2; exit 1; }
echo "ok    average, 1% low, percentiles and long frames"

refuses() {
  local out
  if out=$(./skeinos-measure.sh frames "$1" 2>&1); then echo "Accepted $1" >&2; exit 1; fi
  [[ $out == *"$2"* ]] || { echo "Unexpected message: $out" >&2; exit 1; }
}
log "$tmp/sampled.csv" 20000 10
refuses "$tmp/sampled.csv" "does not hold every frame"
log "$tmp/short.csv" 500 1
refuses "$tmp/short.csv" "fewer than 1000"
echo "a,b" > "$tmp/other.csv"
refuses "$tmp/other.csv" "not a MangoHud log"
echo "ok    refuses sampled, short and foreign logs"
