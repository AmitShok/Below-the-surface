-- Shared helpers for Below the Surface's hand-made pixel art.
-- Everything is authored against the Ninja Adventure palette (CC0) at the
-- pack's 1:1 16px density so new art matches the borrowed sprites.
-- Art is written as character grids, built into .aseprite sources and
-- exported as PNGs by running Aseprite in batch mode.

local M = {}

M.palette = {
  ["k"] = "141b1b", -- outline
  ["d"] = "3b3643", -- darkest metal
  ["m"] = "4a5270", -- metal
  ["l"] = "79b8ce", -- metal light
  ["w"] = "f2eaf1", -- white
  ["b"] = "965340", -- wood dark
  ["o"] = "a3754e", -- wood
  ["O"] = "c8966b", -- wood light
  ["y"] = "d78b4a", -- brass dark
  ["Y"] = "f1c471", -- brass
  ["z"] = "ffe18d", -- brass light
  ["r"] = "d14b34", -- red
  ["R"] = "e0394c", -- red bright
  ["p"] = "8f3e56", -- maroon
  ["g"] = "56864c", -- green dark
  ["G"] = "74a334", -- green
  ["h"] = "adbc3a", -- lime
  ["c"] = "548789", -- teal
  ["C"] = "71ddee", -- cyan
  ["x"] = "8feff1", -- cyan light
  ["u"] = "543c52", -- purple dark
  ["U"] = "a5608b", -- purple
  ["v"] = "d3a2c0", -- pink light
  ["e"] = "e46d3a", -- orange
  ["E"] = "ff9554", -- orange light
  ["a"] = "695953", -- warm grey dark
  ["A"] = "8e7c73", -- warm grey
  ["s"] = "abc2bc", -- silver
  ["S"] = "b8dce5", -- silver light
  ["t"] = "345a52", -- dark teal
  ["n"] = "2d697b", -- deep blue
}

local function color(hex)
  local r = tonumber(hex:sub(1, 2), 16)
  local g = tonumber(hex:sub(3, 4), 16)
  local b = tonumber(hex:sub(5, 6), 16)
  local a = #hex >= 8 and tonumber(hex:sub(7, 8), 16) or 255
  return app.pixelColor.rgba(r, g, b, a)
end
M.color = color

-- Grid size: width = longest row, height = row count.
function M.size(grid)
  local w = 0
  for _, row in ipairs(grid) do
    if #row > w then w = #row end
  end
  return w, #grid
end

function M.draw(image, grid, ox, oy, name)
  ox = ox or 0
  oy = oy or 0
  for y, row in ipairs(grid) do
    for x = 1, #row do
      local ch = row:sub(x, x)
      if ch ~= "." then
        local hex = M.palette[ch]
        if not hex then
          error(string.format("%s: unknown palette key '%s' at row %d", name or "?", ch, y - 1))
        end
        image:drawPixel(ox + x - 1, oy + y - 1, color(hex))
      end
    end
  end
end

-- Saves one grid as <dir>/<name>.png and art_src/<sub>/<name>.aseprite.
function M.save_grid(grid, png_path, ase_path, name)
  local w, h = M.size(grid)
  local spr = Sprite(w, h, ColorMode.RGB)
  M.draw(spr.cels[1].image, grid, 0, 0, name)
  spr:saveAs(ase_path)
  spr:saveCopyAs(png_path)
  spr:close()
end

-- Saves an image built by a callback(image) of size w x h.
function M.save_drawn(w, h, png_path, ase_path, painter)
  local spr = Sprite(w, h, ColorMode.RGB)
  painter(spr.cels[1].image)
  spr:saveAs(ase_path)
  spr:saveCopyAs(png_path)
  spr:close()
end

-- Horizontal strip of equally sized grids (one frame each).
function M.save_strip(grids, png_path, ase_path, name)
  local w, h = M.size(grids[1])
  local spr = Sprite(w, h, ColorMode.RGB)
  for i = 2, #grids do spr:newEmptyFrame() end
  for i, grid in ipairs(grids) do
    local cel = spr:newCel(spr.layers[1], spr.frames[i])
    M.draw(cel.image, grid, 0, 0, name .. " frame " .. i)
  end
  spr:saveAs(ase_path)
  spr:saveCopyAs(png_path)  -- placeholder (frame 1); real strip below
  spr:close()
  -- Export the strip by drawing every frame into one wide image.
  local strip = Sprite(w * #grids, h, ColorMode.RGB)
  for i, grid in ipairs(grids) do
    M.draw(strip.cels[1].image, grid, (i - 1) * w, 0, name)
  end
  strip:saveCopyAs(png_path)
  strip:close()
end

function M.rect(image, x0, y0, x1, y1, key)
  local c = color(M.palette[key])
  for y = y0, y1 do
    for x = x0, x1 do
      image:drawPixel(x, y, c)
    end
  end
end

function M.px(image, x, y, key)
  image:drawPixel(x, y, color(M.palette[key]))
end

return M
