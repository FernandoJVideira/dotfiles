-- The Agents card: whether the AI integration is on, the agents that skein-core finds, and a button that
-- turns it on or off with `skein-ai` in Kitty. Opened by `open -g hammerspoon://agents`, from the Skein
-- icon's menu. It asks only when it opens: no timer, no background process.
local picker = require("theme_picker") -- the window, the colors and the PATH

local M = {}

local home = os.getenv("HOME")
M.command = home .. "/.local/bin/skein-ai"
M.html_file = hs.configdir .. "/agents_card.html"

local view
local tasks = {} -- kept, so that a running one is not collected

local function render(data)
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
  html = html:gsub("/%*VARS%*/", function() return vars end)
  return (html:gsub("/%*DATA%*/ null", function() return json end))
end

-- runs `args` with the PATH of the shells; done(table) gets the JSON it printed, or nil
local function ask(args, done)
  local task = hs.task.new("/usr/bin/env", function(code, out)
    local ok, result = false, nil
    if code == 0 then
      ok, result = pcall(hs.json.decode, out)
    end
    done(ok and type(result) == "table" and result or nil)
  end, { "PATH=" .. picker.path, table.unpack(args) })
  tasks[task] = true
  task:start()
end

local function switch(want)
  hs.task.new("/usr/bin/open", nil, {
    "-na", "kitty", "--args", "--hold", "/usr/bin/env", "PATH=" .. picker.path, M.command, want,
  }):start()
end

local function on_message(message)
  local action = (message.body or {}).action
  if action ~= "close" and action ~= "on" and action ~= "off" then
    return
  end
  -- on the next turn: this runs inside the page's own message
  hs.timer.doAfter(0, function()
    picker.hide()
    if action ~= "close" then
      switch(action)
    end
  end)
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
  local this = picker.open("agents", html, 612, 620, on_message)
  view = this

  -- an answer for a card that was closed meanwhile is dropped
  local function update(data)
    if view == this and this:hswindow() then
      this:html(render(data))
    end
  end

  tasks = {}
  ask({ M.command, "status" }, function(status)
    local data = { status = status }
    if not status or status.running ~= "on" then
      update(data)
      return
    end
    data.loading = true
    update(data) -- the button does not wait for the agents
    ask({ "skein-core", "agents", "--json", "--all" }, function(agents)
      data.loading = false
      data.agents = agents
      update(data)
    end)
  end)
end

return M
