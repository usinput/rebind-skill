-- drive.luau: carry out an on-screen task against one app from `rebind x`,
-- by named steps. It returns its whole log: the state after every step,
-- what the recording holds, and PASS or FAIL on the last line.
--
--   rebind x - < drive.luau
--   rebind x 'return drive({ app = "TextEdit", record = 600, steps = { {"new"}, {"type", "hello"}, {"expect", "hello"}, {"close"} } })'
--
-- A step may also be a function, for anything the named steps do not do.
local MAC = rb.info.platform == "macos"
local MOD = MAC and "LMeta" or "LCtrl"
local DISCARD = { "Delete", "Don't Save", "Don’t Save", "Discard", "Don't save", "No" }
-- names a near-match click never takes
local RISKY = { "delete", "remove", "erase", "discard", "don't save", "don’t save", "send", "pay", "buy", "format", "reset", "overwrite", "replace", "sign out", "log out", "quit" }
local BUDGET = 45
-- steps that send input and need no look at the screen before the next one
local BLIND = { keys = true, type = true, paste = true, menu = true }

-- a text cut to its head and its tail, white space folded
local function ends(t, head, tail)
  t = (string.gsub(t, "%s+", " "))
  return #t <= head + tail and t or (string.sub(t, 1, head) .. " ... " .. string.sub(t, -tail))
end

