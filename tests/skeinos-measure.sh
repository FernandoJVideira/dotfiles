#!/usr/bin/env bash
# Measure a running SkeinOS without changing it. The method is in docs/skeinos-measuring.md.
set -euo pipefail
export LC_ALL=C

usage() {
  echo "Usage: skeinos-measure.sh system [SECONDS]   start time, idle use, services and size
       skeinos-measure.sh frames LOG.csv...  frame times from MangoHud logs" >&2
  exit 2
}

fail() { echo "$*" >&2; exit 1; }

# Prints the busy and total ticks of all processors since boot. Guest time is already part of user time.
cpu_ticks() { awk '/^cpu /{ for (i = 2; i <= 9; i++) t += $i; print t - $5 - $6, t }' /proc/stat; }

services() {
  local units
  units=$(systemctl "$@" list-units --type=service --state=running --no-legend --plain)
  awk 'NF { name = $1; $1 = $2 = $3 = $4 = ""; sub(/^ +/, ""); printf "  %-44s %s\n", name, $0; n++ }
       END { print "  total: " n + 0 }' <<<"$units"
}

measure_system() {
  local window=${1:-60} settle=120
  [[ $window =~ ^[1-9][0-9]*$ ]] || usage
  [[ -e /run/current-system ]] || fail "This is not a running NixOS system."
  systemctl --user is-active --quiet skein-session.target ||
    fail "Sign in to the Skein desktop first. Idle use is measured with the desktop running."

  local boot size started up wait card
  boot=$(systemd-analyze time) || fail "The system has not finished starting."
  size=$(nix path-info -S /run/current-system | awk '{ printf "%.2f GiB", $2 / 1024 ^ 3 }')

  echo "# System"
  echo "generation: $(readlink -f /run/current-system)"
  echo "selection: $(cat /etc/skein/selection)"
  echo "kernel: $(uname -r)"
  echo "virtual machine: $(systemd-detect-virt || true)"
  echo "processor: $(awk -F': ' '/^model name/{ print $2; exit }' /proc/cpuinfo), $(nproc) threads"
  for card in /sys/class/drm/card*/device; do
    [[ -e $card/vendor && $card != *card*-* ]] || continue
    echo "graphics: $(<"$card/vendor"):$(<"$card/device") $(basename "$(readlink -f "$card/driver")")"
  done

  echo "# Start time"
  echo "$boot"
  echo "# Installed size"
  echo "$size in $(nix-store -qR /run/current-system | wc -l) store paths"

  # Let the desktop finish loading before the idle window starts.
  started=$(systemctl --user show -P ActiveEnterTimestampMonotonic skein-session.target)
  up=$(awk '{ print int($1) }' /proc/uptime)
  wait=$((started / 1000000 + settle - up))
  if ((wait > 0)); then
    echo "Waiting $wait s for the desktop to settle..." >&2
    sleep "$wait"
  fi
  echo "Measuring idle use for $window s. Leave the machine alone..." >&2
  local busy0 total0 busy1 total1
  read -r busy0 total0 < <(cpu_ticks)
  sleep "$window"
  read -r busy1 total1 < <(cpu_ticks)

  echo "# Idle use over $window s"
  awk -v b=$((busy1 - busy0)) -v t=$((total1 - total0)) \
    'BEGIN { printf "processor: %.2f%% of all threads\n", 100 * b / t }'
  awk '/^MemTotal/{ t = $2 } /^MemAvailable/{ a = $2 } END { printf "memory: %d of %d MiB\n", (t - a) / 1024, t / 1024 }' \
    /proc/meminfo
  echo "processes: $(ps -e --no-headers | wc -l)"
  echo "# System services"
  services --system
  echo "# User services"
  services --user
}

measure_frames() {
  (($#)) || usage
  local log times
  printf '%-32s %8s %8s %8s %9s %9s %9s %9s\n' log frames fps 1%low "median ms" "99% ms" "99.9% ms" ">2xmedian"
  for log in "$@"; do
    [[ $log != *_summary.csv ]] || continue # MangoHud's own summary, written next to each log
    [[ -r $log ]] || fail "Cannot read $log"
    # MangoHud writes milliseconds, and nanoseconds in "elapsed". When every frame was logged, the frame
    # times add up to the elapsed time. A log taken with log_interval set skips frames and does not.
    times=$(awk -F, '
      !ft { for (i = 1; i <= NF; i++) { if ($i == "frametime") ft = i; if ($i == "elapsed") el = i }
            if (ft && !el) exit 3; next }
      NF >= el && $ft > 0 { if (n++) sum += $ft; else first = $el; last = $el; print $ft }
      END { if (!ft || !el) exit 3
            if (n < 1000) exit 4
            span = (last - first) / 1e6
            if (sum < span * 0.95 || sum > span * 1.05) exit 5 }' "$log") || case $? in
      3) fail "$log is not a MangoHud log." ;;
      4) fail "$log has fewer than 1000 frames. Record for longer." ;;
      5) fail "$log does not hold every frame. Record it with log_interval=0." ;;
      *) fail "Cannot read $log" ;;
    esac
    sort -n <<<"$times" | awk -v name="$(basename "$log" .csv)" '
      function rank(p,  i) { i = int(n * p); if (i < n * p) i++; return t[i] }
      { t[++n] = $1; sum += $1 }
      END { worst = int(n / 100); for (i = n - worst + 1; i <= n; i++) slow += t[i]
            median = rank(0.5); for (i = n; t[i] > 2 * median; i--) long++
            printf "%-32s %8d %8.1f %8.1f %9.2f %9.2f %9.2f %9d\n", substr(name, 1, 32), n, 1000 * n / sum,
              1000 * worst / slow, median, rank(0.99), rank(0.999), long }'
  done
}

case ${1:-} in
  system) shift; measure_system "$@" ;;
  frames) shift; measure_frames "$@" ;;
  *) usage ;;
esac
