---
name: rebind
description: "Uses Rebind through the rebind command to do tasks on this computer, record what the user does, test software on screen, and write Rebind scripts and packages. Use whenever the user mentions Rebind; asks you to do something in an app or on their desktop (computer use: keys, clicks, typing, reading the screen, windows, controls, opening or quitting apps); asks you to watch, record or learn from them doing something; or asks for help writing a script, macro, hotkey, remap or package for their computer."
---

# Rebind

Rebind runs Luau on this computer with real keyboard and mouse output, screen
and text reading, window and app control, and recording. You reach it through
one command, `rebind`. This skill serves a developer doing one of three jobs:

1. Doing a task on screen, or testing their own software there: below.
2. Writing a script for their own desktop: `references/scripts.md`.
3. Writing a script for the Rebind marketplace: `references/scripts.md`.

Reading a recording, or a demonstration the developer records, is in
`references/recordings.md`. Each step's details and how the runner behaves
are in `references/runner.md`. Open those only for that work.

## How to run commands

The `rb` API and every `rebind` command and flag are at the end of this
file. Work from them, not from guesses or searches.

Every command here is one plain `rebind` call. Send each as its own tool
call, never chained in one shell line, with paths written out in full. A
permission rule matches one plain command, so `&&`, `;`, `|`, `>`, `cd` and
shell variables get a call refused.

Every call costs the developer time and money, so make only the calls the
task needs. Do not look anything up outside Rebind first: no `curl`, no web
search, no reading the runner's files. The apps do the work: open the page
or the document through `accomplish`, and read what it shows from there.

`rebind x '<luau>'` runs a chunk in one runtime that keeps its globals
between calls, and prints its return values. A chunk that holds a `'` goes
in a file: write `rebind-task.luau` in your work folder with your own file
tool, then run `rebind x - < /full/path/to/rebind-task.luau`. Leave the file
there. A chunk can wait up to 60 seconds.

## Consent

- Before the first task that sends any input, say what you will do and
  for how long, and wait for the developer's yes in their own words. A
  shorthand command is not that yes. Input is keys, clicks, a scroll, a
  move of the mouse, and bringing a window forward or moving it.
- A step that fails prints up to 1,500 characters of what its window
  shows, so that text reaches you.
- A recording keeps every key the developer presses, passwords included,
  the title and control names of every window in front, and screenshots of
  whatever is on screen. It stays on this computer, and reading it brings
  those into your context. A `task.luau` run starts one that ends with the
  run, or joins the one running and leaves it running: say so when it
  starts.
- An `rb.ai` call spends the developer's AI allowance and sends window
  titles, control names and on-screen text to a hosted model. A `task.luau`
  run makes none: one yes for it covers its recording.
- Never run `rebind pack`, `rebind install` of a .rbp file, or
  `rebind publish` unless the developer asks for a package or says they are
  ready to share it. `rebind check`, `rebind lint`, `rebind preview` and
  `rebind publish --dry-run` upload nothing and need no ask.

## Job 1: a task on screen

Every task on screen goes through `accomplish`. It sends the steps and
judges them by your `expect` steps. `task.luau`, beside this file, runs a whole job in one
`rebind run` call, with no time limit. Do the task with these four
calls, in two replies: 1 with 2, then 3 with 4. Every write or edit of
`job.luau`, the fix after a `FAIL` included, goes in the same reply as the
run after it, the write first:

1. Write `job.luau` beside this file, naming the task's apps:
   `return { known = { "Brave Browser", "TextEdit" } }`
2. `rebind run /full/path/to/this/skill/task.luau`. It prints the
   developer's default browser and, for each app, its menu shortcuts
   (`Format > Font > Bold: LMeta+B`). Use them to write the steps.
3. Write `job.luau` again with the work, one entry per app, in order. When
   you already know the steps, put the work in the first job beside
   `known` and skip to step 4. This example is for macOS; on Windows read
   "On Windows" below before you write a shortcut:

   ```luau
   return {
     { app = "Brave Browser", goal = "<the task in the developer's words>", steps = {
       { "new", keys = "LMeta+T" }, { "keys", "LMeta+L" },
       { "paste", "https://en.wikipedia.org/wiki/Kestrel" }, { "keys", "Enter" },
       { "expect", "<words the page shows>" }, { "keys", "LMeta+A" }, { "keys", "LMeta+C" }, { "close" } } },
     { app = "TextEdit", goal = "<the same task>", steps = {
       { "new" }, { "keys", "LMeta+V" }, { "expect", "<words the document shows after the paste>" } } },
   }
   ```
4. `rebind run /full/path/to/this/skill/task.luau` again. Its last lines
   are the result:
   - `DONE <recording id>: 12 s` for each entry
     means every step you wrote ran and every `expect` held. Keys, clicks,
     scrolls and typing are only sent, never checked, so end each entry with an
     `expect` for what the developer should see. When it does, this is the
     proof: do not check again, read the screen or take a screenshot. When
     it does not, check once.
   - `FAIL ...` comes after lines that name the step that failed, the
     controls of its window and, for an `expect`, `absent` or `click`, the
     text the window shows, and before what the recording holds at each step. The run cancels a prompt it raised, then closes the tab or
     window it opened, unless another window of the app is in front of it. A `new` with
     its own shortcut that fails after sending it says so: what the shortcut opened
     is still there.
     Fix only that step in `job.luau`, keep every other step as it was, add
     `done = true` to every entry before it, and run it again. An entry
     marked `done = true` is skipped.

A job with work runs once per write of `job.luau`: to run it again, write
the file again.

Start an entry with `{"use"}` to work in the window the app already has
(Calculator, a document that is open), and with `{"new"}` only when the
task asks for a new window, document or tab.

A web page opens in the developer's default browser, the one step 2
prints. Open the page in a new tab,
`{"new", keys = "<the New Tab shortcut known lists>"}`, and end with
`{"close"}`, so the tab goes when the task is done. A task that asks
only to open a page leaves it open: no `{"close"}`.

To put copied text into a file the developer names: copy it in the run,
then read it with `rebind x 'return rb.clipboard.get()'` and write the file
with your own file tool: no other app, no shell command.

### Steps

| Step | What it does |
|---|---|
| `{"new"}` | opens a new window in the app and makes it the target. When the app has a window open and `known` lists a New Tab shortcut, open a tab instead: `{"new", keys = "LMeta+T"}`, with that shortcut. A shortcut that opens no window and no tab fails the step: one that opens a panel or a sheet is a `keys` step |
| `{"use"}` | makes the window the app has in front the target |
| `{"use", "Title"}` | makes an existing window the target, by exact title or handle |
| `{"keys", "LMeta+S"}` | sends a shortcut to the target |
| `{"type", "text"}` | types into the target |
| `{"paste", "text"}` | puts the text on the clipboard and pastes it, so nothing is typed |
| `{"scroll", -3}` | scrolls the window in front three notches down, up when the number is positive, at its middle; `{"scroll", -3, "Name"}` scrolls over that control or word, for a window with more than one part that scrolls |
| `{"click", "Name"}` | clicks a control, or failing that a word, with that name in the target or the sheet in front of it; a list of names tries each |
| `{"expect", "text"}` | passes when the target shows the text; `exact = true` for whole words, `case = true` for letter case. It reads the window as it is on screen, its title, tab names and address included, and nothing scrolled out of view: use words of the page or document that show without scrolling |
| `{"absent", "text"}` | passes when the target does not show it, or when the target is gone and its app shows no window (it was hidden, or a step took its window away) |
| `{"close"}` | closes the target window, or the tab in front in a window where this run opened a tab. That tab is closed once: when the window shows fewer tabs than it did then, or its tabs cannot be read, the step fails and nothing is sent. A window this run opened is closed without saving; a save sheet on any other window is left open, and the step fails. On a window the app already had, taken by `{"use"}` with no title, the step fails and nothing is closed |

When a step makes the app put a window in front of the target (a sheet, a
panel, a document it opened), the next keys and text go to that window, and
`expect` and `click` work in it; `absent` must hold in it and in the target.
`close` closes the target only and fails while such a window is in front:
to close a document a step opened, take it first with `{"use", "Title"}`.

Shortcuts use LMeta on macOS. Key names are words:
`Enter`, `Escape`, `Tab`, `Up`, `Equal`, `Mouse1`. A menu item is a `keys`
step with its shortcut from `known`; `click` reaches only what is inside the
window, never the menu bar. An item that flips its name (`Make Rich Text`,
`Make Plain Text`) has one shortcut, listed under the name it has now. A
form the developer names, such as plain text, is such a step: send it
before the paste or the save, and keep the form in the entry's goal.

Do not put a step with no name here (a drag) in `job.luau`: tell
the developer which step Rebind could not do.

### On Windows

The same four calls run on Windows, with these differences:

- Write `LCtrl` where an example says `LMeta`. The runner refuses `LMeta`
  there, because it is the Windows key: `LMeta+L` would lock the computer.
  `LWin` is the Windows key when you mean it.
- `app` is the name of the program's file, `Notepad` for `Notepad.exe`.
  The run starts a program that is not running only when Windows finds
  that name on its path; otherwise ask the developer to open it.
- `known` lists shortcuts only for an app with a classic menu bar, and
  step 2 prints `nil` for the default browser: write the other steps from
  what you know of the app, and name the browser the developer uses.
- `{"new"}` sends Ctrl+N. Where that opens a tab instead of a window, give
  the shortcut: `{"new", keys = "LCtrl+N"}`.
- A window the app shows when the run starts it is the developer's: take
  it with `{"use"}`. A `close` that meets a save prompt drawn inside the
  window fails; leave that document for the developer to close.

## When something is off

- `rebind ps` answers when Rebind is running; `rebind service status` says
  why when it does not.
- A call that refuses names what is wrong: fix the call. When Rebind cannot
  do a step, tell the developer which step and why. When the app has no way
  to produce what was asked, such as a format or a feature it lacks, tell
  the developer it cannot be done and stop.
- A step that opens a sheet (a save panel, a prompt) is answered in the
  same entry, with a `click` on its button. A `DONE` that ends
  `a sheet is still open` left one up, and the next run refuses to start
  until the developer answers it.
- A `close` that fails on a window this run did not open leaves its save
  sheet up. Tell the developer to answer it; do not close it yourself.
- A version number is never a reason to skip this workflow: when this
  Rebind lacks something, loading or the call says so. Report that line.
- A subagent you send to drive the computer or read a recording loads this
  skill too.

<!-- sdk:begin -->

