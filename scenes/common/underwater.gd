class_name Underwater
extends Node3D
## Builds underwater sets for an era and keeps them moving: water fog and glow,
## sunlight with caustics, slanted sunbeams, rippled sand, layered rock
## formations, lush swaying kelp and sea grass, schools of fish, drifting
## plankton, rising bubbles and a soft deep-water vignette.
##   Underwater.create_arena(parent, era)            the open battlefield (see Arena)
##   Underwater.create_hub(parent, era, radius)      the lobby plaza
##   Underwater.create(parent, era, x_from, x_to)    a plain strip of scenery

const SKY_SHADER := preload("res://shaders/water_sky.gdshader")
const SHAFT_SHADER := preload("res://shaders/light_shaft.gdshader")
const GRASS_SHADER := preload("res://shaders/seagrass.gdshader")
const VIGNETTE_SHADER := preload("res://shaders/vignette.gdshader")

static var _blade: ArrayMesh
static var _speck: QuadMesh

var _swayers: Array[Node3D] = []
var _sway_phase: Array[float] = []
var _shafts: Array[MeshInstance3D] = []
var _shaft_tilt: Array[float] = []
var _time := 0.0
var _rng := RandomNumberGenerator.new()


static func create(parent: Node, era_index: int, x_from: float, x_to: float, seed_value := 7) -> Underwater:
	var set_node := Underwater.new()
	set_node.name = "Underwater"
	parent.add_child(set_node)
	var era: Dictionary = GameData.ERAS[era_index]
	set_node._rng.seed = seed_value
	set_node._environment(era)
	set_node._floor(era, Vector3((x_from + x_to) * 0.5, 0, -10), Vector2(160, 90))
	set_node._scatter_strip(era, x_from, x_to)
	set_node._add_bubbles(Vector3((x_from + x_to) * 0.5, 0.1, -1.0), Vector3((x_to - x_from) * 0.5 + 6.0, 0.2, 5.0))
	return set_node


## The lobby: a round sandy plaza of `radius` with the era's scenery all around
## (kept low in front, toward +Z, so the camera can see the avatar).
static func create_hub(parent: Node, era_index: int, radius: float, seed_value := 7) -> Underwater:
	var set_node := Underwater.new()
	set_node.name = "Underwater"
	parent.add_child(set_node)
	var era: Dictionary = GameData.ERAS[era_index]
	set_node._rng.seed = seed_value
	set_node._environment(era)
	set_node._floor(era, Vector3(0, 0, -10), Vector2(160, 120))
	set_node._plaza(era, radius)
	set_node._scatter_ring(era, radius)
	set_node._hub_life(era, radius)
	set_node._add_bubbles(Vector3(0, 0.1, -2.0), Vector3(radius + 6.0, 0.2, radius), 110)
	return set_node


## The battlefield (see Arena): rolling sand with reef outcrops, ringed by
## props, kelp forests and dunes that fade into the water on every side.
static func create_arena(parent: Node, era_index: int, seed_value := 7) -> Underwater:
	var set_node := Underwater.new()
	set_node.name = "Underwater"
	parent.add_child(set_node)
	var era: Dictionary = GameData.ERAS[era_index]
	set_node._rng.seed = seed_value
	set_node._environment(era, 22.0, 90.0)
	set_node._terrain(era)
	set_node._outcrops(era)
	set_node._scatter_arena(era)
	set_node._arena_life(era)
	var mid := Arena.center()
	set_node._add_bubbles(mid + Vector3(0, 0.1, 0), Vector3(Arena.size().x * 0.5 + 6.0, 0.2, Arena.size().y * 0.5 + 6.0), 120 if lite() else 200)
	return set_node


func _process(delta: float) -> void:
	_time += delta
	for i in _swayers.size():
		var ph := _sway_phase[i]
		_swayers[i].rotation = Vector3(sin(_time * 0.9 + ph) * 0.06, 0.0, sin(_time * 1.1 + ph * 1.3) * 0.1)
	for i in _shafts.size():
		_shafts[i].rotation.z = _shaft_tilt[i] + sin(_time * 0.23 + i * 1.7) * 0.035


# --- Building blocks -----------------------------------------------------------------------

