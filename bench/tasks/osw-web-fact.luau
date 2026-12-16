local U = bench_util
-- the answer is on a page and must be read off the screen: a year on the
-- Eiffel Tower's Wikipedia article, saved alone in a file
bench_task({
  id = "osw-web-fact",
  domain = "workflow",
  apps = { "Brave Browser", "TextEdit" },
  budget = U.TWO,
  goal = "find out from Wikipedia's article on the Eiffel Tower in which year its construction started, and save just that year in a plain text file named year.txt in the RebindBench/osw-web-fact folder in my home folder",
  reference = {
    {
      app = "Brave Browser",
      steps = {
        { "new" },
        { "keys", "LMeta+L" },
        { "paste", "https://en.wikipedia.org/wiki/Eiffel_Tower" },
        { "keys", "Enter", "over" },
        { "expect", "1887", timeout = 20000 },
      },
    },
    {
      app = "TextEdit",
      steps = {
        { "new" },
        { "keys", "LShift+LMeta+T" },
        { "type", "1887" },
        { "keys", "LMeta+S" },
        { "expect", "Save As" },
        { "paste", "year" },
        -- the panel opens where the last save went: go to the folder
        { "keys", "LShift+LMeta+G" },
        { "paste", BENCH_DIR .. "/osw-web-fact" },
        { "keys", "Enter" },
        { "keys", "Enter" },
        { "absent", "Save As" },
      },
    },
  },
  check = function(t)
    -- TextEdit doubles an extension typed in its save panel
    local path = t.dir .. "/year.txt"
    if not U.exists(path) then
      path = path .. ".txt"
    end
    if not U.exists(path) then
      return false, "no year.txt in " .. t.dir
    end
    local text = U.text(path)
    return string.find(text, "1887", 1, true) ~= nil
        and string.find(text, "1889", 1, true) == nil
        and #text < 60,
      "year.txt does not hold the start year alone: " .. string.sub(text, 1, 40)
  end,
})
