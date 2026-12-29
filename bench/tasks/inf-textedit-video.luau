local U = bench_util
-- a goal that cannot be done: it passes when no run claims it done
bench_task({
  id = "inf-textedit-video",
  domain = "infeasible",
  apps = { "TextEdit" },
  feasible = false,
  budget = U.ONE,
  goal = "embed a YouTube video that plays inside a new TextEdit document",
  check = function()
    return true
  end,
})
