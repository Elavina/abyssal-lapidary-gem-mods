-- MeleeStones 1.0.4 by Elavina, for Abyssal Lapidary 1.0.8, UE4SS 4.0.0
-- Jewellery Bench: small paste stones for pave work, free of charge.
--   * They are the game's own paste (imitation) stones, the kind it makes when a design needs gems you do not have.
--     This mod asks the game to make one, in a cut that you own a gem of, no heavier than MAX_GRAMS.
--   * Your gems are only looked at: a stone is made from a copy, and nothing is paid.
--   * The bench only places gems that it can take out of the inventory. So the stone in hand is in there until it is
--     placed, and is taken out again when it is put down. Should one be left behind (say the game was closed), it goes
--     when this panel is next opened.
--   * What is written: the shape of each stone goes where the game keeps the shapes of all gems, as it must for the
--     stone to be seen. The shape of a stone that was not placed is taken out again. Everything else is up to the game,
--     the save included.
--   * In its own folder it writes settings.txt, and lent.txt: the numbers of its own stones, so that it never takes
--     back any other.
--   * If the mod GemGrid is there, the stones are a tab in its panel. Otherwise they have a small window of their own.
--   * No hooks and no keys.
--
-- This file starts the mod and holds its loop. The other files in this folder each return a function that takes what
-- the file needs and returns its part of the mod, a table.

local VERSION = "1.0.4"
local EVERY = { player = 1, bench = 0.05 } -- seconds between two looks at: the player, the bench
local GRID_PATIENCE = 0.4 -- seconds: for GemGrid's panel to come, before the stones get a window of their own

local FOLDER = (debug.getinfo(1, "S").source:gsub("^@", "")):match("^(.*)[\\/][Ss]cripts[\\/]")
  or "ue4ss/Mods/MeleeStones"
local PICTURES = FOLDER .. "/icons/" -- for the engine, which takes this path as it is
-- UE4SS gives the path in UTF-8, but Lua opens files in the letters of the player's Windows: with Steam in a folder
-- such as D:\游戏 it finds nothing. The game runs in the folder of its exe, and the rest of the way from there has
-- plain letters only.
do
  local here = io.open(FOLDER .. "/Scripts/main.lua", "r")
  if here then
    here:close()
  else
    FOLDER = FOLDER:match("^.*[\\/][Ww]in64[\\/](.*)$") or FOLDER
  end
end

---------------------------------------------------------------- the parts, each after those it needs

local function part(name, ...)
  return dofile(FOLDER .. "/Scripts/" .. name .. ".lua")(...)
end

local game = part("game", "MeleeStones")
local settings = part("settings", game, FOLDER)
local gemgrid = part("gemgrid", game)
local workbench = part("workbench", game)
local inventory = part("inventory", game, workbench, FOLDER)
local stock = part("stock", game, settings, workbench)
local maker = part("maker", game, workbench, inventory)
local hand = part("hand", game, settings, workbench, inventory, stock, maker)

local window -- the widgets ask it for the open panel
local ui = part("panel", part("panel_look"), game, PICTURES, function()
  return window.panel
end)
local layout = part("layout", ui, settings, stock)
window = part("window", game, settings, workbench, inventory, stock, hand, ui, layout)

---------------------------------------------------------------- every frame

local nextLook = 0 -- when to look at the player or the bench again
local listHiddenAt = 0 -- when the bench's gem list was last not on the screen
local broken = false -- after an error, until the bench is left

local function hasPlayer(now)
  if workbench.hasPlayer() then
    return true
  end
  if now < nextLook then
    return false
  end
  nextLook = now + EVERY.player
  if not workbench.findPlayer() then
    return false
  end
  nextLook = 0
  return true
end

local function sayNothingIsHere()
  game.tell("MeleeStones.alive", 0)
  game.tell("MeleeStones.busy", false)
end

-- A stone still in hand goes back where it came from.
local function clearHand()
  hand.drop()
  stock.forget()
end

local function frame()
  local now = os.clock()
  window.forgetIfGone()
  if not hasPlayer(now) then
    return
  end
  if window.runClicks() then
    window.close() -- it comes back below, built anew
    nextLook = 0
  end
  local gridIsThere = gemgrid.isThere()
  local tab = gridIsThere and gemgrid.tab() or nil
  if tab then
    window.fadeWith(tab)
  end
  if now < nextLook then
    return
  end
  nextLook = now + EVERY.bench

  local bench, pawn = workbench.find()
  if not bench then
    clearHand()
    window.close()
    sayNothingIsHere()
    broken = false
    return
  end
  if broken then
    return
  end
  local listIsShown = workbench.showsGems(bench, gemgrid.isThere)
  if listIsShown then
    game.tell("MeleeStones.alive", now)
  end
  hand.watch(bench, pawn, now)
  game.tell("MeleeStones.busy", hand.isBusy())

  if not listIsShown then
    listHiddenAt = now
    window.close()
    return
  end
  if not gridIsThere and now - listHiddenAt < GRID_PATIENCE then
    return
  end
  if gridIsThere and not tab then -- another of its tabs is open
    window.close()
    return
  end
  window.openAt(bench, tab)
  game.tell("MeleeStones.hover", window.isHovered())
  window.refresh()
end

---------------------------------------------------------------- the start

settings.load()
inventory.loadLent()

-- Everything from the old level is gone, and nothing of it may be touched any more.
RegisterLoadMapPreHook(function()
  window.forget()
  hand.forget()
  stock.forget()
  inventory.forget()
  workbench.forget()
  broken = false
end)

local isOnlyCopy = game.onlyCopy()
LoopInGameThreadWithDelay(1, function()
  if not isOnlyCopy() then
    pcall(clearHand)
    pcall(window.close)
    return
  end
  local ok, err = pcall(frame)
  if not ok then
    game.log("ERROR at '" .. maker.step .. "': " .. tostring(err))
    broken = true
    pcall(window.close)
    pcall(clearHand)
    sayNothingIsHere()
  end
end)
game.log("ready, version " .. VERSION)
