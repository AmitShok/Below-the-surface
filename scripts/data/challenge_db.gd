class_name ChallengeDB
extends RefCounted
## Challenges unlock items, guns and trinkets. Until its challenge is done
## an unlockable never appears in a run; the Codex shows what each one
## needs. Progress lives in the Profile (lifetime counters and bests).
##
## counter: a Profile counter; goal: the value to reach.

const CHALLENGES := [
	{ "id": "slayer", "name": "Slayer", "desc": "Kill 250 monsters", "counter": "kills", "goal": 250, "unlocks": [&"tesla_link"] },
	{ "id": "boss_hunter", "name": "Boss Hunter", "desc": "Defeat 3 bosses", "counter": "bosses", "goal": 3, "unlocks": [&"storm_coil"] },
	{ "id": "unstoppable", "name": "Unstoppable", "desc": "Reach a 25 kill combo", "counter": "best_combo", "goal": 25, "unlocks": [&"gatling"] },
	{ "id": "deep_diver", "name": "Deep Diver", "desc": "Reach The Red Below (floor 4)", "counter": "deepest", "goal": 4, "unlocks": [&"seeker"] },
	{ "id": "lockpick", "name": "Lockpick", "desc": "Open 5 locked chests", "counter": "locked_chests", "goal": 5, "unlocks": [&"four_leaf_clover"] },
	{ "id": "big_spender", "name": "Big Spender", "desc": "Buy 10 things in shops", "counter": "purchases", "goal": 10, "unlocks": [&"gold_tooth"] },
	{ "id": "demolition", "name": "Demolition", "desc": "Set off 20 bombs", "counter": "bombs", "goal": 20, "unlocks": [&"fuse_cap"] },
	{ "id": "untouchable", "name": "Untouchable", "desc": "Clear 10 fights without a scratch", "counter": "flawless", "goal": 10, "unlocks": [&"bat_wings"] },
	{ "id": "butcher", "name": "Butcher", "desc": "Kill 1000 monsters", "counter": "kills", "goal": 1000, "unlocks": [&"bone_charm"] },
	{ "id": "survivor", "name": "Survivor", "desc": "Win a run", "counter": "wins", "goal": 1, "unlocks": [&"holy_grail"] },
	{ "id": "together", "name": "Better Together", "desc": "Beat a boss with a friend (co-op)", "counter": "coop_bosses", "goal": 1, "unlocks": [&"blood_pact"] },
	{ "id": "elite_hunter", "name": "Elite Hunter", "desc": "Kill 15 elite monsters", "counter": "elites", "goal": 15, "unlocks": [&"reapers_sickle"] },
	{ "id": "blood_price", "name": "Blood Price", "desc": "Bleed on a sacrifice altar 10 times", "counter": "sacrifices", "goal": 10, "unlocks": [&"blood_rite"] },
	{ "id": "abyss_walker", "name": "Abyss Walker", "desc": "Reach The Abyss (floor 7)", "counter": "deepest", "goal": 7, "unlocks": [&"bone_die"] },
	{ "id": "master_class", "name": "Master Class", "desc": "Clear 25 fights without a scratch", "counter": "flawless", "goal": 25, "unlocks": [&"master"] },
	{ "id": "restless", "name": "Restless", "desc": "Die 10 times", "counter": "deaths", "goal": 10, "unlocks": [&"skeleton"] },
	{ "id": "daily_devotion", "name": "Daily Devotion", "desc": "Finish 3 daily runs", "counter": "daily_runs", "goal": 3, "unlocks": [&"storm_hammer"] },
	{ "id": "descender", "name": "Descender", "desc": "Win a run on Descent 1 or deeper", "counter": "descent_unlocked", "goal": 2, "unlocks": [&"demon_core"] },
	{ "id": "hoarder", "name": "Hoarder", "desc": "Hold 99 coins at once", "counter": "most_coins", "goal": 99, "unlocks": [&"golden_bullets"] },
	{ "id": "speed_demon", "name": "Speed Demon", "desc": "Win a run in under 25 minutes", "counter": "fast_wins", "goal": 1, "unlocks": [&"anvil"] },
]


## Every id that some challenge unlocks.
static func lockable_ids() -> Array:
	var ids := []
	for challenge in CHALLENGES:
		ids.append_array(challenge.unlocks)
	return ids


static func for_id(id: StringName) -> Dictionary:
	for challenge in CHALLENGES:
		if challenge.unlocks.has(id):
			return challenge
	return {}
