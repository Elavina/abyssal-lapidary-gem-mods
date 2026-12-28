-- The state of the open panel: one table with everything about it, which main.lua holds and passes to the other parts.
return function(settings)
  -- Where the panel is on a 1920 x 1080 page, and the button that brings it back. open, cols: the names of its settings
  local SPOTS = {
    bench = { x = 40, y = 372, open = "open", cols = "cols", button = { x = 436, y = 382, w = 96, h = 30 } },
    inventory = { x = 126, y = 338, open = "invopen", cols = "invcols", button = { x = 646, y = 366, w = 84, h = 28 } },
  }

  local M = {}

  -- Outlives the panel, but not the game. colour, cut: only gems of these are shown; choosing: the page with all cuts
  -- is open
  local filter = { colour = nil, cut = nil, choosing = false }
  local panelCount = 0

  -- The state of a new panel. The widgets that are used later on are added to it by the parts that build them.
  function M.new(pc, kind)
    local spot = SPOTS[kind]
    panelCount = panelCount + 1
    return {
      pc = pc, -- the player controller
      kind = kind, -- the page it lies on: "bench" or "inventory"
      number = panelCount,
      isOpen = settings.values[spot.open], -- or only the button that opens it
      ready = false, -- the first tiles are there
      reopen = false, -- to be built anew in the next frame

      -- when to look next: at the page that is open, at the gems the game lists, at the mouse
      nextLook = 0,
      nextRefresh = 0,
      nextPoint = 0,

      -- place and size, see window.lua
      spot = spot,
      scale = 1,
      cols = settings.values[spot.cols],
      height = 590,
      width = 0,
      contentWidth = 0, -- of the tiles
      swatchStep = 0, -- from one colour button to the next, see controls.lua
      dragging = false, -- the player holds the edge
      dragged = false, -- and has just let it go
      scrollGoal = nil, -- where to scroll to
      scrollFrames = 0, -- for how many more frames to do so
      toTop = false, -- scroll there after the next layout
      followed = nil, -- the gem to scroll to after the next layout

      -- the gems, see listing.lua
      ids = {}, -- in the order of the game's list
      isListed = {}, -- by id
      unread = {}, -- ids of gems that are not known yet
      framesWithoutShapes = 0,
      inUse = {}, -- by id: gems that are in the piece
      selected = nil, -- the id of the gem that is selected in the game
      marksState = nil, -- inUse and selected as one text, to see when they change
      showPrices = kind == "inventory",
      pricesChecked = false,

      -- the tiles, see layout.lua and tiles.lua
      filter = filter,
      dirty = false, -- the layout has to be made anew
      marksChanged = false,
      places = {}, -- by id
      tiles = {}, -- by id
      cutTiles = {}, -- by cut
      headings = {},
      toBuild = {}, -- ids of gems whose tiles are still to be built
      count = { shown = 0, listed = 0, paste = 0 },

      -- what the mouse does, see picking.lua and controls.lua
      pointedAt = nil, -- the id of the gem under it
      previewed = nil, -- the id of the gem that the game's preview shows
      note = nil, -- shown in the line below the tiles until the mouse moves on
      openMenu = nil, -- "group" or "sort"
      menuPressed = false, -- the click that is being handled was on the head of a list

      -- what the player carries, see hand.lua
      hand = {},
      isSlim = false, -- the panel is narrow because of that
      wideOffset = 0, -- how far it was scrolled before
      opacity = 1,

      docked = false, -- the page of MeleeStones is open in this panel, see tabs.lua

      -- for the functions of ui, see shared/panel.lua
      buttons = {},
      pictures = {},
      seen = {},
      said = {},
      tints = {},
    }
  end

  return M
end
