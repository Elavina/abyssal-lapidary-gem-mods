-- Both mods: paste stones as a tab in the grid, and many in a row
-- mods: GemGrid MeleeStones
---- test: many paste stones in a row, in the tab
local D = "Details_16_08FF735E42DE547762A391ADC75E158A"
local I = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"
local win0 = widget("VerticalBox")
bench.Window_ItemList = win0
win0:AddChildToVerticalBox(left)
win0.parent = ec
phan = widget("SizeBox")
phan.vis = 1
bench.SizeBox_CompPhantom = phan
bench.GemSortControls_0 = widget("SizeBox")
pawn.CurrentJewelryCompPhantom = null
bench.DockedGemGuids = {}
bench.SelectedGemGuid = { A = 0, B = 0, C = 0, D = 0 }
pawn.AdornmentEditSession = ud({
  MakeImitationGem = function(_, it, m, out)
    out[D] = {
      [get("JewelryImitation")] = get("1"),
      [get("MineralRowName")] = get(it[D].kv.MineralRowName),
      [get("NetWeight")] = get(it[D].kv.NetWeight),
    }
  end,
})
local function piece()
  return ud({
    IsActorBeingDestroyed = function(s)
      return s.dying
    end,
  })
end
local HAND
RING = ud({})
UNDER = nil
bench.OnCompItemClick_Event = function(_, c, i, v, it)
  HAND = it
  pawn.CurrentJewelryCompPhantom = null
  phan.vis = 0
  WAITING = true
end
-- like the game: a piece only shows when the mouse comes upon something new
local step_ = run
function run(n)
  for i = 1, n or 1 do
    if UNDER ~= pawn.TraceTarget then
      pawn.TraceTarget = UNDER
      if UNDER and WAITING then
        pawn.CurrentJewelryCompPhantom = piece()
        phan.vis = 1
        WAITING = false
      end
    end
    step_(1)
  end
end
local function place()
  local x = SUB:TryTakeItemByGuid(HAND[I], 3, true, {}, {})
  assert(x, "NOT PLACED")
  x.full = "Diamond Imitation · Round Brilliant Cut"
  bench.DockedGemGuids[#bench.DockedGemGuids + 1] = HAND[I]
  GEMS[#GEMS + 1] = x
  ENTRIES()
  pawn.CurrentJewelryCompPhantom.dying = true
end
function drop_()
  WAITING = false
  phan.vis = 1
  pawn.CurrentJewelryCompPhantom = {
    __ud = true,
    IsValid = function()
      return false
    end,
  }
end
local function on(w)
  HOVER = w
  if w then
    HOVER.anc = {}
    local p = w.parent
    while p do
      HOVER.anc[p] = true
      p = p.parent
    end
  end
end
local function grid()
  local r
  walk(root(), function(w)
    if w.class == "SizeBox" and w.h == 590 then
      r = w
    end
  end, 0, 0, true)
  return r
end
local function paste()
  local r
  walk(root(), function(w)
    if w.class == "SizeBox" and w.h == 534 then
      r = w
    end
  end, 0, 0, true)
  return r
end
local opened = 0
for i = 1, 90 do
  run(1)
  if
    label("Close") or (
      label("Paste stones")
      and label("Paste stones").slot.w == 120
      and label("Paste stones").slot.h == 30
    )
  then
    opened = opened + 1
  end
end
assert(opened == 0, "its own window must not flash up: " .. opened)
assert(label("Paste stones") and label("Faceted gems") and #tiles() == 106)
press(label("Paste stones"))
run(12)
assert(paste() and paste().w == 484, "docked")
assert(#tiles() == 3, "three cuts")
local ps = paste().slot
assert(ps.x == 52 and ps.y == 418)
-- a whole row, without the panel popping
press(label("Keep placing: off") or label("Keep placing: on"))
run(4)
if label("Keep placing: off") then
  press(label("Keep placing: off"))
end
run(4)
assert(label("Keep placing: on"))
on(paste().kids[1])
press(label("Pick up a stone"))
run(10)
on(nil)
UNDER = RING
run(30)
assert(math.abs(grid().op - 0.25) < 0.01 and math.abs(paste().op - 0.25) < 0.03, "both see-through")
for k = 1, 8 do
  local h = HAND
  place()
  for z = 1, 40 do
    run(1)
    if z == 25 then
      assert(
        pawn.CurrentJewelryCompPhantom ~= null and not pawn.CurrentJewelryCompPhantom.dying,
        "THE NEXT STONE IS NOT SHOWN"
      )
    end
    assert(
      grid().w == 514 and grid().op < 0.3 and paste() and paste().op < 0.3,
      "popped at stone " .. k .. " " .. grid().op
    )
  end
  assert(HAND ~= h, "next one")
end
drop_()
run(130)
assert(grid().op == 1 and #INV == 106, "put down")
-- wider panel: the page follows and stays usable with a stone in hand
press(label("Pick up a stone"))
run(5)
local h = HAND
MOUSE = 40 + 34 + 8 * 97
local grip
walk(root(), function(w)
  if w.class == "Button" and w.slot and w.slot.w == 9 then
    grip = w
  end
end, 0, 0, true)
PRESSED = grip
run(8)
PRESSED = nil
run(3)
assert(paste() and paste().w >= 484)
place()
run(20)
assert(HAND ~= h, "goes on")
drop_()
run(130)
assert(grid().w == 805 and paste().w == 775, "wide again " .. grid().w)
MOUSE = 40 + 34 + 4 * 97
walk(root(), function(w)
  if w.class == "Button" and w.slot and w.slot.w == 9 then
    grip = w
  end
end, 0, 0, true)
PRESSED = grip
run(8)
PRESSED = nil
run(10)
assert(paste().w == 387)
MOUSE = 40 + 34 + 5 * 97
PRESSED = grip
run(8)
PRESSED = nil
run(10)
-- gems tab with a stone in hand; the count; its text
press(label("Pick up a stone"))
run(5)
press(label("Faceted gems"))
run(10)
assert(not paste() and #tiles() == 106, #tiles())
place()
run(70)
local told
walk(root(), function(w)
  if w.str and w.str:find("10 paste stones in this piece", 1, true) then
    told = true
  end
end, 0, 0, true)
assert(told)
drop_()
run(130)
assert(#INV == 106)
-- the game's list: the stones get a window of their own; back again
press(label("Game's list"))
run(60)
assert(label("Gem grid") and label("Paste stones") and not grid())
press(label("Paste stones"))
run(20)
assert(label("Close"))
press(label("Gem grid"))
run(60)
assert(grid() and not label("Close"))
-- leaving with a stone in hand
press(label("Paste stones"))
run(12)
press(label("Pick up a stone"))
run(5)
assert(#INV == 107)
pc.Pawn = null
run(10)
assert(#INV == 106 and #root().kids == 0)
pawn.CurrentJewelryCompPhantom = null
pc.Pawn = pawn
run(90)
assert(grid() and paste(), "the tab is remembered")
pc.dead = true
MAPHOOK()
run(5)
for _, l in ipairs(LOG) do
  assert(not l:find("ERROR") and not l:find("NULL"), l)
end

---- test: the wheel does not zoom the bench while the mouse is on the tab
with_a_piece()
run(90)
press(label("Paste stones"))
run(20)
assert(not zooms(label("Pick up a stone")), "the paste stones")
assert(not zooms(label("Faceted gems")), "the tabs")
assert(zooms(beside_the_panel()), "beside the panel")
