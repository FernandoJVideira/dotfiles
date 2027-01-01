#!/usr/bin/env bash
# Which messages the Agents card accepts, what it runs for them and what it then shows, and what the window
# of both cards does with the glass add-on, with stand-ins for Hammerspoon and the window.
# Nothing is opened or run. Needs Nix, for Lua: tests/mac-agents-card.sh
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
nix --extra-experimental-features 'nix-command flakes' shell --inputs-from . nixpkgs#lua5_4 -c lua - <<'LUA'
local ran, waiting, send, hidden = {}, {}, nil, 0
local now, chosen, code_folder, shown, drawn = 100, "codex", true, {}, 0
local agents = { { id = "codex" }, { id = "pi" } }
local answers = { status = { running = "on" } }
package.loaded.theme_picker = {
  path = "P",
  close_if = function() return false end,
  palette = function() return true, "" end,
  glass_vars = function() return "" end,
  hide = function() hidden = hidden + 1 end,
  open = function(_, _, _, _, callback)
    send = function(body) callback({ body = body }) end
    return { html = function() drawn = drawn + 1 end, hswindow = function() return true end }
  end,
}
hs = {
  configdir = "macos/.hammerspoon",
  fs = { attributes = function() return code_folder and "directory" or nil end },
  json = { encode = function(data) shown = { default = data.default, failed = data.failed } return "{}" end, decode = function(out) return out == "status" and answers.status or agents end },
  timer = { doAfter = function(_, f) f() end, secondsSinceEpoch = function() return now end },
  task = { new = function(program, done, args)
    return { start = function()
      ran[#ran + 1] = program .. " " .. table.concat(args, "|")
      waiting[#waiting + 1] = { done = done, args = args }
    end }
  end },
}
-- answers every command that waits, and those that the answers start
local function answer(code)
  while #waiting > 0 do
    local task = table.remove(waiting, 1)
    local last = task.args[#task.args]
    local status, err = 0, ""
    if task.args[#task.args - 1] == "default" then -- choosing
      status, err = code or 0, code and "no luck" or ""
      if status == 0 then chosen = last == "none" and "" or last end
    end
    local out = (last == "status" and "status") or (last == "default" and chosen .. "\n") or "agents"
    if task.done then task.done(status, out, err) end
  end
end

local failed = 0
local function check(name, want, body)
  ran, hidden, now = {}, 0, now + 1
  send(body)
  local got = table.concat(ran, "; ")
  answer()
  if got == want and (want ~= "" or hidden == 0) then
    print("ok    " .. name)
  else
    print("FAIL  " .. name .. ": " .. got)
    failed = 1
  end
end

local card = dofile("macos/.hammerspoon/agents_card.lua")
card.show()
check("no agent is accepted before the list is read", "", { action = "remove", agent = "codex" })
answer()

local function kitty_in(folder)
  return "/usr/bin/open -na|kitty|--args|--hold|--directory|" .. folder .. "|/usr/bin/env|PATH=P|"
end
local home = os.getenv("HOME")
local kitty = kitty_in(home)
check("start in the code folder", kitty_in(home .. "/Developer") .. "skein-core|start|codex", { action = "start", agent = "codex" })
code_folder = false
check("start without a code folder", kitty .. "skein-core|start|codex", { action = "start", agent = "codex" })
code_folder = true
check("start none is refused", "", { action = "start", agent = "none" })
check("login", kitty .. "skein-core|login|codex", { action = "login", agent = "codex" })
check("login none is refused", "", { action = "login", agent = "none" })
check("login of an unlisted id is refused", "", { action = "login", agent = "claude" })
check("login without an id is refused", "", { action = "login" })
for _, verb in ipairs({ "install", "update", "remove" }) do
  check(verb, kitty .. "skein-core|" .. verb .. "|codex", { action = verb, agent = "codex" })
  check(verb .. " none is refused", "", { action = verb, agent = "none" })
end
check("on", kitty .. card.command .. "|on", { action = "on" })
check("off", kitty .. card.command .. "|off", { action = "off" })
check("default", "/usr/bin/env PATH=P|skein-core|default|pi", { action = "default", agent = "pi" })
check("default none", "/usr/bin/env PATH=P|skein-core|default|none", { action = "default", agent = "none" })
check("an unlisted id is refused", "", { action = "start", agent = "claude" })
check("a shell string is refused", "", { action = "remove", agent = "codex; rm -rf ~" })
check("a missing id is refused", "", { action = "default" })
check("an id that is not a string is refused", "", { action = "start", agent = { "codex" } })
check("an unknown action is refused", "", { action = "run", agent = "codex" })
local function expect(name, ok)
  print((ok and "ok    " or "FAIL  ") .. name)
  if not ok then failed = 1 end
end
local function choose(id, code)
  send({ action = "default", agent = id })
  answer(code)
end

now, drawn = now + 1, 0
choose("pi")
expect("a choice draws the page again with the new default", drawn == 1 and shown.default == "pi" and not shown.failed)
now, ran = now + 0.2, {}
choose("none")
expect("none right after a change is ignored", #ran == 0 and chosen == "pi")
now = now + 0.4
choose("none")
expect("none later is accepted", chosen == "" and shown.default == "")
now, drawn = now + 1, 0
choose("pi", 1)
expect("a failed choice is said, with the default as it is",
  drawn == 1 and shown.default == "" and shown.failed == "The default agent was not changed. no luck")
choose("codex")
expect("the next choice clears the error", shown.default == "codex" and not shown.failed)

-- the window of both cards, the real theme_picker.lua
local deleted, applied, page, receive, broken
local view = setmetatable({
  delete = function() deleted = deleted + 1 end,
  evaluateJavaScript = function(_, js) page = js end,
  hswindow = function() return { id = function() return 7 end } end,
  show = function(self)
    if broken then error("no window") end
    return self
  end,
}, { __index = function() return function(self) return self end end })
hs.webview = {
  new = function() return view end,
  usercontent = { new = function() return { setCallback = function(self, f) receive = f return self end } end },
}
hs.screen = { mainScreen = function() return { frame = function() return { x = 0, y = 0, w = 1500, h = 900 } end } end }
hs.application = { frontmostApplication = function() end }
hs.drawing = { windowLevels = {}, windowBehaviors = {} }
hs.timer.doAfter = function() end
hs.focus = function() end

local function window()
  deleted, applied, page = 0, nil, nil
  local picker = dofile("macos/.hammerspoon/theme_picker.lua")
  picker.open("theme", "", 812, 752, function() end)
  return picker
end
local function report(cards) receive({ body = { action = "cards", cards = cards } }) end
local good = { 56, 56, 700, 86, 43 }
local function has(property, value)
  return page ~= nil and page:find("'" .. property .. "', '" .. value .. "'", 1, true) ~= nil
end
-- nothing tells the page to be clear, now or when it is drawn again
local function solid(picker)
  return picker.glass_vars() == "" and not select(2, picker.palette()):find("--tint")
end

-- the add-on's file is there, but there is no module to load
hs.fs.attributes = function() return "file" end
local real_print, said = print, ""
print = function(text) said = said .. text end
local picker = window()
print = real_print
expect("an add-on that is there but does not load is said", said:find("did not load") ~= nil)
hs.fs.attributes = function() end
report({ good })
expect("the cards open without the add-on, nearly solid", picker.visible() and not page and solid(picker))

broken = true
expect("a window that fails to show is deleted", not pcall(window) and deleted == 1)
broken = false

local titles, says = {}, true
package.loaded.glass = { apply = function(title, rects) titles[#titles + 1] = title applied = #rects return says end }
picker = window()
expect("no report leaves the cards nearly solid", not page and solid(picker))
report({ good, { 56, 158, 700, 538, 40 } })
expect("good rectangles reach the add-on, and the page turns clear",
  applied == 2 and has("--tint", "0") and has("--rim", "0") and picker.glass_vars():find("--tint: 0;", 1, true) ~= nil)
picker.hide()
expect("closing forgets the glass", solid(picker))
picker.open("theme", "", 812, 752, function() end)
report({ good })
expect("every opening has its own window title", #titles == 2 and titles[1] ~= titles[2])
local bad = {
  ["no list"] = "x",
  ["an empty list"] = {},
  ["too many"] = { good, good, good, good, good },
  ["a short one"] = { { 1, 2, 3, 4 } },
  ["text for a number"] = { { "1", 2, 3, 4, 5 } },
  ["not a number"] = { { 0 / 0, 2, 3, 4, 5 } },
  ["infinity"] = { { 1, 2, math.huge, 4, 5 } },
  ["a negative one"] = { { -1, 2, 3, 4, 5 } },
  ["no width"] = { { 1, 2, 0, 4, 5 } },
  ["past the window"] = { { 200, 56, 700, 86, 43 } },
}
for name, cards in pairs(bad) do
  report({ good })
  applied = nil
  report(cards)
  expect("rectangles are refused and the cards nearly solid again: " .. name,
    applied == nil and has("--tint", "0.9") and solid(picker))
end
says = false
report({ good })
expect("no window for the add-on leaves the cards nearly solid", has("--tint", "0.9") and solid(picker))
package.loaded.glass = { apply = function() error("boom") end }
picker = window()
report({ good })
expect("glass that fails leaves the cards nearly solid", has("--tint", "0.9") and solid(picker))
os.exit(failed)
LUA