## Water fog from fog_from to fog_to metres away (the battlefield sees further than the lobby).
func _environment(era: Dictionary, fog_from := 16.0, fog_to := 62.0) -> void:
	var water: Color = era.water
	var env := Environment.new()
	# Looking up: open water brightening toward the sunlit surface far above.
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = SKY_SHADER
	sky_mat.set_shader_parameter("deep", (era.deep as Color).lerp(water, 0.35))
	sky_mat.set_shader_parameter("water", water.darkened(0.15))
	sky_mat.set_shader_parameter("surface", (era.shallow as Color).lerp(Color.WHITE, 0.35))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.background_color = water.darkened(0.15)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = water.lightened(0.55)
	env.ambient_light_energy = 0.44 if lite() else 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	# Depth fog: nearby things stay crisp, distant ones melt into the water.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = (era.water as Color).lerp(era.fog, 0.3)
	env.fog_density = 0.8
	env.fog_depth_begin = fog_from
	env.fog_depth_end = fog_to
	env.fog_sky_affect = 0.45
	# Soft bloom on the brightest things: sunbeams, caustic glints, neon, plasma.
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 0.8 if era.get("glow", false) else 1.35
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.set_glow_level(0, 0.0)
	env.set_glow_level(2, 1.0)
	env.set_glow_level(4, 0.6)
	# A little extra punch for the pastel colours.
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.12
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	# Far scenery softly out of focus: a little diorama feel, and the busy
	# background stays behind the action. (The web renderer can't blur.)
	if not lite():
		var attrs := CameraAttributesPractical.new()
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = fog_from + 8.0
		attrs.dof_blur_far_transition = 16.0
		attrs.dof_blur_amount = 0.07
		world_env.camera_attributes = attrs
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.05, 0.35, 0.0)
	sun.light_color = Color(0.94, 1.0, 1.0)
	sun.light_energy = 0.88
	sun.shadow_enabled = true
	sun.shadow_bias = 0.06
	sun.shadow_normal_bias = 1.5
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 50.0
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	add_child(sun)
	_vignette(era)


## Corners sink softly into the era's deep-water colour (drawn under the HUD).
func _vignette(era: Dictionary) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 0
	var rect := ColorRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	mat.set_shader_parameter("deep", (era.deep as Color).darkened(0.2))
	mat.set_shader_parameter("strength", 0.4)
	rect.material = mat
	layer.add_child(rect)
	add_child(layer)


## Sea-floor sand: soft patches, ripples and strong caustics.
func _sand_mat(color: Color, vertex := false) -> ShaderMaterial:
	var mat := Toon.material(color, null, vertex, Color(0.72, 0.76, 0.9))
	mat.set_shader_parameter("gloss", 0.0)
	mat.set_shader_parameter("rim_strength", 0.0)
	mat.set_shader_parameter("sand_detail", 1.0)
	mat.set_shader_parameter("caustic_strength", 0.7)
	return mat


func _flat_mat(color: Color) -> ShaderMaterial:
	return _sand_mat(color)


func _floor(era: Dictionary, center: Vector3, size: Vector2) -> void:
	var plane := PlaneMesh.new()
	plane.size = size
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	ground.material_override = _sand_mat(era.floor)
	ground.position = center
	add_child(ground)


func _place(node: Node3D, pos: Vector3, yaw := 0.0, size := 1.0, sway := false) -> void:
	node.position = pos
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size
	if sway:
		var pivot := Node3D.new()
		pivot.position = pos
		add_child(pivot)
		node.position = Vector3.ZERO
		pivot.add_child(node)
		_swayers.append(pivot)
		_sway_phase.append(_rng.randf() * TAU)
	else:
		add_child(node)


