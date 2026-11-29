extends SceneTree
## Builds the 3D axolotl hero, its weapons and projectiles from code and saves
## them as ordinary meshes / materials / scenes you can open in the editor.
##
## Re-run after changing shapes or colours in here:
##   "C:\Program Files\Godot\Godot_v4.7.1-stable_win64.exe" --headless --path . --script res://tools/build_axolotl.gd
## Note: re-running overwrites the generated files (hand edits to them are lost).
##
## Outputs:
##   res://assets/materials/*.tres          (tweak colours here, or in the palette below)
##   res://assets/models/axolotl/*.res, res://assets/models/weapons/*.res
##   res://scenes/characters/axolotl_model.tscn   (animated by axolotl_rig.gd)
##   res://scenes/weapons/{blaster,rifle,grenade,bubble_bullet}.tscn

const MK := preload("res://scenes/common/mesh_kit.gd")
const ToonLib := preload("res://scenes/common/toon.gd")
const BUBBLE_SHADER := preload("res://shaders/bubble.gdshader")

const MODEL_DIR := "res://assets/models/"
const MAT_DIR := "res://assets/materials/"

# --- Palette ---------------------------------------------------------------------
const SKIN := Color("ffc0d4")
const BELLY := Color("ffe4ee")
const FIN := Color("ffe0eb")
const BLUSH := Color("ff8fb4")
const FRECKLE := Color("f095b6")
const GILL_TIP := Color("ffa3c6")
const GILL_BASE := Color("ff4d8d")
const BANDANA := Color("58d6c2")
const EYE := Color("2b1631")
const EYE_GLINT := Color("8a5a9e")
const LINE := Color("6e2448")
const MOUTH := Color("7a2348")
const TONGUE := Color("ff7fa8")
const OUTLINE_SKIN := Color("b04f78")
const OUTLINE_GILL := Color("a8325f")
const OUTLINE_TEAL := Color("23877b")
const OUTLINE_PROP := Color("5b3350")
const ORANGE := Color("ffb648")
const TEAL := Color("45c6cf")
const PINK := Color("ff8fb0")
const LAVENDER := Color("a99cff")
const PLUM := Color("5b3350")
const GREEN := Color("8ad870")
const DARK_GREEN := Color("4fa64a")
const YELLOW := Color("ffcc4d")

# --- Proportions (metres; the axolotl faces +Z, feet at y = 0) ------------------
const HIPS_Y := 0.22
const NECK := Vector3(0.0, 0.32, 0.0)        # head pivot, relative to the hips
const HEAD_C := Vector3(0.0, 0.25, 0.03)     # head centre, relative to the neck
const HEAD_R := Vector3(0.39, 0.25, 0.30)
## The gun arm points this far below level; the weapon socket tilts the gun
## back up by the same amount so the barrel stays level. Keep in sync with
## GUN_ARM_DROP in axolotl.gd.
const GUN_ARM_DROP := 0.35
const HEAD_E := 0.88                          # < 1 = slightly boxy "bun" head
const TORSO_PROFILE := [                      # (radius, height) around the hips
	Vector2(0.0, -0.10), Vector2(0.10, -0.095), Vector2(0.165, -0.065), Vector2(0.198, -0.01),
	Vector2(0.205, 0.06), Vector2(0.19, 0.14), Vector2(0.16, 0.22), Vector2(0.125, 0.29),
	Vector2(0.085, 0.345), Vector2(0.0, 0.37)]
const TORSO_DEPTH := 0.88                     # front-to-back squash of the body

var mats := {}
var flash_mesh: ArrayMesh


func _init() -> void:
	for dir: String in [MODEL_DIR + "axolotl", MODEL_DIR + "weapons", MAT_DIR]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	_make_materials()
	var weapons := _build_weapons()
	_build_axolotl(weapons)
	print("Axolotl build finished.")
	quit()


# --- Materials -------------------------------------------------------------------

