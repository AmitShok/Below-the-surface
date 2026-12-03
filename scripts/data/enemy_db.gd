class_name EnemyDB
extends RefCounted
## Ninja Adventure monsters (64x64 sheets: 4 columns = down, up, left, right;
## 4 rows = animation frames) and the behaviour each one uses.
##
## brain:   chaser | hopper | flyer | turret | gunner | charger | burrower | spinner
## attack:  none | aimed | spread3 | ring | spiral | burst | homing
## cost:    budget points when filling a room; min_floor gates deeper monsters.
## HP is multiplied per floor in Enemy.setup().

const M := "res://assets/ninja/monsters/"
const X := "res://assets/art/monsters/"

const ENEMIES := {
	&"slime": { "name": "Slime", "sheet": M + "slime.png", "hp": 14.0, "speed": 34.0, "brain": "hopper", "attack": "none", "cost": 1, "min_floor": 1 },
	&"bat": { "name": "Bat", "sheet": M + "bat.png", "hp": 8.0, "speed": 58.0, "brain": "flyer", "attack": "none", "cost": 1, "min_floor": 1, "flying": true },
	&"spider": { "name": "Spider", "sheet": M + "spider.png", "hp": 10.0, "speed": 62.0, "brain": "chaser", "attack": "none", "cost": 1, "min_floor": 1 },
	&"eye": { "name": "Watcher", "sheet": M + "eye.png", "hp": 20.0, "speed": 0.0, "brain": "turret", "attack": "aimed", "cooldown": 1.7, "cost": 2, "min_floor": 1 },
	&"mushroom": { "name": "Sporecap", "sheet": M + "mushroom.png", "hp": 22.0, "speed": 18.0, "brain": "chaser", "attack": "ring", "cooldown": 3.2, "bullets": 6, "cost": 2, "min_floor": 1, "death_ring": 6 },
	&"cyclope": { "name": "Cyclops", "sheet": M + "cyclope.png", "hp": 28.0, "speed": 30.0, "brain": "gunner", "attack": "spread3", "cooldown": 2.0, "cost": 3, "min_floor": 1 },
	&"snake": { "name": "Viper", "sheet": M + "snake.png", "hp": 18.0, "speed": 40.0, "brain": "charger", "attack": "none", "cost": 2, "min_floor": 2 },
	&"skull": { "name": "Skull", "sheet": M + "skull.png", "hp": 16.0, "speed": 52.0, "brain": "chaser", "attack": "aimed", "cooldown": 2.6, "cost": 2, "min_floor": 2 },
	&"flam": { "name": "Wisp", "sheet": M + "flam.png", "hp": 22.0, "speed": 26.0, "brain": "gunner", "attack": "burst", "cooldown": 2.4, "bullets": 3, "cost": 3, "min_floor": 2, "fire": true },
	&"spirit": { "name": "Phantom", "sheet": M + "spirit.png", "hp": 20.0, "speed": 30.0, "brain": "flyer", "attack": "homing", "cooldown": 2.8, "cost": 3, "min_floor": 2, "flying": true, "ghost": true },
	&"lantern": { "name": "Lantern", "sheet": M + "lantern.png", "hp": 34.0, "speed": 0.0, "brain": "spinner", "attack": "spiral", "cooldown": 0.14, "cost": 4, "min_floor": 3, "fire": true },
	&"octopus": { "name": "Inkling", "sheet": M + "octopus.png", "hp": 30.0, "speed": 24.0, "brain": "gunner", "attack": "ring", "cooldown": 2.6, "bullets": 10, "cost": 3, "min_floor": 3 },
	&"owl": { "name": "Night Owl", "sheet": M + "owl.png", "hp": 24.0, "speed": 44.0, "brain": "flyer", "attack": "spread3", "cooldown": 2.2, "cost": 3, "min_floor": 3, "flying": true },
	&"beast": { "name": "Brute", "sheet": M + "beast.png", "hp": 60.0, "speed": 30.0, "brain": "charger", "attack": "none", "cost": 5, "min_floor": 3, "big": true },
	&"mole": { "name": "Mole", "sheet": M + "mole.png", "hp": 30.0, "speed": 0.0, "brain": "burrower", "attack": "ring", "cooldown": 2.6, "bullets": 8, "cost": 4, "min_floor": 4 },
	&"larva": { "name": "Larva", "sheet": M + "larva.png", "hp": 26.0, "speed": 22.0, "brain": "chaser", "attack": "none", "cost": 3, "min_floor": 2, "spawn_on_death": &"bat" },
	# Our own monsters (art_src/tools/build_enemies.lua).
	&"bloater": { "name": "Bloater", "sheet": X + "bloater.png", "hp": 24.0, "speed": 28.0, "brain": "exploder", "attack": "none", "cost": 2, "min_floor": 2, "death_ring": 12 },
	&"crawler": { "name": "Crawler", "sheet": X + "crawler.png", "hp": 18.0, "speed": 62.0, "brain": "chaser", "attack": "none", "cost": 2, "min_floor": 3, "spawn_on_death": &"crawlet" },
	&"crawlet": { "name": "Crawlet", "sheet": X + "crawler.png", "hp": 6.0, "speed": 74.0, "brain": "chaser", "attack": "none", "cost": 1, "min_floor": 99, "scale": 0.7 },
	&"warden": { "name": "Warden", "sheet": X + "warden.png", "hp": 30.0, "speed": 34.0, "brain": "warden", "attack": "homing", "cooldown": 3.6, "cost": 4, "min_floor": 4, "flying": true },
	&"stalker": { "name": "Stalker", "sheet": X + "stalker.png", "hp": 26.0, "speed": 48.0, "brain": "stalker", "attack": "none", "cost": 3, "min_floor": 5 },
}

