# The runner

## Steps: drive

`drive`, which `accomplish` sends steps through, can also carry out steps
on its own and come back with what happened. You choose every step;
nothing is asked of a model:

```sh
rebind x - < <this skill's folder>/drive.luau
rebind x - < <this skill's folder>/remember.luau
rebind x 'return drive({ app = "TextEdit", record = 600, steps = { {"new"}, {"type", "hello world"}, {"expect", "hello world"}, {"close"} } })'
```

It takes the steps in SKILL.md's table, with these details:

- `{"new"}` sends the app's new-window shortcut and waits (8 s) for a new
  window. `{"new", keys = "LMeta+T"}`, `{"new", "LMeta+T"}` and
  `{"new", menu = "New Tab"}` send that shortcut instead, and then a new tab
  of a window the app has also counts. A bare `new` in an app that has a
  window and opens none (a calculator) waits 2.5 s, then works in the window
  it has, as `use` does, and says so.
- `{"use"}`, when no window of the app is in front, takes its first window
  that is no small panel. `{"use", "Title"}` takes the window with that exact
  title, else the one window whose title holds the words in any letter case;
  `{"use", <handle>}` takes a handle. Several windows that hold the words
  fail the step. When a prompt or panel the app holds in front of that window
  has the keyboard, the steps then work there.
- `{"use", tab = "Mail"}` (or a list of names; macOS only) switches to the tab
  the app already has whose title holds a name in any letter case, in the
  window that holds it. With `ai = true` and no title that holds the name, a model picks
  the tab from the tab titles (text only, no picture) and the tab is used at
  p of 0.5 or more; the log says `used the tab "<title>" for "<name>": a model
  chose it at <p>`. With no tab found the step fails and lists up to 12 tab
  titles. The tab and its window stay the developer's: `close` never closes
  them.
- `{"open", "<url or file path>"}` asks the OS to open it in the app (`open
  -a` on macOS, `start` on Windows) and the window or tab that comes forward
  is the target (4 s). A tab in a window the app had counts as one this run
  opened, so `close` closes that tab only. When the app shows it in a window
  it already has and opens nothing, the window in front is the target, and
  stays the developer's. `{"open", "<url>", tab = "Mail"}` first tries
  `use` with that tab and, when one is found, opens nothing and logs `used the
  tab the app already had for <url>`.
- `{"menu", "Paste and Match Style"}` (or a path, `"Edit > Paste..."`) sends
  the shortcut the app's own menu gives that item (`menu_keys`, below). An
  item with no shortcut is pressed in the menu bar by its path with
  `rb.app.menu` (macOS only). An unknown name fails before anything is sent
  and prints up to eight near names.
- `{"click", "Name"}` or a list of names: a control, else a word. A control
  name matches whole, else (for a name of three letters or more) on a part of
  it in any letter case, as a web button is named with its shortcut after it.
  A one-word name of six letters or more takes a word up to two letters apart,
  as a misread: only when exactly one word on screen is that near, neither it
  nor the name is a risky one (Delete, Send and the like), and the log says a
  near match was used.
  - Two controls with the name in different places fail the step before
    anything is sent: `<n> controls are named "<name>": add near = "<the name
    of something beside the one you mean>"`. `near = "Name"` picks the one
    closest to the control that holds that name. A name this run clicked
    before is taken to mean the same control again. Of a toolbar, a group and
    a button with one name, the button alone is taken.
  - A button, link, check box, menu item or text field that something covers (a
    list of suggestions over a field) is not clicked: the step fails and says
    it is covered, and to close what covers it first. Only the control about to
    be clicked is tested for this.
  - With `ai = true` and no control or word of that name, a model shown the
    window says where it is; a second look at a 120 by 80 pixel box there must
    answer yes at p of 0.8 or more before the click. The log says `a model
    placed "<name>" at <x>,<y>: <yes at p or not confirmed>`.
  - A name nothing matches fails with the controls that share a word of four
    letters or more with it (`near: ...`, up to 10), else points to `{"read",
    controls = true}`.
  - With `each = true` every name is clicked in order from one look, 60 ms
    apart (`pause` changes it).
