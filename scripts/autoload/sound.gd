extends Node
## Audio director (autoload "Sound").
##
##   Sound.play(&"enemy_die", global_position)   # positional
##   Sound.play(&"ui_click")                     # non-positional
##   Sound.play_music(&"floor_1")
##
## Every sound id has variants, random pitch, a voice cap and a minimum
## retrigger interval, so a bullet-hell room stays punchy instead of mush.
## World sounds pause with the game; UI sounds never do.
## Weapon foley in assets/audio/sfx is Floor 38's own (made for Slime-Out);
## everything else is from the Ninja Adventure pack (CC0).

const N := "res://assets/audio/ninja/"
const J := "res://assets/audio/jingles/"
const S := "res://assets/audio/sfx/"
const M := "res://assets/audio/music/"

const SOUNDS := {
	&"shot_pistol": { "files": [S + "shot_pistol_0.wav", S + "shot_pistol_1.wav", S + "shot_pistol_2.wav"], "db": -8.0, "jitter": 0.06, "voices": 4 },
	&"shot_revolver": { "files": [S + "shot_revolver_0.wav", S + "shot_revolver_1.wav", S + "shot_revolver_2.wav"], "db": -6.0, "jitter": 0.05, "voices": 3 },
	&"shot_smg": { "files": [S + "shot_smg_0.wav", S + "shot_smg_1.wav", S + "shot_smg_2.wav"], "db": -11.0, "jitter": 0.07, "voices": 4 },
	&"shot_rifle": { "files": [S + "shot_rifle_0.wav", S + "shot_rifle_1.wav", S + "shot_rifle_2.wav"], "db": -8.0, "jitter": 0.05, "voices": 4 },
	&"shot_shotgun": { "files": [S + "shot_rifle_0.wav", S + "shot_rifle_2.wav"], "db": -4.0, "jitter": 0.04, "pitch": 0.7, "voices": 2 },
	&"shot_rocket": { "files": [S + "shot_rocket_0.wav", S + "shot_rocket_1.wav", S + "shot_rocket_2.wav"], "db": -6.0, "jitter": 0.05, "voices": 2 },
	&"shot_magic": { "files": [N + "magic_skill_magic2.wav", N + "magic_skill_magic4.wav"], "db": -14.0, "jitter": 0.1, "pitch": 1.4, "voices": 3, "interval": 0.04 },
	&"shot_bubble": { "files": [N + "elemental_bubble2.wav"], "db": -11.0, "jitter": 0.15, "voices": 3, "interval": 0.04 },
	&"shot_fire": { "files": [N + "elemental_fire3.wav"], "db": -16.0, "jitter": 0.12, "voices": 2, "interval": 0.07 },
	&"shot_zap": { "files": [N + "magic_skill_magic4.wav"], "db": -10.0, "jitter": 0.08, "pitch": 1.7, "voices": 3, "interval": 0.04 },
	&"casing": { "files": [S + "casing_0.wav", S + "casing_1.wav", S + "casing_2.wav"], "db": -20.0, "jitter": 0.12, "voices": 3, "interval": 0.04 },
	&"reload_out": { "files": [S + "reload_out.wav"], "db": -5.0, "jitter": 0.04, "voices": 1 },
	&"reload_in": { "files": [S + "reload_in.wav"], "db": -3.0, "jitter": 0.04, "voices": 1 },
	&"empty_click": { "files": [S + "empty_click.wav"], "db": -8.0, "voices": 1, "interval": 0.15 },
	&"enemy_hit": { "files": [N + "hit_impact_impact4.wav", N + "hit_impact_impact.wav"], "db": -15.0, "jitter": 0.15, "voices": 4, "interval": 0.035 },
	&"enemy_crit": { "files": [N + "hit_impact_hit7.wav"], "db": -10.0, "jitter": 0.08, "voices": 3, "interval": 0.05 },
	&"enemy_die": { "files": [N + "hit_impact_hit3.wav", N + "elemental_water3.wav"], "db": -8.0, "jitter": 0.15, "voices": 4, "interval": 0.03 },
	&"enemy_shoot": { "files": [N + "elemental_water6.wav"], "db": -15.0, "jitter": 0.12, "pitch": 1.2, "voices": 3, "interval": 0.06 },
	&"enemy_fire": { "files": [N + "elemental_fireball2.wav"], "db": -13.0, "jitter": 0.1, "voices": 2, "interval": 0.08 },
	&"enemy_alert": { "files": [N + "alert_alert3.wav"], "db": -13.0, "jitter": 0.05, "voices": 2, "interval": 0.1 },
	&"charge": { "files": [N + "whoosh_slash_whoosh2.wav"], "db": -10.0, "jitter": 0.1, "voices": 2, "interval": 0.08 },
	&"wings": { "files": [N + "wings.wav"], "db": -18.0, "jitter": 0.1, "voices": 1, "interval": 0.5 },
	&"hop": { "files": [N + "bounce.wav"], "db": -16.0, "jitter": 0.15, "voices": 2, "interval": 0.08 },
	&"spawn": { "files": [N + "magic_skill_spirit.wav"], "db": -12.0, "jitter": 0.1, "voices": 2, "interval": 0.05 },
	&"explosion": { "files": [N + "elemental_explosion5.wav", N + "elemental_explosion2.wav"], "db": -3.0, "jitter": 0.08, "voices": 3, "interval": 0.05 },
	&"fuse": { "files": [N + "elemental_fire3.wav"], "db": -10.0, "pitch": 1.4, "voices": 2 },
	&"rock_break": { "files": [N + "hit_impact_impact3.wav"], "db": -6.0, "jitter": 0.1, "pitch": 0.8, "voices": 3, "interval": 0.03 },
	&"chain": { "files": [N + "magic_skill_magic4.wav"], "db": -14.0, "jitter": 0.1, "pitch": 1.3, "voices": 2, "interval": 0.08 },
	&"burn": { "files": [N + "elemental_fire3.wav"], "db": -20.0, "jitter": 0.1, "voices": 1, "interval": 0.4 },
	&"player_hurt": { "files": [N + "hit_impact_hit2.wav"], "db": -3.0, "jitter": 0.05, "voices": 1 },
	&"player_death": { "files": [N + "hit_impact_impact3.wav"], "db": 0.0, "pitch": 0.7, "voices": 1 },
	&"armor_break": { "files": [N + "whoosh_slash_sword2.wav"], "db": -4.0, "pitch": 0.8, "voices": 1 },
	&"footstep": { "files": [N + "elemental_grass.wav", N + "elemental_grass2.wav"], "db": 0.0, "jitter": 0.15, "voices": 2, "interval": 0.1 },
	&"roll": { "files": [N + "whoosh_slash_whoosh.wav"], "db": -7.0, "jitter": 0.08, "voices": 2 },
	&"blank": { "files": [N + "magic_skill_magic2.wav"], "db": -3.0, "pitch": 0.6, "voices": 1 },
	&"coin": { "files": [N + "coin.wav", N + "bonus_coin3.wav"], "db": -10.0, "jitter": 0.05, "voices": 3, "interval": 0.03 },
	&"key": { "files": [N + "gold.wav"], "db": -8.0, "voices": 1 },
	&"bomb_pick": { "files": [N + "bonus_powerup1.wav"], "db": -8.0, "pitch": 0.8, "voices": 1 },
	&"heart": { "files": [N + "magic_skill_heal2.wav"], "db": -5.0, "voices": 1 },
	&"ammo": { "files": [S + "reload_in.wav"], "db": -4.0, "pitch": 1.2, "voices": 1 },
	&"item_pick": { "files": [J + "levelup1.wav"], "bus": &"UI", "db": -5.0, "voices": 1 },
	&"gun_pick": { "files": [N + "bonus_powerup2.wav"], "bus": &"UI", "db": -5.0, "voices": 1 },
	&"synergy": { "files": [J + "levelup2.wav"], "bus": &"UI", "db": -3.0, "voices": 1 },
	&"chest_open": { "files": [N + "bonus_powerup1.wav"], "db": -5.0, "voices": 1 },
	&"buy": { "files": [N + "gold.wav"], "db": -5.0, "pitch": 0.9, "voices": 1 },
	&"door_open": { "files": [N + "whoosh_slash_slash4.wav"], "db": -10.0, "pitch": 0.6, "voices": 2, "interval": 0.1 },
	&"door_close": { "files": [N + "hit_impact_impact3.wav"], "db": -8.0, "pitch": 0.55, "voices": 2, "interval": 0.1 },
	&"unlock": { "files": [N + "gold.wav"], "db": -6.0, "pitch": 0.7, "voices": 1 },
	&"room_clear": { "files": [J + "success2.wav"], "bus": &"UI", "db": -8.0, "voices": 1 },
	&"secret": { "files": [J + "secret1.wav"], "bus": &"UI", "db": -4.0, "voices": 1 },
	&"boss_alert": { "files": [N + "alert_alert5.wav"], "bus": &"UI", "db": -5.0, "voices": 1 },
	&"boss_die": { "files": [N + "elemental_explosion3.wav"], "db": 0.0, "pitch": 0.6, "voices": 1 },
	&"trapdoor": { "files": [N + "jump.wav"], "db": -4.0, "pitch": 0.6, "voices": 1 },
	&"game_over": { "files": [J + "gameover2.wav"], "bus": &"UI", "db": -3.0, "voices": 1 },
	&"victory": { "files": [J + "success1.wav"], "bus": &"UI", "db": -3.0, "voices": 1 },
	&"whisper": { "files": [N + "voice_1.wav", N + "voice_3.wav", N + "voice_5.wav", N + "voice_8.wav"], "bus": &"Ambience", "db": -12.0, "jitter": 0.1, "pitch": 0.45, "voices": 1, "interval": 2.0 },
	&"ui_hover": { "files": [N + "menu_move1.wav"], "bus": &"UI", "db": -15.0, "jitter": 0.04, "voices": 2, "interval": 0.03 },
	&"ui_click": { "files": [N + "menu_accept4.wav"], "bus": &"UI", "db": -9.0, "voices": 2, "interval": 0.05 },
	&"ui_back": { "files": [N + "menu_cancel2.wav"], "bus": &"UI", "db": -9.0, "voices": 1 },
	&"ui_open": { "files": [N + "menu_menu12.wav"], "bus": &"UI", "db": -11.0, "voices": 1, "interval": 0.1 },
}

