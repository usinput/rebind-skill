local U = bench_util
bench_task({
  id = "wf-wiki-to-textedit",
  domain = "workflow",
  apps = { "Brave Browser", "TextEdit" },
  budget = U.TWO,
  goal = "copy the text of the Wikipedia page about kestrels into a new TextEdit document as plain text",
  reference = {
    {
      app = "Brave Browser",
      steps = {
        { "new" },
        { "keys", "LMeta+L" },
        -- the address bar's list of suggestions is in front when Enter goes
        { "paste", U.KESTREL },
        { "keys", "Enter", "over" },
        { "expect", "falcon", timeout = 20000 },
        { "keys", "LMeta+A" },
        { "keys", "LMeta+C" },
      },
    },
    -- plain text: a rich paste shows only the page's header on screen
    { app = "TextEdit", steps = { { "new" }, { "keys", "LAlt+LShift+LMeta+V" } } },
  },
  check = function(t)
    -- a paste leaves the view at the document's end: read from its start
    for _, w in U.new_windows(t.id, "TextEdit") do
      pcall(rb.window.activate, w.handle)
      rb.sleep(300)
      if rb.window.get_foreground() == w.handle then
        rb.hid.combo("LMeta+Up")
        rb.sleep(300)
      end
    end
    return U.shows(t.id, "TextEdit", { "kestrel", "wikipedia" }),
      "no new TextEdit window shows the page"
  end,
})
