-- What lies where on the page of the paste stones, in the tab in GemGrid's panel and in a window of its own.
--
-- Both functions return the parts that change later:
--   swatches  a button for each mineral, with mineral, and line: the frame of the chosen one
--   cuts      a button for each cut, with index, line, tints: its images in the colour of the mineral, and shade: over
--             a cut that the player has no gem of
--   sizes     a button for each size, with index and line
--   again     the button "Keep placing"
--   info      a text
-- They take actions: what the buttons do, see window.lua.
return function(ui, settings, stock)
  local at, box, text = ui.at, ui.box, ui.text
  local UNAVAILABLE = ui.rgba(0, 0, 0, 0.7)

  -- a tile with a cut: its size, the middle and the size of the gem, and the place and size of its small side view
  local LARGE =
    { w = ui.TILE_W, h = ui.TILE_H, gemY = 35, gem = 50, sideRight = 13, sideY = 11, side = 22, named = true }
  local SMALL = { w = 62, h = 62, gemY = 31, gem = 42, sideRight = 10, sideY = 9, side = 17, named = false }

  local M = {}

  local function newParts()
    return { swatches = {}, cuts = {}, sizes = {} }
  end

  -- a frame around the chosen one of several buttons
  local function chosenLine(canvas, x, y, w, h)
    local line = box(canvas, ui.CHOSEN, ui.GOLD, 1, 0)
    at(canvas, line, x, y, w, h)
    return line
  end

  -- Returns where the rows end.
  local function addSwatches(parts, page, x0, y0, width, size, action)
    local perRow = math.floor((width + size.gap) / (size.w + size.gap))
    local rows = 0
    for i, mineral in ipairs(stock.minerals) do
      local column, row = (i - 1) % perRow, (i - 1) // perRow
      local x, y = x0 + column * (size.w + size.gap), y0 + row * (size.h + size.gap)
      local color = ui.rgba(mineral.color[1], mineral.color[2], mineral.color[3])
      local line = box(page, ui.CLEAR, ui.GOLD, 1, 0)
      at(page, line, x - 2, y - 2, size.w + 4, size.h + 4)
      local button = ui.rawButton(page, color, ui.BRASS, color)
      at(page, button, x, y, size.w, size.h)
      parts.swatches[i] = ui.register({ w = button, mineral = mineral, run = action, line = line })
      rows = row + 1
    end
    return y0 + rows * (size.h + size.gap)
  end

  local function addCut(parts, page, index, x, y, tile, action)
    local cut = settings.CUTS[index]
    local w, h = tile.w, tile.h
    local button = ui.rawButton(page, ui.TILE, ui.TILE_EDGE, ui.GLOW)
    local inside = ui.frame(button)
    local white = { 1, 1, 1 }
    local tints = {
      ui.gemImage(inside, cut.picture, white, w / 2, tile.gemY, tile.gem),
      ui.gemImage(inside, cut.picture .. "-side", white, w - tile.sideRight, tile.sideY, tile.side),
    }
    if tile.named then
      local label = text(inside, 8, ui.WHITE, cut.name)
      label:SetJustification(ui.CENTER)
      label:SetAutoWrapText(true)
      at(inside, label, 2, 66, w - 4, 32)
    end
    local shade = box(inside, UNAVAILABLE, nil, 0, 0)
    at(inside, shade, 0, 0, w, h)
    local line = chosenLine(inside, 0, 0, w, h)
    at(page, button, x, y, w, h)
    parts.cuts[index] =
      ui.register({ w = button, index = index, run = action, tints = tints, shade = shade, line = line })
  end

  local function addSize(parts, page, index, x, y, w, h, action)
    local button = ui.wordButton(page, x, y, w, h, string.format("%g g", settings.SIZES[index]), action, 10)
    button.index = index
    button.line = chosenLine(page, x, y, w, h)
    parts.sizes[index] = button
  end

  local function addRule(page, x, y, w)
    at(page, box(page, ui.RULE), x, y, w, 1)
  end

  -- in GemGrid's panel, which gives the room, the frame and the title
  function M.forTab(page, width, actions)
    local parts = newParts()
    local narrow = width < 420
    local x, y = 2, 2

    at(page, text(page, 11, ui.WHITE, "Colour"), x, y, 90, 22)
    local swatch = { w = narrow and 21 or 25, h = 20, gap = 7 }
    y = addSwatches(parts, page, x + 2, y + 28, width - 4, swatch, actions.chooseMineral) + 12
    addRule(page, x, y, width - 4)
    y = y + 6

    local cutStep = ui.TILE_W + ui.GAP
    local cutsWidth = #settings.CUTS * cutStep
    local sizesX, sizesWidth = x + cutsWidth + 6, math.min(150, width - cutsWidth - 12)
    at(page, text(page, 11, ui.WHITE, "Cut"), x, y, 90, 22)
    at(page, text(page, 11, ui.WHITE, "Size"), sizesX, y, 90, 22)
    y = y + 28
    for index = 1, #settings.CUTS do
      addCut(parts, page, index, x + (index - 1) * cutStep, y, LARGE, actions.chooseCut)
    end
    for index = 1, #settings.SIZES do
      addSize(parts, page, index, sizesX, y + (index - 1) * 35, sizesWidth, 30, actions.chooseSize)
    end
    y = y + ui.TILE_H + 16
    addRule(page, x, y, width - 4)
    y = y + 14

    local pickUpWidth = math.min(330, width * 0.62)
    local againWidth = math.min(190, width - pickUpWidth - 14)
    ui.wordButton(page, x, y, pickUpWidth, 36, "Pick up a stone", actions.pickUp, 12)
    parts.again =
      ui.wordButton(page, x + pickUpWidth + 8, y, againWidth, 36, "", actions.switchAgain, narrow and 8 or 10)
    y = y + 46
    parts.info = text(page, 10, ui.MUTED, "")
    parts.info:SetAutoWrapText(true)
    at(page, parts.info, x, y, width - 6, 44)
    return parts
  end

  function M.forWindow(page, width, height, actions)
    local parts = newParts()
    ui.plain(page, "ui-line", 0, 0, width, 2, ui.BRONZE)
    ui.plain(page, "ui-line", 0, height - 2, width, 2, ui.BRONZE)
    ui.plain(page, "ui-diamond", width / 2 - 9, -10, 18, 18, ui.BRONZE)
    at(page, text(page, 12, ui.GOLD, "Paste stones"), 12, 8, 200, 24)
    ui.wordButton(page, width - 72, 9, 60, 21, "Close", actions.closeWindow, 8)

    addSwatches(parts, page, 12, 38, width - 24, { w = 20, h = 17, gap = 5 }, actions.chooseMineral)
    for index = 1, #settings.CUTS do
      addCut(parts, page, index, 11 + (index - 1) * 68, 112, SMALL, actions.chooseCut)
    end
    for index = 1, #settings.SIZES do
      addSize(parts, page, index, 220 + (index - 1) * 57, 112, 52, 27, actions.chooseSize)
    end

    parts.again = ui.wordButton(page, 220, 146, 166, 28, "", actions.switchAgain, 9)
    ui.wordButton(page, 11, 182, width - 22, 27, "Pick up a stone", actions.pickUp, 10)
    parts.info = text(page, 9, ui.MUTED, "")
    ui.oneLine(parts.info)
    at(page, parts.info, 12, height - 24, width - 24, 18)
    return parts
  end

  return M
end
