extends Node
## The current run (autoload "Run"): seed, floor and every player's state.
##
## Saved at the start of each floor to user://run.json (floor-start save,
## Isaac-style): Continue rebuilds the same floor from the same seed with
## the inventory the players had when they arrived.

const PATH := "user://run.json"
const VERSION := 1

var run_seed := 0
var floor_number := 1
var players: Array[PlayerState] = []
var active := false
var elapsed := 0.0
## Set when the run is won or lost (for the end screen).
var outcome := ""
## Items locked behind challenges for this run (the host's list online, so
## every machine rolls the same things).
var locked: Array = []
## Descent level of this run (0 = normal; see DescentDB). The menu sets it
## before start_new; online, the host's value is used everywhere.
var descent := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	ItemDB.warm_icons()


## Static caches hold textures/materials; drop them on quit so Godot
## doesn't report leaked resources at exit.
func _exit_tree() -> void:
	players.clear()
	Room._wall_cache.clear()
	ItemDB._icons.clear()
	Projectile._last_fired.clear()
	GunDB._icons.clear()
	Room._floor_cache.clear()
	SpriteSheetUtil._strip_cache.clear()
	Fx._debris.clear()
	Blood.clear_cache()
	Fx._unshaded = null
	Player._light_tex = null
	DamageNumber._normal_settings = null
	DamageNumber._crit_settings = null


func _process(delta: float) -> void:
	if active:
		elapsed += delta


## Starts a fresh run with one entry per player. An entry is a character id
## (solo) or { "character", "device" (couch: -1 keyboard, 0.. gamepad),
## "peer" (online owner), "name" }.
func start_new(entries: Array, seed_value := 0, locked_list = null) -> void:
	run_seed = seed_value if seed_value != 0 else randi()
	locked = locked_list if locked_list is Array else Profile.locked_ids()
	Profile.run_unlocks.clear()
	floor_number = 1
	elapsed = 0.0
	outcome = ""
	players.clear()
	for i in entries.size():
		var entry = entries[i]
		if entry is Dictionary:
			var state := PlayerState.create(StringName(entry.get("character", "ninja")), i, int(entry.get("device", -1)))
			state.peer_id = int(entry.get("peer", 1))
			state.display_name = String(entry.get("name", ""))
			players.append(state)
		else:
			players.append(PlayerState.create(StringName(entry), i, -1 if i == 0 else i - 1))
	# Frail: one heart less to start with (never below one heart).
	if has_descent(6):
		for state in players:
			state.max_hp = maxi(2, state.max_hp - 2)
			state.hp = mini(state.hp, state.max_hp)
	active = true


## The run entries again (used by "Run it back" on the end screen).
func entries() -> Array:
	return players.map(func(p: PlayerState) -> Dictionary:
		return { "character": String(p.character), "device": p.device, "peer": p.peer_id, "name": p.display_name })


## Is this player driven from this machine?
func is_local(state: PlayerState) -> bool:
	return not Net.is_online() or state.peer_id == Net.my_id()


## Seed for the current floor (each floor has its own).
func floor_seed() -> int:
	return hash([run_seed, floor_number])


func next_floor() -> void:
	floor_number += 1


func is_last_floor() -> bool:
	return floor_number >= FloorThemes.FLOOR_COUNT


func save_floor_start() -> void:
	# Online runs aren't saved (everyone would need to come back together).
	if Net.is_online():
		return
	var data := {
		"version": VERSION,
		"seed": run_seed,
		"floor": floor_number,
		"elapsed": elapsed,
		"locked": locked.map(func(id) -> String: return String(id)),
		"descent": descent,
		"players": players.map(func(p: PlayerState) -> Dictionary: return p.to_dict()),
		"saved_at": Time.get_datetime_string_from_system(),
	}
	var temp := PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		push_warning("Run: can't write save (%s)" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(PATH))


func has_save() -> bool:
	return not _read().is_empty()


func load_save() -> bool:
	var data := _read()
	if data.is_empty():
		return false
	run_seed = int(data.seed)
	floor_number = int(data.floor)
	elapsed = float(data.get("elapsed", 0.0))
	locked = (data.get("locked", Profile.locked_ids()) as Array).map(func(id) -> StringName: return StringName(id))
	descent = int(data.get("descent", 0))
	outcome = ""
	players.clear()
	for entry in data.players:
		players.append(PlayerState.from_dict(entry))
	active = not players.is_empty()
	return active


func delete_save() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## "Kaze  -  Floor 2: The Catacombs" for the Continue button.
func save_summary() -> String:
	var data := _read()
	if data.is_empty():
		return ""
	var names := []
	for entry in data.players:
		names.append(CharacterDB.get_character(StringName(entry.get("character", "ninja"))).name)
	var floor_value := int(data.floor)
	return "%s  -  Floor %d: %s" % [" & ".join(names), floor_value, FloorThemes.get_theme(floor_value).name]


func end_run(result: String) -> void:
	outcome = result
	if result != "victory":
		Profile.add("deaths")
	if result == "victory":
		Profile.add("wins")
		# Winning at a Descent level unlocks the next one.
		Profile.best("descent_unlocked", mini(descent + 1, DescentDB.MAX))
		for state in players:
			if is_local(state):
				Profile.add("wins_" + String(state.character))
	active = false
	delete_save()


func _read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if typeof(parsed) != TYPE_DICTIONARY or int(parsed.get("version", 0)) != VERSION:
		return {}
	return parsed


## This floor's curse / blessing id ("" = none).
func omen() -> String:
	var result := FloorThemes.omen_for(run_seed, floor_number)
	# Doom: every floor is cursed (a blessing or nothing becomes a curse).
	if has_descent(8) and not result in ["darkness", "unknown", "blood_moon"]:
		result = ["darkness", "unknown", "blood_moon"][posmod(hash([run_seed, floor_number, "doom"]), 3)]
	return result


func has_descent(level: int) -> bool:
	return descent >= level


## Short line under CONTINUE: "RIN - FLOOR 2" / "3 PLAYERS - FLOOR 2".
func save_short() -> String:
	var data := _read()
	if data.is_empty():
		return ""
	var who := "%d PLAYERS" % data.players.size()
	if data.players.size() == 1:
		who = String(CharacterDB.get_character(StringName(data.players[0].get("character", "ninja"))).name).to_upper()
	return "%s - FLOOR %d" % [who, int(data.floor)]
