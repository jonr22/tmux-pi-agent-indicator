#!/usr/bin/env bash
# tmux-pi-agent-indicator
#
# Standalone tmux plugin that stores Pi agent lifecycle state per pane and
# exposes synchronous tmux user options for window/session formats.

CURRENT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/helpers.sh
. "$CURRENT_DIR/scripts/helpers.sh"

register_hook_once() {
  local hook_type="$1"
  local command="$2"
  local match="${3:-$CURRENT_DIR}"
  local existing_hooks line existing_name

  existing_hooks="$(tmux show-hooks -g "$hook_type" 2>/dev/null || true)"
  while IFS= read -r line; do
    [ -n "$line" ] || continue
    existing_name="${line%% *}"
    tmux set-hook -gu "$existing_name" 2>/dev/null || true
  done <<EOF
$(printf '%s\n' "$existing_hooks" | grep -F "$match" || true)
EOF

  tmux set-hook -a -g "$hook_type" "$command" 2>/dev/null || true
}

set_defaults() {
  set_default_tmux_option '@pi_agent_icon_running' '●'
  set_default_tmux_option '@pi_agent_icon_waiting' '…'
  set_default_tmux_option '@pi_agent_icon_done' '✓'
  set_default_tmux_option '@pi_agent_icon_idle' '○'

  set_default_tmux_option '@pi_agent_text_running' 'running'
  set_default_tmux_option '@pi_agent_text_waiting' 'waiting'
  set_default_tmux_option '@pi_agent_text_done' 'done'
  set_default_tmux_option '@pi_agent_text_idle' 'idle'

  set_default_tmux_option '@pi_agent_state_priority' 'waiting,done,running,idle'
  set_default_tmux_option '@pi_agent_show_idle' 'off'
}

register_hooks() {
  local clear_pane_command recompute_all_command

  clear_pane_command="run-shell \"$CURRENT_DIR/scripts/clear.sh pane '#{pane_id}' '#{window_id}' '#{session_id}'\""
  recompute_all_command="run-shell \"$CURRENT_DIR/scripts/recompute.sh all\""

  register_hook_once 'pane-exited' "$clear_pane_command"
  register_hook_once 'pane-died' "$clear_pane_command"
  register_hook_once 'after-kill-pane' "$recompute_all_command"
  register_hook_once 'after-kill-window' "$recompute_all_command"
  register_hook_once 'after-new-window' "$recompute_all_command"
  register_hook_once 'after-split-window' "$recompute_all_command"
  register_hook_once 'client-session-changed' "$recompute_all_command"
  register_hook_once 'session-window-changed' "$recompute_all_command"
  register_hook_once 'window-layout-changed' "$recompute_all_command"
}

main() {
  tmux set-environment -g TMUX_PI_AGENT_INDICATOR_DIR "$CURRENT_DIR"
  tmux set-environment -g PI_TMUX_AGENT_STATE_SCRIPT "$CURRENT_DIR/scripts/state.sh"

  set_defaults
  register_hooks
  tmux run-shell -b "$CURRENT_DIR/scripts/recompute.sh all" 2>/dev/null || true
}

main
