class_name ItemDB
extends RefCounted
## Every passive and active item.
##
## quality 0..4 (Isaac style): higher = rarer and stronger.
## pools: where it can appear (treasure, shop, boss, secret).
## mods: [Stat, Stats.Mode, value] - see Stats for the stacking rule.
## pick: one-time effects (hearts = new containers, heal, coins, bombs,
##       keys, armor, ammo = refill every gun).
## active: Q-key item that recharges by clearing rooms (charge = rooms).

const F := Stats.Mode.FLAT
const P := Stats.Mode.PCT
const S := Stats.Stat
const I := "res://assets/ninja/items/"
const A := "res://assets/art/items/"

const QUALITY_NAMES := ["Junk", "Common", "Rare", "Epic", "Legendary"]
const QUALITY_COLORS := [Color("8e7c73"), Color("f2eaf1"), Color("79b8ce"), Color("d3a2c0"), Color("ffcb8d")]
## Colourblind-safe rarity colours (Okabe-Ito): grey, white, sky blue,
## reddish purple, yellow - distinct for every common colour vision type.
const QUALITY_COLORS_SAFE := [Color("8e8e8e"), Color("f2f2f2"), Color("56b4e9"), Color("cc79a7"), Color("f0e442")]


## The rarity colour to show (follows the colourblind setting).
static func quality_color(quality: int) -> Color:
	var q := clampi(quality, 0, 4)
	if Engine.get_main_loop() and String(Settings.value(&"colorblind")) == "on":
		return QUALITY_COLORS_SAFE[q]
	return QUALITY_COLORS[q]

