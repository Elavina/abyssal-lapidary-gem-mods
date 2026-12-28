-- GemGrid 1.0.6 by Elavina, for Abyssal Lapidary 1.0.8, UE4SS 4.0.0
-- Jewellery Bench, gem case, inventory and auction: shows the faceted gems as a grid of pictures in their true base colour, instead of the text list.
--   * The game's own list stays underneath and is one click away ("Game's list").
--   * Clicking a tile runs the same game function as clicking that gem's row, resting on it shows the game's own preview.
--   * While a gem is being carried the panel is only as wide as the game's own list, and see-through until the mouse is on it.
--   * It never writes to the save, adds no items, hooks nothing and uses no keys. In its own folder it writes settings.txt, and the pictures of
--     all cuts, which it draws from the shapes in the game's files.
--   * If the mod MeleeStones is there, its paste stones get a tab in this panel.

local VERSION = "1.0.6"
local SMALL = 12 -- grams: "Small only" shows gems lighter than this
local HEIGHT = 590
-- where the panel is on a 1920 x 1080 page, how many columns fit there, and where the button is that brings it back
local PLACES = {
  bench = { x = 40, y = 372, min = 4, max = 18, open = "open", cols = "cols", button = { 436, 382, 96, 30 } },
  inventory = { x = 126, y = 338, min = 4, max = 6, open = "invopen", cols = "invcols", button = { 646, 366, 84, 28 } },
}
local PREVIEW_X, PREVIEW_SHIFT = 620, 372 -- a panel at the bench that reaches further right than this moves the game's preview by so much
-- seconds between two looks at: the player, where the player is, the game's list of gems, what the mouse is on, cuts without a picture
local EVERY = { player = 1, place = 0.1, list = 0.4, mouse = 0.04, cuts = 5 }
local SHAPE_PATIENCE = 120 -- frames: how long to wait for the shapes of the gems, before showing them without
local LEARN_TIME = 0.004 -- seconds of a frame for reading gems not seen before
local DRAW_TIME = 0.004 -- the same for drawing pictures of cuts
local TILES_A_FRAME = 8 -- how many tiles are built in one frame
local PICKUP_TIME, HAND_PATIENCE = 0.6, 0.5 -- seconds: for a gem to show up in hand, and for the hand to be empty before the panel comes back
local HOLD_COLS = 5 -- while carrying a gem: as wide as the game's own list
local HOLD_ALPHA = 0.25 -- and this visible: 1 solid, 0 invisible
local FADE_OUT, FADE_IN = 0.09, 0.18 -- by how much in one frame
local HEAD, FOOT = 108, 26 -- room for the controls above and the description below the tiles
local EDGES = 34 -- how much wider the panel is than its tiles
local COLOURS_X, COLOURS_Y, BUTTONS_Y = 52, 47, 75 -- where the row of colours and the row of buttons are
local HEADING_H = 26 -- a heading between the tiles
local NARROW = 5 -- with fewer columns than this the buttons get short names
local DOCK = { left = 12, top = 46, right = 18, bottom = 10 } -- the room around the page of MeleeStones in this panel

local FOLDER = (debug.getinfo(1, "S").source:gsub("^@", "")):match("^(.*)[\\/][Ss]cripts[\\/]") or "ue4ss/Mods/GemGrid"
local PICTURES = FOLDER .. "/icons/" -- for the engine, which takes this path as it is
-- UE4SS gives the path in UTF-8, but Lua opens files in the letters of the player's Windows: with Steam in a folder such as D:\游戏 it
-- finds nothing. The game runs in the folder of its exe, and the rest of the way from there has plain letters only.
do
  local here = io.open(FOLDER .. "/Scripts/main.lua", "r")
  if here then
    here:close()
  else
    FOLDER = FOLDER:match("^.*[\\/][Ww]in64[\\/](.*)$") or FOLDER
  end
end

local game = dofile(FOLDER .. "/Scripts/game.lua")("GemGrid")
local log, once, alive, find, try, gemId = game.log, game.once, game.alive, game.find, game.try, game.gemId
local ITEM_ID, DETAILS, PRICE = game.ITEM_ID, game.DETAILS, game.PRICE

---------------------------------------------------------------- settings (kept in this mod's folder)

local set =
  { open = true, cols = 5, invopen = true, invcols = 6, tab = "gems", group = "colour", sort = "heavy", small = false }
local function loadSettings()
  local f = io.open(FOLDER .. "/settings.txt", "r")
  if not f then
    return
  end
  for line in f:lines() do
    local k, v = line:match("^(%a+)=(%w+)")
    if k == "cols" or k == "invcols" then
      local p = k == "cols" and PLACES.bench or PLACES.inventory
      set[k] = math.max(p.min, math.min(p.max, math.floor(tonumber(v) or set[k])))
    elseif k == "open" or k == "invopen" or k == "small" then
      set[k] = v == "true"
    elseif k == "tab" and (v == "gems" or v == "paste") then
      set.tab = v
    elseif k == "group" and (v == "colour" or v == "cut" or v == "none") then
      set.group = v
    elseif k == "sort" and (v == "heavy" or v == "light" or v == "quality" or v == "price") then
      set.sort = v
    end
  end
  f:close()
end
local function saveSettings()
  local f = io.open(FOLDER .. "/settings.txt", "w")
  if not f then
    once("settings could not be saved")
    return
  end
  for _, k in ipairs({ "open", "cols", "invopen", "invcols", "group", "sort", "small", "tab" }) do
    f:write(k, "=", tostring(set[k]), "\n")
  end
  f:close()
end

---------------------------------------------------------------- what is known about each gem (plain Lua, no game objects)

local GRADES = { "Crude", "Ordinary", "Fine", "Superb", "Perfect", "Exquisite" }
local gradeColor = {
  { 0.20, 0.20, 0.20 },
  { 0.30, 0.32, 0.28 },
  { 0.03, 0.20, 0.55 },
  { 0.28, 0.04, 0.60 },
  { 0.75, 0.55, 0.02 },
  {
    0.70,
    0.02,
    0.02,
  },
}
local FAMILIES = { -- order on the screen, and the colour of the button (linear)
  { "Red", 1, 0.01, 0.015 },
  { "Pink", 0.95, 0.33, 0.55 },
  { "Orange", 1, 0.32, 0.03 },
  { "Yellow", 1, 0.66, 0.06 },
  { "Green", 0.10, 0.62, 0.08 },
  { "Teal", 0.06, 0.52, 0.42 },
  { "Light blue", 0.22, 0.62, 1 },
  { "Blue", 0.01, 0.14, 0.85 },
  { "Purple", 0.36, 0.16, 0.72 },
  { "Brown", 0.33, 0.18, 0.09 },
  { "White", 0.92, 0.92, 0.92 },
}
local familyRank = {}
for i, f in ipairs(FAMILIES) do
  familyRank[f[1]] = i
end

-- A cut goes by the name that the game itself has for it, such as RoundBrilliant. In some languages two cuts are called the same.
local titles = {} -- that name > what the cut is called on the screen
local keys = {} -- the cut as it is written in the name of a gem > that name, or false if there are two
local function titleOf(cut)
  return titles[cut] or cut
end

local NEUTRAL = "ui-gem" -- shown until the picture of a cut is ready
local PARTS = { "-side-lines", "-side", "-lines", "" } -- the files of a picture
local drawer =
  dofile(FOLDER .. "/Scripts/drawer.lua")(dofile(FOLDER .. "/Scripts/png.lua"), dofile(FOLDER .. "/Scripts/shape.lua"))
local lengths = {} -- by picture: the longer side of such a gem if its volume were 1, or false while it is not drawn
local function fileOf(cut)
  return "cut-" .. cut:gsub("[^%w]", function(c)
    return string.format("%02x", c:byte())
  end)
end
-- The note beside a picture is written last, and names the version of the drawing and the length.
local function readNote(name)
  local f = io.open(FOLDER .. "/icons/" .. name .. ".txt", "r")
  if not f then
    return false
  end
  local version, long = (f:read("l") or ""):match("^(%d+) ([%d.]+)$")
  f:close()
  return tonumber(version) == drawer.VERSION and tonumber(long) or false
end
local function pictureOf(cut)
  local name = fileOf(cut)
  if lengths[name] == nil then
    lengths[name] = readNote(name)
  end
  if lengths[name] then
    return name, lengths[name]
  end
  return NEUTRAL, 2 -- half of the game's cuts are longer
end

local minerals, known = {}, {} -- by mineral row name; by gem id
local function mineralOf(lib, pc, row)
  if minerals[row] then
    return minerals[row]
  end
  local m = try("mineral " .. row, function()
    local at, name, mat = {}, {}, {}
    lib:GetIndexFromMaterialName(FName(row), pc, at)
    local index = at["Material Index"]
    if not index then
      return
    end
    lib:GetMineralMaterialByIndex(index, pc, name, mat)
    return {
      name = mat.MineralName and mat.MineralName:ToString(),
      color = mat.Color and { mat.Color.R, mat.Color.G, mat.Color.B },
    }
  end) or {}
  minerals[row] = { name = m.name or row, color = m.color or { 0.5, 0.5, 0.5 } }
  return minerals[row]
end
local function withoutCut(s)
  return (s:gsub(" Cut$", ""):gsub(" Cut (%u+)$", " %1"))
end
local function nameOf(method)
  return (method:GetFName():ToString():gsub("^FacetMethod_", ""))
end
-- what the game keeps of a gem beside the item: its corners, and its cut
local function gemShape(shapes, item)
  if shapes and shapes:Contains(item[ITEM_ID]) then
    return shapes:Find(item[ITEM_ID]):get()
  end
end
-- the longer side of a gem seen from above, in units of the game
local function sideOf(shape)
  local corners, x0, x1, y0, y1 = shape.Vertices, math.huge, -math.huge, math.huge, -math.huge
  for i = 1, #corners do
    local corner = corners[i]
    local x, y = corner.X, corner.Y
    x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y)
  end
  local side = math.max(x1 - x0, y1 - y0)
  return side > 0 and side or nil
