-- Hammerspoon runs three popup cards here, so it needs no hotkey permission: the theme picker
-- (`open -g hammerspoon://theme`, Alt+Shift+T in macos/.config/hyprspace/config.toml), and Agents and
-- Keyboard shortcuts (`open -g hammerspoon://agents` and `hammerspoon://shortcuts`, from the Skein
-- icon's menu in macos/.config/sketchybar).
hs.autoLaunch(true)
hs.menuIcon(false)
hs.dockIcon(false)

local theme_picker = require("theme_picker")
hs.urlevent.bind("theme", function()
  theme_picker.show()
end)

-- Loaded at the first use: a file that no switch has linked yet must not break the theme picker.
hs.urlevent.bind("agents", function()
  require("agents_card").show()
end)

hs.urlevent.bind("shortcuts", function()
  require("shortcuts_card").show()
end)
