-- The look of the panels: colours, sizes, and UMG's numbers. This file is the same in GemGrid and MeleeStones.
-- Loaded with dofile, it returns a function without arguments. main.lua hands the result to panel.lua, which passes the
-- values on together with its widgets.
return function()
  local M = {}

  function M.rgba(r, g, b, a)
    return { R = r, G = g, B = b, A = a or 1 }
  end
  local rgba = M.rgba

  -- text
  M.WHITE = rgba(0.76, 0.62, 0.44) -- the game's cream
  M.GOLD = rgba(1, 0.86, 0.62) -- the game's brighter text
  M.MUTED = rgba(0.45, 0.37, 0.27) -- small print
  -- lines
  M.BRASS = rgba(0.27, 0.165, 0.092) -- of buttons
  M.BRONZE = rgba(0.42, 0.27, 0.16) -- of panels
  M.RULE = rgba(0.12, 0.075, 0.043) -- between parts
  -- surfaces
  M.DARK = rgba(0.002, 0.0015, 0.001, 0.93) -- behind a panel
  M.CLEAR = rgba(0, 0, 0, 0)
  M.TILE = rgba(0.006, 0.005, 0.004, 0.9) -- buttons
  M.GLOW = rgba(0.09, 0.08, 0.068, 0.9) -- buttons with the mouse on them
  M.TILE_EDGE = rgba(0.05, 0.035, 0.022)
  M.CHOSEN = rgba(1, 0.9, 0.75, 0.07) -- over what is chosen, with a line of GOLD

  M.TILE_W, M.TILE_H = 92, 100 -- a tile with a gem or a cut
  M.GAP = 5 -- between two tiles
  M.LINE = 1.95 -- height of a line of text, by the size of its letters

  -- ESlateVisibility
  M.VISIBLE, M.COLLAPSED = 0, 1
  M.NO_CLICKS = 3 -- HitTestInvisible: clicks go through it and everything in it
  M.NO_CLICKS_SELF = 4 -- SelfHitTestInvisible: clicks go through it, but not through what is in it
  -- others
  M.FILL = 0 -- EHorizontalAlignment, EVerticalAlignment
  M.CENTER = 1 -- ETextJustify
  M.ELLIPSIS = 1 -- ETextOverflowPolicy
  M.NO_CLIPPING, M.CLIP = 0, 1 -- EWidgetClipping
  M.ALWAYS = 1 -- EConsumeMouseWheel
  M.ROUNDED_BOX = 4 -- ESlateBrushDrawType

  return M
end
