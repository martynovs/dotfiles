-- Open VS Code in the focused terminal's current directory.
rex.action{
  name = "open_vscode",
  title = "Open Current Directory in VS Code",
  run = function(ctx)
    local process, err = rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    })
    if not process then error(err, 0) end
    local cwd = (process.foreground and process.foreground.cwd)
      or (process.child and process.child.cwd)
    if not cwd then error("Cannot determine the focused pane's directory", 0) end
    -- Not the `code` command: it would pass this server's environment on, whose PATH has no
    -- Homebrew, and VS Code then skips reading the login shell's. Started by `open`, VS Code
    -- resolves its own environment, so its extensions find fish, cargo and just-lsp.
    local result, err = rex.exec({ "/usr/bin/open", "-a", "Visual Studio Code", cwd }, { timeout = 10 })
    if not result then error(err, 0) end
    if not result.ok then error(result.stderr, 0) end
  end,
}
