class_name TrinketDB
extends RefCounted
## Trinkets: small charms with one quirky effect. You carry one at a time;
## picking up another drops the one you hold. They lie on the floor (no
## stand) and come from chests, rocks, shops and room rewards.
## quality only sets how often they roll (0 common .. 2 rare).

const F := Stats.Mode.FLAT
const P := Stats.Mode.PCT
const S := Stats.Stat
const T := "res://assets/art/trinkets/"

const TRINKETS := {
	&"four_leaf_clover": { "name": "Four-Leaf Clover", "quality": 2, "desc": "Rarer items show up more often", "mods": [[S.RARITY, F, 1.0], [S.LUCK, F, 0.5]] },
	&"rusty_key": { "name": "Rusty Key", "quality": 1, "desc": "1 in 3 locks open without a key", "mods": [[S.KEY_SAVER, F, 0.34]] },
	&"blood_vial": { "name": "Blood Vial", "quality": 1, "desc": "Kills sometimes drop half hearts", "mods": [[S.HEART_DROP, F, 0.05]] },
	&"lucky_penny": { "name": "Lucky Penny", "quality": 0, "desc": "Monsters drop more coins", "mods": [[S.COIN_LUCK, F, 0.07], [S.LUCK, F, 0.3]] },
	&"fuse_cap": { "name": "Fuse Cap", "quality": 1, "desc": "Bigger blasts that never hurt you", "mods": [[S.EXPLOSION_SIZE, P, 0.3], [S.BOMB_IMMUNE, F, 1.0]] },
	&"hollow_tooth": { "name": "Hollow Tooth", "quality": 0, "desc": "Crits more often", "mods": [[S.CRIT_CHANCE, F, 0.08]] },
	&"crow_feather": { "name": "Crow Feather", "quality": 0, "desc": "Quicker rolls, lighter feet", "mods": [[S.ROLL_COOLDOWN, P, -0.3], [S.MOVE_SPEED, P, 0.05]] },
	&"gold_tooth": { "name": "Gold Tooth", "quality": 2, "desc": "Shops are 25% cheaper", "mods": [[S.SHOP_DISCOUNT, F, 0.25]] },
	&"treasure_map": { "name": "Treasure Map", "quality": 1, "desc": "Chests hold more loot", "mods": [[S.CHEST_LUCK, F, 1.0]] },
	&"ember_stone": { "name": "Ember Stone", "quality": 1, "desc": "Your shots set monsters alight", "mods": [[S.BURN, F, 0.2]] },
	&"frost_bead": { "name": "Frost Bead", "quality": 1, "desc": "Shots sometimes chill", "mods": [[S.FREEZE, F, 0.12]] },
	&"lodestone": { "name": "Lodestone", "quality": 0, "desc": "Pickups fly to you from afar", "mods": [[S.MAGNET, P, 2.5]] },
	&"cracked_lens": { "name": "Cracked Lens", "quality": 0, "desc": "Range and shot speed up", "mods": [[S.RANGE, P, 0.2], [S.SHOT_SPEED, P, 0.1]] },
	&"bone_charm": { "name": "Bone Charm", "quality": 2, "desc": "Shots pierce one monster", "mods": [[S.PIERCE, F, 1.0]] },
}

const ORDER: Array[StringName] = [
	&"lucky_penny", &"hollow_tooth", &"crow_feather", &"lodestone", &"cracked_lens",
	&"rusty_key", &"blood_vial", &"fuse_cap", &"treasure_map", &"ember_stone", &"frost_bead",
	&"four_leaf_clover", &"gold_tooth", &"bone_charm",
]

static var _icons := {}


static func get_trinket(id: StringName) -> Dictionary:
	return TRINKETS.get(id, TRINKETS[&"lucky_penny"])


static func icon(id: StringName) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = load(T + String(id) + ".png")
	return _icons[id]


## Rarer trinkets roll less often; `exclude` = held / locked / on the floor.
static func roll(rng: RandomNumberGenerator, exclude: Array, rarity := 0.0) -> StringName:
	var weights := [10.0, 6.0, 2.0 * (1.0 + rarity)]
	var total := 0.0
	var choices := []
	for id in ORDER:
		if exclude.has(id):
			continue
		var w: float = weights[int(TRINKETS[id].quality)]
		choices.append([id, w])
		total += w
	if choices.is_empty():
		return &"lucky_penny"
	var roll_value := rng.randf() * total
	for entry in choices:
		roll_value -= entry[1]
		if roll_value <= 0.0:
			return entry[0]
	return choices[-1][0]
