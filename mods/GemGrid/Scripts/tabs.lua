-- The tabs in the first line of the panel. The second is only there while the mod MeleeStones is: its page lies over this panel, which
-- leaves room for it and says where.
return function(game, ui, settings, controls)
  local show, tint, tell = ui.show, ui.tint, game.tell
  local TAB_W, STEP = 120, 124
  local DOCK = { left = 12, top = 46, right = 18, bottom = 10 } -- the room around the page of MeleeStones

  local M = {}

  local function pressTab(_, tab)
    if settings.values.tab ~= tab.name then
      settings.values.tab = tab.name
      settings.save()
    end
  end

  local function buildTab(page, x, name, title)
    local tab = controls.textButton(page, x, 10, TAB_W, 28, title, pressTab, 12)
    tab.name = name
    tab.line = ui.plain(page, "ui-line", x + 2, 38, TAB_W - 8, 2, ui.BRONZE)
    return tab
  end

  function M.build(panel, page)
    panel.gemsTab = buildTab(page, 8, "gems", "Faceted gems")
    panel.pasteTab = buildTab(page, 8 + STEP, "paste", "Paste stones")
  end

  function M.update(panel)
    local hasPaste = panel.kind == "bench" and game.present("MeleeStones")
    panel.docked = hasPaste and settings.values.tab == "paste"
    show(panel.pasteTab.w, hasPaste, ui.VISIBLE)
    show(panel.pasteTab.line, panel.docked)
    show(panel.gemsTab.line, hasPaste and not panel.docked)
    tint(panel.gemsTab.text, panel.docked and controls.GREY or ui.GOLD)
    tint(panel.pasteTab.text, panel.docked and ui.GOLD or controls.GREY)
    show(panel.gemsPage, not panel.docked, ui.NO_CLICKS_SELF)
  end

  -- tells MeleeStones that this mod is there, and where its page goes
  function M.publish(panel, now)
    if panel.kind ~= "bench" then
      return
    end
    tell("GemGrid.alive", now)
    if not panel.docked then
      tell("GemGrid.dock", "")
      return
    end
    local x, y = panel.spot.x + DOCK.left, panel.spot.y + DOCK.top
    local w, h = panel.width - DOCK.left - DOCK.right, panel.height - DOCK.top - DOCK.bottom
    local format = "%.1f %.1f %.1f %.1f %.4f %.2f %d"
    tell("GemGrid.dock", string.format(format, x, y, w, h, panel.scale, panel.opacity, panel.number))
  end

  -- the panel is gone, and does not wait to be missed
  function M.unpublish(panel)
    if panel.kind == "bench" then
      tell("GemGrid.dock", "")
      tell("GemGrid.alive", 0)
    end
  end

  return M
end
