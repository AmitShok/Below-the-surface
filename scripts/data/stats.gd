class_name Stats
extends RefCounted
## Every player stat, and the stacking rule shared by items, synergies and
## characters (same rule as Slime-Out):
##     final = (base + sum(flat)) * (1 + sum(percent))
## A modifier is a small array: [Stat, FLAT|PCT, value].
## NOTE: saves store item ids, never stat values, so the enum can grow freely.

enum Stat {
	DAMAGE,        ## multiplier on gun damage (base 1)
	FIRE_RATE,     ## multiplier on gun fire rate (base 1)
	SHOT_SPEED,    ## multiplier on bullet speed (base 1)
	RANGE,         ## multiplier on bullet range (base 1)
	MOVE_SPEED,    ## px/s
	SHOT_SIZE,     ## multiplier on bullet scale/hitbox (base 1)
	LUCK,          ## better drops / item quality
	EXTRA_SHOTS,   ## extra bullets per shot (fanned)
	PIERCE,        ## enemies a bullet passes through
	BOUNCE,        ## wall bounces
	HOMING,        ## steering strength (0 = none)
	CRIT_CHANCE,   ## 0..1
	KNOCKBACK,     ## multiplier (base 1)
	RELOAD_SPEED,  ## multiplier (base 1, higher = faster)
	MAG_SIZE,      ## multiplier on magazine (base 1)
	BURN,          ## burn dps as a fraction of hit damage
	FREEZE,        ## chance to chill (slow) on hit
	CHAIN,         ## lightning hops on hit
	EXPLOSIVE,     ## explosion radius on impact (px)
	ORBITALS,      ## shuriken orbiting the player
	FAMILIARS,     ## spirit buddies that shoot
	ROLL_COOLDOWN, ## multiplier (base 1, lower = faster)
	SPREAD,        ## multiplier on gun spread (base 1)
	SPLIT,         ## bullets split into N on hit
	COIN_LUCK,     ## extra chance enemies drop coins
	FLIGHT,        ## > 0 = fly over pits and rocks
	CALTROPS,      ## > 0 = rolling drops damaging caltrops
	ENEMY_SHOT_SPEED, ## multiplier on enemy bullet speed (base 1)
	BOMB_IMMUNE,   ## > 0 = own explosions don't hurt
	EXPLOSION_SIZE, ## multiplier on every explosion radius (base 1)
	LINKS,         ## > 0 = your bullets are linked by damaging lightning
	RARITY,        ## rarer items roll more often (trinkets)
	KEY_SAVER,     ## chance a lock opens without using a key
	HEART_DROP,    ## chance a kill drops half a heart
	SHOP_DISCOUNT, ## fraction off shop prices
	CHEST_LUCK,    ## extra loot from chests
	MAGNET,        ## pickup magnet range multiplier (base 1)
	REVIVE_SPEED,  ## how fast you revive downed partners (base 1)
	REVIVE_HP,     ## extra half-hearts a revived partner gets back
	# --- Combos (the big content drop) ---
	POISON,        ## poison dps as a fraction of hit damage (stacks, spreads on death)
	BLEED,         ## bleed dps as a fraction of hit damage (stacks, gushes blood)
	SPECTRAL,      ## > 0 = shots fly through rocks, blocks and crates
	BOOMERANG,     ## shots fly back to you this many times
	GROWTH,        ## shots grow (size + damage) by this much per 100 px
	WIGGLE,        ## shots snake from side to side
	FEAR,          ## chance a hit terrifies (stuns) the monster
	EXECUTE,       ## monsters below this fraction of HP die outright
	CRIT_DAMAGE,   ## added to the crit multiplier (base x2)
	CORPSE_BLAST,  ## monsters you kill explode (radius in px)
	SOUL_SHOTS,    ## kills release this many homing souls
	SHRAPNEL,      ## kills burst into this many bone shards
	LIFESTEAL,     ## chance a kill heals half a heart
	FRENZY,        ## fire rate per recent kill (stacks to 5)
	RAGE,          ## damage per missing heart
	ROLL_POWER,    ## damage for a moment after a dodge roll
	LAST_SHOT,     ## last bullet of a magazine: extra damage and it explodes
	RELOAD_NOVA,   ## reloading fires a ring of this many shots
	BACKSHOT,      ## shots also fire backwards
	ECHO,          ## chance a volley fires again a moment later
	GREED_POWER,   ## damage per 10 coins carried
	THORNS,        ## getting hurt fires a ring of this many thorns
	FRAGILE,       ## extra half hearts lost per hit
	CLUSTER,       ## explosions throw this many bomblets
}

