local U = bench_util
-- two facts from two Wikipedia articles and a sum on them: the years two
-- bridges opened, and how far apart they were, in a plain text file
bench_task({
  id = "osw-two-facts",
  domain = "workflow",
  apps = { "Brave Browser", "TextEdit" },
  budget = U.TWO,
  goal = "find out from Wikipedia how many years apart the Brooklyn Bridge and the Golden Gate Bridge opened, and save just that number in a plain text file named gap.txt in the RebindBench/osw-two-facts folder in my home folder",
  reference = {
    {
      app = "Brave Browser",
      steps = {
        { "new" },
        { "keys", "LMeta+L" },
        { "paste", "https://en.wikipedia.org/wiki/Brooklyn_Bridge" },
        { "keys", "Enter", "over" },
        { "expect", "1883", timeout = 20000 },
        { "keys", "LMeta+L" },
        { "paste", "https://en.wikipedia.org/wiki/Golden_Gate_Bridge" },
        { "keys", "Enter", "over" },
        { "expect", "1937", timeout = 20000 },
      },
    },
    {
      app = "TextEdit",
      steps = {
        { "new" },
        { "keys", "LShift+LMeta+T" },
        -- 1937 - 1883
        { "type", "54" },
        { "keys", "LMeta+S" },
        { "expect", "Save As" },
        { "paste", "gap" },
        -- the panel opens where the last save went: go to the folder
        { "keys", "LShift+LMeta+G" },
        { "paste", BENCH_DIR .. "/osw-two-facts" },
        { "keys", "Enter" },
        { "keys", "Enter" },
        { "absent", "Save As" },
      },
    },
  },
  check = function(t)
    -- TextEdit doubles an extension typed in its save panel
    local path = t.dir .. "/gap.txt"
    if not U.exists(path) then
      path = path .. ".txt"
    end
    if not U.exists(path) then
      return false, "no gap.txt in " .. t.dir
    end
    local text = string.gsub(U.text(path), "%s", "")
    return text == "54", "gap.txt does not hold 54 alone: " .. string.sub(text, 1, 40)
  end,
})
