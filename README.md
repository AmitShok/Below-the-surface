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
| Cheat menu (testing) | F1 or ` | - |

## Features

- **Procedural floors.** Isaac-style growth on a 9x9 grid. Every floor has a start room, combat rooms, a treasure room, a shop and a boss room, plus a hidden secret room you blow open with a bomb. A floor has 10 to 18 rooms and gets bigger as you go deeper. 50 combat layouts (rocks, stone blocks, pits, spikes, crates) are randomly mirrored. Every run gets a new random seed, so the layout, rooms and loot are different each time.
- **Floor omens.** Each floor may roll a curse or a blessing from the run seed, so co-op machines agree on it. The omen shows under the floor title.
  - Curse of Darkness: your light shrinks.
  - Curse of the Unknown: no map.
  - Blood Moon: tougher monsters that drop more coins.
  - Blessing of Plenty: more room loot.
  - Blessing of Greed: cheaper shops.
- **Room flow.** Doors lock until a room is cleared. Clearing a room charges active items and may drop a reward (coins, hearts, keys, bombs, ammo, armor, chests). The shop and later treasure rooms need a key. The camera frames one room at a time (zoom 3) and glides between rooms.
- **7 floors of rising dread.** It is uneasy from the first room and terrifying by the last. A dread director (`scripts/world/horror.gd`) reads each floor's settings from `scripts/data/floor_themes.gd`.

  | Floor | Name | What changes |
  |---|---|---|
  | 1 | The Cellar | Dim light, one pair of eyes watching from the dark, old blood, rare whispers |
  | 2 | The Catacombs | Darker, film grain, colour fringing, shadow figures that vanish when you look at them, short blackouts |
  | 3 | The Drowned Temple | Teal gloom, a heartbeat, warnings scrawled in blood ("TURN BACK"), detuned music, flickering light, something behind you after a blackout |
  | 4 | The Red Below | Near-black red, a tiny light circle, up to 5 pairs of eyes, figures that creep closer, tremors, screen tearing, constant whispers and a low drone |
  | 5 | The Rot Gardens | Sickly green rot, up to 6 pairs of eyes, heavier distortion, more figures |
  | 6 | The Flesh Halls | Walls of raw flesh, a blood-red cast, a racing heartbeat, more blood everywhere |
  | 7 | The Abyss | Almost no light, up to 8 pairs of eyes, blackouts every few seconds of calm, the deepest detuned music |

  Blackouts never happen mid-fight. The heartbeat speeds up at low health. Eyes close and back away when you get near. The heartbeat, sting, creak and drone sounds are synthesised at startup.

  The world itself gets worse as you go down:
  - **Corruption** (`shaders/monster.gdshader`): from floor 3, monsters and bosses darken towards a bruised red-violet, their eyes and teeth burn crimson, and dark veins pulse through them, more each floor.
  - **The dead stay.** Every kill leaves its body lying on its side in a pool of its own blood (Bloaters and splitters leave nothing whole).
  - **Bloody walls.** Splatters on the wall faces with drips running down to the floor, more each floor; from floor 4, long smears dragged across the floor.
  - **Curses show:** Curse of Darkness makes your light flicker and tightens the vignette, Blood Moon reddens the whole floor, and Curse of the Unknown fills the lost map with static.
  - **Boss entrances:** cinematic letterbox bars, a camera punch, a roar, the boss's name and a line about it ("Built from everyone who came before.").
  - **Boss deaths:** the boss freezes in slow motion, convulses and bleeds from everywhere, then bursts in a white flash into a rain of gore and leaves its giant body behind.

- **10 bosses**, each with bullet-hell patterns and an enraged phase 2. Each floor has a pool of 2-3 bosses and the floor seed picks one, so co-op machines agree and runs differ. Floor 7 always ends with The Maw. Bosses carry a dim red light so they show on the darkest floors.
  - Gloop, the Hungry (floor 1): hops, shockwave rings, spawns slimes
  - The Brood Mother (floors 1-2): skitters around laying bullet trails, lays eggs that hatch into bursts (and spiders when enraged), webs of slow orbs
  - The Hollow Wraith (floors 2, 6): spirals, fans, teleports with homing orbs
  - The Bone Colossus (floors 2-3): ground slams, bone fans, bones raining from the ceiling, summons skulls
  - The Drowned One (floors 3-4): curling tentacle spirals, slowly accelerating ink rings, dives and resurfaces next to you
  - Akaoni, Red Blade (floors 3-4): dashes, sword waves, bullet walls
  - The Eye Below (floors 4-5): aimed streams, double spirals, rings, summons
  - The Amalgam (floors 5-6): heartbeat rings, gore spew, crawls towards you spinning bullets, splits off larvae and brutes
  - The Hanged (floors 5-6): swings across the room dropping a bullet curtain, homing whispers, vanishes and drops right above you
  - The Maw (floor 7): vomits fire cones, inhales and drags you towards its teeth while rings close in, walls of teeth from both sides, spits monsters

  The six new bosses are drawn by `art_src/tools/build_bosses.lua`, a small pixel-art generator (filled shapes, top-lit shading, 1px outlines) that matches the Ninja Adventure density.
- **21 monsters** across 11 behaviours: chaser, hopper, flyer, turret, gunner, charger, burrower, spinner, exploder, warden and stalker. Their attacks are aimed shots, spreads, rings, bursts, spirals and homing orbs. HP scales with depth. 16 come from Ninja Adventure, and 5 are drawn by `art_src/tools/build_enemies.lua`:
  - Bloater: swells up and bursts into a bullet ring when you get close.
  - Crawler: splits into two fast Crawlets when it dies.
  - Warden: hangs back and shields nearby monsters, which take 65% less damage and glow violet.
  - Stalker: nearly invisible in the dark until it is close.
- **Elite monsters.** Any monster may spawn as an elite: about 7% on floor 1, rising to about 21% on floor 7. Elites have more HP, carry a light in their colour that shows even in the dark, and always drop a valuable pickup.
  - Frenzied: faster, attacks more often.
  - Bloated: huge and tough, bursts into a bullet ring when it dies.
  - Spectral: see-through, drifts over rocks and pits.
- **Special rooms.** Spare dead ends can become one of these (each about half of all floors, never twice on one floor), with their own map and door icons:
  - Challenge arena: the doors lock for 3 waves of monsters, each bigger than the last; survive them for an item and a chest.
  - Curse room: behind a red skull door that bites you for half a heart on the way in and out (fliers excepted). Inside is a strong item, or a gold chest and coins.
  - Sacrifice altar: step on the spikes to give half a heart of real blood (armor can't pay). The gifts get better the more you give on that floor. It won't take your last half heart.
  - Every shop also has a slot machine: 1 coin a spin, usually nothing, sometimes coins, a key, a bomb, a heart, a jackpot or a trinket.
- **58 items** in quality tiers 0 to 4 (Junk, Common, Rare, Epic, Legendary). Rarer tiers roll much less often. On floor 1 a treasure room gives a Legendary item about 3% of the time and an Epic one about 11%, and the odds rise a little each floor. They cover stat ups, burn, freeze, chain lightning, homing, piercing, bouncing, splitting, explosive shots, orbiting shuriken, spirit familiars, flight, caltrops and HP/armor. There are 11 active items (Q): a reroll die, Pan Flute, Book of Blanks, a D20, Rusty Shovel (digs up a pickup), Pickaxe (smashes every rock in the room), Soul Jar (heals a heart), Holy Water (damages and freezes everything near you), Reaper's Sickle (a spinning slash), Bone Die (rerolls every passive item you carry) and Blood Rite (bleed half a heart to hurt every monster in the room). Stats stack with the Slime-Out rule: `final = (base + sum flat) * (1 + sum percent)`.
- **14 trinkets** (hand-drawn charms) with small, quirky effects. You carry one at a time, and picking up another drops the old one. They come from chests, rocks, room rewards and half of all shops, and show next to your counters. Some examples:
  - Four-Leaf Clover: rarer items show up more often.
  - Rusty Key: 1 in 3 locks open without using a key.
  - Blood Vial: kills drop half hearts.
  - Gold Tooth: shops are 25% cheaper.
  - Lodestone: pickups fly to you.
  - Treasure Map: chests hold more loot.
- **Chests.**
  - Brown chests are free and spill 2-3 everyday pickups, rarely a trinket.
  - Gold chests need a key. They hold 4-6 valuable pickups (gold coins, full hearts, armor, keys), often a trinket, and in rare cases an item or a gun.
- **Challenges and unlocks.** 20 challenges unlock heroes, items, guns and trinkets, for example kill 250 monsters, reach a 25 kill combo, open 5 locked chests or win a run. Locked things never appear in a run until their challenge is done. Progress is saved in `user://profile.json`.
  - Unlockable heroes: Gen the Master (clear 25 fights without a scratch) and Osso the Restless (die 10 times).
  - Unlockable items: Tesla Link, Bat Wings, Blood Pact, Holy Grail, Reaper's Sickle (kill 15 elites), Blood Rite (10 altar sacrifices), Bone Die (reach The Abyss), Storm Hammer (finish 3 daily runs), Demon Core (win on Descent 1), Golden Bullets (hold 99 coins) and Anvil (win in under 25 minutes).
  - Unlockable guns: Storm Coil, Gatling and Seeker Launcher.
  - Unlockable trinkets: Four-Leaf Clover, Gold Tooth, Fuse Cap and Bone Charm.
