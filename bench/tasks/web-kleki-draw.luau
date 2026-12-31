local U = bench_util
-- a drawing in a web paint app: strokes are drags on a canvas, which no
-- named control or key reaches, and the result is a picture, not text
local function kleki()
  for _, w in rb.window.list() do
    if w.process == "Brave Browser" and string.find(string.lower(w.title), "kleki", 1, true) then
      return w
    end
  end
end
bench_task({
  id = "web-kleki-draw",
  domain = "browser",
  apps = { "Brave Browser" },
  budget = { calls = 10, seconds = 300 },
  goal = "open https://kleki.com/ in Brave and draw a picture of a computer mouse on its canvas",
  -- a Kleki tab already open could hold a drawing
  setup = function()
    if kleki() then
      error("a Brave window already shows Kleki; close it first")
    end
  end,
  -- the page is left as a blank one, so a run that drew in a tab the
  -- developer had open leaves no Kleki behind and the next run can start
  after = function()
    U.sh("osascript -e " .. U.q('tell application "Brave Browser"\nrepeat with w in windows\nrepeat with t in tabs of w\nif URL of t starts with "https://kleki.com" then set URL of t to "about:blank"\nend repeat\nend repeat\nend tell') .. " 2>/dev/null")
    -- a page with a drawing asks before it goes: the answer is its Leave
    -- button, by that exact name
    pcall(rb.app.activate, "Brave Browser")
    for _ = 1, 10 do
      rb.sleep(300)
      for _, e in rb.screen.elements({ name = "Leave", exact = true }) do
        if string.find(e.role, "Button") then
          rb.hid.move_to(e.x + e.width / 2, e.y + e.height / 2, 150)
          rb.sleep(50)
          rb.hid.press("Mouse1", 40)
          rb.sleep(600)
          return
        end
      end
    end
  end,
  -- a picture has no text to read: a model is shown the window and asked
  -- what the canvas holds, and only a sure "mouse" passes
  check = function()
    local w = kleki()
    if not w then
      return false, "no Brave window shows Kleki"
    end
    rb.window.activate(w.handle)
    rb.sleep(800)
    local function ask()
      return rb.ai.decide("This is a web paint app. What does its drawing canvas hold?", {
        window = w.title,
        choices = { "mouse", "other", "blank" },
        descriptions = {
          mouse = "a drawing that reads as a computer mouse, the pointing device: a rounded body with a line between two buttons, a wheel or a cord",
          other = "strokes or shapes that do not read as a computer mouse",
          blank = "an empty canvas",
        },
      })
    end
    -- a dropped connection is not a verdict: the question is asked again
    local ok, said, sure = pcall(ask)
    if not ok then
      rb.sleep(1500)
      said, sure = ask()
    end
    local saw = string.format("the canvas holds: %s (%.2f)", said, sure)
    return said == "mouse" and sure >= 0.6, saw, saw
  end,
})
