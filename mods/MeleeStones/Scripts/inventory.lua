-- The player's inventory: lends it a stone, so that the bench can place it, and takes back what was not placed.
return function(game, workbench, FOLDER)
  local alive, gemId = game.alive, game.gemId
  local FACETED = "ItemDatas_3_28F8F1D544E3D5116DBFFAA42FE6A953" -- the list of faceted gems in it
  local LENT_FILE = FOLDER .. "/lent.txt"
  local LENT_MAX = 5000

  local M = {}

  ---------------------------------------------------------------- what this mod lent

  -- The numbers of all stones this mod ever lent to the inventory, so that it takes back its own and no one else's.
  -- They stay in the list when a stone is placed: an older save can bring the stone back.
  local lent = {}

  local function readLent()
    local ids = {}
    local file = io.open(LENT_FILE, "r")
    if not file then
      return ids
    end
    for line in file:lines() do
      if line:find("^%x+$") then
        ids[#ids + 1] = line
      end
    end
    file:close()
    return ids
  end

  -- Only the last LENT_MAX count. The file is cut down to them once it is twice as long.
  function M.loadLent()
    local ids = readLent()
    local first = math.max(1, #ids - LENT_MAX + 1)
    for i = first, #ids do
      lent[ids[i]] = true
    end
    if #ids <= 2 * LENT_MAX then
      return
    end
    local file = io.open(LENT_FILE, "w")
    if not file then
      return
    end
    for i = first, #ids do
      file:write(ids[i], "\n")
    end
    file:close()
  end

  local function rememberLent(id)
    lent[id] = true
    local file = io.open(LENT_FILE, "a")
    if not file then
      game.once("the list of lent stones could not be saved")
      return
    end
    file:write(id, "\n")
    file:close()
  end

  ---------------------------------------------------------------- the inventory in the game

  local found -- the game's object for it, once it was looked up

  local function store()
    if alive(found) then
      return found
    end
    found = nil
    for _, candidate in ipairs(FindAllOf("BP_CharacterSubsystem_C") or {}) do
      if alive(candidate) and not candidate:GetFullName():find("Default__", 1, true) then
        found = candidate
        return found
      end
    end
    error("the inventory was not found", 0)
  end

  function M.forget()
    found = nil
  end

  local function facetedGems()
    local gems
    store().Items:ForEach(function(kind, items)
      if kind:get() == game.GEMS then
        gems = items:get()[FACETED]
        return true
      end
    end)
    return gems or error("the inventory has no gems", 0)
  end

  local function itemOf(id)
    local gems = facetedGems()
    for i = 1, #gems do
      if gemId(gems[i]) == id then
        return gems[i]
      end
    end
  end

  function M.has(id)
    return itemOf(id) ~= nil
  end

  ---------------------------------------------------------------- lending and taking back
  -- A stone here is { id = its number as text, guid = the same for the game }.

  -- Puts a copy of the item into the inventory, and returns that copy.
  function M.lend(item, id)
    rememberLent(id)
    store():PutItemExact(item, false, false, {})
    return itemOf(id) or error("the inventory did not take it", 0)
  end

  -- Takes a stone back that is still in the inventory, and its shape. Returns false for one that is not in there any
  -- more: it was placed, and stays.
  function M.takeBack(stone)
    return game.try("taking back a stone", function()
      if not M.has(stone.id) then
        return false
      end
      store():TryTakeItemByGuid(stone.guid, game.GEMS, false, {}, {})
      if M.has(stone.id) then
        error("the stone is still in the inventory", 0)
      end
      workbench.findShapes():RemoveMeshData(stone.guid)
      return true
    end)
  end

  local function isPaste(item)
    local paste = false
    item[game.DETAILS]:ForEach(function(key)
      if key:get():ToString() == "JewelryImitation" then
        paste = true
        return true
      end
    end)
    return paste
  end

  -- Takes back the paste stones of this mod that were left, say because the game was closed with one in hand.
  function M.sweep()
    local gems, left = facetedGems(), {}
    for i = 1, #gems do
      local id = gemId(gems[i])
      if lent[id] and isPaste(gems[i]) then
        local guid = gems[i][game.ITEM_ID]
        left[#left + 1] = { id = id, guid = { A = guid.A, B = guid.B, C = guid.C, D = guid.D } }
      end
    end
    for _, stone in ipairs(left) do
      M.takeBack(stone)
    end
    if #left > 0 then
      game.log("took " .. #left .. " left over stones out of the inventory")
    end
  end

  return M
end
