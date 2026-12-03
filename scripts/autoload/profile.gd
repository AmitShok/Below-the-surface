extends Node
## Lifetime progress across runs (autoload "Profile"), saved to
## user://profile.json: what you've discovered (for the Codex), lifetime
## counters and bests, and which challenges are done (unlocking items).

signal unlocked(challenge: Dictionary)
signal discovered(id: StringName)

const PATH := "user://profile.json"
const HISTORY_MAX := 50

var found := {}        # String id -> true (items, guns, trinkets)
var counters := {}     # String -> int
var done := {}         # challenge id -> true
var history: Array = []  # newest first, at most HISTORY_MAX run summaries
var daily := {}         # "YYYY-MM-DD" -> best daily score
## Chosen look per hero: "skin_<hero>" / "finish_<hero>" -> id (SkinDB).
var cosmetics := {}
## Unlocked during the current run (shown on the end screen).
var run_unlocks: Array = []
var _dirty := false
var _save_left := 0.0
## Tests set this so they never touch the real profile.
var disabled := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	if OS.get_cmdline_user_args().has("--fresh-profile") or OS.get_cmdline_args().has("--fresh-profile"):
		disabled = true
	load_profile()


func _process(delta: float) -> void:
	if _dirty:
		_save_left -= delta
		if _save_left <= 0.0:
			save()


func _exit_tree() -> void:
	if _dirty:
		save()


# --- Discoveries ---------------------------------------------------------------------

func discover(id: StringName) -> void:
	if id.is_empty() or found.has(String(id)):
		return
	found[String(id)] = true
	discovered.emit(id)
	_mark()


func is_found(id: StringName) -> bool:
	return found.has(String(id))


# --- Counters & challenges -------------------------------------------------------------

func add(counter: String, amount := 1) -> void:
	counters[counter] = int(counters.get(counter, 0)) + amount
	_mark()
	_check()


## Keeps the best value seen (combos, deepest floor).
func best(counter: String, value: int) -> void:
	if value <= int(counters.get(counter, 0)):
		return
	counters[counter] = value
	_mark()
	_check()


func count(counter: String) -> int:
	return int(counters.get(counter, 0))


func is_done(challenge_id: String) -> bool:
	return done.has(challenge_id)


func is_unlocked(id: StringName) -> bool:
	var challenge := ChallengeDB.for_id(id)
	return challenge.is_empty() or done.has(challenge.id)


## Ids that must not appear in a run yet.
func locked_ids() -> Array:
	var ids := []
	for challenge in ChallengeDB.CHALLENGES:
		if not done.has(challenge.id):
			ids.append_array(challenge.unlocks)
	return ids


func _check() -> void:
	_check_cosmetics(true)
	for challenge in ChallengeDB.CHALLENGES:
		if done.has(challenge.id):
			continue
		if count(challenge.counter) >= int(challenge.goal):
			done[challenge.id] = true
			_mark()
			unlocked.emit(challenge)
			run_unlocks.append_array(challenge.unlocks)
			for id in challenge.unlocks:
				Events.callout.emit("UNLOCKED!", Color("ffe18d"))
				Events.toast.emit("NEW: %s" % name_of(id))
			Sound.play(&"secret")



## Skins and gun finishes: a toast the moment one unlocks (quiet = mark
## the ones already earned without a fanfare, e.g. on load).
func _check_cosmetics(loud: bool) -> void:
	for entry in SkinDB.unlockables():
		if done.has(entry[0]) or not SkinDB.is_unlocked(entry[2]):
			continue
		done[entry[0]] = true
		_mark()
		if loud:
			Events.toast.emit("NEW " + String(entry[1]))
			Sound.play(&"secret")


# --- Cosmetics -------------------------------------------------------------------------

func skin_of(hero: StringName) -> StringName:
	var id := StringName(cosmetics.get("skin_" + String(hero), String(SkinDB.CLASSIC)))
	return id if SkinDB.is_unlocked(SkinDB.skin(hero, id)) else SkinDB.CLASSIC


func finish_of(hero: StringName) -> StringName:
	var id := StringName(cosmetics.get("finish_" + String(hero), String(SkinDB.STANDARD)))
	return id if SkinDB.is_unlocked(SkinDB.finish(id)) else SkinDB.STANDARD


func set_skin(hero: StringName, id: StringName) -> void:
	cosmetics["skin_" + String(hero)] = String(id)
	_mark()


func set_finish(hero: StringName, id: StringName) -> void:
	cosmetics["finish_" + String(hero)] = String(id)
	_mark()

## Display name for any item / gun / trinket id.
static func name_of(id: StringName) -> String:
	if ItemDB.ITEMS.has(id):
		return ItemDB.ITEMS[id].name
	if GunDB.GUNS.has(id):
		return GunDB.GUNS[id].name
	if TrinketDB.TRINKETS.has(id):
		return TrinketDB.TRINKETS[id].name
	if CharacterDB.CHARACTERS.has(id):
		var hero: Dictionary = CharacterDB.CHARACTERS[id]
		return "%s %s" % [hero.name, hero.title]
	return String(id)


# --- Save ------------------------------------------------------------------------------

func _mark() -> void:
	_dirty = true
	_save_left = 1.0


func save() -> void:
	_dirty = false
	if disabled:
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify({ "found": found, "counters": counters, "done": done, "history": history, "daily": daily, "cosmetics": cosmetics }))


func load_profile() -> void:
	found = {}
	cosmetics = {}
	counters = {}
	done = {}
	if disabled or not FileAccess.file_exists(PATH):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if data is Dictionary:
		found = data.get("found", {})
		counters = data.get("counters", {})
		done = data.get("done", {})
		history = data.get("history", [])
		daily = data.get("daily", {})
		cosmetics = data.get("cosmetics", {})
		_check_cosmetics(false)


## Wipes everything (Options -> reset progress, tests).
func reset() -> void:
	found = {}
	counters = {}
	done = {}
	history = []
	daily = {}
	cosmetics = {}
	_mark()


## Tests: a blank, never-saved profile (the player's real one is untouched).
func use_test_profile() -> void:
	disabled = true
	found = {}
	counters = {}
	done = {}
	history = []
	daily = {}
	cosmetics = {}
	_dirty = false


# --- Run history ---------------------------------------------------------------------

## A finished run joins the history (newest first) and the lifetime stats.
func record_run(entry: Dictionary) -> void:
	history.push_front(entry)
	while history.size() > HISTORY_MAX:
		history.pop_back()
	add("runs")
	add("seconds_played", int(entry.get("time", 0)))
	best("best_score", int(entry.get("score", 0)))
	best("best_floor", int(entry.get("floor", 1)))
	for hero in entry.get("heroes", []):
		add("plays_" + String(hero))


func record_daily(date: String, score: int) -> void:
	daily[date] = maxi(int(daily.get(date, 0)), score)
	_mark()


func daily_best(date: String) -> int:
	return int(daily.get(date, 0))


## The hero played most often ("" if none yet).
func favourite_hero() -> StringName:
	var best_id: StringName = &""
	var best_count := 0
	for id in CharacterDB.ORDER:
		var c := count("plays_" + String(id))
		if c > best_count:
			best_count = c
			best_id = id
	return best_id
