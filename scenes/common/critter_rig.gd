class_name CritterRig
extends Node3D
## Simple procedural animation for the critters built by Models (enemies, the
## turtle mount, the snail, pets). It animates whichever named parts exist:
## Body, Head, Shell, Tail, ClawL/ClawR, FinL/FinR, LegL*/LegR*, EyeL/EyeR.

## The attack lands (deal damage now).
signal struck

## scuttle (crab), swim (fish, shrimp, squid, tadpole), puff (puffer), slide (snail), hop (frog),
## paddle (turtle), roll (clam cart: Wheel0-3 spin, Lid opens to fire), stomp (mech: LegL/LegR, ClawL/ClawR recoil),
## dino (T-rex mount: legs stride, Jaw chomps), tank (mini tank: Wheel0-3 roll, Barrel recoils).
var style := "scuttle"
var move_amount := 0.0
var target_yaw := 0.0
var turn_speed := 10.0
## Seconds from attack() to `struck`.
var attack_hit_time := 0.22

const ATTACK_TIME := 0.45

var _time := 0.0
var _move := 0.0
var _attack := -1.0
var _attack_hit := false
var _hurt := 0.0
var _hop := 0.0
var _blink := 2.0
var _blink_left := 0.0
var _flash_on := false
var _roll := 0.0                    # wheel angle / stride phase
var _rest := {}                     # Node3D -> Transform3D
var _parts := {}                    # name -> Node3D
var _legs: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _flashables: Array[GeometryInstance3D] = []


func _ready() -> void:
	_time = randf() * 10.0
	_blink = randf_range(0.5, 3.0)
	_scan(self)
	rotation.y = target_yaw


func _scan(node: Node) -> void:
	for child in node.get_children():
		if child is MeshInstance3D:
			if child.name == "Ball":
				_eyes.append(child)
			else:
				_flashables.append(child)
		elif child is Node3D:
			_rest[child] = child.transform
			_parts[String(child.name)] = child
			if String(child.name).begins_with("Leg"):
				_legs.append(child)
		_scan(child)


func attack() -> void:
	if _attack >= 0.0:
		return
	_attack = 0.0
	_attack_hit = false


func hurt() -> void:
	_hurt = 0.35


func cheer() -> void:
	_hop = 0.5


func is_attacking() -> bool:
	return _attack >= 0.0


func _part(part_name: String) -> Node3D:
	return _parts.get(part_name)


func _pose(node: Node3D, offset: Vector3, rot: Vector3, scale_mul := Vector3.ONE) -> void:
	if node == null:
		return
	var rest: Transform3D = _rest[node]
	node.transform = Transform3D(rest.basis * Basis.from_euler(rot) * Basis.from_scale(scale_mul), rest.origin + offset)


