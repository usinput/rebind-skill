local U = bench_util
-- Preview's export dialog: turn a picture and keep a copy in another
-- format under a new name
bench_task({
  id = "osw-image-export",
  domain = "image",
  apps = { "Preview" },
  budget = U.TWO,
  goal = "turn the photo.png that is open in Preview a quarter turn and export a copy of it as a JPEG named photo-turned.jpg in the same folder",
  setup = function(t)
    local icon =
      "/System/Library/CoreServices/CoreTypes.bundle/Contents/Resources/GenericDocumentIcon.icns"
    local path = t.dir .. "/photo.png"
    local _, code = U.sh(
      `sips -s format png {U.q(icon)} --out {U.q(path)} >/dev/null && sips -z 200 400 {U.q(
        path
      )} >/dev/null`
    )
    if code ~= 0 then
      error("could not make photo.png")
    end
    U.open_with("Preview", path)
  end,
  reference = {
    {
      app = "Preview",
      steps = {
        { "use", "photo.png" },
        { "keys", "LMeta+R" },
        { "keys", "LAlt+LShift+LMeta+S" },
        { "expect", "Format" },
        { "paste", "photo-turned.jpg" },
        { "keys", "Enter" },
        { "absent", "Format" },
      },
    },
  },
  check = function(t)
    -- the panel may add its own extension to a typed one
    local path = t.dir .. "/photo-turned.jpg"
    if not U.exists(path) then
      path = path .. ".jpg"
    end
    if not U.exists(path) then
      return false, "no photo-turned.jpg in " .. t.dir
    end
    local out = U.sh(`sips -g format -g pixelWidth {U.q(path)}`)
    return string.find(out, "format: jpeg", 1, true) ~= nil
        and string.find(out, "pixelWidth: 200", 1, true) ~= nil,
      "photo-turned.jpg is not a turned JPEG: " .. string.gsub(out, "%s+", " ")
  end,
})