```luau
-- Rebind SDK type definitions for the Luau language server: autocomplete,
-- hover docs and type checking for every SDK function.
-- Reference this file in your .luaurc: { "languageMode": "strict", "paths": ["types"] }

-- handle types

export type TaskHandle = {
  stop: (self: TaskHandle) -> (),
  is_running: (self: TaskHandle) -> boolean,
}

export type TimerHandle = {
  stop: (self: TimerHandle) -> (),
  pause: (self: TimerHandle) -> (),
  resume: (self: TimerHandle) -> (),
  is_running: (self: TimerHandle) -> boolean,
}

export type MacroHandle = {
  stop: (self: MacroHandle) -> (),
  pause: (self: MacroHandle) -> (),
  resume: (self: MacroHandle) -> (),
  is_playing: (self: MacroHandle) -> boolean,
  get_progress: (self: MacroHandle) -> number,
  -- coroutine-only: waits until the macro finishes
  wait: (self: MacroHandle) -> (),
}

export type BindHandle = {
  unbind: (self: BindHandle) -> (),
  stop: (self: BindHandle) -> (),
  disable: (self: BindHandle) -> (),
  enable: (self: BindHandle) -> (),
  enabled: boolean,
}

-- returned by rb.on; stop removes the handler
export type EventHandle = {
  stop: (self: EventHandle) -> (),
}

export type ServerHandle = {
  port: number,
  stop: (self: ServerHandle) -> (),
}

-- UDP: socket handle returned by rb.net.udp_listen. send_to sends from the bound
-- address and returns false when the send fails or the socket is stopped.
export type UdpHandle = {
  port: number,
  send_to: (self: UdpHandle, ip: string, port: number, bytes: string) -> boolean,
  stop: (self: UdpHandle) -> (),
}

-- WebSocket: server-side per-connection handle passed to on_connect/on_message/on_close.
-- `id` is a monotonic identifier unique to this connection.
export type WsClient = {
  id: number,
  send: (self: WsClient, text: string) -> (),
  send_binary: (self: WsClient, bytes: string) -> (),
  close: (self: WsClient) -> (),
}

-- WebSocket: server handle returned by rb.net.ws_listen.
export type WsServerHandle = {
  port: number,
  broadcast: (self: WsServerHandle, text: string) -> (),
  broadcast_binary: (self: WsServerHandle, bytes: string) -> (),
  client_count: (self: WsServerHandle) -> number,
  stop: (self: WsServerHandle) -> (),
}

-- WebSocket: outbound-connection handle returned by rb.net.ws_connect.
export type WsConnectHandle = {
  send: (self: WsConnectHandle, text: string) -> (),
  send_binary: (self: WsConnectHandle, bytes: string) -> (),
  close: (self: WsConnectHandle) -> (),
}

-- WebSocket: server event-handler table passed to rb.net.ws_listen.
-- All fields are optional; handlers that are absent are never called.
export type WsListenHandlers = {
  on_connect: ((client: WsClient) -> ())?,
  on_message: ((client: WsClient, payload: string, is_binary: boolean) -> ())?,
  on_close: ((client: WsClient) -> ())?,
}

-- WebSocket: client event-handler table passed to rb.net.ws_connect.
export type WsConnectHandlers = {
  on_open: (() -> ())?,
  on_message: ((payload: string, is_binary: boolean) -> ())?,
  on_close: (() -> ())?,
}

export type PipeHandle = {
  name: string,
  size: number,
  capacity: number,
  read: (self: PipeHandle) -> string?,
  write: (self: PipeHandle, data: string) -> (),
  close: (self: PipeHandle) -> (),
}

export type SoundHandle = {
  stop: (self: SoundHandle) -> (),
  pause: (self: SoundHandle) -> (),
  resume: (self: SoundHandle) -> (),
  is_playing: (self: SoundHandle) -> boolean,
  set_volume: (self: SoundHandle, vol: number) -> (),
  get_volume: (self: SoundHandle) -> number,
}

-- data types

export type WindowInfo = {
  title: string,
  process: string,
  x: number,
  y: number,
  width: number,
  height: number,
}

export type WindowEntry = {
  handle: number,
  title: string,
  process: string,
  x: number,
  y: number,
  width: number,
  height: number,
}

export type WindowPos = {
  x: number,
  y: number,
  width: number,
  height: number,
}

-- the input device a key, button, move or scroll came from. hooks get nil
-- where the source cannot tell devices apart (Windows and macOS software mode)
export type InputDevice = {
  id: string,
  name: string,
  nickname: string?,
  kind: "keyboard" | "mouse" | "gamepad" | "joystick" | "other",
  vid: string,
  pid: string,
  source: "vm",
  exact: boolean,
}

export type MousePos = {
  x: number,
  y: number,
}

export type ModifierState = {
  ctrl: boolean,
  shift: boolean,
  alt: boolean,
  win: boolean,
}

-- `body` holds the response bytes exactly, binary included (since 3.18.0).
-- header names are lowercase: resp.headers["content-type"]. A header the
-- server sent more than once keeps its last value.
export type HttpResponse = {
  status: number,
  body: string,
  headers: { [string]: string },
}

-- `body` may contain arbitrary bytes (Luau strings are byte strings).
export type HttpRequest = {
  method: string,
  path: string,
  body: string,
  headers: { [string]: string },
}

-- `body` may contain arbitrary bytes; set a Content-Type header for binary.
export type HttpResponseSpec = {
  status: number?,
  body: string?,
  headers: { [string]: string }?,
}

export type HttpRequestOptions = {
  method: string,
  url: string,
  body: string?,
  headers: { [string]: string }?,
  timeout: number?,
}

export type ExecOptions = {
  -- milliseconds; default 5000. The process is killed on expiry and rb.system.exec errors.
  timeout: number?,
  -- working directory for the command; default: the host process's cwd.
  cwd: string?,
}

export type ExecResult = {
  exit: number,
  stdout: string,
  stderr: string,
}

-- a joypad state; every field is optional and defaults to neutral. buttons
-- lists pressed buttons 1-32, hat is 0 (up) to 7 clockwise (nil = centered),
-- x/y/z/rz are -1..1 (0 = center), slider and dial are 0..1.
export type JoypadState = {
  buttons: { number }?,
  hat: number?,
  x: number?,
  y: number?,
  z: number?,
  rz: number?,
  slider: number?,
  dial: number?,
}

export type ProcessEntry = {
  pid: number,
  name: string,
}

export type PixelMatch = {
  x: number,
  y: number,
}

export type MonitorEntry = {
  index: number,
  x: number,
  y: number,
  width: number,
  height: number,
  primary: boolean,
}

export type CaptureOptions = {
  -- 1-based display index; default: the display under the cursor.
  display: number?,
  -- display-local logical coords; default: the whole display.
  region: { x: number, y: number, w: number, h: number }?,
  -- downscale so the long edge is at most this; default and 0: native.
  max_edge: number?,
}

export type CaptureResult = {
  image: string, -- base64 PNG
  width: number,
  height: number,
  display: MonitorEntry,
  cursor: { x: number, y: number },
}

export type FindImageOptions = {
  display: number?,
  region: { x: number, y: number, w: number, h: number }?,
  -- 0.0 exact .. 1.0, per-channel fraction of 255 (same scale as rb.screen.search_color).
  tolerance: number?,
  -- ratios to resample the needle by before scanning, tried in order; default { 1 }.
  scales: { number }?,
}

export type ImageMatch = {
  x: number,
  y: number,
  width: number,
  height: number,
}

-- one control from the accessibility tree. role is the platform's own string
-- ("AXButton", "Button"); id is the subrole on macOS and the AutomationId on
-- Windows, "" when the control has none. the rectangle is in logical screen
-- pixels.
export type ScreenElement = {
  name: string,
  role: string,
  id: string,
  x: number,
  y: number,
  width: number,
  height: number,
  -- only with query.hit_test: true when another window is over the
  -- element's center or the center is off screen (on macOS, when the system
  -- reports something else there); a check that failed reads the same.
  covered: boolean?,
}

-- name matches any part of an element's name, ignoring case; with exact, the
-- whole name, case and all. id matches the whole id. hit_test asks the system
-- what is at each match's center and sets covered on it. timeout is how long
-- the lookup may take, in ms from 1 to 10000 (default 1000; 3.24.0).
export type ElementQuery = {
  name: string?,
  exact: boolean?,
  id: string?,
  hit_test: boolean?,
  timeout: number?,
}

-- text reading, from Rebind 3.22.5 (min_sdk=3.22.5). The text is read on this
-- computer; nothing is sent anywhere.
export type ReadOptions = {
  -- the area to read: a window by title, a rectangle in screen coordinates,
  -- or a display by its rb.screen.list() index. Pass at most one. Default: the
  -- display under the cursor (the target window under screen:target).
  window: string?,
  region: { x: number, y: number, w: number, h: number }?,
  display: number?,
  -- false reads the whole area as one line of text, with no search for where
  -- the text is. Use it for a single letter or a short number in a tight box.
  -- Word positions are then estimates, and a lone word's box is the area.
  detect: boolean?,
  -- enlarge the area 2, 3 or 4 times before reading; default 1. A large area
  -- is enlarged less.
  scale: number?,
  -- drop words scoring below this, 0 to 1; default 0.5.
  min_confidence: number?,
}

-- one word, in screen coordinates. cx, cy is its centre, ready for rb.hid.move_to.
-- line numbers the row it sits on, from 1, top to bottom.
export type TextWord = {
  text: string,
  x: number,
  y: number,
  w: number,
  h: number,
  cx: number,
  cy: number,
  confidence: number,
  line: number,
}

export type FindTextOptions = {
  -- match the whole word or words instead of any part
  exact: boolean?,
  -- treat the text as a Luau pattern for one word; case then matters
  pattern: boolean?,
  -- only rows below this word
  below: TextWord?,
}

-- what rb.screen.read returns
export type TextPage = {
  -- every word read, in reading order
  words: { TextWord },
  -- how long the read took
  ms: number,
  -- first match, or nil. Case is ignored; several words match across one row.
  find: (self: TextPage, text: string, options: FindTextOptions?) -> TextWord?,
  find_all: (self: TextPage, text: string, options: FindTextOptions?) -> { TextWord },
  -- the words after this one on its row, left to right
  right_of: (self: TextPage, word: TextWord) -> { TextWord },
  -- the words as text, one row per line; region keeps words centred inside it
  text: (self: TextPage, options: { region: { x: number, y: number, w: number, h: number }? }?) -> string,
  -- the number after a label on its row: "Gold: 1,802" gives 1802
  number_after: (self: TextPage, label: string) -> number?,
}

-- ReadOptions and FindTextOptions together; wait_text also takes timeout
export type FindTextCallOptions = ReadOptions & FindTextOptions & { timeout: number? }

export type AppInfo = {
  name: string,
  pid: number,
}

-- an app's menu item that has a shortcut: menu is its path of titles
-- ("Format > Font > Bold"), keys the chord rb.hid.combo sends ("LMeta+B")
export type AppShortcut = {
  menu: string,
  keys: string,
}

export type PlayOptions = {
  volume: number?,
  loop: boolean?,
}

export type DialogMessageOptions = {
  title: string?,
  level: string?,
}

export type DialogFileFilter = {
  name: string,
  extensions: { string },
}

export type DialogFileOptions = {
  title: string?,
  location: string?,
  filters: { DialogFileFilter }?,
}

export type RegexMatch = {
  match: string,
  captures: { string },
  start: number,
  finish: number,
}

-- macro action types

export type MacroMoveAction = {
  x: number,
  y: number,
  delay: number,
}

-- recorded macros write holdMs; hold_ms is the same field
export type MacroExplicitAction = {
  action: string,
  code: string?,
  dx: number?,
  dy: number?,
  x: number?,
  y: number?,
  text: string?,
  amount: number?,
  holdMs: number?,
  hold_ms: number?,
  delay: number,
}

export type MacroAction = MacroMoveAction | MacroExplicitAction

-- options for rb.math.humanize. profile: a 1 kHz recording whose first 256 ms
-- of unbroken mouse movement set the Renderer's starting state (default: the
-- bundled ABCurves sample).
-- seed: a whole number; the same profile and seed repeat on one platform.
export type HumanizeOptions = {
  profile: { MacroAction }?,
  seed: number?,
}

-- options for rb.math.glide. seed: a whole number that picks the recorded
-- speed profiles; the same seed repeats.
export type GlideOptions = {
  seed: number?,
}

-- ui widget option types

export type WidgetOpts = {
  label: string?,
  tooltip: string?,
  group: string?,
  tab: string?,
  show_if: string?,
  -- false hides it from surfaces other than the Options tab, which still
  -- shows it. No surface in this release reads it
  phone: boolean?,
}

export type ToggleOpts = WidgetOpts

export type SliderOpts = WidgetOpts & {
  min: number?,
  max: number?,
  step: number?,
  suffix: string?,
}

-- a keybind setting holds a key name or a chord ("LAlt+1"), or
-- "<key>@<device id>" once the user restricts it to the device that pressed it; rb.bind,
-- rb.bind.toggle and rb.bind.remap read the suffix as their device filter. A default is a plain key.
export type KeybindOpts = WidgetOpts

export type SelectOpts = WidgetOpts

export type TextOpts = WidgetOpts & {
  placeholder: string?,
  max_length: number?,
}

export type ColorOpts = WidgetOpts

export type ListOpts = WidgetOpts & {
  placeholder: string?,
  max_length: number?,
}

-- a button's declared look and its handlers; from Rebind 3.19.0. A handler
-- runs as a coroutine, like rb.run, so it may sleep and wait.
export type ButtonOpts = WidgetOpts & {
  -- kept in the schema; not drawn
  icon: string?,
  -- a path by the script's file rules ("live.png", "@data/live.png") to a
  -- file a surface that draws buttons may show: a png, jpg, jpeg, webp, gif
  -- or svg file of at most 512 KiB. Anything else gives no image, and a
  -- script with no file has none. No part of this release draws it
  image: string?,
  color: string?,
  on_press: (() -> ())?,
  on_double: (() -> ())?,
  on_long: (() -> ())?,
  -- run when the button is held down and when it is let go; on_up runs
  -- after on_down returns. A button is held or tapped: declaring on_down or
  -- on_up beside on_press, on_double or on_long is an error. No part of
  -- this release sends a down or an up
  on_down: (() -> ())?,
  on_up: (() -> ())?,
}

-- a line in the Options tab, from Rebind 3.22.3. It goes in rb.ui.schema
-- without a key, as a list item: rb.ui.schema({ a = ..., rb.ui.divider(), b = ... }),
-- placed in the order rb.ui.divider is called. It is not a setting. Its id is
-- "divider:<n>", n counting the script's dividers in order; keys starting with
-- "divider:" are reserved. Phones are not sent it
export type DividerOpts = {
  group: string?,
  tab: string?,
  show_if: string?,
}

-- what a script assigns to a button to change its look while it runs:
-- cfg.live = { text = "LIVE", active = true }. cfg.live = nil puts the
-- declared look back.
export type ButtonLook = {
  text: string?,
  icon: string?,
  -- replaces the declared image, by the same rules
  image: string?,
  color: string?,
  active: boolean?,
  -- a reason (a string that is not empty), or true, marks the button
  -- unusable for now. No part of this release reads it
  disabled: (string | boolean)?,
}

export type RecordOpts = {
  ignore_mouse: boolean?,
  ignore_keyboard: boolean?,
}

-- ui proxy: returned by rb.ui.schema, supports dynamic field access
-- cfg.key reads the current value, cfg.key = value writes it
export type UiProxy = { [string]: any }

-- runtime identity table
export type RebindInfo = {
  min_sdk: string,
  tick_rate: number,
  version: string,
  name: string,
  runtime_uuid: string,
  instance: string,
  -- host operating system: "windows" | "macos"
  platform: string,
}

-- options of the rb calls that take one options table

export type RbHttpOptions = {
  headers: { [string]: string }?,
  timeout: number?,
}

export type RbPlayOptions = {
  -- playback speed multiplier
  speed: number?,
  -- "parallel" (default, plays alongside running macros) | "replace"
  -- (stops all running macros first)
  mode: string?,
}

export type RbExecDetachedOptions = {
  args: { string }?,
  cwd: string?,
}

-- fields left out keep their current value
export type RbWindowRect = {
  x: number?,
  y: number?,
  width: number?,
  height: number?,
}

export type RbBindOptions = {
  -- false lets the key through to the system; default: the key is taken
  swallow: boolean?,
  -- checked on each press; false skips the bind for that press
  when: ((device: InputDevice?) -> boolean)?,
  -- runs when the key is released
  release: ((device: InputDevice?) -> ())?,
  -- nickname or id: the bind answers only to that device; replaces a pin in
  -- the key ("<key>@<device id>", saved by a keybind setting)
  device: string?,
}

-- rb.ai and rb.phone are Rebind Pro (a 7-day trial starts on first use).
-- Each rb.ai call waits for the model, so call it inside rb.run; its cost
-- counts against the monthly AI allowance. A script that declares
-- permissions needs ai, or ai:decide, ai:find or ai:read. A window option
-- names a window by title (or app name on macOS); the call reads the screen
-- pixels inside that window's rectangle, through the screen: permission.

export type AiDecideOptions = {
  choices: { string },
  -- what the script already knows, as text or a table (sent as JSON), so the
  -- question holds only the rule. Alone it sends no screenshot. Since 3.22.0.
  state: any?,
  -- what a choice means, by choice. Since 3.22.0.
  descriptions: { [string]: string }?,
  -- send the display under the cursor (the target window under screen:target)
  screen: boolean?,
  -- send this window instead
  window: string?,
  -- send only this rectangle of the screen. Since 3.22.0.
  region: AiRegion?,
  -- with screen or window: send only around this point
  at: AiPoint?,
}

-- screen coordinates
export type AiRegion = {
  x: number,
  y: number,
  w: number,
  h: number,
}

-- what the model was charged for and how long it took
export type AiUsage = {
  input_tokens: number?,
  -- what the call counted against the AI allowance
  cost_usd: number,
  request_id: string?,
  upstream_ms: number,
  model: string?,
}

-- the whole answer of rb.ai.decide
export type AiDetail = {
  -- each choice's probability
  probabilities: { [string]: number }?,
  -- nil when the provider reported no cost
  usage: AiUsage?,
  -- milliseconds the call took from this computer
  ms: number,
}

-- a description that is one name in straight double quotes and at most a
-- kind word, '"Continue"' or 'the "Continue" button', is first looked up in
-- the accessibility tree of the front window (or the window option): one
-- exact, uncovered control answers with no picture and no allowance used.
-- the kind words are a fixed English list (button, link, checkbox, radio
-- button, tab, menu, menu item, item, field, text field, input, dropdown,
-- popup, combo box). any other wording ('the field under "Username"')
-- takes the picture.
export type AiFindOptions = {
  -- look in this window; default: the display under the cursor
  window: string?,
  -- look only around this point (screen coordinates, such as an earlier
  -- rb.ai.find's): a second look that places a small target exactly. with
  -- at, find always takes the picture.
  at: AiPoint?,
}

export type AiReadOptions = {
  window: string?,
  -- read only around this point (screen coordinates, such as rb.ai.find's)
  at: AiPoint?,
}

-- screen coordinates, for rb.hid.move_to
export type AiPoint = {
  x: number,
  y: number,
}

export type RbAi = {
  -- picks one of opts.choices; returns it, the model's confidence (0 to 1)
  -- and, since 3.22.0, the whole answer
  decide: (question: string, opts: AiDecideOptions) -> (string, number, AiDetail),
  -- the centre of what is described, or nil when it is not visible
  find: (what: string, opts: AiFindOptions?) -> AiPoint?,
  -- the text described, as it appears on screen
  read: (what: string, opts: AiReadOptions?) -> string,
}

export type PhoneResult = {
  delivered: boolean,
  reason: string?,
}

export type RbPhone = {
  -- no phone app yet: returns { delivered = false, reason = "no phone connected" }
  notify: (text: string, title: string?) -> PhoneResult,
}

-- a colour is "#rrggbb" or "#rrggbbaa"; in widget text it may also be a theme
-- role: "text", "dim", "faint", "accent", "positive", "warning" or "danger"
export type OverlaySpan = string | { any }

-- a string (a newline starts a line) or one line of spans
export type OverlayText = string | { OverlaySpan }

-- one draw operation in a surface, in logical units from its top-left corner
export type OverlayOp = {
  kind: "rect" | "text" | "image",
  x: number?,
  y: number?,
  -- rect and image; an image defaults to its size in pixels
  w: number?,
  h: number?,
  fill: string?,
  border: string?,
  border_width: number?,
  radius: number?,
  -- true (50% black), false, or the shadow's opacity from 0 to 1
  shadow: (boolean | number)?,
  -- text: one line, as text plus color and bold, or as spans
  text: string?,
  spans: { OverlaySpan }?,
  color: string?,
  bold: boolean?,
  size: number?,
  -- image (3.14.0): the bytes of a PNG file, such as
  -- rb.file.read_bytes("icon.png")
  png: string?,
}

-- where a surface goes: x and y in rb.screen coordinates, or an anchor
-- ("top-left", "top", "top-right", "left", "center", "right", "bottom-left",
-- "bottom", "bottom-right") on a display ("active": the foreground window's
-- monitor, "primary", "mouse"), moved offset_x and offset_y inward. An anchor
-- sits on the whole monitor, over the menu bar, Dock and taskbar.
export type OverlayPlacement = {
  x: number?,
  y: number?,
  anchor: string?,
  display: ("active" | "primary" | "mouse")?,
  offset_x: number?,
  offset_y: number?,
  -- (3.23.5) true anchors inside the work area instead, clear of the menu
  -- bar, Dock and taskbar
  work_area: boolean?,
}

export type OverlaySurfaceOptions = OverlayPlacement & {
  width: number,
  height: number,
  opacity: number?,
  -- true shows the surface in screenshots and recordings (3.14.0)
  capturable: boolean?,
  ops: { OverlayOp }?,
}

export type OverlaySurface = {
  -- merges fields into the surface; x/y and anchor/display replace each other
  set: (self: OverlaySurface, fields: { [string]: any }) -> OverlaySurface,
  draw: (self: OverlaySurface, ops: { OverlayOp }) -> OverlaySurface,
  remove: (self: OverlaySurface) -> (),
}

-- shared by the widgets; theme is a name from rb.overlay.themes or a table
-- of the same roles
export type OverlayWidgetOptions = OverlayPlacement & {
  theme: (string | { [string]: any })?,
  size: number?,
  -- true shows the widget in screenshots and recordings (3.14.0)
  capturable: boolean?,
}

export type OverlayToastOptions = OverlayWidgetOptions & {
  title: string?,
  meta: string?,
  -- ms on screen (default 4000)
  duration: number?,
  -- ms to wait for hidden overlays to show before giving up (default 60000)
  expires: number?,
  max_width: number?,
}

export type OverlayToast = {
  close: () -> (),
}

export type OverlayMenuItem = string | {
  label: string,
  hint: string?,
  action: ((index: number, item: any) -> ())?,
}

export type OverlayMenuOptions = OverlayWidgetOptions & {
  title: string?,
  subtitle: string?,
  width: number?,
  keep_open: boolean?,
  on_select: ((index: number, item: any) -> ())?,
  on_close: (() -> ())?,
}

export type OverlayMenu = {
  selected: number,
  select: (index: number) -> (),
  close: () -> (),
}

export type OverlayPromptOptions = OverlayWidgetOptions & {
  title: string?,
  -- the text to start with
  value: string?,
  -- shown faint while the field is empty
  placeholder: string?,
  -- characters, 1 to 1024 (default 128; above 256 needs min_sdk=3.22.5)
  max_length: number?,
  width: number?,
  on_submit: ((text: string) -> ())?,
  on_cancel: (() -> ())?,
  on_close: (() -> ())?,
}

export type OverlayPrompt = {
  text: string,
  set: (text: string) -> (),
  close: () -> (),
}

export type OverlayStatus = {
  set: (text: OverlayText) -> OverlayStatus,
  remove: () -> (),
}

export type OverlayProgressOptions = OverlayWidgetOptions & {
  -- logical units (default 320)
  width: number?,
}

export type OverlayProgress = {
  set: (fraction: number?, label: string?) -> OverlayProgress,
  remove: () -> (),
}

export type RbOverlay = {
  -- a surface you draw yourself; at most 16 per script covering at most
  -- 2,000,000 square units together, removed when the script stops
  surface: (options: OverlaySurfaceOptions) -> OverlaySurface,
  -- width and height of one line of text in the bundled monospace face
  measure: (text: string, size: number?, bold: boolean?) -> (number, number),
  -- false only when the OS is known to hide overlays (Windows: an exclusive
  -- full-screen Direct3D game; macOS: the overlays on screen covered for 2
  -- seconds, so with none on screen it is true)
  visible: () -> boolean,
  -- removes every surface of this script
  clear: () -> (),
  -- "rebind", "rebind-light", "catppuccin", "tokyo-night", "contrast"
  themes: { [string]: { [string]: any } },
  -- a timed notification; toasts at one anchor stack, and one asked for while
  -- overlays are hidden waits until they show or it expires. A waiting toast
  -- that then cannot show is dropped with a warning in the script's log.
  toast: (text: OverlayText, options: OverlayToastOptions?) -> OverlayToast,
  -- a keyboard menu: while open it takes Up, Down, Enter, Escape and 1 to 9 and
  -- swallows them. A pick closes it (unless keep_open), then runs the item's
  -- action and on_select. Losing focus or the OS hiding overlays also closes
  -- it; on_close runs for every close except rb.overlay.clear() and stopping.
  -- nil and a reason when overlays are hidden, the script is unfocused, or a
  -- menu or prompt is already open, in this script or another.
  menu: (items: { OverlayMenuItem }, options: OverlayMenuOptions?) -> (OverlayMenu?, string?),
  -- (3.15.0) a one-line text field typed through swallowing binds, so it needs no focus.
  -- Enter closes it and runs on_submit(text); Escape, close(), losing focus or
  -- the OS hiding overlays close it and run on_cancel; on_close then runs for
  -- either. Each key types its US-layout character, Shift picks the shifted
  -- one, Backspace deletes, Ctrl+V (Cmd+V on macOS) pastes (a script that
  -- declares permissions needs clipboard:read). Ctrl, Alt and Win chords reach
  -- the app. Holding a key acts once. It holds the same keyboard
  -- as menu, so it returns the same reasons as menu.
  prompt: (label: string, options: OverlayPromptOptions?) -> (OverlayPrompt?, string?),
  -- a one-line strip that stays until removed
  status: (text: OverlayText, options: OverlayWidgetOptions?) -> OverlayStatus,
  -- a labelled bar, fraction 0 to 1
  progress: (label: string, fraction: number?, options: OverlayProgressOptions?) -> OverlayProgress,
}

-- rb.observe (3.15.0) records what the user does, as `rebind observe` does:
-- every key and button with its hold time, mouse movement, the active window
-- and screenshots, in a session folder the script reads back. From 3.23.0
-- (observation format 3) it also logs what Rebind itself sends, as `out`
-- lines with their own screenshots, and the names and positions of the front
-- window's controls, as `elements` lines. It needs the observe permission
-- and min_sdk=3.15.0 or later. A script stops only the session it started,
-- and renames or deletes only recordings a script made under its name
-- (owner_kind "script"); it marks the running session, whoever started it
-- (3.24.0), and reads every recording.
-- start, stop, list, events, frame, read, rename and delete wait for an
-- answer, so call them at the top level of the script or inside rb.run;
-- mark and status answer at once.

export type ObserveStartOptions = {
  -- 1 to 14400 (default 120)
  seconds: number?,
  -- a keyboard key that ends the session early, such as "F8"
  stop_key: string?,
  -- what the recording is for, up to 500 characters
  goal: string?,
  -- ms between idle screenshots, 0 to 30000; 0 turns them off (default 1000)
  frame_ms: number?,
  -- the long edge of screenshots, 256 to 2048 pixels (default 1024)
  frame_edge: number?,
}

export type ObserveStatus = {
  id: string,
  -- the session folder, holding metadata.json, events.jsonl and images/
  dir: string,
  elapsed_ms: number,
  seconds: number,
  -- the user's input lines
  events: number,
  -- out lines: what Rebind itself sent (3.23.0)
  outputs: number,
  frames: number,
  crops: number,
  marks: number,
  drops: number,
  bytes: number,
  -- the script's name, or the app or CLI that started it
  owner: string,
  -- "script" for a session rb.observe started, "client" for the app or CLI
  owner_kind: string,
  goal: string?,
  -- why no screenshots are taken, when they are not
  frames_off: string?,
  -- the key that ends it, when one was set and Rebind sees keys (3.21.0)
  stop_key: string?,
  -- why it ended, once it has
  reason: string?,
}

export type ObserveSummary = {
  id: string,
  name: string?,
  goal: string?,
  owner: string,
  -- "script" or "client", as on ObserveStatus
  owner_kind: string,
  -- epoch ms
  started_at: number,
  ended_at: number?,
  seconds: number,
  events: number,
  -- out lines: what Rebind itself sent (3.23.0); 0 for an older recording
  outputs: number,
  frames: number,
  crops: number,
  marks: number,
  drops: number,
  dropped_marks: number,
  bytes: number,
  frames_off: string?,
  reason: string?,
  -- true while it records
  running: boolean?,
}

export type ObserveEvents = {
  -- events.jsonl lines, each a table with seq, t and kind
  lines: { { [string]: any } },
  -- the seq to ask for next
  next: number,
}

export type ObserveImage = {
  mime: string,
  width: number,
  height: number,
  -- the PNG, base64
  data: string,
}

export type ObserveReadOptions = {
  -- the part to read, in screen coordinates; the whole image when absent.
  -- For an elements file, keeps the controls inside it
  region: { x: number, y: number, w: number, h: number }?,
  -- screen points to return the color at, up to 64
  points: { { x: number, y: number } }?,
  -- words scoring below this are left out, 0 to 1 (default 0.5)
  min_confidence: number?,
  -- false reads the part as one line of text (default true)
  detect: boolean?,
  -- enlarge the part 1 to 4 times before reading (default 1)
  scale: number?,
  -- the seq of the frame or crop line to place the image by. An image equal
  -- to an earlier one shares its file, wherever on screen it was taken; the
  -- first line naming the file is used when absent
  seq: number?,
}

export type ObserveRead = {
  -- an image: words at or above min_confidence in screen coordinates, in
  -- reading order, as rb.screen.read returns them
  words: { TextWord }?,
  -- an image: the color at each point as "rrggbb", nil for a point outside
  colors: { { x: number, y: number, px: string? } }?,
  -- an image: false when it was stored scaled down, so its colors are
  -- resampled. Window images on action frames and click crops are exact
  exact: boolean?,
  -- an image: true when the words came from an earlier read of the same
  -- file, region, scale and detect
  cached: boolean?,
  -- an image: the line it was placed by, and the screen rectangle it shows
  seq: number?,
  rect: { x: number, y: number, w: number, h: number }?,
  ms: number?,
  -- an elements file: the front window's controls
  elements: { { name: string, role: string, id: string, x: number, y: number, width: number, height: number } }?,
  -- an elements file: "truncated" when the list was cut short
  status: string?,
}

export type RbObserve = {
  -- starts a session this script owns; one session runs at a time
  start: (options: ObserveStartOptions?) -> ObserveStatus,
  -- ends the session this script started; its final counts and reason
  stop: () -> ObserveStatus,
  -- a note in the running session, whoever started it (3.24.0; before that
  -- only one this script started): label up to 200 characters, data up to
  -- 8 KB as JSON and 32 tables deep. false when no session is running or the
  -- note could not be queued
  mark: (kind: "mark" | "success" | "failure" | "ai" | "own", label: string?, data: any?) -> boolean,
  -- the running session, whoever started it, or nil
  status: () -> ObserveStatus?,
  -- every recording, newest first
  list: () -> { ObserveSummary },
  -- lines from from_seq through to_seq, stopping before max_bytes of them
  -- (default 262144, at most 4194304) but returning at least one
  events: (id: string, from_seq: number?, to_seq: number?, max_bytes: number?) -> ObserveEvents,
  -- a file an event line names, such as "images/000001250-frame.png",
  -- "images/000001250-patch-000000750.png" (returned as the full screenshot
  -- it stands for), "images/000001250-window.png" or
  -- "images/000001250-crop-41.png", scaled down to max_edge
  frame: (id: string, file: string, max_edge: number?) -> ObserveImage,
  -- a recorded file as data, with no picture (3.23.0, min_sdk=3.23.0): the
  -- words and colors of an image a frame or crop line names, read on this
  -- computer the first time and kept, or the controls of the
  -- "elements/000001250.json" an elements line names. Not bound by frame's
  -- reply size
  read: (id: string, file: string, options: ObserveReadOptions?) -> ObserveRead,
  -- names a finished recording; "" clears the name
  rename: (id: string, name: string) -> ObserveSummary,
  -- removes a finished recording's folder; returns its id
  delete: (id: string) -> string,
}

-- events for rb.on, with the arguments each
-- handler receives. For down, up, scroll and axis, a handler that returns
-- false swallows the input; for move only with mouse_block=true.
export type Event =
  | "start" -- ()
  | "stop" -- ()
  | "focus" -- (window: WindowInfo)
  | "blur" -- (window: WindowInfo)
  | "tick" -- (dt_ms: number)
  | "error" -- (message: string) never dispatched
  | "reload" -- () never dispatched
  | "down" -- (key: string, device: InputDevice?)
  | "up" -- (key: string, duration_ms: number, device: InputDevice?)
  | "move" -- (dx: number, dy: number, device: InputDevice?) hardware mode only
  | "scroll" -- (delta: number, device: InputDevice?)
  | "scroll_h" -- (delta: number) never dispatched
  | "axis" -- (axis: string, value: number, device: InputDevice?) hardware mode only
  | "input_down" -- (key: string, device: InputDevice?)
  | "input_up" -- (key: string, duration_ms: number, device: InputDevice?)
  | "input_move" -- (dx: number, dy: number, device: InputDevice?)
  | "input_scroll" -- (delta: number, device: InputDevice?)

-- valid key names for input events and binds:
--
-- letters:     A-Z
-- numbers:     0-9
-- function:    F1-F12
-- mouse:       Mouse1 (left), Mouse2 (right), Mouse3 (middle), Mouse4, Mouse5
-- wheel:       WheelUp, WheelDown (bind triggers only: one press and release per wheel step)
-- modifiers:   LCtrl, RCtrl, LShift, RShift, LAlt, RAlt, LWin, RWin
-- navigation:  Up, Down, Left, Right, Home, End, PageUp, PageDown, Insert, Delete
-- editing:     Backspace, Tab, Enter, Space, Escape
-- punctuation: Minus, Equal, LeftBrace, RightBrace, Backslash, Semicolon,
--              Apostrophe, Grave, Comma, Period, Slash
-- locks:       CapsLock, ScrollLock, NumLock
-- system:      PrintScreen, Pause
-- numpad:      Kp0-Kp9, KpPlus, KpMinus, KpMultiply, KpDivide, KpEnter, KpDot
--
-- delivered as input only in hardware mode:
-- function:    F13-F24
-- system:      Menu
-- media:       MediaNext, MediaPrev, MediaStop, MediaPlay, VolumeUp, VolumeDown, VolumeMute
--
-- game controllers, hardware mode only (named by position, Xbox letters):
-- buttons:     PadA (bottom), PadB (right), PadX (left), PadY (top), PadLB,
--              PadRB, PadLT, PadRT, PadView, PadMenu, PadHome, PadLS, PadRS,
--              PadUp, PadDown, PadLeft, PadRight, PadP1-PadP4 (paddles)
-- other pads:  Joy1-Joy32, in the order the controller reports them
-- axes:        LeftX, LeftY, RightX, RightY (-1..1, up and left negative),
--              LT, RT (0..1); the "axis" event and input.axis use these
--
-- HID output and bind chord modifiers only:
-- aliases:     Numpad0-9, NP0-9, NPAdd, NPSubtract, NPMultiply, NPDivide, NPEnter,
--              NPDecimal, Ctrl, Shift, Alt, Win, Meta, Del, PgUp, PgDn, etc.

-- globals

declare function print(...: any): ()
declare function require(module: string): any
-- writes at info level, like print
declare function log(...: any): ()
-- exit and die are rb.script.exit under shorter names
declare function exit(reason: string?): ()
declare function die(reason: string?): ()

-- rb
-- The scripting surface, for scripts that declare min_sdk=3.9.0 or later.
-- Hooks are rb.on(event, fn) and key names passed to rb ignore case.

declare rb: {
  -- runtime identity: script name, versions, platform
  info: RebindInfo,
  -- runs fn as a coroutine, where rb.sleep and other coroutine-only calls work
  run: (fn: () -> ()) -> TaskHandle,
  -- coroutine-only: call inside rb.run
  sleep: (ms: number) -> (),
  after: (ms: number, fn: () -> ()) -> TaskHandle,
  -- wraps fn so it runs on the coroutine scheduler; when auto-spawned the call
  -- returns false instead of fn's results.
  async: (fn: (...any) -> ...any) -> (...any) -> ...any,
  -- adds a handler for an event; handlers run in the order they were added.
  -- returns a handle whose stop removes the handler.
  on: (event: Event, fn: (...any) -> boolean?) -> EventHandle,
  -- rb.bind(key, fn, options) takes the key unless options.swallow is false.
  -- the callback's return value is ignored.
  bind: typeof(setmetatable({} :: {
    toggle: (key: string, ui_id: string) -> BindHandle,
    remap: (from: string, to: string) -> BindHandle,
  }, {} :: {
    __call: (self: any, key: string, fn: ((device: InputDevice?) -> ...any)?, options: RbBindOptions?) -> BindHandle,
  })),
  -- each level takes any number of values, joined like print
  log: {
    info: (...any) -> (),
    warn: (...any) -> (),
    error: (...any) -> (),
    debug: (...any) -> (),
  },
  system: {
    time: () -> number,
    mouse: () -> (number, number),
    screen: () -> (number, number),
    window: () -> WindowInfo,
    -- runs cmd through the shell (sh -c / cmd.exe), output capped at 64KB per
    -- stream. Requires the 'exec' permission. Inside rb.run it runs off the
    -- tick thread; elsewhere it blocks the tick thread and warns once.
    exec: (cmd: string, options: ExecOptions?) -> ExecResult,
    -- fire-and-forget spawn (no shell, argv array); returns the pid.
    exec_detached: (cmd: string, options: RbExecDetachedOptions?) -> number,
    -- types text through the host OS (Unicode aware), never through the HID
    -- transport. raises when the OS refuses the injection.
    type_text: (text: string) -> (),
    -- true keeps the display on and the computer out of idle sleep until
    -- false or the script ends. raises on platforms other than Windows and macOS.
    keep_awake: (on: boolean) -> (),
  },
  hid: {
    -- a key name, Mouse1 to Mouse5, a controller button, usage:N, a lone symbol
    -- such as "*", or a chord joined with +. a name that is none of these raises.
    down: (code: string) -> (),
    up: (code: string) -> (),
    -- coroutine-only (sleeps for hold_ms): call inside rb.run. From a plain
    -- chunk use down and up, or combo.
    press: (code: string, hold_ms: number?) -> (),
    -- fires a chord in one synchronous call (press left to right, release
    -- right to left). modifier tokens accept macOS aliases: "cmd",
    -- "opt"/"option", plus "ctrl"/"shift"/"alt"/"win".
    combo: (code: string) -> (),
    -- instant whole-string insertion; typewriter types one character at a
    -- time and is coroutine-only.
    type: (text: string) -> (),
    typewriter: (text: string, delay_ms: number?) -> (),
    move: (dx: number, dy: number) -> (),
    -- exact in Windows and macOS software mode; on a Rebind Link it moves,
    -- rereads the cursor and corrects until within 2 px (about 150 ms at
    -- most), waiting with sleep in rb.run and blocking elsewhere. With ms
    -- it glides there over ms on a recorded speed profile (rb.math.glide's);
    -- a duration needs rb.run or rb.async.
    move_to: (x: number, y: number, ms: number?) -> (),
    scroll: (amount: number) -> (),
    -- deprecated: the mode is stored but no longer changes move_to
    set_mouse_mode: (mode: string) -> (),
    get_mouse_mode: () -> string,
    -- keyboard HID usage for a key name, or nil (media keys return nil). down,
    -- up, press and combo also accept "usage:N" (decimal or 0x hex, 0x04-0xE7).
    usage: (name: string) -> number?,
    -- sets the whole joypad state (last write wins across scripts). Needs a
    -- Rebind Link whose USB profile has a joypad or the Xbox controller;
    -- raises otherwise. down, up, press and combo also press controller
    -- buttons ("PadA").
    joypad: (state: JoypadState?) -> (),
    -- holds one controller axis (LeftX..RightY -1..1, LT/RT 0..1) until set
    -- again or reset; it wins over a captured controller's value
    axis: (name: string, value: number) -> (),
    -- drops what scripts set, keeping what a captured controller holds; the
    -- relay also does this when a script stops or errors
    joypad_reset: () -> (),
  },
  input: {
    is_down: (code: string) -> boolean,
    -- a controller axis by name, 0 at rest
    axis: (name: string) -> number,
    -- the devices Rebind has identified (3.12.0); empty in software mode
    devices: () -> { InputDevice },
    duration: (code: string) -> number,
    -- (3.24.1) ms since the last key, button, mouse or controller input that
    -- reaches scripts, or since Rebind started; Rebind's own output does not count
    idle_ms: () -> number,
    keys: () -> { string },
    mouse_pos: () -> MousePos,
    modifiers: () -> ModifierState,
  },
  ui: {
    schema: (descriptors: { [string | number]: any }) -> UiProxy,
    toggle: (default: boolean, opts: ToggleOpts?) -> any,
    slider: (default: number, opts: SliderOpts?) -> any,
    keybind: (default: string, opts: KeybindOpts?) -> any,
    select: (default: string, choices: { string }, opts: SelectOpts?) -> any,
    text: (default: string, opts: TextOpts?) -> any,
    color: (default: string, opts: ColorOpts?) -> any,
    list: (default: { string }, opts: ListOpts?) -> any,
    button: (label: string, opts: ButtonOpts?) -> any,
    divider: (opts: DividerOpts?) -> any,
    get: (id: string) -> any,
    set: (id: string, value: any) -> (),
    get_all: () -> { [string]: any },
    get_schema: () -> { any },
    notify: (text: string, variant: string?) -> (),
  },
  timer: {
    after: (ms: number, callback: () -> ()) -> TimerHandle,
    every: (ms: number, callback: () -> ()) -> TimerHandle,
    stop_all: () -> (),
  },
  macro: {
    play: (macro: { MacroAction }, options: RbPlayOptions?) -> MacroHandle,
    stop_all: () -> (),
    record: (options: RecordOpts?) -> (),
    finish: () -> { MacroAction },
    -- the saved-macro format: a `macro=true` modeline, then `return` of the
    -- actions. require() of a saved macro returns the actions.
    to_script: (macro: { MacroAction }, name: string) -> string,
    stream: (macro: { MacroAction }) -> (),
    abort: () -> (),
  },
  math: {
    random: (min: number, max: number) -> number,
    gaussian: (mean: number, std_dev: number) -> number,
    scale: (macro: { MacroAction }, x_factor: number, y_factor: number) -> { MacroAction },
    spline: (macro: { MacroAction }, tension: number) -> { MacroAction },
    resample: (macro: { MacroAction }, interval_ms: number) -> { MacroAction },
    time_comp: (macro: { MacroAction }, target_ms: number) -> { MacroAction },
    -- mode: "linear" | anything else = positional curve (default).
    interpolate: (macro: { MacroAction }, interval_ms: number, mode: string?) -> { MacroAction },
    -- integer 1 ms reports in the ABCurves Renderer's texture; apply last, play at speed 1
    humanize: (macro: { MacroAction }, options: HumanizeOptions?) -> { MacroAction },
    -- speed that changes smoothly through every move's end point, never past it
    glide: (macro: { MacroAction }, options: GlideOptions?) -> { MacroAction },
  },
  json: {
    parse: (s: string) -> any,
    stringify: (value: any) -> string,
  },
  process: {
    exists: (name: string) -> number?,
    list: (name: string?) -> { ProcessEntry },
    kill: (pid: number) -> boolean,
  },
  -- a script that declares permissions needs screen or screen:target for pixel
  -- reads and for elements
  screen: {
    pixel_hex: (x: number?, y: number?) -> string,
    -- reads the published frame. regions up to 200k physical pixels answer on
    -- the calling thread; larger ones yield inside rb.run and are refused
    -- outside it.
    search_color: (region: { number }, color: string, tolerance: number?) -> PixelMatch?,
    list: () -> { MonitorEntry },
    -- yields inside rb.run; refused outside a coroutine.
    capture: (options: CaptureOptions?) -> CaptureResult,
    -- needle is a PNG path relative to the script directory. yields inside
    -- rb.run; refused outside a coroutine.
    find_image: (needle: string, options: FindImageOptions?) -> ImageMatch?,
    -- (3.22.5) the words in a window, a region or a display, read on this
    -- computer. yields inside rb.run; refused outside a coroutine.
    read: (options: ReadOptions?) -> TextPage,
    -- (3.22.5) the centre of the first match of text, or nil
    find_text: (text: string, options: FindTextCallOptions?) -> PixelMatch?,
    -- (3.22.5) find_text again until the text shows or timeout ms pass
    -- (default 3000); nil when it never showed
    wait_text: (text: string, options: FindTextCallOptions?) -> PixelMatch?,
    -- usable desktop of the display containing the point (cursor when omitted).
    -- Windows only; raises elsewhere.
    work_area: (x: number?, y: number?) -> WindowPos,
    -- (3.22.5) the accessibility tree's elements that match: the front app's menu
    -- titles and windows plus the Dock on macOS, the taskbar plus the
    -- foreground window on Windows. the second result is nil, or
    -- "not_responding", "timed_out" or "busy" when the list may be short.
    -- yields inside rb.run; refused outside a coroutine.
    elements: (query: ElementQuery?) -> ({ ScreenElement }, string?),
  },
  window: {
    find: (title: string) -> number?,
    list: (title: string?) -> { WindowEntry },
    get_title: (handle: number?) -> string,
    get_class: (handle: number?) -> string,
    get_pos: (handle: number?) -> WindowPos,
    get_pid: (handle: number?) -> number,
    -- brings the owning app forward and raises this window. it asks for focus
    -- and returns without waiting for the app to be in front: confirm with
    -- rb.window.is_active or rb.app.is_front. raises when the OS refuses focus.
    activate: (handle: number) -> (),
    move: (handle: number?, rect: RbWindowRect?) -> (),
    set_always_on_top: (handle: number, enabled: boolean) -> (),
    set_transparency: (handle: number, alpha: number) -> (),
    set_title: (handle: number, title: string) -> (),
    minimize: (handle: number?) -> (),
    maximize: (handle: number?) -> (),
    restore: (handle: number?) -> (),
    hide: (handle: number?) -> (),
    show: (handle: number?) -> (),
    close: (handle: number?) -> (),
    kill: (handle: number?) -> (),
    is_visible: (handle: number) -> boolean,
    is_active: (handle: number?) -> boolean,
    get_foreground: () -> number?,
    from_point: (x: number, y: number) -> number?,
    -- "minimized" | "maximized" | "normal". Windows only; raises elsewhere.
    get_state: (handle: number?) -> string,
    wait: (title: string, timeout: number?) -> number?,
    wait_active: (title: string, timeout: number?) -> boolean,
    wait_close: (title: string, timeout: number?) -> boolean,
  },
  -- application control. macOS matches app display or bundle names ignoring
  -- case; Windows matches executable names (".exe" optional) and cannot hide.
  -- activate focuses a running app only (it needs Accessibility on macOS)
  -- and raises when the OS refuses focus; start one with
  -- rb.system.exec_detached (permission: exec).
  app: {
    front: () -> AppInfo?,
    is_front: (name: string) -> boolean,
    is_running: (name: string) -> boolean,
    is_hidden: (name: string) -> boolean,
    -- returns without waiting for the app to be in front: confirm with
    -- rb.app.is_front. on macOS, when several running processes share the
    -- app's name, it may reach another one: use rb.window.activate on a
    -- window handle instead.
    activate: (name: string) -> (),
    hide: (name: string) -> (),
    quit: (name: string) -> (),
    -- (3.24.0) the running app's menu items that have a shortcut, read with
    -- the menus closed: nothing opens and nothing is sent. an item whose
    -- shortcut needs a key rb.hid.combo cannot send (Fn) is left out. macOS
    -- needs Accessibility; Windows reads classic menu bars only. the second result
    -- is nil, or "timed_out" or "not_responding" when the list may be short.
    -- raises when no running app matches. yields inside rb.run; refused
    -- outside a coroutine.
    shortcuts: (name: string) -> ({ AppShortcut }, string?),
  },
  -- permission: net, or net:<host> for the client calls and ws_connect
  net: {
    get: (url: string, options: RbHttpOptions?) -> HttpResponse,
    post: (url: string, body: string, options: RbHttpOptions?) -> HttpResponse,
    put: (url: string, body: string, options: RbHttpOptions?) -> HttpResponse,
    patch: (url: string, body: string, options: RbHttpOptions?) -> HttpResponse,
    delete: (url: string, options: RbHttpOptions?) -> HttpResponse,
    head: (url: string, options: RbHttpOptions?) -> HttpResponse,
    request: (options: HttpRequestOptions) -> HttpResponse,
    listen: (port: number, handler: (request: HttpRequest) -> HttpResponseSpec | string, options: { host: string? }?) -> ServerHandle,
    -- options.host binds one IP ("127.0.0.1" keeps it on this computer); default all interfaces
    ws_listen: (port: number, handlers: WsListenHandlers, options: { host: string? }?) -> WsServerHandle,
    ws_connect: (url: string, handlers: WsConnectHandlers) -> WsConnectHandle,
    -- binds a UDP socket; handler receives each datagram's raw bytes and sender.
    udp_listen: (bind_ip: string, port: number, handler: (data: string, ip: string, port: number) -> ()) -> UdpHandle,
    -- this computer's IPv4 address on its default route, or nil when there is none.
    local_ip: () -> string?,
  },
  -- permission: exec; Windows only
  pipe: {
    open: (name: string, options: { size: number? }?) -> PipeHandle,
  },
  -- paths are relative to the script directory; absolute paths are rejected.
  -- "@data/..." paths (3.13.0) reach the script's data folder instead, kept
  -- outside the scripts tree across updates and deleted with the script.
  file: {
    read: (path: string) -> string,
    read_bytes: (path: string) -> string,
    write: (path: string, content: string) -> (),
    append: (path: string, content: string) -> (),
    exists: (path: string) -> boolean,
    delete: (path: string) -> boolean,
    -- nil path lists the script's own directory
    list: (path: string?) -> { string },
    mkdir: (path: string) -> boolean,
    -- recursive; raises when the directory does not exist or cannot be removed.
    rmdir: (path: string) -> boolean,
    copy: (src: string, dst: string) -> (),
    move: (src: string, dst: string) -> (),
    read_json: (path: string) -> any,
    write_json: (path: string, value: any) -> (),
    script_dir: () -> string,
    -- absolute path of the script's data folder (3.13.0); raises for a
    -- script with no file
    data_dir: () -> string,
    size: (path: string) -> number,
    time: (path: string) -> number,
    is_dir: (path: string) -> boolean,
    is_file: (path: string) -> boolean,
  },
  audio: {
    beep: () -> (),
    play: (path: string, options: PlayOptions?) -> SoundHandle,
    stop_all: () -> (),
    set_master_volume: (vol: number) -> (),
    get_master_volume: () -> number,
  },
  -- every dialog call is coroutine-only: it yields until the dialog closes
  -- and errors outside rb.run. the pickers return nil on cancel. Windows
  -- only: elsewhere a call raises.
  dialog: {
    message: (text: string, options: DialogMessageOptions?) -> (),
    confirm: (text: string, options: DialogMessageOptions?) -> boolean,
    open_file: (options: DialogFileOptions?) -> string?,
    open_dir: (options: DialogFileOptions?) -> string?,
    save_file: (options: DialogFileOptions?) -> string?,
  },
  -- a script that declares permissions needs clipboard:read for get, clipboard:write for set
  clipboard: {
    get: () -> string?,
    set: (text: string) -> (),
  },
  script: {
    exit: (reason: string?) -> (),
    -- keeps the script loaded after its work is done, from Rebind 3.24.0
    persist: () -> (),
    reload: () -> (),
  },
  regex: {
    is_match: (text: string, pattern: string) -> boolean,
    find: (text: string, pattern: string) -> RegexMatch?,
    find_all: (text: string, pattern: string) -> { RegexMatch },
    replace: (text: string, pattern: string, replacement: string) -> string,
    replace_all: (text: string, pattern: string, replacement: string) -> string,
    split: (text: string, pattern: string) -> { string },
  },
  config: {
    parse_toml: (text: string) -> { [string]: any },
    to_toml: (value: { [string]: any }) -> string,
    read_toml: (path: string) -> { [string]: any },
    write_toml: (path: string, value: { [string]: any }) -> (),
  },
  hash: {
    md5: (data: string) -> string,
    sha1: (data: string) -> string,
    sha256: (data: string) -> string,
    sha512: (data: string) -> string,
    crc32: (data: string) -> number,
    hmac: (algo: string, key: string, data: string) -> string,
  },
  codec: {
    base64: (data: string) -> string,
    base64_decode: (str: string) -> string,
    hex: (data: string) -> string,
    hex_decode: (str: string) -> string,
  },
  env: {
    get: (name: string) -> string?,
    -- Requires the 'exec' permission.
    set: (name: string, value: string) -> (),
    home: () -> string?,
    config: () -> string?,
    data: () -> string?,
    desktop: () -> string?,
    documents: () -> string?,
    downloads: () -> string?,
    appdata: () -> string?,
    temp: () -> string?,
  },
  -- Windows only
  registry: {
    read: (key_path: string, value_name: string) -> string | number,
    write: (key_path: string, type: string, value_name: string, value: any) -> (),
    delete_value: (key_path: string, value_name: string) -> (),
    delete_key: (key_path: string) -> (),
    create_key: (key_path: string) -> (),
  },
  -- Rebind Pro; require("@rebind/pro") returns rb. rb.ai needs min_sdk=3.10.0
  ai: RbAi,
  phone: RbPhone,
  -- drawing on screen over every app, games included (Windows and macOS)
  overlay: RbOverlay,
  -- recording input, Rebind's own output, windows, controls and screenshots
  -- (3.15.0); permission: observe
  observe: RbObserve,
}
```

