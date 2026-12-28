-- GemGrid: the pictures of cuts, drawn in the background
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

---- test: a cut that the game has destroyed is left out
pc.Pawn = null
game_cuts("Mosaic", "Pear")
CUTS[2].dead = true
run(60)
assert(icon("cut-Pear.png") and not icon("cut-Mosaic.png"))
