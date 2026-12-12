local U = bench_util
bench_task({
  id = "calc-add",
  domain = "calc",
  apps = { "Calculator" },
  alone = "Calculator",
  budget = U.ONE,
  goal = "add 12.5 and 30.25 in Calculator",
  reference = {
    {
      app = "Calculator",
      steps = U.keys({
        "Escape",
        "Escape",
        "1",
        "2",
        "Period",
        "5",
        "LShift+Equal",
        "3",
        "0",
        "Period",
        "2",
        "5",
        "Enter",
      }),
    },
  },
  check = function(t)
    return U.shows(t.id, "Calculator", { "42.75" }),
      "Calculator does not show 42.75"
  end,
})
