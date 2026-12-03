class_name GunDB
extends RefCounted
## Every gun (Gungeon style): starters have infinite ammo, found guns carry
## a limited reserve refilled by ammo pickups.
##
## Sprites are 1:1 pixel art drawn in Aseprite (art_src/build_guns.lua):
## `grip` and `muzzle` are texel positions inside the gun sprite.
## damage is per bullet before player multipliers; rate = shots/s;
## spread = full cone in degrees; ammo 0 = infinite.

const G := "res://assets/art/guns/"

const GUNS := {
	# --- Starters -------------------------------------------------------------
	&"kunai_pistol": { "name": "Kunai Pistol", "quality": 0, "starter": true, "desc": "Reliable. Infinite ammo.",
		"damage": 5.0, "rate": 4.0, "mag": 10, "reload": 0.9, "ammo": 0, "speed": 260.0, "spread": 4.0, "range": 230.0,
		"bullet": "round", "sound": &"shot_pistol", "shake": 0.04, "grip": [3, 6], "muzzle": [11, 3] },
	&"six_shooter": { "name": "Six Shooter", "quality": 0, "starter": true, "desc": "Heavy rounds. Infinite ammo.",
		"damage": 9.0, "rate": 2.6, "mag": 6, "reload": 1.2, "ammo": 0, "speed": 290.0, "spread": 2.0, "range": 250.0,
		"bullet": "round", "sound": &"shot_revolver", "pitch": 0.95, "shake": 0.07, "knock": 1.5, "grip": [3, 6], "muzzle": [12, 3] },
	&"hunter_crossbow": { "name": "Crossbow", "quality": 0, "starter": true, "desc": "Bolts pierce. Infinite ammo.",
		"damage": 11.0, "rate": 1.8, "mag": 5, "reload": 1.1, "ammo": 0, "speed": 320.0, "spread": 1.0, "range": 280.0, "pierce": 1,
		"bullet": "arrow", "sound": &"shot_rifle", "pitch": 1.3, "shake": 0.05, "grip": [5, 6], "muzzle": [14, 4] },
	&"spark_wand": { "name": "Spark Wand", "quality": 0, "starter": true, "desc": "Seeking sparks. Infinite ammo.",
		"damage": 3.5, "rate": 6.0, "mag": 18, "reload": 1.0, "ammo": 0, "speed": 210.0, "spread": 8.0, "range": 210.0, "homing": 0.6,
		"bullet": "magic", "sound": &"shot_magic", "shake": 0.02, "grip": [2, 5], "muzzle": [13, 2] },
	# --- Found guns -----------------------------------------------------------
	&"pea_shooter": { "name": "Pea Shooter", "quality": 0, "desc": "Pew pew.",
		"damage": 3.5, "rate": 6.0, "mag": 15, "reload": 0.8, "ammo": 450, "speed": 240.0, "spread": 6.0, "range": 210.0, "auto": true,
		"bullet": "seed", "sound": &"shot_pistol", "pitch": 1.4, "shake": 0.02, "grip": [3, 5], "muzzle": [11, 3] },
	&"buzzer": { "name": "Buzzer SMG", "quality": 1, "desc": "Spray and pray.",
		"damage": 3.2, "rate": 12.0, "mag": 36, "reload": 1.3, "ammo": 500, "speed": 270.0, "spread": 12.0, "range": 220.0, "auto": true,
		"bullet": "pellet", "sound": &"shot_smg", "pitch": 1.05, "shake": 0.03, "grip": [5, 6], "muzzle": [14, 3] },
	&"boomstick": { "name": "Boomstick", "quality": 1, "desc": "Six pellets of bad news.",
		"damage": 4.0, "rate": 1.4, "mag": 4, "reload": 1.4, "ammo": 70, "speed": 250.0, "spread": 30.0, "range": 150.0, "count": 6, "knock": 2.0,
		"bullet": "pellet", "sound": &"shot_shotgun", "shake": 0.14, "grip": [5, 6], "muzzle": [16, 3] },
	&"bubbler": { "name": "Bubbler", "quality": 1, "desc": "Slow bubbles that bounce.",
		"damage": 6.0, "rate": 4.0, "mag": 20, "reload": 1.2, "ammo": 300, "speed": 130.0, "spread": 10.0, "range": 260.0, "bounce": 2, "auto": true,
		"bullet": "bubble", "sound": &"shot_bubble", "shake": 0.02, "grip": [4, 6], "muzzle": [14, 3] },
	&"longshot": { "name": "Longshot", "quality": 2, "desc": "Pierces everything in a line.",
		"damage": 18.0, "rate": 1.6, "mag": 6, "reload": 1.5, "ammo": 90, "speed": 460.0, "spread": 0.0, "range": 360.0, "pierce": 3, "knock": 2.0,
		"bullet": "laser", "sound": &"shot_rifle", "pitch": 0.75, "shake": 0.09, "grip": [6, 5], "muzzle": [19, 3] },
	&"dragon_breath": { "name": "Dragon's Breath", "quality": 2, "desc": "Short range. Everything burns.",
		"damage": 1.6, "rate": 18.0, "mag": 90, "reload": 1.6, "ammo": 720, "speed": 150.0, "spread": 26.0, "range": 95.0, "auto": true, "burn": 0.6, "pierce": 2,
		"bullet": "flame", "sound": &"shot_fire", "shake": 0.01, "grip": [5, 6], "muzzle": [16, 3] },
	&"banshee": { "name": "Banshee", "quality": 2, "desc": "Ricochets wildly.",
		"damage": 7.0, "rate": 3.5, "mag": 12, "reload": 1.1, "ammo": 240, "speed": 300.0, "spread": 4.0, "range": 420.0, "bounce": 4,
		"bullet": "zap", "sound": &"shot_zap", "pitch": 1.15, "shake": 0.04, "grip": [3, 6], "muzzle": [12, 3] },
	&"hydra": { "name": "Hydra", "quality": 2, "desc": "Each bullet splits in three.",
		"damage": 7.0, "rate": 3.0, "mag": 10, "reload": 1.2, "ammo": 200, "speed": 250.0, "spread": 3.0, "range": 240.0, "split": 3,
		"bullet": "seed", "sound": &"shot_revolver", "pitch": 0.8, "shake": 0.05, "grip": [4, 6], "muzzle": [14, 3] },
	&"boom_tube": { "name": "Boom Tube", "quality": 3, "desc": "Rockets. Big ones.",
		"damage": 38.0, "rate": 0.85, "mag": 2, "reload": 1.6, "ammo": 24, "speed": 210.0, "spread": 1.0, "range": 320.0, "explode": 30.0, "knock": 2.5,
		"bullet": "rocket", "sound": &"shot_rocket", "shake": 0.16, "grip": [7, 6], "muzzle": [20, 3] },
	&"ray_gun": { "name": "Ray Gun", "quality": 3, "desc": "Fast beams that pass through.",
		"damage": 5.5, "rate": 7.0, "mag": 28, "reload": 1.2, "ammo": 340, "speed": 520.0, "spread": 2.0, "range": 340.0, "pierce": 6, "auto": true,
		"bullet": "laser", "sound": &"shot_zap", "pitch": 1.35, "shake": 0.03, "grip": [4, 6], "muzzle": [15, 3] },
	&"zapper": { "name": "Zapper", "quality": 3, "desc": "Lightning chains between enemies.",
		"damage": 8.0, "rate": 3.0, "mag": 12, "reload": 1.2, "ammo": 220, "speed": 330.0, "spread": 3.0, "range": 260.0, "chain": 3,
		"bullet": "zap", "sound": &"shot_zap", "shake": 0.05, "grip": [4, 6], "muzzle": [14, 3] },
	&"nova": { "name": "Nova", "quality": 3, "desc": "A ring of stars every shot.",
		"damage": 9.0, "rate": 1.5, "mag": 6, "reload": 1.2, "ammo": 80, "speed": 200.0, "spread": 360.0, "range": 220.0, "count": 12,
		"bullet": "star", "sound": &"shot_magic", "pitch": 1.2, "shake": 0.08, "grip": [3, 5], "muzzle": [12, 2] },
	&"gatling": { "name": "Gatling", "quality": 4, "desc": "It never stops.",
		"damage": 4.0, "rate": 20.0, "mag": 150, "reload": 2.2, "ammo": 1200, "speed": 340.0, "spread": 13.0, "range": 260.0, "auto": true,
		"bullet": "round", "sound": &"shot_smg", "pitch": 0.85, "shake": 0.035, "grip": [7, 7], "muzzle": [20, 4] },
	&"storm_coil": { "name": "Storm Coil", "quality": 3, "desc": "Lightning that leaps from foe to foe.", "lightning": true,
		"damage": 7.0, "rate": 3.6, "mag": 18, "reload": 1.2, "ammo": 240, "speed": 0.0, "spread": 0.0, "range": 150.0, "chain": 3,
		"bullet": "zap", "sound": &"shot_zap", "pitch": 0.7, "shake": 0.06, "grip": [3, 6], "muzzle": [13, 4] },
	&"seeker": { "name": "Seeker Launcher", "quality": 4, "desc": "Homing micro-rockets.",
		"damage": 14.0, "rate": 3.0, "mag": 8, "reload": 1.4, "ammo": 120, "speed": 190.0, "spread": 20.0, "range": 360.0, "count": 2, "explode": 16.0, "homing": 2.5,
		"bullet": "rocket", "sound": &"shot_rocket", "pitch": 1.25, "shake": 0.07, "grip": [6, 6], "muzzle": [18, 3] },
}

