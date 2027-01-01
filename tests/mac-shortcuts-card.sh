#!/usr/bin/env bash
# What the Keyboard shortcuts card lists from Hyprspace's config and what its page holds, with stand-ins for
# Hammerspoon and the window, and that every menu entry of the bar loses its highlight when the menu closes.
# Nothing is opened or run. Needs Nix, for Lua: tests/mac-shortcuts-card.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
nix --extra-experimental-features 'nix-command flakes' shell --inputs-from . nixpkgs#lua5_4 -c lua - <<'LUA'
local failed = 0
local function expect(name, ok)
  print((ok and "ok    " or "FAIL  ") .. name)
  if not ok then failed = 1 end
end
local function read(path)
  local f = assert(io.open(path, "r"))
  local text = f:read("*a")
  f:close()
  return text
end
local function json(value)
  if type(value) == "string" then
    return '"' .. value:gsub('[\\"]', "\\%0") .. '"'
  end
  local parts = {}
  if value[1] then
    for _, item in ipairs(value) do parts[#parts + 1] = json(item) end
    return "[" .. table.concat(parts, ",") .. "]"
  end
  for key, item in pairs(value) do parts[#parts + 1] = json(key) .. ":" .. json(item) end
  return "{" .. table.concat(parts, ",") .. "}"
end

local page, notes, opened, open_card = nil, {}, 0, false
package.loaded.theme_picker = {
  close_if = function() local was = open_card open_card = false return was end,
  palette = function() return true, "" end,
  hide = function() end,
  open = function(_, html) page, opened, open_card = html, opened + 1, true end,
}
hs = {
  configdir = "macos/.hammerspoon",
  json = { encode = json },
  notify = { new = function(note) return { send = function() notes[#notes + 1] = note.informativeText end } end },
}
local card = dofile("macos/.hammerspoon/shortcuts_card.lua")

-- the real config: every line of the main section is a row of its own, or one of the digits of a range row
local config = read("macos/.config/hyprspace/config.toml")
local rows, listed = card.rows(config), {}
for _, row in ipairs(rows) do listed[row.keys] = row.text end
local main, ranges, described, bindings, missing = false, {}, 0, 0, {}
for line in config:gmatch("[^\n]+") do
  if line:match("^%[") then
    main = line == "[mode.main.binding]"
  elseif main and line:match("^[%w%-]+%s*=") then
    local binding = line:match("^[%w%-]+")
    bindings = bindings + 1
    local prefix, digit = binding:match("^(.-)(%d)$")
    if line:match("['\"%]] # .") then
      described = described + 1
      local last = line:match("# to ([%w%-]+):")
      if last then ranges[prefix] = last end
    elseif not (prefix and ranges[prefix]) then
      missing[#missing + 1] = binding
    end
  end
end
expect("every key of the main mode is listed or in a range: " .. table.concat(missing, " "),
  bindings > 0 and #missing == 0 and #rows == described)
expect("the workspace keys are two rows",
  listed["⌃1 to ⌃0"] == "Go to a workspace" and listed["⌃⇧1 to ⌃⇧0"] == "Move the window to a workspace")
expect("keys are written as macOS does", listed["⌥⌘F"] and listed["⌘↩"] and listed["⌥⇧;"])

local other = card.rows([==[
[mode.service.binding]
r = 'reload-config' # Not this one
[mode.main.binding]
alt-a = 'exec-and-forget echo "# no"'
alt-b = ['focus left', 'mode main'] # Yes
[[on-window-detected]]
if.app-id = 'x' # Nor this one
]==])
expect("other sections and lines without a description are left out", #other == 1 and other[1].keys == "⌥B")

local real = card.config_file
card.config_file = "/nonexistent/config.toml"
local ok = pcall(card.show)
expect("a missing config is a notification, not an error", ok and #notes == 1 and opened == 0)

card.config_file = os.tmpname()
local f = assert(io.open(card.config_file, "w"))
f:write("[mode.main.binding]\nalt-a = 'focus left' # </script><script>alert(1)</script>\n")
f:close()
card.show()
local _, ends = page:gsub("</script>", "")
expect("a description cannot end the script", ends == 1 and page:find("<\\/script><script>alert(1)", 1, true) ~= nil)
expect("the page takes text as text", not page:find("innerHTML", 1, true))
card.show()
expect("a second opening closes it", opened == 1 and not open_card)
os.remove(card.config_file)
card.config_file = real

local entries, highlighted = {}, {}
for name in read("macos/.config/sketchybar/sketchybarrc"):gmatch("\npopup_entry %S+ (%S+)") do entries[#entries + 1] = name end
local list = read("macos/.config/sketchybar/plugins/popup_close.sh"):match("for row in (.-); do"):gsub("\\\n", " ")
local expand = assert(io.popen("bash -c 'printf \"%s\\n\" " .. list .. "'"))
for name in expand:lines() do highlighted[#highlighted + 1] = name end
expand:close()
table.sort(entries)
table.sort(highlighted)
expect("popup_close.sh has every menu entry and no other",
  #entries > 0 and table.concat(entries, " ") == table.concat(highlighted, " "))
os.exit(failed)
LUA
