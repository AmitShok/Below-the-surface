class_name CharacterDB
extends RefCounted
## Playable heroes: Ninja Adventure 16px characters (64x112 sheets:
## 4 columns = down, up, left, right; rows 0-3 walk, 4 attack, 5 jump, 6 item).
## hearts are full hearts (2 HP each); armor absorbs one hit each.

const C := "res://assets/ninja/characters/"
const F := Stats.Mode.FLAT
const P := Stats.Mode.PCT
const S := Stats.Stat

const ORDER: Array[StringName] = [&"ninja", &"samurai", &"hunter", &"sorcerer", &"master", &"skeleton"]

const CHARACTERS := {
	&"ninja": { "name": "Kaze", "title": "the Ninja", "sheet": C + "NinjaBlue.png", "face": C + "NinjaBlue_face.png",
		"hearts": 3, "armor": 0, "gun": &"kunai_pistol", "bombs": 1, "keys": 0, "coins": 0,
		"mods": [[S.MOVE_SPEED, P, 0.1], [S.ROLL_COOLDOWN, P, -0.25]],
		"perk": "Fast feet, quick rolls", "color": Color("79b8ce"), "hand": Color("f1c471") },
	&"samurai": { "name": "Tetsu", "title": "the Samurai", "sheet": C + "Samurai.png", "face": C + "Samurai_face.png",
		"hearts": 4, "armor": 1, "gun": &"six_shooter", "bombs": 1, "keys": 0, "coins": 0,
		"mods": [[S.DAMAGE, P, 0.1], [S.MOVE_SPEED, P, -0.06]],
		"perk": "Tough, hits hard, a bit slow", "color": Color("e0394c"), "hand": Color("ffcba9") },
	&"hunter": { "name": "Rin", "title": "the Hunter", "sheet": C + "Hunter.png", "face": C + "Hunter_face.png",
		"hearts": 3, "armor": 0, "gun": &"hunter_crossbow", "bombs": 2, "keys": 1, "coins": 3,
		"mods": [[S.LUCK, F, 1.0], [S.RANGE, P, 0.15]],
		"perk": "Lucky scavenger: starts with a key", "color": Color("74a334"), "hand": Color("fce2ca") },
	&"sorcerer": { "name": "Hiko", "title": "the Sorcerer", "sheet": C + "SorcererOrange.png", "face": C + "SorcererOrange_face.png",
		"hearts": 2, "armor": 2, "gun": &"spark_wand", "bombs": 1, "keys": 0, "coins": 0,
		"mods": [[S.FIRE_RATE, P, 0.1], [S.HOMING, F, 0.3]],
		"perk": "Fragile, but every spark seeks", "color": Color("ffad5d"), "hand": Color("f2ad7d") },
	# Unlockable (see ChallengeDB).
	&"master": { "name": "Gen", "title": "the Master", "sheet": C + "Master.png", "face": C + "Master_face.png",
		"hearts": 3, "armor": 1, "gun": &"kunai_pistol", "bombs": 1, "keys": 0, "coins": 0,
		"mods": [[S.CRIT_CHANCE, F, 0.12], [S.KNOCKBACK, P, 0.5], [S.ROLL_COOLDOWN, P, -0.15]],
		"perk": "Every strike finds a weak point", "color": Color("e3d6c0"), "hand": Color("ef914f") },
	&"skeleton": { "name": "Osso", "title": "the Restless", "sheet": C + "Skeleton.png", "face": C + "Skeleton_face.png",
		"hearts": 1, "armor": 3, "gun": &"six_shooter", "bombs": 2, "keys": 0, "coins": 0,
		"mods": [[S.DAMAGE, P, 0.25], [S.MOVE_SPEED, P, 0.05]],
		"perk": "Bone armor, very little flesh", "color": Color("abc2bc"), "hand": Color("f2eaf1") },
}


static func get_character(id: StringName) -> Dictionary:
	return CHARACTERS.get(id, CHARACTERS[&"ninja"])
