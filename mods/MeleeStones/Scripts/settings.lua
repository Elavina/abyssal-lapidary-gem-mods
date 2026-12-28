-- What the player can choose from, and what they chose. The choice is kept in settings.txt in this mod's folder.
return function(game, FOLDER)
  local FILE = FOLDER .. "/settings.txt"
  local SAVED = { "open", "cut", "size", "mineral", "again" }

  local M = {
    open = false, -- the mod's own window, or only the button for it
    cut = 1, -- its index in CUTS
    size = 2, -- its index in SIZES
    mineral = "Diamond", -- the game's own name
    again = true, -- after a stone is placed, pick up the next one
  }

  M.SIZES = { 0.5, 1, 2 } -- grams

  -- method: the name of the cut in the game's files, which is the same in every language
  M.CUTS = {
    { name = "Round Brilliant", picture = "round", method = "FacetMethod_RoundBrilliant" },
    { name = "Princess", picture = "princess", method = "FacetMethod_Princess" },
    { name = "Marquise", picture = "marquise", method = "FacetMethod_Marquise" },
  }

  local function indexIn(list, value, default)
    local index = math.floor(tonumber(value) or default)
    return math.max(1, math.min(#list, index))
  end

  function M.load()
    local file = io.open(FILE, "r")
    if not file then
      return
    end
    for line in file:lines() do
      local key, value = line:match("^(%a+)=([%w_]+)")
      if key == "open" or key == "again" then
        M[key] = value == "true"
      elseif key == "cut" then
        M.cut = indexIn(M.CUTS, value, 1)
      elseif key == "size" then
        M.size = indexIn(M.SIZES, value, 2)
      elseif key == "mineral" then
        M.mineral = value
      end
    end
    file:close()
  end

  function M.save()
    local file = io.open(FILE, "w")
    if not file then
      game.once("settings could not be saved")
      return
    end
    for _, key in ipairs(SAVED) do
      file:write(key, "=", tostring(M[key]), "\n")
    end
    file:close()
  end

  return M
end