## Bullet looks: texture + glow tint (values > 1 bloom).
const BULLETS := {
	"round": { "tex": "res://assets/art/bullets/round.png", "tint": Color(2.0, 1.6, 0.9), "radius": 2.5 },
	"pellet": { "tex": "res://assets/art/bullets/pellet.png", "tint": Color(2.0, 1.5, 0.8), "radius": 2.0 },
	"arrow": { "tex": "res://assets/art/bullets/arrow.png", "tint": Color(1.2, 1.1, 1.0), "radius": 2.5 },
	"magic": { "tex": "res://assets/art/bullets/magic.png", "tint": Color(1.2, 2.0, 2.4), "radius": 2.5 },
	"seed": { "tex": "res://assets/art/bullets/seed.png", "tint": Color(1.3, 2.0, 0.9), "radius": 2.5 },
	"bubble": { "tex": "res://assets/art/bullets/bubble.png", "tint": Color(1.3, 1.8, 2.2), "radius": 4.0 },
	"laser": { "tex": "res://assets/art/bullets/laser.png", "tint": Color(2.4, 1.0, 1.4), "radius": 2.0 },
	"flame": { "tex": "res://assets/art/bullets/flame.png", "tint": Color(2.4, 1.4, 0.6), "radius": 3.5 },
	"zap": { "tex": "res://assets/art/bullets/zap.png", "tint": Color(1.4, 2.0, 2.6), "radius": 2.5 },
	"rocket": { "tex": "res://assets/art/bullets/rocket.png", "tint": Color(1.3, 1.2, 1.1), "radius": 3.0 },
	"star": { "tex": "res://assets/art/bullets/star.png", "tint": Color(2.4, 2.1, 1.0), "radius": 3.0 },
}

