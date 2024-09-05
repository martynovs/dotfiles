-- Close the current tab, but only after a confirmation.
rex.action{
  name = "close_tab_confirm",
  title = "Close Tab…",
  run = function(ctx)
    local answer = rex.ui.pick{
      title = "Close this tab?",
      placeholder = "Close this tab?",
      items = {
        { id = "close", title = "Close tab" },
        { id = "cancel", title = "Cancel" },
      },
    }
    if answer ~= "close" then return end
    -- rex.invoke only reaches server actions, not client.* ones, so close the window directly.
    local pane, err = rex.session.describe_block{ block_id = ctx.block_id }
    if not pane then error(err, 0) end
    local _, err = rex.session.close_window{
      session_id = ctx.session_id or rex.session_id,
      window_id = pane.block.window_id,
    }
    if err then error(err, 0) end
  end,
}
