class_name FloorThemes
extends RefCounted
## Look and mood of each floor. It starts uneasy and ends terrifying:
## every floor down is darker, and more things watch you from the dark.
## The Horror director (scripts/world/horror.gd) reads these.
##
## wall: which 80x76 frame of walls.png (0 cream, 1 orange, 2 brown, 3 green)
## floor: top-left tile (col, row) of a seamless 2x2 fill in floors.png
## ambient: CanvasModulate colour (the player's light carries the scene)
## light: radius scale of the player's light
## fog: fog overlay alpha; whispers: seconds between whispers (0 = never)
## dread 0..1 drives the Horror director:
##   grain / desaturate / aberration / tint / distort -> screen shader
##   eyes: max watching eye pairs in the dark; figures: chance per room of
##   a shadow figure; blackout: seconds between blackouts (0 = never);
##   heartbeat: seconds between heartbeats (0 = only at low health);
##   blood: splats per room; scrawls: chance a room has a warning written
##   on the floor; jumpscare: chance a blackout ends with something
##   right behind you; music_pitch: detune of the floor's music

const THEMES := [
	{ "name": "The Cellar", "wall": 0, "floor": Vector2i(9, 14), "wall_tint": Color(0.92, 0.88, 0.86), "floor_tint": Color(0.9, 0.86, 0.82),
		"ambient": Color(0.5, 0.46, 0.46), "light": 1.6, "fog": 0.015, "fog_tint": Color(0.9, 0.9, 1.0), "whispers": 75.0,
		"music": &"floor_1", "ambience": 0.25, "pit_chance": 0.15,
		"dread": 0.2, "grain": 0.03, "desaturate": 0.15, "aberration": 0.0, "tint": Color(1.0, 0.97, 0.95), "distort": 0.0,
		"eyes": 1, "figures": 0.0, "blackout": 0.0, "heartbeat": 0.0, "blood": 1, "scrawls": 0.0, "jumpscare": 0.0, "music_pitch": 1.0, "corrupt": 0.0 },
	{ "name": "The Catacombs", "wall": 2, "floor": Vector2i(20, 14), "wall_tint": Color(0.85, 0.82, 0.82), "floor_tint": Color(0.9, 0.9, 0.9),
		"ambient": Color(0.3, 0.29, 0.34), "light": 1.3, "fog": 0.025, "fog_tint": Color(0.75, 0.8, 0.9), "whispers": 38.0,
		"music": &"floor_2", "ambience": 0.45, "pit_chance": 0.3,
		"dread": 0.45, "grain": 0.04, "desaturate": 0.3, "aberration": 0.6, "tint": Color(0.95, 0.95, 1.0), "distort": 0.0,
		"eyes": 2, "figures": 0.12, "blackout": 70.0, "heartbeat": 0.0, "blood": 2, "scrawls": 0.08, "jumpscare": 0.0, "music_pitch": 0.97, "corrupt": 0.0 },
	{ "name": "The Drowned Temple", "wall": 3, "floor": Vector2i(20, 8), "wall_tint": Color(0.75, 0.85, 0.82), "floor_tint": Color(0.75, 0.85, 0.82),
		"ambient": Color(0.16, 0.2, 0.22), "light": 1.1, "fog": 0.045, "fog_tint": Color(0.6, 0.85, 0.85), "whispers": 20.0,
		"music": &"floor_3", "ambience": 0.65, "pit_chance": 0.4,
		"dread": 0.72, "grain": 0.05, "desaturate": 0.45, "aberration": 1.2, "tint": Color(0.88, 0.98, 1.0), "distort": 0.25,
		"eyes": 3, "figures": 0.3, "blackout": 40.0, "heartbeat": 3.2, "blood": 4, "scrawls": 0.22, "jumpscare": 0.25, "music_pitch": 0.92, "corrupt": 0.15 },
	{ "name": "The Red Below", "wall": 1, "floor": Vector2i(20, 14), "wall_tint": Color(0.6, 0.32, 0.32), "floor_tint": Color(0.8, 0.5, 0.5),
		"ambient": Color(0.13, 0.05, 0.06), "light": 0.95, "fog": 0.06, "fog_tint": Color(1.0, 0.35, 0.35), "whispers": 9.0,
		"music": &"floor_4", "ambience": 0.9, "pit_chance": 0.5,
		"dread": 1.0, "grain": 0.06, "desaturate": 0.55, "aberration": 2.2, "tint": Color(1.12, 0.78, 0.78), "distort": 0.6,
		"eyes": 5, "figures": 0.55, "blackout": 22.0, "heartbeat": 1.6, "blood": 7, "scrawls": 0.45, "jumpscare": 0.55, "music_pitch": 0.85, "corrupt": 0.4 },
	{ "name": "The Rot Gardens", "wall": 3, "floor": Vector2i(20, 8), "wall_tint": Color(0.5, 0.58, 0.42), "floor_tint": Color(0.55, 0.62, 0.45),
		"ambient": Color(0.1, 0.13, 0.08), "light": 0.9, "fog": 0.07, "fog_tint": Color(0.6, 0.85, 0.4), "whispers": 8.0,
		"music": &"floor_5", "ambience": 0.9, "pit_chance": 0.45,
		"dread": 1.0, "grain": 0.065, "desaturate": 0.5, "aberration": 2.4, "tint": Color(0.9, 1.08, 0.82), "distort": 0.65,
		"eyes": 6, "figures": 0.6, "blackout": 20.0, "heartbeat": 1.5, "blood": 8, "scrawls": 0.5, "jumpscare": 0.6, "music_pitch": 0.84, "corrupt": 0.55 },
	{ "name": "The Flesh Halls", "wall": 1, "floor": Vector2i(20, 14), "wall_tint": Color(0.75, 0.38, 0.42), "floor_tint": Color(0.85, 0.45, 0.48),
		"ambient": Color(0.12, 0.04, 0.05), "light": 0.88, "fog": 0.07, "fog_tint": Color(1.0, 0.3, 0.35), "whispers": 7.0,
		"music": &"floor_6", "ambience": 0.95, "pit_chance": 0.5,
		"dread": 1.0, "grain": 0.07, "desaturate": 0.45, "aberration": 2.6, "tint": Color(1.15, 0.75, 0.78), "distort": 0.7,
		"eyes": 7, "figures": 0.65, "blackout": 18.0, "heartbeat": 1.3, "blood": 10, "scrawls": 0.55, "jumpscare": 0.65, "music_pitch": 0.8, "corrupt": 0.7 },
	{ "name": "The Abyss", "wall": 2, "floor": Vector2i(20, 14), "wall_tint": Color(0.32, 0.28, 0.4), "floor_tint": Color(0.38, 0.34, 0.46),
		"ambient": Color(0.05, 0.04, 0.08), "light": 0.82, "fog": 0.09, "fog_tint": Color(0.55, 0.4, 0.9), "whispers": 6.0,
		"music": &"floor_7", "ambience": 1.0, "pit_chance": 0.6,
		"dread": 1.0, "grain": 0.075, "desaturate": 0.6, "aberration": 3.0, "tint": Color(0.92, 0.82, 1.12), "distort": 0.8,
		"eyes": 8, "figures": 0.75, "blackout": 15.0, "heartbeat": 1.1, "blood": 12, "scrawls": 0.65, "jumpscare": 0.75, "music_pitch": 0.74, "corrupt": 0.85 },
]