## Bosses. Each floor has a pool; the floor seed picks one (so co-op machines
## agree and every run differs). Patterns and looks live in boss.gd.
## toughness scales the floor's boss HP (FLOOR_BOSS_HP).
const BOSSES := [&"giant_slime", &"giant_spirit", &"red_samurai", &"demon_cyclop"]
const BOSS_POOLS := [
	[&"giant_slime", &"brood_mother"],
	[&"giant_spirit", &"bone_colossus", &"brood_mother"],
	[&"drowned_one", &"red_samurai", &"bone_colossus"],
	[&"demon_cyclop", &"red_samurai", &"drowned_one"],
	[&"flesh_amalgam", &"the_hanged", &"demon_cyclop"],
	[&"the_hanged", &"flesh_amalgam", &"giant_spirit"],
	[&"the_maw"],
]
const FLOOR_BOSS_HP := [420.0, 620.0, 820.0, 1100.0, 1400.0, 1750.0, 2600.0]
const A := "res://assets/art/bosses/"
const BOSS_INFO := {
	&"giant_slime": { "name": "Gloop, the Hungry", "quote": "It ate the last ones whole.", "toughness": 1.0, "face": "res://assets/ninja/bosses/GiantSlime_face.png" },
	&"giant_spirit": { "name": "The Hollow Wraith", "quote": "It remembers being alive.", "toughness": 1.0, "face": "res://assets/ninja/bosses/GiantSpirit_face.png" },
	&"red_samurai": { "name": "Akaoni, Red Blade", "quote": "His blade has not been sheathed in a hundred years.", "toughness": 1.0, "face": "res://assets/ninja/bosses/GiantRedSamurai_face.png" },
	&"demon_cyclop": { "name": "The Eye Below", "quote": "It has watched you since the first floor.", "toughness": 1.0, "face": "res://assets/ninja/bosses/DemonCyclop_face.png" },
	&"brood_mother": { "name": "The Brood Mother", "quote": "Her children are hungry.", "toughness": 0.95, "face": A + "brood_mother_idle.png", "face_rect": Rect2(4, 8, 34, 34) },
	&"bone_colossus": { "name": "The Bone Colossus", "quote": "Built from everyone who came before.", "toughness": 1.05, "face": A + "bone_colossus_idle.png", "face_rect": Rect2(8, 0, 34, 34) },
	&"drowned_one": { "name": "The Drowned One", "quote": "It pulls the light down with it.", "toughness": 1.0, "face": A + "drowned_one_idle.png", "face_rect": Rect2(10, 2, 34, 34) },
	&"flesh_amalgam": { "name": "The Amalgam", "quote": "They are all still screaming inside.", "toughness": 1.1, "face": A + "flesh_amalgam_idle.png", "face_rect": Rect2(10, 6, 38, 38) },
	&"the_hanged": { "name": "The Hanged", "quote": "It is still waiting for someone to cut it down.", "toughness": 0.95, "face": A + "the_hanged_idle.png", "face_rect": Rect2(2, 8, 30, 30) },
	&"the_maw": { "name": "The Maw", "quote": "Everything ends here.", "toughness": 1.0, "face": A + "the_maw_idle.png", "face_rect": Rect2(6, 6, 54, 50) },
}


static func get_enemy(id: StringName) -> Dictionary:
	return ENEMIES.get(id, {})


## Ids allowed on `floor_number`.
static func pool(floor_number: int) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in ENEMIES:
		if ENEMIES[id].min_floor <= floor_number:
			result.append(id)
	result.sort()
	return result


static func hp_scale(floor_number: int) -> float:
	return 1.0 + 0.3 * (floor_number - 1)


## The boss waiting on `floor_number`, picked from its pool by the floor seed.
## Tests / screenshots only: force this boss everywhere.
static var forced_boss: StringName = &""


static func boss_for_floor(floor_number: int, floor_seed: int) -> StringName:
	if forced_boss != &"":
		return forced_boss
	var pool: Array = BOSS_POOLS[clampi(floor_number - 1, 0, BOSS_POOLS.size() - 1)]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([floor_seed, "boss"])
	return pool[rng.randi() % pool.size()]


static func boss_hp(boss_id: StringName, floor_number: int) -> float:
	var base: float = FLOOR_BOSS_HP[clampi(floor_number - 1, 0, FLOOR_BOSS_HP.size() - 1)]
	return base * float(BOSS_INFO[boss_id].get("toughness", 1.0))


## Portrait for the boss bar: the pack's face art, or a crop of our own sheets.
static func boss_face(boss_id: StringName) -> Texture2D:
	var info: Dictionary = BOSS_INFO[boss_id]
	var tex: Texture2D = load(info.face)
	if not info.has("face_rect"):
		return tex
	var atlas := AtlasTexture.new()
	atlas.atlas = tex
	atlas.region = info.face_rect
	return atlas
