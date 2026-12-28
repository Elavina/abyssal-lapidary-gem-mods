-- GemGrid 1.0.6 by Elavina, for Abyssal Lapidary 1.0.8, UE4SS 4.0.0
-- Jewellery Bench, gem case, inventory and auction: shows the faceted gems as a grid of pictures in their true base
-- colour, instead of the text list.
--   * The game's own list stays underneath and is one click away ("Game's list").
--   * Clicking a tile runs the same game function as clicking that gem's row, resting on it shows the game's own
--     preview.
--   * While a gem is being carried the panel is only as wide as the game's own list, and see-through until the mouse is
--     on it.
--   * It never writes to the save, adds no items, hooks nothing and uses no keys. In its own folder it writes
--     settings.txt, and the pictures of all cuts, which it draws from the shapes in the game's files.
--   * If the mod MeleeStones is there, its paste stones get a tab in this panel.
--
-- This file loads the others, and holds the loop and the outline of a frame.

local VERSION = "1.0.6"
-- seconds between two looks at: the player, where the player is, the game's list of gems, what the mouse is on
local EVERY = { player = 1, place = 0.1, list = 0.4, mouse = 0.04 }
local TILES_A_FRAME = 8 -- how many tiles are built in one frame

local FOLDER = (debug.getinfo(1, "S").source:gsub("^@", "")):match("^(.*)[\\/][Ss]cripts[\\/]") or "ue4ss/Mods/GemGrid"
local ENGINE_PICTURES = FOLDER .. "/icons/" -- for the engine, which takes this path as it is
-- UE4SS gives the path in UTF-8, but Lua opens files in the letters of the player's Windows: with Steam in a folder
-- such as D:\游戏 it finds nothing. The game runs in the folder of its exe, and the rest of the way from there has plain
-- letters only.
do
  local here = io.open(FOLDER .. "/Scripts/main.lua", "r")
  if here then
    here:close()
  else
    FOLDER = FOLDER:match("^.*[\\/][Ww]in64[\\/](.*)$") or FOLDER
  end
end

---------------------------------------------------------------- the parts of the mod

-- WorkshopLoader runs all mods in one Lua state, where require could find the file of another mod.
local function part(name)
  return dofile(FOLDER .. "/Scripts/" .. name .. ".lua")
end

local panel -- the open panel, or nil; see state.lua for what is in it

-- each gets the parts it uses, so none can use one that comes after it
local game = part("game")("GemGrid")
local settings = part("settings")(game, FOLDER)
local state = part("state")(settings)
local gems = part("gems")(game)
local drawer = part("drawer")(part("png"), part("shape"))
local pictures = part("pictures")(game, FOLDER, ENGINE_PICTURES, drawer, gems)
local ui = part("panel")(part("panel_look")(), game, ENGINE_PICTURES, function()
  return panel
end, pictures.insteadOf)
local pages = part("pages")(game)
local picking = part("picking")(game, ui, gems, pages)
local controls = part("controls")(ui, settings, gems)
local tiles = part("tiles")(game, ui, gems, pictures, controls, picking)
local layout = part("layout")(ui, settings, gems, controls, tiles)
local listing = part("listing")(game, gems)
local tabs = part("tabs")(game, ui, settings, controls)
local window = part("window")(game, ui, settings, pages, controls, tabs, tiles, picking)
local hand = part("hand")(game, settings, pages, window)

local alive, try, log = game.alive, game.try, game.log

---------------------------------------------------------------- opening and closing

local player -- the player controller
local nextLook = 0 -- when to look for the player, or for a page to open the panel on
local broken = false -- stopped after an error, until the page is left

local function open(kind, page, pageWindow)
  panel = state.new(player, kind) -- before anything is built, as ui builds for the open panel
  window.open(panel, page, pageWindow)
end

local function close()
  if panel then
    window.close(panel)
    panel = nil
  end
end