func _make_materials() -> void:
	var ol_skin: Material = _save(ToonLib.outline(OUTLINE_SKIN, 2.6), MAT_DIR + "outline_skin.tres")
	var ol_gill: Material = _save(ToonLib.outline(OUTLINE_GILL, 1.8), MAT_DIR + "outline_gill.tres")
	var ol_teal: Material = _save(ToonLib.outline(OUTLINE_TEAL, 2.4), MAT_DIR + "outline_teal.tres")
	var ol_prop: Material = _save(ToonLib.outline(OUTLINE_PROP, 2.4), MAT_DIR + "outline_prop.tres")

	var skin_shade := Color(0.7, 0.5, 0.7)
	mats.skin = _save(ToonLib.material(SKIN, ol_skin, false, skin_shade), MAT_DIR + "axolotl_skin.tres")
	# Blush + freckles: skin colour tinted by vertex colours, no outline.
	mats.cheek = _save(ToonLib.material(SKIN, null, true, skin_shade), MAT_DIR + "axolotl_cheeks.tres")
	mats.belly = _save(ToonLib.material(BELLY, ol_skin, false, skin_shade), MAT_DIR + "axolotl_belly.tres")
	mats.fin = _save(ToonLib.material(FIN, ol_skin, false, skin_shade), MAT_DIR + "axolotl_fin.tres")
	mats.gill = _save(ToonLib.material(GILL_TIP, ol_gill, true, Color(0.72, 0.5, 0.7)), MAT_DIR + "axolotl_gills.tres")
	mats.bandana = _save(ToonLib.material(BANDANA, ol_teal, false, Color(0.55, 0.72, 0.84)), MAT_DIR + "axolotl_bandana.tres")

	# Eyes are flat glossy-black buttons; the shine comes from the highlight blobs.
	mats.eye = _save(ToonLib.flat(EYE), MAT_DIR + "axolotl_eye.tres")
	mats.highlight = _save(ToonLib.flat(Color.WHITE), MAT_DIR + "eye_highlight.tres")
	var line := ToonLib.flat(Color.WHITE)
	line.vertex_color_use_as_albedo = true
	line.vertex_color_is_srgb = true
	mats.line = _save(line, MAT_DIR + "face_lines.tres")

	mats.prop = _save(ToonLib.material(Color.WHITE, ol_prop, true, Color(0.74, 0.66, 0.82)), MAT_DIR + "toy_plastic.tres")
	var glass := ShaderMaterial.new()
	glass.shader = BUBBLE_SHADER
	mats.glass = _save(glass, MAT_DIR + "bubble_glass.tres")
	var flash := ToonLib.flat(Color("fff3b0"))
	mats.flash = _save(flash, MAT_DIR + "muzzle_flash.tres")


# --- Weapons ---------------------------------------------------------------------

func _build_weapons() -> Dictionary:
	var flash_part := MK.ellipsoid(Vector3(0.05, 0.05, 0.09), Vector3.ZERO, Color.WHITE, 8, 12)
	flash_mesh = _save_mesh("weapons/muzzle_flash", [[flash_part, mats.flash]])

	var bullet := _build_bullet()
	var grenade := _build_grenade()
	var blaster := _build_gun("blaster", "Blaster", _blaster_parts(), Vector3(0, 0.075, 0.235), {
		"display_name": "Bubble Blaster", "bullet_scene": bullet, "fire_interval": 0.16,
		"bullet_speed": 14.0, "damage": 1.0, "spread_degrees": 4.0, "recoil_strength": 1.0})
	var rifle := _build_gun("rifle", "Rifle", _rifle_parts(), Vector3(0, 0.075, 0.4), {
		"display_name": "Bubble Rifle", "bullet_scene": bullet, "fire_interval": 0.3,
		"bullet_speed": 20.0, "bullet_range": 18.0, "damage": 3.0, "spread_degrees": 1.0,
		"recoil_strength": 1.4})
	return {"blaster": blaster, "rifle": rifle, "grenade": grenade[0], "grenade_mesh": grenade[1]}


func _rod(a: Vector3, b: Vector3, r: float, color: Color, sides := 14, cap := 1.0) -> MK.Part:
	return MK.tube(PackedVector3Array([a, b]), PackedFloat32Array([r, r]), _side_for(b - a), sides,
		Vector2.ONE, PackedColorArray([color]), 4, cap)


func _side_for(dir: Vector3) -> Vector3:
	return Vector3.RIGHT if absf(dir.normalized().x) < 0.9 else Vector3.UP


