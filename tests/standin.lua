-- A stand-in for the game: just enough of Unreal, UE4SS and Abyssal Lapidary for the mods to run without them. It is
-- strict on purpose. Calling something on an object that is gone is an error here, where the real game would crash.
-- run_tests.py puts this file, the mods, helpers.lua and one test together and runs them as one script.

---------------------------------------------------------------- objects of the game, and the text it hands out

local rt = type

function type(x)
  if rt(x) == "table" and rawget(x, "__ud") then
    return "userdata"
  end
  return rt(x)
end

local function S(s)
  return {
    ToString = function()
      return s
    end,
  }
end

function get(s)
  return {
    get = function()
      return S(s)
    end,
  }
end

local addr = 0

local function ud(t)
  addr = addr + 1
  local a = addr
  t.__ud = true
  t.IsValid = function(o)
    return not o.dead
  end
  t.GetAddress = function()
    return a
  end
  return t
end

local null = setmetatable({
  __ud = true,
  IsValid = function()
    return false
  end,
}, {
  __index = function(_, k)
    error("NULL OBJECT CALL " .. tostring(k))
  end,
})

local function cls(o, n)
  o.GetClass = function()
    return {
      GetFName = function()
        return S(n)
      end,
    }
  end
  o.GetFName = function()
    return S(n .. "_x")
  end
  return o
end

---------------------------------------------------------------- widgets of UMG, as far as the mods use them

calls = {}
HOSTS = {}
local made = 0

local function style()
  local function b()
    return { OutlineSettings = {} }
  end
  return { Normal = b(), Hovered = b(), Pressed = b(), Disabled = b() }
end

