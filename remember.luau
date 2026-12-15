-- remember.luau: accomplish, which sends a task's steps through drive, and
-- known, which prints an app's menu shortcuts. The one thing kept between
-- runs is each app's shortcut list, for when the app is not running. Load
-- it after drive.luau:
--
--   rebind x - < drive.luau && rebind x - < remember.luau
--   rebind x 'return known({ app = "TextEdit" })'
if type(drive) ~= "function" then
  return "FAIL load drive.luau first: remember.luau runs every step through it"
end

local KEY = "menu shortcuts"

local function quoted(s)
  return "'" .. (string.gsub(s, "'", "'\\''")) .. "'"
end

-- The store: one JSONL file beside Rebind's scripts folder, or the path in
-- REBIND_MEMORY in Rebind's environment (a test's own store). A line of
-- kind "fact" and key "menu shortcuts" holds one app's list; every other
-- line is written back as it was. It is read in whole-line slices under
-- 64 KB, the most one shell call returns, and written whole through a
-- POSIX shell, so only on macOS.
local function store_path()
  local moved = rb.env.get("REBIND_MEMORY")
  if moved and moved ~= "" then
    return moved
  end
  return rb.env.home() .. "/Library/Application Support/Rebind/memory.jsonl"
end

-- every line of the store as text; nil when it could not be read
local function read_lines(path)
  local here, there = pcall(rb.system.exec, `test -e {quoted(path)}`)
  if here and there.exit ~= 0 then
    return {}
  end
  local lines, k = {}, 1
  while true do
    local got, res = pcall(rb.system.exec, `LC_ALL=C awk -v s={k} 'NR>=s \{ n += length($0) + 1; if (n > 60000 && NR > s) exit; print \}' {quoted(path)}`)
    if not got or res.exit ~= 0 then
      return nil
    end
    if res.stdout == "" then
      return lines
    end
    for text in string.gmatch(res.stdout, "[^\n]+") do
      table.insert(lines, text)
    end
    k += select(2, string.gsub(res.stdout, "\n", "")) + 1
  end
end

-- an app's shortcut line, parsed; nil for any other line
local function list_of(text, app)
  local ok, v = pcall(rb.json.parse, text)
  if ok and type(v) == "table" and v.v == 4 and v.kind == "fact" and v.key == KEY and v.app == app and type(v.value) == "string" then
    return v
  end
  return nil
end

local function stored(app)
  if rb.info.platform ~= "macos" then
    return nil
  end
  local best
  for _, text in read_lines(store_path()) or {} do
    local v = list_of(text, app)
    if v and (not best or (tonumber(v.at) or 0) >= (tonumber(best.at) or 0)) then
      best = v
    end
  end
  return best and best.value
end

-- the app's list replaces its old one; the store is rewritten whole through
-- a temporary file. Ceiling: the lines go as shell arguments, about 1 MB.
local function store(app, value)
  local path = store_path()
  local lines = rb.info.platform == "macos" and read_lines(path)
  if not lines then
    return
  end
  local args = {}
  for _, text in lines do
    if not list_of(text, app) then
      table.insert(args, quoted(text))
    end
  end
  local line = rb.json.stringify({ v = 4, kind = "fact", app = app, key = KEY, value = value, at = rb.system.time() })
  table.insert(args, quoted((string.gsub(line, "\n%s*", ""))))
  local dir = string.match(path, "^(.*)/[^/]*$") or "."
  pcall(rb.system.exec, `mkdir -p {quoted(dir)} && printf '%s\\n' {table.concat(args, " ")} > {quoted(path .. ".tmp")} && mv {quoted(path .. ".tmp")} {quoted(path)}`)
end

-- The app's menu shortcuts read now, a line per item ("Format > Font >
-- Bold: LMeta+B"), and whether the read was whole. An item named by an
-- open window's whole title (a Window menu lists the documents) is the
-- person's, and so is one holding a word of the task's `values`: both are
-- left out. nil for an app that is not running. Ceiling: the list is one
-- store line, which must fit in one read of the store, so it keeps whole
-- items up to 50,000 bytes.
local function read_live(app, values)
  local ok, items, status = pcall(rb.app.shortcuts, app)
  if not ok then
    return nil
  end
  local words = {}
  for _, v in values or {} do
    for w in string.gmatch(string.lower(tostring(v)), "%w+") do
      words[w] = #w >= 4 or string.find(w, "%d") ~= nil or nil
    end
  end
  local titles, lines, have, size = {}, {}, {}, 0
  for _, w in rb.window.list() do
    titles[w.title] = true
  end
  for _, item in items do
    local last = string.match(item.menu, ".* > (.*)$") or item.menu
    local line = `{item.menu}: {item.keys}`
    local named = titles[last]
    for w in string.gmatch(string.lower(last), "%w+") do
      named = named or words[w]
    end
    if not have[item.menu] and not named and size + #line < 50000 then
      have[item.menu] = true
      size += #line + 1
      table.insert(lines, line)
    end
  end
  return lines, status == nil
