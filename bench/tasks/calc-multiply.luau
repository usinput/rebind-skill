local U = bench_util
-- a calculator: its result is read off its window
bench_task({
  id = "calc-multiply",
  domain = "calc",
  apps = { "Calculator" },
  alone = "Calculator",
  budget = U.ONE,
  goal = "work out 1234 times 5678 in Calculator",
  reference = {
    {
      app = "Calculator",
      steps = U.keys({
        "Escape",
        "Escape",
        "1",
        "2",
        "3",
        "4",
        "LShift+8",
        "5",
        "6",
        "7",
        "8",
        "Enter",
      }),
    },
  },
  check = function(t)
    return U.shows(t.id, "Calculator", { "7006652" }),
      "Calculator does not show 7,006,652"
  end,
})
