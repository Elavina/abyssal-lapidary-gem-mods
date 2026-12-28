-- The pictures of cuts: which of them there are, and drawing the missing ones in the background, into icons/cut-*.
return function(game, FOLDER, ENGINE_FOLDER, drawer, gems)
  local alive, log = game.alive, game.log

  local DRAW_TIME = 0.004 -- seconds of a frame for drawing
  local LOOK_EVERY = 5 -- seconds between two looks for cuts without a picture
  -- shown until the picture of a cut is ready; half of the game's cuts are longer
  local NEUTRAL, NEUTRAL_LENGTH = "ui-gem", 2
  -- the files of a picture; each end comes before those it ends in itself
  local PARTS = { "-side-lines", "-side", "-lines", "" }

  local M = {}

  ---------------------------------------------------------------- the files

  local lengths = {} -- by picture: the longer side of such a gem if its volume were 1, or false while it is not drawn

  local function fileOf(name)
    return FOLDER .. "/icons/" .. name
  end

  local function pictureName(cut)
    local plain = cut:gsub("[^%w]", function(character)
      return string.format("%02x", character:byte())
    end)
    return "cut-" .. plain
  end

  -- The note beside a picture is written last, and names the version of the drawing and the length.
  local function readNote(name)
    local file = io.open(fileOf(name .. ".txt"), "r")
    if not file then
      return false
    end
    local version, length = (file:read("l") or ""):match("^(%d+) ([%d.]+)$")
    file:close()
    return tonumber(version) == drawer.VERSION and tonumber(length) or false
  end

  local function save(file, data)
    local f = io.open(fileOf(file), "wb")
    if not f then
      return false
    end
    local written = f:write(data)
    return f:close() and written
  end

  -- the picture to show for a cut, and the length that goes with it
  function M.of(cut)
    local name = pictureName(cut)
    if lengths[name] == nil then
      lengths[name] = readNote(name)
    end
    if lengths[name] then
      return name, lengths[name]
    end
    return NEUTRAL, NEUTRAL_LENGTH
  end

  -- "cut-Pear-side-lines" > "cut-Pear", "-side-lines"
  local function splitName(file)
    for _, part in ipairs(PARTS) do
      if file:sub(#file - #part + 1) == part then
        return file:sub(1, #file - #part), part
      end
    end
  end

  -- What to show for a picture that cannot be read, or nil if it is one of the mod's own.
  function M.insteadOf(file)
    local name, part = splitName(file)
    if name:find("^ui%-") then
      return
    end
    game.once("picture cannot be read: " .. file .. ". A plain one is shown instead.")
    os.remove(fileOf(name .. ".txt")) -- so that it is drawn again
    lengths[name] = false
    return NEUTRAL .. part
  end

  ---------------------------------------------------------------- drawing

  -- The picture that is being drawn. It has only numbers in it and nothing of the game, so it goes on after a new level
  -- is loaded.
  local job
  local nextLook = 0
  local drawnCount = 0 -- since the last line in the log
  local tried = {} -- cuts drawn since the game was started, well or not: none is drawn twice
  local unwritable = false

  -- A cut that has no picture yet, those of the player's gems first. The game is asked each time; nothing of its answer
  -- is kept.
  local function nextCut(panel)
    local own = {}
    for _, id in ipairs(panel and panel.ids or {}) do
      local gem = gems.get(id)
      if gem then
        own[gem.cut] = true
      end
    end
    local other
    for _, method in ipairs(FindAllOf("BPPDA_Item_FacetMethod_C") or {}) do
      local cut = alive(method) and gems.cutName(method)
      if cut and not cut:find("^Default__") and not tried[cut] and M.of(cut) == NEUTRAL then
        if own[cut] then
          return method, cut
        end
        other = other or method
      end
    end
    if other then
      return other, gems.cutName(other)
    end
  end

  -- the shape of a cut from the game's files, as drawer.lua takes it
  local function shapeOf(method)
    local mesh = method.FacetReferenceMesh
    if not alive(mesh) then
      error("the game has no shape of it", 0)
    end
    local library = game.find("/Script/ProceduralMeshComponent.Default__KismetProceduralMeshLibrary")
    local vertices, indices = {}, {}
    library:GetSectionFromStaticMesh(mesh, 0, 0, vertices, indices, {}, {}, {})
    local corners, triangles = {}, {}
    for i, vertex in ipairs(vertices) do
      local v = vertex:get()
      corners[i] = { v.X, v.Y, v.Z }
    end
    for i, index in ipairs(indices) do
      triangles[i] = index:get()
    end
    return corners, triangles
  end

  -- gives the length, or nothing if the files cannot be written
  local function drawFiles(name, corners, triangles)
    local pictures, length = drawer.draw(corners, triangles)
    local ok = true
    for _, part in ipairs(PARTS) do
      ok = ok and save(name .. part .. ".png", pictures[part])
      coroutine.yield()
    end
    if ok and save(name .. ".txt", string.format("%d %.3f\n", drawer.VERSION, length)) then
      return length
    end
    for _, part in ipairs(PARTS) do
      os.remove(fileOf(name .. part .. ".png"))
    end
    os.remove(fileOf(name .. ".txt"))
  end

  local function startJob(now, panel)
    if unwritable or now < nextLook then
      return
    end
    nextLook = now + LOOK_EVERY
    local method, cut = nextCut(panel)
    if not method then
      if drawnCount > 0 then
        log("drew pictures of " .. drawnCount .. " cuts")
        drawnCount = 0
      end
      return
    end
    nextLook = 0
    tried[cut] = true
    local ok, corners, triangles = pcall(shapeOf, method)
    if not ok then
      log("no picture of the cut " .. cut .. ": " .. tostring(corners))
      return
    end
    local name = pictureName(cut)
    job = {
      cut = cut,
      name = name,
      run = coroutine.create(function()
        return drawFiles(name, corners, triangles)
      end),
    }
  end

  local function finishJob(length, panel)
    if not length then
      unwritable = true
      log(
        "pictures of cuts cannot be saved in " .. ENGINE_FOLDER .. ". Is the disk full? Plain ones are shown instead."
      )
      return
    end
    lengths[job.name] = length
    drawnCount = drawnCount + 1
    if panel then
      for _, part in ipairs(PARTS) do
        panel.pictures[job.name .. part] = nil -- may be a plain one, shown instead of a damaged one
      end
      panel.dirty = true
    end
  end

  -- Draws for a part of this frame. panel: the open one, or nil
  function M.draw(now, panel)
    local stop = os.clock() + DRAW_TIME
    if not job then
      startJob(now, panel)
    end
    while job and os.clock() < stop do
      local ok, result = coroutine.resume(job.run)
      if not ok then
        log("no picture of the cut " .. job.cut .. ": " .. tostring(result))
        job = nil
      elseif coroutine.status(job.run) == "dead" then
        finishJob(result, panel)
        job = nil
      end
    end
  end

  return M
end