---------------------------------------------------------------- every frame

local function findPlayer(now)
  if alive(player) then
    return true
  end
  player = nil
  if now < nextLook then
    return false
  end
  nextLook = now + EVERY.player
  local found = FindFirstOf("BP_GCMCPlayerController_C")
  if not alive(found) then
    return false
  end
  player, nextLook = found, 0
  if panel then
    panel.pc = player
  end
  return true
end

local function runClicks()
  for _, button in ipairs(ui.clicks()) do
    if panel.ready or not panel.isOpen then
      panel.note, panel.menuPressed = nil, false
      button.run(panel, button)
      if not panel.menuPressed then
        panel.openMenu = nil -- any other click closes an open list
      end
    end
    if panel.reopen then
      break
    end
  end
  if panel.reopen then
    close()
    nextLook = 0
  end
end

-- Opens the panel, closes it, or keeps it up to date with the page. Is there a panel to go on with in this frame?
local function followPage(now)
  if not panel then
    if now < nextLook then
      return false
    end
    nextLook = now + EVERY.place
  end
  local kind, page, pageWindow = pages.find(player)
  if not page then
    close()
    broken = false
    return false
  end
  if broken then
    return false
  end
  if panel and panel.kind ~= kind then
    close()
  end
  if not kind then
    return false
  end
  if not panel then
    open(kind, page, pageWindow)
  end
  panel.nextLook = now + EVERY.place
  if not panel.isOpen then
    return true
  end
  if now >= panel.nextRefresh or panel.hand.carrying then
    panel.nextRefresh = now + EVERY.list
    listing.refresh(panel, page)
  end
  if panel.ready then
    if kind == "bench" then
      hand.update(panel, page, now)
    end
    window.finishDrag(panel, page)
  end
  return true
end

local function readNewGems()
  local kind, page = pages.find(player)
  if kind == panel.kind then
    listing.readNew(panel, page)
  end
end

local function updateTiles()
  if panel.dirty then
    layout.arrange(panel)
    window.scrollAfterLayout(panel)
  end
  window.scroll(panel)
  for _ = 1, math.min(TILES_A_FRAME, #panel.toBuild) do
    tiles.build(panel, gems.get(table.remove(panel.toBuild, 1)))
    panel.marksChanged = true
  end
  panel.ready = true
  if panel.marksChanged then
    panel.marksChanged = false
    tiles.updateMarks(panel)
  end
end

local function frame()
  local now = os.clock()
  if panel and not (alive(panel.host) and panel.host:IsInViewport()) then
    panel = nil -- gone with its page: nothing of it may be touched any more
  end
  if not findPlayer(now) then
    return
  end
  try("drawing pictures", pictures.draw, now, panel)
  if panel then
    runClicks()
  end
  if not panel or now >= panel.nextLook then
    if not followPage(now) then
      return
    end
  end
  if not panel.isOpen then
    return
  end
  tabs.update(panel)
  controls.updateMenus(panel)
  window.drag(panel)
  tabs.publish(panel, now)
  if #panel.unread > 0 then
    readNewGems()
    return
  end
  updateTiles()
  if now >= panel.nextPoint and not panel.docked then
    panel.nextPoint = now + EVERY.mouse
    picking.followMouse(panel)
  end
  hand.fade(panel)
end

---------------------------------------------------------------- start

settings.load()

RegisterLoadMapPreHook(function() -- everything from the old level is gone, and another save may be loaded
  panel, player, broken = nil, nil, false
  gems.forget()
end)

local isOnlyCopy = game.onlyCopy()
LoopInGameThreadWithDelay(1, function()
  if not isOnlyCopy() then
    pcall(close)
    panel = nil
    return
  end
  local ok, err = pcall(frame)
  if not ok then
    log("ERROR " .. tostring(err))
    broken = true
    pcall(close)
    panel = nil
  end
end)

log("ready, version " .. VERSION)
