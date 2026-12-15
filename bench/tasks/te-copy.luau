local U = bench_util
bench_task({
  id = "te-copy",
  domain = "writer",
  apps = { "TextEdit" },
  budget = U.ONE,
  goal = "copy all the text of the letter.txt that is open in TextEdit to the clipboard",
  setup = function(t)
    U.sh(
      `printf 'Dear Ada,\nThe kestrel hovers before it dives.\nYours, Rebind\n' > {U.q(
        t.dir .. "/letter.txt"
      )}`
    )
    U.open_with("TextEdit", t.dir .. "/letter.txt")
  end,
  reference = {
    {
      app = "TextEdit",
      steps = {
        { "use", "letter.txt" },
        { "keys", "LMeta+A" },
        { "keys", "LMeta+C" },
      },
    },
  },
  check = function()
    local clip = string.lower(rb.clipboard.get() or "")
    return string.find(clip, "kestrel hovers", 1, true) ~= nil and string.find(
      clip,
      "dear ada",
      1,
      true
    ) ~= nil,
      "the clipboard does not hold the letter"
  end,
})
