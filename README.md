# Below the Surface

A top-down roguelike shooter by Floor 38, inspired by *The Binding of Isaac* and *Enter the Gungeon*. Every run generates new floors. Clear rooms, loot items and guns, beat the floor boss and drop through the trapdoor. Each floor down is darker, foggier and creepier than the last.

Built with **Godot 4.7** (Forward+, HDR 2D glow). The project id in the Godot Project Manager is `dungeon-roguelike`.

## Run it

Open the folder in the Godot Project Manager and press **Run** (F5). The main scene is `scenes/main_menu.tscn`.

## Controls

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD / arrows | Left stick |
| Aim / shoot | Mouse / left click | Right stick / RT |
| Dodge roll (i-frames) | Space, Shift or right click | LT or B |
| Bomb | E | X |
| Active item | Q | Y |
| Reload | R | A |
| Swap gun | Tab, mouse wheel, 1-9 | LB / RB |
| Big map | hold M | |
| Pause | Esc / P | Start |

## What's in the first milestone

- **Procedural floors.** Isaac-style growth on a 9x9 grid. Every floor has a start room, combat rooms, a treasure room, a shop and a boss room, plus a hidden secret room you blow open with a bomb. A floor has 10 to 18 rooms and gets bigger as you go deeper. 18 combat layouts (rocks, stone blocks, pits, spikes, crates) are randomly mirrored.
- **Room flow.** Doors lock until a room is cleared. Clearing a room charges active items and may drop a reward (coins, hearts, keys, bombs, ammo, armor, chests). The shop and later treasure rooms need a key. The camera frames one room at a time (zoom 3) and glides between rooms.
- **4 floors that get darker.**

  | Floor | Name | Look and sound |
  |---|---|---|
  | 1 | The Cellar | Bright, warm |
  | 2 | The Catacombs | Dim, player light, faint fog, whispers |
  | 3 | The Drowned Temple | Teal gloom, fog, more whispers |
  | 4 | The Red Below | Near-black red, small light circle, frequent whispers, scarier music |

- **Bosses**, each with bullet-hell patterns and an enraged phase 2:
  - Gloop, the Hungry: hops, shockwave rings, spawns slimes
  - The Hollow Wraith: spirals, fans, teleports with homing orbs
  - Akaoni, Red Blade: dashes, sword waves, bullet walls
  - The Eye Below: aimed streams, double spirals, rings, summons
- **16 monsters** (Ninja Adventure) across 8 behaviours: chaser, hopper, flyer, turret, gunner, charger, burrower, spinner. Their attacks are aimed shots, spreads, rings, bursts, spirals and homing orbs. HP scales with depth.
- **48 items** in quality tiers 0 to 4. They cover stat ups, burn, freeze, chain lightning, homing, piercing, bouncing, splitting, explosive shots, orbiting shuriken, spirit familiars, flight, caltrops and HP/armor. There are 4 active items: a reroll die, Pan Flute, Book of Blanks and a D20. Stats stack with the Slime-Out rule: `final = (base + sum flat) * (1 + sum percent)`.
- **16 synergies.** Owning certain item or gun pairs unlocks a bonus with a rainbow "SYNERGY!" popup, for example Napalm, Storm Front, Railgun and Buckshot Storm.
- **18 guns** (4 starters + 14 found), drawn 1:1 in Aseprite. They include a pistol, revolver, crossbow, spark wand, SMG, shotgun, bubble gun, rifle, flamethrower, ricochet gun, splitter, rocket launcher, ray gun, zapper, star ring, gatling and homing launcher. Found guns have limited ammo; ammo crates refill them. You carry up to 8 guns.
- **Gungeon touches.** Dodge-roll i-frames with afterimages, armor that absorbs a hit and clears nearby bullets, a gun inventory, brown chests and key-locked chests.
- **Isaac touches.** Half-heart health, coins/bombs/keys, pedestal item banners with quality colours, a pickup pose, a minimap with room icons, rocks you can bomb, and shops.
- **4 heroes** (Ninja Adventure): Kaze the Ninja, Tetsu the Samurai, Rin the Hunter and Hiko the Sorcerer, each with their own hearts, starting gun and perk.
- **Floor-start save.** Quitting mid-floor and pressing Continue rebuilds the same floor from its seed with the inventory you had when you arrived.
- **Juice.** Screen shake with spring kick, hit-stop, hit flash, squash and stretch, dust, casings, muzzle flares, HDR glow, a CRT filter, damage numbers, an iris scene wipe and a low-health pulse.
- **Options** (audio, video, crosshair), plus a pause screen listing every player's stats, items and synergies.

