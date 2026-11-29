class_name Projectile
extends Node3D
## A shot flying from A to B (optionally in an arc), then calling on_hit.
## `orient` points it along its flight (harpoons, water jets); otherwise bubbles
## wobble and lobbed things tumble.

var from := Vector3.ZERO
var to := Vector3.ZERO
var arc := 0.0
var duration := 0.5
var spin := 0.0
var orient := false
var on_hit: Callable

var _t := 0.0


static func launch(parent: Node, mesh: Mesh, p_from: Vector3, p_to: Vector3, speed: float, p_arc: float, p_on_hit: Callable) -> Projectile:
	var p := Projectile.new()
	p.from = p_from
	p.to = p_to
	p.arc = p_arc
	p.duration = maxf(p_from.distance_to(p_to) / speed, 0.12)
	p.spin = 10.0 if p_arc > 0.0 else 0.0
	p.on_hit = p_on_hit
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.add_child(mi)
	parent.add_child(p)
	p.global_position = p_from
	return p


func _point(t: float) -> Vector3:
	var p := from.lerp(to, t)
	p.y += 4.0 * arc * t * (1.0 - t)
	return p


func _process(delta: float) -> void:
	_t = minf(_t + delta / duration, 1.0)
	var p := _point(_t)
	if orient:
		var ahead := _point(minf(_t + 0.02, 1.0)) - p
		if ahead.length() > 0.0001:
			basis = MeshKit.basis_facing(ahead.normalized())
	elif arc > 0.0:
		rotation.x += spin * delta
	else:
		var w := sin(_t * 30.0) * 0.1
		scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)
	global_position = p
	if _t >= 1.0:
		if on_hit.is_valid():
			on_hit.call()
		queue_free()