func _process(delta: float) -> void:
	_time += delta
	_move = lerpf(_move, clampf(move_amount, 0.0, 1.0), 1.0 - exp(-8.0 * delta))
	_hurt = maxf(_hurt - delta, 0.0)
	_hop = maxf(_hop - delta, 0.0)
	rotation.y = lerp_angle(rotation.y, target_yaw, 1.0 - exp(-turn_speed * delta))

	# Attack curve: wind back, lunge forward, settle.
	var lunge := 0.0
	var snap := 0.0
	if _attack >= 0.0:
		_attack += delta
		var k := _attack / ATTACK_TIME
		lunge = -0.3 * sin(minf(k * 3.0, 1.0) * PI) if k < 0.33 else sin((k - 0.33) / 0.67 * PI)
		snap = sin(clampf(k, 0.0, 1.0) * PI)
		if not _attack_hit and _attack >= attack_hit_time:
			_attack_hit = true
			struck.emit()
		if _attack >= ATTACK_TIME:
			_attack = -1.0

	var m := _move
	var t := _time
	var hop := sin((1.0 - _hop / 0.5) * PI) * 0.25 if _hop > 0.0 else 0.0
	var wobble := sin(t * 40.0) * 0.12 * (_hurt / 0.35)
	var body := _part("Body")

	match style:
		"scuttle":
			_pose(body, Vector3(0, absf(sin(t * 12.0)) * 0.03 * m + sin(t * 2.0) * 0.008 + hop, lunge * 0.12),
				Vector3(-lunge * 0.15, 0, sin(t * 12.0) * 0.06 * m + wobble))
			for i in _legs.size():
				var leg := _legs[i]
				var side := 1.0 if String(leg.name).begins_with("LegL") else -1.0
				_pose(leg, Vector3.ZERO, Vector3(0, 0, side * sin(t * 14.0 + i * 2.1) * 0.35 * m))
			for side_name in ["ClawL", "ClawR"]:
				var s := 1.0 if side_name == "ClawL" else -1.0
				_pose(_part(side_name), Vector3.ZERO,
					Vector3(-snap * 0.6 + sin(t * 3.0 + s) * 0.05, s * snap * 0.4, s * sin(t * 2.5) * 0.06))
		"swim", "puff":
			var puff := 1.0 + (snap * 0.22 if style == "puff" else 0.0) + sin(t * 2.0) * 0.02
			_pose(body, Vector3(0, sin(t * 3.0) * 0.05 + hop, lunge * 0.22),
				Vector3(sin(t * 3.0 + 1.0) * 0.06, 0, wobble), Vector3.ONE * puff)
			_pose(_part("Tail"), Vector3.ZERO, Vector3(0, sin(t * (6.0 + 10.0 * m)) * 0.45, 0))
			_pose(_part("FinL"), Vector3.ZERO, Vector3(0, 0, sin(t * 9.0) * 0.4))
			_pose(_part("FinR"), Vector3.ZERO, Vector3(0, 0, -sin(t * 9.0) * 0.4))
			for i in _legs.size():
				_pose(_legs[i], Vector3.ZERO, Vector3(sin(t * 16.0 + i) * 0.3, 0, 0))
		"slide":
			var stretch := sin(t * 5.0) * 0.06 * m
			_pose(body, Vector3(0, hop, lunge * 0.1), Vector3(0, 0, wobble), Vector3(1.0 - stretch * 0.5, 1.0, 1.0 + stretch))
			_pose(_part("Shell"), Vector3(0, absf(sin(t * 5.0)) * 0.015 * m + hop, -lunge * 0.03),
				Vector3(lunge * 0.2 + sin(t * 1.5) * 0.03, 0, wobble))
		"hop":
			var idle_hop := maxf(sin(t * 1.7), 0.0)
			idle_hop = pow(idle_hop, 6.0) * 0.12
			_pose(body, Vector3(0, idle_hop + hop + sin(t * 3.0) * 0.005, lunge * 0.1), Vector3(-idle_hop * 1.5, 0, wobble))
		"paddle":
			_pose(body, Vector3(0, sin(t * 4.0) * 0.015 * m + sin(t * 1.5) * 0.008 + hop, lunge * 0.06),
				Vector3(0, 0, sin(t * 4.0) * 0.03 * m + wobble))
			var paddle := sin(t * 5.0) * (0.15 + 0.4 * m)
			_pose(_part("FinL"), Vector3.ZERO, Vector3(0, paddle, paddle * 0.5))
			_pose(_part("FinR"), Vector3.ZERO, Vector3(0, -paddle, -paddle * 0.5))
			for leg in _legs:
				var s := 1.0 if String(leg.name).begins_with("LegL") else -1.0
				_pose(leg, Vector3.ZERO, Vector3(0, -s * paddle * 0.6, 0))
			_pose(_part("Head"), Vector3(0, sin(t * 2.0) * 0.01, lunge * 0.12), Vector3(sin(t * 2.0) * 0.06 - lunge * 0.2, 0, 0))
		"roll":
			_roll += delta * m * 7.0
			_pose(body, Vector3(0, absf(sin(t * 9.0)) * 0.012 * m + hop, -lunge * 0.05),
				Vector3(-snap * 0.06, 0, sin(t * 9.0) * 0.015 * m + wobble))
			for i in 4:
				_pose(_part("Wheel%d" % i), Vector3.ZERO, Vector3(_roll, 0, 0))
			_pose(_part("Lid"), Vector3.ZERO, Vector3(-snap * 0.8 - sin(t * 1.6) * 0.03, 0, 0))
		"stomp":
			_roll += delta * TAU * 1.1 * m
			var stride := sin(_roll)
			_pose(body, Vector3(0, absf(stride) * 0.07 * m + sin(t * 2.0) * 0.012 + hop, -lunge * 0.04),
				Vector3(-snap * 0.05, stride * 0.04 * m, stride * 0.05 * m + wobble))
			_pose(_part("LegL"), Vector3(0, maxf(cos(_roll), 0.0) * 0.06 * m, 0), Vector3(-stride * 0.45 * m, 0, 0))
			_pose(_part("LegR"), Vector3(0, maxf(-cos(_roll), 0.0) * 0.06 * m, 0), Vector3(stride * 0.45 * m, 0, 0))
			for side_name in ["ClawL", "ClawR"]:
				_pose(_part(side_name), Vector3(0, 0, -snap * 0.1), Vector3(-snap * 0.18 + sin(t * 1.5) * 0.03, 0, 0))
		"dino":
			_roll += delta * TAU * 1.5 * m
			var stride := sin(_roll)
			_pose(body, Vector3(0, absf(stride) * 0.05 * m + sin(t * 2.0) * 0.01 + hop, lunge * 0.08),
				Vector3(-lunge * 0.1, stride * 0.06 * m, stride * 0.04 * m + wobble))
			_pose(_part("LegL"), Vector3(0, maxf(cos(_roll), 0.0) * 0.05 * m, 0), Vector3(-stride * 0.5 * m, 0, 0))
			_pose(_part("LegR"), Vector3(0, maxf(-cos(_roll), 0.0) * 0.05 * m, 0), Vector3(stride * 0.5 * m, 0, 0))
			_pose(_part("Tail"), Vector3.ZERO, Vector3(sin(t * 2.0) * 0.05, sin(t * 2.6 + _roll) * 0.3, 0))
			_pose(_part("Head"), Vector3(0, 0, lunge * 0.1), Vector3(sin(t * 2.2) * 0.05 + snap * 0.3, 0, 0))
			_pose(_part("Jaw"), Vector3.ZERO, Vector3(snap * 0.7 + maxf(sin(t * 1.3), 0.0) * 0.08, 0, 0))
			_pose(_part("ArmL"), Vector3.ZERO, Vector3(sin(t * 8.0) * 0.3, 0, 0))
			_pose(_part("ArmR"), Vector3.ZERO, Vector3(-sin(t * 8.0) * 0.3, 0, 0))
		"tank":
			_roll += delta * m * 6.0
			_pose(body, Vector3(0, absf(sin(t * 14.0)) * 0.01 * m + hop, -snap * 0.04),
				Vector3(-snap * 0.05, 0, sin(t * 11.0) * 0.012 * m + wobble))
			for i in 4:
				_pose(_part("Wheel%d" % i), Vector3.ZERO, Vector3(_roll, 0, 0))
			_pose(_part("Barrel"), Vector3(0, 0, -snap * 0.14), Vector3(-snap * 0.08, 0, 0))

	# Blink.
	_blink -= delta
	if _blink <= 0.0:
		_blink_left = 0.12
		_blink = randf_range(1.8, 4.5)
	_blink_left = maxf(_blink_left - delta, 0.0)
	for eye in _eyes:
		eye.scale = Vector3(1.0, 0.1 if _blink_left > 0.0 else 1.0, 1.0)

	var flash := pow(_hurt / 0.35, 2.0) * 0.55
	if flash > 0.0 or _flash_on:
		_flash_on = flash > 0.0
		for gi in _flashables:
			Toon.set_flash(gi, Color.WHITE, flash)
