-- The open panel of the paste stones: a tab in GemGrid's panel, a window of its own, or only the button that opens that
-- window. Shows what is chosen and what is in hand, and does what its buttons say.
return function(game, settings, workbench, inventory, stock, hand, ui, layout)
  local alive = game.alive
  local X, Y, WIDTH, HEIGHT = 590, 96, 400, 236 -- the place of its own window on a 1920 x 1080 page

  local M = {
    panel = nil, -- see newPanel. Nil while nothing is shown
  }

  local function newPanel(tab)
    return {
      tab = tab, -- where GemGrid's tab was when this was built, or nil for a window of its own
      isOpen = tab ~= nil or settings.open, -- false: only the button is there
      mustReopen = false, -- the player opened or closed the window
      minerals = nil, -- those that are shown
      dirty = true, -- something else was chosen
      parts = nil, -- the widgets that change, see layout.lua
      shownMineral = nil, -- the one whose colour the pictures of the cuts have
      alpha = 1, -- how see-through it is
      -- for the widgets, see panel.lua
      pc = workbench.player,
      buttons = {},
      pictures = {},
      seen = {},
      said = {},
      tints = {},
    }
  end

  ---------------------------------------------------------------- what the buttons do

  local actions = { pickUp = hand.pickUp }

  local function choose(setting, value)
    settings[setting] = value
    M.panel.dirty = true
    hand.note = nil
    settings.save()
    if hand.stone then
      hand.pickUp() -- one of the new kind instead
    end
  end

  function actions.chooseSize(button)
    choose("size", button.index)
  end

  function actions.chooseCut(button)
    if stock.models[button.index] then
      choose("cut", button.index)
    else
      hand.note = hand.NO_MODEL
    end
  end

  function actions.chooseMineral(button)
    choose("mineral", button.mineral.row)
  end

  function actions.switchAgain()
    settings.again = not settings.again
    M.panel.dirty = true
    if not settings.again then
      hand.stopRepeating()
    end
    settings.save()
  end

  local function setOpen(open)
    settings.open = open
    M.panel.mustReopen = true
    settings.save()
  end

  function actions.openWindow()
    setOpen(true)
  end

  function actions.closeWindow()
    setOpen(false)
  end

  -- The stock is also looked through again when the gem to copy from is gone.
  local function isOutdated()
    return M.panel.mustReopen or M.panel.minerals ~= stock.minerals
  end

  -- Returns whether the panel has to be built anew.
  function M.runClicks()
    if not M.panel then
      return false
    end
    for _, button in ipairs(ui.clicks()) do
      button.run(button)
      if isOutdated() then
        break
      end
    end
    return isOutdated()
  end

  ---------------------------------------------------------------- opening and closing

  function M.forget()
    M.panel = nil
  end

  -- When the game has thrown the page away, nothing of it may be touched any more.
  function M.forgetIfGone()
    if M.panel and not (alive(M.panel.host) and M.panel.host:IsInViewport()) then
      M.panel = nil
    end
  end

  function M.close()
    if not M.panel then
      return
    end
    local host = M.panel.host
    M.panel = nil
    if alive(host) and host:IsInViewport() then
      host:RemoveFromParent()
    end
  end

  local function open(bench, tab)
    local panel = newPanel(tab)
    M.panel = panel
    if panel.isOpen then
      if not hand.stone then
        inventory.sweep()
      end
      stock.renew(bench)
    end
    panel.minerals = stock.minerals
    ui.openLayer(0)
    local scale = tab and tab.scale or ui.pageScale(workbench.player)
    if not panel.isOpen then
      ui.wordButton(panel.canvas, X * scale, Y * scale, 120, 30, "Paste stones", actions.openWindow, 11)
      return
    end

    local place = tab or { x = X, y = Y, w = WIDTH, h = HEIGHT }
    -- a button, so that clicks on it never reach what is behind
    panel.back = ui.rawButton(panel.canvas, tab and ui.CLEAR or ui.DARK, nil)
    panel.box = ui.construct("SizeBox", panel.canvas)
    panel.box:SetWidthOverride(place.w)
    panel.box:SetHeightOverride(place.h)
    ui.fillWith(panel.box, panel.back)
    local page = ui.wheelPage(panel.back)
    ui.place(panel.canvas, panel.box, place.x, place.y, scale)
    if tab then
      panel.parts = layout.forTab(page, place.w, actions)
    else
      panel.parts = layout.forWindow(page, place.w, place.h, actions)
    end
  end

  local function isSamePlace(a, b)
    if not a or not b then
      return a == b
    end
    return a.w == b.w and a.x == b.x and a.y == b.y and a.scale == b.scale and a.born == b.born
  end

  -- Shows the panel in GemGrid's tab, or without one on its own.
  function M.openAt(bench, tab)
    if M.panel and not isSamePlace(M.panel.tab, tab) then
      M.close()
    end
    if not M.panel then
      open(bench, tab)
    end
  end

  ---------------------------------------------------------------- keeping it up to date

  -- as see-through as GemGrid's panel around it
  function M.fadeWith(tab)
    local panel = M.panel
    if panel and panel.tab and panel.alpha ~= tab.alpha then
      panel.alpha = tab.alpha
      panel.box:SetRenderOpacity(tab.alpha)
    end
  end

  function M.isHovered()
    return M.panel.isOpen and M.panel.back:IsHovered()
  end

  local function markChosen()
    local panel, parts = M.panel, M.panel.parts
    local mineral = stock.chosenMineral()
    if panel.shownMineral ~= mineral.row then
      panel.shownMineral = mineral.row
      for _, cut in ipairs(parts.cuts) do
        for _, image in ipairs(cut.tints) do
          image:SetColorAndOpacity(ui.rgba(mineral.color[1], mineral.color[2], mineral.color[3]))
        end
      end
    end
    for _, swatch in ipairs(parts.swatches) do
      ui.show(swatch.line, swatch.mineral == mineral)
    end
    for index, cut in ipairs(parts.cuts) do
      ui.show(cut.line, index == settings.cut)
      ui.show(cut.shade, not stock.models[index])
    end
    for index, size in ipairs(parts.sizes) do
      local isChosen = index == settings.size
      ui.tint(size.text, isChosen and ui.GOLD or ui.WHITE)
      ui.show(size.line, isChosen)
    end
    ui.tint(parts.again.text, settings.again and ui.GOLD or ui.WHITE)
    ui.say(parts.again.text, settings.again and "Keep placing: on" or "Keep placing: off")
    panel.dirty = false
  end

  local function hoveredMineral()
    if not M.panel.back:IsHovered() then
      return nil
    end
    for _, swatch in ipairs(M.panel.parts.swatches) do
      if swatch.w:IsHovered() then
        return swatch.mineral
      end
    end
  end

  -- the mineral under the mouse, or else what is chosen and what became of the stone in hand
  local function infoText()
    local hovered = hoveredMineral()
    if hovered then
      return hovered.name
    end
    local cut, grams = settings.CUTS[settings.cut], settings.SIZES[settings.size]
    local chosen = string.format("%s  ·  %s  ·  %s g  ·  free", stock.chosenMineral().name, cut.name, grams)
    if not hand.note then
      return chosen
    end
    if M.panel.tab then
      return chosen .. "\n" .. hand.note
    end
    return hand.note -- its own window has only one line for it
  end

  function M.refresh()
    if not M.panel.isOpen then
      return
    end
    if M.panel.dirty then
      markChosen()
    end
    ui.say(M.panel.parts.info, infoText())
  end

  return M
end
