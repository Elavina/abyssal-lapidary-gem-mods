-- What the player has chosen, kept in settings.txt in the mod's folder.
return function(game, FOLDER)
  local FILE = FOLDER .. "/settings.txt"
  local ORDER = { "open", "cols", "invopen", "invcols", "group", "sort", "small", "tab" } -- of the lines in the file

  local M = {
    SMALL = 12, -- grams: the button "Under 12 g" shows only gems lighter than this
    -- how many columns the panel can have
    COLUMNS = { cols = { min = 4, max = 18 }, invcols = { min = 4, max = 6 } },
  }

  -- by their names in the file; those with "inv" are for the inventory, the others of that name for the bench
  M.values = {
    open = true,
    cols = 5,
    invopen = true,
    invcols = 6,
    tab = "gems",
    group = "colour",
    sort = "heavy",
    small = false,
  }

  local SWITCHES = { open = true, invopen = true, small = true }
  local CHOICES = {
    tab = { gems = true, paste = true },
    group = { colour = true, cut = true, none = true },
    sort = { heavy = true, light = true, quality = true, price = true },
  }

  function M.load()
    local file = io.open(FILE, "r")
    if not file then
      return
    end
    for line in file:lines() do
      local key, value = line:match("^(%a+)=(%w+)")
      local columns, choices = M.COLUMNS[key], CHOICES[key]
      if columns then
        local number = math.floor(tonumber(value) or M.values[key])
        M.values[key] = math.max(columns.min, math.min(columns.max, number))
      elseif SWITCHES[key] then
        M.values[key] = value == "true"
      elseif choices and choices[value] then
        M.values[key] = value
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
    for _, key in ipairs(ORDER) do
      file:write(key, "=", tostring(M.values[key]), "\n")
    end
    file:close()
  end

  return M
end
