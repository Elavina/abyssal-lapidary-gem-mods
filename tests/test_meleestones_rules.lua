-- MeleeStones: one rule at a time, above all that the player's own gems and placed stones are safe
-- mods: MeleeStones
---- shared
with_a_piece()

---- test: a hand that looks empty for a moment is not a stone put down
open_panel()
pick_up()
run(80)
local stone = pawn.CurrentJewelryCompPhantom
pawn.CurrentJewelryCompPhantom = null
run(10)
pawn.CurrentJewelryCompPhantom = stone
run(60)
assert(lent() == 1, "the stone in hand was taken back")

---- test: a stone put down is taken back, with its shape
open_panel()
pick_up()
run(80)
local stone = HAND
pawn.CurrentJewelryCompPhantom.dying = true
run(60)
assert(lent() == 0 and not mesh_of(stone))
own_gems_are_untouched()

---- test: a stone that takes its time to show up in hand is not taken back
open_panel()
bench.OnCompItemClick_Event = function(_, _, _, _, item)
  HAND = item
end
pick_up()
run(35)
assert(lent() == 1)
pawn.CurrentJewelryCompPhantom = piece()
run(30)
assert(lent() == 1)

---- test: a placed stone keeps its shape, whatever comes after it
open_panel()
press(label("Keep placing: on"))
run(3)
pick_up()
local stone = HAND
place()
run(100)
pick_up()
pawn.CurrentJewelryCompPhantom.dying = true
run(100) -- another one, put down
press(label("Close"))
run(20)
press(label("Paste stones"))
run(20) -- left over stones are looked for
pc.Pawn = null
run(20) -- and the bench is left
assert(mesh_of(stone), "the shape of a stone in the piece is gone")

---- test: leaving in the very moment a stone is placed keeps its shape
open_panel()
pick_up()
local stone = HAND
place()
pc.Pawn = null
run(20) -- the mod never saw it placed
assert(mesh_of(stone), "the shape of a stone in the piece is gone")

---- test: a stone cannot be picked up while another is in hand
open_panel()
pick_up()
local first = HAND
list.EntryWidgetPool = { ActiveWidgets = {} } -- the bench's list has no rows now
expect_log("NOT MADE")
press(label("0.5 g"))
run(5)
assert(lent() == 1 and mesh_of(first), "the first stone is still in hand, and nothing else is left")
ENTRIES()
press(label("2 g"))
run(5)
assert(HAND ~= first and lent() == 1, "and it goes on working")

---- test: the gem a cut is copied from is used up
open_panel()
local best
for i, g in ipairs(GEMS) do
  if g.full:find(" Round Brilliant Cut", 1, true) and not g.full:find("Double", 1, true) and mesh_of(g) then
    if not best or tonumber(g[DETAILS].kv.NetWeight) > tonumber(GEMS[best][DETAILS].kv.NetWeight) then
      best = i
    end
  end
end
table.remove(GEMS, best)
ENTRIES()
run(30)
pick_up()
run(20)
assert(HAND and lent() == 1, "another gem of that cut was not used instead")

---- test: a gem of the player's own is never taken out of the hand
open_panel()
pick_up()
place()
run(4) -- the next stone is due in a moment
local gem = piece()
pawn.CurrentJewelryCompPhantom = gem -- but the player takes a gem
run(200)
assert(pawn.CurrentJewelryCompPhantom == gem and lent() == 0)

