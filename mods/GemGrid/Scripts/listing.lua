-- The gems that the game lists on the open page: which there are, their prices, and which are in use or selected.
return function(game, gems)
  local alive, try, once, gemId, guidText = game.alive, game.try, game.once, game.gemId, game.guidText

  local SHAPE_PATIENCE = 120 -- frames: how long to wait for the shapes of the gems, before showing them without
  local READ_TIME = 0.004 -- seconds of a frame for reading gems not seen before

  local M = {}

  -- prices are only shown while they are the ones in the game's own rows
  local function checkPrices(panel, page)
    local rows = page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets
    local agreeing, differing = 0, 0
    for i = 1, #rows do
      local row = rows[i]
      if alive(row) and game.className(row) == "WBP_ItemLine_C" and alive(row.WBP_CurrencyCost) then
        local shown, own = math.abs(row.WBP_CurrencyCost.Cost), row.ItemData[game.PRICE]
        if shown == own then
          agreeing = agreeing + 1
        else
          differing = differing + 1
          once("price in the row " .. tostring(shown) .. ", of the gem " .. tostring(own))
        end
      end
    end
    if agreeing + differing == 0 then
      return
    end
    panel.pricesChecked, panel.showPrices = true, differing == 0
    once("prices that agree with the game's rows: " .. agreeing .. " of " .. agreeing + differing)
  end

  local function updatePrice(panel, item, gem)
    local price = tonumber(item[game.PRICE]) or 0
    if price ~= gem.price then
      gem.price = price
      if panel.tiles[gem.id] then
        panel.reopen = true -- the tile shows the old one
      end
    end
  end

  local function updateGems(panel, items)
    local ids, isListed, isNew = {}, {}, false
    for i = 1, #items do
      local id = gemId(items[i])
      ids[i], isListed[id] = id, true
      local gem = gems.get(id)
      if gem then
        updatePrice(panel, items[i], gem)
      end
      if not panel.isListed[id] then
        isNew = true
      end
    end
    if not isNew and #ids == #panel.ids then
      return
    end
    for _, id in ipairs(ids) do
      if not gems.get(id) then
        panel.unread[#panel.unread + 1] = id
      end
    end
    panel.ids, panel.isListed, panel.dirty = ids, isListed, true
  end

  local function updateMarks(panel, page)
    local inUse, selected = {}, nil
    if panel.kind == "bench" then
      local docked = page.DockedGemGuids
      for i = 1, #docked do
        inUse[guidText(docked[i])] = true
      end
      selected = guidText(page.SelectedGemGuid)
    else
      selected = guidText(page.CurrentItemData[game.ITEM_ID])
      if panel.showPrices and not panel.pricesChecked then
        try("prices", checkPrices, panel, page)
      end
    end
    panel.inUse, panel.selected = inUse, selected

    local state = selected
    for id in pairs(inUse) do
      state = state .. id
    end
    if panel.marksState ~= state then
      panel.marksState, panel.marksChanged, panel.dirty = state, true, true
    end
  end

  function M.refresh(panel, page)
    updateGems(panel, page.SortedItemArray)
    updateMarks(panel, page)
  end

  -- Reads names, weights, colours and sizes of gems not seen before, as many in each frame as there is time for.
  function M.readNew(panel, page)
    local keeper = game.findShapes()
    if not keeper and panel.framesWithoutShapes < SHAPE_PATIENCE then
      panel.framesWithoutShapes = panel.framesWithoutShapes + 1
      return
    end
    local isUnread = {}
    for _, id in ipairs(panel.unread) do
      isUnread[id] = true
    end
    panel.unread = {}
    local library, items, shapes = game.find(game.LIB), page.SortedItemArray, keeper and keeper.GemMeshDatas
    local stop
    for i = 1, #items do
      local id = gemId(items[i])
      if isUnread[id] then
        stop = stop or os.clock() + READ_TIME -- from the first one on, so that each frame gets at least one done
        if os.clock() >= stop then
          panel.unread[#panel.unread + 1] = id
        else
          gems.read(library, panel.pc, items[i], id, shapes)
        end
      end
    end
    gems.joinCuts()
    panel.filter.cut = gems.currentCut(panel.filter.cut)
    panel.dirty = true
  end

  return M
end
