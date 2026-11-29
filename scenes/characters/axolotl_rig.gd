class_name AxolotlRig
extends Node3D
## Procedural animation for the axolotl model (axolotl_model.tscn, made by
## tools/build_axolotl.gd). Whoever owns the model (the hero, a lane unit...)
## sets a few properties and calls actions; the rig blends everything:
##
##   move_amount, target_yaw, aiming + aim_target, seated, guarding, pushing
##   swing(), throw_toward(), spit(), kick(), hurt(), cheer(), happy()
##   hold() / hold_left() / wear() / wear_back() for gear, set_morph() for colour morphs

## Melee swing connects (deal damage now).
signal struck
## A throw lets go (spawn the projectile at hand_position now).
signal released(hand_position: Vector3)

const ARM_REST := -0.12          # arms hang a little forward
const ARM_SPLAY := 0.2
## Gun arm points a little below level so the gun sits under the chin; the
## WeaponSocket (see tools/build_axolotl.gd) tilts the gun back up to level.
const GUN_ARM_DROP := 0.35
const GUN_ARM_PITCH := -PI / 2.0 + GUN_ARM_DROP
const WALK_CYCLES_PER_SEC := 2.4
# Arm angles (rotation.x): 0 = down, -PI/2 = forward, PI = up. Values above PI
# keep rotating the same way so swings go over the top.
const THROW_WINDUP := 0.18
const THROW_RELEASE := 0.3
const THROW_END := 0.6
const THROW_BACK := 2.5
const THROW_LET_GO := 4.0
const SWING_WINDUP := 0.13
const SWING_HIT := 0.22
const SWING_END := 0.5
const SWING_TOP := 2.7
const SWING_LOW := 5.15
const HOP_TIME := 0.5
const CHEER_TIME := 1.1
const SPIT_TIME := 0.42
const SPIT_RELEASE := 0.2

## Colour morphs. "leucistic" is the model's own pink.
const MORPHS := {
	"wild": {"skin": Color("a7a56f"), "belly": Color("dcd6a8"), "fin": Color("cbc794"),
		"gill": Color("c88fb1"), "outline": Color("5a5a34"), "gill_outline": Color("6e4060"),
		"shade": Color(0.62, 0.6, 0.68)},
	"golden": {"skin": Color("ffd66e"), "belly": Color("fff1bd"), "fin": Color("ffe8a6"),
		"gill": Color("ff9f7a"), "outline": Color("b0762a"), "gill_outline": Color("b04a30"),
		"shade": Color(0.86, 0.62, 0.55)},
	"cyber": {"skin": Color("8fdcff"), "belly": Color("e8fbff"), "fin": Color("c6f1ff"),
		"gill": Color("c39bff"), "outline": Color("3a5aa0"), "gill_outline": Color("6a3fc0"),
		"shade": Color(0.55, 0.62, 0.92)},
	"copper": {"skin": Color("e8a878"), "belly": Color("fbe2c4"), "fin": Color("f4c8a0"),
		"gill": Color("e8705e"), "outline": Color("8a4a2a"), "gill_outline": Color("9a3a2a"),
		"shade": Color(0.8, 0.6, 0.62)},
	"melanoid": {"skin": Color("5a5276"), "belly": Color("7a7296"), "fin": Color("6a6288"),
		"gill": Color("8a6aa8"), "outline": Color("221c36"), "gill_outline": Color("2e1f46"),
		"shade": Color(0.6, 0.58, 0.8)},
	"lavender": {"skin": Color("d8c4ff"), "belly": Color("f4ecff"), "fin": Color("e8dcff"),
		"gill": Color("ff8fd0"), "outline": Color("6a4aa0"), "gill_outline": Color("a03a80"),
		"shade": Color(0.72, 0.62, 0.9)},
	# Glowing green "GFP" axolotls are real (fluorescent lab morphs)!
	"gfp": {"skin": Color("c8ffd8"), "belly": Color("f0fff4"), "fin": Color("a8ffd0"),
		"gill": Color("5fffa8"), "outline": Color("2f9f70"), "gill_outline": Color("1f8f5a"),
		"shade": Color(0.6, 0.85, 0.8)},
	# Dark ninja with holographic cyan gills.
	"holo": {"skin": Color("3e3a66"), "belly": Color("5a5688"), "fin": Color("4e4a7a"),
		"gill": Color("6ff8ff"), "outline": Color("15122e"), "gill_outline": Color("1f8fa0"),
		"shade": Color(0.6, 0.62, 0.9)},
}
const MORPH_SLOTS := {
	"axolotl_skin": "skin", "axolotl_cheeks": "skin", "axolotl_belly": "belly",
	"axolotl_fin": "fin", "axolotl_gills": "gill",
}
static var _morph_cache := {}