## Each floor gets moodier music; boss fights share one track until the
## last floor. menu = title screen.
const MUSIC := {
	&"menu": M + "mystical.ogg",
	&"floor_1": M + "dungeon.ogg",
	&"floor_2": M + "curse.ogg",
	&"floor_3": M + "dark_castle.ogg",
	&"floor_4": M + "tension.ogg",
	&"floor_5": M + "dark_forest.ogg",
	&"floor_6": M + "curse.ogg",
	&"floor_7": M + "tension.ogg",
	&"boss": M + "boss.ogg",
	&"boss_final": M + "final_area.ogg",
	&"shop": M + "dark_forest.ogg",
	&"game_over": M + "lament.ogg",
}
const MUSIC_DB := -7.0
const AMBIENCE := [N + "amb_wind.wav", N + "amb_wind2.wav"]

const WORLD_VOICES := 32
const UI_VOICES := 8

var _streams := {}
var _world_pool: Array[AudioStreamPlayer2D] = []
var _ui_pool: Array[AudioStreamPlayer] = []
var _last_played := {}
var _playing := {}  # player -> id
var _music_a := AudioStreamPlayer.new()
var _music_b := AudioStreamPlayer.new()
var _music_id: StringName
var _music_tween: Tween
var _ambience := AudioStreamPlayer.new()
var _ambience_tween: Tween
var _world_root := Node2D.new()
var _drone := AudioStreamPlayer.new()
var _drone_tween: Tween

