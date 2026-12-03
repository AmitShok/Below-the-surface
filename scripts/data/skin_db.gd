class_name SkinDB
extends RefCounted
## Cosmetics: hero skins and starter-gun finishes. Purely visual.
##
## Hero skins are palette swaps of the hero's own sheet, roll sheet and
## portrait (each `map` turns one exact colour into another, so the pixel
## art stays crisp). Every hero has its Classic look plus three skins won
## by playing that hero: kills, bosses, and a win.
##
## Gun finishes recolour the starter gun with a 4-step ramp by brightness
## (the black outline stays). They're unlocked across all heroes and
## chosen per hero.
##
## The choice lives in the Profile (per hero) and travels with the player
## (PlayerState.skin / finish), so online partners see your look.

const CLASSIC := &"classic"
const STANDARD := &"standard"
const OUTLINE := Color("141b1b")

## Per hero: skins after Classic. unlock = Profile counter + goal.
const HERO_SKINS := {
	&"ninja": [
		{ "id": &"crimson", "name": "Crimson Shinobi", "unlock": { "counter": "kills_ninja", "goal": 150, "desc": "Kill 150 monsters as Kaze" },
			"map": { "79b8ce": "e0394c", "5f7160": "8f3e56", "4a5270": "8f3e56", "548789": "d14b34", "f1c471": "f2eaf1" } },
		{ "id": &"jade", "name": "Jade Viper", "unlock": { "counter": "bosses_ninja", "goal": 3, "desc": "Beat 3 bosses as Kaze" },
			"map": { "79b8ce": "74a334", "5f7160": "3e6b3a", "4a5270": "2f5a3a", "548789": "548c3a", "f1c471": "e46d3a" } },
		{ "id": &"shadow", "name": "Living Shadow", "unlock": { "counter": "wins_ninja", "goal": 1, "desc": "Win a run as Kaze" },
			"map": { "79b8ce": "4e484a", "5f7160": "2b2630", "3b3643": "1f1a24", "4a5270": "2b2630", "548789": "3b3643", "f1c471": "e0394c", "f2eaf1": "9ba7aa" } },
	],
	&"samurai": [
		{ "id": &"ronin", "name": "Blue Ronin", "unlock": { "counter": "kills_samurai", "goal": 150, "desc": "Kill 150 monsters as Tetsu" },
			"map": { "e0394c": "79b8ce", "8f3e56": "4a5270", "d14b34": "548789" } },
		{ "id": &"shogun", "name": "Black Shogun", "unlock": { "counter": "bosses_samurai", "goal": 3, "desc": "Beat 3 bosses as Tetsu" },
			"map": { "f2ad7d": "ffcb8d", "ffcba9": "ffe18d", "e0394c": "4e484a", "8f3e56": "2b2630", "d14b34": "3b3643" } },
		{ "id": &"ghost", "name": "Pale Ghost", "unlock": { "counter": "wins_samurai", "goal": 1, "desc": "Win a run as Tetsu" },
			"map": { "e0394c": "e3f1f5", "8f3e56": "9ba7aa", "d14b34": "abc2bc", "f2ad7d": "abc2bc", "ffcba9": "e3f1f5", "4e484a": "3b3643" } },
	],
	&"hunter": [
		{ "id": &"forest", "name": "Forest Stalker", "unlock": { "counter": "kills_hunter", "goal": 150, "desc": "Kill 150 monsters as Rin" },
			"map": { "4a5270": "3e6b3a", "548789": "74a334", "d14b34": "965340", "8f3e56": "5a3424" } },
		{ "id": &"frost", "name": "Frostbitten", "unlock": { "counter": "bosses_hunter", "goal": 3, "desc": "Beat 3 bosses as Rin" },
			"map": { "d14b34": "e3f1f5", "8f3e56": "9ba7aa", "548789": "79b8ce", "fce2ca": "79b8ce" } },
		{ "id": &"blood_moon", "name": "Blood Moon", "unlock": { "counter": "wins_hunter", "goal": 1, "desc": "Win a run as Rin" },
			"map": { "4a5270": "2b2630", "548789": "8f3e56", "d14b34": "e0394c", "fce2ca": "1f1a24", "c8966b": "8f3e56" } },
	],
	&"sorcerer": [
		{ "id": &"azure", "name": "Azure Adept", "unlock": { "counter": "kills_sorcerer", "goal": 150, "desc": "Kill 150 monsters as Hiko" },
			"map": { "5f7160": "4a5270", "e46d3a": "79b8ce", "4e484a": "3b3643" } },
		{ "id": &"plague", "name": "Plague Witch", "unlock": { "counter": "bosses_sorcerer", "goal": 3, "desc": "Beat 3 bosses as Hiko" },
			"map": { "5f7160": "3e6b3a", "e46d3a": "a8e05f", "4e484a": "2b2630", "9ba7aa": "74a334" } },
		{ "id": &"void", "name": "Voidcaller", "unlock": { "counter": "wins_sorcerer", "goal": 1, "desc": "Win a run as Hiko" },
			"map": { "5f7160": "3b2a4a", "e46d3a": "d3a2c0", "4e484a": "1f1a24", "e3f1f5": "d3a2c0", "9ba7aa": "8a6aa0" } },
	],
	&"master": [
		{ "id": &"azure_sage", "name": "Azure Sage", "unlock": { "counter": "kills_master", "goal": 150, "desc": "Kill 150 monsters as Gen" },
			"map": { "d14b34": "548789", "d1513b": "548789", "e0394c": "79b8ce", "8f3e56": "4a5270" } },
		{ "id": &"jade_sage", "name": "Jade Sage", "unlock": { "counter": "bosses_master", "goal": 3, "desc": "Beat 3 bosses as Gen" },
			"map": { "d14b34": "548c3a", "d1513b": "548c3a", "e0394c": "74a334", "8f3e56": "3e6b3a" } },
		{ "id": &"golden", "name": "Golden Master", "unlock": { "counter": "wins_master", "goal": 1, "desc": "Win a run as Gen" },
			"map": { "f2eaf1": "ffe18d", "abc2bc": "ffcb8d", "8d977f": "c8966b", "d14b34": "4e484a", "d1513b": "4e484a", "e0394c": "3b3643", "8f3e56": "2b2630" } },
	],
	&"skeleton": [
		{ "id": &"ash", "name": "Ashen", "unlock": { "counter": "kills_skeleton", "goal": 150, "desc": "Kill 150 monsters as Osso" },
			"map": { "f2eaf1": "9ba7aa", "abc2bc": "6e6a6a", "8d977f": "4e484a", "ffffff": "abc2bc" } },
		{ "id": &"bloodbone", "name": "Bloodbone", "unlock": { "counter": "bosses_skeleton", "goal": 3, "desc": "Beat 3 bosses as Osso" },
			"map": { "f2eaf1": "d14b34", "abc2bc": "8f3e56", "8d977f": "5a2232", "ffffff": "e0394c" } },
		{ "id": &"gilded", "name": "Gilded Bones", "unlock": { "counter": "wins_skeleton", "goal": 1, "desc": "Win a run as Osso" },
			"map": { "f2eaf1": "ffe18d", "abc2bc": "ffcb8d", "8d977f": "c8966b", "ffffff": "fff2c0" } },
	],
}