## Era colours for scenery: kelp, rock, moss caps, coral sprigs and background fish.
func _palette(era: Dictionary) -> Dictionary:
	match era.id:
		"pond":
			return {"kelp": Color("8a9a4a"), "rock": Color("9a8670"), "moss": Color("8fb85a"), "sprig": Color("d9c09a"),
				"fish": [Color("c9d6a0"), Color("a9c48a")]}
		"medieval":
			return {"kelp": Color("4f9a5a"), "rock": Color("9a94a8"), "moss": Color("7fbf5a"), "sprig": Color("ff8fb4"),
				"fish": [Color("ffd25c"), Color("ffb03a")]}
		"aquarium":
			return {"kelp": Color("6fdc5a"), "rock": Color("9d8fc6"), "moss": Color("6fdc5a"), "sprig": Color("ffd25c"),
				"fish": [Color("7fd6ff"), Color("ff9fc6")]}
		"cyber":
			return {"kelp": Color("3fbfa0"), "rock": Color("4a4f80"), "moss": Color("3fbfa0"), "sprig": Color("ff6fd0"),
				"fish": [Color("3ff0ff"), Color("ff6fd0")]}
	return {"kelp": Color("6fa85a"), "rock": Color("8f8aa8"), "moss": Color("7fbf5a"), "sprig": Color("ff8fb4"),
		"fish": [Color("ffd25c"), Color("ffb03a")]}


func _formation(pal: Dictionary, pos: Vector3, size: float) -> void:
	_place(Models.rock_formation(pal.rock, pal.moss, pal.sprig, _rng.randi()), pos, _rng.randf() * TAU, size)


## One themed decoration (the era's signature pieces). `big` allows tall props.
func _era_prop(era: Dictionary, pos: Vector3, kelp_col: Color, big := true) -> void:
	var roll := _rng.randf()
	match era.id:
		"pond":
			if roll < 0.55:
				_place(Models.reed(_rng.randf_range(1.4, 2.6) if big else 1.0, _rng.randi()), pos, _rng.randf() * TAU, 1.0, true)
			elif roll < 0.8:
				_place(Models.ammonite(Color("d9c09a")), pos, _rng.randf() * TAU, _rng.randf_range(0.6, 1.1))
			else:
				_place(Models.kelp(_rng.randf_range(1.2, 2.4), kelp_col, _rng.randi()), pos, 0.0, 1.0, true)
		"medieval":
			var banners := [Color("e0505e"), Color("58d6c2"), Color("a98bff"), Color("ffb03a")]
			var corals := [Color("ff7aa6"), Color("ffa35c"), Color("b48cff")]
			if roll < 0.14 and big:
				_place(Models.stone_tower(Color("b4aec4")), pos, _rng.randf() * TAU, _rng.randf_range(0.8, 1.15))
			elif roll < 0.34:
				_place(Models.banner(banners[_rng.randi() % banners.size()]), pos, _rng.randf_range(-0.5, 0.5), _rng.randf_range(0.8, 1.1) if big else 0.6)
			elif roll < 0.6:
				_place(Models.coral(corals[_rng.randi() % corals.size()], _rng.randi()), pos, _rng.randf() * TAU, _rng.randf_range(0.8, 1.3))
			elif roll < 0.72:
				_place(Models.chest(), pos, _rng.randf() * TAU, _rng.randf_range(0.9, 1.2))
			else:
				_place(Models.kelp(_rng.randf_range(1.2, 2.4), kelp_col, _rng.randi()), pos, 0.0, 1.0, true)
		"aquarium":
			var plastic := [Color("ff8fb4"), Color("7fe0e8"), Color("ffd25c"), Color("b48cff")]
			if roll < 0.18:
				_place(Models.air_stone_prop(), pos, _rng.randf() * TAU)
			elif roll < 0.5:
				_place(Models.coral(plastic[_rng.randi() % plastic.size()], _rng.randi()), pos, _rng.randf() * TAU, _rng.randf_range(0.8, 1.3))
			elif roll < 0.62:
				_place(Models.chest(), pos, _rng.randf() * TAU, _rng.randf_range(0.9, 1.2))
			else:
				_place(Models.kelp(_rng.randf_range(1.4, 2.8), kelp_col, _rng.randi()), pos, 0.0, 1.0, true)
		"cyber":
			var neon := [Color("3ff0ff"), Color("ff6fd0"), Color("b48cff")]
			if roll < 0.45:
				_place(Models.neon_pillar(neon[_rng.randi() % neon.size()]), pos, 0.0, _rng.randf_range(0.8, 1.3) if big else 0.6)
			else:
				_place(Models.kelp(_rng.randf_range(1.2, 2.2), kelp_col, _rng.randi()), pos, 0.0, 1.0, true)


# --- Life & light: sunbeams, sea grass, fish, plankton ---------------------------------------