## Horror sounds synthesised at startup (no files): see _build_generated().
const GENERATED := {
	&"heartbeat": { "db": -2.0, "voices": 1, "interval": 0.3 },
	&"sting": { "db": -6.0, "voices": 1, "interval": 1.0 },
	&"creak": { "db": -14.0, "jitter": 0.2, "voices": 1, "interval": 2.0 },
	# Gore.
	&"squelch": { "db": -6.0, "jitter": 0.12, "voices": 3, "interval": 0.05 },
	&"splat": { "db": -16.0, "jitter": 0.2, "voices": 3, "interval": 0.04 },
	&"bone_crack": { "db": -9.0, "jitter": 0.15, "voices": 2, "interval": 0.06 },
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in SOUNDS:
		var list: Array[AudioStream] = []
		for path in SOUNDS[id].files:
			list.append(load(path))
		_streams[id] = list
	_world_root.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_world_root)
	for i in WORLD_VOICES:
		var player := AudioStreamPlayer2D.new()
		player.bus = &"SFX"
		player.max_distance = 600.0
		player.attenuation = 1.4
		player.panning_strength = 0.6
		_world_root.add_child(player)
		_world_pool.append(player)
	for i in UI_VOICES:
		var ui := AudioStreamPlayer.new()
		ui.bus = &"SFX"
		add_child(ui)
		_ui_pool.append(ui)
	for music in [_music_a, _music_b]:
		music.bus = &"Music"
		music.volume_db = -80.0
		add_child(music)
	_ambience.bus = &"Ambience"
	_ambience.volume_db = -80.0
	add_child(_ambience)
	_build_generated()
	_drone.bus = &"Ambience"
	_drone.volume_db = -80.0
	add_child(_drone)
	get_tree().node_added.connect(_on_node_added)
	get_tree().auto_accept_quit = false


