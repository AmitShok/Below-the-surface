-- New bosses for Below the Surface, drawn procedurally at the Ninja
-- Adventure density: filled shapes, top-lit shading, then a 1px dark
-- outline, so they sit next to the pack's own giants. Each boss is a
-- horizontal strip of animation frames (idle; some also have a move strip).
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_bosses.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

L.palette["1"] = "2e080f" -- gullet black-red
L.palette["2"] = "560c18" -- dark blood
L.palette["3"] = "861222" -- blood
L.palette["4"] = "b52234" -- wet red
L.palette["5"] = "b8505a" -- flesh
L.palette["6"] = "e3d6c0" -- bone
L.palette["7"] = "d98088" -- flesh light
L.palette["8"] = "8c7e6c" -- bone shadow
L.palette["9"] = "3d2a3a" -- bruise

-- Canvas -----------------------------------------------------------------

local function canvas(w, h)
  return { w = w, h = h, px = {} }
end

local function set(c, x, y, k)
  x = math.floor(x + 0.5)
  y = math.floor(y + 0.5)
  if x < 1 or y < 1 or x > c.w - 2 or y > c.h - 2 then return end
  c.px[y * c.w + x] = k
end

local function get(c, x, y)
  if x < 0 or y < 0 or x >= c.w or y >= c.h then return nil end
  return c.px[y * c.w + x]
end

local function ellipse(c, cx, cy, rx, ry, k)
  for y = math.floor(cy - ry), math.ceil(cy + ry) do
    for x = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx = (x - cx) / math.max(rx, 0.5)
      local dy = (y - cy) / math.max(ry, 0.5)
      if dx * dx + dy * dy <= 1.0 then set(c, x, y, k) end
    end
  end
end

local function circle(c, cx, cy, r, k) ellipse(c, cx, cy, r, r, k) end

local function line(c, x0, y0, x1, y1, k, th)
  th = th or 1
  local steps = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1) * 2
  for i = 0, steps do
    local t = i / steps
    local x = x0 + (x1 - x0) * t
    local y = y0 + (y1 - y0) * t
    if th <= 1 then set(c, x, y, k) else circle(c, x, y, (th - 1) * 0.5, k) end
  end
end

local function rect(c, x0, y0, x1, y1, k)
  for y = y0, y1 do for x = x0, x1 do set(c, x, y, k) end end
end

-- Top-lit shading: for each material key, the top edge gets `light`, the
-- bottom two rows `dark`.
local function shade(c, mats)
  local out = {}
  for y = 0, c.h - 1 do
    for x = 0, c.w - 1 do
      local k = get(c, x, y)
      local m = k and mats[k]
      if m then
        if get(c, x, y - 1) ~= k then
          out[y * c.w + x] = m[1]
        elseif get(c, x, y + 1) ~= k or get(c, x, y + 2) ~= k then
          out[y * c.w + x] = m[2]
        end
      end
    end
  end
  for i, k in pairs(out) do c.px[i] = k end
end

local function outline(c)
  local add = {}
  for y = 0, c.h - 1 do
    for x = 0, c.w - 1 do
      if not get(c, x, y) then
        local n = get(c, x - 1, y) or get(c, x + 1, y) or get(c, x, y - 1) or get(c, x, y + 1)
        if n and n ~= "k" then add[y * c.w + x] = true end
      end
    end
  end
  for i in pairs(add) do c.px[i] = "k" end
end

local function save_strip(frames, name)
  local w, h = frames[1].w, frames[1].h
  L.save_drawn(w * #frames, h, root .. "/assets/art/bosses/" .. name .. ".png", root .. "/art_src/bosses/" .. name .. ".aseprite", function(image)
    for i, c in ipairs(frames) do
      for y = 0, h - 1 do
        for x = 0, w - 1 do
          local k = c.px[y * w + x]
          if k then image:drawPixel((i - 1) * w + x, y, L.color(L.palette[k])) end
        end
      end
    end
  end)
end

-- Brood Mother: a bloated spider queen with egg sacs ----------------------