local function widget(n, outer)
  made = made + 1
  local w = cls(
    ud({ class = n, kids = {}, vis = 0, Background = { OutlineSettings = {} }, WidgetStyle = style(), Font = {} }),
    n
  )
  function w:SetVisibility(v)
    self.vis = v
  end
  function w:IsVisible()
    return self.vis ~= 1 and self.vis ~= 2
  end
  function w:GetRenderOpacity()
    return self.op or 1
  end
  function w:SetRenderOpacity(v)
    self.op = v
  end
  function w:GetParent()
    return self.parent or null
  end
  function w:IsHovered()
    return HOVER ~= nil and (HOVER == self or self.class == "Button" and HOVER.anc and HOVER.anc[self]) or false
  end
  function w:RemoveFromParent()
    if self.parent then
      for i, k in ipairs(self.parent.kids) do
        if k == self then
          table.remove(self.parent.kids, i)
        end
      end
      self.parent = nil
    end
    self.inview = false
  end
  local function add(self, c)
    assert(c.__ud, "child")
    c.parent = self
    self.kids[#self.kids + 1] = c
    local s = ud({})
    c.slot = s
    function s:SetPosition(p)
      self.x, self.y = p.X, p.Y
    end
    function s:SetSize(p)
      self.w, self.h = p.X, p.Y
    end
    function s:SetAutoSize() end
    function s:SetPadding() end
    function s:SetHorizontalAlignment(h)
      self.ha = h
    end
    function s:SetVerticalAlignment() end
    return s
  end
  if n == "CanvasPanel" then
    w.AddChildToCanvas = add
  elseif n == "VerticalBox" then
    w.AddChildToVerticalBox = add
  elseif n == "ScrollBox" then
    w.AddChild = add
    w.off = 0
    w.ScrollToStart = function(s)
      s.off = 0
    end
    w.GetScrollOffset = function(s)
      return s.off
    end
    w.SetScrollOffset = function(s, v)
      s.off = v
    end
  elseif n == "Button" or n == "SizeBox" or n == "Border" then
    w.SetContent = function(s, c)
      assert(#s.kids == 0, "second content")
      return add(s, c)
    end
  end
  if n == "SizeBox" then
    w.SetWidthOverride = function(s, v)
      s.w = v
    end
    w.SetHeightOverride = function(s, v)
      s.h = v
    end
  end
  if n == "Border" then
    w.SetPadding = function() end
  end
  if n == "ScrollBox" then
    w.wheel = 0
    w.SetConsumeMouseWheel = function(s, v)
      s.wheel = v
    end
    w.SetClipping = function() end
    w.WidgetBarStyle = {
      NormalThumbImage = { OutlineSettings = {} },
      HoveredThumbImage = { OutlineSettings = {} },
      DraggedThumbImage = { OutlineSettings = {} },
    }
    w.SetScrollbarThickness = function(_, t)
      assert(t.X and t.Y)
    end
  end
  if n == "Button" then
    w.IsPressed = function(s)
      return PRESSED == s
    end
    w.fns = {}
    w.OnClicked = {
      Add = function(_, o, f)
        w.fns[#w.fns + 1] = { o, f }
      end,
    }
    w.SetToolTipText = function() end
  end
  if n == "TextBlock" then
    w.SetText = function(s, t)
      assert(rt(t) == "table" and t.ft, "FText needed")
      s.str = t.ft
    end
    w.SetColorAndOpacity = function(s, c)
      s.col = c.SpecifiedColor
    end
    w.SetJustification = function(s)
      s.just = 1
    end
    w.SetTextOverflowPolicy = function() end
    w.SetClipping = function() end
    w.SetAutoWrapText = function(s)
      s.wrap = true
    end
  end
  if n == "Image" then
    w.SetBrushFromTexture = function(s, t)
      s.tex = t.file
    end
    w.SetColorAndOpacity = function(s, c)
      assert(c.R)
      s.col = c
    end
  end
  w.GetChildrenCount = function(s)
    return #s.kids
  end
  w.GetChildAt = function(s, i)
    return s.kids[i + 1]
  end
  w.SetRenderTranslation = function(s, v)
    s.tr = v.X
  end
  w.SetRenderTransformPivot = function() end
  w.SetRenderScale = function() end
  return w
end

function press(w)
  local f = w.fns
  for _, x in ipairs(f) do
    x[1][x[2]](x[1])
  end
end

---------------------------------------------------------------- the gems and minerals of the player

GEMS, MIN = {}, {}
for l in io.lines(FIXTURES .. "gems.txt") do
  local a = {}
  for x in (l .. "|"):gmatch("(.-)|") do
    a[#a + 1] = x
  end
  if a[1] == "gem" then
    local n = #GEMS + 1
    local d = { MineralRowName = a[3], NetWeight = a[5], MineralQuality = a[4] }
    GEMS[n] = {
      full = a[2],
      row = a[3],
      GUID_44_CF0465C64EEA089B43C7A499DA43F817 = { A = n, B = -1, C = 7, D = n * 3 },
      Details_16_08FF735E42DE547762A391ADC75E158A = {
        ForEach = function(_, f)
          for k, v in pairs(d) do
            f(get(k), get(v))
          end
        end,
      },
    }
  elseif a[1] == "mineral" then
    local r, g, b = a[3]:match("rgb (%S+) (%S+) (%S+)")
    MIN[a[2]] = { tonumber(r), tonumber(g), tonumber(b) }
  end
end

SIMPLE = {
  LeadenKingsTear = "Lead King's Tear",
  PigeonBloodRuby = "Pigeon’s Blood Ruby",
  RedReturnscape = "Red Nostalgite",
  BlueBenitoite = "Benitoite",
  DreamOfGold = "Gold's Dream",
  EpochCorundum = "Pre-Epoch Corundum",
  ThirdCityGilt = "Third City Gilt",
  MendingStone = "Mending Stone",
  Firmamentspar = "Firmament Crystal",
  Boltglass = "Lightning Crystal",
  Savorbane = "Lenten Stone",
  Starhollow = "Starhollow Crystal",
}
for k in pairs(MIN) do
  SIMPLE[k] = SIMPLE[k] or k:gsub("(%l)(%u)", "%1 %2")
end

---------------------------------------------------------------- the bench, with its gem list and the parts beside it

local ZERO = { A = 0, B = 0, C = 0, D = 0 }
bench = cls(widget("x"), "WBP_JewelryMaking_C")
left = widget("VerticalBox")
ec = widget("CanvasPanel")
list = widget("ListView")
ec:AddChildToCanvas(left)
left:AddChildToVerticalBox(list)
info = widget("Overlay")
render = widget("Image")
render.parent = info
info.parent = ec
sortc = widget("SizeBox")
phan = widget("SizeBox")
phan.vis = 1
bench.GemSortControls_0 = sortc
bench.SizeBox_CompPhantom = phan
bench.SortedItemArray = GEMS
bench.ListView_Gems_0 = list
bench.GemPreviewRender_0 = render
bench.DockedGemGuids = { GEMS[34].GUID_44_CF0465C64EEA089B43C7A499DA43F817 }
bench.SelectedGemGuid = ZERO

local function entries()
  ENT = {}
  for i = 1, #bench.SortedItemArray do
    ENT[i] = ud({ Index = i - 1, Comp = null })
  end
  local rows = {}
  for i = 1, 7 do
    rows[i] = cls(
      ud({ Index = i + 2, ["Item Data"] = bench.SortedItemArray[i + 3], ["DA Variant"] = null, DA_Comp = null }),
      "WBP_JewelryCompitem_C"
    )
  end
  list.EntryWidgetPool = { ActiveWidgets = rows }
end

entries()
ENTRIES = entries
list.GetItemAt = function(_, i)
  return ENT[i + 1] or null
end

for _, f in ipairs({ "OnCompItemClick_Event", "OnHover_Event", "OnUnhover_Event" }) do
  bench[f] = function(_, c, i, v, it)
    assert(c == null and v == null)
    assert(bench.SortedItemArray[i + 1] == it)
    calls[#calls + 1] = f:sub(1, 8) .. " " .. it.full
    if f:find("Click") and GIVE then
      pawn.CurrentJewelryCompPhantom = GIVE
      GIVE = nil
    end
  end
end

pawn = cls(ud({ WBP_JewelryMaking = bench, CurrentJewelryCompPhantom = null }), "BP_AdornmentWorkbench_C")
pc = ud({ Pawn = pawn })

---------------------------------------------------------------- UE4SS's way to the game's objects

function FindFirstOf(c)
  if c == "BP_FacetStoneSaveActor_C" then
    return shapes
  end
  return pc
end

function FindAllOf(c)
  if c == "BPPDA_Item_FacetMethod_C" then
    return CUTS
  end
  if c == "BP_FacetStoneSaveActor_C" then
    shapes.GetFullName = function()
      return "S_1"
    end
    return { shapes }
  end
  if c == "BP_CharacterSubsystem_C" then
    return { ud({
      GetFullName = function()
        return "X Default__Y"
      end,
    }), SUB }
  end
  assert(c == "GameViewportSubsystem")
  return {
    ud({
      GetFullName = function()
        return "X Default__Y"
      end,
      GetWidgetSlot = function()
        return { ZOrder = 0 }
      end,
    }),
    ud({
      GetFullName = function()
        return "X Y_1"
      end,
      GetWidgetSlot = function(_, w)
        assert(w == win)
        return { ZOrder = 7 }
      end,
    }),
  }
end

function FName(s)
  return s
end

function FText(s)
  assert(rt(s) == "string")
  return { ft = s }
end

function StaticConstructObject(c, o)
  if c.cn == "Session" then
    local real
    return setmetatable({
      __ud = true,
      IsValid = function()
        return true
      end,
    }, {
      __index = function(_, k)
        if k == "OriginalItem" then
          return real
        end
      end,
      __newindex = function(_, k, v)
        assert(k == "OriginalItem")
        real = copyItem(v)
      end,
    })
  end
  assert(o and o.__ud and o:IsValid(), "outer")
  return widget(c.cn)
end

VIEW = { X = 3838, Y = 2158 }
local guidN = 5000

function StaticFindObject(p)
  if p:find("KismetGuid") then
    return ud({
      NewGuid = function()
        guidN = guidN + 1
        return { A = guidN, B = 2, C = -3, D = 4 }
      end,
    })
  end
  if p:find("DT_Mineral") then
    return ud({
      FindRow = function(_, r)
        assert(type(r) == "string")
        local c = MIN[r]
        if not c then
          return nil
        end
        return { Color = { R = c[1], G = c[2], B = c[3] }, MineralName = S(SIMPLE[r] or r), MaterialIndex = 0, of = r }
      end,
    })
  end
  if p:find("KismetProceduralMeshLibrary") then
    return ud({
      GetSectionFromStaticMesh = function(_, mesh, lod, section, corners, triangles, normals, uvs, tangents)
        assert(mesh:IsValid() and lod == 0 and section == 0 and normals and uvs and tangents)
        for i, c in ipairs(mesh.corners) do
          corners[i] = {
            get = function()
              return { X = c[1], Y = c[2], Z = c[3] }
            end,
          }
        end
        for i, t in ipairs(mesh.triangles) do
          triangles[i] = {
            get = function()
              return t
            end,
          }
        end
      end,
    })
  end
  if p:find("EditSession") then
    return ud({ cn = "Session" })
  end
  if p == "/Engine/Transient" then
    return ud({})
  end
  if p:find("Identity") then
    return ud({
      IsImitationGem = function(_, d)
        return d.kv.JewelryImitation == "1"
      end,
      MakeNamedImitationGemDetails = function(_, d, a, b)
        assert(a.ft and b.ft)
        FELLBACK = b.ft
        return {
          [get("JewelryImitation")] = get("1"),
          [get("NetWeight")] = get(d.kv.NetWeight),
          [get("JewelryImitationCutName")] = get(b.ft),
        }
      end,
    })
  end
  if p:find("Default__WidgetBlueprintLibrary") then
    return ud({
      Create = function()
        local h = widget("Host")
        h.WidgetTree = ud({})
        h.AddToViewport = function(s, z)
          ORDER = z
          s.inview = true
          HOSTS[#HOSTS + 1] = s
          HOST = s
        end
        h.IsInViewport = function(s)
          return s.inview == true
        end
        return h
      end,
    })
  end
  if p:find("WidgetLayout") then
    return ud({
      GetViewportSize = function()
        return VIEW
      end,
      GetViewportScale = function()
        return VIEW.Y / 1080
      end,
      GetMousePositionOnViewport = function()
        return { X = MOUSE, Y = 500 }
      end,
    })
  end
  if p:find("Kismet") then
    return ud({
      ImportFileAsTexture2D = function(_, _, f)
        local h = io.open(f, "rb")
        if not h then
          return null
        end
        h:close()
        return ud({ file = f })
      end,
    })
  end
  if p:find("FunctionLibraryGCMC") then
    return ud({
      GetNameFromItemData = function(_, i, _, r)
        r.Name = S(i.full)
      end,
      GetSimpleGemNameFromItemData = function(_, i, _, r)
        r.Name = S(SIMPLE[i.row])
      end,
      GetIndexFromMaterialName = function(_, n, _, r)
        r["Material Index"] = n
      end,
      GetMineralMaterialByIndex = function(_, i, _, a, m)
        local c = MIN[i]
        m.MineralName = S(SIMPLE[i] or i)
        m.Color = { R = c[1], G = c[2], B = c[3] }
      end,
      GetMineralQualityColor = function(...)
        return ({
          { R = 0.2, G = 0.2, B = 0.2 },
          { R = 0, G = 1, B = 0.2 },
          { R = 0, G = 0.35, B = 1 },
          { R = 0.45, G = 0, B = 1 },
          {
            R = 1,
            G = 1,
            B = 0,
          },
          {
            R = 1,
            G = 0.02,
            B = 0,
          },
        })[select(2, ...)]
      end,
    })
  end
  local c = p:match("^/Script/UMG%.(%a+)$")
  return ud({ cn = c })
end

---------------------------------------------------------------- time, and what runs in each frame

local mh, loops = {}, {}

function RegisterLoadMapPreHook(f)
  mh[#mh + 1] = f
end

function MAPHOOK()
  for _, f in ipairs(mh) do
    f()
  end
end

function LoopInGameThreadWithDelay(_, f)
  loops[#loops + 1] = f
end

local function loop()
  for _, f in ipairs(loops) do
    f()
  end
end

local T = 0
os.clock = function()
  return T
end

function run(n)
  for i = 1, n or 1 do
    T = T + 1 / 60
    loop()
  end
end

---------------------------------------------------------------- item data that can be copied and changed

local D = "Details_16_08FF735E42DE547762A391ADC75E158A"
local I = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"

function str(s)
  return S(s)
end

function tmap(kv)
  local m = ud({ kv = kv or {} })
  function m:ForEach(f)
    for k, v in pairs(self.kv) do
      f(get(k), get(v))
    end
  end
  function m:Add(k, v)
    assert(type(k) == "string" and type(v) == "string")
    self.kv[k] = v
  end
  function m:Empty()
    self.kv = {}
  end
  return m
end

function copyItem(g)
  local o = { full = g.full, row = g.row, D_ = 1 }
  o[D] = tmap()
  for k, v in pairs(g[D].kv) do
    o[D].kv[k] = v
  end
  o[I] = { A = g[I].A, B = g[I].B, C = g[I].C, D = g[I].D }
  o["Price_41_F5E48C544D681677211CA3975B2E0158"] = g["Price_41_F5E48C544D681677211CA3975B2E0158"]
  local mods = ud({ n = 3 })
  mods.Empty = function(s)
    s.n = 0
  end
  o["Modifiers_49_3134AC55490079CA4C4E66A24A83A787"] = mods
  return o
end

for i, g in ipairs(GEMS) do
  local kv = { ActivationEffectId = "x" .. i, GemPower = "9" }
  g[D]:ForEach(function(k, v)
    kv[k:get():ToString()] = v:get():ToString()
  end)
  g[D] = tmap(kv)
  g["Price_41_F5E48C544D681677211CA3975B2E0158"] = 1000 * i
  g["Modifiers_49_3134AC55490079CA4C4E66A24A83A787"] = ud({ n = 3 })
end

local function key(g)
  return g.A .. "," .. g.B .. "," .. g.C .. "," .. g.D
end

---------------------------------------------------------------- the shapes of the gems, and their cuts

MESH = {}

local function copyMesh(m)
  local o = { DA_Item = m.DA_Item, Vertices = {}, MineralMaterial = {}, MineralRowName = m.MineralRowName }
  for i, v in ipairs(m.Vertices) do
    o.Vertices[i] = { X = v.X, Y = v.Y, Z = v.Z }
  end
  for k, v in pairs(m.MineralMaterial) do
    o.MineralMaterial[k] = v
  end
  return setmetatable({}, {
    __index = o,
    __len = function()
      return 1
    end,
    __newindex = function(_, k, v)
      if k == "MineralMaterial" then
        local c = {}
        for a, b in pairs(v) do
          c[a] = b
        end
        o[k] = c
      else
        o[k] = v
      end
    end,
  })
end

for i, g in ipairs(GEMS) do
  local w = tonumber(g[D].kv.NetWeight)
  local v = {}
  for q = 1, 40 do
    v[q] = { X = q * w ^ (1 / 3), Y = -q * w ^ (1 / 3), Z = w ^ (1 / 3) }
  end
  if i ~= 7 then
    MESH[key(g[I])] = copyMesh({
      Vertices = v,
      MineralMaterial = { of = g.row, MaterialIndex = i, MineralName = S(g.row) },
      MineralRowName = g.row,
    })
  end
end

local mm = ud({
  Contains = function(_, g)
    return MESH[key(g)] ~= nil
  end,
  Find = function(_, g)
    local m = assert(MESH[key(g)], "Map key not found.")
    return {
      get = function()
        return m
      end,
    }
  end,
})
shapes = ud({
  GemMeshDatas = mm,
  SaveMeshData = function(_, g, m)
    SAVED = (SAVED or 0) + 1
    MESH[key(g)] = copyMesh(m)
  end,
  RemoveMeshData = function(_, g)
    assert(MESH[key(g)], "nothing to remove")
    REMOVED = (REMOVED or 0) + 1
    MESH[key(g)] = nil
  end,
})
CUTKEY = {
  ["Round Brilliant"] = "RoundBrilliant",
  ["Double-sided Round Brilliant"] = "DoubleCrown_RoundBrilliant",
  ["Double-ring"] = "Portuguese2Bands",
  ["Round Rose"] = "Rose_Round_Pavilion",
  ["Oval"] = "Oval",
  ["Oval Rose"] = "Rose_Oval_Pavilion",
  ["Pear"] = "Pear",
  ["Drop Briolette"] = "Briolette_Drop",
  ["Marquise"] = "Marquise",
  ["Double Marquise"] = "DoubleCrown_Marquise",
  ["Trillion Brilliant"] = "Trillion",
  ["Double-sided Trillion Brilliant"] = "DoubleCrown_Trillion",
  ["Asscher"] = "Asscher",
  ["Emerald III"] = "Emerald",
  ["Radiant"] = "Radiant",
  ["Cushion Brilliant"] = "CushionBrilliant",
  ["Peruzzi"] = "Peruzzi",
  ["Princess"] = "Princess",
  ["Hexagonal Step"] = "Hexagon_Step_Shallow",
  ["Heart"] = "Heart",
  ["Arrowhead"] = "Arrowhead",
  ["Mosaic"] = "Mosaic",
  ["Four-Leaf Clover"] = "Clover",
  ["Five-Pointed Star"] = "FivePointStar",
  ["Eight-Pointed Star"] = "Sunburst",
}
ZH = { RoundBrilliant = "圆形明亮式切割法", Princess = "公主方切割法", Marquise = "马眼形切割法" }

function method(full)
  local best
  for n, k in pairs(CUTKEY) do
    local s = " " .. n:gsub(" III$", "") .. " Cut"
    if full:find(s, 1, true) and (not best or #n > #best[1]) then
      best = { n, k }
    end
  end
  local n, k
  if best then
    n, k = best[1], best[2]
  else
    k = full:match("(%S+) Cut") or "Odd"
    n = full:match("Musgravite (.+) Cut") or k
  end
  local t = (LANG == "zh") and (ZH[k] or ("切" .. k))
    or (n:find(" III$") and n:gsub(" III$", " Cut III") or n .. " Cut")
  return ud({
    GetFName = function()
      return S("FacetMethod_" .. k)
    end,
    Name = S(t),
  })
end

function methods()
  for i, g in ipairs(GEMS) do
    local m = MESH[key(g["GUID_44_CF0465C64EEA089B43C7A499DA43F817"])]
    if m and not m.DA_Item then
      m.DA_Item = method(g.full)
    end
  end
end

methods()

---------------------------------------------------------------- the inventory

local BAG = "ItemDatas_3_28F8F1D544E3D5116DBFFAA42FE6A953"
INV = {}
for i, g in ipairs(GEMS) do
  INV[i] = g
end

SUB = ud({
  GetFullName = function()
    return "X Y_1"
  end,
  Items = ud({
    ForEach = function(_, f)
      for k, v in pairs({ [1] = {}, [3] = INV }) do
        if
          f({
            get = function()
              return k
            end,
          }, {
            get = function()
              return { [BAG] = v }
            end,
          })
        then
          break
        end
      end
    end,
  }),
  PutItemExact = function(_, it, a, b, out)
    assert(a == false and b == false)
    out.Succeed = true
    if REFUSE or it[D].kv.JewelryImitation then
      return
    end
    INV[#INV + 1] = copyItem(it)
  end,
  TryTakeItemByGuid = function(_, g, ty, ref, out, out2)
    assert(ty == 3 and type(out) == "table" and type(out2) == "table")
    for i, x in ipairs(INV) do
      if key(x[I]) == key(g) then
        table.remove(INV, i)
        out2.Succeed = true
        return x
      end
    end
  end,
})

---------------------------------------------------------------- what the mods write down and share

CUTS = nil -- the game's own list of cuts, see game_cuts() in helpers.lua
LOG = {}

function print(s)
  LOG[#LOG + 1] = s
  io.write(s)
end

SHARED = {}
ModRef = {
  SetSharedVariable = function(_, k, v)
    SHARED[k] = v
  end,
  GetSharedVariable = function(_, k)
    return SHARED[k]
  end,
}

function beat()
  SHARED["MeleeStones.alive"] = os.clock()
end

-- The mods must not use names that nothing defines, nor make global ones: with WorkshopLoader all mods share one Lua
-- state.
do
  local function from_mod()
    return debug.getinfo(3, "S").source:find("/Scripts/", 1, true)
  end
  setmetatable(_G, {
    __index = function(_, k)
      if from_mod() then
        error("undefined name: " .. tostring(k), 2)
      end
    end,
    __newindex = function(t, k, v)
      if from_mod() then
        error("global name: " .. tostring(k), 2)
      end
      rawset(t, k, v)
    end,
  })
end