`rebind` builds, runs and publishes Rebind packages, and helps you troubleshoot
the Rebind it runs against.

On Windows, the standard setup installs it and adds it to your `PATH`. A custom
setup can leave it out. On macOS, the install script puts it at
`/usr/local/bin/rebind`, which is already on your `PATH`.

What each command needs:

| Needs | Commands |
| --- | --- |
| Nothing: works offline | `init`, `check`, `lint`, `pack`, `preview`, `publish --dry-run`, `observe --schema` |
| The operating system's service manager only (works while Rebind is down) | `service` |
| Rebind running and signed in | `whoami`, `publish`, `report`, `install` of a marketplace listing |
| Rebind running | every other command |

## Commands

`rebind`, `rebind --help` and `rebind help` print this list.

```
usage: rebind <command> [args]

develop
  rebind init [path]     scaffold a package, default: current directory
  rebind check [path]    validate a package or script            (c)
  rebind lint [path]     lint the require graph                  (l)
  rebind run [path]      run in Rebind with live logs            (r)
  rebind exec <code>     one-off chunk in Rebind                 (x)
  rebind repl            interactive session

packages
  rebind pack [path]     build the .rbp archive                  (p)
  rebind install <spec>  install a .rbp file or @handle/name     (i)
  rebind preview [path]  preview the marketplace listing locally
  rebind publish [path]  submit for marketplace review

troubleshoot
  rebind logs            live log lines from Rebind and every script
  rebind macro record    record a macro after a window and input trigger
  rebind observe [verb]  record input, windows and screenshots; read one back
  rebind report          send logs and diagnostics to support
  rebind screenshot      save a display, region or window as a PNG
  rebind service <verb>  status, start, stop, restart
  rebind update          install the latest Rebind release       (upgrade)

scripts
  rebind ps             list loaded script instances and metrics
  rebind script <verb>  start, stop, restart, inspect

account
  rebind whoami          session, device, transport              (w)
  rebind ui              open the Rebind app as its own window

rebind <command> --help lists that command's options.
```