enum Mode { FLAT, PCT }

const BASE := {
	Stat.DAMAGE: 1.0,
	Stat.FIRE_RATE: 1.0,
	Stat.SHOT_SPEED: 1.0,
	Stat.RANGE: 1.0,
	Stat.MOVE_SPEED: 82.0,
	Stat.SHOT_SIZE: 1.0,
	Stat.CRIT_CHANCE: 0.04,
	Stat.KNOCKBACK: 1.0,
	Stat.RELOAD_SPEED: 1.0,
	Stat.MAG_SIZE: 1.0,
	Stat.ROLL_COOLDOWN: 1.0,
	Stat.SPREAD: 1.0,
	Stat.ENEMY_SHOT_SPEED: 1.0,
	Stat.EXPLOSION_SIZE: 1.0,
	Stat.MAGNET: 1.0,
	Stat.REVIVE_SPEED: 1.0,
}

## Multipliers that must never collapse to zero (or go negative).
const FLOOR := {
	Stat.DAMAGE: 0.3,
	Stat.FIRE_RATE: 0.3,
	Stat.SHOT_SPEED: 0.4,
	Stat.RANGE: 0.4,
	Stat.MOVE_SPEED: 45.0,
	Stat.SHOT_SIZE: 0.5,
	Stat.ROLL_COOLDOWN: 0.35,
	Stat.SPREAD: 0.1,
	Stat.ENEMY_SHOT_SPEED: 0.5,
	Stat.RELOAD_SPEED: 0.3,
	Stat.MAG_SIZE: 0.5,
}
const CAP := {
	Stat.CRIT_CHANCE: 0.75,
	Stat.FREEZE: 0.6,
	Stat.MOVE_SPEED: 150.0,
	Stat.EXTRA_SHOTS: 8.0,
	Stat.SHOP_DISCOUNT: 0.6,
	Stat.KEY_SAVER: 0.8,
	Stat.EXECUTE: 0.35,
	Stat.ECHO: 0.75,
	Stat.LIFESTEAL: 0.3,
	Stat.FEAR: 0.6,
}

const CRIT_MULTIPLIER := 2.0