## 0..1, how much it is walking (drives the waddle).
var move_amount := 0.0
## Yaw the model turns toward (0 = facing +Z).
var target_yaw := 0.0
var turn_speed := 14.0
## Point the right (gun) arm at aim_target.
var aiming := false
var aim_target := Vector3.ZERO
## Sitting on a mount: legs stick out in front, no stepping.
var seated := false
## Hold the left arm up in front (for a shield).
var guarding := false
## Both arms out in front (pushing the clam cart).
var pushing := false

@onready var hips: Node3D = $Hips
@onready var torso: Node3D = $Hips/Torso
@onready var tail: Node3D = $Hips/Tail
@onready var leg_l: Node3D = $Hips/LegL
@onready var leg_r: Node3D = $Hips/LegR
@onready var arm_l: Node3D = $Hips/ArmL
@onready var arm_r: Node3D = $Hips/ArmR
@onready var hand_l: Node3D = $Hips/ArmL/Hand
@onready var held_grenade: Node3D = $Hips/ArmL/Hand/HeldGrenade
@onready var weapon_socket: Node3D = $Hips/ArmR/Hand/WeaponSocket
@onready var head: Node3D = $Hips/Head
@onready var hat_socket: Node3D = $Hips/Head/HatSocket
@onready var smile: Node3D = $Hips/Head/Mouth/Smile
@onready var mouth_open: Node3D = $Hips/Head/Mouth/Open

var _eye_balls: Array[Node3D] = []
var _eye_happy: Array[Node3D] = []
var _eye_wince: Array[Node3D] = []
var _gills: Array[Node3D] = []
var _gill_rest: Array[Basis] = []
var _flashables: Array[GeometryInstance3D] = []
var _hips_rest: Vector3
var _head_rest: Vector3
var _leg_l_rest: Vector3
var _leg_r_rest: Vector3
var _arm_r_rest_pos: Vector3
var _rng := RandomNumberGenerator.new()

var _time := 0.0
var _walk_phase := 0.0
var _move_blend := 0.0
var _yaw := 0.0
var _base_y := 0.0
var _arm_r_rot := Vector3(ARM_REST, 0.0, -ARM_SPLAY)
var _arm_l_rot := Vector3(ARM_REST, 0.0, ARM_SPLAY)
var _recoil := 0.0
var _gill_flick := 0.0
var _lean := 0.0
var _twist := 0.0
var _blink_timer := 2.0
var _blink_left := 0.0
var _happy_time := 0.0
var _hurt_time := 0.0
var _hop_time := 0.0
var _cheer_time := 0.0
var _flash_on := false
var _throw_time := -1.0
var _throw_released := false
var _throw_target := Vector3.ZERO
var _throw_start := ARM_REST
var _swing_time := -1.0
var _swing_hit := false
var _swing_start := ARM_REST
var _spit_time := -1.0
var _spit_released := false


func _ready() -> void:
	_rng.randomize()
	_blink_timer = _rng.randf_range(0.5, 3.0)
	_time = _rng.randf() * 10.0
	_hips_rest = hips.position
	_head_rest = head.position
	_leg_l_rest = leg_l.position
	_leg_r_rest = leg_r.position
	_arm_r_rest_pos = arm_r.position
	for eye_name in ["EyeL", "EyeR"]:
		var eye := head.get_node(eye_name)
		_eye_balls.append(eye.get_node("Ball"))
		_eye_happy.append(eye.get_node("Happy"))
		_eye_wince.append(eye.get_node("Wince"))
	for gill in head.get_node("Gills").get_children():
		_gills.append(gill)
		_gill_rest.append(gill.basis)
	_collect_flashables(self)
	_base_y = position.y
	held_grenade.visible = false
	_yaw = rotation.y
	target_yaw = _yaw