## Starter-gun finishes after Standard: dark -> light ramp.
const FINISHES := [
	{ "id": &"rust", "name": "Rusted", "ramp": ["4a2418", "7a3e24", "b06a38", "d9a066"],
		"unlock": { "counter": "kills", "goal": 300, "desc": "Kill 300 monsters" } },
	{ "id": &"bone", "name": "Bone", "ramp": ["5e5a4c", "9a927c", "d0c8b0", "f2eaf1"],
		"unlock": { "counter": "elites", "goal": 10, "desc": "Kill 10 elite monsters" } },
	{ "id": &"jade", "name": "Jade", "ramp": ["1f4a3a", "3e7a4a", "74a334", "a8e05f"],
		"unlock": { "counter": "bosses", "goal": 5, "desc": "Beat 5 bosses" } },
	{ "id": &"crimson", "name": "Crimson", "ramp": ["4a1020", "8f3e56", "e0394c", "ff8a8a"],
		"unlock": { "counter": "best_combo", "goal": 40, "desc": "Reach a 40 kill combo" } },
	{ "id": &"spectral", "name": "Spectral", "ramp": ["1a3a5a", "3a8ac8", "71ddee", "e3f1f5"],
		"unlock": { "counter": "flawless", "goal": 15, "desc": "Clear 15 fights without a scratch" } },
	{ "id": &"obsidian", "name": "Obsidian", "ramp": ["141218", "2b2630", "4e484a", "8a7aa0"],
		"unlock": { "counter": "deepest", "goal": 7, "desc": "Reach The Abyss (floor 7)" } },
	{ "id": &"gold", "name": "Solid Gold", "ramp": ["6b4a1a", "b8862a", "ffcb8d", "fff2c0"],
		"unlock": { "counter": "wins", "goal": 3, "desc": "Win 3 runs" } },
]

static var _cache := {}


# --- Lookups ---------------------------------------------------------------------

## Every skin of a hero, Classic first.
static func skins(hero: StringName) -> Array:
	var list: Array = [{ "id": CLASSIC, "name": "Classic", "map": {} }]
	list.append_array(HERO_SKINS.get(hero, []))
	return list


static func finishes() -> Array:
	var list: Array = [{ "id": STANDARD, "name": "Standard", "ramp": [] }]
	list.append_array(FINISHES)
	return list


static func skin(hero: StringName, id: StringName) -> Dictionary:
	for entry in skins(hero):
		if entry.id == id:
			return entry
	return skins(hero)[0]


