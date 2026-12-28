-- Makes one stone, in the steps the game itself takes for a paste stone of a design: a shape under a new number, and
-- item data marked as paste for it. Then lends it to the inventory and puts it into the player's hand.
return function(game, workbench, inventory)
  local alive, find, gemId = game.alive, game.find, game.gemId
  local ITEM_ID, DETAILS, PRICE = game.ITEM_ID, game.DETAILS, game.PRICE
  local MAX_GRAMS = 2 -- the hard limit, whatever the sizes to choose from say
  local MODIFIERS = "Modifiers_49_3134AC55490079CA4C4E66A24A83A787"
  local IDENTITY = "/Script/GCMC.Default__JewelryGemIdentityLibrary"
  local SESSION = "/Game/AGCMC/OreAndGem/Adornment/BP_AdornmentEditSession.BP_AdornmentEditSession_C"

  local M = {
    step = "", -- how far the last stone came, for the log. Empty once it is in hand
  }

  -- Returns the copy, and the object that holds it: the copy is gone when that object is.
  local function copyOf(source)
    local holder = StaticConstructObject(find(SESSION), find("/Engine/Transient")) -- belongs to nobody
    if not alive(holder) then
      error("no place for the copy", 0)
    end
    holder.OriginalItem = source
    return holder.OriginalItem, holder
  end

  local function giveNewNumber(item)
    local new = find("/Script/Engine.Default__KismetGuidLibrary"):NewGuid()
    local guid = { A = new.A, B = new.B, C = new.C, D = new.D }
    local number = item[ITEM_ID]
    number.A, number.B, number.C, number.D = guid.A, guid.B, guid.C, guid.D
    return guid
  end

  local function copyShape(keeper, shapes, source, item)
    local ok, why = pcall(function()
      keeper:SaveMeshData(item[ITEM_ID], shapes:Find(source[ITEM_ID]):get())
    end)
    if not ok then
      M.step = "the game did not do it (" .. tostring(why) .. "), adding it directly"
      shapes:Add(item[ITEM_ID], shapes:Find(source[ITEM_ID]):get())
    end
    if not shapes:Contains(item[ITEM_ID]) then
      error("the shape was not kept", 0)
    end
    return shapes:Find(item[ITEM_ID]):get()
  end

  -- The material comes from a gem of this mineral, or from the game's table if the player has none.
  local function setMineral(shape, mineral, bench, shapes)
    local donor = mineral.donor and workbench.itemOf(bench, mineral.donor)
    if donor and shapes:Contains(donor[ITEM_ID]) then
      shape.MineralMaterial = shapes:Find(donor[ITEM_ID]):get().MineralMaterial
    else
      shape.MineralMaterial = workbench.findMinerals():FindRow(mineral.row)
      local result = {}
      find(game.LIB):GetIndexFromMaterialName(FName(mineral.row), workbench.player, result)
      if result["Material Index"] then
        shape.MineralMaterial.MaterialIndex = result["Material Index"]
      end
    end
    shape.MineralRowName = FName(mineral.row)
  end

  local function resize(shape, scale)
    local corners = shape.Vertices
    local count = #corners
    if count < 12 then
      error("the shape has no corners", 0)
    end
    for i = 1, count do
      local corner = corners[i]
      corner.X, corner.Y, corner.Z = corner.X * scale, corner.Y * scale, corner.Z * scale
    end
  end

  -- Asks the game for the details of a paste stone like this item, as a list of { key, value }.
  local function pasteDetails(item, shape, pawn, mineral, cutName)
    local made = {}
    local ok, why = pcall(function()
      pawn.AdornmentEditSession:MakeImitationGem(item, shape, made)
    end)
    local marked = ok and made[DETAILS]
    if type(marked) ~= "table" then
      M.step = "the bench did not do it (" .. tostring(why) .. "), asking the library"
      local library = find(IDENTITY)
      marked = library:MakeNamedImitationGemDetails(item[DETAILS], FText(mineral.name), FText(cutName .. " Cut"))
    end
    if type(marked) ~= "table" then
      error("the game made no paste stone", 0)
    end
    local details = {}
    for key, value in pairs(marked) do
      details[#details + 1] = { key:get():ToString(), value:get():ToString() }
    end
    return details
  end

  local function takeWorth(item)
    item[MODIFIERS]:Empty()
    item[PRICE] = 0
  end

  local function markAsPaste(item, pasted)
    local details = item[DETAILS]
    details:Empty()
    for _, detail in ipairs(pasted) do
      details:Add(detail[1], detail[2])
    end
    takeWorth(item)
    if not find(IDENTITY):IsImitationGem(details) then
      error("the stone is not marked as paste", 0)
    end
  end

  -- Writes the stone's number into `stone` as soon as something of it may be left in the game.
  local function makeAndHandOver(stone, bench, pawn, wish)
    local grams = math.min(wish.grams, MAX_GRAMS)
    local source = workbench.itemOf(bench, wish.model.id)
    if not source then
      error("the gem to copy from is gone", 0)
    end
    local keeper = workbench.findShapes()

    M.step = "copying the item data"
    local item, holder = copyOf(source)
    local guid = giveNewNumber(item)
    local id = gemId(item)
    if id == wish.model.id or not id:find("[^0]") or gemId(source) ~= wish.model.id then
      error("the copy is not separate from the gem", 0)
    end

    M.step = "copying the shape"
    stone.guid, stone.id = guid, id
    local shapes = keeper.GemMeshDatas
    local shape = copyShape(keeper, shapes, source, item)

    M.step = "mineral"
    setMineral(shape, wish.mineral, bench, shapes)

    M.step = "size"
    resize(shape, (grams / wish.model.weight) ^ (1 / 3))

    M.step = "marking it as paste"
    item[DETAILS]:Add("MineralRowName", wish.mineral.row)
    item[DETAILS]:Add("NetWeight", string.format("%.6f", grams))
    local pasted = pasteDetails(item, shape, pawn, wish.mineral, wish.cutName)

    M.step = "lending it to the inventory"
    takeWorth(item)
    local copy = inventory.lend(item, id) -- not marked yet: the game does not take paste stones in
    markAsPaste(copy, pasted)
    markAsPaste(item, pasted)

    M.step = "picking it up"
    workbench.handOver(bench, item)
    return holder -- it had to live until here
  end

  -- Takes out whatever there is of a stone that did not reach the hand.
  local function undo(stone)
    if inventory.takeBack(stone) == false then
      game.try("taking out the shape of an unused stone", function()
        workbench.findShapes():RemoveMeshData(stone.guid)
      end)
    end
  end

  -- Makes a stone, lends it to the inventory and puts it into the player's hand.
  --   wish: { model = the gem to copy, mineral = one of the stock's, grams, cutName }
  -- Returns { id, guid }, or nothing if it did not work: then nothing of it is left.
  function M.giveStone(bench, pawn, wish)
    local stone = {}
    local ok, why = pcall(makeAndHandOver, stone, bench, pawn, wish)
    if ok then
      M.step = ""
      return stone
    end
    game.log("NOT MADE, at '" .. M.step .. "': " .. tostring(why))
    if stone.id then
      undo(stone)
    end
  end

  return M
end
