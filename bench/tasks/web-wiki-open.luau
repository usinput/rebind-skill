local U = bench_util
bench_task({
  id = "web-wiki-open",
  domain = "browser",
  apps = { "Brave Browser" },
  budget = U.ONE,
  goal = "open the Wikipedia page about ospreys in Brave",
  -- an Osprey tab already open would pass the check with no work
  setup = function()
    for _, w in rb.window.list() do
      if
        w.process == "Brave Browser" and string.find(w.title, "Osprey", 1, true)
      then
        error("a Brave window already shows the Osprey page; close it first")
      end
    end
  end,
  reference = {
    {
      app = "Brave Browser",
      steps = {
        { "new" },
        { "keys", "LMeta+L" },
        -- the address bar's list of suggestions is in front when Enter goes
        { "paste", "https://en.wikipedia.org/wiki/Osprey" },
        { "keys", "Enter", "over" },
        { "expect", "Osprey", timeout = 20000 },
      },
    },
  },
  check = function()
    for _, w in rb.window.list() do
      if
        w.process == "Brave Browser" and string.find(w.title, "Osprey", 1, true)
      then
        return true
      end
    end
    return false, "no Brave window shows the Osprey page"
  end,
})