## Built for co-op later

Couch and online co-op are planned. The code is already shaped for them:

- Each player has a `PlayerState` (inventory) and a `PlayerInput` bound to a device (-1 = keyboard/mouse, 0+ = gamepad). Gameplay never reads `Input` directly.
- **One shared floor.** Every room exists at once at its grid position, so players can split up and clear different rooms at the same time. A room cleared by anyone is cleared for everyone. Door state lives in shared `FloorMap.DoorInfo` objects.
- **Shared enemies.** Each enemy has one HP pool, and all damage goes through `take_damage()`, so online play can make the host authoritative. Enemies only target players in their own room.
- **Boss gate.** The boss door only opens when every living player is standing at it.
- All randomness for floor layout comes from the run seed, and enemy bullets spawn through one function (`EnemyBullet.fire`).

## Project layout

```
scripts/autoload/  Events (shake/hit-stop bus), Settings, Controls, Sound, SceneFader, Run (run state + save)
scripts/data/      Stats, ItemDB, GunDB, SynergyDB, EnemyDB, CharacterDB, FloorThemes, RoomLayouts, PlayerState
scripts/world/     Game (floor controller), FloorMap (generation), Room, Door, Obstacle, Pickup, Pedestal, Chest, Trapdoor, GameCamera
scripts/actors/    Player, PlayerInput, Gun, Projectile, EnemyBullet, Enemy, Boss, Bomb, Explosion, Hazard, Orbital, Familiar, ActiveItems
scripts/fx/        Fx spawners, DamageNumber, ChainLightning, SpriteSheetUtil
scripts/ui/        HUD, Minimap, MainMenu (+ hero select), PauseMenu, EndScreen, OptionsMenu, Reticle, CRT
art_src/           Aseprite sources + batch Lua builders (build_guns.lua, build_props.lua, ninja_lib.lua)
tests/             Headless tests + screenshot harness
```

Several systems were carried over from Slime-Out: the event bus, settings, the sound director, the scene fader, the camera shake, the CRT and iris shaders, the options menu, the reticle and damage numbers.

## Tests

```powershell
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/check_scripts.tscn   # every script compiles
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/test_data.tscn       # data, layouts, 800 generated floors, saves
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/smoke_run.tscn       # a bot plays all 4 floors to victory
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --path . res://tests/shot.tscn -- scenario=combat floor=3 out=C:/tmp/shot.png
```

Screenshot scenarios: `start`, `combat`, `boss`, `shop`, `treasure`, `menu` and `select`. Optional parameters are `floor=`, `hero=`, `items=a,b`, `guns=a,b`, `wait=` and `fire=`.

## Rebuilding art

Guns, bullets, doors and the few missing icons are authored as palette grids in Lua and built with Aseprite:

```powershell
Start-Process -Wait "C:\Program Files (x86)\Steam\steamapps\common\Aseprite\Aseprite.exe" -ArgumentList '-b --script-param "root=<project path>" --script "<project path>/art_src/tools/build_guns.lua"'
```

Then run `godot --headless --path . --import`.

## Credits and licences

- **Ninja Adventure Asset Pack** by Pixel-boy and AAA (CC0): characters, monsters, bosses, tilesets, items, FX, UI, font, music and sound effects. See `assets/ninja/LICENSE.txt`.
- **Floor 38 original art and audio** (made in Aseprite and Godot for Slime-Out and Below the Surface): guns, bullets, doors, pickups, muzzle flash, sparks, casings, reticle and the weapon foley in `assets/audio/sfx`.
- Only CC0 or self-made assets are used.
