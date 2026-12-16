local U = bench_util
-- browsers, on public pages. A reference loads the address in a new window
-- and waits for the page's words before it copies
bench_task({
  id = "web-wiki-save",
  domain = "browser",
  apps = { "Brave Browser" },
  budget = U.TWO,
  goal = "save the text of the Wikipedia page about kestrels to kestrel.txt in the RebindBench/web-wiki-save folder in my home folder",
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
        function()
          rb.sleep(700)
          local path = BENCH_DIR .. "/web-wiki-save/kestrel.txt"
          local r = rb.system.exec(`pbpaste > {U.q(path)}`)
          if r.exit ~= 0 then
            error("could not write " .. path)
          end
        end,
      },
    },
  },
  check = function(t)
    local text = U.text(t.dir .. "/kestrel.txt")
    return #text > 2000 and string.find(text, "falcon", 1, true) ~= nil,
      "no saved page in " .. t.dir .. "/kestrel.txt"
  end,
})
