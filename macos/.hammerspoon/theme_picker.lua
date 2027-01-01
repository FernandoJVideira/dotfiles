-- A popup to pick a theme: a card in the current theme's colors, rounded, with a fuzzy-search
-- list where each theme has a small desktop drawn in its colors.
-- Picking one runs `theme set`. The page is theme_picker.html, drawn in a borderless web view.
-- Opened by `open -g hammerspoon://theme`, which a Hyprspace key runs (macos/.config/hyprspace).
local M = {}

local home = os.getenv("HOME")
M.theme_bin = home .. "/.local/bin/theme"
M.skein_root = home .. "/.local/share/skein"
M.config_root = home .. "/.config/skein"
M.theme_roots = { M.skein_root .. "/themes", M.config_root .. "/themes" }
M.current_file = M.config_root .. "/current/theme.name"
M.colors_file = M.config_root .. "/current/theme/colors.toml"
M.html_file = hs.configdir .. "/theme_picker.html"
M.path = home .. "/.nix-profile/bin:/run/current-system/sw/bin:/opt/homebrew/bin:/opt/homebrew/sbin:" .. home .. "/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"

-- "key = "#rrggbb"" and `mode = "dark"` lines of a theme's colors.toml
function M.parse_colors(text)
  local colors = {}
  for key, value in text:gmatch('([%w_]+)%s*=%s*"([^"]*)"') do
    colors[key] = value
  end
  return colors
end

-- The add-on that puts glass behind the cards (macos/hammerspoon-glass). Without it the cards stay nearly solid.
package.cpath = hs.configdir .. "/?.so;" .. package.cpath
local has_glass, glass = pcall(require, "glass")
if not has_glass and hs.fs.attributes(hs.configdir .. "/glass.so") then
  print("The glass add-on did not load: " .. tostring(glass))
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