## Slanted sunbeams from the surface at [x, z, width] spots.
func _light_shafts(era: Dictionary, spots: Array) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SHAFT_SHADER
	mat.set_shader_parameter("color", (era.shallow as Color).lerp(Color.WHITE, 0.55))
	mat.set_shader_parameter("intensity", 0.18 if era.get("glow", false) else 0.3)
	for s in spots:
		var quad := QuadMesh.new()
		quad.size = Vector2(float(s[2]), 16.0)
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(float(s[0]), 7.0, float(s[1]))
		var tilt := -0.32 + _rng.randf_range(-0.06, 0.06)
		mi.rotation = Vector3(0.0, _rng.randf_range(-0.2, 0.2), tilt)
		mi.set_instance_shader_parameter(&"phase", _rng.randf() * TAU)
		add_child(mi)
		_shafts.append(mi)
		_shaft_tilt.append(tilt)


## One curved, tapering grass blade, 1 unit tall (UV.y = 0 root .. 1 tip).
static func _blade_mesh() -> ArrayMesh:
	if _blade:
		return _blade
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var segs := 4
	for i in segs + 1:
		var f := float(i) / segs
		var w := 0.045 * (1.0 - f) + 0.006
		var bend := f * f * 0.16
		for side: float in [-1.0, 1.0]:
			verts.append(Vector3(w * side, f, bend))
			normals.append(Vector3(0, 0.35, 1).normalized())
			uvs.append(Vector2(0.5 + side * 0.5, f))
	for i in segs:
		var a := i * 2
		indices.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	_blade = ArrayMesh.new()
	_blade.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _blade


## Tufts of swaying sea grass. patches = [[Vector3 center, radius, tufts, max height], ...].
func _seagrass(era: Dictionary, patches: Array) -> void:
	var pal := _palette(era)
	var xforms: Array[Transform3D] = []
	var tints: Array[Color] = []
	for p in patches:
		var center: Vector3 = p[0]
		for t in int(p[2]):
			var a := _rng.randf() * TAU
			var tuft := center + Vector3(cos(a), 0, sin(a)) * sqrt(_rng.randf()) * float(p[1])
			var tint := Color.WHITE.lerp(Color(0.8, 0.9, 0.75), _rng.randf())
			for k in _rng.randi_range(4, 7):
				var yaw := _rng.randf() * TAU
				var h := _rng.randf_range(0.45, 1.0) * float(p[3])
				var lean := Basis(Vector3(cos(yaw), 0, sin(yaw)), _rng.randf_range(-0.25, 0.25))
				var b := lean * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(1.0, h, 1.0))
				var off := Vector3(_rng.randf_range(-0.08, 0.08), 0, _rng.randf_range(-0.08, 0.08))
				xforms.append(Transform3D(b, tuft + off))
				tints.append(tint)
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.instance_count = xforms.size()
	mm.mesh = _blade_mesh()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, tints[i])
	var mat := ShaderMaterial.new()
	mat.shader = GRASS_SHADER
	var kelp: Color = pal.kelp
	mat.set_shader_parameter("root_color", kelp.darkened(0.35))
	mat.set_shader_parameter("tip_color", kelp.lightened(0.3))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _fish_school(era: Dictionary, pos: Vector3, mode: String, count: int, speed: float, direction: float, extent := Vector2.ZERO) -> void:
	var school := FishSchool.new()
	school.count = count
	school.colors = _palette(era).fish
	school.mode = mode
	school.speed = speed
	school.direction = direction
	if mode == "loop":
		school.radius = extent.x
	else:
		school.x_from = extent.x
		school.x_to = extent.y
	school.position = pos
	add_child(school)


