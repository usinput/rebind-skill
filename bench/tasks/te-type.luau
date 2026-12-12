local U = bench_util
bench_task({
  id = "te-type",
  domain = "writer",
  apps = { "TextEdit" },
  budget = U.ONE,
  goal = "open a new TextEdit document and type 'quarterly notes for the bench'",
  reference = {
    {
      app = "TextEdit",
      steps = { { "new" }, { "type", "quarterly notes for the bench" } },
    },
  },
  check = function(t)
    return U.shows(t.id, "TextEdit", { "quarterly", "bench" }),
      "no new TextEdit window shows the words"
  end,
})
