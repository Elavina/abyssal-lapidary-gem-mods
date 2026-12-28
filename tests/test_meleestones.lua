-- MeleeStones on its own, in a window of its own
-- mods: MeleeStones
---- test: a session at the bench
expect_log("NOT MADE")
expect_log("taking out the shape of an unused stone") -- it is made to fail on purpose below
local D = "Details_16_08FF735E42DE547762A391ADC75E158A"
local I = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"
local P = "Price_41_F5E48C544D681677211CA3975B2E0158"
phan = widget("SizeBox")
phan.vis = 1
bench.SizeBox_CompPhantom = phan
bench.GemSortControls_0 = widget("SizeBox")
pawn.CurrentJewelryCompPhantom = null
inp = {}
bench.DockedGemGuids = {}
pawn.CurrentJewelryActor = ud({
  GetFacetStoneGuids = function(_, o)
    for i, g in ipairs(inp) do
      o[i] = {
        get = function()
          return g
        end,
      }
    end
  end,
})
pawn.AdornmentEditSession = ud({
  MakeImitationGem = function(_, it, m, out)
    if NOSESSION then
      error("no table was on the stack")
    end
    out[D] = {
      [get("JewelryImitation")] = get("1"),
      [get("MineralRowName")] = get(it[D].kv.MineralRowName),
      [get("NetWeight")] = get(it[D].kv.NetWeight),
      [get("JewelryImitationMineralName")] = get(m.MineralRowName),
    }
  end,
})
local function piece()
  return ud({
    IsActorBeingDestroyed = function(s)
      return s.dying
    end,
  })
end
local HAND
bench.OnCompItemClick_Event = function(_, c, i, v, it)
  assert(i == -1 and c == null)
  HAND = it
  pawn.CurrentJewelryCompPhantom = piece()
end
local function n()
  local k = 0
  for _ in pairs(MESH) do
    k = k + 1
  end
  return k
end
local function bagHas(it)
  for _, x in ipairs(INV) do
    if x[I].A == it[I].A then
      return x
    end
  end
end
local function place()
  local x = SUB:TryTakeItemByGuid(HAND[I], 3, true, {}, {})
  assert(x, "NOT PLACED: the bench could not take it from the inventory")
  assert(x[D].kv.JewelryImitation == "1" and x[P] == 0)
  bench.DockedGemGuids[#bench.DockedGemGuids + 1] = HAND[I]
  inp[#inp + 1] = HAND[I]
  pawn.CurrentJewelryCompPhantom.dying = true
end
local before = {}
for i, g in ipairs(GEMS) do
  before[i] = g[D].kv.NetWeight .. g.row .. g[P] .. g[I].A .. (g[D].kv.ActivationEffectId or "")
end
run(50)
assert(label("Paste stones") and not label("Close"))
press(label("Paste stones"))
run(20)
assert(label("Close") and label("Pick up a stone"))
local N0 = n()
assert(N0 == 105)
press(label("Pick up a stone"))
run(3)
assert(HAND and n() == N0 + 1)
assert(
  HAND[D].kv.JewelryImitation == "1"
    and HAND[D].kv.NetWeight == "1.000000"
    and HAND[D].kv.MineralRowName == "Diamond"
    and not HAND[D].kv.ActivationEffectId
    and HAND[P] == 0
    and HAND["Modifiers_49_3134AC55490079CA4C4E66A24A83A787"].n == 0
)
local k = HAND[I].A .. ",2,-3,4"
assert(
  math.abs(MESH[k].Vertices[3].X - 3) < 1e-9
    and MESH[k].MineralMaterial.of == "Diamond"
    and MESH[k].MineralRowName == "Diamond",
  "one gram has the size of one gram"
)
run(60)
assert(n() == N0 + 1)
local first = HAND
place()
run(60)
assert(HAND ~= first and n() == N0 + 2, "keep placing gives the next one")
press(label("0.5 g"))
run(3)
assert(n() == N0 + 2 and HAND[D].kv.NetWeight == "0.500000", "swapped in hand, the old shape is gone")
assert(MESH[first[I].A .. ",2,-3,4"], "the placed one stays")
pawn.CurrentJewelryCompPhantom.dying = true
run(70)
assert(n() == N0 + 1, "put down: shape taken out")
local h = HAND
run(120)
assert(HAND == h, "and no next one")
press(label("2 g"))
run(3)
assert(HAND == h)
press(label("Keep placing: on"))
run(3)
press(label("Pick up a stone"))
run(3)
place()
run(90)
assert(n() == N0 + 2 and pawn.CurrentJewelryCompPhantom.dying, "only one")
-- the piece has it but the bench does not say so
press(label("Pick up a stone"))
run(3)
SUB:TryTakeItemByGuid(HAND[I], 3, true, {}, {})
pawn.CurrentJewelryCompPhantom.dying = true
run(80)
assert(n() == N0 + 3, "kept")
assert(#INV == 106)
-- other colours: one owned, and one from the game's table only
local sw = {}
walk(root(), function(w, x, y, v)
  if v and w.class == "Button" and w.slot and w.slot.w == 20 and w.slot.h == 17 then
    sw[#sw + 1] = w
  end
end, 0, 0, true)
print("colours " .. #sw .. "\n")
assert(#sw == 42)
press(sw[#sw])
run(2)
press(label("Pick up a stone"))
run(3)
local kk = HAND[I].A .. ",2,-3,4"
print("last colour " .. MESH[kk].MineralRowName .. "\n")
assert(MESH[kk].MineralMaterial.of == MESH[kk].MineralRowName)
-- the first way fails: the second is used; both fail: nothing is left behind
NOSESSION = true
press(label("1 g"))
run(3)
assert(FELLBACK == "Round Brilliant Cut" and HAND[D].kv.NetWeight == "1.000000")
local c = n()
pawn.CurrentJewelryCompPhantom.dying = true
run(80)
assert(n() == c - 1 and #INV == 106, "taken back")
REFUSE = true
h = HAND
press(label("Pick up a stone"))
run(3)
REFUSE = nil
assert(HAND == h and n() == c - 1 and #INV == 106, "refused: nothing left")
local f = shapes.SaveMeshData
h = HAND
shapes.SaveMeshData = function() end
press(label("Pick up a stone"))
run(3)
assert(HAND == h and n() == c - 1)
shapes.SaveMeshData = f
run(5)
-- leaving the bench with a stone in hand
press(label("Pick up a stone"))
run(3)
assert(#INV == 107)
local m = n()
pc.Pawn = null
run(10)
assert(#root().kids == 0)
assert(#INV == 106 and n() == m - 1, "left the bench: taken back")
pawn.CurrentJewelryCompPhantom = null
pc.Pawn = pawn
run(40)
assert(#root().kids == 1)
press(label("Close"))
run(20)
INV[#INV + 1] = copyItem(HAND)
MESH[HAND[I].A .. ",2,-3,4"] = 1
press(label("Paste stones"))
run(20)
assert(#INV == 106 and not MESH[HAND[I].A .. ",2,-3,4"], "left over stone swept")
press(label("Close"))
run(20)
assert(label("Paste stones") and not label("Pick up a stone"))
for i, g in ipairs(GEMS) do
  assert(INV[i] == g)
  assert(
    before[i] == g[D].kv.NetWeight .. g.row .. g[P] .. g[I].A .. (g[D].kv.ActivationEffectId or ""),
    "own gem changed"
  )
end
print("own gems untouched\n")
pc.dead = true
MAPHOOK()
run(5)
for _, l in ipairs(LOG) do
  assert(not l:find("ERROR") and not l:find("NULL"), l)
end