end
-- the game's own name for the cut of a gem
local function cutOf(shape)
  local method = shape.DA_Item
  if not alive(method) then
    return
  end
  local key, title = nameOf(method), withoutCut(method.Name:ToString())
  if title ~= "" then
    titles[key] = title
  end
  return key
end
local function describe(lib, pc, item, id, shapes)
  local d, full, simple = {}, {}, {}
  item[DETAILS]:ForEach(function(k, v)
    d[k:get():ToString()] = v:get():ToString()
  end)
  lib:GetNameFromItemData(item, pc, full)
  lib:GetSimpleGemNameFromItemData(item, pc, simple)
  full, simple = full.Name and full.Name:ToString() or "?", simple.Name and simple.Name:ToString() or ""
  local q = math.floor(tonumber(d.MineralQuality) or 0)
  local rest = full
  if GRADES[q] and rest:sub(1, #GRADES[q] + 1) == GRADES[q] .. " " then
    rest = rest:sub(#GRADES[q] + 2)
  end
  local stone = mineralOf(lib, pc, d.MineralRowName or "?")
  local mineral, written = simple ~= "" and simple or rest, rest
  local _, to = rest:find(simple, 1, true)
  if simple ~= "" and to then
    written = rest:sub(to + 1)
  end
  written = written:gsub("^%s+", ""):gsub("%s+$", "")
  -- paste stones have names of their own: "Diamond Imitation · Marquise Cut"
  local paste = d.JewelryImitation ~= nil
  if paste then
    mineral, written = stone.name, full:match("·%s*(.+)$") or full
  end
  written = withoutCut(written)
  local shape = try("shape of a gem", gemShape, shapes, item)
  local cut = shape and try("cut of a gem", cutOf, shape)
  if cut and written ~= "" then
    keys[written] = (keys[written] == nil or keys[written] == cut) and cut
    titles[cut] = titles[cut] or written
  end
  local fam, hue = game.family(stone.color)
  if fam == "Red" and hue < 180 then
    hue = hue + 360
  end
  return {
    id = id,
    full = full,
    mineral = mineral,
    cut = cut,
    written = not cut and (written ~= "" and written or "Other") or nil,
    paste = paste,
    q = paste and 0 or q,
    weight = tonumber(d.NetWeight) or 0,
    price = tonumber(item[PRICE]) or 0,
    color = stone.color,
    family = fam,
    hue = hue,
    side = shape and try("size of a gem", sideOf, shape),
  }
end

---------------------------------------------------------------- widgets

local S -- everything about the open panel; S.hand is what the player carries

-- "cut-Pear-side-lines" > "cut-Pear", "-side-lines"
local function splitPicture(name)
  for _, part in ipairs(PARTS) do
    if name:sub(#name - #part + 1) == part then
      return name:sub(1, #name - #part), part
    end
  end
end
local function neutralInstead(name)
  local cut, part = splitPicture(name)
  if cut:find("^ui%-") then
    return
  end
  once("picture cannot be read: " .. name .. ". A plain one is shown instead.")
  os.remove(FOLDER .. "/icons/" .. cut .. ".txt") -- so that it is drawn again
  lengths[cut] = false
  return NEUTRAL .. part
end
local ui = dofile(FOLDER .. "/Scripts/panel.lua")(game, PICTURES, function()
  return S
end, neutralInstead)
local rgba, at, box, text, plain, show, say, tint = ui.rgba, ui.at, ui.box, ui.text, ui.plain, ui.show, ui.say, ui.tint
local WHITE, GOLD, BRASS, CLEAR = ui.WHITE, ui.GOLD, ui.BRASS, ui.CLEAR
local VISIBLE, TILE_W, TILE_H, GAP = ui.VISIBLE, ui.TILE_W, ui.TILE_H, ui.GAP
local GREY = rgba(0.27, 0.23, 0.18) -- the game's dimmed text
local COLOR = {
  hover = rgba(0.09, 0.08, 0.068, 0.6),
  grip = rgba(0.27, 0.165, 0.092, 0.55), -- the mouse on a text button, on the edge of the panel
  thumb = rgba(0.13, 0.105, 0.08),
  thumbHover = rgba(0.27, 0.22, 0.16), -- the scroll bar
  menu = rgba(0.004, 0.003, 0.002, 0.98), -- behind an open list
  inUse = rgba(0, 0, 0, 0.66), -- over a gem that is in the piece
  cut = { 0.75, 0.72, 0.66 },
} -- the gems in the list of cuts

-- the largest size, up to most, at which this fits into so many units
local ADVANCE = {
  253,
  335,
  417,
  598,
  573,
  948,
  792,
  218,
  385,
  385,
  482,
  593,
  332,
  359,
  332,
  380,
  578,
  468,
  579,
  578,
  577,
  579,
  579,
  571,
  579,
  582,
  332,
  332,
  593,
  593,
  593,
  455,
  946,
  735,
  692,
  697,
  781,
  660,
  640,
  750,
  860,
  417,
  418,
  752,
  635,
  990,
  807,
  777,
  660,
  777,
  736,
  584,
  680,
  809,
  725,
  1075,
  715,
  695,
  617,
  360,
  380,
  360,
  593,
  580,
  442,
  573,
  658,
  554,
  646,
  562,
  396,
  584,
  677,
  342,
  325,
  632,
  346,
  994,
  674,
  612,
  657,
  626,
  484,
  488,
  382,
  667,
  565,
  859,
  584,
  570,
  509,
  378,
  328,
  378,
  593,
}
local function fitting(s, most, width)
  local sum = 0
  for _, c in utf8.codes(s) do
    sum = sum + (ADVANCE[c - 31] or c < 0x2000 and 560 or c < 0x2E80 and 300 or 1000) - 12
  end
  return math.min(most, math.max(5.5, math.floor(width / (sum / 1000 * 4 / 3) * 10) / 10))
end
local function thousands(n)
  local t = string.format("%d", math.floor(n + 0.5))
  while true do
    local u, k = t:gsub("^(-?%d+)(%d%d%d)", "%1,%2")
    t = u
    if k == 0 then
      return t
    end
  end
end

---------------------------------------------------------------- the open panel

local broken -- stopped after an error, until the bench is left
local colourFilter, cutFilter -- only while the game runs
local choosing = false -- the page with all cuts is open

-- text that can be clicked, without a frame: tabs, and the heads of lists with a small triangle
local function textButton(canvas, x, y, w, h, label, run, size, triangle)
  local b = ui.rawButton(canvas, CLEAR, nil, COLOR.hover)
  local c = ui.frame(b)
  size = size or 10
  local t = text(c, size, WHITE, label)
  ui.oneLine(t)
  local r = { w = b, text = t, run = run }
  r.textSlot = at(c, t, 5, (h - size * ui.LINE) / 2, w - (triangle and 24 or 10), size * ui.LINE)
  if triangle then
    local _, slot = plain(c, "ui-down", w - 17, h / 2 - 6, 12, 12, WHITE)
    r.triangle = slot
  end
  r.slot = at(canvas, b, x, y, w, h)
  r.h, r.size_ = h, size
  return ui.register(r)
end
local function resize(b, x, y, w)
  b.slot:SetPosition({ X = x, Y = y })
  b.slot:SetSize({ X = w, Y = b.h })
  b.textSlot:SetSize({ X = w - (b.triangle and 24 or 10), Y = b.size_ * ui.LINE })
  if b.triangle then
    b.triangle:SetPosition({ X = w - 17, Y = b.h / 2 - 6 })
  end
end
local function caption(canvas, s, x, y, w, size, color)
  local t = text(canvas, size, color, s)
  t:SetJustification(ui.CENTER)
  ui.oneLine(t)
  return t, at(canvas, t, x, y, w, size * 2)
end

local act = {} -- what the buttons do

local DENSITY = 2.7 -- grams in a cube with sides of one unit of the game, for most gems
local function newTile(g)
  if S.tiles[g.id] then
    S.tiles[g.id].w:RemoveFromParent()
  end
  local icon, long = pictureOf(g.cut)
  local b = ui.rawButton(S.inside, ui.TILE, ui.TILE_EDGE, ui.GLOW)
  local c = ui.frame(b)
  local q = gradeColor[g.q]
  if q then
    plain(c, "ui-tint", 1, TILE_H - 46, TILE_W - 2, 45, rgba(q[1], q[2], q[3], 0.34)) -- the quality, like the rows of the game's list
    at(c, box(c, rgba(q[1], q[2], q[3])), 1, TILE_H - 3, TILE_W - 2, 2)
  end
  -- a pear of 118 g has 7.7; without a shape it is estimated from the cut and the weight
  local side = g.side or long * (math.max(g.weight, 0.1) / DENSITY) ^ (1 / 3)
  ui.gemImage(c, icon, g.color, TILE_W / 2, 35, math.min(62, 17 + 45 * (side / 7.75) ^ 0.75))
  ui.gemImage(c, icon .. "-side", g.color, TILE_W - 13, 11, 22)
  local name = g.paste and g.mineral .. " (paste)" or g.mineral
  local small = fitting(name, 9, TILE_W - 5)
  caption(c, name, 0, 65 + (9 - small) * 0.8, TILE_W, small, WHITE)
  local priced = S.kind == "inventory" and S.prices
  caption(
    c,
    string.format("%.1f g", g.weight) .. (priced and "  ·  " .. thousands(g.price) or ""),
    1,
    priced and 80 or 79,
    TILE_W - 2,
    priced and 7 or 8,
    ui.MUTED
  )
  local used = box(c, COLOR.inUse, nil, 0, 0)
  at(c, used, 0, 0, TILE_W, TILE_H)
  local word = caption(c, "in use", 2, 26, TILE_W - 4, 10, GOLD)
  local mark = box(c, ui.CHOSEN, GOLD, 1, 0)
  at(c, mark, 0, 0, TILE_W, TILE_H)
  used:SetVisibility(ui.COLLAPSED)
  word:SetVisibility(ui.COLLAPSED)
  mark:SetVisibility(ui.COLLAPSED)
  local tile =
    ui.register({ w = b, id = g.id, icon = pictureOf(g.cut), run = act.pick, used = used, word = word, mark = mark })
  S.seen[used], S.seen[word], S.seen[mark] = ui.COLLAPSED, ui.COLLAPSED, ui.COLLAPSED
  local p = S.place[g.id]
  tile.slot = at(S.inside, b, p and p[1] or 0, p and p[2] or 0, TILE_W, TILE_H)
  tile.x, tile.y = p and p[1], p and p[2]
  show(b, p ~= nil and not choosing, VISIBLE)
  S.tiles[g.id] = tile
end
local function newCut(cut)
  if S.cuts[cut] then
    S.cuts[cut].w:RemoveFromParent()
  end
  local icon = pictureOf(cut)
  local b = ui.rawButton(S.inside, ui.TILE, ui.TILE_EDGE, ui.GLOW)
  local c = ui.frame(b)
  ui.gemImage(c, icon, COLOR.cut, TILE_W / 2, 30, 44)
  ui.gemImage(c, icon .. "-side", COLOR.cut, TILE_W - 13, 11, 22)
  local label = text(c, 8, WHITE, titleOf(cut))
  label:SetJustification(ui.CENTER)
  label:SetAutoWrapText(true)
  at(c, label, 2, 55, TILE_W - 4, 30)
  local count = caption(c, "", 2, 85, TILE_W - 4, 7, ui.MUTED)
  local tile = ui.register({ w = b, cut = cut, icon = pictureOf(cut), run = act.chooseCut, count = count })
  tile.slot = at(S.inside, b, 0, 0, TILE_W, TILE_H)
  S.cuts[cut] = tile
  return tile
end
local function move(tile, x, y)
  if tile.x ~= x or tile.y ~= y then
    tile.x, tile.y = x, y
    tile.slot:SetPosition({ X = x, Y = y })
  end
end

local function heading(i, s, y)
  local h = S.heads[i]
  if not h then
    h = { text = text(S.inside, 11, WHITE), line = box(S.inside, ui.RULE) }
    h.a, h.b = at(S.inside, h.text, 2, y, 400, 22), at(S.inside, h.line, 0, y + 21, S.wide, 1)
    S.heads[i] = h
  end
  h.a:SetPosition({ X = 2, Y = y })
  h.b:SetPosition({ X = 0, Y = y + 21 })
  h.b:SetSize({ X = S.wide, Y = 1 })
  say(h.text, s)
  show(h.text, true)
  show(h.line, true)
end

local GROUP_NAMES = { colour = "By colour", cut = "By cut", none = "Not grouped" }
-- where the panel is at its narrowest
local SHORT = {
  ["Not grouped"] = "Ungrouped",
  ["Heaviest first"] = "Heaviest",
  ["Lightest first"] = "Lightest",
  ["Best quality first"] = "Best quality",
  ["Highest price first"] = "Top price",
  ["Back to gems"] = "Back",
}
local function short(s)
  return S.cols < NARROW and SHORT[s] or s
end
local SORT_NAMES =
  { heavy = "Heaviest first", light = "Lightest first", quality = "Best quality first", price = "Highest price first" }
local SORTS = {
  heavy = function(a, b)
    if a.weight ~= b.weight then
      return a.weight > b.weight
    end
  end,
  light = function(a, b)
    if a.weight ~= b.weight then
      return a.weight < b.weight
    end
  end,
  quality = function(a, b)
    if a.q ~= b.q then
      return a.q > b.q
    end
    if a.weight ~= b.weight then
      return a.weight > b.weight
    end
  end,
  price = function(a, b)
    if a.price ~= b.price then
      return a.price > b.price
    end
  end,
}

local function outdated(tile, cut)
  return not tile or tile.icon ~= pictureOf(cut)
end
-- which gems go where; the tiles themselves are built over the next frames
local function layout()
  local gems, cuts, colourCount, listed, pasted = {}, {}, {}, 0, 0
  for _, id in ipairs(S.ids) do
    local g = known[id]
    local hidden = g and g.paste and S.kind == "bench" -- the bench lists the paste stones of the piece; they cannot be picked again
    if hidden then
      pasted = pasted + (S.used[id] and 1 or 0)
    elseif g then
      listed = listed + 1
    end
    if g and not hidden and not (set.small and g.weight >= SMALL) then
      if not cutFilter or g.cut == cutFilter then
        colourCount[g.family] = (colourCount[g.family] or 0) + 1
      end
      if not colourFilter or g.family == colourFilter then
        cuts[g.cut] = (cuts[g.cut] or 0) + 1
        if not cutFilter or g.cut == cutFilter then
          gems[#gems + 1] = g
        end
      end
    end
  end
  local list, cutRank = {}, {}
  for cut in pairs(cuts) do
    list[#list + 1] = cut
  end
  table.sort(list, function(a, b)
    local ta, tb = titleOf(a), titleOf(b)
    if ta ~= tb then
      return ta < tb
    end
    return a < b
  end)
  for i, cut in ipairs(list) do
    cutRank[cut] = i
  end
  local groupOf = set.group == "colour" and function(g)
    return familyRank[g.family], g.family
  end or set.group == "cut" and function(g)
    return cutRank[g.cut], titleOf(g.cut)
  end or function()
    return 0, nil
  end
  local better = SORTS[set.sort]
  table.sort(gems, function(a, b)
    local ga, gb = groupOf(a), groupOf(b)
    if ga ~= gb then
      return ga < gb
    end
    local r = better(a, b)
    if r ~= nil then
      return r
    end
    if a.hue ~= b.hue then
      return a.hue < b.hue
    end
    return a.id < b.id
  end)
  S.place, S.queue = {}, {}
  local y, col, heads, last = 0, 0, 0, nil
  if choosing then
    for i, cut in ipairs(list) do
      local tile = outdated(S.cuts[cut], cut) and newCut(cut) or S.cuts[cut]
      say(tile.count, cuts[cut] .. (cuts[cut] == 1 and " gem" or " gems"))
      move(tile, (i - 1) % S.cols * (TILE_W + GAP), HEADING_H + (i - 1) // S.cols * (TILE_H + GAP))
    end
    heading(1, "Choose a cut", 0)
    heads = 1
    y = HEADING_H + math.ceil(#list / S.cols) * (TILE_H + GAP)
  else
    local count = {}
    for _, g in ipairs(gems) do
      local k = groupOf(g)
      count[k] = (count[k] or 0) + 1
    end
    for _, g in ipairs(gems) do
      local k, name = groupOf(g)
      if k ~= last then
        if last then
          y = y + TILE_H + GAP + 5
        end
        col, last = 0, k
        if name then
          heads = heads + 1
          heading(heads, name .. "   " .. count[k], y)
          y = y + HEADING_H
        end
      elseif col == S.cols then
        col, y = 0, y + TILE_H + GAP
      end
      S.place[g.id] = { col * (TILE_W + GAP), y }
      if outdated(S.tiles[g.id], g.cut) then
        S.queue[#S.queue + 1] = g.id
      end
      col = col + 1
    end
    if #gems > 0 then
      y = y + TILE_H + GAP
    end
  end
  for i = heads + 1, #S.heads do
    show(S.heads[i].text, false)
    show(S.heads[i].line, false)
  end
  for id, tile in pairs(S.tiles) do
    local p = S.place[id]
    if p then
      move(tile, p[1], p[2])
    end
    show(tile.w, p ~= nil, VISIBLE)
  end
  for cut, tile in pairs(S.cuts) do
    show(tile.w, choosing and cuts[cut] ~= nil, VISIBLE)
  end
  S.size:SetHeightOverride(math.max(y, 10))
  local x = COLOURS_X
  for _, b in ipairs(S.swatches) do
    local there = not b.family or colourCount[b.family] ~= nil or colourFilter == b.family
    show(b.w, there, VISIBLE)
    if b.family and there then
      b.slot:SetPosition({ X = x, Y = COLOURS_Y })
      b.under:SetPosition({ X = x - 2, Y = COLOURS_Y - 2 })
      x = x + S.step
    end
    show(b.line, colourFilter == b.family)
  end
  say(S.cutButton.text, choosing and short("Back to gems") or cutFilter and titleOf(cutFilter) .. "  ×" or "All cuts")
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
  if id:find("[^0]") then
    return id
  end
  local line = row.WBP_ItemLine_C_0
  return alive(line) and gemId(line.ItemData) or id
end
local function resolve(id)
  local bench = S.bench()
  if not bench then
    return
  end
  local items, list = bench.SortedItemArray, bench.ListView_Gems_0
  if not alive(list) then
    return
  end
  local index
  for i = 1, #items do
    if gemId(items[i]) == id then
      index = i - 1
      break
    end
  end
  if not index then
    return
  end
  local entry = list:GetItemAt(index)
  if not alive(entry) or entry.Index ~= index then
    once("the list is in another order than expected")
    return
  end
  local rows, sure, wrong, row = list.EntryWidgetPool.ActiveWidgets, 0, 0, nil
  for i = 1, #rows do
    local r = rows[i]
    if alive(r) and game.className(r) == "WBP_JewelryCompitem_C" and r.Index >= 0 and r.Index < #items then
      if rowId(r) == gemId(items[r.Index + 1]) then
        sure, row = sure + 1, row or r
      else
        wrong = wrong + 1
      end
    end
  end
  if sure == 0 or wrong >= sure then
    once("rows that agree with the list: " .. sure .. ", that do not: " .. wrong)
    return
  end
  local comp = entry.Comp
  if not alive(comp) then
    comp = row.DA_Comp
  end
  return { bench = bench, comp = comp, index = index, variant = row["DA Variant"], item = items[index + 1] }
end

local function unhover()
  local id = S.previewed
  if not id then
    return
  end
  S.previewed = nil
  local r = resolve(id)
  if r then
    r.bench:OnUnhover_Event(r.comp, r.index, r.variant, r.item)
  end
end
local function hover(id)
  if S.previewed == id then
    return
  end
  unhover()
  local r = id and resolve(id)
  if r then
    r.bench:OnHover_Event(r.comp, r.index, r.variant, r.item)
    S.previewed = id
  end
end

local pc_, nextPc = nil, 0
local function heldSigns(bench)
  return game.heldSigns(bench, alive(pc_) and pc_.Pawn)
end

-- Inventory page: the same call that a click on the gem's row makes. It only selects the gem; selling or registering it is still up to
-- the game's own button.
local function pickInventory(id)
  local page = S.owner()
  if not page then
    return
  end
  local items, sources = page.SortedItemArray, page.SortedSourceIndices
  for i = 1, #items do
    if gemId(items[i]) == id then
      local source = i <= #sources and sources[i] or i - 1
      page:ItemLine_ClickByGuid(items[i][ITEM_ID], source)
      local now = game.guidText(page.CurrentItemData[ITEM_ID])
      log("selected " .. known[id].full .. (now == id and "" or ", but the page shows another gem"))
      if now ~= id then
        S.note = "The game selected another gem. Please check the details, or use the game's list."
      end
      S.slow = 0
      return true
    end
  end
end

function act.pick(b)
  if S.kind == "inventory" then
    if not pickInventory(b.id) then
      S.note = "This gem is not in the list any more."
      S.slow = 0
    end
    return
  end
  if S.used[b.id] then
    S.note = "That gem is already in this piece."
    return
  end
  local r = resolve(b.id)
  if not r then
    S.note = "Could not pick this one here. Please use the game's list."
    return
  end
  log("picked " .. known[b.id].full .. ", row " .. r.index)
  local hand = S.hand
  if not hand.carry then
    hand.idle = heldSigns(r.bench)
  end -- signs that are there without a gem in hand say nothing
  r.bench:OnCompItemClick_Event(r.comp, r.index, r.variant, r.item)
  hand.held, hand.heldAt, hand.felt, hand.stuck = b.id, os.clock(), nil, false
  S.slow = 0
end
function act.chooseCut(b)
  cutFilter, choosing, S.dirty, S.top = b.cut, false, true, true
end
function act.cut()
  if choosing then
    choosing = false
  elseif cutFilter then
    cutFilter = nil
  else
    choosing = true
  end
  S.dirty, S.top = true, true
end
function act.colour(b)
  colourFilter = b.family ~= colourFilter and b.family or nil
  S.dirty, S.top = true, true
end
-- lists that open below their head
function act.menu(b)
  S.menu = S.menu ~= b.menu and b.menu or nil
  S.opened = true
end
function act.choose(b)
  set[b.key] = b.value
  S.dirty, S.top = true, true
  saveSettings()
end
function act.tab(b)
  if set.tab ~= b.tab then
    set.tab = b.tab
    saveSettings()
  end
end
function act.small()
  set.small = not set.small
  S.dirty, S.top = true, true
  saveSettings()
end
function act.open(on)
  set[S.at.open] = on
  S.again = true
  saveSettings()
end

-- The preview window of the game lies under a wide panel, so it moves to the right for as long as the panel is open.
-- What is moved: the outermost part that holds the preview picture, but not the gem list.
local function previewWindow(bench)
  local render, list = bench.GemPreviewRender_0, bench.ListView_Gems_0
  if not alive(render) or not alive(list) then
    return
  end
  local above = {}
  local w = list
  for _ = 1, game.DEEPEST do
    w = w:GetParent()
    if not alive(w) then
      break
    end
    above[w:GetAddress()] = true
  end
  local part = render
  for _ = 1, game.DEEPEST do
    local up = part:GetParent()
    if not alive(up) or above[up:GetAddress()] or game.className(up) == "CanvasPanel" then
      return part
    end
    part = up
  end
end
local function shift(bench, by)
  try("moving the preview", function()
    local w = previewWindow(bench)
    if alive(w) then
      w:SetRenderTranslation({ X = by, Y = 0 })
      once("preview window: " .. game.className(w) .. " " .. w:GetFName():ToString())
    end
  end)
end

local function makeRoom(bench)
  shift(bench, S.at.x + S.full > PREVIEW_X and PREVIEW_SHIFT or 0)
end

local function findBench()
  return game.findBench(pc_)
end

local veiled = {} -- parts of the game that this mod does not let be drawn
local function isVeiled(w)
  return veiled[w:GetAddress()]
end
local function onScreen(part)
  return game.onScreen(part, isVeiled)
end
-- The page with the faceted gems of the inventory, the gem case or the auction. All of them are the same page in the same window.
local function findInventory()
  if not alive(pc_) then
    return
  end
  for _, key in ipairs({ "WBP_CharacterWindow", "LastCharacterWindow" }) do
    local win = pc_[key]
    if alive(win) and win:IsVisible() and (win:IsInViewport() or pc_.ViewingCharacterWindow) then
      local page = win.Page_Inventory
      if alive(page) and page.CurrentItemType == game.GEMS then
        return page, win
      end
    end
  end
end
-- the same page whatever it shows and whether or not it is still open: to give the game's list back
local function anyInventory()
  if not alive(pc_) then
    return
  end
  for _, key in ipairs({ "WBP_CharacterWindow", "LastCharacterWindow" }) do
    local win = pc_[key]
    if alive(win) and alive(win.Page_Inventory) then
      return win.Page_Inventory
    end
  end
end
-- what is on the screen now: its kind (nil: nothing to show a grid for), the page, and the window it is in
local function findPlace()
  local page, win = findInventory()
  if page then
    local list = page.ListView_Inventory_0
    if alive(list) and #page.SortedItemArray > 0 and onScreen(list) and onScreen(page) then
      return "inventory", page, win
    end
  end
  local bench = findBench()
  if bench then
    local list = bench.ListView_Gems_0
    if alive(list) and #bench.SortedItemArray > 0 and onScreen(list) then
      return "bench", bench
    end
    return nil, bench
  end
  return nil, page
end
-- in front of the window that the page is in, but not of anything the game opens later
local function orderOf(win)
  local z = try("order of the window", function()
    for _, sub in ipairs(FindAllOf("GameViewportSubsystem") or {}) do
      if alive(sub) and not sub:GetFullName():find("Default__", 1, true) then
        return sub:GetWidgetSlot(win).ZOrder
      end
    end
  end)
  if type(z) ~= "number" then
    z = 100
  end
  once("order of the game's window: " .. z)
  return z
end

---------------------------------------------------------------- opening and closing

local function scrollTo(y)
  S.scrollTo, S.scrollFor = y, 2
end -- in this frame and once more in the next
-- gives the panel this many columns; every part gets its new place, nothing is built again
local function fit(cols)
  S.cols = cols
  local wide = cols * (TILE_W + GAP) - GAP
  local full = wide + EDGES
  S.wide, S.full = wide, full
  local function to(slot, x, y, w, h)
    slot:SetPosition({ X = x, Y = y })
    slot:SetSize({ X = w, Y = h })
  end
  S.panel:SetWidthOverride(full)
  S.size:SetWidthOverride(wide)
  to(S.lineTop, 0, 0, full, 2)
  to(S.lineBottom, 0, HEIGHT - 2, full, 2)
  to(S.diamond, full / 2 - 9, -10, 18, 18)
  to(S.back2.slot, full - 104, 12, 92, 24)
  to(S.gemsPage, 0, 0, full, HEIGHT)
  to(S.gripSlot, full - 9, 0, 9, HEIGHT)
  local step = math.min(36, (full - COLOURS_X - 12) / #FAMILIES)
  S.step = step
  for i = 2, #S.swatches do
    local b = S.swatches[i]
    b.slot:SetSize({ X = step - 7, Y = 20 })
    b.under:SetSize({ X = step - 3, Y = 24 })
  end
  local room, x = full - 26, 10
  for i, b in ipairs({ S.cutButton, S.groupButton, S.sortButton, S.smallButton }) do
    local w = math.min(
      ({ 190, 130, 170, 100 })[i],
      room * (cols < NARROW and { 0.22, 0.275, 0.285, 0.215 } or { 0.25, 0.245, 0.32, 0.18 })[i]
    )
    resize(b, x, BUTTONS_Y, w)
    if b.list then
      b.list:SetPosition({ X = x, Y = BUTTONS_Y + 25 })
    end
    if b == S.smallButton then
      S.smallMarkSlot:SetPosition({ X = x + 6, Y = BUTTONS_Y + 21 })
      S.smallMarkSlot:SetSize({ X = w - 14, Y = 1 })
    end
    x = x + w + 2
  end
  to(S.scrollSlot, 10, HEAD, wide + 14, HEIGHT - HEAD - FOOT)
  to(S.infoSlot, 12, HEIGHT - FOOT + 3, full - 24, FOOT - 4)
  S.dirty = true
end

-- a list of choices below its head; built last, so that it lies above everything else
local function menu(canvas, head, key, order, names, w)
  local holder = ui.construct("CanvasPanel", canvas)
  local h = #order * 26 + 8
  at(holder, box(holder, COLOR.menu, BRASS, 1, 0), 0, 0, w, h)
  head.list = at(canvas, holder, 0, 0, w, h)
  head.menu, head.holder, head.options = key, holder, {}
  for i, v in ipairs(order) do
    local b = textButton(holder, 4, 4 + (i - 1) * 26, w - 8, 26, names[v], act.choose, 10)
    b.key, b.value = key, v
    head.options[i] = b
  end
  holder:SetVisibility(ui.COLLAPSED)
  S.seen[holder] = ui.COLLAPSED
end

local function buildPanel(canvas)
  local back = ui.rawButton(canvas, ui.DARK, nil) -- a button, so that clicks on the panel never reach what is behind it
  local size = ui.construct("SizeBox", canvas)
  size:SetHeightOverride(HEIGHT)
  ui.fillWith(size, back)
  local page = ui.wheelPage(back)
  S.back, S.panel = back, size
  ui.place(canvas, size, S.at.x, S.at.y, S.k)
  local _
  _, S.lineTop = plain(page, "ui-line", 0, 0, 10, 2, ui.BRONZE)
  _, S.lineBottom = plain(page, "ui-line", 0, 0, 10, 2, ui.BRONZE)
  _, S.diamond = plain(page, "ui-diamond", 0, 0, 18, 18, ui.BRONZE)

  -- first line: the gems, the paste stones if that mod is there, and the way back
  S.tabs = {}
  for i, t in ipairs({ { "gems", "Faceted gems" }, { "paste", "Paste stones" } }) do
    local b = textButton(page, 8 + (i - 1) * 124, 10, 120, 28, t[2], act.tab, 12)
    b.tab, b.under = t[1], plain(page, "ui-line", 10 + (i - 1) * 124, 38, 112, 2, ui.BRONZE)
    S.tabs[i] = b
  end
  S.back2 = ui.wordButton(page, 0, 12, 92, 24, "Game's list", function()
    act.open(false)
  end, 9)

  -- everything about the gems
  local gems = ui.construct("CanvasPanel", page)
  gems:SetVisibility(ui.NO_CLICKS_SELF)
  S.gems, S.gemsPage = gems, at(page, gems, 0, 0, 10, HEIGHT)
  local all = textButton(gems, 8, COLOURS_Y - 2, 38, 24, "All", act.colour, 10)
  all.line = plain(gems, "ui-line", 12, COLOURS_Y + 20, 28, 2, GOLD)
  S.swatches = { all }
  for _, f in ipairs(FAMILIES) do
    local c = rgba(f[2], f[3], f[4])
    local line = box(gems, CLEAR, GOLD, 1, 0)
    local under = at(gems, line, 0, COLOURS_Y - 2, 26, 24)
    local b = ui.rawButton(gems, c, BRASS, c)
    b:SetToolTipText(FText(f[1]))
    local s = ui.register({
      w = b,
      slot = at(gems, b, 0, COLOURS_Y, 26, 20),
      run = act.colour,
      family = f[1],
      line = line,
      under = under,
    })
    S.swatches[#S.swatches + 1] = s
  end
  S.cutButton = textButton(gems, 0, BUTTONS_Y, 90, 24, "", act.cut, 10, true)
  S.groupButton = textButton(gems, 0, BUTTONS_Y, 90, 24, "", act.menu, 10, true)
  S.sortButton = textButton(gems, 0, BUTTONS_Y, 90, 24, "", act.menu, 10, true)
  S.smallButton = textButton(gems, 0, BUTTONS_Y, 90, 24, "Under " .. SMALL .. " g", act.small, 10)
  S.smallMark, S.smallMarkSlot = plain(gems, "ui-line", 0, BUTTONS_Y + 21, 60, 1, GOLD)

  local scroll = ui.construct("ScrollBox", gems)
  for _, brush in ipairs({ "NormalThumbImage", "HoveredThumbImage", "DraggedThumbImage" }) do
    try("scroll bar", function()
      ui.paint(scroll.WidgetBarStyle[brush], brush == "NormalThumbImage" and COLOR.thumb or COLOR.thumbHover)
    end)
  end
  try("scroll bar", function()
    scroll:SetScrollbarThickness({ X = 4, Y = 4 })
  end)
  S.scroll, S.scrollSlot = scroll, at(gems, scroll, 10, HEAD, 100, HEIGHT - HEAD - FOOT)
  S.size = ui.construct("SizeBox", scroll)
  S.inside = ui.construct("CanvasPanel", S.size)
  ui.fillWith(S.size, S.inside)
  scroll:AddChild(S.size)
  S.info = text(gems, 9, WHITE, "")
  ui.oneLine(S.info)
  S.infoSlot = at(gems, S.info, 12, HEIGHT - FOOT + 3, 100, FOOT - 4)
  menu(gems, S.groupButton, "group", { "colour", "cut", "none" }, GROUP_NAMES, 130)
  menu(gems, S.sortButton, "sort", { "heavy", "light", "quality", "price" }, SORT_NAMES, 170)

  -- the right edge can be dragged
  local grip = ui.rawButton(page, CLEAR, nil, COLOR.grip)
  grip:SetToolTipText(FText("Drag to make the panel wider or narrower"))
  S.grip, S.gripSlot = grip, at(page, grip, 0, 0, 9, HEIGHT)
  local g = ui.frame(grip)
  for i = 0, 1 do
    at(g, box(g, ui.BRONZE), 3 + i * 3, HEIGHT / 2 - 16, 1, 32)
  end
  fit(set[S.at.cols])
end
-- which tab, which list
local function pages()
  local paste = S.kind == "bench" and game.present("MeleeStones")
  S.docked = paste and set.tab == "paste"
  show(S.tabs[2].w, paste, VISIBLE)
  show(S.tabs[2].under, S.docked)
  show(S.tabs[1].under, paste and not S.docked)
  tint(S.tabs[1].text, S.docked and GREY or GOLD)
  tint(S.tabs[2].text, S.docked and GOLD or GREY)
  show(S.gems, not S.docked, ui.NO_CLICKS_SELF)
  if S.docked or choosing then
    S.menu = nil
  end
  for _, head in ipairs({ S.groupButton, S.sortButton }) do
    show(head.holder, S.menu == head.menu, ui.NO_CLICKS_SELF)
    for _, o in ipairs(head.options) do
      tint(o.text, set[o.key] == o.value and GOLD or WHITE)
    end
  end
end
-- the edge follows the mouse for as long as it is held
local function drag()
  local held = S.grip:IsPressed()
  if held then
    local lib = find("/Script/UMG.Default__WidgetLayoutLibrary")
    local mouse = lib:GetMousePositionOnViewport(pc_)
    local cols = math.floor((mouse.X / S.k - S.at.x - EDGES + GAP) / (TILE_W + GAP) + 0.5)
    cols = math.max(S.at.min, math.min(S.at.max, cols))
    S.dragging = true
    if cols ~= S.cols then
      set[S.at.cols] = cols
      S.slim = nil
      fit(cols)
    end
  elseif S.dragging then
    S.dragging = nil
    saveSettings()
    S.refit = true
  end
end

-- the game's own list lies behind the panel and is not drawn while the panel is open; it goes on working
local function drawList(owner, on)
  -- not the bench's Window_ItemList: the game puts a larger part of the page in there later on
  local parts = S and S.kind == "inventory" and { owner.Window_ItemList }
    or { owner.ListView_Gems_0, owner.GemSortControls_0 }
  for _, w in pairs(parts) do
    if alive(w) then
      w:SetRenderOpacity(on and 1 or 0)
      veiled[w:GetAddress()] = not on or nil
    end
  end
end

-- Is something being carried? A gem picked here, or anything else: an ornament, a gem of the game's list, a paste stone. The bench keeps
-- the piece that follows the mouse, and a picture of it while it is not over the jewellery. Between two stones that are placed one after
-- the other the hand is empty for a moment: only after a while of that the panel comes back.
local function hold(bench, now)
  local hand, signs = S.hand, heldSigns(bench)
  local idle = hand.idle or {}
  local any = signs.piece and not idle.piece or signs.picture and not idle.picture
  if not signs.piece and not signs.picture then
    hand.stuck = false
  end
  local want = game.present("MeleeStones") and game.ask("MeleeStones.busy") == true
  if hand.held then
    if S.used[hand.held] then
      log("placed")
      hand.held, hand.stuck = nil, true
    elseif any then
      hand.felt = true
      want = true
    elseif now - hand.heldAt < PICKUP_TIME or not hand.felt and S.chosen == hand.held then
      want = true
    else
      log("put down" .. (hand.felt and "" or " (never seen in hand)"))
      hand.held = nil
    end
  elseif any and hand.stuck == false then
    hand.others = (hand.others or 0) + 1
    if hand.others > 1 then
      want = true
    end
  end
  if not any then
    hand.others = 0
  end
  if want then
    hand.quiet = nil
    if not hand.carry then
      hand.carry = true
      if set.cols > HOLD_COLS then
        S.slim, S.keep = true, S.scroll:GetScrollOffset()
        fit(HOLD_COLS)
        if hand.held then
          S.follow = hand.held
        else
          scrollTo(0)
        end -- keep the picked gem in view
      end
    end
  elseif hand.carry then
    hand.quiet = hand.quiet or now
    if now - hand.quiet > HAND_PATIENCE then
      hand.carry, hand.idle = nil, nil
      if S.slim then
        S.slim = nil
        fit(set.cols)
        scrollTo(S.keep or 0)
      end
    end
  end
end
-- see-through while something is carried and the mouse is somewhere else
local function fade()
  local over = S.back:IsHovered() or S.dragging or S.docked and game.ask("MeleeStones.hover") == true
  local want = S.hand.carry and not over and HOLD_ALPHA or 1
  if S.alpha ~= want then
    S.alpha = want < S.alpha and math.max(want, S.alpha - FADE_OUT) or math.min(want, S.alpha + FADE_IN)
    S.panel:SetRenderOpacity(S.alpha)
  end
end
-- tells the other mod where its page is
local function publish(now)
  if S.kind ~= "bench" then
    return
  end
  game.tell("GemGrid.alive", now)
  game.tell(
    "GemGrid.dock",
    S.docked
        and string.format(
          "%.1f %.1f %.1f %.1f %.4f %.2f %d",
          S.at.x + DOCK.left,
          S.at.y + DOCK.top,
          S.full - DOCK.left - DOCK.right,
          HEIGHT - DOCK.top - DOCK.bottom,
          S.k,
          S.alpha,
          S.born
        )
      or ""
  )
end

local births = 0
local function close()
  if not S then
    return
  end
  local s = S
  local bench = s.kind == "bench" and findBench() or nil
  local owner = bench or s.kind == "inventory" and anyInventory() or nil
  if alive(s.host) and s.host:IsInViewport() then
    if s.open and bench then
      pcall(unhover)
    end
    s.host:RemoveFromParent()
  end
  if s.open and bench then
    shift(bench, 0)
  end
  if s.open and alive(owner) then
    try("showing the list", drawList, owner, true)
  end
  if s.kind == "bench" then
    game.tell("GemGrid.dock", "")
    game.tell("GemGrid.alive", 0)
  end
  S = nil
end

local function open(pc, kind, owner, win)
  local at_ = PLACES[kind]
  births = births + 1
  S = {
    born = births,
    pc = pc,
    kind = kind,
    at = at_,
    bench = findBench,
    owner = findInventory,
    prices = true,
    open = set[at_.open],
    buttons = {},
    pictures = {},
    tiles = {},
    cuts = {},
    heads = {},
    ids = {},
    used = {},
    place = {},
    queue = {},
    seen = {},
    said = {},
    tints = {},
    hand = {},
    slow = 0,
    look = 0,
    alpha = 1,
    cols = set[at_.cols],
    shown = 0,
    waiting = {},
    shapeless = 0,
  }
  local s = S
  ui.openLayer(kind == "inventory" and alive(win) and orderOf(win) or 0)
  local size, scale
  s.k, size, scale = ui.pageScale(pc)
  once(string.format("screen %.0f x %.0f, scale %.2f, panel x%.2f", size.X, size.Y, scale, s.k))
  try("quality colours", function()
    local names = find(game.LIB)
    for q = 1, #GRADES do
      local c = names:GetMineralQualityColor(q, pc)
      c = c.SpecifiedColor or c
      if c.R + c.G + c.B > 0.02 then
        gradeColor[q] = { c.R, c.G, c.B }
      end
    end
  end)
  if s.open then
    buildPanel(s.canvas)
    drawList(owner, false)
    if kind == "bench" then
      makeRoom(owner)
    end
  else
    local b = at_.button
    drawList(owner, true)
    ui.wordButton(s.canvas, b[1] * s.k, b[2] * s.k, b[3], b[4], "Gem grid", function()
      act.open(true)
    end, 11)
  end
end

---------------------------------------------------------------- every frame

-- prices are only shown while they are the ones in the game's own rows
local function checkPrices(page)
  local rows, same, other = page.ListView_Inventory_0.EntryWidgetPool.ActiveWidgets, 0, 0
  for i = 1, #rows do
    local r = rows[i]
    if alive(r) and game.className(r) == "WBP_ItemLine_C" and alive(r.WBP_CurrencyCost) then
      local shown, own = math.abs(r.WBP_CurrencyCost.Cost), r.ItemData[PRICE]
      if shown == own then
        same = same + 1
      else
        other = other + 1
        once("price in the row " .. tostring(shown) .. ", of the gem " .. tostring(own))
      end
    end
  end
  if same + other == 0 then
    return
  end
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
      if price ~= g.price then
        g.price = price
        if S.tiles[id] then
          S.again = true
        end
      end -- the tile shows the old one: build the panel anew
    end
    if not S.had or not S.had[id] then
      new = true
    end
  end
  if new or #ids ~= #S.ids then
    local had = {}
    for i, id in ipairs(ids) do
      had[id] = true
      if not known[id] then
        S.waiting[#S.waiting + 1] = id
      end
    end
    S.ids, S.had, S.dirty = ids, had, true
  end
  local used, chosen = {}, nil
  if S.kind == "bench" then
    local docked = bench.DockedGemGuids
    for i = 1, #docked do
      used[game.guidText(docked[i])] = true
    end
    chosen = game.guidText(bench.SelectedGemGuid)
  else
    chosen = game.guidText(bench.CurrentItemData[ITEM_ID])
    if S.prices and not S.checked then
      try("prices", checkPrices, bench)
    end
  end
  local sign = chosen
  for id in pairs(used) do
    sign = sign .. id
  end
  S.used, S.chosen = used, chosen
  if S.sign ~= sign then
    S.sign, S.marks, S.dirty = sign, true, true
  end
end
-- names, weights, colours and sizes of gems not seen before, as many in each frame as there is time for
local function learn(bench)
  local keeper = game.findShapes()
  if not keeper and S.shapeless < SHAPE_PATIENCE then
    S.shapeless = S.shapeless + 1
    return
  end
  local want, stop = {}, nil
  for _, id in ipairs(S.waiting) do
    want[id] = true
  end
  S.waiting = {}
  local lib, items, shapes = find(game.LIB), bench.SortedItemArray, keeper and keeper.GemMeshDatas
  for i = 1, #items do
    local id = gemId(items[i])
    if want[id] then
      stop = stop or os.clock() + LEARN_TIME -- from the first one on, so that each frame gets at least one done
      if os.clock() >= stop then
        S.waiting[#S.waiting + 1] = id
      else
        known[id] = try("a gem could not be read", describe, lib, S.pc, items[i], id, shapes)
          or {
            id = id,
            full = "Unknown gem",
            mineral = "Unknown",
            written = "Other",
            q = 1,
            weight = 1,
            price = 0,
            color = { 0.5, 0.5, 0.5 },
            family = "White",
            hue = 0,
          }
      end
    end
  end
  -- a gem without a shape goes with those that have one and are written the same
  for _, g in pairs(known) do
    if g.written then
      g.cut = keys[g.written] or g.written
    end
  end
  if not titles[cutFilter] then
    cutFilter = keys[cutFilter] or cutFilter
  end
  S.dirty = true
end

---------------------------------------------------------------- drawing the pictures of all cuts, in the background

local job, nextLook, drawn = nil, 0, 0
local tried = {} -- cuts drawn since the game was started, well or not: none is drawn twice
local unwritable = false

-- A cut that has no picture yet, those of the player's gems first. The game is asked each time, and nothing of its answer is kept.
local function nextCut()
  local own, other = {}, nil
  for _, id in ipairs(S and S.ids or {}) do
    if known[id] then
      own[known[id].cut] = true
    end
  end
  for _, method in ipairs(FindAllOf("BPPDA_Item_FacetMethod_C") or {}) do
    local cut = alive(method) and nameOf(method)
    if cut and not cut:find("^Default__") and not tried[cut] and pictureOf(cut) == NEUTRAL then
      if own[cut] then
        return method, cut
      end
      other = other or method
    end
  end
  return other, other and nameOf(other)
end
local function shapeOf(method)
  local mesh, corners, triangles, V, T = method.FacetReferenceMesh, {}, {}, {}, {}
  if not alive(mesh) then
    error("the game has no shape of it", 0)
  end
  find("/Script/ProceduralMeshComponent.Default__KismetProceduralMeshLibrary"):GetSectionFromStaticMesh(
    mesh,
    0,
    0,
    corners,
    triangles,
    {},
    {},
    {}
  )
  for i, corner in ipairs(corners) do
    local v = corner:get()
    V[i] = { v.X, v.Y, v.Z }
  end
  for i, corner in ipairs(triangles) do
    T[i] = corner:get()
  end
  return V, T
end
local function save(file, data)
  local f = io.open(FOLDER .. "/icons/" .. file, "wb")
  if not f then
    return false
  end
  local written = f:write(data)
  return f:close() and written
end
-- gives the length, or nothing if the files cannot be written
local function drawFiles(name, V, T)
  local pictures, long = drawer.draw(V, T)
  local ok = true
  for _, part in ipairs(PARTS) do
    ok = ok and save(name .. part .. ".png", pictures[part])
    coroutine.yield()
  end
  if ok and save(name .. ".txt", string.format("%d %.3f\n", drawer.VERSION, long)) then
    return long
  end
  for _, part in ipairs(PARTS) do
    os.remove(FOLDER .. "/icons/" .. name .. part .. ".png")
  end
  os.remove(FOLDER .. "/icons/" .. name .. ".txt")
end
local function startDrawing(now)
  if unwritable or now < nextLook then
    return
  end
  nextLook = now + EVERY.cuts
  local method, cut = nextCut()
  if not method then
    if drawn > 0 then
      log("drew pictures of " .. drawn .. " cuts")
      drawn = 0
    end
    return
  end
  nextLook, tried[cut] = 0, true
  local ok, V, T = pcall(shapeOf, method)
  if not ok then
    log("no picture of the cut " .. cut .. ": " .. tostring(V))
    return
  end
  local name = fileOf(cut)
  job = { cut = cut, name = name, run = coroutine.create(function()
    return drawFiles(name, V, T)
  end) }
end
-- A job has only numbers in it and nothing of the game, so it goes on after a new level is loaded.
local function draw(now)
  local stop = os.clock() + DRAW_TIME
  if not job then
    startDrawing(now)
  end
  while job and os.clock() < stop do
    local ok, long = coroutine.resume(job.run)
    if not ok then
      log("no picture of the cut " .. job.cut .. ": " .. tostring(long))
      job = nil
    elseif coroutine.status(job.run) == "dead" then
      if long then
        lengths[job.name], drawn = long, drawn + 1
        if S then
          for _, part in ipairs(PARTS) do
            S.pictures[job.name .. part] = nil
          end -- may be a plain one, shown instead of a damaged one
          S.dirty = true
        end
      else
        unwritable = true
        log("pictures of cuts cannot be saved in " .. PICTURES .. ". Is the disk full? Plain ones are shown instead.")
      end
      job = nil
    end
  end
end

local function point()
  local over
  if S.back:IsHovered() and not choosing and not S.menu and not S.docked then
    for id in pairs(S.place) do
      local t = S.tiles[id]
      if t and t.w:IsHovered() then
        over = id
        break
      end
    end
  end
  if over ~= S.over then
    S.over = over
    S.note = nil
    if S.kind == "bench" then
      try("preview", hover, over)
    end
  end
  local g = over and known[over]
  say(
    S.info,
    S.note
      or g and string.format(
        "%s  ·  %.1f g  ·  %s%s%s",
        g.full,
        g.weight,
        S.kind == "inventory" and S.prices and thousands(g.price) .. "  ·  " or "",
        g.family,
        S.used[over] and "  ·  in use" or ""
      )
      or S.shown
        .. " of "
        .. S.listed
        .. " gems"
        .. (S.pasted > 0 and "  ·  " .. S.pasted .. (S.pasted == 1 and " paste stone" or " paste stones") .. " in this piece" or "")
        .. (colourFilter and "  ·  " .. colourFilter or "")
        .. (cutFilter and "  ·  " .. titleOf(cutFilter) or "")
  )
end

local function tick()
  local now = os.clock()
  if S and not (alive(S.host) and S.host:IsInViewport()) then
    S = nil
  end -- gone with its page: nothing of it may be touched any more
  if not alive(pc_) then
    pc_ = nil
    if now < nextPc then
      return
    end
    nextPc = now + EVERY.player
    local pc = FindFirstOf("BP_GCMCPlayerController_C")
    if not alive(pc) then
      return
    end
    pc_, nextPc = pc, 0
    if S then
      S.pc = pc
    end
  end
  try("drawing pictures", draw, now)
  if S then
    for _, b in ipairs(ui.clicks()) do
      if S.ready or not S.open then
        S.note, S.opened = nil, nil
        b.run(b)
        if S.open and not S.opened then
          S.menu = nil
        end -- any other click closes an open list
      end
      if S.again then
        break
      end
    end
    if S.again then
      close()
      nextPc = 0
    end
  end
  if not S or now >= S.look then
    if not S then
      if now < nextPc then
        return
      end
      nextPc = now + EVERY.place
    end
    local kind, bench, win = findPlace()
    if not bench then
      close()
      broken = nil
      return
    end
    if broken then
      return
    end
    if S and S.kind ~= kind then
      close()
    end
    if not kind then
      return
    end
    if not S then
      open(pc_, kind, bench, win)
    end
    S.look = now + EVERY.place
    if S.open and (now >= S.slow or S.hand.carry) then
      S.slow = now + EVERY.list
      refresh(bench)
    end
    if S.open and S.ready then
      if kind == "bench" then
        hold(bench, now)
      end
      if S.refit then
        S.refit = nil
        if not S.slim then
          fit(set[S.at.cols])
          if kind == "bench" then
            makeRoom(bench)
          end
        end
      end
    end
  end
  if not S.open then
    return
  end
  pages()
  drag()
  publish(now)
  if #S.waiting > 0 then
    local kind, bench = findPlace()
    if kind == S.kind then
      learn(bench)
    end
    return
  end
  if S.dirty then
    layout()
    if S.top then
      S.top = nil
      S.scroll:ScrollToStart()
    end
    if S.follow then
      local p = S.place[S.follow]
      S.follow = nil
      if p then
        scrollTo(math.max(0, p[2] - 130))
      end
    end
  end
  if S.scrollTo then
    S.scroll:SetScrollOffset(S.scrollTo)
    S.scrollFor = S.scrollFor - 1
    if S.scrollFor <= 0 then
      S.scrollTo = nil
    end
  end
  for _ = 1, math.min(TILES_A_FRAME, #S.queue) do
    newTile(known[table.remove(S.queue, 1)])
    S.marks = true
  end
  S.ready = true
  if S.marks then
    S.marks = false
    for id, t in pairs(S.tiles) do
      show(t.used, S.used[id])
      show(t.word, S.used[id])
      show(t.mark, id == S.chosen)
    end
  end
  if now >= (S.pointed or 0) and not S.docked then
    S.pointed = now + EVERY.mouse
    point()
  end
  fade()
end

loadSettings()
RegisterLoadMapPreHook(function() -- everything from the old level is gone, and another save may be loaded
  S, pc_, broken = nil, nil, nil
  known = {}
end)
local mine = game.onlyCopy()
LoopInGameThreadWithDelay(1, function()
  if not mine() then
    if S then
      pcall(close)
      S = nil
    end
    return
  end
  local ok, err = pcall(tick)
  if not ok then
    log("ERROR " .. tostring(err))
    broken = true
    pcall(close)
    S = nil
  end
end)
log("ready, version " .. VERSION)