## Quitting goes through here: audio is stopped and the mixer gets a few
## frames to let go of its playbacks, so Godot exits without leak errors.
func quit_game(exit_code := 0) -> void:
	_release_all()
	for i in 3:
		await get_tree().process_frame
	await get_tree().create_timer(0.05, true, false, true).timeout
	get_tree().quit(exit_code)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		quit_game()


func _exit_tree() -> void:
	_release_all()


## Release every stream so nothing is reported as leaked.
func _release_all() -> void:
	for player in [_music_a, _music_b, _ambience, _drone]:
		player.stop()
		player.stream = null
	for player in _world_pool:
		player.stop()
		player.stream = null
	for player in _ui_pool:
		player.stop()
		player.stream = null
	_streams.clear()


## Plays `id`. Pass a world position for positional audio, or leave it out.
func play(id: StringName, at: Variant = null, pitch_scale := 1.0) -> void:
	var def: Dictionary = SOUNDS.get(id, GENERATED.get(id, {}))
	if def.is_empty():
		push_warning("Unknown sound '%s'" % id)
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_played.get(id, -10.0)) < float(def.get("interval", 0.0)):
		return
	if _voices(id) >= int(def.get("voices", 4)):
		return
	_last_played[id] = now
	if not _streams.has(id):
		return  # shutting down
	var list: Array = _streams[id]
	var stream: AudioStream = list[randi() % list.size()]
	var jitter: float = def.get("jitter", 0.0)
	var pitch := float(def.get("pitch", 1.0)) * pitch_scale * randf_range(1.0 - jitter, 1.0 + jitter)
	var bus: StringName = def.get("bus", &"SFX")
	if at is Vector2 and bus == &"SFX":
		var player := _free_world_player()
		player.stream = stream
		player.volume_db = def.get("db", 0.0)
		player.pitch_scale = pitch
		player.global_position = at
		player.play()
		_playing[player] = id
	else:
		var ui := _free_ui_player()
		ui.stream = stream
		ui.bus = bus
		ui.volume_db = def.get("db", 0.0)
		ui.pitch_scale = pitch
		ui.play()
		_playing[ui] = id


func play_music(id: StringName, fade := 1.2) -> void:
	if id == _music_id and (_music_a.playing or _music_b.playing):
		return
	_music_id = id
	var incoming := _music_b if _music_a.playing else _music_a
	var outgoing := _music_a if incoming == _music_b else _music_b
	var stream: AudioStream = load(MUSIC[id])
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	incoming.stream = stream
	incoming.volume_db = -40.0
	incoming.play()
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel()
	_music_tween.tween_property(incoming, "volume_db", MUSIC_DB, fade)
	_music_tween.tween_property(outgoing, "volume_db", -60.0, fade)
	_music_tween.chain().tween_callback(outgoing.stop)


