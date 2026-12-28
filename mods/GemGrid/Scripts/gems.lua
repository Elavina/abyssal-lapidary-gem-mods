-- What is known about each gem. It is read from the game once and kept as plain Lua, without game objects.
return function(game)
  local alive, try = game.alive, game.try

  local GRADES = { "Crude", "Ordinary", "Fine", "Superb", "Perfect", "Exquisite" }

  local M = {}

  -- the families of colours in their order on the screen, with the colour of the button (linear)
  M.FAMILIES = {
    { name = "Red", color = { 1, 0.01, 0.015 } },
    { name = "Pink", color = { 0.95, 0.33, 0.55 } },
    { name = "Orange", color = { 1, 0.32, 0.03 } },
    { name = "Yellow", color = { 1, 0.66, 0.06 } },
    { name = "Green", color = { 0.10, 0.62, 0.08 } },
    { name = "Teal", color = { 0.06, 0.52, 0.42 } },
    { name = "Light blue", color = { 0.22, 0.62, 1 } },
    { name = "Blue", color = { 0.01, 0.14, 0.85 } },
    { name = "Purple", color = { 0.36, 0.16, 0.72 } },
    { name = "Brown", color = { 0.33, 0.18, 0.09 } },
    { name = "White", color = { 0.92, 0.92, 0.92 } },
  }

  local known = {} -- by gem id
  local minerals = {} -- by the name of the mineral's row in the game's table

  ---------------------------------------------------------------- cuts

  -- A cut goes by the name that the game itself has for it, such as RoundBrilliant, as in some languages two cuts are
  -- called the same.
  local titles = {} -- that name > what the cut is called on the screen
  local cutWritten = {} -- the cut as it is written in the name of a gem > that name, or false if there are two

  function M.cutTitle(cut)
    return titles[cut] or cut
  end

  -- the game's own name for a cut, from the object that the game has for it
  function M.cutName(method)
    return (method:GetFName():ToString():gsub("^FacetMethod_", ""))
  end

  -- the name that a cut goes by now: at first it may only have been known as it is written
  function M.currentCut(cut)
    if titles[cut] then
      return cut
    end
    return cutWritten[cut] or cut
  end

  -- a gem without a shape goes with those that have one and are written the same
  function M.joinCuts()
    for _, gem in pairs(known) do
      if gem.cutText then
        gem.cut = cutWritten[gem.cutText] or gem.cutText
      end
    end
  end

  -- "Pear Cut" > "Pear", "Emerald Cut III" > "Emerald III"
  local function withoutCut(text)
    return (text:gsub(" Cut$", ""):gsub(" Cut (%u+)$", " %1"))
  end

  local function rememberCut(cut, text)
    if cutWritten[text] == nil then
      cutWritten[text] = cut
    elseif cutWritten[text] ~= cut then
      cutWritten[text] = false
    end
    titles[cut] = titles[cut] or text
  end

  ---------------------------------------------------------------- the shape of a gem

  -- what the game keeps of a gem beside the item: its corners and its cut
  local function shapeOf(shapes, item)
    if shapes and shapes:Contains(item[game.ITEM_ID]) then
      return shapes:Find(item[game.ITEM_ID]):get()
    end
  end

  -- the longer side of a gem seen from above, in units of the game
  local function sideOf(shape)
    local corners = shape.Vertices
    local left, right, bottom, top = math.huge, -math.huge, math.huge, -math.huge
    for i = 1, #corners do
      local corner = corners[i]
      local x, y = corner.X, corner.Y
      left, right = math.min(left, x), math.max(right, x)
      bottom, top = math.min(bottom, y), math.max(top, y)
    end
    local side = math.max(right - left, top - bottom)
    if side > 0 then
      return side
    end
  end

  local function cutOf(shape)
    local method = shape.DA_Item
    if not alive(method) then
      return
    end
    local cut = M.cutName(method)
    local title = withoutCut(method.Name:ToString())
    if title ~= "" then
      titles[cut] = title
    end
    return cut
  end

  ---------------------------------------------------------------- reading a gem

  local function readMineral(library, pc, row)
    local position, name, material = {}, {}, {}
    library:GetIndexFromMaterialName(FName(row), pc, position)
    local index = position["Material Index"]
    if not index then
      return
    end
    library:GetMineralMaterialByIndex(index, pc, name, material)
    local color = material.Color
    return {
      name = material.MineralName and material.MineralName:ToString(),
      color = color and { color.R, color.G, color.B },
    }
  end

  local function mineralOf(library, pc, row)
    if not minerals[row] then
      local mineral = try("mineral " .. row, readMineral, library, pc, row) or {}
      minerals[row] = { name = mineral.name or row, color = mineral.color or { 0.5, 0.5, 0.5 } }
    end
    return minerals[row]
  end

  local function namesOf(library, pc, item)
    local full, simple = {}, {}
    library:GetNameFromItemData(item, pc, full)
    library:GetSimpleGemNameFromItemData(item, pc, simple)
    return full.Name and full.Name:ToString() or "?", simple.Name and simple.Name:ToString() or ""
  end

  -- "Perfect Red Diamond Pear Cut" > "Red Diamond", "Pear Cut"
  local function splitName(fullName, simpleName, quality)
    local rest = fullName
    local grade = GRADES[quality]
    if grade and rest:sub(1, #grade + 1) == grade .. " " then
      rest = rest:sub(#grade + 2)
    end
    local mineral, cutText = rest, rest
    if simpleName ~= "" then
      mineral = simpleName
      local _, last = rest:find(simpleName, 1, true)
      if last then
        cutText = rest:sub(last + 1)
      end
    end
    return mineral, (cutText:gsub("^%s+", ""):gsub("%s+$", ""))
  end

  local function describe(library, pc, item, id, shapes)
    local details = {}
    item[game.DETAILS]:ForEach(function(key, value)
      details[key:get():ToString()] = value:get():ToString()
    end)
    local fullName, simpleName = namesOf(library, pc, item)
    local quality = math.floor(tonumber(details.MineralQuality) or 0)
    local material = mineralOf(library, pc, details.MineralRowName or "?")
    local mineral, cutText = splitName(fullName, simpleName, quality)

    -- paste stones have names of their own: "Diamond Imitation · Marquise Cut"
    local isPaste = details.JewelryImitation ~= nil
    if isPaste then
      mineral, cutText = material.name, fullName:match("·%s*(.+)$") or fullName
      quality = 0
    end
    cutText = withoutCut(cutText)

    local shape = try("shape of a gem", shapeOf, shapes, item)
    local cut = shape and try("cut of a gem", cutOf, shape)
    if cut and cutText ~= "" then
      rememberCut(cut, cutText)
    end
    if cutText == "" then
      cutText = "Other"
    end

    local family, hue = game.family(material.color)
    if family == "Red" and hue < 180 then
      hue = hue + 360
    end
    return {
      id = id,
      fullName = fullName,
      mineral = mineral,
      cut = cut,
      cutText = not cut and cutText or nil, -- only for a gem without a shape, see joinCuts
      isPaste = isPaste,
      quality = quality,
      weight = tonumber(details.NetWeight) or 0,
      price = tonumber(item[game.PRICE]) or 0,
      color = material.color,
      family = family,
      hue = hue,
      side = shape and try("size of a gem", sideOf, shape),
    }
  end

  local function unknownGem(id)
    return {
      id = id,
      fullName = "Unknown gem",
      mineral = "Unknown",
      cutText = "Other",
      quality = 1,
      weight = 1,
      price = 0,
      color = { 0.5, 0.5, 0.5 },
      family = "White",
      hue = 0,
    }
  end

  -- Reads a gem from the game's item. Once all new ones are read, call joinCuts.
  function M.read(library, pc, item, id, shapes)
    known[id] = try("a gem could not be read", describe, library, pc, item, id, shapes) or unknownGem(id)
  end

  function M.get(id)
    return known[id]
  end

  -- another save may have other gems with the same ids
  function M.forget()
    known = {}
  end

  -- 1234567 > "1,234,567"
  function M.priceText(gem)
    local text = string.format("%d", math.floor(gem.price + 0.5))
    local found
    repeat
      text, found = text:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    until found == 0
    return text
  end

  return M
end
