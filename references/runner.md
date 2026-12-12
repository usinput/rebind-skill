# The runner

## Steps: drive

`drive`, which `accomplish` sends steps through, can also carry out steps
on its own and come back with what happened. You choose every step;
nothing is asked of a model:

```sh
rebind x - < <this skill's folder>/drive.luau
rebind x 'return drive({ app = "TextEdit", record = 600, steps = { {"new"}, {"type", "hello world"}, {"expect", "hello world"}, {"close"} } })'
```

It takes the steps in SKILL.md's table, with these details:

- `{"use"}`, when no window of the app is in front, takes its first window
  that is no small panel.
- `{"expect", "text", case = true}` matters where an app may capitalise or
  correct what is typed.
- `{"click", "Name"}` on a name of six letters or more takes a word up to
  two letters apart, as a misread: only when exactly one word on screen is
  that near, neither it nor the name is a risky one (Delete, Send and the
  like), and the log says a near match was used.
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

- a `STATE` block after every step: the app and window in front, each window
  of the app (`TARGET`, `developer` or `new`; a title only for the target
  and the windows the run opened, any other window by its process and
  size), the controls of the window being worked in, the pointer and the
  color under it, what was sent, and how many times the step looked at the
  controls and read the window's text. The window's text is printed only
  for a step that failed, up to 1,500 characters: to see what a type step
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

## Menu shortcuts: known

`known({ app })`, in `remember.luau`, reads the app's menu shortcuts while
it runs, leaving out an item named by an open window's title. On macOS it
keeps the list in `~/Library/Application Support/Rebind/memory.jsonl`, or
the path in `REBIND_MEMORY` in Rebind's own environment, and prints that
list when the app is not running. After its steps, `accomplish` reads and
keeps the list of an app that has none kept, leaving out an item that
holds a word of the text the steps typed or pasted.
