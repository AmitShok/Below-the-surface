class_name PlayerState
extends RefCounted
## Everything one player carries through a run: health, pickups, items, guns.
## Lives in the Run autoload (so it survives floor changes and saves), and
## the Player node reads/writes it. One per player for co-op.

signal changed
## New synergy unlocked (id).
signal synergy_unlocked(id: StringName)

const MAX_GUNS := 8
const MAX_HP := 24   # 12 hearts

var index := 0
## -1 = keyboard + mouse, 0.. = gamepad device.
var device := -1
var character: StringName = &"ninja"
## Looks (SkinDB): the hero skin and the starter gun finish.
var skin: StringName = &"classic"
var finish: StringName = &"standard"
## Online: the peer that owns (controls) this player. 1 = host / offline.
var peer_id := 1
var display_name := ""

## Health in half hearts (Isaac): 6 = three full hearts.
var max_hp := 6
var hp := 6
## Armor pieces each absorb one hit (Gungeon).
var armor := 0
var coins := 0
var keys := 0
var bombs := 1

var items: Array[StringName] = []
var active: StringName = &""
var active_charge := 0
## [{ "id": StringName, "ammo": int, "mag": int }]
var guns: Array[Dictionary] = []
var gun_index := 0
var synergies: Array[StringName] = []
var trinket: StringName = &""
var kills := 0

var _mods_cache: Array = []
var _cache_dirty := true


static func create(character_id: StringName, player_index: int, device_id: int) -> PlayerState:
	var state := PlayerState.new()
	var def := CharacterDB.get_character(character_id)
	state.index = player_index
	state.device = device_id
	state.character = character_id
	state.skin = Profile.skin_of(character_id)
	state.finish = Profile.finish_of(character_id)
	state.max_hp = int(def.hearts) * 2
	state.hp = state.max_hp
	state.armor = def.armor
	state.bombs = def.bombs
	state.keys = def.keys
	state.coins = def.coins
	state.add_gun(def.gun, false)
	return state


# --- Stats ---------------------------------------------------------------------

func modifiers() -> Array:
	if not _cache_dirty:
		return _mods_cache
	var mods: Array = []
	mods.append_array(CharacterDB.get_character(character).mods)
	for id in items:
		mods.append_array(ItemDB.get_item(id).get("mods", []))
	for id in synergies:
		mods.append_array(SynergyDB.SYNERGIES[id].get("mods", []))
	if trinket != &"":
		mods.append_array(TrinketDB.get_trinket(trinket).mods)
	_mods_cache = mods
	_cache_dirty = false
	return mods


func stat(which: Stats.Stat) -> float:
	var value := Stats.compute(which, modifiers())
	if CheatMenu.any_on:
		value = CheatMenu.adjust_stat(which, value)
	return value


func stat_int(which: Stats.Stat) -> int:
	return roundi(stat(which))


# --- Health --------------------------------------------------------------------

func is_dead() -> bool:
	return hp <= 0


## Returns how the hit landed: "armor", "hp", or "dead".
func take_hit(amount: int) -> String:
	if armor > 0:
		armor -= 1
		changed.emit()
		return "armor"
	hp = maxi(0, hp - amount)
	changed.emit()
	return "dead" if hp <= 0 else "hp"


func heal(amount: int) -> int:
	var before := hp
	hp = mini(max_hp, hp + amount)
	changed.emit()
	return hp - before


func add_containers(hearts: int) -> void:
	max_hp = mini(MAX_HP, max_hp + hearts * 2)
	hp = mini(max_hp, hp + hearts * 2)
	changed.emit()


# --- Items ---------------------------------------------------------------------

func owned_ids() -> Array:
	var owned: Array = items.duplicate()
	if active != &"":
		owned.append(active)
	for gun in guns:
		owned.append(gun.id)
	if trinket != &"":
		owned.append(trinket)
	return owned


func has_item(id: StringName) -> bool:
	return items.has(id) or active == id