---- test: only stones of this mod are taken out of the inventory
open_panel()
press(label("Close"))
run(20)
local other = copyItem(GEMS[1])
other[ID].A, other[DETAILS].kv.JewelryImitation = 777, "1" -- a paste stone from somewhere else
INV[#INV + 1] = other
press(label("Paste stones"))
run(20)
assert(lent() == 1, "the stone of someone else is gone")

---- test: a stone left behind in an earlier session is taken out
open_panel()
pick_up()
local stone, shape = HAND, mesh_of(HAND)
assert(lent() == 1)
MAPHOOK()
HOST.inview = false -- the game was closed: nobody took it back
pawn.CurrentJewelryCompPhantom = null
dofile(MODS .. "MeleeStones/Scripts/main.lua") -- the next start
run(60)
if label("Paste stones") then
  press(label("Paste stones"))
end
run(20)
assert(lent() == 0 and not mesh_of(stone))
own_gems_are_untouched()

---- test: the number of a stone is written down before the stone goes into the inventory
open_panel()
local put = SUB.PutItemExact
local listed
SUB.PutItemExact = function(self, item, ...)
  local file = io.open(MODS .. "MeleeStones/lent.txt")
  listed = file and file:read("a"):find(string.format("^%08X", item[ID].A)) ~= nil
  if file then
    file:close()
  end
  return put(self, item, ...)
end
pick_up()
assert(listed, "should the game crash now, nobody would know whose stone it is")

---- test: when the inventory keeps a stone, its shape stays too
open_panel()
pick_up()
run(60)
local stone, take = HAND, SUB.TryTakeItemByGuid
SUB.TryTakeItemByGuid = function() end
expect_log("taking back a stone")
pawn.CurrentJewelryCompPhantom.dying = true
run(60)
assert(lent() == 1 and mesh_of(stone), "a stone without a shape would be left")
SUB.TryTakeItemByGuid = take

---- test: a stone the game does not take for paste is not handed out
open_panel()
pawn.AdornmentEditSession = ud({
  MakeImitationGem = function(_, _, _, made)
    made[DETAILS] = { [get("NetWeight")] = get("1.0") }
  end,
})
expect_log("NOT MADE")
HAND = nil
pick_up()
run(20)
assert(HAND == nil and #INV == #GEMS)
own_gems_are_untouched()

---- test: a copy that is not separate from the gem is never changed
open_panel()
local construct = StaticConstructObject
StaticConstructObject = function(class, outer)
  if class.cn ~= "Session" then
    return construct(class, outer)
  end
  local same
  return setmetatable({
    __ud = true,
    IsValid = function()
      return true
    end,
  }, { -- hands back the gem itself, not a copy
    __index = function(_, k)
      if k == "OriginalItem" then
        return same
      end
    end,
    __newindex = function(_, _, v)
      same = setmetatable({}, {
        __index = function(_, k)
          if k == ID then
            return { A = v[ID].A, B = v[ID].B, C = v[ID].C, D = v[ID].D }
          end
          return v[k]
        end,
      })
    end,
  })
end
expect_log("NOT MADE")
HAND = nil
pick_up()
run(20)
assert(HAND == nil)
own_gems_are_untouched()

---- test: paste stones are not used as patterns
for _, g in ipairs(GEMS) do
  g[DETAILS].kv.JewelryImitation = g.full:find(" Princess Cut", 1, true) and "1" or nil
end
run(50)
press(label("Paste stones"))
run(20)
HAND = nil
press(button_with("princess.png"))
run(5)
assert(text_shown("You need one gem of this cut"))

---- test: stones weigh what was chosen, are worth nothing and have no effect
open_panel()
for size, weight in pairs({ ["0.5 g"] = "0.500000", ["1 g"] = "1.000000", ["2 g"] = "2.000000" }) do
  press(label(size))
  run(3)
  pick_up()
  local d = HAND[DETAILS].kv
  assert(d.NetWeight == weight and HAND[PRICE] == 0 and not d.ActivationEffectId and d.JewelryImitation == "1", size)
end

---- test: an error gives the stone back
open_panel()
pick_up()
local stone = HAND
expect_log("ERROR")
pawn.CurrentJewelryCompPhantom = {
  __ud = true,
  IsValid = function()
    return true
  end,
  IsActorBeingDestroyed = function()
    error("broken on purpose")
  end,
}
run(30)
assert(lent() == 0 and not mesh_of(stone) and #root().kids == 0)

---- test: a new level forgets the old one
open_panel()
pick_up()
pc.dead, bench.dead, pawn.dead, list.dead, SUB.dead = true, true, true, true, true
MAPHOOK()
run(60)

---- test: a page that the game has destroyed is not touched any more
open_panel()
local function destroy(object)
  for name, value in pairs(object) do
    if type(value) == "function" then
      object[name] = function()
        error("used after it was destroyed: " .. name)
      end
    end
  end
  object.IsValid = function()
    return false
  end
end
local host = HOST
walk(host.WidgetTree.RootWidget, destroy, 0, 0, true)
destroy(host)
host.inview = false
run(60)
assert(HOST ~= host and label("Pick up a stone"), "a new window comes")

---- test: a second copy takes over, and the first gives its stone back
open_panel()
pick_up()
SHARED["MeleeStones.copy"] = "another copy"
run(10)
assert(lent() == 0 and #root().kids == 0, "two copies at once")

---- test: a second copy takes over while the first shows no panel
SHARED["GemGrid.alive"], SHARED["GemGrid.dock"] = 0, "52 418 484 534 1 1 1"
local step = run
function run(n)
  for _ = 1, n do
    SHARED["GemGrid.alive"] = os.clock()
    step(1)
  end
end
run(60)
press(label("Pick up a stone"))
run(5)
SHARED["GemGrid.dock"] = "" -- the other tab
run(10)
assert(lent() == 1)
SHARED["MeleeStones.copy"] = "another copy"
run(10)
assert(lent() == 0)

---- test: the wheel does not zoom the bench while the mouse is on the window
open_panel()
assert(not zooms(label("Pick up a stone")), "a button")
assert(not zooms(label("Pick up a stone").parent), "between the buttons")
assert(zooms(beside_the_panel()), "beside the window")

---- test: nothing is shown while the bench shows another page in place of the gem list
local switcher, page = cls(widget("CanvasPanel"), "WidgetSwitcher"), left
left.parent, switcher.parent = switcher, ec
switcher.GetActiveWidget = function()
  return page
end
run(60)
assert(label("Paste stones"), "the button")
page = widget("CanvasPanel")
run(60)
assert(not label("Paste stones"), "the button lies on another page")
page = left
open_panel()
page = widget("CanvasPanel")
run(60)
assert(not label("Pick up a stone"), "the window lies on another page")
page = left
run(60)
assert(label("Pick up a stone"), "and it comes back")
