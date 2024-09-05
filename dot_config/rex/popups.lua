-- Called after opening a new popup, with the opener's original block context.
rex.action{
  name = "minimize_current_popup",
  title = "Minimize Current Popup",
  run = function(ctx)
    if not ctx.block_id then return end
    local view, err = rex.session.view{}
    if not view then error(err, 0) end
    for _, window in ipairs(view.windows or {}) do
      for _, layer in ipairs(window.layers or {}) do
        if layer.kind == "floating" and layer.state ~= "minimized" then
          for _, block in ipairs(layer.blocks or {}) do
            if block.block_id == ctx.block_id then
              local result, err = rex.session.set_layer_state{
                layer_id = layer.layer_id,
                state = "minimized",
              }
              if not result then error(err, 0) end
              return
            end
          end
        end
      end
    end
  end,
}

-- Toggle the focused popup, not the client's previously minimized popup.
rex.action{
  name = "toggle_popup",
  title = "Toggle Focused Popup",
  run = function(ctx)
    local view, err = rex.session.view{}
    if not view then error(err, 0) end
    local window_id = view.active_window_id
    if ctx.block_id then
      local pane, err = rex.session.describe_block{ block_id = ctx.block_id }
      if not pane then error(err, 0) end
      window_id = pane.block.window_id
    end
    for _, window in ipairs(view.windows or {}) do
      if window.window_id == window_id then
        local target, focused
        for _, layer in ipairs(window.layers or {}) do
          if layer.kind == "floating" then
            target = layer -- Layers are ordered back to front.
            for _, block in ipairs(layer.blocks or {}) do
              if block.block_id == (ctx.block_id or window.focused_block_id) then
                focused = layer
              end
            end
          end
        end
        target = focused or target
        if not target then return end
        -- From a regular pane, restore the most recently raised popup.
        local restore = not focused or target.state == "minimized"
        local result, err = rex.session.set_layer_state{
          layer_id = target.layer_id,
          state = restore and "normal" or "minimized",
          focus = restore,
        }
        if not result then error(err, 0) end
        return
      end
    end
  end,
}

-- Cycle floating layers only, restoring minimized popups as needed.
rex.action{
  name = "cycle_popup",
  title = "Cycle Popups",
  args = { direction = "integer?" },
  run = function(ctx, args)
    local view, err = rex.session.view{}
    if not view then error(err, 0) end
    local window_id = view.active_window_id
    if ctx.block_id then
      local pane, err = rex.session.describe_block{ block_id = ctx.block_id }
      if not pane then error(err, 0) end
      window_id = pane.block.window_id
    end
    for _, window in ipairs(view.windows or {}) do
      if window.window_id == window_id then
        local popups = {}
        for _, layer in ipairs(window.layers or {}) do
          if layer.kind == "floating" then
            popups[#popups + 1] = layer
          end
        end
        if #popups == 0 then return end
        -- Raising a popup changes stacking order; creation IDs keep cycling stable.
        table.sort(popups, function(a, b) return a.layer_id < b.layer_id end)
        local current
        for i, layer in ipairs(popups) do
          for _, block in ipairs(layer.blocks or {}) do
            if block.block_id == (ctx.block_id or window.focused_block_id) then
              current = i
            end
          end
        end
        local direction = args.direction == -1 and -1 or 1
        local index = current and ((current - 1 + direction) % #popups + 1)
          or (direction == 1 and 1 or #popups)
        if current and current ~= index then
          local result, err = rex.session.set_layer_state{
            layer_id = popups[current].layer_id,
            state = "minimized",
          }
          if not result then error(err, 0) end
        end
        local result, err = rex.session.set_layer_state{
          layer_id = popups[index].layer_id,
          state = "normal",
          focus = true,
        }
        if not result then error(err, 0) end
        return
      end
    end
  end,
}
