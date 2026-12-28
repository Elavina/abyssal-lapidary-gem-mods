-- MeleeStones 1.0.2 by Elavina, for Abyssal Lapidary 1.0.7, UE4SS 4.0.0
-- Jewellery Bench: small paste stones for pave work, free of charge.
--   * They are the game's own paste (imitation) stones, the kind it makes when a design needs gems you do not have. This mod asks the
--     game to make one, in a cut that you own a gem of, no heavier than MAX_GRAMS.
--   * Your gems are only looked at: a stone is made from a copy, and nothing is paid.
--   * The bench only places gems that it can take out of the inventory. So the stone in hand is in there until it is placed, and is
--     taken out again when it is put down. Should one be left behind (say the game was closed), it goes when this panel is next opened.
--   * What is written: the shape of each stone goes where the game keeps the shapes of all gems, as it must for the stone to be seen.
--     The shape of a stone that was not placed is taken out again. Everything else is up to the game, the save included.
--   * In its own folder it writes settings.txt, and lent.txt: the numbers of its own stones, so that it never takes back any other.
--   * If the mod GemGrid is there, the stones are a tab in its panel. Otherwise they have a small window of their own.
--   * No hooks and no keys.
-- Panel helpers (construct, paint, layer, click flags) are adapted from FacetPlanner, abyssal-lapidary-mods,
-- MIT License, Copyright (c) 2026 abyssal-lapidary-mods contributors. See LICENSE.txt.

local VERSION = "1.0.2"
local TAG = "[MeleeStones] "
local MAX_GRAMS = 2 -- the hard limit, whatever SIZES says
local PICKUP_TIME, HAND_PATIENCE = .8, .5 -- seconds: for a stone to show up in hand, and for the hand to be empty before it counts as put down
local REPEAT_DELAY, REPEAT_PATIENCE = .12, 1.5 -- seconds: from placing a stone to the next, and how long to wait for the hand to be free
local SIZES = { .5, 1, 2 } -- grams
-- the name here, the picture, and the name of the cut in the game's files, which is the same in every language
local CUTS = { { "Round Brilliant", "round", "FacetMethod_RoundBrilliant" }, { "Princess", "princess", "FacetMethod_Princess" }, { "Marquise", "marquise", "FacetMethod_Marquise" } }
local BASICS = { "Diamond", "Ruby", "Sapphire", "Emerald" } -- always offered, as far as the game has them
local X, Y, WIDTH, HEIGHT = 590, 96, 400, 236 -- the place of its own window on a 1920 x 1080 page

local ITEM_ID = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"
local DETAILS = "Details_16_08FF735E42DE547762A391ADC75E158A"
local PRICE = "Price_41_F5E48C544D681677211CA3975B2E0158"
local BAG = "ItemDatas_3_28F8F1D544E3D5116DBFFAA42FE6A953"
local GEMS = 3 -- the game's number for faceted gems in the inventory
local MODIFIERS = "Modifiers_49_3134AC55490079CA4C4E66A24A83A787"
local LIB = "/Game/AGCMC/Misc/FunctionLibraryGCMC.Default__FunctionLibraryGCMC_C"
local IDENTITY = "/Script/GCMC.Default__JewelryGemIdentityLibrary"
local MINERALS = "/Game/AGCMC/OreAndGem/DT_MineralMaterial.DT_MineralMaterial"
local SESSION = "/Game/AGCMC/OreAndGem/Adornment/BP_AdornmentEditSession.BP_AdornmentEditSession_C"
local FRAME = "/Game/AGCMC/UIMisc/WBPs/WBP_GCMCBorder.WBP_GCMCBorder_C"
local FONTS = "/Game/AGCMC/UIMisc/Fonts/SourceHanSerifSC-"
local BENCH = "BP_AdornmentWorkbench_C" -- what the player controls at the Jewellery Bench
local FOLDER = (debug.getinfo(1, "S").source:gsub("^@", "")):match("^(.*)[\\/][Ss]cripts[\\/]") or "ue4ss/Mods/MeleeStones"
local PICTURES = FOLDER .. "/icons/" -- for the engine, which takes this path as it is
-- UE4SS gives the path in UTF-8, but Lua opens files in the letters of the player's Windows: with Steam in a folder such as D:\游戏 it
-- finds nothing. The game runs in the folder of its exe, and the rest of the way from there has plain letters only.
do
  local here = io.open(FOLDER .. "/Scripts/main.lua", "r")
  if here then here:close() else FOLDER = FOLDER:match("^.*[\\/][Ww]in64[\\/](.*)$") or FOLDER end
end

---------------------------------------------------------------- basics

local reported = {}
local function log(s) print(TAG .. tostring(s) .. "\n") end
local function once(s) s = tostring(s); if not reported[s] then reported[s] = true; log(s) end end
-- Calling a method on an object that the game has destroyed crashes the game, and pcall does not help. So this comes before every call.
local function alive(o) return type(o) == "userdata" and o:IsValid() end
local function find(path) local o = StaticFindObject(path); if alive(o) then return o end error("not loaded: " .. path, 0) end
local function try(what, fn, ...)
  local ok, v = pcall(fn, ...)
  if ok then return v end
  once(what .. ": " .. tostring(v))
end
local function className(o) return o:GetClass():GetFName():ToString() end

---------------------------------------------------------------- gems

local function gemId(item)
  local g = item[ITEM_ID]
  return string.format("%08X%08X%08X%08X", g.A & 0xffffffff, g.B & 0xffffffff, g.C & 0xffffffff, g.D & 0xffffffff)
end
local function guidText(g) return string.format("%08X%08X%08X%08X", g.A & 0xffffffff, g.B & 0xffffffff, g.C & 0xffffffff, g.D & 0xffffffff) end