The letters and words in parentheses are aliases: `rebind c` is `rebind check`.

An optional `[path]` defaults to the current directory. It takes a package
directory or a single `.lua` or `.luau` file, unless a section says otherwise.
The package contract these commands enforce is in
[Packages](/reference/packages).

## init

```
rebind init [PATH]
```

Creates a package with `rebind.toml`, `main.luau`, `README.md` and
`.gitignore`.

```
$ rebind init hello
created hello
  rebind.toml  main.luau  README.md  .gitignore

next: cd hello && rebind run
```

- **Name.** The package is named after the last part of the path, lowercased.
  Each run of characters other than letters and digits becomes a hyphen, so
  `rebind init tools/hello` names it `hello` and `rebind init "My Tool"` names
  it `my-tool`.
- **Existing files are kept.** In a folder that already holds your
  `main.luau`, `init` only adds the manifest and other files around it. A
  folder that already has a `rebind.toml` is refused.
- **min_sdk.** The scaffold's `main.luau` uses `rb`, so the manifest declares
  `min_sdk = "3.9.0"`. An existing `main.luau` that does not use `rb` gets
  `min_sdk = "3.0.0"`.
- **Permissions.** When `init` writes `main.luau` itself, the manifest declares
  `permissions = []` under `[runtime]`. Add each permission the script comes to
  use. Around an existing `main.luau`, permissions stay undeclared.
