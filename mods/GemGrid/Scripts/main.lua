-- GemGrid 1.0.3 by Elavina, for Abyssal Lapidary 1.0.7, UE4SS 4.0.0
-- Jewellery Bench, gem case, inventory and auction: shows the faceted gems as a grid of pictures in their true base colour, instead of the text list.
--   * The game's own list stays underneath and is one click away ("Game's list").
--   * Clicking a tile runs the same game function as clicking that gem's row, resting on it shows the game's own preview.
--   * While a gem is being carried the panel is only as wide as the game's own list, and see-through until the mouse is on it.
--   * It never writes to the save, adds no items, hooks nothing and uses no keys. In its own folder it writes settings.txt, and pictures of cuts it
--     has not seen before, drawn from the shape of your gem.
--   * If the mod MeleeStones is there, its paste stones get a tab in this panel.
-- Panel helpers (construct, paint, layer, click flags) are adapted from FacetPlanner, abyssal-lapidary-mods,
-- MIT License, Copyright (c) 2026 abyssal-lapidary-mods contributors. See LICENSE.txt.

local VERSION = "1.0.3"
local TAG = "[GemGrid] "
local SMALL = 12 -- grams: "Small only" shows gems lighter than this
local HEIGHT = 590
-- where the panel is on a 1920 x 1080 page, how many columns fit there, and where the button is that brings it back
local PLACES = {
  bench = { x = 40, y = 372, min = 4, max = 18, open = "open", cols = "cols", button = { 436, 382, 96, 30 } },
  inventory = { x = 126, y = 338, min = 4, max = 6, open = "invopen", cols = "invcols", button = { 646, 366, 84, 28 } } }
local SHAPE_PATIENCE = 120 -- frames: how long to wait for the shapes of the gems, before showing them without
local GEMS = 3 -- the game's number for faceted gems on the inventory page
local TILE_W, TILE_H, GAP = 92, 100, 5
local HOLD_COLS = 5 -- while carrying a gem: as wide as the game's own list
local HOLD_ALPHA = 0.25 -- and this visible: 1 solid, 0 invisible
local HEAD, FOOT = 108, 26 -- room for the controls above and the description below the tiles

local ITEM_ID = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"
local PRICE = "Price_41_F5E48C544D681677211CA3975B2E0158"
local DETAILS = "Details_16_08FF735E42DE547762A391ADC75E158A"
local LIB = "/Game/AGCMC/Misc/FunctionLibraryGCMC.Default__FunctionLibraryGCMC_C"
local FRAME = "/Game/AGCMC/UIMisc/WBPs/WBP_GCMCBorder.WBP_GCMCBorder_C"
local FONTS = "/Game/AGCMC/UIMisc/Fonts/SourceHanSerifSC-"
local BENCH = "BP_AdornmentWorkbench_C" -- what the player controls at the Jewellery Bench
local FOLDER = (debug.getinfo(1, "S").source:gsub("^@", "")):match("^(.*)[\\/][Ss]cripts[\\/]") or "ue4ss/Mods/GemGrid"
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

