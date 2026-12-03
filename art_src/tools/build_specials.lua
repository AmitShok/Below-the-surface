-- Special rooms: map/door icons (7x7) for the challenge, curse and sacrifice
-- rooms, the sacrifice altar and the shop's slot machine (2 frames).
--   Aseprite -b --script-param root=<project> --script art_src/tools/build_specials.lua

local root = app.params["root"]
package.path = root .. "/art_src/tools/?.lua;" .. package.path
local L = require("ninja_lib")

L.palette["2"] = "560c18"
L.palette["3"] = "861222"
L.palette["4"] = "b52234"
L.palette["6"] = "e3d6c0"

local ICONS = {
  -- Crossed swords.
  challenge = {
    "k.....k",
    "ks...sk",
    ".ksk sk",
    "..kSk..",
    ".kskSk.",
    "kyk.kyk",
    "kk...kk",
  },
  -- A horned red skull.
  curse = {
    "k.....k",
    "Rk...kR",
    ".kRRRk.",
    "kRkRkRk",
    "kRRRRRk",
    ".kRkRk.",
    "..kkk..",
  },
  -- A dagger over a drop of blood.
  sacrifice = {
    "...k...",
    "..kSk..",
    "..kSk..",
    ".kkykk.",
    "..k4k..",
    ".k434k.",
    "..kkk..",
  },
}
for name, grid in pairs(ICONS) do
  for y = 1, #grid do grid[y] = grid[y]:gsub(" ", ".") end
  L.save_grid(grid, root .. "/assets/art/icons/" .. name .. ".png", root .. "/art_src/icons/" .. name .. ".aseprite", name)
end

-- Sacrifice altar: a stone slab bristling with bloody spikes.
local ALTAR = {
  "......k...k...k.......",
  ".....kSk.kSk.kSk......",
  ".....kSk.kSk.kSk......",
  "....k4Sk.k4k.kS4k.....",
  "..kkkk4kkk4kkk4kkkkk..",
  ".kAAsAA3AAAAAA3AAsAAk.",
  ".kAsAAAAA3AAAAAAAAsAk.",
  ".kaaaaaaaaaaaaaaaaaak.",
  "..kmmmmmmmmmmmmmmmmk..",
  "..km3mmmmmmmm3mmmmmk..",
  "..kmmmm3mmmmmmmmm3mk..",
  "..kdmmmmmmmmmmmmmmdk..",
  "..kdddddddddddddddddk.",
  "...kkkkkkkkkkkkkkkkk..",
}
L.save_grid(ALTAR, root .. "/assets/art/props/altar.png", root .. "/art_src/props/altar.aseprite", "altar")

-- Slot machine: two frames (lights off / lights on).
local function machine(on)
  local rows = {
    "..kkkkkkkkkkkk..",
    "..kLkLkLkLkLkk..",
    "..kkkkkkkkkkkk..",
    ".kRRRRRRRRRRRRk.",
    ".kRkkkkkkkkkkRk.",
    ".kRkwXkwYkwXkRk.",
    ".kRkwwkwwkwwkRk.",
    ".kRkkkkkkkkkkRk.",
    ".kRRRRRRRRRRRRk.",
    ".kppppppppppppk.",
    ".kpYYYYYYYYYYpk.",
    ".kppppppppppppk.",
    ".kppkkkkkkkkppk.",
    ".kppkddddddkppk.",
    ".kppppppppppppk.",
    ".kkkkkkkkkkkkkk.",
  }
  for i, row in ipairs(rows) do
    rows[i] = row:gsub("L", on and "z" or "y"):gsub("X", on and "R" or "w")
  end
  return rows
end
-- Both frames side by side in one image (16x16 each).
local off, on = machine(false), machine(true)
local strip = {}
for i = 1, #off do strip[i] = off[i] .. on[i] end
L.save_grid(strip, root .. "/assets/art/props/slot_machine.png", root .. "/art_src/props/slot_machine.aseprite", "slot_machine")
print("specials built")
