---
name: rebind
description: "Uses Rebind through the rebind command to do tasks on this computer, record what the user does, test software on screen, and write Rebind scripts and packages. Use whenever the user mentions Rebind; asks you to do something in an app or on their desktop (computer use: keys, clicks, typing, reading the screen, windows, controls, opening or quitting apps); asks you to watch, record or learn from them doing something; or asks for help writing a script, macro, hotkey, remap or package for their computer."
---

# Rebind

Rebind runs Luau on this computer with real keyboard and mouse output, screen
reading, window and app control, and recording, through the `rebind` command.
This skill serves a developer doing one of three jobs:

1. Doing a task on screen, or testing their own software there: below. It
   needs nothing but this file.
2. Writing a script for their own desktop: `references/scripts.md`.
3. Writing a script for the Rebind marketplace: `references/scripts.md`.

Open `references/sdk.md` (every `rb` call and `rebind` command) only to write
a script, jobs 2 and 3. Recordings are in `references/recordings.md`, the
runner's details in `references/runner.md`.

## Job 1: a task on screen

Do the task with one `rebind run`:

```sh
rebind run /full/path/to/this/skill/task.luau --with job.luau='return {
  { app = "default browser", goal = "<the task in the developer\39s words>", steps = {
    { "open", "https://en.wikipedia.org/wiki/Kestrel" },
    { "expect", "Kestrel" },
    { "menu", "Select All" }, { "menu", "Copy" }, { "close" } } },
  { app = "TextEdit", goal = "<the same task>", steps = {
    { "new" }, { "menu", "Paste and Match Style" },
    { "read" } } },
}'
```

The job is Luau in single shell quotes: write every string with double
quotes, and an apostrophe inside one as `\39`. For a job too awkward to quote,
write `job.luau` beside `task.luau` with your file tool, then run
`rebind run /full/path/to/this/skill/task.luau`. Send each command alone, never chained, with
paths in full: a permission rule matches one plain command.

Each entry is one app: its name, or `"default browser"` for the developer's.
When the developer has agreed to Rebind's AI, put `ai = true` in the list
beside the entries: an `expect` the screen reader misses is then checked by
a model shown the window, which saves a failed run.
Put the whole task in one job: every app and every step, in order. The only
commands you run are `rebind` ones: no `mkdir`, `ls` or other shell command.
Your file tool makes the folders of a file it writes; never write a
placeholder file.

### Steps

| Step | What it does |
|---|---|
| `{"new"}` | opens a new window and makes it the target; in an app that opens none (one window only) it works in the window the app has. `{"new", menu = "New Tab"}` or `{"new", keys = "LMeta+T"}` opens a tab when the app has a window open. A shortcut that opens neither fails the step |
| `{"use"}` | targets the app's front window; `{"use", "Title"}` (or a part of it only one window has) or `{"use", <handle>}` a named one |
| `{"open", "<url or file>"}` | opens it in the entry's app and makes the window that comes to front the target. A tab it opens in the developer's window is the run's tab |
| `{"menu", "Edit > Paste and Match Style"}` | runs that menu item: its shortcut, or a press in the menu bar when it has none. The last name alone works when one item has it. An unknown name fails before anything is sent and lists near names |
| `{"keys", "LMeta+S"}` | sends a shortcut to the target |
| `{"type", "text"}` / `{"paste", "text"}` | types the text, or puts it on the clipboard and pastes it |
| `{"scroll", -3}` | scrolls three notches down (up when positive); add a control or word to scroll over it |
| `{"click", "Name"}` | clicks a control or word in the target or the sheet in front of it; a list tries each name, and with `each = true` clicks every name in order from one look, for controls that stay in place (a keypad, a row of boxes). Never the menu bar |
| `{"read"}` / `{"read", "Name"}` | prints what the target (or that control) shows, up to 3,000 characters, in a `READ` block, with the path of the document the window holds when it has one. `{"read", clipboard = true}` prints the clipboard. `find = "words"` (or a list) prints only the places that hold them, with the text around each |
| `{"save", "/full/path/name.txt"}` | writes the clipboard's text to that file, making its folders |
| `{"expect", "text"}` | passes when the target shows the text; a list passes when any shows; a number matches with or without digit grouping. `{"expect", file = "/full/path"}` passes when that file exists, and with a text when the file holds it: the proof of a save or an export. `exact = true` for whole words, `case = true` for letter case. It reads the window as on screen, nothing scrolled out of view |
| `{"absent", "text"}` | passes when the target does not show it |
| `{"verify", "<yes/no statement>"}` | asks a hosted model, shown the window and its text, whether the statement is true of it. Needs `ai = true` (see Consent) |
| `{"close"}` | closes a window this run opened, or the tab it opened; on a window the app already had it fails |

Start an entry with `{"use"}` to work in the window an app already has, and
with `{"new"}` or `{"open"}` only when the task asks for a new window, tab or
document. A task that only opens a page leaves it open: no `{"close"}`. End
each entry with an `expect` for what the developer should see: keys, clicks
and typing are never checked. When a window appears in front of the
target (a sheet, a panel), the next keys, `expect` and `click` work in it and
`close` fails: answer a sheet with `click`; take a document a step opened with
`{"use", "Title"}` before `close`. A form the developer names (plain text)
is a `menu` step before the paste or save. `speed = "human"` on an
entry glides clicks. A step with no name here (a drag) cannot be
in a job: tell the developer.

### Reading the output

- `DONE <app> <recording>: 3.4 s` ends an entry: every step ran and every
  `expect` held. That is the proof: do not check again, read the screen or
  take a screenshot. `ALL DONE in 9.8 s` ends the job.
