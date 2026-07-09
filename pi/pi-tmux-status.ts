import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";
import { spawn } from "node:child_process";

const VALID_STATES = new Set(["running", "waiting", "done", "idle", "off"]);
const VALID_AGENT_END_STATES = new Set(["waiting", "done", "idle"]);

function expandHome(path: string): string {
  if (path === "~") return homedir();
  if (path.startsWith("~/")) return join(homedir(), path.slice(2));
  return path;
}

function resolveStateScript(): string | undefined {
  const configured = process.env.PI_TMUX_AGENT_STATE_SCRIPT;
  const candidates = [
    configured ? expandHome(configured) : undefined,
    join(homedir(), ".tmux", "plugins", "tmux-pi-agent-indicator", "scripts", "state.sh"),
  ].filter((candidate): candidate is string => Boolean(candidate));

  return candidates.find((candidate) => existsSync(candidate));
}

function reportState(state: string): void {
  if (!VALID_STATES.has(state)) return;
  if (!process.env.TMUX || !process.env.TMUX_PANE) return;

  const script = resolveStateScript();
  if (!script) return;

  try {
    const child = spawn("bash", [script, state, process.env.TMUX_PANE], {
      detached: true,
      env: process.env,
      stdio: "ignore",
    });
    child.unref();
  } catch {
    // Status reporting should never interfere with the Pi session.
  }
}

function agentEndState(): string {
  const configured = process.env.PI_TMUX_AGENT_END_STATE ?? "done";
  return VALID_AGENT_END_STATES.has(configured) ? configured : "done";
}

export default function piTmuxStatus(pi: ExtensionAPI) {
  pi.on("session_start", async () => {
    reportState("idle");
  });

  pi.on("agent_start", async () => {
    reportState("running");
  });

  pi.on("agent_end", async () => {
    reportState(agentEndState());
  });

  pi.on("session_shutdown", async () => {
    reportState("off");
  });
}