local function run(task, S, out)
  -- a caller with less of its chunk left passes budget (seconds)
  local deadline = os.clock() + math.min(BUDGET, task.budget or BUDGET)
  local sent = {}
  -- fast: a click glides not at all and holds 20 ms; speed = "human" is the old pace
  local human = task.speed == "human"
  local function say(...)
    table.insert(out, table.concat({ ... }, " "))
  end
  -- a call replaced by a later one with reset = true stops here
  local function current()
    if S.abandoned then
      error("this run was replaced by a later call with reset = true")
    end
  end
  local function wait(ms, fn)
    local stop = os.clock() + ms / 1000
    while true do
      current()
      local v = fn()
      if v then
        return v
      end
      if os.clock() >= deadline then
        error("out of time: one call has " .. math.floor(math.min(BUDGET, task.budget or BUDGET)) .. " seconds; continue with drive({})")
      end
      if os.clock() >= stop then
        return nil
      end
      rb.sleep(100)
    end
  end
  local function windows()
    local list = {}
    for _, w in rb.window.list() do
      if w.process == S.proc then
        table.insert(list, w)
      end
    end
    return list
  end
  local function entry(handle)
    for _, w in rb.window.list() do
      if w.handle == handle then
        return w
      end
    end
    return nil
  end
  -- whether a front app or process name is S.app, whole: rb.app.is_front
  -- matches any part of a name
  local function ours(name)
    local function bare(n)
      return (string.gsub(string.gsub(string.lower(n), "%.exe$", ""), "%.app$", ""))
    end
    return bare(name) == bare(S.app)
  end
  -- a window of the app this run did not open, unless a step made it the target
  local function theirs(w)
    return (S.mine[w.handle] or S.own[w.handle]) and not (S.target and w.handle == S.target.handle)
  end
  -- the target's entry as it is now: a window moves and resizes
  local function target()
    if S.target then
      S.target = entry(S.target.handle)
      -- gone with no close step: its app was hidden, or took it away
      S.left = S.target == nil
    end
    return S.target
  end
  -- a front window of the app that is neither the target nor one the
  -- developer had: a sheet, an alert, or a window a step opened
  local function fresh()
    local w = entry(rb.window.get_foreground() or -1)
    -- with a target, another window this run made is not a stray
    if w and w.process == S.proc and not S.mine[w.handle] and not S.own[w.handle] and not (S.target and (w.handle == S.target.handle or S.made[w.handle])) then
      return w
    end
    return nil
  end
  -- set below, once look() is: whether a window is a panel
  local panel
  -- with no target and no window made or used, an app with one window
  -- (Calculator) is worked in that window: a step that needs a target
  -- takes it. After any close, nothing is adopted.
  local function adopt()
    local list = not target() and next(S.made) == nil and windows() or {}
    if #list == 1 and not panel(list[1]) then
      S.target = list[1]
    end
    return S.target
  end
  -- the window a click may land in: never the developer's, never another
  -- app's; the one the app put in front of the target when there is one
  local function scope()
    return fresh() or adopt()
  end
  -- one look at the controls, kept for the next step until something is
  -- sent, a window is brought forward, a function step runs or a new call
  -- starts. It waits until 300 ms after the last send, so a sheet or an
  -- overlay the send opened has drawn. A list cut short is not kept.
  local function look(again)
    if not again and S.seen then
      return S.seen, nil
    end
    local early = 300 - (rb.system.time() - (S.sent_at or 0))
    if early > 0 then
      rb.sleep(early)
    end
    local found, status = rb.screen.elements({ hit_test = true })
    S.looks += 1
    S.seen, S.seen_at = status == nil and found or nil, rb.system.time()
    return found, status
  end
  local function controls(w)
    local found, status = look()
    local buttons, others = {}, {}
    for _, e in found do
      local inside = w
        and e.x >= w.x
        and e.y >= w.y
        and e.x + e.width <= w.x + w.width
        and e.y + e.height <= w.y + w.height
      -- a window's own element is named by its title, and is never clicked
      if inside and e.name ~= "" and not e.covered and e.role ~= "AXWindow" then
        table.insert(string.find(e.role, "Button") and buttons or others, e)
      end
    end
    for _, e in others do
      table.insert(buttons, e)
    end
    return buttons, status
  end
  -- a window with no close button (an app's Open panel at launch) is one
  -- the app put in front, never a window to work in; a full-screen window
  -- has none either, so a panel is also narrower than its display. Read
  -- from the look: only while the app is in front with the list whole. nil
  -- when the look does not reach the window yet, which callers take as no
  -- panel
  function panel(w)
    local front = MAC and rb.app.front()
    if not (front and front.pid == S.pid) then
      return false
    end
    for _, d in rb.screen.list() do
      if w.x >= d.x and w.x < d.x + d.width and w.width >= d.width then
        return false
      end
    end
    local found, status = look()
    if status ~= nil then
      return false
    end
    local reached = nil
    for _, e in found do
      if e.x >= w.x and e.y >= w.y and e.x < w.x + w.width and e.y < w.y + w.height then
        reached = true
        if e.id == "AXCloseButton" and e.x - w.x <= 40 and e.y - w.y <= 40 then
          return false
        end
      end
    end
    return reached
  end
  -- how many tabs a window shows: macOS gives every tab the subrole
  -- AXTabButton. Asked for alone, so the list stays complete with many
  -- windows open, and counted covered or not: a hit test lands inside a tab
  -- and calls it covered. nil when the list was cut short.
  local function tabs(w)
    local early = 300 - (rb.system.time() - (S.sent_at or 0))
    if early > 0 then
      rb.sleep(early)
    end
    local found, status = rb.screen.elements({ id = "AXTabButton", timeout = 3000 })
    if status ~= nil then
      return nil
    end
    local n = 0
    for _, e in found do
      if e.id == "AXTabButton" and e.x >= w.x and e.y >= w.y and e.x + e.width <= w.x + w.width and e.y + e.height <= w.y + w.height then
        n += 1
      end
    end
    return n
  end
  local function region(w)
    return { x = w.x, y = w.y, w = w.width, h = w.height }
  end
  local function text_of(w)
    S.reads += 1
    local ok, page = pcall(rb.screen.read, { region = region(w) })
    local text = ok and page:text() or ("unreadable: " .. tostring(page))
    -- kept for the step: a failed step prints what it last read
    S.shown = { handle = w.handle, text = text }
    return ok and page or nil, text
  end
  -- a window that waits for an answer: it holds a sheet, or it has no
  -- title and a handful of controls. One test for the start of a run and
  -- for what a run leaves behind.
  local function asks(w, list)
    for _, e in list do
      if string.find(e.role, "Sheet") then
        return true
      end
    end
    return w.title == "" and #list > 0 and #list <= 6
  end
  -- a window's title, only for a window the run works in: any other is
  -- given by its process and size
  local function called(w)
    return S.works_in(w.handle) and `"{w.title}"` or `{w.process} {w.width}x{w.height}`
  end
  local function state(label, quick)
    -- into whatever recording is running, first, so a read below that
    -- fails never loses it: the window the run works in, so evidence()
    -- reads only inside it
    local t = target()
    pcall(rb.observe.mark, "mark", label, {
      window = t and { x = t.x, y = t.y, w = t.width, h = t.height, process = S.proc } or nil,
    })
    if quick then
      say("STATE", label)
      say("  sent", table.concat(sent, " | "))
      sent = {}
      return
    end
    local front = rb.app.front()
    local fh = rb.window.get_foreground()
    local fw = fh and entry(fh)
    local new = fresh()
    say("STATE", label)
    say("  front app", front and front.name or "none", "/ front window", fw and `{fw.handle} {called(fw)}` or "not in the window list")
    for _, w in windows() do
      local tag = (S.target and w.handle == S.target.handle) and "TARGET"
        or (S.mine[w.handle] and "developer")
        or "new"
      say("  window", tostring(w.handle), tag, called(w), `{w.x},{w.y} {w.width}x{w.height}`)
    end
    local w = new or target()
    S.sheet = false
    if w then
      local list, status = controls(w)
      local names, sheet = {}, false
      for _, e in list do
        sheet = sheet or string.find(e.role, "Sheet") ~= nil
        table.insert(names, `{e.role} "{e.name}"`)
      end
      S.sheet = asks(w, list)
      say("  controls of", new and (sheet and "the sheet" or "the new front window") or "the target", string.sub(table.concat(names, ", "), 1, 400), status and ("(list " .. status .. ")") or "")
    end
    say("  looked", tostring(S.looks), "read", tostring(S.reads))
    local p = rb.input.mouse_pos()
    say("  pointer", tostring(p.x), tostring(p.y), "color", rb.screen.pixel_hex(p.x, p.y))
    say("  sent", table.concat(sent, " | "))
    sent = {}
  end
  -- the front window as the list has it, front to back: a caret bubble
  -- too small to be listed does not hide the window under it
  local function leading()
    return entry(rb.window.get_foreground() or -1) or rb.window.list()[1]
  end
  -- a target not wholly on the screens is moved onto the display that
  -- holds most of it, and shrunk to nine tenths of that display where it
  -- is larger, so its words and controls can be read and clicked. Once
  -- per window. Only the front window: on macOS a move goes to the app's
  -- focused window whatever handle it is given.
  local function fit()
    local t = target()
    local lead = leading()
    S.fitted = S.fitted or {}
    if not t or S.fitted[t.handle] or not lead or lead.handle ~= t.handle then
      return
    end
    local d, most, seen = nil, 0, 0
    for _, s in rb.screen.list() do
      local a = math.max(0, math.min(t.x + t.width, s.x + s.width) - math.max(t.x, s.x)) * math.max(0, math.min(t.y + t.height, s.y + s.height) - math.max(t.y, s.y))
      seen += a
      if not d or a > most or (a == most and s.primary) then
        d, most = s, a
      end
    end
    -- no display listed, or whole across two displays
    if not d or (most < t.width * t.height and seen >= t.width * t.height) then
      return
    end
    -- the usable desktop: without the taskbar (rb.screen.work_area), or on
    -- macOS without the menu bar and the Dock, from their listed items
    local ok, area = pcall(rb.screen.work_area, d.x + d.width // 2, d.y + d.height // 2)
    if ok then
      d = area
    elseif MAC then
      local x0, y0, x1, y1 = d.x, d.y, d.x + d.width, d.y + d.height
      local dock
      for _, e in (look()) do
        if e.x >= d.x and e.x < d.x + d.width and e.y >= d.y and e.y < d.y + d.height then
          if e.role == "AXMenuBarItem" then
            y0 = math.max(y0, e.y + e.height)
          elseif e.role == "AXDockItem" then
            dock = dock or { x0 = e.x, y0 = e.y, x1 = e.x + e.width, y1 = e.y + e.height }
            dock.x0, dock.y0 = math.min(dock.x0, e.x), math.min(dock.y0, e.y)
            dock.x1, dock.y1 = math.max(dock.x1, e.x + e.width), math.max(dock.y1, e.y + e.height)
          end
        end
      end
      -- a Dock is a row along the bottom or a column at a side; its
      -- background reaches a little past its icons
      if dock and dock.x1 - dock.x0 >= dock.y1 - dock.y0 then
        y1 = math.min(y1, dock.y0 - 8)
      elseif dock and dock.x0 < d.x + d.width / 2 then
        x0 = math.max(x0, dock.x1 + 8)
      elseif dock then
        x1 = math.min(x1, dock.x0 - 8)
      end
      d = { x = x0, y = y0, width = x1 - x0, height = y1 - y0 }
    end
    -- 16 px of slack where a window's rectangle holds invisible borders
    -- (Windows); none on macOS
    local slack = MAC and 0 or 16
    local function inside(w)
      return w.x >= d.x - slack and w.y >= d.y - slack and w.x + w.width <= d.x + d.width + slack and w.y + w.height <= d.y + d.height + slack
    end
    if inside(t) then
      return
    end
    S.fitted[t.handle], S.seen = true, nil
    local function place(w, h)
      -- a window the app kept too big starts at the display's corner
      return math.max(d.x, math.min(t.x, d.x + d.width - w)), math.max(d.y, math.min(t.y, d.y + d.height - h))
    end
    local w = t.width > d.width and math.floor(d.width * 0.9) or t.width
    local h = t.height > d.height and math.floor(d.height * 0.9) or t.height
    local x, y = place(w, h)
    pcall(rb.window.move, t.handle, { x = x, y = y, width = w, height = h })
    rb.sleep(300)
    -- macOS sets the position before the size: place it again at the size it took
    t = target()
    if t and not inside(t) then
      x, y = place(t.width, t.height)
      pcall(rb.window.move, t.handle, { x = x, y = y })
      rb.sleep(300)
      t = target()
    end
    S.sent_at = rb.system.time()
    table.insert(sent, t and inside(t) and `moved the target onto the screen: {t.x},{t.y} {t.width}x{t.height}` or "could not move the target onto the screen")
  end
  -- keys and text go to the app in front, so nothing is sent unless that
  -- is this run's app, in a window that is not the developer's. `any` is for
  -- the new-window shortcut, which may go to any window of the app.
  local function front(any)
    current()
    -- the pause a look used to give between sends: 500 ms, for a sheet or
    -- a panel the last one opened, and for typed text to land
    local early = (S.gap or 300) - (rb.system.time() - (S.sent_at or 0))
    if early > 0 then
      rb.sleep(early)
    end
    local now = rb.app.front()
    local w = leading()
    -- an app that was active with no window when the run began: until it
    -- shows one, the active app is read from the OS, as at the start
    if S.windowless and not (now and now.pid == S.pid) then
      local ok, r = pcall(rb.system.exec, [[lsappinfo info -only pid "$(lsappinfo front)"]])
      if ok and tonumber(string.match(r.stdout, 'pid"?%s*=%s*(%d+)')) == S.pid then
        return
      end
    end
    if not (now and now.pid == S.pid) or (w and w.process ~= S.proc) then
      error(`{S.app} is not in front ({now and now.name or "nothing"} is); nothing was sent`)
    end
    if not any and w and theirs(w) then
      error("a window this run did not open is in front; nothing was sent")
    end
  end
  local function combo(keys, any)
    -- off macOS LMeta is the Windows key: LMeta+L would lock the computer
    local named = string.upper(tostring(keys))
    if not MAC and (string.find(named, "META", 1, true) or string.find(named, "CMD", 1, true) or string.find(named, "COMMAND", 1, true)) then
      error(`{keys} is a macOS shortcut: write LCtrl for an app's shortcut here, or LWin for the Windows key; nothing was sent`)
    end
    front(any)
    table.insert(sent, "combo " .. keys)
    S.seen = nil
    rb.hid.combo(keys)
    S.sent_at, S.gap = rb.system.time(), 500
  end
  local function typed(text)
    front()
    table.insert(sent, "type " .. text)
    S.seen = nil
    rb.hid.type(text)
    S.sent_at, S.gap = rb.system.time(), 500
  end
  -- a click goes to the window under the pointer, whatever is in front
  local function over(e, what)
    local x, y = e.x + e.width / 2, e.y + e.height / 2
    rb.hid.move_to(x, y, human and 300 or nil)
    rb.sleep(human and 50 or 20)
    current()
    local w = entry(rb.window.from_point(x, y) or -1)
    if not w or w.process ~= S.proc or theirs(w) then
      error(`"{what}" is not in a window of this run; nothing was sent there`)
    end
    return x, y
  end
  local function press(e, what)
    local x, y = over(e, what)
    table.insert(sent, `click "{what}" at {x},{y}`)
    S.seen = nil
    rb.hid.press("Mouse1", human and 40 or 20)
    S.sent_at = rb.system.time()
  end
  -- a control or, failing that, a word with one of these names inside `w`
  local function find(w, names)
    -- a kept list that misses every name is looked at again once, so a
    -- control that came since is not clicked as a word
    for _ = 1, 2 do
      local kept = S.seen ~= nil
      local list = controls(w)
      for _, name in names do
        for _, e in list do
          if e.name == name then
            return e, name
          end
        end
      end
      S.seen = nil
      if not kept then
        break
      end
    end
    local page = text_of(w)
    for _, name in names do
      local hit = page and page:find(name, { exact = true })
      if hit then
        return { x = hit.x, y = hit.y, width = hit.w, height = hit.h }, name
      end
    end
    -- a misread word (a hovered tab's label read "Follorwing"): one word of
    -- six letters or more, at most two letters apart, case ignored
    local function apart(x, y)
      local prev = {}
      for j = 0, #y do
        prev[j] = j
      end
      for i = 1, #x do
        local cur = { [0] = i }
        for j = 1, #y do
          cur[j] = math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (string.sub(x, i, i) == string.sub(y, j, j) and 0 or 1))
        end
        prev = cur
      end
      return prev[#y]
    end
    -- only when exactly one word is that near, and neither it nor the
    -- name is a risky one; the log says a near match was used
    local function risky(text)
      for _, r in RISKY do
        if string.find(string.lower(text), r, 1, true) then
          return true
        end
      end
      return false
    end
    for _, name in names do
      local want = string.lower(name)
      if page and #want >= 6 and not string.find(want, " ") and not risky(want) then
        local near, d
        for _, word in page.words do
          local n = apart(string.lower(word.text), want)
          if n <= 2 then
            near, d = (near == nil and not risky(word.text)) and word or false, n
          end
        end
        if near then
          table.insert(sent, `near match for "{name}": a word {d} letter(s) apart`)
          return { x = near.x, y = near.y, width = near.w, height = near.h }, name
        end
      end
    end
    return nil
  end
  local function in_front(target_only)
    -- a window the app put in front of the target (a sheet, a panel, a
    -- document a step opened) has the keyboard: the step works there,
    -- unless it is a use step, which brings the window it named forward
    if fresh() and not target_only then
      return
    end
    if not adopt() then
      error('no target window: start with { "use" } for the window the app has, or { "new" }')
    end
    local function leads()
      local w = leading()
      return w ~= nil and w.handle == S.target.handle
    end
    if not leads() then
      S.seen = nil
      rb.window.activate(S.target.handle)
      S.sent_at = rb.system.time()
      if not wait(2000, leads) then
        error("the target window will not come to the front")
      end
    end
    fit()
  end
  local function gone(handle)
    return entry(handle) == nil
  end
  -- expect and absent read the window the app put in front of the target
  -- when there is one, else the target (or `w`)
  -- `text` may be a list: true when any of them shows
  local function shows(text, opts, w)
    w = w or fresh() or target()
    local page = w and text_of(w)
    if not page then
      return nil
    end
    local wanted = {}
    for _, one in type(text) == "table" and text or { text } do
      one = tostring(one)
      table.insert(wanted, one)
      -- a number shows with or without its digit grouping: 1200 or 1,200
      local plain = string.gsub(one, "(%d),(%d%d%d)", "%1%2")
      local grouped = string.gsub(one, "%f[%d]%d+", function(d)
        return #d > 3 and (string.gsub(string.reverse((string.gsub(string.reverse(d), "(%d%d%d)", "%1,"))), "^,", "")) or d
      end)
      for _, v in { plain, grouped } do
        if v ~= one then
          table.insert(wanted, v)
        end
      end
    end
    for _, one in wanted do
      for _, hit in page:find_all(one, { exact = opts.exact }) do
        if not opts.case or string.find(hit.text, one, 1, true) then
          return true
        end
      end
    end
    return false
  end
  local function named(text)
    return type(text) == "table" and table.concat(text, '" or "') or tostring(text)
  end
  -- the keys the app's own menu gives for an item, or a failure that sends nothing
  local function menu_keys_of(name)
    local keys, near, path = menu_keys(S.app, name)
    if not keys and not path then
      error(`no menu item "{name}" in {S.app}; nothing was sent. near: {table.concat(near or {}, "; ")}`)
    end
    return keys, path
  end

  local STEPS = {}
  -- a window or tab the app opens for a step: `send` asks for it, `hosted`
  -- says it may be a tab of a window the app has, `miss` is the failure
  local function spawn(step, send, hosted, miss)
    if target() then
      in_front()
    end
    local before = {}
    for _, w in windows() do
      before[w.handle] = true
    end
    -- a step with its own keys may open a tab in a window the app has instead
    local host = hosted and (target() or leading())
    if host and host.process ~= S.proc then
      host = windows()[1]
    end
    -- on macOS a tab is proven by more tabs in the host than before, read
    -- before anything is sent; elsewhere by a new title or a gained control
    local had
    if host and MAC then
      had = tabs(host)
      if not had then
        error(`the tabs of {called(host)} could not be read; nothing was sent`)
      end
    elseif host then
      had = #controls(host)
    end
    send()
    local tab = false
    local got = wait(step.timeout or 8000, function()
      for _, w in windows() do
        if not before[w.handle] and w.width > 200 then
          return w
        end
      end
      local now = host and entry(host.handle)
      if now and not fresh() then
        if MAC then
          -- a look that cannot be read yet is not a verdict
          local n = tabs(now)
          if n and n > had then
            tab = n
            return now
          end
        else
          S.seen = nil
          if now.title ~= host.title or #controls(now) > had then
            tab = true
            return now
          end
        end
      end
      return nil
    end)
    if not got then
      -- the earlier target stays, so what the run opened can still be closed
      error(miss)
    end
    S.target = got
    if tab then
      -- the window stays the person's; the run owns the tab it opened, once:
      -- the count of tabs then, so close can tell one was closed since
      S.tabbed = S.tabbed or {}
      S.tabbed[S.target.handle] = tab
      if not S.made[S.target.handle] then
        S.kept = S.kept or {}
        S.kept[S.target.handle] = true
      end
      table.insert(sent, `opened a tab in {called(S.target)}`)
      return
    end
    S.made[S.target.handle] = true
    -- a window on the exact rectangle of another hides which is which in a
    -- recording (its window lines name a process and a rectangle only)
    for _, w in windows() do
      if w.handle ~= S.target.handle and w.x == S.target.x and w.y == S.target.y then
        pcall(rb.window.move, S.target.handle, { x = S.target.x + 30, y = S.target.y + 30 })
        rb.sleep(300)
        target()
        break
      end
    end
  end
  -- { "new" } is the app's new-window shortcut. Its own: { "new", keys = "LMeta+T" },
  -- { "new", "LMeta+T" } or { "new", menu = "New Tab" }
  function STEPS.new(step)
    local own = step.keys or step[2] or (step.menu and menu_keys_of(step.menu))
    -- an app with one window only (a calculator) opens none: the bare step
    -- then works in the window it has, as { "use" } does
    local has = not own and #windows() > 0
    if has then
      step = table.clone(step)
      step.timeout = step.timeout or 2500
    end
    local ok, err = pcall(spawn, step, function()
      combo(own or (MOD .. "+N"), true)
    end, own ~= nil, own and `sent {own}: no new window or tab of {S.app} was seen; a shortcut that opens a panel or a sheet is a \{ "keys", "{own}" \} step`
      or `no new window or tab: {S.app} opened none; start with \{ "use" \} to work in the window it has`)
    if not ok and has and not fresh() then
      say("  new opened no window: working in the window", S.app, "has, as use does")
      return STEPS.use({ "use" })
    elseif not ok then
      error(err, 0)
    end
  end
  -- { "open", "https://..." or a file path }: the OS opens it in the app; the
  -- window or tab that comes forward is the target
  function STEPS.open(step)
    local what = tostring(step[2])
    step = table.clone(step)
    step.timeout = step.timeout or 4000
    local ok, err = pcall(spawn, step, function()
      current()
      table.insert(sent, "open " .. what)
      S.seen = nil
      if MAC then
        rb.system.exec_detached("open", { args = { "-a", S.app, what } })
      else
        rb.system.exec(`cmd /c start "" "{S.app}" "{(string.gsub(what, '"', ""))}"`)
      end
      S.sent_at = rb.system.time()
    end, true, `opened {what}: no new window or tab of {S.app} was seen`)
    if not ok then
      -- an app that shows it in a window or tab it already had opens none:
      -- the window it has in front is then the target, and stays the person's
      local lead = not fresh() and leading()
      if not (lead and lead.process == S.proc) then
        error(err, 0)
      end
      say("  open made no new window or tab: working in the window", S.app, "has in front")
      S.target = lead
      if S.mine[lead.handle] then
        S.kept = S.kept or {}
        S.kept[lead.handle] = true
      end
    end
  end
  function STEPS.use(step)
    -- with no title: the window the app has in front, else its first one
    -- that is no small panel. One the person had stays theirs: close
    -- never closes it
    if step[2] == nil then
      local lead = leading()
      S.target = lead and lead.process == S.proc and not panel(lead) and lead or nil
      for _, w in windows() do
        S.target = S.target or (w.width > 200 and not panel(w) and w or nil)
      end
      if not S.target then
        -- only a panel: it stays in front, where the next steps work
        for _, w in windows() do
          if panel(w) then
            return
          end
        end
        error(`{S.app} has no window: start with \{ "new" \}`)
      end
      if S.mine[S.target.handle] then
        S.kept = S.kept or {}
        S.kept[S.target.handle] = true
      end
      -- a sheet or panel in front of it has the keyboard: the steps work there
      if fresh() then
        return
      end
      return in_front(true)
    end
    for _, w in windows() do
      if w.handle == step[2] or w.title == step[2] then
        S.target = w
        return in_front(true)
      end
    end
    -- else the one window whose title holds the words, in any letter case
    local part, got, many = string.lower(tostring(step[2])), nil, false
    for _, w in windows() do
      if string.find(string.lower(w.title), part, 1, true) then
        many = got ~= nil
        got = w
      end
    end
    if got and not many then
      S.target = got
      return in_front(true)
    end
    error(`no window "{tostring(step[2])}" in {S.app}: \{ "use" \} with no title takes the window in front`)
  end
  function STEPS.keys(step)
    in_front()
    combo(step[2])
  end
  -- { "menu", "Name" } or "Menu > Name": the app's own shortcut for that item
  function STEPS.menu(step)
    local keys, path = menu_keys_of(step[2])
    in_front()
    if keys then
      return combo(keys)
    end
    -- an item with no shortcut is pressed in the menu bar by its path
    front()
    table.insert(sent, "menu " .. path)
    S.seen = nil
    local ok, why = rb.app.menu(S.app, path)
    S.sent_at, S.gap = rb.system.time(), 500
    if not ok then
      error(`the menu item "{path}" could not be pressed: {why}`)
    end
  end
  -- text through the clipboard: nothing is typed into the page
  function STEPS.paste(step)
    in_front()
    rb.clipboard.set(step[2])
    table.insert(sent, "clipboard set")
    combo(MOD .. "+V")
  end
  function STEPS.type(step)
    in_front()
    typed(step[2])
  end
  function STEPS.expect(step)
    -- { "expect", file = "/full/path" } or { "expect", "words", file = ... }:
    -- the file is there, and holds the words: the proof of a save or export
    if step.file then
      local q = "'" .. string.gsub(tostring(step.file), "'", "'\\''") .. "'"
      local function there()
        local cmd = MAC and `test -s {q} && echo yes` or `powershell -NoProfile -Command "if ((Test-Path {q}) -and (Get-Item {q}).Length -gt 0) \{ 'yes' \}"`
        local ok, r = pcall(rb.system.exec, cmd)
        return ok and string.find(r.stdout or "", "yes", 1, true) ~= nil or nil
      end
      if not wait(step.timeout or 3000, there) then
        error(`no file {step.file}`)
      end
      if step[2] then
        local cmd = MAC and `grep -c -i -F -e '{(string.gsub(named(step[2]), "'", "'\\''"))}' {q}` or `powershell -NoProfile -Command "(Select-String -SimpleMatch -Pattern '{(string.gsub(named(step[2]), "'", "''"))}' -Path {q}).Count"`
        local ok, r = pcall(rb.system.exec, cmd)
        if not (ok and (tonumber(string.match(r.stdout or "", "%d+")) or 0) > 0) then
          error(`"{named(step[2])}" is not in the file {step.file}`)
        end
      end
      return
    end
    in_front()
    -- with ai = true a text the reader misses is looked for once more by a
    -- model shown the window itself: big headings and odd fonts read badly
    if not wait(step.timeout or (task.ai and 2000 or 5000), function()
      return shows(step[2], step)
    end) then
      local w = task.ai and (fresh() or target())
      if w then
        local ok, choice, p = pcall(rb.ai.decide, `Does this window show the text "{named(step[2])}"? Ignore letter case and line breaks.`, {
          choices = { "yes", "no" },
          region = { x = w.x, y = w.y, w = w.width, h = w.height },
        })
        if ok and choice == "yes" and p >= 0.8 then
          say(`  the reader missed "{named(step[2])}"; a model shown the window says it is there at {string.format("%.2f", p)}`)
          return
        end
        say(`  a model shown the window: {ok and `{choice} at {string.format("%.2f", p)}` or "not asked: " .. tostring(choice)}`)
        if ok and choice == "no" then
          error(`"{named(step[2])}" is not in the window: the reader and a model shown the window both looked. Do not expect it again; read what is there`)
        end
      end
      error(`"{named(step[2])}" is not shown in {fresh() and "the window in front of the target" or "the target window"}`)
    end
  end
  -- { "read" }, { "read", "Name" } or { "read", clipboard = true }: what the
  -- window, a named control or the clipboard holds, into the log
  function STEPS.read(step)
    local text, what
    if step.clipboard then
      text = rb.clipboard.get() or ""
      what = `clipboard of {#text} chars`
    else
      if not fresh() then
        pcall(in_front)
      end
      local w = fresh() or target()
      if not w then
        error("no target window to read")
      end
      local e = step[2] and find(w, { step[2] })
      if not step[2] then
        text = select(2, text_of(w))
      elseif e then
        local ok, page = pcall(rb.screen.read, { region = { x = e.x, y = e.y, w = e.width, h = e.height } })
        text = ok and page:text() or "unreadable: " .. tostring(page)
      else
        text = ""
      end
      what = step[2] and `"{step[2]}"{e and "" or " (not found)"}` or `"{w.title}"`
      -- the file a document window shows, where the OS tells: a save or an
      -- export beside it can then be checked by its path
      local ok, doc = pcall(function()
        return rb.window.document(target().handle)
      end)
      if ok and doc then
        what ..= `, document {doc}`
      end
    end
    -- { "read", find = "word" }: only the places that hold the word, each
    -- with the text around it, so a long page costs a few lines
    if step.find then
      local low, hits = string.lower(text), {}
      local function seek(want)
        local at = 1
        while #hits < 8 do
          local a, b = string.find(low, want, at, true)
          if not a then
            break
          end
          table.insert(hits, "... " .. string.gsub(string.sub(text, math.max(1, a - 200), b + 300), "%s+", " ") .. " ...")
          at = b + 300
        end
      end
      -- the phrase, each entry of a list, then each of its longer words
      local wants = type(step.find) == "table" and step.find or { step.find }
      for _, want in wants do
        seek(string.lower(tostring(want)))
      end
      if #hits == 0 then
        for _, want in wants do
          for word in string.gmatch(string.lower(tostring(want)), "%w%w%w%w+") do
            seek(word)
          end
        end
      end
      what = `{what}, {#hits} places with "{named(step.find)}"`
      text = table.concat(hits, "\n")
    end
    say(`READ {S.step}: {what}`)
    say(string.sub(text, 1, 3000))
  end
  -- { "save", "/full/path/name.txt" }: the clipboard's text goes into that
  -- file, its folders made: text too long to print and write back by hand
  function STEPS.save(step)
    local path = tostring(step[2])
    local text = rb.clipboard.get() or ""
    if text == "" then
      error("the clipboard holds no text; nothing was written")
    end
    local q = "'" .. string.gsub(path, "'", "'\\''") .. "'"
    local out = MAC and rb.system.exec(`mkdir -p "$(dirname {q})" && LC_CTYPE=UTF-8 pbpaste > {q} && wc -c < {q}`)
      or rb.system.exec(`powershell -NoProfile -Command "New-Item -ItemType Directory -Force -Path (Split-Path -Parent {q}) | Out-Null; Get-Clipboard -Raw | Set-Content -NoNewline -Encoding utf8 -Path {q}; (Get-Item {q}).Length"`)
    local n = tonumber((string.match(tostring(type(out) == "table" and out.stdout or out), "%d+")))
    if not n or n == 0 then
      error(`{path} was not written: {tostring(type(out) == "table" and (out.stderr or out.stdout) or out)}`)
    end
    say(`  saved the clipboard, {#text} chars, to {path}`)
  end
  -- { "verify", "a yes/no statement about the window" }: one model question
  -- over the window's title, text and control names; only with ai = true
  function STEPS.verify(step)
    if not task.ai then
      error("verify needs ai = true")
    end
    if not fresh() then
      pcall(in_front)
    end
    local w = fresh() or target()
    if not w then
      error("no target window to verify")
    end
    local _, text = text_of(w)
    local names = {}
    for _, e in controls(w) do
      table.insert(names, e.name)
    end
    local choice, p = rb.ai.decide(`Is this true of the window? {step[2]}`, {
      choices = { "yes", "no" },
      state = { window = w.title, text = ends(text, 1200, 1200), controls = string.sub(table.concat(names, ", "), 1, 400) },
      -- and the window itself: a statement may be about what it shows, not
      -- what it says (a picture turned, a colour, a layout)
      region = { x = w.x, y = w.y, w = w.width, h = w.height },
    })
    if choice ~= "yes" or p < 0.7 then
      error(`"{step[2]}": the model says {choice} at {string.format("%.2f", p)}`)
    end
  end
  function STEPS.absent(step)
    -- a target that left the screen with no close step, in an app that now
    -- shows no window (it was hidden), shows nothing: seen so on two looks
    local function left()
      return not target() and S.left and not fresh() and #windows() == 0
    end
    if left() then
      rb.sleep(300)
      if left() then
        table.insert(sent, "the target left the screen")
        return
      end
    end
    in_front()
    if not wait(step.timeout or 3000, function()
      -- with a window in front, in neither it nor the target under it
      local t = fresh() and target()
      return shows(step[2], step) == false and (not t or shows(step[2], step, t) == false)
    end) then
      error(`"{step[2]}" is still shown in the target window or the one in front of it, or it could not be read`)
    end
  end
  function STEPS.click(step)
    local names = type(step[2]) == "table" and step[2] or { step[2] }
    -- the target forward and on the screen first; a click into a new front
    -- window, or with no target, goes on as before. A window of another
    -- process in front while the app is (a sandboxed app's save panel) is
    -- left in front.
    local now, lead = rb.app.front(), leading()
    local foreign = now and now.pid == S.pid and lead and lead.process ~= S.proc
    if not fresh() and not foreign then
      pcall(in_front)
    end
    -- { "click", { "7", "8", "9" }, each = true }: every name in order, all
    -- found in one look and one read of the window, for controls that stay
    -- where they are while they are clicked (a keypad, a row of boxes)
    if step.each then
      local missing
      local hits = wait(step.timeout or 3000, function()
        local w = scope()
        if not w then
          return nil
        end
        local list, page, found = controls(w), nil, {}
        for _, name in names do
          local e
          for _, c in list do
            e = e or (c.name == name and c or nil)
          end
          if not e then
            page = page or text_of(w)
            local hit = page and page:find(name, { exact = true })
            e = hit and { x = hit.x, y = hit.y, width = hit.w, height = hit.h } or nil
          end
          if not e then
            missing = name
            S.seen = nil
            return nil
          end
          table.insert(found, { e = e, name = name })
        end
        return found
      end)
      if not hits then
        error(`nothing named "{tostring(missing)}" in the window; nothing was clicked`)
      end
      for i, h in hits do
        if i > 1 then
          rb.sleep(step.pause or 120)
        end
        press(h.e, h.name)
      end
      return
    end
    local hit = wait(step.timeout or 3000, function()
      local w = scope()
      if not w then
        return nil
      end
      local e, name = find(w, names)
      return e and { e = e, name = name }
    end)
    if not hit then
      error(`nothing named "{table.concat(names, '" or "')}" in the window`)
    end
    press(hit.e, hit.name)
  end
  -- { "scroll", n }: n notches at the middle of the window in front, up
  -- when positive; { "scroll", n, "Name" } scrolls over that control or word
  function STEPS.scroll(step)
    local n = step[2]
    if type(n) ~= "number" or n == 0 or n % 1 ~= 0 then
      error('scroll takes a whole number of notches: { "scroll", -3 } scrolls down')
    end
    if not fresh() then
      pcall(in_front)
    end
    local w = scope()
    if not w then
      error("no window to scroll")
    end
    local e, what = { x = w.x, y = w.y, width = w.width, height = w.height }, "the window"
    if step[3] then
      local names = type(step[3]) == "table" and step[3] or { step[3] }
      local hit = wait(step.timeout or 3000, function()
        local f, name = find(scope() or w, names)
        return f and { e = f, name = name }
      end)
      if not hit then
        error(`nothing named "{table.concat(names, '" or "')}" in the window`)
      end
      e, what = hit.e, hit.name
    end
    local x, y = over(e, what)
    table.insert(sent, `scroll {n} over "{what}" at {x},{y}`)
    S.seen = nil
    -- one report holds at most 127 notches
    rb.hid.scroll(math.clamp(n, -127, 127))
    S.sent_at = rb.system.time()
  end
  function STEPS.close(step)
    if not target() then
      error("no target window to close")
    end
    local handle, title = S.target.handle, S.target.title
    -- a tab this run opened: on macOS the window shows fewer tabs when it
    -- goes; elsewhere it loses controls, even when the tab behind it has
    -- the same title
    local tabbed = S.tabbed and S.tabbed[handle]
    if S.kept and S.kept[handle] and not tabbed then
      error(`"{title}" is a window {S.app} already had: close closes only what this run opened`)
    end
    local counted = type(tabbed) == "number"
    local had = tabbed and not counted and #controls(S.target)
    local before
    -- closed: the window is gone, or, in a window with tabs, its front tab
    -- went and another came forward under a new title with no sheet asking
    local function closed()
      local now = entry(handle)
      if not now then
        return true
      end
      if fresh() then
        return false
      end
      if counted then
        local n = tabs(now)
        return n ~= nil and n < before
      end
      if now.title ~= title then
        return true
      end
      S.seen = nil
      return tabbed and #controls(now) < had
    end
    -- a sheet left by this run's own close shortcut is answered, not reopened
    if not (S.closing == handle and fresh()) then
      -- a window in front of the target would take the close shortcut
      local new = fresh()
      if new then
        error(`a new window ({called(new)}) is in front of the target: answer it, or take it with \{ "use", "Title" \} before close`)
      end
      in_front()
      if counted then
        -- fewer tabs than when the run opened its own: one was closed
        -- since, and the shortcut could take the window's last
        before = tabs(S.target)
        if not before or before < tabbed then
          error(before and `a tab of "{title}" was closed since this run opened its own; nothing was sent`
            or `the tabs of "{title}" could not be read; nothing was sent`)
        end
      end
      S.closing = handle
      combo(step.keys or (MOD .. "+W"))
      if counted then
        -- the claim is spent with the shortcut: no later close sends again
        S.tabbed[handle] = nil
      end
    end
    if not wait(1500, closed) then
      -- the sheet this close opened: discard there and nowhere else. A
      -- tab that only went late ends the wait too
      local hit = wait(3000, function()
        if closed() then
          return { closed = true }
        end
        local w = fresh()
        if not w then
          return nil
        end
        local e, name = find(w, DISCARD)
        return e and { e = e, name = name }
      end)
      if not hit then
        error("the close asked something with no discard button")
      end
      if not hit.closed then
        -- never discard what the person had: their sheet stays open for them
        if not (tabbed or S.made[handle]) then
          error(`"{title}" is not a window this run opened: its save sheet is still open, so ask the developer to answer it`)
        end
        press(hit.e, hit.name)
        if not wait(3000, closed) then
          error("the target is still open")
        end
      end
    end
    -- closed: a later tab in this window is closed by its own shortcut
    S.closing = nil
    if counted and gone(handle) then
      S.target = nil
      error(`"{title}" closed with the tab: the whole window went`)
    end
    -- counted as the run's, so adopt() never takes the app's last window
    -- after it; a window closed on request is not the person's to miss. A
    -- window that only lost the run's tab stays the person's.
    if tabbed then
      S.tabbed[handle] = nil
      S.target = nil
      return
    end
    S.made[handle] = true
    if gone(handle) then
      S.mine[handle] = nil
    end
    S.target = nil
  end

  -- start: the app in front, its windows noted as the developer's
  if S.fresh then
    local running = rb.observe.status()
    if task.record and running then
      error(`recording {running.id} is already running, started by {running.owner}`)
    end
    -- the process macOS names the active app, also one that shows no
    -- window, which rb.app.front (the owner of the first window on screen)
    -- cannot see; nil where it cannot be read
    local active
    local asked = os.clock()
    local function up()
      local now = rb.app.front()
      active = nil
      local name
      -- first on screen is not enough: another app may be active with no
      -- window, and it would take the keys
      if MAC then
        local ok, r = pcall(rb.system.exec, [[lsappinfo info -only name -only pid "$(lsappinfo front)"]])
        active = ok and tonumber(string.match(r.stdout, 'pid"?%s*=%s*(%d+)')) or nil
        name = ok and string.match(r.stdout, '^"([^"]+)"') or nil
      end
      if now and ours(now.name) then
        return (not active or active == now.pid) and now or nil
      end
      -- this app is the active one and shows no window (a file manager with
      -- its windows closed): it has the keyboard, and a step can open one
      -- only once it has had time to show a window after being asked to
      if active and name and ours(name) and os.clock() - asked > 2 then
        for _, w in rb.window.list() do
          if ours(w.process) then
            return nil
          end
        end
        return { name = name, pid = active, windowless = true }
      end
      return nil
    end
    local started = not rb.app.is_running(S.app)
    -- the app's windows are its own, not the developer's, when this run
    -- started it or it had none on screen
    -- off macOS an app can restore a person's unsaved windows when it
    -- starts, so what it shows then is theirs
    local bare = MAC and started
    if MAC then
      local had = false
      for _, w in rb.window.list() do
        had = had or ours(w.process)
      end
      bare = started or not (had or rb.app.is_hidden(S.app))
      -- open -a starts the app or brings it forward, and gives a running
      -- app with no window one: without a window an app is never in front
      if not up() then
        rb.system.exec_detached("open", { args = { "-a", S.app } })
      end
    else
      if started then
        rb.system.exec_detached(S.app)
      end
      if not wait(15000, function()
        return rb.app.is_running(S.app)
      end) then
        error(S.app .. " did not start")
      end
      -- activate raises until the app shows a window
      wait(15000, function()
        return (pcall(rb.app.activate, S.app))
      end)
    end
    local now = wait(20000, up)
    if not now then
      local other = rb.app.front()
      error(`{S.app} did not come to the front ({other and other.name or "nothing"} is in front{active and `, process {active} is active` or ""}); nothing was sent`)
    end
    S.proc, S.pid, S.windowless = now.name, now.pid, now.windowless
    -- right after an app is brought forward the keyboard can still be the
    -- old app's (a Cmd+N once opened a document in the app left behind):
    -- nothing is sent until the front app and the foreground window both
    -- are this app's, on two reads a short time apart
    local function keyed()
      if now.windowless then
        local again = up()
        return again ~= nil and again.pid == S.pid
      end
      local a = rb.app.front()
      local fg = rb.window.get_foreground()
      -- by the foreground window's process: a browser's foreground can be a
      -- small window the list does not hold
      local ok, pid = pcall(rb.window.get_pid, fg)
      return a ~= nil and a.pid == S.pid and fg ~= nil and ok and pid == S.pid
    end
    local waited = os.clock()
    if not wait(3000, function()
      if not keyed() then
        return nil
      end
      rb.sleep(150)
      return keyed() or nil
    end) then
      error(`{S.app} is in front but its window does not have the keyboard; nothing was sent`)
    end
    say("  keyboard settled on", S.app, "after", string.format("%.0f ms", (os.clock() - waited) * 1000), MAC and (active and "(the active app)" or "(active app not read)") or "")
    local fw = entry(rb.window.get_foreground() or -1)
    fw = fw and fw.process == S.proc and fw or nil
    if task.record then
      S.rec = rb.observe.start({ seconds = task.record, goal = "drive " .. S.app })
      say("RECORDING", S.rec.id)
    end
    -- a sheet or alert already up blocks the app
    local list = fw and controls(fw) or {}
    if fw and asks(fw, list) and not (task.own and task.own.sheet == S.app) then
      if task.alerts ~= "cancel" then
        for _, w in windows() do
          S.mine[w.handle] = true
        end
        S.mine[fw.handle] = nil
        local buttons = {}
        for _, e in list do
          if #buttons < 4 and e.name ~= "" and string.find(e.role, "Button") then
            table.insert(buttons, e.name)
          end
        end
        error(`a prompt is already open in {S.app}{#buttons > 0 and " (" .. table.concat(buttons, ", ") .. ")" or ""}: ask the developer to answer it`)
      end
      local e = find(fw, { "Cancel" })
      if not e then
        error("a prompt with no Cancel blocks " .. S.app)
      end
      press(e, "Cancel")
      wait(2000, function()
        return rb.window.get_foreground() ~= fw.handle
      end)
    end
    if started and MAC then
      -- an app this run started has no windows of the developer's: its
      -- largest titled window is the target, once it has drawn
      S.target = wait(5000, function()
        look(true)
        local best, panels = nil, 0
        for _, w in windows() do
          local p = w.title ~= "" and panel(w)
          if p == nil then
            -- listed before its controls drew: look again
            return nil
          elseif p then
            panels += 1
          elseif w.title ~= "" and (not best or w.width * w.height > best.width * best.height) then
            best = w
          end
        end
        return best or (panels > 0 and "panels only") or nil
      end)
      if S.target == "panels only" then
        S.target = nil
      end
      if S.target then
        S.made[S.target.handle] = true
      end
    end
    -- an app's own windows at launch are its furniture, not prompts; a
    -- panel stays out of both, so steps reach it as a window in front
    for _, w in windows() do
      if not panel(w) then
        (bare and S.own or S.mine)[w.handle] = true
      end
    end
    state("open")
    -- only now: a start that failed is done again by the next call
    S.fresh = false
  end
  -- a step as the run overlay shows it: typed or pasted text as {text}
  local function label_of(i, n, step)
    if type(step) ~= "table" then
      return { { `step {i}/{n} function` } }
    end
    local detail = (step[1] == "type" or step[1] == "paste") and "{text}"
      or type(step[2]) == "table" and table.concat(step[2], " or ")
      or tostring(step[2] or "")
    return { { `step {i}/{n}  {step[1]} {detail}` } }
  end

  local ok, err = true, nil
  for i, step in ipairs(task.steps or {}) do
    local name = type(step) == "function" and "function" or step[1]
    -- whoever watches the run (the bench's overlay) hears each step
    -- start; with no watcher drive shows its own panel. An abandoned call
    -- draws nothing.
    local label = label_of(i, #task.steps, step)
    if drive_progress and not S.abandoned then
      pcall(drive_progress, i, #task.steps, label)
    elseif not S.abandoned then
      pcall(run_widget, { lines = { { { "Rebind is controlling " .. S.app, "text", true } }, label }, fraction = (i - 1) / #task.steps }, S.widget)
    end
    S.looks, S.reads, S.shown, S.step = 0, 0, nil, (task.at or 0) + i
    local began = rb.system.time()
    ok, err = pcall(function()
      if type(step) == "function" then
        return step({ target = target(), click = function(names)
          STEPS.click({ "click", names })
        end, keys = function(chord)
          combo(chord)
        end, type = typed, wait = wait, say = say, sent = function(text)
          table.insert(sent, text)
        end })
      end
      if not STEPS[name] then
        error("unknown step " .. tostring(name))
      end
      STEPS[name](step)
    end)
    -- a function step may send input the runner does not see: a look from
    -- before it is not kept, one it took itself is
    if name == "function" and (S.seen_at or 0) < began then
      S.seen = nil
    end
    -- typed or pasted text stays out of marks: it goes in as {text}
    local detail = (name == "type" or name == "paste") and "{text}" or type(step) == "table" and type(step[2]) == "string" and step[2] or ""
    -- no look between two steps that only send: the next one does not need it
    -- task.next: the kind of the step after this call's last, when a caller sends one step per call
    local after = task.steps[i + 1] or (i == #task.steps and task.next and { task.next }) or nil
    -- the wait a look gave is kept by the gap between sends
    local quick = ok and not human and BLIND[name] and type(after) == "table" and BLIND[after[1]] or false
    pcall(state, `{i} {name} {detail} {ok and "PASS" or ("FAIL " .. tostring(err))}`, quick)
    -- what the failed step last read, when that window is the one in
    -- front: a window under another could show the other's text
    local lead = leading()
    if not ok and S.shown and lead and lead.handle == S.shown.handle then
      say("  front", (rb.app.front() or { name = "none" }).name, `"{lead.title}"`)
      say("  shows", ends(S.shown.text, 300, 1200))
    end
    -- the step's time on the run overlay once it ends
    -- the time first, so a line's 60-character cut never drops it
    local done = { { string.format("%.1f s  ", (rb.system.time() - began) / 1000), "dim" } }
    for _, sp in label do
      table.insert(done, sp)
    end
    if drive_progress and not S.abandoned then
      pcall(drive_progress, i, #task.steps, done, not ok)
    elseif not S.abandoned and ok then
      pcall(run_widget, { lines = { { { "Rebind is controlling " .. S.app, "text", true } }, done }, fraction = i / #task.steps }, S.widget)
    end
    if not ok then
      break
    end
  end
  return ok, err
end

-- the one run overlay: a panel at the bottom right in the rebind theme,
-- drawn by drive for its own steps and by the bench for its phases. The
-- handle and its holder are globals, so loading this file again mid-run
-- keeps them, and only the holder's token removes the panel. Overlays are
-- never captured, so no recording or screen read sees it.
function run_widget_cut(s, n)
  s = tostring(s)
  local e = utf8.offset(s, (n or 60) + 1)
  return (e and e <= #s) and (string.sub(s, 1, e - 1) .. "…") or s
end
function run_widget(view, token)
  if view == nil then
    if run_widget_surface and run_widget_token == token then
      pcall(run_widget_surface.remove, run_widget_surface)
      run_widget_surface, run_widget_token = nil, nil
    end
    return
  end
  local th, size, pad = rb.overlay.themes.rebind, 14, 14
  local _, lh = rb.overlay.measure("M", size)
  -- a line is a string or a list of { text, role, bold } spans, cut to
  -- 60 characters in all
  local function spans(line)
    local list, w, left = {}, 0, 60
    for _, sp in type(line) == "table" and line or { { line } } do
      if left <= 0 then
        break
      end
      local text, bold = run_widget_cut(sp[1], left), sp[3] == true
      left -= utf8.len(text) or #text
      table.insert(list, { text = text, color = th[sp[2] or "text"] or th.text, bold = bold })
      w += rb.overlay.measure(text, size, bold)
    end
    return list, w
  end
  local rows, width = {}, 320
  for _, line in view.lines or {} do
    local list, w = spans(line)
    table.insert(rows, list)
    width = math.max(width, w + 2 * pad)
  end
  local left, lw = spans(view.foot and view.foot[1] or "")
  local right, rw = spans(view.foot and view.foot[2] or "")
  if view.foot then
    width = math.max(width, lw + rw + 3 * pad)
  end
  width = math.min(width, 640)
  local height = 2 * pad + #rows * lh + (view.fraction and 18 or 0) + (view.foot and lh or 0)
  local ops = { { kind = "rect", w = width, h = height, fill = th.surface, border = th.border, border_width = th.border_width, radius = th.radius, shadow = th.shadow } }
  local y = pad
  for _, list in rows do
    table.insert(ops, { kind = "text", x = pad, y = y, size = size, spans = list })
    y += lh
  end
  if view.fraction then
    local track = width - 2 * pad
    table.insert(ops, { kind = "rect", x = pad, y = y + 8, w = track, h = 4, fill = th.select, radius = 2 })
    table.insert(ops, { kind = "rect", x = pad, y = y + 8, w = track * math.clamp(view.fraction, 0, 1), h = 4, fill = th[view.tone or "accent"], radius = 2 })
    y += 18
  end
  if view.foot then
    table.insert(ops, { kind = "text", x = pad, y = y, size = size, spans = left })
    table.insert(ops, { kind = "text", x = width - pad - rw, y = y, size = size, spans = right })
  end
  -- a panel rb.overlay.clear removed fails to update: draw a new one
  if not (run_widget_surface and pcall(run_widget_surface.set, run_widget_surface, { width = width, height = height, ops = ops })) then
    run_widget_surface = rb.overlay.surface({ anchor = "bottom-right", display = "active", offset_x = 16, offset_y = 16, work_area = true, width = width, height = height, ops = ops })
  end
  run_widget_token = token
end

-- what a recording holds at each of its marks, and whether anything is held
function evidence(id)
  local out = {}
  local function say(...)
    table.insert(out, table.concat({ ... }, "\t"))
  end
  if not id then
    local now = rb.observe.status()
    id = now and now.id or rb.observe.list()[1].id
  end
  local from, ended = 0, false
  local window, controls, sent, did, clicks, waiting, held = "", nil, {}, {}, {}, {}, {}
  -- the recording's window lines, to know which window was in front when
  -- a control list was taken
  local wins = {}
  local function front_at(t)
    local found
    for _, w in wins do
      if w.t <= t then
        found = w
      end
    end
    return found
  end
  -- whether a rectangle is the one the runner's mark gave as the window
  -- the run works in
  local function is(r, x, y, w, h)
    return math.abs(r.x - x) <= 2 and math.abs(r.y - y) <= 2 and math.abs(r.w - w) <= 2 and math.abs(r.h - h) <= 2
  end
  local function show(mark, frame)
    local line = mark.line
    -- words and controls only from inside the window the run worked in,
    -- and only while it was in front; for any other mark, how many
    local r = type(line.data) == "table" and type(line.data.window) == "table" and line.data.window or nil
    say("MARK", tostring(line.seq), tostring(line.t), line.mark, tostring(line.label), line.by or "", line.data and rb.json.stringify(line.data) or "")
    say("  window", mark.window ~= "" and mark.window or window)
    say("  rebind sent", table.concat(mark.sent, ", "))
    say("  developer did", table.concat(mark.did, ", "))
    if mark.controls then
      local f = front_at(mark.controls.t)
      local ours = r and f and f.process == r.process and is(r, f.x, f.y, f.width, f.height)
      local list = rb.observe.read(id, mark.controls.file, ours and { region = { x = r.x, y = r.y, w = r.w, h = r.h } } or nil).elements
      if ours then
        local names = {}
        for _, control in list do
          table.insert(names, control.role .. " " .. control.name)
        end
        say("  controls", string.sub(table.concat(names, ", "), 1, 300))
      else
        say("  controls", `{#list}, not of the window the run worked in: count only`)
      end
    end
    if not frame then
      say("  screen", ended and "no screenshot after this mark" or "no screenshot after this mark yet")
      return
    end
    local f, by = frame.win_rect, front_at(frame.shot_t or frame.t)
    local ours = r and f and by and by.process == r.process and is(r, f.x, f.y, f.width, f.height)
    local file = frame.win or frame.file
    local seen = rb.observe.read(id, file, { points = { frame.cursor }, seq = frame.seq, region = ours and { x = r.x, y = r.y, w = r.w, h = r.h } or nil })
    say("  pointer", tostring(frame.cursor.x), tostring(frame.cursor.y), "color", seen.colors[1].px or "outside this image", seen.exact and "" or "(resampled)")
    if ours then
      local words = {}
      for _, word in seen.words do
        table.insert(words, word.text)
      end
      say("  screen", file, string.sub(table.concat(words, " "), 1, 300))
    else
      say("  screen", file, `{#seen.words} words, not of the window the run worked in: count only`)
    end
  end
  local function note(list, line, text)
    table.insert(list, `{text} at {line.cursor.x},{line.cursor.y}`)
    clicks[line.seq] = { list = list, at = #list }
  end
  while true do
    local page = rb.observe.events(id, from)
    for _, line in page.lines do
      if line.kind == "start" and line.frames_off then
        say("NO SCREENSHOTS", line.frames_off)
      elseif line.kind == "window" then
        -- no title: a recording's front window may be any app's
        window = `{line.process} {line.width}x{line.height}`
        table.insert(wins, line)
      elseif line.kind == "elements" then
        controls = { file = line.file, t = line.shot_t or line.t }
      elseif line.kind == "out" and line.op ~= "move" then
        if line.op == "down" then
          held[line.key] = true
        elseif line.op == "up" then
          held[line.key] = nil
        end
        note(sent, line, `{line.op} {line.key or line.text or line.delta or ""}`)
      elseif line.kind == "down" then
        note(did, line, line.key)
      elseif line.kind == "scroll" then
        note(did, line, `scroll {line.delta}`)
      elseif line.kind == "crop" and line.px and clicks[line.click] then
        local click = clicks[line.click]
        click.list[click.at] ..= ` color {line.px}`
      elseif line.kind == "mark" then
        table.insert(waiting, { line = line, window = window, controls = controls, sent = sent, did = did })
        sent, did = {}, {}
      elseif line.kind == "frame" then
        while waiting[1] and line.shot_t >= waiting[1].line.t do
          show(table.remove(waiting, 1), line)
        end
      elseif line.kind == "end" then
        ended = true
        say("ENDED", line.reason)
      end
    end
    if page.next == from then
      break
    end
    from = page.next
  end
  for _, mark in waiting do
    show(mark, nil)
  end
  local keys = {}
  for key in held do
    table.insert(keys, key)
  end
  say("HELD", #keys == 0 and "nothing: every key and button Rebind pressed was released" or table.concat(keys, ", "))
  return table.concat(out, "\n")
end

-- the developer's default web browser by name, from LaunchServices' handler
-- for https links; nil where it cannot be read or on Windows
function default_browser()
  if not MAC then
    return nil
  end
  local ok, r = pcall(rb.system.exec, [[osascript -l JavaScript -e 'ObjC.import("AppKit"); $.NSWorkspace.sharedWorkspace.URLForApplicationToOpenURL($.NSURL.URLWithString("https://")).path.lastPathComponent.stringByDeletingPathExtension.js']])
  local name = ok and r.exit == 0 and string.gsub(r.stdout, "%s+$", "") or ""
  return name ~= "" and name or nil
end

-- whether the recording a run kept is still the one running
local function recording(S)
  local now = S.rec and rb.observe.status()
  return now and now.id == S.rec.id or false
end

function drive(task)
  if task.goal and not task.steps then
    return "FAIL drive takes steps: give them as steps = { ... }"
  end
  if not coroutine.isyieldable() then
    return "FAIL drive needs Rebind 3.24.0 or later: on this Rebind a rebind x chunk cannot wait"
  end
  local S = drive_state
  local over = task.app and task.reset
  if S and S.busy and not over then
    return "FAIL another drive call is still running"
  end
  if task.app then
    if S and recording(S) and not over then
      return "FAIL an earlier run left its recording running; continue it with no app, or pass reset = true"
    end
    if S then
      -- a call of the earlier run that is still going stops at its next
      -- wait or send, so two runs never drive the computer together
      S.abandoned = true
      if recording(S) then
        pcall(rb.observe.stop)
      end
      S.rec = nil
    end
    -- what an earlier run kept open and still owns, handed back by task.luau
    local kept = task.own or {}
    local R = { app = task.app, mine = {}, made = kept.made or {}, tabbed = kept.tabbed, kept = kept.kept, own = {}, fresh = true, looks = 0, reads = 0 }
    -- the windows the run works in: its target, however it became the
    -- target, and every window it made. Only their titles are shown.
    function R.works_in(handle)
      return R.made[handle] or (R.target ~= nil and R.target.handle == handle)
    end
    S = R
    drive_state = S
  elseif not S then
    return "FAIL nothing to continue: no earlier drive call in this Rebind session"
  end
  S.busy = true
  -- this call's hold on the run overlay: a later call takes it over
  S.widget = {}
  -- the screen may have changed since the last call
  S.seen = nil
  local out = {}
  drive_log = out
  local ran, ok, err = pcall(run, task, S, out)
  if not ran then
    ok, err = false, ok
  end
  local function say(...)
    table.insert(out, table.concat({ ... }, " "))
  end
  -- nothing is left held. No window is closed unless a step
  -- asked: the run's state stays, and a call with no app continues it.
  for _, key in S.abandoned and {} or { "LMeta", "LCtrl", "LShift", "LAlt", "Mouse1" } do
    pcall(rb.hid.up, key)
  end
  -- what follows may raise; busy is cleared and the last line written anyway
  local ended, why = pcall(function()
    local missing = {}
    for handle in S.mine do
      local there = false
      for _, w in rb.window.list() do
        there = there or w.handle == handle
      end
      if not there then
        table.insert(missing, tostring(handle))
      end
    end
    say("END developer windows missing:", #missing == 0 and "none" or table.concat(missing, ", "))
    if not task.keep_recording and S.rec then
      local id = S.rec.id
      if recording(S) then
        -- a screenshot lands after its moment: wait for one past the last mark
        local stop = os.clock() + 3
        local now = rb.observe.status()
        local elapsed = now and now.elapsed_ms or 0
        local from, landed = 0, false
        while not landed and os.clock() < stop do
          local page = rb.observe.events(id, from)
          for _, line in page.lines do
            landed = landed or (line.kind == "frame" and line.shot_t >= elapsed)
          end
          -- the next page at once; past the last one, wait for new lines
          if page.next == from then
            rb.sleep(200)
          end
          from = page.next
        end
        local s = rb.observe.stop()
        say("RECORDING", id, "stopped", tostring(s.reason), "marks", tostring(s.marks), "frames", tostring(s.frames))
      else
        say("RECORDING", id, "had already ended")
      end
      S.rec = nil
      local read, text = pcall(evidence, id)
      say(read and text or ("evidence could not be read: " .. tostring(text)))
    end
  end)
  S.busy = false
  if not ended then
    ok, err = false, (ok and "" or tostring(err) .. "; ") .. "after the steps: " .. tostring(why)
  end
  -- drive's own panel goes; a failure shows in red for 5 s first, unless
  -- the caller asked for quiet (accomplish shows the task's own verdict)
  if not S.abandoned and not drive_progress then
    if ok or task.quiet then
      pcall(run_widget, nil, S.widget)
    else
      local token = S.widget
      pcall(run_widget, { lines = { { { "Rebind is controlling " .. S.app, "text", true } }, { { "FAIL " .. tostring(err), "danger" } } }, fraction = 1, tone = "danger" }, token)
      pcall(rb.after, 5000, function()
        pcall(run_widget, nil, token)
      end)
    end
  end
  say(ok and "PASS" or ("FAIL " .. tostring(err)))
  return table.concat(out, "\n")
end

return "drive({ app, steps, record, alerts, keep_recording, reset }), evidence(id) and default_browser() are loaded"