- **Marketplace block.** The manifest carries a commented-out `[marketplace]`
  block to fill in when you want to publish.

The scaffold passes `rebind check` as written. `.gitignore` ignores `*.rbp`.

## check

```
rebind check [OPTIONS] [PATH]      alias: c
  --allow-missing-media   allow absent listing media in an installed or extracted package
```

Validates a package or script offline. It checks the manifest and pricing
rules, the modeline, the whole `require` graph, Luau compilation of every
reachable module, and declared permissions.

```
$ rebind check
checking hello v0.1.0
ok  manifest / modeline / require graph (1 module) / compile / permissions
```

A script inside a package shows its package:

```
$ rebind check scripts/wiggle.luau
checking wiggle (in hello v0.1.0)
ok  modeline / require graph (1 module) / compile / permissions
```

Errors:

- A bare script without `min_sdk` in its modeline, or a package without
  `min_sdk` under `[package]`.
- A call that needs a newer Rebind than the declared `min_sdk`.
- A `require()` with a non-literal argument, when the package sets
  `drm = true`.

Warnings:

- A `require()` with a non-literal argument, since `check` cannot follow it.
- A table other than `[package]`, `[runtime]` and `[marketplace]`. Publishing
  refuses it.
- A modeline or `[runtime]` key Rebind does not know. Rebind ignores it.
- A script that nothing keeps loaded but that uses something that stops when
  it ends, such as an overlay or a sound. The warning names what stops.

