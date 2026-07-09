# tmux-pi-agent-indicator

A standalone tmux plugin that exposes Pi agent status as synchronous tmux format variables. It tracks Pi lifecycle state per pane, aggregates that state up to the containing window and session, and makes it usable in places like window names, Catppuccin window text, and `tmux-fzf` session selectors.

## States

| State | Meaning | Default icon |
| --- | --- | --- |
| `running` | Pi is actively processing an agent turn | `●` |
| `waiting` | Pi is waiting for user input / attention | `…` |
| `done` | Pi finished the last agent turn | `✓` |
| `idle` | Pi is open but not in another visible state | `○` |

Pi does not currently emit a distinct “waiting for input” event, so the extension maps lifecycle events as follows by default:

- `session_start` → `idle`
- `agent_start` → `running`
- `agent_end` → `done`
- `session_shutdown` → `off`

Set `PI_TMUX_AGENT_END_STATE=waiting` if you prefer Pi to show `waiting` after each completed turn.

## Installation

### TPM

```tmux
set -g @plugin 'yourname/tmux-pi-agent-indicator'
```

Then reload tmux and install TPM plugins.

### Manual / local checkout

Clone or copy this directory and load it from tmux:

```tmux
run-shell ~/.tmux/plugins/tmux-pi-agent-indicator/pi_agent_indicator.tmux
```

The plugin sets these tmux global environment variables for newly created panes:

- `TMUX_PI_AGENT_INDICATOR_DIR`
- `PI_TMUX_AGENT_STATE_SCRIPT`

Load the plugin before starting Pi panes so Pi inherits `PI_TMUX_AGENT_STATE_SCRIPT`.

## Pi extension setup

Copy or symlink the included extension into Pi’s extension directory:

```bash
mkdir -p ~/.pi/agent/extensions
ln -sf ~/.tmux/plugins/tmux-pi-agent-indicator/pi/pi-tmux-status.ts \
  ~/.pi/agent/extensions/pi-tmux-status.ts
```

Then restart Pi, or run `/reload` inside Pi.

If your plugin is not installed at `~/.tmux/plugins/tmux-pi-agent-indicator`, ensure tmux loads the plugin first so panes inherit `PI_TMUX_AGENT_STATE_SCRIPT`, or export it manually:

```bash
export PI_TMUX_AGENT_STATE_SCRIPT=/path/to/tmux-pi-agent-indicator/scripts/state.sh
```

Optional behavior:

```bash
# Show waiting after each completed agent turn instead of done.
export PI_TMUX_AGENT_END_STATE=waiting
```

## Exposed tmux variables

Window-scoped variables:

- `#{@pi_agent_window_status}`
- `#{@pi_agent_window_status_icon}`
- `#{@pi_agent_window_status_text}`

Session-scoped variables:

- `#{@pi_agent_session_status}`
- `#{@pi_agent_session_status_icon}`
- `#{@pi_agent_session_status_text}`

Context-sensitive aliases are also set on both windows and sessions:

- `#{@pi_agent_status}`
- `#{@pi_agent_status_icon}`
- `#{@pi_agent_status_text}`

The values are regular tmux user options, not `#(...)` shell commands, so they work reliably in `tmux list-sessions -F` and first-render session selectors.

## Configuration

Set these before loading the plugin:

```tmux
set -g @pi_agent_icon_running '●'
set -g @pi_agent_icon_waiting '…'
set -g @pi_agent_icon_done '✓'
set -g @pi_agent_icon_idle '○'

set -g @pi_agent_text_running 'running'
set -g @pi_agent_text_waiting 'waiting'
set -g @pi_agent_text_done 'done'
set -g @pi_agent_text_idle 'idle'

# Aggregation priority when multiple Pi panes exist below a window/session.
set -g @pi_agent_state_priority 'waiting,done,running,idle'

# Hide idle by default. Set to on/true/yes/1 to show idle panes.
set -g @pi_agent_show_idle 'off'
```

## Window status examples

Generic tmux window formats:

```tmux
set -g window-status-format '#{@pi_agent_window_status_icon} #W'
set -g window-status-current-format '#{@pi_agent_window_status_icon} #W'
```

Catppuccin example, configured before Catppuccin loads:

```tmux
set -g @catppuccin_window_text '#{@pi_agent_window_status_icon} #T'
set -g @catppuccin_window_current_text '#{@pi_agent_window_status_icon} #T'
```

## tmux-fzf session selector example

```bash
export TMUX_FZF_SESSION_FORMAT='#{@pi_agent_session_status_icon} #{session_name} (#{session_windows} windows)'
```

You can also use the text variable:

```bash
export TMUX_FZF_SESSION_FORMAT='#{@pi_agent_session_status_text} #{session_name}'
```

## Testing

Run the integration test suite from the plugin root:

```bash
./tests/test.sh
```

## Manual state testing

From inside a tmux pane:

```bash
~/.tmux/plugins/tmux-pi-agent-indicator/scripts/state.sh running
~/.tmux/plugins/tmux-pi-agent-indicator/scripts/state.sh waiting
~/.tmux/plugins/tmux-pi-agent-indicator/scripts/state.sh done
~/.tmux/plugins/tmux-pi-agent-indicator/scripts/state.sh off
```

Clear stale state:

```bash
~/.tmux/plugins/tmux-pi-agent-indicator/scripts/clear.sh pane "$TMUX_PANE"
~/.tmux/plugins/tmux-pi-agent-indicator/scripts/clear.sh all
```

## License

MIT. See [LICENSE.md](LICENSE.md).
