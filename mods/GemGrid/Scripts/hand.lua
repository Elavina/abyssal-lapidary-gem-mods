-- While the player carries something, the panel is only as wide as the game's own list, and see-through until the mouse
-- is on it.
return function(game, settings, pages, window)
  local PICKUP_TIME = 0.6 -- seconds for a gem to show up in hand
  local EMPTY_TIME = 0.5 -- seconds that the hand has to be empty before the panel comes back
  local SLIM_COLS = 5 -- as wide as the game's own list
  local SEE_THROUGH = 0.25 -- 1 solid, 0 invisible
  local FADE_OUT, FADE_IN = 0.09, 0.18 -- by how much in one frame

  local M = {}

  -- panel.hand holds:
  --   gem, pickedAt  the gem that was picked here and is not placed yet, and when that was
  --   felt           that gem has been seen in hand
  --   idleSigns      signs that were there without a gem in hand; they say nothing
  --   wasEmpty       the hand has been empty, so what shows up in it now is something new
  --   otherLooks     for how many looks in a row something else has been in hand
  --   carrying       the panel is as it should be for a full hand
  --   emptySince     when the hand was first seen empty after that

  local function carriesPickedGem(panel, isVisible, now)
    local hand = panel.hand
    if panel.inUse[hand.gem] then
      game.log("placed")
      hand.gem = nil
      hand.wasEmpty = false
      return false
    end
    if isVisible then
      hand.felt = true
      return true
    end
    local isStillSelected = not hand.felt and panel.selected == hand.gem
    if now - hand.pickedAt < PICKUP_TIME or isStillSelected then
      return true
    end
    game.log("put down" .. (hand.felt and "" or " (never seen in hand)"))
    hand.gem = nil
    return false
  end

  -- an ornament, a gem of the game's list, a paste stone
  local function carriesSomethingElse(hand, isVisible)
    if not isVisible or not hand.wasEmpty then
      return false
    end
    hand.otherLooks = (hand.otherLooks or 0) + 1
    return hand.otherLooks > 1
  end

  -- The bench keeps the piece that follows the mouse, and a picture of it while it is not over the jewellery.
  local function isCarrying(panel, bench, now)
    local hand, signs = panel.hand, pages.heldSigns(bench, panel.pc)
    local idle = hand.idleSigns or {}
    local isVisible = signs.piece and not idle.piece or signs.picture and not idle.picture
    if not signs.piece and not signs.picture then
      hand.wasEmpty = true
    end
    local otherModBusy = game.present("MeleeStones") and game.ask("MeleeStones.busy") == true
    local carries
    if hand.gem then
      carries = carriesPickedGem(panel, isVisible, now)
    else
      carries = carriesSomethingElse(hand, isVisible)
    end
    if not isVisible then
      hand.otherLooks = 0
    end
    return carries or otherModBusy
  end

  local function startCarrying(panel)
    panel.hand.carrying = true
    if settings.values.cols <= SLIM_COLS then
      return
    end
    panel.isSlim, panel.wideOffset = true, panel.scroll:GetScrollOffset()
    window.fit(panel, SLIM_COLS)
    if panel.hand.gem then
      panel.followed = panel.hand.gem -- keeps the picked gem in view
    else
      window.scrollTo(panel, 0)
    end
  end

  local function stopCarrying(panel)
    panel.hand.carrying, panel.hand.idleSigns = false, nil
    if panel.isSlim then
      panel.isSlim = false
      window.fit(panel, settings.values.cols)
      window.scrollTo(panel, panel.wideOffset)
    end
  end

  -- Between two stones that are placed one after the other the hand is empty for a moment, so the panel waits before it
  -- comes back.
  function M.update(panel, bench, now)
    local hand = panel.hand
    if isCarrying(panel, bench, now) then
      hand.emptySince = nil
      if not hand.carrying then
        startCarrying(panel)
      end
    elseif hand.carrying then
      hand.emptySince = hand.emptySince or now
      if now - hand.emptySince > EMPTY_TIME then
        stopCarrying(panel)
      end
    end
  end

  function M.fade(panel)
    local mouseIsOn = panel.background:IsHovered()
      or panel.dragging
      or panel.docked and game.ask("MeleeStones.hover") == true
    local goal = panel.hand.carrying and not mouseIsOn and SEE_THROUGH or 1
    if panel.opacity == goal then
      return
    end
    if goal < panel.opacity then
      panel.opacity = math.max(goal, panel.opacity - FADE_OUT)
    else
      panel.opacity = math.min(goal, panel.opacity + FADE_IN)
    end
    panel.outer:SetRenderOpacity(panel.opacity)
  end

  return M
end
