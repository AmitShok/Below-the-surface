-- Builds doors, pickups and the few item icons the Ninja pack lacks.
-- Doors are drawn for the TOP wall (32x16, outside edge at row 0, room
-- side at row 15); rooms rotate them for the other walls.
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_props.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

local out = root .. "/assets/art/"
local src = root .. "/art_src/"

-- frame = { light, mid, dark } palette keys
local KINDS = {
  normal = { "O", "o", "b" },
  treasure = { "z", "Y", "y" },
  shop = { "x", "c", "t" },
  boss = { "R", "r", "p" },
}

local function door(image, frame, state, kind)
  local light, mid, dark = frame[1], frame[2], frame[3]
  -- Opening (dark void, fully opaque so the wall never shows through).
  L.rect(image, 8, 3, 23, 15, "k")
  L.rect(image, 9, 4, 22, 5, "d")
  -- Pillars.
  for _, x0 in ipairs({ 3, 24 }) do
    L.rect(image, x0, 1, x0 + 4, 15, mid)
    L.rect(image, x0 + 1, 2, x0 + 1, 15, light)
    L.rect(image, x0 + 3, 2, x0 + 3, 15, dark)
    L.rect(image, x0, 1, x0, 15, "k")
    L.rect(image, x0 + 4, 1, x0 + 4, 15, "k")
  end
  -- Lintel.
  L.rect(image, 3, 0, 28, 0, "k")
  L.rect(image, 4, 1, 27, 2, mid)
  L.rect(image, 4, 1, 27, 1, light)
  L.rect(image, 8, 3, 23, 3, "k")
  if kind == "boss" then
    -- Skull on the lintel and little horns.
    L.rect(image, 14, 0, 17, 2, "w")
    L.px(image, 15, 1, "k")
    L.px(image, 16, 1, "k")
    L.rect(image, 1, 0, 2, 1, "w")
    L.rect(image, 29, 0, 30, 1, "w")
    L.px(image, 2, 2, "w")
    L.px(image, 29, 2, "w")
  elseif kind == "treasure" then
    L.rect(image, 15, 0, 16, 2, "w")
  elseif kind == "shop" then
    L.rect(image, 14, 1, 17, 1, "z")
    L.px(image, 15, 0, "z")
    L.px(image, 16, 2, "z")
  end
  if state == "closed" or state == "locked" then
    -- Heavy planks across the opening.
    for x = 8, 23 do
      local key = ((x - 8) % 4 == 3) and dark or mid
      if (x - 8) % 4 == 0 then key = light end
      L.rect(image, x, 4, x, 15, key)
    end
    L.rect(image, 8, 8, 23, 8, "k")
    L.rect(image, 8, 12, 23, 12, "k")
    L.rect(image, 8, 7, 23, 7, "a")
  end
  if state == "locked" then
    -- Padlock.
    L.rect(image, 13, 8, 18, 13, "k")
    L.rect(image, 14, 9, 17, 12, "Y")
    L.rect(image, 14, 9, 17, 9, "z")
    L.rect(image, 14, 6, 17, 7, "k")
    L.px(image, 14, 7, "s")
    L.px(image, 17, 7, "s")
    L.px(image, 15, 11, "k")
    L.px(image, 16, 11, "k")
  end
end

for kind, frame in pairs(KINDS) do
  for _, state in ipairs({ "open", "closed", "locked" }) do
    local name = "door_" .. kind .. "_" .. state
    L.save_drawn(32, 16, out .. "doors/" .. name .. ".png", src .. "doors/" .. name .. ".aseprite",
      function(image) door(image, frame, state, kind) end)
  end
end

-- Secret door: a ragged hole blown through the wall.
local SECRET = {
  "................................",
  "..........k..kkk..k.............",
  "........kkakkkkkkkakk.k.........",
  ".......kakkkkkkkkkkkkka.........",
  "......kakkkkkkkkkkkkkkkak.......",
  ".....kakkkkkkkkkkkkkkkkkak......",
  ".....kkkkkkkkkkkkkkkkkkkkk......",
  "....akkkkkkkkkkkkkkkkkkkkka.....",
  "....kkkkkkkkkkkkkkkkkkkkkkk.....",
  "...akkkkkkkkkkkkkkkkkkkkkkka....",
  "...kkkkkkkkkkkkkkkkkkkkkkkkk....",
  "...kkkkkkkkkkkkkkkkkkkkkkkkka...",
  "..akkkkkkkkkkkkkkkkkkkkkkkkkk...",
  "..kkkkkkkkkkkkkkkkkkkkkkkkkkka..",
  "..kkkkkkkkkkkkkkkkkkkkkkkkkkkk..",
  ".akkkkkkkkkkkkkkkkkkkkkkkkkkkka.",
}
L.save_grid(SECRET, out .. "doors/door_secret_open.png", src .. "doors/door_secret_open.aseprite", "secret")
-- Cracked wall hint (barely visible, Isaac-style tell).
local CRACK = {
  "................................",
  "................................",
  "................................",
  "..............k.................",
  ".............k..................",
  "..............k..k..............",
  "...............kk...............",
  "...............k................",
  "..............k.k...............",
  ".............k...k..............",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
  "................................",
}
L.save_grid(CRACK, out .. "doors/door_secret_hidden.png", src .. "doors/door_secret_hidden.aseprite", "crack")