## Adds an item and applies its pickup effects. Actives replace the held
## active (the old one is returned so the caller can drop it).
func add_item(id: StringName) -> StringName:
	var item := ItemDB.get_item(id)
	var dropped: StringName = &""
	if item.has("active"):
		dropped = active
		active = id
		active_charge = int(item.active.charge)
	if not items.has(id):
		items.append(id)
	_apply_pick(item.get("pick", {}))
	_cache_dirty = true
	_refresh_synergies()
	changed.emit()
	return dropped


func _apply_pick(pick: Dictionary) -> void:
	if pick.has("hearts"):
		add_containers(int(pick.hearts))
	if pick.has("heal"):
		heal(int(pick.heal))
	coins = mini(99, coins + int(pick.get("coins", 0)))
	bombs = mini(99, bombs + int(pick.get("bombs", 0)))
	keys = mini(99, keys + int(pick.get("keys", 0)))
	armor = mini(6, armor + int(pick.get("armor", 0)))
	if pick.get("ammo", 0):
		refill_all_ammo()


func _refresh_synergies() -> void:
	var owned := owned_ids()
	for id in SynergyDB.active_for(owned):
		if not synergies.has(id):
			synergies.append(id)
			_cache_dirty = true
			_apply_pick(SynergyDB.SYNERGIES[id].get("pick", {}))
			synergy_unlocked.emit(id)
	# Gun synergies switch off again if the gun is dropped.
	for id in synergies.duplicate():
		if not SynergyDB.active_for(owned).has(id):
			synergies.erase(id)
			_cache_dirty = true


func charge_active(amount := 1) -> void:
	if active.is_empty():
		return
	var full := int(ItemDB.get_item(active).active.charge)
	if active_charge < full:
		active_charge = mini(full, active_charge + amount)
		changed.emit()


func active_ready() -> bool:
	return not active.is_empty() and active_charge >= int(ItemDB.get_item(active).active.charge)


# --- Guns ----------------------------------------------------------------------

## Base gun data with this player's gun synergies applied.
func gun_data(id: StringName) -> Dictionary:
	var data: Dictionary = GunDB.get_gun(id).duplicate()
	for syn in synergies:
		var def: Dictionary = SynergyDB.SYNERGIES[syn]
		if def.get("gun", &"") == id:
			for key in def.gun_mods:
				data[key] = data.get(key, 0) + def.gun_mods[key]
	return data


func current_gun() -> Dictionary:
	return guns[gun_index] if gun_index < guns.size() else {}


func has_gun(id: StringName) -> bool:
	for gun in guns:
		if gun.id == id:
			return true
	return false


func add_gun(id: StringName, equip := true) -> void:
	if has_gun(id):
		# Duplicate pickup = full ammo refill, Gungeon style.
		for gun in guns:
			if gun.id == id:
				gun.ammo = int(GunDB.get_gun(id).ammo)
		changed.emit()
		return
	var def := GunDB.get_gun(id)
	guns.append({ "id": id, "ammo": int(def.ammo), "mag": int(def.mag) })
	if guns.size() > MAX_GUNS:
		guns.remove_at(1)   # never the starter
	if equip:
		gun_index = guns.size() - 1
	_refresh_synergies()
	changed.emit()


func cycle_gun(step: int) -> void:
	if guns.size() <= 1:
		return
	gun_index = posmod(gun_index + step, guns.size())
	changed.emit()


func refill_all_ammo() -> void:
	for gun in guns:
		gun.ammo = int(GunDB.get_gun(gun.id).ammo)
	changed.emit()


## Ammo pickup: refills the held gun by half its reserve (or the next gun
## that needs it when the held one is infinite / full).
func add_ammo_box() -> void:
	var order: Array[int] = [gun_index]
	for i in guns.size():
		if i != gun_index:
			order.append(i)
	for i in order:
		var gun: Dictionary = guns[i]
		var max_ammo := int(GunDB.get_gun(gun.id).ammo)
		if max_ammo > 0 and gun.ammo < max_ammo:
			gun.ammo = mini(max_ammo, gun.ammo + maxi(1, max_ammo / 2))
			changed.emit()
			return


# --- Save ----------------------------------------------------------------------

