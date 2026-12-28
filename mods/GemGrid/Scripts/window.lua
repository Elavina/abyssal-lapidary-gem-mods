-- The panel itself: opens and closes it, and gives everything in it its place and size.
return function(game, ui, settings, pages, controls, tabs, tiles, picking)
  local at, plain, try = ui.at, ui.plain, game.try
  local HEAD, FOOT = 108, 26 -- room for the controls above and the description below the tiles
  local EDGES = 34 -- how much wider the panel is than its tiles
  local GRIP_W = 9 -- the right edge, which can be dragged
  local STEP_X = ui.TILE_W + ui.GAP -- from one tile to the next

  -- a panel at the bench that reaches further right than this moves the game's preview by so much
  local PREVIEW_X, PREVIEW_SHIFT = 620, 372

  local GRIP_HOVER = ui.rgba(0.27, 0.165, 0.092, 0.55)
  local THUMB, THUMB_HOVER = ui.rgba(0.13, 0.105, 0.08), ui.rgba(0.27, 0.22, 0.16) -- the scroll bar

  local M = {}

  ---------------------------------------------------------------- size

  local function setPlace(slot, x, y, w, h)
    slot:SetPosition({ X = x, Y = y })
    slot:SetSize({ X = w, Y = h })
  end

  -- Gives the panel this many columns. Every part gets its new place, nothing is built again.
  function M.fit(panel, cols)
    local contentWidth = cols * STEP_X - ui.GAP
    local width = contentWidth + EDGES
    panel.cols, panel.contentWidth, panel.width = cols, contentWidth, width
    panel.outer:SetWidthOverride(width)
    panel.contentSize:SetWidthOverride(contentWidth)
    setPlace(panel.topLineSlot, 0, 0, width, 2)
    setPlace(panel.bottomLineSlot, 0, panel.height - 2, width, 2)
    setPlace(panel.diamondSlot, width / 2 - 9, -10, 18, 18)
    setPlace(panel.gameListButton.slot, width - 104, 12, 92, 24)
    setPlace(panel.gemsPageSlot, 0, 0, width, panel.height)
    setPlace(panel.gripSlot, width - GRIP_W, 0, GRIP_W, panel.height)
    controls.fit(panel)
    setPlace(panel.scrollSlot, 10, HEAD, contentWidth + 14, panel.height - HEAD - FOOT)
    setPlace(panel.infoSlot, 12, panel.height - FOOT + 3, width - 24, FOOT - 4)
    panel.dirty = true
  end

  -- The preview window of the game lies under a wide panel, so it moves to the right for as long as the panel is open.
  local function makeRoom(panel, bench)
    local isWide = panel.spot.x + panel.width > PREVIEW_X
    pages.movePreview(bench, isWide and PREVIEW_SHIFT or 0)
  end

  -- the edge follows the mouse for as long as it is held
  function M.drag(panel)
    if panel.grip:IsPressed() then
      local library = game.find("/Script/UMG.Default__WidgetLayoutLibrary")
      local mouse = library:GetMousePositionOnViewport(panel.pc)
      local width = mouse.X / panel.scale - panel.spot.x
      local cols = math.floor((width - EDGES + ui.GAP) / STEP_X + 0.5)
      local limits = settings.COLUMNS[panel.spot.cols]
      cols = math.max(limits.min, math.min(limits.max, cols))
      panel.dragging = true
      if cols ~= panel.cols then
        settings.values[panel.spot.cols] = cols
        panel.isSlim = false
        M.fit(panel, cols)
      end
    elseif panel.dragging then
      panel.dragging = false
      settings.save()
      panel.dragged = true
    end
  end

  -- after the edge was let go
  function M.finishDrag(panel, page)
    if not panel.dragged then
      return
    end
    panel.dragged = false
    if not panel.isSlim then
      M.fit(panel, settings.values[panel.spot.cols])
      if panel.kind == "bench" then
        makeRoom(panel, page)
      end
    end
  end

  ---------------------------------------------------------------- scrolling

  function M.scrollTo(panel, y)
    panel.scrollGoal, panel.scrollFrames = y, 2 -- in this frame and once more in the next
  end

  -- Goes where a click or a new width wants it to be, now that layout.lua has given the gems their places.
  function M.scrollAfterLayout(panel)
    if panel.toTop then
      panel.toTop = false
      panel.scroll:ScrollToStart()
    end
    if panel.followed then
      local place = panel.places[panel.followed]
      panel.followed = nil
      if place then
        M.scrollTo(panel, math.max(0, place.y - 130))
      end
    end
  end

  function M.scroll(panel)
    if panel.scrollGoal then
      panel.scroll:SetScrollOffset(panel.scrollGoal)
      panel.scrollFrames = panel.scrollFrames - 1
      if panel.scrollFrames <= 0 then
        panel.scrollGoal = nil
      end
    end
  end

  ---------------------------------------------------------------- the buttons that go to the game's list and back

  local function setOpen(panel, on)
    settings.values[panel.spot.open] = on
    panel.reopen = true
    settings.save()
  end
  local function showGrid(panel)
    setOpen(panel, true)
  end
  local function showGameList(panel)
    setOpen(panel, false)
  end

  ---------------------------------------------------------------- building

  local function buildScrollBox(panel, canvas)
    local scroll = ui.construct("ScrollBox", canvas)
    for _, brush in ipairs({ "NormalThumbImage", "HoveredThumbImage", "DraggedThumbImage" }) do
      try("scroll bar", function()
        ui.paint(scroll.WidgetBarStyle[brush], brush == "NormalThumbImage" and THUMB or THUMB_HOVER)
      end)
    end
    try("scroll bar", function()
      scroll:SetScrollbarThickness({ X = 4, Y = 4 })
    end)
    panel.scroll, panel.scrollSlot = scroll, at(canvas, scroll, 10, HEAD, 100, panel.height - HEAD - FOOT)
    panel.contentSize = ui.construct("SizeBox", scroll)
    panel.content = ui.construct("CanvasPanel", panel.contentSize)
    ui.fillWith(panel.contentSize, panel.content)
    scroll:AddChild(panel.contentSize)
  end

  local function buildGemsPage(panel, page)
    local canvas = ui.construct("CanvasPanel", page)
    canvas:SetVisibility(ui.NO_CLICKS_SELF)
    panel.gemsPage, panel.gemsPageSlot = canvas, at(page, canvas, 0, 0, 10, panel.height)
    controls.build(panel, canvas)
    buildScrollBox(panel, canvas)
    panel.info = ui.text(canvas, 9, ui.WHITE, "")
    ui.oneLine(panel.info)
    panel.infoSlot = at(canvas, panel.info, 12, panel.height - FOOT + 3, 100, FOOT - 4)
    controls.buildMenus(panel, canvas)
  end

  local function buildGrip(panel, page)
    local grip = ui.rawButton(page, ui.CLEAR, nil, GRIP_HOVER)
    grip:SetToolTipText(FText("Drag to make the panel wider or narrower"))
    panel.grip, panel.gripSlot = grip, at(page, grip, 0, 0, GRIP_W, panel.height)
    local canvas = ui.frame(grip)
    for i = 0, 1 do
      at(canvas, ui.box(canvas, ui.BRONZE), 3 + i * 3, panel.height / 2 - 16, 1, 32)
    end
  end

  -- Most parts get their real place and size from fit, at the end.
  local function build(panel)
    -- a button, so that clicks on the panel never reach what is behind it
    local background = ui.rawButton(panel.canvas, ui.DARK, nil)
    local outer = ui.construct("SizeBox", panel.canvas)
    outer:SetHeightOverride(panel.height)
    ui.fillWith(outer, background)
    local page = ui.wheelPage(background)
    panel.background, panel.outer = background, outer
    ui.place(panel.canvas, outer, panel.spot.x, panel.spot.y, panel.scale)
    local _
    _, panel.topLineSlot = plain(page, "ui-line", 0, 0, 10, 2, ui.BRONZE)
    _, panel.bottomLineSlot = plain(page, "ui-line", 0, 0, 10, 2, ui.BRONZE)
    _, panel.diamondSlot = plain(page, "ui-diamond", 0, 0, 18, 18, ui.BRONZE)
    tabs.build(panel, page)
    panel.gameListButton = ui.wordButton(page, 0, 12, 92, 24, "Game's list", showGameList, 9)
    buildGemsPage(panel, page)
    buildGrip(panel, page)
    M.fit(panel, settings.values[panel.spot.cols])
  end

  ---------------------------------------------------------------- opening and closing

  -- Shows a new panel, or only the button for it. window: what the page is in, only for the inventory
  function M.open(panel, page, window)
    local order = 0
    if panel.kind == "inventory" and game.alive(window) then
      order = pages.orderOf(window)
    end
    ui.openLayer(order)
    local screen, gameScale
    panel.scale, screen, gameScale = ui.pageScale(panel.pc)
    game.once(string.format("screen %.0f x %.0f, scale %.2f, panel x%.2f", screen.X, screen.Y, gameScale, panel.scale))
    tiles.readQualityColours(panel.pc)
    if panel.isOpen then
      build(panel)
      pages.showList(panel.kind, page, false)
      if panel.kind == "bench" then
        makeRoom(panel, page)
      end
    else
      pages.showList(panel.kind, page, true)
      local button, scale = panel.spot.button, panel.scale
      ui.wordButton(panel.canvas, button.x * scale, button.y * scale, button.w, button.h, "Gem grid", showGrid, 11)
    end
  end

  -- Takes the panel away and gives the game back what was changed. The page may be gone already.
  function M.close(panel)
    local bench, page
    if panel.kind == "bench" then
      bench = game.findBench(panel.pc)
      page = bench
    else
      page = pages.anyInventory(panel.pc)
    end
    if game.alive(panel.host) and panel.host:IsInViewport() then
      if panel.isOpen and bench then
        pcall(picking.unhover, panel)
      end
      panel.host:RemoveFromParent()
    end
    if panel.isOpen and bench then
      pages.movePreview(bench, 0)
    end
    if panel.isOpen and game.alive(page) then
      try("showing the list", pages.showList, panel.kind, page, true)
    end
    tabs.unpublish(panel)
  end

  return M
end