func _blaster_parts() -> Array:
	var toy := MK.Part.new()
	toy.append(MK.tube(PackedVector3Array([Vector3(0, -0.055, -0.014), Vector3(0, 0.03, 0.01)]),
		PackedFloat32Array([0.03, 0.033]), Vector3.RIGHT, 12, Vector2(0.85, 1.0), PackedColorArray([PINK])))
	toy.append(_rod(Vector3(0, 0.075, -0.08), Vector3(0, 0.075, 0.11), 0.056, ORANGE, 18))
	toy.append(_rod(Vector3(0, 0.075, 0.11), Vector3(0, 0.075, 0.2), 0.032, TEAL))
	toy.append(_rod(Vector3(0, 0.075, 0.2), Vector3(0, 0.075, 0.222), 0.045, PINK, 16, 0.3))
	toy.append(_rod(Vector3(0, 0.12, 0.0), Vector3(0, 0.14, 0.0), 0.022, TEAL))
	toy.append(_rod(Vector3(-0.057, 0.088, -0.03), Vector3(-0.057, 0.088, 0.06), 0.008, Color("fff4cf"), 8))
	toy.append(_rod(Vector3(0.057, 0.088, -0.03), Vector3(0.057, 0.088, 0.06), 0.008, Color("fff4cf"), 8))
	toy.append(MK.ellipsoid(Vector3.ONE * 0.012, Vector3(0.012, 0.155, -0.008), Color.WHITE, 8, 10))
	toy.append(MK.ellipsoid(Vector3.ONE * 0.008, Vector3(-0.014, 0.17, 0.012), Color.WHITE, 8, 10))
	var glass := MK.ellipsoid(Vector3.ONE * 0.046, Vector3(0, 0.162, 0), Color.WHITE, 12, 18)
	return [toy, glass]


func _rifle_parts() -> Array:
	var toy := MK.Part.new()
	toy.append(MK.tube(PackedVector3Array([Vector3(0, 0.055, -0.25), Vector3(0, 0.07, -0.09)]),
		PackedFloat32Array([0.05, 0.04]), Vector3.RIGHT, 14, Vector2(0.7, 1.0), PackedColorArray([TEAL])))
	toy.append(MK.tube(PackedVector3Array([Vector3(0, -0.055, -0.014), Vector3(0, 0.03, 0.01)]),
		PackedFloat32Array([0.03, 0.033]), Vector3.RIGHT, 12, Vector2(0.85, 1.0), PackedColorArray([PINK])))
	toy.append(_rod(Vector3(0, 0.075, -0.1), Vector3(0, 0.075, 0.19), 0.056, ORANGE, 18))
	toy.append(MK.tube(PackedVector3Array([Vector3(0, 0.03, 0.14), Vector3(0, -0.035, 0.16)]),
		PackedFloat32Array([0.026, 0.028]), Vector3.RIGHT, 12, Vector2.ONE, PackedColorArray([PINK])))
	toy.append(_rod(Vector3(0, 0.075, 0.19), Vector3(0, 0.075, 0.36), 0.026, LAVENDER))
	toy.append(_rod(Vector3(0, 0.075, 0.36), Vector3(0, 0.075, 0.385), 0.04, PINK, 16, 0.3))
	toy.append(_rod(Vector3(0, 0.1, 0.05), Vector3(0, 0.14, 0.05), 0.016, PLUM, 8))
	toy.append(_rod(Vector3(0, 0.158, -0.03), Vector3(0, 0.158, 0.12), 0.03, TEAL, 14, 0.4))
	var glass := MK.ellipsoid(Vector3(0.024, 0.024, 0.01), Vector3(0, 0.158, 0.133), Color.WHITE, 8, 12)
	return [toy, glass]


func _build_gun(file: String, node_name: String, parts: Array, muzzle_pos: Vector3, props: Dictionary) -> PackedScene:
	var mesh := _save_mesh("weapons/" + file, [[parts[0], mats.prop], [parts[1], mats.glass]])
	var root := Node3D.new()
	root.name = node_name
	root.set_script(load("res://scenes/weapons/weapon.gd"))
	for key in props:
		root.set(key, props[key])
	_mesh_node("Model", root, mesh)
	var muzzle := Marker3D.new()
	muzzle.name = "Muzzle"
	muzzle.position = muzzle_pos
	root.add_child(muzzle)
	var flash := _mesh_node("Flash", muzzle, flash_mesh, Vector3(0, 0, 0.05))
	flash.visible = false
	flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return _save_scene(root, "res://scenes/weapons/%s.tscn" % file)