local ICONS = {
  -- Leathery bat wings (item: Bat Wings, flight).
  bat_wings = {
    "................",
    "................",
    "k..............k",
    "kk............kk",
    "kuk...kkkk...kuk",
    "kuuk.kuuuuk.kuuk",
    "kuUuk.kUUk.kuUuk",
    "kuUUukuUUukuUUuk",
    "kuUUUuuwwuuUUUuk",
    "kuUkUUuuuuUUkUuk",
    "kukkkUUuuUUkkkuk",
    "kk...kUkkUk...kk",
    "k.....kk.kk....k",
    "................",
    "................",
    "................",
  },
  -- A dagger dripping blood (item: Blood Pact).
  blood_pact = {
    "...........kk...",
    "..........kwSk..",
    ".........kwSk...",
    "........kwSk....",
    ".......kwSk.....",
    "...k..kwRk......",
    "...kkkwRRk......",
    "....kRRRk.......",
    "...kykkRkk......",
    "..kyYk.kRk......",
    ".kyYk...kR......",
    ".kkk.....R......",
    "................",
    ".........R......",
    "................",
    "................",
  },
  -- Two sparks joined by a bolt (item: Tesla Link, bullets linked by lightning).
  tesla_link = {
    "................",
    "..kkk...........",
    ".kxwxk..........",
    ".kwCwk..k.......",
    ".kxwxk.kxk......",
    "..kkkkkxk.......",
    "......kxkk......",
    ".....kxxxk......",
    "......kkxk......",
    ".....kxk.kkk....",
    "....kxk.kxwxk...",
    "....kk..kwCwk...",
    "........kxwxk...",
    ".........kkk....",
    "................",
    "................",
  },
  -- Three copper rounds (item: Copper Rounds).
  copper_rounds = {
    "................",
    "................",
    "....kk....kk....",
    "...kEek..kEek...",
    "...keyk..keyk...",
    "..kkkkkkkkkkkk..",
    "..kEek.kEek.....",
    "..keyk.keyk.....",
    "..keyk.keyk.....",
    "..kyyk.kyyk.....",
    "..kYYk.kYYk.....",
    "..kyyk.kyyk.....",
    "..kkkk.kkkk.....",
    "................",
    "................",
    "................",
  },
}
for name, grid in pairs(ICONS) do
  L.save_grid(grid, out .. "items/" .. name .. ".png", src .. "items/" .. name .. ".aseprite", name)
end

local PICKUPS = {
  -- A tall shadow figure that watches from the dark (horror).
  shadow_figure = {
    "....kkkk....",
    "...kkkkkk...",
    "...kRkkRk...",
    "...kkkkkk...",
    "....kkkk....",
    "...kkkkkk...",
    "..kkkkkkkk..",
    ".kkkkkkkkkk.",
    ".kkkkkkkkkk.",
    "kkk.kkkk.kkk",
    "kk..kkkk..kk",
    "kk..kkkk..kk",
    "k...kkkk...k",
    "k...kkkk...k",
    "k...kkkk...k",
    "....kkkk....",
    "....kkkk....",
    "....kk.kk...",
    "....kk.kk...",
    "....kk.kk...",
    "....kk..kk..",
    "...kk...kk..",
    "...k.....k..",
  },
  -- Ammo crate (Gungeon style).
  ammo = {
    "..kkkkkkkkkk..",
    ".kGGGGGGGGGGk.",
    "khGhhhhhhhhGhk",
    "kgGGGGGGGGGGgk",
    "kgGkYYkkYYkGgk",
    "kgGkzYkkzYkGgk",
    "kgGkyykkyykGgk",
    "kgggggggggggggk",
    ".kkkkkkkkkkkk.",
  },
  -- HUD ammo glyph.
  ammo_icon = {
    ".kk.",
    "kzYk",
    "kYyk",
    "kYyk",
    "kyyk",
    "kkkk",
  },
  -- Small key glyph for locked HUD/costs.
  infinity = {
    ".kk..kk.",
    "kwSkkSwk",
    "kSkwwkSk",
    "kwSkkSwk",
    ".kk..kk.",
  },
  -- Spike trap tile overlay (16x16) for floors (palette-matched).
  caltrop = {
    "..k...",
    ".kSk.k",
    "ksSSkS",
    ".kSsk.",
    "k.kk..",
  },
}
for name, grid in pairs(PICKUPS) do
  L.save_grid(grid, out .. "pickups/" .. name .. ".png", src .. "pickups/" .. name .. ".aseprite", name)
end
print("props built")
