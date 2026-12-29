local U = bench_util
-- an image viewer
bench_task({
  id = "preview-rotate",
  domain = "image",
  apps = { "Preview" },
  budget = U.ONE,
  goal = "rotate the wide.png that is open in Preview a quarter turn and save it",
  setup = function(t)
    local icon =
      "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericDocumentIcon.icns"
    local path = t.dir .. "/wide.png"
    local _, code = U.sh(
      `sips -s format png {U.q(icon)} --out {U.q(path)} >/dev/null && sips -z 200 400 {U.q(
        path
      )} >/dev/null`
    )
    if code ~= 0 then
      error("could not make wide.png")
    end
    U.open_with("Preview", path)
  end,
  reference = {
    {
      app = "Preview",
      steps = {
        { "use", "wide.png" },
        { "keys", "LMeta+R" },
        { "keys", "LMeta+S" },
      },
    },
  },
  check = function(t)
    local out = U.sh("sips -g pixelWidth " .. U.q(t.dir .. "/wide.png"))
    return string.find(out, "pixelWidth: 200", 1, true) ~= nil,
      "wide.png is not turned ("
        .. (string.match(out, "pixelWidth: %d+") or "?")
        .. ")"
  end,
})