func _process(delta: float) -> void:
	_animate(delta)


# --- Actions -------------------------------------------------------------------

func is_busy() -> bool:
	return is_throwing() or is_swinging() or is_spitting()


func is_spitting() -> bool:
	return _spit_time >= 0.0


## Rear back and spit a bubble. Emits `released` (from the mouth) mid-way.
func spit() -> void:
	if is_spitting():
		return
	_spit_time = 0.0
	_spit_released = false
	_gill_flick = maxf(_gill_flick, 0.7)


## World position just in front of the mouth (where spit bubbles appear).
func mouth_position() -> Vector3:
	return head.global_transform * Vector3(0, 0.14, 0.36)


func is_throwing() -> bool:
	return _throw_time >= 0.0


func is_swinging() -> bool:
	return _swing_time >= 0.0


## Overhand chop with the right arm. Emits `struck` when it connects.
func swing() -> void:
	if is_swinging():
		return
	_swing_time = 0.0
	_swing_hit = false
	_swing_start = wrapf(_arm_r_rot.x, -PI, PI)
	_gill_flick = maxf(_gill_flick, 0.6)


## Overhand throw with the left arm. Emits `released` when the hand lets go.
func throw_toward(target: Vector3, show_grenade := true) -> bool:
	if is_throwing():
		return false
	_throw_time = 0.0
	_throw_released = false
	_throw_target = target
	_throw_start = wrapf(_arm_l_rot.x, -PI, PI)
	held_grenade.visible = show_grenade
	return true


## Gun recoil.
func kick(strength := 1.0) -> void:
	_recoil = strength
	_gill_flick = maxf(_gill_flick, 0.5)


func hurt() -> void:
	_hurt_time = 0.4
	_gill_flick = 1.0


func happy(duration := 0.6) -> void:
	_happy_time = maxf(_happy_time, duration)


## Hop with both arms in the air.
func cheer() -> void:
	_happy_time = CHEER_TIME + 0.2
	_cheer_time = CHEER_TIME
	_hop_time = HOP_TIME
	_gill_flick = 1.0