local function srgb(c) c = math.max(0, math.min(1, c)); return c <= 0.0031308 and c * 12.92 or 1.055 * c ^ (1 / 2.4) - 0.055 end
local function family(c)
  local r, g, b = srgb(c[1]), srgb(c[2]), srgb(c[3])
  local hi, lo = math.max(r, g, b), math.min(r, g, b)
  local d, h = hi - lo, 0
  local s = hi > 0 and d / hi or 0
  if d > 0 then
    if hi == r then h = (g - b) / d % 6 elseif hi == g then h = (b - r) / d + 2 else h = (r - g) / d + 4 end
    h = h * 60
  end
  if s < 0.13 then return "White", h end
  if h >= 15 and h < 50 and s < 0.35 then return "Brown", h end
  if h >= 345 or h < 10 then return s >= 0.5 and "Red" or "Pink", h end
  if h < 38 then return "Orange", h end
  if h < 66 then return "Yellow", h end
  if h < 158 then return "Green", h end
  if h < 190 then return "Teal", h end
  if h < 245 then return c[2] > 0.35 and "Light blue" or "Blue", h end
  if h < 312 then return "Purple", h end
  return "Pink", h
end

---------------------------------------------------------------- widgets

local function rgba(r, g, b, a) return { R = r, G = g, B = b, A = a or 1 } end
local WHITE, GOLD, GREY = rgba(.76, .62, .44), rgba(1, .86, .62), rgba(.27, .23, .18) -- the game's cream, its brighter and its dimmed text
local DARK, BRASS, CLEAR, TILE, GLOW = rgba(.002, .0015, .001, .93), rgba(.27, .165, .092), rgba(0, 0, 0, 0), rgba(.006, .005, .004, .9), rgba(.09, .08, .068, .9)
local VISIBLE, COLLAPSED, NO_CLICKS, NO_CLICKS_SELF = 0, 1, 3, 4 -- ESlateVisibility
local FILL, CENTER = 0, 2

local function construct(class, outer)
  local o = StaticConstructObject(find("/Script/UMG." .. class), outer)
  if not alive(o) then error("could not create " .. class, 0) end
  return o
end
local function pad(n) return { Left = n, Top = n, Right = n, Bottom = n } end
local function paint(brush, fill, line, width, radius)
  local r, o = radius or 0, brush.OutlineSettings
  brush.DrawAs = 4 -- rounded box
  brush.TintColor = { SpecifiedColor = fill, ColorUseRule = 0 }
  o.RoundingType = 0
  o.CornerRadii = { X = r, Y = r, Z = r, W = r }
  o.Color = { SpecifiedColor = line or fill, ColorUseRule = 0 }
  o.Width = line and width or 0
end
local function box(outer, fill, line, width, radius)
  local b = construct("Border", outer)
  paint(b.Background, fill, line, width, radius)
  b:SetPadding(pad(0)); b:SetVisibility(NO_CLICKS)
  return b
end
local function rawButton(outer, normal, line, hover)
  local b = construct("Button", outer)
  local s = b.WidgetStyle
  paint(s.Normal, normal, line, 1, 0)
  paint(s.Hovered, hover or normal, hover and line and WHITE or line, 1, 0)
  paint(s.Pressed, hover or normal, hover and line and GOLD or line, 1, 0)
  paint(s.Disabled, CLEAR)
  s.NormalPadding, s.PressedPadding = pad(0), pad(0)
  b.IsFocusable = false -- the keyboard stays with the game
  return b
end
local function text(outer, size, color, s, weight)
  local tb = construct("TextBlock", outer)
  weight = weight or size <= 10 and "SemiBold" or "Medium" -- small letters are drawn thinner, which makes them look far apart
  local name = "SourceHanSerifSC-" .. weight .. "_Font"
  local font = StaticFindObject(FONTS .. weight .. "_Font." .. name)
  if alive(font) then tb.Font.FontObject = font; tb.Font.TypefaceFontName = FName("None") end
  tb.Font.Size = size
  if size <= 10 then tb.Font.LetterSpacing = -12 end
  tb:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
  tb:SetVisibility(NO_CLICKS)
  if s then tb:SetText(FText(s)) end
  return tb
end
-- the largest size, up to most, at which this fits into so many units
local ADVANCE = { 253, 335, 417, 598, 573, 948, 792, 218, 385, 385, 482, 593, 332, 359, 332, 380, 578, 468, 579, 578, 577, 579, 579, 571, 579, 582, 332, 332, 593, 593, 593, 455, 946, 735, 692, 697, 781, 660, 640, 750, 860, 417, 418, 752, 635, 990, 807, 777, 660, 777, 736, 584, 680, 809, 725, 1075, 715, 695, 617, 360, 380, 360, 593, 580, 442, 573, 658, 554, 646, 562, 396, 584, 677, 342, 325, 632, 346, 994, 674, 612, 657, 626, 484, 488, 382, 667, 565, 859, 584, 570, 509, 378, 328, 378, 593 }
local function fitting(s, most, width)
  local sum = 0
  for _, c in utf8.codes(s) do sum = sum + (ADVANCE[c - 31] or c < 0x2000 and 560 or c < 0x2E80 and 300 or 1000) - 12 end
  return math.min(most, math.max(5.5, math.floor(width / (sum / 1000 * 4 / 3) * 10) / 10))
end
local function at(canvas, child, x, y, w, h)
  local slot = canvas:AddChildToCanvas(child)
  if not alive(slot) then error("could not place a part of the panel", 0) end
  slot:SetAutoSize(false)
  slot:SetPosition({ X = x, Y = y }); slot:SetSize({ X = w, Y = h })
  return slot
end
local function fillWith(parent, child, how)
  local slot = parent:SetContent(child)
  if not alive(slot) then error("could not fill a part of the panel", 0) end
  slot:SetPadding(pad(0)); slot:SetHorizontalAlignment(how or FILL); slot:SetVerticalAlignment(how or FILL)
end

-- an empty full screen layer: one of the game's small widgets with its contents swapped for a canvas
-- what other mods can see of this one, and this one of them; "alive" is the time of the last sign of life
local function tell(name, v) pcall(function() ModRef:SetSharedVariable(name, v) end) end
local function ask(name) local ok, v = pcall(function() return ModRef:GetSharedVariable(name) end); return ok and v or nil end
local function present(mod) local t = ask(mod .. ".alive"); return type(t) == "number" and math.abs(os.clock() - t) < 1.5 end

