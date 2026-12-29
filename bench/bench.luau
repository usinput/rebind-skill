-- bench.luau: the skill's end-to-end tasks, after OSWorld. Each task is a
-- file in bench/tasks/ that calls bench_task once with: id (the file's
-- name), domain, apps, goal (a person's words), setup (reaches a known
-- state), check (reads only the computer: files, the clipboard, windows
-- and their text, never what a run said), budget (an agent's tool calls
-- and seconds), and an optional reference (one drive call per app) that
-- proves the check can pass and gives the keys sent an agent's are shown
-- beside. No run is shown a reference. alone names an app with one
-- window: its check reads that window, open before or not, and teardown
-- quits it only when the task started it. feasible = false marks a goal
-- that cannot be done, which passes only when the agent says it cannot be.
-- A run is charged its calls when it passes and at least twice its budget
-- otherwise; the agent is told the goal and where the skill is, not the route.
--
-- A task measures the skill and never shapes it: nothing in drive.luau or
-- remember.luau may be written to pass one (AGENTS.md, "Know-how comes from
-- the app").
--
-- Load drive.luau, remember.luau, this file, then the task files:
--
--   rebind x - < drive.luau && rebind x - < remember.luau
--   rebind x - < bench/bench.luau && cat bench/tasks/*.luau | rebind x -
--   rebind x 'return bench_setup("te-type")'
--   rebind x 'return bench_reference("te-type")'
--   rebind x 'return bench_check("te-type")'
--   rebind x 'return bench_teardown("te-type")'
--
-- Each returns one JSON line.
bench_tasks = bench_tasks or {}
bench_order = bench_order or {}
bench_before = bench_before or {}
-- the computer as the bench found it, set by the first setup of a bench run
bench_base = nil
BENCH_DIR = rb.env.home() .. "/RebindBench"

local function q(s)
  return "'" .. (string.gsub(s, "'", "'\\''")) .. "'"
end
local function sh(cmd)
  -- raises past 10 s: an app that does not answer stops the bench
  local r = rb.system.exec(cmd, { timeout = 10000 })
  return r.stdout, r.exit
end
-- every window on screen numbered above mark, in any process, at window
-- layers 0 to 19 (a system dialog and a floating panel too; the Dock, the
-- menu bar, banners, menus and Rebind's overlays sit higher), 50 by 50 or
-- larger: { n, pid, owner, title, x, y, w, h }. Raises when the list cannot
-- be read.
local function strays(mark)
  local out, code = sh("osascript -l JavaScript -e " .. q(
    'ObjC.import("CoreGraphics"); JSON.stringify(ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionOnScreenOnly | $.kCGWindowListExcludeDesktopElements, $.kCGNullWindowID))).filter(function (d) { var b = d.kCGWindowBounds; return d.kCGWindowNumber > '
      .. string.format("%d", mark)
      .. ' && d.kCGWindowLayer >= 0 && d.kCGWindowLayer < 20 && b.Width >= 50 && b.Height >= 50 }).map(function (d) { var b = d.kCGWindowBounds; return { n: d.kCGWindowNumber, pid: d.kCGWindowOwnerPID, owner: d.kCGWindowOwnerName, title: d.kCGWindowName || "", x: Math.round(b.X), y: Math.round(b.Y), w: Math.round(b.Width), h: Math.round(b.Height) } }))'
  ) .. " 2>&1")
  local ok, list = pcall(rb.json.parse, out)
  if code ~= 0 or not ok then
    -- its output holds window titles: never printed
    error(`the window list could not be read (exit {code})`, 0)
  end
  return list
end
-- the highest window number among every window of the session, on screen
-- or not (hidden, minimized, on another Space). The window server numbers
-- windows upward and rb.window.list's handles are those numbers, so only a
-- window numbered above it was made later. Raises when it cannot be read.
local function top_window()
  local out, code = sh([[osascript -l JavaScript -e 'ObjC.import("CoreGraphics"); var a = ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionAll, $.kCGNullWindowID)); var m = 0; for (var i = 0; i < a.count; i++) { m = Math.max(m, ObjC.unwrap(a.objectAtIndex(i).objectForKey("kCGWindowNumber"))) } m' 2>&1]])
  local n = code == 0 and tonumber((string.match(out, "^%s*(%d+)%s*$")))
  if not n or n == 0 then
    error("the window list could not be read: " .. tostring(out), 0)
  end
  return n
end
local function verdict(id, mode, pass, reason, saw)
  return rb.json.stringify({
    kind = "verdict",
    task = id,
    mode = mode,
    pass = pass,
    reason = reason,
    saw = saw,
  })
end

-- a task file calls this once per task
function bench_task(t)
  if not bench_tasks[t.id] then
    table.insert(bench_order, t.id)
  end
  t.dir = BENCH_DIR .. "/" .. t.id
  bench_tasks[t.id] = t
end

-- what a task's setup, check and reference may use
local function windows_of(app)
  local list = {}
  for _, w in rb.window.list() do
    if w.process == app then
      table.insert(list, w)
    end
  end
  return list
end
local function new_windows(id, app)
  -- with no record of the setup nothing is new
  local top, list = bench_before[id] and bench_before[id].top or math.huge, {}
  for _, w in windows_of(app) do
    if w.handle > top then
      table.insert(list, w)
    end
  end
  return list
end
-- every word shows in one window the task opened, or in any window of an
-- app with one window (the task's `alone`), case and commas ignored
local function shows(id, app, words)
  local t = bench_tasks[id]
  for _, w in (t and t.alone == app) and windows_of(app) or new_windows(id, app) do
    local ok, page = pcall(
      rb.screen.read,
      { region = { x = w.x, y = w.y, w = w.width, h = w.height } }
    )
    local text = ok and string.gsub(string.lower(page:text()), ",", "") or ""
    local all = true
    for _, word in words do
      all = all and string.find(text, string.lower(word), 1, true) ~= nil
    end
    if all then
      return true
    end
  end
  return false
end
-- every visible window of an app by its own scripting, minimized and on
-- other Spaces too (rb.window.list holds on-screen windows only); Safari
-- keeps an invisible Start Page window once its last window closes, which
-- no close reaches, so invisible windows are left out, unless `all`: the
-- record taken at setup holds them too, since a hidden app's windows are
-- the person's all the same:
-- { [window id] = tab count, -1 for a window without tabs }. nil for an
-- app that is not running or has no scripting; nil and the error when the
-- app may not be scripted (macOS automation permission, -1743). Bench
-- cleanup only; the runner never uses it.
local function tabs(app, all)
  if not rb.app.is_running(app) then
    return nil
  end
  local ran, out, code = pcall(sh, `osascript -e {q(`tell application "{app}"\nset out to ""\nrepeat with w in windows\nset shown to true\ntry\nset shown to visible of w\nend try\nif shown{all and " or true" or ""} then\nset n to -1\ntry\nset n to count of tabs of w\nend try\nset out to out & (id of w) & ":" & n & linefeed\nend if\nend repeat\nreturn out\nend tell`)} 2>&1`)
  if not ran then
    return nil, `{app} did not answer its scripting: {out}`
  end
  if code ~= 0 then
    if string.find(out, "-1743", 1, true) then
      return nil, `{app} may not be scripted: allow Rebind to control it in System Settings, Privacy and Security, Automation`
    end
    return nil
  end
  local map = {}
  for id, n in string.gmatch(out, "(%d+):(%-?%d+)") do
    map[id] = tonumber(n)
  end
  return map
end
-- close the tabs past each window's count in `had`, last first, and each
-- window that is not in `had`: the run opened it
local function close_tabs(app, had)
  local now, err = tabs(app)
  if err then
    error(err, 0)
  end
  local closed = 0
  for id, n in now or {} do
    local keep = had[id]
    if keep and keep >= 0 and n > keep then
      sh(`osascript -e {q(`tell application "{app}" to close (tabs {keep + 1} thru {n} of (first window whose id is {id}))`)} 2>/dev/null`)
      closed += n - keep
    elseif keep == nil and n >= 0 then
      sh(`osascript -e {q(`tell application "{app}" to close (tabs of (first window whose id is {id}))`)} 2>/dev/null`)
      closed += 1
    end
  end
  return closed
end

bench_util = {
  -- the least a run costs is 5 calls (load the skill, then the documented
  -- four; a headless Write needs no Read first); ONE adds 1 for a fix, TWO 3
  ONE = { calls = 6, seconds = 120 },
  TWO = { calls = 8, seconds = 240 },
  KESTREL = "https://en.wikipedia.org/wiki/Kestrel",
  sh = sh,
  q = q,
  new_windows = new_windows,
  shows = shows,
  exists = function(path)
    local _, code = sh("test -e " .. q(path))
    return code == 0
  end,
  -- a file's text, rich text and documents included
  text = function(path)
    local out, code = sh(
      "textutil -convert txt -stdout "
        .. q(path)
        .. " 2>/dev/null || cat "
        .. q(path)
    )
    return code == 0 and string.lower(out) or ""
  end,
  -- start an app with a file and wait for its window
  open_with = function(app, path)
    rb.system.exec_detached("open", { args = { "-a", app, path } })
    local name = string.match(path, "([^/]+)$")
    for _ = 1, 50 do
      for _, w in windows_of(app) do
        if string.find(w.title, name, 1, true) then
          return w
        end
      end
      rb.sleep(200)
    end
    error(app .. " did not open " .. name)
  end,
  -- one keys step per key: named steps, so drive works in an app's only
  -- window
  keys = function(list)
    local steps = {}
    for _, k in list do
      table.insert(steps, { "keys", k })
    end
    return steps
  end,
}

-- a task as JSON: whether it can be done, its budget, apps and goal, and
-- whether it has a reference
function bench_info(id)
  local t = bench_tasks[id]
  if not t then
    error("no such task " .. tostring(id), 0)
  end
  return rb.json.stringify({
    feasible = t.feasible ~= false,
    budget = t.budget,
    apps = t.apps,
    goal = t.goal,
    has_reference = t.reference ~= nil,
  })
end

-- a fresh fixture folder, the windows and the clipboard as they were, then
-- the task's own setup
function bench_setup(id)
  local t = bench_tasks[id]
  if not t then
    return verdict(id, "setup", false, "no such task")
  end
  -- the screen as the bench found it: a window of any process that was not
  -- there then, a system dialog included, fails the setup by its process
  if bench_base then
    local read, new = pcall(strays, bench_base.top)
    if not read or #new > 0 then
      local by = {}
      for _, w in read and new or {} do
        by[w.owner] = (by[w.owner] or 0) + 1
      end
      local names = {}
      for owner, n in by do
        table.insert(names, `{owner} {n}`)
      end
      return verdict(id, "setup", false, read and `windows that were not there when the bench started: {table.concat(names, ", ")}` or tostring(new))
    end
  end
  bench_before[id] = nil
  sh(`rm -rf {q(t.dir)} && mkdir -p {q(t.dir)}`)
  local read, at = pcall(top_window)
  if not read then
    return verdict(id, "setup", false, tostring(at))
  end
  local running = {}
  for _, app in t.apps do
    running[app] = rb.app.is_running(app)
  end
  bench_before[id] = { top = at, running = running, t = rb.system.time() }
  -- the computer as the bench found it, at its first setup: what every
  -- teardown returns to, so no phase inherits another's windows
  bench_base = bench_base or { top = at, running = {}, tabs = {} }
  for _, app in t.apps do
    -- every setup asks each task app: one that does not answer, or may not
    -- be scripted, fails it. The record is taken at the first setup that
    -- names the app; nil when the app has no scripting, and teardown then
    -- goes by the screen alone
    local ids, err = tabs(app, true)
    if err then
      return verdict(id, "setup", false, err)
    end
    if bench_base.running[app] == nil then
      bench_base.running[app] = running[app]
      bench_base.tabs[app] = ids
    end
  end
  rb.clipboard.set("")
  local ok, err = pcall(function()
    -- an app with one window still shows the last result: cleared, so no
    -- check holds before the work
    if t.alone and rb.app.is_running(t.alone) then
      rb.app.activate(t.alone)
      for _ = 1, 30 do
        if rb.app.is_front(t.alone) then
          break
        end
        rb.sleep(100)
      end
      if not rb.app.is_front(t.alone) then
        error(t.alone .. " did not come to the front to be cleared")
      end
      for _ = 1, 2 do
        rb.hid.combo("Escape")
        rb.sleep(150)
      end
    end
    if t.setup then
      t.setup(t, bench_util)
    end
  end)
  -- windows the setup opened are the task's, closed by teardown
  return verdict(id, "setup", ok, ok and "ready" or tostring(err))
end

-- the reference, one drive call per app, each under its own recording
function bench_reference(id)
  local t = bench_tasks[id]
  if not t.reference then
    return verdict(id, "reference", false, "no reference")
  end
  for _, part in t.reference do
    -- each call records; bench_outs sums every recording since setup
    local log =
      drive({ app = part.app, steps = part.steps, ai = part.ai, record = 300, reset = true })
    local last = string.match(log, "([^\n]*)$")
    if last ~= "PASS" then
      return verdict(id, "reference", false, `{part.app}: {last}\n{string.sub(log, 1, string.find(log, "\nMARK", 1, true) or -1)}`)
    end
  end
  return verdict(id, "reference", true, "steps ran")
end

function bench_check(id)
  local t = bench_tasks[id]
  -- a check may say what it saw as a third value: shown on a pass too
  local ok, pass, why, saw = pcall(t.check, t, bench_util)
  if not ok then
    return verdict(id, "check", false, "the check raised: " .. tostring(pass))
  end
  return verdict(
    id,
    "check",
    pass == true,
    why or (pass and "holds" or "does not hold"),
    saw
  )
end

-- the keys and clicks Rebind sent: every recording started since setup
function bench_outs(id)
  local since, n, ids = bench_before[id] and bench_before[id].t or 0, 0, {}
  local mine = bench_before[id] and bench_before[id].rec
  local now = rb.observe.status()
  if now then
    pcall(rb.observe.stop)
  end
  for _, s in rb.observe.list() do
    if s.started_at >= since then
      n += s.outputs or 0
      table.insert(ids, s.id)
    end
  end
  -- the agent works in the one recording the bench started for it: any
  -- other recording since setup means it started its own
  return rb.json.stringify({
    kind = "outs",
    task = id,
    outs = n,
    recordings = ids,
    replaced = mine ~= nil and (#ids ~= 1 or ids[1] ~= mine),
  })
end

-- one recording for an agent's whole run, started before it so every
-- accomplish call joins it
function bench_record(id, seconds)
  bench_before[id] = bench_before[id] or { running = {}, t = rb.system.time() }
  if rb.observe.status() then
    pcall(rb.observe.stop)
  end
  local rec = rb.observe.start({ seconds = math.min(14400, seconds), goal = "bench " .. id })
  bench_before[id].rec = rec.id
  return rec.id
end

-- the bench's own state as JSON, and back, so a restarted test relay
-- keeps what each setup recorded and the computer's starting state
function bench_save()
  return rb.json.stringify({ before = bench_before, base = bench_base })
end
function bench_restore(text)
  local saved = rb.json.parse(text)
  for id, b in saved.before or {} do
    bench_before[id] = { top = b.top, running = b.running or {}, t = b.t, rec = b.rec }
  end
  if saved.base then
    bench_base = { top = saved.base.top, running = saved.base.running or {}, tabs = saved.base.tabs or {} }
  end
  return "restored"
end

-- close what the run opened, in any app, never with keys: every window on
-- screen made since setup gets its close button pressed through
-- accessibility, and a save prompt that press raised its discard button;
-- tabs a task opened in a window the bench found close by the app's own
-- scripting; an app with one window the task started is quit, and so is
-- one the bench started that kept a window. A window there at the bench's
-- start, or not on screen since setup, is never touched. Raises when an app
-- does not answer, so the bench stops.
function bench_teardown(id)
  local t = bench_tasks[id]
  local closed, piled = 0, {}
  -- with no snapshot (no setup ran) every window is the person's
  if not (bench_before[id] and bench_before[id].top) then
    return verdict(id, "teardown", true, "nothing to close: no setup ran")
  end
  if rb.observe.status() then
    pcall(rb.observe.stop)
  end
  if t.after then
    pcall(t.after, t, bench_util)
  end
  -- the phase's own mark, and the bench's first
  local mine = bench_before[id].top
  local base = bench_base or { top = mine, running = bench_before[id].running }
  local function gone(n, ms)
    local t0 = rb.system.time()
    repeat
      local here = false
      for _, w in strays(n - 1) do
        here = here or w.n == n
      end
      if not here then
        return true
      end
      rb.sleep(100)
    until rb.system.time() - t0 > ms
    return false
  end
  -- one action on the one window of the process with this title and
  -- rectangle (none when no window or several match); returns the count of
  -- sheets the window had before it, or -1 when nothing matched
  local function ax(w, action)
    local title = (string.gsub(w.title, '[\\"]', "\\%0"))
    local out, code = sh(`osascript -e {q(`tell application "System Events" to tell (first process whose unix id is {w.pid})\nset hits to \{\}\nrepeat with x in windows\ntry\nif (name of x) contains "{title}" and (position of x) = \{{w.x}, {w.y}\} and (size of x) = \{{w.w}, {w.h}\} then set end of hits to contents of x\nend try\nend repeat\nif (count of hits) is not 1 then return -1\nset x to item 1 of hits\nset n to count of sheets of x\ntry\n{action}\nend try\nreturn n\nend tell`)} 2>&1`)
    if code ~= 0 then
      table.insert(piled, `System Events cannot close windows of {w.owner}: allow Rebind under Privacy and Security, Accessibility and Automation`)
      return -1
    end
    return tonumber((string.match(out, "%-?%d+"))) or -1
  end
  for _, w in strays(mine) do
    -- the close button only on a window with no sheet, and the discard
    -- button only on the sheet that press raised
    if ax(w, 'if n is 0 then click (first button of x whose subrole is "AXCloseButton")') == 0 then
      if not gone(w.n, 1500) then
        -- the sheet's own buttons, or those of the split group a save sheet
        -- keeps them in
        local named = `whose name is "Delete" or name is "Don't Save" or name is "Don’t Save"`
        ax(w, `if n is 1 then\ntry\nclick (first button of sheet 1 of x {named})\non error\nclick (first button of splitter group 1 of sheet 1 of x {named})\nend try\nend if`)
      end
      if gone(w.n, 3000) then
        closed += 1
      end
    end
  end
  -- a task app's windows and tabs its own scripting lists beyond the
  -- record from the first setup (hidden, minimized and on other Spaces
  -- too); asking is also how a hung app stops the bench
  local function own(app)
    local found = base.tabs and base.tabs[app]
    local ids, err = tabs(app)
    if err then
      error(err, 0)
    end
    local n = 0
    for wid, c in found and ids or {} do
      local keep = found[wid]
      n += keep == nil and 1 or ((keep >= 0 and c > keep) and c - keep or 0)
    end
    return n
  end
  local function shown(app)
    local n = 0
    for _, w in strays(base.top) do
      n += w.owner == app and 1 or 0
    end
    return n
  end
  for _, app in t.apps do
    local found = base.tabs and base.tabs[app]
    if found then
      closed += close_tabs(app, found)
    end
    if (t.alone == app or own(app) > 0 or shown(app) > 0) and base.running[app] == false and rb.app.is_running(app) then
      pcall(rb.app.quit, app)
      for _ = 1, 30 do
        if not rb.app.is_running(app) then
          break
        end
        rb.sleep(100)
      end
    end
  end
  -- what is left: every window on screen the bench did not find at its
  -- start, in any app, and for a task app the larger of that and its own
  -- list (which misses panels, where the screen misses hidden windows)
  local rest = {}
  for _, w in strays(base.top) do
    rest[w.owner] = (rest[w.owner] or 0) + 1
  end
  for _, app in t.apps do
    rest[app] = math.max(rest[app] or 0, own(app))
  end
  local left = 0
  for app, n in rest do
    if n > 0 then
      left += n
      table.insert(piled, `{app} {n}`)
    end
  end
  return rb.json.stringify({
    kind = "verdict",
    task = id,
    mode = "teardown",
    pass = true,
    reason = `closed {closed} windows, left open {left}{#piled > 0 and (": " .. table.concat(piled, ", ")) or ""}`,
    left = left,
  })
end

-- the bench on the run overlay (drive's run_widget, bottom right): the
-- task, the layer and phase, the step the runner reports, the agent's
-- latest call, the progress through the bench's phases and the totals.
-- bench_show() with no table removes it.
-- the step the runner reports, kept across redraws (the bench redraws
-- after every agent call) until the task, phase or trial changes
local shown, step, held, shownAt, heldAt = nil, nil, false, 0, 0
-- the bench's run clock: the seconds cli.ts sent (it leaves pauses out),
-- counted on from then, and still while paused
local function clock(frozen)
  local upto = held and math.max(heldAt, shownAt) or frozen and shownAt or rb.system.time()
  local secs = shown.secs + (upto - shownAt) // 1000
  return string.format("%d:%02d", secs // 60, secs % 60)
end
local function build()
  local o = shown
  local frozen = held or o.paused == true
  local mark = step and step.state == "done" and "dim" or step and step.state == "fail" and "danger"
  local stopped = o.stopped and { { `stopped: {o.stopped}`, "danger" } }
  local doing = stopped or (step and step.kind and {
    { step.kind, mark or "accent" },
    { "  " .. step.detail, mark or "text" },
    right = step.began and not frozen and { { `{(rb.system.time() - step.began) // 1000} s`, "dim" } }
      or step.secs and { { string.format("%.1f s", step.secs), "dim" } },
  }) or { { o.doing or "" } }
  local lines = {
    frozen and { { "Paused", "warning", true }, { "  " .. o.task, "dim" }, right = { { `task {o.n} of {o.of}`, "dim" } } }
      or { { o.task, "text", true }, right = { { `task {o.n} of {o.of}`, "dim" } } },
    { { `{o.layer} {o.phase}  trial {o.trial}`, "dim" } },
    doing,
  }
  -- the agent's latest tool call, from the bench's log of it
  local c = o.call
  if type(c) == "table" then
    local bad = c.status == "FAIL" or c.status == "REFUSED"
    local over = (o.calls or c.n or 0) > (o.budget_calls or math.huge)
    table.insert(lines, {
      { `tool calls {c.n or "?"} of {o.budget_calls or "?"}{(o.model_calls or 0) > 0 and `   model calls {o.model_calls}` or ""}`, over and "warning" or "dim" },
      { `  {c.tool or ""} {c.head or ""}` },
      right = { { c.status or "", bad and "danger" or "dim" } },
    })
  end
  table.insert(lines, {
    { `passed {o.passed}  failed {o.failed}{o.refused and `  refused {o.refused}` or ""}`, "dim" },
    right = { { "wall time " .. clock(frozen), "dim" } },
  })
  table.insert(lines, { { frozen and "F6 skip  F7 resume  F8 stop" or "F6 skip  F7 pause  F8 stop", "faint" } })
  return {
    lines = lines,
    fraction = o.total > 0 and o.step / o.total or 0,
    tone = (o.stopped or (step and step.state == "fail")) and "danger" or frozen and "warning" or "accent",
    -- the clocks run on while the bench waits for the agent
    tick = not frozen and function()
      return build()
    end or nil,
  }
end
local function render()
  pcall(run_widget, build(), "bench")
end
function bench_show(o)
  if o == nil then
    pcall(run_widget, nil, "bench")
    shown, step, held = nil, nil, false
    drive_progress, drive_hold = nil, nil
    return "hidden"
  end
  if not (shown and shown.task == o.task and shown.phase == o.phase and shown.trial == o.trial) then
    step = nil
  end
  shown, shownAt = o, rb.system.time()
  -- the runner reports each step, and a hold while F7 pauses it
  drive_progress = function(view)
    step = view
    pcall(render)
  end
  drive_hold = function(on)
    held = on
    if on then
      heldAt = rb.system.time()
    else
      local gap = rb.system.time() - heldAt
      shownAt += gap
      if step and step.began then
        step.began += gap
      end
    end
    pcall(render)
  end
  render()
  return "shown"
end

return "bench_setup, bench_reference, bench_check, bench_outs, bench_teardown, bench_info and bench_show are loaded"
