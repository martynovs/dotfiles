import { homedir } from "node:os";
import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";

const home = homedir();
const muted = "163;171;181";
const dim = "138;148;158";
const bright = "214;220;239";
const green = "130;187;151";
const yellow = "218;174;49";
const red = "233;139;139";
const blue = "130;176;225";
const color = (rgb: string, text: string, bold = false) =>
  `\x1b[${bold ? "1;" : ""}38;2;${rgb}m${text}\x1b[0m`;
const clean = (text: string) => text.replace(/[\x00-\x1f\x7f-\x9f]/g, " ");
const separator = color(muted, " | ");

async function gitSummary(pi: ExtensionAPI, cwd: string) {
  const options = { cwd, timeout: 1_500 };
  const status = await pi.exec("git", ["--no-optional-locks", "status", "--porcelain=v1", "--branch", "-z"], options);
  if (status.code !== 0) return "";
  const gitDir = await pi.exec("git", ["rev-parse", "--git-dir"], options);
  const icon = gitDir.stdout.includes("/worktrees/") ? "⎇" : "";
  const rows = status.stdout.split("\0");
  const head = rows[0].slice(3);
  const initial = /^(?:No commits yet on |Initial commit on )/;
  const branch = head.replace(initial, "").split("...")[0];
  let staged = 0, modified = 0, deleted = 0, untracked = 0;
  for (let i = 1; i < rows.length - 1; i++) {
    const [index, worktree] = rows[i];
    if (index === "?") { untracked++; continue; }
    if (index !== " ") staged++;
    if (worktree === "D") deleted++;
    else if (worktree !== " ") modified++;
    if (index === "R" || index === "C" || worktree === "R" || worktree === "C") i++;
  }
  const files = [
    staged && color(green, `+${staged}`), modified && color(yellow, `~${modified}`),
    deleted && color(red, `-${deleted}`), untracked && color(blue, `?${untracked}`),
  ].filter(Boolean).join(" ");
  let added = 0, removed = 0;
  if (staged || modified || deleted) {
    const base = initial.test(head) ? "--cached" : "HEAD";
    const diff = await pi.exec("git", ["diff", "--no-ext-diff", "--no-textconv", "--numstat", "-z", base, "--"], options);
    if (diff.code === 0) {
      const entries = diff.stdout.split("\0");
      for (let i = 0; i < entries.length - 1; i++) {
        const match = /^(\d+|-)\t(\d+|-)\t/.exec(entries[i]);
        if (!match) continue;
        added += Number(match[1]) || 0;
        removed += Number(match[2]) || 0;
        // In -z numstat, a rename has an empty pathname followed by two NUL fields.
        if (match[0].length === entries[i].length) i += 2;
      }
    }
  }
  const lines = [added && color(green, `+${added}`), removed && color(red, `-${removed}`)].filter(Boolean).join(" ");
  const changes = [files, lines].filter(Boolean).join(color(muted, " : "));
  return `${color(green, icon)} ${color(muted, clean(branch))}${changes ? ` ${changes}` : ""}`;
}

export default function statusline(pi: ExtensionAPI) {
  let clearTimer: (() => void) | undefined;
  let generation = 0;

  function stop() {
    generation++;
    clearTimer?.();
    clearTimer = undefined;
  }

  function start(ctx: ExtensionContext) {
    stop();
    if (ctx.mode !== "tui" || !ctx.hasUI) return;
    const current = generation;
    let last = "", git = "", gitCwd = "", nextGit = 0;
    const clock = new Intl.DateTimeFormat(undefined, { hour: "2-digit", minute: "2-digit", hourCycle: "h23" });

    function paint() {
      const cwd = ctx.cwd;
      const path = cwd === home || cwd.startsWith(`${home}/`) ? `~${cwd.slice(home.length)}` : cwd;
      const label = ctx.model?.name ?? ctx.model?.id ?? "No model";
      const effort = ctx.model?.thinking ? pi.getThinkingLevel() : undefined;
      const pct = Math.round(ctx.getContextUsage()?.percent ?? 0);
      const meter = color(pct >= 85 ? red : pct >= 70 ? yellow : bright, `${pct}%`, true);
      const model = `${color(muted, clean(label + (effort ? `:${effort}` : "")))} ${meter}`;
      const row = [model, color(dim, clean(path)), gitCwd === cwd ? git : "", color(bright, clock.format(new Date()), true)]
        .filter(Boolean).join(separator);
      if (row !== last) {
        last = row;
        ctx.ui.setStatus("dotfiles-statusline", row);
      }
    }

    async function tick() {
      paint();
      const cwd = ctx.cwd;
      if (Date.now() < nextGit) return;
      nextGit = Date.now() + 15_000;
      const summary = await gitSummary(pi, cwd);
      if (current !== generation || ctx.cwd !== cwd) return;
      gitCwd = cwd;
      git = summary;
      paint();
    }

    const timer = ctx.setInterval(tick, 1_000);
    clearTimer = () => ctx.clearTimer(timer);
    return tick();
  }

  pi.on("session_start", (_event, ctx) => start(ctx));
  pi.on("session_switch", (_event, ctx) => start(ctx));
  pi.on("session_shutdown", stop);
}
