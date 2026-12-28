-- The widgets of the panels. This file is the same in GemGrid and MeleeStones.
--
-- Panel helpers (construct, paint, layer, click flags) are adapted from FacetPlanner, abyssal-lapidary-mods,
-- MIT License, Copyright (c) 2026 abyssal-lapidary-mods contributors. See LICENSE.txt.
--
-- Loaded with dofile, it returns a function that takes
--   look      what panel_look.lua returned
--   game      what game.lua returned
--   PICTURES  the folder of the mod's pictures, for the engine
--   state     a function that returns the open panel, a table of the mod's own. It needs pc, the player's controller,
--             and empty tables: buttons, pictures, seen, said, tints. openLayer adds the rest
--   instead   optional: the name of the picture to show when this one cannot be read, or nil for an error
return function(look, game, PICTURES, state, instead)
  local M = {}
  for name, value in pairs(look) do -- whoever has the widgets also has their colours and numbers
    M[name] = value
  end

  local alive, find = game.alive, game.find
  local FRAME = "/Game/AGCMC/UIMisc/WBPs/WBP_GCMCBorder.WBP_GCMCBorder_C"
  local FONTS = "/Game/AGCMC/UIMisc/Fonts/SourceHanSerifSC-"

  ---------------------------------------------------------------- building blocks

  function M.construct(class, outer)
    local widget = StaticConstructObject(find("/Script/UMG." .. class), outer)
    if not alive(widget) then
      error("could not create " .. class, 0)
    end
    return widget
  end

  local function pad(n)
    return { Left = n, Top = n, Right = n, Bottom = n }
  end

  function M.paint(brush, fill, line, width, radius)
    radius = radius or 0
    local outline = brush.OutlineSettings
    brush.DrawAs = M.ROUNDED_BOX
    brush.TintColor = { SpecifiedColor = fill, ColorUseRule = 0 }
    outline.RoundingType = 0
    outline.CornerRadii = { X = radius, Y = radius, Z = radius, W = radius }
    outline.Color = { SpecifiedColor = line or fill, ColorUseRule = 0 }
    outline.Width = line and width or 0
  end

  function M.box(outer, fill, line, width, radius)
    local border = M.construct("Border", outer)
    M.paint(border.Background, fill, line, width, radius)
    border:SetPadding(pad(0))
    border:SetVisibility(M.NO_CLICKS)
    return border
  end

  function M.rawButton(outer, normal, line, hover)
    local button = M.construct("Button", outer)
    local style = button.WidgetStyle
    local hoveredLine, pressedLine = line, line
    if hover and line then
      hoveredLine, pressedLine = M.WHITE, M.GOLD
    end
    M.paint(style.Normal, normal, line, 1, 0)
    M.paint(style.Hovered, hover or normal, hoveredLine, 1, 0)
    M.paint(style.Pressed, hover or normal, pressedLine, 1, 0)
    M.paint(style.Disabled, M.CLEAR)
    style.PressedPadding = pad(0)
    style.NormalPadding = pad(0)
    button.IsFocusable = false -- the keyboard stays with the game
    return button
  end

  function M.text(outer, size, color, words)
    local label = M.construct("TextBlock", outer)
    local small = size <= 10
    local weight = small and "SemiBold" or "Medium" -- small letters are drawn thinner, which makes them look far apart
    local font = StaticFindObject(FONTS .. weight .. "_Font.SourceHanSerifSC-" .. weight .. "_Font")
    if alive(font) then
      label.Font.FontObject = font
      label.Font.TypefaceFontName = FName("None")
    end
    label.Font.Size = size
    if small then
      label.Font.LetterSpacing = -12
    end
    label:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
    label:SetVisibility(M.NO_CLICKS)
    if words then
      label:SetText(FText(words))
    end
    return label
  end

  -- one line of text; what is too long for its place ends in "..."
  function M.oneLine(label)
    label:SetTextOverflowPolicy(M.ELLIPSIS)
    label:SetClipping(M.CLIP)
  end

  function M.at(canvas, child, x, y, w, h)
    local slot = canvas:AddChildToCanvas(child)
    if not alive(slot) then
      error("could not place a part of the panel", 0)
    end
    slot:SetAutoSize(false)
    slot:SetPosition({ X = x, Y = y })
    slot:SetSize({ X = w, Y = h })
    return slot
  end

  function M.fillWith(parent, child)
    local slot = parent:SetContent(child)
    if not alive(slot) then
      error("could not fill a part of the panel", 0)
    end
    slot:SetPadding(pad(0))
    slot:SetHorizontalAlignment(M.FILL)
    slot:SetVerticalAlignment(M.FILL)
  end

  ---------------------------------------------------------------- the layer of a panel, and its place on the screen

  -- an empty full screen layer: one of the game's small widgets with its contents swapped for a canvas
  local function layer(pc, order)
    local host = find("/Script/UMG.Default__WidgetBlueprintLibrary"):Create(pc, find(FRAME), pc)
    if not alive(host) or not alive(host.WidgetTree) then
      error("could not create the layer", 0)
    end
    local canvas = M.construct("CanvasPanel", host.WidgetTree)
    host.WidgetTree.RootWidget = canvas
    canvas:SetVisibility(M.NO_CLICKS_SELF)
    host:SetVisibility(M.NO_CLICKS_SELF)
    host:AddToViewport(order)
    return host, canvas
  end

  -- the layer of the open panel, with two boxes that are never seen: one for the click flags, one for the pictures
  function M.openLayer(order)
    local panel = state()
    panel.host, panel.canvas = layer(panel.pc, order)
    panel.flags = M.construct("VerticalBox", panel.canvas)
    panel.flags:SetVisibility(M.COLLAPSED)
    panel.canvas:AddChildToCanvas(panel.flags)
    panel.textures = M.construct("CanvasPanel", panel.canvas)
    panel.textures:SetVisibility(M.COLLAPSED)
    panel.canvas:AddChildToCanvas(panel.textures)
  end

  -- a page inside this button that keeps the mouse wheel from the bench: set to Always, the ScrollBox does so even with
  -- nothing to scroll
  function M.wheelPage(back)
    local wheel = M.construct("ScrollBox", back)
    game.try("mouse wheel", function()
      -- by default 1 at the bottom: enough to make the panel scroll
      wheel.WidgetStyle.VerticalScrolledContentPadding = pad(0)
      wheel:SetClipping(M.NO_CLIPPING) -- the diamond stands out above the edge
      wheel:SetConsumeMouseWheel(M.ALWAYS)
    end)
    M.fillWith(back, wheel)
    local page = M.construct("CanvasPanel", wheel)
    wheel:AddChild(page)
    return page
  end

  -- how large a page of 1920 x 1080 is on this screen; also the size of the screen and the game's own scale
  function M.pageScale(pc)
    local library = find("/Script/UMG.Default__WidgetLayoutLibrary")
    local size, gameScale = library:GetViewportSize(pc), library:GetViewportScale(pc)
    local scale = size.Y / gameScale / 1080
    if not (scale > 0.3 and scale < 4) then
      scale = 1
    end
    return scale, size, gameScale
  end

  -- puts a panel at this place of the page
  function M.place(canvas, panel, x, y, scale)
    local slot = canvas:AddChildToCanvas(panel)
    slot:SetAutoSize(true)
    slot:SetPosition({ X = x * scale, Y = y * scale })
    if math.abs(scale - 1) > 0.02 then
      panel:SetRenderTransformPivot({ X = 0, Y = 0 })
      panel:SetRenderScale({ X = scale, Y = scale })
    end
  end

  ---------------------------------------------------------------- changing what is shown, only when it is something new

  function M.show(widget, on, how)
    local seen = state().seen
    local visibility = M.COLLAPSED
    if on then
      visibility = how or M.NO_CLICKS
    end
    if seen[widget] ~= visibility then
      seen[widget] = visibility
      widget:SetVisibility(visibility)
    end
  end

  function M.say(label, words)
    local said = state().said
    if said[label] ~= words then
      said[label] = words
      label:SetText(FText(words))
    end
  end

  function M.tint(label, color)
    local tints = state().tints
    if tints[label] ~= color then
      tints[label] = color
      label:SetColorAndOpacity({ SpecifiedColor = color, ColorUseRule = 0 })
    end
  end

  ---------------------------------------------------------------- clicks

  -- Every button throws a small empty widget of its own out of one box when it is clicked. One look at that box each
  -- frame is enough for all buttons, and no short click is missed.
  local function listen(button)
    local panel = state()
    local flag = M.construct("SizeBox", panel.flags)
    button.w.OnClicked:Add(flag, "RemoveFromParent")
    panel.flags:AddChildToVerticalBox(flag)
    button.flag = flag:GetAddress()
  end

  -- button: a table with its widget w, and whatever else the mod wants to find in it after a click
  function M.register(button)
    local buttons = state().buttons
    buttons[#buttons + 1] = button
    listen(button)
    return button
  end

  -- the buttons that were clicked since the last look
  function M.clicks()
    local panel = state()
    local clicked = {}
    local count = panel.flags:GetChildrenCount()
    if count == #panel.buttons then
      return clicked
    end
    local present = {}
    for i = 0, count - 1 do
      present[panel.flags:GetChildAt(i):GetAddress()] = true
    end
    for _, button in ipairs(panel.buttons) do
      if not present[button.flag] then
        clicked[#clicked + 1] = button
        listen(button)
      end
    end
    return clicked
  end

  ---------------------------------------------------------------- pictures

  -- Pictures of this mod, loaded when first needed. An invisible Image on the panel keeps each one from being thrown
  -- away.
  local function picture(name)
    local panel = state()
    local texture = panel.pictures[name]
    if alive(texture) then
      return texture
    end
    local renderer = find("/Script/Engine.Default__KismetRenderingLibrary")
    texture = renderer:ImportFileAsTexture2D(panel.pc, PICTURES .. name .. ".png")
    if alive(texture) then
      local keep = M.construct("Image", panel.flags)
      keep:SetBrushFromTexture(texture, false)
      M.at(panel.textures, keep, 0, 0, 1, 1)
    else
      local other = instead and instead(name)
      if not other then
        error("picture cannot be read: " .. name, 0)
      end
      texture = picture(other)
    end
    panel.pictures[name] = texture
    return texture
  end

  -- a picture in one colour
  function M.plain(canvas, name, x, y, w, h, color)
    local image = M.construct("Image", canvas)
    image:SetBrushFromTexture(picture(name), false)
    image:SetColorAndOpacity(color)
    image:SetVisibility(M.NO_CLICKS)
    return image, M.at(canvas, image, x, y, w, h)
  end

  -- The picture of a cut: the stone in its colour, and the edges of its facets over it. Returns the image that has the
  -- colour.
  function M.gemImage(canvas, name, color, centerX, centerY, size)
    local x, y = centerX - size / 2, centerY - size / 2
    local stone = M.plain(canvas, name, x, y, size, size, M.rgba(color[1], color[2], color[3]))
    M.plain(canvas, name .. "-lines", x, y, size, size, M.rgba(1, 1, 1))
    return stone
  end

  ---------------------------------------------------------------- buttons with words

  -- a canvas that fills a button
  function M.frame(button)
    local canvas = M.construct("CanvasPanel", button)
    canvas:SetVisibility(M.NO_CLICKS)
    M.fillWith(button, canvas)
    return canvas
  end

  -- a frame like the game's buttons have: a bronze line, and a small square in two of its corners
  local function corners(canvas, w, h)
    M.at(canvas, M.box(canvas, M.CLEAR, M.BRASS, 1, 0), 0, 0, 5, 5)
    M.at(canvas, M.box(canvas, M.CLEAR, M.BRASS, 1, 0), w - 5, h - 5, 5, 5)
  end

  function M.wordButton(canvas, x, y, w, h, words, run, size)
    size = size or 11
    local button = M.rawButton(canvas, M.TILE, M.BRASS, M.GLOW)
    local inside = M.frame(button)
    corners(inside, w, h)
    local label = M.text(inside, size, M.WHITE, words)
    label:SetJustification(M.CENTER)
    M.oneLine(label)
    M.at(inside, label, 4, (h - size * M.LINE) / 2, w - 8, size * M.LINE)
    return M.register({ w = button, text = label, run = run, slot = M.at(canvas, button, x, y, w, h) })
  end

  return M
end
