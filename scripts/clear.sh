#!/usr/bin/env bash
# Clear Pi agent indicator state.

set -euo pipefail

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=helpers.sh
. "$CURRENT_DIR/helpers.sh"

usage() {
  cat <<'EOF' >&2
Usage:
  clear.sh pane [pane_id] [window_id] [session_id]
  clear.sh window <window_id>
  clear.sh session <session_id>
  clear.sh all
EOF
}

if ! command -v tmux >/dev/null 2>&1; then
  exit 0
fi

unset_pane_env() {
  local pane="$1"
  local pane_id
  pane_id="$(sanitize_id "$pane")"
  [ -n "$pane_id" ] || return 0
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_STATE"
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_UPDATED"
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_WINDOW"
  tmux_unset_env "TMUX_PI_AGENT_PANE_${pane_id}_SESSION"
}

clear_window_options() {
  local target="$1"
  window_exists "$target" || return 0
  tmux set-window-option -q -t "$target" @pi_agent_status '' || true
  tmux set-window-option -q -t "$target" @pi_agent_status_icon '' || true
  tmux set-window-option -q -t "$target" @pi_agent_status_text '' || true
  tmux set-window-option -q -t "$target" @pi_agent_window_status '' || true
  tmux set-window-option -q -t "$target" @pi_agent_window_status_icon '' || true
  tmux set-window-option -q -t "$target" @pi_agent_window_status_text '' || true
}

clear_session_options() {
  local target="$1"
  session_exists "$target" || return 0
  tmux set-option -q -t "$target" @pi_agent_status '' || true
  tmux set-option -q -t "$target" @pi_agent_status_icon '' || true
  tmux set-option -q -t "$target" @pi_agent_status_text '' || true
  tmux set-option -q -t "$target" @pi_agent_session_status '' || true
  tmux set-option -q -t "$target" @pi_agent_session_status_icon '' || true
  tmux set-option -q -t "$target" @pi_agent_session_status_text '' || true
}

clear_pane() {
  local pane="${1:-${TMUX_PANE:-}}"
  local window_id="${2:-}"
  local session_id="${3:-}"
  local pane_id stored_window stored_session pane_info

  [ -n "$pane" ] || return 0
  pane_id="$(sanitize_id "$pane")"
  [ -n "$pane_id" ] || return 0

  stored_window="$(tmux_get_env "TMUX_PI_AGENT_PANE_${pane_id}_WINDOW")"
  stored_session="$(tmux_get_env "TMUX_PI_AGENT_PANE_${pane_id}_SESSION")"
  [ -n "$window_id" ] || window_id="$stored_window"
  [ -n "$session_id" ] || session_id="$stored_session"

  if pane_exists "$pane"; then
    pane_info="$(tmux display-message -p -t "$pane" '#{window_id} #{session_id}' 2>/dev/null || true)"
    if [ -n "$pane_info" ]; then
      # shellcheck disable=SC2086
      set -- $pane_info
      [ -n "$window_id" ] || window_id="${1:-}"
      [ -n "$session_id" ] || session_id="${2:-}"
    fi
  fi

  unset_pane_env "$pane"

  if [ -n "$window_id" ]; then
    "$CURRENT_DIR/recompute.sh" window "$window_id" >/dev/null 2>&1 || clear_window_options "$window_id"
  fi
  if [ -n "$session_id" ]; then
    "$CURRENT_DIR/recompute.sh" session "$session_id" >/dev/null 2>&1 || clear_session_options "$session_id"
  fi
}