func _build_bullet() -> PackedScene:
	var bubble := MK.ellipsoid(Vector3.ONE * 0.075, Vector3.ZERO, Color.WHITE, 12, 18)
	var shine := MK.ellipsoid(Vector3(0.02, 0.02, 0.008), Vector3(-0.028, 0.035, 0.058), Color.WHITE, 8, 10)
	var mesh := _save_mesh("weapons/bubble", [[bubble, mats.glass], [shine, mats.highlight]])
	var root := Area3D.new()
	root.name = "BubbleBullet"
	root.collision_layer = 8   # player_projectiles
	root.collision_mask = 5    # world + enemies
	root.set_script(load("res://scenes/weapons/bubble_bullet.gd"))
	var model := _mesh_node("Model", root, mesh)
	model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shape := SphereShape3D.new()
	shape.radius = 0.1
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	col.shape = shape
	root.add_child(col)
	return _save_scene(root, "res://scenes/weapons/bubble_bullet.tscn")


func _grenade_part() -> MK.Part:
	var g := MK.ellipsoid(Vector3(0.055, 0.062, 0.055), Vector3.ZERO, GREEN, 14, 20)
	# Pineapple grooves.
	for i in 4:
		var th := PI / 2.0 * i
		var pts := PackedVector3Array()
		for k in 9:
			var phi := deg_to_rad(lerpf(-72.0, 72.0, k / 8.0))
			pts.append(Vector3(cos(phi) * 0.056 * cos(th), sin(phi) * 0.063, cos(phi) * 0.056 * sin(th)))
		g.append(MK.tube(pts, _same(pts.size(), 0.0055), Vector3(-sin(th), 0, cos(th)), 6, Vector2.ONE,
			PackedColorArray([DARK_GREEN])))
	g.append(_loop(Vector3.ZERO, 0.0565, Vector3.RIGHT, Vector3.BACK, 0.0055, DARK_GREEN))
	g.append(_rod(Vector3(0, 0.05, 0), Vector3(0, 0.08, 0), 0.025, YELLOW, 12, 0.4))
	g.append(MK.tube(PackedVector3Array([Vector3(0.018, 0.08, 0), Vector3(0.045, 0.074, 0),
		Vector3(0.062, 0.036, 0), Vector3(0.06, -0.006, 0)]), _same(4, 0.009), Vector3.BACK, 8,
		Vector2(1.0, 1.4), PackedColorArray([YELLOW])))
	g.append(_loop(Vector3(-0.032, 0.093, 0), 0.018, Vector3.RIGHT, Vector3.UP, 0.0055, PINK))
	return g


func _build_grenade() -> Array:
	var mesh := _save_mesh("weapons/grenade", [[_grenade_part(), mats.prop]])
	var root := Node3D.new()
	root.name = "Grenade"
	root.set_script(load("res://scenes/weapons/grenade.gd"))
	var body := _node("Body", root, Vector3(0, 0.065, 0))
	_mesh_node("Model", body, mesh)
	return [_save_scene(root, "res://scenes/weapons/grenade.tscn"), mesh]


# --- Axolotl ---------------------------------------------------------------------

