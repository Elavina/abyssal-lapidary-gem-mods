-- GemGrid on its own, as a player uses it: opening, menus, picking, dragging, the tab of MeleeStones, the inventory
-- mods: GemGrid
---- shared
-- how wide a panel with this many columns is
local function width_of(columns)
  return 34 + columns * 97 - 5
end
local function panel()
  local found
  walk(root(), function(w)
    if w.class == "SizeBox" and w.h == 590 then
      found = w
    end
  end, 0, 0, true)
  return found
end
local function opacity()
  return panel().op or 1
end
local function hold_edge()
  walk(root(), function(w)
    if w.class == "Button" and w.slot and w.slot.w == 9 then
      PRESSED = w
    end
  end, 0, 0, true)
end
local function mouse_at_column(columns)
  MOUSE = 40 + 34 + columns * 97
end
local function make_wide()
  mouse_at_column(8)
  hold_edge()
  run(5)
  PRESSED = nil
  run(10)
  assert(panel().w == width_of(8))
end
local function choose(menu, option)
  press(label(menu))
  run(3)
  press(label(option))
  run(5)
end
-- MeleeStones is there and says so in each of these frames
local function run_with_melee_stones(frames)
  for _ = 1, frames do
    beat()
    run(1)
  end
end
local function add_paste_stone()
  local stone = add_gem("Diamond Imitation · Marquise Cut", 900)
  local details = stone[DETAILS].kv
  details.JewelryImitation, details.MineralRowName, details.NetWeight = "1", "Diamond", "0.5"
  return stone
end

