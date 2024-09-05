-- Plain shell popup in the focused pane's current directory.
rex.action{
  name = "terminal_popup",
  title = "Open Terminal Popup",
  run = function(ctx)
    local pane, err = rex.session.describe_block{ block_id = ctx.block_id }
    if not pane then error(err, 0) end
    local process, err = rex.block.call("com.superlogical.terminal", "process", {
      block_id = ctx.block_id,
    })
    if not process then error(err, 0) end
    local cwd = (process.foreground and process.foreground.cwd)
      or (process.child and process.child.cwd)
    if not cwd then error("Cannot determine the focused pane's directory", 0) end
    local popup, err = rex.session.new_layer{
      window_id = pane.block.window_id,
      bounds = { 0.1, 0.1, 0.8, 0.8 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { cwd = cwd },
      },
    }
    if not popup then error(err, 0) end
    local _, err = rex.invoke("minimize_current_popup")
    if err then error(err, 0) end
    return popup
  end,
}
