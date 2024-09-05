-- Prefix
rex.bind("ctrl+space", "client.mode.enter", { name = "prefix", once = true })
rex.bind("prefix/escape", "client.mode.exit")
rex.bind("prefix/space", "client.mode.exit")

-- Miscellaneous
rex.bind("prefix/ctrl+c", "client.config.reload")
rex.bind("prefix/ctrl+b", "client.sidebar.toggle")
rex.bind("prefix/b", "client.sidebar.toggle")
-- Switch the tab bar between the left sidebar and the top bar.
rex.bind("prefix/t", "client.tab_style.toggle")

require("vscode")
rex.bind("prefix/e", "open_vscode")

-- Sessions
rex.bind("prefix/ctrl+w", "session.new")
rex.bind("prefix/ctrl+r", "session.rename")
rex.bind("prefix/ctrl+space", "session.switch")

-- Tabs
require("tabs")
rex.bind("prefix/w", "client.tab.new")
rex.bind("prefix/r", "client.tab.rename")
rex.bind("prefix/ctrl+x", "close_tab_confirm")

-- Panes: o/l/k/; = up/down/left/right, shift = move the pane.
rex.bind("prefix/o", "pane.focus.up")
rex.bind("prefix/l", "pane.focus.down")
rex.bind("prefix/k", "pane.focus.left")
rex.bind("prefix/;", "pane.focus.right")
rex.bind("prefix/shift+o", "pane.move.up")
rex.bind("prefix/shift+l", "pane.move.down")
rex.bind("prefix/shift+k", "pane.move.left")
rex.bind("prefix/shift+;", "pane.move.right")
rex.bind("prefix/v", "pane.split.down")
rex.bind("prefix/c", "pane.split.right")
rex.bind("prefix/x", "pane.close")
rex.bind("prefix/z", "pane.zoom")
rex.bind("prefix/0", "pane.zoom")
rex.bind("prefix/-", "pane.focus_previous")

-- Resize pane mode (ctrl+shift+r): o/l/k/; = up/down/left/right, same as pane focus.
rex.bind("ctrl+shift+r", "client.mode.enter", { name = "resize" })
rex.bind("resize/escape", "client.mode.exit")
rex.bind("resize/space", "client.mode.exit")
rex.bind("resize/enter", "client.mode.exit")
rex.bind("resize/o", "pane.resize", { direction = "up" })
rex.bind("resize/l", "pane.resize", { direction = "down" })
rex.bind("resize/k", "pane.resize", { direction = "left" })
rex.bind("resize/;", "pane.resize", { direction = "right" })

-- Popups
require("popups")
rex.bind("cmd+ctrl+w", "toggle_popup")
rex.bind("cmd+ctrl+]", "cycle_popup", { direction = 1 })
rex.bind("cmd+ctrl+[", "cycle_popup", { direction = -1 })

require("terminal")
rex.bind("prefix/enter", "terminal_popup")

require("lazygit")
rex.bind("prefix/g", "lazygit_popup")

require("rediff")
rex.bind("prefix/d", "rediff_popup")
rex.bind("prefix/shift+d", "rediff_popup", { review = true })

require("ttyper")
rex.bind("prefix/backspace", "ttyper_popup")

-- Guarded so the rest of the config still loads while just.lua is not linked yet.
local just_loaded, just_error = pcall(require, "just")
if just_loaded then
  rex.bind("prefix/j", "just_menu")
else
  rex.log("warn", "just menu not loaded: " .. tostring(just_error))
end
