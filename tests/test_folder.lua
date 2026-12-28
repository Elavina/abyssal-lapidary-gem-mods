-- Steam in a folder with letters that Lua cannot open files with, such as D:\游戏. The engine can.
-- mods: GemGrid MeleeStones
---- before the mods start
local PREFIX = "D:/游戏/GCMC/Binaries/Win64/"
local open, run_file, find_object = io.open, dofile, StaticFindObject
io.open = function(path, mode)
  if path:find("游戏", 1, true) then
    return nil, "No such file or directory"
  end
  return open(path, mode)
end
function dofile(path)
  assert(not path:find("游戏", 1, true), "cannot open " .. path)
  if not path:find("/main.lua", 1, true) then
    return run_file(path)
  end
  local f = assert(open(path))
  local code = f:read("a")
  f:close()
  return assert(load(code, "@" .. PREFIX .. path))() -- UE4SS opens main.lua itself, and names it by its full path
end
function StaticFindObject(path)
  if not path:find("KismetRendering", 1, true) then
    return find_object(path)
  end
  return {
    __ud = true,
    IsValid = function()
      return true
    end,
    ImportFileAsTexture2D = function(_, _, file)
      assert(file:sub(1, #PREFIX) == PREFIX, "the engine needs the full path: " .. file)
      return find_object(path):ImportFileAsTexture2D(nil, file:sub(#PREFIX + 1))
    end,
  }
end

---- test: both mods start, show their pictures and keep their settings
with_a_piece()
run(60)
assert(#tiles() == 106 and label("Paste stones"))
press(label("Under 12 g"))
run(5)
local f = assert(open(MODS .. "GemGrid/settings.txt"), "settings were not saved")
assert(f:read("a"):find("small=true"))
f:close()
press(label("Paste stones"))
run(20)
press(label("Pick up a stone"))
run(5)
assert(lent() == 1 and open(MODS .. "MeleeStones/lent.txt"))
