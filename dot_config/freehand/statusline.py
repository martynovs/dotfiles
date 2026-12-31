"""Claude/Pi-style terminal footer for `fh`; plain `freehand` is unchanged."""

import os
import subprocess
import sys
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime
from importlib.metadata import version
from pathlib import Path


TESTED_VERSION = "0.1.5"
GIT_REFRESH = 5
NO_GIT = ("", "", 0, 0, 0)


def git(cwd, *args):
    try:
        return subprocess.run(
            ["git", "--no-optional-locks", *args], cwd=cwd, capture_output=True,
            encoding="utf-8", errors="replace", timeout=2, check=True,
        ).stdout
    except (OSError, subprocess.SubprocessError):
        return ""


def git_status(cwd):
    branch = oid = ""
    changed = added = removed = 0
    items = iter(git(cwd, "status", "--porcelain=v2", "--branch", "-z").split("\0"))
    for item in items:
        if item.startswith("# branch.head "):
            branch = item.removeprefix("# branch.head ")
        elif item.startswith("# branch.oid "):
            oid = item.removeprefix("# branch.oid ")
        elif item.startswith(("1 ", "2 ", "u ", "? ")):
            changed += 1
            if item.startswith("2 "):
                next(items, None)  # Original path of a rename/copy.
    if branch == "(detached)":
        branch = oid[:7]
    if branch:
        icon = "⎇" if "/worktrees/" in git(cwd, "rev-parse", "--git-dir") else ""
        base = ["--cached"] if oid == "(initial)" else ["HEAD"]
        items = iter(git(cwd, "diff", "--numstat", "-z", *base, "--").split("\0"))
        for item in items:
            fields = item.split("\t", 2)
            if len(fields) == 3 and fields[0].isdigit() and fields[1].isdigit():
                added += int(fields[0])
                removed += int(fields[1])
            if len(fields) == 3 and not fields[2]:
                next(items, None)  # Old and new paths of a rename/copy.
                next(items, None)
        return icon, branch, changed, added, removed
    return NO_GIT


def printable(text):
    return "".join(ch if ch.isprintable() else "?" for ch in str(text))


def install_footer(worker):
    from freehand.tui import InputArea, InputMode, fit, get_cwidth

    stock_footer = InputArea._footer
    pending = None
    cwd = None
    last = NO_GIT
    refresh_at = 0.0

    def cached_git(path):
        nonlocal pending, cwd, last, refresh_at
        if path != cwd:
            cwd, last, refresh_at = path, NO_GIT, 0.0
        if pending is not None and pending[1].done():
            previous, result = pending
            pending = None
            if previous == cwd:
                last = result.result()
        now = time.monotonic()
        if pending is None and now >= refresh_at:
            pending = (cwd, worker.submit(git_status, cwd))
            refresh_at = now + GIT_REFRESH
        return last

    def footer(area):
        if (area.finding or time.time() < area.flash_until or area.slam
                or area.shell_mode() or (area.vim and area.app.vi_state.input_mode != InputMode.INSERT)):
            return stock_footer(area)

        cfg = area.host.agent.cfg
        model = printable(cfg.get("model") or "no-model")
        effort = cfg.get("reasoning_effort")
        if effort and effort not in ("off", "none"):
            model += ":" + printable(effort)
        level = area.host.context_level()
        percent = "?%" if level is None else f"{level:.0%}"
        palette = area.host.palette
        color = ("err" if level is not None and level >= .85 else
                 "warn" if level is not None and level >= .70 else
                 "ok" if level is not None and level >= .50 else "dim")
        path = os.fspath(area.host.cwd)
        home = str(Path.home())
        directory = printable("~" + path[len(home):] if path == home or path.startswith(home + os.sep) else path)
        icon, branch, changed, added, removed = cached_git(path)
        separator = [("class:dim", " | ")]
        clock = [("class:dim", datetime.now().strftime("%H:%M"))]
        width = area._width()
        if width <= 0:
            return []

        # Keep the clock and context visible; shorten the directory before dropping Git.
        for show_git in (True, False):
            repo = []
            if branch and show_git:
                repo = separator + [(palette["ok"], icon), ("class:dim", " " + fit(printable(branch), 24))]
                if changed:
                    repo.append((palette["warn"], f" ~{changed}"))
                if changed and (added or removed):
                    repo.append(("class:dim", " :"))
                if added:
                    repo.append((palette["ok"], f" +{added}"))
                if removed:
                    repo.append((palette["err"], f" -{removed}"))
            head = [("", "  " + model + " "), (f"bold {palette[color]}", percent)] + separator
            tail = repo + separator + clock
            room = width - sum(get_cwidth(text) for _, text in head + tail)
            if room >= min(10, get_cwidth(directory)):
                return head + [("class:dim", fit(directory, room))] + tail
        tail = [(f"bold {palette[color]}", " " + percent)] + separator + clock
        room = width - sum(get_cwidth(text) for _, text in tail)
        return [("", fit(model, room))] + tail if room > 0 else [("class:dim", fit(percent, width))]

    InputArea._footer = footer


def main():
    from freehand.cli import main as freehand_main

    installed = version("freehand-ai")
    if installed != TESTED_VERSION:
        print(f"fh: footer not tested with Freehand {installed}; using the stock footer", file=sys.stderr)
        return freehand_main()

    with ThreadPoolExecutor(max_workers=1, thread_name_prefix="fh-git") as worker:
        install_footer(worker)
        return freehand_main()


if __name__ == "__main__":
    sys.exit(main())