static func finish(id: StringName) -> Dictionary:
	for entry in finishes():
		if entry.id == id:
			return entry
	return finishes()[0]


static func is_unlocked(entry: Dictionary) -> bool:
	if not entry.has("unlock"):
		return true
	return Profile.count(entry.unlock.counter) >= int(entry.unlock.goal)


## "12/150" style progress for a locked entry.
static func progress(entry: Dictionary) -> String:
	if not entry.has("unlock"):
		return ""
	return "%d/%d" % [mini(Profile.count(entry.unlock.counter), int(entry.unlock.goal)), int(entry.unlock.goal)]


## The unlock in a few letters for the hero card: "Kills 12/150".
static func short_progress(entry: Dictionary) -> String:
	if not entry.has("unlock"):
		return ""
	var counter := String(entry.unlock.counter).get_slice("_", 0)
	var noun: String = { "kills": "Kills", "bosses": "Bosses", "wins": "Wins", "elites": "Elites", "best": "Combo", "flawless": "No-hit", "deepest": "Floor" }.get(counter, counter.capitalize())
	return "%s %s" % [noun, progress(entry)]


## Every (key, label, entry) that can be unlocked, for the unlock toasts.
static func unlockables() -> Array:
	var out := []
	for hero in HERO_SKINS:
		for entry in HERO_SKINS[hero]:
			out.append(["skin:%s:%s" % [hero, entry.id], "%s SKIN: %s" % [String(CharacterDB.get_character(hero).name).to_upper(), String(entry.name).to_upper()], entry])
	for entry in FINISHES:
		out.append(["finish:%s" % entry.id, "GUN FINISH: %s" % String(entry.name).to_upper(), entry])
	return out


# --- Textures --------------------------------------------------------------------

## A hero texture (walk sheet, roll sheet or portrait) in a skin.
static func hero_texture(texture: Texture2D, hero: StringName, skin_id: StringName) -> Texture2D:
	if texture == null or skin_id == CLASSIC or skin_id.is_empty():
		return texture
	var entry := skin(hero, skin_id)
	if entry.map.is_empty():
		return texture
	var key := "%s|%s|%s" % [texture.resource_path, hero, skin_id]
	if not _cache.has(key):
		_cache[key] = _swap(texture, entry.map)
	return _cache[key]


## The gun's sprite in a finish (Standard = the gun's own art).
static func gun_texture(gun_id: StringName, finish_id: StringName) -> Texture2D:
	var texture := GunDB.icon(gun_id)
	if texture == null or finish_id == STANDARD or finish_id.is_empty():
		return texture
	var entry := finish(finish_id)
	if entry.ramp.is_empty():
		return texture
	var key := "gun|%s|%s" % [gun_id, finish_id]
	if not _cache.has(key):
		_cache[key] = _ramp(texture, entry.ramp)
	return _cache[key]


## The finish a player's gun should wear: only their starter gets one.
static func finish_for(state: PlayerState, gun_id: StringName) -> StringName:
	if state == null or state.guns.is_empty() or state.guns[0].id != gun_id:
		return STANDARD
	return state.finish


static func _swap(texture: Texture2D, map: Dictionary) -> Texture2D:
	var image := texture.get_image()
	if image == null:
		return texture
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var colors := {}
	for src in map:
		colors[Color(src).to_rgba32() | 0xff] = Color(map[src])
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a <= 0.0:
				continue
			var key := Color(c.r, c.g, c.b, 1.0).to_rgba32()
			if colors.has(key):
				var to: Color = colors[key]
				image.set_pixel(x, y, Color(to.r, to.g, to.b, c.a))
	return ImageTexture.create_from_image(image)


static func _ramp(texture: Texture2D, ramp: Array) -> Texture2D:
	var image := texture.get_image()
	if image == null:
		return texture
	image = image.duplicate()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	# Brightness range of the art (outline left out) spread over the ramp.
	var lo := 1.0
	var hi := 0.0
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a > 0.0 and not _is_outline(c):
				lo = minf(lo, c.get_luminance())
				hi = maxf(hi, c.get_luminance())
	var span := maxf(0.001, hi - lo)
	for y in image.get_height():
		for x in image.get_width():
			var c := image.get_pixel(x, y)
			if c.a <= 0.0 or _is_outline(c):
				continue
			var t := (c.get_luminance() - lo) / span
			var to := Color(ramp[clampi(int(t * ramp.size()), 0, ramp.size() - 1)])
			image.set_pixel(x, y, Color(to.r, to.g, to.b, c.a))
	return ImageTexture.create_from_image(image)


static func _is_outline(c: Color) -> bool:
	return absf(c.r - OUTLINE.r) < 0.02 and absf(c.g - OUTLINE.g) < 0.02 and absf(c.b - OUTLINE.b) < 0.02
