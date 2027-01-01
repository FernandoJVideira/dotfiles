-- The Keyboard shortcuts card: the keys of Hyprspace's main mode that have a description, as a comment at the end
-- of their line in config.toml. `# to ctrl-0: text` makes one row for the keys from that line's up to ctrl-0.
-- Opened by `open -g hammerspoon://shortcuts`, from the Skein icon's menu.
local picker = require("theme_picker") -- the window and the colors

local M = {}

M.config_file = os.getenv("HOME") .. "/.config/hyprspace/config.toml"
M.html_file = hs.configdir .. "/shortcuts_card.html"

local modifiers = { { "ctrl", "⌃" }, { "alt", "⌥" }, { "shift", "⇧" }, { "cmd", "⌘" } }
local names = {
  enter = "↩", tab = "⇥", space = "Space", esc = "Esc", backspace = "⌫", minus = "−", equal = "=",
  comma = ",", period = ".", slash = "/", semicolon = ";", left = "←", down = "↓", up = "↑", right = "→",
}

local function keys(binding)
  local held, key = {}, nil
  for part in binding:gmatch("[^-]+") do
    held[part], key = true, part
  end
  local shown = ""
  for _, modifier in ipairs(modifiers) do
    if held[modifier[1]] then
      shown = shown .. modifier[2]
    end
  end
  return shown .. (names[key] or (#key == 1 and key:upper()) or key)
end

-- {keys, text} for each described line of [mode.main.binding]
function M.rows(config)
  local rows, main = {}, false
  for line in config:gmatch("[^\n]+") do
    local section = line:match("^%s*%[+([%w_%.%-]+)%]+%s*$") or line:match("^%s*%[+([%w_%.%-]+)%]+%s*#")
    if section then
      main = section == "mode.main.binding"
    elseif main then
      -- the # has to follow the end of the value, since a command can hold one
      local binding, text = line:match("^%s*([%w%-]+)%s*=.*['\"%]]%s+#%s*(.-)%s*$")
      if binding and text ~= "" then
        local last, rest = text:match("^to ([%w%-]+):%s*(.+)$")
        rows[#rows + 1] = { keys = keys(binding) .. (last and " to " .. keys(last) or ""), text = rest or text }
      end
    end
  end
  return rows
end

local function read(path)
  local f = io.open(path, "r")
  if not f then
    return nil
  end
  local text = f:read("*a")
  f:close()
  return text
end

local function say(text)
  hs.notify.new({ title = "Keyboard shortcuts", informativeText = text }):send()
end

function M.show()
  if picker.close_if("shortcuts") then
    return
  end
  local html = read(M.html_file)
  if not html then
    say("shortcuts_card.html is missing from ~/.hammerspoon")
    return
  end
  local config = read(M.config_file)
  if not config then
    say("~/.config/hyprspace/config.toml could not be read")
    return
  end
  local dark, vars = picker.palette()
  -- "</" would end the script block early
  local data = hs.json.encode(M.rows(config)):gsub("</", "<\\/")
  html = html:gsub("/%*MODE%*/", function() return dark and "dark" or "light" end)
  html = html:gsub("/%*VARS%*/", function() return vars end)
  html = html:gsub("/%*DATA%*/ null", function() return data end)
  picker.open("shortcuts", html, 612, 680, function(message)
    if (message.body or {}).action == "close" then
      -- on the next turn: this runs inside the page's own message
      hs.timer.doAfter(0, picker.hide)
    end
  end)
end

return M