- `{"stroke", {{0.2, 0.5}, {0.8, 0.5}}}` moves to the first point (150 ms),
  presses the left mouse button, waits 60 ms, glides to each later point
  (60 ms each, or `ms = <n>`), waits 120 ms and lets go. A point is a
  fraction from 0 to 1 of the window in front, x from its left edge and y
  from its top, title bar and toolbars included; `over = "Name"` takes the
  fractions of that control or word. `square = true` fits the points to the
  largest square centred there. A list of point lists is drawn stroke by
  stroke. The button is let go even when a move fails. Nothing is checked:
  end with a `read` or a `verify`.
- `{"choose", "Font", "Garamond"}` clicks the control named `Font` (a pop-up,
  a menu button, a list; `near` and `timeout` work as for `click`), waits up to
  3 s for the item it shows, and clicks it: one step. When the item is already
  showing (a menu a failed step left open) it is clicked without opening the
  menu again. When it never shows, with `ai = true` a model may name the
  nearest item, which is clicked at p of 0.6 or more. Otherwise the step fails
  with `"<control>" has nothing named "<item>"; it offers: <up to 30 items>`,
  and the menu is closed again by a second click on what opened it.
- `{"read"}`, `{"read", "Name"}` and `{"read", clipboard = true}` print what
  the window, the named control or the clipboard holds, under `READ <k>:`
  where `<k>` is the step's number in the job, cut to 3,000 characters. A
  named control that is not found prints `(not found)` and nothing. They fail
  when the target is gone, or when two controls share the name.
  `find = "words"` (or a list) prints only the places that hold the words, up
  to eight, each with 200 characters before and 300 after; when none holds the
  whole phrase, each word of four letters or more is tried.
- `{"read", controls = true}` prints, under `READ <k>:` and cut to 4,000
  characters, the app's tabs (`tabs: "...", "..."`) and then the controls
  that can be acted on, as `Role "name"` separated by commas: buttons, text
  fields and areas, menus, check boxes, combo boxes, lists, sliders and links
  with a name of 30 characters or fewer. A name over 60 characters is cut. In a
  window with a web page only the page's own controls come back, not the
  browser's toolbars (the largest web area in the window bounds it). `x2`
  after a name says it appears in a second place, so `near` is needed to click
  it. `find = "words"` lists instead every control whose name holds a word,
  whatever its role.
