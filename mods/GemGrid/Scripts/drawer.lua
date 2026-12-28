-- Draws a cut from its shape: from above and from the side, as PNG files that the engine can load.
-- Plain Lua, no game objects, no files. draw() is meant to run in a coroutine: it pauses often, so that the game does not stutter.
local M = { VERSION = 2 } -- raise it when the pictures change: players then get new ones
local floor, max, min, sqrt, abs = math.floor, math.max, math.min, math.sqrt, math.abs

---------------------------------------------------------------- PNG, uncompressed
local CRC = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    c = c & 1 == 1 and 0xEDB88320 ~ (c >> 1) or c >> 1
  end
  CRC[i] = c
end
local function chunk(kind, data)
  local s, c = kind .. data, 0xFFFFFFFF
  for i = 1, #s do
    c = CRC[(c ~ s:byte(i)) & 255] ~ (c >> 8)
    if i % 20000 == 0 then
      coroutine.yield()
    end
  end
  return string.pack(">I4", #data) .. s .. string.pack(">I4", (c ~ 0xFFFFFFFF) & 0xFFFFFFFF)
end
local function png(n, pixel) -- pixel(i) gives grey and alpha, 0 to 255
  local rows = {}
  for y = 0, n - 1 do
    local r = { "\0" }
    for x = 0, n - 1 do
      local g, a = pixel(y * n + x)
      r[#r + 1] = string.char(g, g, g, a)
    end
    rows[#rows + 1] = table.concat(r)
    if y % 16 == 15 then
      coroutine.yield()
    end
  end
  local raw, blocks, a, b = table.concat(rows), {}, 1, 0
  for i = 1, #raw do
    a = (a + raw:byte(i)) % 65521
    b = (b + a) % 65521
    if i % 20000 == 0 then
      coroutine.yield()
    end
  end
  for i = 1, #raw, 65535 do
    local part = raw:sub(i, i + 65534)
    blocks[#blocks + 1] = string.pack("<BI2I2", i + 65535 > #raw and 1 or 0, #part, ~#part & 0xFFFF) .. part
  end
  coroutine.yield()
  return "\137PNG\r\n\26\n"
    .. chunk("IHDR", string.pack(">I4I4BBBBB", n, n, 8, 6, 0, 0, 0))
    .. chunk("IDAT", "\120\1" .. table.concat(blocks) .. string.pack(">I4", b << 16 | a))
    .. chunk("IEND", "")
end

---------------------------------------------------------------- the shape
-- Are the upper and the lower half alike? The two halves of the game's ovals differ by up to 1.5 % of the length.
local function mirrored(P, long)
  for _, p in ipairs(P) do
    local found = false
    for _, q in ipairs(P) do
      found = found or (p[1] - q[1]) ^ 2 + (p[2] + q[2]) ^ 2 + (p[3] - q[3]) ^ 2 < (0.04 * long) ^ 2
    end
    if not found then
      return false
    end
  end
  return true
end
-- V: { {x,y,z}, ... }, T: { corner numbers from 0, three for each triangle }. Corners at the same place become one.
local function facets(V, T)
  local lo, hi = { 1e9, 1e9, 1e9 }, { -1e9, -1e9, -1e9 }
  for _, v in ipairs(V) do
    for k = 1, 3 do
      lo[k], hi[k] = min(lo[k], v[k]), max(hi[k], v[k])
    end
  end
  local size, long = { hi[1] - lo[1], hi[2] - lo[2], hi[3] - lo[3] }, 0
  for k = 1, 3 do
    long = max(long, size[k])
  end
  if long <= 0 then
    error("the shape is empty", 0)
  end
  local P, at, ix = {}, {}, {}
  -- the game's shapes point down: turned so that they point up
  for i, v in ipairs(V) do
    local x, y, z = -(v[1] - (lo[1] + hi[1]) / 2), -(v[2] - (lo[2] + hi[2]) / 2), v[3] - (lo[3] + hi[3]) / 2
    local key = floor(x / long * 400 + 0.5) .. "," .. floor(y / long * 400 + 0.5) .. "," .. floor(z / long * 400 + 0.5)
    if not at[key] then
      P[#P + 1] = { x, y, z }
      at[key] = #P
    end
    ix[i] = at[key]
  end
  -- ovals and emeralds that lie on their side are set upright, but not a crown, which is wide and has a top
  if size[1] > size[2] * 1.3 and mirrored(P, long) then
    for _, p in ipairs(P) do
      p[1], p[2] = -p[2], p[1]
    end
  end
  local F, volume = {}, 0
  for i = 1, #T - 2, 3 do
    local a, b, c = ix[T[i] + 1], ix[T[i + 1] + 1], ix[T[i + 2] + 1]
    if a and b and c and a ~= b and b ~= c and a ~= c then
      local p, q, r = P[a], P[b], P[c]
      local ux, uy, uz, vx, vy, vz = q[1] - p[1], q[2] - p[2], q[3] - p[3], r[1] - p[1], r[2] - p[2], r[3] - p[3]
      local nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
      local l = sqrt(nx * nx + ny * ny + nz * nz)
      volume = volume
        + p[1] * (q[2] * r[3] - q[3] * r[2])
        + p[2] * (q[3] * r[1] - q[1] * r[3])
        + p[3] * (q[1] * r[2] - q[2] * r[1])
      if l > 1e-7 * long * long then
        F[#F + 1] = { a, b, c, nx / l, ny / l, nz / l }
      end
    end
  end
  if volume < 0 then
    for _, f in ipairs(F) do
      f[4], f[5], f[6] = -f[4], -f[5], -f[6]
    end
  end
  if #F < 4 or volume == 0 then
    error("the shape has no facets", 0)
  end
  return P, F, max(size[1], size[2]) / (abs(volume) / 6) ^ (1 / 3)
end

-- the same thing seen from the side, its longer side across
local function turned(P, F)
  local p, f = {}, {}
  for i, v in ipairs(P) do
    p[i] = { v[2], v[3], v[1] }
  end
  for i, t in ipairs(F) do
    f[i] = { t[1], t[2], t[3], t[5], t[6], t[4] }
  end
  return p, f
end

---------------------------------------------------------------- drawing
local function render(P, F, n, border)
  local x0, x1, y0, y1 = 1e9, -1e9, 1e9, -1e9
  for _, p in ipairs(P) do
    x0, x1, y0, y1 = min(x0, p[1]), max(x1, p[1]), min(y0, p[2]), max(y1, p[2])
  end
  local scale = (n - 2 * border) / max(x1 - x0, y1 - y0)
  local X, Y = {}, {}
  for i, p in ipairs(P) do
    X[i], Y[i] = n / 2 + (p[1] - (x0 + x1) / 2) * scale, n / 2 - (p[2] - (y0 + y1) / 2) * scale
  end
  local front = {}
  for _, f in ipairs(F) do
    if f[6] > 0.02 then
      front[#front + 1] = { f, P[f[1]][3] + P[f[2]][3] + P[f[3]][3] }
    end
  end
  table.sort(front, function(a, b)
    return a[2] < b[2]
  end)
  -- facets, at twice the size
  local N, tone = 2 * n, {}
  for k, e in ipairs(front) do
    local f = e[1]
    local v = 0.66
      + 0.40 * (-f[4] * 0.55 + f[5] * 0.80)
      + 0.24 * max(0, f[6] - 0.55) / 0.45 * (f[6] > 0.98 and 1 or 0.35)
    v = max(0.36, min(1, v))
    local ax, ay, bx, by, cx, cy = 2 * X[f[1]], 2 * Y[f[1]], 2 * X[f[2]], 2 * Y[f[2]], 2 * X[f[3]], 2 * Y[f[3]]
    local area = (bx - ax) * (cy - ay) - (by - ay) * (cx - ax)
    if abs(area) > 1e-6 then
      if area < 0 then
        bx, by, cx, cy = cx, cy, bx, by
      end
      local e1, e2, e3 =
        0.6 * sqrt((bx - ax) ^ 2 + (by - ay) ^ 2),
        0.6 * sqrt((cx - bx) ^ 2 + (cy - by) ^ 2),
        0.6 * sqrt((ax - cx) ^ 2 + (ay - cy) ^ 2) -- a hair wider: no gaps
      for y = max(0, floor(min(ay, by, cy)) - 1), min(N - 1, floor(max(ay, by, cy)) + 1) do
        local py = y + 0.5
        for x = max(0, floor(min(ax, bx, cx)) - 1), min(N - 1, floor(max(ax, bx, cx)) + 1) do
          local px = x + 0.5
          if
            (bx - ax) * (py - ay) - (by - ay) * (px - ax) >= -e1
            and (cx - bx) * (py - by) - (cy - by) * (px - bx) >= -e2
            and (ax - cx) * (py - cy) - (ay - cy) * (px - cx) >= -e3
          then
            tone[y * N + x] = v
          end
        end
      end
    end
    if k % 12 == 0 then
      coroutine.yield()
    end
  end
  -- edges between facets that do not lie in one plane, and the outline
  local sides = {}
  for _, f in ipairs(F) do
    for _, e in ipairs({ { f[1], f[2] }, { f[2], f[3] }, { f[3], f[1] } }) do
      local a, b = min(e[1], e[2]), max(e[1], e[2])
      local key = a * 100000 + b
      sides[key] = sides[key] or { a, b }
      table.insert(sides[key], f)
    end
  end
  local line, count = {}, 0
  for _, s in pairs(sides) do
    local seen, first, sharp = 0, nil, false
    for i = 3, #s do
      local f = s[i]
      if f[6] > 0.02 then
        seen = seen + 1
        if first then
          if first[4] * f[4] + first[5] * f[5] + first[6] * f[6] < 0.99756 then
            sharp = true
          end
        else
          first = f
        end
      end
    end
    local rim = seen > 0 and (seen < #s - 2 or #s == 3)
    if rim or sharp then
      local half, strength = rim and 1.3 or 0.75, rim and 0.62 or 0.34
      local ax, ay, bx, by = X[s[1]], Y[s[1]], X[s[2]], Y[s[2]]
      local dx, dy = bx - ax, by - ay
      local l2 = max(1e-9, dx * dx + dy * dy)
      for y = max(0, floor(min(ay, by) - 2)), min(n - 1, floor(max(ay, by) + 2)) do
        for x = max(0, floor(min(ax, bx) - 2)), min(n - 1, floor(max(ax, bx) + 2)) do
          local px, py = x + 0.5 - ax, y + 0.5 - ay
          local t = max(0, min(1, (px * dx + py * dy) / l2))
          local d = sqrt((px - t * dx) ^ 2 + (py - t * dy) ^ 2)
          local a = max(0, min(1, half + 0.5 - d)) * strength
          local i = y * n + x
          if a > (line[i] or 0) then
            line[i] = a
          end
        end
      end
      count = count + 1
      if count % 12 == 0 then
        coroutine.yield()
      end
    end
  end
  return function(i)
    local x, y = i % n, i // n
    local sum, k = 0, 0
    for _, j in ipairs({
      2 * y * N + 2 * x,
      2 * y * N + 2 * x + 1,
      (2 * y + 1) * N + 2 * x,
      (2 * y + 1) * N + 2 * x + 1,
    }) do
      if tone[j] then
        sum, k = sum + tone[j], k + 1
      end
    end
    return k > 0 and floor(sum / k * 255 + 0.5) or 0, floor(k / 4 * 255 + 0.5)
  end, function(i)
    return 255, floor((line[i] or 0) * 255 + 0.5)
  end
end

-- Gives the pictures by the end of their names, and the length of the gem's longer side if its volume were 1.
function M.draw(V, T)
  local P, F, long = facets(V, T)
  local base, lines = render(P, F, 128, 5)
  local p, f = turned(P, F)
  local sideBase, sideLines = render(p, f, 64, 3)
  return {
    [""] = png(128, base),
    ["-lines"] = png(128, lines),
    ["-side"] = png(64, sideBase),
    ["-side-lines"] = png(64, sideLines),
  },
    long
end
return M
