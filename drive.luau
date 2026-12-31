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
-- steps that only send: no look at the controls is taken between two of
-- them. A click is one: the step after it waits for what it needs itself
local BLIND = { keys = true, type = true, paste = true, menu = true, click = true, choose = true, stroke = true }

-- a text cut to its head and its tail, white space folded
-- text with every broken UTF-8 sequence dropped: a cut by bytes can split
-- a character, and a line that is not valid text is lost whole on its way
-- to the caller
function sane(s)
  if utf8.len(s) then
    return s
  end
  local out, i, n = {}, 1, #s
  while i <= n do
    local c = string.byte(s, i)
    local len = c < 0x80 and 1 or (c >= 0xC2 and c < 0xE0) and 2 or (c >= 0xE0 and c < 0xF0) and 3 or (c >= 0xF0 and c < 0xF5) and 4 or 0
    local ok = len > 0 and i + len - 1 <= n
    for k = i + 1, ok and i + len - 1 or i do
      local b = string.byte(s, k)
      ok = ok and b >= 0x80 and b < 0xC0
    end
    if ok then
      table.insert(out, string.sub(s, i, i + len - 1))
      i += len
    else
      i += 1
    end
  end
  return table.concat(out)
end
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
  -- the bench's pause (REBIND_PAUSE_FILE, in the relay's environment): while
  -- that file exists nothing is sent. `hold` is set below, once in_front exists.
  local hold
  local function wait(ms, fn)
    local stop = os.clock() + ms / 1000
    while true do
      current()
      stop += hold()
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
    -- without the hit test: on a web page it costs most of a second, and
    -- only the control a step is about to click needs it (clear_at)
    local found, status = rb.screen.elements({})
    S.looks += 1
    S.seen, S.seen_at = status == nil and found or nil, rb.system.time()
    return found, status
  end
  -- whether nothing covers this control: one hit-tested lookup by its name
  local function clear_at(e)
    -- a container (a list, a group, a text area) holds what a hit test
    -- lands on, which would read as covered: only single controls are tested
    if not (string.find(e.role, "Button") or e.role == "AXCheckBox" or e.role == "AXLink" or e.role == "AXMenuItem" or e.role == "AXTextField") then
      return true
    end
    local ok, found = pcall(rb.screen.elements, { name = e.name, exact = true, hit_test = true })
    for _, c in ok and found or {} do
      if c.x == e.x and c.y == e.y and c.covered then
        -- said in the failure: a list of suggestions over a field is the usual cause
        S.hidden = e.name
        return false
      end
    end
    return true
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
    -- web = false: the tabs are the browser's own, and a walk that also
    -- took in the page's controls made every count cost most of a second
    local found, status = rb.screen.elements({ id = "AXTabButton", timeout = 3000, web = false })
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
    hold()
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
    hold()
    -- the pointer glides there: 100 ms, or 300 ms with speed = "human"
    rb.hid.move_to(x, y, human and 300 or 100)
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
    S.clicked = S.clicked or {}
    S.clicked[what] = { x = e.x, y = e.y, width = e.width, height = e.height, name = "" }
    S.seen = nil
    hold()
    rb.hid.press("Mouse1", human and 40 or 20)
    S.sent_at = rb.system.time()
  end
  -- a control or, failing that, a word with one of these names inside `w`
  local function find(w, names, near)
    -- a kept list that misses every name is looked at again once, so a
    -- control that came since is not clicked as a word
    for _ = 1, 2 do
      local kept = S.seen ~= nil
      local list = controls(w)
      for _, name in names do
        -- every control of that name: two in different places (a second
        -- form of the same kind) are told apart by near, never by guessing
        local same = {}
        -- by the whole name, else by a part of it in any letter case: a web
        -- button is often named with its shortcut after it
        for pass = 1, 2 do
          local low = string.lower(name)
          for _, e in (pass == 1 or (#same == 0 and #low >= 3)) and list or {} do
            local hit = pass == 1 and e.name == name or pass == 2 and e.name ~= "" and string.find(string.lower(e.name), low, 1, true) ~= nil
            if hit and clear_at(e) then
              local dup = false
              for _, o in same do
                dup = dup or (math.abs(o.x - e.x) < 8 and math.abs(o.y - e.y) < 8)
              end
              if not dup then
                table.insert(same, e)
              end
            end
          end
        end
        -- a toolbar, a group and a button can share a name: the button is
        -- the one to click when it is the only single control among them
        if #same > 1 then
          local single = {}
          for _, e in same do
            if string.find(e.role, "Button") or e.role == "AXCheckBox" or e.role == "AXLink" or e.role == "AXMenuItem" or e.role == "AXTextField" then
              table.insert(single, e)
            end
          end
          same = #single == 1 and single or same
        end
        local links = #same > 1
        for _, e in same do
          links = links and (e.role == "AXLink" or e.role == "AXHeading" or e.role == "AXStaticText")
        end
        if #same > 1 and not links then
          -- the one this run clicked before under that name is meant again
          local anchor = not near and S.clicked and S.clicked[name] or nil
          for _, e in near and list or {} do
            anchor = anchor or (string.find(string.lower(e.name), string.lower(tostring(near)), 1, true) and e or nil)
          end
          if not anchor then
            error(`{#same} controls are named "{name}"{near and `, and nothing is named "{near}"` or ""}: add near = "<the name of something beside the one you mean>"; nothing was clicked`, 0)
          end
          table.sort(same, function(a, b)
            local function far(e)
              return math.abs(e.x + e.width / 2 - anchor.x - anchor.width / 2) + math.abs(e.y + e.height / 2 - anchor.y - anchor.height / 2)
            end
            return far(a) < far(b)
          end)
        end
        if same[1] then
          return same[1], name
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
  -- paused: keys and buttons up, the run overlay says so, nothing is sent
  -- until the file is gone; the call's clock is pushed forward by the pause
  -- and the target brought forward again. Returns the seconds it held.
  local PAUSE = rb.env.get("REBIND_PAUSE_FILE")
  local function paused()
    return PAUSE ~= nil and PAUSE ~= "" and select(2, pcall(rb.system.exec, '[ -e "$REBIND_PAUSE_FILE" ]')).exit == 0
  end
  function hold()
    if S.holding or not paused() then
      return 0
    end
    S.holding = true
    local from = os.clock()
    for _, key in { "LMeta", "LCtrl", "LShift", "LAlt", "Mouse1" } do
      pcall(rb.hid.up, key)
    end
    local was = S.view or { state = "run" }
    if drive_hold then
      pcall(drive_hold, true)
    elseif not S.abandoned then
      pcall(run_widget, run_view(S.app, { state = "paused", i = was.i, n = was.n, kind = was.kind, detail = was.detail, fraction = was.fraction }), S.widget)
    end
    while paused() and not S.abandoned do
      rb.sleep(200)
    end
    local gap = os.clock() - from
    deadline += gap
    if was.began then
      was.began += gap * 1000
    end
    say(string.format("  paused %d s", math.floor(gap + 0.5)))
    if drive_hold then
      pcall(drive_hold, false)
    elseif not S.abandoned then
      pcall(run_widget, run_view(S.app, was), S.widget)
    end
    pcall(in_front)
    S.holding = false
    return gap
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
    local polls, same, reused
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
          -- counting tabs walks the whole app, a web page's controls
          -- included: only when the title changed, or every fifth poll
          polls = (polls or 0) + 1
          local moved = now.title ~= host.title
          local n = tabs(now)
          if n and n > had then
            tab = n
            return now
          end
          -- the title changed and no tab was added on five polls running:
          -- the app went to a tab it already had, which is then the target
          same = moved and n == had and (same or 0) + 1 or 0
          if same >= 5 then
            reused = true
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
    if reused then
      -- nothing was opened: the tab and its window stay the person's
      S.kept = S.kept or {}
      S.kept[S.target.handle] = true
      table.insert(sent, `went to a tab {called(S.target)} already had`)
      return
    end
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
    -- { "open", url, tab = "Mail" }: a tab the app already has with that
    -- name is used as it is; only when there is none is the page opened
    if step.tab and pcall(STEPS.use, { "use", tab = step.tab }) then
      say("  used the tab the app already had for", what)
      return
    end
    step = table.clone(step)
    -- an app that has a window shows a new tab within a third of a second:
    -- a longer wait there is only the page being open already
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
    -- { "use", tab = "Mail" } or a list: the tab the app already has whose
    -- title holds one of the names, in the window that holds it. The tab
    -- and its window stay the person's: close never closes them
    if step.tab then
      local names = type(step.tab) == "table" and step.tab or { step.tab }
      local found = rb.screen.elements({ id = "AXTabButton", timeout = 3000, web = false })
      local hit
      for _, name in names do
        for _, e in found do
          hit = hit or (e.id == "AXTabButton" and string.find(string.lower(e.name), string.lower(tostring(name)), 1, true) and e or nil)
        end
      end
      -- no title holds the name (a site is not always named in its tab):
      -- with ai = true a model picks the tab from the titles, text only
      if not hit and task.ai then
        local choices, by = {}, {}
        for _, e in found do
          local title = string.sub(e.name, 1, 150)
          if e.id == "AXTabButton" and title ~= "" and not by[title] and #choices < 31 then
            by[title] = e
            table.insert(choices, title)
          end
        end
        table.insert(choices, "none of these")
        local ok, choice, p = pcall(drive_decide, `Which browser tab is "{named(step.tab)}"?`, { choices = choices, state = { tabs = #choices - 1 } })
        -- half is enough: several tabs of one site share the weight, and a
        -- wrong tab costs a switch, which the next step's failure shows
        if ok and by[choice] and p >= 0.5 then
          say(`  used the tab "{string.sub(choice, 1, 60)}" for "{named(step.tab)}": a model chose it at {string.format("%.2f", p)}`)
          hit = by[choice]
        end
      end
      if not hit then
        local titles = {}
        for _, e in found do
          if e.id == "AXTabButton" and #titles < 12 then
            table.insert(titles, `"{string.sub(e.name, 1, 50)}"`)
          end
        end
        error(`no tab of {S.app} is named "{named(step.tab)}"; its tabs: {table.concat(titles, ", ")}`)
      end
      for _, w in windows() do
        if hit.x >= w.x and hit.y >= w.y and hit.x + hit.width <= w.x + w.width and hit.y + hit.height <= w.y + w.height then
          S.target = w
        end
      end
      if not S.target then
        error(`the tab "{hit.name}" is in no window on screen`)
      end
      S.kept = S.kept or {}
      S.kept[S.target.handle] = true
      in_front(true)
      press(hit, hit.name)
      return
    end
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
    -- a prompt or panel the app holds in front of the window named has the
    -- keyboard: the steps then work there, as after a step that raised one
    local function forward()
      local ok, err = pcall(in_front, true)
      if not ok and not fresh() then
        error(err, 0)
      end
    end
    for _, w in windows() do
      if w.handle == step[2] or w.title == step[2] then
        S.target = w
        return forward()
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
      return forward()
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
        local ok, choice, p = pcall(drive_decide, `Does this window show the text "{named(step[2])}"? Ignore letter case and line breaks.`, {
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
      -- a copy just sent needs a moment to reach the clipboard
      local early = 400 - (rb.system.time() - (S.sent_at or 0))
      if early > 0 then
        rb.sleep(early)
      end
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
      if step.controls then
        -- { "read", controls = true }: what can be clicked there by name,
        -- so a page or app not seen before is learned in one call
        local names, seen, tabs_of = {}, {}, {}
        -- of a web page only what is inside the page, not the browser's
        -- own toolbars: the largest web area in the window bounds it
        local page
        for _, c in (look()) do
          if (c.id == "AXWebArea" or c.role == "AXWebArea") and c.x >= w.x and c.y >= w.y and (not page or c.width * c.height > page.width * page.height) then
            page = c
          end
        end
        local wanted = step.find and (type(step.find) == "table" and step.find or { step.find }) or nil
        for _, c in controls(w) do
          local inside = not page or (c.x >= page.x and c.y >= page.y and c.x + c.width <= page.x + page.width and c.y + c.height <= page.y + page.height)
          local keep = wanted == nil
          for _, word in wanted or {} do
            keep = keep or string.find(string.lower(c.name), string.lower(tostring(word)), 1, true) ~= nil
          end
          -- what is acted on: a row, a cell, a group or a long link is the
          -- page's content, listed only when find asks for it
          local acted = string.find(c.role, "Button") or string.find(c.role, "Text") or string.find(c.role, "Menu") or c.role == "AXCheckBox" or c.role == "AXComboBox" or c.role == "AXList" or c.role == "AXSlider" or (c.role == "AXLink" and #c.name <= 30)
          keep = keep and (wanted ~= nil or acted ~= nil and acted ~= false)
          local line = `{string.gsub(c.role, "^AX", "")} "{#c.name > 60 and string.sub(c.name, 1, 60) .. "…" or c.name}"`
          if c.id == "AXTabButton" then
            table.insert(tabs_of, `"{string.sub(c.name, 1, 40)}"`)
          elseif inside and keep and not seen[line] then
            seen[line] = #names + 1
            table.insert(names, line)
          elseif inside and keep and not string.find(names[seen[line]], " x2$") then
            -- the same name in a second place: said, so near can pick one
            names[seen[line]] ..= " x2"
          end
        end
        text = (#tabs_of > 0 and "tabs: " .. table.concat(tabs_of, ", ") .. "\n" or "") .. table.concat(names, ", ")
        step = table.clone(step)
        step.find = nil
      elseif not step[2] then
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
    say(string.sub(text, 1, step.controls and 4000 or 3000))
  end
  -- { "save", "/full/path/name.txt" }: the clipboard's text goes into that
  -- file, its folders made: text too long to print and write back by hand
  function STEPS.save(step)
    local path = tostring(step[2])
    -- a copy just sent needs a moment to reach the clipboard
    local text = wait(2000, function()
      local t = rb.clipboard.get() or ""
      return t ~= "" and rb.system.time() - (S.sent_at or 0) >= 300 and t or nil
    end) or ""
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
  -- one question to the model about the window in front, shown the window
  -- and its text: the choice it makes and how sure it is
  local function judge(question, choices, part)
    if not task.ai then
      error("this step asks a model: it needs ai = true")
    end
    if not fresh() then
      pcall(in_front)
    end
    local w = fresh() or target()
    if not w then
      error("no target window to ask about")
    end
    -- the picture of the window and its title: reading its text first
    -- would cost over a second and tell the model nothing it cannot see
    -- a named part of the window (a text area, a toolbar) is shown alone:
    -- small things in it are then large enough for the model to judge
    local e = part and find(w, { part }) or nil
    local r = e and { x = e.x, y = e.y, w = math.max(e.width, 40), h = math.max(e.height, 40) } or { x = w.x, y = w.y, w = w.width, h = w.height }
    return drive_decide(question, { choices = choices, state = { window = w.title }, region = r })
  end
  function STEPS.verify(step)
    -- { "verify", "statement" } or { "verify", "statement", of = "Message Body" }
    -- for one part of the window. Only a sure no fails the step: a model
    -- that is unsure is said so under VERIFY and the run goes on, since a
    -- doubt is no proof either way
    local choice, p = judge(`Is this true of what is shown? {step[2]}`, { "yes", "no" }, step.of)
    local sure = p >= 0.7
    say(`VERIFY {S.step}: {sure and choice or "unsure"} ({choice} at {string.format("%.2f", p)})`)
    if sure and choice == "no" then
      error(`"{step[2]}": the model says no at {string.format("%.2f", p)}`)
    end
  end
  -- { "ask", "Which font does the toolbar show?", { "Garamond", "Georgia" } }:
  -- prints the model's choice under ASK <n>:, so one fact about the screen
  -- comes back without the whole window's text. Never fails on the answer
  function STEPS.ask(step)
    local choice, p = judge(tostring(step[2]), step[3] or { "yes", "no" }, step.of)
    say(`ASK {S.step}: {choice} ({string.format("%.2f", p)})`)
  end
  -- { "when", "a prompt asks to share location", steps = { { "click", "Not Now" } } }:
  -- the steps run only when the model says the statement is true of the
  -- window: a state that may or may not be there costs no extra call
  function STEPS.when(step)
    local choice, p = judge(`Is this true of the window? {step[2]}`, { "yes", "no" }, step.of)
    local yes = choice == "yes" and p >= 0.7
    say(`  when "{step[2]}": {choice} at {string.format("%.2f", p)}, {yes and "its steps run" or "its steps are skipped"}`)
    for _, inner in yes and step.steps or {} do
      local kind = type(inner) == "table" and inner[1]
      if not STEPS[kind] or kind == "when" then
        error(`when cannot hold the step {tostring(kind)}`)
      end
      STEPS[kind](inner)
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
    S.hidden = nil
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
            e = e or (c.name == name and clear_at(c) and c or nil)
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
          rb.sleep(step.pause or 60)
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
      local e, name = find(w, names, step.near)
      return e and { e = e, name = name }
    end)
    -- { "click", "the text size button", look = true } or, with ai = true, a
    -- name nothing matched: a model shown the window says where it is, and
    -- a second look at that spot alone must agree before the click
    if not hit and task.ai then
      local w = scope()
      local what = tostring(names[1])
      local ok, at = pcall(drive_find, what, w and { at = { x = w.x + w.width / 2, y = w.y + w.height / 2 } } or nil)
      if ok and at and w and at.x >= w.x and at.x <= w.x + w.width and at.y >= w.y and at.y <= w.y + w.height then
        local sure, choice, p = pcall(drive_decide, `Is the thing at the centre of this picture "{what}"?`, {
          choices = { "yes", "no" },
          region = { x = at.x - 60, y = at.y - 40, w = 120, h = 80 },
        })
        say(`  a model placed "{what}" at {math.floor(at.x)},{math.floor(at.y)}: {sure and `{choice} at {string.format("%.2f", p)}` or "not confirmed"}`)
        if sure and choice == "yes" and p >= 0.8 then
          hit = { e = { x = at.x - 1, y = at.y - 1, width = 2, height = 2 }, name = what }
        end
      end
    end
    if not hit then
      -- the controls that share a word with the name, so the fix is one reply
      local near, w = {}, scope()
      for _, c in w and controls(w) or {} do
        for _, name in names do
          for word in string.gmatch(string.lower(tostring(name)), "%w%w%w%w+") do
            if #near < 10 and #c.name <= 60 and c.id ~= "AXTabButton" and string.find(string.lower(c.name), word, 1, true) and not table.find(near, `"{c.name}"`) then
              table.insert(near, `"{c.name}"`)
            end
          end
        end
      end
      local hidden = S.hidden
      S.hidden = nil
      if hidden then
        error(`"{hidden}" is there but something in front covers it (a list of suggestions, a pop-up): close that first, with Enter, Tab or Escape as fits; nothing was clicked`)
      end
      error(`nothing named "{table.concat(names, '" or "')}" in the window{#near > 0 and "; near: " .. table.concat(near, ", ") or `; \{ "read", controls = true \} lists what can be clicked`}`)
    end
    press(hit.e, hit.name)
  end
  -- { "choose", "Font", "Garamond" }: clicks the control of that name (a
  -- pop-up, a menu button, a list), waits for the item it then shows, and
  -- clicks it: one step, so the item is never looked for before it is there
  function STEPS.choose(step)
    -- a menu a failed step left open already shows the item: clicking its
    -- opener again would close it, so the item is taken as it is
    local w0 = scope()
    local list = w0 and controls(w0) or {}
    local shown
    for _, c in list do
      shown = shown or (c.role == "AXMenuItem" and c.name == step[3] and c or nil)
    end
    if shown then
      return press(shown, shown.name)
    end
    -- the name may be a label written beside the control, not the control's
    -- own name (a pop-up is often named by the value it holds): the pop-up,
    -- combo box or menu button nearest to the right of that word, on its
    -- line, is then the one to open
    local named_one = false
    local low = string.lower(tostring(step[2]))
    for _, c in list do
      named_one = named_one or string.find(string.lower(c.name), low, 1, true) ~= nil
    end
    local page = not named_one and w0 and text_of(w0) or nil
    local word = page and page:find(tostring(step[2]), { exact = true }) or nil
    if word then
      local best, gap
      for _, c in list do
        local opens = c.role == "AXPopUpButton" or c.role == "AXComboBox" or c.role == "AXMenuButton"
        local level = c.y < word.y + word.h and c.y + c.height > word.y
        local d = c.x - (word.x + word.w)
        if opens and level and d >= -4 and d < 400 and (not gap or d < gap) then
          best, gap = c, d
        end
      end
      if best then
        say(`  "{tostring(step[2])}" is a label: opening the {string.gsub(best.role, "^AX", "")} beside it`)
        press(best, tostring(step[2]))
      else
        STEPS.click({ "click", step[2], near = step.near, timeout = step.timeout })
      end
    else
      STEPS.click({ "click", step[2], near = step.near, timeout = step.timeout })
    end
    local hit = wait(step.timeout or 3000, function()
      local w = scope()
      local e, name = nil, nil
      if w then
        e, name = find(w, { step[3] })
      end
      return e and { e = e, name = name }
    end)
    if not hit then
      -- what it does offer, for the fix, and the menu closed again by a
      -- second click on what opened it, so the window is as it was
      S.seen = nil
      local w, items = scope(), {}
      for _, c in w and controls(w) or {} do
        if c.role == "AXMenuItem" and #items < 30 then
          table.insert(items, `"{c.name}"`)
        end
      end
      -- with ai = true a model names the item nearest to what was asked
      -- (a font the app calls otherwise): taken when it is sure, and said
      if task.ai and #items >= 2 then
        local plain = {}
        for _, c in controls(w) do
          if c.role == "AXMenuItem" and #plain < 30 and not table.find(plain, c.name) then
            table.insert(plain, c.name)
          end
        end
        table.insert(plain, "none of these")
        local ok, choice, p = pcall(drive_decide, `Which menu item is the same thing as, or the nearest thing to, "{tostring(step[3])}"?`, { choices = plain, state = { menu = tostring(step[2]) } })
        if ok and choice ~= "none of these" and p >= 0.6 then
          for _, c in controls(w) do
            if c.role == "AXMenuItem" and c.name == choice then
              say(`  chose "{choice}" for "{tostring(step[3])}": the menu has no item of that name, and a model named the nearest at {string.format("%.2f", p)}`)
              return press(c, c.name)
            end
          end
        end
      end
      local opener = S.clicked and S.clicked[tostring(step[2])]
      if opener then
        pcall(press, opener, tostring(step[2]))
      end
      error(`"{tostring(step[2])}" has nothing named "{tostring(step[3])}"; it offers: {table.concat(items, ", ")}. It was closed again; nothing was chosen`)
    end
    rb.sleep(120)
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
    hold()
    -- one report holds at most 127 notches
    rb.hid.scroll(math.clamp(n, -127, 127))
    S.sent_at = rb.system.time()
  end
  -- { "stroke", { { x, y }, ... } }: presses the mouse button at the first
  -- point, glides through the rest and lets go: a drag, or a line drawn.
  -- Points are fractions from 0 to 1 of the window in front, or of the
  -- control or word `over` names, so a job holds at any window size. A list
  -- of such lists is several strokes; square = true keeps a shape's
  -- proportions. The button is let go even when a move fails.
  function STEPS.stroke(step)
    local form = 'stroke takes points as fractions of the window, two or more: { "stroke", { { 0.2, 0.5 }, { 0.8, 0.5 } } }'
    local function point(p)
      return type(p) == "table" and type(p[1]) == "number" and type(p[2]) == "number" and p[1] >= 0 and p[1] <= 1 and p[2] >= 0 and p[2] <= 1
    end
    local list = step[2]
    if type(list) ~= "table" or #list == 0 then
      error(form)
    end
    local strokes = point(list[1]) and { list } or list
    for _, s in strokes do
      if type(s) ~= "table" or #s < 2 then
        error(form)
      end
      for _, p in s do
        if not point(p) then
          error(form)
        end
      end
    end
    if not fresh() then
      pcall(in_front)
    end
    local w = scope()
    if not w then
      error("no window to draw in")
    end
    local e, what = { x = w.x, y = w.y, width = w.width, height = w.height }, "the window"
    if step.over then
      local names = type(step.over) == "table" and step.over or { step.over }
      local hit = wait(step.timeout or 3000, function()
        local f, name = find(scope() or w, names)
        return f and { e = f, name = name }
      end)
      if not hit then
        error(`nothing named "{table.concat(names, '" or "')}" in the window`)
      end
      e, what = hit.e, hit.name
    end
    S.seen = nil
    -- square = true: the points sit in the largest square centred in the
    -- window or control, so a shape keeps its proportions
    local bx, by, bw, bh = e.x, e.y, e.width, e.height
    if step.square then
      local side = math.min(bw, bh)
      bx, by, bw, bh = bx + (bw - side) / 2, by + (bh - side) / 2, side, side
    end
    local n = 0
    for _, s in strokes do
      hold()
      rb.hid.move_to(bx + s[1][1] * bw, by + s[1][2] * bh, 150)
      rb.sleep(40)
      rb.hid.down("Mouse1")
      -- a canvas that smooths its line lags the pointer: it is given a
      -- moment to take the press, and to reach the last point before the
      -- button goes up
      rb.sleep(60)
      local ok, err = pcall(function()
        for i = 2, #s do
          rb.hid.move_to(bx + s[i][1] * bw, by + s[i][2] * bh, step.ms or 60)
        end
        rb.sleep(120)
      end)
      rb.hid.up("Mouse1")
      rb.sleep(40)
      if not ok then
        error(err, 0)
      end
      n += #s
    end
    table.insert(sent, `{#strokes} stroke(s) of {n} points over "{what}"`)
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
      -- left open and said, not a failure: the work before it stands, and
      -- the window is the person's to keep
      say(`  left open: "{title}" is a window {S.app} already had, and close closes only what this run opened`)
      return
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
  local function label_of(step)
    if type(step) ~= "table" then
      return "function", ""
    end
    return step[1], (step[1] == "type" or step[1] == "paste") and "{text}"
      or step[1] == "stroke" and "{points}"
      or type(step[2]) == "table" and table.concat(step[2], " or ")
      or tostring(step[2] or "")
  end

  local ok, err = true, nil
  for i, step in ipairs(task.steps or {}) do
    local name = type(step) == "function" and "function" or step[1]
    hold()
    -- whoever watches the run (the bench's overlay) hears each step
    -- start; with no watcher drive shows its own panel. An abandoned call
    -- draws nothing.
    local kind, shown = label_of(step)
    local view = { state = "run", i = i, n = #task.steps, kind = kind, detail = shown, fraction = (i - 1) / #task.steps, began = rb.system.time() }
    if drive_progress and not S.abandoned then
      pcall(drive_progress, view)
    elseif not S.abandoned then
      S.view = view
      pcall(run_widget, run_view(S.app, view), S.widget)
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
    -- no look after a step that passed unless it is the job's last: a step
    -- that needs the controls takes its own look, and on a web page each
    -- look walks thousands of them
    local quick = ok and not human and type(after) == "table" or false
    pcall(state, `{i} {name} {detail} {ok and "PASS" or ("FAIL " .. tostring(err))}`, quick)
    -- what the failed step last read, when that window is the one in
    -- front: a window under another could show the other's text
    local lead = leading()
    if not ok and S.shown and lead and lead.handle == S.shown.handle then
      say("  front", (rb.app.front() or { name = "none" }).name, `"{lead.title}"`)
      say("  shows", ends(S.shown.text, 300, 1200))
    end
    -- the step's time on the run overlay once it ends
    view = { state = ok and "done" or "fail", i = i, n = #task.steps, kind = kind, detail = shown, secs = (rb.system.time() - began) / 1000, err = err, fraction = i / #task.steps }
    if drive_progress and not S.abandoned then
      pcall(drive_progress, view)
    elseif not S.abandoned and ok then
      S.view = view
      pcall(run_widget, run_view(S.app, view), S.widget)
    end
    if not ok then
      break
    end
  end
  return ok, err
end

-- the one run overlay: a panel in the screen's bottom right corner, Microsoft blue,
-- drawn by drive for its own steps and by the bench for its phases. The
-- handle and its holder are globals, so loading this file again mid-run
-- keeps them, and only the holder's token removes the panel. Overlays are
-- not captured unless run_widget_capture is set (the preview does).
function run_widget_cut(s, n)
  s = tostring(s):gsub("[\r\n\t]+", " ")
  if (utf8.len(s) or #s) <= n then
    return s
  end
  local head = string.sub(s, 1, (utf8.offset(s, n) or n + 1) - 1)
  return (string.match(head, "^(.*)%s%S*$") or head) .. "…"
end

-- every model call of the runner goes through these two, and the count
-- (drive_models) lives for the whole job: task.luau resets it
drive_models = 0
function drive_decide(...)
  drive_models += 1
  return rb.ai.decide(...)
end
function drive_find(...)
  drive_models += 1
  return rb.ai.find(...)
end

-- what the panel says in each state of a run: one title row (who, and the
-- step of how many) and one status row (what, and how long). Tones: accent
-- while running, dim once a step is done, warning when paused, danger for a
-- failure. Every caller shows this design; a view is a state and its numbers.
-- state: run, done, paused or fail. i, n, kind, detail, secs, err, fraction.
function run_view(app, s)
  local at = s.n and { { string.format("step %d of %d", s.i, s.n), "dim" } } or nil
  local title = ({ paused = { "Paused", "warning" }, fail = { "Failed", "danger" } })[s.state]
  if title then
    local status = s.state == "paused" and { { "F7 resumes" } } or { { tostring(s.err), "danger" } }
    return { lines = { { { title[1], title[2], true }, { "  " .. app, "dim" }, right = at }, status }, fraction = s.fraction, tone = title[2] }
  end
  local dim = s.state == "done"
  local row = s.kind and { { s.kind, dim and "dim" or "accent" }, { "  " .. s.detail, dim and "dim" or "text" } } or {}
  -- a step in progress counts its seconds: the panel redraws itself each second
  local running = s.state == "run" and s.began
  local clock = running and string.format("%d s", (rb.system.time() - s.began) // 1000) or s.secs and string.format("%.1f s", s.secs)
  -- the model calls of this job, once there is one
  local models = drive_models > 0 and `model calls {drive_models}` or nil
  row.right = (clock or models) and { { models and clock and `{models}   {clock}` or models or clock, "dim" } } or nil
  return {
    lines = { { { "Controlling ", "dim" }, { app, "text", true }, right = at }, row },
    fraction = s.fraction,
    tick = running and function()
      return run_view(app, s)
    end or nil,
  }
end

function run_widget(view, token)
  -- a view with a tick redraws itself each second until the next draw or
  -- the panel's removal; a panel nobody drew leaves no timer behind
  if run_widget_clock and (view ~= nil or run_widget_token == token) then
    pcall(run_widget_clock.stop, run_widget_clock)
    run_widget_clock = nil
  end
  if view == nil then
    if run_widget_surface and run_widget_token == token then
      pcall(run_widget_surface.remove, run_widget_surface)
      run_widget_surface, run_widget_token = nil, nil
    end
    return
  end
  -- the rebind theme's shape on a Microsoft blue panel (#0078D4), by the
  -- operator's choice of 2026-12-16: white ink, and tones light enough to
  -- read on the blue
  local th, size, pad = table.clone(rb.overlay.themes.rebind), 14, 14
  th.surface, th.border, th.accent, th.dim = "#0078d4", "#ffffff3d", "#ffffff", "#ffffffc2"
  th.select, th.warning, th.danger = "#ffffff38", "#ffd75e", "#ffc2bd"
  local _, lh = rb.overlay.measure("M", size)
  -- a line is a list of { text, role, bold } spans, cut to 64 characters
  -- in all at a word, with an optional right-hand list in .right
  local function spans(line, left)
    local list, w = {}, 0
    for _, sp in ipairs(line or {}) do
      if left <= 0 then
        break
      end
      local text = run_widget_cut(sp[1], left)
      left -= utf8.len(text) or #text
      table.insert(list, { text = text, color = th[sp[2] or "text"] or th.text, bold = sp[3] == true })
      w += rb.overlay.measure(text, size, sp[3] == true)
    end
    return list, w
  end
  local rows, width = {}, 380
  for _, line in view.lines or {} do
    local right, rw = spans(line.right, 24)
    local list, w = spans(line, 64 - (line.right and 16 or 0))
    table.insert(rows, { list = list, right = right, rw = rw })
    width = math.max(width, w + rw + (rw > 0 and 3 or 2) * pad)
  end
  width = math.min(width, 720)
  local height = 2 * pad + #rows * lh + (view.fraction and 18 or 0)
  local ops = { { kind = "rect", w = width, h = height, fill = th.surface, radius = th.radius, shadow = th.shadow } }
  local y = pad
  for _, row in rows do
    table.insert(ops, { kind = "text", x = pad, y = y, size = size, spans = row.list })
    if row.rw > 0 then
      table.insert(ops, { kind = "text", x = width - pad - row.rw, y = y, size = size, spans = row.right })
    end
    y += lh
  end
  if view.fraction then
    local track = width - 2 * pad
    table.insert(ops, { kind = "rect", x = pad, y = y + 8, w = track, h = 4, fill = th.select, radius = 2 })
    table.insert(ops, { kind = "rect", x = pad, y = y + 8, w = track * math.clamp(view.fraction, 0, 1), h = 4, fill = th[view.tone or "accent"], radius = 2 })
  end
  -- a panel rb.overlay.clear removed fails to update: draw a new one
  if not (run_widget_surface and pcall(run_widget_surface.set, run_widget_surface, { width = width, height = height, ops = ops })) then
    run_widget_surface = rb.overlay.surface({ anchor = "bottom-right", display = "active", offset_x = 0, offset_y = 0, work_area = false, width = width, height = height, ops = ops, capturable = run_widget_capture })
  end
  run_widget_token = token
  if view.tick then
    run_widget_clock = rb.timer.after(1000, function()
      run_widget_clock = nil
      pcall(function()
        run_widget(view.tick(), token)
      end)
    end)
  end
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
  return sane(table.concat(out, "\n"))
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
  S.widget, S.view = {}, nil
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
      pcall(run_widget, run_view(S.app, { state = "fail", err = err, fraction = 1 }), token)
      pcall(rb.after, 5000, function()
        pcall(run_widget, nil, token)
      end)
    end
  end
  say(ok and "PASS" or ("FAIL " .. tostring(err)))
  return sane(table.concat(out, "\n"))
end

return "drive({ app, steps, record, alerts, keep_recording, reset }), evidence(id) and default_browser() are loaded"
