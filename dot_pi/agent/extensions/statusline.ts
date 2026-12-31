import { homedir } from "node:os";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";

export default function (pi: ExtensionAPI) {
  pi.on("session_start", (_event, ctx) => {
    if (ctx.mode !== "tui") return;
    ctx.ui.setStatus("clock", undefined);
    ctx.ui.setFooter((tui, theme, footerData) => {
      let gitIcon = "";
      let changed = 0, added = 0, removed = 0;
      let disposed = false, refreshing = false;
      const controller = new AbortController();
      const unsubscribe = footerData.onBranchChange(() => tui.requestRender());
      const refreshGit = async () => {
        if (disposed || refreshing) return;
        refreshing = true;
        try {
          const options = { cwd: ctx.cwd, timeout: 4000, signal: controller.signal };
          const [status, diff, gitDir] = await Promise.all([
            pi.exec("git", ["status", "--porcelain", "--untracked-files=normal"], options),
            pi.exec("git", ["diff", "--numstat", "HEAD", "--"], options),
            pi.exec("git", ["rev-parse", "--git-dir"], options),
          ]);
          if (disposed) return;
          gitIcon = gitDir.stdout.includes("/worktrees/") ? "⎇" : "";
          changed = status.code === 0 ? status.stdout.trimEnd().split("\n").filter(Boolean).length : 0;
          added = 0;
          removed = 0;
          if (diff.code === 0) {
            for (const line of diff.stdout.split("\n")) {
              const [plus, minus] = line.split("\t");
              added += Number.parseInt(plus, 10) || 0;
              removed += Number.parseInt(minus, 10) || 0;
            }
          }
          tui.requestRender();
        } catch {
          // Git may be unavailable, or the session may be shutting down.
        } finally {
          refreshing = false;
        }
      };
      void refreshGit();
      const gitTimer = setInterval(() => void refreshGit(), 5000);
      let minute = "";
      const clockTimer = setInterval(() => {
        const next = new Date().toTimeString().slice(0, 5);
        if (next !== minute) {
          minute = next;
          tui.requestRender();
        }
      }, 1000);
      gitTimer.unref();
      clockTimer.unref();

      return {
        dispose() {
          disposed = true;
          controller.abort();
          clearInterval(gitTimer);
          clearInterval(clockTimer);
          unsubscribe();
        },
        invalidate() {},
        render(width: number): string[] {
          const sep = theme.fg("muted", " | ");
          const model = ctx.model?.name || ctx.model?.id || "no-model";
          const thinking = pi.getThinkingLevel();
          const usage = ctx.getContextUsage()?.percent;
          const percent = usage == null ? "?%" : `${Math.round(usage)}%`;
          const home = homedir();
          const cwd = ctx.cwd === home ? "~" : ctx.cwd.startsWith(home + "/") ? "~" + ctx.cwd.slice(home.length) : ctx.cwd;
          const parts = [
            theme.fg("muted", `${model}${thinking === "off" ? "" : ":" + thinking}`)
              + " " + theme.bold(percent),
            theme.fg("dim", cwd),
          ];
          const branch = footerData.getGitBranch();
          if (branch) {
            const git = [theme.fg("success", gitIcon) + " " + theme.fg("muted", branch)];
            const lines = [
              added ? theme.fg("success", `+${added}`) : "",
              removed ? theme.fg("error", `-${removed}`) : "",
            ].filter(Boolean);
            if (changed) git.push(theme.fg("warning", `~${changed}`));
            if (changed && lines.length) git.push(theme.fg("muted", ":"));
            parts.push([...git, ...lines].join(" "));
          }
          const statuses = [...footerData.getExtensionStatuses().values()].filter(Boolean);
          if (statuses.length) parts.push(statuses.join(" "));
          const time = theme.bold(new Date().toTimeString().slice(0, 5));
          const suffix = sep + time;
          const available = Math.max(0, width - 1);
          if (available <= visibleWidth(suffix)) return [truncateToWidth(" " + time, width)];
          return [" " + truncateToWidth(parts.join(sep), available - visibleWidth(suffix)) + suffix];
        },
      };
    });
  });
}