local function brood(frame, walking)
  local c = canvas(56, 42)
  local breathe = (frame % 2 == 0) and 0 or 1
  -- Legs first (behind the body).
  for side = 0, 1 do
    for i = 0, 3 do
      local phase = ((i + frame + side) % 2 == 0) and 1 or -1
      local swing = walking and phase * 2 or phase * 0.5
      -- Spider legs arch high above the body, then down to the floor.
      local bx = 20 + i * 7
      local by = 22
      local kx = bx - 7 + i * 2 + swing + side * 3
      local ky = 5 + side * 3 + math.abs(i - 1.5)
      local fx = bx - 12 + i * 5 + swing * 2 + side * 4
      local fy = 39
      line(c, bx, by, kx, ky, side == 0 and "u" or "9", 2)
      line(c, kx, ky, fx, fy, side == 0 and "u" or "9", 1)
    end
  end
  ellipse(c, 33, 23 - breathe * 0.5, 15 + breathe, 11 + breathe, "U")
  ellipse(c, 14, 26, 7, 6, "U")
  shade(c, { U = { "v", "u" } })
  -- Egg sacs on the back, pulsing.
  for _, e in ipairs({ { 26, 12 }, { 33, 10 }, { 40, 13 }, { 36, 17 } }) do
    circle(c, e[1], e[2] - breathe * 0.5, 2.6 + ((frame + e[1]) % 3 == 0 and 0.6 or 0), "7")
    set(c, e[1] - 1, e[2] - 1, "w")
  end
  -- A cluster of red eyes and fangs.
  for _, p in ipairs({ { 10, 24 }, { 12, 23 }, { 14, 24 }, { 11, 26 }, { 13, 26 } }) do set(c, p[1], p[2], "R") end
  line(c, 9, 30, 8, 33 + breathe, "6", 1)
  line(c, 13, 31, 13, 34 + breathe, "6", 1)
  -- Stripes.
  line(c, 30, 26, 34, 30, "9", 1)
  line(c, 36, 25, 40, 29, "9", 1)
  outline(c)
  return c
end

-- Bone Colossus: a giant skull on a ribcage --------------------------------

local function colossus(frame)
  local c = canvas(50, 52)
  local jaw = ({ 0, 1, 2, 1 })[frame + 1]
  local sway = ({ 0, 1, 0, -1 })[frame + 1]
  -- Arms (behind).
  line(c, 13, 33, 6 + sway, 43, "6", 3)
  line(c, 6 + sway, 43, 9 + sway, 49, "6", 2)
  line(c, 37, 33, 44 - sway, 43, "6", 3)
  line(c, 44 - sway, 43, 41 - sway, 49, "6", 2)
  -- Spine and ribs.
  line(c, 25, 30, 25, 48, "6", 3)
  for i, y in ipairs({ 33, 37, 41 }) do
    local reach = 11 - i
    line(c, 25, y, 25 - reach, y + 3, "6", 2)
    line(c, 25, y, 25 + reach, y + 3, "6", 2)
  end
  -- Skull.
  ellipse(c, 25, 16, 14, 13, "6")
  rect(c, 17, 25, 33, 28 + jaw, "6")
  shade(c, { ["6"] = { "w", "8" } })
  -- Sockets, burning pupils, nose, teeth.
  ellipse(c, 19, 16, 3.5, 4, "k")
  ellipse(c, 31, 16, 3.5, 4, "k")
  local glow = (frame % 2 == 0) and "R" or "4"
  set(c, 19, 17, glow); set(c, 20, 17, glow)
  set(c, 31, 17, glow); set(c, 30, 17, glow)
  line(c, 24, 21, 26, 21, "k", 1)
  set(c, 25, 22, "k")
  line(c, 17, 25 + jaw, 33, 25 + jaw, "k", 1)
  for x = 18, 32, 3 do line(c, x, 25, x, 26 + jaw, "k", 1) end
  -- Cracks.
  line(c, 25, 4, 22, 9, "8", 1)
  line(c, 22, 9, 23, 12, "8", 1)
  outline(c)
  return c
end

-- The Drowned One: a one-eyed tentacled horror (floats) ---------------------

local function drowned(frame)
  local c = canvas(54, 52)
  for i = 0, 5 do
    local base = 15 + i * 5
    local prev_x, prev_y = base, 26
    for y = 27, 48 do
      local wave = math.sin(y * 0.45 + frame * 1.57 + i * 1.3) * (2 + (y - 26) * 0.12)
      local x = base + wave + (i - 2.5) * (y - 26) * 0.18
      line(c, prev_x, prev_y, x, y, "t", (y < 38) and 3 or 2)
      prev_x, prev_y = x, y
    end
  end
  ellipse(c, 27, 19, 15, 13, "c")
  shade(c, { c = { "C", "t" }, t = { "c", "n" } })
  -- Barnacles.
  for _, p in ipairs({ { 16, 14 }, { 38, 12 }, { 35, 24 }, { 18, 24 } }) do set(c, p[1], p[2], "6") end
  -- The eye: blinks on frame 3.
  if frame == 3 then
    line(c, 21, 18, 33, 18, "k", 1)
  else
    ellipse(c, 27, 18, 6.5, 5.5, "w")
    circle(c, 27, 18, 3.2, "Y")
    line(c, 27, 16, 27, 20, "k", 1)
    set(c, 25, 16, "w")
  end
  outline(c)
  return c
end

-- The Flesh Amalgam: a pulsing heap of flesh and eyes -----------------------

local function amalgam(frame)
  local c = canvas(58, 50)
  local p = ({ 0, 0.6, 1, 0.6 })[frame + 1]
  for _, b in ipairs({ { 29, 30, 15 }, { 18, 23, 9 }, { 40, 21, 10 }, { 29, 14, 8 }, { 42, 35, 8 }, { 15, 37, 8 } }) do
    circle(c, b[1], b[2], b[3] + p, "5")
  end
  shade(c, { ["5"] = { "7", "3" } })
  -- Veins.
  line(c, 20, 30, 27, 38, "3", 1)
  line(c, 36, 26, 44, 30, "3", 1)
  line(c, 26, 18, 31, 24, "3", 1)
  -- Eyes that look around.
  local look = ({ { 0, 0 }, { 1, 0 }, { 0, 1 }, { -1, 0 } })[frame + 1]
  for _, e in ipairs({ { 22, 24, 4 }, { 37, 18, 3 }, { 31, 32, 5 }, { 16, 36, 3 }, { 44, 32, 3 }, { 29, 12, 3 } }) do
    circle(c, e[1], e[2], e[3], "6")
    circle(c, e[1] + look[1], e[2] + look[2], e[3] * 0.5, "3")
    set(c, e[1] + look[1], e[2] + look[2], "k")
    if e[3] >= 4 then set(c, e[1] + look[1] + 1, e[2] + look[2], "k") end
  end
  -- A wide mouth of teeth.
  line(c, 22, 41, 38, 41, "1", 2)
  for x = 23, 37, 3 do set(c, x, 40, "6"); set(c, x + 1, 42, "6") end
  outline(c)
  return c
end

-- The Hanged: a corpse swaying from a rope (floats) -------------------------

local function hanged(frame)
  local c = canvas(34, 62)
  local sway = ({ -2, -1, 1, 2 })[frame + 1]
  local function sx(x, y) return x + sway * (y / 62) end
  line(c, 17, 1, sx(17, 14), 14, "o", 1)
  -- Cloak (tattered).
  for y = 24, 54 do
    local half = 3 + (y - 24) * 0.33
    local ragged = ((y > 48) and ((math.floor(y) + frame) % 3) or 0)
    line(c, sx(17 - half + ragged, y), y, sx(17 + half - ragged, y), y, "u", 1)
  end
  -- Arms hanging, feet dangling.
  line(c, sx(12, 26), 26, sx(10, 40), 40, "A", 2)
  line(c, sx(22, 26), 26, sx(24, 40), 40, "A", 2)
  line(c, sx(15, 54), 54, sx(15, 59), 59, "a", 2)
  line(c, sx(19, 54), 54, sx(19, 59), 59, "a", 2)
  -- Head tilted on the rope, hair hanging.
  circle(c, sx(18, 19), 19, 7, "A")
  shade(c, { u = { "U", "d" }, A = { "s", "a" } })
  -- Lank hair: a fringe on top, long strands down both sides of the face.
  line(c, sx(12, 13), 13, sx(24, 13), 13, "k", 2)
  for _, hx in ipairs({ 11, 13, 23, 25 }) do line(c, sx(hx, 13), 13, sx(hx - 1, 27 + (hx % 3)), 27 + (hx % 3), "k", 1) end
  local glow = (frame % 2 == 0) and "R" or "4"
  set(c, sx(15, 19), 19, glow)
  set(c, sx(21, 19), 19, glow)
  line(c, sx(16, 23), 23, sx(20, 24), 24, "k", 1)
  outline(c)
  return c
end

-- The Maw: a gaping mouth of teeth (final boss) -----------------------------

local function maw(frame)
  local c = canvas(66, 58)
  local open = ({ 0, 2, 4, 2 })[frame + 1]
  ellipse(c, 33, 29, 29, 25, "5")
  shade(c, { ["5"] = { "7", "3" } })
  ellipse(c, 33, 31, 21, 8 + open, "2")
  ellipse(c, 33, 31, 18, 6 + open, "1")
  ellipse(c, 33, 36 + open, 7, 3, "4")
  -- Teeth along both lips.
  for i = 0, 9 do
    local x = 15 + i * 4
    local top = 31 - (8 + open) + 1
    local bottom = 31 + (8 + open) - 1
    line(c, x, top, x + 1, top + 3, "6", 2)
    line(c, x + 2, bottom, x + 1, bottom - 3, "6", 2)
  end
  -- Eyes ringing the maw.
  for i = 0, 5 do
    local a = math.pi * (1.1 + i * 0.16)
    local ex = 33 + math.cos(a) * 25
    local ey = 29 + math.sin(a) * 21
    circle(c, ex, ey, 2, "Y")
    set(c, ex + ((frame + i) % 2), ey, "k")
  end
  -- Drool.
  line(c, 26, 39 + open, 26, 44 + open, "4", 1)
  line(c, 41, 38 + open, 41, 42 + open, "4", 1)
  outline(c)
  return c
end

local function strip(fn, n, ...)
  local frames = {}
  for i = 0, n - 1 do frames[#frames + 1] = fn(i, ...) end
  return frames
end

save_strip(strip(brood, 4, false), "brood_mother_idle")
save_strip(strip(brood, 4, true), "brood_mother_walk")
save_strip(strip(colossus, 4), "bone_colossus_idle")
save_strip(strip(drowned, 4), "drowned_one_idle")
save_strip(strip(amalgam, 4), "flesh_amalgam_idle")
save_strip(strip(hanged, 4), "the_hanged_idle")
save_strip(strip(maw, 4), "the_maw_idle")
print("bosses built")
