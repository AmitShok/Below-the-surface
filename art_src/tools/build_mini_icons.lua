-- 5x5 minimap markers for things left behind in rooms.
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_mini_icons.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

local MINI = {
  item = { ".kzk.", "kzYzk", "kYwYk", ".kyk.", "kkkkk" },
  gun = { "kkkkk", "kmlmk", "kkmkk", ".kmk.", ".kk.." },
  chest = { ".kkk.", "kOoOk", "kkzkk", "koOok", "kkkkk" },
  locked = { ".kkk.", "kYzYk", "kkwkk", "kyYyk", "kkkkk" },
  key = { ".kk..", "kzYk.", ".kk..", ".kYk.", ".kYk." },
  heart = { "kk.kk", "kRkRk", "kRRRk", ".kRk.", "..k.." },
  bomb = { "...Y.", ".kkk.", "kmlmk", "kmmmk", ".kkk." },
  coin = { ".kkk.", "kzYYk", "kYzyk", "kYyyk", ".kkk." },
  trinket = { ".k.k.", "kCkCk", ".kxk.", "kCwCk", ".kkk." },
  ammo = { "kkkkk", "kGhGk", "kGGGk", "kgggk", "kkkkk" },
  armor = { "kkkkk", "kSlSk", "kllSk", ".kSk.", "..k.." },
}
for name, grid in pairs(MINI) do
  L.save_grid(grid, root .. "/assets/art/icons/mini_" .. name .. ".png", root .. "/art_src/icons/mini_" .. name .. ".aseprite", name)
end
print("mini icons built")