func _build_axolotl(w: Dictionary) -> void:
	var profile := MK.smooth2(PackedVector2Array(TORSO_PROFILE), 3)

	# Body: pear-shaped torso, a cream belly patch and a polka-dot bandana.
	var body := MK.lathe(profile, Color.WHITE, 36, TORSO_DEPTH)
	var belly := MK.ellipsoid(Vector3(0.145, 0.15, 0.13), Vector3(0, 0.05, 0.065), Color.WHITE, 18, 28)
	var torso_mesh := _save_mesh("axolotl/torso", [[body, mats.skin], [belly, mats.belly],
		[_bandana_flap(profile), mats.bandana], [_bandana_dots(profile), mats.highlight]])

	# Big soft bun head with blush, freckles, eyes and a little smile.
	var head := MK.ellipsoid(HEAD_R, HEAD_C, Color.WHITE, 30, 44, HEAD_E)
	var cheeks := MK.Part.new()
	for side: float in [-1.0, 1.0]:
		cheeks.append(_on_head(MK.ellipsoid(Vector3(0.054, 0.031, 0.012), Vector3.ZERO, BLUSH / SKIN, 10, 16),
			side * 0.235, 0.145, -0.006))
	for f: Vector2 in [Vector2(-0.11, 0.40), Vector2(-0.075, 0.43), Vector2(0.12, 0.415)]:
		cheeks.append(_on_head(MK.ellipsoid(Vector3(0.013, 0.013, 0.005), Vector3.ZERO, FRECKLE / SKIN, 6, 10),
			f.x, f.y, -0.002))
	var head_mesh := _save_mesh("axolotl/head", [[head, mats.skin], [cheeks, mats.cheek]])

	# Big glossy button eyes: two white sparkles and a soft purple glint at the bottom.
	var ball := MK.ellipsoid(Vector3(0.056, 0.07, 0.032), Vector3.ZERO, Color.WHITE, 16, 22)
	var shine := MK.ellipsoid(Vector3(0.021, 0.021, 0.007), Vector3(-0.016, 0.026, 0.027), Color.WHITE, 8, 12)
	shine.append(MK.ellipsoid(Vector3(0.01, 0.01, 0.004), Vector3(0.019, -0.024, 0.027), Color.WHITE, 6, 10))
	var glint := MK.ellipsoid(Vector3(0.03, 0.011, 0.006), Vector3(0.0, -0.045, 0.022), EYE_GLINT, 8, 12)
	var eye_mesh := _save_mesh("axolotl/eye", [[ball, mats.eye], [shine, mats.highlight], [glint, mats.line]])
	var happy_pts := PackedVector3Array()
	for k in 7:
		var t := lerpf(-1.0, 1.0, k / 6.0)
		happy_pts.append(Vector3(0.048 * t, 0.022 - 0.036 * t * t, 0.021))
	var happy_mesh := _save_mesh("axolotl/eye_happy", [[_line(happy_pts, 0.01, true), mats.line]])
	var wince_r := _save_mesh("axolotl/eye_wince_right", [[_line(PackedVector3Array([
		Vector3(-0.035, 0.032, 0.021), Vector3(0.033, 0.0, 0.024), Vector3(-0.035, -0.032, 0.021)]), 0.01, false), mats.line]])
	var wince_l := _save_mesh("axolotl/eye_wince_left", [[_line(PackedVector3Array([
		Vector3(0.035, 0.032, 0.021), Vector3(-0.033, 0.0, 0.024), Vector3(0.035, -0.032, 0.021)]), 0.01, false), mats.line]])

	var smile_pts := PackedVector3Array()
	for k in 7:
		var t := lerpf(-1.0, 1.0, k / 6.0)
		var sp := _head_surface(0.07 * t, 0.138 - 0.024 * (1.0 - t * t))
		smile_pts.append(sp[0] + sp[1] * 0.002)
	var smile_mesh := _save_mesh("axolotl/mouth_smile", [[_line(smile_pts, 0.0088, true), mats.line]])
	var open := MK.ellipsoid(Vector3(0.042, 0.034, 0.014), Vector3.ZERO, MOUTH, 12, 16)
	open.append(MK.ellipsoid(Vector3(0.024, 0.013, 0.01), Vector3(0, -0.014, 0.007), TONGUE, 8, 12))
	var open_mesh := _save_mesh("axolotl/mouth_open", [[_on_head(open, 0.0, 0.124, -0.004), mats.line]])

	var gill_mesh := _save_mesh("axolotl/gill", [[_gill_part(), mats.gill]])

	# Stubby legs with toe beans.
	var leg := MK.smooth_tube(PackedVector3Array([Vector3(0, 0.03, 0), Vector3(0, -0.06, 0.004), Vector3(0, -0.14, 0.01)]),
		PackedFloat32Array([0.08, 0.076, 0.068]), Vector3.RIGHT, 16, Vector2.ONE, PackedColorArray(), 3)
	leg.append(MK.ellipsoid(Vector3(0.078, 0.052, 0.105), Vector3(0, -0.168, 0.035), Color.WHITE, 12, 18))
	for tx: float in [-0.042, 0.0, 0.042]:
		leg.append(MK.ellipsoid(Vector3(0.03, 0.028, 0.03), Vector3(tx, -0.19, 0.12 + (0.012 if tx == 0.0 else 0.0)),
			Color.WHITE, 8, 12))
	var leg_mesh := _save_mesh("axolotl/leg", [[leg, mats.skin]])

	# Short arms (they point down -Y from the shoulder) and round mitten hands.
	var arm := MK.smooth_tube(PackedVector3Array([Vector3(0, 0.02, 0), Vector3(0, -0.06, 0.003), Vector3(0, -0.125, 0)]),
		PackedFloat32Array([0.05, 0.047, 0.044]), Vector3.RIGHT, 14, Vector2.ONE, PackedColorArray(), 3)
	var arm_mesh := _save_mesh("axolotl/arm", [[arm, mats.skin]])
	var hand_mesh := _save_mesh("axolotl/hand", [[MK.ellipsoid(Vector3(0.058, 0.06, 0.056), Vector3.ZERO, Color.WHITE, 14, 20), mats.skin]])

	# Tail: flattened side to side, with a soft fin along the top and bottom.
	var tail_pts := PackedVector3Array([Vector3(0, 0.03, 0.06), Vector3(0, -0.01, -0.06), Vector3(0, -0.06, -0.18),
		Vector3(0, -0.085, -0.3), Vector3(0, -0.07, -0.4), Vector3(0, -0.02, -0.47), Vector3(0, 0.04, -0.49)])
	var tail_r := PackedFloat32Array([0.1, 0.09, 0.072, 0.055, 0.04, 0.027, 0.016])
	var tail := MK.smooth_tube(tail_pts, tail_r, Vector3.RIGHT, 16, Vector2(0.62, 1.0), PackedColorArray(), 4)
	var fin_pts := PackedVector3Array()
	var fin_r := PackedFloat32Array([0.012, 0.03, 0.045, 0.048, 0.042, 0.03])
	for i in range(1, tail_pts.size()):
		fin_pts.append(tail_pts[i] + Vector3(0, tail_r[i] * 0.75, 0))
	var fins := MK.smooth_tube(fin_pts, fin_r, Vector3.RIGHT, 10, Vector2(0.16, 1.0), PackedColorArray(), 4)
	var vfin_pts := PackedVector3Array()
	for i in range(2, 6):
		vfin_pts.append(tail_pts[i] - Vector3(0, tail_r[i] * 0.75, 0))
	fins.append(MK.smooth_tube(vfin_pts, PackedFloat32Array([0.012, 0.024, 0.024, 0.01]), Vector3.RIGHT, 10,
		Vector2(0.16, 1.0), PackedColorArray(), 4))
	var tail_mesh := _save_mesh("axolotl/tail", [[tail, mats.skin], [fins, mats.fin]])

	# --- Node tree (the animated model; gameplay scenes instance it) ---
	var root := Node3D.new()
	root.name = "AxolotlModel"
	var hips := _node("Hips", root, Vector3(0, HIPS_Y, 0))
	_mesh_node("Model", _node("Tail", hips, Vector3(0, 0.0, -0.1)), tail_mesh)
	_mesh_node("Model", _node("LegL", hips, Vector3(0.1, 0, 0)), leg_mesh)
	_mesh_node("Model", _node("LegR", hips, Vector3(-0.1, 0, 0)), leg_mesh)
	_mesh_node("Torso", hips, torso_mesh)
	for side: float in [1.0, -1.0]:
		var arm_node := _node("ArmL" if side > 0 else "ArmR", hips, Vector3(0.168 * side, 0.255, 0.02))
		_mesh_node("Model", arm_node, arm_mesh)
		var hand := _node("Hand", arm_node, Vector3(0, -0.15, 0))
		_mesh_node("Model", hand, hand_mesh)
		if side > 0:
			var held := _mesh_node("HeldGrenade", hand, w.grenade_mesh, Vector3(0, -0.035, 0.035))
			held.visible = false
		else:
			# Weapons point their barrel (+Z) along the arm (-Y).
			_node("WeaponSocket", hand).rotation = Vector3(PI / 2.0 - GUN_ARM_DROP, 0, 0)

	var head_node := _node("Head", hips, NECK)
	_mesh_node("Model", head_node, head_mesh)
	_add_gills(head_node, gill_mesh)
	for side: float in [1.0, -1.0]:
		var sp := _head_surface(0.15 * side, 0.21)
		var n: Vector3 = sp[1]
		var eye_node := _node("EyeL" if side > 0 else "EyeR", head_node)
		eye_node.transform = Transform3D(MK.basis_facing(n), sp[0] - n * 0.018)
		_mesh_node("Ball", eye_node, eye_mesh)
		_mesh_node("Happy", eye_node, happy_mesh).visible = false
		_mesh_node("Wince", eye_node, wince_l if side > 0 else wince_r).visible = false
	var mouth := _node("Mouth", head_node)
	_mesh_node("Smile", mouth, smile_mesh)
	_mesh_node("Open", mouth, open_mesh).visible = false
	# Hats and helmets go here (top of the head).
	_node("HatSocket", head_node, Vector3(0, HEAD_C.y + HEAD_R.y - 0.03, HEAD_C.z))

	root.set_script(load("res://scenes/characters/axolotl_rig.gd"))
	_save_scene(root, "res://scenes/characters/axolotl_model.tscn")


