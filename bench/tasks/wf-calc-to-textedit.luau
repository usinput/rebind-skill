local U = bench_util
-- across two apps
bench_task({
  id = "wf-calc-to-textedit",
  domain = "workflow",
  apps = { "Calculator", "TextEdit" },
  alone = "Calculator",
  budget = U.TWO,
  goal = "work out 17 times 23 in Calculator and put the answer in a new TextEdit document",
  reference = {
    {
      app = "Calculator",
      steps = U.keys({
        "Escape",
        "Escape",
        "1",
        "7",
        "LShift+8",
        "2",
        "3",
        "Enter",
        "LMeta+C",
      }),
    },
    { app = "TextEdit", steps = { { "new" }, { "keys", "LMeta+V" } } },
  },
  check = function(t)
    return U.shows(t.id, "TextEdit", { "391" }),
      "no new TextEdit window shows 391"
  end,
})
