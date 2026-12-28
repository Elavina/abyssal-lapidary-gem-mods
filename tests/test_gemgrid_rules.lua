-- GemGrid: one rule at a time
-- mods: GemGrid
---- shared
local BOW_TIE = "Perfect Musgravite Fancy Bow-Tie Cut" -- the cut Bow-Tie, whose files are called cut-Bow2dTie
local VERSION = dofile(MODS .. "GemGrid/Scripts/drawer.lua")().VERSION
local function picture_of(text)
  return pictures(tile(text))[1]
end
local function count_log(pattern)
  local n = 0
  for _, line in ipairs(LOG) do
    if line:find(pattern) then
      n = n + 1
    end
  end
  return n
end

---- test: every gem is there at once, and its picture when it is drawn, those of the player's cuts first
at_the_bench()
run(60)
assert(#tiles() == 106 and picture_of("66.6 g") == "ui-gem.png", picture_of("66.6 g"))
slow_clock()
game_cuts("Kite", "Lozenge", "Mosaic")
for _ = 1, 1000 do
  if icon("cut-Mosaic.txt") then
    break
  end
  run(1)
end
assert(
  icon("cut-Mosaic.txt") and not icon("cut-Kite.txt") and not icon("cut-Lozenge.txt"),
  "the one that the player has comes first"
)
run(20)
assert(#tiles() == 106 and picture_of("66.6 g") == "cut-Mosaic.png", picture_of("66.6 g"))
run(1000)
assert(icon("cut-Kite.png") and icon("cut-Lozenge.png"), "then all others")

---- test: the list of cuts gets the pictures too
at_the_bench()
run(60)
press(label("All cuts"))
run(5)
assert(picture_of("Mosaic") == "ui-gem.png")
local n = #tiles()
game_cuts("Mosaic")
run(400)
assert(#tiles() == n and picture_of("Mosaic") == "cut-Mosaic.png", picture_of("Mosaic"))

---- test: pictures are drawn before the player is at the bench
pc.Pawn = null
game_cuts("Mosaic")
run(60)
assert(icon("cut-Mosaic.png"))

---- test: a new level during the drawing
slow_clock()
game_cuts("Mosaic")
run(3)
assert(not icon("cut-Mosaic.txt"), "not finished yet")
destroy_cuts()
pc.dead = true
MAPHOOK()
run(100)
game_cuts("Mosaic", "Kite")
pc.dead = false
run(1000)
assert(icon("cut-Mosaic.png") and icon("cut-Kite.png"))

---- test: a cut is drawn again when the game was closed in the middle of it
local files =
  { "cut-Mosaic.png", "cut-Mosaic-lines.png", "cut-Mosaic-side.png", "cut-Mosaic-side-lines.png", "cut-Mosaic.txt" }
local function there()
  local n = 0
  for _, file in ipairs(files) do
    if icon(file) then
      n = n + 1
    end
  end
  return n
end
slow_clock(0.003)
game_cuts("Mosaic")
for _ = 1, 1000 do
  if there() > 0 then
    break
  end
  run(1)
end
assert(there() == 1, there() .. " files")
dofile(MODS .. "GemGrid/Scripts/main.lua") -- the next start; the copy from before does nothing any more
run(1000)
assert(there() == #files, there() .. " files")

---- test: a picture by an older version is drawn again, one by this version is not
pc.Pawn = null
icon("cut-Bow2dTie.txt", "1.4\nBow-Tie\n")
icon("cut-Bow2dTie.png", "old")
icon("cut-Pear.txt", VERSION - 1 .. " 1.4\n")
icon("cut-Pear.png", "old")
icon("cut-Mosaic.txt", VERSION .. " 1.4\n")
icon("cut-Mosaic.png", "as it was")
game_cuts("Bow-Tie", "Pear", "Mosaic")
run(60)
assert(icon("cut-Pear.png"):find("PNG"))
assert(icon("cut-Bow2dTie.png"):find("PNG") and icon("cut-Bow2dTie.txt"):find("^" .. VERSION .. " "))
assert(icon("cut-Mosaic.png") == "as it was")

---- test: a damaged picture shows a plain one until it is drawn again
at_the_bench()
expect_log("picture cannot be read")
icon("cut-Bow2dTie.txt", VERSION .. " 1.4\n") -- the note is there, the pictures are not
add_gem(BOW_TIE, 901, true)[DETAILS].kv.NetWeight = "77.7"
run(60)
assert(#tiles() == 107 and picture_of("77.7 g") == "ui-gem.png", "the grid is open, with all gems")
game_cuts("Bow-Tie")
run(400)
assert(#tiles() == 107 and picture_of("77.7 g") == "cut-Bow2dTie.png", picture_of("77.7 g"))

---- test: a picture that the engine never reads is not drawn for ever
at_the_bench()
expect_log("picture cannot be read")
local find_object = StaticFindObject
StaticFindObject = function(path)
  local o = find_object(path)
  if not path:find("KismetRendering") then
    return o
  end
  return ud({
    ImportFileAsTexture2D = function(_, world, file)
      return file:find("/cut%-") and null or o:ImportFileAsTexture2D(world, file)
    end,
  })
end
game_cuts("Mosaic")
run(400)
assert(#tiles() == 106 and picture_of("66.6 g") == "ui-gem.png")
icon("cut-Mosaic.png", "as it was")
run(1000)
assert(icon("cut-Mosaic.png") == "as it was", "drawn again")

---- test: a full disk leaves no half pictures and no broken grid
at_the_bench()
expect_log("cannot be saved")
local open, tries = io.open, 0
io.open = function(path, mode)
  local file, why = open(path, mode)
  if not file or not (mode or ""):find("w") or not path:find("/icons/") then
    return file, why
  end
  tries = tries + 1
  if tries < 3 then
    return file
  end
  return {
    write = function()
      return nil, "No space left on device"
    end,
    close = function()
      return file:close()
    end,
  }
end
game_cuts("Mosaic", "Pear", "Oval")
run(1000)
assert(#tiles() == 106 and picture_of("66.6 g") == "ui-gem.png")
assert(tries == 3 and count_log("cannot be saved") == 1, tries .. " tries")
for _, end_ in ipairs({ ".png", "-lines.png", "-side.png", "-side-lines.png", ".txt" }) do
  assert(not icon("cut-Mosaic" .. end_), "left behind: " .. end_)
end

---- test: a folder that cannot be written
at_the_bench()
expect_log("cannot be saved")
local open = io.open
io.open = function(path, mode)
  if (mode or ""):find("w") then
    return nil, "Permission denied"
  end
  return open(path, mode)
end
game_cuts("Mosaic", "Pear", "Oval")
run(1000)
assert(#tiles() == 106 and picture_of("66.6 g") == "ui-gem.png")
assert(count_log("cannot be saved") == 1)

---- test: a cut without a shape in the game's files
at_the_bench()
expect_log("no picture of the cut")
game_cuts("Mosaic", "Pear", "Kite")
CUTS[2].FacetReferenceMesh.dead = true -- no shape at all
CUTS[4].FacetReferenceMesh.triangles = {} -- one with nothing in it
CUTS[4].FacetReferenceMesh.corners = {}
run(1000)
assert(#tiles() == 106 and picture_of("66.6 g") == "ui-gem.png")
assert(
  count_log("no picture of the cut Mosaic: the game has no shape") == 1 and count_log("no picture of the cut Kite") == 1
)
assert(icon("cut-Pear.png"), "the others are drawn")

---- test: gem shapes that come late are waited for
at_the_bench()
local find_first = FindFirstOf
FindFirstOf = function(class)
  if class == "BP_FacetStoneSaveActor_C" then
    return null
  end
  return find_first(class)
end
game_cuts("Mosaic")
run(60)
assert(#tiles() == 0, "no gems without their shapes yet")
FindFirstOf = find_first
run(120)
assert(#tiles() == 106)
assert(picture_of("66.6 g") == "cut-Mosaic.png", picture_of("66.6 g"))

---- test: without any gem shapes the grid opens after a while
at_the_bench()
local find_first = FindFirstOf
FindFirstOf = function(class)
  if class == "BP_FacetStoneSaveActor_C" then
    return null
  end
  return find_first(class)
end
run(300)
assert(tile("Musgravite"), "gems whose cut is known are shown")

---- test: a changed price is shown, also while the panel is open
in_the_inventory()
run(90)
assert(name(tile("66.6 g")):find("1,000", 1, true), name(tile("66.6 g")))
GEMS[1][PRICE] = 777777
page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets[1].WBP_CurrencyCost.Cost = 777777
run(120)
assert(name(tile("66.6 g")):find("777,777", 1, true), name(tile("66.6 g")))

---- test: prices are hidden when the game's own rows show others
expect_log("price in the row")
in_the_inventory()
page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets[1].WBP_CurrencyCost.Cost = 1
run(120)
assert(tile("66.6 g") and not name(tile("66.6 g")):find("1,000", 1, true), "a price that may be wrong is not shown")

---- test: a gem that is in the piece cannot be picked again
at_the_bench()
bench.DockedGemGuids = { GEMS[1][ID] }
run(60)
calls = {}
press(tile("66.6 g").w)
run(10)
for _, c in ipairs(calls) do
  assert(not c:find("^OnCompIt"), "picked: " .. c)
end
assert(text_shown("already in this piece"))

---- test: nothing is picked when the game's list and its rows disagree
at_the_bench()
run(60)
ENTRIES()
for i, row in ipairs(list.EntryWidgetPool.ActiveWidgets) do
  row["Item Data"] = GEMS[i + 20]
end -- the rows show other gems
expect_log("rows that agree with the list")
calls = {}
press(tile("66.6 g").w)
run(10)
for _, c in ipairs(calls) do
  assert(not c:find("^OnCompIt"), "picked: " .. c)
end

---- test: a click in the inventory selects that gem, by the game's own number for it
in_the_inventory()
for i = 1, #GEMS do
  page.SortedSourceIndices[i] = 500 + i
end -- the page is sorted, the inventory behind it is not
local clicked
page.ItemLine_ClickByGuid = function(_, guid, source)
  clicked = { guid = guid, source = source }
  page.CurrentItemData = GEMS[1]
end
run(90)
press(tile("66.6 g").w)
run(10)
assert(clicked.guid.A == GEMS[1][ID].A and clicked.source == 501, "number " .. tostring(clicked.source))

---- test: it says so when the game selected another gem
in_the_inventory()
page.ItemLine_ClickByGuid = function()
  page.CurrentItemData = GEMS[5]
end
run(90)
press(tile("66.6 g").w)
run(3)
assert(logged("but the page shows another gem"))

---- test: nothing is picked when the list is in another order
at_the_bench()
run(60)
list.GetItemAt = function()
  return ENT[5]
end -- the entry of some other gem
expect_log("the list is in another order")
calls = {}
press(tile("66.6 g").w)
run(10)
assert(#calls == 0, calls[1])

---- test: sorting
at_the_bench()
run(60)
local function first()
  local best
  for _, t in ipairs(tiles()) do
    if not best or t.y < best.y or t.y == best.y and t.x < best.x then
      best = t
    end
  end
  return tonumber(name(best):match("([%d.]+) g"))
end
press(label("By colour"))
run(3)
press(label("Not grouped"))
run(5)
press(label("Heaviest first"))
run(3)
press(label("Lightest first"))
run(5)
local lightest = first()
press(label("Lightest first"))
run(3)
press(label("Heaviest first"))
run(5)
assert(first() > lightest, "heaviest " .. first() .. ", lightest " .. lightest)
for _, g in ipairs(GEMS) do
  assert(lightest <= tonumber(g[DETAILS].kv.NetWeight) + 0.06, "a lighter one than " .. lightest)
end

---- test: colours
at_the_bench()
run(60)
for gem, colour in pairs({ ["Red Diamond"] = "Red", ["Pink Diamond"] = "Pink", Sapphire = "Blue", Diamond = "White" }) do
  local t
  for _, x in ipairs(tiles()) do
    if name(x):match("^[^/]+") == gem then
      t = x
    end
  end
  on(t.w)
  run(10)
  assert(text_shown("  ·  " .. colour), gem .. " should be " .. colour)
end

---- test: the game's own list comes back when something breaks
at_the_bench()
run(60)
assert(list.op == 0, "hidden while the grid is open")
expect_log("ERROR")
local construct = StaticConstructObject
StaticConstructObject = function()
  error("broken on purpose")
end
add_gem("Perfect Diamond Pear Cut", 902)
run(60)
StaticConstructObject = construct
assert(list.op == 1 and not HOST.inview, "the list is back, the panel is gone")

---- test: after a new level nothing of the old one is touched
at_the_bench()
run(60)
pc.dead, bench.dead, list.dead, HOST.dead = true, true, true, true
MAPHOOK()
run(30)

---- test: another save has its own gems
at_the_bench()
run(60)
assert(tile("66.6 g"))
MAPHOOK()
GEMS[1][DETAILS].kv.NetWeight = "99.900000" -- the same gem number, another weight
HOST.inview = false
run(120)
assert(tile("99.9 g") and not tile("66.6 g"), "the old weight was remembered")

---- test: no grid while the page lies behind another one
at_the_bench()
local switcher, other = cls(widget("CanvasPanel"), "WidgetSwitcher"), widget("CanvasPanel")
switcher.kids, ec.parent = { ec, other }, switcher
switcher.GetActiveWidget = function()
  return other
end
switcher.GetActiveWidgetIndex = function()
  return 1
end
run(60)
assert(#tiles() == 0, "shown over another page")
switcher.GetActiveWidget = function()
  return ec
end
switcher.GetActiveWidgetIndex = function()
  return 0
end
run(60)
assert(#tiles() > 0, "and it comes back")

---- test: the wheel does not zoom the bench while the mouse is on the panel
at_the_bench()
run(60)
assert(not zooms(tiles()[1].w), "a gem")
assert(not zooms(label("All")), "the colours")
assert(not zooms(label("All").parent), "between the buttons")
assert(not zooms(label("Game's list")), "the first line")
press(label("Heaviest first"))
run(3)
assert(not zooms(label("Lightest first")), "an open list")
assert(zooms(beside_the_panel()), "beside the panel")
press(tiles()[1].w)
pawn.CurrentJewelryCompPhantom = piece()
run(30)
assert(zooms(beside_the_panel()), "beside the panel, with a gem in hand")

---- test: two cuts with the same translation stay apart
at_the_bench()
game_cuts("Oval", "Pear", "Mosaic")
local count = { oval = 0, pear = 0 }
for _, g in ipairs(GEMS) do
  local cut = g.full:match(" (%a+) Cut$")
  if (cut == "Oval" or cut == "Pear") and not g.full:find("Double") and mesh_of(g) then
    count[cut:lower()] = count[cut:lower()] + 1
    g.full = g.full:gsub(cut .. " Cut$", "椭圆")
    mesh_of(g).DA_Item.Name = str("椭圆")
  end
end
add_gem("Perfect Musgravite 椭圆", 901) -- has no shape, so it could be either
run(60)
local function same_name()
  press(label("All cuts"))
  run(5)
  local found = {}
  for _, t in ipairs(tiles()) do
    if name(t):find("椭圆", 1, true) then
      found[pictures(t)[1]] = t
    end
  end
  return found
end
for _, cut in ipairs({ "Oval", "Pear" }) do
  press(same_name()["cut-" .. cut .. ".png"].w)
  run(10)
  assert(#tiles() == count[cut:lower()], cut .. ": " .. #tiles() .. " gems, not " .. count[cut:lower()])
  for _, t in ipairs(tiles()) do
    assert(pictures(t)[1] == "cut-" .. cut .. ".png", pictures(t)[1])
  end
  press(label("椭圆  ×"))
  run(5)
end
assert(picture_of("66.6 g") == "cut-Mosaic.png")
press(same_name()["ui-gem.png"].w)
run(10)
assert(#tiles() == 1 and pictures(tiles()[1])[1] == "ui-gem.png", "the gem that could be either has a neutral picture")
press(label("椭圆  ×"))
run(5)
press(label("By colour"))
run(3)
press(label("By cut"))
run(10)
assert(text_shown("椭圆   " .. count.oval) and text_shown("椭圆   " .. count.pear), "a group for each")

---- test: a gem without a shape goes with the cut that is written the same
game_cuts("RoundBrilliant")
at_the_bench()
run(60)
assert(not mesh_of(GEMS[7]) and GEMS[7].full:find("Round Brilliant Cut"))
assert(picture_of("28.9 g") == "cut-RoundBrilliant.png")
press(label("All cuts"))
run(5)
local n = 0
for _, t in ipairs(tiles()) do
  if name(t):find("^Round Brilliant") then
    n = n + 1
  end
end
assert(n == 1, n .. " cuts called Round Brilliant")

---- test: the filter stays on a cut whose shape arrives later
at_the_bench()
add_gem(BOW_TIE, 901)
run(60)
press(label("All cuts"))
run(5)
press(tile("Bow-Tie").w)
run(5)
assert(#tiles() == 1)
add_gem(BOW_TIE, 902, true)
run(200)
assert(#tiles() == 2, #tiles() .. " gems")

---- test: a cut without a name of its own is called what its gems say
for _, g in ipairs(GEMS) do
  if g.full:find("Oval Rose Cut") then
    mesh_of(g).DA_Item.Name = str("")
  end
end
at_the_bench()
run(60)
press(label("All cuts"))
run(5)
assert(tile("Oval Rose"))

---- test: the size on a tile is that of the gem's own shape, whatever it weighs
local function side(grams)
  return image_size(tile("/" .. grams .. " g"))
end
local function shaped(grams, number, x, y, z)
  local gem = add_gem("Perfect Diamond Pear Cut", number, true)
  gem[DETAILS].kv.NetWeight = grams
  mesh_of(gem).Vertices = { { X = -x / 2, Y = 0, Z = 0 }, { X = x / 2, Y = 1, Z = z }, { X = 0, Y = y, Z = 1 } }
end
at_the_bench()
shaped("70.1", 901, 2, 5, 1)
shaped("3.3", 902, 5, 2, 1)
shaped("70.2", 903, 2, 3, 9)
run(60)
assert(side("70.1") == side("3.3"), "the longer side counts, along x or y")
assert(side("70.2") < side("70.1"), "the height does not")
assert(math.abs(side("70.1") - (17 + 45 * (5 / 7.75) ^ 0.75)) < 0.01, side("70.1"))

---- test: a gem without a readable shape gets a size by its weight
at_the_bench()
expect_log("size of a gem")
add_gem("Perfect Diamond Pear Cut", 901)[DETAILS].kv.NetWeight = "3.3"
add_gem("Perfect Diamond Pear Cut", 902)[DETAILS].kv.NetWeight = "70.1"
add_gem("Perfect Diamond Pear Cut", 903, true)[DETAILS].kv.NetWeight = "70.2" -- all corners in one place
local broken = add_gem("Perfect Diamond Pear Cut", 904, true)
broken[DETAILS].kv.NetWeight = "70.3"
mesh_of(broken).Vertices = nil
run(60)
local function side(grams)
  return image_size(tile("/" .. grams .. " g"))
end
assert(side("3.3") < side("70.1") and side("70.1") < 62, side("3.3") .. " and " .. side("70.1"))
assert(math.abs(side("70.2") - side("70.1")) < 0.1 and math.abs(side("70.3") - side("70.1")) < 0.1)

---- test: many gems are not all measured in one frame
at_the_bench()
local clock, spent = os.clock, 0
os.clock = function()
  return clock() + spent
end
for key, mesh in pairs(MESH) do
  MESH[key] = setmetatable({}, {
    __index = function(_, k)
      if k == "Vertices" then
        spent = spent + 0.002
      end
      return mesh[k]
    end,
  })
end
for _ = 1, 200 do
  local before = spent
  run(1)
  assert(spent - before < 0.007, spent - before .. " s in one frame")
end
assert(#tiles() == 106 and spent > 0.2, #tiles() .. " tiles")
