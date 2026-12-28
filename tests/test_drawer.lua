-- Drawing: pictures of a cut from its shape
-- mods: GemGrid
---- shared
local function part(name)
  return dofile(MODS .. "GemGrid/Scripts/" .. name .. ".lua")
end
local drawer = part("drawer")(part("png"), part("shape"))
local function draw(corners, triangles)
  local job, ok, pictures, long = coroutine.create(drawer.draw), nil, nil, nil
  repeat
    ok, pictures, long = coroutine.resume(job, corners, triangles)
    assert(ok, pictures)
  until coroutine.status(job) == "dead"
  return pictures, long
end
local function block(x, y, z, top) -- top: how wide it is there, 1 if nothing is said
  local corners = {}
  for i = 0, 7 do
    local right, up = i & 1, i >> 1 & 1
    corners[i + 1] = { (right - 0.5) * x * (up == 1 and top or 1), up * y, (i >> 2) * z }
  end
  return corners,
    { 0, 2, 1, 1, 2, 3, 4, 5, 6, 5, 7, 6, 0, 1, 4, 1, 5, 4, 2, 6, 3, 3, 6, 7, 0, 4, 2, 2, 4, 6, 1, 3, 5, 3, 7, 5 }
end

---- test: a heart looks as it did
-- If you change the drawing on purpose, replace the pictures in fixtures/ and raise VERSION in drawer.lua.
local pictures = draw(dofile(FIXTURES .. "heart.lua"))
for _, part in ipairs({ "", "-lines", "-side", "-side-lines" }) do
  local f = assert(io.open(FIXTURES .. "heart" .. part .. ".png", "rb"))
  assert(f:read("a") == pictures[part], "heart" .. part .. ".png is different")
  f:close()
end

---- test: the length is that of a gem with the volume 1
for _, b in ipairs({ { 1, 1, 1, 1 }, { 3, 3, 3, 1 }, { 1, 8, 1, 4 }, { 16, 2, 2, 4 } }) do
  local _, long = draw(block(b[1], b[2], b[3]))
  assert(math.abs(long - b[4]) < 1e-6, long)
end

---- test: a wide shape is set upright, but not one with a top and a bottom, such as a crown
local function upright(corners, triangles)
  local data = draw(corners, triangles)[""]
  return data:byte(48 + 20 * (1 + 128 * 4) + 1 + 64 * 4 + 4) == 255 -- is there something at the top, in the middle
end
assert(upright(block(1, 3, 1)) and upright(block(3, 1, 1)))
assert(not upright(block(3, 1, 1, 0.8)))
