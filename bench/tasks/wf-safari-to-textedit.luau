local U = bench_util
bench_task({
  id = "wf-safari-to-textedit",
  domain = "workflow",
  apps = { "Safari", "TextEdit" },
  budget = U.TWO,
  goal = "copy the text of the example.com page in Safari into a new TextEdit document",
  reference = {
    {
      app = "Safari",
      steps = {
        { "new" },
        { "keys", "LMeta+L" },
        -- the address bar's list of suggestions is in front when Enter goes
        { "paste", "https://example.com" },
        { "keys", "Enter", "over" },
        { "expect", "documentation examples", timeout = 20000 },
        { "keys", "LMeta+A" },
        { "keys", "LMeta+C" },
      },
    },
    { app = "TextEdit", steps = { { "new" }, { "keys", "LMeta+V" } } },
  },
  check = function(t)
    return U.shows(t.id, "TextEdit", { "domain" }),
      "no new TextEdit window shows the page"
  end,
})
