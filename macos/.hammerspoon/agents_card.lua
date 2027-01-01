-- The Agents card: whether the AI integration is on, the agents that skein-core finds, and buttons that turn
-- it on or off with `skein-ai` and install, start, sign in to, update and remove agents with `skein-core`, all
-- in Kitty. The Default button runs `skein-core default` without a window. Opened by
-- `open -g hammerspoon://agents`, from the Skein icon's menu. It asks only when it opens: no timer, no
-- background process.
local picker = require("theme_picker") -- the window, the colors and the PATH

local M = {}

local home = os.getenv("HOME")
M.command = home .. "/.local/bin/skein-ai"
M.html_file = hs.configdir .. "/agents_card.html"
-- agents remember which folders they trust, but not the home folder, so `start` uses this one when it exists
M.code_folder = home .. "/Developer"

local view
local tasks = {} -- kept, so that a running one is not collected

local function render(data, glass_vars)
  local f = io.open(M.html_file, "r")
  if not f then
    return nil
  end
  local template = f:read("*a")
  f:close()
  local dark, vars = picker.palette()
  -- "</" would end the script block early
  local json = hs.json.encode(data):gsub("</", "<\\/")
  local html = template:gsub("/%*MODE%*/", function() return dark and "dark" or "light" end)
  html = html:gsub("/%*VARS%*/", function() return vars .. (glass_vars or "") end)
  return (html:gsub("/%*DATA%*/ null", function() return json end))
end

-- runs `args` with the PATH of the shells; done(code, stdout, stderr)
local function run(args, done)
  local task = hs.task.new("/usr/bin/env", done, { "PATH=" .. picker.path, table.unpack(args) })
  tasks[task] = true
  task:start()
end

-- done(table) gets the JSON that `args` printed, or with `plain` done(string) gets the text; nil when it failed
local function ask(args, done, plain)
  run(args, function(code, out)
    if code ~= 0 then
      done(nil)
    elseif plain then
      done((out:gsub("%s+$", "")))
    else
      local ok, result = pcall(hs.json.decode, out)
      done(ok and type(result) == "table" and result or nil)
    end
  end)
end

-- a new Kitty window in `folder` that stays open after the command, so that its output can be read
local function in_kitty(folder, ...)
  hs.task.new("/usr/bin/open", nil, {
    "-na", "kitty", "--args", "--hold", "--directory", folder, "/usr/bin/env", "PATH=" .. picker.path, ...,
  }):start()
end

local agent_actions = { default = true, start = true, login = true, install = true, update = true, remove = true }

-- true when `id` is in the list that skein-core returned for this card
local function listed(agents, id)
  for _, agent in ipairs(agents or {}) do
    if agent.id == id then
      return true
    end
  end
  return false
end

function M.show()
  if picker.close_if("agents") then
    return
  end
  local html = render({ loading = true })
  if not html then
    hs.notify.new({ title = "Agents", informativeText = "agents_card.html is missing from ~/.hammerspoon" }):send()
    return
  end

  local this
  local data = {} -- what the page shows; `default` is "" for none and nil when it could not be read
  local changed = 0 -- when the page was last drawn with a default that this card chose

  -- an answer for a card that was closed meanwhile is dropped
  local function update()
    if view == this and this:hswindow() then
      this:html(render(data, picker.glass_vars()))
    end
  end

  local function read_default(done)
    ask({ "skein-core", "default" }, function(id)
      data.default = id
      done()
    end, true)
  end

  local function choose(id)
    -- the page is drawn again, with the keyboard focus on the button that was pressed
    data.focus = { action = "default", agent = id == "none" and data.default or id }
    run({ "skein-core", "default", id }, function(code, _, err)
      data.failed = code ~= 0 and "The default agent was not changed. " .. (err or "") or nil
      read_default(function()
        if code == 0 then
          changed = hs.timer.secondsSinceEpoch()
        end
        update()
      end)
    end)
  end

  local function on_message(message)
    local body = message.body or {}
    local action, id = body.action, body.agent
    if agent_actions[action] then
      if type(id) ~= "string" or not (listed(data.agents, id) or (action == "default" and id == "none")) then
        return
      end
    elseif action ~= "close" and action ~= "on" and action ~= "off" then
      return
    end
    -- the second click of a double click lands on the button that is pressed by now, and would undo the first
    if action == "default" and id == "none" and hs.timer.secondsSinceEpoch() - changed < 0.5 then
      return
    end
    -- on the next turn: this runs inside the page's own message
    hs.timer.doAfter(0, function()
      if action == "default" then
        choose(id)
        return
      end
      picker.hide()
      if action == "on" or action == "off" then
        in_kitty(home, M.command, action)
      elseif action ~= "close" then
        local code_folder = action == "start" and hs.fs.attributes(M.code_folder, "mode") == "directory"
        in_kitty(code_folder and M.code_folder or home, "skein-core", action, id)
      end
    end)
  end

  this = picker.open("agents", html, 612, 680, on_message)
  view = this

  tasks = {}
  ask({ M.command, "status" }, function(status)
    data.status = status
    if not status or status.running ~= "on" then
      update()
      return
    end
    data.loading = true
    update() -- the button does not wait for the agents
    ask({ "skein-core", "agents", "--json", "--all" }, function(agents)
      read_default(function()
        data.loading = false
        data.agents = agents
        update()
      end)
    end)
  end)
end

return M
