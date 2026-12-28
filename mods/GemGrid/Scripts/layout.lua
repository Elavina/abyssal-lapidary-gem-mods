-- Which gems are shown and where: filters, groups, sorts and places them.
return function(ui, settings, gems, controls, tiles)
  local show = ui.show
  local STEP_X, STEP_Y = ui.TILE_W + ui.GAP, ui.TILE_H + ui.GAP -- from one tile to the next
  local HEADING_H = 26 -- a heading between the tiles
  local GROUP_GAP = 5 -- more room above a heading

  local familyRank = {}
  for i, family in ipairs(gems.FAMILIES) do
    familyRank[family.name] = i
  end

  -- What to sort by, the smallest first. Gems that are alike in this go by their hue.
  local SORT_KEYS = {
    heavy = function(gem)
      return -gem.weight, 0
    end,
    light = function(gem)
      return gem.weight, 0
    end,
    quality = function(gem)
      return -gem.quality, -gem.weight
    end,
    price = function(gem)
      return -gem.price, 0
    end,
  }

  local M = {}

  ---------------------------------------------------------------- which gems

  local function addOne(counts, key)
    counts[key] = (counts[key] or 0) + 1
  end

  -- Gives the gems to show, and how many there would be of each colour and of each cut if that filter were off.
  local function filterGems(panel)
    local shown, colourCount, cutCount = {}, {}, {}
    local count = { listed = 0, paste = 0 }
    local colour, cut = panel.filter.colour, panel.filter.cut
    for _, id in ipairs(panel.ids) do
      local gem = gems.get(id)
      -- the bench lists the paste stones of the piece; they cannot be picked again
      if gem and gem.isPaste and panel.kind == "bench" then
        if panel.inUse[id] then
          count.paste = count.paste + 1
        end
      elseif gem then
        count.listed = count.listed + 1
        if not settings.values.small or gem.weight < settings.SMALL then
          local rightColour = not colour or gem.family == colour
          local rightCut = not cut or gem.cut == cut
          if rightCut then
            addOne(colourCount, gem.family)
          end
          if rightColour then
            addOne(cutCount, gem.cut)
          end
          if rightColour and rightCut then
            shown[#shown + 1] = gem
          end
        end
      end
    end
    count.shown = #shown
    panel.count = count
    return shown, colourCount, cutCount
  end

  local function sortedCuts(cutCount)
    local cuts = {}
    for cut in pairs(cutCount) do
      cuts[#cuts + 1] = cut
    end
    table.sort(cuts, function(a, b)
      local titleA, titleB = gems.cutTitle(a), gems.cutTitle(b)
      if titleA ~= titleB then
        return titleA < titleB
      end
      return a < b
    end)
    return cuts
  end

  ---------------------------------------------------------------- in which order

  -- gives a function that says of a gem which group it is in, as a number, and the title of that group
  local function grouping(cuts)
    if settings.values.group == "colour" then
      return function(gem)
        return familyRank[gem.family], gem.family
      end
    end
    if settings.values.group == "cut" then
      local cutRank = {}
      for i, cut in ipairs(cuts) do
        cutRank[cut] = i
      end
      return function(gem)
        return cutRank[gem.cut], gems.cutTitle(gem.cut)
      end
    end
    return function()
      return 0, nil
    end
  end

  local function sortGems(shown, groupOf)
    local sortKey = SORT_KEYS[settings.values.sort]
    local keys = {}
    for _, gem in ipairs(shown) do
      local group = groupOf(gem)
      local first, second = sortKey(gem)
      keys[gem] = { group, first, second, gem.hue, gem.id }
    end
    table.sort(shown, function(a, b)
      local keyA, keyB = keys[a], keys[b]
      for i = 1, #keyA do
        if keyA[i] ~= keyB[i] then
          return keyA[i] < keyB[i]
        end
      end
      return false
    end)
  end

  ---------------------------------------------------------------- at which place

  local function placeHeading(panel, number, title, y)
    local heading = panel.headings[number]
    if not heading then
      heading = { text = ui.text(panel.content, 11, ui.WHITE), line = ui.box(panel.content, ui.RULE) }
      heading.textSlot = ui.at(panel.content, heading.text, 2, y, 400, 22)
      heading.lineSlot = ui.at(panel.content, heading.line, 0, y + 21, panel.contentWidth, 1)
      panel.headings[number] = heading
    end
    heading.textSlot:SetPosition({ X = 2, Y = y })
    heading.lineSlot:SetPosition({ X = 0, Y = y + 21 })
    heading.lineSlot:SetSize({ X = panel.contentWidth, Y = 1 })
    ui.say(heading.text, title)
    show(heading.text, true)
    show(heading.line, true)
  end

  local function hideHeadings(panel, first)
    for i = first, #panel.headings do
      show(panel.headings[i].text, false)
      show(panel.headings[i].line, false)
    end
  end

  -- the page where a cut is chosen; gives the height of it all and the number of headings
  local function placeCuts(panel, cuts, cutCount)
    for i, cut in ipairs(cuts) do
      if tiles.isOutdated(panel.cutTiles[cut], cut) then
        tiles.buildCut(panel, cut)
      end
      local tile, count = panel.cutTiles[cut], cutCount[cut]
      ui.say(tile.count, count .. (count == 1 and " gem" or " gems"))
      local column, row = (i - 1) % panel.cols, (i - 1) // panel.cols
      tiles.move(tile, column * STEP_X, HEADING_H + row * STEP_Y)
    end
    placeHeading(panel, 1, "Choose a cut", 0)
    return HEADING_H + math.ceil(#cuts / panel.cols) * STEP_Y, 1
  end

  -- Gives the height of it all and the number of headings. Tiles that are missing are built over the next frames.
  local function placeGems(panel, shown, groupOf)
    local groupCount = {}
    for _, gem in ipairs(shown) do
      addOne(groupCount, (groupOf(gem)))
    end
    local y, column, headings, lastGroup = 0, 0, 0, nil
    for _, gem in ipairs(shown) do
      local group, title = groupOf(gem)
      if group ~= lastGroup then
        if lastGroup then
          y = y + STEP_Y + GROUP_GAP
        end
        column, lastGroup = 0, group
        if title then
          headings = headings + 1
          placeHeading(panel, headings, title .. "   " .. groupCount[group], y)
          y = y + HEADING_H
        end
      elseif column == panel.cols then
        column, y = 0, y + STEP_Y
      end
      panel.places[gem.id] = { x = column * STEP_X, y = y }
      if tiles.isOutdated(panel.tiles[gem.id], gem.cut) then
        panel.toBuild[#panel.toBuild + 1] = gem.id
      end
      column = column + 1
    end
    if #shown > 0 then
      y = y + STEP_Y
    end
    return y, headings
  end

  local function updateTiles(panel, cutCount)
    for id, tile in pairs(panel.tiles) do
      local place = panel.places[id]
      if place then
        tiles.move(tile, place.x, place.y)
      end
      show(tile.w, place ~= nil, ui.VISIBLE)
    end
    for cut, tile in pairs(panel.cutTiles) do
      show(tile.w, panel.filter.choosing and cutCount[cut] ~= nil, ui.VISIBLE)
    end
  end

  -- Puts everything in its place, by the filters and the settings as they are now.
  function M.arrange(panel)
    local shown, colourCount, cutCount = filterGems(panel)
    local cuts = sortedCuts(cutCount)
    local groupOf = grouping(cuts)
    sortGems(shown, groupOf)

    panel.places, panel.toBuild = {}, {}
    local height, headings
    if panel.filter.choosing then
      height, headings = placeCuts(panel, cuts, cutCount)
    else
      height, headings = placeGems(panel, shown, groupOf)
    end
    hideHeadings(panel, headings + 1)
    updateTiles(panel, cutCount)
    panel.contentSize:SetHeightOverride(math.max(height, 10))
    controls.update(panel, colourCount)
    panel.dirty, panel.marksChanged = false, true
  end

  return M
end