## Slowly drifting specks of plankton ("marine snow") catching the light.
func _add_snow(center: Vector3, extents: Vector3, amount := 220) -> void:
	if _speck == null:
		var tex := GradientTexture2D.new()
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 32
		tex.height = 32
		var grad := Gradient.new()
		grad.set_color(0, Color(1, 1, 1, 1))
		grad.set_color(1, Color(1, 1, 1, 0))
		tex.gradient = grad
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		mat.albedo_texture = tex
		mat.albedo_color = Color(0.95, 1.0, 1.0, 0.55)
		mat.vertex_color_use_as_albedo = true
		_speck = QuadMesh.new()
		_speck.size = Vector2(0.07, 0.07)
		_speck.material = mat
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 16.0
	particles.preprocess = 16.0
	particles.visibility_aabb = AABB(-extents - Vector3(0, 2, 0), extents * 2.0 + Vector3(0, 4, 0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0.4, -0.3, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.03
	pm.initial_velocity_max = 0.12
	pm.gravity = Vector3(0.02, -0.015, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color(1, 1, 1, 1))
	fade.add_point(0.85, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	particles.process_material = pm
	particles.draw_pass_1 = _speck
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position = center
	add_child(particles)


## Sunbeams, sea grass, fish and plankton around the lobby plaza.
func _hub_life(era: Dictionary, radius: float) -> void:
	var spots := []
	for i in 9:
		spots.append([_rng.randf_range(-radius - 2.0, radius + 2.0), _rng.randf_range(-radius - 3.0, 1.0), _rng.randf_range(1.5, 3.2)])
	_light_shafts(era, spots)
	var patches := []
	var a := 0.0
	while a < TAU:
		var r := radius + _rng.randf_range(-0.4, 2.6)
		var p := Vector3(cos(a) * r, 0, sin(a) * r * 0.9)
		patches.append([p, _rng.randf_range(0.4, 0.9), _rng.randi_range(2, 4), 0.55 if p.z > radius * 0.35 else 0.95])
		a += _rng.randf_range(0.18, 0.34)
	_seagrass(era, patches)
	_fish_school(era, Vector3(0, 4.5, -2.0), "loop", 14, 1.2, 1.0, Vector2(radius + 6.0, 0))
	_fish_school(era, Vector3(0, 6.0, -6.0), "loop", 10, 1.0, -1.0, Vector2(radius + 10.0, 0))
	_add_snow(Vector3(0, 3.0, -2.0), Vector3(radius + 6.0, 3.5, radius + 4.0), 260)


# --- Battlefield arena ---------------------------------------------------------------------

## True on the lighter web/Compatibility renderer: less scenery, no depth of field.
static func lite() -> bool:
	return RenderingServer.get_current_rendering_method() == "gl_compatibility"


func _vertex_mat() -> ShaderMaterial:
	return _sand_mat(Color.WHITE, true)


func _at(x: float, z: float, sink := 0.04) -> Vector3:
	return Vector3(x, Arena.height(x, z) - sink, z)


## How far (x, z) lies outside the arena's rectangle (0 inside).
func _outside(x: float, z: float) -> float:
	return maxf(maxf(Arena.MIN.x - x, x - Arena.MAX.x), maxf(Arena.MIN.y - z, z - Arena.MAX.y))


## The rolling sea floor: lighter, warmer sand toward the shoreline, pale on the
## hill tops, darker in the hollows and on the dunes beyond the arena.
func _terrain(era: Dictionary) -> void:
	# (The web renderer has a softer glow, so it skips the toning down.)
	var floor_col: Color = (era.floor as Color).darkened(0.0 if lite() else 0.08)
	var sand_col: Color = (era.sand as Color).darkened(0.0 if lite() else 0.1)
	var step := 1.25
	var x0 := Arena.MIN.x - 46.0
	var z0 := Arena.MIN.y - 40.0
	var nx := int(ceil((Arena.size().x + 92.0) / step))
	var nz := int(ceil((Arena.size().y + 80.0) / step))
	var heights := PackedFloat32Array()
	heights.resize((nx + 1) * (nz + 1))
	for j in nz + 1:
		for i in nx + 1:
			heights[j * (nx + 1) + i] = Arena.height(x0 + i * step, z0 + j * step)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for j in nz + 1:
		for i in nx + 1:
			var x := x0 + i * step
			var z := z0 + j * step
			var h := heights[j * (nx + 1) + i]
			var hl := heights[j * (nx + 1) + maxi(i - 1, 0)]
			var hr := heights[j * (nx + 1) + mini(i + 1, nx)]
			var hd := heights[maxi(j - 1, 0) * (nx + 1) + i]
			var hu := heights[mini(j + 1, nz) * (nx + 1) + i]
			verts.append(Vector3(x, h, z))
			normals.append(Vector3(hl - hr, 2.0 * step, hd - hu).normalized())
			var bump := h - Arena.SHORE_RISE * smoothstep(8.0, 46.0, x)
			var col := floor_col.lerp(sand_col, smoothstep(8.0, 56.0, x))
			col = col.lerp(Color.WHITE, clampf(bump * 0.1, 0.0, 0.1)).darkened(clampf(-bump * 0.12, 0.0, 0.12))
			col = col.darkened(clampf(_outside(x, z) / 40.0, 0.0, 0.2))
			colors.append(col)
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			var b := a + nx + 1
			indices.append_array([a, a + 1, b, a + 1, b + 1, b])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var ground := MeshInstance3D.new()
	ground.name = "Terrain"
	ground.mesh = mesh
	var mat := _vertex_mat()
	# Seen from above, full-strength caustics wash the whole floor out.
	mat.set_shader_parameter("caustic_strength", 0.5)
	ground.material_override = mat
	add_child(ground)


## A reef outcrop on every obstacle, ringed with a little kelp. They stay low
## (wide rather than tall) so the camera can see the fighting over them.
func _outcrops(era: Dictionary) -> void:
	var pal := _palette(era)
	for k in Arena.OBSTACLES.size():
		var o: Array = Arena.OBSTACLES[k]
		var c: Vector2 = o[0]
		var r: float = o[1]
		var rock := Models.outcrop(pal.rock, pal.moss, pal.sprig, _rng.randi())
		_place(rock, _at(c.x, c.y, 0.15), _rng.randf() * TAU, r / 1.1)
		rock.scale.y = 0.7 + 0.22 * r
		for i in _rng.randi_range(1, 2):
			var a := _rng.randf() * TAU
			var p := c + Vector2(cos(a), sin(a)) * r * _rng.randf_range(0.7, 0.95)
			_place(Models.kelp(_rng.randf_range(1.2, 2.0), pal.kelp, _rng.randi()), _at(p.x, p.y), _rng.randf() * TAU, 1.0, true)


## A random free spot inside the arena (away from bases and outcrops), or null.
func _free_spot(pad: float) -> Variant:
	for attempt in 12:
		var x := _rng.randf_range(Arena.MIN.x + 1.0, Arena.MAX.x - 1.0)
		var z := _rng.randf_range(Arena.MIN.y + 1.0, Arena.MAX.y - 1.0)
		if Arena.blocked(x, z, 0.3, pad + 1.8):
			continue
		return Vector2(x, z)
	return null


## A point on a ring `out` metres outside the arena's rectangle, at `t` (0..1) around it.
func _around(t: float, out: float) -> Vector2:
	var w := Arena.size().x + out * 2.0
	var h := Arena.size().y + out * 2.0
	var d := fposmod(t, 1.0) * (w + h) * 2.0
	var lo := Arena.MIN - Vector2(out, out)
	if d < w:
		return lo + Vector2(d, 0)
	d -= w
	if d < h:
		return lo + Vector2(w, d)
	d -= h
	if d < w:
		return lo + Vector2(w - d, h)
	d -= w
	return lo + Vector2(0, h - d)


func _scatter_arena(era: Dictionary) -> void:
	var pal := _palette(era)
	var density := 0.6 if lite() else 1.0
	# Low bits and bobs out on the field.
	for i in int(34 * density):
		var spot = _free_spot(0.4)
		if spot == null:
			continue
		var p := _at(spot.x, spot.y, 0.02)
		var roll := _rng.randf()
		if roll < 0.35:
			_place(Models.starfish(Color("ffa35c") if era.id != "cyber" else Color("ff6fd0")), p, _rng.randf() * TAU, _rng.randf_range(0.8, 1.3))
		elif roll < 0.7:
			var s := snappedf(_rng.randf_range(0.18, 0.4), 0.05)
			_place(Models.rock(Vector3(s, s * 0.7, s * 0.9), pal.rock.lerp(era.sand, 0.3)), p, _rng.randf() * TAU)
		else:
			_low_prop(era, p)
	# Just past the edge: the era's signature props, kelp and boulders.
	var t := 0.0
	while t < 1.0:
		var q := _around(t, _rng.randf_range(1.2, 6.0))
		var p := _at(q.x, q.y)
		var roll := _rng.randf()
		if roll < 0.45:
			_era_prop(era, p, pal.kelp)
		elif roll < 0.78:
			_place(Models.kelp(_rng.randf_range(2.0, 4.0), pal.kelp, _rng.randi()), p, _rng.randf() * TAU, 1.0, true)
		else:
			_formation(pal, p, _rng.randf_range(0.6, 1.1))
		t += _rng.randf_range(0.009, 0.016) / density
	# Up on the dunes: big formations with kelp forests, fading into the water.
	t = 0.0
	while t < 1.0:
		var q := _around(t, _rng.randf_range(10.0, 20.0))
		_formation(pal, _at(q.x, q.y, 0.3), _rng.randf_range(2.0, 3.6))
		if _rng.randf() < 0.8:
			var k := q + Vector2(_rng.randf_range(-2.5, 2.5), _rng.randf_range(-2.5, 2.5))
			_place(Models.kelp(_rng.randf_range(4.5, 7.0), pal.kelp, _rng.randi()), _at(k.x, k.y), _rng.randf() * TAU, 1.0, true)
		t += _rng.randf_range(0.022, 0.034) / density


## Sunbeams, sea grass, fish and plankton over the battlefield.
func _arena_life(era: Dictionary) -> void:
	var lo := Arena.MIN - Vector2(6, 6)
	var hi := Arena.MAX + Vector2(6, 6)
	var spots := []
	for i in (12 if lite() else 18):
		spots.append([_rng.randf_range(lo.x, hi.x), _rng.randf_range(lo.y, hi.y), _rng.randf_range(1.6, 3.6)])
	_light_shafts(era, spots)
	var patches := []
	for i in (40 if lite() else 64):
		var spot = _free_spot(0.2)
		if spot != null:
			var p: Vector2 = spot
			patches.append([_at(p.x, p.y, 0.0), _rng.randf_range(0.3, 0.8), _rng.randi_range(1, 3), _rng.randf_range(0.45, 0.8)])
	var t := 0.0
	while t < 1.0:
		var q := _around(t, _rng.randf_range(0.3, 3.0))
		patches.append([_at(q.x, q.y, 0.0), _rng.randf_range(0.5, 1.0), _rng.randi_range(2, 4), 1.0])
		t += _rng.randf_range(0.008, 0.014)
	_seagrass(era, patches)
	var mid := Arena.center()
	_fish_school(era, mid + Vector3(0, 6.5, 0), "loop", 16, 1.3, 1.0, Vector2(26.0, 0))
	_fish_school(era, mid + Vector3(0, 4.8, 0), "loop", 10, 1.0, -1.0, Vector2(17.0, 0))
	_fish_school(era, Vector3(0, mid.y + 5.5, Arena.MIN.y - 9.0), "line", 14, 0.9, 1.0, Vector2(Arena.MIN.x - 30.0, Arena.MAX.x + 30.0))
	var half := Vector3(Arena.size().x * 0.5 + 8.0, 3.5, Arena.size().y * 0.5 + 8.0)
	_add_snow(mid + Vector3(0, 3.0, 0), half, 260 if lite() else 420)


## Something small (never tall enough to hide the army).
func _low_prop(era: Dictionary, pos: Vector3) -> void:
	match era.id:
		"pond":
			_place(Models.ammonite(Color("d9c09a")), pos, _rng.randf() * TAU, _rng.randf_range(0.35, 0.55))
		"medieval":
			var cols := [Color("ff7aa6"), Color("ffa35c"), Color("b48cff")]
			_place(Models.coral(cols[_rng.randi() % cols.size()], _rng.randi()), pos, _rng.randf() * TAU, _rng.randf_range(0.45, 0.65))
		"aquarium":
			var pastel := [Color("b48cff"), Color("7fe0e8"), Color("ff8fb4"), Color("ffd25c")]
			_place(Models.rock(Vector3(0.18, 0.12, 0.16), pastel[_rng.randi() % pastel.size()]), pos, _rng.randf() * TAU)
		_:
			_place(Models.starfish(Color("ff6fd0")), pos, _rng.randf() * TAU, _rng.randf_range(0.8, 1.2))


# --- Lobby -------------------------------------------------------------------------------------

## A lighter sandy disc with a pebble border, for the lobby.
func _plaza(era: Dictionary, radius: float) -> void:
	var sand: Color = (era.sand as Color).lerp(era.floor, 0.4)
	var disc := MeshInstance3D.new()
	disc.mesh = MeshKit.to_mesh([[MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0), Vector2(radius, 0.0), Vector2(radius, 0.012),
		Vector2(0, 0.012)]), Color.WHITE, 48), _sand_mat(sand)]])
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(disc)
	var pal := _palette(era)
	var a := 0.0
	while a < TAU:
		var r := radius + _rng.randf_range(-0.1, 0.25)
		var s := snappedf(_rng.randf_range(0.14, 0.26), 0.04)
		_place(Models.rock(Vector3(s, s * 0.7, s), pal.rock.lerp(era.sand, 0.3)), Vector3(cos(a) * r, 0, sin(a) * r), _rng.randf() * TAU)
		a += _rng.randf_range(0.08, 0.16)


