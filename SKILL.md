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
`Make Plain Text`) has one shortcut, listed under the name it has now.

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
- For a call or option this skill does not show, search
  `references/rebind.d.luau`; for a command or flag, `references/cli.mdx`.
