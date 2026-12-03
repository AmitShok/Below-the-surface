-- Builds each hero's dodge-roll tumble (assets/art/heroes/<id>_roll.png):
-- 4 frames (16x16) of the hero curled into a ball, drawn in that hero's
-- own colours. The hat/hair cap travels round the ball (top -> front ->
-- bottom -> back) so the roll reads as a real tumble instead of a rotated
-- sprite. Frames are for a roll to the RIGHT; the game flips them for left.
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_roll.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

-- k outline, H cap, L cap highlight, h cap shade, B body, b body shade,
-- A accent (belt / band), s skin
local HEROES = {
  ninja = { H = "79b8ce", L = "f2eaf1", h = "548789", B = "4a5270", b = "3b3643", A = "f1c471", s = "f1c471" },
  samurai = { H = "f2ad7d", L = "ffcba9", h = "d14b34", B = "e0394c", b = "8f3e56", A = "e3f1f5", s = "ffcba9" },
  hunter = { H = "d14b34", L = "ef914f", h = "8f3e56", B = "ef914f", b = "c8966b", A = "548789", s = "fce2ca" },
  sorcerer = { H = "5f7160", L = "9ba7aa", h = "4e484a", B = "e46d3a", b = "cf736d", A = "ef914f", s = "f2ad7d" },
  master = { H = "f2eaf1", L = "ffffff", h = "abc2bc", B = "d14b34", b = "8f3e56", A = "f1c471", s = "ef914f" },
  skeleton = { H = "f2eaf1", L = "ffffff", h = "abc2bc", B = "abc2bc", b = "8d977f", A = "8d977f", s = "f2eaf1" },
}

local OUTLINE = "141b1b"

-- Hand-drawn tumble (12x12, placed at the bottom of a 16x16 frame).
-- Keys: k outline, H cap, L cap highlight, h cap shade, A belt,
-- B body, b body shade, s face. Rolling right = clockwise: the cap goes
-- top -> front -> bottom -> back.
local FRAMES = {
  {
    "....kkkk....",
    "..kkHLLHkk..",
    ".kHHHLHHHhk.",
    ".khHHHHHHhk.",
    "kAAAAAAAAAAk",
    "kBBBBBBBBBbk",
    "kBBBBBBBBbbk",
    "kBBBBBBBBbbk",
    ".kBBBBBBbbk.",
    ".kbbBBBbbbk.",
    "..kkbbbbkk..",
    "....kkkk....",
  },
  {
    "....kkkk....",
    "..kkBBBHkk..",
    ".kBBBBAHHLk.",
    ".kBBBBAHHLk.",
    "kBBBBBAHHHLk",
    "kBBBBBAHHHHk",
    "kBBBBBAHHHhk",
    "kbBBBBAHHHhk",
    ".kbBBBAsHhk.",
    ".kbbbbAshhk.",
    "..kkbbbhkk..",
    "....kkkk....",
  },
  {
    "....kkkk....",
    "..kkBBBBkk..",
    ".kBBBBBBBBk.",
    ".kBBBBBBBbk.",
    "kBBBBBBBBbbk",
    "kBBBBBBBbbbk",
    "kAAAAAAAAAAk",
    "kHHHHHHHHHhk",
    ".kHLHHHHHhk.",
    ".kHHLHHHhhk.",
    "..kkhhhhkk..",
    "....kkkk....",
  },
  {
    "....kkkk....",
    "..kkHBBBkk..",
    ".kLHHABBBBk.",
    ".kLHHABBBBk.",
    "kLHHHABBBBbk",
    "kHHHHABBBBbk",
    "khHHHABBBbbk",
    "khHHHABBBbbk",
    ".khHsABBbbk.",
    ".khhsAbbbbk.",
    "..kkhbbbkk..",
    "....kkkk....",
  },
}

local function draw_frame(image, ox, pal, grid)
  for y, row in ipairs(grid) do
    for x = 1, #row do
      local ch = row:sub(x, x)
      if ch ~= "." then
        local hex = ch == "k" and OUTLINE or pal[ch]
        image:drawPixel(ox + 1 + x, 3 + y, L.color(hex))
      end
    end
  end
end

for id, pal in pairs(HEROES) do
  local spr = Sprite(16 * #FRAMES, 16, ColorMode.RGB)
  for i, frame in ipairs(FRAMES) do
    draw_frame(spr.cels[1].image, (i - 1) * 16, pal, frame)
  end
  spr:saveAs(root .. "/art_src/heroes/" .. id .. "_roll.aseprite")
  spr:saveCopyAs(root .. "/assets/art/heroes/" .. id .. "_roll.png")
  spr:close()
end

-- Reload props: magazine, shotgun shell, power cell.
local PROPS = {
  mag = {
    ".kkk.",
    "kmlmk",
    "kmmmk",
    "kmmmk",
    "kdmdk",
    ".kkk.",
  },
  shell = {
    ".kk.",
    "kRrk",
    "kRrk",
    "kYyk",
    ".kk.",
  },
  cell = {
    ".kkk.",
    "kxCck",
    "kCCck",
    "kxCck",
    "kCCck",
    ".kkk.",
  },
  bolt = {
    "k.......k.",
    "OoOOOOOOsS",
    "k.......k.",
  },
}
for name, grid in pairs(PROPS) do
  L.save_grid(grid, root .. "/assets/art/reload/" .. name .. ".png", root .. "/art_src/reload/" .. name .. ".aseprite", name)
end
print("roll + reload props built")
