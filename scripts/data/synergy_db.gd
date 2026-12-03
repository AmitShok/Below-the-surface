class_name SynergyDB
extends RefCounted
## Item / gun combinations that unlock a bonus ("SYNERGY!" popup).
## `needs` lists item or gun ids; all must be owned (guns: carried).
## Gun synergies only apply while that gun is in the inventory.

const F := Stats.Mode.FLAT
const P := Stats.Mode.PCT
const S := Stats.Stat

const SYNERGIES := {
	&"hemomancy": { "name": "Hemomancy", "needs": [&"blood_pact", &"blood_rite"],
		"desc": "Blood is power", "mods": [[S.DAMAGE, P, 0.25], [S.HEART_DROP, F, 0.03]] },
	&"gravedigger": { "name": "Gravedigger", "needs": [&"rusty_shovel", &"pickaxe"],
		"desc": "Luck and coins underfoot", "mods": [[S.LUCK, F, 1.0], [S.COIN_LUCK, F, 0.05]] },
	&"grim_harvest": { "name": "Grim Harvest", "needs": [&"reapers_sickle", &"demon_core"],
		"desc": "Deadlier crits", "mods": [[S.DAMAGE, P, 0.2], [S.CRIT_CHANCE, F, 0.1]] },
	&"baptism": { "name": "Baptism", "needs": [&"holy_water", &"holy_grail"],
		"desc": "Holy frost", "mods": [[S.FREEZE, F, 0.15], [S.CRIT_CHANCE, F, 0.05]] },
	&"night_terror": { "name": "Night Terror", "needs": [&"bat_wings", &"void_gem"],
		"desc": "Hunting in the dark", "mods": [[S.HOMING, F, 0.6], [S.MOVE_SPEED, P, 0.1]] },
	&"twin_gems": { "name": "Twin Gems", "needs": [&"ruby", &"emerald"],
		"desc": "Brighter, faster", "mods": [[S.DAMAGE, P, 0.15], [S.FIRE_RATE, P, 0.1]] },
	&"comfort_food": { "name": "Comfort Food", "needs": [&"honey", &"milk"],
		"desc": "A warm belly", "mods": [[S.MOVE_SPEED, P, 0.08], [S.LUCK, F, 0.5]] },
	&"war_band": { "name": "War Band", "needs": [&"war_drum", &"bomb_crate"],
		"desc": "Bigger booms you shrug off", "mods": [[S.EXPLOSION_SIZE, P, 0.4], [S.BOMB_IMMUNE, F, 1.0]] },
	&"soul_collector": { "name": "Soul Collector", "needs": [&"soul_jar", &"spirit_gourd"],
		"desc": "Another spirit joins you", "mods": [[S.FAMILIARS, F, 1.0]] },
	&"napalm": { "name": "Napalm", "needs": [&"fire_scroll", &"dynamite_rounds"],
		"desc": "Burning blasts, bigger booms", "mods": [[S.EXPLOSION_SIZE, P, 0.5], [S.BURN, F, 0.4]] },
	&"storm_front": { "name": "Storm Front", "needs": [&"ice_scroll", &"thunder_scroll"],
		"desc": "Lightning freezes", "mods": [[S.CHAIN, F, 2.0], [S.FREEZE, F, 0.2]] },
	&"ninja_arsenal": { "name": "Ninja Arsenal", "needs": [&"shuriken_charm", &"kunai_belt"],
		"desc": "+2 orbiting shuriken", "mods": [[S.ORBITALS, F, 2.0]] },
	&"seeker_rounds": { "name": "Seeker Rounds", "needs": [&"void_gem", &"mithril_rounds"],
		"desc": "Homing doubled, extra pierce", "mods": [[S.HOMING, F, 1.0], [S.PIERCE, F, 1.0]] },
	&"omakase": { "name": "Omakase", "needs": [&"sushi", &"raw_fish"],
		"desc": "HP up, damage up", "mods": [[S.DAMAGE, P, 0.2]], "pick": { "hearts": 1, "heal": 2 } },
	&"gamblers_luck": { "name": "Gambler's Luck", "needs": [&"fortune_cookie", &"six_die"],
		"desc": "Luck way up", "mods": [[S.LUCK, F, 3.0]] },
	&"midas_touch": { "name": "Midas Touch", "needs": [&"money_bag", &"golden_bullets"],
		"desc": "Enemies spill gold", "mods": [[S.COIN_LUCK, F, 0.25], [S.DAMAGE, P, 0.15]] },
	&"minefield": { "name": "Minefield", "needs": [&"bomb_satchel", &"caltrops"],
		"desc": "Caltrops explode", "mods": [[S.CALTROPS, F, 1.0]] },
	&"spirit_choir": { "name": "Spirit Choir", "needs": [&"spirit_gourd", &"pan_flute"],
		"desc": "Another spirit joins", "mods": [[S.FAMILIARS, F, 1.0]] },
	&"railgun": { "name": "Railgun", "needs": [&"anvil", &"copper_rounds"],
		"desc": "Shots tear through everything", "mods": [[S.PIERCE, F, 3.0], [S.SHOT_SPEED, P, 0.5]] },
	&"divine_blood": { "name": "Divine Blood", "needs": [&"holy_grail", &"life_potion"],
		"desc": "HP up x2", "mods": [], "pick": { "hearts": 2, "heal": 99 } },
	&"buckshot_storm": { "name": "Buckshot Storm", "needs": [&"boomstick", &"kunai_belt"],
		"desc": "Boomstick: +3 pellets", "gun": &"boomstick", "gun_mods": { "count": 3 } },
	&"pinball": { "name": "Pinball Wizard", "needs": [&"banshee", &"topaz"],
		"desc": "Banshee: +4 bounces, faster", "gun": &"banshee", "gun_mods": { "bounce": 4, "speed": 120.0 } },
	&"demolitionist": { "name": "Demolitionist", "needs": [&"boom_tube", &"bomb_crate"],
		"desc": "Boom Tube: huge blasts, +2 rockets", "gun": &"boom_tube", "gun_mods": { "explode": 18.0, "mag": 2 } },
	&"overcharge": { "name": "Overcharge", "needs": [&"zapper", &"thunder_scroll"],
		"desc": "Zapper: +3 chains, +50% damage", "gun": &"zapper", "gun_mods": { "chain": 3, "damage": 4.0 } },
	&"faraday_cage": { "name": "Faraday Cage", "needs": [&"tesla_link", &"thunder_scroll"],
		"desc": "Links hit twice as hard, more chains", "mods": [[S.LINKS, F, 1.0], [S.CHAIN, F, 1.0]] },
	&"thunderstorm": { "name": "Thunderstorm", "needs": [&"storm_coil", &"tesla_link"],
		"desc": "Storm Coil: +2 chains, +2 damage", "gun": &"storm_coil", "gun_mods": { "chain": 2, "damage": 2.0 } },
	&"hot_air": { "name": "Hot Air", "needs": [&"dragon_breath", &"fire_scroll"],
		"desc": "Dragon's Breath: double range", "gun": &"dragon_breath", "gun_mods": { "range": 95.0 } },
}


## Ids of every synergy satisfied by `owned` (items + carried guns).
static func active_for(owned: Array) -> Array[StringName]:
	var result: Array[StringName] = []
	for id in SYNERGIES:
		var ok := true
		for need in SYNERGIES[id].needs:
			if not owned.has(need):
				ok = false
				break
		if ok:
			result.append(id)
	return result
