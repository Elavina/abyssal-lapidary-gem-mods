-- What GemGrid and MeleeStones both need of the game: names, lookups, safe calls, the log, and the variables they
-- share. This file is the same in both mods. Loaded with dofile, it returns a function that takes the name of the mod.
return function(MOD)
  local M = {}

  -- names in the game's files, which are the same in every language
  M.ITEM_ID = "GUID_44_CF0465C64EEA089B43C7A499DA43F817"
  M.DETAILS = "Details_16_08FF735E42DE547762A391ADC75E158A"
  M.PRICE = "Price_41_F5E48C544D681677211CA3975B2E0158"
  M.GEMS = 3 -- the game's number for faceted gems in the inventory
  M.LIB = "/Game/AGCMC/Misc/FunctionLibraryGCMC.Default__FunctionLibraryGCMC_C"
  local BENCH = "BP_AdornmentWorkbench_C" -- what the player controls at the Jewellery Bench

  M.DEEPEST = 40 -- no part of the screen lies in more others than this
  local LIFE = 1.5 -- seconds: a mod that has not said it is alive for this long is gone

  ---------------------------------------------------------------- log and safe calls

  function M.log(message)
    print("[" .. MOD .. "] " .. tostring(message) .. "\n")
  end

  local reported = {}
  function M.once(message)
    message = tostring(message)
    if not reported[message] then
      reported[message] = true
      M.log(message)
    end
  end

  -- Calling a method on an object that the game has destroyed crashes the game, and pcall does not help. So this comes
  -- before every call.
  function M.alive(object)
    return type(object) == "userdata" and object:IsValid()
  end

  function M.find(path)
    local object = StaticFindObject(path)
    if not M.alive(object) then
      error("not loaded: " .. path, 0)
    end
    return object
  end

  -- Returns what fn returns, or writes the error to the log, each only once, and returns nothing.
  function M.try(what, fn, ...)
    local ok, result = pcall(fn, ...)
    if ok then
      return result
    end
    M.once(what .. ": " .. tostring(result))
  end

  function M.className(object)
    return object:GetClass():GetFName():ToString()
  end

  ---------------------------------------------------------------- shared variables of UE4SS

  -- what other mods can see of this one, and this one of them; "alive" is the time of the last sign of life
  function M.tell(name, value)
    pcall(function()
      ModRef:SetSharedVariable(name, value)
    end)
  end

  function M.ask(name)
    local ok, value = pcall(function()
      return ModRef:GetSharedVariable(name)
    end)
    return ok and value or nil
  end

  function M.present(mod)
    local lastSign = M.ask(mod .. ".alive")
    return type(lastSign) == "number" and math.abs(os.clock() - lastSign) < LIFE
  end

  -- Only one copy runs: should the player have it twice (say from the Workshop and by hand), the last one started does
  -- the work. Returns a function that says whether this copy is that one.
  function M.onlyCopy()
    local thisCopy = tostring({}) .. os.clock()
    M.tell(MOD .. ".copy", thisCopy)
    return function()
      return M.ask(MOD .. ".copy") == thisCopy
    end
  end

  ---------------------------------------------------------------- gems

  function M.guidText(guid)
    local a, b, c, d = guid.A, guid.B, guid.C, guid.D
    return string.format("%08X%08X%08X%08X", a & 0xffffffff, b & 0xffffffff, c & 0xffffffff, d & 0xffffffff)
  end

  -- the number of a gem as text, which also serves as a key
  function M.gemId(item)
    return M.guidText(item[M.ITEM_ID])
  end

  ---------------------------------------------------------------- the families of colours

  -- by their hue in degrees, each up to this one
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
  local WHITE_BELOW = 0.13 -- saturation: paler ones are white
  local PINK_BELOW = 0.5 -- saturation: paler reds are pink
  local BROWN_BELOW = 0.35 -- saturation: paler ones are brown, in these hues
  local BROWN_FROM, BROWN_TO = 15, 50
  local LIGHT_BLUE = 0.35 -- a blue with more green than this

  -- from the engine's linear colours to those of the screen
  local function srgb(value)
    value = math.max(0, math.min(1, value))
    if value <= 0.0031308 then
      return value * 12.92
    end
    return 1.055 * value ^ (1 / 2.4) - 0.055
  end

  local function hueAndSaturation(r, g, b)
    local high, low = math.max(r, g, b), math.min(r, g, b)
    local range = high - low
    if range <= 0 then
      return 0, 0
    end
    local hue
    if high == r then
      hue = (g - b) / range % 6
    elseif high == g then
      hue = (b - r) / range + 2
    else
      hue = (r - g) / range + 4
    end
    return hue * 60, range / high
  end

  -- Takes a linear colour { r, g, b } and returns the name of its family, and its hue.
  function M.family(color)
    local hue, saturation = hueAndSaturation(srgb(color[1]), srgb(color[2]), srgb(color[3]))
    if saturation < WHITE_BELOW then
      return "White", hue
    end
    if hue >= BROWN_FROM and hue < BROWN_TO and saturation < BROWN_BELOW then
      return "Brown", hue
    end
    local name
    for _, family in ipairs(HUES) do
      if hue < family[1] then
        name = family[2]
        break
      end
    end
    if name == "Red" and saturation < PINK_BELOW then
      name = "Pink"
    elseif name == "Blue" and color[2] > LIGHT_BLUE then
      name = "Light blue"
    end
    return name, hue
  end

  ---------------------------------------------------------------- where the player is, and what is there

  function M.findBench(pc)
    if not M.alive(pc) then
      return
    end
    local pawn = pc.Pawn
    if not M.alive(pawn) or M.className(pawn) ~= BENCH then
      return
    end
    local bench = pawn.WBP_JewelryMaking
    if M.alive(bench) and bench:IsVisible() then
      return bench, pawn
    end
  end

  -- the actor that keeps the shapes of all gems, or nil
  function M.findShapes()
    local keeper = FindFirstOf("BP_FacetStoneSaveActor_C")
    if M.alive(keeper) then
      return keeper
    end
  end

  -- Is this really on the screen: the part itself and everything it lies in. veiled(w): may this one be see-through all
  -- the same?
  function M.onScreen(part, veiled)
    local w = part
    for _ = 1, M.DEEPEST do
      if not w:IsVisible() then
        return false
      end
      if w ~= part and w:GetRenderOpacity() < 0.05 and not veiled(w) then
        return false
      end
      local up = w:GetParent()
      if not M.alive(up) then
        return true
      end
      if M.className(up) == "WidgetSwitcher" then -- only one of its pages is shown
        local page = up:GetActiveWidget()
        if not M.alive(page) or page:GetAddress() ~= w:GetAddress() then
          return false
        end
      end
      w = up
    end
    return true
  end

  -- Signs of something in the player's hand: the piece that follows the mouse, and a picture of it while it is not over
  -- the jewellery.
  function M.heldSigns(bench, pawn)
    local signs = {}
    local picture = bench.SizeBox_CompPhantom
    local piece = M.alive(pawn) and pawn.CurrentJewelryCompPhantom
    signs.piece = M.alive(piece) and not piece:IsActorBeingDestroyed()
    signs.picture = M.alive(picture) and picture:IsVisible() and picture:GetRenderOpacity() > 0.01
    return signs
  end

  return M
end
