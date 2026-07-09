#!/usr/bin/env bash
# Recompute per-window and per-session Pi agent status options.

set -euo pipefail

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=helpers.sh
. "$CURRENT_DIR/helpers.sh"

usage() {
  cat <<'EOF' >&2
Usage: recompute.sh [all|window <window_id>|session <session_id>]
EOF
}

if ! command -v tmux >/dev/null 2>&1; then
  exit 0
fi

unset_pane_env_by_id() {
  local pane_id="$1"
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_STATE"
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_UPDATED"
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_WINDOW"
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_SESSION"
}

cleanup_stale_panes() {
  local line key pane_id pane
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    key="${line%%=*}"
    case "$key" in
      TMUX_PI_AGENT_PANE_*_STATE)
        pane_id="${key#TMUX_PI_AGENT_PANE_}"
        pane_id="${pane_id%_STATE}"
        pane="${pane_id}"
        case "$pane" in
          %*) ;;
          *) pane="%$pane" ;;
        esac
        if ! pane_exists "$pane"; then
          unset_pane_env_by_id "$pane_id"
        fi
        ;;
    esac
  done <<EOF
$(tmux show-environment -g 2>/dev/null || true)
EOF
}

aggregate_from_panes() {
  local pane state key states priority
  states=''
  while IFS= read -r pane; do
    [ -n "$pane" ] || continue
    key="$(pane_state_key "$pane")"
    state="$(tmux_get_env "$key")"
    case "$state" in
      running|waiting|done|idle)
        if state_is_visible "$state"; then
          states="$states $state"
        fi
        ;;
    esac
  done

  [ -n "$states" ] || return 0

  for priority in $(normalize_priority); do
    case " $states " in
      *" $priority "*)
        printf '%s' "$priority"
        return 0
        ;;
    esac
  done
}

set_window_status_options() {
  local target="$1"
  local state="${2:-}"
  local icon='' text=''

  window_exists "$target" || return 0

  if [ -n "$state" ]; then
    icon="$(state_icon "$state")"
    text="$(state_text "$state")"
  fi

  tmux set-window-option -q -t "$target" @pi_agent_status "$state" || true
  tmux set-window-option -q -t "$target" @pi_agent_status_icon "$icon" || true
  tmux set-window-option -q -t "$target" @pi_agent_status_text "$text" || true
  tmux set-window-option -q -t "$target" @pi_agent_window_status "$state" || true
  tmux set-window-option -q -t "$target" @pi_agent_window_status_icon "$icon" || true
  tmux set-window-option -q -t "$target" @pi_agent_window_status_text "$text" || true
}

set_session_status_options() {
  local target="$1"
  local state="${2:-}"
  local icon='' text=''

  session_exists "$target" || return 0

  if [ -n "$state" ]; then
    icon="$(state_icon "$state")"
    text="$(state_text "$state")"
  fi

  tmux set-option -q -t "$target" @pi_agent_status "$state" || true
  tmux set-option -q -t "$target" @pi_agent_status_icon "$icon" || true
  tmux set-option -q -t "$target" @pi_agent_status_text "$text" || true
  tmux set-option -q -t "$target" @pi_agent_session_status "$state" || true
  tmux set-option -q -t "$target" @pi_agent_session_status_icon "$icon" || true
  tmux set-option -q -t "$target" @pi_agent_session_status_text "$text" || true
}

recompute_window() {
  local window_id="$1"
  local state
  window_exists "$window_id" || return 0
  state="$(tmux list-panes -t "$window_id" -F '#{pane_id}' 2>/dev/null | aggregate_from_panes)"
  set_window_status_options "$window_id" "$state"
}

recompute_session() {
  local session_id="$1"
  local state
  session_exists "$session_id" || return 0
  state="$(tmux list-panes -s -t "$session_id" -F '#{pane_id}' 2>/dev/null | aggregate_from_panes)"
  set_session_status_options "$session_id" "$state"
}

recompute_all() {
  local id
  while IFS= read -r id; do
    [ -n "$id" ] && recompute_window "$id"
  done <<EOF
$(tmux list-windows -a -F '#{window_id}' 2>/dev/null || true)
EOF

  while IFS= read -r id; do
    [ -n "$id" ] && recompute_session "$id"
  done <<EOF
$(tmux list-sessions -F '#{session_id}' 2>/dev/null || true)
EOF
}

mode="${1:-all}"
cleanup_stale_panes

case "$mode" in
  all)
    recompute_all
    ;;
  window)
    [ -n "${2:-}" ] || { usage; exit 2; }
    recompute_window "$2"
    ;;
  session)
    [ -n "${2:-}" ] || { usage; exit 2; }
    recompute_session "$2"
    ;;
  *)
    usage
    exit 2
    ;;
esac