- `READ <n>:` blocks hold what `read` steps printed, in step order.
- `FAIL <app> step <k> <kind>: <reason>` stops the job. Above it are the
  front app and window, the controls of the window or sheet in front, the
  window's text when the step read it, and after a failed `keys`, `menu` or
  `new` the app's stored shortcuts.
- `SHEET still open in <app>` follows a failure that left a sheet up in a
  window the app already had: go on in it with a job that starts `{"use"}`.
- `KEPT "<title>" handle <n>: continue with { "use", <n> } ...` follows a
  failed `expect`, `absent`, `verify`, `read` or `click` in a window this run
  opened, and leaves it open. Send the fixed entry with `{"use", <n>}` first
  and only the steps after step `<k>`. Another failure closes what the run opened.
- Fix the failed step and run again: entries that ended `DONE` are skipped
  for 15 minutes, and without a `KEPT` line the failed entry starts over. A job runs once per write of `job.luau`, and
  `--with` writes it each time.

A sheet a job left open (`DONE ... a sheet is still open`) is the next
job's to work in: start that entry with `{"use"}`.

On macOS, a save or export sheet takes these steps in the same entry as the
step that opens it: `{"type", "<file name without its extension>"}` (the app adds the extension), then `{"keys", "LShift+LMeta+G"}`,
`{"paste", "<full folder path>"}`, `{"keys", "Enter"}` to pick the folder, then
`{"keys", "Enter"}` to save, then `{"expect", file = "<the full path of the
new file>"}` when you know that path. When you do not (an export beside a
document whose folder you were not told), end at that `Enter`: `DONE` with no
`a sheet is still open` is the proof that it was saved, so do not search for
the file. To keep the original and save a copy under a
new name, use the menu item `Save As…` first and edit after it, not
`Duplicate`, whose title field takes the next keys. The
sheet opens in the document's own folder: skip the folder steps when the
file goes beside the document. The file
type is a pop-up in the sheet, often already right for an export: change it
with `{"click", "<its current value>"}` then `{"click", "<the type>"}`, in a
second job once a `{"read"}` has shown that value. End the first job with the
`{"read"}` when you do not know what the sheet holds.

Put in an `expect` only words you know are there: ones you typed, or saw
in a `READ` of that same window. Words one app showed are no proof for
another: a copy does not always hold everything its page showed. After
pasting what a `Copy` step copied, end the entry with `{"read"}`, never an
`expect`: it shows what landed and cannot fail on a guess.
After a paste or long typing a window shows the end of the text. Before an
`expect` for words from its start, send `{"keys", "LMeta+Up"}` (macOS; the
start of the document).

To find a fact in a long page or document, copy it all and read only the
places that matter: `{"menu", "Select All"}, {"menu", "Copy"},
{"read", clipboard = true, find = "<a word near the fact>"}`.

A task that needs a fact from the screen takes two calls: `read` it in the
first, act on it in the second. Look nothing up outside Rebind. To put copied text into a file the
developer names, copy it and `save` it in the same job; do not open an
editor for that unless the developer asks for one. A short value you have
read (a number, a name) goes into a file with your own file tool.

After the last `DONE` and any step this file names after it, answer in one
sentence. Apart from consent and the recording notice, write no text before a
tool call.

### Consent

- Before the first task that sends any input, say what you will do and for how
  long, and wait for the developer's yes in their own words; a shorthand
  command is not that yes. Input is keys, clicks, a scroll, a mouse move, and
  bringing a window forward or moving it.
- A recording keeps every key the developer presses, passwords included, the
  titles and control names of windows in front, and screenshots of the
  screen. It stays on this computer; reading it brings those into your
  context. A `task.luau` run starts one that ends with it, or joins the one
  running and leaves it running: say so.
- With `ai = true` (in the list beside the entries, or on an entry) a run
  may ask a hosted model: a `verify` step sends a picture of the window with its text, title and
  control names, and an `expect` the reader misses sends a picture of the
  window. Each spends the developer's AI allowance. Set it only with the
  developer's yes for AI; without it `verify` fails with `verify needs ai =
  true` and the run makes no model call.
- Never run `rebind pack`, `rebind install` of a .rbp file, or `rebind
  publish` unless the developer asks for a package or is ready to share it.
  `rebind check`, `lint`, `preview` and `publish --dry-run` upload nothing.

### On Windows

The same call runs on Windows, with these differences:

- Write `LCtrl` for `LMeta`: the runner refuses `LMeta` there (the Windows
  key, so `LMeta+L` would lock the computer). `LWin` is the Windows key.
- `app` is the program's file name, `Notepad` for `Notepad.exe`. One that is
  not running starts only when Windows finds it on its path.
- `menu` works only for an app with a classic menu bar. `"default browser"`
  is not found: name the browser, and send its shortcuts with `keys`.
- `{"new"}` sends Ctrl+N; where that opens a tab, give the shortcut:
  `{"new", keys = "LCtrl+N"}`.
- A window the app shows at start is the developer's: take it with
  `{"use"}`. A `close` that meets a save prompt inside the window fails;
  leave that document to the developer.

## When something is off

- `rebind ps` answers when Rebind runs; `rebind service status` says why not.
- A refused call names what is wrong: fix it. When Rebind cannot do a step, or
  the app cannot produce what was asked, say which and why, and stop.
- A `DONE` ending `a sheet is still open` left one up: the next run refuses
  until the developer answers it. Tell them.
- A version number is never a reason to skip this workflow.
