-- drawer.lua: pictures of a cut from its shape
-- mods: GemGrid
---- test: a heart looks as it did
-- The pictures in icons/ were drawn by the same code from this shape. If you change the drawing on purpose, replace them.
local drawer = dofile(MODS .. 'GemGrid/Scripts/drawer.lua')
local corners, triangles = dofile(FIXTURES .. 'heart.lua')
local job = coroutine.create(function() return drawer.draw(corners, triangles, MODS .. 'new') end)
while coroutine.status(job) ~= 'dead' do assert(coroutine.resume(job)) end
for _, part in ipairs({ '', '-lines', '-side', '-side-lines' }) do
  local was, is = assert(io.open(MODS .. 'GemGrid/icons/heart' .. part .. '.png', 'rb')), assert(io.open(MODS .. 'new' .. part .. '.png', 'rb'))
  assert(was:read('a') == is:read('a'), 'heart' .. part .. '.png is different')
  was:close(); is:close()
end

---- test: big and small gems of one cut have the same size in the notes
at_the_bench()
add_gem('Perfect Musgravite Fancy Bow-Tie Cut', 901, true) -- GEMS[1] weighs 66.559 g
run(200)
local f = assert(io.open(MODS .. 'GemGrid/icons/cut-Bow2dTie.txt'))
local long = tonumber(f:read('l')); f:close()
assert(long > .8 and long < 2.2, 'the longer side of a gem of one gram: ' .. long)
