#!/usr/bin/env bash
# Shared helpers for tmux-pi-agent-indicator.

# get_tmux_option <option-name> <default>
# Echoes the global tmux option value, or the default when unset/empty.
get_tmux_option() {
  local value
  value="$(tmux show-option -gqv "$1" 2>/dev/null || true)"
  if [ -n "$value" ]; then
    printf '%s' "$value"
  else
    printf '%s' "$2"
  fi
}

# tmux_option_is_set <option-name>
tmux_option_is_set() {
  local raw
  raw="$(tmux show-option -gq "$1" 2>/dev/null || true)"
  [ -n "$raw" ]
}

# set_default_tmux_option <option-name> <default>
# Sets a global tmux option only when the option is unset. Empty user values are preserved.
set_default_tmux_option() {
  if ! tmux_option_is_set "$1"; then
    tmux set-option -gq "$1" "$2"
  fi
}

is_enabled() {
  case "${1:-}" in
    1|on|true|yes|enabled) return 0 ;;
    *) return 1 ;;
  esac
}

valid_pi_agent_state() {
  case "${1:-}" in
    running|waiting|done|idle|off) return 0 ;;
    *) return 1 ;;
  esac
}

sanitize_id() {
  printf '%s' "$1" | tr -cd '[:alnum:]_'
}

tmux_get_env() {
  tmux show-environment -g "$1" 2>/dev/null | sed 's/^[^=]*=//' || true
}

tmux_set_env() {
  tmux set-environment -g "$1" "$2"
}

tmux_unset_env() {
  tmux set-environment -gu "$1" 2>/dev/null || true
}

pane_state_key() {
  printf 'TMUX_PI_AGENT_PANE_%s_STATE' "$(sanitize_id "$1")"
}

pane_updated_key() {
  printf 'TMUX_PI_AGENT_PANE_%s_UPDATED' "$(sanitize_id "$1")"
}

pane_window_key() {
  printf 'TMUX_PI_AGENT_PANE_%s_WINDOW' "$(sanitize_id "$1")"
}

pane_session_key() {
  printf 'TMUX_PI_AGENT_PANE_%s_SESSION' "$(sanitize_id "$1")"
}

state_icon() {
  case "$1" in
    running) get_tmux_option '@pi_agent_icon_running' '●' ;;
    waiting) get_tmux_option '@pi_agent_icon_waiting' '…' ;;
    done) get_tmux_option '@pi_agent_icon_done' '✓' ;;
    idle) get_tmux_option '@pi_agent_icon_idle' '○' ;;
    *) printf '' ;;
  esac
}

state_text() {
  case "$1" in
    running) get_tmux_option '@pi_agent_text_running' 'running' ;;
    waiting) get_tmux_option '@pi_agent_text_waiting' 'waiting' ;;
    done) get_tmux_option '@pi_agent_text_done' 'done' ;;
    idle) get_tmux_option '@pi_agent_text_idle' 'idle' ;;
    *) printf '' ;;
  esac
}

state_is_visible() {
  case "$1" in
    running|waiting|done) return 0 ;;
    idle)
      is_enabled "$(get_tmux_option '@pi_agent_show_idle' 'off')"
      return $?
      ;;
    *) return 1 ;;
  esac
}

pane_exists() {
  [ -n "${1:-}" ] || return 1
  tmux display-message -p -t "$1" '#{pane_id}' >/dev/null 2>&1
}

window_exists() {
  [ -n "${1:-}" ] || return 1
  tmux display-message -p -t "$1" '#{window_id}' >/dev/null 2>&1
}

session_exists() {
  [ -n "${1:-}" ] || return 1
  tmux has-session -t "$1" >/dev/null 2>&1
}

normalize_priority() {
  local raw item out
  raw="$(get_tmux_option '@pi_agent_state_priority' 'waiting,done,running,idle')"
  raw="$(printf '%s' "$raw" | tr ',' ' ')"
  out=''
  for item in $raw; do
    case "$item" in
      running|waiting|done|idle)
        out="$out $item"
        ;;
    esac
  done
  if [ -n "$out" ]; then
    printf '%s' "$out"
  else
    printf '%s' ' waiting done running idle'
  fi
}
