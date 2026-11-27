class_name FloorThemes
extends RefCounted
## Look and mood of each floor. Deeper = darker, foggier, redder, creepier.
##
## wall: which 80x76 frame of walls.png (0 cream, 1 orange, 2 brown, 3 green)
## floor: top-left tile (col, row) of a seamless 2x2 fill in floors.png
## ambient: CanvasModulate colour (dark floors rely on the player's light)
## light: radius scale of the player's light (0 = no light needed)
## fog: fog overlay alpha; whispers: seconds between whispers (0 = never)

const THEMES := [
	{ "name": "The Cellar", "wall": 0, "floor": Vector2i(9, 14), "wall_tint": Color(1, 1, 1), "floor_tint": Color(1, 1, 1),
		"ambient": Color(1.0, 0.97, 0.92), "light": 0.0, "fog": 0.0, "fog_tint": Color(1, 1, 1), "whispers": 0.0,
		"music": &"floor_1", "ambience": 0.0, "pit_chance": 0.15 },
	{ "name": "The Catacombs", "wall": 2, "floor": Vector2i(20, 14), "wall_tint": Color(0.95, 0.92, 0.9), "floor_tint": Color(1, 1, 1),
		"ambient": Color(0.62, 0.6, 0.68), "light": 1.15, "fog": 0.025, "fog_tint": Color(0.75, 0.8, 0.9), "whispers": 40.0,
		"music": &"floor_2", "ambience": 0.35, "pit_chance": 0.3 },
	{ "name": "The Drowned Temple", "wall": 3, "floor": Vector2i(20, 8), "wall_tint": Color(0.85, 0.95, 0.9), "floor_tint": Color(0.85, 0.95, 0.92),
		"ambient": Color(0.34, 0.42, 0.46), "light": 1.0, "fog": 0.04, "fog_tint": Color(0.6, 0.85, 0.85), "whispers": 22.0,
		"music": &"floor_3", "ambience": 0.6, "pit_chance": 0.4 },
	{ "name": "The Red Below", "wall": 1, "floor": Vector2i(20, 14), "wall_tint": Color(0.75, 0.45, 0.45), "floor_tint": Color(0.9, 0.6, 0.6),
		"ambient": Color(0.36, 0.16, 0.18), "light": 0.85, "fog": 0.055, "fog_tint": Color(1.0, 0.35, 0.35), "whispers": 11.0,
		"music": &"floor_4", "ambience": 0.9, "pit_chance": 0.5 },
]

const FLOOR_COUNT := 4


static func get_theme(floor_number: int) -> Dictionary:
	return THEMES[clampi(floor_number - 1, 0, THEMES.size() - 1)]