---------------------------------------------------------------- settings (kept in this mod's folder)

local set = { open = true, cols = 5, invopen = true, invcols = 6, tab = "gems", group = "colour", sort = "heavy", small = false }
local function loadSettings()
  local f = io.open(FOLDER .. "/settings.txt", "r")
  if not f then return end
  for line in f:lines() do
    local k, v = line:match("^(%a+)=(%w+)")
    if k == "cols" or k == "invcols" then
      local p = k == "cols" and PLACES.bench or PLACES.inventory
      set[k] = math.max(p.min, math.min(p.max, math.floor(tonumber(v) or set[k])))
    elseif k == "open" or k == "invopen" or k == "small" then set[k] = v == "true"
    elseif k == "tab" and (v == "gems" or v == "paste") then set.tab = v
    elseif k == "group" and (v == "colour" or v == "cut" or v == "none") then set.group = v
    elseif k == "sort" and (v == "heavy" or v == "light" or v == "quality" or v == "price") then set.sort = v end
  end
  f:close()
end
local function saveSettings()
  local f = io.open(FOLDER .. "/settings.txt", "w")
  if not f then once("settings could not be saved") return end
  for _, k in ipairs({ "open", "cols", "invopen", "invcols", "group", "sort", "small", "tab" }) do f:write(k, "=", tostring(set[k]), "\n") end
  f:close()
end

---------------------------------------------------------------- what is known about each gem (plain Lua, no game objects)

local GRADES = { "Crude", "Ordinary", "Fine", "Superb", "Perfect", "Exquisite" }
local gradeColor = { { .20, .20, .20 }, { .30, .32, .28 }, { .03, .20, .55 }, { .28, .04, .60 }, { .75, .55, .02 }, { .70, .02, .02 } }
local FAMILIES = { -- order on the screen, and the colour of the button (linear)
  { "Red", 1, .01, .015 }, { "Pink", .95, .33, .55 }, { "Orange", 1, .32, .03 }, { "Yellow", 1, .66, .06 }, { "Green", .10, .62, .08 },
  { "Teal", .06, .52, .42 }, { "Light blue", .22, .62, 1 }, { "Blue", .01, .14, .85 }, { "Purple", .36, .16, .72 }, { "Brown", .33, .18, .09 }, { "White", .92, .92, .92 } }
local familyRank = {}
for i, f in ipairs(FAMILIES) do familyRank[f[1]] = i end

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

-- Pictures of cuts, drawn from the game's own gem shapes: file, and the longer side of such a gem of one gram, in the game's units, so
-- that tiles show how big gems really are next to each other. Any other cut is drawn from the player's own gem when it first turns up.
local CUTS = { ["RoundBrilliant"] = { "round", 1.12 }, ["DoubleCrown_RoundBrilliant"] = { "round2", 1.18 }, ["Portuguese2Bands"] = { "doublering", 1.21 }, ["Rose_Round_Pavilion"] = { "roundrose", 1.30 },
  ["Oval"] = { "oval", 1.58 }, ["Rose_Oval_Pavilion"] = { "ovalrose", 1.52 }, ["Pear"] = { "pear", 1.52 }, ["Briolette_Drop"] = { "drop", 1.35 }, ["Marquise"] = { "marquise", 2.00 },
  ["DoubleCrown_Marquise"] = { "marquise2", 2.01 }, ["Trillion"] = { "trillion", 1.24 }, ["DoubleCrown_Trillion"] = { "trillion2", 1.36 }, ["Asscher"] = { "asscher", 1.10 },
  ["Emerald"] = { "emerald", 1.53 }, ["Radiant"] = { "radiant", 1.50 }, ["CushionBrilliant"] = { "cushion", 1.24 }, ["Peruzzi"] = { "peruzzi", .97 }, ["Princess"] = { "princess", 1.09 },
  ["Hexagon_Step_Shallow"] = { "hexagon", 2.00 }, ["Heart"] = { "heart", 1.39 }, ["Arrowhead"] = { "arrowhead", 1.47 }, ["Mosaic"] = { "mosaic", 1.17 }, ["Clover"] = { "clover", 1.35 },
  ["FivePointStar"] = { "star5", 1.40 }, ["Sunburst"] = { "star8", 1.36 } }
local cutKey = {} -- the name of a cut on the screen, in the language of the game > the name the game itself has for it
local drawer = dofile(FOLDER .. "/Scripts/drawer.lua")
local studying, failed -- the cut that is being drawn; cuts that could not be
failed = {}
local function ownFile(cut)
  cut = cutKey[cut] or cut
  return "cut-" .. cut:gsub("[^%w]", function(c) return string.format("%02x", c:byte()) end)
end
-- file and length of a cut's picture, or nothing if there is none yet
local function pictureOf(cut)
  cut = cutKey[cut] or cut
  local p = CUTS[cut]
  if p then return p[1], p[2] end
  if failed[cut] then return "round", 1.12 end
  local name = ownFile(cut)
  local f = io.open(FOLDER .. "/icons/" .. name .. ".txt", "r")
  if not f then return end
  local long = tonumber(f:read("l"))
  f:close()
  if not long then return end
  CUTS[cut] = { name, long }
  return name, long
end

local function gemId(item)
  local g = item[ITEM_ID]
  return string.format("%08X%08X%08X%08X", g.A & 0xffffffff, g.B & 0xffffffff, g.C & 0xffffffff, g.D & 0xffffffff)
end
local function guidText(g) return string.format("%08X%08X%08X%08X", g.A & 0xffffffff, g.B & 0xffffffff, g.C & 0xffffffff, g.D & 0xffffffff) end

local colours, names, known = {}, {}, {} -- by mineral row name; by gem id
local function mineralColour(lib, pc, row)
  if colours[row] then return colours[row] end
  local c = try("colour of " .. row, function()
    local at, name, mat = {}, {}, {}
    lib:GetIndexFromMaterialName(FName(row), pc, at)
    local index = at["Material Index"]
    if not index then return end
    lib:GetMineralMaterialByIndex(index, pc, name, mat)
    return mat.Color and { mat.Color.R, mat.Color.G, mat.Color.B }
  end)
  colours[row] = c or { .5, .5, .5 }
  return colours[row]
end
local function mineralName(lib, pc, row)
  if not names[row] then
    names[row] = try("name of " .. row, function()
      local at, name, mat = {}, {}, {}
      lib:GetIndexFromMaterialName(FName(row), pc, at)
      lib:GetMineralMaterialByIndex(at["Material Index"], pc, name, mat)
      return mat.MineralName:ToString()
    end) or row
  end
  return names[row]
end
-- What a cut is called: by the game's files, and on the screen. Both come with the shape of the gem.
local function cutOf(shapes, item)
  if not shapes or not shapes:Contains(item[ITEM_ID]) then return end
  local method = shapes:Find(item[ITEM_ID]):get().DA_Item
  if not alive(method) then return end
  local title = method.Name:ToString():gsub(" Cut$", ""):gsub(" Cut (%u+)$", " %1")
  return method:GetFName():ToString():gsub("^FacetMethod_", ""), title ~= "" and title or nil
end
local function describe(lib, pc, item, id, shapes)
  local d, full, simple = {}, {}, {}
  item[DETAILS]:ForEach(function(k, v) d[k:get():ToString()] = v:get():ToString() end)
  lib:GetNameFromItemData(item, pc, full)
  lib:GetSimpleGemNameFromItemData(item, pc, simple)
  full, simple = full.Name and full.Name:ToString() or "?", simple.Name and simple.Name:ToString() or ""
  local q = math.floor(tonumber(d.MineralQuality) or 0)
  local rest = full
  if GRADES[q] and rest:sub(1, #GRADES[q] + 1) == GRADES[q] .. " " then rest = rest:sub(#GRADES[q] + 2) end
  local mineral, cut = simple ~= "" and simple or rest, rest
  local _, to = rest:find(simple, 1, true)
  if simple ~= "" and to then cut = rest:sub(to + 1) end
  cut = cut:gsub("^%s+", ""):gsub("%s+$", ""):gsub(" Cut$", ""):gsub(" Cut (%u+)$", " %1")
  -- paste stones have names of their own: "Diamond Imitation · Marquise Cut"
  local paste = d.JewelryImitation ~= nil
  if paste then
    mineral = mineralName(lib, pc, d.MineralRowName or "?")
    cut = (full:match("·%s*(.+)$") or full):gsub(" Cut$", ""):gsub(" Cut (%u+)$", " %1")
  end
  local key, title = try("cut of a gem", cutOf, shapes, item)
  cut = title or cut ~= "" and cut or "Other"
  if key then cutKey[cut] = key end
  local c = mineralColour(lib, pc, d.MineralRowName or "?")
  local fam, hue = family(c)
  if fam == "Red" and hue < 180 then hue = hue + 360 end
  return { id = id, full = full, mineral = mineral, cut = cut, paste = paste, q = paste and 0 or q, weight = tonumber(d.NetWeight) or 0, price = tonumber(item[PRICE]) or 0, color = c, family = fam, hue = hue }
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

local function thousands(n)
  local t = string.format("%d", math.floor(n + .5))
  while true do local u, k = t:gsub("^(-?%d+)(%d%d%d)", "%1,%2"); t = u; if k == 0 then return t end end
end

---------------------------------------------------------------- the open panel

local S          -- everything about the open panel
local broken     -- stopped after an error, until the bench is left
local colourFilter, cutFilter -- only while the game runs
local choosing = false        -- the page with all cuts is open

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
local DEFAULT_PICTURE = "round"
-- "pear-side-lines" > "pear", "-side-lines"
local function splitPicture(name)
  for _, part in ipairs({ "-side-lines", "-side", "-lines" }) do
    if name:sub(-#part) == part then return name:sub(1, -#part - 1), part end
  end
  return name, ""
end
local function picture(name)
  local t = S.pictures[name]
  if alive(t) then return t end
  t = find("/Script/Engine.Default__KismetRenderingLibrary"):ImportFileAsTexture2D(S.pc, PICTURES .. name .. ".png")
  if not alive(t) then
    local cut, part = splitPicture(name)
    if cut == DEFAULT_PICTURE or cut:find("^ui%-") then error("picture cannot be read: " .. name, 0) end
    once("picture cannot be read: " .. name .. ". A round one is shown instead.")
    os.remove(FOLDER .. "/icons/" .. cut .. ".txt") -- one that this mod drew itself is drawn anew next time; the others have no such file
    t = picture(DEFAULT_PICTURE .. part)
    S.pictures[name] = t
    return t
  end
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

local act = {} -- what the buttons do

local function frame(b)
  local c = construct("CanvasPanel", b)
  c:SetVisibility(NO_CLICKS)
  fillWith(b, c)
  return c
end
local function newTile(g)
  local icon, long = pictureOf(g.cut)
  local b = rawButton(S.inside, TILE, rgba(.05, .035, .022), GLOW)
  local c = frame(b)
  local q = gradeColor[g.q]
  if q then
    plain(c, "ui-tint", 1, TILE_H - 46, TILE_W - 2, 45, rgba(q[1], q[2], q[3], .34)) -- the quality, like the rows of the game's list
    at(c, box(c, rgba(q[1], q[2], q[3])), 1, TILE_H - 3, TILE_W - 2, 2)
  end
  local side = long * math.max(g.weight, .1) ^ (1 / 3) -- the gem's longer side; a pear of 118 g has 7.7
  gemImage(c, icon, g.color, TILE_W / 2, 35, math.min(62, 17 + 45 * (side / 7.75) ^ .75))
  gemImage(c, icon .. "-side", g.color, TILE_W - 13, 11, 22)
  local name = g.paste and g.mineral .. " (paste)" or g.mineral
  local small = fitting(name, 9, TILE_W - 5)
  caption(c, name, 0, 65 + (9 - small) * .8, TILE_W, small, WHITE)
  local priced = S.kind == "inventory" and S.prices
  caption(c, string.format("%.1f g", g.weight) .. (priced and "  ·  " .. thousands(g.price) or ""), 1, priced and 80 or 79, TILE_W - 2, priced and 7 or 8, rgba(.45, .37, .27))
  local used = box(c, rgba(0, 0, 0, .66), nil, 0, 0)
  at(c, used, 0, 0, TILE_W, TILE_H)
  local word = caption(c, "in use", 2, 26, TILE_W - 4, 10, GOLD)
  local mark = box(c, rgba(1, .9, .75, .07), GOLD, 1, 0)
  at(c, mark, 0, 0, TILE_W, TILE_H)
  used:SetVisibility(COLLAPSED); word:SetVisibility(COLLAPSED); mark:SetVisibility(COLLAPSED)
  local tile = register({ w = b, id = g.id, run = act.pick, used = used, word = word, mark = mark })
  S.seen[used], S.seen[word], S.seen[mark] = COLLAPSED, COLLAPSED, COLLAPSED
  local p = S.place[g.id]
  tile.slot = at(S.inside, b, p and p[1] or 0, p and p[2] or 0, TILE_W, TILE_H)
  tile.x, tile.y = p and p[1], p and p[2]
  show(b, p ~= nil and not choosing, VISIBLE)
  S.tiles[g.id] = tile
end
local function newCut(cut)
  local icon = pictureOf(cut) or "round"
  local b = rawButton(S.inside, TILE, rgba(.05, .035, .022), GLOW)
  local c = frame(b)
  gemImage(c, icon, { .75, .72, .66 }, TILE_W / 2, 30, 44)
  gemImage(c, icon .. "-side", { .75, .72, .66 }, TILE_W - 13, 11, 22)
  local label = text(c, 8, WHITE, cut)
  label:SetJustification(1); label:SetAutoWrapText(true)
  at(c, label, 2, 55, TILE_W - 4, 30)
  local count = caption(c, "", 2, 85, TILE_W - 4, 7, rgba(.45, .37, .27))
  local tile = register({ w = b, cut = cut, run = act.chooseCut, count = count })
  tile.slot = at(S.inside, b, 0, 0, TILE_W, TILE_H)
  S.cuts[cut] = tile
  return tile
end
local function move(tile, x, y) if tile.x ~= x or tile.y ~= y then tile.x, tile.y = x, y; tile.slot:SetPosition({ X = x, Y = y }) end end

local function heading(i, s, y)
  local h = S.heads[i]
  if not h then
    h = { text = text(S.inside, 11, WHITE), line = box(S.inside, rgba(.12, .075, .043)) }
    h.a, h.b = at(S.inside, h.text, 2, y, 400, 22), at(S.inside, h.line, 0, y + 21, S.wide, 1)
    S.heads[i] = h
  end
  h.a:SetPosition({ X = 2, Y = y }); h.b:SetPosition({ X = 0, Y = y + 21 }); h.b:SetSize({ X = S.wide, Y = 1 })
  say(h.text, s); show(h.text, true); show(h.line, true)
end

local GROUP_NAMES = { colour = "By colour", cut = "By cut", none = "Not grouped" }
-- where the panel is at its narrowest
local SHORT = { ["Not grouped"] = "Ungrouped", ["Heaviest first"] = "Heaviest", ["Lightest first"] = "Lightest", ["Best quality first"] = "Best quality", ["Highest price first"] = "Top price", ["Back to gems"] = "Back" }
local function short(s) return S.cols < 5 and SHORT[s] or s end
local SORT_NAMES = { heavy = "Heaviest first", light = "Lightest first", quality = "Best quality first", price = "Highest price first" }
local SORTS = {
  heavy = function(a, b) if a.weight ~= b.weight then return a.weight > b.weight end end,
  light = function(a, b) if a.weight ~= b.weight then return a.weight < b.weight end end,
  quality = function(a, b) if a.q ~= b.q then return a.q > b.q end if a.weight ~= b.weight then return a.weight > b.weight end end,
  price = function(a, b) if a.price ~= b.price then return a.price > b.price end end }

-- which gems go where; the tiles themselves are built over the next frames
local function layout()
  local gems, cuts, colourCount, listed, pasted = {}, {}, {}, 0, 0
  for _, id in ipairs(S.ids) do
    local g = known[id]
    local hidden = g and g.paste and S.kind == "bench" -- the bench lists the paste stones of the piece; they cannot be picked again
    if hidden then pasted = pasted + (S.used[id] and 1 or 0) elseif g then listed = listed + 1 end
    if g and not hidden and not (set.small and g.weight >= SMALL) then
      if not cutFilter or g.cut == cutFilter then colourCount[g.family] = (colourCount[g.family] or 0) + 1 end
      if not colourFilter or g.family == colourFilter then
        cuts[g.cut] = (cuts[g.cut] or 0) + 1
        if not cutFilter or g.cut == cutFilter then gems[#gems + 1] = g end
      end
    end
  end
  local groupOf = set.group == "colour" and function(g) return familyRank[g.family], g.family end
    or set.group == "cut" and function(g) return g.cut, g.cut end or function() return 0, nil end
  local better = SORTS[set.sort]
  table.sort(gems, function(a, b)
    local ga, gb = groupOf(a), groupOf(b)
    if ga ~= gb then return ga < gb end
    local r = better(a, b)
    if r ~= nil then return r end
    if a.hue ~= b.hue then return a.hue < b.hue end
    return a.id < b.id
  end)
  S.place, S.queue = {}, {}
  local y, col, group, heads, last = 0, 0, nil, 0, nil
  if choosing then
    local list = {}
    for cut in pairs(cuts) do list[#list + 1] = cut end
    table.sort(list)
    for i, cut in ipairs(list) do
      local tile = S.cuts[cut] or newCut(cut)
      say(tile.count, cuts[cut] .. (cuts[cut] == 1 and " gem" or " gems"))
      move(tile, (i - 1) % S.cols * (TILE_W + GAP), 26 + (i - 1) // S.cols * (TILE_H + GAP))
    end
    heading(1, "Choose a cut", 0); heads = 1
    y = 26 + math.ceil(#list / S.cols) * (TILE_H + GAP)
  else
    local count = {}
    for _, g in ipairs(gems) do local k = groupOf(g); count[k] = (count[k] or 0) + 1 end
    for _, g in ipairs(gems) do
      local k, name = groupOf(g)
      if k ~= last then
        if last then y = y + TILE_H + GAP + 5 end
        col, last = 0, k
        if name then heads = heads + 1; heading(heads, name .. "   " .. count[k], y); y = y + 26 end
      elseif col == S.cols then col, y = 0, y + TILE_H + GAP end
      S.place[g.id] = { col * (TILE_W + GAP), y }
      if not S.tiles[g.id] then S.queue[#S.queue + 1] = g.id end
      col = col + 1
    end
    if #gems > 0 then y = y + TILE_H + GAP end
  end
  for i = heads + 1, #S.heads do show(S.heads[i].text, false); show(S.heads[i].line, false) end
  for id, tile in pairs(S.tiles) do
    local p = S.place[id]
    if p then move(tile, p[1], p[2]) end
    show(tile.w, p ~= nil, VISIBLE)
  end
  for cut, tile in pairs(S.cuts) do show(tile.w, choosing and cuts[cut] ~= nil, VISIBLE) end
  S.size:SetHeightOverride(math.max(y, 10))
  local x = 52
  for _, b in ipairs(S.swatches) do
    local there = not b.family or colourCount[b.family] ~= nil or colourFilter == b.family
    show(b.w, there, VISIBLE)
    if b.family and there then b.slot:SetPosition({ X = x, Y = 47 }); b.under:SetPosition({ X = x - 2, Y = 45 }); x = x + S.step end
    show(b.line, colourFilter == b.family)
  end
  say(S.cutButton.text, choosing and short("Back to gems") or cutFilter and cutFilter .. "  ×" or "All cuts")
  say(S.groupButton.text, short(GROUP_NAMES[set.group]))
  say(S.sortButton.text, short(SORT_NAMES[set.sort]))
  tint(S.cutButton.text, (cutFilter or choosing) and GOLD or WHITE)
  tint(S.smallButton.text, set.small and GOLD or GREY)
  show(S.smallMark, set.small)
  S.listed, S.pasted = listed, pasted
  S.shown = #gems
  S.dirty, S.marks = false, true
end

---------------------------------------------------------------- talking to the bench

-- Finds the gem in the game's list as it is now, and what the game's own row would hand over for it. Rows that are on the screen
-- must agree with the list, otherwise nothing is done.
local function rowId(row)
  local id = gemId(row["Item Data"])
  if id:find("[^0]") then return id end
  local line = row.WBP_ItemLine_C_0
  return alive(line) and gemId(line.ItemData) or id
end
local function resolve(id)
  local bench = S.bench()
  if not bench then return end
  local items, list = bench.SortedItemArray, bench.ListView_Gems_0
  if not alive(list) then return end
  local index
  for i = 1, #items do if gemId(items[i]) == id then index = i - 1 break end end
  if not index then return end
  local entry = list:GetItemAt(index)
  if not alive(entry) or entry.Index ~= index then once("the list is in another order than expected") return end
  local rows, sure, wrong, row = list.EntryWidgetPool.ActiveWidgets, 0, 0, nil
  for i = 1, #rows do
    local r = rows[i]
    if alive(r) and className(r) == "WBP_JewelryCompitem_C" and r.Index >= 0 and r.Index < #items then
      if rowId(r) == gemId(items[r.Index + 1]) then sure, row = sure + 1, row or r else wrong = wrong + 1 end
    end
  end
  if sure == 0 or wrong >= sure then once("rows that agree with the list: " .. sure .. ", that do not: " .. wrong) return end
  local comp = entry.Comp
  if not alive(comp) then comp = row.DA_Comp end
  return { bench = bench, comp = comp, index = index, variant = row["DA Variant"], item = items[index + 1] }
end

local function unhover()
  local id = S.previewed
  if not id then return end
  S.previewed = nil
  local r = resolve(id)
  if r then r.bench:OnUnhover_Event(r.comp, r.index, r.variant, r.item) end
end
local function hover(id)
  if S.previewed == id then return end
  unhover()
  local r = id and resolve(id)
  if r then r.bench:OnHover_Event(r.comp, r.index, r.variant, r.item); S.previewed = id end
end

local pc_, nextPc = nil, 0
local function heldSigns(bench)
  local signs, pawn, picture = {}, alive(pc_) and pc_.Pawn, bench.SizeBox_CompPhantom
  local piece = alive(pawn) and pawn.CurrentJewelryCompPhantom
  signs.piece = alive(piece) and not piece:IsActorBeingDestroyed()
  signs.picture = alive(picture) and picture:IsVisible() and picture:GetRenderOpacity() > .01
  return signs
end

-- Inventory page: the same call that a click on the gem's row makes. It only selects the gem; selling or registering it is still up to
-- the game's own button.
local function pickInventory(id)
  local page = S.owner()
  if not page then return end
  local items, sources = page.SortedItemArray, page.SortedSourceIndices
  for i = 1, #items do
    if gemId(items[i]) == id then
      local source = i <= #sources and sources[i] or i - 1
      page:ItemLine_ClickByGuid(items[i][ITEM_ID], source)
      local now = guidText(page.CurrentItemData[ITEM_ID])
      log("selected " .. known[id].full .. (now == id and "" or ", but the page shows another gem"))
      if now ~= id then S.note = "The game selected another gem. Please check the details, or use the game's list." end
      S.slow = 0
      return true
    end
  end
end

function act.pick(b)
  if S.kind == "inventory" then
    if not pickInventory(b.id) then S.note = "This gem is not in the list any more."; S.slow = 0 end
    return
  end
  if S.used[b.id] then S.note = "That gem is already in this piece."; return end
  local r = resolve(b.id)
  if not r then S.note = "Could not pick this one here. Please use the game's list."; return end
  log("picked " .. known[b.id].full .. ", row " .. r.index)
  if not S.carry then S.idle = heldSigns(r.bench) end -- signs that are there without a gem in hand say nothing
  r.bench:OnCompItemClick_Event(r.comp, r.index, r.variant, r.item)
  S.held, S.heldAt, S.felt, S.stuck = b.id, os.clock(), nil, false
  S.slow = 0
end
function act.chooseCut(b) cutFilter, choosing, S.dirty, S.top = b.cut, false, true, true end
function act.cut()
  if choosing then choosing = false elseif cutFilter then cutFilter = nil else choosing = true end
  S.dirty, S.top = true, true
end
function act.colour(b) colourFilter = b.family ~= colourFilter and b.family or nil; S.dirty, S.top = true, true end
-- lists that open below their head
function act.menu(b) S.menu = S.menu ~= b.menu and b.menu or nil; S.opened = true end
function act.choose(b) set[b.key] = b.value; S.dirty, S.top = true, true; saveSettings() end
function act.tab(b) if set.tab ~= b.tab then set.tab = b.tab; saveSettings() end end
function act.small() set.small = not set.small; S.dirty, S.top = true, true; saveSettings() end
function act.open(on) set[S.at.open] = on; S.again = true; saveSettings() end


-- The preview window of the game lies under a wide panel, so it moves to the right for as long as the panel is open.
-- What is moved: the outermost part that holds the preview picture, but not the gem list.
local function previewWindow(bench)
  local render, list = bench.GemPreviewRender_0, bench.ListView_Gems_0
  if not alive(render) or not alive(list) then return end
  local above = {}
  local w = list
  for _ = 1, 40 do w = w:GetParent(); if not alive(w) then break end above[w:GetAddress()] = true end
  local part = render
  for _ = 1, 40 do
    local up = part:GetParent()
    if not alive(up) or above[up:GetAddress()] or className(up) == "CanvasPanel" then return part end
    part = up
  end
end
local function shift(bench, by)
  try("moving the preview", function()
    local w = previewWindow(bench)
    if alive(w) then w:SetRenderTranslation({ X = by, Y = 0 }); once("preview window: " .. className(w) .. " " .. w:GetFName():ToString()) end
  end)
end

local function findBench()
  if not alive(pc_) then return end
  local pawn = pc_.Pawn
  if not alive(pawn) or className(pawn) ~= BENCH then return end
  local bench = pawn.WBP_JewelryMaking
  if alive(bench) and bench:IsVisible() then return bench end
end

local veiled = {} -- parts of the game that this mod does not let be drawn
-- is this really on the screen: the part itself and everything it lies in
local function onScreen(part)
  local w = part
  for _ = 1, 40 do
    if not w:IsVisible() or w ~= part and not veiled[w:GetAddress()] and w:GetRenderOpacity() < .05 then return false end
    local up = w:GetParent()
    if not alive(up) then return true end
    if className(up) == "WidgetSwitcher" then -- only one of its pages is shown
      local page = up:GetActiveWidget()
      if not alive(page) or page:GetAddress() ~= w:GetAddress() then return false end
    end
    w = up
  end
  return true
end
-- The page with the faceted gems of the inventory, the gem case or the auction. All of them are the same page in the same window.
local function findInventory()
  if not alive(pc_) then return end
  for _, key in ipairs({ "WBP_CharacterWindow", "LastCharacterWindow" }) do
    local win = pc_[key]
    if alive(win) and win:IsVisible() and (win:IsInViewport() or pc_.ViewingCharacterWindow) then
      local page = win.Page_Inventory
      if alive(page) and page.CurrentItemType == GEMS then return page, win end
    end
  end
end
-- the same page whatever it shows and whether or not it is still open: to give the game's list back
local function anyInventory()
  if not alive(pc_) then return end
  for _, key in ipairs({ "WBP_CharacterWindow", "LastCharacterWindow" }) do
    local win = pc_[key]
    if alive(win) and alive(win.Page_Inventory) then return win.Page_Inventory end
  end
end
-- what is on the screen now: its kind (nil: nothing to show a grid for), the page, and the window it is in
local function findPlace()
  local page, win = findInventory()
  if page then
    local list = page.ListView_Inventory_0
    if alive(list) and #page.SortedItemArray > 0 and onScreen(list) and onScreen(page) then return "inventory", page, win end
  end
  local bench = findBench()
  if bench then
    local list = bench.ListView_Gems_0
    if alive(list) and #bench.SortedItemArray > 0 and onScreen(list) then return "bench", bench end
    return nil, bench
  end
  return nil, page
end
-- in front of the window that the page is in, but not of anything the game opens later
local function orderOf(win)
  local z = try("order of the window", function()
    for _, sub in ipairs(FindAllOf("GameViewportSubsystem") or {}) do
      if alive(sub) and not sub:GetFullName():find("Default__", 1, true) then return sub:GetWidgetSlot(win).ZOrder end
    end
  end)
  if type(z) ~= "number" then z = 100 end
  once("order of the game's window: " .. z)
  return z
end

---------------------------------------------------------------- opening and closing


-- gives the panel this many columns; every part gets its new place, nothing is built again
local function fit(cols)
  S.cols = cols
  local wide = cols * (TILE_W + GAP) - GAP
  local full = wide + 34
  S.wide, S.full = wide, full
  local function to(slot, x, y, w, h) slot:SetPosition({ X = x, Y = y }); slot:SetSize({ X = w, Y = h }) end
  S.panel:SetWidthOverride(full)
  S.size:SetWidthOverride(wide)
  to(S.lineTop, 0, 0, full, 2); to(S.lineBottom, 0, HEIGHT - 2, full, 2); to(S.diamond, full / 2 - 9, -10, 18, 18)
  to(S.back2.slot, full - 104, 12, 92, 24)
  to(S.gemsPage, 0, 0, full, HEIGHT)
  to(S.gripSlot, full - 9, 0, 9, HEIGHT)
  local step = math.min(36, (full - 20 - 44) / #FAMILIES)
  S.step = step
  for i = 2, #S.swatches do
    local b = S.swatches[i]
    b.slot:SetSize({ X = step - 7, Y = 20 }); b.under:SetSize({ X = step - 3, Y = 24 })
  end
  local room, x = full - 26, 10
  for i, b in ipairs({ S.cutButton, S.groupButton, S.sortButton, S.smallButton }) do
    local w = math.min(({ 190, 130, 170, 100 })[i], room * (cols < 5 and { .22, .275, .285, .215 } or { .25, .245, .32, .18 })[i])
    resize(b, x, 75, w)
    if b.list then b.list:SetPosition({ X = x, Y = 100 }) end
    if b == S.smallButton then S.smallMarkSlot:SetPosition({ X = x + 6, Y = 96 }); S.smallMarkSlot:SetSize({ X = w - 14, Y = 1 }) end
    x = x + w + 2
  end
  to(S.scrollSlot, 10, HEAD, wide + 14, HEIGHT - HEAD - FOOT)
  to(S.infoSlot, 12, HEIGHT - FOOT + 3, full - 24, FOOT - 4)
  S.dirty = true
end

-- a list of choices below its head; built last, so that it lies above everything else
local function menu(canvas, head, key, order, names, w)
  local holder = construct("CanvasPanel", canvas)
  local h = #order * 26 + 8
  at(holder, box(holder, rgba(.004, .003, .002, .98), BRASS, 1, 0), 0, 0, w, h)
  head.list = at(canvas, holder, 0, 0, w, h)
  head.menu, head.holder, head.options = key, holder, {}
  for i, v in ipairs(order) do
    local b = textButton(holder, 4, 4 + (i - 1) * 26, w - 8, 26, names[v], act.choose, 10)
    b.key, b.value, b.option = key, v, true
    head.options[i] = b
  end
  holder:SetVisibility(COLLAPSED); S.seen[holder] = COLLAPSED
end

local function buildPanel(canvas)
  local back = rawButton(canvas, DARK, nil) -- a button, so that clicks on the panel never reach what is behind it
  local size = construct("SizeBox", canvas)
  size:SetHeightOverride(HEIGHT)
  fillWith(size, back)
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
  S.back, S.panel = back, size
  local slot = canvas:AddChildToCanvas(size)
  slot:SetAutoSize(true); slot:SetPosition({ X = S.at.x * S.k, Y = S.at.y * S.k })
  if math.abs(S.k - 1) > .02 then size:SetRenderTransformPivot({ X = 0, Y = 0 }); size:SetRenderScale({ X = S.k, Y = S.k }) end
  local bronze = rgba(.42, .27, .16)
  local _
  _, S.lineTop = plain(page, "ui-line", 0, 0, 10, 2, bronze)
  _, S.lineBottom = plain(page, "ui-line", 0, 0, 10, 2, bronze)
  _, S.diamond = plain(page, "ui-diamond", 0, 0, 18, 18, bronze)

  -- first line: the gems, the paste stones if that mod is there, and the way back
  S.tabs = {}
  for i, t in ipairs({ { "gems", "Faceted gems" }, { "paste", "Paste stones" } }) do
    local b = textButton(page, 8 + (i - 1) * 124, 10, 120, 28, t[2], act.tab, 12)
    b.tab, b.under = t[1], plain(page, "ui-line", 10 + (i - 1) * 124, 38, 112, 2, bronze)
    S.tabs[i] = b
  end
  S.back2 = wordButton(page, 0, 12, 92, 24, "Game's list", function() act.open(false) end, 9)

  -- everything about the gems
  local gems = construct("CanvasPanel", page)
  gems:SetVisibility(NO_CLICKS_SELF)
  S.gems, S.gemsPage = gems, at(page, gems, 0, 0, 10, HEIGHT)
  local all = textButton(gems, 8, 45, 38, 24, "All", act.colour, 10)
  all.line = plain(gems, "ui-line", 12, 67, 28, 2, GOLD)
  S.swatches = { all }
  for _, f in ipairs(FAMILIES) do
    local c = rgba(f[2], f[3], f[4])
    local line = box(gems, CLEAR, GOLD, 1, 0)
    local under = at(gems, line, 0, 45, 26, 24)
    local b = rawButton(gems, c, BRASS, c)
    b:SetToolTipText(FText(f[1]))
    local s = register({ w = b, slot = at(gems, b, 0, 47, 26, 20), run = act.colour, family = f[1], line = line, under = under })
    S.swatches[#S.swatches + 1] = s
  end
  S.cutButton = textButton(gems, 0, 75, 90, 24, "", act.cut, 10, true)
  S.groupButton = textButton(gems, 0, 75, 90, 24, "", act.menu, 10, true)
  S.sortButton = textButton(gems, 0, 75, 90, 24, "", act.menu, 10, true)
  S.smallButton = textButton(gems, 0, 75, 90, 24, "Under " .. SMALL .. " g", act.small, 10)
  S.smallMark, S.smallMarkSlot = plain(gems, "ui-line", 0, 96, 60, 1, GOLD)

  local scroll = construct("ScrollBox", gems)
  for _, brush in ipairs({ "NormalThumbImage", "HoveredThumbImage", "DraggedThumbImage" }) do
    try("scroll bar", function() paint(scroll.WidgetBarStyle[brush], brush == "NormalThumbImage" and rgba(.13, .105, .08) or rgba(.27, .22, .16)) end)
  end
  try("scroll bar", function() scroll:SetScrollbarThickness({ X = 4, Y = 4 }) end)
  S.scroll, S.scrollSlot = scroll, at(gems, scroll, 10, HEAD, 100, HEIGHT - HEAD - FOOT)
  S.size = construct("SizeBox", scroll)
  S.inside = construct("CanvasPanel", S.size)
  fillWith(S.size, S.inside)
  scroll:AddChild(S.size)
  S.info = text(gems, 9, WHITE, "")
  S.info:SetTextOverflowPolicy(1); S.info:SetClipping(1)
  S.infoSlot = at(gems, S.info, 12, HEIGHT - FOOT + 3, 100, FOOT - 4)
  menu(gems, S.groupButton, "group", { "colour", "cut", "none" }, GROUP_NAMES, 130)
  menu(gems, S.sortButton, "sort", { "heavy", "light", "quality", "price" }, SORT_NAMES, 170)

  -- the right edge can be dragged
  local grip = rawButton(page, CLEAR, nil, rgba(.27, .165, .092, .55))
  grip:SetToolTipText(FText("Drag to make the panel wider or narrower"))
  S.grip, S.gripSlot = grip, at(page, grip, 0, 0, 9, HEIGHT)
  local g = frame(grip)
  for i = 0, 1 do at(g, box(g, rgba(.42, .27, .16)), 3 + i * 3, HEIGHT / 2 - 16, 1, 32) end
  fit(set[S.at.cols])
end
-- which tab, which list
local function pages()
  local paste = S.kind == "bench" and present("MeleeStones")
  S.docked = paste and set.tab == "paste"
  show(S.tabs[2].w, paste, VISIBLE); show(S.tabs[2].under, S.docked)
  show(S.tabs[1].under, paste and not S.docked)
  tint(S.tabs[1].text, S.docked and GREY or GOLD); tint(S.tabs[2].text, S.docked and GOLD or GREY)
  show(S.gems, not S.docked, NO_CLICKS_SELF)
  if S.docked or choosing then S.menu = nil end
  for _, head in ipairs({ S.groupButton, S.sortButton }) do
    show(head.holder, S.menu == head.menu, NO_CLICKS_SELF)
    for _, o in ipairs(head.options) do tint(o.text, set[o.key] == o.value and GOLD or WHITE) end
  end
end
-- the edge follows the mouse for as long as it is held
local function drag(bench)
  local held = S.grip:IsPressed()
  if held then
    local lib = find("/Script/UMG.Default__WidgetLayoutLibrary")
    local mouse = lib:GetMousePositionOnViewport(pc_)
    local cols = math.floor((mouse.X / S.k - S.at.x - 34 + GAP) / (TILE_W + GAP) + .5)
    cols = math.max(S.at.min, math.min(S.at.max, cols))
    S.dragging = true
    if cols ~= S.cols then set[S.at.cols] = cols; S.slim = nil; fit(cols) end
  elseif S.dragging then
    S.dragging = nil
    saveSettings()
    S.refit = true
  end
end

-- the game's own list lies behind the panel and is not drawn while the panel is open; it goes on working
local function drawList(owner, on)
  -- not the bench's Window_ItemList: the game puts a larger part of the page in there later on
  local parts = S and S.kind == "inventory" and { owner.Window_ItemList } or { owner.ListView_Gems_0, owner.GemSortControls_0 }
  for _, w in pairs(parts) do if alive(w) then w:SetRenderOpacity(on and 1 or 0); veiled[w:GetAddress()] = not on or nil end end
end

-- Is something being carried? A gem picked here, or anything else: an ornament, a gem of the game's list, a paste stone. The bench keeps
-- the piece that follows the mouse, and a picture of it while it is not over the jewellery. Between two stones that are placed one after
-- the other the hand is empty for a moment: only after a while of that the panel comes back.
local function hold(bench, now)
  local signs = heldSigns(bench)
  local idle = S.idle or {}
  local any = signs.piece and not idle.piece or signs.picture and not idle.picture
  if not signs.piece and not signs.picture then S.stuck = false end
  local want = present("MeleeStones") and ask("MeleeStones.busy") == true
  if S.held then
    if S.used[S.held] then log("placed"); S.held, S.stuck = nil, true
    elseif any then S.felt = true; want = true
    elseif now - S.heldAt < .6 or not S.felt and S.chosen == S.held then want = true
    else log("put down" .. (S.felt and "" or " (never seen in hand)")); S.held = nil end
  elseif any and S.stuck == false then
    S.others = (S.others or 0) + 1
    if S.others > 1 then want = true end
  end
  if not any then S.others = 0 end
  if want then
    S.quiet = nil
    if not S.carry then
      S.carry = true
      if set.cols > HOLD_COLS then
        S.slim, S.keep = true, S.scroll:GetScrollOffset()
        fit(HOLD_COLS)
        if S.held then S.follow = S.held else S.scrollTo, S.scrollFor = 0, 2 end -- keep the picked gem in view
      end
    end
  elseif S.carry then
    S.quiet = S.quiet or now
    if now - S.quiet > .5 then
      S.carry, S.idle = nil, nil
      if S.slim then S.slim = nil; fit(set.cols); S.scrollTo, S.scrollFor = S.keep or 0, 2 end
    end
  end
end
-- see-through while something is carried and the mouse is somewhere else
local function fade()
  local over = S.back:IsHovered() or S.dragging or S.docked and ask("MeleeStones.hover") == true
  local want = S.carry and not over and HOLD_ALPHA or 1
  if S.alpha ~= want then
    S.alpha = want < S.alpha and math.max(want, S.alpha - .09) or math.min(want, S.alpha + .18)
    S.panel:SetRenderOpacity(S.alpha)
  end
end
-- tells the other mod where its page is
local function publish(now)
  if S.kind ~= "bench" then return end
  tell("GemGrid.alive", now)
  tell("GemGrid.dock", S.docked and string.format("%.1f %.1f %.1f %.1f %.4f %.2f %d", S.at.x + 12, S.at.y + 46, S.full - 30, HEIGHT - 56, S.k, S.alpha, S.born) or "")
end

local births = 0
local function close(owner)
  if not S then return end
  local s = S
  if s.kind == "bench" then owner = findBench() else owner = anyInventory() end
  local bench = s.kind == "bench" and owner or nil
  if alive(s.host) and s.host:IsInViewport() then
    if s.open and bench then pcall(unhover) end
    s.host:RemoveFromParent()
  end
  if s.open and bench then shift(bench, 0) end
  if s.open and owner and alive(owner) then try("showing the list", drawList, owner, true) end
  if s.kind == "bench" then tell("GemGrid.dock", ""); tell("GemGrid.alive", 0) end
  S = nil
end

local function open(pc, kind, owner, win)
  local at_ = PLACES[kind]
  births = births + 1
  S = { born = births, pc = pc, kind = kind, at = at_, bench = findBench, owner = findInventory, prices = true, open = set[at_.open], buttons = {}, pictures = {}, tiles = {}, cuts = {}, heads = {}, ids = {}, used = {}, place = {}, queue = {},
    seen = {}, said = {}, tints = {}, slow = 0, look = 0, alpha = 1, cols = set[at_.cols], shown = 0, waiting = {}, shapeless = 0 }
  local s = S
  s.host, s.canvas = layer(pc, kind == "inventory" and alive(win) and orderOf(win) or 0)
  local lib = find("/Script/UMG.Default__WidgetLayoutLibrary")
  local size, scale = lib:GetViewportSize(pc), lib:GetViewportScale(pc)
  s.k = size.Y / scale / 1080
  if not (s.k > .3 and s.k < 4) then s.k = 1 end
  once(string.format("screen %.0f x %.0f, scale %.2f, panel x%.2f", size.X, size.Y, scale, s.k))
  try("quality colours", function()
    local names = find(LIB)
    for q = 1, #GRADES do
      local c = names:GetMineralQualityColor(q, pc)
      c = c.SpecifiedColor or c
      if c.R + c.G + c.B > .02 then gradeColor[q] = { c.R, c.G, c.B } end
    end
  end)
  s.flags = construct("VerticalBox", s.canvas); s.flags:SetVisibility(COLLAPSED); s.canvas:AddChildToCanvas(s.flags)
  s.stock = construct("CanvasPanel", s.canvas); s.stock:SetVisibility(COLLAPSED); s.canvas:AddChildToCanvas(s.stock)
  if s.open then
    buildPanel(s.canvas)
    drawList(owner, false)
    if kind == "bench" then shift(owner, s.at.x + s.wide + 34 > 620 and 372 or 0) end
  else
    local b = at_.button
    drawList(owner, true)
    wordButton(s.canvas, b[1] * s.k, b[2] * s.k, b[3], b[4], "Gem grid", function() act.open(true) end, 11)
  end
end

---------------------------------------------------------------- every frame

-- prices are only shown while they are the ones in the game's own rows
local function checkPrices(page)
  local rows, same, other = page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets, 0, 0
  for i = 1, #rows do
    local r = rows[i]
    if alive(r) and className(r) == "WBP_ItemLine_C" and alive(r.WBP_CurrencyCost) then
      local shown, own = math.abs(r.WBP_CurrencyCost.Cost), r.ItemData[PRICE]
      if shown == own then same = same + 1 else other = other + 1; once("price in the row " .. tostring(shown) .. ", of the gem " .. tostring(own)) end
    end
  end
  if same + other == 0 then return end
  S.checked, S.prices = true, other == 0
  once("prices that agree with the game's rows: " .. same .. " of " .. same + other)
end
-- the gems the game lists now
local function refresh(bench)
  local items, ids, new = bench.SortedItemArray, {}, false
  for i = 1, #items do
    local id = gemId(items[i])
    ids[i] = id
    local g = known[id]
    if g then
      local price = tonumber(items[i][PRICE]) or 0
      if price ~= g.price then g.price = price; if S.tiles[id] then S.again = true end end -- the tile shows the old one: build the panel anew
    end
    if not S.had or not S.had[id] then new = true end
  end
  if new or #ids ~= #S.ids then
    local had = {}
    for i, id in ipairs(ids) do had[id] = true; if not known[id] then S.waiting[#S.waiting + 1] = id end end
    S.ids, S.had, S.dirty = ids, had, true
  end
  local used, chosen = {}, nil
  if S.kind == "bench" then
    local docked = bench.DockedGemGuids
    for i = 1, #docked do used[guidText(docked[i])] = true end
    chosen = guidText(bench.SelectedGemGuid)
  else
    chosen = guidText(bench.CurrentItemData[ITEM_ID])
    if S.prices and not S.checked then try("prices", checkPrices, bench) end
  end
  local sign = chosen
  for id in pairs(used) do sign = sign .. id end
  S.used, S.chosen = used, chosen
  if S.sign ~= sign then S.sign, S.marks, S.dirty = sign, true, true end
end
local function findShapes() -- the actor that keeps the shapes of all gems, or nil
  local o = FindFirstOf("BP_FacetStoneSaveActor_C")
  if alive(o) then return o end
end
-- names, weights and colours of gems not seen before, a few in each frame
local function learn(bench)
  local keeper = findShapes()
  if not keeper and S.shapeless < SHAPE_PATIENCE then S.shapeless = S.shapeless + 1; return end
  local want = {}
  for i = 1, math.min(12, #S.waiting) do want[table.remove(S.waiting)] = true end
  local lib, items, shapes = find(LIB), bench.SortedItemArray, keeper and keeper.GemMeshDatas
  for i = 1, #items do
    local id = gemId(items[i])
    if want[id] then known[id] = try("a gem could not be read", describe, lib, S.pc, items[i], id, shapes) or { id = id, full = "Unknown gem", mineral = "Unknown", cut = "Other", q = 1, weight = 1, price = 0, color = { .5, .5, .5 }, family = "White", hue = 0 } end
  end
  S.dirty = true
end

-- The first gem of a cut that has no picture: its shape is copied at once, and drawn from over the next frames.
local function study(g)
  local keeper = findShapes()
  if not keeper then return end -- asked again in a later frame
  local V, T = {}, {}
  local ok, why = pcall(function()
    local _, owner = findPlace()
    local items = owner.SortedItemArray
    for i = 1, #items do
      if gemId(items[i]) == g.id then
        if not keeper.GemMeshDatas:Contains(items[i][ITEM_ID]) then break end
        local mesh = keeper.GemMeshDatas:Find(items[i][ITEM_ID]):get()
        local corners, triangles = mesh.Vertices, mesh.Triangles
        for j = 1, #corners do local v = corners[j]; V[j] = { v.X, v.Y, v.Z } end
        for j = 1, #triangles do T[j] = triangles[j] end
        break
      end
    end
    if #T == 0 then error("this gem has no shape", 0) end
  end)
  if not ok then failed[cutKey[g.cut] or g.cut] = true; log("no picture of the cut " .. g.cut .. ": " .. tostring(why)); return end
  local name = ownFile(g.cut)
  studying = { cut = cutKey[g.cut] or g.cut, job = coroutine.create(function()
    local long = drawer.draw(V, T, FOLDER .. "/icons/" .. name) / math.max(g.weight, .01) ^ (1 / 3)
    local f = io.open(FOLDER .. "/icons/" .. name .. ".txt", "w")
    if not f then error("cannot write", 0) end
    local ok = f:write(string.format("%.3f", long), "\n", g.cut, "\n")
    if not (f:close() and ok) then os.remove(FOLDER .. "/icons/" .. name .. ".txt"); error("cannot write", 0) end
  end) }
end
-- takes the tile out of the list of cuts, so that it is built with the new picture
local function forgetCut(key)
  for cut, tile in pairs(S.cuts) do
    if (cutKey[cut] or cut) == key then tile.w:RemoveFromParent(); S.cuts[cut] = nil; S.dirty = true end
  end
end
local function studyOn()
  local stop = os.clock() + .004
  while studying and os.clock() < stop do
    local ok, why = coroutine.resume(studying.job)
    if not ok then failed[studying.cut] = true; log("no picture of the cut " .. studying.cut .. ": " .. tostring(why)); studying = nil
    elseif coroutine.status(studying.job) == "dead" then log("drew a picture of the cut " .. studying.cut); forgetCut(studying.cut); studying = nil end
  end
end

local function point()
  local over
  if S.back:IsHovered() and not choosing and not S.menu and not S.docked then
    for id in pairs(S.place) do local t = S.tiles[id]; if t and t.w:IsHovered() then over = id break end end
  end
  if over ~= S.over then S.over = over; S.note = nil; if S.kind == "bench" then try("preview", hover, over) end end
  local g = over and known[over]
  say(S.info, S.note or g and string.format("%s  ·  %.1f g  ·  %s%s%s", g.full, g.weight, S.kind == "inventory" and S.prices and thousands(g.price) .. "  ·  " or "", g.family, S.used[over] and "  ·  in use" or "")
    or S.shown .. " of " .. S.listed .. " gems" .. (S.pasted > 0 and "  ·  " .. S.pasted .. (S.pasted == 1 and " paste stone" or " paste stones") .. " in this piece" or "") .. (colourFilter and "  ·  " .. colourFilter or "") .. (cutFilter and "  ·  " .. cutFilter or ""))
end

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
    if S then S.pc = pc end
  end
  if S then
    for _, b in ipairs(clicks()) do
      if S.ready or not S.open then
        S.note, S.opened = nil, nil
        b.run(b)
        if S.open and not S.opened then S.menu = nil end -- any other click closes an open list
      end
      if S.again then break end
    end
    if S.again then close(select(2, findPlace())); nextPc = 0 end
  end
  if not S or now >= S.look then
    if not S then if now < nextPc then return end nextPc = now + .1 end
    local kind, bench, win = findPlace()
    if not bench then close(nil); broken = nil; return end
    if broken then return end
    if S and S.kind ~= kind then local other; if S.kind == "bench" then other = findBench() else other = findInventory() end; close(other) end
    if not kind then return end
    if not S then open(pc_, kind, bench, win) end
    S.look = now + .1
    if S.open and (now >= S.slow or S.carry) then S.slow = now + .4; refresh(bench) end
    if S.open and S.ready then
      if kind == "bench" then hold(bench, now) end
      if S.refit then S.refit = nil; if not S.slim then fit(set[S.at.cols]); if kind == "bench" then shift(bench, S.at.x + S.wide + 34 > 620 and 372 or 0) end end end
    end
  end
  if not S.open then return end
  pages(); drag(); publish(now)
  if #S.waiting > 0 then local kind, bench = findPlace(); if kind == S.kind then learn(bench) end return end
  if S.dirty then layout(); if S.top then S.top = nil; S.scroll:ScrollToStart() end
    if S.follow then local p = S.place[S.follow]; S.follow = nil; if p then S.scrollTo, S.scrollFor = math.max(0, p[2] - 130), 2 end end
  end
  if S.scrollTo then
    S.scroll:SetScrollOffset(S.scrollTo)
    S.scrollFor = S.scrollFor - 1
    if S.scrollFor <= 0 then S.scrollTo = nil end
  end
  if studying then studyOn() end
  local later = {}
  for _ = 1, math.min(8, #S.queue) do
    local id = table.remove(S.queue, 1)
    if not S.tiles[id] then
      if pictureOf(known[id].cut) then newTile(known[id])
      else later[#later + 1] = id; if not studying then study(known[id]) end end
    end
    S.marks = true
  end
  for _, id in ipairs(later) do S.queue[#S.queue + 1] = id end
  S.ready = true
  if S.marks then
    S.marks = false
    for id, t in pairs(S.tiles) do
      show(t.used, S.used[id]); show(t.word, S.used[id]); show(t.mark, id == S.chosen)
    end
  end
  if now >= (S.pointed or 0) and not S.docked then S.pointed = now + .04; point() end
  fade()
end

loadSettings()
RegisterLoadMapPreHook(function() -- everything from the old level is gone, and another save may be loaded
  S, pc_, broken, studying = nil, nil, nil, nil
  known, failed = {}, {}
end)
-- Only one copy runs: should the player have it twice (say from the Workshop and by hand), the last one started does the work.
local COPY = tostring({}) .. os.clock()
tell("GemGrid.copy", COPY)
local function mine() return ask("GemGrid.copy") == COPY end
LoopInGameThreadWithDelay(1, function()
  if not mine() then if S then pcall(function() close(select(2, findPlace())) end); S = nil end return end
  local ok, err = pcall(tick)
  if not ok then
    log("ERROR " .. tostring(err))
    broken = true
    pcall(function() close(select(2, findPlace())) end)
    S = nil
  end
end)
log("ready, version " .. VERSION)
