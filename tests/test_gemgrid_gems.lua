-- GemGrid: what it knows about gems: cuts, colours, sizes
-- mods: GemGrid
---- shared
local BOW_TIE = "Perfect Musgravite Fancy Bow-Tie Cut" -- the cut Bow-Tie, whose files are called cut-Bow2dTie
local function picture_of(text)
  return pictures(tile(text))[1]
end
-- the actor that keeps the shapes of all gems is not there, or is back
local find_first = FindFirstOf
local function hide_shapes(hidden)
  FindFirstOf = function(class)
    if hidden and class == "BP_FacetStoneSaveActor_C" then
      return null
    end
    return find_first(class)
  end
end
-- how large the gem of this weight is drawn
local function side(grams)
  return image_size(tile("/" .. grams .. " g"))
end

---- test: gem shapes that come late are waited for
at_the_bench()
hide_shapes(true)
game_cuts("Mosaic")
run(60)
assert(#tiles() == 0, "no gems without their shapes yet")
hide_shapes(false)
run(120)
assert(#tiles() == 106)
assert(picture_of("66.6 g") == "cut-Mosaic.png", picture_of("66.6 g"))

---- test: without any gem shapes the grid opens after a while
at_the_bench()
hide_shapes(true)
run(300)
assert(tile("Musgravite"), "gems whose cut is known are shown")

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

---- test: another save has its own gems
at_the_bench()
run(60)
assert(tile("66.6 g"))
MAPHOOK()
GEMS[1][DETAILS].kv.NetWeight = "99.900000" -- the same gem number, another weight
HOST.inview = false
run(120)
assert(tile("99.9 g") and not tile("66.6 g"), "the old weight was remembered")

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
assert(side("3.3") < side("70.1") and side("70.1") < 62, side("3.3") .. " and " .. side("70.1"))
assert(math.abs(side("70.2") - side("70.1")) < 0.1 and math.abs(side("70.3") - side("70.1")) < 0.1)
