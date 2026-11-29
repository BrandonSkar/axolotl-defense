class_name BurstEffect
extends Node3D
## Procedural "poof": a flash ball, a ring along the ground and flying sparkles.
## Used for bubble pops and grenade explosions.

const BUBBLE_COLORS: Array[Color] = [Color("e9fdff"), Color("8fe6f5"), Color("3fbfd6")]
const BOOM_COLORS: Array[Color] = [Color("fffbe0"), Color("ffcf5c"), Color("ff7fa8")]

var radius := 1.5
var duration := 0.5
var colors: Array[Color] = BOOM_COLORS

static var _sphere: SphereMesh
static var _torus: TorusMesh

var _age := 0.0
var _core: MeshInstance3D
var _ring: MeshInstance3D
var _sparks: Array[Dictionary] = []
var _mats: Array[StandardMaterial3D] = []


static func spawn(parent: Node, at: Vector3, burst_radius: float, palette: Array[Color], time := 0.5) -> BurstEffect:
	var fx := BurstEffect.new()
	fx.radius = burst_radius
	fx.colors = palette
	fx.duration = time
	parent.add_child(fx)
	fx.global_position = at
	return fx


func _ready() -> void:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 0.5
		_sphere.height = 1.0
		_sphere.radial_segments = 16
		_sphere.rings = 8
	if _torus == null:
		_torus = TorusMesh.new()
		_torus.inner_radius = 0.82
		_torus.outer_radius = 1.0
	for c in colors:
		_mats.append(Toon.flat(c, true))

	_core = _add(_sphere, _mats[0])
	_core.position.y = radius * 0.25
	_ring = _add(_torus, _mats[_mats.size() - 1])
	_ring.position.y = 0.04
	var count := clampi(int(radius * 10.0), 6, 18)
	for i in count:
		var ang := TAU * float(i) / count + randf_range(-0.3, 0.3)
		var dir := Vector3(cos(ang), randf_range(0.6, 1.4), sin(ang)).normalized()
		var spark := _add(_sphere, _mats[randi() % _mats.size()])
		spark.position = Vector3(0.0, radius * 0.25, 0.0)
		_sparks.append({
			"node": spark,
			"vel": dir * radius * randf_range(3.0, 4.5),
			"size": radius * randf_range(0.12, 0.22),
		})


func _add(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _process(delta: float) -> void:
	_age += delta
	var t := _age / duration
	if t >= 1.0:
		queue_free()
		return
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	var fade := 1.0 - t
	for i in _mats.size():
		_mats[i].albedo_color.a = fade * fade if i == 0 else fade

	_core.scale = Vector3.ONE * radius * (0.5 + 0.6 * ease_out) * (1.0 - t * 0.5)
	var ring_r := radius * (0.2 + ease_out)
	_ring.scale = Vector3(ring_r, 1.0, ring_r)
	for spark in _sparks:
		var node: MeshInstance3D = spark.node
		var vel: Vector3 = spark.vel
		vel.y -= 9.0 * delta * maxf(radius, 0.5)
		spark.vel = vel
		node.position += vel * delta
		node.scale = Vector3.ONE * float(spark.size) * (1.0 - t * 0.7)
