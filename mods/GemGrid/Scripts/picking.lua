-- What the mouse does with the gems: resting on a tile shows the game's own preview, and a click runs the same game
-- function as a click on that gem's row.
return function(game, ui, gems, pages)
  local alive, log, once, gemId = game.alive, game.log, game.once, game.gemId

  local M = {}

  ---------------------------------------------------------------- the gem in the bench's list

  local function rowId(row)
    local id = gemId(row["Item Data"])
    if id:find("[^0]") then
      return id
    end
    local line = row.WBP_ItemLine_C_0
    return alive(line) and gemId(line.ItemData) or id
  end

  -- how many of the rows on the screen agree with the list, how many do not, and the first that does
  local function compareRows(list, items)
    local rows = list.EntryWidgetPool.ActiveWidgets
    local agreeing, differing, first = 0, 0, nil
    for i = 1, #rows do
      local row = rows[i]
      if alive(row) and game.className(row) == "WBP_JewelryCompitem_C" and row.Index >= 0 and row.Index < #items then
        if rowId(row) == gemId(items[row.Index + 1]) then
          agreeing = agreeing + 1
          first = first or row
        else
          differing = differing + 1
        end
      end
    end
    return agreeing, differing, first
  end

  local function indexOf(items, id)
    for i = 1, #items do
      if gemId(items[i]) == id then
        return i - 1
      end
    end
  end

  -- Finds the gem in the game's list as it is now, and what the game's own row would hand over for it. The rows on the
  -- screen must agree with the list, otherwise nothing is done.
  local function findInList(panel, id)
    local bench = game.findBench(panel.pc)
    if not bench then
      return
    end
    local items, list = bench.SortedItemArray, bench.ListView_Gems_0
    if not alive(list) then
      return
    end
    local index = indexOf(items, id)
    if not index then
      return
    end
    local entry = list:GetItemAt(index)
    if not alive(entry) or entry.Index ~= index then
      once("the list is in another order than expected")
      return
    end
    local agreeing, differing, row = compareRows(list, items)
    if agreeing == 0 or differing >= agreeing then
      once("rows that agree with the list: " .. agreeing .. ", that do not: " .. differing)
      return
    end
    local comp = entry.Comp
    if not alive(comp) then
      comp = row.DA_Comp
    end
    return { bench = bench, comp = comp, index = index, variant = row["DA Variant"], item = items[index + 1] }
  end

  ---------------------------------------------------------------- pointing at a gem

  function M.unhover(panel)
    local id = panel.previewed
    if not id then
      return
    end
    panel.previewed = nil
    local found = findInList(panel, id)
    if found then
      found.bench:OnUnhover_Event(found.comp, found.index, found.variant, found.item)
    end
  end

  local function hover(panel, id)
    if panel.previewed == id then
      return
    end
    M.unhover(panel)
    local found = id and findInList(panel, id)
    if found then
      found.bench:OnHover_Event(found.comp, found.index, found.variant, found.item)
      panel.previewed = id
    end
  end

  local function gemUnderMouse(panel)
    if not panel.background:IsHovered() or panel.filter.choosing or panel.openMenu or panel.docked then
      return
    end
    for id in pairs(panel.places) do
      local tile = panel.tiles[id]
      if tile and tile.w:IsHovered() then
        return id
      end
    end
  end

  local function describeGem(panel, gem)
    local parts = { gem.fullName, string.format("%.1f g", gem.weight) }
    if panel.showPrices then
      parts[#parts + 1] = gems.priceText(gem)
    end
    parts[#parts + 1] = gem.family
    if panel.inUse[gem.id] then
      parts[#parts + 1] = "in use"
    end
    return table.concat(parts, "  ·  ")
  end

  local function describeList(panel)
    local count, filter = panel.count, panel.filter
    local parts = { count.shown .. " of " .. count.listed .. " gems" }
    if count.paste > 0 then
      parts[#parts + 1] = count.paste .. (count.paste == 1 and " paste stone" or " paste stones") .. " in this piece"
    end
    if filter.colour then
      parts[#parts + 1] = filter.colour
    end
    if filter.cut then
      parts[#parts + 1] = gems.cutTitle(filter.cut)
    end
    return table.concat(parts, "  ·  ")
  end

  -- the preview and the line below the tiles follow the mouse
  function M.followMouse(panel)
    local id = gemUnderMouse(panel)
    if id ~= panel.pointedAt then
      panel.pointedAt = id
      panel.note = nil
      if panel.kind == "bench" then
        game.try("preview", hover, panel, id)
      end
    end
    local gem = id and gems.get(id)
    ui.say(panel.info, panel.note or gem and describeGem(panel, gem) or describeList(panel))
  end

  ---------------------------------------------------------------- clicking on a gem

  -- This only selects the gem, as its row does. Selling or registering it is still up to the game's own button.
  local function pickInInventory(panel, id)
    panel.nextRefresh = 0
    local page = pages.findInventory(panel.pc)
    local items = page and page.SortedItemArray
    local index = page and indexOf(items, id)
    if not index then
      panel.note = "This gem is not in the list any more."
      return
    end
    local item, sources = items[index + 1], page.SortedSourceIndices
    local source = index < #sources and sources[index + 1] or index
    page:ItemLine_ClickByGuid(item[game.ITEM_ID], source)
    local selected = game.guidText(page.CurrentItemData[game.ITEM_ID]) == id
    log("selected " .. gems.get(id).fullName .. (selected and "" or ", but the page shows another gem"))
    if not selected then
      panel.note = "The game selected another gem. Please check the details, or use the game's list."
    end
  end

  local function pickAtBench(panel, id)
    if panel.inUse[id] then
      panel.note = "That gem is already in this piece."
      return
    end
    local found = findInList(panel, id)
    if not found then
      panel.note = "Could not pick this one here. Please use the game's list."
      return
    end
    log("picked " .. gems.get(id).fullName .. ", row " .. found.index)
    local hand = panel.hand
    if not hand.carrying then
      hand.idleSigns = pages.heldSigns(found.bench, panel.pc)
    end
    found.bench:OnCompItemClick_Event(found.comp, found.index, found.variant, found.item)
    hand.gem, hand.pickedAt = id, os.clock()
    hand.felt = false
    hand.wasEmpty = true
    panel.nextRefresh = 0
  end

  function M.pick(panel, tile)
    if panel.kind == "inventory" then
      pickInInventory(panel, tile.id)
    else
      pickAtBench(panel, tile.id)
    end
  end

  return M
end