- **Codex** (main menu). Lists every item, gun and trinket:
  - Things you have picked up are shown in full.
  - Things you haven't found yet are dark silhouettes.
  - Locked things have a padlock and name their challenge.
  - A Challenges tab shows progress bars and rewards.
  - A Records tab lists your last 50 runs: heroes, floor reached, how it ended ("KILLED BY THE MAW"), score, time, kills, bosses and the build. Lifetime runs, wins and best score are shown underneath.
- **Score.** Every run is scored on floors reached, kills, bosses, elites and best combo, plus a win bonus that is bigger the faster you win, all multiplied by the Descent level. The end screen shows the score and how the run ended, and marks a new best.
- **Daily run** (main menu). One seed and one starting hero per day (UTC), the same for everyone, on Normal with every item in the pool. Your best daily score for today shows under the title menu and on the end screen.
- **Tesla Link** (quality 3) works like Isaac's Technology Zero. When you fire, the new shot links by lightning to your most recent shot still in flight. A lost link is never re-made (the shot hit something, expired or bounced), but later shots can still link to that shot, so a stream of bullets becomes a crackling chain. Familiar shots join in. Arcs deal 30% of the bullet's damage 15 times a second to anything they cross, with no length limit.
- **27 synergies.** Owning certain item or gun pairs unlocks a bonus with a rainbow "SYNERGY!" popup, for example Napalm, Storm Front, Railgun, Faraday Cage (Tesla Link + Thunder Scroll), Thunderstorm (Storm Coil + Tesla Link), Hemomancy (Blood Pact + Blood Rite) and Gravedigger (Rusty Shovel + Pickaxe). The active item you hold counts towards synergies.
- **19 guns** (4 starters + 15 found), drawn 1:1 in Aseprite. They include a pistol, revolver, crossbow, spark wand, SMG, shotgun, bubble gun, rifle, flamethrower, ricochet gun, splitter, rocket launcher, ray gun, zapper, star ring, gatling, homing launcher and the **Storm Coil**. The Storm Coil is a hitscan gun whose bolt hits the enemy nearest your aim and chains to 3 more. Found guns have limited ammo; ammo crates refill them. You carry up to 8 guns.
- **Gungeon touches.** Dodge-roll i-frames with afterimages, armor that absorbs a hit and clears nearby bullets, a gun inventory, free and key-locked chests.
- **Isaac touches.** Half-heart health, coins/bombs/keys, pedestal item banners with quality colours, a pickup pose, a minimap with room icons and markers for items, chests and pickups left behind in visited rooms (hold M for the full map), icons over the doors of treasure, shop, boss and secret rooms, rocks you can bomb, and shops.
- **6 heroes** (Ninja Adventure): Kaze the Ninja, Tetsu the Samurai, Rin the Hunter and Hiko the Sorcerer, plus two you unlock: Gen the Master (crits often, hits hard, rolls quickly) and Osso the Restless (1 heart but 3 bone armor, +25% damage). Each has their own hearts, starting gun, perk and hand-drawn dodge roll. Locked heroes show as silhouettes with their challenge on the hero-select screen.
- **Floor-start save.** Quitting mid-floor and pressing Continue rebuilds the same floor from its seed with the inventory you had when you arrived.
- **Descent levels** (difficulty after your first win). Winning a run unlocks Descent 1, and winning at a level unlocks the next, up to 8. Pick the level on the hero-select screen with W/S or the d-pad (or click it). Each level adds its rule on top of all the ones below:
  1. Hard: monsters and bosses have 25% more HP.
  2. Swift Death: enemy bullets fly 15% faster.
  3. Famine: rooms never reward hearts.
  4. The Strong: elite monsters are twice as common.
  5. Wrath: bosses become enraged at 75% HP.
  6. Frail: you start with one heart less.
  7. Toll: shops charge 30% more.
  8. Doom: every floor is cursed.

  Online runs use the host's level. The end screen shows the level, and a win announces the next one unlocking.
