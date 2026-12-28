-- The tiles: one for each gem, and one for each cut on the page where a cut is chosen.
return function(game, ui, gems, pictures, controls, picking)
  local at, box, text, plain, show, rgba = ui.at, ui.box, ui.text, ui.plain, ui.show, ui.rgba
  local TILE_W, TILE_H, COLLAPSED = ui.TILE_W, ui.TILE_H, ui.COLLAPSED
  local SHADE = rgba(0, 0, 0, 0.66) -- over a gem that is in the piece
  local CUT_COLOR = { 0.75, 0.72, 0.66 } -- the gems in the list of cuts
  local DENSITY = 2.7 -- grams in a cube with sides of one unit of the game, for most gems

  -- by quality; the game's own colours replace these, see readQualityColours
  local qualityColors = {
    { 0.20, 0.20, 0.20 },
    { 0.30, 0.32, 0.28 },
    { 0.03, 0.20, 0.55 },
    { 0.28, 0.04, 0.60 },
    { 0.75, 0.55, 0.02 },
    { 0.70, 0.02, 0.02 },
  }

  local M = {}

  function M.readQualityColours(pc)
    game.try("quality colours", function()
      local library = game.find(game.LIB)
      for quality = 1, #qualityColors do
        local color = library:GetMineralQualityColor(quality, pc)
        color = color.SpecifiedColor or color
        if color.R + color.G + color.B > 0.02 then
          qualityColors[quality] = { color.R, color.G, color.B }
        end
      end
    end)
  end

  ---------------------------------------------------------------- text that fits

  -- how wide the characters from the space to the ~ are in the game's font, in thousandths of its size
  -- stylua: ignore
  local ADVANCE = {
    253, 335, 417, 598, 573, 948, 792, 218, 385, 385, 482, 593, 332, 359, 332, 380, -- space to /
    578, 468, 579, 578, 577, 579, 579, 571, 579, 582, 332, 332, 593, 593, 593, 455, -- 0 to ?
    946, 735, 692, 697, 781, 660, 640, 750, 860, 417, 418, 752, 635, 990, 807, 777, -- @ to O
    660, 777, 736, 584, 680, 809, 725, 1075, 715, 695, 617, 360, 380, 360, 593, 580, -- P to _
    442, 573, 658, 554, 646, 562, 396, 584, 677, 342, 325, 632, 346, 994, 674, 612, -- ` to o
    657, 626, 484, 488, 382, 667, 565, 859, 584, 570, 509, 378, 328, 378, 593, -- p to ~
  }

  local function advanceOf(code)
    if ADVANCE[code - 31] then
      return ADVANCE[code - 31]
    elseif code < 0x2000 then
      return 560
    elseif code < 0x2E80 then
      return 300 -- punctuation
    end
    return 1000 -- Chinese, Japanese, Korean
  end

  -- the largest size, up to most, at which this fits into so many units
  local function fittingSize(s, most, width)
    local sum = 0
    for _, code in utf8.codes(s) do
      sum = sum + advanceOf(code) - 12
    end
    local size = width / (sum / 1000 * 4 / 3)
    return math.min(most, math.max(5.5, math.floor(size * 10) / 10))
  end

  local function caption(canvas, s, x, y, w, size, color)
    local widget = text(canvas, size, color, s)
    widget:SetJustification(ui.CENTER)
    ui.oneLine(widget)
    at(canvas, widget, x, y, w, size * 2)
    return widget
  end

  ---------------------------------------------------------------- a gem

  -- How large to draw a gem. A pear of 118 g has a side of 7.7; without a shape it is estimated from the cut and the
  -- weight.
  local function imageSize(gem, length)
    local side = gem.side or length * (math.max(gem.weight, 0.1) / DENSITY) ^ (1 / 3)
    return math.min(62, 17 + 45 * (side / 7.75) ^ 0.75)
  end

  -- the quality at the bottom, like the rows of the game's list
  local function addQuality(canvas, quality)
    local color = qualityColors[quality]
    if color then
      local r, g, b = color[1], color[2], color[3]
      plain(canvas, "ui-tint", 1, TILE_H - 46, TILE_W - 2, 45, rgba(r, g, b, 0.34))
      at(canvas, box(canvas, rgba(r, g, b)), 1, TILE_H - 3, TILE_W - 2, 2)
    end
  end

  local function addCaptions(canvas, gem, withPrice)
    local name = gem.isPaste and gem.mineral .. " (paste)" or gem.mineral
    local size = fittingSize(name, 9, TILE_W - 5)
    caption(canvas, name, 0, 65 + (9 - size) * 0.8, TILE_W, size, ui.WHITE)
    local weight = string.format("%.1f g", gem.weight)
    if withPrice then
      caption(canvas, weight .. "  ·  " .. gems.priceText(gem), 1, 80, TILE_W - 2, 7, ui.MUTED)
    else
      caption(canvas, weight, 1, 79, TILE_W - 2, 8, ui.MUTED)
    end
  end

  -- what lies over a gem that is in the piece, and over the one that is selected; hidden until updateMarks
  local function addMarks(panel, canvas)
    local shade = box(canvas, SHADE, nil, 0, 0)
    at(canvas, shade, 0, 0, TILE_W, TILE_H)
    local word = caption(canvas, "in use", 2, 26, TILE_W - 4, 10, ui.GOLD)
    local selection = box(canvas, ui.CHOSEN, ui.GOLD, 1, 0)
    at(canvas, selection, 0, 0, TILE_W, TILE_H)
    for _, widget in ipairs({ shade, word, selection }) do
      widget:SetVisibility(COLLAPSED)
      panel.seen[widget] = COLLAPSED
    end
    return shade, word, selection
  end

  -- Builds the tile of a gem at the place that layout.lua gave it, instead of the one it may have.
  function M.build(panel, gem)
    local old = panel.tiles[gem.id]
    if old then
      old.w:RemoveFromParent()
    end
    local picture, length = pictures.of(gem.cut)
    local widget = ui.rawButton(panel.content, ui.TILE, ui.TILE_EDGE, ui.GLOW)
    local canvas = ui.frame(widget)
    addQuality(canvas, gem.quality)
    ui.gemImage(canvas, picture, gem.color, TILE_W / 2, 35, imageSize(gem, length))
    ui.gemImage(canvas, picture .. "-side", gem.color, TILE_W - 13, 11, 22)
    addCaptions(canvas, gem, panel.showPrices)
    local shade, word, selection = addMarks(panel, canvas)
    local tile = ui.register({
      w = widget,
      id = gem.id,
      picture = pictures.of(gem.cut), -- asked again: the picture may just have turned out to be damaged
      run = picking.pick,
      shade = shade,
      word = word,
      selection = selection,
    })
    local place = panel.places[gem.id]
    if place then
      tile.x, tile.y = place.x, place.y
    end
    tile.slot = at(panel.content, widget, tile.x or 0, tile.y or 0, TILE_W, TILE_H)
    show(widget, place ~= nil and not panel.filter.choosing, ui.VISIBLE)
    panel.tiles[gem.id] = tile
  end

  function M.updateMarks(panel)
    for id, tile in pairs(panel.tiles) do
      show(tile.shade, panel.inUse[id])
      show(tile.word, panel.inUse[id])
      show(tile.selection, id == panel.selected)
    end
  end

  ---------------------------------------------------------------- a cut

  function M.buildCut(panel, cut)
    local old = panel.cutTiles[cut]
    if old then
      old.w:RemoveFromParent()
    end
    local picture = pictures.of(cut)
    local widget = ui.rawButton(panel.content, ui.TILE, ui.TILE_EDGE, ui.GLOW)
    local canvas = ui.frame(widget)
    ui.gemImage(canvas, picture, CUT_COLOR, TILE_W / 2, 30, 44)
    ui.gemImage(canvas, picture .. "-side", CUT_COLOR, TILE_W - 13, 11, 22)
    local title = text(canvas, 8, ui.WHITE, gems.cutTitle(cut))
    title:SetJustification(ui.CENTER)
    title:SetAutoWrapText(true)
    at(canvas, title, 2, 55, TILE_W - 4, 30)
    local count = caption(canvas, "", 2, 85, TILE_W - 4, 7, ui.MUTED)
    local tile = ui.register({
      w = widget,
      cut = cut,
      picture = pictures.of(cut), -- asked again, as above
      run = controls.chooseCut,
      count = count,
    })
    tile.slot = at(panel.content, widget, 0, 0, TILE_W, TILE_H)
    panel.cutTiles[cut] = tile
  end

  ---------------------------------------------------------------- both

  -- is there no tile yet, or one without the picture that the cut has by now
  function M.isOutdated(tile, cut)
    return not tile or tile.picture ~= pictures.of(cut)
  end

  function M.move(tile, x, y)
    if tile.x ~= x or tile.y ~= y then
      tile.x, tile.y = x, y
      tile.slot:SetPosition({ X = x, Y = y })
    end
  end

  return M
end
