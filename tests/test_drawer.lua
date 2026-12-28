-- drawer.lua: pictures of a cut from its shape
-- mods: GemGrid
---- shared
local drawer = dofile(MODS .. 'GemGrid/Scripts/drawer.lua')
local function draw(corners, triangles)
  local job, ok, pictures, long = coroutine.create(drawer.draw), nil, nil, nil
  repeat ok, pictures, long = coroutine.resume(job, corners, triangles); assert(ok, pictures) until coroutine.status(job) == 'dead'
  return pictures, long
end

---- test: a heart looks as it did
-- If you change the drawing on purpose, replace the pictures in fixtures/ and raise VERSION in drawer.lua.
local pictures = draw(dofile(FIXTURES .. 'heart.lua'))
for _, part in ipairs({ '', '-lines', '-side', '-side-lines' }) do
  local f = assert(io.open(FIXTURES .. 'heart' .. part .. '.png', 'rb'))
  assert(f:read('a') == pictures[part], 'heart' .. part .. '.png is different')
  f:close()
end

---- test: the length is that of a gem with the volume 1
local function block(x, y, z)
  local corners = {}
  for i = 0, 7 do corners[i + 1] = { (i & 1) * x, (i >> 1 & 1) * y, (i >> 2) * z } end
  return corners, { 0,2,1, 1,2,3, 4,5,6, 5,7,6, 0,1,4, 1,5,4, 2,6,3, 3,6,7, 0,4,2, 2,4,6, 1,3,5, 3,7,5 }
end
for _, b in ipairs({ { 1, 1, 1, 1 }, { 3, 3, 3, 1 }, { 1, 8, 1, 4 }, { 16, 2, 2, 4 } }) do
  local _, long = draw(block(b[1], b[2], b[3]))
  assert(math.abs(long - b[4]) < 1e-6, long)
end
