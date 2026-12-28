-- What stones can be made of: the minerals, and for each cut one of the player's gems to copy the shape from.
return function(game, settings, workbench)
  local alive, find, gemId = game.alive, game.find, game.gemId
  local BASICS = { "Diamond", "Ruby", "Sapphire", "Emerald" } -- always offered, as far as the game has them

  local FAMILY_ORDER = {}
  for index, family in ipairs({
    "White",
    "Red",
    "Pink",
    "Orange",
    "Yellow",
    "Green",
    "Teal",
    "Light blue",
    "Blue",
    "Purple",
    "Brown",
  }) do
    FAMILY_ORDER[family] = index
  end

  local M = {
    -- Both are nil until the first look, and after the bench was left.
    models = nil, -- by the index in CUTS: { id, weight } of the heaviest gem of that cut
    minerals = nil, -- a list of { row = the game's name, name, color, family, hue, donor = the number of a gem of it }
  }

  local function detailsOf(item)
    local details = {}
    item[game.DETAILS]:ForEach(function(key, value)
      details[key:get():ToString()] = value:get():ToString()
    end)
    return details
  end

  -- Goes by the game's name of the cut. A gem whose shape has none goes by its own English name.
  local function cutFilter(item, shapes, library)
    local method = shapes:Find(item[game.ITEM_ID]):get().DA_Item
    if alive(method) then
      local key = method:GetFName():ToString()
      return function(cut)
        return key == cut.method
      end
    end
    local result = {}
    library:GetNameFromItemData(item, workbench.player, result)
    local name = result.Name and result.Name:ToString() or ""
    return function(cut)
      return name:find(" " .. cut.name .. " Cut", 1, true) and not name:find("Double", 1, true)
    end
  end

  -- the heaviest gem of each cut, and the minerals of all gems with one gem of each
  local function lookAtGems(bench)
    local library = find(game.LIB)
    local shapes = workbench.findShapes().GemMeshDatas
    local items = bench.SortedItemArray
    local models, minerals, known = {}, {}, {}
    for i = 1, #items do
      local item = items[i]
      local details = detailsOf(item)
      local row = details.MineralRowName
      if row and not details.JewelryImitation and shapes:Contains(item[game.ITEM_ID]) then
        local weight = tonumber(details.NetWeight) or 0
        local isOfCut = cutFilter(item, shapes, library)
        for index, cut in ipairs(settings.CUTS) do
          local best = models[index]
          if weight > 0 and isOfCut(cut) and (not best or weight > best.weight) then
            models[index] = { id = gemId(item), weight = weight }
          end
        end
        if not known[row] then
          known[row] = true
          minerals[#minerals + 1] = { row = row, donor = gemId(item) }
        end
      end
    end
    for _, row in ipairs(BASICS) do
      if not known[row] then
        minerals[#minerals + 1] = { row = row }
      end
    end
    return models, minerals
  end

  -- Adds what the game's table says about each mineral, and leaves out those it does not have.
  local function describe(minerals)
    local rows, described = workbench.findMinerals(), {}
    for _, mineral in ipairs(minerals) do
      local row = game.try("mineral " .. mineral.row, function()
        return rows:FindRow(mineral.row)
      end)
      if row then
        local color = row.Color
        mineral.color = { color.R, color.G, color.B }
        mineral.name = row.MineralName:ToString()
        mineral.family, mineral.hue = game.family(mineral.color)
        described[#described + 1] = mineral
      else
        game.once("the game has no mineral called " .. mineral.row)
      end
    end
    return described
  end

  local function byColour(a, b)
    if a.family ~= b.family then
      return FAMILY_ORDER[a.family] < FAMILY_ORDER[b.family]
    end
    if a.hue ~= b.hue then
      return a.hue < b.hue
    end
    return a.row < b.row
  end

  function M.renew(bench)
    local models, minerals = lookAtGems(bench)
    minerals = describe(minerals)
    table.sort(minerals, byColour)
    M.models, M.minerals = models, minerals
  end

  function M.forget()
    M.models, M.minerals = nil, nil
  end

  -- the gem to copy for the chosen cut, or nil if the player has none
  function M.chosenModel()
    return M.models[settings.cut]
  end

  function M.chosenMineral()
    for _, mineral in ipairs(M.minerals) do
      if mineral.row == settings.mineral then
        return mineral
      end
    end
    return M.minerals[1]
  end

  return M
end