## Scenery in a ring around the lobby plaza.
func _scatter_ring(era: Dictionary, radius: float) -> void:
	var pal := _palette(era)
	var a := 0.0
	while a < TAU:
		var r := radius + _rng.randf_range(1.2, 4.0)
		var pos := Vector3(cos(a) * r, 0, sin(a) * r * 0.85)
		if pos.z > radius * 0.35:
			# In front of the camera: only low things.
			if _rng.randf() < 0.5:
				_low_prop(era, pos)
			else:
				var s := snappedf(_rng.randf_range(0.25, 0.5), 0.05)
				_place(Models.rock(Vector3(s, s * 0.7, s * 0.9), pal.rock), pos, _rng.randf() * TAU)
		else:
			var roll := _rng.randf()
			if roll < 0.45:
				_era_prop(era, pos, pal.kelp)
			elif roll < 0.75:
				_place(Models.kelp(_rng.randf_range(2.2, 4.2), pal.kelp, _rng.randi()), pos, _rng.randf() * TAU, 1.0, true)
			else:
				_formation(pal, pos, _rng.randf_range(0.8, 1.4))
		a += _rng.randf_range(0.18, 0.32)
	# Far back: big formations with tall kelp fading into the water.
	var x := -34.0
	while x < 34.0:
		var z := _rng.randf_range(-32.0, -21.0)
		_formation(pal, Vector3(x, 0, z), _rng.randf_range(2.2, 3.8))
		if _rng.randf() < 0.8:
			_place(Models.kelp(_rng.randf_range(4.5, 7.5), pal.kelp, _rng.randi()), Vector3(x + 1.0, 0, z + 2.5), _rng.randf() * TAU, 1.0, true)
		x += _rng.randf_range(3.5, 5.5)


