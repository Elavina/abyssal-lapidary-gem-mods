-- What GemGrid and MeleeStones both need of the game: names, lookups, safe calls, the log, and the variables they share.
-- This file is the same in both mods. Loaded with dofile, it returns a function that takes the name of the mod.
return function(MOD)
  -- names in the game's files, which are the same in every language
  local ITEM_ID = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"
  local DETAILS = "Details_16_08FF735E42DE547762A391ADC75E158A"
  local PRICE = "Price_41_F5E48C544D681677211CA3975B2E0158"
  local GEMS = 3 -- the game's number for faceted gems in the inventory
  local LIB = "/Game/AGCMC/Misc/FunctionLibraryGCMC.Default__FunctionLibraryGCMC_C"
  local BENCH = "BP_AdornmentWorkbench_C" -- what the player controls at the Jewellery Bench
  local TAG = "[" .. MOD .. "] "

  ---------------------------------------------------------------- log and safe calls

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

  ---------------------------------------------------------------- shared variables of UE4SS

  -- what other mods can see of this one, and this one of them; "alive" is the time of the last sign of life
  local function tell(name, v) pcall(function() ModRef:SetSharedVariable(name, v) end) end
  local function ask(name) local ok, v = pcall(function() return ModRef:GetSharedVariable(name) end); return ok and v or nil end
  local function present(mod) local t = ask(mod .. ".alive"); return type(t) == "number" and math.abs(os.clock() - t) < 1.5 end
  -- Only one copy runs: should the player have it twice (say from the Workshop and by hand), the last one started does the work.
  -- Returns a function that says whether this copy is that one.
  local function onlyCopy()
    local COPY = tostring({}) .. os.clock()
    tell(MOD .. ".copy", COPY)
    return function() return ask(MOD .. ".copy") == COPY end
  end

  ---------------------------------------------------------------- gems

  local function guidText(g) return string.format("%08X%08X%08X%08X", g.A & 0xffffffff, g.B & 0xffffffff, g.C & 0xffffffff, g.D & 0xffffffff) end
  local function gemId(item) return guidText(item[ITEM_ID]) end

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

  ---------------------------------------------------------------- where the player is, and what is there

  local function findBench(pc)
    if not alive(pc) then return end
    local pawn = pc.Pawn
    if not alive(pawn) or className(pawn) ~= BENCH then return end
    local bench = pawn.WBP_JewelryMaking
    if alive(bench) and bench:IsVisible() then return bench, pawn end
  end
  local function findShapes() -- the actor that keeps the shapes of all gems, or nil
    local o = FindFirstOf("BP_FacetStoneSaveActor_C")
    if alive(o) then return o end
  end
  -- Is this really on the screen: the part itself and everything it lies in. veiled(w): may this one be see-through all the same?
  local function onScreen(part, veiled)
    local w = part
    for _ = 1, 40 do
      if not w:IsVisible() or w ~= part and w:GetRenderOpacity() < .05 and not veiled(w) then return false end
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
  -- Signs of something in the player's hand: the piece that follows the mouse, and a picture of it while it is not over the jewellery.
  local function heldSigns(bench, pawn)
    local signs, picture = {}, bench.SizeBox_CompPhantom
    local piece = alive(pawn) and pawn.CurrentJewelryCompPhantom
    signs.piece = alive(piece) and not piece:IsActorBeingDestroyed()
    signs.picture = alive(picture) and picture:IsVisible() and picture:GetRenderOpacity() > .01
    return signs
  end

  return {
    ITEM_ID = ITEM_ID, DETAILS = DETAILS, PRICE = PRICE, GEMS = GEMS, LIB = LIB,
    log = log, once = once, alive = alive, find = find, try = try, className = className,
    tell = tell, ask = ask, present = present, onlyCopy = onlyCopy,
    guidText = guidText, gemId = gemId, family = family,
    findBench = findBench, findShapes = findShapes, onScreen = onScreen, heldSigns = heldSigns,
  }
end