func _add_gills(head_node: Node3D, gill_mesh: Mesh) -> void:
	# [base position, direction, size] for the three gill stalks on the +X side.
	var specs := [
		[Vector3(0.29, 0.40, -0.06), Vector3(0.55, 0.85, -0.25), 1.0],
		[Vector3(0.355, 0.30, -0.06), Vector3(0.95, 0.25, -0.25), 1.1],
		[Vector3(0.345, 0.19, -0.05), Vector3(0.9, -0.35, -0.2), 0.95]]
	var gills := _node("Gills", head_node)
	for side: float in [1.0, -1.0]:
		for i in specs.size():
			var mirror := Vector3(side, 1, 1)
			var x: Vector3 = (specs[i][1] * mirror).normalized()
			# Feather plane faces front on both sides so the stalks curl upward symmetrically.
			var face := Vector3(0, 0, side)
			var z := (face - x * x.dot(face)).normalized()
			var y := z.cross(x)
			var s: float = specs[i][2]
			var g := _node("Gill%s%d" % ["L" if side > 0 else "R", i], gills)
			g.transform = Transform3D(Basis(x * s, y * s, z * s), specs[i][0] * mirror)
			_mesh_node("Model", g, gill_mesh)


func _gill_part() -> MK.Part:
	var base_col := GILL_BASE / GILL_TIP
	var ctrl := PackedVector3Array([Vector3(-0.03, 0, 0), Vector3(0.06, 0.004, 0), Vector3(0.13, 0.016, 0), Vector3(0.19, 0.036, 0)])
	var part := MK.smooth_tube(ctrl, PackedFloat32Array([0.03, 0.025, 0.02, 0.016]), Vector3.BACK, 10,
		Vector2(0.8, 1.0), PackedColorArray([base_col, base_col, base_col, base_col.lerp(Color.WHITE, 0.3)]))
	var stalk := MK.smooth(ctrl, 8)
	# Chubby feathery filaments on both sides, getting shorter toward the tip.
	for k in 5:
		var p := _point_at_x(stalk, 0.05 + k * 0.03)
		var length := lerpf(0.062, 0.04, k / 4.0)
		for up: float in [1.0, -1.0]:
			var dir := Vector3(0.55, up, 0.0).normalized()
			var zoff := 0.007 if (k % 2 == 0) == (up > 0.0) else -0.007
			var a := p + Vector3(0, 0, zoff)
			var b := a + dir * length
			var mid := a.lerp(b, 0.5) + Vector3(0.01, 0, 0)
			part.append(MK.smooth_tube(PackedVector3Array([a, mid, b]), PackedFloat32Array([0.016, 0.0145, 0.0125]),
				Vector3.BACK, 10, Vector2.ONE, PackedColorArray([base_col.lerp(Color.WHITE, 0.35), Color.WHITE, Color.WHITE]), 2))
	var tip := stalk[stalk.size() - 1]
	for up: float in [1.0, -1.0]:
		part.append(MK.tube(PackedVector3Array([tip, tip + Vector3(0.036, up * 0.028, 0)]),
			PackedFloat32Array([0.015, 0.013]), Vector3.BACK, 10, Vector2.ONE, PackedColorArray([Color.WHITE])))
	return part


