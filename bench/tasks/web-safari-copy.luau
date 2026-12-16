local U = bench_util
bench_task({
  id = "web-safari-copy",
  domain = "browser",
  apps = { "Safari" },
  budget = U.ONE,
  goal = "copy the text of the example.com page in Safari to the clipboard",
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
  },
  check = function()
    local clip = string.lower(rb.clipboard.get() or "")
    return #clip > 100 and string.find(clip, "domain", 1, true) ~= nil,
      "the clipboard does not hold the page"
  end,
})