func current_music() -> StringName:
	return _music_id


func stop_music(fade := 1.5) -> void:
	_music_id = &""
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel()
	for music in [_music_a, _music_b]:
		_music_tween.tween_property(music, "volume_db", -60.0, fade)
	_music_tween.chain().tween_callback(func() -> void:
		_music_a.stop()
		_music_b.stop())


## Wind bed under the music; `level` 0 = off, 1 = loud (deeper floors).
func set_ambience(level: float) -> void:
	if level > 0.0 and not _ambience.playing:
		var wav: AudioStreamWAV = load(AMBIENCE[1 if level > 0.6 else 0])
		_ambience.stream = _looping_wav(wav)
		_ambience.play()
	if _ambience_tween:
		_ambience_tween.kill()
	_ambience_tween = create_tween()
	_ambience_tween.tween_property(_ambience, "volume_db", lerpf(-30.0, -6.0, level) if level > 0.0 else -80.0, 2.0)


## Low-pass the music while menus are up.
func set_muffled(on: bool) -> void:
	var bus := AudioServer.get_bus_index(&"Music")
	if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0:
		AudioServer.set_bus_effect_enabled(bus, 0, on)


func _process(_delta: float) -> void:
	set_muffled(get_tree().paused)


func _voices(id: StringName) -> int:
	var count := 0
	for player in _playing.keys():
		if not is_instance_valid(player) or not player.playing:
			_playing.erase(player)
		elif _playing[player] == id:
			count += 1
	return count


func _free_world_player() -> AudioStreamPlayer2D:
	for player in _world_pool:
		if not player.playing:
			return player
	return _world_pool[randi() % _world_pool.size()]


func _free_ui_player() -> AudioStreamPlayer:
	for player in _ui_pool:
		if not player.playing:
			return player
	return _ui_pool[0]


func _looping_wav(source: AudioStreamWAV) -> AudioStreamWAV:
	if source.loop_mode != AudioStreamWAV.LOOP_DISABLED or source.format == AudioStreamWAV.FORMAT_QOA or source.format == AudioStreamWAV.FORMAT_IMA_ADPCM:
		return source
	var wav := source.duplicate() as AudioStreamWAV
	var bytes_per_frame := (2 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 1) * (2 if wav.stereo else 1)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = wav.data.size() / bytes_per_frame
	return wav


## Every button in the game gets hover/click sounds automatically.
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		var button := node as BaseButton
		button.mouse_entered.connect(func() -> void:
			if not button.disabled:
				play(&"ui_hover"))
		button.pressed.connect(func() -> void: play(&"ui_click"))
	elif node is Slider:
		(node as Slider).drag_ended.connect(func(_changed: bool) -> void: play(&"ui_click"))


# --- Synthesised horror audio ------------------------------------------------------

const RATE := 22050


func _build_generated() -> void:
	_streams[&"heartbeat"] = [_heartbeat()]
	_streams[&"sting"] = [_sting()]
	_streams[&"creak"] = [_creak()]
	_streams[&"squelch"] = [_squelch(1), _squelch(2), _squelch(3)]
	_streams[&"splat"] = [_splat(4), _splat(5)]
	_streams[&"bone_crack"] = [_bone_crack(6), _bone_crack(7)]


static func _wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = samples.size()
	return wav


## Lub-dub: two low, fast-decaying thumps.
static func _heartbeat() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.62))
	for beat in [[0.0, 1.0], [0.2, 0.7]]:
		var start := int(beat[0] * RATE)
		for i in int(RATE * 0.16):
			var t := float(i) / RATE
			var env := exp(-t * 30.0) * (1.0 - exp(-t * 400.0))
			var freq := 52.0 + 30.0 * exp(-t * 25.0)
			samples[start + i] += sin(TAU * freq * t) * env * float(beat[1]) * 0.95
	return _wav(samples)