---- test: the grid lies over the game's list
at_the_bench()
run(60)
assert(HOST.inview and #tiles() == 106, #tiles())
assert(panel().w == width_of(5))
assert(info.tr == 0, "the preview stays where it is")
assert(list.op == 0 and bench.GemSortControls_0.op == 0 and bench.Window_ItemList.op ~= 0)
assert(not label("Paste stones"), "no tab without the other mod")

---- test: the colours stand in a row without gaps
at_the_bench()
run(60)
local places = {}
walk(root(), function(w, x, _, visible)
  if visible and w.class == "Button" and w.slot and w.slot.h == 20 then
    places[#places + 1] = x
  end
end, 0, 0, true)
table.sort(places)
assert(#places > 2)
for i = 3, #places do
  assert(math.abs(places[i] - places[i - 1] - (places[2] - places[1])) < 0.01, "a gap")
end

---- test: menus open and close, one at a time
at_the_bench()
run(60)
assert(not label("Lightest first"))
press(label("By colour"))
run(3)
assert(label("By cut") and label("Not grouped"))
press(label("By cut"))
run(3)
assert(not label("Not grouped") and label("By cut"), "a choice closes it")
press(label("Heaviest first"))
run(3)
assert(label("Highest price first"))
press(label("By cut"))
run(3)
assert(not label("Highest price first") and label("Not grouped"), "the other one closes it")
press(label("All"))
run(3)
assert(not label("Not grouped"), "a click elsewhere closes it")
choose("Heaviest first", "Lightest first")
assert(label("Lightest first") and not label("Heaviest first"))

---- test: what is chosen in a menu is saved
at_the_bench()
run(60)
choose("By colour", "By cut")
choose("Heaviest first", "Lightest first")
local file = assert(io.open(MODS .. "GemGrid/settings.txt"))
local saved = file:read("a")
file:close()
assert(saved:find("group=cut") and saved:find("sort=light"), saved)

---- test: only the gems of one cut
at_the_bench()
run(60)
press(label("All cuts"))
run(5)
assert(#tiles() == 25, #tiles() .. " cuts")
press(tile("Pear").w)
run(5)
assert(#tiles() == 14 and label("Pear  ×"))
press(label("Pear  ×"))
run(5)
assert(#tiles() == 106)

---- test: a gem is looked at, picked and placed
at_the_bench()
run(60)
local gem = tile("/48.2 g")
calls = {}
on(gem.w)
run(10)
assert(#calls == 1 and calls[1]:find("^OnHover"))
press(gem.w)
GIVE = piece()
run(4)
assert(calls[2]:find("^OnCompIt"))
on(nil)
run(30)
assert(math.abs(opacity() - 0.25) < 0.01 and panel().w == width_of(5), "see-through")
bench.DockedGemGuids = { GEMS[10][ID] }
run(3)
pawn.CurrentJewelryCompPhantom.dying = true
run(10)
assert(opacity() < 0.3, "not at once")
run(50)
assert(opacity() == 1)

---- test: the edge can be dragged
at_the_bench()
run(60)
mouse_at_column(8)
hold_edge()
run(5)
assert(panel().w == width_of(8), panel().w)
mouse_at_column(12)
run(5)
assert(panel().w == width_of(12))
MOUSE = 5000
run(3)
assert(panel().w == width_of(18), "not wider than this")
MOUSE = 10
run(3)
assert(panel().w == width_of(4), "not narrower than this")
mouse_at_column(8.2)
run(3)
PRESSED = nil
run(10)
assert(panel().w == width_of(8))
assert(info.tr == 372, "the preview makes room")
assert(io.open(MODS .. "GemGrid/settings.txt"):read("a"):find("cols=8"))

---- test: a wide panel is narrow while something is carried
at_the_bench()
run(60)
make_wide()
press(tile("/48.2 g").w)
GIVE = piece()
run(20)
assert(panel().w == width_of(5))
pawn.CurrentJewelryCompPhantom = null
run(60)
assert(panel().w == width_of(8) and opacity() == 1)

---- test: it stays narrow between two stones that are placed one after the other
at_the_bench()
run(60)
make_wide()
for stone = 1, 4 do
  pawn.CurrentJewelryCompPhantom = piece()
  run(30)
  assert(panel().w == width_of(5), "stone " .. stone)
  pawn.CurrentJewelryCompPhantom = null
  run(12)
  assert(panel().w == width_of(5), "after stone " .. stone)
end
run(60)
assert(panel().w == width_of(8))

---- test: it stays narrow for as long as MeleeStones is busy
at_the_bench()
run(60)
make_wide()
SHARED["MeleeStones.busy"] = true
run_with_melee_stones(60)
assert(panel().w == width_of(5))
SHARED["MeleeStones.busy"] = false
run_with_melee_stones(60)
assert(panel().w == width_of(8) and opacity() == 1)

---- test: the tab of MeleeStones
at_the_bench()
run(60)
make_wide()
run_with_melee_stones(3)
press(label("Paste stones"))
run_with_melee_stones(3)
assert(#tiles() == 0 and not label("All cuts"))
local dock_width = SHARED["GemGrid.dock"]:match("%S+ %S+ (%S+)")
assert(tonumber(dock_width) == width_of(8) - 30, SHARED["GemGrid.dock"])
SHARED["MeleeStones.hover"], SHARED["MeleeStones.busy"] = true, true
run_with_melee_stones(30)
assert(opacity() == 1, "solid under the mouse")
SHARED["MeleeStones.hover"] = false
run_with_melee_stones(30)
assert(opacity() < 0.3 and SHARED["GemGrid.dock"]:find("0.25"))
SHARED["MeleeStones.busy"] = false
run_with_melee_stones(60)
run(120)
assert(SHARED["GemGrid.dock"] == "" and #tiles() == 106 and not label("Paste stones"), "that mod is gone")
run_with_melee_stones(3)
assert(#tiles() == 0, "and back")
press(label("Faceted gems"))
run_with_melee_stones(3)
assert(#tiles() == 106)

---- test: paste stones of the piece are counted, but have no tile
at_the_bench()
bench.DockedGemGuids = { add_paste_stone()[ID] }
run(60)
assert(#tiles() == 106)
assert(text_shown("1 paste stone in this piece"))

---- test: a new gem gets the picture of its cut
game_cuts("Bow-Tie")
at_the_bench()
run(60)
add_gem("Perfect Musgravite Fancy Bow-Tie Cut", 901, true)
run(60)
assert(#tiles() == 107)
local pictures_used = 0
walk(root(), function(w)
  if w.tex and w.tex:find("Bow2dTie") then
    pictures_used = pictures_used + 1
  end
end, 0, 0, true)
assert(pictures_used == 8, "from above and from the side, and kept: " .. pictures_used)
add_gem("Perfect Musgravite Ghost Cut", 902) -- a cut that the game does not list
run(60)
assert(#tiles() == 108)

---- test: the game's list and back
at_the_bench()
run(60)
press(label("Game's list"))
run(10)
assert(list.op == 1 and bench.GemSortControls_0.op == 1 and label("Gem grid"))
bench.Window_ItemList = ec -- the game puts a larger part of the page in there later on
press(label("Gem grid"))
run(60)
assert(#tiles() == 106 and list.op == 0)
assert((ec.op or 1) == 1, "the whole page is hidden")

---- test: the panel goes and comes with the game's list
at_the_bench()
run(60)
list.vis = 1
run(10)
assert(not HOST.inview)
list.vis = 0
run(60)
assert(HOST.inview)
left.op = 0
run(10)
assert(not HOST.inview, "the player hides the page")
left.op = 1
run(60)
assert(HOST.inview)

---- test: the inventory
add_paste_stone()
in_the_inventory()
page.ItemLine_ClickByGuid = function(_, guid)
  for _, gem in ipairs(GEMS) do
    if gem[ID] == guid then
      calls[#calls + 1] = gem.full
      page.CurrentItemData = gem
    end
  end
end
run(70)
local game_list = page.Window_ItemList
assert(HOST.inview and ORDER == 7 and #tiles() == 107 and game_list.op == 0)
assert(name(tile("Diamond (paste)")):find("0.5 g"))
assert(not label("Paste stones"))
calls = {}
press(tile("/12.8 g").w)
run(4)
assert(calls[1]:find("^Perfect Pigeon"))
page.CurrentItemType = 1
run(10)
assert(not HOST.inview and game_list.op == 1, "another tab of the inventory")
page.CurrentItemType = 3
run(60)
assert(HOST.inview and game_list.op == 0)
win.inview, win.vis = false, 1
run(10)
assert(not HOST.inview and game_list.op == 1, "closed")
