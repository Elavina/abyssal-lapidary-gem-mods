-- GemGrid on its own: the grid, menus, picking, dragging, new cuts, the inventory
-- mods: GemGrid
---- test: a session at the bench and in the inventory
game_cuts("Bow-Tie")
MOD = nil
local I = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"
local D = "Details_16_08FF735E42DE547762A391ADC75E158A"
local win0 = widget("VerticalBox")
bench.Window_ItemList = win0
win0:AddChildToVerticalBox(left)
win0.parent = ec
sortc = widget("SizeBox")
phan = widget("SizeBox")
phan.vis = 1
bench.GemSortControls_0 = sortc
bench.SizeBox_CompPhantom = phan
pawn.CurrentJewelryCompPhantom = null
bench.DockedGemGuids = { GEMS[34][I] }
bench.SelectedGemGuid = { A = 0, B = 0, C = 0, D = 0 }
local function piece()
  return ud({
    IsActorBeingDestroyed = function(s)
      return s.dying
    end,
  })
end
local function panel()
  local r
  walk(root(), function(w)
    if w.class == "SizeBox" and w.h == 590 then
      r = w
    end
  end, 0, 0, true)
  return r
end
local function by(txt)
  for _, x in ipairs(tiles()) do
    if name(x):find(txt, 1, true) then
      return x
    end
  end
end
local function on(w)
  HOVER = w
  if w then
    HOVER.anc = {}
    local p = w.parent
    while p do
      HOVER.anc[p] = true
      p = p.parent
    end
  end
