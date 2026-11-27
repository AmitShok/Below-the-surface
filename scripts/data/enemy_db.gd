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
}

## Floor boss order. Phase thresholds and patterns live in boss.gd.
const BOSSES := [&"giant_slime", &"giant_spirit", &"red_samurai", &"demon_cyclop"]
const BOSS_INFO := {
	&"giant_slime": { "name": "Gloop, the Hungry", "hp": 420.0, "face": "res://assets/ninja/bosses/GiantSlime_face.png" },
	&"giant_spirit": { "name": "The Hollow Wraith", "hp": 620.0, "face": "res://assets/ninja/bosses/GiantSpirit_face.png" },
	&"red_samurai": { "name": "Akaoni, Red Blade", "hp": 820.0, "face": "res://assets/ninja/bosses/GiantRedSamurai_face.png" },
	&"demon_cyclop": { "name": "The Eye Below", "hp": 1100.0, "face": "res://assets/ninja/bosses/DemonCyclop_face.png" },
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
