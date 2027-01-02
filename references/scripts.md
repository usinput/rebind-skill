# Scripts: checks, actions, jobs 2 and 3

A script you write uses `rb` calls. It uses `rb.system.exec` only for a job
no rb module does, declares `exec`, and you tell the developer which line and
why. Keys go to the app in front: confirm `rb.app.front().name` is your
target before a script sends any.

Before you write a check, a wait or a script of your own, read
the `rb` API in `references/sdk.md` from its first line to its last, once in
the session. The cheapest way to tell two states apart is usually a call you
would not think to search for. `rebind lint <file>` names an rb call that
does not exist; it does not check options.

## Check that it worked, cheapest first

A check must be false before the action and true after it. Use the first
of these that tells the two states apart:

1. A fact from one call: `rb.app.is_front(name)`, a window in
   `rb.window.list()`, a control in `rb.screen.elements()` (the Dock's and
   the taskbar's icons are controls too), `rb.clipboard.get()`, a file.
2. Words on the screen, read on this computer with no model:
   `rb.screen.wait_text(text, { timeout = ms })` looks at the whole display,
   so it works at any screen size.
3. A yes or no question to the model about one named fact, with a small
   `state`: `rb.ai.decide`. It spends the developer's AI allowance.
4. A picture of one part of the screen, with the rectangle taken from a
   control or a word you found.

Never check a fixed place on the screen or a single pixel when one of the
first three can tell the states apart: it holds on one screen and breaks on
the next.

After acting on a window, check that window by its handle in
`rb.window.list()`, never by the front window's title: a sheet or another
window with the same title can come forward, so the title holds before and
after.

## Act

For a task on screen (job 1), input goes through `accomplish`, which sends
`drive`'s steps. A raw `rebind x` chunk is never checked or marked.
The calls below are for scripts.

- Keys and text: `rb.hid.combo("LMeta+N")`, `rb.hid.type("text")`.
- Focus: `rb.window.activate(handle)` brings the window's app to the front;
  it returns without waiting, so confirm with `rb.app.front().name` or
  `rb.app.is_front(name)`. Prefer it to `rb.app.activate(name)`, which can
  reach another process that shares the app's name on macOS.
- Click a point, or the centre of a named control when one element matches
  and it is not `covered` (set only with `hit_test = true`):

```luau
rb.hid.move_to(x, y, 300)
rb.sleep(50)
rb.hid.press("Mouse1", 40)
```

- Move the pointer the way a hand does: give `rb.hid.move_to` a third
  argument, the milliseconds the move takes, and it glides there on a
  recorded speed profile. Use it for every move, 200 to 400 for most; it is
  a little slower than a jump, and the developer can follow it. A move over
  time waits, so in a bind or an `rb.on` handler it goes inside `rb.run`.

- Apps: `rb.app.activate(name)`, `rb.app.is_running(name)` and
  `rb.app.quit(name)`. Start one with `rb.system.exec_detached`: on macOS
  `("open", { args = { "-n", path } })`, on Windows the executable's path.
  Close or discard an app's open documents before you quit it.
- An app can run with no window. `rb.app.is_front` is then never true, and
  `rb.app.activate` raises windows without making one. On macOS
  `rb.system.exec_detached("open", { args = { "-a", name } })` starts the
  app or brings it forward; wait for `rb.app.is_front(name)` before any key.
- A sheet or an alert, such as a save prompt or a quit prompt, becomes the
  front window under its own title, such as `Save`, and the app ignores other
  keys until it is answered. When an action does nothing, look for one:
  `rb.system.window().title` is the front window, and
  `rb.screen.elements({ hit_test = true })` lists its buttons by name.
- To close a document without saving: in job 1, `drive`'s `close` step. In
  a script, answer the sheet that close opened, the front window, with its
  discard button (`Delete` on current macOS, `Don't Save` on older ones),
  then wait until the document's handle is gone from `rb.window.list()`.
- After each action, wait for its result (`rb.screen.wait_text`,
  `rb.window.wait_active(title, ms)`, the window's handle leaving
  `rb.window.list()`, the app's data), never a fixed guess.

## Job 2: a script for your own desktop

This script is whole. It types a line when F8 is pressed and stays loaded,
because it registers a bind:

```luau
-- rebind: min_sdk=3.24.0
rb.bind("F8", function()
  rb.hid.type("hello from rebind")
end)
```

`rebind run hotkey.luau` loads it and reloads it when you save; `Ctrl+C`
stops it. To build a package around a script:

1. `rebind init <absolute dir>` writes rebind.toml and main.luau.
2. Trigger with `rb.bind` or `rb.on("down")`. Put positions, colors and
   timings in settings at the top. List each permission it uses under
   `[runtime]`.
3. A script with a bind, an input handler, a timer, a listener or a button
   handler stays loaded. One with none ends when its work is done. To keep
   one loaded that only draws an overlay, declare `persist=true` in its
   modeline or call `rb.script.persist()`.
4. The main file can wait at its top level. A required module, a bind and an
   `rb.on` handler cannot: there, put calls that wait (`rb.sleep`,
   `rb.hid.press`, the `rb.screen` reads) inside `rb.run(function() ... end)`.
5. `rebind check <dir>` and `rebind lint <dir>` must pass.
6. Start `rebind run <dir>` in the background and read its output: it reloads
   on save. Stop a loaded script with `rebind script stop <id>` (the id is in
   `rebind ps`), not by killing the process.
   `rebind logs --script <id> --for 30` prints what it logs over the next
   30 seconds, then exits.
7. Record a run (see `recordings.md`) and check the outcome, not the
   log line: it does what was asked, stops when told, and leaves no key or
   button held. For a hotkey, ask the developer to press it during the
   recording.

For a script that reacts to the screen or repeats what the developer does,
record their demonstration first. Then give each step the first cue that
tells its states apart and that you saw do so: a fixed step; text or a named
control; `rb.ai.decide` (ask first: it spends their AI allowance); an image;
an exact pixel. Act no faster than the recording shows.

Tell the developer which key runs it. A script under `rebind run` stops when
the run ends or Rebind restarts; to keep it, see "Keep a script in Rebind".

## Keep a script in Rebind

Rebind lists, starts and auto-starts scripts from its scripts folder:

- macOS: `~/Library/Application Support/Rebind/scripts`
- Windows: `%APPDATA%\Rebind\scripts`

A test or a try-out stays in your work folder. A script or package the
developer means to keep goes in the scripts folder, where the app's Scripts
view shows it. A bare file there runs only when its modeline declares `min_sdk`.

When the developer asks for something new, read that folder's tree first,
with your own file reading. Bare `.luau` and `.lua` files are scripts, and a
folder with `rebind.toml` is a package, usually with `main.luau` as its
entry. A folder holding a `.rebind-market` file is a marketplace install and
`shared/` holds scripts other people shared: change those only when asked.

Then give the smallest answer that does the job:

1. Add to a script or package that already does related work, such as one for
   the same app. When one already does the job another way, say so and ask
   before adding a second.
2. Otherwise one new file, for a bind, a remap or a short job.
3. A package only when it needs several modules, assets, or the marketplace.

Search the folder for a key before you bind it. Scripts see input highest
`z_index` first. A bind takes its key unless `swallow = false`, and
`rb.bind.remap` always takes it, so another script on that key stops seeing
it. Pick a free key, or name the script that has it and ask.

To turn a script into a package, stop it, make a folder for it in the scripts
folder, move the script in as `main.luau`, and run `rebind init <dir>`: it
keeps `main.luau` and adds `rebind.toml`. Set `min_sdk` there to the script's
and list its permissions under `[runtime]`. The moved script starts with
Auto-start off, default settings and an empty data folder.

`rebind script start <path>`, with the path inside the scripts folder, starts
it now. It comes back after Rebind restarts only once the developer turns on
Auto-start for it in the app's Scripts view; tell them so.

## Job 3: a script for the marketplace

Do job 2 first, then:

1. Uncomment `[marketplace]` in rebind.toml and fill in `summary`,
   `category` and `media`; the first PNG in `media` is the cover. The
   scaffolded comment lists the categories, `rebind check` names a wrong
   value, `rebind publish --dry-run` names a missing summary or screenshot,
   and https://docs.rebind.gg/reference/packages has the listing rules.
2. Declare `permissions` under `[runtime]`, `[]` when none, and give a
   `permission_reasons` entry for `exec`, `net`, `screen` or
   `screen:target`, and `observe`. Buyers read these on the install screen.
3. `rebind check` and `rebind lint`, then `rebind preview` for the local
   listing page, then `rebind publish --dry-run` to see what would be sent.
4. Stop there and tell the developer. `rebind pack` and `rebind publish` wait
   for their word.