- **Sound.** Every gun has its own pitch, so guns that share a sound type still sound different. Gore has its own synthesised sounds: a wet squelch for every death, splats as chunks land, and bones cracking.
- **Juice.** Screen shake with spring kick, hit-stop, hit flash, squash and stretch, dust, casings, muzzle flares and muzzle light, HDR glow, a CRT filter, damage numbers, an iris scene wipe and a low-health pulse. Also:
  - Kill combos build a counter with callouts and coin bursts.
  - Clearing a room gives slow-mo, a camera punch and a flash, plus a FLAWLESS bonus if nobody was hit.
  - Gore:
    - Every hit sprays blood that lands as spatters.
    - Deaths throw flesh and bone chunks that bounce, smear and stay, and leave a pool that seeps out.
    - Wounded monsters drip, and walking through a pool leaves bloody footprints.
    - Impacts kick up dust and chips instead of sparkles.
  - Coins and ammo are pulled toward you.
  - Enemies fade in through a summoning ring.
  - HUD counters pop, hearts shake and ripple, and low ammo blinks.
- **Flight.** Flying heroes grow flapping wings and hover above rocks and pits, drawn on top of them, with their shadow left on the ground.
- **Build viewer.** Hold I (gamepad Back) or pause to see every item, gun, trinket, stat and synergy you have, as in Isaac's pause screen. Select an item to read what it does.
- **Options**, in the wood UI style at the game's pixel scale (`Wood.theme()`) and fully playable with a gamepad: d-pad/stick to move, left/right to change, A to toggle, LB/RB to switch tabs, B to go back. Tabs:
  - Audio, Video, Crosshair and Aim (the gamepad aim arrow).
  - **Access:** gore (Full; Reduced, which halves the blood with no chunks or bodies; Off, which shows dust instead of blood with no stains or bloody walls), screen flash strength, colourblind rarity colours (an Okabe-Ito palette that stays distinct for every common colour-vision type), a Large HUD, and screen shake.
  - **Controls:** rebind every action's key and its controller button. Click a binding, then press the new key or button; Esc or Start cancels. Arrow keys and Shift keep working as extra keys.
