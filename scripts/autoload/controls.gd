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


func _ensure(action: StringName) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
