#!/usr/bin/env bash
# One playtest turn for an agent driving a bot in tools/llm_arena.gd.
#   tools/llm_turn.sh <session_dir> <team:slot> '<json command>'
# Writes the command for the current tick (use '-' to send nothing, e.g. on the very first call),
# waits until the harness publishes the next tick, then prints the new observation.
set -u
dir="$1"; who="$2"; cmd="${3:--}"
team="${who%%:*}"; slot="${who##*:}"
limit=$(( ${LLM_TURN_WAIT:-540} * 2 ))

while [ ! -f "$dir/tick.txt" ]; do sleep 0.5; limit=$((limit - 1)); [ "$limit" -le 0 ] && { echo "Harness not started yet. Call again with '-'."; exit 0; }; done
read -r tick phase < "$dir/tick.txt"
if [ -f "$dir/final.txt" ]; then cat "$dir/obs_${team}_${slot}.txt"; exit 0; fi
if [ "$cmd" != "-" ]; then
  if ! printf '%s' "$cmd" | python3 -c 'import json,sys; d=json.load(sys.stdin); assert isinstance(d, dict)' 2>/dev/null; then
    echo "INVALID JSON object, nothing sent. Fix it and call again for the same tick:"; echo "$cmd"; exit 0
  fi
  printf '%s' "$cmd" > "$dir/.cmd_${team}_${slot}.tmp" && mv "$dir/.cmd_${team}_${slot}.tmp" "$dir/cmd_${team}_${slot}_${tick}.json"
elif [ -f "$dir/obs_${team}_${slot}.txt" ] && [ ! -f "$dir/cmd_${team}_${slot}_${tick}.json" ]; then
  # First call: just show the current observation.
  cat "$dir/obs_${team}_${slot}.txt"; exit 0
fi
while :; do
  read -r now nphase < "$dir/tick.txt"
  if [ "$now" != "$tick" ]; then cat "$dir/obs_${team}_${slot}.txt"; exit 0; fi
  sleep 0.5; limit=$((limit - 1))
  if [ "$limit" -le 0 ]; then echo "Still waiting for other players (tick $tick). Call again with '-'."; exit 0; fi
done
