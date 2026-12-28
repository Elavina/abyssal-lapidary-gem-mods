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
  local LIFE = 1.5 -- seconds: a mod that has not said it is alive for this long is gone
  local DEEPEST = 40 -- no part of the screen lies in more others than this
  local TAG = "[" .. MOD .. "] "

  ---------------------------------------------------------------- log and safe calls

  local reported = {}
  local function log(s)
    print(TAG .. tostring(s) .. "\n")
  end
  local function once(s)
    s = tostring(s)
    if not reported[s] then
      reported[s] = true
      log(s)
    end
  end
  -- Calling a method on an object that the game has destroyed crashes the game, and pcall does not help. So this comes before every call.
  local function alive(o)
    return type(o) == "userdata" and o:IsValid()
  end
  local function find(path)
    local o = StaticFindObject(path)
    if alive(o) then
      return o
    end
    error("not loaded: " .. path, 0)
  end
  local function try(what, fn, ...)
    local ok, v = pcall(fn, ...)
    if ok then
      return v
    end
    once(what .. ": " .. tostring(v))
  end
  local function className(o)
    return o:GetClass():GetFName():ToString()
  end

  ---------------------------------------------------------------- shared variables of UE4SS

  -- what other mods can see of this one, and this one of them; "alive" is the time of the last sign of life
  local function tell(name, v)
    pcall(function()
      ModRef:SetSharedVariable(name, v)
    end)
  end
  local function ask(name)
    local ok, v = pcall(function()
      return ModRef:GetSharedVariable(name)
    end)
    return ok and v or nil
  end
  local function present(mod)
    local t = ask(mod .. ".alive")
    return type(t) == "number" and math.abs(os.clock() - t) < LIFE
  end
  -- Only one copy runs: should the player have it twice (say from the Workshop and by hand), the last one started does the work.
  -- Returns a function that says whether this copy is that one.
  local function onlyCopy()
    local COPY = tostring({}) .. os.clock()
    tell(MOD .. ".copy", COPY)
    return function()
      return ask(MOD .. ".copy") == COPY
    end
  end

  ---------------------------------------------------------------- gems

  local function guidText(g)
    return string.format("%08X%08X%08X%08X", g.A & 0xffffffff, g.B & 0xffffffff, g.C & 0xffffffff, g.D & 0xffffffff)
  end
  local function gemId(item)
    return guidText(item[ITEM_ID])
  end

  local function srgb(c)
    c = math.max(0, math.min(1, c))
    return c <= 0.0031308 and c * 12.92 or 1.055 * c ^ (1 / 2.4) - 0.055
  end
  -- the families of colours by their hue in degrees, each up to this one
  local HUES = {
    { 10, "Red" },
    { 38, "Orange" },
    { 66, "Yellow" },
    { 158, "Green" },
    { 190, "Teal" },
    { 245, "Blue" },
    { 312, "Purple" },
    { 345, "Pink" },
    { math.huge, "Red" },
  }
  local BROWN_FROM, BROWN_TO = 15, 50
  local WHITE_BELOW, BROWN_BELOW, PINK_BELOW = 0.13, 0.35, 0.5 -- saturation: paler ones are white; in the hues of brown, brown; in those of red, pink
  local LIGHT_BLUE = 0.35 -- a blue with more green than this
  local function family(c)
    local r, g, b = srgb(c[1]), srgb(c[2]), srgb(c[3])
    local hi, lo = math.max(r, g, b), math.min(r, g, b)
    local d, h = hi - lo, 0
    local s = hi > 0 and d / hi or 0
    if d > 0 then
      if hi == r then
        h = (g - b) / d % 6
      elseif hi == g then
        h = (b - r) / d + 2
      else
        h = (r - g) / d + 4
      end
      h = h * 60
    end
    if s < WHITE_BELOW then
      return "White", h
    end
    if h >= BROWN_FROM and h < BROWN_TO and s < BROWN_BELOW then
      return "Brown", h
    end
    local name
    for _, f in ipairs(HUES) do
      if h < f[1] then
        name = f[2]
        break
      end
    end
    if name == "Red" and s < PINK_BELOW then
      name = "Pink"
    elseif name == "Blue" and c[2] > LIGHT_BLUE then
      name = "Light blue"
    end
    return name, h
  end

  ---------------------------------------------------------------- where the player is, and what is there

  local function findBench(pc)
    if not alive(pc) then
      return
    end
    local pawn = pc.Pawn
    if not alive(pawn) or className(pawn) ~= BENCH then
      return
    end
    local bench = pawn.WBP_JewelryMaking
    if alive(bench) and bench:IsVisible() then
      return bench, pawn
    end
  end
  local function findShapes() -- the actor that keeps the shapes of all gems, or nil
    local o = FindFirstOf("BP_FacetStoneSaveActor_C")
    if alive(o) then
      return o
    end
  end
  -- Is this really on the screen: the part itself and everything it lies in. veiled(w): may this one be see-through all the same?
  local function onScreen(part, veiled)
    local w = part
    for _ = 1, DEEPEST do
      if not w:IsVisible() or w ~= part and w:GetRenderOpacity() < 0.05 and not veiled(w) then
        return false
      end
      local up = w:GetParent()
      if not alive(up) then
        return true
      end
      if className(up) == "WidgetSwitcher" then -- only one of its pages is shown
        local page = up:GetActiveWidget()
        if not alive(page) or page:GetAddress() ~= w:GetAddress() then
          return false
        end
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
    signs.picture = alive(picture) and picture:IsVisible() and picture:GetRenderOpacity() > 0.01
    return signs
  end

  return {
    ITEM_ID = ITEM_ID,
    DETAILS = DETAILS,
    PRICE = PRICE,
    GEMS = GEMS,
    LIB = LIB,
    DEEPEST = DEEPEST,
    log = log,
    once = once,
    alive = alive,
    find = find,
    try = try,
    className = className,
    tell = tell,
    ask = ask,
    present = present,
    onlyCopy = onlyCopy,
    guidText = guidText,
    gemId = gemId,
    family = family,
    findBench = findBench,
    findShapes = findShapes,
    onScreen = onScreen,
    heldSigns = heldSigns,
  }
end
