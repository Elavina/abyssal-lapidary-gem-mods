-- The Jewellery Bench as the game has it: the player at it, its gem list, what they have in hand, and what is in the
-- piece. Also where the game keeps the shapes of all gems and its table of minerals.
return function(game)
  local alive, find = game.alive, game.find
  local MINERALS = "/Game/AGCMC/OreAndGem/DT_MineralMaterial.DT_MineralMaterial"
  local ROW = "WBP_JewelryCompitem_C" -- a row of the gem list

  local M = {
    player = nil, -- the player's controller, which the game makes anew for each level
  }

  function M.hasPlayer()
    if not alive(M.player) then
      M.player = nil
    end
    return M.player ~= nil
  end

  function M.findPlayer()
    local controller = FindFirstOf("BP_GCMCPlayerController_C")
    if alive(controller) then
      M.player = controller
    end
    return M.player ~= nil
  end

  function M.forget()
    M.player = nil
  end

  -- the bench's window and what the player controls there, or nothing while they are elsewhere
  function M.find()
    return game.findBench(M.player)
  end

  function M.findShapes()
    return game.findShapes() or error("the game's gem shapes were not found", 0)
  end

  function M.findMinerals()
    return find(MINERALS)
  end

  -- the gem with this number in the bench's list
  function M.itemOf(bench, id)
    local items = bench.SortedItemArray
    for i = 1, #items do
      if game.gemId(items[i]) == id then
        return items[i]
      end
    end
  end

  -- Is the gem list on the screen? mayBeVeiled: says whether the list and its window may be see-through all the same.
  function M.showsGems(bench, mayBeVeiled)
    local list = bench.ListView_Gems_0
    return alive(list) and #bench.SortedItemArray > 0 and game.onScreen(list, mayBeVeiled)
  end

  -- Puts a gem into the player's hand, with what the bench's own row would hand over with it.
  function M.handOver(bench, item)
    local list = bench.ListView_Gems_0
    if not alive(list) then
      error("the bench's gem list is gone", 0)
    end
    local entry = list:GetItemAt(0)
    local widgets = list.EntryWidgetPool.ActiveWidgets
    local row
    for i = 1, #widgets do
      if alive(widgets[i]) and game.className(widgets[i]) == ROW then
        row = widgets[i]
        break
      end
    end
    if not row then
      error("the bench's gem list has no rows", 0)
    end
    local component = alive(entry) and entry.Comp or nil
    if not alive(component) then
      component = row.DA_Comp
    end
    bench:OnCompItemClick_Event(component, -1, row["DA Variant"], item)
  end

  function M.isHandFull(bench, pawn)
    local signs = game.heldSigns(bench, pawn)
    return signs.piece or signs.picture
  end

  function M.isInPiece(bench, id)
    local docked = bench.DockedGemGuids
    for i = 1, #docked do
      if game.guidText(docked[i]) == id then
        return true
      end
    end
    return false
  end

  return M
end