const ITEMS := {
	# --- Quality 0 ------------------------------------------------------------
	&"fortune_cookie": { "name": "Fortune Cookie", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Food/FortuneCookie.png",
		"desc": "Luck up", "mods": [[S.LUCK, F, 1.0]] },
	&"tea_leaf": { "name": "Tea Leaf", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Food/TeaLeaf.png",
		"desc": "Speed up", "mods": [[S.MOVE_SPEED, P, 0.08]] },
	&"lucky_nut": { "name": "Lucky Nut", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Food/Nut.png",
		"desc": "Tiny fire rate and luck up", "mods": [[S.FIRE_RATE, P, 0.06], [S.LUCK, F, 0.5]] },
	&"love_letter": { "name": "Love Letter", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Other/Letter.png",
		"desc": "Someone cares about you", "mods": [], "pick": { "heal": 99 } },
	&"strange_seed": { "name": "Strange Seed", "quality": 0, "pools": ["treasure"], "icon": I + "Food/Seed1.png",
		"desc": "Range up", "mods": [[S.RANGE, P, 0.2]] },
	&"copper_coin": { "name": "Copper Ingot", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Resource/BarCopper.png",
		"desc": "Knockback up", "mods": [[S.KNOCKBACK, P, 0.5]], "pick": { "coins": 5 } },
	# --- Quality 1 ------------------------------------------------------------
	&"onigiri": { "name": "Onigiri", "quality": 1, "pools": ["treasure", "shop", "boss"], "icon": I + "Food/Onigiri.png",
		"desc": "HP up", "mods": [], "pick": { "hearts": 1, "heal": 2 } },
	&"sushi": { "name": "Sushi", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/Sushi.png",
		"desc": "Damage and speed up", "mods": [[S.DAMAGE, P, 0.12], [S.MOVE_SPEED, P, 0.04]] },
	&"raw_fish": { "name": "Raw Fish", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/Fish.png",
		"desc": "Shot speed and range up", "mods": [[S.SHOT_SPEED, P, 0.18], [S.RANGE, P, 0.12]] },
	&"honey": { "name": "Honey Jar", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/Honey.png",
		"desc": "Sticky shots slow enemies", "mods": [[S.FREEZE, F, 0.2]], "pick": { "heal": 2 } },
	&"feather": { "name": "Feather", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Resource/feather.png",
		"desc": "Speed up, faster rolls", "mods": [[S.MOVE_SPEED, P, 0.12], [S.ROLL_COOLDOWN, P, -0.25]] },
	&"ammo_bag": { "name": "Ammo Satchel", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Object/Bag.png",
		"desc": "Bigger magazines", "mods": [[S.MAG_SIZE, P, 0.4]], "pick": { "ammo": 1 } },
	&"money_bag": { "name": "Money Bag", "quality": 1, "pools": ["treasure", "secret"], "icon": I + "Object/MoneyBag.png",
		"desc": "$$$", "mods": [[S.COIN_LUCK, F, 0.08]], "pick": { "coins": 15 } },
	&"hourglass": { "name": "Hourglass", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Object/Hourglass.png",
		"desc": "Faster reloads, slower enemy shots", "mods": [[S.RELOAD_SPEED, P, 0.25], [S.ENEMY_SHOT_SPEED, P, -0.12]] },
	&"bomb_satchel": { "name": "Bomb Satchel", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Projectile/Bomb.png",
		"desc": "+5 bombs", "mods": [], "pick": { "bombs": 5 } },
	&"copper_rounds": { "name": "Copper Rounds", "quality": 1, "pools": ["treasure", "shop"], "icon": A + "copper_rounds.png",
		"desc": "Piercing shots", "mods": [[S.PIERCE, F, 1.0]] },
	&"iron_jacket": { "name": "Iron Jacket", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Resource/BarIron.png",
		"desc": "Armor up", "mods": [], "pick": { "armor": 2 } },
	&"six_die": { "name": "Six-Sided Die", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Object/Dice 6.png",
		"desc": "Reroll the items in this room", "mods": [], "active": { "effect": "reroll", "charge": 4 } },
	# --- Quality 2 ------------------------------------------------------------
	&"ruby": { "name": "Ruby", "quality": 2, "pools": ["treasure", "boss", "shop"], "icon": I + "Resource/GemRed.png",
		"desc": "Damage up", "mods": [[S.DAMAGE, P, 0.25]] },
	&"emerald": { "name": "Emerald", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Resource/GemGreen.png",
		"desc": "Fire rate and luck up", "mods": [[S.FIRE_RATE, P, 0.2], [S.LUCK, F, 1.0]] },
	&"topaz": { "name": "Topaz", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Resource/GemYellow.png",
		"desc": "Shots bounce off walls", "mods": [[S.BOUNCE, F, 2.0]] },
	&"fire_scroll": { "name": "Fire Scroll", "quality": 2, "pools": ["treasure", "boss"], "icon": I + "Scroll/ScrollFire.png",
		"desc": "Burning shots", "mods": [[S.BURN, F, 0.35]] },
	&"ice_scroll": { "name": "Ice Scroll", "quality": 2, "pools": ["treasure", "boss"], "icon": I + "Scroll/ScrollIce.png",
		"desc": "Freezing shots", "mods": [[S.FREEZE, F, 0.3]] },
	&"thunder_scroll": { "name": "Thunder Scroll", "quality": 2, "pools": ["treasure", "boss"], "icon": I + "Scroll/ScrollThunder.png",
		"desc": "Lightning jumps between enemies", "mods": [[S.CHAIN, F, 2.0]] },
	&"thorn_scroll": { "name": "Thorn Scroll", "quality": 2, "pools": ["treasure"], "icon": I + "Scroll/ScrollPlant.png",
		"desc": "Shots split on hit", "mods": [[S.SPLIT, F, 2.0]] },
	&"stone_scroll": { "name": "Stone Scroll", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Scroll/ScrollRock.png",
		"desc": "Bigger, heavier shots", "mods": [[S.SHOT_SIZE, P, 0.4], [S.KNOCKBACK, P, 0.6], [S.DAMAGE, P, 0.1]] },
	&"shuriken_charm": { "name": "Shuriken Charm", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Projectile/Shuriken.png",
		"desc": "A shuriken guards you", "mods": [[S.ORBITALS, F, 1.0]] },
	&"kunai_belt": { "name": "Kunai Belt", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Projectile/Kunai.png",
		"desc": "Double shot", "mods": [[S.EXTRA_SHOTS, F, 1.0], [S.DAMAGE, P, -0.1]] },
	&"caltrops": { "name": "Caltrops", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Projectile/Caltrop.png",
		"desc": "Rolling leaves spikes behind", "mods": [[S.CALTROPS, F, 1.0]] },
	&"milk": { "name": "Milk", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Potion/MilkPot.png",
		"desc": "Fire rate way up, damage down", "mods": [[S.FIRE_RATE, P, 0.35], [S.DAMAGE, P, -0.1]] },
	&"life_potion": { "name": "Life Potion", "quality": 2, "pools": ["treasure", "boss", "shop"], "icon": I + "Potion/LifePot.png",
		"desc": "HP up, full heal", "mods": [], "pick": { "hearts": 1, "heal": 99 } },
	&"spirit_gourd": { "name": "Spirit Gourd", "quality": 2, "pools": ["treasure", "secret"], "icon": I + "Object/Gourd.png",
		"desc": "A spirit fights beside you", "mods": [[S.FAMILIARS, F, 1.0]] },
	&"pan_flute": { "name": "Pan Flute", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Object/PanFlute.png",
		"desc": "Lull every enemy to sleep", "mods": [], "active": { "effect": "lullaby", "charge": 3 } },
	&"bullet_book": { "name": "Book of Blanks", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Object/Book.png",
		"desc": "Erase every enemy bullet", "mods": [], "active": { "effect": "blank", "charge": 2 } },
	# --- Quality 3 ------------------------------------------------------------
	&"golden_bullets": { "name": "Golden Bullets", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": I + "Resource/BarGold.png",
		"desc": "Damage way up, greed up", "mods": [[S.DAMAGE, P, 0.4], [S.COIN_LUCK, F, 0.1]] },
	&"mithril_rounds": { "name": "Mithril Rounds", "quality": 3, "pools": ["treasure", "boss"], "icon": I + "Resource/BarMithril.png",
		"desc": "Piercing, faster shots", "mods": [[S.PIERCE, F, 2.0], [S.SHOT_SPEED, P, 0.2], [S.DAMAGE, P, 0.1]] },
	&"void_gem": { "name": "Void Gem", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": I + "Resource/GemPurple.png",
		"desc": "Homing shots", "mods": [[S.HOMING, F, 1.0]] },
	&"dynamite_rounds": { "name": "Dynamite Rounds", "quality": 3, "pools": ["treasure", "secret"], "icon": I + "Projectile/Dynamite.png",
		"desc": "Explosive shots", "mods": [[S.EXPLOSIVE, F, 18.0], [S.FIRE_RATE, P, -0.15]] },
	&"bomb_crate": { "name": "Bomb Crate", "quality": 3, "pools": ["treasure", "shop", "secret"], "icon": I + "Projectile/CrateDynamite.png",
		"desc": "+10 bombs, blast immunity", "mods": [[S.BOMB_IMMUNE, F, 1.0]], "pick": { "bombs": 10 } },
	&"mountain_heart": { "name": "Heart of the Mountain", "quality": 3, "pools": ["boss", "secret"], "icon": I + "Potion/Heart.png",
		"desc": "HP up x2", "mods": [], "pick": { "hearts": 2, "heal": 4 } },
	&"silver_chalice": { "name": "Silver Chalice", "quality": 3, "pools": ["treasure", "boss"], "icon": I + "Treasure/SilverCup.png",
		"desc": "Extra shot, damage up", "mods": [[S.EXTRA_SHOTS, F, 1.0], [S.DAMAGE, P, 0.15]] },
	&"medipack": { "name": "Medipack", "quality": 3, "pools": ["shop", "boss"], "icon": I + "Potion/Medipack.png",
		"desc": "Full heal, armor up", "mods": [], "pick": { "heal": 99, "armor": 2 } },
	&"d20": { "name": "D20", "quality": 3, "pools": ["treasure", "secret"], "icon": I + "Object/Dice 20.png",
		"desc": "Reroll every pickup in the room", "mods": [], "active": { "effect": "reroll_pickups", "charge": 3 } },
	&"war_drum": { "name": "War Scroll", "quality": 3, "pools": ["treasure", "boss"], "icon": I + "Scroll/Scroll.png",
		"desc": "Crits more often", "mods": [[S.CRIT_CHANCE, F, 0.15], [S.DAMAGE, P, 0.1]] },
	&"bat_wings": { "name": "Bat Wings", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": A + "bat_wings.png",
		"desc": "Flight", "mods": [[S.FLIGHT, F, 1.0], [S.MOVE_SPEED, P, 0.05]] },
	&"blood_pact": { "name": "Blood Pact", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": A + "blood_pact.png",
		"desc": "Damage up, kills drop hearts", "mods": [[S.DAMAGE, P, 0.35], [S.HEART_DROP, F, 0.04]] },
	# --- More actives (Q key) -------------------------------------------------
	&"rusty_shovel": { "name": "Rusty Shovel", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Tool/Shovel.png",
		"desc": "Dig up something useful", "mods": [], "active": { "effect": "dig", "charge": 3 } },
	&"pickaxe": { "name": "Pickaxe", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Tool/Pickaxe.png",
		"desc": "Smash every rock in the room", "mods": [], "active": { "effect": "smash", "charge": 2 } },
	&"soul_jar": { "name": "Soul Jar", "quality": 2, "pools": ["treasure", "shop", "boss"], "icon": I + "Potion/EmptyPot.png",
		"desc": "Drink a heart back", "mods": [], "active": { "effect": "soul_jar", "charge": 4 } },
	&"holy_water": { "name": "Holy Water", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Potion/WaterPot.png",
		"desc": "Burns and freezes everything near you", "mods": [], "active": { "effect": "holy_water", "charge": 2 } },
	&"reapers_sickle": { "name": "Reaper's Sickle", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": I + "Tool/Sickle.png",
		"desc": "A spinning slash that reaps the close", "mods": [], "active": { "effect": "sickle", "charge": 2 } },
	&"bone_die": { "name": "Bone Die", "quality": 3, "pools": ["treasure", "secret"], "icon": I + "Object/Dice 6.png",
		"desc": "Reroll every item you carry", "mods": [], "active": { "effect": "bone_die", "charge": 6 } },
	&"gunsmith_die": { "name": "Gunsmith's Die", "quality": 2, "pools": ["treasure", "shop", "secret"], "icon": I + "Object/Dice 8.png",
		"desc": "Reroll the gun in your hands", "mods": [], "active": { "effect": "gun_die", "charge": 3 } },
	&"blood_rite": { "name": "Blood Rite", "quality": 3, "pools": ["secret", "boss"], "icon": I + "Scroll/ScrollEmpty.png",
		"desc": "Bleed half a heart to hurt every monster here", "mods": [], "active": { "effect": "blood_rite", "charge": 2 } },
	# --- Co-op only (never rolled in a solo run) ---------------------------------
	&"letter_from_home": { "name": "Letter From Home", "quality": 2, "coop": true, "pools": ["treasure", "shop", "boss"], "icon": I + "Other/Letter2.png",
		"desc": "Someone is waiting for you. Revive partners faster", "mods": [[S.DAMAGE, P, 0.15], [S.MOVE_SPEED, P, 0.1], [S.REVIVE_SPEED, P, 0.5]] },
	&"blood_oath": { "name": "Blood Oath", "quality": 3, "coop": true, "pools": ["treasure", "boss", "secret"], "icon": I + "Other/Stamp.png",
		"desc": "Sworn together. Revived partners get an extra heart", "mods": [[S.DAMAGE, P, 0.2], [S.FIRE_RATE, P, 0.1], [S.REVIVE_HP, F, 2.0]] },
	&"shared_meal": { "name": "Shared Meal", "quality": 1, "coop": true, "pools": ["treasure", "shop"], "icon": I + "Food/Sushi2.png",
		"desc": "Health up, revive partners faster", "mods": [[S.REVIVE_SPEED, P, 0.3]], "pick": { "hearts": 1, "heal": 99 } },
	# --- Quality 4 ------------------------------------------------------------
	&"holy_grail": { "name": "Holy Grail", "quality": 4, "pools": ["boss", "secret"], "icon": I + "Treasure/GoldCup.png",
		"desc": "Flight, everything up", "mods": [[S.FLIGHT, F, 1.0], [S.DAMAGE, P, 0.2], [S.FIRE_RATE, P, 0.15], [S.MOVE_SPEED, P, 0.1]], "pick": { "hearts": 1, "heal": 99 } },
	&"demon_core": { "name": "Demon Core", "quality": 4, "pools": ["treasure", "secret"], "icon": I + "Resource/BarPurple.png",
		"desc": "Triple shot, damage up", "mods": [[S.EXTRA_SHOTS, F, 2.0], [S.DAMAGE, P, 0.3]] },
	&"anvil": { "name": "Anvil", "quality": 4, "pools": ["treasure", "boss"], "icon": I + "Tool/Anvil.png",
		"desc": "Colossal shots", "mods": [[S.DAMAGE, P, 1.0], [S.SHOT_SIZE, P, 0.7], [S.KNOCKBACK, P, 1.0], [S.FIRE_RATE, P, -0.25]] },
	&"tesla_link": { "name": "Tesla Link", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": A + "tesla_link.png",
		"desc": "Your shots are linked by lightning (Tech Zero)", "mods": [[S.LINKS, F, 1.0]] },
	&"storm_hammer": { "name": "Storm Hammer", "quality": 4, "pools": ["boss", "secret"], "icon": I + "Tool/Hammer.png",
		"desc": "Thunder and crits", "mods": [[S.CHAIN, F, 4.0], [S.CRIT_CHANCE, F, 0.2], [S.DAMAGE, P, 0.15]] },
	# === The Arsenal drop: combo items =========================================
	# --- Quality 0 ------------------------------------------------------------
	&"calamari": { "name": "Calamari", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Food/Calamari.png",
		"desc": "Squiggly shots, range up", "mods": [[S.WIGGLE, F, 0.8], [S.RANGE, P, 0.1]] },
	&"long_noodle": { "name": "Long Noodle", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Food/Noodle.png",
		"desc": "Range way up", "mods": [[S.RANGE, P, 0.35]] },
	&"acorn": { "name": "Acorn", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Food/Nut2.png",
		"desc": "Slightly bigger, heavier shots", "mods": [[S.SHOT_SIZE, P, 0.15], [S.KNOCKBACK, P, 0.25]] },
	&"pet_rock": { "name": "Pet Rock", "quality": 0, "pools": ["treasure", "shop", "secret"], "icon": I + "Resource/Rock.png",
		"desc": "It believes in you. Armor up", "mods": [[S.KNOCKBACK, P, 0.2]], "pick": { "armor": 1 } },
	&"shrimp_tempura": { "name": "Shrimp Tempura", "quality": 0, "pools": ["treasure", "shop"], "icon": I + "Food/Shrimp.png",
		"desc": "Crunchy. Fire rate up", "mods": [[S.FIRE_RATE, P, 0.1]], "pick": { "heal": 1 } },
	# --- Quality 1 ------------------------------------------------------------
	&"raw_steak": { "name": "Raw Steak", "quality": 1, "pools": ["treasure", "shop", "boss"], "icon": I + "Food/Beaf.png",
		"desc": "HP up. Rage: damage up for every missing heart", "mods": [[S.RAGE, F, 0.08]], "pick": { "hearts": 1 } },
	&"rotten_meat": { "name": "Rotten Meat", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/Meat.png",
		"desc": "Shots make monsters bleed", "mods": [[S.BLEED, F, 0.3]] },
	&"yakitori": { "name": "Yakitori", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/Yakitori.png",
		"desc": "Skewering shots", "mods": [[S.PIERCE, F, 1.0], [S.DAMAGE, P, 0.05]] },
	&"mushroom_spore": { "name": "Mushroom Spore", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/SeedBig1.png",
		"desc": "Poison shots. Poison spreads on death", "mods": [[S.POISON, F, 0.35]] },
	&"witch_grass": { "name": "Witch Grass", "quality": 1, "pools": ["treasure", "secret"], "icon": I + "Resource/Grass.png",
		"desc": "Poison shots, luck up", "mods": [[S.POISON, F, 0.2], [S.LUCK, F, 1.0]] },
	&"bitter_seed": { "name": "Bitter Seed", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/Seed2.png",
		"desc": "Shots can terrify monsters", "mods": [[S.FEAR, F, 0.12]] },
	&"thorn_seed": { "name": "Thorn Seed", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Food/Seed3.png",
		"desc": "Getting hit fires thorns back. Armor up", "mods": [[S.THORNS, F, 4.0]], "pick": { "armor": 1 } },
	&"loaded_die": { "name": "Loaded Die", "quality": 1, "pools": ["treasure", "shop", "secret"], "icon": I + "Object/Dice 4.png",
		"desc": "Crits hit way harder", "mods": [[S.CRIT_DAMAGE, F, 1.0], [S.CRIT_CHANCE, F, 0.05]] },
	&"ammo_crate": { "name": "Ammo Crate", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Object/CrateEmpty.png",
		"desc": "Reloading fires a ring of stars", "mods": [[S.RELOAD_NOVA, F, 6.0]], "pick": { "ammo": 1 } },
	&"bent_twig": { "name": "Bent Twig", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Resource/Branch.png",
		"desc": "Shots fly back to you", "mods": [[S.BOOMERANG, F, 1.0], [S.RANGE, P, -0.15]] },
	&"watering_can": { "name": "Watering Can", "quality": 1, "pools": ["treasure", "shop"], "icon": I + "Tool/WateringCan.png",
		"desc": "Shots grow as they fly", "mods": [[S.GROWTH, F, 0.3], [S.RANGE, P, 0.1]] },
	&"silver_tongue": { "name": "Silver Tongue", "quality": 1, "pools": ["shop", "treasure"], "icon": I + "Treasure/SilverCoin.png",
		"desc": "Haggle. Shop discount", "mods": [[S.SHOP_DISCOUNT, F, 0.15]], "pick": { "coins": 8 } },
	&"golden_key": { "name": "Golden Key", "quality": 1, "pools": ["treasure", "secret"], "icon": I + "Treasure/GoldKey.png",
		"desc": "+3 keys. Doors sometimes open for free", "mods": [[S.KEY_SAVER, F, 0.2]], "pick": { "keys": 3 } },
	&"war_paint": { "name": "War Paint", "quality": 1, "pools": ["treasure", "shop"], "icon": A + "war_paint.png",
		"desc": "Dodge rolls power up your shots", "mods": [[S.ROLL_POWER, F, 0.5], [S.ROLL_COOLDOWN, P, -0.1]] },
	&"tracer_rounds": { "name": "Tracer Rounds", "quality": 1, "pools": ["treasure", "shop"], "icon": A + "tracer_rounds.png",
		"desc": "Faster shots, crits up", "mods": [[S.SHOT_SPEED, P, 0.25], [S.CRIT_CHANCE, F, 0.06]] },
	# --- Quality 2 ------------------------------------------------------------
	&"growth_seed": { "name": "Growth Seed", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Food/SeedLarge.png",
		"desc": "Shots swell the further they fly", "mods": [[S.GROWTH, F, 0.6]] },
	&"ghost_egg": { "name": "Ghost Egg", "quality": 2, "pools": ["treasure", "secret"], "icon": I + "Food/SeedLargeWhite.png",
		"desc": "Kills release a hungry soul", "mods": [[S.SOUL_SHOTS, F, 1.0]] },
	&"death_warrant": { "name": "Death Warrant", "quality": 2, "pools": ["treasure", "boss"], "icon": I + "Other/Letter3.png",
		"desc": "Monsters on their last legs die outright", "mods": [[S.EXECUTE, F, 0.12]] },
	&"silver_bullet": { "name": "Silver Bullet", "quality": 2, "pools": ["treasure", "shop"], "icon": I + "Resource/BarSilver.png",
		"desc": "Crit chance and crit damage up", "mods": [[S.CRIT_CHANCE, F, 0.1], [S.CRIT_DAMAGE, F, 0.5], [S.DAMAGE, P, 0.05]] },
	&"holy_spring": { "name": "Holy Spring", "quality": 2, "pools": ["treasure", "secret"], "icon": I + "Resource/Water.png",
		"desc": "Spectral shots fly through rocks", "mods": [[S.SPECTRAL, F, 1.0], [S.RANGE, P, 0.1]] },
	&"grave_hoe": { "name": "Grave Hoe", "quality": 2, "pools": ["treasure", "boss"], "icon": I + "Tool/Hoe.png",
		"desc": "The dead explode", "mods": [[S.CORPSE_BLAST, F, 20.0]] },
	&"cursed_coin": { "name": "Cursed Coin", "quality": 2, "pools": ["treasure", "shop", "secret"], "icon": I + "Treasure/Coin2.png",
		"desc": "Damage up for every 10 coins carried", "mods": [[S.GREED_POWER, F, 0.06]], "pick": { "coins": 10 } },
	&"pirates_chest": { "name": "Pirate's Chest", "quality": 2, "pools": ["treasure", "secret"], "icon": I + "Treasure/LittleTreasureChest.png",
		"desc": "Plunder!", "mods": [[S.COIN_LUCK, F, 0.05]], "pick": { "coins": 20, "keys": 2, "bombs": 2 } },
	&"hair_trigger": { "name": "Hair Trigger", "quality": 2, "pools": ["treasure", "shop"], "icon": A + "hair_trigger.png",
		"desc": "Frenzy: every kill speeds up your fire rate", "mods": [[S.FRENZY, F, 0.12]] },
	&"echo_shell": { "name": "Echo Shell", "quality": 2, "pools": ["treasure", "shop"], "icon": A + "echo_shell.png",
		"desc": "Volleys sometimes fire twice", "mods": [[S.ECHO, F, 0.25]] },
	&"final_round": { "name": "Final Round", "quality": 2, "pools": ["treasure", "shop"], "icon": A + "final_round.png",
		"desc": "The last bullet in a magazine hits huge and explodes", "mods": [[S.LAST_SHOT, F, 1.0]] },
	&"shrapnel_vest": { "name": "Shrapnel Vest", "quality": 2, "pools": ["treasure", "shop"], "icon": A + "shrapnel_vest.png",
		"desc": "Kills burst into bone shrapnel. Armor up", "mods": [[S.SHRAPNEL, F, 4.0]], "pick": { "armor": 1 } },
	&"boomerang": { "name": "Boomerang", "quality": 2, "pools": ["treasure", "shop"], "icon": A + "boomerang.png",
		"desc": "Shots come back. Twice", "mods": [[S.BOOMERANG, F, 2.0], [S.DAMAGE, P, 0.05]] },
	&"phantom_rounds": { "name": "Phantom Rounds", "quality": 2, "pools": ["treasure", "secret"], "icon": A + "phantom_rounds.png",
		"desc": "Ghostly seeking shots pass through rocks", "mods": [[S.SPECTRAL, F, 1.0], [S.HOMING, F, 0.4]] },
	&"heart_of_thorns": { "name": "Heart of Thorns", "quality": 2, "pools": ["treasure", "boss"], "icon": A + "heart_of_thorns.png",
		"desc": "HP up. Getting hit fires thorns back", "mods": [[S.THORNS, F, 6.0]], "pick": { "hearts": 1, "heal": 2 } },
	&"blood_bag": { "name": "Blood Bag", "quality": 2, "pools": ["treasure", "shop", "boss"], "icon": A + "blood_bag.png",
		"desc": "Bleeding shots. Heals you", "mods": [[S.BLEED, F, 0.5]], "pick": { "heal": 4 } },
	# --- Quality 3 ------------------------------------------------------------
	&"octopus": { "name": "Octopus", "quality": 3, "pools": ["treasure", "secret"], "icon": I + "Food/Octopus.png",
		"desc": "Shots fire behind you too. Extra shot", "mods": [[S.BACKSHOT, F, 1.0], [S.EXTRA_SHOTS, F, 1.0], [S.DAMAGE, P, -0.1]] },
	&"berserker_mask": { "name": "Berserker Mask", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": A + "berserker_mask.png",
		"desc": "Rage: much more damage the more you're hurt", "mods": [[S.RAGE, F, 0.15], [S.FIRE_RATE, P, 0.1]] },
	&"vampire_fang": { "name": "Vampire Fang", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": A + "vampire_fang.png",
		"desc": "Kills may heal you", "mods": [[S.LIFESTEAL, F, 0.12], [S.DAMAGE, P, 0.1]] },
	&"cluster_fuse": { "name": "Cluster Fuse", "quality": 3, "pools": ["treasure", "secret"], "icon": A + "cluster_fuse.png",
		"desc": "Explosive shots. Every blast throws bomblets", "mods": [[S.CLUSTER, F, 3.0], [S.EXPLOSIVE, F, 10.0]], "pick": { "bombs": 3 } },
	&"plague_eye": { "name": "Plague Eye", "quality": 3, "pools": ["treasure", "secret"], "icon": A + "plague_eye.png",
		"desc": "Strong poison, and it frightens them", "mods": [[S.POISON, F, 0.5], [S.FEAR, F, 0.1]] },
	&"executioners_axe": { "name": "Executioner's Axe", "quality": 3, "pools": ["treasure", "boss"], "icon": I + "Tool/Axe.png",
		"desc": "Executes the weak. Bleeding shots", "mods": [[S.EXECUTE, F, 0.15], [S.BLEED, F, 0.3], [S.DAMAGE, P, 0.1]] },
	&"glass_cannon": { "name": "Glass Cannon", "quality": 3, "pools": ["treasure", "secret"], "icon": A + "glass_cannon.png",
		"desc": "Double damage. You take an extra half heart per hit", "mods": [[S.DAMAGE, P, 1.0], [S.FRAGILE, F, 1.0]] },
	# --- Quality 4 ------------------------------------------------------------
	&"dragon_hoard": { "name": "Dragon's Hoard", "quality": 4, "pools": ["boss", "secret"], "icon": I + "Treasure/BigTreasureChest.png",
		"desc": "Gold is power: big damage per 10 coins carried", "mods": [[S.GREED_POWER, F, 0.1], [S.COIN_LUCK, F, 0.15]], "pick": { "coins": 30 } },
	# --- Arsenal actives ------------------------------------------------------
	&"black_candle": { "name": "Black Candle", "quality": 2, "pools": ["treasure", "shop", "secret"], "icon": A + "black_candle.png",
		"desc": "Terrify every monster in the room", "mods": [], "active": { "effect": "fear_all", "charge": 3 } },
	&"meat_cleaver": { "name": "Meat Cleaver", "quality": 2, "pools": ["treasure", "shop"], "icon": A + "meat_cleaver.png",
		"desc": "Every monster in the room starts bleeding", "mods": [], "active": { "effect": "bleed_all", "charge": 3 } },
	&"plague_flask": { "name": "Plague Flask", "quality": 2, "pools": ["treasure", "shop", "secret"], "icon": A + "plague_flask.png",
		"desc": "Smash it: poisons everything near you", "mods": [], "active": { "effect": "plague", "charge": 2 } },
	&"grenade_belt": { "name": "Grenade Belt", "quality": 3, "pools": ["treasure", "shop"], "icon": A + "grenade_belt.png",
		"desc": "A ring of grenades goes off around you", "mods": [], "active": { "effect": "cluster_bomb", "charge": 3 } },
	&"mirror_shard": { "name": "Mirror Shard", "quality": 3, "pools": ["treasure", "secret"], "icon": A + "mirror_shard.png",
		"desc": "Turn every enemy bullet against them", "mods": [], "active": { "effect": "reflect", "charge": 3 } },
	&"broken_watch": { "name": "Broken Watch", "quality": 3, "pools": ["treasure", "boss", "secret"], "icon": A + "broken_watch.png",
		"desc": "Stop time: monsters and bullets freeze", "mods": [], "active": { "effect": "time_stop", "charge": 4 } },
}


