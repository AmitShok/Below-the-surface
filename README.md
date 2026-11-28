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

## Features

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

## Co-op (couch and online, up to 4 players)

Both modes follow the same rules:

- **One shared floor.** Players can split up and explore or clear different rooms at the same time. A room cleared by anyone is cleared for everyone.
- **Shared enemies.** Each enemy has one HP pool. If you deal 50% of its HP and your buddy deals the other 50%, it dies for both of you.
- **The boss room is entered together.** The boss door stays shut until every living player is standing at it ("EVERYONE MUST BE HERE TO FACE THE BOSS").
- **Downed players** come back with a heart when the floor's boss dies, and at the start of the next floor. The run ends when nobody is left standing.
- Each player has their own hearts, items, guns, coins, keys and bombs. Rooms get a few extra enemies per extra player.

**Couch co-op** (main menu, then COUCH CO-OP):

- P1 plays on keyboard and mouse. Anyone pressing **A** or **Start** on a gamepad joins as the next player.
- Browse heroes with left/right and ready up with A or Enter. When everyone is ready, the run starts.
- While everyone is in the same room the screen frames that room. When players split up, the screen splits: side by side for 2 players, quadrants for 3–4, each pane following its player at zoom 2.
- Gamepad players get an aim arrow. Gamepad 0 stops driving P1 once it belongs to P2.

**Online co-op** (main menu, then ONLINE CO-OP):

- One player hosts (UDP port **7777**) and the others join with the host's address. The lobby shows the host's LAN address.
- On the same network that just works. Over the internet the host has to forward UDP port 7777 on their router.
- Everyone picks a hero in the lobby, then the host presses START RUN. Online runs are not saved.
- **How sync works:**
  - **The host owns the shared world:** room fights, enemy AI and HP, enemy bullets, pickups, item stands, chests, rerolls and floor flow.
  - **Your own machine owns your hero:** movement, aiming and bullets are simulated locally and mirrored to the others, so controls feel instant. Your hits on an enemy are sent to the host, which owns the HP.
  - Every machine builds the same floor from the run seed. Item rolls online only exclude what has already appeared on the floor, so all machines roll the same things.
  - Code: `scripts/autoload/net.gd`, plus the `net_*` and `rq_*` handlers in `scripts/world/game.gd`.

## Menus and feel

- **Font:** the game uses the Ninja Adventure 8x8 bitmap font, turned into a proportional, integer-scaled pixel font (`art_src/tools/build_font.gd`) with crisp 1px outlines.
- **Title screen:** sits on a live dungeon room with flickering torches, wandering monsters, heroes dashing past, drifting dust, fog and mouse parallax. The title letters wave and shimmer.
- **Menu style:** all menus use the Ninja Adventure wood UI theme at the game's pixel density.
- **Hero cards:** each shows the hero turning on a glowing plinth, hearts and armor shields, speed/damage/luck pips and the starting gun. When ready, the card gets a gold frame and the hero does a victory hop.
- **Player animation:**
  - Spring-based squash and stretch.
  - A walk cycle driven by distance travelled, so feet never slide.
  - Facing hysteresis, so aiming near a diagonal doesn't flicker.
  - A lean into movement.
  - A real dodge roll: a crouch, then hand-drawn tumble frames (each hero curls into a ball in their own colours; the cap and belt travel round it - nothing is rotated), skips and dust, then a squashy landing.
  - Mechanical reloads per gun type (`scripts/actors/reload_anim.gd`): magazines drop out and slide in, revolver casings eject and rounds click in one by one, shotguns break open, bolts and rockets slide in, wands gather motes of light, power cells eject glowing, the flamethrower vents. A reload bar over the head flashes when ready.
  - An arms-up pose when picking up items.

## Project layout

```
scripts/autoload/  Events (shake/hit-stop bus), Settings, Controls, Sound, SceneFader, Run (run state + save), Net (online co-op)
scripts/data/      Stats, ItemDB, GunDB, SynergyDB, EnemyDB, CharacterDB, FloorThemes, RoomLayouts, PlayerState
scripts/world/     Game (floor controller + net handlers), FloorMap (generation), Room, Door, Obstacle, Pickup, Pedestal, Chest, Trapdoor, GameCamera, PlayerView (split-screen)
scripts/actors/    Player, PlayerInput, Gun, Projectile, EnemyBullet, Enemy, Boss, Bomb, Explosion, Hazard, Orbital, Familiar, ActiveItems
scripts/fx/        Fx spawners, DamageNumber, ChainLightning, SpriteSheetUtil
scripts/ui/        HUD, Minimap, MainMenu (title, hero select, couch + online lobbies), HeroCard, Wood (UI kit), PauseMenu, EndScreen, OptionsMenu, Reticle, CRT
art_src/           Aseprite sources + builders (build_guns.lua, build_props.lua, build_roll.lua, ninja_lib.lua, build_font.gd)
tests/             Headless tests, two-process online test, screenshot harness
```

Several systems were carried over from Slime-Out: the event bus, settings, the sound director, the scene fader, the camera shake, the CRT and iris shaders, the options menu, the reticle and damage numbers.

## Tests

```powershell
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/check_scripts.tscn   # every script compiles
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/test_data.tscn       # data, layouts, 800 generated floors, saves
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/smoke_run.tscn       # a bot plays all 4 floors to victory
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/couch_test.tscn      # 2 local players: split-screen, shared rooms, boss gate
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --path . res://tests/shot.tscn -- scenario=combat floor=3 out=C:/tmp/shot.png
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --path . res://tests/anim_test.tscn -- out=C:/tmp/anim.png   # contact sheet: dodge roll + every reload style
```

**Online test**: two real processes over ENet. Start the host in one terminal, then the client in another:

```powershell
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/net_test.tscn -- role=host port=7791
```

```powershell
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/net_test.tscn -- role=client port=7791
```

Both should print `NET RESULT ...: PASS` and the same `FLOOR SIG`. The test checks:

- The lobby and run start.
- Identical floors on both machines.
- Mirrored movement.
- Replicated fights.
- The client's hits killing the host's enemies (shared HP).
- Room clears on both machines.
- Host-owned pickups granted to the client.
- The boss gate, and descending to floor 2 together.

Screenshot scenarios: `menu`, `select`, `couch`, `online`, `start`, `combat`, `boss`, `shop`, `treasure` and `split` (2 couch players in different rooms). Optional parameters are `floor=`, `hero=`, `players=`, `items=a,b`, `guns=a,b`, `wait=` and `fire=`.

## Rebuilding art

Guns, bullets, doors and the few missing icons are authored as palette grids in Lua and built with Aseprite:

```powershell
Start-Process -Wait "C:\Program Files (x86)\Steam\steamapps\common\Aseprite\Aseprite.exe" -ArgumentList '-b --script-param "root=<project path>" --script "<project path>/art_src/tools/build_guns.lua"'
```

Then run `godot --headless --path . --import`.

## Credits and licences

- **Ninja Adventure Asset Pack** by Pixel-boy and AAA (CC0): characters, monsters, bosses, tilesets, items, FX, wood UI theme, input icons, 8x8 font, music and sound effects. See `assets/ninja/LICENSE.txt`.
- **Floor 38 original art and audio** (made in Aseprite and Godot for Slime-Out and Below the Surface): guns, bullets, doors, pickups, muzzle flash, sparks, casings, reticle and the weapon foley in `assets/audio/sfx`.
- Only CC0 or self-made assets are used.
