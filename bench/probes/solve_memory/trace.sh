#!/bin/bash
# trace.sh <model.rds> <variant> <out prefix>: CBC log lines and RSS samples
# (every 50 ms), both timestamped, for matching memory jumps to CBC phases.
out=$3
stdbuf -oL -eL Rscript "$(dirname "$0")/cbc_variant.R" "$1" "$2" 2>&1 | while IFS= read -r l; do printf '%s LOG %s\n' "$(date +%s.%N | cut -c1-14)" "$l"; done > $out.log &
sleep 0.5
pid=$(pgrep -n -f -- "--args $1 $2")
while kill -0 $pid 2>/dev/null; do
  printf '%s RSS %s\n' "$(date +%s.%N | cut -c1-14)" "$(awk '/VmRSS/{print int($2/1024)}' /proc/$pid/status 2>/dev/null)"
  sleep 0.05
done > $out.rss
wait