static func get_item(id: StringName) -> Dictionary:
	return ITEMS.get(id, {})


static func is_active(id: StringName) -> bool:
	return ITEMS.get(id, {}).has("active")


## Weighted quality roll for a pool. Deeper floors and luck push it upward.
## Rarer qualities are much less likely: on floor 1 a treasure room gives
## Common 20%, Uncommon 39%, Rare 28%, Epic 11%, Legendary 3%. Deeper
## floors, luck and the RARITY stat (trinkets) push the odds upward.
static func roll_quality(rng: RandomNumberGenerator, pool: String, floor_number: int, luck: float, rarity := 0.0) -> int:
	var weights := [20.0, 38.0, 28.0, 9.0 + floor_number * 1.5, 1.8 + floor_number * 0.8]
	match pool:
		"boss":
			weights = [0.0, 10.0, 40.0, 30.0 + floor_number * 3.0, 8.0 + floor_number * 2.0]
		"secret":
			weights = [0.0, 0.0, 40.0, 40.0, 20.0 + floor_number * 2.0]
		"shop":
			weights = [18.0, 40.0, 30.0, 10.0, 2.0]
	for q in range(3, 5):
		weights[q] += maxf(luck, 0.0) * 2.0
	if rarity > 0.0:
		weights[0] *= 1.0 / (1.0 + rarity)
		weights[2] *= 1.0 + rarity * 0.4
		weights[3] *= 1.0 + rarity * 0.8
		weights[4] *= 1.0 + rarity * 1.2
	var total := 0.0
	for w in weights:
		total += w
	var roll := rng.randf() * total
	for q in weights.size():
		roll -= weights[q]
		if roll <= 0.0:
			return q
	return 1


