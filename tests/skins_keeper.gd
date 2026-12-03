extends Node
## Skins test (headless):
##   godot --headless --path . res://tests/skins_test.tscn
## Hero skins and starter-gun finishes: every one recolours its art, they
## unlock from the right counters, the Profile keeps the choice, it rides
## along in the run (saves and online entries) and shows up in game.

var _fails := 0


func _check(ok: bool, what: String) -> void:
	print("[skins] %s: %s" % ["ok" if ok else "FAIL", what])
	if not ok:
		_fails += 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	# --- Every skin and finish really changes the art ------------------------
	var total := 0
	var all_change := true
	for hero in CharacterDB.ORDER:
		var def := CharacterDB.get_character(hero)
		var sheet: Texture2D = load(def.sheet)
		var base := sheet.get_image()
		var skins := SkinDB.skins(hero)
		_check(skins.size() == 4, "%s has Classic + 3 skins" % hero)
		for entry in skins:
			if entry.id == SkinDB.CLASSIC:
				continue
			total += 1
			var image := SkinDB.hero_texture(sheet, hero, entry.id).get_image()
			var changed := _diff(base, image)
			all_change = all_change and changed > 40
			if changed <= 40:
				print("  %s/%s changes only %d pixels" % [hero, entry.id, changed])
			# The roll and the portrait wear it too.
			var roll: Texture2D = load("res://assets/art/heroes/%s_roll.png" % hero)
			all_change = all_change and _diff(roll.get_image(), SkinDB.hero_texture(roll, hero, entry.id).get_image()) > 0
	_check(all_change, "all %d hero skins recolour the sheet and the roll" % total)
	var finishes_change := true
	for entry in SkinDB.FINISHES:
		for gun in [&"kunai_pistol", &"six_shooter", &"hunter_crossbow", &"spark_wand"]:
			var changed := _diff(GunDB.icon(gun).get_image(), SkinDB.gun_texture(gun, entry.id).get_image())
			finishes_change = finishes_change and changed > 4
	_check(finishes_change, "all %d gun finishes recolour every starter gun" % SkinDB.FINISHES.size())
	var outline_kept := true
	var plain := GunDB.icon(&"kunai_pistol").get_image()
	var gold := SkinDB.gun_texture(&"kunai_pistol", &"gold").get_image()
	for y in plain.get_height():
		for x in plain.get_width():
			if SkinDB._is_outline(plain.get_pixel(x, y)) and plain.get_pixel(x, y).a > 0.0:
				outline_kept = outline_kept and gold.get_pixel(x, y).is_equal_approx(plain.get_pixel(x, y))
	_check(outline_kept, "finishes keep the black outline")

	# --- Unlocks and the Profile ----------------------------------------------
	_check(Profile.skin_of(&"ninja") == SkinDB.CLASSIC, "a fresh profile wears Classic")
	Profile.set_skin(&"ninja", &"crimson")
	_check(Profile.skin_of(&"ninja") == SkinDB.CLASSIC, "a locked skin can't be worn")
	for i in 150:
		Profile.add("kills_ninja")
	_check(SkinDB.is_unlocked(SkinDB.skin(&"ninja", &"crimson")), "150 kills as Kaze unlock Crimson Shinobi")
	_check(Profile.done.has("skin:ninja:crimson"), "and it's announced once")
	_check(Profile.skin_of(&"ninja") == &"crimson", "the saved choice now applies")
	Profile.add("wins", 3)
	Profile.set_finish(&"ninja", &"gold")
	_check(Profile.finish_of(&"ninja") == &"gold", "3 wins unlock the Solid Gold finish")

	# --- It travels with the player --------------------------------------------
	var state := PlayerState.create(&"ninja", 0, -1)
	_check(state.skin == &"crimson" and state.finish == &"gold", "a new player wears the Profile's look")
	var back := PlayerState.from_dict(state.to_dict())
	_check(back.skin == &"crimson" and back.finish == &"gold", "the look survives a save")
	Run.start_new([{ "character": "samurai", "device": -1, "peer": 1, "name": "", "skin": "ghost", "finish": "jade" }], 99)
	_check(Run.players[0].skin == &"ghost" and Run.players[0].finish == &"jade", "an online partner's entry brings their own look")
	_check(Run.entries()[0].get("skin") == "ghost", "run-it-back keeps the look")

	# --- In game -----------------------------------------------------------------
	Run.start_new([{ "character": "ninja", "device": -1 }], 4321)
	get_tree().change_scene_to_file("res://scenes/game.tscn")
	await _frames(30)
	var game := get_tree().current_scene
	var player: Player = (game.get(&"players") as Array)[0]
	var frames: Array = player.get(&"_frames")
	var atlas := (frames[0][0] as AtlasTexture).atlas
	_check(atlas.resource_path != CharacterDB.get_character(&"ninja").sheet, "the hero in game wears the skin")
	var gun_sprite: Sprite2D = player.gun.get(&"_sprite")
	_check(gun_sprite.texture == SkinDB.gun_texture(&"kunai_pistol", &"gold"), "the starter gun wears its finish")
	player.state.add_gun(&"harpoon")
	await _frames(3)
	_check(gun_sprite.texture == GunDB.icon(&"harpoon"), "found guns keep their own look")

	# --- Hero card -------------------------------------------------------------------
	var card := HeroCard.new()
	add_child(card)
	card.set_joined(true, -1)
	card.set_hero(0)
	_check(card.skin_id == &"crimson", "the select card shows your skin")
	card.cycle_skin(1)
	_check(card.skin_id == &"jade" and card.look_locked(), "browsing onto a locked skin previews it")
	card.set_ready(true)
	_check(not card.is_ready, "and you can't ready up in it")
	_check(Profile.skin_of(&"ninja") == &"crimson", "a locked preview isn't saved")
	card.cycle_skin(-1)
	card.set_ready(true)
	_check(card.is_ready, "an earned skin readies fine")
	card.queue_free()

	print("SKINS RESULT: %s (%d failures)" % ["PASS" if _fails == 0 else "FAIL", _fails])
	Sound.quit_game(1 if _fails > 0 else 0)


func _diff(a: Image, b: Image) -> int:
	if a == null or b == null:
		return -1
	a = a.duplicate()
	b = b.duplicate()
	a.convert(Image.FORMAT_RGBA8)
	b.convert(Image.FORMAT_RGBA8)
	var n := 0
	for y in a.get_height():
		for x in a.get_width():
			if not a.get_pixel(x, y).is_equal_approx(b.get_pixel(x, y)):
				n += 1
	return n


func _frames(count: int) -> void:
	for i in count:
		await get_tree().physics_frame
