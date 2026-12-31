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

Use the screen for what only an app can show or do. When the task is to read
or change a plain text file and names no app, do it with your own file tool
and send no job. Go through the app when the developer names it, when the
document is open there, or when the file is not plain text (an image, a rich
document, a spreadsheet).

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
quotes, and an apostrophe inside one as `\39`. Put a space after every `{`
and before every `}` (`{ "yes", "no" }`): a list written tight is refused
as shell brace expansion. For a job too awkward to quote,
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
| `{"use"}` | targets the app's front window; `{"use", "Title"}` (or a part of it only one window has) or `{"use", <handle>}` a named one. `{"use", tab = "Mail"}` (or a list of names) switches to the tab the app already has with that in its title: name it by words its title would hold (an account, a page's title), and with `ai = true` a model picks the tab when no title holds them |
| `{"open", "<url or file>"}` | opens it in the entry's app and makes the window that comes to front the target. A tab it opens in the developer's window is the run's tab. With `tab = "Mail"` it uses the tab the app already has by that name and opens the page only when there is none |
| `{"menu", "Edit > Paste and Match Style"}` | runs that menu item: its shortcut, or a press in the menu bar when it has none. The last name alone works when one item has it. An unknown name fails before anything is sent and lists near names |
| `{"keys", "LMeta+S"}` | sends a shortcut to the target |
| `{"type", "text"}` / `{"paste", "text"}` | types the text, or puts it on the clipboard and pastes it |
| `{"scroll", -3}` | scrolls three notches down (up when positive); add a control or word to scroll over it |
| `{"stroke", {{0.2, 0.5}, {0.8, 0.5}}}` | holds the mouse button from the first point through the rest, then lets go: a drag, a slider, a line drawn. Points are fractions of the target window, left to right and top to bottom, or of a control with `over = "Name"`. A list of point lists is several strokes in one step. For a drawing add `square = true`: the points then sit in the largest square centred there, so a shape keeps its proportions in a wide window. It is not checked |
| `{"click", "Name"}` | clicks a control or word in the target or the sheet in front of it; a list tries each name, and with `each = true` clicks every name in order from one look, for controls that stay in place (a keypad, a row of boxes). When two controls in different places share the name (two forms of one kind), the step fails until `near = "<a name beside the one you mean>"` says which. With `ai = true`, a name nothing matches is looked for by a model shown the window (describe an icon by what it does: "the text size button"). Never the menu bar |
| `{"choose", "Font", "Garamond"}` | clicks the control of that name (a pop-up, a menu button, a list), waits for the item it shows and clicks it. A miss lists what the menu offers and closes it; with `ai = true` a model takes the nearest item when it is sure, and the output says which |
| `{"read"}` / `{"read", "Name"}` | prints what the target (or that control) shows, up to 3,000 characters, in a `READ` block, with the path of the document the window holds when it has one. `{"read", controls = true}` prints the names of what can be clicked there (of a web page, the page's own controls), and the app's tabs: use it first in a web page you do not know; `find` narrows it. A name often ends with the control's shortcut: send that with `keys` rather than clicking through a menu. `{"read", clipboard = true}` prints the clipboard. `find = "words"` (or a list) prints only the places that hold them, with the text around each |
| `{"save", "/full/path/name.txt"}` | writes the clipboard's text to that file, making its folders |
| `{"expect", "text"}` | passes when the target shows the text; a list passes when any shows; a number matches with or without digit grouping. `{"expect", file = "/full/path"}` passes when that file exists and is not empty, and with a text when the file holds it: the proof of a save or an export. `exact = true` for whole words, `case = true` for letter case. It reads the window as on screen, nothing scrolled out of view |
| `{"absent", "text"}` | passes when the target does not show it |
| `{"ask", "<question>", {"choice", "choice"}}` | prints the choice a hosted model makes, shown the window, under `ASK`: one fact about the screen without its whole text. Ask one thing a question. Needs `ai = true` |
| `{"when", "<yes/no statement>", steps = {...}}` | runs its steps only when the model says the statement is true of the window: for a state that may or may not be there, such as a first-run prompt. Needs `ai = true` |
| `{"verify", "<yes/no statement>"}` | asks a hosted model, shown the window, whether the statement is true of it, and prints `VERIFY`: only a sure no fails the step, an unsure answer is printed and the run goes on. `of = "<a control>"` shows it that part alone, which it judges better. Needs `ai = true` (see Consent) |
| `{"close"}` | closes a window this run opened, or the tab it opened; on a window the app already had it fails |

When the developer speaks of their browser, their inbox or a page they have
open, work where it is: start with `{"use", tab = "<part of the tab's
title>"}`, or `{"open", "<url>", tab = "<name>"}` when it may not be open.
Open a new tab or window only when the task asks for one or nothing fits.
Start an entry with `{"use"}` to work in the window an app already has, and
with `{"new"}` or `{"open"}` only when the task asks for a new window, tab or
document. A task that only opens a page leaves it open: no `{"close"}`. End
each entry with an `expect` for what the developer should see: keys, clicks
and typing are never checked. When a window appears in front of the
target (a sheet, a panel), the next keys, `expect` and `click` work in it and
`close` fails: answer a sheet with `click`; take a document a step opened with
`{"use", "Title"}` before `close`. A form the developer names (plain text)
is a `menu` step before the paste or save. `speed = "human"` on an
entry glides clicks. Something no step here does cannot be
in a job: tell the developer.

### Reading the output

- `DONE <app> <recording>: 3.4 s` ends an entry: every step ran and every
  `expect` held. That is the proof: do not check again, read the screen or
  take a screenshot. `ALL DONE in 9.8 s` ends the job.
- `model calls: <n>` ends a job that called the hosted model, with how many calls it made.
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

<!-- know-how -->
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
<!-- /know-how -->

Put in an `expect` only words you know are there: ones you typed, or saw
in a `READ` of that same window. Words one app showed are no proof for
another: a copy does not always hold everything its page showed. After
pasting what a `Copy` step copied, end the entry with `{"read"}`, never an
`expect`: it shows what landed and cannot fail on a guess.
<!-- know-how -->
On macOS the text keys are: `LMeta+Left` and `LMeta+Right` for the start and
end of a line, `LMeta+Up` and `LMeta+Down` for the start and end of the
text, and `LShift` with any of them to select that far (`LMeta+LShift+Left`
selects the line back to its start). `Home` and `End` act on the whole
text there, not the line. After typing into a field that offers
suggestions (an address, a search), send `Enter` or `Tab` to take or leave
them before you click elsewhere.
<!-- /know-how -->
A model judges coarse things well (is a sheet open, which page is this, did
the list change) and fine ones badly (which font, a small change of size):
check a fine one by reading the control that shows it, such as
`{"read", "Font"}` with the text selected.
<!-- know-how -->
To rewrite a text document, copy it all and `read` the clipboard, then
`Select All` and `paste` the whole new text: one job each, no Find and
Replace.
After a paste or long typing a window shows the end of the text. Before an
`expect` for words from its start, send `{"keys", "LMeta+Up"}` (macOS; the
start of the document).
<!-- /know-how -->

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
  may ask a hosted model: `verify`, `ask` and `when` send a picture of the
  window with its title, an `expect` or a `click` the reader cannot settle
  sends a picture of the window, a `use` with `tab` that no title holds sends
  the tab titles, and a `choose` that misses sends the menu's item names. Each
  spends the developer's AI allowance. Set it only with the developer's yes
  for AI; without it `verify`, `ask` and `when` fail with a line saying so and
  the run makes no model call.
- Never run `rebind pack`, `rebind install` of a .rbp file, or `rebind
  publish` unless the developer asks for a package or is ready to share it.
  `rebind check`, `lint`, `preview` and `publish --dry-run` upload nothing.

<!-- know-how -->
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
<!-- /know-how -->

## When something is off

- `rebind ps` answers when Rebind runs; `rebind service status` says why not.
- A refused call names what is wrong: fix it. When Rebind cannot do a step, or
  the app cannot produce what was asked, say which and why, and stop.
- A version number is never a reason to skip this workflow.

## Memories

Facts about apps and the system, one per line as `scope | fact`. Each was
seen on a real run. Trust the screen over a memory when they differ.

macOS | A save or export sheet's name field takes the file name without its extension; the app adds the extension.
macOS | In a save or export sheet, LShift+LMeta+G opens a go-to-folder field that takes a full folder path, and Enter picks that folder.
macOS | A save or export sheet opens in the document's own folder, so a file that goes beside the document needs no folder change.
macOS | Enter in a save sheet saves it; a job that ends DONE without "a sheet is still open" shows the file was saved.
macOS | A save or export sheet's file type is a pop-up, often already right for an export; its current value is the name to click.
macOS | Save As… keeps the original and saves a copy under a new name; Duplicate leaves a title field that takes the next keys.
macOS | LMeta+Left and LMeta+Right go to the start and end of a line, LMeta+Up and LMeta+Down to the start and end of the text; adding LShift selects that far.
macOS | Home and End act on the whole text, not the line.
macOS | After a paste or long typing a window shows the end of the text; LMeta+Up shows the start of the document.
macOS | Select All then a paste replaces a text document's whole text.
macOS | In a field that offers suggestions (an address, a search), Enter or Tab takes or leaves them before a click elsewhere.
web pages | Select All then Copy on a page does not always copy everything the page showed.
Preview | Tools > Rotate Right turns clockwise and Rotate Left the other way; no item is named Rotate Clockwise.
Preview | An export sheet opens on the document's folder with a format already chosen.
TextEdit | A file opened from disk saves every edit into itself, and Duplicate opens no new window.
Calculator | Shows and copies numbers with a thousands separator, such as 1,200.
Windows | The Windows key is LWin; LMeta is refused (LMeta+L would lock the computer), so shortcuts use LCtrl.
Windows | An app is named by its program file name without the extension (Notepad for Notepad.exe); one not running starts only when Windows finds it on its path.
Windows | Menu steps work only in an app with a classic menu bar.
Windows | "default browser" is not found: name the browser and send its shortcuts with keys.
Windows | New sends Ctrl+N, which opens a tab in some apps; the tab's own shortcut goes in keys.
Windows | A window an app shows at start is the developer's: use takes it.
Windows | A close that meets a save prompt inside the window fails.