const QUALITY_LETTERS := ["D", "C", "B", "A", "S"]


static func get_gun(id: StringName) -> Dictionary:
	return GUNS.get(id, {})


static var _icons := {}


## Cached (see ItemDB.warm_icons: textures first loaded while drawing
## render blank, so everything is loaded up front).
static func icon(id: StringName) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = load(G + String(id) + ".png")
	return _icons[id]


## Random found gun (never a starter) for chests, shops and treasure rooms.
static func roll(rng: RandomNumberGenerator, floor_number: int, luck: float, exclude: Array, rarity := 0.0) -> StringName:
	var quality := ItemDB.roll_quality(rng, "treasure", floor_number, luck, rarity)
	for offset in [0, -1, 1, -2, 2, -3, 3, -4, 4]:
		var q: int = quality + offset
		if q < 0 or q > 4:
			continue
		var choices: Array[StringName] = []
		for id in GUNS:
			var gun: Dictionary = GUNS[id]
			if gun.quality == q and not gun.get("starter", false) and not exclude.has(id):
				choices.append(id)
		if not choices.is_empty():
			choices.sort()
			return choices[rng.randi() % choices.size()]
	return &"pea_shooter"


static func price(id: StringName) -> int:
	return [10, 15, 20, 28, 38][int(GUNS.get(id, {}).get("quality", 1))]