func _bandana_flap(profile: PackedVector2Array) -> MK.Part:
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 5:
		var v := i / 4.0
		var y := lerpf(0.315, 0.165, v)
		pts.append(Vector3(0, y, _profile_r(profile, y) * TORSO_DEPTH + 0.01))
		radii.append(lerpf(0.095, 0.016, v))
	return MK.smooth_tube(pts, radii, Vector3.RIGHT, 16, Vector2(1.0, 0.15), PackedColorArray(), 3)


func _bandana_dots(profile: PackedVector2Array) -> MK.Part:
	var dots := MK.Part.new()
	for d: Vector2 in [Vector2(-0.032, 0.27), Vector2(0.032, 0.27), Vector2(0.0, 0.225)]:
		var v := (0.315 - d.y) / 0.15
		var z := _profile_r(profile, d.y) * TORSO_DEPTH + 0.01 + lerpf(0.095, 0.016, v) * 0.15
		dots.append(MK.ellipsoid(Vector3(0.013, 0.013, 0.005), Vector3(d.x, d.y, z), Color.WHITE, 6, 10))
	return dots


# --- Helpers -----------------------------------------------------------------------

## Point + normal on the front of the head at (x, y), in neck space.
func _head_surface(x: float, y: float) -> Array:
	var u := (x - HEAD_C.x) / HEAD_R.x
	var v := (y - HEAD_C.y) / HEAD_R.y
	var p := 2.0 / HEAD_E
	var rest := maxf(1.0 - pow(absf(u), p) - pow(absf(v), p), 0.0001)
	var w := pow(rest, HEAD_E / 2.0)
	var point := Vector3(x, y, HEAD_C.z + HEAD_R.z * w)
	var normal := Vector3(
		p * pow(absf(u), p - 1.0) * signf(u) / HEAD_R.x,
		p * pow(absf(v), p - 1.0) * signf(v) / HEAD_R.y,
		p * pow(w, p - 1.0) / HEAD_R.z)
	return [point, normal.normalized()]


