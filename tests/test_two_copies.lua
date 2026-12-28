-- The same mod installed twice: only one may show
-- mods: GemGrid GemGrid
---- test: GemGrid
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
print("panels opened by two copies: " .. #HOSTS .. "\n")
assert(#HOSTS == 1, "both copies opened a panel")
for _, l in ipairs(LOG) do
  assert(not l:find("ERROR") and not l:find("NULL"), l)
end
