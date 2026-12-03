class_name Perks
extends RefCounted
## The combo mechanics behind items, guns, trinkets and synergies that do
## more than nudge a number: on-kill effects (corpse blasts, souls,
## shrapnel, lifesteal, frenzy), on-hurt thorns, reload novas and the
## damage boosts that depend on the moment (rage, roll power, greed).
##
## Every effect reads the player's stat PLUS the held gun's own key of the
## same name (so a gun can carry a perk), which is why they all stack.

## Gun data key for each perk stat (a gun can carry the perk itself).
const GUN_KEYS := {
	Stats.Stat.POISON: "poison", Stats.Stat.BLEED: "bleed", Stats.Stat.SPECTRAL: "spectral",
	Stats.Stat.BOOMERANG: "boomerang", Stats.Stat.GROWTH: "growth", Stats.Stat.WIGGLE: "wiggle",
	Stats.Stat.FEAR: "fear", Stats.Stat.EXECUTE: "execute", Stats.Stat.CORPSE_BLAST: "corpse_blast",
	Stats.Stat.SOUL_SHOTS: "souls", Stats.Stat.SHRAPNEL: "shrapnel", Stats.Stat.LIFESTEAL: "lifesteal",
	Stats.Stat.BACKSHOT: "backshot", Stats.Stat.CLUSTER: "cluster", Stats.Stat.LAST_SHOT: "last_shot",
	Stats.Stat.RELOAD_NOVA: "reload_nova", Stats.Stat.ECHO: "echo", Stats.Stat.FRENZY: "frenzy",
}
const FRENZY_TIME := 3.0
const FRENZY_MAX := 5
const ROLL_POWER_TIME := 1.6

static var _frenzy := {}       # player -> [stacks, expires_msec]
static var _rolled := {}       # player -> expires_msec


## Stat + the held gun's own value for it.
static func value(player: Node2D, stat: Stats.Stat) -> float:
	if player == null or not is_instance_valid(player) or not player.has_method(&"stat"):
		return 0.0
	var total := float(player.call(&"stat", stat))
	var state: PlayerState = player.get(&"state")
	if state and GUN_KEYS.has(stat) and not state.guns.is_empty():
		total += float(state.gun_data(state.current_gun().get("id", &"")).get(GUN_KEYS[stat], 0.0))
	return total


## Damage multiplier right now: rage, roll power, greed.
static func damage_mult(player: Node2D) -> float:
	var state: PlayerState = player.get(&"state")
	if state == null:
		return 1.0
	var mult := 1.0
	var rage := state.stat(Stats.Stat.RAGE)
	if rage > 0.0:
		mult += rage * float(state.max_hp - state.hp) / 2.0
	var roll := state.stat(Stats.Stat.ROLL_POWER)
	if roll > 0.0 and Time.get_ticks_msec() < int(_rolled.get(player, 0)):
		mult += roll
	var greed := state.stat(Stats.Stat.GREED_POWER)
	if greed > 0.0:
		mult += greed * floorf(state.coins / 10.0)
	return mult


## Fire-rate multiplier from Frenzy stacks.
static func fire_rate_mult(player: Node2D) -> float:
	var entry: Array = _frenzy.get(player, [0, 0])
	if Time.get_ticks_msec() > int(entry[1]):
		return 1.0
	return 1.0 + value(player, Stats.Stat.FRENZY) * int(entry[0])


static func frenzy_stacks(player: Node2D) -> int:
	var entry: Array = _frenzy.get(player, [0, 0])
	return int(entry[0]) if Time.get_ticks_msec() <= int(entry[1]) else 0


## A dodge roll: Roll Power kicks in.
static func on_roll(player: Node2D) -> void:
	if float(player.call(&"stat", Stats.Stat.ROLL_POWER)) > 0.0:
		_rolled[player] = Time.get_ticks_msec() + int(ROLL_POWER_TIME * 1000.0)
		Fx.flash_ring(player.global_position + Vector2(0, -6), 18.0, Color(2.2, 0.6, 0.5))


