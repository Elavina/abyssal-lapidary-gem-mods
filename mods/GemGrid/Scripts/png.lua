-- Writes PNG files, uncompressed. Plain Lua, meant to run in a coroutine: it pauses often, so that the game does not
-- stutter.
local M = {}

local BYTES_AT_ONCE = 20000 -- then a pause

local CRC = {}
for i = 0, 255 do
  local c = i
  for _ = 1, 8 do
    if c & 1 == 1 then
      c = 0xEDB88320 ~ (c >> 1)
    else
      c = c >> 1
    end
  end
  CRC[i] = c
end

local function chunk(kind, data)
  local content, crc = kind .. data, 0xFFFFFFFF
  for i = 1, #content do
    crc = CRC[(crc ~ content:byte(i)) & 255] ~ (crc >> 8)
    if i % BYTES_AT_ONCE == 0 then
      coroutine.yield()
    end
  end
  return string.pack(">I4", #data) .. content .. string.pack(">I4", (crc ~ 0xFFFFFFFF) & 0xFFFFFFFF)
end

local function adler32(data)
  local a, b = 1, 0
  for i = 1, #data do
    a = (a + data:byte(i)) % 65521
    b = (b + a) % 65521
    if i % BYTES_AT_ONCE == 0 then
      coroutine.yield()
    end
  end
  return b << 16 | a
end

-- in the format of zlib, but as it is: blocks of up to 65535 bytes, the last one marked with a 1
local function stored(data)
  local checksum = adler32(data)
  local blocks = {}
  for i = 1, #data, 65535 do
    local block = data:sub(i, i + 65534)
    local last = i + 65535 > #data and 1 or 0
    blocks[#blocks + 1] = string.pack("<BI2I2", last, #block, ~#block & 0xFFFF) .. block
  end
  return "\120\1" .. table.concat(blocks) .. string.pack(">I4", checksum)
end

-- Gives the file of a picture of size x size. pixel(x, y) gives grey and alpha, 0 to 255.
function M.encode(size, pixel)
  local rows = {}
  for y = 0, size - 1 do
    local row = { "\0" }
    for x = 0, size - 1 do
      local grey, alpha = pixel(x, y)
      row[#row + 1] = string.char(grey, grey, grey, alpha)
    end
    rows[#rows + 1] = table.concat(row)
    if y % 16 == 15 then
      coroutine.yield()
    end
  end
  local data = stored(table.concat(rows))
  coroutine.yield()
  return "\137PNG\r\n\26\n"
    .. chunk("IHDR", string.pack(">I4I4BBBBB", size, size, 8, 6, 0, 0, 0))
    .. chunk("IDAT", data)
    .. chunk("IEND", "")
end

return M