func _scatter_strip(era: Dictionary, x_from: float, x_to: float) -> void:
	var pal := _palette(era)
	var x := x_from - 8.0
	while x < x_to + 8.0:
		var z := _rng.randf_range(-9.0, -4.0)
		_formation(pal, Vector3(x, 0, z), _rng.randf_range(0.8, 1.8))
		_place(Models.kelp(_rng.randf_range(2.0, 4.5), pal.kelp, _rng.randi()), Vector3(x + _rng.randf_range(-1.0, 1.0), 0, z + 1.2), 0.0, 1.0, true)
		x += _rng.randf_range(1.8, 3.2)
	x = x_from - 7.0
	while x < x_to + 8.0:
		_era_prop(era, Vector3(x, 0, _rng.randf_range(-3.6, -1.8)), pal.kelp)
		x += _rng.randf_range(1.6, 2.8)


func _add_bubbles(center: Vector3, extents: Vector3, amount := 70) -> void:
	var particles := GPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 7.0
	particles.preprocess = 7.0
	particles.visibility_aabb = AABB(-extents - Vector3(0, 2, 0), extents * 2.0 + Vector3(0, 14, 0))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = extents
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 8.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0, 0.05, 0)
	pm.scale_min = 0.4
	pm.scale_max = 1.3
	particles.process_material = pm
	particles.draw_pass_1 = Models.bubble_mesh(0.06)
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.position = center
	add_child(particles)
