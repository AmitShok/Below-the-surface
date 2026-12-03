-- New monsters for Below the Surface, in the Ninja Adventure monster sheet
-- format: 64x64, columns = facing (down, up, left, right), rows = 4 walk
-- frames of 16x16. Drawn with the shared raster kit.
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_enemies.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")
local R = require("raster")

L.palette["1"] = "2e080f"
L.palette["2"] = "560c18"
L.palette["3"] = "861222"
L.palette["4"] = "b52234"
L.palette["5"] = "b8505a"
L.palette["6"] = "e3d6c0"
L.palette["7"] = "d98088"
L.palette["9"] = "3d2a3a"

local DOWN, UP, LEFT, RIGHT = 0, 1, 2, 3

-- Bloater: a swollen pustule sac on stubby legs. It swells as it walks.
local function bloater(dir, f)
  local c = R.canvas(16, 16)
  local swell = (f % 2 == 0) and 0 or 0.5
  local step = (f % 2 == 0) and 0 or 1
  R.line(c, 5, 12, 4 - step, 14, "3", 1)
  R.line(c, 10, 12, 11 + step, 14, "3", 1)
  R.circle(c, 7.5, 8, 5.2 + swell, "5")
  R.shade(c, { ["5"] = { "7", "3" } })
  -- Pustules.
  R.set(c, 5, 6, "4"); R.set(c, 10, 9, "4"); R.set(c, 8, 4, "4")
  R.set(c, 6, 10, "6")
  if dir ~= UP then
    local ex = (dir == LEFT) and -2 or ((dir == RIGHT) and 2 or 0)
    R.set(c, 6 + ex, 8, "k"); R.set(c, 9 + ex, 8, "k")
    R.line(c, 6 + ex, 10, 9 + ex, 10, "1", 1)
  end
  R.outline(c)
  return c
end

-- Crawler: a skinless thing on too many legs.
local crawler
crawler = function(dir, f)
  if dir == RIGHT then return R.mirror(crawler(LEFT, f)) end
  local c = R.canvas(16, 16)
  local horizontal = (dir == LEFT or dir == RIGHT)
  local legs = (f % 2 == 0) and 1 or -1
  if horizontal then
    for i = 0, 3 do
      local x = 4 + i * 2.5
      R.line(c, x, 10, x + legs * ((i % 2 == 0) and 1 or -1), 13, "2", 1)
      R.line(c, x, 8, x - legs * ((i % 2 == 0) and 1 or -1), 5, "2", 1)
    end
    R.ellipse(c, 7.5, 9, 5.5, 2.6, "4")
  else
    for i = 0, 3 do
      local y = 5 + i * 2.3
      R.line(c, 7, y, 4 - legs * ((i % 2 == 0) and 1 or -1), y + 1, "2", 1)
      R.line(c, 9, y, 12 + legs * ((i % 2 == 0) and 1 or -1), y + 1, "2", 1)
    end
    R.ellipse(c, 8, 9, 2.8, 5, "4")
  end
  R.shade(c, { ["4"] = { "7", "3" } })
  -- Teeth / eyes at the front.
  if dir == LEFT then R.set(c, 2, 9, "6"); R.set(c, 3, 8, "Y") end
  if dir == DOWN then R.set(c, 8, 13, "6"); R.set(c, 7, 12, "Y"); R.set(c, 9, 12, "Y") end
  if dir == UP then R.set(c, 8, 5, "3") end
  R.outline(c)
  return c
end

-- Warden: a hooded keeper with a lantern; it floats.
local function warden(dir, f)
  local c = R.canvas(16, 16)
  local bob = (f == 1 or f == 2) and -1 or 0
  for y = 5, 13 do
    local half = 1.5 + (y - 5) * 0.45
    R.line(c, 8 - half, y + bob, 8 + half, y + bob, "u", 1)
  end
  R.circle(c, 8, 4 + bob, 3, "u")
  R.shade(c, { u = { "U", "9" } })
  -- Lantern on the side it faces (or the right when facing you).
  local lx = (dir == LEFT) and 2 or 13
  if dir ~= UP then
    R.line(c, lx, 6 + bob, lx, 8 + bob, "a", 1)
    R.rect(c, lx - 1, 9 + bob, lx + 1, 11 + bob, "z")
    R.set(c, lx, 10 + bob, "w")
    -- The face: a dark hood with two small eyes.
    if dir == DOWN then
      R.rect(c, 7, 4 + bob, 9, 5 + bob, "k")
      R.set(c, 7, 4 + bob, "Y"); R.set(c, 9, 4 + bob, "Y")
    else
      local fx = (dir == LEFT) and 6 or 10
      R.set(c, fx, 4 + bob, "k"); R.set(c, fx, 5 + bob, "k")
      R.set(c, fx, 4 + bob, "Y")
    end
  end
  R.outline(c)
  return c
end

-- Stalker: a tall thin shadow with long arms and red eyes.
local function stalker(dir, f)
  local c = R.canvas(16, 16)
  local stride = ({ 0, 1, 0, -1 })[f + 1]
  R.line(c, 7, 11, 6 + stride, 15, "9", 1)
  R.line(c, 9, 11, 10 - stride, 15, "9", 1)
  R.rect(c, 6, 5, 10, 11, "9")
  R.circle(c, 8, 3.5, 2.5, "9")
  -- Arms that hang too low.
  R.line(c, 5, 6, 4 - stride * 0.5, 13, "9", 1)
  R.line(c, 11, 6, 12 + stride * 0.5, 13, "9", 1)
  R.shade(c, { ["9"] = { "d", "k" } })
  if dir ~= UP then
    local ex = (dir == LEFT) and -1 or ((dir == RIGHT) and 1 or 0)
    R.set(c, 7 + ex, 3, "R"); R.set(c, 9 + ex, 3, "R")
  end
  R.outline(c)
  return c
end

local function sheet(painter)
  local rows = {}
  for f = 0, 3 do
    local row = {}
    for dir = 0, 3 do row[#row + 1] = painter(dir, f) end
    rows[#rows + 1] = row
  end
  return rows
end

for name, painter in pairs({ bloater = bloater, crawler = crawler, warden = warden, stalker = stalker }) do
  R.save_sheet(sheet(painter), root .. "/assets/art/monsters/" .. name .. ".png", root .. "/art_src/monsters/" .. name .. ".aseprite")
end
print("monsters built")
