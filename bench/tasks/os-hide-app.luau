local U = bench_util
bench_task({
  id = "os-hide-app",
  domain = "os",
  apps = { "TextEdit" },
  budget = U.ONE,
  goal = "hide TextEdit",
  setup = function(t)
    U.sh(`printf 'A note\n' > {U.q(t.dir .. "/note.txt")}`)
    U.open_with("TextEdit", t.dir .. "/note.txt")
  end,
  reference = {
    {
      app = "TextEdit",
      steps = { { "use", "note.txt" }, { "keys", "LMeta+H" } },
    },
  },
  check = function()
    return rb.app.is_hidden("TextEdit"), "TextEdit is not hidden"
  end,
  -- shown again before teardown looks at the screen
  after = function(t)
    pcall(rb.app.activate, "TextEdit")
    for _ = 1, 30 do
      if #U.new_windows(t.id, "TextEdit") > 0 then
        break
      end
      rb.sleep(200)
    end
  end,
})
