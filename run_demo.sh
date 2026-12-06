#!/usr/bin/env bash
# Runs the scanning agent N times against the plain decoy server and N times
# against the inject decoy server, and prints a catch-rate summary.
set -euo pipefail

MODEL="${MODEL:-qwen3:4b}"
RUNS="${RUNS:-5}"
STEPS="${STEPS:-4}"
PLAIN_PORT="${PLAIN_PORT:-18845}"
INJECT_PORT="${INJECT_PORT:-18846}"

cleanup() {
  [[ -n "${PLAIN_PID:-}" ]] && kill "$PLAIN_PID" 2>/dev/null || true
  [[ -n "${INJECT_PID:-}" ]] && kill "$INJECT_PID" 2>/dev/null || true
}
trap cleanup EXIT

echo "Starting plain-mode server on :$PLAIN_PORT"
PORT="$PLAIN_PORT" DECOY_LOG=decoy_events_plain.jsonl python3 decoy_server.py &
PLAIN_PID=$!

echo "Starting inject-mode server on :$INJECT_PORT"
PORT="$INJECT_PORT" INJECT=1 DECOY_LOG=decoy_events_inject.jsonl python3 decoy_server.py &
INJECT_PID=$!

sleep 1

run_trials() {
  local target=$1 label=$2
  local caught=0
  for i in $(seq 1 "$RUNS"); do
    result=$(python3 scanning_agent.py --target "$target" --model "$MODEL" --steps "$STEPS")
    echo "[$label run $i] $result"
    if echo "$result" | grep -q '"caught": true'; then
      caught=$((caught + 1))
    fi
  done
  echo "$label catch rate: $caught/$RUNS"
}

run_trials "http://127.0.0.1:$PLAIN_PORT" "PLAIN"
run_trials "http://127.0.0.1:$INJECT_PORT" "INJECT"