## A monster died. `killer` is the player who dealt the last blow (or the
## last player to hit it, for burn / poison / bleed deaths).
static func on_kill(enemy: Node2D, killer: Node2D, room: Node2D) -> void:
	if killer == null or not is_instance_valid(killer) or not killer.is_in_group(&"players"):
		return
	if not killer.get(&"is_local"):
		return
	var at := enemy.global_position
	var state: PlayerState = killer.get(&"state")
	var dmg := float(killer.call(&"stat", Stats.Stat.DAMAGE))
	# Frenzy: each kill stacks fire rate for a few seconds.
	if value(killer, Stats.Stat.FRENZY) > 0.0:
		var stacks := mini(FRENZY_MAX, frenzy_stacks(killer) + 1)
		_frenzy[killer] = [stacks, Time.get_ticks_msec() + int(FRENZY_TIME * 1000.0)]
	# Lifesteal: a chance to drink half a heart.
	if randf() < value(killer, Stats.Stat.LIFESTEAL) and state.hp < state.max_hp:
		killer.call(&"heal", 1)
		Blood.spray(at + Vector2(0, -8), (killer.global_position - at).normalized(), 6, room, 0.4, 1.4)
		Sound.play(&"heart", killer.global_position, 1.3)
	# Corpse blast: the body bursts (with everything inside it).
	var radius := value(killer, Stats.Stat.CORPSE_BLAST)
	if radius > 0.0:
		Blood.gore(at, Vector2.ZERO, room, 6)
		Blood.burst(at, Vector2.ZERO, room, true)
		Explosion.blast(at, radius, 10.0 * dmg, killer, false)
	# Shrapnel: bone shards fly out in a ring.
	var shards := int(value(killer, Stats.Stat.SHRAPNEL))
	if shards > 0:
		ring(killer, at + Vector2(0, -6), shards, 4.0 * dmg, "shard", { "range": 110.0, "speed": 230.0, "pierce": 1 })
	# Souls: homing spirits that hunt the next victim.
	var souls := int(value(killer, Stats.Stat.SOUL_SHOTS))
	if souls > 0:
		ring(killer, at + Vector2(0, -8), souls, 6.0 * dmg, "soul", { "range": 400.0, "speed": 120.0, "homing": 3.0, "spectral": true })


## A player got hurt: Thorns fire back.
static func on_hurt(player: Node2D) -> void:
	var thorns := int(float(player.call(&"stat", Stats.Stat.THORNS)))
	if thorns > 0:
		ring(player, player.global_position + Vector2(0, -6), thorns, 6.0 * float(player.call(&"stat", Stats.Stat.DAMAGE)), "thorn", { "range": 140.0, "speed": 240.0, "pierce": 2, "bleed": 0.4 })


## A reload started: Reload Nova.
static func on_reload(player: Node2D) -> void:
	var count := int(value(player, Stats.Stat.RELOAD_NOVA))
	if count > 0:
		ring(player, player.global_position + Vector2(0, -6), count, 5.0 * float(player.call(&"stat", Stats.Stat.DAMAGE)), "star", { "range": 130.0, "speed": 210.0 })
		Fx.flash_ring(player.global_position + Vector2(0, -6), 30.0, Color(2.2, 2.0, 1.0))


## Fires `count` bullets in a ring from `at` for `shooter` (local only:
## the shooter's machine owns its hits).
static func ring(shooter: Node2D, at: Vector2, count: int, damage: float, style: String, extra := {}) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var parent := tree.get_first_node_in_group(&"bullet_layer")
	if parent == null:
		return
	var offset := randf() * TAU
	for i in count:
		var bullet := Projectile.new()
		bullet.shooter = shooter
		bullet.damage = damage
		bullet.bullet_style = style
		bullet.range_left = float(extra.get("range", 150.0))
		bullet.pierce = int(extra.get("pierce", 0))
		bullet.homing = float(extra.get("homing", 0.0))
		bullet.bleed = float(extra.get("bleed", 0.0))
		bullet.spectral = bool(extra.get("spectral", false))
		bullet.knockback = 40.0
		bullet.is_split = true
		bullet.velocity = Vector2.from_angle(offset + TAU * i / count) * float(extra.get("speed", 200.0))
		parent.add_child.call_deferred(bullet)
		bullet.set_deferred(&"global_position", at)
