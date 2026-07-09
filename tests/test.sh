#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOCKET="pi-agent-indicator-test-$$"
SESSION="piagenttest"

cleanup() {
  tmux -L "$SOCKET" kill-server >/dev/null 2>&1 || true
}
trap cleanup EXIT

if ! command -v tmux >/dev/null 2>&1; then
  echo "tmux not found; skipping" >&2
  exit 0
fi

tmux -L "$SOCKET" new-session -d -s "$SESSION" -n main 'sleep 300'
tmux -L "$SOCKET" run-shell "$ROOT/pi_agent_indicator.tmux"

window_id="$(tmux -L "$SOCKET" display-message -p -t "$SESSION" '#{window_id}')"
session_id="$(tmux -L "$SOCKET" display-message -p -t "$SESSION" '#{session_id}')"
pane1="$(tmux -L "$SOCKET" list-panes -t "$SESSION" -F '#{pane_id}' | head -n 1)"

run_state() {
  local state="$1"
  local pane="$2"
  tmux -L "$SOCKET" run-shell "$ROOT/scripts/state.sh '$state' '$pane'"
}

assert_eq() {
  local expected="$1"
  local actual="$2"
  local message="$3"
  if [ "$expected" != "$actual" ]; then
    printf 'FAIL: %s\nexpected: %s\nactual:   %s\n' "$message" "$expected" "$actual" >&2
    exit 1
  fi
}

run_state running "$pane1"
assert_eq 'running' "$(tmux -L "$SOCKET" show-window-options -v -t "$window_id" @pi_agent_window_status)" 'window running status'
assert_eq 'running' "$(tmux -L "$SOCKET" show-options -qv -t "$session_id" @pi_agent_session_status)" 'session running status'

tmux -L "$SOCKET" split-window -d -t "$SESSION" 'sleep 300'
pane2="$(tmux -L "$SOCKET" list-panes -t "$SESSION" -F '#{pane_id}' | tail -n 1)"
run_state waiting "$pane2"
assert_eq 'waiting' "$(tmux -L "$SOCKET" show-window-options -v -t "$window_id" @pi_agent_window_status)" 'waiting has priority in window'
assert_eq 'waiting' "$(tmux -L "$SOCKET" show-options -qv -t "$session_id" @pi_agent_session_status)" 'waiting has priority in session'

run_state off "$pane2"
assert_eq 'running' "$(tmux -L "$SOCKET" show-window-options -v -t "$window_id" @pi_agent_window_status)" 'off downgrades window aggregate'

run_state off "$pane1"
assert_eq '' "$(tmux -L "$SOCKET" show-window-options -v -t "$window_id" @pi_agent_window_status)" 'off clears window aggregate'
assert_eq '' "$(tmux -L "$SOCKET" show-options -qv -t "$session_id" @pi_agent_session_status)" 'off clears session aggregate'

echo "ok"
