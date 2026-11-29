class_name FishSchool
extends Node3D
## A little school of fish swimming through the background: along a straight
## line that wraps around ("line"), or in a big circle ("loop"). Each fish
## wiggles around the school's centre and turns where it swims.

var count := 12
var colors: Array = [Color("ffd25c"), Color("ffb03a")]
var speed := 1.4
var mode := "line"
## "line": swims between these x values (direction +1 = toward +X).
var x_from := -20.0
var x_to := 66.0
var direction := 1.0
## "loop": circle radius around this node's origin.
var radius := 16.0

var _fish: Array[MeshInstance3D] = []
var _offsets: Array[Vector3] = []
var _phase: Array[float] = []
var _t := 0.0
var _progress := 0.0


func _ready() -> void:
	_progress = randf()
	_t = randf() * 20.0
	for i in count:
		var mi := MeshInstance3D.new()
		mi.mesh = Models.school_fish_mesh(colors[i % colors.size()])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3.ONE * randf_range(0.8, 1.2)
		add_child(mi)
		_fish.append(mi)
		_offsets.append(Vector3(randf_range(-1.4, 1.4), randf_range(-0.55, 0.55), randf_range(-0.7, 0.7)))
		_phase.append(randf() * TAU)


func _process(delta: float) -> void:
	_t += delta
	var center: Vector3
	var heading: Vector3
	if mode == "loop":
		var a := _t * speed / radius * direction + _progress * TAU
		center = Vector3(cos(a) * radius, sin(_t * 0.4) * 0.5, sin(a) * radius)
		heading = Vector3(-sin(a), 0.0, cos(a)) * direction
	else:
		_progress = fmod(_progress + delta * speed / maxf(x_to - x_from, 1.0), 1.0)
		var x := lerpf(x_from, x_to, _progress if direction > 0.0 else 1.0 - _progress)
		center = Vector3(x, sin(_t * 0.4) * 0.5, sin(_t * 0.3) * 0.8)
		heading = Vector3(direction, 0.0, 0.0)
	var side := heading.cross(Vector3.UP).normalized()
	for i in _fish.size():
		var ph := _phase[i]
		var wiggle := side * sin(_t * 1.7 + ph) * 0.25 + Vector3(0, sin(_t * 2.1 + ph * 1.3) * 0.12, 0)
		var fish := _fish[i]
		var off := _offsets[i]
		fish.position = center + side * off.x + Vector3(0, off.y, 0) + heading * off.z + wiggle
		var face := (heading + side * cos(_t * 1.7 + ph) * 0.3).normalized()
		fish.basis = MeshKit.basis_facing(face).scaled(fish.scale) * Basis(Vector3.UP, sin(_t * 9.0 + ph) * 0.18)
