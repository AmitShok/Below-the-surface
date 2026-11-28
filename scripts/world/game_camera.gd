class_name GameCamera
extends Camera2D
## Player camera with trauma-based screen shake and a springy recoil kick.
##
## Shake follows smooth simplex noise instead of fresh random offsets each
## frame (which reads as harsh jitter), scales with trauma^2 so small hits
## stay subtle, and is multiplied by the player's shake setting. The kick is
## a slightly under-damped spring, so it eases back with a tiny overshoot.

@export var max_offset := 3.0
@export var max_roll := 0.012
@export var trauma_decay := 1.6
## How fast the noise is sampled - higher feels more violent.
@export var shake_frequency := 22.0
@export var kick_stiffness := 260.0
@export var kick_damping := 22.0
@export var kick_scale := 0.55
@export var max_kick := 4.0

var _trauma := 0.0
var _kick := Vector2.ZERO
var _kick_velocity := Vector2.ZERO
var _time := 0.0
var _noise := FastNoiseLite.new()
var _slide: Tween
var _base_zoom := Vector2.ZERO
var _punch := 0.0
var _punch_velocity := 0.0


func _ready() -> void:
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 1.0
	_noise.seed = randi()
	Events.screen_shake.connect(add_trauma)
	Events.camera_kick.connect(add_kick)
	Events.camera_punch.connect(punch)


func add_trauma(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)


func add_kick(amount: Vector2) -> void:
	_kick = (_kick + amount * kick_scale * float(Settings.value(&"shake_strength"))).limit_length(max_kick)


func _process(delta: float) -> void:
	_time += delta
	_trauma = maxf(0.0, _trauma - trauma_decay * delta)

	var spring := -kick_stiffness * _kick - kick_damping * _kick_velocity
	_kick_velocity += spring * delta
	_kick += _kick_velocity * delta

	var shake := _trauma * _trauma * float(Settings.value(&"shake_strength"))
	var t := _time * shake_frequency
	var wobble := Vector2(_noise.get_noise_2d(t, 0.0), _noise.get_noise_2d(0.0, t + 100.0))
	offset = _kick + wobble * max_offset * shake
	rotation = _noise.get_noise_2d(t + 200.0, t) * max_roll * shake


## Isaac-style: the camera frames one room. Sliding to the next room is a
## short eased glide.
func go_to_room(cell: Vector2i, instant := false) -> void:
	var target := Geo.room_center(cell)
	if _slide:
		_slide.kill()
	if instant:
		position = target
		return
	_slide = create_tween()
	_slide.tween_property(self, "position", target, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Black frame around the framed room so neighbouring rooms (and secret
## rooms!) never peek in at the screen edges. Moves with the camera.
func add_room_mask() -> void:
	var mask := Node2D.new()
	mask.z_index = 40
	mask.z_as_relative = false
	var ink := Color("0d1111")
	var half := Geo.ROOM_SIZE * 0.5
	var far := 2000.0
	for rect in [
		Rect2(-far, -far, far * 2.0, far - half.y),          # top
		Rect2(-far, half.y, far * 2.0, far),                 # bottom
		Rect2(-far, -half.y, far - half.x, half.y * 2.0),    # left
		Rect2(half.x, -half.y, far, half.y * 2.0),           # right
	]:
		var block := ColorRect.new()
		block.color = ink
		block.position = rect.position
		block.size = rect.size
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.material = Fx.unshaded()
		mask.add_child(block)
	add_child(mask)


## Zoom-in punch that springs back (last kill, item pickups).
func punch(amount: float) -> void:
	_punch = maxf(_punch, amount * float(Settings.value(&"shake_strength")))
	_punch_velocity = 0.0


func _physics_process(delta: float) -> void:
	if _base_zoom == Vector2.ZERO:
		_base_zoom = zoom
	var force := -320.0 * _punch - 20.0 * _punch_velocity
	_punch_velocity += force * delta
	_punch += _punch_velocity * delta
	zoom = _base_zoom * (1.0 + _punch)
