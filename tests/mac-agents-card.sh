#!/usr/bin/env bash
# Which messages the Agents card accepts, what it runs for them and what it then shows, with stand-ins for
# Hammerspoon and the window.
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
os.exit(failed)
LUA