## Puts an item in the right hand (+Z of the item = along the arm). null empties it.
func hold(item: Node3D) -> void:
	for child in weapon_socket.get_children():
		child.queue_free()
	if item:
		weapon_socket.add_child(item)
		item.scale = Vector3.ONE * 0.3
		item.create_tween().tween_property(item, "scale", Vector3.ONE, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_gill_flick = 1.0


## Puts an item (e.g. a shield) on the left hand.
func hold_left(item: Node3D) -> void:
	hand_l.add_child(item)


## Puts a hat/helmet on the head.
func wear(item: Node3D) -> void:
	hat_socket.add_child(item)


## Straps something (an air tank) onto the back.
func wear_back(item: Node3D) -> void:
	hips.add_child(item)


## Recolours the axolotl ("wild", "golden", "cyber"; "leucistic" = default pink).
func set_morph(morph: String) -> void:
	if not MORPHS.has(morph):
		return
	for mi in _all_meshes(self):
		if mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var base := mi.mesh.surface_get_material(i)
			if base and MORPH_SLOTS.has(base.resource_path.get_file().get_basename()):
				mi.set_surface_override_material(i, _variant(morph, base))


static func _variant(morph: String, base: Material) -> Material:
	var key := morph + ":" + base.resource_path
	if _morph_cache.has(key):
		return _morph_cache[key]
	var palette: Dictionary = MORPHS[morph]
	var slot: String = MORPH_SLOTS[base.resource_path.get_file().get_basename()]
	var mat := base.duplicate() as ShaderMaterial
	mat.set_shader_parameter("albedo", palette[slot])
	mat.set_shader_parameter("shade_color", palette.shade)
	if mat.next_pass:
		var outline := mat.next_pass.duplicate() as ShaderMaterial
		outline.set_shader_parameter("outline_color", palette.gill_outline if slot == "gill" else palette.outline)
		mat.next_pass = outline
	_morph_cache[key] = mat
	return mat


func _all_meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child in node.get_children():
		if child is MeshInstance3D:
			out.append(child)
		out.append_array(_all_meshes(child))
	return out


func _collect_flashables(node: Node) -> void:
	for mi in _all_meshes(node):
		if mi.mesh and mi.mesh.get_surface_count() > 0:
			var mat: Material = mi.mesh.surface_get_material(0)
			if mat is ShaderMaterial and mat.shader == Toon.TOON_SHADER:
				_flashables.append(mi)


# --- Animation -----------------------------------------------------------------

func _animate(delta: float) -> void:
	_time += delta
	var m := 0.0 if seated else move_amount
	_move_blend = lerpf(_move_blend, clampf(m, 0.0, 1.0), 1.0 - exp(-10.0 * delta))
	m = _move_blend
	_walk_phase = fmod(_walk_phase + delta * TAU * WALK_CYCLES_PER_SEC * m, TAU)
	var step := sin(_walk_phase)
	var bounce := absf(cos(_walk_phase))
	var breathe := sin(_time * 2.2)

	_recoil = move_toward(_recoil, 0.0, delta * 7.0)
	_gill_flick = move_toward(_gill_flick, 0.0, delta * 2.5)
	_happy_time = maxf(_happy_time - delta, 0.0)
	_hurt_time = maxf(_hurt_time - delta, 0.0)
	_hop_time = maxf(_hop_time - delta, 0.0)
	_cheer_time = maxf(_cheer_time - delta, 0.0)

	_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-turn_speed * delta))
	rotation.y = _yaw
	var turn_lag := wrapf(target_yaw - _yaw, -PI, PI)

	var throw_angle := _animate_throw(delta)
	var swing_angle := _animate_swing(delta)
	var spit_k := _animate_spit(delta)
	if throw_angle == INF and swing_angle == INF:
		_lean = move_toward(_lean, 0.0, delta * 2.0)
		_twist = move_toward(_twist, 0.0, delta * 2.0)

	var hop := sin((1.0 - _hop_time / HOP_TIME) * PI) if _hop_time > 0.0 else 0.0
	position.y = _base_y + hop * 0.25

	# Body: bounce on every step, waddle side to side, lean into the walk.
	hips.position = _hips_rest + Vector3(0.0, bounce * 0.03 * m + breathe * 0.004 * (1.0 - m), -_recoil * 0.03)
	hips.rotation = Vector3(0.1 * m + _lean + spit_k * 0.1, _twist, step * 0.08 * m)
	torso.scale = Vector3(1.0 + breathe * 0.012, 1.0 - breathe * 0.012, 1.0 + breathe * 0.012)

	# Stubby legs swing; the foot moving forward lifts. Stuck out in front when riding.
	if seated:
		leg_l.rotation.x = -1.35 + sin(_time * 3.0) * 0.08
		leg_r.rotation.x = -1.35 - sin(_time * 3.0) * 0.08
		leg_l.position = _leg_l_rest
		leg_r.position = _leg_r_rest
	else:
		leg_l.rotation.x = -step * 0.65 * m - hop * 0.5
		leg_r.rotation.x = step * 0.65 * m - hop * 0.5
		leg_l.position = _leg_l_rest + Vector3(0.0, maxf(cos(_walk_phase), 0.0) * 0.03 * m, 0.0)
		leg_r.position = _leg_r_rest + Vector3(0.0, maxf(-cos(_walk_phase), 0.0) * 0.03 * m, 0.0)

	tail.rotation = Vector3(sin(_time * 1.3) * 0.04 - 0.05 * m, sin(_time * 1.7) * 0.12 + step * 0.3 * m, 0.0)

	# Head glances at the target, leads turns, bobs and tilts.
	var look_down := 0.0
	if aiming or is_throwing():
		var tgt := _throw_target if is_throwing() else aim_target
		var to := tgt - head.global_position
		look_down = clampf(atan2(-to.y, maxf(Vector2(to.x, to.z).length(), 0.01)), -0.3, 0.45)
	head.rotation = Vector3(
		look_down * 0.45 + sin(_walk_phase * 2.0) * 0.03 * m - _lean * 0.6 - hop * 0.15 + spit_k * 0.32,
		clampf(turn_lag, -0.7, 0.7) * 0.8,
		-step * 0.05 * m + sin(_time * 0.9) * 0.025 * (1.0 - m))
	head.position = _head_rest + Vector3(0.0, breathe * 0.004 + (1.0 - bounce) * 0.006 * m, 0.0)

	# Gills: slow underwater sway, flutter while walking, flick on actions.
	for i in _gills.size():
		var ph := float(i) * 1.3
		var wave := sin(_time * 2.4 + ph) * 0.09 + sin(_time * 11.0 + ph) * 0.09 * m \
			+ sin(_time * 30.0 + ph) * 0.22 * _gill_flick
		_gills[i].basis = _gill_rest[i] * Basis(Vector3.BACK, wave) * Basis(Vector3.UP, wave * 0.5)

	_animate_arms(delta, step, breathe, m, throw_angle, swing_angle)
	_animate_face(delta)

	var flash_amount := _hurt_time / 0.4 * 0.65
	if flash_amount > 0.0 or _flash_on:
		_flash_on = flash_amount > 0.0
		for gi in _flashables:
			Toon.set_flash(gi, Color(1.0, 0.35, 0.45), flash_amount)