-- every theme that has a colors.toml, with the folder it lives in; a theme in two roots
-- (a user theme next to a built-in one) is listed once, the later root winning
function M.themes()
  local found, order = {}, {}
  for _, root in ipairs(M.theme_roots) do
    local iter, dir = hs.fs.dir(root)
    if iter then
      for name in iter, dir do
        if name:sub(1, 1) ~= "." and hs.fs.attributes(root .. "/" .. name .. "/colors.toml") then
          if not found[name] then
            order[#order + 1] = name
          end
          found[name] = root .. "/" .. name
        end
      end
    end
  end
  table.sort(order)
  local list = {}
  for _, name in ipairs(order) do
    list[#list + 1] = { name = name, dir = found[name] }
  end
  return list
end

local function rgb(hex)
  hex = hex:gsub("#", "")
  return {
    red = tonumber(hex:sub(1, 2), 16) / 255,
    green = tonumber(hex:sub(3, 4), 16) / 255,
    blue = tonumber(hex:sub(5, 6), 16) / 255,
    alpha = 1,
  }
end

local function valid_hex(value)
  return type(value) == "string" and value:match("^#%x%x%x%x%x%x$") ~= nil
end

-- "r, g, b" of a color, for the page's rgba(var(--x), alpha)
local function triplet(hex)
  local c = rgb(hex)
  return string.format("%d, %d, %d", math.floor(c.red * 255 + 0.5), math.floor(c.green * 255 + 0.5), math.floor(c.blue * 255 + 0.5))
end

-- the colors the page draws a theme's picture with; only #rrggbb gets through, a theme of your own is data
local function drawing(colors)
  local picked = {}
  for _, key in ipairs({ "background", "lighter_background", "foreground", "accent", "red", "yellow", "green" }) do
    if valid_hex(colors[key]) then
      picked[key] = colors[key]
    end
  end
  return picked
end

function M.current_name()
  return (read(M.current_file) or ""):gsub("%s+$", "")
end

-- one entry per theme, for the page
function M.choices()
  local current = M.current_name()
  local themes = M.themes()
  local choices = {}
  for _, theme in ipairs(themes) do
    local colors = M.parse_colors(read(theme.dir .. "/colors.toml") or "")
    choices[#choices + 1] = {
      name = theme.name,
      mode = colors.mode or "dark",
      current = theme.name == current,
      colors = drawing(colors),
    }
  end
  return choices, current
end

local function luminance(hex)
  local c = rgb(hex)
  return 0.2126 * c.red + 0.7152 * c.green + 0.0722 * c.blue
end

-- the card takes the current theme's background, text and accent
function M.palette()
  local colors = M.parse_colors(read(M.colors_file) or "")
  local background = valid_hex(colors.background) and colors.background or "#1e1e1e"
  local foreground = valid_hex(colors.foreground) and colors.foreground or "#eeeeee"
  local accent = valid_hex(colors.accent) and colors.accent or "#7aa2f7"
  local dark
  if colors.mode then
    dark = colors.mode ~= "light"
  else
    dark = luminance(background) < 0.5
  end
  local vars = string.format("--bg: %s; --fg: %s; --accent: %s;", triplet(background), triplet(foreground), triplet(accent))
  return dark, vars, rgb(background)
end

function M.render()
  local template = read(M.html_file)
  if not template then
    return nil
  end
  local choices = M.choices()
  local dark, vars = M.palette()
  -- "</" would end the script block early
  local data = hs.json.encode(choices):gsub("</", "<\\/")
  local html = template
  html = html:gsub("/%*MODE%*/", function() return dark and "dark" or "light" end)
  html = html:gsub("/%*VARS%*/", function() return vars end)
  html = html:gsub("/%*DATA%*/ null", function() return data end)
  return html
end

local function apply(name)
  local task = hs.task.new("/usr/bin/env", function(code, _, err)
    if code == 0 then
      hs.notify.new({ title = "Theme", informativeText = "Now using " .. name }):send()
    else
      hs.notify.new({ title = "Theme", informativeText = "Couldn't apply " .. name .. ": " .. (err or "") }):send()
    end
  end, { "PATH=" .. M.path, M.theme_bin, "set", name })
  task:start()
end

local view
local shown -- which card the window holds
local previous_app
local ready = false
local glazed = false -- glass is behind the cards of the open window
local openings = 0

function M.visible()
  return view ~= nil
end

function M.hide()
  ready, glazed = false, false
  if view then
    view:delete()
    view = nil
  end
  if previous_app then
    previous_app:activate()
    previous_app = nil
  end
end

-- true when card `name` was open and is now closed
function M.close_if(name)
  if view and shown == name then
    M.hide()
    return true
  end
  return false
end

-- What the page says its cards are: {x, y, width, height, radius} each. nil unless every number is finite and
-- every card lies inside the window.
local function rectangles(cards, w, h)
  if type(cards) ~= "table" or #cards < 1 or #cards > 4 then
    return nil
  end
  local list = {}
  for i, card in ipairs(cards) do
    local rect = {}
    for j = 1, 5 do
      local n = type(card) == "table" and card[j]
      if type(n) ~= "number" or not (n >= 0 and n <= 10000) then -- NaN fails too
        return nil
      end
      rect[j] = n
    end
    if rect[3] == 0 or rect[4] == 0 or rect[1] + rect[3] > w + 0.5 or rect[2] + rect[4] > h + 0.5 then
      return nil
    end
    list[i] = rect
  end
  return list
end

-- how much of the background colour the page still paints over glass. A light theme needs a wash: over
-- something dark, the glass alone gets too gray to read.
local function wash(dark)
  return dark and "0" or "0.5"
end

-- For a card that draws its page again over glass that is already there. A new window starts nearly solid.
function M.glass_vars()
  if not glazed then
    return ""
  end
  return " --tint: " .. wash((M.palette())) .. "; --rim: 0;"
end

-- The page is nearly solid until the add-on says that the glass is there, and again when it is not.
local function glaze(this, title, cards, w, h)
  if not has_glass then
    return
  end
  local dark, _, bg = M.palette()
  local rects = rectangles(cards, w, h)
  local ok, found = false, false
  if rects then
    ok, found = pcall(glass.apply, title, rects, { bg.red, bg.green, bg.blue, 0.5 }, dark)
  end
  glazed = ok and found == true
  local tint, rim = "0.9", "0.14"
  if glazed then
    tint, rim = wash(dark), "0"
  end
  local js = "{ const s = document.documentElement.style; s.setProperty('--tint', '%s'); s.setProperty('--rim', '%s') }"
  this:evaluateJavaScript(js:format(tint, rim), function()
    if view == this then
      this:alpha(1)
    end
  end)
end

-- The window of both cards, in the upper part of the screen. There is only one: a card that is open makes
-- way, and the app to go back to stays the one from before the first. The page talks to `callback`
-- through window.webkit.messageHandlers.picker.
function M.open(name, html, w, h, callback)
  if view then
    ready, glazed = false, false
    view:delete()
  end
  previous_app = previous_app or hs.application.frontmostApplication()
  shown = name
  -- the add-on finds the window by its title, which needs no Accessibility permission
  openings = openings + 1
  local title = "Skein " .. name .. " " .. openings

  local frame = hs.screen.mainScreen():frame()
  local rect = { x = frame.x + (frame.w - w) / 2, y = frame.y + frame.h * 0.14, w = w, h = h }
  local this
  local content = hs.webview.usercontent.new("picker"):setCallback(function(message)
    local body = message.body
    if type(body) == "table" and body.action == "cards" then
      if view == this then
        glaze(this, title, body.cards, w, h)
      end
    else
      callback(message)
    end
  end)
  this = hs.webview.new(rect, {}, content)
  view = this
  -- an error here must not leave a window on the screen
  local ok, err = pcall(function()
    this:windowStyle({ "borderless" })
      :windowTitle(title)
      :allowTextEntry(true)
      :transparent(true)
      :shadow(false)
      :level(hs.drawing.windowLevels.modalPanel)
      :behavior(hs.drawing.windowBehaviors.moveToActiveSpace)
      :windowCallback(function(action, _, state)
        -- clicking elsewhere closes it; the first moments are ignored while it takes focus
        if action == "focusChange" and state == false and ready and view == this then
          hs.timer.doAfter(0, M.hide)
        end
      end)
      :html(html)
    -- not seen until the glass is there, or a solid card would flash first
    if has_glass then
      this:alpha(0)
    end
    this:show()
  end)
  if not ok then
    M.hide()
    error(err, 0)
  end
  hs.focus()
  hs.timer.doAfter(0.2, function()
    if view == this then
      this:alpha(1)
    end
  end)
  hs.timer.doAfter(0.05, function()
    if view == this then
      this:bringToFront(true)
      local win = this:hswindow()
      if win then
        win:focus()
      end
      this:evaluateJavaScript("window.focusSearch && window.focusSearch()")
      -- the first report can come before the window is there
      this:evaluateJavaScript("window.reportCards && window.reportCards()")
    end
  end)
  hs.timer.doAfter(0.6, function()
    if view == this then
      ready = true
    end
  end)
  return this
end

-- the page talks to us through window.webkit.messageHandlers.picker
local function on_message(message)
  local body = message.body or {}
  if body.action == "pick" and type(body.name) == "string" then
    local current = M.current_name()
    -- hide on the next turn: this runs inside the page's own message
    hs.timer.doAfter(0, function()
      M.hide()
      if body.name ~= current then
        apply(body.name)
      end
    end)
  elseif body.action == "close" then
    hs.timer.doAfter(0, M.hide)
  end
end

function M.show()
  if M.close_if("theme") then
    return
  end
  local html = M.render()
  if not html then
    hs.notify.new({ title = "Theme", informativeText = "theme_picker.html is missing from ~/.hammerspoon" }):send()
    return
  end

  -- the cards are 700 wide: the search field (86 high), a 16 gap and the results (up to 538); the window
  -- leaves 56px around them (see the page).
  M.open("theme", html, 812, 752, on_message)
end

return M
