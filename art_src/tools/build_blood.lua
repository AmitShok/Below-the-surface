-- Blood: floor pools, small spatters and a flying droplet, plus feathered
-- wings for flight. Ninja Adventure palette plus three blood reds.
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_blood.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

L.palette["1"] = "2e080f" -- dried, almost black
L.palette["2"] = "560c18" -- dark blood
L.palette["3"] = "861222" -- blood
L.palette["4"] = "b52234" -- wet highlight

local out = root .. "/assets/art/blood/"
local src = root .. "/art_src/blood/"

local GRIDS = {
  pool_1 = {
    "..........2.............",
    "....222..232...2........",
    "...23332223322.22...2...",
    "..2333333333332232......",
    ".233343333333333332.....",
    "2333443333333333333222..",
    ".23333333333333333333332",
    "..2333333333333333333322",
    "...22333333333333333322.",
    "..2.2223333333332222....",
    ".......2222232222..2....",
    "...2.......22...........",
  },
  pool_2 = {
    "......2.................",
    "...2.2322..222..........",
    "....23333223332.....2...",
    "...2333333333332..2.....",
    "..233334333333333232....",
    ".2333344333333333332....",
    "..233333333333333332.22.",
    "...2233333333333333232..",
    "..2..223333333333322....",
    "......2222333332222.....",
    "..........22222.........",
    "...............2........",
  },
  pool_3 = {
    "...........2............",
    ".....2...22322..........",
    "..2..222233332222.......",
    "....2333333333333322....",
    "...233333334333333332...",
    "..23333333344333333332..",
    ".2333333333333333333322.",
    "..222333333333333332....",
    "....2222333333332222.2..",
    ".2......22233222........",
    "...........22...........",
    "........................",
  },
  spat_1 = {
    "..2.....",
    ".232..2.",
    "23432...",
    ".2332.2.",
    "..22....",
    "2.....2.",
  },
  spat_2 = {
    "...2..2.",
    "2.232...",
    "..2332..",
    ".23432.2",
    "..222...",
    ".2......",
  },
  spat_3 = {
    ".2...2..",
    "...22...",
    "2.2332..",
    "..23332.",
    ".2.232..",
    "....2..2",
  },
  drop = {
    "32",
    "22",
  },
  -- One wing (left side, tip at the left). Mirrored for the right wing.
  -- Two frames: up stroke and down stroke.
  wing_up = {
    "k.........",
    "wk........",
    "wwk.......",
    "kwwkk.....",
    ".kwwwkk...",
    ".kSwwwwkk.",
    "..kSSwwwwk",
    "..kSkSSwwk",
    "...k.kSSwk",
    "......kkk.",
  },
  wing_down = {
    "..........",
    "..........",
    "......kkk.",
    "....kkwwwk",
    "..kkwwwwwk",
    ".kwwwSSwwk",
    "kwwSSkkSSk",
    "kwSkk..kk.",
    "kSk.......",
    ".k........",
  },
}

for name, grid in pairs(GRIDS) do
  L.save_grid(grid, out .. name .. ".png", src .. name .. ".aseprite", name)
end
print("blood built")