func to_dict() -> Dictionary:
	var gun_list := []
	for gun in guns:
		gun_list.append({ "id": String(gun.id), "ammo": gun.ammo, "mag": gun.mag })
	return {
		"index": index, "device": device, "character": String(character), "peer": peer_id, "name": display_name,
		"skin": String(skin), "finish": String(finish),
		"max_hp": max_hp, "hp": hp, "armor": armor,
		"coins": coins, "keys": keys, "bombs": bombs,
		"items": items.map(func(id: StringName) -> String: return String(id)),
		"active": String(active), "active_charge": active_charge,
		"guns": gun_list, "gun_index": gun_index, "kills": kills,
		"trinket": String(trinket),
	}


static func from_dict(data: Dictionary) -> PlayerState:
	var state := PlayerState.new()
	state.index = int(data.get("index", 0))
	state.device = int(data.get("device", -1))
	state.character = StringName(data.get("character", "ninja"))
	state.skin = StringName(data.get("skin", "classic"))
	state.finish = StringName(data.get("finish", "standard"))
	state.peer_id = int(data.get("peer", 1))
	state.display_name = String(data.get("name", ""))
	state.max_hp = int(data.get("max_hp", 6))
	state.hp = int(data.get("hp", 6))
	state.armor = int(data.get("armor", 0))
	state.coins = int(data.get("coins", 0))
	state.keys = int(data.get("keys", 0))
	state.bombs = int(data.get("bombs", 1))
	for id in data.get("items", []):
		if ItemDB.ITEMS.has(StringName(id)):
			state.items.append(StringName(id))
	state.active = StringName(data.get("active", ""))
	state.active_charge = int(data.get("active_charge", 0))
	for gun in data.get("guns", []):
		if GunDB.GUNS.has(StringName(gun.id)):
			state.guns.append({ "id": StringName(gun.id), "ammo": int(gun.ammo), "mag": int(gun.mag) })
	if state.guns.is_empty():
		state.add_gun(CharacterDB.get_character(state.character).gun, false)
	state.gun_index = clampi(int(data.get("gun_index", 0)), 0, state.guns.size() - 1)
	state.kills = int(data.get("kills", 0))
	var trinket_id := StringName(data.get("trinket", ""))
	state.trinket = trinket_id if TrinketDB.TRINKETS.has(trinket_id) else &""
	# Synergies are derived from what is owned, without re-applying picks.
	for id in SynergyDB.active_for(state.owned_ids()):
		state.synergies.append(id)
	return state


## Online: overwrite this mirror of a partner's state with their latest
## snapshot (keeps the same object so HUD/Player connections stay valid).
func apply_remote_dict(data: Dictionary) -> void:
	var fresh := PlayerState.from_dict(data)
	max_hp = fresh.max_hp
	hp = fresh.hp
	armor = fresh.armor
	coins = fresh.coins
	keys = fresh.keys
	bombs = fresh.bombs
	items = fresh.items
	active = fresh.active
	active_charge = fresh.active_charge
	guns = fresh.guns
	gun_index = fresh.gun_index
	kills = fresh.kills
	trinket = fresh.trinket
	synergies = fresh.synergies
	_cache_dirty = true
	changed.emit()


## Holds `id` as the trinket; returns the one it replaces (to drop), or "".
func set_trinket(id: StringName) -> StringName:
	var old := trinket
	trinket = id
	_cache_dirty = true
	_refresh_synergies()
	changed.emit()
	return old


## Takes an item (passive or active) out of the build (cheat menu). Its
## stats and synergies go with it; one-time pickups (hearts, coins) stay.
func remove_item(id: StringName) -> void:
	items.erase(id)
	if active == id:
		active = &""
		active_charge = 0
	refresh_after_reroll()


## Takes a gun out of the build (cheat menu). The starter (slot 0) stays:
## it's the infinite-ammo fallback.
func remove_gun(index: int) -> void:
	if index <= 0 or index >= guns.size():
		return
	guns.remove_at(index)
	if gun_index >= guns.size() or gun_index == index:
		gun_index = 0
	elif gun_index > index:
		gun_index -= 1
	refresh_after_reroll()


## After the Bone Die swaps every item: recompute stats and synergies.
func refresh_after_reroll() -> void:
	_cache_dirty = true
	_refresh_synergies()
	changed.emit()
