-- The stone in the player's hand: picks one up, sees what becomes of it, and has the next one ready.
return function(game, settings, workbench, inventory, stock, maker)
  local PICKUP_TIME = 0.8 -- seconds: for a stone to show up in hand
  local HAND_PATIENCE = 0.5 -- seconds: for the hand to be empty before the stone counts as put down
  local REPEAT_DELAY = 0.12 -- seconds: from placing a stone to the next
  local REPEAT_PATIENCE = 1.5 -- seconds: to wait for the hand to be free

  local M = {
    NO_MODEL = "You need one gem of this cut to copy its shape from.",
    stone = nil, -- the one in hand: { id, guid, since = when it was picked up, seen = when it was last seen in hand }
    note = nil, -- what to tell the player
  }
  local count = 0 -- stones placed since the player came to the bench
  local repeatAt -- when to pick up the next stone

  function M.isBusy()
    return M.stone ~= nil or repeatAt ~= nil
  end

  function M.stopRepeating()
    repeatAt = nil
  end

  -- Forgets the stone without a look at the game.
  function M.forget()
    M.stone, M.note = nil, nil
    count, repeatAt = 0, nil
  end

  -- A stone that was not placed goes back where it came from.
  function M.drop()
    if M.stone then
      inventory.takeBack(M.stone)
    end
    M.forget()
  end

  -- Puts a stone of the chosen kind into the hand. One that is there already is taken back.
  function M.pickUp()
    local bench, pawn = workbench.find()
    if not bench or not stock.models then
      return
    end
    repeatAt = nil
    local model = stock.chosenModel()
    if model and not workbench.itemOf(bench, model.id) then -- that gem is not in the list any more: look for another
      stock.renew(bench)
      model = stock.chosenModel()
    end
    if not model then
      M.note = M.NO_MODEL
      return
    end

    local wish = {
      model = model,
      mineral = stock.chosenMineral(),
      grams = settings.SIZES[settings.size],
      cutName = settings.CUTS[settings.cut].name,
    }
    local stone = maker.giveStone(bench, pawn, wish)
    if not stone then
      M.note = "That did not work, and nothing was changed. Details are in the log."
      return
    end
    -- The bench only shows a piece on the jewellery when the mouse comes upon something new, and after placing one it
    -- still is where it was. Without a last thing to compare with, whatever is under the mouse is new.
    game.try("looking again", function()
      pawn.TraceTarget = nil
    end)
    game.log(string.format("in hand: %s, %s, %s g", wish.mineral.row, wish.cutName, wish.grams))
    if M.stone then
      inventory.takeBack(M.stone)
    end
    stone.since = os.clock()
    M.stone = stone
    M.note = "In hand. Click on the piece to place it."
  end

  local function countPlaced(now)
    M.stone = nil
    count = count + 1
    game.log("placed, " .. count .. " so far")
    M.note = count .. (count == 1 and " stone placed." or " stones placed.")
    if settings.again then
      repeatAt = now + REPEAT_DELAY
    end
  end

  local function putDown()
    local stone = M.stone
    game.log("put down" .. (stone.seen and "" or " (it was never seen in hand)"))
    M.stone, M.note = nil, "Put down."
    inventory.takeBack(stone)
  end

  -- what became of the stone in hand
  local function watchStone(bench, pawn, now)
    local stone = M.stone
    if workbench.isInPiece(bench, stone.id) then
      countPlaced(now)
      return
    end
    if workbench.isHandFull(bench, pawn) then
      stone.seen = now
      return
    end
    if now - stone.since < PICKUP_TIME then
      return
    end
    -- gone from the hand: the bench took it, or it was put down
    if not inventory.has(stone.id) then
      countPlaced(now)
      return
    end
    if stone.seen and now - stone.seen < HAND_PATIENCE then -- the hand can look empty for a moment
      return
    end
    putDown()
  end

  local function pickUpNext(bench, pawn, now)
    if now < repeatAt then
      return
    end
    -- the game has not let go of the last one yet, or the player has taken a gem in the meantime
    if workbench.isHandFull(bench, pawn) then
      if now - repeatAt >= REPEAT_PATIENCE then
        repeatAt = nil
      end
      return
    end
    M.pickUp()
  end

  function M.watch(bench, pawn, now)
    if M.stone then
      watchStone(bench, pawn, now)
    elseif repeatAt then
      pickUpNext(bench, pawn, now)
    end
  end

  return M
end
