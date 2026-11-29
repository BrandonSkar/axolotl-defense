class_name Portrait
extends SubViewportContainer
## A little live 3D portrait of a unit or pet, for dock cards and menus. Each one
## renders its own tiny world, auto-framed around the model.

var unit_id := ""
var pet_id := ""
## Keep animating (idle breathing, blinking). Off = render a single frame.
var live := true
var yaw := 0.45

var _viewport: SubViewport
var _pivot: Node3D
var _camera: Camera3D
var _parts := {}


static func of_unit(id: String, px := 96.0, animate := true) -> Portrait:
	var p := Portrait.new()
	p.unit_id = id
	p.live = animate
	p.custom_minimum_size = Vector2(px, px)
	return p


static func of_pet(id: String, px := 64.0, animate := false) -> Portrait:
	var p := Portrait.new()
	p.pet_id = id
	p.live = animate
	p.yaw = 0.6
	p.custom_minimum_size = Vector2(px, px)
	return p


func _ready() -> void:
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_2X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if live else SubViewport.UPDATE_ONCE
	add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.86, 0.84, 0.98)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.6, 0.0)
	sun.light_energy = 1.0
	_viewport.add_child(sun)

	_pivot = Node3D.new()
	_pivot.rotation.y = yaw
	_viewport.add_child(_pivot)
	if unit_id != "":
		_parts = Squads.build(unit_id, _pivot)
	elif pet_id != "":
		var pet := Models.pet(pet_id)
		_pivot.add_child(pet)
	_camera = Camera3D.new()
	_camera.fov = 28.0
	_viewport.add_child(_camera)
	# No underwater caustics inside UI portraits (a frozen pattern looks like smudges).
	for mi in _meshes(_pivot):
		if mi.material_override:
			mi.material_override = Toon.without_caustics(mi.material_override)
		else:
			for i in mi.mesh.get_surface_count():
				var mat := mi.get_active_material(i)
				if mat and Toon.without_caustics(mat) != mat:
					mi.set_surface_override_material(i, Toon.without_caustics(mat))
	_frame()
	if not _parts.is_empty():
		Squads.aim_ahead(_parts)


## Fits the camera around everything that was built.
func _frame() -> void:
	var box := AABB()
	var first := true
	for mi in _meshes(_pivot):
		var local := mi.get_aabb()
		var world_box: AABB = mi.global_transform * local
		if first:
			box = world_box
			first = false
		else:
			box = box.merge(world_box)
	if first:
		box = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	var center := box.get_center()
	var r := maxf(box.size.y * 0.55, maxf(box.size.x, box.size.z) * 0.5)
	var dist := r / tan(deg_to_rad(_camera.fov) * 0.5) * 1.05
	_camera.position = center + Vector3(0, 0.12, 1.0).normalized() * dist
	_camera.look_at(center, Vector3.UP)


func _meshes(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for child in node.get_children():
		if child is MeshInstance3D and child.visible and child.mesh:
			out.append(child)
		out.append_array(_meshes(child))
	return out