- **Prompts follow you.** The first room's help text switches between keyboard and controller wording, depending on what you touched last, and shows your own bindings. So does the hero-select hint.
- **Pause screen** listing every player's stats, items and synergies.
- **Skins and gun finishes.** Every hero has three unlockable skins: 150 kills, 3 bosses and one win as that hero. Seven finishes recolour your starting gun: Rusted (300 kills), Bone (10 elites), Jade (5 bosses), Crimson (40 combo), Spectral (15 flawless rooms), Obsidian (reach floor 7) and Solid Gold (3 wins). On hero select, press Q (pad X) or click the hero to change skin, and E (pad Y) or click the gun to change finish; right click goes back. A locked look shows what unlocks it and how close you are, and you can't ready up in it. Your choice is saved per hero, and online partners see your look. A toast announces each unlock.

## Cheat menu (testing)

Press **F1** (or **`**) in a run, or pick CHEATS (F1) in the pause menu. The game pauses while it is open (online, only the host can use it).

- **BUILD:** everything you carry. Click an item, active, gun or trinket to remove it (its stats and synergies go with it). REMOVE ALL wipes back to your starter gun.
- **ITEMS / GUNS / TRINKETS:** every one, searchable. MODE: SPAWN puts a free stand next to you; MODE: GIVE puts it straight into your build.
- **MONSTERS:** any monster, as an elite (frenzied, bloated, spectral) and x1/3/5/10. **BOSSES:** any boss, in the room you stand in.
- **DROPS:** every pickup, chests, random item / gun / trinket stands, a trapdoor.
- **CHEATS:** toggles that last for the rest of the run: invincible, infinite ammo, no reload, one-hit kills, rapid fire, always crit, super speed, flight, freeze monsters, active always ready. Plus full heal, +1 heart, armor, 99 coins / keys / bombs, refill ammo, charge active, kill room, clear bullets, reveal map, go to boss, next floor, clear build.

## Co-op (couch and online, up to 4 players)

Both modes follow the same rules:

- **One shared floor.** Players can split up and explore or clear different rooms at the same time. A room cleared by anyone is cleared for everyone.
- **Shared enemies.** Each enemy has one HP pool. If you deal 50% of its HP and your buddy deals the other 50%, it dies for both of you.
- **The boss room is entered together.** The boss door stays shut until every living player is standing at it ("EVERYONE MUST BE HERE TO FACE THE BOSS").
- **Downed players** can be revived: stand next to them (no button needed) and a ring fills around them; after 3 seconds they get back up with a heart. Walking away lets the ring drain slowly. They also come back on their own when the floor's boss dies, and at the start of the next floor. The run ends when nobody is left standing.
- **Pings.** Press G or the middle mouse button (d-pad up or right-stick click on a pad) to mark where you aim. The marker is in your colour and says what's there (the item's name, LOOK OUT for monsters, CHEST, GOLD CHEST, the pickup), and it blinks on everyone's minimap. Online partners see it too.
- **Co-op-only items** that never roll in a solo run:
  - Letter From Home: damage and speed up, revive 50% faster.
  - Blood Oath: damage and fire rate up, revived partners get an extra heart.
  - Shared Meal: +1 heart container and a full heal, revive faster.
- Each player has their own hearts, items, guns, coins, keys and bombs. Rooms get a few extra enemies per extra player.

**Couch co-op** (main menu, then COUCH CO-OP):

- P1 plays on keyboard and mouse. Anyone pressing **A** or **Start** on a gamepad joins as the next player.
- Browse heroes with left/right and ready up with A or Enter. When everyone is ready, the run starts.
- While everyone is in the same room the screen frames that room. When players split up, the screen splits: side by side for 2 players, quadrants for 3–4, each pane following its player at zoom 2.
- Walk into the door of a room where a fight is going on to join it mid-fight. From the inside the door stays shut until the room is cleared.
- Gamepad players get a thin aim arrow that circles their gun (correct for every gun, since it uses each gun sprite's centre). The Aim arrow options tab customises it: style (arrow, chevron, triangle, dot, dotted line, laser), what it centres on (gun, barrel tip or player), distance, size, thickness, hero or custom colour, opacity, outline, a dotted guide line, a kick when firing, and showing it for mouse players too. Gamepad 0 stops driving P1 once it belongs to P2.

**Online co-op** (main menu, then ONLINE CO-OP):

- One player hosts (UDP port **7777**) and gets a **room code** like `7KQ2M-9XA4B`. COPY CODE puts it on the clipboard to send to friends, who type it into the JOIN box. The code packs the host's address and port, borrowed from Hide iT. It forgives lower case, spaces and O/I/L typos, and a plain IP or `ip:port` still works.
- For the internet, the host's game asks the router to open UDP port 7777 by itself (UPnP), so on most home routers nothing needs setting up. The lobby then shows the internet ROOM CODE, with the SAME WIFI code next to it.
- If the router can't be opened, the lobby shows a WIFI CODE instead. It works for friends on the same network, or over the internet through a VPN such as Tailscale or ZeroTier, which makes the computers look like they share a network. Otherwise the host can forward UDP port 7777 by hand.
- Everyone picks a hero in the lobby, then the host presses START RUN. Online runs are not saved.
- **How sync works:**
  - **The host owns the shared world:** room fights, enemy AI and HP, enemy bullets, pickups, item stands, chests, rerolls and floor flow.
  - **Your own machine owns your hero:** movement, aiming and bullets are simulated locally and mirrored to the others, so controls feel instant. Your hits on an enemy are sent to the host, which owns the HP.
  - Every machine builds the same floor from the run seed. Item rolls online only exclude what has already appeared on the floor, so all machines roll the same things.
  - Code: `scripts/autoload/net.gd`, plus the `net_*` and `rq_*` handlers in `scripts/world/game.gd`.

## Menus and feel

- **Font:** a hand-drawn 5x7 pixel font with true lowercase and clear digits. `art_src/tools/build_font.lua` draws the sheet and `build_font.gd` turns it into a proportional, integer-scaled font.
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
scripts/autoload/  Events (shake/hit-stop bus), Settings, Controls, Sound, SceneFader, Profile (codex + challenges), Run (run state + save), Net (online co-op)
scripts/data/      Stats, ItemDB, GunDB, TrinketDB, ChallengeDB, SynergyDB, EnemyDB, CharacterDB, FloorThemes, RoomLayouts, PlayerState
scripts/world/     Game (floor controller + net handlers), Horror (dread director), Juice, FloorMap (generation), Room, Door, Obstacle, Pickup, Pedestal, Chest, Trapdoor, GameCamera, PlayerView (split-screen)
scripts/actors/    Player, PlayerInput, Gun, Projectile, TeslaLinks, EnemyBullet, Enemy, Boss, Bomb, Explosion, Hazard, Orbital, Familiar, ActiveItems
scripts/fx/        Fx spawners, Blood (gore), DamageNumber, ChainLightning, SpriteSheetUtil
scripts/ui/        HUD, Minimap, BuildPanel, Codex, MainMenu (title, hero select, couch + online lobbies), HeroCard, Wood (UI kit), PauseMenu, EndScreen, OptionsMenu, Reticle, CRT
art_src/           Aseprite sources + builders (build_guns.lua, build_props.lua, build_blood.lua, build_trinkets.lua, build_mini_icons.lua, build_roll.lua, ninja_lib.lua, build_font.gd)
tests/             Headless tests, two-process online test, screenshot harness
```

Several systems were carried over from Slime-Out: the event bus, settings, the sound director, the scene fader, the camera shake, the CRT and iris shaders, the options menu, the reticle and damage numbers.

## Tests

```powershell
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/check_scripts.tscn   # every script compiles
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/test_data.tscn       # data, layouts, 800 generated floors, saves
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/smoke_run.tscn       # a bot plays all 7 floors to victory
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/couch_test.tscn      # 2 local players: split-screen, shared rooms, boss gate
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/path_test.tscn       # monsters path round rock cups, pit lines and L-walls; shots stop on walls, fly over pits
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/items_test.tscn      # Gunsmith's Die rerolls the held gun, Six-Sided Die rerolls a shop
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/combo_test.tscn      # Arsenal combos: gun perks, trinket synergies, poison/fear/execute, souls, boomerang, Broken Watch, Mirror Shard
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/cheat_test.tscn      # cheat menu: give/spawn/remove, monsters, bosses, drops, toggles (invincible, infinite ammo...)
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . res://tests/skins_test.tscn      # every skin and finish recolours its art, unlock counters, saved choice, online entries, hero card lock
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

Screenshot scenarios: `menu`, `select`, `couch`, `online`, `start`, `combat`, `boss`, `shop`, `treasure`, `split` (2 couch players in different rooms), `near` (next to a special room, `kind=treasure`), `pause`, `codex` (`tab=0..3`), `padmenu` (gamepad A on the title menu), `padoptions` (drive the options screen with a pad), `rebind` (rebind Roll by key and pad and check the input map, then restore) and `end` (`players=`, `won=1`). Optional parameters are `floor=`, `hero=`, `players=`, `items=a,b`, `guns=a,b`, `wait=`, `fire=`, `build=1` (hold the build viewer), `scare=1` (spawn eyes and a shadow figure), `bleed=` (hit and kill enemies to show gore), `litter=1` (leave loot behind and open the map), `banner=1` and `trinket=id`, `spawn=skull,bloater:frenzied` (spawn monsters, `:elite`), `kind=` with `scenario=room` (enter a challenge / curse / sacrifice room), `offer=frames` (stand on the altar), `active=id` (use an active and print what it did), `lit=1` (full light, no dread, for inspecting art), `corrupt=0..1` (force monster corruption), `killboss=frames` (kill the boss and capture its death scene), `setting=key:value;key:value` (override settings in memory only, e.g. `gore:off`), `pad=1` (show controller prompts) and `boss=id` (force a boss, e.g. `scenario=boss boss=the_maw floor=7`). Tests use a blank in-memory profile, so they never touch your real progress. `scenario=select descent=3` shows the Descent selector.

**Balance report** - compares the game's numbers and flags outliers, writing `docs/balance.md`:

```powershell
& "C:\Users\Amit Shok\Desktop\Godot_v4.7-stable_win64.exe" --headless --path . -s res://tests/balance_report.gd
```

It covers:
- Guns, on sustained damage per second (reloads included) within their rarity tier.
- Passive items, on a stat-value score within their tier.
- Each floor, on how long its rooms and bosses take to kill with a modelled build.
- Rarity odds, measured from 10,000 rolls per floor.

It finds numbers that are far off, not whether a run is fun, so playtesting still decides the rest.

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