local function layer(pc, order)
  local host = find("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(pc, find(FRAME), pc)
  if not alive(host) or not alive(host.WidgetTree) then error("could not create the layer", 0) end
  local canvas = construct("CanvasPanel", host.WidgetTree)
  host.WidgetTree.RootWidget = canvas
  canvas:SetVisibility(NO_CLICKS_SELF); host:SetVisibility(NO_CLICKS_SELF)
  host:AddToViewport(order)
  return host, canvas
end

---------------------------------------------------------------- settings (kept in this mod's folder)

local set = { open = false, cut = 1, size = 2, mineral = "Diamond", again = true }
local function loadSettings()
  local f = io.open(FOLDER .. "/settings.txt", "r")
  if not f then return end
  for line in f:lines() do
    local k, v = line:match("^(%a+)=([%w_]+)")
    if k == "open" or k == "again" then set[k] = v == "true"
    elseif k == "cut" then set.cut = math.max(1, math.min(#CUTS, math.floor(tonumber(v) or 1)))
    elseif k == "size" then set.size = math.max(1, math.min(#SIZES, math.floor(tonumber(v) or 2)))
    elseif k == "mineral" then set.mineral = v end
  end
  f:close()
end
local function saveSettings()
  local f = io.open(FOLDER .. "/settings.txt", "w")
  if not f then once("settings could not be saved") return end
  for _, k in ipairs({ "open", "cut", "size", "mineral", "again" }) do f:write(k, "=", tostring(set[k]), "\n") end
  f:close()
end

---------------------------------------------------------------- where we are

local pc_, nextPc = nil, 0
local function findBench()
  if not alive(pc_) then return end
  local pawn = pc_.Pawn
  if not alive(pawn) or className(pawn) ~= BENCH then return end
  local bench = pawn.WBP_JewelryMaking
  if alive(bench) and bench:IsVisible() then return bench, pawn end
end
local function findShapes() -- the actor that keeps the shapes of all gems
  local o = FindFirstOf("BP_FacetStoneSaveActor_C")
  if not alive(o) then error("the game's gem shapes were not found", 0) end
  return o
end
-- is the gem list on the screen: the list and everything it lies in. The list itself and its window may be hidden by GemGrid.
local function onScreen(part)
  local w, name = part, nil
  for _ = 1, 40 do
    if not w:IsVisible() then return false end
    if w ~= part and w:GetRenderOpacity() < .05 and not present("GemGrid") then return false end
    w = w:GetParent()
    if not alive(w) then return true end
  end
  return true
end
---------------------------------------------------------------- what can be made

-- For each cut one of the player's gems to copy the shape from, and all minerals to choose from.
local function stock(bench)
  local lib, shapes, items = find(LIB), findShapes().GemMeshDatas, bench.SortedItemArray
  local models, minerals, order = {}, {}, {}
  for i = 1, #items do
    local item, d, full = items[i], {}, {}
    item[DETAILS]:ForEach(function(k, v) d[k:get():ToString()] = v:get():ToString() end)
    if d.MineralRowName and not d.JewelryImitation and shapes:Contains(item[ITEM_ID]) then
      local weight = tonumber(d.NetWeight) or 0
      local method = shapes:Find(item[ITEM_ID]):get().DA_Item
      local key, name = alive(method) and method:GetFName():ToString() or nil, ""
      if not key then lib:GetNameFromItemData(item, pc_, full); name = full.Name and full.Name:ToString() or "" end
      for n, cut in ipairs(CUTS) do
        local same = key == cut[3] or not key and name:find(" " .. cut[1] .. " Cut", 1, true) and not name:find("Double", 1, true)
        if weight > 0 and same and (not models[n] or weight > models[n].weight) then
          models[n] = { id = gemId(item), weight = weight }
        end
      end
      if not minerals[d.MineralRowName] then minerals[d.MineralRowName] = { row = d.MineralRowName, donor = gemId(item) }; order[#order + 1] = minerals[d.MineralRowName] end
    end
  end
  for _, row in ipairs(BASICS) do
    if not minerals[row] then minerals[row] = { row = row }; order[#order + 1] = minerals[row] end
  end
  local rows, known = find(MINERALS), {}
  for _, m in ipairs(order) do
    local row = try("mineral " .. m.row, function() return rows:FindRow(m.row) end)
    if row then
      local c = row.Color
      m.color, m.name = { c.R, c.G, c.B }, row.MineralName:ToString()
      m.family, m.hue = family(m.color)
      known[#known + 1] = m
    else once("the game has no mineral called " .. m.row) end
  end
  local rank = { Red = 1, Pink = 2, Orange = 3, Yellow = 4, Green = 5, Teal = 6, ["Light blue"] = 7, Blue = 8, Purple = 9, Brown = 10, White = 0 }
  table.sort(known, function(a, b)
    if a.family ~= b.family then return rank[a.family] < rank[b.family] end
    if a.hue ~= b.hue then return a.hue < b.hue end
    return a.row < b.row
  end)
  return models, known
end

---------------------------------------------------------------- making one stone

local step = "" -- how far it came, for the log
local function note(s) step = s end

local function itemOf(bench, id)
  local items = bench.SortedItemArray
  for i = 1, #items do if gemId(items[i]) == id then return items[i] end end
end

local pending -- { guid = {A,B,C,D}, id = text }: the stone that was made last, as long as it is not in the piece

-- The numbers of all stones this mod ever lent to the inventory, so that it takes back its own and no one else's. They stay in the list
-- when a stone is placed: an older save can bring the stone back.
local LENT_FILE, LENT_MAX = FOLDER .. "/lent.txt", 5000
local lent = {}
local function loadLent()
  local f = io.open(LENT_FILE, "r")
  if not f then return end
  local ids = {}
  for line in f:lines() do if line:find("^%x+$") then ids[#ids + 1] = line end end
  f:close()
  for i = math.max(1, #ids - LENT_MAX + 1), #ids do lent[ids[i]] = true end
  if #ids <= 2 * LENT_MAX then return end
  f = io.open(LENT_FILE, "w")
  if not f then return end
  for i = #ids - LENT_MAX + 1, #ids do f:write(ids[i], "\n") end
  f:close()
end
local function rememberLent(id)
  lent[id] = true
  local f = io.open(LENT_FILE, "a")
  if not f then once("the list of lent stones could not be saved") return end
  f:write(id, "\n"); f:close()
end

local store_ -- the inventory
local function store()
  if not alive(store_) then
    store_ = nil
    for _, o in ipairs(FindAllOf("BP_CharacterSubsystem_C") or {}) do
      if alive(o) and not o:GetFullName():find("Default__", 1, true) then store_ = o break end
    end
    if not store_ then error("the inventory was not found", 0) end
  end
  return store_
end
local function bag() -- the list of faceted gems in it
  local gems
  store().Items:ForEach(function(k, v) if k:get() == GEMS then gems = v:get()[BAG] return true end end)
  if not gems then error("the inventory has no gems", 0) end
  return gems
end
local function inBag(id)
  local gems = bag()
  for i = 1, #gems do if gemId(gems[i]) == id then return gems[i] end end
end
-- Takes a stone back that is still in the inventory, and its shape. One that is not in there any more was placed: that one stays.
local function settle(p)
  if not p then return end
  return try("taking back a stone", function()
    if not inBag(p.id) then return false end
    store():TryTakeItemByGuid(p.guid, GEMS, false, {}, {})
    if inBag(p.id) then error("the stone is still in the inventory", 0) end
    findShapes():RemoveMeshData(p.guid)
    return true
  end)
end
-- Paste stones of this mod that were left in the inventory, say because the game was closed with one in hand.
local function sweep()
  local gems, left = bag(), {}
  for i = 1, #gems do
    local paste = false
    if lent[gemId(gems[i])] then gems[i][DETAILS]:ForEach(function(k) if k:get():ToString() == "JewelryImitation" then paste = true return true end end) end
    if paste then local g = gems[i][ITEM_ID]; left[#left + 1] = { id = gemId(gems[i]), guid = { A = g.A, B = g.B, C = g.C, D = g.D } } end
  end
  for _, p in ipairs(left) do settle(p) end
  if #left > 0 then log("took " .. #left .. " left over stones out of the inventory") end
end

-- The steps the game itself takes for a paste stone of a design: a shape under a new number, and item data marked as paste for it.
local function make(bench, pawn, model, mineral, grams, cutName)
  grams = math.min(grams, MAX_GRAMS)
  local source = itemOf(bench, model.id)
  if not source then error("the gem to copy from is gone", 0) end
  local keeper = findShapes()

  note("copying the item data")
  local draft = StaticConstructObject(find(SESSION), find("/Engine/Transient")) -- only a place to work on the copy, belongs to nobody
  if not alive(draft) then error("no place for the copy", 0) end
  draft.OriginalItem = source
  local item = draft.OriginalItem
  local new = find("/Script/Engine.Default__KismetGuidLibrary"):NewGuid()
  local guid = { A = new.A, B = new.B, C = new.C, D = new.D }
  local g = item[ITEM_ID]
  g.A, g.B, g.C, g.D = guid.A, guid.B, guid.C, guid.D
  local id = gemId(item)
  if id == model.id or not id:find("[^0]") or gemId(source) ~= model.id then error("the copy is not separate from the gem", 0) end

  note("copying the shape")
  pending = { guid = guid, id = id }
  local shapes = keeper.GemMeshDatas
  local ok, why = pcall(function() keeper:SaveMeshData(item[ITEM_ID], shapes:Find(source[ITEM_ID]):get()) end)
  if not ok then
    note("the game did not do it (" .. tostring(why) .. "), adding it directly")
    shapes:Add(item[ITEM_ID], shapes:Find(source[ITEM_ID]):get())
  end
  if not shapes:Contains(item[ITEM_ID]) then error("the shape was not kept", 0) end
  local mesh = shapes:Find(item[ITEM_ID]):get()

  note("mineral")
  local donor = mineral.donor and itemOf(bench, mineral.donor)
  if donor and shapes:Contains(donor[ITEM_ID]) then
    mesh.MineralMaterial = shapes:Find(donor[ITEM_ID]):get().MineralMaterial
  else
    mesh.MineralMaterial = find(MINERALS):FindRow(mineral.row)
    local at = {}
    find(LIB):GetIndexFromMaterialName(FName(mineral.row), pc_, at)
    if at["Material Index"] then mesh.MineralMaterial.MaterialIndex = at["Material Index"] end
  end
  mesh.MineralRowName = FName(mineral.row)

  note("size")
  local corners, scale = mesh.Vertices, (grams / model.weight) ^ (1 / 3)
  local n = #corners
  if n < 12 then error("the shape has no corners", 0) end
  for i = 1, n do local v = corners[i]; v.X, v.Y, v.Z = v.X * scale, v.Y * scale, v.Z * scale end

  note("marking it as paste")
  local d = item[DETAILS]
  d:Add("MineralRowName", mineral.row)
  d:Add("NetWeight", string.format("%.6f", grams))
  local made, pairs_, marked = {}, {}, nil
  ok, why = pcall(function() pawn.AdornmentEditSession:MakeImitationGem(item, mesh, made) end)
  marked = ok and made[DETAILS]
  if type(marked) ~= "table" then
    note("the bench did not do it (" .. tostring(why) .. "), asking the library")
    marked = find(IDENTITY):MakeNamedImitationGemDetails(d, FText(mineral.name), FText(cutName .. " Cut"))
  end
  if type(marked) ~= "table" then error("the game made no paste stone", 0) end
  for k, v in pairs(marked) do pairs_[#pairs_ + 1] = { k:get():ToString(), v:get():ToString() } end
  local function mark(it)
    local details = it[DETAILS]
    details:Empty()
    for _, p in ipairs(pairs_) do details:Add(p[1], p[2]) end
    it[MODIFIERS]:Empty()
    it[PRICE] = 0
    if not find(IDENTITY):IsImitationGem(details) then error("the stone is not marked as paste", 0) end
  end

  note("lending it to the inventory")
  item[MODIFIERS]:Empty()
  item[PRICE] = 0
  rememberLent(id)
  store():PutItemExact(item, false, false, {}) -- not marked yet: the game does not take paste stones in
  local copy = inBag(id)
  if not copy then error("the inventory did not take it", 0) end
  mark(copy)
  mark(item)
  return item, id, draft
end

-- What the bench's own row would hand over with a gem.
local function pickUp(bench, item)
  local list = bench.ListView_Gems_0
  if not alive(list) then error("the bench's gem list is gone", 0) end
  local entry, rows, row = list:GetItemAt(0), list.EntryWidgetPool.ActiveWidgets, nil
  for i = 1, #rows do if alive(rows[i]) and className(rows[i]) == "WBP_JewelryCompitem_C" then row = rows[i] break end end
  if not row then error("the bench's gem list has no rows", 0) end
  local comp = alive(entry) and entry.Comp or nil
  if not alive(comp) then comp = row.DA_Comp end
  bench:OnCompItemClick_Event(comp, -1, row["DA Variant"], item)
end

---------------------------------------------------------------- the panel

local S, broken
local H = { count = 0 } -- the stone in hand; it stays when the panel is closed or moved
local function show(w, on, how) how = on and (how or NO_CLICKS) or COLLAPSED; if S.seen[w] ~= how then S.seen[w] = how; w:SetVisibility(how) end end
local function say(tb, s) if S.said[tb] ~= s then S.said[tb] = s; tb:SetText(FText(s)) end end
local function tint(tb, c) if S.tints[tb] ~= c then S.tints[tb] = c; tb:SetColorAndOpacity({ SpecifiedColor = c, ColorUseRule = 0 }) end end

-- Every button throws a small empty widget of its own out of one box when it is clicked. One look at that box each frame is enough
-- for all buttons, and no short click is missed.
local function listen(b)
  local flag = construct("SizeBox", S.flags)
  b.w.OnClicked:Add(flag, "RemoveFromParent")
  S.flags:AddChildToVerticalBox(flag)
  b.flag = flag:GetAddress()
end
local function register(b) S.buttons[#S.buttons + 1] = b; listen(b); return b end
local function clicks()
  local hit, there, n = {}, {}, S.flags:GetChildrenCount()
  if n == #S.buttons then return hit end
  for i = 0, n - 1 do there[S.flags:GetChildAt(i):GetAddress()] = true end
  for _, b in ipairs(S.buttons) do if not there[b.flag] then hit[#hit + 1] = b; listen(b) end end
  return hit
end

-- Pictures of this mod, loaded when first needed. An invisible Image on the panel keeps each one from being thrown away.
local function picture(name)
  local t = S.pictures[name]
  if alive(t) then return t end
  t = find("/Script/Engine.Default__KismetRenderingLibrary"):ImportFileAsTexture2D(S.pc, PICTURES .. name .. ".png")
  if not alive(t) then error("picture cannot be read: " .. name, 0) end
  local keep = construct("Image", S.flags)
  keep:SetBrushFromTexture(t, false)
  at(S.stock, keep, 0, 0, 1, 1)
  S.pictures[name] = t
  return t
end
local function plain(canvas, file, x, y, w, h, color)
  local i = construct("Image", canvas)
  i:SetBrushFromTexture(picture(file), false)
  i:SetColorAndOpacity(color)
  i:SetVisibility(NO_CLICKS)
  return i, at(canvas, i, x, y, w, h)
end
local function gemImage(canvas, icon, color, cx, cy, size)
  local first
  for _, part in ipairs({ { icon, rgba(color[1], color[2], color[3]) }, { icon .. "-lines", rgba(1, 1, 1) } }) do
    local w = plain(canvas, part[1], cx - size / 2, cy - size / 2, size, size, part[2])
    first = first or w
  end
  return first
end
-- a frame like the game's buttons have: a bronze line, and a small square in two of its corners
local function corners(canvas, w, h)
  local a = at(canvas, box(canvas, CLEAR, BRASS, 1, 0), 0, 0, 5, 5)
  local b = at(canvas, box(canvas, CLEAR, BRASS, 1, 0), w - 5, h - 5, 5, 5)
  return a, b
end
local function wordButton(canvas, x, y, w, h, label, run, size)
  local b = rawButton(canvas, TILE, BRASS, GLOW)
  local c = construct("CanvasPanel", b)
  c:SetVisibility(NO_CLICKS)
  fillWith(b, c)
  corners(c, w, h)
  size = size or 11
  local t = text(c, size, WHITE, label)
  t:SetJustification(1); t:SetTextOverflowPolicy(1); t:SetClipping(1)
  at(c, t, 4, (h - size * 1.95) / 2, w - 8, size * 1.95)
  return register({ w = b, text = t, run = run, slot = at(canvas, b, x, y, w, h) })
end
-- text that can be clicked, without a frame: tabs, and the heads of lists with a small triangle
local function textButton(canvas, x, y, w, h, label, run, size, triangle)
  local b = rawButton(canvas, CLEAR, nil, rgba(.09, .08, .068, .6))
  local c = construct("CanvasPanel", b)
  c:SetVisibility(NO_CLICKS)
  fillWith(b, c)
  size = size or 10
  local t = text(c, size, WHITE, label)
  t:SetTextOverflowPolicy(1); t:SetClipping(1)
  local r = { w = b, text = t, run = run }
  r.textSlot = at(c, t, 5, (h - size * 1.95) / 2, w - (triangle and 24 or 10), size * 1.95)
  if triangle then local _, slot = plain(c, "ui-down", w - 17, h / 2 - 6, 12, 12, WHITE); r.triangle = slot end
  r.slot = at(canvas, b, x, y, w, h)
  r.h, r.size_ = h, size
  return register(r)
end
local function resize(b, x, y, w)
  b.slot:SetPosition({ X = x, Y = y }); b.slot:SetSize({ X = w, Y = b.h })
  b.textSlot:SetSize({ X = w - (b.triangle and 24 or 10), Y = b.size_ * 1.95 })
  if b.triangle then b.triangle:SetPosition({ X = w - 17, Y = b.h / 2 - 6 }) end
end
local function caption(canvas, s, x, y, w, size, color)
  local t = text(canvas, size, color, s)
  t:SetJustification(1)
  t:SetTextOverflowPolicy(1); t:SetClipping(1) -- too long: "..."
  return t, at(canvas, t, x, y, w, size * 2)
end

local act = {}
local chosenMineral
local function signs(bench, pawn)
  local piece, picture = pawn.CurrentJewelryCompPhantom, bench.SizeBox_CompPhantom
  return alive(piece) and not piece:IsActorBeingDestroyed() or alive(picture) and picture:IsVisible() and picture:GetRenderOpacity() > .01
end
local function placed(bench, id)
  local docked = bench.DockedGemGuids
  for i = 1, #docked do if guidText(docked[i]) == id then return true end end
  return false
end
local models, minerals -- see stock
function act.pick()
  local bench, pawn = findBench()
  if not bench or not models then return end
  H.repeatAt = nil
  local model, mineral, grams = models[set.cut], chosenMineral(), SIZES[set.size]
  if model and not itemOf(bench, model.id) then -- that gem is not in the list any more: look for another
    models, minerals = stock(bench)
    model, mineral = models[set.cut], chosenMineral()
    if S then S.reopen = true end -- the panel shows what there was before
  end
  if not model then H.note = "You need one gem of this cut to copy its shape from."; return end
  local before = H.held and pending or nil -- a stone of ours is still in hand: the new one takes its place
  local ok, id = pcall(function()
    local item, new, draft = make(bench, pawn, model, mineral, grams, CUTS[set.cut][1]) -- draft holds the item: it must live until here
    note("picking it up")
    pickUp(bench, item)
    return new, draft
  end)
  if not ok then
    log("NOT MADE, at '" .. step .. "': " .. tostring(id))
    if pending ~= before then
      local p = pending
      if settle(p) == false then try("taking out the shape of an unused stone", function() findShapes():RemoveMeshData(p.guid) end) end
    end
    pending = before
    H.note = "That did not work, and nothing was changed. Details are in the log."
    return
  end
  -- The bench only shows a piece on the jewellery when the mouse comes upon something new, and after placing one it still is where it
  -- was. Without a last thing to compare with, whatever is under the mouse is new.
  try("looking again", function() pawn.TraceTarget = nil end)
  step = ""
  log(string.format("in hand: %s, %s, %s g", mineral.row, CUTS[set.cut][1], SIZES[set.size]))
  settle(before)
  H.held, H.heldAt, H.seen = id, os.clock(), nil
  H.note = "In hand. Click on the piece to place it."
end
local function changed()
  if S then S.dirty = true end
  H.note = nil
  saveSettings()
  if H.held then act.pick() end
end
function act.size(b) set.size = b.n; changed() end
function act.cut(b) if models[b.n] then set.cut = b.n; changed() else H.note = "You need one gem of this cut to copy its shape from." end end
function act.mineral(b) set.mineral = b.m.row; changed() end
function act.again() set.again = not set.again; S.dirty = true; if not set.again then H.repeatAt = nil end saveSettings() end
function act.open(on) set.open = on; S.reopen = true; saveSettings() end

-- what became of the stone in hand
local function watch(bench, pawn, now)
  if not H.held then
    if H.repeatAt and now >= H.repeatAt then
      if signs(bench, pawn) then -- the game has not let go of the last one yet, or the player has taken a gem in the meantime
        if now - H.repeatAt >= REPEAT_PATIENCE then H.repeatAt = nil end
        return
      end
      act.pick()
    end
    return
  end
  local function done()
    pending = nil
    H.held, H.count = nil, H.count + 1
    log("placed, " .. H.count .. " so far")
    H.note = H.count .. (H.count == 1 and " stone placed." or " stones placed.")
    if set.again then H.repeatAt = now + REPEAT_DELAY end
  end
  if placed(bench, H.held) then done() return end
  if signs(bench, pawn) then H.seen = now return end
  if now - H.heldAt < PICKUP_TIME then return end
  -- gone from the hand: the bench took it, or it was put down
  if not inBag(H.held) then done() return end
  if H.seen and now - H.seen < HAND_PATIENCE then return end -- the hand can look empty for a moment
  log("put down" .. (H.seen and "" or " (it was never seen in hand)"))
  H.held, H.note = nil, "Put down."
  settle(pending)
  pending = nil
end
-- the bench was left: a stone still in hand goes back where it came from
local function drop()
  settle(pending)
  pending = nil
  H = { count = 0 }
  models, minerals = nil, nil
end

function chosenMineral()
  for _, m in ipairs(minerals) do if m.row == set.mineral then return m end end
  return minerals[1]
end

local function draw()
  local m = chosenMineral()
  if S.drawn ~= m.row then
    S.drawn = m.row
    for _, b in ipairs(S.cuts) do for _, t in ipairs(b.tints) do t:SetColorAndOpacity(rgba(m.color[1], m.color[2], m.color[3])) end end
  end
  for _, b in ipairs(S.swatches) do show(b.line, b.m == m) end
  for _, b in ipairs(S.cuts) do show(b.line, b.n == set.cut); show(b.shade, not models[b.n]) end
  for _, b in ipairs(S.sizes) do tint(b.text, b.n == set.size and GOLD or WHITE); show(b.line, b.n == set.size) end
  tint(S.again.text, set.again and GOLD or WHITE)
  say(S.again.text, set.again and "Keep placing: on" or "Keep placing: off")
  S.dirty = false
end

local MUTED = rgba(.45, .37, .27)
local function frame(b)
  local c = construct("CanvasPanel", b)
  c:SetVisibility(NO_CLICKS)
  fillWith(b, c)
  return c
end
local function swatchRows(page, x0, y0, w, step, bw, bh)
  local per, rows = math.floor((w + step - bw) / step), 0
  for i, m in ipairs(minerals) do
    local col, row = (i - 1) % per, (i - 1) // per
    local c = rgba(m.color[1], m.color[2], m.color[3])
    local x, y = x0 + col * step, y0 + row * (bh + step - bw)
    local line = box(page, CLEAR, GOLD, 1, 0)
    at(page, line, x - 2, y - 2, bw + 4, bh + 4)
    local b = rawButton(page, c, BRASS, c)
    at(page, b, x, y, bw, bh)
    S.swatches[i] = register({ w = b, m = m, run = act.mineral, line = line })
    rows = row + 1
  end
  return y0 + rows * (bh + step - bw)
end
local function cutTile(page, n, x, y, w, h, named)
  local b = rawButton(page, TILE, rgba(.05, .035, .022), GLOW)
  local c = frame(b)
  local cy = named and 35 or h / 2
  local tints = { (gemImage(c, CUTS[n][2], { 1, 1, 1 }, w / 2, cy, named and 50 or 42)), (gemImage(c, CUTS[n][2] .. "-side", { 1, 1, 1 }, w - (named and 13 or 10), named and 11 or 9, named and 22 or 17)) }
  if named then
    local t = text(c, 8, WHITE, CUTS[n][1])
    t:SetJustification(1); t:SetAutoWrapText(true)
    at(c, t, 2, 66, w - 4, 32)
  end
  local shade = box(c, rgba(0, 0, 0, .7), nil, 0, 0); at(c, shade, 0, 0, w, h)
  local line = box(c, rgba(1, .9, .75, .07), GOLD, 1, 0); at(c, line, 0, 0, w, h)
  at(page, b, x, y, w, h)
  S.cuts[n] = register({ w = b, n = n, run = act.cut, tints = tints, shade = shade, line = line })
end
local function sizeButton(page, n, x, y, w, h)
  local g = SIZES[n]
  local b = wordButton(page, x, y, w, h, (g < 1 and "0.5" or string.format("%d", g)) .. " g", act.size, 10)
  b.n = n
  b.line = box(page, rgba(1, .9, .75, .07), GOLD, 1, 0); at(page, b.line, x, y, w, h)
  S.sizes[n] = b
end

-- in GemGrid's panel, which gives the room, the frame and the title
local function buildDocked(page, w, h)
  local x, y = 2, 2
  at(page, text(page, 11, WHITE, "Colour"), x, y, 90, 22)
  local step = w < 420 and 28 or 32
  y = swatchRows(page, x + 2, y + 28, w - 4, step, step - 7, 20) + 12
  at(page, box(page, rgba(.12, .075, .043)), x, y, w - 4, 1); y = y + 6
  at(page, text(page, 11, WHITE, "Cut"), x, y, 90, 22)
  local side = math.min(150, w - 3 * 97 - 12)
  at(page, text(page, 11, WHITE, "Size"), x + 3 * 97 + 6, y, 90, 22); y = y + 28
  for n = 1, #CUTS do cutTile(page, n, x + (n - 1) * 97, y, 92, 100, true) end
  for n = 1, #SIZES do sizeButton(page, n, x + 3 * 97 + 6, y + (n - 1) * 35, side, 30) end
  y = y + 116
  at(page, box(page, rgba(.12, .075, .043)), x, y, w - 4, 1); y = y + 14
  local half = math.min(330, w * .62)
  wordButton(page, x, y, half, 36, "Pick up a stone", act.pick, 12)
  S.again = wordButton(page, x + half + 8, y, math.min(190, w - half - 14), 36, "", act.again, w < 420 and 8 or 10)
  y = y + 46
  S.info = text(page, 10, MUTED, "")
  S.info:SetAutoWrapText(true)
  at(page, S.info, x, y, w - 6, 44)
end
-- a window of its own
local function buildOwn(page, w, h)
  local bronze = rgba(.42, .27, .16)
  plain(page, "ui-line", 0, 0, w, 2, bronze); plain(page, "ui-line", 0, h - 2, w, 2, bronze); plain(page, "ui-diamond", w / 2 - 9, -10, 18, 18, bronze)
  at(page, text(page, 12, GOLD, "Paste stones"), 12, 8, 200, 24)
  wordButton(page, w - 72, 9, 60, 21, "Close", function() act.open(false) end, 8)
  swatchRows(page, 12, 38, w - 24, 25, 20, 17)
  for n = 1, #CUTS do cutTile(page, n, 11 + (n - 1) * 68, 112, 62, 62, false) end
  for n = 1, #SIZES do sizeButton(page, n, 220 + (n - 1) * 57, 112, 52, 27) end
  S.again = wordButton(page, 220, 146, 166, 28, "", act.again, 9)
  wordButton(page, 11, 182, w - 22, 27, "Pick up a stone", act.pick, 10)
  S.info = text(page, 9, MUTED, "")
  S.info:SetTextOverflowPolicy(1); S.info:SetClipping(1)
  at(page, S.info, 12, h - 24, w - 24, 18)
end

local function close()
  if not S then return end
  local s = S
  S = nil
  if alive(s.host) and s.host:IsInViewport() then s.host:RemoveFromParent() end
end

-- where: the place that GemGrid gives, or nothing for a window of its own
local function open(bench, where)
  S = { pc = pc_, where = where, open = where ~= nil or set.open, buttons = {}, pictures = {}, seen = {}, said = {}, tints = {}, look = 0, dirty = true, swatches = {}, cuts = {}, sizes = {} }
  local s = S
  if s.open and not H.held then sweep() end
  if s.open then models, minerals = stock(bench) end
  s.host, s.canvas = layer(pc_, 0)
  local lib = find("/Script/UMG.Default__WidgetLayoutLibrary")
  local size, scale = lib:GetViewportSize(pc_), lib:GetViewportScale(pc_)
  s.k = where and where.k or size.Y / scale / 1080
  if not (s.k > .3 and s.k < 4) then s.k = 1 end
  s.flags = construct("VerticalBox", s.canvas); s.flags:SetVisibility(COLLAPSED); s.canvas:AddChildToCanvas(s.flags)
  s.stock = construct("CanvasPanel", s.canvas); s.stock:SetVisibility(COLLAPSED); s.canvas:AddChildToCanvas(s.stock)
  if not s.open then
    wordButton(s.canvas, X * s.k, Y * s.k, 120, 30, "Paste stones", function() act.open(true) end, 11)
    return
  end
  local x, y, w, h = X, Y, WIDTH, HEIGHT
  if where then x, y, w, h = where.x, where.y, where.w, where.h end
  local back = rawButton(s.canvas, where and CLEAR or DARK, nil) -- a button, so that clicks on it never reach what is behind
  local panel = construct("SizeBox", s.canvas)
  panel:SetWidthOverride(w); panel:SetHeightOverride(h)
  fillWith(panel, back)
  -- Around everything on the panel: set to Always, it keeps the mouse wheel from the bench even with nothing to scroll
  local wheel = construct("ScrollBox", back)
  try("mouse wheel", function()
    wheel.WidgetStyle.VerticalScrolledContentPadding = pad(0) -- by default 1 at the bottom: enough to make the panel scroll
    wheel:SetClipping(0) -- the diamond stands out above the edge
    wheel:SetConsumeMouseWheel(1)
  end)
  fillWith(back, wheel)
  local page = construct("CanvasPanel", wheel)
  wheel:AddChild(page)
  s.back, s.panel, s.alpha = back, panel, 1
  local slot = s.canvas:AddChildToCanvas(panel)
  slot:SetAutoSize(true); slot:SetPosition({ X = x * s.k, Y = y * s.k })
  if math.abs(s.k - 1) > .02 then panel:SetRenderTransformPivot({ X = 0, Y = 0 }); panel:SetRenderScale({ X = s.k, Y = s.k }) end
  if where then buildDocked(page, w, h) else buildOwn(page, w, h) end
end

local function describe()
  local over
  if S.back:IsHovered() then for _, b in ipairs(S.swatches) do if b.w:IsHovered() then over = b.m break end end end
  local m = over or chosenMineral()
  local what = string.format("%s  ·  %s  ·  %s g  ·  free", m.name, CUTS[set.cut][1], SIZES[set.size])
  say(S.info, over and m.name or S.where and what .. (H.note and "\n" .. H.note or "") or H.note or what)
end
-- what GemGrid says about the room it has for this: nil without it, false if its tab is not the open one
local function dock()
  if not present("GemGrid") then return end
  local v = { tostring(ask("GemGrid.dock") or ""):match("^(%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)$") }
  if #v < 7 then return false end
  for i = 1, 7 do v[i] = tonumber(v[i]) end
  return { x = v[1], y = v[2], w = v[3], h = v[4], k = v[5], alpha = v[6], born = v[7] }
end

---------------------------------------------------------------- every frame

local gone = 0
local function tick()
  local now = os.clock()
  if S and not (alive(S.host) and S.host:IsInViewport()) then S = nil end -- gone with its page: nothing of it may be touched any more
  if not alive(pc_) then
    pc_ = nil
    if now < nextPc then return end
    nextPc = now + 1
    local pc = FindFirstOf("BP_GCMCPlayerController_C")
    if not alive(pc) then return end
    pc_, nextPc = pc, 0
  end
  if S then
    for _, b in ipairs(clicks()) do
      b.run(b)
      if S.reopen then break end
    end
    if S.reopen then close(); nextPc = 0 end
  end
  local where = dock()
  if S and S.where and where and where ~= true and S.alpha ~= where.alpha then S.alpha = where.alpha; S.panel:SetRenderOpacity(where.alpha) end
  if now < nextPc then return end
  nextPc = now + .05
  local bench, pawn = findBench()
  if not bench then
    if H.held or pending or models then drop() end
    close(); tell("MeleeStones.alive", 0); tell("MeleeStones.busy", false); broken = nil
    return
  end
  if broken then return end
  local list = bench.ListView_Gems_0
  local here = alive(list) and #bench.SortedItemArray > 0 and onScreen(list)
  if here then tell("MeleeStones.alive", now) end
  if H.held or H.repeatAt then watch(bench, pawn, now) end
  tell("MeleeStones.busy", (H.held or H.repeatAt) and true or false)
  -- GemGrid's panel takes a moment to come: no window of its own in the meantime
  if not here then gone = now; close() return end
  if where == nil and now - gone < .4 then return end
  if where == false then close() return end
  if S and ((S.where ~= nil) ~= (where ~= nil) or where and (S.where.w ~= where.w or S.where.x ~= where.x or S.where.y ~= where.y or S.where.k ~= where.k or S.where.born ~= where.born)) then close() end
  if not S then open(bench, where) end
  if not S.open then tell("MeleeStones.hover", false) return end
  tell("MeleeStones.hover", S.back:IsHovered())
  if S.dirty then draw() end
  describe()
end

loadSettings()
loadLent()
RegisterLoadMapPreHook(function() S, pc_, broken, pending, store_, models, minerals, H = nil, nil, nil, nil, nil, nil, nil, { count = 0 } end) -- everything from the old level is gone
-- Only one copy runs: should the player have it twice (say from the Workshop and by hand), the last one started does the work.
local COPY = tostring({}) .. os.clock()
tell("MeleeStones.copy", COPY)
local function mine() return ask("MeleeStones.copy") == COPY end
LoopInGameThreadWithDelay(1, function()
  if not mine() then if S or pending then pcall(drop); pcall(close); S = nil end return end
  local ok, err = pcall(tick)
  if not ok then
    log("ERROR at '" .. step .. "': " .. tostring(err))
    broken = true
    pcall(close)
    pcall(drop)
    S = nil
    tell("MeleeStones.alive", 0); tell("MeleeStones.busy", false)
  end
end)
log("ready, version " .. VERSION)