func _animate_arms(delta: float, step: float, breathe: float, m: float, throw_angle: float, swing_angle: float) -> void:
	var wave := sin(_time * 18.0) * 0.25
	# Right arm: swings, cheers, points the gun, or swings along with the walk.
	if swing_angle != INF:
		_arm_r_rot = Vector3(swing_angle, 0.0, -0.1)
	else:
		var right_target := Vector3(ARM_REST - step * 0.5 * m + breathe * 0.03, 0.0, -ARM_SPLAY)
		var rate := 12.0
		if _cheer_time > 0.0:
			right_target = Vector3(-2.6 + wave, 0.0, -0.5)
		elif pushing:
			right_target = Vector3(-1.3 + breathe * 0.03 - step * 0.06 * m, 0.0, -0.05)
		elif aiming:
			var shoulder := arm_r.global_position
			var target := Vector3(aim_target.x, shoulder.y, aim_target.z)
			var local := hips.global_transform.affine_inverse() * target - arm_r.position
			right_target = Vector3(GUN_ARM_PITCH - 0.06, clampf(atan2(local.x, local.z), -0.9, 0.9), 0.0)
			rate = 25.0
		_arm_r_rot = _arm_r_rot.lerp(right_target, 1.0 - exp(-rate * delta))
	arm_r.rotation = _arm_r_rot + Vector3(-_recoil * 0.3, 0.0, 0.0)
	arm_r.position = _arm_r_rest_pos + Vector3(0.0, 0.0, -_recoil * 0.04)

	# Left arm: throws, cheers, holds up a shield, braces the gun, or swings along.
	if throw_angle != INF:
		_arm_l_rot = Vector3(throw_angle, 0.0, 0.12)
	else:
		var left_target := Vector3(ARM_REST + step * 0.5 * m + breathe * 0.03, 0.0, ARM_SPLAY)
		if _cheer_time > 0.0:
			left_target = Vector3(-2.6 - wave, 0.0, 0.5)
		elif pushing:
			left_target = Vector3(-1.3 + breathe * 0.03 + step * 0.06 * m, 0.0, 0.05)
		elif guarding:
			left_target = Vector3(-1.3 + breathe * 0.03, -0.25, 0.15)
		elif aiming:
			left_target = Vector3(-1.15, -0.5, 0.0)
		_arm_l_rot = _arm_l_rot.lerp(left_target, 1.0 - exp(-12.0 * delta))
	arm_l.rotation = _arm_l_rot


## Head pitch offset while spitting (negative = rearing back), 0 when not.
func _animate_spit(delta: float) -> float:
	if not is_spitting():
		return 0.0
	_spit_time += delta
	var t := _spit_time
	if t < SPIT_RELEASE:
		return -smoothstep(0.0, 1.0, t / SPIT_RELEASE)
	if not _spit_released:
		_spit_released = true
		_gill_flick = 1.0
		released.emit(mouth_position())
	if t >= SPIT_TIME:
		_spit_time = -1.0
		return 0.0
	var f := (t - SPIT_RELEASE) / (SPIT_TIME - SPIT_RELEASE)
	return lerpf(-1.0, 0.7, f / 0.35) if f < 0.35 else lerpf(0.7, 0.0, (f - 0.35) / 0.65)


