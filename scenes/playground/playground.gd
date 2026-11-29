extends Node3D
## 3D test arena for the axolotl: a pastel meadow with a pond, target dummies,
## a follow camera and a tiny HUD.

@export var camera_offset := Vector3(0.0, 8.0, 9.5)
@export var arena_half_size := 11.0

@onready var axolotl: Axolotl = $World/Axolotl
@onready var camera: Camera3D = $Camera3D
@onready var weapon_label: Label = $HUD/WeaponLabel


func _ready() -> void:
	_build_ground()
	_build_decor()
	axolotl.weapon_changed.connect(_on_weapon_changed)
	_on_weapon_changed(axolotl.weapon)
	camera.global_position = axolotl.global_position + camera_offset


func _process(delta: float) -> void:
	var p := axolotl.global_position
	var limit := arena_half_size
	if absf(p.x) > limit or absf(p.z) > limit:
		axolotl.global_position = Vector3(clampf(p.x, -limit, limit), p.y, clampf(p.z, -limit, limit))
	var target := axolotl.global_position + camera_offset
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-6.0 * delta))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://scenes/menu/main_menu.tscn")


func _on_weapon_changed(weapon: Weapon) -> void:
	weapon_label.text = "Holding: %s" % (weapon.display_name if weapon else "nothing (just vibes)")


func _build_ground() -> void:
	var ground := StaticBody3D.new()
	ground.collision_layer = 1
	var shape := BoxShape3D.new()
	shape.size = Vector3(60, 1, 60)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = -0.5
	ground.add_child(col)
	var plane := PlaneMesh.new()
	plane.size = Vector2(60, 60)
	var mat := Toon.material(Color("bfe8c6"), null, false, Color(0.74, 0.84, 0.9))
	mat.set_shader_parameter("gloss", 0.0)
	mat.set_shader_parameter("rim_strength", 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = mat
	ground.add_child(mi)
	add_child(ground)


func _build_decor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var outline := Toon.outline(Color("4f6f63"), 2.0)
	var decor := Node3D.new()
	decor.name = "Decor"
	add_child(decor)

	# Pond with lily pads.
	var pond_pos := Vector3(-5.0, 0.0, -4.0)
	var water := MeshKit.lathe(PackedVector2Array([Vector2(0, -0.02), Vector2(2.4, -0.02), Vector2(2.5, 0.015), Vector2(0, 0.015)]),
		Color.WHITE, 40, 0.75)
	var water_mat := Toon.material(Color("8fd6ea"), Toon.outline(Color("5fa9c0"), 2.0), false, Color(0.8, 0.88, 0.95))
	_place(decor, MeshKit.to_mesh([[water, water_mat]]), pond_pos)
	var pad_mat := Toon.material(Color("7fcf8a"), outline)
	for pad: Vector3 in [Vector3(-0.8, 0, 0.3), Vector3(0.6, 0, -0.4), Vector3(0.2, 0, 0.7)]:
		_place(decor, MeshKit.to_mesh([[MeshKit.ellipsoid(Vector3(0.32, 0.02, 0.32), Vector3.ZERO, Color.WHITE, 6, 16), pad_mat]]),
			pond_pos + pad + Vector3(0, 0.03, 0))

	# Rocks, bushes and little flowers scattered around (kept clear of the middle).
	var rock_mat := Toon.material(Color("c9c3dc"), outline, false, Color(0.75, 0.75, 0.88))
	var bush_mat := Toon.material(Color("8fd49a"), outline, false, Color(0.7, 0.82, 0.86))
	var petal_cols := [Color("ffffff"), Color("ffe17a"), Color("ffb3cf")]
	for i in 60:
		var pos := Vector3(rng.randf_range(-12, 12), 0, rng.randf_range(-12, 12))
		if pos.length() < 3.0 or pos.distance_to(pond_pos) < 3.0:
			continue
		var roll := rng.randf()
		if roll < 0.15:
			var s := rng.randf_range(0.25, 0.5)
			var rock := MeshKit.ellipsoid(Vector3(s, s * 0.6, s * 0.8), Vector3(0, s * 0.3, 0), Color.WHITE, 10, 14, 0.85)
			_place(decor, MeshKit.to_mesh([[rock, rock_mat]]), pos).rotation.y = rng.randf() * TAU
			_block(decor, pos, s * 0.85)
		elif roll < 0.35:
			var bush := MeshKit.Part.new()
			for k in 3:
				var r := rng.randf_range(0.3, 0.45)
				bush.append(MeshKit.ellipsoid(Vector3.ONE * r, Vector3((k - 1) * 0.35, r * 0.8, rng.randf_range(-0.1, 0.1)),
					Color.WHITE, 10, 14))
			_place(decor, MeshKit.to_mesh([[bush, bush_mat]]), pos).rotation.y = rng.randf() * TAU
			_block(decor, pos, 0.6)
		else:
			var col: Color = petal_cols[rng.randi() % petal_cols.size()]
			var flower := MeshKit.ellipsoid(Vector3(0.07, 0.03, 0.07), Vector3(0, 0.06, 0), Color.WHITE, 6, 10)
			flower.append(MeshKit.ellipsoid(Vector3.ONE * 0.025, Vector3(0, 0.085, 0), Color("ffcc4d") / col, 6, 8))
			_place(decor, MeshKit.to_mesh([[flower, Toon.material(col, null, true)]]), pos)


## Invisible round wall so the hero (and bubbles) bump into props.
func _block(parent: Node3D, pos: Vector3, radius: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = 1.0
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.5
	body.add_child(col)
	body.position = pos
	parent.add_child(body)


func _place(parent: Node3D, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi
