-- Shared pixel-art raster kit (boss and monster generators).
-- Draw with material keys, shade(), then outline(); save with save_strip()/save_grid_frames().

local L = require("ninja_lib")
local R = {}


function R.canvas(w, h)
  return { w = w, h = h, px = {} }
end

function R.set(c, x, y, k)
  x = math.floor(x + 0.5)
  y = math.floor(y + 0.5)
  if x < 1 or y < 1 or x > c.w - 2 or y > c.h - 2 then return end
  c.px[y * c.w + x] = k
end

function R.get(c, x, y)
  if x < 0 or y < 0 or x >= c.w or y >= c.h then return nil end
  return c.px[y * c.w + x]
end

function R.ellipse(c, cx, cy, rx, ry, k)
  for y = math.floor(cy - ry), math.ceil(cy + ry) do
    for x = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx = (x - cx) / math.max(rx, 0.5)
      local dy = (y - cy) / math.max(ry, 0.5)
      if dx * dx + dy * dy <= 1.0 then R.set(c, x, y, k) end
    end
  end
end

function R.circle(c, cx, cy, r, k) R.ellipse(c, cx, cy, r, r, k) end

function R.line(c, x0, y0, x1, y1, k, th)
  th = th or 1
  local steps = math.max(math.abs(x1 - x0), math.abs(y1 - y0), 1) * 2
  for i = 0, steps do
    local t = i / steps
    local x = x0 + (x1 - x0) * t
    local y = y0 + (y1 - y0) * t
    if th <= 1 then R.set(c, x, y, k) else R.circle(c, x, y, (th - 1) * 0.5, k) end
  end
end

function R.rect(c, x0, y0, x1, y1, k)
  for y = y0, y1 do for x = x0, x1 do R.set(c, x, y, k) end end
end

-- Top-lit shading: for each material key, the top edge gets `light`, the
-- bottom two rows `dark`.
function R.shade(c, mats)
  local out = {}
  for y = 0, c.h - 1 do
    for x = 0, c.w - 1 do
      local k = R.get(c, x, y)
      local m = k and mats[k]
      if m then
        if R.get(c, x, y - 1) ~= k then
          out[y * c.w + x] = m[1]
        elseif R.get(c, x, y + 1) ~= k or R.get(c, x, y + 2) ~= k then
          out[y * c.w + x] = m[2]
        end
      end
    end
  end
  for i, k in pairs(out) do c.px[i] = k end
end

function R.outline(c)
  local add = {}
  for y = 0, c.h - 1 do
    for x = 0, c.w - 1 do
      if not R.get(c, x, y) then
        local n = R.get(c, x - 1, y) or R.get(c, x + 1, y) or R.get(c, x, y - 1) or R.get(c, x, y + 1)
        if n and n ~= "k" then add[y * c.w + x] = true end
      end
    end
  end
  for i in pairs(add) do c.px[i] = "k" end
end

-- frames: a horizontal strip of canvases.
function R.save_strip(frames, png, ase)
  local w, h = frames[1].w, frames[1].h
  L.save_drawn(w * #frames, h, png, ase, function(image)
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


-- sheet[row][col] canvases (all the same size), e.g. 4 directions x 4 frames.
function R.save_sheet(sheet, png, ase)
  local w, h = sheet[1][1].w, sheet[1][1].h
  local rows, cols = #sheet, #sheet[1]
  L.save_drawn(w * cols, h * rows, png, ase, function(image)
    for r, row in ipairs(sheet) do
      for col, c in ipairs(row) do
        for y = 0, h - 1 do
          for x = 0, w - 1 do
            local k = c.px[y * w + x]
            if k then image:drawPixel((col - 1) * w + x, (r - 1) * h + y, L.color(L.palette[k])) end
          end
        end
      end
    end
  end)
end

-- Mirror a canvas left-right (for the "right" facing of side views).
function R.mirror(c)
  local m = R.canvas(c.w, c.h)
  for y = 0, c.h - 1 do
    for x = 0, c.w - 1 do
      local k = c.px[y * c.w + x]
      if k then m.px[y * c.w + (c.w - 1 - x)] = k end
    end
  end
  return m
end

return R
