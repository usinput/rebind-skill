-- rebind: min_sdk=3.24.0
-- task.luau: one `rebind run` does a whole job from job.luau beside it.
--   return { known = { "Brave Browser", "TextEdit" } }
--     prints the default browser and each app's menu shortcuts
--   return { { app = "...", goal = "...", steps = { ... } }, ... }
--     runs each through accomplish, one app each, to DONE, or stops at the
--     first FAIL with its evidence
require("./drive")
require("./remember")
local job = require("./job")
if type(job) ~= "table" then
  error("job.luau returns { known = { apps } } or a list of { app, goal, steps }", 0)
end
-- a job with work runs once per write of job.luau: a run that follows a
-- write that failed never sends the same steps again
if #job > 0 then
  local ran, at = "@data/rebind-skill-job.ran", tostring(rb.file.time("job.luau"))
  if rb.file.exists(ran) and rb.file.read(ran) == at then
    print("job.luau has not changed since its last run: write it again to run it")
    return
  end
  rb.file.write(ran, at)
end
-- what is known first, then any work the same job holds
if job.known then
  print("default browser: " .. tostring(default_browser()))
  for _, app in job.known do
    print(known({ app = app }))
  end
end
for _, item in ipairs(job) do
  -- an entry the agent marked done = true finished in an earlier run
  if item.done then
    print("skipped " .. item.app .. ": done = true")
    continue
  end
  -- a script has no 60 s limit: accomplish goes on until it ends
  local said = accomplish(item)
  print(said)
  local last = string.match(said, "([^\n]*)$")
  if string.sub(last, 1, 4) ~= "DONE" then
    local id = string.match(last, "^FAIL (%S+):")
    if id then
      print(evidence(id))
    end
    -- the tab or window this run opened goes, so a retry starts clean;
    -- one the developer had stays
    local S = drive_state
    local t = S and S.target
    if t and ((S.made and S.made[t.handle]) or (S.tabbed and S.tabbed[t.handle])) then
      -- a prompt the run raised there is cancelled first: close cannot act
      -- under it, and the next run would be refused while it is up
      -- only in a window the run made, and only a button named exactly
      -- Cancel: a word on a page or a near match is never clicked
      local cancel = false
      if S.sheet and S.made and S.made[t.handle] then
        for _, e in rb.screen.elements({ name = "Cancel", exact = true }) do
          cancel = cancel or string.find(e.role, "Button") ~= nil
        end
      end
      if cancel then
        print("cancelled the prompt the run raised: " .. string.match(drive({ steps = { { "click", "Cancel" } }, quiet = true }), "([^\n]*)$"))
      end
      print("closed what the run opened: " .. string.match(drive({ steps = { { "close" } }, quiet = true }), "([^\n]*)$"))
    end
    print("rerun: add done = true to every entry before this one")
    error(`stopped at {item.app}: {last}`, 0)
  end
end
