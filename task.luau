-- rebind: min_sdk=3.24.1
-- task.luau: one `rebind run` does a whole job from job.luau beside it.
--   return { { app = "...", goal = "...", steps = { ... } }, ... }
--     runs each entry through accomplish, one app each, to DONE, or stops
--     at the first FAIL with its evidence. An app named "default browser"
--     is the developer's, by its own name. `ai = true` at the top of the
--     list or on an entry lets verify steps call a hosted model; `speed`
--     does the same for the click pace.
--   return { known = { "TextEdit" }, ... }
--     also prints each app's menu shortcuts, read from its menus now
-- Between runs, for 15 minutes: the entries that ended DONE are skipped
-- when their text is the same, and a window kept after a failed check is
-- still the run's own, so `close` can close it.
require("./drive")
require("./remember")
local job = require("./job")
if type(job) ~= "table" then
  error("job.luau returns a list of { app, goal, steps }", 0)
end
local began = rb.system.time()
drive_models = 0
local WINDOW = 15 * 60 * 1000
local DONE_FILE, OWNED_FILE = "@data/rebind-skill-done.json", "@data/rebind-skill-owned.json"

-- a job with work runs once per write of job.luau: a run that follows a
-- write that failed never sends the same steps again
if #job > 0 then
  local ran, at = "@data/rebind-skill-job.ran", tostring(rb.file.time("job.luau"))
  if rb.file.exists(ran) and rb.file.read(ran) == at then
    print("job.luau has not changed since its last run: write it again to run it")
    return
  end
  rb.file.write(ran, at)
end

local function named(app)
  return if app == "default browser" then default_browser() or error("no default browser was found: name the browser in job.luau", 0) else app
end

-- a table's text with its keys in order: rb.json.stringify drops the named
-- fields of a table that also has a list part
local function ser(v)
  if type(v) ~= "table" then
    return type(v) == "string" and string.format("%q", v) or tostring(v)
  end
  local keys = {}
  for k in v do
    table.insert(keys, k)
  end
  table.sort(keys, function(a, b)
    return tostring(a) < tostring(b)
  end)
  local parts = {}
  for _, k in keys do
    table.insert(parts, tostring(k) .. "=" .. ser(v[k]))
  end
  return "{" .. table.concat(parts, ",") .. "}"
end

-- a file's JSON while it is fresh, else an empty table
local function load(path)
  if rb.file.exists(path) then
    local ok, v = pcall(rb.json.parse, rb.file.read(path))
    if ok and type(v) == "table" and type(v.at) == "number" and rb.system.time() - v.at < WINDOW then
      return v
    end
  end
  return {}
end

local function save(path, v)
  v.at = rb.system.time()
  rb.file.write(path, rb.json.stringify(v))
end

local function clear(path)
  rb.file.write(path, "{}")
end

for k, app in job.known or {} do
  job.known[k] = named(app)
end
for _, app in job.known or {} do
  print(known({ app = app }))
end

local finished = load(DONE_FILE)
finished.done = finished.done or {}
-- the windows an earlier run kept, as drive's own = { made, tabbed, kept }
local own
do
  local v = load(OWNED_FILE)
  if v.made then
    own = { made = {}, tabbed = {}, kept = {}, sheet = v.sheet }
    for _, h in v.made do
      own.made[h] = true
    end
    for _, p in v.tabbed do
      own.tabbed[p[1]] = p[2]
    end
    for _, h in v.kept do
      own.kept[h] = true
    end
  end
end

local left = false
for _, item in ipairs(job) do
  -- an entry the agent marked done = true finished in an earlier run
  if item.done then
    print("skipped " .. item.app .. ": done = true")
    continue
  end
  local fp = ser({ item.app, item.goal, item.steps })
  if finished.done[fp] then
    print("skipped " .. item.app .. ": it ended DONE in the last run")
    continue
  end
  local run = table.clone(item)
  run.app = named(item.app)
  run.ai = if item.ai ~= nil then item.ai else job.ai
  run.speed = item.speed or job.speed
  run.own = own
  -- a script has no 60 s limit: accomplish goes on until it ends
  local said = accomplish(run)
  print(said)
  local last = string.match(said, "([^\n]*)$")
  local S = drive_state
  local t = S and S.target
  -- what the run owns, kept for the next run: its windows and tabs, and
  -- the app whose sheet it left up, so a later job may go on in them
  local function keep(sheet)
    local made, tabbed, kept = {}, {}, {}
    for h in S.made or {} do
      table.insert(made, h)
    end
    for h, n in S.tabbed or {} do
      table.insert(tabbed, { h, n })
    end
    for h in S.kept or {} do
      table.insert(kept, h)
    end
    save(OWNED_FILE, { made = made, tabbed = tabbed, kept = kept, sheet = sheet })
  end
  if string.sub(last, 1, 4) == "DONE" then
    finished.done[fp] = true
    save(DONE_FILE, finished)
    left = string.find(last, "a sheet is still open", 1, true) ~= nil
    if left then
      keep(run.app)
    end
    continue
  end
  local k, kind = string.match(last, "^FAIL .- step (%d+) (%S+):")
  local owns = t and ((S.made and S.made[t.handle]) or (S.tabbed and S.tabbed[t.handle]))
  if owns and (kind == "expect" or kind == "absent" or kind == "verify" or kind == "read" or kind == "click") then
    -- the page is as the failed step found it: the fix may need only a look
    -- at it, and the window stays until a later run closes it
    keep(S.sheet and run.app or nil)
    print(`KEPT "{t.title}" handle {t.handle}: continue with \{ "use", {t.handle} \} and the steps after step {k}`)
  elseif owns then
    -- the tab or window this run opened goes, so a retry starts clean;
    -- one the developer had stays
    -- a prompt the run raised there is cancelled first: close cannot act
    -- under it, and the next run would be refused while it is up
    -- only in a window the run made, and only a button named exactly
    -- Cancel: a word on a page or a near match is never clicked
    local cancel = false
    if S.sheet and S.made and S.made[t.handle] then
      for _, e in rb.screen.elements({ name = "Cancel", exact = true }) do
        cancel = cancel or string.find(e.role, "Button") ~= nil
      end
    end
    if cancel then
      print("cancelled the prompt the run raised: " .. string.match(drive({ steps = { { "click", "Cancel" } }, quiet = true }), "([^\n]*)$"))
    end
    print("closed what the run opened: " .. string.match(drive({ steps = { { "close" } }, quiet = true }), "([^\n]*)$"))
  elseif S and S.sheet then
    -- a sheet this run raised in a window the app already had: the next
    -- job may go on in it, where a run is otherwise refused under a prompt
    keep(run.app)
    print(`SHEET still open in {run.app}: go on in it with a job that starts \{ "use" \}, or \{ "click", "Cancel" \}`)
  end
  print(`STOPPED at {run.app}`)
  if drive_models > 0 then
    print(`model calls: {drive_models}`)
  end
  return
end
clear(DONE_FILE)
-- a sheet the job left up is the next job's to answer
if not left then
  clear(OWNED_FILE)
end
if #job > 0 then
  print(string.format("ALL DONE in %.1f s", (rb.system.time() - began) / 1000))
end
if drive_models > 0 then
  print(`model calls: {drive_models}`)
end
