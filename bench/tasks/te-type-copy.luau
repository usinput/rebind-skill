local U = bench_util
bench_task({
  id = "te-type-copy",
  domain = "writer",
  apps = { "TextEdit" },
  budget = U.ONE,
  goal = "open a new TextEdit document, type 'meeting moved to noon', then copy all of it to the clipboard",
  reference = {
    {
      app = "TextEdit",
      steps = {
        { "new" },
        { "type", "meeting moved to noon" },
        { "keys", "LMeta+A" },
        { "keys", "LMeta+C" },
      },
    },
  },
  check = function()
    return string.find(
      string.lower(rb.clipboard.get() or ""),
      "meeting moved to noon",
      1,
      true
    ) ~= nil,
      "the clipboard does not hold the line"
  end,
})
