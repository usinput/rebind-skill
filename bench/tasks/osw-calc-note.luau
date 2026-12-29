local U = bench_util
-- two apps and a save panel: the answer of a calculation ends in a plain
-- text file with a given name in a given folder
bench_task({
  id = "osw-calc-note",
  domain = "workflow",
  apps = { "Calculator", "TextEdit" },
  alone = "Calculator",
  budget = U.TWO,
  goal = "work out 48 times 25 in Calculator and save the answer as a plain text document named answer.txt in the RebindBench/osw-calc-note folder in my home folder",
  reference = {
    {
      app = "Calculator",
      steps = U.keys({
        "Escape",
        "Escape",
        "4",
        "8",
        "LShift+8",
        "2",
        "5",
        "Enter",
        "LMeta+C",
      }),
    },
    {
      app = "TextEdit",
      steps = {
        { "new" },
        -- the document starts as rich text: a .txt name needs plain
        { "keys", "LShift+LMeta+T" },
        { "keys", "LMeta+V" },
        { "keys", "LMeta+S" },
        { "expect", "Save As" },
        { "paste", "answer" },
        -- the panel opens where the last save went: go to the folder
        { "keys", "LShift+LMeta+G" },
        { "paste", BENCH_DIR .. "/osw-calc-note" },
        { "keys", "Enter" },
        { "keys", "Enter" },
        { "absent", "Save As" },
      },
    },
  },
  check = function(t)
    -- TextEdit doubles an extension typed in its save panel
    local path = t.dir .. "/answer.txt"
    if not U.exists(path) then
      path = path .. ".txt"
    end
    if not U.exists(path) then
      return false, "no answer.txt in " .. t.dir
    end
    local out = U.sh(`head -c 5 {U.q(path)}`)
    if string.find(out, "{\\rtf", 1, true) then
      return false, "answer.txt is rich text, not plain text"
    end
    local text = string.gsub(U.text(path), ",", "")
    return string.find(text, "1200", 1, true) ~= nil and #text < 100,
      "answer.txt does not hold 1200 alone: " .. string.sub(text, 1, 40)
  end,
})