end
run(60)
assert(HOST and HOST.inview)
assert(#tiles() == 106, #tiles())
assert(panel().w == 514, "5 columns " .. panel().w)
assert(info.tr == 0)
assert(list.op == 0 and sortc.op == 0 and win0.op ~= 0)
assert(not label("Paste stones"), "no tab without the other mod")
local b4 = made
local xs = {}
walk(root(), function(w, x, _, v)
  if v and w.class == "Button" and w.slot and w.slot.h == 20 then
    xs[#xs + 1] = x
  end
end, 0, 0, true)
table.sort(xs)
for i = 3, #xs do
  assert(math.abs(xs[i] - xs[i - 1] - (xs[2] - xs[1])) < 0.01, "gap between colours")
end
-- lists
assert(not label("Lightest first"))
press(label("By colour"))
run(3)
assert(label("By cut") and label("Not grouped"))
press(label("By cut"))
run(3)
assert(not label("Not grouped") and label("By cut"))
press(label("Heaviest first"))
run(3)
assert(label("Highest price first"))
press(label("By cut"))
run(3)
assert(not label("Highest price first") and label("Not grouped"), "one list at a time")
press(label("All"))
run(3)
assert(not label("Not grouped"), "a click elsewhere closes it")
press(label("Heaviest first"))
run(2)
press(label("Lightest first"))
run(3)
local first
for _, q in ipairs(tiles()) do
  if not first or q.y < first.y or q.y == first.y and q.x < first.x then
    first = q
  end
end
press(label("By cut"))
run(2)
press(label("By colour"))
run(3)
press(label("Lightest first"))
run(2)
press(label("Heaviest first"))
run(4)
-- cuts
press(label("All cuts"))
run(5)
local c = #tiles()
assert(c == 25, c)
for _, x in ipairs(tiles()) do
  if name(x):find("^Pear") then
    press(x.w)
  end
end
run(5)
assert(#tiles() == 14 and label("Pear  ×"))
press(label("Pear  ×"))
run(5)
assert(#tiles() == 106)
-- hover, pick, carry, place
local q = by("/48.2 g")
calls = {}
on(q.w)
run(10)
assert(#calls == 1 and calls[1]:find("^OnHover"))
press(q.w)
GIVE = piece()
run(4)
assert(calls[2]:find("^OnCompIt"))
on(nil)
run(30)
assert(math.abs(panel().op - 0.25) < 0.01, "faded")
assert(panel().w == 514)
bench.DockedGemGuids[2] = GEMS[10][I]
run(3)
pawn.CurrentJewelryCompPhantom.dying = true
run(10)
assert(panel().op < 0.3, "not at once")
run(50)
assert(panel().op == 1)
bench.DockedGemGuids[2] = nil
run(30)
-- wider, then carrying makes it slim
MOUSE = 40 + 34 + 8 * 97
local grip
walk(root(), function(w)
  if w.class == "Button" and w.slot and w.slot.w == 9 then
    grip = w
  end
end, 0, 0, true)
PRESSED = grip
run(5)
assert(panel().w == 805, "dragged " .. panel().w)
MOUSE = 40 + 34 + 12 * 97
run(5)
assert(panel().w == 34 + 12 * 97 - 5)
MOUSE = 5000
run(3)
assert(panel().w == 34 + 18 * 97 - 5)
MOUSE = 10
run(3)
assert(panel().w == 34 + 4 * 97 - 5)
MOUSE = 40 + 34 + 8 * 97 + 20
run(3)
PRESSED = nil
run(10)
assert(panel().w == 805 and info.tr == 372)
assert(io.open(MODS .. "GemGrid/settings.txt"):read("a"):find("cols=8"))

press(by("/48.2 g").w)
GIVE = piece()
run(20)
assert(panel().w == 514)
-- keep placing: one stone after the other, no popping in between
beat()
SHARED["MeleeStones.busy"] = true
for k = 1, 5 do
  pawn.CurrentJewelryCompPhantom = piece()
  for z = 1, 20 do
    beat()
    run(1)
    assert(panel().w == 514, "popped " .. k)
  end
  pawn.CurrentJewelryCompPhantom = null
  for z = 1, 12 do
    beat()
    run(1)
    assert(panel().w == 514, "popped between " .. k)
  end
end
SHARED["MeleeStones.busy"] = false
for z = 1, 60 do
  beat()
  run(1)
end
assert(panel().w == 805 and panel().op == 1)
-- and without that mod's word, quick gaps do not pop either
for k = 1, 4 do
  pawn.CurrentJewelryCompPhantom = piece()
  run(30)
  assert(panel().w == 514)
  pawn.CurrentJewelryCompPhantom = null
  run(12)
  assert(panel().w == 514, "gap")
end
run(60)
assert(panel().w == 805)
-- the other mod's tab
beat()
run(2)
assert(label("Paste stones"))
press(label("Paste stones"))
beat()
run(3)
local x, y, w, h, k, al, born = SHARED["GemGrid.dock"]:match("(%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)")
print(SHARED["GemGrid.dock"] .. "\n")
assert(tonumber(w) == 775 and #tiles() == 0 and not label("All cuts"))
SHARED["MeleeStones.hover"] = true
SHARED["MeleeStones.busy"] = true
for z = 1, 30 do
  beat()
  run(1)
end
assert(panel().op == 1, "solid under the mouse")
SHARED["MeleeStones.hover"] = false
for z = 1, 30 do
  beat()
  run(1)
end
assert(panel().op < 0.3 and SHARED["GemGrid.dock"]:find("0.25"))
SHARED["MeleeStones.busy"] = false
for z = 1, 60 do
  beat()
  run(1)
end
run(120)
assert(
  SHARED["GemGrid.dock"] == "" and #tiles() == 106 and not label("Paste stones"),
  "the other mod is gone: back to the gems"
)
beat()
run(3)
assert(#tiles() == 0)
press(label("Faceted gems"))
beat()
run(3)
assert(#tiles() == 106)
-- paste stones of the piece are not in the way, but counted
local p = copyItem(GEMS[74])
p.full = "Diamond Imitation · Marquise Cut"
p[I] = { A = 900, B = 1, C = 1, D = 1 }
p[D].kv.JewelryImitation = "1"
p[D].kv.NetWeight = "0.5"
GEMS[#GEMS + 1] = p
ENTRIES()
bench.DockedGemGuids[2] = p[I]
run(40)
assert(#tiles() == 106)
local told
walk(root(), function(w)
  if w.str and w.str:find("1 paste stone in this piece", 1, true) then
    told = w.str
  end
end, 0, 0, true)
print(tostring(told) .. "\n")
assert(told)
-- a cut with a picture
add_gem("Perfect Musgravite Fancy Bow-Tie Cut", 901, true)
run(60)
assert(by("Musgravite") and #tiles() == 107, #tiles())
local f = assert(io.open(MODS .. "GemGrid/icons/cut-Bow2dTie.png", "rb"))
f:close()
local pic
walk(root(), function(w)
  if w.tex and w.tex:find("Bow2dTie") then
    pic = (pic or 0) + 1
  end
end, 0, 0, true)
assert(pic == 8, "top and side, and kept: " .. tostring(pic))
-- one that the game does not list: a plain picture, no trouble
local n = copyItem(GEMS[1])
n.full = "Perfect Musgravite Ghost Cut"
n[I] = { A = 902, B = 1, C = 1, D = 1 }
GEMS[#GEMS + 1] = n
ENTRIES()
run(60)
assert(#tiles() == 108)
-- the game's list and back; leaving
press(label("Game's list"))
run(10)
assert(list.op == 1 and sortc.op == 1 and label("Gem grid"))
bench.Window_ItemList = ec
press(label("Gem grid"))
run(60)
assert(#tiles() == 108 and list.op == 0)
assert((ec.op or 1) == 1, "THE WHOLE INTERFACE IS HIDDEN")
list.vis = 1
run(10)
assert(not HOST.inview)
list.vis = 0
run(60)
assert(HOST.inview)
left.op = 0
run(10)
assert(not HOST.inview, "eye closed")
left.op = 1
run(60)
assert(HOST.inview)
-- inventory
pc.Pawn = null
run(10)
local PR = "Price_41_F5E48C544D681677211CA3975B2E0158"
win = widget("Win")
win.inview = true
win.IsInViewport = function(s)
  return s.inview
end
page = cls(widget("Page"), "WBP_CharacterPage_Inventory_C")
page.parent = win
page.CurrentItemType = 3
wl = widget("VerticalBox")
wl.parent = page
il = widget("ListView")
il.parent = wl
wl.GetParent = function()
  return page
end
page.ListView_Inventory_0 = il
page.Window_ItemList = wl
page.SortedItemArray = GEMS
page.CurrentItemData = GEMS[29]
page.SortedSourceIndices = {}
for i = 1, #GEMS do
  page.SortedSourceIndices[i] = #GEMS - i
  GEMS[i][PR] = 300000 - i * 2711
end
local r = {}
for i = 1, 9 do
  r[i] = cls(ud({ ItemData = GEMS[i], WBP_CurrencyCost = ud({ Cost = GEMS[i][PR] }) }), "WBP_ItemLine_C")
end
il.EntryWidgetPool = { ActiveWidgets = r }
page.ItemLine_ClickByGuid = function(_, g, src)
  for i, x in ipairs(GEMS) do
    if x[I] == g then
      calls[#calls + 1] = "sel " .. x.full
      page.CurrentItemData = x
    end
  end
end
win.Page_Inventory = page
pc.WBP_CharacterWindow = win
pc.LastCharacterWindow = null
run(70)
assert(HOST.inview and ORDER == 7 and #tiles() == 109 and wl.op == 0)
assert(name(by("Diamond (paste)")):find("0.5 g"))
assert(not label("Paste stones"))
calls = {}
press(by("/12.8 g").w)
run(4)
assert(calls[1]:find("^sel Perfect Pigeon"))
page.CurrentItemType = 1
run(10)
assert(not HOST.inview and wl.op == 1, "another tab: the list is back")
page.CurrentItemType = 3
run(60)
assert(HOST.inview and wl.op == 0)
win.inview = false
win.vis = 1
run(10)
assert(not HOST.inview)
assert(wl.op == 1)
pc.dead = true
MAPHOOK()
run(5)
for _, l in ipairs(LOG) do
  assert(not l:find("ERROR") and not l:find("NULL"), l)
end