## Moves a part (built around the origin, facing +Z) onto the head surface.
func _on_head(part: MK.Part, x: float, y: float, sink: float) -> MK.Part:
	var sp := _head_surface(x, y)
	var n: Vector3 = sp[1]
	return part.transformed(Transform3D(MK.basis_facing(n), sp[0] + n * sink))


func _line(points: PackedVector3Array, r: float, smoothed: bool) -> MK.Part:
	var radii := _same(points.size(), r)
	var cols := PackedColorArray([LINE])
	if smoothed:
		return MK.smooth_tube(points, radii, Vector3.BACK, 8, Vector2.ONE, cols, 3)
	return MK.tube(points, radii, Vector3.BACK, 8, Vector2.ONE, cols)


func _loop(center: Vector3, radius: float, axis_a: Vector3, axis_b: Vector3, r: float, color: Color) -> MK.Part:
	var pts := PackedVector3Array()
	for k in 25:
		var a := TAU * k / 24.0
		pts.append(center + (axis_a * cos(a) + axis_b * sin(a)) * radius)
	return MK.tube(pts, _same(pts.size(), r), axis_a.cross(axis_b), 6, Vector2.ONE, PackedColorArray([color]))


func _same(count: int, value: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in count:
		out.append(value)
	return out


func _profile_r(profile: PackedVector2Array, y: float) -> float:
	for i in profile.size() - 1:
		var a := profile[i]
		var b := profile[i + 1]
		if y >= a.y and y <= b.y:
			return lerpf(a.x, b.x, (y - a.y) / maxf(b.y - a.y, 0.0001))
	return 0.0


func _point_at_x(points: PackedVector3Array, x: float) -> Vector3:
	for i in points.size() - 1:
		if points[i + 1].x >= x:
			return points[i].lerp(points[i + 1], (x - points[i].x) / maxf(points[i + 1].x - points[i].x, 0.0001))
	return points[points.size() - 1]


func _node(node_name: String, parent: Node, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


func _mesh_node(node_name: String, parent: Node, mesh: Mesh, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


func _save(res: Resource, path: String) -> Resource:
	var err := ResourceSaver.save(res, path)
	if err != OK:
		push_error("Could not save %s (error %d)" % [path, err])
	res.take_over_path(path)
	return res


func _save_mesh(file: String, surfaces: Array) -> ArrayMesh:
	return _save(MK.to_mesh(surfaces), MODEL_DIR + file + ".res") as ArrayMesh


func _save_scene(root: Node, path: String) -> PackedScene:
	_set_owner(root, root)
	var packed := PackedScene.new()
	var err := packed.pack(root)
	if err != OK:
		push_error("Could not pack %s (error %d)" % [path, err])
	_save(packed, path)
	root.free()
	return packed


func _set_owner(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		_set_owner(child, owner_node)
