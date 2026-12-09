#!/bin/zsh
# Screenshots the simulator at each STEP:<name> line of the smoke-test log.
# Usage: tool/sim_smoke/shoot.sh <test-log> <simulator-id>
# Shots go to /tmp/claude-scratch/cf_shots (emptied when the AI session ends).
log=$1; dev=$2; seen=""
out=/tmp/claude-scratch/cf_shots
mkdir -p "$out"
while true; do
  for s in $(grep -o 'STEP:[0-9a-z_]*' "$log" 2>/dev/null | cut -d: -f2); do
    case " $seen " in *" $s "*) ;; *)
      sleep 0.8; xcrun simctl io "$dev" screenshot "$out/$s.png" >/dev/null 2>&1; seen="$seen $s"; echo "shot $s";;
    esac
  done
  grep -qE "All tests passed|Some tests failed|tests? failed|Error" "$log" 2>/dev/null && { echo DONE; exit 0; }
  sleep 0.3
done
