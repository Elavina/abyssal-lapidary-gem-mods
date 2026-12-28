-- What the mod GemGrid says about itself: whether it is there, and where its tab for the stones is.
return function(game)
  local M = {}

  function M.isThere()
    return game.present("GemGrid")
  end

  -- The room for the stones, on a page of 1920 x 1080: x, y, w, h, scale, alpha (how see-through), and born (when the
  -- panel was built). Nothing if another tab is open.
  function M.tab()
    local said = tostring(game.ask("GemGrid.dock") or "")
    local values = { said:match("^(%S+) (%S+) (%S+) (%S+) (%S+) (%S+) (%S+)$") }
    if #values < 7 then
      return nil
    end
    for i, value in ipairs(values) do
      values[i] = tonumber(value)
    end
    local x, y, w, h, scale, alpha, born = table.unpack(values, 1, 7)
    return { x = x, y = y, w = w, h = h, scale = scale, alpha = alpha, born = born }
  end

  return M
end
