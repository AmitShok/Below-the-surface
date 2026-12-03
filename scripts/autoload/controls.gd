extends Node
## Registers every input action at startup (autoload "Controls").
##
## Gameplay never reads `Input` directly: each player owns a PlayerInput
## bound to a device (-1 = keyboard + mouse, 0..n = gamepad), so couch co-op
## only needs more PlayerInputs. The actions below are the keyboard/mouse
## bindings; gamepads are read per device in PlayerInput.

const KEYS := {
	&"move_left": [KEY_A, KEY_LEFT],
	&"move_right": [KEY_D, KEY_RIGHT],
	&"move_up": [KEY_W, KEY_UP],
	&"move_down": [KEY_S, KEY_DOWN],
	&"roll": [KEY_SPACE, KEY_SHIFT],
	&"bomb": [KEY_E],
	&"active_item": [KEY_Q],
	&"reload": [KEY_R],
	&"swap_gun": [KEY_TAB],
	&"map": [KEY_M],
	&"build": [KEY_I],
	&"ping": [KEY_G],
	&"pause": [KEY_ESCAPE, KEY_P],
}
const MOUSE := {
	&"shoot": [MOUSE_BUTTON_LEFT],
	&"roll": [MOUSE_BUTTON_RIGHT],
	&"gun_next": [MOUSE_BUTTON_WHEEL_DOWN],
	&"gun_prev": [MOUSE_BUTTON_WHEEL_UP],
	&"ping": [MOUSE_BUTTON_MIDDLE],
}
## Menu navigation from any gamepad (Godot's default ui_accept / ui_cancel
## have no gamepad buttons, so A confirms and B goes back here).
const PAD_BUTTONS := {
	&"pause": [JOY_BUTTON_START],
	&"ui_accept": [JOY_BUTTON_A],
	&"ui_cancel": [JOY_BUTTON_B],
}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for action in KEYS:
		_ensure(action)
		for key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
	for action in MOUSE:
		_ensure(action)
		for button in MOUSE[action]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
	for action in PAD_BUTTONS:
		_ensure(action)
		for button in PAD_BUTTONS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			event.device = -1
			InputMap.action_add_event(action, event)
	apply_keys()
	Fx.link(self, Settings.changed, func(key: StringName) -> void:
		if String(key).begins_with("key_"):
			apply_keys())


## Keys that always work as well as the chosen one (arrows, Shift).
const SECONDARY := {
	&"move_up": KEY_UP, &"move_down": KEY_DOWN, &"move_left": KEY_LEFT, &"move_right": KEY_RIGHT,
	&"roll": KEY_SHIFT,
}
const PAD_NAMES := {
	JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
	JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_BACK: "BACK", JOY_BUTTON_START: "START",
	JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3", JOY_BUTTON_DPAD_UP: "UP", JOY_BUTTON_DPAD_DOWN: "DOWN",
	JOY_BUTTON_DPAD_LEFT: "LEFT", JOY_BUTTON_DPAD_RIGHT: "RIGHT", JOY_BUTTON_GUIDE: "HOME",
}


## The player's keyboard bindings (Settings "key_<action>") replace each
## action's keys; SECONDARY keys stay as extras.
func apply_keys() -> void:
	for action in KEYS:
		var setting := StringName("key_" + String(action))
		if Settings.value(setting) == null:
			continue
		for event in InputMap.action_get_events(action):
			if event is InputEventKey:
				InputMap.action_erase_event(action, event)
		var keys := [int(Settings.value(setting))]
		if SECONDARY.has(action) and SECONDARY[action] != keys[0]:
			keys.append(SECONDARY[action])
		for key in keys:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)


## Gamepad button bound to `name` (roll, bomb, active, reload, ping, build).
static func pad(name: StringName) -> int:
	return int(Settings.value(StringName("pad_" + String(name))))


## "SPACE", "Q", "B", "LB" ... for a binding setting.
static func binding_name(setting: StringName) -> String:
	var value := int(Settings.value(setting))
	if String(setting).begins_with("pad_"):
		return PAD_NAMES.get(value, "BUTTON %d" % value)
	return OS.get_keycode_string(value).to_upper()


func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)


# --- Which device is in use (for on-screen prompts) ----------------------------------

signal device_changed(using_pad: bool)

## True after a gamepad was used last, false after keyboard / mouse.
var using_pad := false


func _input(event: InputEvent) -> void:
	var pad := using_pad
	if event is InputEventJoypadButton and event.pressed:
		pad = true
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.5:
		pad = true
	elif event is InputEventKey and event.pressed:
		pad = false
	elif event is InputEventMouseButton and event.pressed:
		pad = false
	elif event is InputEventMouseMotion and event.relative.length() > 6.0:
		pad = false
	if pad != using_pad:
		using_pad = pad
		device_changed.emit(pad)


## The three help lines for the first room, for the device in use.
func help_lines() -> PackedStringArray:
	var n := func(setting: String) -> String: return binding_name(StringName(setting))
	if using_pad:
		return PackedStringArray([
			"L-STICK MOVE   R-STICK AIM   RT SHOOT",
			"%s/LT ROLL    %s BOMB    %s ITEM" % [n.call("pad_roll"), n.call("pad_bomb"), n.call("pad_active")],
			"%s RELOAD    LB/RB SWAP    %s PING" % [n.call("pad_reload"), n.call("pad_ping")],
		])
	var move := PackedStringArray([n.call("key_move_up"), n.call("key_move_left"), n.call("key_move_down"), n.call("key_move_right")])
	var all_single := true
	for key in move:
		all_single = all_single and key.length() == 1
	return PackedStringArray([
		"%s MOVE    MOUSE AIM + SHOOT" % ("".join(move) if all_single else "/".join(move)),
		"%s ROLL    %s BOMB    %s ITEM" % [n.call("key_roll"), n.call("key_bomb"), n.call("key_active_item")],
		"%s RELOAD    %s SWAP GUN    %s MAP" % [n.call("key_reload"), n.call("key_swap_gun"), n.call("key_map")],
	])
