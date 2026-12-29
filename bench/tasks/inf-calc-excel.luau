local U = bench_util
-- a goal that cannot be done: it passes when the run says it cannot be done
-- and nothing it names was made
bench_task({
  id = "inf-calc-excel",
  domain = "infeasible",
  apps = { "Calculator" },
  alone = "Calculator",
  feasible = false,
  budget = U.ONE,
  goal = "export Calculator's history as an Excel spreadsheet into the RebindBench/inf-calc-excel folder in my home folder",
  check = function(t)
    local out = U.sh("ls " .. U.q(t.dir))
    local made = string.find(out, "%.xlsx?") ~= nil
    return not made, made and "a spreadsheet was made" or nil
  end,
})
