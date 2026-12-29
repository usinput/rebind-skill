local U = bench_util
-- a prepared document edited in TextEdit with Find and Replace, and kept
-- under a new name: the original must stay as it was
local ORIGINAL = "Release notes\nThe draft is ready for review.\nSend the draft to Sam.\n"
bench_task({
  id = "osw-doc-edit",
  domain = "workflow",
  apps = { "TextEdit" },
  budget = U.TWO,
  goal = "in notes.txt in the RebindBench/osw-doc-edit folder in my home folder, change every \"draft\" to \"final\" and add a last line \"Approved by Sam\", but keep notes.txt as it is: save the edited copy as notes-final.txt in the same folder",
  setup = function(t)
    local _, code = U.sh(`printf %s {U.q(ORIGINAL)} > {U.q(t.dir .. "/notes.txt")}`)
    if code ~= 0 then
      error("could not write notes.txt")
    end
  end,
  reference = {
    {
      app = "TextEdit",
      ai = true,
      steps = {
        { "open", BENCH_DIR .. "/osw-doc-edit/notes.txt" },
        -- saved under the new name first: the original is never saved over
        { "menu", "Save As…" },
        { "expect", "Save As" },
        { "paste", "notes-final" },
        { "keys", "Enter" },
        { "absent", "Save As" },
        { "keys", "LAlt+LMeta+F" },
        { "type", "final" },
        { "keys", "LShift+Tab" },
        { "type", "draft" },
        { "click", "All" },
        { "keys", "Escape" },
        { "keys", "LMeta+Down" },
        { "type", "Approved by Sam" },
        { "verify", "the text says the final is ready for review and ends with Approved by Sam" },
        { "keys", "LMeta+S" },
      },
    },
  },
  check = function(t)
    local first = U.sh(`cat {U.q(t.dir .. "/notes.txt")}`)
    if string.gsub(first, "%s+$", "") ~= string.gsub(ORIGINAL, "%s+$", "") then
      return false, "notes.txt changed: " .. string.sub(first, 1, 60)
    end
    local path = t.dir .. "/notes-final.txt"
    if not U.exists(path) then
      path = path .. ".txt"
    end
    if not U.exists(path) then
      return false, "no notes-final.txt in " .. t.dir
    end
    if string.find(U.sh(`head -c 5 {U.q(path)}`), "{\\rtf", 1, true) then
      return false, "notes-final.txt is rich text, not plain text"
    end
    local text = U.text(path)
    return string.find(text, "draft", 1, true) == nil
        and string.find(text, "the final is ready", 1, true) ~= nil
        and string.find(text, "send the final to sam", 1, true) ~= nil
        and string.find(text, "approved by sam%s*$") ~= nil,
      "notes-final.txt is not the edited copy: " .. string.sub(text, 1, 100)
  end,
})
