-- MeleeStones on its own, in a window of its own
-- mods: MeleeStones
---- shared
with_a_piece()
local click = bench.OnCompItemClick_Event
bench.OnCompItemClick_Event = function(self, component, index, variant, item)
  assert(component == null and index == -1)
  click(self, component, index, variant, item)
end
function count_shapes()
  local n = 0
  for _ in pairs(MESH) do
    n = n + 1
  end
  return n
end
-- the player lets go of the stone, away from the piece
function put_down()
  pawn.CurrentJewelryCompPhantom.dying = true
  run(80)
end
OWN_SHAPES = 105
assert(count_shapes() == OWN_SHAPES)

---- test: the window opens and closes, and comes back open after a visit elsewhere
run(50)
assert(label("Paste stones") and not label("Close"))
press(label("Paste stones"))
run(20)
assert(label("Close") and label("Pick up a stone"))
pc.Pawn = null
run(10)
assert(#root().kids == 0)
pc.Pawn = pawn
run(40)
assert(#root().kids == 1 and label("Close"))
press(label("Close"))
run(20)
assert(label("Paste stones") and not label("Pick up a stone"))
pc.dead = true
MAPHOOK()
run(5)

---- test: a stone is paste, and as large as its weight says
open_panel()
pick_up()
local details = HAND[DETAILS].kv
assert(details.JewelryImitation == "1" and details.NetWeight == "1.000000" and details.MineralRowName == "Diamond")
assert(not details.ActivationEffectId and HAND[PRICE] == 0)
assert(HAND["Modifiers_49_3134AC55490079CA4C4E66A24A83A787"].n == 0)
local shape = mesh_of(HAND)
assert(shape.MineralMaterial.of == "Diamond" and shape.MineralRowName == "Diamond")
assert(math.abs(shape.Vertices[3].X - 3) < 1e-9, "one gram has the size of one gram")
own_gems_are_untouched()

---- test: placed, swapped and put down, there are never more shapes than stones
open_panel()
pick_up()
run(60)
assert(count_shapes() == OWN_SHAPES + 1)
local first = HAND
place()
run(60)
assert(HAND ~= first and count_shapes() == OWN_SHAPES + 2, "keep placing gives the next one")
press(label("0.5 g"))
run(3)
assert(HAND[DETAILS].kv.NetWeight == "0.500000")
assert(count_shapes() == OWN_SHAPES + 2 and mesh_of(first), "swapped in hand: only the shape of that one is gone")
put_down()
assert(count_shapes() == OWN_SHAPES + 1, "put down: shape taken out")
local last = HAND
run(120)
assert(HAND == last, "and no next one")
press(label("2 g"))
run(3)
assert(HAND == last, "with nothing in hand, a choice picks nothing up")
own_gems_are_untouched()

---- test: without "Keep placing" there is only one
open_panel()
press(label("Keep placing: on"))
run(3)
pick_up()
place()
run(90)
assert(count_shapes() == OWN_SHAPES + 1 and pawn.CurrentJewelryCompPhantom.dying)

---- test: the piece has the stone, but the bench does not say so
open_panel()
press(label("Keep placing: on"))
run(3)
pick_up()
SUB:TryTakeItemByGuid(HAND[ID], 3, true, {}, {})
put_down()
assert(count_shapes() == OWN_SHAPES + 1 and #INV == #GEMS)

---- test: a stone in another colour
open_panel()
local swatches = {}
walk(root(), function(w, _, _, visible)
  if visible and w.class == "Button" and w.slot and w.slot.w == 20 and w.slot.h == 17 then
    swatches[#swatches + 1] = w
  end
end, 0, 0, true)
assert(#swatches == 42)
press(swatches[#swatches])
run(2)
pick_up()
local shape = mesh_of(HAND)
assert(shape.MineralMaterial.of == shape.MineralRowName and shape.MineralRowName ~= "Diamond")

---- test: when the bench does not make paste, the library does
pawn.AdornmentEditSession.MakeImitationGem = function()
  error("no table was on the stack")
end
open_panel()
pick_up()
assert(FELLBACK == "Round Brilliant Cut" and HAND[DETAILS].kv.NetWeight == "1.000000")
put_down()
assert(count_shapes() == OWN_SHAPES and #INV == #GEMS, "taken back")

---- test: the inventory refuses a stone, and nothing is left
open_panel()
expect_log("NOT MADE")
REFUSE = true
pick_up()
assert(not HAND and count_shapes() == OWN_SHAPES and #INV == #GEMS)

---- test: the game does not keep a shape, and nothing is left
open_panel()
expect_log("NOT MADE")
expect_log("taking out the shape of an unused stone") -- there is none to take out
shapes.SaveMeshData = function() end
pick_up()
assert(not HAND and count_shapes() == OWN_SHAPES and #INV == #GEMS)

---- test: an error while the shape is copied leaves no shape behind
open_panel()
expect_log("NOT MADE")
local save = shapes.SaveMeshData
shapes.SaveMeshData = function(...)
  save(...)
  error("broken on purpose")
end
pick_up()
assert(not HAND and count_shapes() == OWN_SHAPES and #INV == #GEMS)

---- test: a stone in hand is taken back when the player leaves the bench
open_panel()
pick_up()
assert(#INV == #GEMS + 1)
pc.Pawn = null
run(10)
assert(#INV == #GEMS and count_shapes() == OWN_SHAPES)

---- test: a stone that was left behind goes when the window is opened
open_panel()
pick_up()
local left_behind = copyItem(HAND)
put_down()
press(label("Close"))
run(20)
INV[#INV + 1] = left_behind
MESH[left_behind[ID].A .. ",2,-3,4"] = 1
press(label("Paste stones"))
run(20)
assert(#INV == #GEMS and not mesh_of(left_behind))
own_gems_are_untouched()
