-- Match tmux's centered 40% x 60% typing practice popup.
rex.action{
  name = "ttyper_popup",
  title = "Open Ttyper Popup",
  run = function(ctx)
    local pane, err = rex.session.describe_block{ block_id = ctx.block_id }
    if not pane then error(err, 0) end
    local popup, err = rex.session.new_layer{
      window_id = pane.block.window_id,
      bounds = { 0.3, 0.2, 0.4, 0.6 },
      focus = true,
      layout = rex.layout.block{
        flavor = "com.superlogical.terminal.shell",
        options = { command = { "ttyper" } },
      },
    }
    if not popup then error(err, 0) end
    local _, err = rex.invoke("minimize_current_popup")
    if err then error(err, 0) end
    return popup
  end,
}
