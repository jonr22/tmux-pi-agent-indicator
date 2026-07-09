#!/usr/bin/env bash
# Record Pi agent state for a tmux pane and recompute window/session aggregates.

set -euo pipefail

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=helpers.sh
. "$CURRENT_DIR/helpers.sh"

usage() {
  cat <<'EOF' >&2
Usage: state.sh <running|waiting|done|idle|off> [pane_id]
EOF
}

if ! command -v tmux >/dev/null 2>&1 || [ -z "${TMUX:-}" ]; then
  exit 0
fi

state="${1:-}"
pane="${2:-${TMUX_PANE:-}}"

if [ -z "$state" ]; then
  usage
  exit 2
fi

if ! valid_pi_agent_state "$state"; then
  usage
  exit 2
fi

# The Pi extension should only report from tmux panes. Without a pane target,
# there is no reliable place to attach status.
if [ -z "$pane" ]; then
  exit 0
fi

pane_id="$(sanitize_id "$pane")"
if [ -z "$pane_id" ]; then
  exit 0
fi

state_key="TMUX_PI_AGENT_PANE_${pane_id}_STATE"
updated_key="TMUX_PI_AGENT_PANE_${pane_id}_UPDATED"
window_key="TMUX_PI_AGENT_PANE_${pane_id}_WINDOW"
session_key="TMUX_PI_AGENT_PANE_${pane_id}_SESSION"

stored_window="$(tmux_get_env "$window_key")"
stored_session="$(tmux_get_env "$session_key")"
window_id="$stored_window"
session_id="$stored_session"

if pane_exists "$pane"; then
  pane_info="$(tmux display-message -p -t "$pane" '#{window_id} #{session_id}' 2>/dev/null || true)"
  if [ -n "$pane_info" ]; then
    # shellcheck disable=SC2086
    set -- $pane_info
    window_id="${1:-$window_id}"
    session_id="${2:-$session_id}"
  fi
elif [ "$state" != "off" ]; then
  # Do not resurrect stale pane state.
  exit 0
fi

if [ "$state" = "off" ]; then
  tmux_unset_env "$state_key"
  tmux_unset_env "$updated_key"
  tmux_unset_env "$window_key"
  tmux_unset_env "$session_key"
else
  tmux_set_env "$state_key" "$state"
  tmux_set_env "$updated_key" "$(date +%s)"
  [ -n "$window_id" ] && tmux_set_env "$window_key" "$window_id"
  [ -n "$session_id" ] && tmux_set_env "$session_key" "$session_id"
fi

if [ -n "$window_id" ]; then
  "$CURRENT_DIR/recompute.sh" window "$window_id" >/dev/null 2>&1 || true
fi
if [ -n "$session_id" ]; then
  "$CURRENT_DIR/recompute.sh" session "$session_id" >/dev/null 2>&1 || true
fi

# Force tmux to redraw status formats without requiring an interval tick.
tmux refresh-client -S >/dev/null 2>&1 || tmux refresh-client >/dev/null 2>&1 || true