### Permission audit

The audit compares what the code calls with the permissions it declares, using
the call lists under [Permissions](/reference/sdk/modeline#permissions).

It checks the `net`, `exec`, `ai`, `clipboard:`, `screen` and `observe`
families, and counts `require("@rebind/pro")` as an `ai` call.

`rb.ai.decide` is not audited for `screen`, since it looks only when asked.
Calls made through `require("@rebind/pro")` are not audited for it either.

The audit reads the source as tokens, so a name inside a string or comment is
not a call. It does not follow aliases such as `local n = rb.net; n.get()`.

A script that declares no permissions holds all of them, so the audit has
nothing to compare. A package with a `[marketplace]` block must
[declare its permissions](/reference/packages#permissions) and give the
[reasons](/reference/sdk/modeline#reasons-and-approval) a listing needs.
`check` fails these here instead of at upload:

```
$ rebind check
checking hello v0.1.0
error: permissions are not declared, so the script would hold all of them
   --> rebind.toml
   help: add `permissions = [...]` to [runtime] listing what it uses, or `permissions = []` if it needs nothing
error: check failed with 1 error
```

### Listing checks

With a `[marketplace]` block, `check` also validates the listing: categories,
prices, and the shape and caps of everything the block declares. With
`drm = true` it also refuses non-literal `require`, runtime data files, and a
sealed script over the size cap. Required fields are left to
[publish](#publish). The rules are in
[The marketplace listing](/reference/packages#the-marketplace-listing).

```
$ rebind check
checking mk v0.1.0
error: category `nonsense` is invalid; it must be one of: gaming, mouse, remapping, macro, text, apps, audio, streaming, productivity, accessibility, utility, ai, creative
   --> rebind.toml
error: check failed with 1 error
```

### Installed and extracted packages

A `.rbp` keeps the manifest but leaves out the listing media it declares. To
check, run or repack an installed or extracted package, allow the missing
files:

```sh
rebind check ./package --allow-missing-media
rebind run ./package --allow-missing-media
rebind pack ./package --allow-missing-media
```

This allows absent listing media only. Media declarations, media files that
exist, the code, permissions and package limits are still checked. `run` keeps
the option across reloads. `publish` has no such option and always needs the
declared media.

## lint

```
rebind lint [PATH]      alias: l
```

Lints the same `require` graph, with the Rebind standard library loaded so
`rb` resolves.

```
$ rebind lint lintdemo.luau
linting lintdemo
warning: dx is assigned a value, but never used
  --> lintdemo.luau:2
lint: 1 warning, 0 errors
```

- Warnings never block anything.
- Errors are definite bugs: a misspelled global, a misspelled `rb` name such
  as `rb.hid.prss`, or an event name `rb.on` does not have. They exit with
  status 1 and block `publish`.
- `rb` names are not checked in a module that defines its own `rb`.

## run

```
rebind run [OPTIONS] [PATH]      alias: r
  --all-logs              stream every Rebind log line, not just this script's
  --allow-missing-media   allow absent listing media, including during hot reload
```

The development loop. `run` checks the target, loads it into the running
Rebind, streams its log lines, and reloads it when a source file changes.

- **Logs.** You see the script's own lines plus Rebind's notices and errors
  about it. `--all-logs` shows every Rebind line, prefixed with its source.
- **Reload.** Saving a `.lua`, `.luau` or `.toml` file, or anything under
  `assets/`, reloads the script. A failing check keeps the previous run going.
  If the package entry file changes, restart `rebind run`.
- **Failed reload.** Reload stops the old runtime first. If the new one then
  fails to load, `run` exits with status 1.
- **One script from a package.** `rebind run scripts/wiggle.luau` runs one
  script from a package's `scripts/` folder. It uses the package's `min_sdk`,
  and its `require` paths resolve from the package root.
- **Not a .rbp.** A `.rbp` file cannot be run. Pass a package directory or a
  script.

### Scripts that end by themselves

A script that registers nothing that keeps it loaded ends after it runs, and
`run` ends with it:

- It exits with status 0 when the script finishes or calls exit.
- When the script fails and nothing in its source would keep it loaded, `run`
  stops it and exits with status 1 and the error.

`run` decides from the source, before the script runs, using the list in
[When a script ends](/reference/sdk/script#when-a-script-ends). A script that
would stay loaded is watched and reloaded as above, even after an error.

### Ownership

`run` owns the instance it started.

- For a script that stays loaded, if something else stops or restarts it, or
  the kill switch fires, `run` prints `Script ownership changed; the
  development watcher has stopped.` and exits with status 0. It does not start
  the script again.
- For a script that ends by itself and has not finished yet, an outside stop or
  the kill switch ends the run with status 0, without that line.
- If Rebind restarts, `run` prints the same line and exits with status 1.
- A Rebind too old to report ownership is refused before anything starts.

`Ctrl+C` stops the instance and exits. Force-quitting the CLI can leave the
script loaded. Find and stop it with [ps](#ps) and [script stop](#script). To
watch output without starting a script, use [logs](#logs).

## exec and repl

```
rebind exec <CODE> [--arg KEY=VALUE]...      alias: x
rebind repl
```

Both run Luau in a scratch runtime inside Rebind. It has the full SDK with real
input and output, and its state lasts between calls.

```bash
rebind exec 'rb.log.info("hello")'
rebind x 'foo = 19'
rebind x 'return foo + 23'
```

`exec` prints what the chunk printed, then its return values separated by
tabs.

- `rebind exec -` reads the chunk from stdin.
- `--arg KEY=VALUE` puts the value in the chunk's `args` table as a string, and
  can repeat: `rebind x --arg step=link - < task.luau`. A chunk given `--arg`
  returns its values with `return`.
- A Luau error exits with status 1, and clears every overlay the scratch runtime
  drew.
- A chunk may wait at its top level, for example with `rb.sleep` or
  `rb.net.get`. The reply comes when it finishes.
- A chunk still waiting after 60 seconds ends the command with an error, and
  keeps running in the scratch runtime.
- The runtime has 64 MB of Luau heap. A chunk that runs it out resets it. Every global, timer
  and task it held is gone.

`rebind repl` is the interactive version of the same runtime. `Tab` completes
names, your own variables included. An unfinished chunk continues on the next
line. `Ctrl+D` exits.

## pack

```
rebind pack [OPTIONS] [PATH]      alias: p
  --out <OUT>             output path (default: <slug>.rbp in the current directory)
  --allow-missing-media   allow absent listing media when repacking an installed package
```

Runs `check`, then builds the `.rbp` file. What goes in is in
[Packages](/reference/packages).

```
$ rebind pack
checking hello v0.1.0
ok  manifest / modeline / require graph (1 module) / compile / permissions
packaged hello.rbp (3 files, 765 B)
```

The path can be any package directory, including one Rebind installed in its
scripts folder. Repacking leaves out the hidden `.rebind-market` install
marker. For missing listing media, see
[Installed and extracted packages](#installed-and-extracted-packages).

## install

```
rebind install [OPTIONS] <SPEC>      alias: i
  -f, --force   replace an existing install of the same package
      --allow   grant the permissions it prints (nothing installs without this)
```

Puts a package into Rebind's scripts folder. `<SPEC>` is a `.rbp` file or a
marketplace listing written as `@handle/name`.

`install` first prints what the package asks for, under `It asks for:`. It
installs only when you pass `--allow`. For a listing, `--allow` approves exactly
the printed list. If the version it downloads asks for more, nothing installs
and the CLI tells you to install it from the app.

Where it lands:

- **A `.rbp` file** goes into a new folder at the top of the scripts folder,
  named after the package. When the name is taken, `-2`, `-3` and so on are
  added. Installing it again makes another folder.
- **A listing** gets its own folder the same way the app installs it, and the
  same purchase and entitlement rules apply.

`--force` replaces an existing install of the same listing, or a package an
earlier version of Rebind put in `packages/<name>/`, in place.

A private listing cannot be installed this way: use the link its author
shares.

## preview

```
rebind preview [OPTIONS] [PATH]
  --json   print a JSON artifact instead of opening a browser
```

Opens a local HTML approximation of the package's marketplace listing. It is
built from local files and media, without running the package, and needs
neither sign-in nor a running Rebind.

- The overview is the [file publish sends](/reference/packages#overview).
- The page lists what publish would flag, such as a missing summary or an
  image in the overview.
- It is not the store itself. Run `rebind check` for full validation.

`--json` prints the listing data instead, with local media embedded:

```
$ rebind preview --json
{"kind":"listing_preview","title":"mk","listing":{"name":"mk","slug":"mk","summary":"One line.","category":"creative","price":"Free","readme":"# mk\n\n<!-- Ships inside the package and renders as the overview on the\nmarketplace listing. Markdown. -->\n\nWhat this script does.\n","private":false,"drm":false,"media":[],"warnings":["no icon or media. Publish requires a thumbnail."]}}
```

## publish

```
rebind publish [OPTIONS] [PATH]
  --dry-run   prepare and validate the submission without uploading or publishing
```

Runs check, lint and pack, then uploads the package for review. It needs a package with a `rebind.toml` (a bare script
has no listing), a signed-in account with a claimed `@handle`, and a
`[marketplace]` block with the
[fields publish requires](/reference/packages#what-check-and-publish-verify).

What it sends:

- **The overview.** The [overview file](/reference/packages#overview).
  `publish` names the file it used, or says when the listing falls back to
  `summary`.
- **DRM packages.** With `drm = true`, the `require` graph is bundled into one
  sealed script and no `.rbp` is uploaded. `publish` prints
  `bundled N module(s) into one sealed script`.

The last line names the listing and version as `submitted for review`.

`--dry-run` does everything up to the upload, then prints the proposed listing,
terms and artifact size as JSON. It does not sign in, upload or submit. What it
cannot check offline is listed under `unchecked`: your handle, version conflicts
on the server and the review decision.

## ps

```
rebind ps [--watch] [--json]
```

Lists loaded script instances: ID, state, uptime, Luau heap, average tick time
and file. A first line gives the instance count and the age of the status. Each
instance is running, inactive, in an error state, or restarting. Rebind's own
process memory is printed separately when known.

| Option | Output |
| --- | --- |
| none | one table |
| `--watch` | redraws as status arrives; needs a terminal |
| `--json` | one status object, with a `scripts` array |
| `--watch --json` | one status object per line, starting with the current one |

The watch feed may merge updates, so it is not a log of every change. When no
status arrives for 3 seconds, a stale-status warning goes to stderr. `Ctrl+C`
or a closed output pipe exits with status 0.

Reading the numbers:

- Heap is the runtime's Luau memory, not process memory.
- Tick time is an average in microseconds, not a CPU percentage.
- A missing value means unknown, not zero.

## script

```
rebind script start <PATH>
rebind script stop <SELECTOR>
rebind script restart <SELECTOR>
rebind script inspect [--json] <SELECTOR>
rebind script data [--json] <PATH>
```

Controls one loaded instance through Rebind.

```bash
rebind script start packages/hello/main.luau
rebind script inspect packages/hello/main.luau --json
rebind script restart packages/hello/main.luau
rebind script stop packages/hello/main.luau
```

A selector is the exact runtime ID, the exact file or source path the instance
reports, or its exact display name. An ID wins, and prefixes do not match. When
more than one instance matches, the command fails and lists their IDs.

| Verb | What it does |
| --- | --- |
| `start <PATH>` | Starts a file in Rebind's installed scripts folder. For a file elsewhere, use [run](#run). |
| `stop` | Stops the instance. Its autostart setting does not change. |
| `restart` | Starts a new runtime for the instance. A script from disk is read again and passes the current checks, protected scripts included. A script started from source replays that source, when Rebind kept it. |
| `inspect` | Prints the instance row to stdout, then to stderr its launch origin, incarnation, timer and coroutine counts, retry attempts, and any error or reason restart is unavailable. `--json` prints everything as one object to stdout. |
| `data <PATH>` | Prints the data folder of a script, package or marketplace listing, loaded or not. `<PATH>` is a local file or folder, or a path in the scripts folder. `--json` prints `{"dir", "exists"}`. |

An incarnation is one runtime lifetime: each restart makes a new one. Restart
is not all or nothing. Once the old runtime has stopped, a replacement that
fails to load leaves the instance in an error state.

## logs

```
rebind logs [OPTIONS]
  --level <LEVEL>     show this level and above: debug, info, warn, error
  --script <SCRIPT>   select an exact runtime ID, path, or unique name
  --for <SECONDS>     stop after this many seconds and exit
```

Streams new log lines from Rebind and every running script. Each line shows the
local time it arrived, the level, the source and the message.

```bash
rebind logs
rebind logs --level warn
rebind logs --script packages/hello/main.luau --level warn
```

- Without `--level`, every level appears. `debug` also includes `trace` lines.
- `--script` picks an instance with the [selector rules](#script) and keeps
  only lines attributed to it. It does not search the text. An instance with no
  attributed logs is refused.
- Only new lines appear: there is no history. If Rebind cannot be reached at
  startup, the command prints where the earlier log files are.
- Across a Rebind restart the stream pauses and resumes by itself. Lines from
  the gap are lost.

`Ctrl+C` stops the stream, and so does the end of `--for`, which exits with
status 0: `rebind logs --level warn --for 10`.

## screenshot

```
rebind screenshot --out <PNG> [OPTIONS]
  --display <N>       a display's index from rb.screen.list(), default: the one under the pointer
  --region <X,Y,W,H>  an area inside that display, in its own coordinates
  --window <TITLE>    the first visible window whose title contains TITLE
  --max-edge <N>      scale down so the long edge fits, 1 to 1920 (default 1280)
```

Saves one screenshot and exits. It prints one JSON line: `file`, the image's
`width` and `height`, `area` (what the image shows as `x`, `y`, `w` and `h` in
screen coordinates), `scale` (image pixels per screen unit), `cursor` (the
pointer relative to `area`), and for `--window` the matched `window` title.

```bash
rebind screenshot --display 2 --out /tmp/display2.png
rebind screenshot --window "Notepad" --out /tmp/notepad.png
```

- A point in the image at `(px, py)` is at `area.x + px / scale`,
  `area.y + py / scale` on screen.
- `--window` captures the part of the window on the display that holds its
  centre. A minimized window is refused.
- It runs in the `exec` runtime and leaves its globals alone.

## macro record

```
rebind macro record [OPTIONS] --window <WINDOW>
  --window <WINDOW>              case-insensitive foreground window title substring
  --start-key <START_KEY>        Mouse1 through Mouse5 [default: Mouse1]
  --stop-key <STOP_KEY>          F1 through F24 [default: F1]
  --name <NAME>                  [default: recording]
  --start-on-focus               begin as soon as the window and cursor are prepared
  --bounds <X,Y,WIDTH,HEIGHT>    window position and size; defaults to the saved layout for this title
```

Records a macro into a window set up the same way each time. The command starts
a temporary helper script, so Rebind must be running and seeing input.

```sh
rebind macro record --window Paint --start-key Mouse1 --stop-key F1 --name drawing
```

1. Bring the matching window to the front and release any held mouse buttons.
2. The helper moves the window to its saved position and size, and the cursor
   to desktop coordinates `(0, 0)`. If the window moves or resizes while
   waiting, it does this again.
3. Press the start button. Its first new press starts the take and is part of
   it. With `--start-on-focus`, recording starts as soon as setup succeeds, and
   includes the movement from `(0, 0)` to your first point.
4. Press the stop key to finish. Its press and release are left out. Pressing
   it before recording starts cancels.

The first run saves the window's bounds for that title, and later runs reuse
them. `--bounds 60,80,1000,700` sets them yourself.

The stop key cannot be the app's macro recorder hotkey. If the recorder is
busy, the helper fails instead of taking it over.

Output:

- First `{"state":"created","helper":...}`, then the helper's check and log
  lines, as with [run](#run).
- Progress arrives as log lines whose message is a JSON object with `state`:
  `waiting_window`, `waiting_release`, `positioning`, `waiting_input`,
  `recording`, `saving`, `captured`, `cancelled` or `failed`.
- A saved take ends with `{"state":"completed","path":...}`, the macro's path.
- A failed or cancelled take ends with `Recording ended without a saved take.`
  on stderr and status 1. If saving fails, it prints where the take was kept.

`Ctrl+C` stops the helper and discards the take.

## observe

```
rebind observe [OPTIONS]
  --seconds <SECONDS>      seconds to observe, 1 to 14400 [default: 120]
  --stop-key <STOP_KEY>    a keyboard key that ends the session early, such as F8; the app still receives it
  --goal <GOAL>            what the recording is for, saved with the session
  --schema                 print the session folder format as JSON Schema and record nothing

rebind observe mark <ID> [--kind <KIND>] [--label <TEXT>] [--data <JSON>]
rebind observe stop <ID>
rebind observe list
rebind observe events <ID> [--from <SEQ>] [--to <SEQ>] [--kinds <KIND,KIND>] [--moves]
rebind observe read <ID> <FILE> [--region <X,Y,W,H>] [--point <X,Y>]... [--scale <1-4>] [--line] [--seq <SEQ>] [--min-confidence <0-1>] [--text]
rebind observe frame <ID> <FILE> [--out <PATH>] [--max-edge <PIXELS>]
```

Records what you do for a while so an agent can study it. A session holds:

- every key and button press and release, with its hold time;
- mouse movement and scroll;
- the active window and the display under the cursor;
- screenshots;
- from Rebind 3.23.0, what Rebind itself sends while it runs (a script's key
  presses, clicks, moves, scrolls and typed text), and the names and positions
  of the controls in the front window.

In hardware mode, controller buttons are recorded as `down` and `up` with names
such as `PadA`, and stick and trigger movement as `axis` lines. One session
runs at a time.

<Warning>
Everything you type is recorded by name, passwords included, and screenshots
show whatever is on screen. Do not type secrets while a session runs.
</Warning>

### While it records

Rebind shows a red strip in the bottom-left corner of the active display while
any session records, whoever started it. It shows the time, how much the
session has written, and how to stop. Rebind 3.21.0 to 3.22.4 show it at the
top of the display instead. It reads like a vim mode line:

```
-- OBSERVING --  1:02  8.9 MB  keys logged  F8 to stop
```

Without a stop key, the end says how the session does stop, such as
`Ctrl+C in its terminal to stop`.

The strip is left out of the session's screenshots. A game in exclusive
full-screen mode on Windows hides it. From Rebind 3.22.5 the icon
changes too: a dot beside it in the macOS menu bar, a red icon in the Windows
tray.

### Output and end

The command prints a JSON line when the session starts, with `state`
`recording`, and another when it ends, with `state` `completed` and the final
counts. Both lines have these fields:

`state`, `id`, `dir`, `file`, `seconds`, `elapsed_ms`, `events`, `outputs`,
`frames`, `crops`, `marks`, `drops`, `bytes`, `owner` (`cli`), `goal`,
`frames_off`, `reason`.

`--goal` is trimmed, and a goal over 500 characters is refused. The stop key is
a key name in any case. An unknown name, a mouse button or the macro recorder
hotkey is refused. The stop key is not logged and still reaches the app in
front.

The session ends for one of these `reason` values:

| reason | when |
| --- | --- |
| `time_limit` | `--seconds` ran out |
| `stop_key` | you pressed the stop key |
| `stopped` | `Ctrl+C`, or `rebind observe stop` |
| `relay_stopped` | Rebind quit |
| `client_gone` | the command stopped running; Rebind ends a session its command has not renewed within 5 seconds |
| `size_limit` | the log and images reached 512 MB |
| `script_stopped` | a session started by a script ended because the script stopped, reloaded or failed |

### Work with a session from another shell

`rebind observe` runs for as long as it records. To act on a session while it
records, start it in the background and read `id` from its first line. These
verbs take that id:

| Verb | What it does |
| --- | --- |
| `mark` | Adds a note to the running session, whoever started it. |
| `stop` | Ends a running session, whoever started it, and prints its `completed` line. |
| `list` | Prints every recording, newest first, one JSON line each. |
| `events` | Prints a recording's log lines in order, one JSON line each. |
| `read` | Prints the words in a recorded image with their screen positions, and colors at points. |
| `frame` | Writes one recorded screenshot as a PNG and prints its path, width and height. |

`mark`:

- `--kind` is `mark` (default), `success`, `failure`, `ai` or `own`. Add
  `--label` text and `--data` as JSON.
- It prints `{"queued":true}`. When the session is not recording, it prints
  `{"queued":false}` and exits with status 1.
- A mark in a session something else started carries `by`. Before Rebind
  3.24.0, it marks only sessions `rebind observe` started, and for any other
  it marks nothing and says who started it.

`stop`: the command that started the session then prints its own `completed`
line with reason `stopped` and exits.

`events`:

- `move` lines are left out unless you pass `--moves` or name `move` in
  `--kinds`.
- `--kinds` keeps only the kinds named. `--from` and `--to` bound the `seq`.

`read`:

- `<FILE>` is a frame line's `file` or `win`, a crop line's `file`, or an
  elements line's `file` (the front window's controls).
- `--point X,Y` adds the color at that point. `--line` reads the part as one
  line of text.
- `--text` prints plain text instead of JSON: one screen row of words per
  line, or one control per line as role and name. It does not combine with
  `--point`.

`frame`:

- A patch is written as the whole screenshot. A screenshot that is not a patch
  can also be copied straight from the session folder.
- Without `--out`, the file is `<id>-<file name>` in the current folder.
- `--max-edge` scales it down to fit (1280 by default).

A session started from [`rebind exec`](#exec-and-repl) needs no background
process (Rebind 3.24.0). It belongs to the scratch runtime, with `owner`
`rebind-exec`. It keeps recording between commands, needs no renewing, and ends
at its `seconds`, on a stop, or when the scratch runtime resets. Its id prints
at once:

```sh
rebind exec 'rec = rb.observe.start({ seconds = 300, goal = "save dialog" }) return rec.id'
rebind observe mark <id> --kind own --label "click Save"
rebind observe events <id> --kinds down,out,frame,mark
rebind observe frame <id> images/000002210-frame.png
rebind observe stop <id>
```

### Session folder (format 3)

Every session is written in the same format, whether this command, the app or a
script started it. Format 3 (Rebind 3.23.0) added `out` and `elements` lines,
the `elements/` folder and the `outputs` count. Format 2 (Rebind 3.22.5) added
patch files. Older sessions read the same way.

`rebind observe --schema` prints the format as a JSON Schema (draft 2020-12)
covering `metadata.json` and every line kind.

Sessions live in the `observations` folder and stay until you delete them:

| OS | Folder |
| --- | --- |
| Windows | `%APPDATA%\Rebind\observations` |
| macOS | `~/Library/Application Support/Rebind/observations` |

```
observations/20261030-204605-7232/
  metadata.json
  events.jsonl
  images/
    000000000-frame.png
    000000000-window.png
    000000300-frame.png
    000000300-window.png
    000000300-crop-4.png
    000000800-patch-000000300.png
  elements/
    000000300.json
```

The folder name is the session id: the start time plus four hex digits. It
never changes. A name you give the session is stored in `metadata.json`.
Image and element paths in the log are relative to the session folder.

**`images/`** holds PNG files. `<t>` is when the pixels were grabbed, in
milliseconds since the start, padded to 9 digits, so `ls images` lists them in
time order. A second capture in the same millisecond adds `-2`, `-3` and so on
before `.png`.

| File | Holds |
| --- | --- |
| `<t>-frame.png` | the display |
| `<t>-window.png` | the active window, from the same capture. Absent when the display screenshot already holds it at the same scale. |
| `<t>-crop-<seq>.png` | the area around a mouse button press or release: the one whose `down`, `up` or `out` line has that `seq` |
| `<t>-patch-<base>.png` | a display screenshot stored as only the pixels that changed since the screenshot at `<base>` |

- Frames, windows and crops are 8-bit RGB.
- From format 3, the window image keeps the display's own resolution on a
  screenshot whose `cause` is `click`, `release`, `key`, `input` or `settle`,
  so its text and colors can be read later. Other window images are scaled to
  `frame_edge`.
- A patch is an 8-bit RGBA image the size of the screenshot. Unchanged pixels
  are transparent. Its `<base>` is a frame or another patch.
- A display screenshot within 10 seconds of the last full one is stored as a
  patch, and from format 3 only when the patch is the smaller file. A full
  screenshot comes at least every 10 seconds, and after the display size
  changes.
- `rebind observe frame`, `rb.observe.frame` and the app return a patch as the
  full screenshot. Opened on its own, a patch shows only what changed.

**`elements/<t>.json`** (format 3) holds the front window's controls when the
screenshot at `<t>` was taken. It has `status`, null (a recording made before
Rebind 3.24.0 can say `truncated`), and `elements`, each with `name`, `role`, `id`, `x`, `y`, `width`
and `height` in screen coordinates. A file is written only when the controls
changed. Games and many web apps name few controls or none.

**`text/`** appears once `rebind observe read` or `rb.observe.read` has read an
image. It keeps the recognized words, so the next read of the same image does
not recognize them again. No log line names its files.

You can read a session while it records:

- `metadata.json` exists from the start and is replaced whole, never written in
  place.
- `events.jsonl` is only appended to, one JSON object per line. Skip an
  unfinished last line and read it later.
- An image is complete on disk before any line names it.
- A session that ended has an `end` line last. Without it, the session is still
  recording, or was cut off when Rebind or the computer stopped.
- When a write to `events.jsonl` fails, the session ends with a `reason` that
  starts with `write failed`, and its last line may be cut short.

### metadata.json

| field | meaning |
|---|---|
| `format` | `3`; `2` for sessions recorded by Rebind 3.22.5 to 3.22.6; `1` before that |
| `id` | the folder name |
| `name` | null until the session is named by `rb.observe.rename` |
| `goal` | what the recording is for, or null |
| `owner` | who started it: `cli`, `desktop` for the app, another client's label, or a script's name |
| `owner_kind` | `client` (this command or the app) or `script` (`rb.observe`) |
| `platform` | `macos` or `windows` |
| `input` | `hardware` or `software` when the session started |
| `started_at` | epoch milliseconds |
| `seconds` | the session's length limit |
| `frame_ms` | the idle screenshot interval; 0 means off |
| `frame_edge` | the long edge of display screenshots |
| `frames_off` | why there are no screenshots, or null |

When the session ends, it also gets:

| field | meaning |
|---|---|
| `ended_at` | epoch milliseconds |
| `reason` | why it ended |
| `events` | your input lines |
| `outputs` | `out` lines (format 3) |
| `frames`, `crops` | image files written |
| `marks` | marks written |
| `drops` | inputs the session could not keep up with |
| `dropped_marks` | marks that could not be queued |
| `bytes` | log and images |

A session cut off by a crash keeps only the start fields. Its counts are in the
log.

### events.jsonl

Every line starts with `seq`, `t` and `kind`, in that order. `seq` counts up by
one from 0. `t` is milliseconds since the start and never goes back. The first
line is `start`.

Common fields: `cursor` is in screen coordinates, and `wcursor` is relative to
the active window. `dev` names the device in hardware mode only.

| kind | fields |
|---|---|
| `start` | `format`, `id`, `epoch_ms`, `seconds`, `stop_key`, `goal` (when given), `owner`, `owner_kind`, `platform`, `input`, `displays`, `frame_edge`, `frame_ms`, `relay` (Rebind's version), `frames_off` |
| `down`, `up` | `key`, `held` (ms, on `up`), `cursor`, `wcursor`, `dev`, `pre` |
| `move` | `dx` and `dy` summed over 10 ms, `n` (reports summed), `cursor`, `wcursor`, `dev` |
| `scroll` | `delta`, `cursor`, `wcursor`, `dev` |
| `hscroll` | horizontal `delta` (positive scrolls right), `cursor`, `wcursor`, `dev`. Hardware mode only. |
| `axis` | `axis` (`LeftX`, `LeftY`, `RightX`, `RightY`, `LT` or `RT`), `value` (2 decimals), `cursor`, `wcursor`, `dev`. Written when the axis moves 0.05 or more, or returns to 0. Hardware mode only. |
| `out` | something Rebind itself sent (format 3); see [out lines](#out-lines) |
| `window` | `title`, `process`, `x`, `y`, `width`, `height`, when the active window changes |
| `display` | `index` (1-based, as `rb.screen.list` numbers displays), `x`, `y`, `width`, `height`, `scale`, `primary`, when the cursor moves to another display |
| `input` | `mode` (`hardware` or `software`), when the input mode changes |
| `frame` | a screenshot; see [frame lines](#frame-lines) |
| `crop` | `file`, `dup`, `region` (`x`, `y`, `w`, `h`), `scale`, `click`, `px`, `shot_t`. Written right after the `frame` it was cut from. |
| `px_after` | `click`, `px`, `shot_t`: the color under a press once its burst has settled |
| `elements` | `file` (`elements/<t>.json`), `n` (controls in it), `input`, `shot_t`. Written when the front window's controls changed (format 3). |
| `mark` | `mark` (`mark`, `success`, `failure`, `ai` or `own`), `label` (up to 200 characters), `data` (up to 8 KB of JSON), `by` (Rebind 3.24.0: who added it, when not the session's owner) |
| `missing` | `file`, `reason`, `shot_t`, plus `cause` and `input` for a screenshot, or `click` for a crop, that failed or was not taken |
| `reset` | the input source changed or a device was unplugged; releases of earlier presses have `held` null |
| `devices` | each device that sent input |
| `end` | `reason`, `events`, `outputs` (format 3), `frames`, `crops`, `marks`, `drops`, `dropped_marks` |

In software mode the operating system does not say which device sent an input,
so `dev` is absent and `devices` is empty.

For `elements`, `shot_t` is when the controls were looked up. It usually equals
the `shot_t` of the frame taken for the same `input`. Join them by `input` or
the nearest `shot_t`, since a lookup can start later than its frame.

For `missing`: a capture still running when the session ended has no crop
lines, and its file may still appear.

### out lines

An `out` line records something Rebind itself sent. Its `op` says what:

| op | fields |
| --- | --- |
| `down`, `up` | `key`, `held` (ms, on `up`, since Rebind's own press), `pre` |
| `move` | `dx`, `dy` and `n`, summed over 10 ms |
| `move_to` | `x` and `y` the pointer was put at, `n` |
| `scroll`, `hscroll` | `delta` |
| `type` | `text`, cut to 200 characters |
| `macro` | the start of a macro a Rebind Link plays on its own clock |

Every `out` line has `cursor` and `wcursor`, and none has `dev`.

- `out` lines keep Rebind's output apart from yours. `down`, `up`, `move`,
  `scroll` and the `events` count hold your input only.
- An `out` line takes screenshots, crops, `px` and `px_after` as your input of
  the same kind does. A `crop` or `frame` line then points at its `seq`.
- Rebind's own press of the stop key ends nothing.
- A script's release of every key or button is an `up` line for each one
  Rebind held.
- Joypad output is not logged.
- With a Rebind Link every move is relative, so there are `move` lines and no
  `move_to`. A click's crop is taken where the pointer is 30 ms after the move.

### frame lines

| field | meaning |
| --- | --- |
| `file` | the display image |
| `dup` | true when the pixels match an earlier file |
| `cause` | why it was taken; see the table below |
| `input` | the `seq` of the press, release, action key or burst's first input it was taken for. Absent for `start`, `settle`, `window` and `timer`, and when mouse movement started the burst. |
| `shot_t` | when its pixels were grabbed (the `<t>` in the file name) |
| `display` | the display it shows, with its `scale` |
| `width`, `height` | image size; the long edge is at most `frame_edge` |
| `cursor` | the cursor when the pixels were grabbed |
| `ms` | how long the capture took |
| `win` | the active window's image. Absent when the display image already holds the window at the same scale. |
| `win_dup` | true when the window pixels match an earlier file |
| `win_rect` | the window's screen rectangle, present even without `win` |
| `win_width`, `win_height` | the window image's pixel size, only with `win` |
| `win_scale` | the window image's pixels per screen unit when it is not scaled down (format 3, only with `win`) |
| `win_error` | why the window image failed; the display image is kept |

Screenshots follow what you do, not a clock. `cause` says why one was taken:

| cause | when |
|---|---|
| `start` | when the session starts |
| `click` | at once, on a mouse button press |
| `release` | at once, on a mouse button release |
| `key` | at once, on Enter, Escape, Tab, or a key pressed while Ctrl, Alt or Win/Cmd is held (Shift does not count) |
| `input` | at once, on the first input of a burst |
| `settle` | 400 ms after a burst ends |
| `window` | 250 ms after the active window's app, position or size changes, at most once a second |
| `timer` | `frame_ms` after the last screenshot when nothing else took one (1000 ms for this command) |

How bursts and timing work:

- A burst is a run of key and button presses, scrolls, stick or trigger
  movement, and pointer travel. Releases extend a burst but never start one.
- A burst ends 400 ms after its last input and takes a `settle` frame. A
  release with no burst open gets one too.
- `settle`, `window` and `timer` screenshots come at least 250 ms after the one
  before.
- A title change alone takes no screenshot. It is logged as a `window` line,
  and the input that caused it has its own frame.
- The first active window takes no `window` frame. The `start` frame shows it.
- Keyboard keys and controller buttons take no frame on release. Every mouse
  button release has a screenshot from after it.

### Joining lines

A `frame` line is written when its capture finishes, so inputs made during the
capture come before it in the file. Join lines on fields, not on order:

- `pre` on a `down` or `up` line, or an `out` line with that `op`, names the
  latest screenshot written before that input. It is absent before the first
  screenshot and when there are none.
- `input` on a `frame` line names the input it was taken for.
- The first `settle` frame whose `shot_t` is after an input's `t` shows what
  that input led to.
- A `frame` line's `t` is the larger of its `shot_t` and the previous line's
  `t`. Its `crop` and `px_after` lines take `t` the same way.

### Capture timing

One screenshot is taken at a time.

- **Waiting actions.** From Rebind 3.23.0, a click, release or action key that
  arrives during a capture has its display grabbed at once. Its frame, window
  image and crops are cut from that grab when its turn comes, so they show the
  screen, `cursor` and window rectangle at the moment of the action. Its
  controls are looked up then too, when no lookup is already running.
- **shot_t.** For such a frame, `shot_t` and the `<t>` in its file name are when
  the grab was asked for. That can be earlier than the end of the capture
  before it. `ms` is still how long its own capture took.
- **Shared frames.** A later click, release or action key that joins the same
  waiting frame replaces the grab with a new one. Mouse presses and releases
  made while a screenshot waits share it, up to 8, so a quick click's press and
  release can share one `click` frame.

When a session ends:

1. A click, release or action key still waiting for its screenshot is shot
   before the `end` line.
2. A screenshot being taken gets 2 seconds to land, and a waiting action's gets
   2 more, so a stop answers within about 4 seconds.
3. Past that, a `missing` line names what was lost. An action that never got
   its turn has the reason `session ended before the capture could start`.
4. Any other waiting frame (`input`, `settle`, `window`, `timer`, or a `start`
   not yet taken) is dropped with no line. Stop a session a second after the
   last action when its `px_after` matters.

### Crops and colors

- Each press and release a frame answers gets its own `crop` line.
- `region` is the 160 by 160 square around the pointer, in screen coordinates,
  cut from the display under the pointer. That can be a different display from
  the frame's.
- `px` is the hex color (`rrggbb`) under the pointer.
- `click` is the `seq` of the mouse button's `down` line for a press, or its
  `up` line for a release.
- A drag has a crop where it started and one where it ended.
- When the burst settles, a `px_after` line gives the color under each of its
  presses (up to 8) in the `settle` frame. Releases have no `px_after`, and
  presses other than clicks have no color.

### Scale and duplicates

Two fields are named `scale` and measure different things:

| Where | `scale` means |
| --- | --- |
| a `start` line's `displays`, and a `display` line | the operating system's scale factor for that display (1.5 at 150%) |
| a `frame` line's `display`, and a `crop` line | image pixels per screen unit |

Rebind uses physical pixels as screen units on Windows, so image scale is 1
there at any scale setting. On a Mac with a Retina display, both are 2.

An image whose pixels match one of the last four of its kind (display, window
or click crop) writes no file. Its line sets `dup` (or `win_dup`) to true, and
`file` (or `win`) names the earlier file with those pixels. `frames` and
`crops` count only files written.

On macOS, screenshots need [screen capture](/reference/platforms#macos-screen-capture).
Without it the session still records input and windows, and `frames_off` says
why there are no screenshots.

### Reading a session from a shell

These read a session by id, finished or still recording. `--from` takes the
`seq` after the last line you read.

```sh
# each mouse button press and release with its crop and the color under it
rebind observe events <id> --kinds crop

# the marks
rebind observe events <id> --kinds mark

# each screenshot: when it was taken, why, which file (a -patch- file is
# seen whole through rebind observe frame)
rebind observe events <id> --kinds frame

# what happened since the last line read, while it records
rebind observe events <id> --from <seq> --kinds down,up,out,mark,frame

# the words in one screenshot, and the screenshot itself
rebind observe read <id> images/000002210-frame.png --text
rebind observe frame <id> images/000002210-frame.png
```

To count over the whole log, pass a chunk to [`rebind exec`](#exec-and-repl),
which reads the same lines as tables. This one prints each key with its number
of presses and average hold time. Replace `<id>` with the session id, save it
as `hold-times.luau`, and run `rebind exec - < hold-times.luau`.

```luau
-- rebind: min_sdk=3.15.0 name=hold-times version=1.0.0 permissions=observe
local held, from = {}, 0
while true do
  local page = rb.observe.events("<id>", from)
  for _, line in page.lines do
    if line.kind == "up" and line.held then
      local key = held[line.key] or { presses = 0, ms = 0 }
      key.presses += 1
      key.ms += line.held
      held[line.key] = key
    end
  end
  if page.next == from then
    break
  end
  from = page.next
end
for name, key in held do
  print(name, key.presses, key.ms // key.presses)
end
```

## report

```
rebind report [OPTIONS]
  -m <TEXT>            what went wrong (asked for when omitted on a terminal)
  --range <RANGE>      how far back the logs go: 24h or 7d [default: 24h]
  --include-scripts    also send your script source
  --yes                send without asking (required when there is no terminal)
```

Sends a diagnostic report through the running, signed-in Rebind. The
description rules, the confirmation and what the bundle holds are in
[Send logs from the terminal](/support#from-the-terminal).

## service

```
rebind service status | start | stop | restart
```

Checks or controls the installed Rebind service through the operating system's
service manager. It does not install a missing service.

| Platform | Verbs | Service manager |
| --- | --- | --- |
| macOS | `status`, `start`, `stop`, `restart` | Your user's launchd agent. Run it without `sudo`. |
| Windows | `status`, `start` | The installed `rebind` Windows service. `stop` and `restart` are not available yet. |

- `status` reports whether Rebind's ports answer, and what the service manager
  says. It exits with status 1 when the ports do not answer.
- `start`, `stop` and `restart` act only on the installed service. They refuse
  when an environment variable points the CLI at another copy of Rebind, and
  name the variable. Unset it first.
- They also refuse when Rebind's ports are taken by a copy the service manager
  does not run. Stop that copy where it runs. A refusal changes nothing.
- `stop` does not turn off starting at login: Rebind starts again at your next
  login, or sooner with `rebind service start`.

An install set to
[start on demand](/start/install#start-rebind-only-when-you-open-it) stays
stopped until `rebind service start` or until you open the app.

## update

```
rebind update      alias: upgrade
```

Installs the latest Rebind release on Windows and macOS, the same update as the
one in Settings. Rebind checks for a newer release, verifies its installer and
starts it. The installer then closes Rebind, replaces it and this CLI, and
reopens Rebind.

- The command ends once the installer has started. Status 0 means the update
  began, not that it finished.
- When Rebind is already up to date, it says so and exits with status 0.
- It refuses when an environment variable points the CLI at another copy of
  Rebind, and names the variable.

The password prompt and installer errors appear on the computer's own screen,
not in the terminal. This matters over SSH:

- **macOS.** The password prompt opens on the Mac's screen. Nothing installs
  until someone at the Mac answers it.
- **Windows.** Rebind downloads the installer first, which can take a few
  minutes. If the installer fails, its error box opens on that PC's screen.

## whoami

```
rebind whoami      alias: w
```

Prints the signed-in account:

| Line | Shows |
| --- | --- |
| first | your `@handle` and email |
| `tier` | `free`, `pro` or `developer` |
| `mcid` | the Rebind Link connected now, as the short ID the app shows, marked `(attached)` or `(not on this account)`. With none connected, the Links on the account marked `(not attached)`, or `(none paired)`. |
| `transport` | `hardware` when a Rebind Link drives output, `software` otherwise |

## ui

```
rebind ui [--url <URL>]
```

Opens the Rebind app in its own window.

- On Windows with the default URL, it opens the installed Rebind desktop app,
  when that optional part is installed.
- Otherwise it opens the control panel as an app window in an installed
  Chrome, Edge, Brave, Vivaldi or Chromium. Without one, it opens an ordinary
  browser tab.

`--url` defaults to `http://127.0.0.1:19480`.

## Exit status

| Status | Meaning |
| --- | --- |
| `0` | Success. Also: `update` finding Rebind up to date; `Ctrl+C` or a closed output pipe in `logs` and `ps --watch`; a `run` whose job finished, or whose script's ownership changed. |
| `1` | Failure or refusal: a failed check or lint error, Rebind unreachable, a refused upload, a cancelled report, `service status` finding Rebind down, a `run` whose failed job would not stay loaded, or a Rebind restart during `run`. |
| `2` | Usage error: unknown options, `report` without `-m` or `--yes` and no terminal, `ps --watch` without a terminal or `--json`, or `run` given a `.rbp` file. |

<!-- sdk:end -->