const FLOOR_COUNT := 7

## Written on floors in blood (deeper floors).
const SCRAWLS := ["GET OUT", "TURN BACK", "IT SEES YOU", "NO ESCAPE", "DEEPER", "HELP ME", "DON'T LOOK", "BEHIND YOU", "IT'S AWAKE", "WE STAYED", "IT HUNGERS", "NO LIGHT HERE", "YOU WERE HERE BEFORE", "KEEP DIGGING"]


static func get_theme(floor_number: int) -> Dictionary:
	return THEMES[clampi(floor_number - 1, 0, THEMES.size() - 1)]


## Omens: each floor may roll a curse or a blessing (from the run seed, so
## co-op machines agree), so no two runs play quite the same.
const OMENS := {
	"darkness": { "name": "CURSE OF DARKNESS", "desc": "Your light shrinks", "color": Color("8f3e56") },
	"unknown": { "name": "CURSE OF THE UNKNOWN", "desc": "The map is lost", "color": Color("a5608b") },
	"blood_moon": { "name": "BLOOD MOON", "desc": "Monsters are tougher, and richer", "color": Color("e0394c") },
	"plenty": { "name": "BLESSING OF PLENTY", "desc": "Rooms give more loot", "color": Color("a8e070") },
	"greed": { "name": "BLESSING OF GREED", "desc": "Shops are cheaper", "color": Color("ffe18d") },
}


static func omen_for(run_seed: int, floor_number: int) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, floor_number, "omen"])
	# Floor 1 is gentler; deeper floors lean towards curses.
	if rng.randf() > (0.3 if floor_number == 1 else 0.5):
		return ""
	var curses := ["darkness", "unknown", "blood_moon"]
	var blessings := ["plenty", "greed"]
	var curse_chance := 0.35 + floor_number * 0.1
	return curses[rng.randi() % curses.size()] if rng.randf() < curse_chance else blessings[rng.randi() % blessings.size()]
