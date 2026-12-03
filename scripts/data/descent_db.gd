class_name DescentDB
extends RefCounted
## Descent levels: optional difficulty for players who have won. Win a run
## to unlock Descent 1; winning at a level unlocks the next. Each level adds
## its rule on top of every level below it. Read with Run.has_descent(n).

const LEVELS := [
	{ "name": "Normal", "desc": "The way it was meant to be" },
	{ "name": "Hard", "desc": "Monsters and bosses have 25% more HP" },
	{ "name": "Swift Death", "desc": "Enemy bullets fly 15% faster" },
	{ "name": "Famine", "desc": "Rooms never reward hearts" },
	{ "name": "The Strong", "desc": "Elite monsters are twice as common" },
	{ "name": "Wrath", "desc": "Bosses become enraged at 75% HP" },
	{ "name": "Frail", "desc": "You start with one heart less" },
	{ "name": "Toll", "desc": "Shops charge 30% more" },
	{ "name": "Doom", "desc": "Every floor is cursed" },
]
const MAX := 8


static func level_name(level: int) -> String:
	return "DESCENT %d: %s" % [level, String(LEVELS[clampi(level, 0, MAX)].name).to_upper()] if level > 0 else "NORMAL"