## Jump-scare sting: a dissonant screech over a sub hit.
static func _sting() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 1.3))
	var rng := RandomNumberGenerator.new()
	rng.seed = 13
	for i in samples.size():
		var t := float(i) / RATE
		var env := exp(-t * 2.6) * (1.0 - exp(-t * 200.0))
		var screech := 0.0
		for f in [1180.0, 1243.0, 1667.0, 893.0]:
			screech += (fposmod(t * f * (1.0 + 0.02 * sin(t * 37.0)), 1.0) * 2.0 - 1.0)
		var noise := rng.randf_range(-1.0, 1.0) * exp(-t * 9.0)
		var sub := sin(TAU * 38.0 * t) * exp(-t * 5.0)
		samples[i] = (screech * 0.09 + noise * 0.25 + sub * 0.6) * env
	return _wav(samples)


## A slow wooden creak somewhere in the dark.
static func _creak() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.9))
	var phase := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var freq := 140.0 + 60.0 * sin(t * 4.0) + 20.0 * sin(t * 41.0)
		phase += freq / RATE
		var env := sin(clampf(t / 0.9, 0.0, 1.0) * PI) * 0.5
		samples[i] = (fposmod(phase, 1.0) * 2.0 - 1.0) * env * (0.6 + 0.4 * sin(t * 90.0))
	return _wav(samples)


## Low beating drone under deep floors (two close sub tones + air).
static func _drone_stream() -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	var length := RATE * 4
	samples.resize(length)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var noise := 0.0
	for i in length:
		var t := float(i) / RATE
		noise = lerpf(noise, rng.randf_range(-1.0, 1.0), 0.02)
		samples[i] = sin(TAU * 41.0 * t) * 0.35 + sin(TAU * 41.5 * t) * 0.35 + sin(TAU * 61.5 * t) * 0.12 + noise * 0.25
	return _wav(samples, true)


## 0 = silent, 1 = loud dread drone (deep floors).
func set_drone(level: float) -> void:
	if level > 0.0 and not _drone.playing:
		_drone.stream = _drone_stream()
		_drone.play()
	if _drone_tween:
		_drone_tween.kill()
	_drone_tween = create_tween()
	_drone_tween.tween_property(_drone, "volume_db", lerpf(-34.0, -10.0, level) if level > 0.0 else -80.0, 3.0)


## Detunes the music for deeper floors (1 = normal).
func set_music_pitch(pitch: float) -> void:
	_music_a.pitch_scale = pitch
	_music_b.pitch_scale = pitch


## Wet, heavy squelch: low-passed noise whose filter closes as it falls,
## over a dull body thump.
static func _squelch(seed_value: int) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.38))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var low := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var cutoff := 0.35 * exp(-t * 9.0) + 0.02
		low += (rng.randf_range(-1.0, 1.0) - low) * cutoff
		var gurgle := 1.0 + 0.5 * sin(TAU * (18.0 + seed_value * 3.0) * t)
		var thump := sin(TAU * (70.0 - t * 90.0) * t) * exp(-t * 14.0)
		var env := (1.0 - exp(-t * 400.0)) * exp(-t * 7.0)
		samples[i] = (low * 2.4 * gurgle + thump * 0.7) * env
	return _wav(samples)


## A small wet splat (gore landing).
static func _splat(seed_value: int) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.12))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var low := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.25
		samples[i] = low * 1.8 * exp(-t * 30.0)
	return _wav(samples)


## Two or three dry cracks (bones snapping).
static func _bone_crack(seed_value: int) -> AudioStreamWAV:
	var samples := PackedFloat32Array()
	samples.resize(int(RATE * 0.18))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cracks := [0.0, 0.035 + rng.randf() * 0.02, 0.09 + rng.randf() * 0.03]
	var prev := 0.0
	for i in samples.size():
		var t := float(i) / RATE
		var v := 0.0
		for c in cracks:
			var dt: float = t - c
			if dt >= 0.0:
				v += rng.randf_range(-1.0, 1.0) * exp(-dt * 160.0)
		# High-pass: crisp, not boomy.
		var hp := v - prev
		prev = v
		samples[i] = hp * 0.9
	return _wav(samples)
