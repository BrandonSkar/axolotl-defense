extends Node3D
## A thrown grenade: flies in an arc, lands, blinks, then goes boom.
## Everything in the "enemies" group within blast_radius gets take_damage(damage).
## The scene origin is the bottom of the grenade; "Body" holds the spinning model.

signal exploded(at: Vector3)

@export var damage := 6.0
@export var blast_radius := 2.2
@export var fuse_time := 0.45
@export var arc_height := 1.4
## Ground metres per second while flying.
@export var flight_speed := 9.0

@onready var body: Node3D = $Body

var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight_time := 0.5
var _t := 0.0
var _landed := false
var _fuse := 0.0
var _spin_axis := Vector3.RIGHT
var _rest_y := 0.0
var _meshes: Array[GeometryInstance3D] = []


func _ready() -> void:
	_rest_y = body.position.y
	for child in body.get_children():
		if child is GeometryInstance3D:
			_meshes.append(child)


## from = where the grenade leaves the hand (its centre), to = landing point on the ground.
func launch(from: Vector3, to: Vector3) -> void:
	_from = from - Vector3(0.0, _rest_y, 0.0)
	_to = to
	var flat := Vector3(to.x - from.x, 0.0, to.z - from.z)
	_flight_time = clampf(flat.length() / flight_speed, 0.35, 1.0)
	_spin_axis = Vector3.UP.cross(flat).normalized() if flat.length() > 0.01 else Vector3.RIGHT
	global_position = _from


func _process(delta: float) -> void:
	if not _landed:
		_t = minf(_t + delta / _flight_time, 1.0)
		var p := _from.lerp(_to, _t)
		p.y += 4.0 * arc_height * _t * (1.0 - _t)
		global_position = p
		body.rotate(_spin_axis, delta * 12.0)
		if _t >= 1.0:
			_landed = true
			_fuse = fuse_time
		return

	_fuse -= delta
	var k := clampf(1.0 - _fuse / fuse_time, 0.0, 1.0)
	# Settle hop, then swell up and blink faster as the fuse runs out.
	body.position.y = _rest_y + absf(sin(k * TAU)) * 0.12 * (1.0 - k)
	body.scale = Vector3.ONE * (1.0 + k * 0.3)
	var blink := sin(k * k * 60.0) > 0.0
	for mi in _meshes:
		Toon.set_flash(mi, Color(1.0, 0.3, 0.35), 0.7 if blink else 0.0)
	if _fuse <= 0.0:
		_explode()


func _explode() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if node is Node3D and node.has_method("take_damage"):
			var d: Vector3 = (node as Node3D).global_position - global_position
			d.y = 0.0
			if d.length() <= blast_radius:
				node.take_damage(damage)
	BurstEffect.spawn(get_parent(), global_position, blast_radius * 0.7, BurstEffect.BOOM_COLORS, 0.55)
	exploded.emit(global_position)
	queue_free()
