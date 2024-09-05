local keys = require("keys")

-- hyp-m, hyp-f, hyp-j are mapped to homerow app

keys.hyp "§" :bind(hs.reload)

local previousWindowID, previousAppPID
hs.hotkey.bind({"cmd"}, "§", function()
    local app = hs.application.frontmostApplication()
    if app and app:bundleID() == "com.superlogical.rex" then
        local window = previousWindowID and hs.window.get(previousWindowID)
        if window then
            window:focus()
        else
            local previousApp = previousAppPID and hs.application.get(previousAppPID)
            if previousApp then previousApp:activate() end
        end
    else
        local window = hs.window.focusedWindow()
        previousWindowID = window and window:id()
        previousAppPID = app and app:pid()
        hs.application.launchOrFocusByBundleID("com.superlogical.rex")
    end
end)

keys.hyp "w" :open "Brave"
keys.hyp "e" :open "Visual Studio Code"
keys.hyp "r" :show "Hearthstone"
keys.hyp "t" :open "Ghostty"
keys.hyp "p" :open "Perplexity"
keys.hyp "s" :open "System Settings"
keys.hyp "d" :open "Finder"
keys.hyp "z" :open "Zed"

keys.opt "[" :app "Brave" :menu {"History", "Back"}
keys.opt "]" :app "Brave" :menu {"History", "Forward"}

hs.alert.show("Hammerspoon Config Reloaded")
