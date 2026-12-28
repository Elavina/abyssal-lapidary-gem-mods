-- Draws a cut from its shape: from above and from the side, as PNG files that the engine can load.
-- Plain Lua, no game objects, no files. draw() is meant to run in a coroutine: it pauses often, so that the game does
-- not stutter.
return function(png, shape)
  local floor, max, min, sqrt, abs = math.floor, math.max, math.min, math.sqrt, math.abs

  local M = { VERSION = 2 } -- raise it when the pictures change: players then get new ones

  local PARTS_AT_ONCE = 12 -- facets or edges, then a pause

  local function isInFront(facet)
    return facet.nz > 0.02
  end

  -- where the points are in a picture of this size, y down
  local function project(points, size, border)
    local left, right, bottom, top = 1e9, -1e9, 1e9, -1e9
    for _, p in ipairs(points) do
      left, right = min(left, p.x), max(right, p.x)
      bottom, top = min(bottom, p.y), max(top, p.y)
    end
    local scale = (size - 2 * border) / max(right - left, top - bottom)
    local X, Y = {}, {}
    for i, p in ipairs(points) do
      X[i] = size / 2 + (p.x - (left + right) / 2) * scale
      Y[i] = size / 2 - (p.y - (bottom + top) / 2) * scale
    end
    return X, Y
  end

  -- the first and the last pixel of a row or column of this many that something from low to high can touch
  local function pixels(low, high, margin, size)
    return max(0, floor(low) - margin), min(size - 1, floor(high) + margin)
  end

  -- the light comes from the upper left; the table, which faces up, is the brightest
  local function toneOf(facet)
    local tone = 0.66
      + 0.40 * (-facet.nx * 0.55 + facet.ny * 0.80)
      + 0.24 * max(0, facet.nz - 0.55) / 0.45 * (facet.nz > 0.98 and 1 or 0.35)
    return max(0.36, min(1, tone))
  end

  -- writes the tone into every pixel of the triangle a, b, c
  local function fillTriangle(tones, size, tone, ax, ay, bx, by, cx, cy)
    local area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
    if abs(area) <= 1e-6 then
      return
    end
    if area < 0 then
      bx, by, cx, cy = cx, cy, bx, by
    end
    -- a hair wider on each side: no gaps
    local edgeAB = -0.6 * sqrt((bx - ax) ^ 2 + (by - ay) ^ 2)
    local edgeBC = -0.6 * sqrt((cx - bx) ^ 2 + (cy - by) ^ 2)
    local edgeCA = -0.6 * sqrt((ax - cx) ^ 2 + (ay - cy) ^ 2)
    local firstX, lastX = pixels(min(ax, bx, cx), max(ax, bx, cx), 1, size)
    local firstY, lastY = pixels(min(ay, by, cy), max(ay, by, cy), 1, size)
    for y = firstY, lastY do
      local py = y + 0.5
      for x = firstX, lastX do
        local px = x + 0.5
        if
          (bx - ax) * (py - ay) - (by - ay) * (px - ax) >= edgeAB
          and (cx - bx) * (py - by) - (cy - by) * (px - bx) >= edgeBC
          and (ax - cx) * (py - cy) - (ay - cy) * (px - cx) >= edgeCA
        then
          tones[y * size + x] = tone
        end
      end
    end
  end

  -- Gives the tones by pixel, at twice the size of the picture. Facets further to the front are drawn later.
  local function paintFacets(points, facets, X, Y, size)
    local front = {}
    for _, facet in ipairs(facets) do
      if isInFront(facet) then
        local height = points[facet.a].z + points[facet.b].z + points[facet.c].z
        front[#front + 1] = { facet = facet, height = height }
      end
    end
    table.sort(front, function(p, q)
      return p.height < q.height
    end)
    local tones = {}
    for i, entry in ipairs(front) do
      local a, b, c = entry.facet.a, entry.facet.b, entry.facet.c
      local tone = toneOf(entry.facet)
      fillTriangle(tones, 2 * size, tone, 2 * X[a], 2 * Y[a], 2 * X[b], 2 * Y[b], 2 * X[c], 2 * Y[c])
      if i % PARTS_AT_ONCE == 0 then
        coroutine.yield()
      end
    end
    return tones
  end

  -- all edges, each with its two points and the facets on both sides
  local function edgesOf(facets)
    local edges = {}
    for _, facet in ipairs(facets) do
      for _, ends in ipairs({ { facet.a, facet.b }, { facet.b, facet.c }, { facet.c, facet.a } }) do
        local from, to = min(ends[1], ends[2]), max(ends[1], ends[2])
        local key = from * 100000 + to
        edges[key] = edges[key] or { from = from, to = to, facets = {} }
        table.insert(edges[key].facets, facet)
      end
    end
    return edges
  end

  -- Is this edge part of the outline? If not: is it seen, between facets that do not lie in one plane?
  local function kindOf(edge)
    local seen, first, isSharp = 0, nil, false
    for _, facet in ipairs(edge.facets) do
      if isInFront(facet) then
        seen = seen + 1
        if not first then
          first = facet
        elseif first.nx * facet.nx + first.ny * facet.ny + first.nz * facet.nz < 0.99756 then
          isSharp = true
        end
      end
    end
    local isOutline = seen > 0 and (seen < #edge.facets or #edge.facets == 1)
    return isOutline, isSharp
  end

  -- makes the pixels along the line from a to b at least this strong
  local function drawLine(strengths, size, halfWidth, strength, ax, ay, bx, by)
    local dx, dy = bx - ax, by - ay
    local lengthSquared = max(1e-9, dx * dx + dy * dy)
    local firstX, lastX = pixels(min(ax, bx), max(ax, bx), 2, size)
    local firstY, lastY = pixels(min(ay, by), max(ay, by), 2, size)
    for y = firstY, lastY do
      for x = firstX, lastX do
        local px, py = x + 0.5 - ax, y + 0.5 - ay
        local along = max(0, min(1, (px * dx + py * dy) / lengthSquared))
        local distance = sqrt((px - along * dx) ^ 2 + (py - along * dy) ^ 2)
        local value = max(0, min(1, halfWidth + 0.5 - distance)) * strength
        local i = y * size + x
        if value > (strengths[i] or 0) then
          strengths[i] = value
        end
      end
    end
  end

  -- gives the strength of the lines by pixel
  local function paintEdges(facets, X, Y, size)
    local strengths, count = {}, 0
    for _, edge in pairs(edgesOf(facets)) do
      local isOutline, isSharp = kindOf(edge)
      if isOutline or isSharp then
        local halfWidth, strength = 0.75, 0.34
        if isOutline then
          halfWidth, strength = 1.3, 0.62
        end
        drawLine(strengths, size, halfWidth, strength, X[edge.from], Y[edge.from], X[edge.to], Y[edge.to])
        count = count + 1
        if count % PARTS_AT_ONCE == 0 then
          coroutine.yield()
        end
      end
    end
    return strengths
  end

  -- gives the pixels of the two pictures for png.lua: the facets, and the lines over them
  local function render(points, facets, size, border)
    local X, Y = project(points, size, border)
    local tones = paintFacets(points, facets, X, Y, size)
    local strengths = paintEdges(facets, X, Y, size)

    local function facetPixel(x, y)
      local sum, count = 0, 0
      local corner = 2 * y * 2 * size + 2 * x -- the first of the four tones that make up this pixel
      for _, i in ipairs({ corner, corner + 1, corner + 2 * size, corner + 2 * size + 1 }) do
        if tones[i] then
          sum, count = sum + tones[i], count + 1
        end
      end
      if count == 0 then
        return 0, 0
      end
      return floor(sum / count * 255 + 0.5), floor(count / 4 * 255 + 0.5)
    end
    local function linePixel(x, y)
      return 255, floor((strengths[y * size + x] or 0) * 255 + 0.5)
    end
    return facetPixel, linePixel
  end

  -- Gives the pictures by the end of their names, and the length of the gem's longer side if its volume were 1.
  function M.draw(corners, triangles)
    local points, facets, length = shape.read(corners, triangles)
    local top, topLines = render(points, facets, 128, 5)
    local sidePoints, sideFacets = shape.fromTheSide(points, facets)
    local side, sideLines = render(sidePoints, sideFacets, 64, 3)
    local pictures = {
      [""] = png.encode(128, top),
      ["-lines"] = png.encode(128, topLines),
      ["-side"] = png.encode(64, side),
      ["-side-lines"] = png.encode(64, sideLines),
    }
    return pictures, length
  end

  return M
end
