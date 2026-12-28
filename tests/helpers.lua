-- helpers over the tree
function walk(w, f, x, y, vis)
  vis = vis and w.vis ~= 1 and w.vis ~= 2
  local s = w.slot or {}
  x, y = x + (s.x or 0), y + (s.y or 0)
  f(w, x, y, vis)
  for _, k in ipairs(w.kids) do
    walk(k, f, x, y, vis)
  end
end
function root()
  local k = {}
  for _, h in ipairs(HOSTS) do
    if h.inview then
      k[#k + 1] = h.WidgetTree.RootWidget
    end
  end
  return { kids = k, class = "All", vis = 0, Font = {} }
end
function label(str)
  local r, x
  walk(root(), function(w, _, _, v)
    if v and w.str and w.str:find(str, 1, true) and w.parent.parent and w.parent.parent.class == "Button" then
      if w.str == str then
        x = w.parent.parent
      end
      r = w.parent.parent
    end
  end, 0, 0, true)
  return x or r
end
function tiles(vis)
  local t = {}
  walk(root(), function(w, x, y, v)
    if w.class == "Button" and w.slot and w.slot.w == 92 and w.slot.h == 100 and v then
      t[#t + 1] = { w = w, x = x, y = y }
    end
  end, 0, 0, true)
  return t
end
function name(t)
  local r = {}
  walk(t.w, function(w)
    if w.str then
      r[#r + 1] = w.str
    end
  end, 0, 0, true)
  return table.concat(r, "/")
end

-- Things the mods are expected to log. Anything else fails the test, unless it said so with expect_log(): the mods
-- catch most errors and only write them to the log.
local USUAL = {
  "ready, version",
  "screen %d",
  "preview window",
  "selected ",
  "picked ",
  "placed",
  "put down",
  "in hand: ",
  "drew pictures",
  "prices that agree",
  "took %d+ left over",
  "no preview window",
  "order of the game's window",
}
function expect_log(pattern)
  USUAL[#USUAL + 1] = pattern
end
function logged(pattern)
  for _, line in ipairs(LOG) do
    if line:find(pattern) then
      return line
    end
  end
end
function check_log()
  for _, line in ipairs(LOG) do
    if line:find("^%[") then
      local usual = false
      for _, p in ipairs(USUAL) do
        usual = usual or line:find(p) ~= nil
      end
      if not usual then
        error("unexpected in the log: " .. line, 0)
      end
    end
  end
end

-- Names of the fields in the game's item data
ID, DETAILS = "GUID_44_CF0465C64EEA089B43C7A499DA43F817", "Details_16_08FF735E42DE547762A391ADC75E158A"
PRICE = "Price_41_F5E48C544D681677211CA3975B2E0158"

-- a gem or stone in the player's hand, as the game has it
function piece()
  return ud({
    IsActorBeingDestroyed = function(p)
      return p.dying
    end,
  })
end
-- puts the mouse on something
function on(w)
  HOVER = w
  if not w then
    return
  end
  HOVER.anc = {}
  local parent = w.parent
  while parent do
    HOVER.anc[parent] = true
    parent = parent.parent
  end
end
-- Turns the mouse wheel up on something: does the bench zoom? The wheel goes to the widget under the mouse, then to
-- each one around it. A ScrollBox at its top passes it on, unless it is set to Always (1).
function zooms(w)
  on(w)
  while w do
    if w.class == "ScrollBox" and w.wheel == 1 then
      return false
    end
    w = w.parent
  end
  return true
end
-- the layer that the panel lies on: what the mouse is on beside the panel
function beside_the_panel()
  return HOST.WidgetTree.RootWidget
end
-- the first tile that shows this text
function tile(text)
  for _, t in ipairs(tiles()) do
    if name(t):find(text, 1, true) then
      return t
    end
  end
end
-- the files of the gem pictures on a tile
function pictures(t)
  local files = {}
  walk(t.w, function(w)
    if w.tex and (w.tex:find("/cut%-") or w.tex:find("/ui%-gem")) then
      files[#files + 1] = w.tex:match("[^/]+$")
    end
  end, 0, 0, true)
  return files
end
-- how large the gem on a tile is shown
function image_size(t)
  local size = 0
  walk(t.w, function(w)
    if w.tex and pictures({ w = w })[1] then
      size = math.max(size, w.slot.w)
    end
  end, 0, 0, true)
  return size
end
-- the button that shows this picture
function button_with(picture)
  local found
  walk(root(), function(w, _, _, visible)
    if visible and w.tex and w.tex:match("[^/]+$") == picture then
      local up = w
      while up and up.class ~= "Button" do
        up = up.parent
      end
      found = found or up
    end
  end, 0, 0, true)
  return found
end
-- is something with this text on the screen
function text_shown(text)
  local found = false
  walk(root(), function(w, _, _, visible)
    if visible and w.str and w.str:find(text, 1, true) then
      found = true
    end
  end, 0, 0, true)
  return found
end
function mesh_of(item)
  local g = item[ID]
  return MESH[g.A .. "," .. g.B .. "," .. g.C .. "," .. g.D]
end
-- one more gem for the player, with a real shape if wanted
function add_gem(full, number, with_shape)
  local gem = copyItem(GEMS[1])
  gem.full, gem[ID] = full, { A = number, B = 1, C = 1, D = 1 }
  GEMS[#GEMS + 1] = gem
  ENTRIES()
  if with_shape then
    MESH[number .. ",1,1,1"] = { DA_Item = method(full), Vertices = { { X = 0, Y = 0, Z = 0 } }, Triangles = {} }
  end
  return gem
end
-- something the game has loaded: like there, nothing of it may be used once it is destroyed
local function asset(fields)
  return setmetatable({
    __ud = true,
    IsValid = function(o)
      return not rawget(o, "dead")
    end,
  }, {
    __index = function(o, k)
      if k ~= "dead" then
        assert(not rawget(o, "dead"), "used after it was destroyed: " .. k)
        return fields[k]
      end
    end,
  })
end
-- the cuts that the game has, by its own names. All look like a heart here.
function game_cuts(...)
  local corners, triangles = dofile(FIXTURES .. "heart.lua")
  local function cut(name, mesh)
    return asset({
      GetFName = function()
        return str(name)
      end,
      FacetReferenceMesh = mesh,
    })
  end
  CUTS = { cut("Default__BPPDA_Item_FacetMethod_C", null) }
  for _, name in ipairs({ ... }) do
    CUTS[#CUTS + 1] = cut("FacetMethod_" .. name, asset({ corners = corners, triangles = triangles }))
  end
end
function destroy_cuts()
  for _, cut in ipairs(CUTS) do
    if cut.FacetReferenceMesh ~= null then
      cut.FacetReferenceMesh.dead = true
    end
    cut.dead = true
  end
end
-- what is in a file among GemGrid's pictures, or nil
function icon(file, new)
  local f = io.open(MODS .. "GemGrid/icons/" .. file, new and "wb" or "rb")
  if not f then
    return
  end
  local data = new and f:write(new) or f:read("a")
  f:close()
  return data
end
-- time also passes within a frame, so that a picture takes several of them; with a step of .003 only one piece of work
-- fits into each
function slow_clock(step)
  local clock, more = os.clock, 0
  os.clock = function()
    more = more + (step or 0.001)
    return clock() + more
  end
end
-- the player sits down at the bench, with nothing in hand and nothing in the piece
function at_the_bench()
  local window = widget("VerticalBox")
  bench.Window_ItemList = window
  window:AddChildToVerticalBox(left)
  window.parent = ec
  bench.GemSortControls_0, bench.SizeBox_CompPhantom = widget("SizeBox"), widget("SizeBox")
  bench.SizeBox_CompPhantom.vis = 1
  bench.DockedGemGuids, bench.SelectedGemGuid = {}, { A = 0, B = 0, C = 0, D = 0 }
  pawn.CurrentJewelryCompPhantom = null
end
-- the player opens the inventory at the faceted gems instead; the rows show the prices the gems have now
function in_the_inventory()
  pc.Pawn = null
  run(10)
  win = widget("Win")
  win.inview, win.IsInViewport = true, function(w)
    return w.inview
  end
  page = cls(widget("Page"), "WBP_CharacterPage_Inventory_C")
  page.parent, page.CurrentItemType = win, 3
  local list_window, game_list = widget("VerticalBox"), widget("ListView")
  list_window.parent, game_list.parent = page, list_window
  list_window.GetParent = function()
    return page
  end
  page.ListView_Inventory_0, page.Window_ItemList = game_list, list_window
  page.SortedItemArray, page.CurrentItemData, page.SortedSourceIndices = GEMS, GEMS[29], {}
  local rows = {}
  for i = 1, 9 do
    rows[i] = cls(ud({ ItemData = GEMS[i], WBP_CurrencyCost = ud({ Cost = GEMS[i][PRICE] }) }), "WBP_ItemLine_C")
  end
  game_list.EntryWidgetPool = { ActiveWidgets = rows }
  win.Page_Inventory, pc.WBP_CharacterWindow, pc.LastCharacterWindow = page, win, null
end
-- the bench as MeleeStones needs it: a click puts the stone into HAND, place() sets it into the piece
function with_a_piece()
  at_the_bench()
  pawn.AdornmentEditSession = ud({
    MakeImitationGem = function(_, item, _, made)
      local d = item[DETAILS].kv
      made[DETAILS] = {
        [get("JewelryImitation")] = get("1"),
        [get("MineralRowName")] = get(d.MineralRowName),
        [get("NetWeight")] = get(d.NetWeight),
      }
    end,
  })
  bench.OnCompItemClick_Event = function(_, _, _, _, item)
    HAND = item
    pawn.CurrentJewelryCompPhantom = piece()
  end
end
function place()
  local item = SUB:TryTakeItemByGuid(HAND[ID], 3, true, {}, {})
  assert(item, "the bench could not take the stone from the inventory")
  assert(item[DETAILS].kv.JewelryImitation == "1" and item[PRICE] == 0)
  bench.DockedGemGuids[#bench.DockedGemGuids + 1] = HAND[ID]
  pawn.CurrentJewelryCompPhantom.dying = true
end
-- paste stones in the inventory now
function lent()
  local n = 0
  for _, item in ipairs(INV) do
    if item[DETAILS].kv.JewelryImitation then
      n = n + 1
    end
  end
  return n
end
-- the small window of the paste stones
function open_panel()
  run(50)
  press(label("Paste stones"))
  run(20)
  assert(label("Pick up a stone"))
end
function pick_up()
  press(label("Pick up a stone"))
  run(5)
end
local own = {}
for i, gem in ipairs(GEMS) do
  local d = gem[DETAILS].kv
  own[i] = {
    id = gem[ID].A,
    price = gem[PRICE],
    weight = d.NetWeight,
    mineral = d.MineralRowName,
    effect = d.ActivationEffectId,
  }
end
function own_gems_are_untouched()
  for i, before in ipairs(own) do
    local gem = INV[i]
    local d = gem[DETAILS].kv
    assert(gem[ID].A == before.id and gem[PRICE] == before.price, "gem " .. i)
    assert(d.NetWeight == before.weight and d.MineralRowName == before.mineral, "gem " .. i)
    assert(d.ActivationEffectId == before.effect and not d.JewelryImitation, "gem " .. i)
  end
end

---------------------------------------------------------------- both mods, with a ring in the middle of the bench

-- Like with_a_piece(), but as the game does it: after a click only a picture shows what is in hand, and the piece
-- itself comes when the mouse comes upon something new. UNDER is what the mouse is on.
RING = ud({})
function with_a_ring()
  with_a_piece()
  UNDER = nil
  local waiting = false
  local picture = bench.SizeBox_CompPhantom
  bench.OnCompItemClick_Event = function(_, _, _, _, item)
    HAND = item
    pawn.CurrentJewelryCompPhantom = null
    picture.vis = 0
    waiting = true
  end
  local step = run
  function run(n)
    for _ = 1, n or 1 do
      if UNDER ~= pawn.TraceTarget then
        pawn.TraceTarget = UNDER
        if UNDER and waiting then
          pawn.CurrentJewelryCompPhantom = piece()
          picture.vis = 1
          waiting = false
        end
      end
      step(1)
    end
  end
  function put_down()
    waiting = false
    picture.vis = 1
    pawn.CurrentJewelryCompPhantom = null
  end
end
-- sets the stone in hand into the ring; the bench lists it from then on
function place_in_ring()
  local item = SUB:TryTakeItemByGuid(HAND[ID], 3, true, {}, {})
  assert(item, "the bench could not take the stone from the inventory")
  item.full = "Diamond Imitation · Round Brilliant Cut"
  bench.DockedGemGuids[#bench.DockedGemGuids + 1] = HAND[ID]
  GEMS[#GEMS + 1] = item
  ENTRIES()
  pawn.CurrentJewelryCompPhantom.dying = true
end
local function panel_of_height(height)
  local panel
  walk(root(), function(w)
    if w.class == "SizeBox" and w.h == height then
      panel = w
    end
  end, 0, 0, true)
  return panel
end
-- GemGrid's panel at the bench, and the paste stones in its tab
function grid()
  return panel_of_height(590)
end
function paste()
  return panel_of_height(534)
end
-- opens the tab, and places eight stones in a row. The panel must not pop up in between.
function place_a_row()
  for _ = 1, 90 do
    run(1)
    local button = label("Paste stones")
    local is_own = button and button.slot.w == 120 and button.slot.h == 30
    assert(not label("Close") and not is_own, "its own window must not flash up")
  end
  assert(label("Paste stones") and label("Faceted gems") and #tiles() == 106)
  press(label("Paste stones"))
  run(12)
  assert(paste() and paste().w == 484, "docked")
  assert(#tiles() == 3, "three cuts")
  assert(paste().slot.x == 52 and paste().slot.y == 418)

  press(label("Keep placing: on"))
  run(4)
  press(label("Keep placing: off"))
  run(4)
  assert(label("Keep placing: on"))
  on(paste().kids[1])
  press(label("Pick up a stone"))
  run(10)
  on(nil)
  UNDER = RING
  run(30)
  assert(math.abs(grid().op - 0.25) < 0.01 and math.abs(paste().op - 0.25) < 0.03, "both see-through")
  for stone = 1, 8 do
    local last = HAND
    place_in_ring()
    for frame = 1, 40 do
      run(1)
      if frame == 25 then
        local shown = pawn.CurrentJewelryCompPhantom
        assert(shown ~= null and not shown.dying, "the next stone is not shown")
      end
      assert(grid().w == 514 and grid().op < 0.3, "the grid popped up at stone " .. stone)
      assert(paste() and paste().op < 0.3, "the tab popped up at stone " .. stone)
    end
    assert(HAND ~= last, "next one")
  end
  put_down()
  run(130)
  assert(grid().op == 1 and #INV == 106, "put down")
end
