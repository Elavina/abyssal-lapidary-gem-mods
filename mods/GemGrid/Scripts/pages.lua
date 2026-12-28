-- The pages of the game that the grid lies on: the Jewellery Bench, and the inventory, which is also the gem case and
-- the auction. Which one is open, and the few things that the mod changes on them.
return function(game)
  local alive, try, once = game.alive, game.try, game.once

  -- where the player controller keeps the window
  local CHARACTER_WINDOWS = { "WBP_CharacterWindow", "LastCharacterWindow" }

  local M = {}

  local hiddenLists = {} -- by address: parts of the game that this mod does not let be drawn

  local function isHiddenList(widget)
    return hiddenLists[widget:GetAddress()]
  end
  local function onScreen(part)
    return game.onScreen(part, isHiddenList)
  end

  ---------------------------------------------------------------- which page is open

  -- The page with the faceted gems of the inventory, the gem case or the auction. All of them are the same page in the
  -- same window.
  function M.findInventory(pc)
    if not alive(pc) then
      return
    end
    for _, key in ipairs(CHARACTER_WINDOWS) do
      local window = pc[key]
      if alive(window) and window:IsVisible() and (window:IsInViewport() or pc.ViewingCharacterWindow) then
        local page = window.Page_Inventory
        if alive(page) and page.CurrentItemType == game.GEMS then
          return page, window
        end
      end
    end
  end

  -- the same page whatever it shows and whether or not it is still open: to give the game's list back
  function M.anyInventory(pc)
    if not alive(pc) then
      return
    end
    for _, key in ipairs(CHARACTER_WINDOWS) do
      local window = pc[key]
      if alive(window) and alive(window.Page_Inventory) then
        return window.Page_Inventory
      end
    end
  end

  -- what is on the screen now: its kind (nil: nothing to show a grid for), the page, and the window it is in
  function M.find(pc)
    local page, window = M.findInventory(pc)
    if page then
      local list = page.ListView_Inventory_0
      if alive(list) and #page.SortedItemArray > 0 and onScreen(list) and onScreen(page) then
        return "inventory", page, window
      end
    end
    local bench = game.findBench(pc)
    if bench then
      local list = bench.ListView_Gems_0
      if alive(list) and #bench.SortedItemArray > 0 and onScreen(list) then
        return "bench", bench
      end
      return nil, bench
    end
    return nil, page
  end

  local function orderInViewport(window)
    for _, subsystem in ipairs(FindAllOf("GameViewportSubsystem") or {}) do
      if alive(subsystem) and not subsystem:GetFullName():find("Default__", 1, true) then
        return subsystem:GetWidgetSlot(window).ZOrder
      end
    end
  end

  -- in front of the window that the page is in, but not of anything the game opens later
  function M.orderOf(window)
    local order = try("order of the window", orderInViewport, window)
    if type(order) ~= "number" then
      order = 100
    end
    once("order of the game's window: " .. order)
    return order
  end

  -- signs of something in the player's hand, see game.lua
  function M.heldSigns(bench, pc)
    return game.heldSigns(bench, alive(pc) and pc.Pawn)
  end

  ---------------------------------------------------------------- what is changed on it

  -- The game's own list lies behind the panel and is not drawn while the panel is open. It goes on working.
  function M.showList(kind, page, on)
    local parts
    if kind == "inventory" then
      parts = { page.Window_ItemList }
    else
      -- not the bench's Window_ItemList: the game puts a larger part of the page in there later on
      parts = { page.ListView_Gems_0, page.GemSortControls_0 }
    end
    for _, part in pairs(parts) do
      if alive(part) then
        part:SetRenderOpacity(on and 1 or 0)
        hiddenLists[part:GetAddress()] = not on or nil
      end
    end
  end

  -- the outermost part of the bench that holds the preview picture, but not the gem list
  local function previewWindow(bench)
    local picture, list = bench.GemPreviewRender_0, bench.ListView_Gems_0
    if not alive(picture) or not alive(list) then
      return
    end
    local aroundList = {}
    local widget = list
    for _ = 1, game.DEEPEST do
      widget = widget:GetParent()
      if not alive(widget) then
        break
      end
      aroundList[widget:GetAddress()] = true
    end
    local part = picture
    for _ = 1, game.DEEPEST do
      local parent = part:GetParent()
      if not alive(parent) or aroundList[parent:GetAddress()] or game.className(parent) == "CanvasPanel" then
        return part
      end
      part = parent
    end
  end

  -- moves the game's preview of a gem this far to the right of its own place
  function M.movePreview(bench, by)
    try("moving the preview", function()
      local window = previewWindow(bench)
      if alive(window) then
        window:SetRenderTranslation({ X = by, Y = 0 })
        once("preview window: " .. game.className(window) .. " " .. window:GetFName():ToString())
      end
    end)
  end

  return M
end
