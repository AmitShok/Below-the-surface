-- Trinket icons (small charms, 12x12 art centred on 16x16).
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_trinkets.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

local function pad(grid)
  local w, h = L.size(grid)
  local left = math.floor((16 - w) / 2)
  local top = math.floor((16 - h) / 2)
  local out = {}
  for y = 1, 16 do
    local row = grid[y - top]
    if row then
      out[y] = string.rep(".", left) .. row .. string.rep(".", 16 - left - #row)
    else
      out[y] = string.rep(".", 16)
    end
  end
  return out
end

local T = {
  four_leaf_clover = {
    "...kk..kk...",
    "..kGGkkGGk..",
    "..kGhGGhGk..",
    "...kGGGGk...",
    ".kkkGGGGkkk.",
    "kGGhGkkGhGGk",
    "kGGGGkkGGGGk",
    ".kGGkGGkGGk.",
    "..kkkGGkkk..",
    ".....kgk....",
    "......kgk...",
    ".......kk...",
  },
  rusty_key = {
    "....kkkk....",
    "...keEEek...",
    "...kEkkek...",
    "...keEEek...",
    "....kekk....",
    ".....kek....",
    ".....kek....",
    ".....keekk..",
    ".....kekek..",
    ".....keekk..",
    ".....kekk...",
    "......kk....",
  },
  blood_vial = {
    "....kkkk....",
    "....kSSk....",
    "....kkkk....",
    "....kwSk....",
    "...kwkkSk...",
    "..kw.kk.Sk..",
    "..kRRRRRrk..",
    "..kRvRRRrk..",
    "..kRRRRrrk..",
    "..kRRRrrrk..",
    "...krrrrk...",
    "....kkkk....",
  },
  lucky_penny = {
    "....kkkk....",
    "..kkEeeekk..",
    ".kEEeeeeeek.",
    ".kEekkkkeek.",
    "kEekEEEekeek",
    "kEekEeeekeek",
    "kEeekkeekeek",
    "kEeeeekekeek",
    ".kEekkkkeek.",
    ".kEEeeeeeek.",
    "..kkeeeekk..",
    "....kkkk....",
  },
  fuse_cap = {
    "......k.z...",
    ".....kYz.z..",
    ".....kk.z...",
    "....kak.....",
    "...kkkkkk...",
    "..kmllmmmk..",
    "..klmmmmdk..",
    "..kmmmmmdk..",
    "..kmmmmddk..",
    "..kdmmdddk..",
    "...kkkkkk...",
    "............",
  },
  hollow_tooth = {
    "..kkkkkkkk..",
    ".kwwwwwwSwk.",
    "kwwwwwwwwSSk",
    "kwwwkkkwwwSk",
    "kwwkddkkwwSk",
    ".kwkddddkSk.",
    ".kwwkddkwSk.",
    ".kwwSkkwwSk.",
    ".kwSk..kwSk.",
    ".kwk...kwSk.",
    "..kk....kk..",
    "............",
  },
  crow_feather = {
    "..........kk",
    "........kkuk",
    "......kkuUuk",
    ".....kuUuuk.",
    "....kuUuuk..",
    "...kuUuuk...",
    "..kuUuuk....",
    "..kUuuk.....",
    ".kuuk.......",
    ".kkk........",
    "kk..........",
    "k...........",
  },
  gold_tooth = {
    "..kkkkkkkk..",
    ".kzYYYYYYYk.",
    "kzYYYYYYYYyk",
    "kYzYkkkYYYyk",
    "kYYkyykkYYyk",
    ".kYkyyyykyk.",
    ".kYYkyykYyk.",
    ".kYYykkYYyk.",
    ".kYyk..kYyk.",
    ".kYk...kyyk.",
    "..kk....kk..",
    "............",
  },
  treasure_map = {
    ".kkkkkkkkkk.",
    "kOOOOOOOOOOk",
    "kOooOoOOkOOk",
    "kOOOoOOOOkOk",
    "kOOOOoOOkOOk",
    "kOOOOOoOOOOk",
    "kOkOkOOoOOOk",
    "kOOkOOOOoOOk",
    "kOkOkOOOOrOk",
    "kOOOOOOOrOrk",
    "kOOOOOOOOrOk",
    ".kkkkkkkkkk.",
  },
  ember_stone = {
    ".....kk.....",
    "....kEk.....",
    "...kEzEk....",
    "..kEzzEEk...",
    "..kEzEEek...",
    ".kkkkkkkkk..",
    "kaAAAAaAAak.",
    "kAAaAAAaAak.",
    "kaAAaeAAaak.",
    ".kaAAAAaak..",
    "..kkkkkkk...",
    "............",
  },
  frost_bead = {
    "....kkkk....",
    "..kkxxxCkk..",
    ".kxwxxCCCCk.",
    ".kwxxCCCCck.",
    "kxxxCCCCCcck",
    "kxxCCCCCccck",
    "kxCCCCCcccnk",
    "kCCCCCcccnnk",
    ".kCCCcccnnk.",
    ".kCcccnnnnk.",
    "..kkcnnnkk..",
    "....kkkk....",
  },
  lodestone = {
    "............",
    ".kkkk..kkkk.",
    ".kRRk..kssk.",
    ".kRRk..kssk.",
    ".kRRk..kssk.",
    ".kRrk..ksak.",
    ".kRrkkkksak.",
    ".kRrrmmmsak.",
    "..kRrmmmak..",
    "...kkkkkk...",
    "............",
    "............",
  },
  cracked_lens = {
    "...kkkkk....",
    "..kSSSSSk...",
    ".kSxwkxxSk..",
    ".kSwxkxxSk..",
    ".kSxxxkxSk..",
    ".kSxxkxxSk..",
    ".kSxxxkxSk..",
    "..kSSSSSkk..",
    "...kkkkkaak.",
    ".........kaak",
    "..........kak",
    "...........k",
  },
  bone_charm = {
    "kk......kk..",
    "k6k....k6k..",
    ".k6k..k6k...",
    "..k6kk6k....",
    "...k66k.....",
    "...k66k.....",
    "..k6kk6k....",
    ".k6k..k6k...",
    "k6k....k6k..",
    "kk......kk..",
    "............",
    "............",
  },
}

L.palette["6"] = "e3d6c0"
for name, grid in pairs(T) do
  L.save_grid(pad(grid), root .. "/assets/art/trinkets/" .. name .. ".png", root .. "/art_src/trinkets/" .. name .. ".aseprite", name)
end
print("trinkets built")
