extends StaticBody3D
## Placeholder enemy for testing: a bullseye on a post. Wobbles when hit,
## pops at 0 HP and comes back a moment later.

@export var max_health := 20.0
@export var respawn_time := 1.5

const BAR_WIDTH := 0.7

var health := 0.0
var _shake := 0.0
var _flash := 0.0
var _respawn := 0.0
var _time := 0.0
var _pivot: Node3D
var _bar: Node3D
var _bar_fill: MeshInstance3D
var _flashables: Array[GeometryInstance3D] = []

@onready var _shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("enemies")
	health = max_health
	_build()


func take_damage(amount: float) -> void:
	if _respawn > 0.0:
		return
	health -= amount
	_shake = 1.0
	_flash = 0.12
	if health <= 0.0:
		_respawn = respawn_time
		_shape.set_deferred("disabled", true)
		_pivot.visible = false
		_bar.visible = false
		BurstEffect.spawn(get_parent(), global_position + Vector3(0, 1.0, 0), 0.9, BurstEffect.BOOM_COLORS)


func _process(delta: float) -> void:
	_time += delta
	_shake = move_toward(_shake, 0.0, delta * 3.0)
	_flash = maxf(_flash - delta, 0.0)
	if _respawn > 0.0:
		_respawn -= delta
		if _respawn <= 0.0:
			health = max_health
			_shape.set_deferred("disabled", false)
			_pivot.visible = true
			_bar.visible = true
	_pivot.rotation.z = sin(_time * 40.0) * 0.18 * _shake
	for gi in _flashables:
		Toon.set_flash(gi, Color.WHITE, 0.45 if _flash > 0.0 else 0.0)
	var ratio := clampf(health / max_health, 0.0, 1.0)
	_bar_fill.scale.x = maxf(ratio, 0.001)
	_bar_fill.position.x = -(1.0 - ratio) * BAR_WIDTH * 0.5


func _build() -> void:
	var outline := Toon.outline(Color("5b3350"), 2.0)
	_pivot = Node3D.new()
	add_child(_pivot)

	var wood := MeshKit.tube(PackedVector3Array([Vector3(0, 0.0, 0), Vector3(0, 1.0, 0)]),
		PackedFloat32Array([0.07, 0.06]), Vector3.RIGHT, 12)
	wood.append(MeshKit.ellipsoid(Vector3(0.26, 0.07, 0.26), Vector3.ZERO, Color.WHITE, 8, 16))
	_add(MeshKit.to_mesh([[wood, Toon.material(Color("d39a66"), outline)]]))

	# Bullseye made of stacked rounded discs facing +Z.
	var rings := [[0.42, Color("ff6f95")], [0.32, Color("fff4f7")], [0.22, Color("ff6f95")], [0.1, Color("ffd45c")]]
	for i in rings.size():
		var r: float = rings[i][0]
		var thick := 0.035 if i == 0 else 0.01
		var disc := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([
			Vector2(0, -thick), Vector2(r - 0.02, -thick), Vector2(r, 0), Vector2(r - 0.02, thick), Vector2(0, thick)]), 2),
			Color.WHITE, 32)
		var mat := Toon.material(rings[i][1], outline if i == 0 else null)
		var mi := _add(MeshKit.to_mesh([[disc, mat]]))
		mi.rotation.x = PI / 2.0
		mi.position = Vector3(0, 1.15, 0.03 + i * 0.012 if i > 0 else 0.0)

	# HP bar that always faces the camera.
	_bar = Node3D.new()
	_bar.position = Vector3(0, 1.75, 0)
	add_child(_bar)
	_bar_quad(Color(0.36, 0.2, 0.31, 0.75), Vector2(BAR_WIDTH + 0.06, 0.13), 0)
	_bar_fill = _bar_quad(Color("7fe07a"), Vector2(BAR_WIDTH, 0.08), 1)


func _add(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	_pivot.add_child(mi)
	_flashables.append(mi)
	return mi


func _bar_quad(color: Color, size: Vector2, priority: int) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = size
	var mat := Toon.flat(color, true)
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.no_depth_test = true
	mat.render_priority = priority
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_bar.add_child(mi)
	return mi