- `{"ask", "Which font does the toolbar show?", { "Garamond", "Georgia" }}`
  shows the window's picture and title to a model and prints `ASK <k>:
  <choice> (<p>)`. The choices default to yes and no. It never fails on the
  answer. It needs `ai = true`. A model judges coarse states well (is a sheet
  open, which page is this) and fine ones badly: it said "three styles" at 0.77
  when all three were the same. For a fine fact read the control that shows it.
- `{"when", "a prompt asks to share location", steps = { {"click", "Not
  Now"} }}` asks the model the same yes or no and runs its steps only at yes
  with p of 0.7 or more. The log says `when "<statement>": <choice> at <p>, its
  steps run` or `are skipped`. A `when` cannot hold a `when`. It needs `ai =
  true`.
- `{"save", "/full/path"}` writes the clipboard's text to that file, making
  its folders, and says how many characters. It fails on an empty clipboard.
- `{"expect", "text"}` passes when the window shows the text, within 5 s. With
  `ai = true` it waits 2 s, then asks a model shown the window, and passes at
  yes with p of 0.8 or more. `{"expect", {"a", "b"}}` passes when any shows. A
  number with digit grouping matches without it and the reverse (1200 and
  1,200). `exact = true` and `case = true` narrow the match. The `file` form
  waits 3 s. `{"absent", ...}` waits 3 s for the text to be gone.
- `{"verify", "statement"}` asks the model one yes or no question, shown the
  window's picture and its title, and prints `VERIFY <k>:`; only a no with p
  of 0.7 or more fails the step. It needs `ai = true` on the entry or at the
  top of the job, and spends the developer's AI allowance.
- Speed: the pointer glides 100 ms to a click and the click holds 20 ms.
  `speed = "human"` on the entry gives a 300 ms glide and a 40 ms hold. Keys
  and typed text are followed by a 500 ms gap before the next send (300 ms
  otherwise). After a step that only sends (`keys`, `type`, `paste`, `menu`,
  `click`, `choose`) the log gets no controls or pixel lookup, and controls are
  looked up without a hit test.
- `function(t) ... end` is your own Luau for anything else; `t.target` is
  the window, and `t.keys(chord)`, `t.type(text)` and `t.click(names)` send
  through the runner's checks. Input a function sends with `rb.hid` itself
  is not checked.

What it does every time:

- Opens the app or brings it to the front, and sends nothing until it is
  there: a run whose app does not come to the front fails and names the
  app that was. `app` is the name `rb.app.front().name` gives for it.
  Windows the app already had open are the developer's: one becomes the
  target only when a `use` step names it or takes the one in front, or it
  is the app's only window and a step needs a window and none was opened
  (Calculator). The `close` step never discards the changes of a window the
  run did not open; the end of the log names any developer window that went
  missing.
- With `record = <seconds>` it starts a recording first and stops it at the
  end; with one already running it fails and says who started it. After
  every step it puts a mark in whatever recording is running.
- Before the first key of a call that names an app, waits until the front
  app and the foreground window both belong to it, on two reads 150 ms
  apart, and on macOS, where that can be read, the system names it the
  active app.
- Stops at the first step that fails and releases what it held. It closes
  nothing on its own: a task that should close its window ends with
  `{"close"}`.
- Before a step sends input to the target or reads it, moves a target that
  is not wholly on the screens onto the display that holds most of it, and
  shrinks it to nine tenths of that display where it is larger. It tries
  once per window and leaves the window there; the step's `sent` line says
  where it went, or that it could not be moved.

What comes back is the log, and its last line is `PASS` or `FAIL <why>`:

- a one-line answer for the steps that make one: `ASK <k>:`, `VERIFY <k>:`,
  `chose "..."`, `when ...`, `used the tab ...` and `a model placed ...`, kept
  by `accomplish` beside the `READ` blocks;
- a `STATE` block after every step: the app and window in front, each window
  of the app (`TARGET`, `developer` or `new`; a title only for the target
  and the windows the run opened, any other window by its process and
  size), the controls of the window being worked in, the pointer and the
  color under it, what was sent, and how many times the step looked at the
  controls and read the window's text. The window's text is printed only
  for a step that failed, as its first 300 and last 1,200 characters, after a
  line naming the front app and window: to see what a type step
  left, add an `expect` step. One look at the controls serves the next step
  too, until something is sent or a window is brought forward;
- after the recording stops, what the recording itself holds at each mark
  (see `recordings.md`), and a `HELD` line saying whether every key
  and button Rebind pressed was released.

Show the developer those lines as the evidence. `evidence("<id>")` prints the
recording's part again for any recording.

One call has 45 seconds. For a longer task call `drive({ steps = ... })`
again with no `app`: it continues with the same window, and with the same
recording when the earlier call passed `keep_recording = true`. One run at
a time on a computer. Under `rebind run` (`task.luau`) the 45 seconds hold
for each step, not for the whole job.

Write a script instead (see `scripts.md`) for a test the developer will
keep and rerun, and for anything that must go on after `rebind x` returns.
When testing an app with the developer's own data in it, run a copy of the
app with its own name and data folder.

When the environment Rebind runs in sets `REBIND_PAUSE_FILE` (the bench does),
the runner sends nothing while that file exists: it releases every key and
button, turns the run overlay to "Paused" with "F7 resumes" (its step clock stops), logs `  paused <n> s`,
and carries on when the file is gone, with the call's time limit extended by
the pause. Without the variable it checks nothing.

## Menu shortcuts: known and menu_keys

`known({ app })`, in `remember.luau`, reads the app's menu shortcuts while
it runs, leaving out an item named by an open window's title. On macOS it
keeps the list in `~/Library/Application Support/Rebind/memory.jsonl`, or
the path in `REBIND_MEMORY` in Rebind's own environment, and prints that
list when the app is not running. After its steps, `accomplish` reads and
keeps the list of an app that has none kept, leaving out an item that
holds a word of the text the steps typed or pasted.

`menu_keys(app, name)` turns a menu item's name into keys. It matches the
whole path, else the last name when one item (or items with the same keys)
has it, ignoring letter case, spacing around `>` and a trailing ellipsis. It
asks the stored list first, then reads the menus again, then, for an item
with no shortcut, reads every enabled item (`rb.app.shortcuts(app, { all =
true })`) and returns the path for a press in the menu bar. With no match it
returns nil and up to eight near items.

## The job: accomplish and task.luau

`accomplish({ app, goal, steps })` starts a recording or joins the one
running, then sends the steps one `drive` call each and stops at the first
failure. What it prints, in order:

- `recording <id>: ...` or `recording <id> (joined)`.
- A `READ <k>:` block for each `read` step, in step order, and the one-line
  answers of `ask`, `verify`, `when`, a tab chosen by a model, a menu item
  chosen by a model and a click placed by a model.
- On a failure: the front app and window, the controls of the window in
  front, what the window shows (head 300, tail 1,200 characters), and after a
  failed `keys`, `menu` or `new` the app's stored shortcuts (up to 4,000
  characters), then `FAIL <app> step <k> <kind>: <reason>`.
- On success: `DONE <app> <recording>: 3.4 s`, with `, nothing sent` for an
  entry of `use` steps alone and `, a sheet is still open` when a sheet is
  up.

`task.luau` runs `job.luau` (`rebind run <path>/task.luau --with
job.luau='...'` writes it) entry by entry through `accomplish`, passing the
entry's `ai` (or the job's) and `speed`. Around that:

- A job with entries runs once per write of `job.luau`: a second run of an
  unchanged file prints `job.luau has not changed since its last run` and
  stops, so a retry never repeats steps blindly.
- An entry is skipped with `done = true`, or when its text is the same as an
  entry that ended `DONE` in the last 15 minutes (a fingerprint kept in
  `@data/rebind-skill-done.json`). A fully done job clears it and ends with
  `ALL DONE in <x.x> s`.
- After a failed `expect`, `absent`, `verify`, `read` or `click` in a window
  the run opened (or a tab), the window stays open and the run prints `KEPT
  "<title>" handle <n>: continue with { "use", <n> } and the steps after step
  <k>`. Ownership is kept 15 minutes in `@data/rebind-skill-owned.json`, so a
  later job that starts with `{"use", <n>}` may `close` it.
- After any other failure the run cancels a prompt it raised (a button named
  exactly `Cancel`, in a window it made) and closes what it opened, and
  prints `closed what the run opened: ...`. A sheet it left in a window the
  app already had prints `SHEET still open in <app>`. The job then ends with
  `STOPPED at <app>`.
- `known = { "App" }` in the job prints each app's menu shortcuts first.
  `"default browser"` as an app is the developer's, read from the OS on macOS
  (`default_browser()` in `drive.luau`); on Windows name the browser.
- The only model calls in a job are the steps that ask one, with `ai = true`:
  `verify`, `ask`, `when`, a `use` with `tab` that no title matches, a `click`
  that nothing matched, an `expect` the reader misses and a `choose` with no
  item of that name. Everything the runner prints is cleaned of broken UTF-8
  first.
