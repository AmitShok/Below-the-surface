class_name PlayerInput
extends RefCounted
## One player's controls. device -1 = keyboard + mouse (aims at the mouse),
## device 0.. = a gamepad (left stick moves, right stick aims, RT shoots,
## LT/B rolls, X bomb, Y active, RB/LB swap guns, A reload).
## Gameplay only talks to this, so couch co-op is "add another PlayerInput".

const STICK_DEADZONE := 0.25
const AIM_DEADZONE := 0.35

var device := -1
## Last aim direction (gamepads keep aiming where the stick last pointed).
var _aim := Vector2.RIGHT
var _pad_prev := {}

## Couch co-op: false once another player owns gamepad 0.
static var keyboard_uses_pad0 := true


static func _pad0() -> bool:
	return keyboard_uses_pad0 and Input.get_connected_joypads().size() > 0


func _init(device_id := -1) -> void:
	device = device_id


func is_keyboard() -> bool:
	return device < 0


func move() -> Vector2:
	if is_keyboard():
		var v := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
		# Gamepad 0 also drives player 1 when nobody else uses it.
		if v == Vector2.ZERO and _pad0():
			v = _stick(0, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, STICK_DEADZONE)
		return v.limit_length(1.0)
	return _stick(device, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, STICK_DEADZONE)


## Aim direction from `origin` (world). Keyboard: towards the mouse.
func aim(origin: Vector2, mouse_world: Vector2) -> Vector2:
	if is_keyboard():
		var pad := Vector2.ZERO
		if _pad0():
			pad = _stick(0, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, AIM_DEADZONE)
		if pad != Vector2.ZERO:
			_aim = pad.normalized()
			return _aim
		var to_mouse := mouse_world - origin
		if to_mouse.length() > 1.0:
			_aim = to_mouse.normalized()
		return _aim
	var stick := _stick(device, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, AIM_DEADZONE)
	if stick != Vector2.ZERO:
		_aim = stick.normalized()
	elif move() != Vector2.ZERO:
		_aim = move().normalized()
	return _aim


func shooting() -> bool:
	if is_keyboard():
		return Input.is_action_pressed(&"shoot") or (_pad0() and _trigger(0, JOY_AXIS_TRIGGER_RIGHT))
	return _trigger(device, JOY_AXIS_TRIGGER_RIGHT)


func roll_pressed() -> bool:
	if is_keyboard():
		return Input.is_action_just_pressed(&"roll") or _pad0() and _pad_just(0, &"roll", _trigger(0, JOY_AXIS_TRIGGER_LEFT) or Input.is_joy_button_pressed(0, Controls.pad(&"roll")))
	return _pad_just(device, &"roll", _trigger(device, JOY_AXIS_TRIGGER_LEFT) or Input.is_joy_button_pressed(device, Controls.pad(&"roll")))


func bomb_pressed() -> bool:
	if is_keyboard():
		return Input.is_action_just_pressed(&"bomb") or _pad0() and _pad_just(0, &"bomb", Input.is_joy_button_pressed(0, Controls.pad(&"bomb")))
	return _pad_just(device, &"bomb", Input.is_joy_button_pressed(device, Controls.pad(&"bomb")))


func active_pressed() -> bool:
	if is_keyboard():
		return Input.is_action_just_pressed(&"active_item") or _pad0() and _pad_just(0, &"active", Input.is_joy_button_pressed(0, Controls.pad(&"active")))
	return _pad_just(device, &"active", Input.is_joy_button_pressed(device, Controls.pad(&"active")))


func reload_pressed() -> bool:
	if is_keyboard():
		return Input.is_action_just_pressed(&"reload") or _pad0() and _pad_just(0, &"reload", Input.is_joy_button_pressed(0, Controls.pad(&"reload")))
	return _pad_just(device, &"reload", Input.is_joy_button_pressed(device, Controls.pad(&"reload")))


## -1 / 0 / +1 gun cycling.
func gun_cycle() -> int:
	if is_keyboard():
		if Input.is_action_just_pressed(&"swap_gun") or Input.is_action_just_pressed(&"gun_next"):
			return 1
		if Input.is_action_just_pressed(&"gun_prev"):
			return -1
		for i in 9:
			if Input.is_physical_key_pressed(KEY_1 + i) and not _pad_prev.get("key%d" % i, false):
				_pad_prev["key%d" % i] = true
				return 100 + i   # direct slot select
			elif not Input.is_physical_key_pressed(KEY_1 + i):
				_pad_prev["key%d" % i] = false
		if _pad0() and _pad_just(0, &"next", Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)):
			return 1
		if _pad0() and _pad_just(0, &"prev", Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)):
			return -1
		return 0
	if _pad_just(device, &"next", Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER)):
		return 1
	if _pad_just(device, &"prev", Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER)):
		return -1
	return 0


func _stick(pad: int, axis_x: JoyAxis, axis_y: JoyAxis, deadzone: float) -> Vector2:
	var v := Vector2(Input.get_joy_axis(pad, axis_x), Input.get_joy_axis(pad, axis_y))
	return v if v.length() > deadzone else Vector2.ZERO


func _trigger(pad: int, axis: JoyAxis) -> bool:
	return Input.get_joy_axis(pad, axis) > 0.5


## Edge detection for gamepad buttons (Input has no per-device just_pressed).
func _pad_just(pad: int, key: StringName, down: bool) -> bool:
	var id := "%d:%s" % [pad, key]
	var was: bool = _pad_prev.get(id, false)
	_pad_prev[id] = down
	return down and not was


## Ping: G or middle mouse; on a pad, d-pad up or a right-stick click.
func ping_pressed() -> bool:
	if is_keyboard():
		return Input.is_action_just_pressed(&"ping") or _pad0() and _pad_just(0, &"ping", Input.is_joy_button_pressed(0, Controls.pad(&"ping")) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_STICK))
	return _pad_just(device, &"ping", Input.is_joy_button_pressed(device, Controls.pad(&"ping")) or Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_STICK))