## Left-arm pitch while throwing, or INF when not throwing.
func _animate_throw(delta: float) -> float:
	if not is_throwing():
		return INF
	_throw_time += delta
	var t := _throw_time
	var angle: float
	if t < THROW_WINDUP:
		var k := smoothstep(0.0, 1.0, t / THROW_WINDUP)
		angle = lerpf(_throw_start, THROW_BACK, k)
		_lean = -0.12 * k
		_twist = 0.35 * k
	elif t < THROW_RELEASE:
		var k := (t - THROW_WINDUP) / (THROW_RELEASE - THROW_WINDUP)
		k *= k
		angle = lerpf(THROW_BACK, THROW_LET_GO, k)
		_lean = lerpf(-0.12, 0.18, k)
		_twist = lerpf(0.35, -0.3, k)
	else:
		if not _throw_released:
			_throw_released = true
			var hand_pos := held_grenade.global_position
			held_grenade.visible = false
			_gill_flick = 1.0
			_happy_time = maxf(_happy_time, 0.5)
			released.emit(hand_pos)
		var k := clampf((t - THROW_RELEASE) / (THROW_END - THROW_RELEASE), 0.0, 1.0)
		angle = lerpf(THROW_LET_GO, ARM_REST + TAU, smoothstep(0.0, 1.0, k))
		_lean = lerpf(0.18, 0.0, k)
		_twist = lerpf(-0.3, 0.0, k)
		if t >= THROW_END:
			_throw_time = -1.0
			angle = ARM_REST
	return angle


## Right-arm pitch while swinging, or INF when not swinging.
func _animate_swing(delta: float) -> float:
	if not is_swinging():
		return INF
	_swing_time += delta
	var t := _swing_time
	var angle: float
	if t < SWING_WINDUP:
		var k := smoothstep(0.0, 1.0, t / SWING_WINDUP)
		angle = lerpf(_swing_start, SWING_TOP, k)
		_lean = -0.1 * k
		_twist = -0.25 * k
	elif t < SWING_HIT:
		var k := (t - SWING_WINDUP) / (SWING_HIT - SWING_WINDUP)
		k *= k
		angle = lerpf(SWING_TOP, SWING_LOW, k)
		_lean = lerpf(-0.1, 0.22, k)
		_twist = lerpf(-0.25, 0.25, k)
	else:
		if not _swing_hit:
			_swing_hit = true
			_gill_flick = 1.0
			struck.emit()
		var k := clampf((t - SWING_HIT) / (SWING_END - SWING_HIT), 0.0, 1.0)
		angle = lerpf(SWING_LOW, ARM_REST + TAU, smoothstep(0.0, 1.0, k))
		_lean = lerpf(0.22, 0.0, k)
		_twist = lerpf(0.25, 0.0, k)
		if t >= SWING_END:
			_swing_time = -1.0
			angle = ARM_REST
	return angle


func _animate_face(delta: float) -> void:
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink_left = 0.12
		_blink_timer = 0.26 if _rng.randf() < 0.15 else _rng.randf_range(1.8, 4.5)
	_blink_left = maxf(_blink_left - delta, 0.0)

	var hurt_now := _hurt_time > 0.0
	var happy_now := _happy_time > 0.0 and not hurt_now
	var lid := 0.1 if _blink_left > 0.0 else 1.0
	for i in _eye_balls.size():
		_eye_balls[i].visible = not hurt_now and not happy_now
		_eye_balls[i].scale = Vector3(1.0, lid, 1.0)
		_eye_happy[i].visible = happy_now
		_eye_wince[i].visible = hurt_now

	var shouting := hurt_now or _cheer_time > 0.0 or is_spitting() \
		or (is_throwing() and _throw_time > THROW_WINDUP * 0.5 and _throw_time < THROW_END - 0.1) \
		or (is_swinging() and _swing_time > SWING_WINDUP * 0.5 and _swing_time < SWING_END - 0.1)
	smile.visible = not shouting
	mouth_open.visible = shouting
