class_name OrbitCamera
extends Camera3D
## Third-person camera that follows the commander around the battlefield.
## Turn it with the right mouse button (drag), Q / E or the right stick; zoom
## with the mouse wheel. pan_to() takes over at the end of a battle. Shakes on
## big hits, and never dips under the sand.

const PITCH_MIN := 0.3
const PITCH_MAX := 1.2
const DISTANCE_MIN := 6.5
const DISTANCE_MAX := 26.0
const TURN_KEYS := 1.9          # radians per second for Q / E
const DRAG_TURN := 0.006        # radians per pixel of right-drag
## Look a little ahead of the commander, so you see what's coming.
const LEAD := 1.6

## The node to follow (the commander). null = stay where pan_to() put it.
var follow: Node3D
## Around the Y axis. 0 = the camera sits on +Z looking toward -Z.
var yaw := 0.0
## Tilt down toward the ground (radians above the horizon).
var pitch := 0.56
var distance := 11.0
## Callable(x, z) -> float: the ground height, to keep the camera above it.
var ground_height: Callable

var _focus := Vector3.ZERO
var _goal := Vector3.ZERO
var _yaw_shown := 0.0
var _pitch_shown := 0.56
var _distance_shown := 11.0
var _shake := 0.0
var _time := 0.0
var _dragging := false
## Background blur that starts just past whatever we're looking at (the web
## renderer can't blur, so it goes without).
var _blur: CameraAttributesPractical


func _ready() -> void:
	fov = 50.0
	near = 0.3
	far = 170.0
	_yaw_shown = yaw
	_pitch_shown = pitch
	_distance_shown = distance
	if not Underwater.lite():
		_blur = CameraAttributesPractical.new()
		_blur.dof_blur_far_enabled = true
		_blur.dof_blur_far_transition = 18.0
		_blur.dof_blur_amount = 0.07
		attributes = _blur
	if follow:
		_goal = _follow_point()
	_focus = _goal
	_apply(Vector3.ZERO)


## Which way the camera looks along the ground (unit length).
func flat_forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))


## Stop following and glide over to look at `point`.
func pan_to(point: Vector3) -> void:
	follow = null
	_goal = point + Vector3(0, 1.0, 0)
	distance = maxf(distance, 15.0)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)


func _follow_point() -> Vector3:
	return follow.global_position + Vector3(0, 0.9, 0) + flat_forward() * LEAD


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			distance = maxf(distance * 0.9, DISTANCE_MIN)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			distance = minf(distance * 1.1, DISTANCE_MAX)
	elif event is InputEventMouseMotion and _dragging:
		var rel := (event as InputEventMouseMotion).relative
		yaw -= rel.x * DRAG_TURN
		pitch = clampf(pitch + rel.y * DRAG_TURN * 0.6, PITCH_MIN, PITCH_MAX)
	elif event is InputEventMagnifyGesture:
		distance = clampf(distance / (event as InputEventMagnifyGesture).factor, DISTANCE_MIN, DISTANCE_MAX)


func _process(delta: float) -> void:
	# Ignore the battle speed-up: the camera should always feel the same.
	var dt := delta / maxf(Engine.time_scale, 0.01)
	_time += dt
	# (The release can land on a HUD button and never reach us.)
	_dragging = _dragging and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
	if not _typing():
		var turn := 0.0
		if Input.is_physical_key_pressed(KEY_Q):
			turn += 1.0
		if Input.is_physical_key_pressed(KEY_E):
			turn -= 1.0
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
		if absf(stick.x) > 0.2:
			turn -= stick.x * 1.2
		if absf(stick.y) > 0.2:
			pitch = clampf(pitch + stick.y * dt * 1.2, PITCH_MIN, PITCH_MAX)
		yaw += turn * TURN_KEYS * dt
	if follow and is_instance_valid(follow):
		_goal = _follow_point()
	_focus = _focus.lerp(_goal, 1.0 - exp(-7.0 * dt))
	var smooth := 1.0 - exp(-12.0 * dt)
	_yaw_shown = lerp_angle(_yaw_shown, yaw, smooth)
	_pitch_shown = lerpf(_pitch_shown, pitch, smooth)
	_distance_shown = lerpf(_distance_shown, distance, 1.0 - exp(-8.0 * dt))
	_shake = maxf(_shake - dt * 1.6, 0.0)
	var off := Vector3(sin(_time * 53.0), cos(_time * 41.0), sin(_time * 47.0)) * _shake * 0.3
	_apply(off)


func _typing() -> bool:
	return get_viewport().gui_get_focus_owner() is LineEdit


func _apply(off: Vector3) -> void:
	var back := Vector3(sin(_yaw_shown) * cos(_pitch_shown), sin(_pitch_shown), cos(_yaw_shown) * cos(_pitch_shown))
	var pos := _focus + back * _distance_shown
	if ground_height.is_valid():
		pos.y = maxf(pos.y, float(ground_height.call(pos.x, pos.z)) + 0.9)
	global_position = pos + off
	look_at(_focus + off * 0.5, Vector3.UP)
	if _blur:
		_blur.dof_blur_far_distance = _distance_shown + 14.0
