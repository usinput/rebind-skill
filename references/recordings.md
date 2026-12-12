# Recordings: record, read, look

A recording keeps every key the developer presses, passwords included, the
title and control names of every window in front, and screenshots. Ask once
per session, saying what it records and for how long; start one only after
a yes in their own words, and say each time one starts.

## Record, run, inspect

Work on screen happens under one recording: start it, run scripts and chunks
under it, read it while it records, stop it. A recording is the evidence: a
timeline you can parse and a screenshot for each step.

The recording can decide success too. It shows what the live screen cannot
show afterwards:

- what Rebind really sent: the `out` lines, in order, with the text typed and
  where each click landed;
- that nothing is left held: every `out` line with `op` `down` has a later one
  with `op` `up` for the same `key`;
- which window was in front and when: the `window` lines;
- what the screen showed after a step: the first `frame` at or after its mark.

1. Start, after the developer's yes (see Consent in SKILL.md). The recording belongs to
   the runtime behind `rebind x`, so it keeps recording between commands,
   for as long as `seconds` says, up to 14400 (4 hours), and its id prints
   at once:

   ```sh
   rebind x 'local s = rb.observe.status() if s then error("recording " .. s.id .. " is already running, started by " .. s.owner) end rec = rb.observe.start({ seconds = 600, goal = "<what this checks>" }) return rec.id'
   ```

   One recording runs at a time, and this prints the running one's id and
   who started it (`rebind-exec` is the runtime behind `rebind x`), or
   nothing:

   ```sh
   rebind x 'local s = rb.observe.status() return s and s.id, s and s.owner'
   ```

   When one is already running, read it by its id, or ask the developer
   before ending it with `rebind observe stop <id>`. An agent sent to read a
   recording gets its id and starts and stops nothing.

2. Run scripts and chunks under it. Everything Rebind sends is logged, and
   `rb.observe.mark` in a script or a chunk notes in the running recording:

   ```sh
   rebind lint test.luau
   rebind run test.luau
   rebind x 'return rb.observe.mark("mark", "about to open the dialog")'
   ```

   `rebind run` exits 0, or 1 with the `FAIL` line. A script that runs a long
   time can run in the background while you read the recording.

3. Read it by id at any time, while it records too. Several agents can read
   one recording at once, each its own range of `seq`:

   ```sh
   rebind observe events <id> --kinds out,mark,window,frame --from <seq> --to <seq>
   rebind observe read <id> <file> --text
   rebind observe frame <id> <file>
   rebind observe mark <id> --label "<note>"
   ```

   `events` prints JSON lines: `out` is what Rebind sent, `down` and `up` what
   the developer pressed, `window` the window that came to the front, `mark`
   a note, `frame` a screenshot (`file` the screen, `win` the front window:
   read `win` when a frame has one). A mark added by anything but what
   started the recording carries `by`: a script's name, `cli` for
   `rebind observe mark`, `rebind-exec` for a `rebind x` chunk. `--from`
   takes the `seq` after the last line you read, and the last line `events`
   prints has the newest `seq`. A screenshot's `shot_t` is when it was taken,
   and its line is written when the capture finishes, which can be more than
   a second later: the screenshot of a moment is the first `frame` whose
   `shot_t` is at or after that moment's `t`. `read --text` gives the words in a screenshot, one
   screen row per line, or the controls of an elements file; `frame` writes
   it as a PNG in the current folder. Join lines by their `pre`, `input` and
   `click` fields, never by position.

   `evidence("<id>")`, from `drive.luau` (see Job 1 in SKILL.md), does that join for every mark in one call: load the file with
   `rebind x - < <this skill's folder>/drive.luau`, then
   `rebind x 'return evidence()'` for the running or newest recording. For
   each mark it prints the mark and its data, the process and size of the
   window in front, what Rebind sent and what the developer pressed since
   the mark before, the pointer and the color under it, and the screenshot
   taken after the mark. The controls and the start of the screenshot's
   text are printed only for a mark `drive` made, from inside the window
   the run worked in while it was in front; for any other mark, only how
   many there were.

   A script reads the recording the same way while it runs, with
   `rb.observe.events(id, from_seq, to_seq)` (`lines` and `next`) and
   `rb.observe.read(id, file, { points = { { x = 400, y = 300 } } })`, which
   gives `words` and, for each point, `colors[n].px`.

4. Stop it when the work is done:
   `rebind x 'local s = rb.observe.stop() return s.reason, s.marks, s.frames'`.
   A recording nobody stops runs until its `seconds`, keys included. Remove
   one the developer does not want kept with
   `rebind x 'return rb.observe.delete(rec.id)'`, which removes a recording
   `rebind x` started; one a script started is removed by a script of that
   name, or in the app.

When the developer does the driving (a demonstration, or pressing a hotkey you
wrote), add `stop_key = "F9"` to the options, or another key the work does not
use, and tell them to press it when done. Read the recording while they work
and after. A long recording is a good job for subagents: give each the id, a
range of `seq`, the questions and this skill.

## Look, cheapest first

1. The app's own data, `rb.clipboard.get()`, or `rb.system.window()` for the
   front window.
2. `rb.window.list("<title>")`: each window's handle, title, process, position
   and size.
3. Text: `rb.screen.read({ window = title }):text()`,
   `rb.screen.find_text(text, { window = title })` and
   `rb.screen.wait_text(text, { window = title, timeout = ms })`. The two
   finds give `x` and `y`, or nil.
4. Named controls, Dock and taskbar icons included:
   `rb.screen.elements({ name = "Save", exact = true, hit_test = true })`.
5. The running recording: its timeline, then the text of a frame, then the
   frame as a picture.
6. One picture of the screen now, from the running recording:
   `rebind x 'return shot()'` prints the command that writes its newest
   screenshot as a PNG, such as `rebind observe frame <id> <file>`; run it,
   then read the PNG it names.