## Short labels shown in the stats panel and item descriptions.
const LABELS := {
	Stat.DAMAGE: "Damage",
	Stat.FIRE_RATE: "Fire rate",
	Stat.SHOT_SPEED: "Shot speed",
	Stat.RANGE: "Range",
	Stat.MOVE_SPEED: "Speed",
	Stat.SHOT_SIZE: "Shot size",
	Stat.LUCK: "Luck",
	Stat.EXTRA_SHOTS: "Extra shots",
	Stat.PIERCE: "Pierce",
	Stat.BOUNCE: "Bounces",
	Stat.HOMING: "Homing",
	Stat.CRIT_CHANCE: "Crit",
	Stat.KNOCKBACK: "Knockback",
	Stat.RELOAD_SPEED: "Reload",
	Stat.MAG_SIZE: "Magazine",
	Stat.BURN: "Burn",
	Stat.FREEZE: "Freeze",
	Stat.CHAIN: "Chain",
	Stat.EXPLOSIVE: "Explosive",
	Stat.ORBITALS: "Orbitals",
	Stat.FAMILIARS: "Familiars",
	Stat.ROLL_COOLDOWN: "Roll cooldown",
	Stat.SPREAD: "Spread",
	Stat.SPLIT: "Split",
	Stat.COIN_LUCK: "Coin luck",
	Stat.FLIGHT: "Flight",
	Stat.CALTROPS: "Caltrops",
	Stat.ENEMY_SHOT_SPEED: "Enemy shot speed",
	Stat.BOMB_IMMUNE: "Bomb immunity",
	Stat.EXPLOSION_SIZE: "Blast size",
	Stat.LINKS: "Lightning links",
	Stat.RARITY: "Rare finds",
	Stat.KEY_SAVER: "Free unlock",
	Stat.HEART_DROP: "Heart drops",
	Stat.SHOP_DISCOUNT: "Discount",
	Stat.CHEST_LUCK: "Chest loot",
	Stat.MAGNET: "Magnet",
	Stat.REVIVE_SPEED: "Revive speed",
	Stat.REVIVE_HP: "Revive health",
	Stat.POISON: "Poison",
	Stat.BLEED: "Bleed",
	Stat.SPECTRAL: "Spectral shots",
	Stat.BOOMERANG: "Boomerang",
	Stat.GROWTH: "Growing shots",
	Stat.WIGGLE: "Wiggle",
	Stat.FEAR: "Fear",
	Stat.EXECUTE: "Execute",
	Stat.CRIT_DAMAGE: "Crit damage",
	Stat.CORPSE_BLAST: "Corpse blast",
	Stat.SOUL_SHOTS: "Souls",
	Stat.SHRAPNEL: "Shrapnel",
	Stat.LIFESTEAL: "Lifesteal",
	Stat.FRENZY: "Frenzy",
	Stat.RAGE: "Rage",
	Stat.ROLL_POWER: "Roll power",
	Stat.LAST_SHOT: "Last shot",
	Stat.RELOAD_NOVA: "Reload nova",
	Stat.BACKSHOT: "Backshot",
	Stat.ECHO: "Echo",
	Stat.GREED_POWER: "Greed power",
	Stat.THORNS: "Thorns",
	Stat.FRAGILE: "Fragile",
	Stat.CLUSTER: "Cluster",
}


static func base(stat: Stat) -> float:
	return BASE.get(stat, 0.0)


## Applies the stacking rule to a list of modifiers.
static func compute(stat: Stat, modifiers: Array) -> float:
	var flat := 0.0
	var pct := 0.0
	for mod in modifiers:
		if mod[0] != stat:
			continue
		if mod[1] == Mode.FLAT:
			flat += mod[2]
		else:
			pct += mod[2]
	var value := (base(stat) + flat) * (1.0 + pct)
	if FLOOR.has(stat):
		value = maxf(value, FLOOR[stat])
	if CAP.has(stat):
		value = minf(value, CAP[stat])
	return value


## "+25% Damage", "+1 Pierce" ... for banners and the stats panel.
static func describe(mod: Array) -> String:
	var label: String = LABELS.get(mod[0], "?")
	var value: float = mod[2]
	var sign := "+" if value >= 0.0 else "-"
	# Chances and fractions read better as percentages.
	if mod[1] == Mode.FLAT and mod[0] in [Stat.CRIT_CHANCE, Stat.FREEZE, Stat.KEY_SAVER, Stat.HEART_DROP, Stat.SHOP_DISCOUNT, Stat.COIN_LUCK, Stat.BURN, Stat.POISON, Stat.BLEED, Stat.FEAR, Stat.EXECUTE, Stat.LIFESTEAL, Stat.FRENZY, Stat.RAGE, Stat.ROLL_POWER, Stat.ECHO, Stat.GREED_POWER]:
		return "%s%d%% %s" % [sign, roundi(absf(value) * 100.0), label]
	if mod[1] == Mode.PCT:
		return "%s%d%% %s" % [sign, roundi(absf(value) * 100.0), label]
	if absf(value - roundf(value)) < 0.01:
		return "%s%d %s" % [sign, roundi(absf(value)), label]
	return "%s%.1f %s" % [sign, absf(value), label]
