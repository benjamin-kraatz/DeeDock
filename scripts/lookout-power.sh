#!/bin/zsh
# Measures CPU, GPU and Neural Engine power for Lookout's embedding runtimes (the Core AI spike, DEE-179).
#
# Runs `LookoutBench probe-load` for each runtime and workload, and samples `powermetrics` once a second while the
# workload runs. Prints the mean power per unit and the work done. powermetrics needs root: run this from a
# terminal where `sudo` can ask, or after `sudo -v`.
#
# usage: scripts/lookout-power.sh <LookoutBench> <llama models folder> <out folder> [seconds] \
#            [--bundle <name>=<Core AI bundle folder>]...
# example: scripts/lookout-power.sh build/Release/LookoutBench \
#            ~/Library/Application\ Support/DDock/Lookout/Models /tmp/power 30 \
#            --bundle ios=exports/embeddinggemma-2-ios --bundle ios140=exports/embeddinggemma-2-ios-140
set -u
BENCH=$1; MODELS=$2; OUT=$3; SECS=${4:-30}
shift $(( $# < 4 ? $# : 4 ))
typeset -A BUNDLES
while (( $# >= 2 )) && [[ $1 == --bundle ]]; do
  BUNDLES[${2%%=*}]=${2#*=}
  shift 2
done
mkdir -p "$OUT"
sudo -v || exit 1

average() {  # the mean CPU, GPU and ANE power in a powermetrics log
  awk '/^CPU Power:/ {c+=$3; nc++} /^GPU Power:/ {g+=$3; ng++} /^ANE Power:/ {a+=$3; na++}
       END { printf "CPU %.0f mW, GPU %.0f mW, ANE %.0f mW, total %.0f mW (%d samples)",
             c/nc, g/ng, a/na, c/nc+g/ng+a/na, nc }' "$1"
}

run() {  # run <label> <probe-load arguments...>
  local label=$1; shift
  sudo -n -v
  "$BENCH" probe-load --seconds "$SECS" "$@" > "$OUT/$label.log" 2>/dev/null &
  local bench=$!
  # Sampling starts once the warm-up is over.
  until grep -q '^START' "$OUT/$label.log" 2>/dev/null; do
    kill -0 $bench 2>/dev/null || { echo "$label: LookoutBench exited early"; return; }
    sleep 0.2
  done
  sudo -n powermetrics --samplers cpu_power,gpu_power,ane_power -i 1000 -n $(( SECS - 2 )) > "$OUT/$label.pm" 2>/dev/null
  wait $bench
  echo "$label: $(average "$OUT/$label.pm"); $(grep '^DONE' "$OUT/$label.log")"
}

sudo -n powermetrics --samplers cpu_power,gpu_power,ane_power -i 1000 -n 15 > "$OUT/idle.pm" 2>/dev/null
echo "idle: $(average "$OUT/idle.pm")"
for kind in documents queries pictures photos; do
  run "llama-$kind" --runtime llama --models "$MODELS" --kind $kind
  for name in ${(k)BUNDLES}; do
    run "$name-$kind" --runtime coreai --bundle "${BUNDLES[$name]}" --kind $kind
  done
done