end

-- read live; a whole, non-empty read replaces the stored list. The list
-- that holds, or nil.
local function refresh(app, values)
  local live, whole = read_live(app, values)
  if live and whole and #live > 0 then
    local value = table.concat(live, "\n")
    store(app, value)
    return value
  end
  return stored(app)
end

function known(o)
  if type(o) ~= "table" or type(o.app) ~= "string" then
    return "FAIL known takes { app }"
  end
  local value = refresh(o.app)
  if not value then
    return `no menu shortcuts are known for {o.app} yet`
  end
  local out = { `menu shortcuts of {o.app}, each sent with \{ "keys", <chord> \}:` }
  for line in string.gmatch(value, "[^\n]+") do
    table.insert(out, "  " .. line)
  end
  return table.concat(out, "\n")
end

-- One call that does a task: it starts a recording or joins the one
-- running, then drives each step in order, one drive call per step, and
-- stops at the first that fails. The recording is never stopped here: it
-- runs until the agent stops it or its seconds run out.
function accomplish(o)
  if type(o) ~= "table" or type(o.app) ~= "string" or type(o.goal) ~= "string" or o.goal == "" then
    return "FAIL accomplish needs { app, goal, steps } (the goal in a person's words)"
  end
  if type(o.steps) ~= "table" or #o.steps == 0 then
    return "NEED steps: write them with drive's steps and the shortcuts below\n" .. known({ app = o.app })
  end
  local began, out, rec = rb.system.time(), {}, nil
  local now = rb.observe.status()
  if now then
    -- joined, never stopped; drive's leftover handle on it is let go
    rec = now.id
    if drive_state and drive_state.rec and drive_state.rec.id == now.id then
      drive_state.rec = nil
    end
    table.insert(out, `recording {rec} (joined)`)
  else
    local ok, r = pcall(rb.observe.start, { seconds = 1800, goal = string.sub(o.goal, 1, 200) })
    if not ok then
      return "FAIL no recording could start: " .. tostring(r)
    end
    rec = r.id
    table.insert(out, `recording {rec}: it records every key until it is stopped (rb.observe.stop()) or its 1800 s run out`)
  end
  local verdict, values = "DONE", {}
  for k, st in ipairs(o.steps) do
    if type(st) == "table" and (st[1] == "type" or st[1] == "paste") then
      table.insert(values, st[2])
    end
    local log = drive({ app = k == 1 and o.app or nil, steps = { st }, quiet = true })
    local last = string.match(log, "([^\n]*)$")
    if last ~= "PASS" then
      table.insert(out, `step {k} {type(st) == "table" and st[1] or "function"}: {last}`)
      -- what the window held, so the fix needs no call to look
      for _, key in { "  controls of", "  shows" } do
        local found
        for line in string.gmatch(log, "[^\n]+") do
          found = string.sub(line, 1, #key) == key and line or found
        end
        if found then
          table.insert(out, found)
        end
      end
      verdict = "FAIL"
      break
    end
  end
  -- the app runs now: one that was closed when the job began, and so has
  -- no stored list, gets one for next time. An app with a list pays nothing.
  if rb.info.platform == "macos" and not stored(o.app) then
    refresh(o.app, values)
  end
  -- the task's failure shows on the run overlay in red for 5 s; drive
  -- calls inside accomplish stay quiet
  if verdict == "FAIL" and not drive_progress and run_widget then
    local token = {}
    pcall(run_widget, { lines = { { { "Rebind is controlling " .. o.app, "text", true } }, { { "FAIL " .. o.goal, "danger" } } }, fraction = 1, tone = "danger" }, token)
    pcall(rb.after, 5000, function()
      pcall(run_widget, nil, token)
    end)
  end
  -- an entry of use steps alone took a window and did nothing with it
  local idle = verdict == "DONE"
  for _, st in o.steps do
    idle = idle and type(st) == "table" and st[1] == "use"
  end
  table.insert(out, string.format("%s %s: %d s", verdict, rec, math.floor((rb.system.time() - began) / 1000 + 0.5))
    .. (idle and ", nothing sent" or "")
    .. (verdict == "DONE" and drive_state and drive_state.sheet and ", a sheet is still open" or ""))
  return table.concat(out, "\n")
end

return "known({ app }) and accomplish({ app, goal, steps }) are loaded"