clear_window() {
  local window_id="$1"
  local line key pane_id stored_window pane session_id
  [ -n "$window_id" ] || return 0
  session_id="$(tmux display-message -p -t "$window_id" '#{session_id}' 2>/dev/null || true)"

  while IFS= read -r line; do
    key="${line%%=*}"
    case "$key" in
      TMUX_PI_AGENT_PANE_*_STATE)
        pane_id="${key#TMUX_PI_AGENT_PANE_}"
        pane_id="${pane_id%_STATE}"
        stored_window="$(tmux_get_env "TMUX_PI_AGENT_PANE_${pane_id}_WINDOW")"
        pane="%$pane_id"
        if [ "$stored_window" = "$window_id" ] || { pane_exists "$pane" && [ "$(tmux display-message -p -t "$pane" '#{window_id}' 2>/dev/null || true)" = "$window_id" ]; }; then
          unset_pane_env "$pane_id"
        fi
        ;;
    esac
  done <<EOF
$(tmux show-environment -g 2>/dev/null || true)
EOF

  clear_window_options "$window_id"
  [ -n "$session_id" ] && "$CURRENT_DIR/recompute.sh" session "$session_id" >/dev/null 2>&1 || true
}

clear_session() {
  local session_id="$1"
  local line key pane_id stored_session pane window_id
  [ -n "$session_id" ] || return 0

  while IFS= read -r line; do
    key="${line%%=*}"
    case "$key" in
      TMUX_PI_AGENT_PANE_*_STATE)
        pane_id="${key#TMUX_PI_AGENT_PANE_}"
        pane_id="${pane_id%_STATE}"
        stored_session="$(tmux_get_env "TMUX_PI_AGENT_PANE_${pane_id}_SESSION")"
        pane="%$pane_id"
        if [ "$stored_session" = "$session_id" ] || { pane_exists "$pane" && [ "$(tmux display-message -p -t "$pane" '#{session_id}' 2>/dev/null || true)" = "$session_id" ]; }; then
          unset_pane_env "$pane_id"
        fi
        ;;
    esac
  done <<EOF
$(tmux show-environment -g 2>/dev/null || true)
EOF

  clear_session_options "$session_id"
  while IFS= read -r pane; do
    [ -n "$pane" ] || continue
    window_id="$(tmux display-message -p -t "$pane" '#{window_id}' 2>/dev/null || true)"
    [ -n "$window_id" ] && clear_window_options "$window_id"
  done <<EOF
$(tmux list-panes -s -t "$session_id" -F '#{pane_id}' 2>/dev/null || true)
EOF
}

clear_all() {
  local line key id
  while IFS= read -r line; do
    key="${line%%=*}"
    case "$key" in
      TMUX_PI_AGENT_PANE_*_STATE)
        id="${key#TMUX_PI_AGENT_PANE_}"
        id="${id%_STATE}"
        tmux_unset_env "TMUX_PI_AGENT_PANE_${id}_STATE"
        tmux_unset_env "TMUX_PI_AGENT_PANE_${id}_UPDATED"
        tmux_unset_env "TMUX_PI_AGENT_PANE_${id}_WINDOW"
        tmux_unset_env "TMUX_PI_AGENT_PANE_${id}_SESSION"
        ;;
    esac
  done <<EOF
$(tmux show-environment -g 2>/dev/null || true)
EOF

  while IFS= read -r id; do
    [ -n "$id" ] && clear_window_options "$id"
  done <<EOF
$(tmux list-windows -a -F '#{window_id}' 2>/dev/null || true)
EOF

  while IFS= read -r id; do
    [ -n "$id" ] && clear_session_options "$id"
  done <<EOF
$(tmux list-sessions -F '#{session_id}' 2>/dev/null || true)
EOF
}

mode="${1:-}"
case "$mode" in
  pane)
    clear_pane "${2:-}" "${3:-}" "${4:-}"
    ;;
  window)
    [ -n "${2:-}" ] || { usage; exit 2; }
    clear_window "$2"
    ;;
  session)
    [ -n "${2:-}" ] || { usage; exit 2; }
    clear_session "$2"
    ;;
  all)
    clear_all
    ;;
  *)
    usage
    exit 2
    ;;
esac

tmux refresh-client -S >/dev/null 2>&1 || tmux refresh-client >/dev/null 2>&1 || true
