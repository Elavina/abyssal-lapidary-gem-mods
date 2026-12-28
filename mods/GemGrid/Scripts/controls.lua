-- The two rows above the tiles: the colours, and the buttons for cut, grouping, order and size. What they show and what
-- they do.
return function(ui, settings, gems)
  local at, plain, show, say, tint = ui.at, ui.plain, ui.show, ui.say, ui.tint
  local WHITE, GOLD = ui.WHITE, ui.GOLD
  local HOVER = ui.rgba(0.09, 0.08, 0.068, 0.6)
  local MENU = ui.rgba(0.004, 0.003, 0.002, 0.98) -- behind an open list

  local COLOURS_X, COLOURS_Y, BUTTONS_Y = 52, 47, 75 -- where the row of colours and the row of buttons are
  local BUTTON_H, OPTION_H = 24, 26 -- a button of the row, and a line of an open list
  local NARROW = 5 -- with fewer columns than this the buttons get short names

  -- the buttons from left to right: how wide at most, and their part of the row, also in a narrow panel
  local WIDTHS = {
    { most = 190, part = 0.25, narrow = 0.22 },
    { most = 130, part = 0.245, narrow = 0.275 },
    { most = 170, part = 0.32, narrow = 0.285 },
    { most = 100, part = 0.18, narrow = 0.215 },
  }

  local GROUPS = {
    { value = "colour", title = "By colour" },
    { value = "cut", title = "By cut" },
    { value = "none", title = "Not grouped", short = "Ungrouped" },
  }
  local SORTS = {
    { value = "heavy", title = "Heaviest first", short = "Heaviest" },
    { value = "light", title = "Lightest first", short = "Lightest" },
    { value = "quality", title = "Best quality first", short = "Best quality" },
    { value = "price", title = "Highest price first", short = "Top price" },
  }

  local M = { GREY = ui.rgba(0.27, 0.23, 0.18) } -- the game's dimmed text

  ---------------------------------------------------------------- what the buttons do

  local function arrangeAnew(panel)
    panel.dirty, panel.toTop = true, true
  end

  function M.chooseCut(panel, tile)
    panel.filter.cut = tile.cut
    panel.filter.choosing = false
    arrangeAnew(panel)
  end

  -- opens the page with all cuts, goes back from it, or shows all cuts again
  local function pressCut(panel)
    local filter = panel.filter
    if filter.choosing then
      filter.choosing = false
    elseif filter.cut then
      filter.cut = nil
    else
      filter.choosing = true
    end
    arrangeAnew(panel)
  end

  local function pressColour(panel, swatch)
    local filter = panel.filter
    if filter.colour == swatch.family then
      filter.colour = nil
    else
      filter.colour = swatch.family
    end
    arrangeAnew(panel)
  end

  local function pressMenu(panel, head)
    if panel.openMenu == head.menu then
      panel.openMenu = nil
    else
      panel.openMenu = head.menu
    end
    panel.menuPressed = true
  end

  local function pressOption(panel, option)
    settings.values[option.key] = option.value
    arrangeAnew(panel)
    settings.save()
  end

  local function pressSmall(panel)
    settings.values.small = not settings.values.small
    arrangeAnew(panel)
    settings.save()
  end

  ---------------------------------------------------------------- buttons of text

  local function textWidth(button, width)
    return width - (button.triangle and 24 or 10)
  end

  -- Text that can be clicked, without a frame: tabs, and the heads of lists with a small triangle.
  function M.textButton(canvas, x, y, w, h, label, run, size, triangle)
    local widget = ui.rawButton(canvas, ui.CLEAR, nil, HOVER)
    local inside = ui.frame(widget)
    local text = ui.text(inside, size, WHITE, label)
    ui.oneLine(text)
    local textHeight = size * ui.LINE
    local button = { w = widget, text = text, run = run, height = h, textHeight = textHeight, triangle = triangle }
    button.textSlot = at(inside, text, 5, (h - textHeight) / 2, textWidth(button, w), textHeight)
    if triangle then
      local _, slot = plain(inside, "ui-down", w - 17, h / 2 - 6, 12, 12, WHITE)
      button.triangleSlot = slot
    end
    button.slot = at(canvas, widget, x, y, w, h)
    return ui.register(button)
  end

  local function resize(button, x, y, w)
    button.slot:SetPosition({ X = x, Y = y })
    button.slot:SetSize({ X = w, Y = button.height })
    button.textSlot:SetSize({ X = textWidth(button, w), Y = button.textHeight })
    if button.triangle then
      button.triangleSlot:SetPosition({ X = w - 17, Y = button.height / 2 - 6 })
    end
  end

  ---------------------------------------------------------------- building

  local function buildSwatch(canvas, family)
    local color = ui.rgba(family.color[1], family.color[2], family.color[3])
    local line = ui.box(canvas, ui.CLEAR, GOLD, 1, 0) -- around the chosen one
    local lineSlot = at(canvas, line, 0, COLOURS_Y - 2, 26, 24)
    local widget = ui.rawButton(canvas, color, ui.BRASS, color)
    widget:SetToolTipText(FText(family.name))
    return ui.register({
      w = widget,
      slot = at(canvas, widget, 0, COLOURS_Y, 26, 20),
      run = pressColour,
      family = family.name,
      line = line,
      lineSlot = lineSlot,
    })
  end

  function M.build(panel, canvas)
    local all = M.textButton(canvas, 8, COLOURS_Y - 2, 38, 24, "All", pressColour, 10)
    all.line = plain(canvas, "ui-line", 12, COLOURS_Y + 20, 28, 2, GOLD)
    panel.allColours = all
    panel.swatches = {}
    for i, family in ipairs(gems.FAMILIES) do
      panel.swatches[i] = buildSwatch(canvas, family)
    end

    local function button(label, run, triangle)
      return M.textButton(canvas, 0, BUTTONS_Y, 90, BUTTON_H, label, run, 10, triangle)
    end
    panel.cutButton = button("", pressCut, true)
    panel.groupButton = button("", pressMenu, true)
    panel.sortButton = button("", pressMenu, true)
    panel.smallButton = button("Under " .. settings.SMALL .. " g", pressSmall)
    panel.smallLine, panel.smallLineSlot = plain(canvas, "ui-line", 0, BUTTONS_Y + 21, 60, 1, GOLD)
  end

  -- a list of choices below its head
  local function buildMenu(panel, canvas, head, key, options, w)
    local list = ui.construct("CanvasPanel", canvas)
    local h = #options * OPTION_H + 8
    at(list, ui.box(list, MENU, ui.BRASS, 1, 0), 0, 0, w, h)
    head.menu, head.list, head.options = key, list, {}
    head.listSlot = at(canvas, list, 0, 0, w, h)
    for i, option in ipairs(options) do
      local y = 4 + (i - 1) * OPTION_H
      local button = M.textButton(list, 4, y, w - 8, OPTION_H, option.title, pressOption, 10)
      button.key, button.value = key, option.value
      head.options[i] = button
    end
    list:SetVisibility(ui.COLLAPSED)
    panel.seen[list] = ui.COLLAPSED
  end

  -- Comes last, so that the open lists lie above everything else.
  function M.buildMenus(panel, canvas)
    buildMenu(panel, canvas, panel.groupButton, "group", GROUPS, 130)
    buildMenu(panel, canvas, panel.sortButton, "sort", SORTS, 170)
  end

  -- gives everything the place it has in a panel of this width
  function M.fit(panel)
    local step = math.min(36, (panel.width - COLOURS_X - 12) / #gems.FAMILIES)
    panel.swatchStep = step
    for _, swatch in ipairs(panel.swatches) do
      swatch.slot:SetSize({ X = step - 7, Y = 20 })
      swatch.lineSlot:SetSize({ X = step - 3, Y = 24 })
    end

    local room, x = panel.width - 26, 10
    for i, button in ipairs({ panel.cutButton, panel.groupButton, panel.sortButton, panel.smallButton }) do
      local width = WIDTHS[i]
      local part = panel.cols < NARROW and width.narrow or width.part
      local w = math.min(width.most, room * part)
      resize(button, x, BUTTONS_Y, w)
      if button.listSlot then
        button.listSlot:SetPosition({ X = x, Y = BUTTONS_Y + 25 })
      end
      if button == panel.smallButton then
        panel.smallLineSlot:SetPosition({ X = x + 6, Y = BUTTONS_Y + 21 })
        panel.smallLineSlot:SetSize({ X = w - 14, Y = 1 })
      end
      x = x + w + 2
    end
  end

  ---------------------------------------------------------------- what they show

  -- Only colours that there are gems of have a button, in one row without gaps. colourCount: gems by family
  local function updateColours(panel, colourCount)
    local chosen = panel.filter.colour
    show(panel.allColours.w, true, ui.VISIBLE)
    show(panel.allColours.line, not chosen)
    local x = COLOURS_X
    for _, swatch in ipairs(panel.swatches) do
      local isChosen = swatch.family == chosen
      local isThere = colourCount[swatch.family] ~= nil or isChosen
      show(swatch.w, isThere, ui.VISIBLE)
      if isThere then
        swatch.slot:SetPosition({ X = x, Y = COLOURS_Y })
        swatch.lineSlot:SetPosition({ X = x - 2, Y = COLOURS_Y - 2 })
        x = x + panel.swatchStep
      end
      show(swatch.line, isChosen)
    end
  end

  local function titleOf(panel, options, value)
    for _, option in ipairs(options) do
      if option.value == value then
        return panel.cols < NARROW and option.short or option.title
      end
    end
  end

  local function cutLabel(panel)
    local filter = panel.filter
    if filter.choosing then
      return panel.cols < NARROW and "Back" or "Back to gems"
    end
    if filter.cut then
      return gems.cutTitle(filter.cut) .. "  ×"
    end
    return "All cuts"
  end

  function M.update(panel, colourCount)
    updateColours(panel, colourCount)
    local chosen, filter = settings.values, panel.filter
    say(panel.cutButton.text, cutLabel(panel))
    say(panel.groupButton.text, titleOf(panel, GROUPS, chosen.group))
    say(panel.sortButton.text, titleOf(panel, SORTS, chosen.sort))
    tint(panel.cutButton.text, (filter.cut or filter.choosing) and GOLD or WHITE)
    tint(panel.smallButton.text, chosen.small and GOLD or M.GREY)
    show(panel.smallLine, chosen.small)
  end

  function M.updateMenus(panel)
    if panel.docked or panel.filter.choosing then
      panel.openMenu = nil
    end
    for _, head in ipairs({ panel.groupButton, panel.sortButton }) do
      show(head.list, panel.openMenu == head.menu, ui.NO_CLICKS_SELF)
      for _, option in ipairs(head.options) do
        tint(option.text, settings.values[option.key] == option.value and GOLD or WHITE)
      end
    end
  end

  return M
end
