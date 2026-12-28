-- The widgets of the panels. This file is the same in GemGrid and MeleeStones.
-- Panel helpers (construct, paint, layer, click flags) are adapted from FacetPlanner, abyssal-lapidary-mods,
-- MIT License, Copyright (c) 2026 abyssal-lapidary-mods contributors. See LICENSE.txt.
--
-- Loaded with dofile, it returns a function that takes
--   game      what game.lua returned
--   PICTURES  the folder of the mod's pictures, for the engine
--   state     a function that returns the open panel, a table of the mod's own. It needs pc, and empty tables: buttons, pictures, seen,
--             said, tints
--   instead   optional: the name of the picture to show when this one cannot be read, or nil for an error
return function(game, PICTURES, state, instead)
  local alive, find = game.alive, game.find
  local FRAME = "/Game/AGCMC/UIMisc/WBPs/WBP_GCMCBorder.WBP_GCMCBorder_C"
  local FONTS = "/Game/AGCMC/UIMisc/Fonts/SourceHanSerifSC-"

  local function rgba(r, g, b, a)
    return { R = r, G = g, B = b, A = a or 1 }
  end
  -- the colours of both mods
  local WHITE, GOLD, MUTED = rgba(0.76, 0.62, 0.44), rgba(1, 0.86, 0.62), rgba(0.45, 0.37, 0.27) -- text: the game's cream, its brighter text, and small print
  local BRASS, BRONZE, RULE = rgba(0.27, 0.165, 0.092), rgba(0.42, 0.27, 0.16), rgba(0.12, 0.075, 0.043) -- lines: of buttons, of panels, between parts
  local DARK, CLEAR = rgba(0.002, 0.0015, 0.001, 0.93), rgba(0, 0, 0, 0) -- behind a panel, and nothing at all
  local TILE, GLOW, TILE_EDGE = rgba(0.006, 0.005, 0.004, 0.9), rgba(0.09, 0.08, 0.068, 0.9), rgba(0.05, 0.035, 0.022) -- buttons, also with the mouse on them
  local CHOSEN = rgba(1, 0.9, 0.75, 0.07) -- over what is chosen, with a line of GOLD

  local TILE_W, TILE_H, GAP = 92, 100, 5 -- a tile with a gem or a cut, and the room between two
  local LINE = 1.95 -- height of a line of text, by the size of its letters

  -- UMG's numbers
  local VISIBLE, COLLAPSED, NO_CLICKS, NO_CLICKS_SELF = 0, 1, 3, 4 -- ESlateVisibility
  local FILL = 0 -- EHorizontalAlignment, EVerticalAlignment
  local CENTER = 1 -- ETextJustify
  local ELLIPSIS = 1 -- ETextOverflowPolicy
  local NO_CLIPPING, CLIP = 0, 1 -- EWidgetClipping
  local ALWAYS = 1 -- EConsumeMouseWheel
  local ROUNDED_BOX = 4 -- ESlateBrushDrawType

  local function construct(class, outer)
    local o = StaticConstructObject(find("/Script/UMG." .. class), outer)
    if not alive(o) then
      error("could not create " .. class, 0)
    end
    return o
  end
  local function pad(n)
    return { Left = n, Top = n, Right = n, Bottom = n }
  end
  local function paint(brush, fill, line, width, radius)
    local r, o = radius or 0, brush.OutlineSettings
    brush.DrawAs = ROUNDED_BOX
    brush.TintColor = { SpecifiedColor = fill, ColorUseRule = 0 }
    o.RoundingType = 0
    o.CornerRadii = { X = r, Y = r, Z = r, W = r }
    o.Color = { SpecifiedColor = line or fill, ColorUseRule = 0 }
    o.Width = line and width or 0
  end
  local function box(outer, fill, line, width, radius)
    local b = construct("Border", outer)
    paint(b.Background, fill, line, width, radius)
    b:SetPadding(pad(0))
    b:SetVisibility(NO_CLICKS)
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
  local function text(outer, size, color, s)
    local tb = construct("TextBlock", outer)
    local weight = size <= 10 and "SemiBold" or "Medium" -- small letters are drawn thinner, which makes them look far apart
    local name = "SourceHanSerifSC-" .. weight .. "_Font"
    local font = StaticFindObject(FONTS .. weight .. "_Font." .. name)
    if alive(font) then
      tb.Font.FontObject = font
      tb.Font.TypefaceFontName = FName("None")
    end
    tb.Font.Size = size
    if size <= 10 then
      tb.Font.LetterSpacing = -12
    end
    tb:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
    tb:SetVisibility(NO_CLICKS)
    if s then
      tb:SetText(FText(s))
    end
    return tb
  end
  -- one line of text; what is too long for its place ends in "..."
  local function oneLine(tb)
    tb:SetTextOverflowPolicy(ELLIPSIS)
    tb:SetClipping(CLIP)
  end
  local function at(canvas, child, x, y, w, h)
    local slot = canvas:AddChildToCanvas(child)
    if not alive(slot) then
      error("could not place a part of the panel", 0)
    end
    slot:SetAutoSize(false)
    slot:SetPosition({ X = x, Y = y })
    slot:SetSize({ X = w, Y = h })
    return slot
  end
  local function fillWith(parent, child)
    local slot = parent:SetContent(child)
    if not alive(slot) then
      error("could not fill a part of the panel", 0)
    end
    slot:SetPadding(pad(0))
    slot:SetHorizontalAlignment(FILL)
    slot:SetVerticalAlignment(FILL)
  end

  -- an empty full screen layer: one of the game's small widgets with its contents swapped for a canvas
  local function layer(pc, order)
    local host = find("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(pc, find(FRAME), pc)
    if not alive(host) or not alive(host.WidgetTree) then
      error("could not create the layer", 0)
    end
    local canvas = construct("CanvasPanel", host.WidgetTree)
    host.WidgetTree.RootWidget = canvas
    canvas:SetVisibility(NO_CLICKS_SELF)
    host:SetVisibility(NO_CLICKS_SELF)
    host:AddToViewport(order)
    return host, canvas
  end
  -- the layer of the open panel, with two boxes that are never seen: one for the click flags, one for the pictures
  local function openLayer(order)
    local S = state()
    S.host, S.canvas = layer(S.pc, order)
    S.flags = construct("VerticalBox", S.canvas)
    S.flags:SetVisibility(COLLAPSED)
    S.canvas:AddChildToCanvas(S.flags)
    S.stock = construct("CanvasPanel", S.canvas)
    S.stock:SetVisibility(COLLAPSED)
    S.canvas:AddChildToCanvas(S.stock)
  end
  -- a page inside this button that keeps the mouse wheel from the bench: set to Always, the ScrollBox does so even with nothing to scroll
  local function wheelPage(back)
    local wheel = construct("ScrollBox", back)
    game.try("mouse wheel", function()
      wheel.WidgetStyle.VerticalScrolledContentPadding = pad(0) -- by default 1 at the bottom: enough to make the panel scroll
      wheel:SetClipping(NO_CLIPPING) -- the diamond stands out above the edge
      wheel:SetConsumeMouseWheel(ALWAYS)
    end)
    fillWith(back, wheel)
    local page = construct("CanvasPanel", wheel)
    wheel:AddChild(page)
    return page
  end
  -- how large a page of 1920 x 1080 is on this screen; also the size of the screen and the game's own scale
  local function pageScale(pc)
    local lib = find("/Script/UMG.Default__WidgetLayoutLibrary")
    local size, scale = lib:GetViewportSize(pc), lib:GetViewportScale(pc)
    local k = size.Y / scale / 1080
    if not (k > 0.3 and k < 4) then
      k = 1
    end
    return k, size, scale
  end
  -- puts a panel at this place of the page
  local function place(canvas, panel, x, y, k)
    local slot = canvas:AddChildToCanvas(panel)
    slot:SetAutoSize(true)
    slot:SetPosition({ X = x * k, Y = y * k })
    if math.abs(k - 1) > 0.02 then
      panel:SetRenderTransformPivot({ X = 0, Y = 0 })
      panel:SetRenderScale({ X = k, Y = k })
    end
  end

  local function show(w, on, how)
    local S = state()
    how = on and (how or NO_CLICKS) or COLLAPSED
    if S.seen[w] ~= how then
      S.seen[w] = how
      w:SetVisibility(how)
    end
  end
  local function say(tb, s)
    local S = state()
    if S.said[tb] ~= s then
      S.said[tb] = s
      tb:SetText(FText(s))
    end
  end
  local function tint(tb, c)
    local S = state()
    if S.tints[tb] ~= c then
      S.tints[tb] = c
      tb:SetColorAndOpacity({ SpecifiedColor = c, ColorUseRule = 0 })
    end
  end

  -- Every button throws a small empty widget of its own out of one box when it is clicked. One look at that box each frame is enough
  -- for all buttons, and no short click is missed.
  local function listen(b)
    local S = state()
    local flag = construct("SizeBox", S.flags)
    b.w.OnClicked:Add(flag, "RemoveFromParent")
    S.flags:AddChildToVerticalBox(flag)
    b.flag = flag:GetAddress()
  end
  local function register(b)
    local S = state()
    S.buttons[#S.buttons + 1] = b
    listen(b)
    return b
  end
  local function clicks()
    local S = state()
    local hit, there, n = {}, {}, S.flags:GetChildrenCount()
    if n == #S.buttons then
      return hit
    end
    for i = 0, n - 1 do
      there[S.flags:GetChildAt(i):GetAddress()] = true
    end
    for _, b in ipairs(S.buttons) do
      if not there[b.flag] then
        hit[#hit + 1] = b
        listen(b)
      end
    end
    return hit
  end

  -- Pictures of this mod, loaded when first needed. An invisible Image on the panel keeps each one from being thrown away.
  local function picture(name)
    local S = state()
    local t = S.pictures[name]
    if alive(t) then
      return t
    end
    t = find("/Script/Engine.Default__KismetRenderingLibrary"):ImportFileAsTexture2D(S.pc, PICTURES .. name .. ".png")
    if not alive(t) then
      local other = instead and instead(name)
      if not other then
        error("picture cannot be read: " .. name, 0)
      end
      t = picture(other)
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
  -- a canvas that fills a button
  local function frame(b)
    local c = construct("CanvasPanel", b)
    c:SetVisibility(NO_CLICKS)
    fillWith(b, c)
    return c
  end
  -- a frame like the game's buttons have: a bronze line, and a small square in two of its corners
  local function corners(canvas, w, h)
    at(canvas, box(canvas, CLEAR, BRASS, 1, 0), 0, 0, 5, 5)
    at(canvas, box(canvas, CLEAR, BRASS, 1, 0), w - 5, h - 5, 5, 5)
  end
  local function wordButton(canvas, x, y, w, h, label, run, size)
    local b = rawButton(canvas, TILE, BRASS, GLOW)
    local c = frame(b)
    corners(c, w, h)
    size = size or 11
    local t = text(c, size, WHITE, label)
    t:SetJustification(CENTER)
    oneLine(t)
    at(c, t, 4, (h - size * LINE) / 2, w - 8, size * LINE)
    return register({ w = b, text = t, run = run, slot = at(canvas, b, x, y, w, h) })
  end

  return {
    WHITE = WHITE,
    GOLD = GOLD,
    MUTED = MUTED,
    BRASS = BRASS,
    BRONZE = BRONZE,
    RULE = RULE,
    DARK = DARK,
    CLEAR = CLEAR,
    TILE = TILE,
    GLOW = GLOW,
    TILE_EDGE = TILE_EDGE,
    CHOSEN = CHOSEN,
    TILE_W = TILE_W,
    TILE_H = TILE_H,
    GAP = GAP,
    LINE = LINE,
    VISIBLE = VISIBLE,
    COLLAPSED = COLLAPSED,
    NO_CLICKS_SELF = NO_CLICKS_SELF,
    CENTER = CENTER,
    rgba = rgba,
    construct = construct,
    paint = paint,
    box = box,
    rawButton = rawButton,
    text = text,
    oneLine = oneLine,
    at = at,
    fillWith = fillWith,
    openLayer = openLayer,
    pageScale = pageScale,
    place = place,
    wheelPage = wheelPage,
    show = show,
    say = say,
    tint = tint,
    register = register,
    clicks = clicks,
    plain = plain,
    gemImage = gemImage,
    frame = frame,
    wordButton = wordButton,
  }
end