## Picks an item for `pool`, avoiding `exclude` (owned / already on the floor).
static func roll(rng: RandomNumberGenerator, pool: String, floor_number: int, luck: float, exclude: Array, rarity := 0.0) -> StringName:
	var quality := roll_quality(rng, pool, floor_number, luck, rarity)
	# Walk down (then up) the quality ladder until something is available.
	for offset in [0, -1, 1, -2, 2, -3, 3, -4, 4]:
		var q: int = quality + offset
		if q < 0 or q > 4:
			continue
		var choices: Array[StringName] = []
		for id in ITEMS:
			var item: Dictionary = ITEMS[id]
			if item.quality == q and pool in item.pools and not exclude.has(id) and not (item.get("coop", false) and Run.players.size() < 2):
				choices.append(id)
		if not choices.is_empty():
			choices.sort()
			return choices[rng.randi() % choices.size()]
	return &"lucky_nut"


static func price(id: StringName) -> int:
	var q: int = ITEMS.get(id, {}).get("quality", 1)
	return [8, 12, 15, 22, 30][q]


static var _icons := {}


static func icon(id: StringName) -> Texture2D:
	if not _icons.has(id):
		_icons[id] = load(ITEMS[id].icon) if ITEMS.has(id) else null
	return _icons[id]


## Loads every item and gun icon up front. A texture first loaded inside a
## _draw() call renders as a blank white box, so the HUD / build screens
## must only ever draw icons that were loaded before (called from Run).
static func warm_icons() -> void:
	for id in ITEMS:
		icon(id)
	for id in GunDB.GUNS:
		GunDB.icon(id)
