-- Rediff popup in the focused pane's current directory.
rex.action{
  name = "rediff_popup",
  title = "Open Rediff Popup",
  args = { review = "boolean?" },
  run = function(ctx, args)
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
      bounds = { 0.05, 0.05, 0.9, 0.9 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = {
          command = args.review and { "rediff", "review" } or { "rediff" },
          cwd = cwd,
        },
      },
    }
    if not popup then error(err, 0) end
    local _, err = rex.invoke("minimize_current_popup")
    if err then error(err, 0) end
    return popup
  end,
}
