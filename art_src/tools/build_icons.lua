-- Builds the special-room icons (assets/art/icons/<name>.png, 7x7) used on
-- doors and on the minimap: treasure crown, shop coin, boss skull, secret
-- star, plus the minimap's "you are here" marker.
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_icons.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

local ICONS = {
  treasure = {
    "k.k.k.k",
    "kYkYkYk",
    "kYYYYYk",
    "kzYRYzk",
    "kYYYYYk",
    "kyyyyyk",
    ".kkkkk.",
  },
  shop = {
    ".kk.kk.",
    "..kkk..",
    ".kyzYk.",
    "kYzYYyk",
    "kzYkYyk",
    "kYYYyyk",
    ".kkkkk.",
  },
  boss = {
    ".kkkkk.",
    "kwwwwwk",
    "kRRwRRk",
    "kwwkwwk",
    ".kwwwk.",
    ".kwkwk.",
    "..kkk..",
  },
  secret = {
    "...k...",
    "..kUk..",
    "kkkUkkk",
    "kUUvUUk",
    ".kUUUk.",
    ".kUkUk.",
    ".kk.kk.",
  },
}
for name, grid in pairs(ICONS) do
  L.save_grid(grid, root .. "/assets/art/icons/" .. name .. ".png", root .. "/art_src/icons/" .. name .. ".aseprite", name)
end
print("icons built")
