-- The shape of a cut: makes points and facets of the corners and triangles in the game's files. Plain Lua, no game
-- objects.
local floor, max, min, sqrt, abs = math.floor, math.max, math.min, math.sqrt, math.abs

local M = {}

-- the middle, size and longest side of the box around these corners, each { x, y, z }
local function measure(corners)
  local low, high = { 1e9, 1e9, 1e9 }, { -1e9, -1e9, -1e9 }
  for _, corner in ipairs(corners) do
    for axis = 1, 3 do
      low[axis] = min(low[axis], corner[axis])
      high[axis] = max(high[axis], corner[axis])
    end
  end
  local middle, size = {}, {}
  for axis = 1, 3 do
    middle[axis] = (low[axis] + high[axis]) / 2
    size[axis] = high[axis] - low[axis]
  end
  return middle, size, max(0, size[1], size[2], size[3])
end

-- Gives the points of the shape, those at the same place as one, and for each corner the number of its point.
-- The game's shapes point down: turned so that they point up.
local function mergeCorners(corners, middle, long)
  local points, numberAt, numbers = {}, {}, {}
  local function rounded(v)
    return floor(v / long * 400 + 0.5)
  end
  for i, corner in ipairs(corners) do
    local x, y, z = -(corner[1] - middle[1]), -(corner[2] - middle[2]), corner[3] - middle[3]
    local place = rounded(x) .. "," .. rounded(y) .. "," .. rounded(z)
    if not numberAt[place] then
      points[#points + 1] = { x = x, y = y, z = z }
      numberAt[place] = #points
    end
    numbers[i] = numberAt[place]
  end
  return points, numbers
end

-- Are the upper and the lower half alike? The two halves of the game's ovals differ by up to 1.5 % of the length.
local function isMirrored(points, long)
  for _, p in ipairs(points) do
    local found = false
    for _, q in ipairs(points) do
      if (p.x - q.x) ^ 2 + (p.y + q.y) ^ 2 + (p.z - q.z) ^ 2 < (0.04 * long) ^ 2 then
        found = true
        break
      end
    end
    if not found then
      return false
    end
  end
  return true
end

-- Gives the facets, each with the numbers of its points (a, b, c) and the direction it faces (nx, ny, nz), and the
-- volume.
local function facetsOf(points, numbers, triangles, long)
  local facets, volume = {}, 0
  for i = 1, #triangles - 2, 3 do
    local a, b, c = numbers[triangles[i] + 1], numbers[triangles[i + 1] + 1], numbers[triangles[i + 2] + 1]
    if a and b and c and a ~= b and b ~= c and a ~= c then
      local p, q, r = points[a], points[b], points[c]
      local ux, uy, uz = q.x - p.x, q.y - p.y, q.z - p.z
      local vx, vy, vz = r.x - p.x, r.y - p.y, r.z - p.z
      local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
      local length = sqrt(nx * nx + ny * ny + nz * nz)
      volume = volume + p.x * (q.y * r.z - q.z * r.y) + p.y * (q.z * r.x - q.x * r.z) + p.z * (q.x * r.y - q.y * r.x)
      if length > 1e-7 * long * long then
        facets[#facets + 1] = { a = a, b = b, c = c, nx = nx / length, ny = ny / length, nz = nz / length }
      end
    end
  end
  if volume < 0 then -- inside out
    for _, facet in ipairs(facets) do
      facet.nx, facet.ny, facet.nz = -facet.nx, -facet.ny, -facet.nz
    end
  end
  return facets, abs(volume) / 6
end

-- corners: { { x, y, z }, ... }; triangles: { numbers of corners from 0, three for each triangle }
-- Gives points, facets, and the length of the longer side if the volume were 1.
function M.read(corners, triangles)
  local middle, size, long = measure(corners)
  if long <= 0 then
    error("the shape is empty", 0)
  end
  local points, numbers = mergeCorners(corners, middle, long)
  -- ovals and emeralds that lie on their side are set upright, but not a crown, which is wide and has a top
  if size[1] > size[2] * 1.3 and isMirrored(points, long) then
    for _, p in ipairs(points) do
      p.x, p.y = -p.y, p.x
    end
  end
  local facets, volume = facetsOf(points, numbers, triangles, long)
  if #facets < 4 or volume == 0 then
    error("the shape has no facets", 0)
  end
  return points, facets, max(size[1], size[2]) / volume ^ (1 / 3)
end

-- the same thing seen from the side, its longer side across
function M.fromTheSide(points, facets)
  local turnedPoints, turnedFacets = {}, {}
  for i, p in ipairs(points) do
    turnedPoints[i] = { x = p.y, y = p.z, z = p.x }
  end
  for i, f in ipairs(facets) do
    turnedFacets[i] = { a = f.a, b = f.b, c = f.c, nx = f.ny, ny = f.nz, nz = f.nx }
  end
  return turnedPoints, turnedFacets
end

return M
