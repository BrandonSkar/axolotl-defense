class_name Models
## Procedural models for everything except the axolotl itself: enemies, the
## turtle mount, pets, gear, projectiles, bases and scenery. Built from MeshKit
## shapes in the same toon style. Meshes and materials are cached by colour, so
## spawning lots of critters stays cheap.

const EYE_MESH := preload("res://assets/models/axolotl/eye.res")
const BUBBLE_SHADER := preload("res://shaders/bubble.gdshader")
const LINE := Color("4a2038")
const CREAM := Color("fff3e6")
const GOLD := Color("ffcf4a")
const NO_COLOR := Color(0, 0, 0, 0)

static var _meshes := {}
static var _mats := {}


# --- Materials & helpers -------------------------------------------------------------

## Toon material with an outline in a darker shade of the colour (cached).
static func toon(color: Color, outline := true, vertex := false, outline_color := NO_COLOR, width := 2.2) -> ShaderMaterial:
	var oc := outline_color if outline_color.a > 0.0 else color.darkened(0.55)
	if vertex and outline_color.a == 0.0:
		oc = Color("4a3040")
	var key := "t%s%s%s%s%s" % [color.to_html(), outline, vertex, oc.to_html(), width]
	if not _mats.has(key):
		_mats[key] = Toon.material(color, Toon.outline(oc, width) if outline else null, vertex, Color(0.7, 0.58, 0.76))
	return _mats[key]


static func flat(color: Color, transparent := false) -> StandardMaterial3D:
	var key := "f%s%s" % [color.to_html(), transparent]
	if not _mats.has(key):
		_mats[key] = Toon.flat(color, transparent)
	return _mats[key]


static func glass() -> ShaderMaterial:
	if not _mats.has("glass"):
		var mat := ShaderMaterial.new()
		mat.shader = BUBBLE_SHADER
		_mats["glass"] = mat
	return _mats["glass"]


static func _mesh(key: String, build: Callable) -> Mesh:
	if not _meshes.has(key):
		_meshes[key] = build.call()
	return _meshes[key]


static func _mi(parent: Node, mesh: Mesh, pos := Vector3.ZERO, node_name := "Model") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.position = pos
	parent.add_child(mi)
	return mi


static func _pivot(parent: Node, node_name: String, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = node_name
	n.position = pos
	parent.add_child(n)
	return n


static func _ell(radii: Vector3, center := Vector3.ZERO, sq := 1.0, rings := 12, segs := 18) -> MeshKit.Part:
	return MeshKit.ellipsoid(radii, center, Color.WHITE, rings, segs, sq)


static func _tube(pts: Array, radii: Array, sides := 10, flat_xy := Vector2.ONE, side_ref := Vector3.ZERO,
		colors := PackedColorArray()) -> MeshKit.Part:
	var p := PackedVector3Array(pts)
	var r := PackedFloat32Array(radii)
	var side := side_ref
	if side == Vector3.ZERO:
		var dir := (p[p.size() - 1] - p[0]).normalized()
		side = Vector3.UP if absf(dir.y) < 0.7 else Vector3.RIGHT
	if p.size() > 2:
		return MeshKit.smooth_tube(p, r, side, sides, flat_xy, colors, 3)
	return MeshKit.tube(p, r, side, sides, flat_xy, colors)


static func _mirror(part: MeshKit.Part) -> MeshKit.Part:
	return part.transformed(Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO))


static func _both(part: MeshKit.Part) -> MeshKit.Part:
	return part.append(_mirror(part))


static func _rotated(part: MeshKit.Part, euler: Vector3, offset := Vector3.ZERO) -> MeshKit.Part:
	return part.transformed(Transform3D(Basis.from_euler(euler), offset))


## A closed ring of tube (for rims, pin rings, mouths).
static func _loop(center: Vector3, radius: Vector2, axis_a: Vector3, axis_b: Vector3, r: float, sides := 8) -> MeshKit.Part:
	var pts := PackedVector3Array()
	for k in 25:
		var a := TAU * k / 24.0
		pts.append(center + axis_a * cos(a) * radius.x + axis_b * sin(a) * radius.y)
	var radii := PackedFloat32Array()
	radii.resize(pts.size())
	radii.fill(r)
	return MeshKit.tube(pts, radii, axis_a.cross(axis_b), sides)


## The axolotl's sparkly eyes, mirrored on both sides (EyeL/EyeR with a "Ball").
static func _eyes(parent: Node3D, pos: Vector3, normal: Vector3, size: float, glow := NO_COLOR) -> void:
	for side: float in [1.0, -1.0]:
		var n := Vector3(normal.x * side, normal.y, normal.z).normalized()
		var eye := _pivot(parent, "EyeL" if side > 0.0 else "EyeR", Vector3(pos.x * side, pos.y, pos.z))
		eye.basis = MeshKit.basis_facing(n).scaled(Vector3.ONE * size)
		var ball := _mi(eye, EYE_MESH, Vector3.ZERO, "Ball")
		if glow.a > 0.0:
			ball.set_surface_override_material(0, flat(glow))


## Grumpy eyebrows: inner end low, outer end high.
static func _brows(parent: Node3D, inner: Vector3, outer: Vector3, r := 0.016) -> void:
	var key := "brow%s%s%s" % [inner, outer, r]
	_mi(parent, _mesh(key, func():
		return MeshKit.to_mesh([[_both(_tube([inner, outer], [r, r * 0.85], 8)), flat(LINE)]])), Vector3.ZERO, "Brows")


static func _line(parent: Node3D, key: String, pts: Array, r: float, color := LINE) -> void:
	_mi(parent, _mesh("line" + key + color.to_html(), func():
		return MeshKit.to_mesh([[_tube(pts, _same(pts.size(), r), 8, Vector2.ONE, Vector3.BACK), flat(color)]])), Vector3.ZERO, "Mouth")


static func _same(count: int, value: float) -> Array:
	var out := []
	for i in count:
		out.append(value)
	return out


## Fibonacci-sphere directions (for spikes and scattered bumps).
static func _sphere_dirs(count: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in count:
		var y := 1.0 - 2.0 * (i + 0.5) / count
		var r := sqrt(1.0 - y * y)
		var th := i * 2.39996
		out.append(Vector3(cos(th) * r, y, sin(th) * r))
	return out


## Coiled shell (snails, ammonites). Opening at the front-bottom.
static func _spiral_shell(size: float, colors: Array) -> MeshKit.Part:
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	var cols := PackedColorArray()
	var turns := 3.3 * PI
	for k in 34:
		var f := k / 33.0
		var th := f * turns
		var big_r := size * 0.62 * exp(-0.2 * th)
		var ang := th + PI * 0.75
		pts.append(Vector3(size * 0.12 * f, big_r * cos(ang), big_r * sin(ang)))
		radii.append(size * 0.46 * exp(-0.21 * th))
		cols.append(colors[k % colors.size()])
	return MeshKit.tube(pts, radii, Vector3.RIGHT, 16, Vector2(0.85, 1.0), cols)


# --- Enemies ---------------------------------------------------------------------------

static func enemy(kind: String, era: Dictionary, boss := false) -> CritterRig:
	var glow: Color = era.eyes if era.get("glow", false) else NO_COLOR
	var hat: String = era.hat
	match kind:
		"fish":
			return fish(era.fish[0], era.fish[1], glow, hat)
		"puffer":
			return puffer(era.puffer[0], era.puffer[1], glow, hat)
		"squid":
			return squid(era.squid[0], era.squid[1], glow, hat)
	return crab(era.crab[0], era.crab[1], glow, hat, boss)


static func crab(body_col: Color, claw_col: Color, glow := NO_COLOR, hat := "", crowned := false) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Crab"
	rig.style = "scuttle"
	var body := _pivot(rig, "Body", Vector3(0, 0.3, 0))
	var shell_mat := toon(body_col)
	_mi(body, _mesh("crab_shell" + body_col.to_html(), func():
		var p := _ell(Vector3(0.34, 0.19, 0.27), Vector3.ZERO, 0.9, 14, 22)
		for x: float in [-0.14, 0.0, 0.14]:
			p.append(_ell(Vector3(0.06, 0.04, 0.06), Vector3(x, 0.165, -0.03), 1.0, 6, 10))
		p.append(_both(_tube([Vector3(0.09, 0.1, 0.12), Vector3(0.12, 0.27, 0.15)], [0.03, 0.026])))
		return MeshKit.to_mesh([[p, shell_mat]])))
	_eyes(body, Vector3(0.12, 0.3, 0.17), Vector3(0.25, 0.15, 1.0), 0.8, glow)
	_brows(body, Vector3(0.065, 0.375, 0.21), Vector3(0.19, 0.405, 0.19))
	_line(body, "crabmouth", [Vector3(-0.07, -0.035, 0.255), Vector3(0, 0.0, 0.266), Vector3(0.07, -0.035, 0.255)], 0.013)
	for s: float in [1.0, -1.0]:
		var claw := _pivot(body, "ClawL" if s > 0.0 else "ClawR", Vector3(0.3 * s, -0.02, 0.1))
		_mi(claw, _mesh("crab_claw%s%s" % [s, claw_col.to_html()], func():
			var p := _tube([Vector3.ZERO, Vector3(0.13, 0.05, 0.12)], [0.045, 0.04])
			p.append(_ell(Vector3(0.1, 0.085, 0.13), Vector3(0.16, 0.08, 0.21), 1.0, 10, 14))
			p.append(_ell(Vector3(0.045, 0.04, 0.085), Vector3(0.13, 0.0, 0.29), 1.0, 8, 10))
			if s < 0.0:
				p = _mirror(p)
			return MeshKit.to_mesh([[p, toon(claw_col)]])))
		for i in 3:
			var leg := _pivot(rig, "Leg%s%d" % ["L" if s > 0.0 else "R", i], Vector3(0.24 * s, 0.27, -0.12 + i * 0.11))
			_mi(leg, _mesh("crab_leg%s%s" % [s, body_col.to_html()], func():
				var p := _tube([Vector3.ZERO, Vector3(0.2, 0.03, 0), Vector3(0.28, -0.27, 0)], [0.034, 0.03, 0.02])
				if s < 0.0:
					p = _mirror(p)
				return MeshKit.to_mesh([[p, toon(body_col.darkened(0.08))]])))
	_add_hat(body, hat, Vector3(0, 0.17, -0.02), 1.0)
	if crowned:
		body.add_child(crown())
		body.get_child(body.get_child_count() - 1).position = Vector3(0, 0.17, 0.02)
	return rig


static func fish(body_col: Color, fin_col: Color, glow := NO_COLOR, hat := "") -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Fish"
	rig.style = "swim"
	var body := _pivot(rig, "Body", Vector3(0, 0.5, 0))
	_mi(body, _mesh("fish_body" + body_col.to_html() + fin_col.to_html(), func():
		var b := _ell(Vector3(0.16, 0.21, 0.3), Vector3.ZERO, 1.0, 14, 20)
		var fin := _ell(Vector3(0.022, 0.1, 0.15), Vector3(0, 0.19, -0.05), 1.0, 8, 12)
		var mouth := _ell(Vector3(0.075, 0.03, 0.02), Vector3(0, -0.06, 0.29), 1.0, 8, 12)
		var teeth := MeshKit.Part.new()
		for x: float in [-0.04, 0.0, 0.04]:
			teeth.append(_ell(Vector3(0.012, 0.02, 0.01), Vector3(x, -0.045, 0.305), 1.0, 6, 8))
		return MeshKit.to_mesh([[b, toon(body_col)], [fin, toon(fin_col)], [mouth, flat(LINE)], [teeth, flat(CREAM)]])))
	_eyes(body, Vector3(0.1, 0.07, 0.21), Vector3(0.8, 0.15, 0.6), 0.75, glow)
	_brows(body, Vector3(0.06, 0.15, 0.25), Vector3(0.15, 0.17, 0.17), 0.014)
	var tail := _pivot(body, "Tail", Vector3(0, 0, -0.27))
	_mi(tail, _mesh("fish_tail" + fin_col.to_html(), func():
		var p := _ell(Vector3(0.02, 0.11, 0.09), Vector3(0, 0.07, -0.08), 1.0, 8, 12)
		p.append(_ell(Vector3(0.02, 0.11, 0.09), Vector3(0, -0.07, -0.08), 1.0, 8, 12))
		return MeshKit.to_mesh([[p, toon(fin_col)]])))
	for s: float in [1.0, -1.0]:
		var fin := _pivot(body, "FinL" if s > 0.0 else "FinR", Vector3(0.14 * s, -0.06, 0.04))
		_mi(fin, _mesh("fish_fin%s%s" % [s, fin_col.to_html()], func():
			return MeshKit.to_mesh([[_ell(Vector3(0.09, 0.018, 0.055), Vector3(0.07 * s, -0.01, -0.02), 1.0, 8, 12), toon(fin_col)]])))
	_add_hat(body, hat, Vector3(0, 0.2, 0.02), 0.85)
	return rig


static func puffer(body_col: Color, spike_col: Color, glow := NO_COLOR, hat := "", cute := false) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Puffer"
	rig.style = "puff"
	var body := _pivot(rig, "Body", Vector3(0, 0.55, 0))
	_mi(body, _mesh("puffer" + body_col.to_html() + spike_col.to_html(), func():
		var b := _ell(Vector3.ONE * 0.38, Vector3.ZERO, 1.0, 18, 26)
		var spikes := MeshKit.Part.new()
		for d in _sphere_dirs(44):
			if (d.z > 0.5 and d.y > -0.5) or d.y < -0.8:
				continue
			spikes.append(MeshKit.tube(PackedVector3Array([d * 0.35, d * 0.52]), PackedFloat32Array([0.035, 0.006]),
				Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT, 6, Vector2.ONE, PackedColorArray(), 2, 0.6))
		var pout := _loop(Vector3(0, -0.1, 0.375), Vector2(0.03, 0.025), Vector3.RIGHT, Vector3.UP, 0.012)
		return MeshKit.to_mesh([[b, toon(body_col)], [spikes, toon(spike_col)], [pout, flat(LINE)]])))
	_eyes(body, Vector3(0.14, 0.08, 0.33), Vector3(0.35, 0.2, 1.0), 1.05, glow)
	if not cute:
		_brows(body, Vector3(0.08, 0.19, 0.35), Vector3(0.22, 0.22, 0.3), 0.018)
	for s: float in [1.0, -1.0]:
		var fin := _pivot(body, "FinL" if s > 0.0 else "FinR", Vector3(0.35 * s, -0.02, 0.0))
		_mi(fin, _mesh("puff_fin%s%s" % [s, spike_col.to_html()], func():
			return MeshKit.to_mesh([[_ell(Vector3(0.09, 0.02, 0.07), Vector3(0.06 * s, 0, -0.02), 1.0, 8, 12), toon(spike_col)]])))
	var tail := _pivot(body, "Tail", Vector3(0, 0, -0.36))
	_mi(tail, _mesh("puff_tail" + spike_col.to_html(), func():
		return MeshKit.to_mesh([[_ell(Vector3(0.02, 0.1, 0.08), Vector3(0, 0, -0.06), 1.0, 8, 12), toon(spike_col)]])))
	_add_hat(body, hat, Vector3(0, 0.37, 0.0), 1.1)
	return rig


static func _add_hat(parent: Node3D, hat: String, pos: Vector3, size: float) -> void:
	var node: Node3D = null
	match hat:
		"pirate":
			node = pirate_hat()
		"antenna":
			node = antenna(Color("3ff0ff"))
		"goggles":
			node = critter_goggles()
		"knight":
			node = helmet()
			size *= 0.62
		"army":
			node = combat_helmet()
			size *= 0.55
	if node:
		node.position = pos
		node.scale = Vector3.ONE * size
		parent.add_child(node)


# --- Friendly critters --------------------------------------------------------------

static func snail(shell_col: Color, body_col: Color) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Snail"
	rig.style = "slide"
	var body := _pivot(rig, "Body")
	_mi(body, _mesh("snail_body" + body_col.to_html(), func():
		var p := _tube([Vector3(0, 0.05, -0.22), Vector3(0, 0.06, 0.0), Vector3(0, 0.08, 0.17)], [0.04, 0.08, 0.075], 14, Vector2(1.15, 0.75), Vector3.RIGHT)
		p.append(_tube([Vector3(0, 0.08, 0.15), Vector3(0, 0.15, 0.24), Vector3(0, 0.19, 0.27)], [0.075, 0.07, 0.065], 14))
		p.append(_both(_tube([Vector3(0.035, 0.22, 0.27), Vector3(0.06, 0.36, 0.3)], [0.016, 0.013], 8)))
		p.append(_both(_tube([Vector3(0.04, 0.13, 0.31), Vector3(0.08, 0.09, 0.37)], [0.012, 0.009], 8)))
		return MeshKit.to_mesh([[p, toon(body_col)]])))
	_eyes(body, Vector3(0.062, 0.38, 0.31), Vector3(0.2, 0.2, 1.0), 0.5)
	_line(body, "snailsmile", [Vector3(-0.03, 0.165, 0.318), Vector3(0, 0.152, 0.327), Vector3(0.03, 0.165, 0.318)], 0.008)
	var shell := _pivot(rig, "Shell", Vector3(0, 0.24, -0.05))
	_mi(shell, _mesh("snail_shell" + shell_col.to_html(), func():
		var stripes := [shell_col, shell_col, shell_col.lightened(0.25), shell_col.darkened(0.1)]
		return MeshKit.to_mesh([[_spiral_shell(0.3, stripes), toon(Color.WHITE, true, true, shell_col.darkened(0.55))]])))
	return rig


static func shrimp(col: Color, col2: Color) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Shrimp"
	rig.style = "swim"
	var body := _pivot(rig, "Body", Vector3(0, 0.12, 0))
	_mi(body, _mesh("shrimp" + col.to_html(), func():
		var bands := PackedColorArray([col, col2, col, col2, col])
		var p := _tube([Vector3(0, 0.1, 0.2), Vector3(0, 0.15, 0.08), Vector3(0, 0.14, -0.05), Vector3(0, 0.08, -0.15), Vector3(0, 0.0, -0.19)],
			[0.055, 0.065, 0.058, 0.045, 0.03], 14, Vector2.ONE, Vector3.RIGHT, bands)
		var extras := _tube([Vector3(0, 0.12, 0.24), Vector3(0, 0.15, 0.31)], [0.02, 0.005], 8)
		extras.append(_both(_tube([Vector3(0.02, 0.14, 0.25), Vector3(0.06, 0.28, 0.36), Vector3(0.09, 0.38, 0.25), Vector3(0.11, 0.36, 0.05)], [0.007, 0.006, 0.005, 0.004], 6)))
		for i in 4:
			var z := 0.12 - i * 0.07
			extras.append(_both(_tube([Vector3(0.03, 0.06, z), Vector3(0.07, -0.08, z + 0.02)], [0.009, 0.006], 6)))
		return MeshKit.to_mesh([[p, toon(Color.WHITE, true, true, col.darkened(0.55))], [extras, toon(col2)]])))
	_eyes(body, Vector3(0.04, 0.15, 0.23), Vector3(0.6, 0.3, 0.7), 0.38)
	var tail := _pivot(body, "Tail", Vector3(0, 0.0, -0.19))
	_mi(tail, _mesh("shrimp_tail" + col.to_html(), func():
		var p := MeshKit.Part.new()
		for x: float in [-0.045, 0.0, 0.045]:
			p.append(_rotated(_ell(Vector3(0.04, 0.012, 0.065), Vector3.ZERO, 1.0, 8, 12), Vector3(0, x * 6.0, 0), Vector3(x, -0.01, -0.05)))
		return MeshKit.to_mesh([[p, toon(col)]])))
	return rig


static func frog(col: Color, col2: Color) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Frog"
	rig.style = "hop"
	var body := _pivot(rig, "Body")
	_mi(body, _mesh("frog" + col.to_html(), func():
		var b := _ell(Vector3(0.17, 0.11, 0.19), Vector3(0, 0.13, -0.02), 1.0, 14, 20)
		b.append(_ell(Vector3(0.15, 0.1, 0.12), Vector3(0, 0.16, 0.11), 1.0, 12, 18))
		b.append(_both(_ell(Vector3(0.05, 0.05, 0.05), Vector3(0.08, 0.23, 0.13), 1.0, 8, 12)))
		b.append(_both(_tube([Vector3(0.13, 0.08, -0.1), Vector3(0.23, 0.05, -0.04), Vector3(0.18, 0.02, 0.08)], [0.045, 0.035, 0.025], 10)))
		b.append(_both(_ell(Vector3(0.05, 0.012, 0.06), Vector3(0.18, 0.012, 0.13), 1.0, 8, 12)))
		b.append(_both(_tube([Vector3(0.1, 0.1, 0.13), Vector3(0.13, 0.015, 0.19)], [0.022, 0.018], 8)))
		var spots := MeshKit.Part.new()
		for s: Vector3 in [Vector3(-0.06, 0.235, -0.05), Vector3(0.07, 0.225, -0.09), Vector3(0.0, 0.24, 0.02), Vector3(0.11, 0.2, 0.0)]:
			spots.append(_ell(Vector3(0.03, 0.012, 0.03), s, 1.0, 6, 10))
		return MeshKit.to_mesh([[b, toon(col)], [spots, toon(col2, false)]])))
	_eyes(body, Vector3(0.085, 0.26, 0.155), Vector3(0.5, 0.45, 0.75), 0.55)
	_line(body, "frogsmile", [Vector3(-0.08, 0.14, 0.2), Vector3(0, 0.125, 0.232), Vector3(0.08, 0.14, 0.2)], 0.009)
	return rig


## Riding turtle. `armored` = the spiky snapping turtle the Goliath rides.
static func turtle(shell_col: Color, skin_col: Color, armored := false, saddled := true) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Turtle"
	rig.style = "paddle"
	var body := _pivot(rig, "Body")
	if armored:
		_mi(body, _mesh("snapper_armor" + shell_col.to_html(), func():
			var spikes := MeshKit.Part.new()
			for s: Vector3 in [Vector3(0, 0.66, 0.16), Vector3(0, 0.66, -0.16), Vector3(0, 0.6, 0.4), Vector3(0, 0.6, -0.4),
					Vector3(0.3, 0.56, 0.0), Vector3(-0.3, 0.56, 0.0), Vector3(0.28, 0.54, 0.3), Vector3(-0.28, 0.54, 0.3),
					Vector3(0.28, 0.54, -0.3), Vector3(-0.28, 0.54, -0.3)]:
				var up := Vector3(s.x * 1.2, 0.5, s.z * 0.6).normalized()
				spikes.append(MeshKit.tube(PackedVector3Array([s - up * 0.02, s + up * 0.14]), PackedFloat32Array([0.06, 0.008]),
					Vector3.RIGHT if absf(up.x) < 0.7 else Vector3.BACK, 8, Vector2.ONE, PackedColorArray(), 2, 0.5))
			var plates := _loop(Vector3(0, 0.34, 0), Vector2(0.52, 0.65), Vector3.RIGHT, Vector3.BACK, 0.05)
			return MeshKit.to_mesh([[spikes, toon(Color("e8dcc0"))], [plates, toon(shell_col.darkened(0.35))]])), Vector3.ZERO, "Armor")
	_mi(body, _mesh("turtle%s%s" % [shell_col.to_html(), saddled], func():
		var shell := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.64), Vector2(0.2, 0.62),
			Vector2(0.36, 0.55), Vector2(0.46, 0.45), Vector2(0.5, 0.36), Vector2(0.5, 0.3), Vector2(0.4, 0.25), Vector2(0, 0.24)]), 3),
			Color.WHITE, 28, 1.25)
		var scutes := MeshKit.Part.new()
		for s: Vector3 in [Vector3(0, 0.63, 0), Vector3(0, 0.6, 0.3), Vector3(0, 0.6, -0.3), Vector3(0.22, 0.56, 0.15),
				Vector3(-0.22, 0.56, 0.15), Vector3(0.22, 0.56, -0.15), Vector3(-0.22, 0.56, -0.15)]:
			scutes.append(_ell(Vector3(0.11, 0.03, 0.13), s, 0.8, 8, 12))
		var rim := _loop(Vector3(0, 0.3, 0), Vector2(0.5, 0.625), Vector3.RIGHT, Vector3.BACK, 0.035)
		var plastron := _ell(Vector3(0.44, 0.05, 0.56), Vector3(0, 0.25, 0), 1.0, 10, 18)
		var saddle := _ell(Vector3(0.27, 0.03, 0.32), Vector3(0, 0.63, -0.02), 1.0, 8, 16)
		var seat := _ell(Vector3(0.18, 0.05, 0.2), Vector3(0, 0.66, -0.02), 1.0, 10, 16)
		var tail := _tube([Vector3(0, 0.28, -0.6), Vector3(0, 0.24, -0.72)], [0.05, 0.015])
		var surfaces := [[shell, toon(shell_col)], [scutes, toon(shell_col.lightened(0.18), false)],
			[rim, toon(shell_col.darkened(0.2))], [plastron, toon(Color("f2e3b0"))], [tail, toon(skin_col)]]
		if saddled:
			surfaces.append_array([[saddle, toon(Color("e0505e"))], [seat, toon(GOLD)]])
		return MeshKit.to_mesh(surfaces)))
	_pivot(body, "Saddle", Vector3(0, 0.66, -0.04))
	var head := _pivot(body, "Head", Vector3(0, 0.38, 0.6))
	_mi(head, _mesh("turtle_head" + skin_col.to_html(), func():
		var p := _tube([Vector3(0, -0.05, -0.25), Vector3(0, 0.0, -0.05)], [0.08, 0.08])
		p.append(_ell(Vector3(0.15, 0.13, 0.16), Vector3(0, 0.02, 0.06), 1.0, 12, 18))
		var cheeks := _both(_ell(Vector3(0.03, 0.018, 0.008), Vector3(0.1, -0.01, 0.17), 1.0, 6, 10))
		return MeshKit.to_mesh([[p, toon(skin_col)], [cheeks, toon(Color("ff9ebd"), false)]])))
	_eyes(head, Vector3(0.08, 0.07, 0.17), Vector3(0.55, 0.25, 0.8), 0.6)
	if armored:
		_brows(head, Vector3(0.04, 0.13, 0.18), Vector3(0.13, 0.16, 0.13), 0.014)
		_mi(head, _mesh("snapper_beak", func():
			var beak := _tube([Vector3(0, 0.03, 0.17), Vector3(0, 0.0, 0.23), Vector3(0, -0.05, 0.25)], [0.05, 0.04, 0.012], 10, Vector2(1.0, 0.8), Vector3.RIGHT)
			return MeshKit.to_mesh([[beak, toon(Color("e8dcc0"))]])), Vector3.ZERO, "Beak")
	else:
		_line(head, "turtlesmile", [Vector3(-0.05, -0.01, 0.205), Vector3(0, -0.025, 0.218), Vector3(0.05, -0.01, 0.205)], 0.008)
	for s: float in [1.0, -1.0]:
		var fin := _pivot(body, "FinL" if s > 0.0 else "FinR", Vector3(0.42 * s, 0.3, 0.32))
		_mi(fin, _mesh("turtle_fin%s%s" % [s, skin_col.to_html()], func():
			return MeshKit.to_mesh([[_ell(Vector3(0.25, 0.035, 0.11), Vector3(0.17 * s, -0.02, 0.05), 1.0, 8, 14), toon(skin_col)]])))
		var leg := _pivot(body, "LegL" if s > 0.0 else "LegR", Vector3(0.38 * s, 0.28, -0.42))
		_mi(leg, _mesh("turtle_leg%s%s" % [s, skin_col.to_html()], func():
			return MeshKit.to_mesh([[_ell(Vector3(0.12, 0.05, 0.1), Vector3(0.07 * s, -0.03, -0.04), 1.0, 8, 12), toon(skin_col)]])))
	return rig


static func pet(id: String) -> CritterRig:
	var info: Dictionary = GameData.PETS[id]
	var rig: CritterRig
	match info.model:
		"snail":
			rig = snail(info.colors[0], info.colors[1])
		"shrimp":
			rig = shrimp(info.colors[0], info.colors[1])
		"tadpole":
			rig = tadpole(info.colors[0], info.colors[1])
		"turtle":
			rig = turtle(info.colors[0], info.colors[1], info.rarity == "Rare", false)
		"puffer":
			var glow: Color = info.colors[1] if info.rarity == "Mythic" else NO_COLOR
			rig = puffer(info.colors[0], info.colors[1], glow, "", true)
		"spirit":
			rig = spirit(info.colors[0], info.colors[1])
		_:
			rig = frog(info.colors[0], info.colors[1])
	# Shrink the big ones (puffer, turtle) down to pet size; callers scale the rig itself.
	var size := _pet_size(info.model)
	if size != 1.0:
		for child in rig.get_children():
			if child is Node3D:
				(child as Node3D).scale *= size
				(child as Node3D).position *= size
	return rig


static func egg(col: Color, spot_col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Egg"
	_mi(root, _mesh("egg" + col.to_html(), func():
		var shell := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0), Vector2(0.2, 0.04),
			Vector2(0.27, 0.22), Vector2(0.22, 0.45), Vector2(0.12, 0.58), Vector2(0, 0.62)]), 3), Color.WHITE, 24)
		var spots := MeshKit.Part.new()
		for d in _sphere_dirs(14):
			if d.y < -0.3:
				continue
			var p := Vector3(d.x * 0.24, 0.3 + d.y * 0.27, d.z * 0.24)
			spots.append(_ell(Vector3(0.05, 0.05, 0.012), Vector3.ZERO, 1.0, 6, 10).transformed(Transform3D(MeshKit.basis_facing(Vector3(d.x, d.y * 0.6, d.z)), p)))
		return MeshKit.to_mesh([[shell, toon(col)], [spots, toon(spot_col, false)]])))
	return root


# --- Gear (held items point along +Z; the hand is at the origin) ------------------------

static func club() -> Node3D:
	var root := Node3D.new()
	root.name = "Club"
	_mi(root, _mesh("club", func():
		var p := _tube([Vector3(0, 0, -0.04), Vector3(0, 0.005, 0.12), Vector3(0, 0.01, 0.27)], [0.024, 0.034, 0.052], 10)
		p.append(_ell(Vector3(0.025, 0.025, 0.03), Vector3(0.04, 0.01, 0.17), 1.0, 6, 8))
		p.append(_ell(Vector3(0.022, 0.022, 0.025), Vector3(-0.035, -0.01, 0.22), 1.0, 6, 8))
		return MeshKit.to_mesh([[p, toon(Color("b98a5e"))]])))
	return root


static func sword() -> Node3D:
	var root := Node3D.new()
	root.name = "Sword"
	_mi(root, _mesh("sword", func():
		var grip := _tube([Vector3(0, 0, -0.06), Vector3(0, 0, 0.035)], [0.017, 0.017], 8)
		var guard := _tube([Vector3(-0.075, 0, 0.045), Vector3(0.075, 0, 0.045)], [0.016, 0.016], 8)
		guard.append(_ell(Vector3.ONE * 0.025, Vector3(0, 0, -0.07), 1.0, 6, 10))
		var blade := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.06), Vector3(0, 0, 0.25), Vector3(0, 0, 0.34)]),
			PackedFloat32Array([0.032, 0.028, 0.006]), Vector3.RIGHT, 10, Vector2(1.0, 0.25), PackedColorArray(), 3, 0.4)
		return MeshKit.to_mesh([[grip, toon(Color("7a4a5a"))], [guard, toon(GOLD)], [blade, toon(Color("e3ecf7"))]])))
	return root


static func shield() -> Node3D:
	var root := Node3D.new()
	root.name = "Shield"
	_mi(root, _mesh("shield", func():
		# A scallop shell: faces along -Y (the arm's pointing direction).
		var disc := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.02), Vector2(0.13, 0.015),
			Vector2(0.16, -0.01), Vector2(0.14, -0.03), Vector2(0, -0.035)]), 2), Color.WHITE, 24)
		var ridges := MeshKit.Part.new()
		for i in 7:
			var a := -PI * 0.75 + i * PI * 0.25
			var dir := Vector3(cos(a), 0, sin(a))
			ridges.append(MeshKit.tube(PackedVector3Array([dir * 0.02 + Vector3(0, -0.035, 0), dir * 0.145 + Vector3(0, -0.02, 0)]),
				PackedFloat32Array([0.012, 0.016]), Vector3.UP, 6))
		var gem := _ell(Vector3(0.03, 0.02, 0.03), Vector3(0, -0.045, 0), 1.0, 8, 10)
		return MeshKit.to_mesh([[disc, toon(Color("fff0f4"), true, false, Color("b04f78"))], [ridges, toon(Color("ff9ec0"))], [gem, toon(Color("58d6c2"))]])))
	root.position = Vector3(0, -0.05, 0.02)
	return root


static func helmet() -> Node3D:
	var root := Node3D.new()
	root.name = "Helmet"
	_mi(root, _mesh("helmet", func():
		var dome := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.13), Vector2(0.12, 0.11),
			Vector2(0.19, 0.04), Vector2(0.21, -0.01), Vector2(0.17, -0.02), Vector2(0, -0.02)]), 3), Color.WHITE, 24)
		var rim := _loop(Vector3(0, -0.005, 0), Vector2(0.205, 0.205), Vector3.RIGHT, Vector3.BACK, 0.018)
		var plume := _tube([Vector3(0, 0.12, 0.02), Vector3(0, 0.22, -0.02), Vector3(0, 0.25, -0.12), Vector3(0, 0.2, -0.2)], [0.03, 0.05, 0.045, 0.02], 10)
		return MeshKit.to_mesh([[dome, toon(Color("dfe7f2"))], [rim, toon(GOLD)], [plume, toon(Color("ff8fb4"))]])))
	return root


static func lance() -> Node3D:
	var root := Node3D.new()
	root.name = "Lance"
	_mi(root, _mesh("lance", func():
		var shaft := MeshKit.tube(PackedVector3Array([Vector3(0, 0, -0.14), Vector3(0, 0, 0.2), Vector3(0, 0, 0.6)]),
			PackedFloat32Array([0.026, 0.03, 0.006]), Vector3.RIGHT, 10, Vector2.ONE, PackedColorArray(), 3, 0.5)
		var guard := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.04), Vector3(0, 0, 0.1)]),
			PackedFloat32Array([0.07, 0.035]), Vector3.RIGHT, 14, Vector2.ONE, PackedColorArray(), 3, 0.3)
		var pennant := _ell(Vector3(0.01, 0.06, 0.09), Vector3(0, 0.065, 0.36), 1.0, 6, 10)
		return MeshKit.to_mesh([[shaft, toon(GOLD)], [guard, toon(Color("e0505e"))], [pennant, toon(Color("58d6c2"))]])))
	return root


static func cannon() -> Node3D:
	var root := Node3D.new()
	root.name = "Cannon"
	_mi(root, _mesh("cannon", func():
		var body := _tube([Vector3(0, 0.085, -0.17), Vector3(0, 0.085, 0.22)], [0.08, 0.08], 18)
		var barrel := _tube([Vector3(0, 0.085, 0.2), Vector3(0, 0.085, 0.34)], [0.06, 0.06], 16)
		var muzzle := MeshKit.tube(PackedVector3Array([Vector3(0, 0.085, 0.33), Vector3(0, 0.085, 0.37)]),
			PackedFloat32Array([0.09, 0.09]), Vector3.UP, 18, Vector2.ONE, PackedColorArray(), 3, 0.3)
		var grip := _tube([Vector3(0, -0.055, -0.01), Vector3(0, 0.04, 0.0)], [0.03, 0.03], 10)
		var rings := _loop(Vector3(0, 0.085, -0.02), Vector2(0.083, 0.083), Vector3.RIGHT, Vector3.UP, 0.012)
		rings.append(_loop(Vector3(0, 0.085, 0.12), Vector2(0.083, 0.083), Vector3.RIGHT, Vector3.UP, 0.012))
		var tank := _ell(Vector3.ONE * 0.06, Vector3(0, 0.18, 0.02), 1.0, 12, 16)
		return MeshKit.to_mesh([[body, toon(Color("5a8cff"))], [barrel, toon(Color("9fc2ff"))], [muzzle, toon(Color("ff6fd0"))],
			[grip, toon(Color("3a4a8a"))], [rings, flat(Color("6ff8ff"))], [tank, glass()]])))
	var muzzle_marker := Marker3D.new()
	muzzle_marker.name = "Muzzle"
	muzzle_marker.position = Vector3(0, 0.085, 0.4)
	root.add_child(muzzle_marker)
	return root


static func antenna(glow: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Antenna"
	_mi(root, _mesh("antenna" + glow.to_html(), func():
		var stalk := _tube([Vector3(0, -0.02, 0), Vector3(0.02, 0.12, -0.01), Vector3(0.05, 0.2, -0.03)], [0.014, 0.011, 0.009], 8)
		var band := _loop(Vector3(0, -0.01, 0), Vector2(0.06, 0.06), Vector3.RIGHT, Vector3.BACK, 0.015)
		var ball := _ell(Vector3.ONE * 0.035, Vector3(0.05, 0.22, -0.03), 1.0, 8, 12)
		return MeshKit.to_mesh([[stalk, toon(Color("8a93b8"))], [band, toon(Color("5a6390"))], [ball, flat(glow)]])))
	return root


static func pirate_hat() -> Node3D:
	var root := Node3D.new()
	root.name = "PirateHat"
	_mi(root, _mesh("pirate_hat", func():
		var crown_part := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.12), Vector2(0.09, 0.11),
			Vector2(0.12, 0.05), Vector2(0.12, 0.0), Vector2(0, 0.0)]), 3), Color.WHITE, 20)
		var brim := _ell(Vector3(0.22, 0.025, 0.15), Vector3(0, 0.01, 0), 1.0, 8, 20)
		brim.append(_both(_rotated(_ell(Vector3(0.08, 0.02, 0.12), Vector3.ZERO, 1.0, 6, 12), Vector3(0, 0, -0.7), Vector3(0.17, 0.05, 0))))
		var skull := _ell(Vector3(0.028, 0.025, 0.01), Vector3(0, 0.065, 0.118), 1.0, 8, 10)
		return MeshKit.to_mesh([[crown_part, toon(Color("2e2433"))], [brim, toon(Color("2e2433"))], [skull, flat(CREAM)]])))
	return root


static func crown() -> Node3D:
	var root := Node3D.new()
	root.name = "Crown"
	_mi(root, _mesh("crown", func():
		var band := _loop(Vector3(0, 0.02, 0), Vector2(0.13, 0.13), Vector3.RIGHT, Vector3.BACK, 0.025)
		var spikes := MeshKit.Part.new()
		for i in 5:
			var a := TAU * i / 5.0
			var base := Vector3(cos(a) * 0.13, 0.03, sin(a) * 0.13)
			spikes.append(MeshKit.tube(PackedVector3Array([base, base + Vector3(0, 0.1, 0)]), PackedFloat32Array([0.03, 0.006]),
				Vector3.RIGHT, 8, Vector2.ONE, PackedColorArray(), 2, 0.5))
		var gem := _ell(Vector3(0.03, 0.03, 0.015), Vector3(0, 0.05, 0.15), 1.0, 8, 10)
		return MeshKit.to_mesh([[band, toon(GOLD)], [spikes, toon(GOLD)], [gem, toon(Color("ff5a8a"))]])))
	return root


# --- Projectiles -------------------------------------------------------------------------

static func pebble_mesh() -> Mesh:
	return _mesh("pebble", func():
		return MeshKit.to_mesh([[_ell(Vector3(0.055, 0.045, 0.05), Vector3.ZERO, 0.85, 8, 12), toon(Color("a9a3b8"))]]))


static func bubble_mesh(radius: float) -> Mesh:
	return _mesh("bubble%s" % radius, func():
		var b := _ell(Vector3.ONE * radius, Vector3.ZERO, 1.0, 12, 18)
		var shine := _ell(Vector3(radius * 0.28, radius * 0.28, radius * 0.1), Vector3(-radius * 0.38, radius * 0.45, radius * 0.75), 1.0, 6, 10)
		return MeshKit.to_mesh([[b, glass()], [shine, flat(Color.WHITE)]]))


# --- Bases ----------------------------------------------------------------------------------

## The axolotls' sunken castle. Built with its gate facing +Z.
static func castle() -> Node3D:
	var root := Node3D.new()
	root.name = "Castle"
	var pink := Color("ffc0d4")
	var teal := Color("58d6c2")
	_mi(root, _mesh("castle", func():
		var walls := MeshKit.Part.new()
		var roofs := MeshKit.Part.new()
		var trims := MeshKit.Part.new()
		for t: Array in [[Vector3.ZERO, 1.0, 2.3], [Vector3(-1.15, 0, -0.55), 0.55, 1.6], [Vector3(1.05, 0, -0.7), 0.5, 1.4]]:
			var c: Vector3 = t[0]
			var r: float = t[1]
			var h: float = t[2]
			walls.append(MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(r, 0), Vector2(r * 0.97, h),
				Vector2(r * 1.08, h + 0.05), Vector2(r * 1.08, h + 0.22), Vector2(0, h + 0.22)]), Color.WHITE, 28, 1.0, c))
			for k in 10:
				var a := TAU * k / 10.0
				trims.append(_ell(Vector3.ONE * r * 0.13, c + Vector3(cos(a) * r, h + 0.3, sin(a) * r), 0.7, 6, 10))
			roofs.append(MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, h + 0.22), Vector2(r * 1.12, h + 0.22),
				Vector2(r * 0.6, h + 0.22 + r * 0.7), Vector2(r * 0.12, h + 0.22 + r * 1.3), Vector2(0, h + 0.25 + r * 1.35)]), 2), Color.WHITE, 28, 1.0, c))
		var gate := _ell(Vector3(0.45, 0.6, 0.06), Vector3(0, 0.45, 0.98), 1.0, 12, 18)
		var windows := MeshKit.Part.new()
		for w: Vector3 in [Vector3(-0.45, 1.55, 0.88), Vector3(0.45, 1.55, 0.88), Vector3(-1.15, 1.1, -0.02)]:
			windows.append(_ell(Vector3(0.1, 0.17, 0.05), w, 1.0, 8, 12))
		var door_trim := _loop(Vector3(0, 0.45, 1.0), Vector2(0.48, 0.63), Vector3.RIGHT, Vector3.UP, 0.05)
		var flags := MeshKit.Part.new()
		var poles := MeshKit.Part.new()
		for f: Vector3 in [Vector3(0, 3.95, 0), Vector3(-1.15, 2.6, -0.55), Vector3(1.05, 2.35, -0.7)]:
			poles.append(_tube([f, f + Vector3(0, 0.55, 0)], [0.025, 0.02], 6))
			flags.append(_ell(Vector3(0.22, 0.12, 0.015), f + Vector3(0.22, 0.42, 0), 1.0, 6, 12))
		return MeshKit.to_mesh([[walls, toon(pink)], [roofs, toon(teal)], [trims, toon(Color("fff0f4"))],
			[gate, flat(Color("5b2a45"))], [windows, flat(Color("5b2a45"))], [door_trim, toon(GOLD)],
			[poles, toon(CREAM)], [flags, toon(Color("ff7aa6"))]])))
	return root


## The enemy fortress, themed per era. Built with its grumpy face toward +Z.
static func fortress(era: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Fortress"
	var col: Color = era.fortress
	var accent: Color = era.accent
	_mi(root, _mesh("fortress" + era.id, func():
		var mound := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0), Vector2(1.2, 0), Vector2(1.15, 0.6),
			Vector2(1.0, 1.5), Vector2(0.85, 2.2), Vector2(0.95, 2.45), Vector2(0, 2.5)]), 3), Color.WHITE, 22, 0.9)
		var spikes := MeshKit.Part.new()
		for i in 8:
			var a := TAU * i / 8.0 + 0.2
			var base := Vector3(cos(a) * 0.8, 2.35, sin(a) * 0.72)
			spikes.append(MeshKit.tube(PackedVector3Array([base, base + Vector3(cos(a) * 0.15, 0.5 + 0.15 * (i % 2), sin(a) * 0.15)]),
				PackedFloat32Array([0.16, 0.02]), Vector3.RIGHT, 8, Vector2.ONE, PackedColorArray(), 2, 0.5))
		var lumps := MeshKit.Part.new()
		for d in _sphere_dirs(16):
			if d.y < -0.2 or d.z > 0.4:
				continue
			lumps.append(_ell(Vector3.ONE * 0.22, Vector3(d.x * 1.0, 0.6 + d.y * 1.3, d.z * 0.85), 0.8, 6, 10))
		var mouth := _ell(Vector3(0.5, 0.2, 0.06), Vector3(0, 0.8, 0.98), 1.0, 10, 16)
		var teeth := MeshKit.Part.new()
		for x: float in [-0.32, -0.11, 0.11, 0.32]:
			teeth.append(MeshKit.tube(PackedVector3Array([Vector3(x, 0.98, 1.01), Vector3(x, 0.78, 1.04)]),
				PackedFloat32Array([0.06, 0.01]), Vector3.RIGHT, 8, Vector2(1.0, 0.6), PackedColorArray(), 2, 0.5))
		var brows := _both(_tube([Vector3(0.12, 1.92, 0.88), Vector3(0.6, 2.08, 0.72)], [0.07, 0.055], 8))
		return MeshKit.to_mesh([[mound, toon(col)], [spikes, toon(col.darkened(0.25))], [lumps, toon(col.lightened(0.08))],
			[mouth, flat(Color("2a1626"))], [teeth, toon(CREAM)], [brows, flat(Color("2a1626"))]])))
	var glow: Color = era.eyes if era.get("glow", false) else NO_COLOR
	_eyes(root, Vector3(0.33, 1.62, 0.86), Vector3(0.25, 0.05, 1.0), 2.5, glow)
	var pole := Vector3(0.35, 2.4, -0.3)
	_mi(root, _mesh("fortress_flag" + era.id, func():
		var p := _tube([pole, pole + Vector3(0, 1.0, 0)], [0.04, 0.03], 8)
		var flag := _ell(Vector3(0.35, 0.2, 0.02), pole + Vector3(-0.35, 0.78, 0), 1.0, 8, 14)
		var extra := MeshKit.Part.new()
		match era.id:
			"pond":
				# Big crayfish claws poking out of the walls.
				extra = _both(_tube([Vector3(0.7, 0.6, 0.6), Vector3(1.1, 0.75, 0.9), Vector3(1.2, 1.1, 0.8)], [0.09, 0.07, 0.02], 10))
			"medieval":
				# Square battlements along the front.
				for i in 5:
					var a := PI * (0.15 + 0.175 * i)
					extra.append(_ell(Vector3(0.2, 0.22, 0.2), Vector3(cos(a) * 0.95, 2.5, sin(a) * 0.86), 0.35, 6, 8))
		var extra_mat: Material = toon(accent)
		return MeshKit.to_mesh([[p, toon(Color("6b5a4a"))], [flag, toon(Color("e0505e") if era.id == "medieval" else accent)],
			[extra, extra_mat]])))
	if era.id == "medieval":
		var helm := helmet()
		helm.position = Vector3(0, 2.4, 0.05)
		helm.scale = Vector3.ONE * 4.2
		root.add_child(helm)
	return root


# --- Scenery --------------------------------------------------------------------------------

## A lush kelp stalk: a wavy stem with big ruffled blades and little gas-float
## bulbs, darker at the root and sunlit at the tip.
static func kelp(height: float, col: Color, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Kelp"
	var key := "kelp%s%s%d" % [snappedf(height, 0.5), col.to_html(), seed_value % 3]
	_mi(root, _mesh(key, func():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value % 3
		var pts := []
		var radii := []
		for i in 7:
			var f := i / 6.0
			pts.append(Vector3(sin(i * 1.3 + seed_value % 3) * 0.1 * f, f * height, cos(i * 1.7) * 0.06 * f))
			radii.append(lerpf(0.075, 0.03, f))
		var stem := _tube(pts, radii, 8)
		var leaves := MeshKit.Part.new()
		var bulbs := MeshKit.Part.new()
		var y := 0.35
		var side := 1.0
		while y < height - 0.15:
			var f := y / height
			var size := lerpf(1.0, 0.7, f)
			var stem_x := sin(f * 6.0 * 1.3 + seed_value % 3) * 0.1 * f
			leaves.append(_rotated(_ell(Vector3(0.3 * size, 0.022, 0.11 * size), Vector3(0.27 * size, 0, 0), 0.9, 6, 12),
				Vector3(rng.randf_range(-0.35, 0.35), 0.0 if side > 0.0 else PI, rng.randf_range(0.35, 0.7)), Vector3(stem_x, y, 0)))
			bulbs.append(_ell(Vector3.ONE * 0.045 * size, Vector3(stem_x + side * 0.05, y - 0.02, 0.0), 1.0, 6, 8))
			y += rng.randf_range(0.26, 0.38)
			side = -side
		var body := stem.append(leaves)
		_shade_by_height(body, col.darkened(0.3), col.lightened(0.18))
		return MeshKit.to_mesh([[body, toon(Color.WHITE, true, true, col.darkened(0.6))], [bulbs, toon(Color("e8c870"))]])))
	return root


## Paints a part's vertex colours from `bottom` (lowest point) to `top` (highest).
static func _shade_by_height(part: MeshKit.Part, bottom: Color, top: Color) -> void:
	var lo := INF
	var hi := -INF
	for v in part.verts:
		lo = minf(lo, v.y)
		hi = maxf(hi, v.y)
	var span := maxf(hi - lo, 0.001)
	for i in part.verts.size():
		part.colors[i] = bottom.lerp(top, smoothstep(0.0, 1.0, (part.verts[i].y - lo) / span))


## A craggy background rock formation: a ridge of rounded boulders leaning on
## each other, darker at the base and sunlit on top, with moss pads draped over
## the crowns and little coral sprigs poking out.
static func rock_formation(col: Color, moss: Color, sprig: Color, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "RockFormation"
	var key := "rockform%s%s%s%d" % [col.to_html(), moss.to_html(), sprig.to_html(), seed_value % 6]
	_mi(root, _mesh(key, func():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value % 6 + 101
		var boulders := MeshKit.Part.new()
		var caps := MeshKit.Part.new()
		var sprigs := MeshKit.Part.new()
		var count := 3 + rng.randi() % 3
		for i in count:
			# The middle boulder is the biggest; the others shrink toward the ends.
			var t := (i - (count - 1) * 0.5) / maxf(count * 0.5, 1.0)
			var big := 1.0 - absf(t) * 0.55
			var w := rng.randf_range(0.55, 0.85) * big
			var h := rng.randf_range(0.55, 0.95) * big * (1.35 if i == int(count / 2.0) else 1.0)
			var c := Vector3(t * 1.5 + rng.randf_range(-0.15, 0.15), h * 0.45, rng.randf_range(-0.35, 0.35))
			boulders.append(_ell(Vector3(w, h, w * rng.randf_range(0.75, 0.95)), c, rng.randf_range(0.88, 1.0), 12, 16))
			var top := c + Vector3(rng.randf_range(-0.1, 0.1) * w, h * 0.86, 0)
			caps.append(_ell(Vector3(w * 0.62, 0.11, w * 0.52), top, 1.0, 6, 12))
			caps.append(_ell(Vector3(w * 0.3, 0.07, w * 0.26), top + Vector3(w * 0.45, -h * 0.18, 0.1), 1.0, 5, 8))
			if rng.randf() < 0.7:
				for k in rng.randi_range(2, 3):
					var b := top + Vector3(rng.randf_range(-0.4, 0.4) * w, 0.05, rng.randf_range(-0.3, 0.3) * w)
					var tip := b + Vector3(rng.randf_range(-0.14, 0.14), rng.randf_range(0.3, 0.45), 0.04)
					sprigs.append(_tube([b, b.lerp(tip, 0.5) + Vector3(0.05, 0, 0), tip], [0.05, 0.04, 0.03], 6))
					sprigs.append(_ell(Vector3.ONE * 0.05, tip, 1.0, 4, 6))
		_shade_by_height(boulders, col.darkened(0.3), col.lightened(0.16))
		return MeshKit.to_mesh([[boulders, toon(Color.WHITE, true, true, col.darkened(0.55))], [caps, toon(moss)], [sprigs, toon(sprig)]])))
	return root


## A round reef outcrop for the middle of the battlefield: a tall boulder with a
## ring of smaller ones heaped around it, mossy crowns and coral sprigs. About
## 1.1 m in radius at scale 1 (so scale = blocking radius / 1.1).
static func outcrop(col: Color, moss: Color, sprig: Color, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Outcrop"
	var key := "outcrop%s%s%s%d" % [col.to_html(), moss.to_html(), sprig.to_html(), seed_value % 4]
	_mi(root, _mesh(key, func():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value % 4 + 211
		var boulders := MeshKit.Part.new()
		var caps := MeshKit.Part.new()
		var sprigs := MeshKit.Part.new()
		var stones := [[Vector3(0.62, 1.0, 0.58), Vector3(0.0, 0.42, 0.0)]]
		var count := 5 + rng.randi() % 3
		for i in count:
			var a := TAU * i / count + rng.randf_range(-0.25, 0.25)
			var w := rng.randf_range(0.34, 0.5)
			var h := rng.randf_range(0.36, 0.66)
			var d := rng.randf_range(0.55, 0.72)
			stones.append([Vector3(w, h, w * rng.randf_range(0.8, 1.0)), Vector3(cos(a) * d, h * 0.3, sin(a) * d)])
		for s in stones:
			var size: Vector3 = s[0]
			var c: Vector3 = s[1]
			boulders.append(_ell(size, c, rng.randf_range(0.86, 0.98), 12, 16))
			var top := c + Vector3(rng.randf_range(-0.1, 0.1) * size.x, size.y * 0.86, 0)
			caps.append(_ell(Vector3(size.x * 0.62, 0.1, size.z * 0.55), top, 1.0, 6, 12))
			if rng.randf() < 0.6:
				for k in rng.randi_range(1, 3):
					var b := top + Vector3(rng.randf_range(-0.35, 0.35) * size.x, 0.04, rng.randf_range(-0.3, 0.3) * size.z)
					var tip := b + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.25, 0.4), rng.randf_range(-0.08, 0.08))
					sprigs.append(_tube([b, b.lerp(tip, 0.5) + Vector3(0.04, 0, 0), tip], [0.045, 0.036, 0.028], 6))
					sprigs.append(_ell(Vector3.ONE * 0.045, tip, 1.0, 4, 6))
		_shade_by_height(boulders, col.darkened(0.32), col.lightened(0.18))
		return MeshKit.to_mesh([[boulders, toon(Color.WHITE, true, true, col.darkened(0.55))], [caps, toon(moss)], [sprigs, toon(sprig)]])))
	return root


## A small background fish (for schools swimming in the distance). Faces +Z.
static func school_fish_mesh(col: Color) -> Mesh:
	return _mesh("schoolfish" + col.to_html(), func():
		var body := _ell(Vector3(0.07, 0.11, 0.2), Vector3.ZERO, 1.0, 8, 12)
		var fins := _ell(Vector3(0.012, 0.09, 0.07), Vector3(0, 0, -0.22), 1.0, 6, 8)
		fins.append(_ell(Vector3(0.01, 0.05, 0.06), Vector3(0, 0.1, -0.02), 1.0, 6, 8))
		var eyes := _both(_ell(Vector3.ONE * 0.018, Vector3(0.055, 0.03, 0.12), 1.0, 6, 8))
		return MeshKit.to_mesh([[body, toon(col, false)], [fins, toon(col.darkened(0.15), false)], [eyes, flat(LINE)]]))


static func coral(col: Color, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Coral"
	_mi(root, _mesh("coral%s%d" % [col.to_html(), seed_value % 4], func():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value % 4 + 10
		var p := _ell(Vector3(0.25, 0.12, 0.2), Vector3(0, 0.05, 0), 1.0, 8, 12)
		for i in 6:
			var a := rng.randf() * TAU
			var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.15, 0.4)
			var h := rng.randf_range(0.5, 1.0)
			var start := Vector3(lean.x * 0.3, 0.05, lean.z * 0.3)
			p.append(_tube([start, start + lean * 0.5 + Vector3(0, h * 0.5, 0), start + lean + Vector3(0, h, 0)], [0.07, 0.055, 0.045], 8))
			p.append(_ell(Vector3.ONE * 0.06, start + lean + Vector3(0, h, 0), 1.0, 6, 10))
		return MeshKit.to_mesh([[p, toon(col)]])))
	return root


static func rock(size: Vector3, col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Rock"
	_mi(root, _mesh("rock%s%s" % [size, col.to_html()], func():
		return MeshKit.to_mesh([[_ell(size, Vector3(0, size.y * 0.55, 0), 0.8, 10, 14), toon(col)]])))
	return root


static func ammonite(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Ammonite"
	_mi(root, _mesh("ammonite" + col.to_html(), func():
		var stripes := [col, col.lightened(0.2), col, col.darkened(0.12)]
		return MeshKit.to_mesh([[_spiral_shell(0.7, stripes), toon(Color.WHITE, true, true, col.darkened(0.55))]])), Vector3(0, 0.4, 0))
	return root


static func anemone(col: Color, tip: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Anemone"
	_mi(root, _mesh("anemone" + col.to_html(), func():
		var base := _tube([Vector3(0, 0, 0), Vector3(0, 0.25, 0)], [0.16, 0.14], 14)
		var tentacles := MeshKit.Part.new()
		for i in 12:
			var a := TAU * i / 12.0
			var d := Vector3(cos(a), 0, sin(a))
			tentacles.append(_tube([d * 0.08 + Vector3(0, 0.25, 0), d * 0.18 + Vector3(0, 0.45, 0), d * 0.22 + Vector3(0, 0.6, 0)],
				[0.03, 0.025, 0.02], 6, Vector2.ONE, Vector3.ZERO, PackedColorArray([col, tip, tip])))
		return MeshKit.to_mesh([[base, toon(col)], [tentacles, toon(Color.WHITE, true, true, col.darkened(0.55))]])))
	return root


static func chest() -> Node3D:
	var root := Node3D.new()
	root.name = "Chest"
	_mi(root, _mesh("chest", func():
		var box := _ell(Vector3(0.42, 0.2, 0.28), Vector3(0, 0.2, 0), 0.3, 10, 16)
		var lid := _ell(Vector3(0.43, 0.13, 0.29), Vector3(0, 0.42, 0), 0.5, 10, 16)
		var bands := _loop(Vector3(-0.25, 0.3, 0), Vector2(0.3, 0.3), Vector3.UP, Vector3.BACK, 0.025)
		bands.append(_loop(Vector3(0.25, 0.3, 0), Vector2(0.3, 0.3), Vector3.UP, Vector3.BACK, 0.025))
		var coins := MeshKit.Part.new()
		for i in 9:
			var a := i * 2.4
			coins.append(_ell(Vector3(0.07, 0.015, 0.07), Vector3(0.55 + cos(a) * 0.15 * (i % 3), 0.02 + 0.03 * (i % 3), sin(a) * 0.2), 1.0, 6, 12))
		return MeshKit.to_mesh([[box, toon(Color("9a6a45"))], [lid, toon(Color("b07e52"))], [bands, toon(GOLD)], [coins, toon(GOLD)]])))
	return root


static func mast() -> Node3D:
	var root := Node3D.new()
	root.name = "Mast"
	_mi(root, _mesh("mast", func():
		var pole := _tube([Vector3(0, -0.2, 0), Vector3(0.35, 4.2, 0)], [0.11, 0.07], 10)
		pole.append(_tube([Vector3(-0.8, 3.0, 0), Vector3(1.4, 3.3, 0)], [0.05, 0.05], 8))
		var sail := _rotated(_ell(Vector3(0.95, 0.9, 0.04), Vector3.ZERO, 0.8, 10, 16), Vector3(0, 0, -0.08), Vector3(0.35, 2.15, 0.05))
		var hull := _ell(Vector3(1.6, 0.35, 0.6), Vector3(0.3, 0.1, 0), 0.6, 10, 18)
		return MeshKit.to_mesh([[pole, toon(Color("8a5e3c"))], [sail, toon(Color("e9dcc0"))], [hull, toon(Color("6e4a30"))]])))
	return root


static func neon_pillar(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "NeonPillar"
	_mi(root, _mesh("neon" + col.to_html(), func():
		var pillar := _tube([Vector3(0, 0, 0), Vector3(0, 2.2, 0)], [0.18, 0.15], 12)
		var rings := MeshKit.Part.new()
		for y: float in [0.5, 1.1, 1.7]:
			rings.append(_loop(Vector3(0, y, 0), Vector2(0.19, 0.19), Vector3.RIGHT, Vector3.BACK, 0.03))
		var orb := _ell(Vector3.ONE * 0.16, Vector3(0, 2.4, 0), 1.0, 10, 14)
		return MeshKit.to_mesh([[pillar, toon(Color("4a4f80"))], [rings, flat(col)], [orb, flat(col)]])))
	return root


static func starfish(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Starfish"
	_mi(root, _mesh("star" + col.to_html(), func():
		var p := _ell(Vector3(0.09, 0.04, 0.09), Vector3(0, 0.03, 0), 1.0, 6, 10)
		for i in 5:
			var a := TAU * i / 5.0
			p.append(_tube([Vector3(0, 0.03, 0), Vector3(cos(a) * 0.2, 0.025, sin(a) * 0.2)], [0.05, 0.02], 8, Vector2(1.0, 0.6), Vector3.UP))
		return MeshKit.to_mesh([[p, toon(col)]])))
	return root


# =============================================================================================
# Tug-of-war update: new critters, era gear, vehicles, bases and projectiles.
# =============================================================================================

## Axolotl head landmarks, relative to its HatSocket (see tools/build_axolotl.gd).
const AXO_HEAD := Vector3(0, -0.22, 0.0)
const AXO_EYE := Vector3(0.146, -0.258, 0.265)
const AXO_EYE_N := Vector3(0.237, -0.121, 0.964)


## Part of a ring of tube from angle `from_a` to `to_a` (radians).
static func _arc(center: Vector3, radius: Vector2, axis_a: Vector3, axis_b: Vector3, r: float, from_a: float, to_a: float, sides := 8) -> MeshKit.Part:
	var pts := PackedVector3Array()
	for k in 17:
		var a := lerpf(from_a, to_a, k / 16.0)
		pts.append(center + axis_a * cos(a) * radius.x + axis_b * sin(a) * radius.y)
	var radii := PackedFloat32Array()
	radii.resize(pts.size())
	radii.fill(r)
	return MeshKit.tube(pts, radii, axis_a.cross(axis_b), sides)


static func _marker(parent: Node3D, marker_name: String, pos: Vector3) -> Marker3D:
	var m := Marker3D.new()
	m.name = marker_name
	m.position = pos
	parent.add_child(m)
	return m


## A small disc lying on a surface point, facing `normal` (spots, lenses, portholes).
static func _decal(radii: Vector3, pos: Vector3, normal: Vector3) -> MeshKit.Part:
	return _ell(radii, Vector3.ZERO, 1.0, 6, 10).transformed(Transform3D(MeshKit.basis_facing(normal), pos))


# --- New critters ------------------------------------------------------------------------------

static func squid(body_col: Color, fin_col: Color, glow := NO_COLOR, hat := "") -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Squid"
	rig.style = "swim"
	var body := _pivot(rig, "Body", Vector3(0, 0.46, 0))
	_mi(body, _mesh("squid" + body_col.to_html() + fin_col.to_html(), func():
		var mantle := _ell(Vector3(0.16, 0.3, 0.15), Vector3(0, 0.24, -0.03), 1.0, 14, 18)
		mantle.append(_ell(Vector3(0.19, 0.15, 0.17), Vector3(0, -0.02, 0.0), 1.0, 12, 18))
		var spots := MeshKit.Part.new()
		for sp: Vector3 in [Vector3(0.07, 0.34, 0.09), Vector3(-0.08, 0.27, 0.1), Vector3(0.0, 0.44, 0.06), Vector3(0.1, 0.2, 0.08)]:
			spots.append(_decal(Vector3(0.028, 0.028, 0.01), sp, Vector3(sp.x, (sp.y - 0.24) * 0.3, sp.z + 0.03)))
		var mouth := _loop(Vector3(0, -0.09, 0.165), Vector2(0.028, 0.02), Vector3.RIGHT, Vector3.UP, 0.01)
		return MeshKit.to_mesh([[mantle, toon(body_col)], [spots, toon(fin_col, false)], [mouth, flat(LINE)]])))
	_eyes(body, Vector3(0.1, 0.03, 0.135), Vector3(0.5, 0.1, 0.85), 0.85, glow)
	_brows(body, Vector3(0.05, 0.12, 0.17), Vector3(0.16, 0.15, 0.12), 0.014)
	for s: float in [1.0, -1.0]:
		var fin := _pivot(body, "FinL" if s > 0.0 else "FinR", Vector3(0.12 * s, 0.44, -0.03))
		_mi(fin, _mesh("squid_fin%s%s" % [s, fin_col.to_html()], func():
			var p := _rotated(_ell(Vector3(0.12, 0.07, 0.022), Vector3.ZERO, 1.0, 8, 12), Vector3(0, 0, -0.5 * s), Vector3(0.08 * s, 0.0, 0))
			return MeshKit.to_mesh([[p, toon(fin_col)]])))
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		var d := Vector3(cos(a), 0, sin(a))
		var leg := _pivot(body, "Leg%d" % i, d * 0.09 + Vector3(0, -0.12, 0))
		_mi(leg, _mesh("squid_leg%d%s" % [i, body_col.to_html()], func():
			var p := _tube([Vector3.ZERO, d * 0.07 + Vector3(0, -0.12, 0), d * 0.15 + Vector3(0, -0.24, 0), d * 0.21 + Vector3(0, -0.28, 0.03)],
				[0.038, 0.03, 0.02, 0.012], 8)
			return MeshKit.to_mesh([[p, toon(body_col.darkened(0.06))]])))
	_add_hat(body, hat, Vector3(0, 0.52, -0.03), 0.8)
	return rig


## A baby axolotl tadpole with tiny gills (pet).
static func tadpole(col: Color, col2: Color) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Tadpole"
	rig.style = "swim"
	var body := _pivot(rig, "Body", Vector3(0, 0.14, 0))
	_mi(body, _mesh("tadpole" + col.to_html() + col2.to_html(), func():
		var b := _ell(Vector3(0.13, 0.11, 0.14), Vector3(0, 0, 0.02), 1.0, 12, 18)
		var belly := _ell(Vector3(0.1, 0.06, 0.1), Vector3(0, -0.05, 0.04), 1.0, 8, 12)
		var gills := MeshKit.Part.new()
		for side: float in [1.0, -1.0]:
			for k in 3:
				var base := Vector3(0.1 * side, 0.03 + k * 0.025, -0.02)
				gills.append(_tube([base, base + Vector3(0.07 * side, 0.03 - k * 0.02, -0.04)], [0.014, 0.008], 6))
		var cheeks := _both(_ell(Vector3(0.025, 0.015, 0.008), Vector3(0.075, -0.02, 0.135), 1.0, 6, 10))
		return MeshKit.to_mesh([[b, toon(col)], [belly, toon(col2)], [gills, toon(Color("ff8fb4"))], [cheeks, toon(Color("ff9ebd"), false)]])))
	_eyes(body, Vector3(0.065, 0.04, 0.12), Vector3(0.45, 0.25, 0.85), 0.45)
	_line(body, "tadsmile", [Vector3(-0.025, -0.01, 0.158), Vector3(0, -0.02, 0.163), Vector3(0.025, -0.01, 0.158)], 0.007)
	var tail := _pivot(body, "Tail", Vector3(0, 0.0, -0.1))
	_mi(tail, _mesh("tadpole_tail" + col.to_html() + col2.to_html(), func():
		var p := _ell(Vector3(0.018, 0.075, 0.17), Vector3(0, 0.0, -0.13), 1.0, 8, 14)
		p.append(_tube([Vector3(0, 0, 0.0), Vector3(0, 0, -0.18)], [0.045, 0.015], 8))
		return MeshKit.to_mesh([[p, toon(col2.lerp(col, 0.4))]])))
	return rig


# --- Head-wear (sits on the axolotl's HatSocket) -----------------------------------------------

static func eyepatch() -> Node3D:
	var root := Node3D.new()
	root.name = "Eyepatch"
	_mi(root, _mesh("eyepatch", func():
		var band := _loop(Vector3.ZERO, Vector2(0.405, 0.315), Vector3.RIGHT, Vector3.BACK, 0.016)
		band = band.transformed(Transform3D(Basis(Vector3.BACK, 0.38), AXO_HEAD + Vector3(0, 0.04, 0)))
		var n := Vector3(-AXO_EYE_N.x, AXO_EYE_N.y, AXO_EYE_N.z).normalized()
		var patch := _decal(Vector3(0.078, 0.072, 0.022), Vector3(-AXO_EYE.x, AXO_EYE.y, AXO_EYE.z) + n * 0.02, n)
		return MeshKit.to_mesh([[band, toon(Color("2e2433"))], [patch, toon(Color("2e2433"))]])))
	return root


## Diving goggles over both eyes, with a strap round the back of the head.
static func goggles(rim_col := Color("ffd25c")) -> Node3D:
	var root := Node3D.new()
	root.name = "Goggles"
	_mi(root, _mesh("goggles" + rim_col.to_html(), func():
		var rims := MeshKit.Part.new()
		var lenses := MeshKit.Part.new()
		for side: float in [1.0, -1.0]:
			var n := Vector3(AXO_EYE_N.x * side, AXO_EYE_N.y, AXO_EYE_N.z).normalized()
			var b := MeshKit.basis_facing(n)
			var p := Vector3(AXO_EYE.x * side, AXO_EYE.y, AXO_EYE.z) + n * 0.03
			rims.append(_loop(p, Vector2(0.088, 0.082), b.x, b.y, 0.024))
			lenses.append(_ell(Vector3(0.082, 0.077, 0.016), Vector3.ZERO, 1.0, 8, 12).transformed(Transform3D(b, p)))
		rims.append(_tube([Vector3(0.07, -0.235, 0.315), Vector3(0, -0.222, 0.33), Vector3(-0.07, -0.235, 0.315)], [0.015, 0.015, 0.015], 6))
		var strap := _arc(AXO_HEAD + Vector3(0, -0.035, 0), Vector2(0.4, 0.31), Vector3.RIGHT, Vector3.BACK, 0.02, PI * 0.88, PI * 2.12)
		return MeshKit.to_mesh([[rims, toon(rim_col)], [lenses, glass()], [strap, toon(Color("2e3470"))]])))
	return root


## Tiny aviator goggles pushed up on an enemy critter's head (Modern Aquarium era).
static func critter_goggles() -> Node3D:
	var root := Node3D.new()
	root.name = "Goggles"
	_mi(root, _mesh("critter_goggles", func():
		var rims := MeshKit.Part.new()
		var lenses := MeshKit.Part.new()
		for side: float in [1.0, -1.0]:
			var n := Vector3(0.15 * side, 0.7, 1.0).normalized()
			var b := MeshKit.basis_facing(n)
			var p := Vector3(0.055 * side, 0.03, 0.05)
			rims.append(_loop(p, Vector2(0.045, 0.045), b.x, b.y, 0.012))
			lenses.append(_ell(Vector3(0.042, 0.042, 0.01), Vector3.ZERO, 1.0, 6, 10).transformed(Transform3D(b, p)))
		var strap := _loop(Vector3(0, 0.0, 0), Vector2(0.12, 0.1), Vector3.RIGHT, Vector3.BACK, 0.012)
		return MeshKit.to_mesh([[rims, toon(GOLD)], [lenses, glass()], [strap, toon(Color("2e3470"))]])))
	return root


## Backwards baseball cap.
static func cap(col := Color("7fe0e8")) -> Node3D:
	var root := Node3D.new()
	root.name = "Cap"
	_mi(root, _mesh("cap" + col.to_html(), func():
		var dome := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.13), Vector2(0.12, 0.115),
			Vector2(0.2, 0.05), Vector2(0.222, -0.02), Vector2(0, -0.02)]), 3), Color.WHITE, 24)
		var brim := _ell(Vector3(0.16, 0.022, 0.15), Vector3(0, -0.01, -0.27), 1.0, 8, 14)
		var button := _ell(Vector3.ONE * 0.025, Vector3(0, 0.135, 0), 1.0, 6, 8)
		return MeshKit.to_mesh([[dome, toon(col)], [brim, toon(col.darkened(0.2))], [button, toon(Color("fff0f4"))]])))
	return root


## A lily pad hat with a little pink lotus on top.
static func lily_hat() -> Node3D:
	var root := Node3D.new()
	root.name = "LilyHat"
	_mi(root, _mesh("lily_hat", func():
		var pad := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.035), Vector2(0.28, 0.02),
			Vector2(0.31, 0.0), Vector2(0.28, -0.015), Vector2(0, -0.01)]), 2), Color.WHITE, 28)
		var veins := MeshKit.Part.new()
		for k in 7:
			var a := TAU * k / 7.0
			veins.append(_tube([Vector3(0, 0.035, 0), Vector3(cos(a) * 0.26, 0.022, sin(a) * 0.26)], [0.008, 0.005], 5))
		var petals := MeshKit.Part.new()
		for k in 6:
			var a := TAU * k / 6.0
			petals.append(_rotated(_ell(Vector3(0.045, 0.022, 0.09), Vector3(0, 0, 0.07), 1.0, 6, 10), Vector3(-0.7, a, 0), Vector3(0, 0.06, 0)))
		var heart := _ell(Vector3.ONE * 0.035, Vector3(0, 0.08, 0), 1.0, 6, 10)
		return MeshKit.to_mesh([[pad, toon(Color("7fcf6a"))], [veins, toon(Color("5aa84a"), false)],
			[petals, toon(Color("ffb3d0"))], [heart, toon(GOLD)]])))
	return root


## Ninja headband with a glowing plate and trailing tails.
static func headband(glow := Color("ff6fd0")) -> Node3D:
	var root := Node3D.new()
	root.name = "Headband"
	_mi(root, _mesh("headband" + glow.to_html(), func():
		var band := _loop(AXO_HEAD + Vector3(0, 0.13, 0), Vector2(0.35, 0.272), Vector3.RIGHT, Vector3.BACK, 0.03, 10)
		var tails := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			tails.append(_tube([Vector3(0.03 * s, -0.09, -0.27), Vector3(0.08 * s, -0.14, -0.38), Vector3(0.05 * s, -0.22, -0.48)],
				[0.025, 0.02, 0.012], 6, Vector2(1.0, 0.4), Vector3.RIGHT))
		var plate := _decal(Vector3(0.07, 0.04, 0.015), Vector3(0, -0.09, 0.275), Vector3(0, 0.1, 1.0))
		return MeshKit.to_mesh([[band, toon(Color("2e3470"))], [tails, toon(Color("2e3470"))], [plate, flat(glow)]])))
	return root


## Robotic gill-cannons on both sides of the head. Muzzles: MuzzleL / MuzzleR.
static func gill_cannons(glow := Color("6fffb0")) -> Node3D:
	var root := Node3D.new()
	root.name = "GillCannons"
	_mi(root, _mesh("gill_cannons" + glow.to_html(), func():
		var metal := MeshKit.Part.new()
		var rings := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			var base := Vector3(0.36 * s, -0.13, -0.02)
			metal.append(_tube([base + Vector3(0, 0, -0.1), base + Vector3(0, 0, 0.16)], [0.05, 0.045], 12))
			metal.append(_tube([base + Vector3(-0.05 * s, 0.0, 0.0), base + Vector3(-0.12 * s, -0.02, 0.0)], [0.025, 0.025], 6))
			rings.append(_loop(base + Vector3(0, 0, 0.15), Vector2(0.045, 0.045), Vector3.RIGHT, Vector3.UP, 0.015))
			rings.append(_loop(base + Vector3(0, 0, 0.0), Vector2(0.052, 0.052), Vector3.RIGHT, Vector3.UP, 0.01))
		return MeshKit.to_mesh([[metal, toon(Color("c0c8e8"))], [rings, flat(glow)]])))
	_marker(root, "MuzzleL", Vector3(0.36, -0.13, 0.2))
	_marker(root, "MuzzleR", Vector3(-0.36, -0.13, 0.2))
	return root


## A fin tiara with glowing orbs (Abyssal Siren).
static func siren_crown() -> Node3D:
	var root := Node3D.new()
	root.name = "SirenCrown"
	_mi(root, _mesh("siren_crown", func():
		var band := _loop(Vector3(0, -0.01, 0.0), Vector2(0.2, 0.2), Vector3.RIGHT, Vector3.BACK, 0.022)
		var fins := MeshKit.Part.new()
		var orbs := MeshKit.Part.new()
		for k in 3:
			var a := PI * 0.5 + (k - 1) * 0.7
			var base := Vector3(cos(a) * 0.2, 0.0, sin(a) * 0.2)
			var h := 0.2 if k == 1 else 0.14
			fins.append(_rotated(_ell(Vector3(0.05, h, 0.012), Vector3(0, h * 0.8, 0), 1.0, 8, 10), Vector3(0, -a + PI * 0.5, (k - 1) * -0.35), base))
			orbs.append(_ell(Vector3.ONE * 0.03, base + Vector3((k - 1) * -0.06, h * 1.65, 0), 1.0, 6, 8))
		return MeshKit.to_mesh([[band, toon(Color("8a62e0"))], [fins, toon(Color("c39bff"))], [orbs, flat(Color("ff9ef0"))]])))
	return root


# --- Held gear (+Z of the item = along the arm; the hand is at the origin) -----------------------

## A tiny cutlass with a scallop-shell guard.
static func cutlass() -> Node3D:
	var root := Node3D.new()
	root.name = "Cutlass"
	_mi(root, _mesh("cutlass", func():
		var grip := _tube([Vector3(0, 0, -0.06), Vector3(0, 0, 0.035)], [0.017, 0.017], 8)
		var guard := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.012), Vector2(0.06, 0.008),
			Vector2(0.075, -0.005), Vector2(0, -0.012)]), 2), Color.WHITE, 16)
		guard = _rotated(guard, Vector3(PI / 2.0, 0, 0), Vector3(0, 0, 0.045))
		var blade := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.055), Vector3(0, 0.015, 0.18), Vector3(0, 0.045, 0.29), Vector3(0, 0.09, 0.36)]),
			PackedFloat32Array([0.03, 0.033, 0.026, 0.004]), Vector3.RIGHT, 10, Vector2(1.0, 0.25), PackedColorArray(), 3, 0.4)
		return MeshKit.to_mesh([[grip, toon(Color("7a4a5a"))], [guard, toon(Color("ffc0d4"))], [blade, toon(Color("e3ecf7"))]])))
	return root


static func harpoon_gun() -> Node3D:
	var root := Node3D.new()
	root.name = "HarpoonGun"
	_mi(root, _mesh("harpoon_gun", func():
		var stock := _tube([Vector3(0, 0.07, -0.16), Vector3(0, 0.07, 0.16)], [0.05, 0.045], 14)
		var barrel := _tube([Vector3(0, 0.09, 0.14), Vector3(0, 0.09, 0.3)], [0.024, 0.024], 8)
		var tip := MeshKit.tube(PackedVector3Array([Vector3(0, 0.09, 0.29), Vector3(0, 0.09, 0.4)]), PackedFloat32Array([0.038, 0.004]),
			Vector3.UP, 8, Vector2(1.0, 0.35), PackedColorArray(), 2, 0.4)
		var coil := _loop(Vector3(0.055, 0.06, -0.02), Vector2(0.04, 0.04), Vector3.UP, Vector3.BACK, 0.013)
		var grip := _tube([Vector3(0, -0.05, -0.02), Vector3(0, 0.04, 0.0)], [0.026, 0.026], 8)
		return MeshKit.to_mesh([[stock, toon(Color("d9a35b"))], [barrel, toon(Color("6b5a4a"))], [tip, toon(GOLD)],
			[coil, toon(Color("6fbf73"))], [grip, toon(Color("8a5e3c"))]])))
	_marker(root, "Muzzle", Vector3(0, 0.09, 0.42))
	return root


## A spiral conch shell trumpet.
static func conch() -> Node3D:
	var root := Node3D.new()
	root.name = "Conch"
	_mi(root, _mesh("conch", func():
		var stripes := [Color("fff0e0"), Color("ffc0d4"), Color("fff0e0"), Color("ffa3b8")]
		var shell := _rotated(_spiral_shell(0.22, stripes), Vector3(0, -PI / 2.0, 0), Vector3(0, 0.05, 0.08))
		var mouthpiece := _tube([Vector3(0, 0.05, -0.02), Vector3(0, 0.05, -0.09)], [0.022, 0.016], 8)
		return MeshKit.to_mesh([[shell, toon(Color.WHITE, true, true, Color("b04f78"))], [mouthpiece, toon(GOLD)]])))
	return root


## A waterproof stun-baton with a glowing tip.
static func baton() -> Node3D:
	var root := Node3D.new()
	root.name = "Baton"
	_mi(root, _mesh("baton", func():
		var grip := _tube([Vector3(0, 0, -0.05), Vector3(0, 0, 0.06)], [0.022, 0.022], 8)
		var guard := _loop(Vector3(0, 0, 0.065), Vector2(0.034, 0.034), Vector3.RIGHT, Vector3.UP, 0.012)
		var shaft := _tube([Vector3(0, 0, 0.06), Vector3(0, 0, 0.27)], [0.02, 0.02], 8)
		var tip := _ell(Vector3.ONE * 0.036, Vector3(0, 0, 0.29), 1.0, 8, 10)
		return MeshKit.to_mesh([[grip, toon(Color("2e3470"))], [guard, toon(GOLD)], [shaft, toon(Color("ffd25c"))], [tip, flat(Color("6ff8ff"))]])))
	return root


## A high-pressure super soaker rifle.
static func soaker() -> Node3D:
	var root := Node3D.new()
	root.name = "Soaker"
	_mi(root, _mesh("soaker", func():
		var body := _tube([Vector3(0, 0.08, -0.2), Vector3(0, 0.08, 0.18)], [0.055, 0.05], 14)
		var tank := _ell(Vector3(0.07, 0.07, 0.1), Vector3(0, 0.17, -0.07), 1.0, 10, 14)
		var barrel := _tube([Vector3(0, 0.1, 0.16), Vector3(0, 0.1, 0.42)], [0.022, 0.02], 10)
		barrel.append(_ell(Vector3.ONE * 0.03, Vector3(0, 0.1, 0.43), 1.0, 6, 8))
		var pump := _tube([Vector3(0, 0.03, 0.12), Vector3(0, 0.03, 0.28)], [0.032, 0.032], 10)
		var grip := _tube([Vector3(0, -0.06, -0.04), Vector3(0, 0.04, -0.02)], [0.026, 0.026], 8)
		var scope := _tube([Vector3(0, 0.155, 0.02), Vector3(0, 0.155, 0.13)], [0.022, 0.022], 10)
		return MeshKit.to_mesh([[body, toon(Color("9cef6c"))], [tank, glass()], [barrel, toon(Color("ff9e40"))],
			[pump, toon(Color("ffd25c"))], [grip, toon(Color("ff9e40"))], [scope, toon(Color("2e3470"))]])))
	_marker(root, "Muzzle", Vector3(0, 0.1, 0.46))
	return root


## Shoulder torpedo launcher that fires bath bombs.
static func bazooka() -> Node3D:
	var root := Node3D.new()
	root.name = "Bazooka"
	_mi(root, _mesh("bazooka", func():
		var tube := _tube([Vector3(0, 0.1, -0.28), Vector3(0, 0.1, 0.3)], [0.085, 0.085], 18)
		var stripes := _loop(Vector3(0, 0.1, -0.12), Vector2(0.088, 0.088), Vector3.RIGHT, Vector3.UP, 0.016)
		stripes.append(_loop(Vector3(0, 0.1, 0.08), Vector2(0.088, 0.088), Vector3.RIGHT, Vector3.UP, 0.016))
		var mouth := MeshKit.tube(PackedVector3Array([Vector3(0, 0.1, 0.28), Vector3(0, 0.1, 0.34)]),
			PackedFloat32Array([0.105, 0.11]), Vector3.UP, 18, Vector2.ONE, PackedColorArray(), 3, 0.3)
		var fins := MeshKit.Part.new()
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4.0
			fins.append(_rotated(_ell(Vector3(0.012, 0.06, 0.07), Vector3(0, 0.11, 0), 1.0, 6, 8), Vector3(0, 0, a), Vector3(0, 0.1, -0.3)))
		var sight := _ell(Vector3(0.025, 0.035, 0.05), Vector3(0, 0.2, 0.05), 0.6, 6, 8)
		var grip := _tube([Vector3(0, -0.04, -0.04), Vector3(0, 0.04, -0.02)], [0.028, 0.028], 8)
		var bomb := _ell(Vector3.ONE * 0.065, Vector3(0, 0.1, 0.29), 1.0, 10, 12)
		return MeshKit.to_mesh([[tube, toon(Color("4fd0c8"))], [stripes, toon(Color("ff9fc6"))], [mouth, toon(Color("ff9fc6"))],
			[fins, toon(Color("ffd25c"))], [sight, toon(Color("2e3470"))], [grip, toon(Color("2e3470"))], [bomb, toon(Color("c9b3ff"))]])))
	_marker(root, "Muzzle", Vector3(0, 0.1, 0.38))
	return root


## A wand with a fizzing air-stone on the end.
static func airstone() -> Node3D:
	var root := Node3D.new()
	root.name = "AirStone"
	_mi(root, _mesh("airstone", func():
		var stick := _tube([Vector3(0, 0, -0.05), Vector3(0, 0, 0.26)], [0.016, 0.014], 8)
		var stone := _ell(Vector3(0.06, 0.055, 0.06), Vector3(0, 0, 0.3), 0.85, 8, 12)
		for d in _sphere_dirs(8):
			stone.append(_ell(Vector3.ONE * 0.018, Vector3(0, 0, 0.3) + d * 0.055, 1.0, 4, 6))
		var bubbles := MeshKit.Part.new()
		for b: Vector3 in [Vector3(0, 0.07, 0.32), Vector3(0.02, 0.13, 0.3), Vector3(-0.01, 0.19, 0.33)]:
			bubbles.append(_ell(Vector3.ONE * (0.025 - b.y * 0.04), b, 1.0, 6, 8))
		return MeshKit.to_mesh([[stick, toon(Color("c9b3ff"))], [stone, toon(Color("b8b4c8"))], [bubbles, glass()]])))
	_marker(root, "Muzzle", Vector3(0, 0, 0.34))
	return root


## Glowing plasma blade. `left` = built for the left hand (blade along -Y).
static func plasma_blade(left := false, col := Color("6ff8ff")) -> Node3D:
	var root := Node3D.new()
	root.name = "PlasmaBlade"
	_mi(root, _mesh("plasma%s%s" % [left, col.to_html()], func():
		var hilt := _tube([Vector3(0, 0, -0.05), Vector3(0, 0, 0.04)], [0.02, 0.02], 8)
		var guard := _loop(Vector3(0, 0, 0.045), Vector2(0.036, 0.036), Vector3.RIGHT, Vector3.UP, 0.012)
		var blade := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.05), Vector3(0, 0, 0.26), Vector3(0, 0, 0.36)]),
			PackedFloat32Array([0.03, 0.028, 0.005]), Vector3.RIGHT, 10, Vector2(1.0, 0.3), PackedColorArray(), 3, 0.4)
		if left:
			var xf := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)
			hilt = hilt.transformed(xf)
			guard = guard.transformed(xf)
			blade = blade.transformed(xf)
		return MeshKit.to_mesh([[hilt, toon(Color("2e3470"))], [guard, flat(col)], [blade, flat(col.lightened(0.35))]])))
	if left:
		root.position = Vector3(0, -0.03, 0.02)
	return root


## Scuba air tank, worn on the back (goes on the axolotl's Torso).
static func air_tank(col := Color("ffd25c")) -> Node3D:
	var root := Node3D.new()
	root.name = "AirTank"
	_mi(root, _mesh("air_tank" + col.to_html(), func():
		var tank := _tube([Vector3(0, 0.0, -0.24), Vector3(0, 0.3, -0.24)], [0.068, 0.068], 14)
		var valve := _tube([Vector3(0, 0.3, -0.24), Vector3(0, 0.36, -0.24)], [0.026, 0.02], 8)
		valve.append(_ell(Vector3(0.04, 0.018, 0.018), Vector3(0, 0.355, -0.24), 1.0, 6, 8))
		var strap := _loop(Vector3(0, 0.17, -0.02), Vector2(0.205, 0.19), Vector3.RIGHT, Vector3.BACK, 0.016)
		return MeshKit.to_mesh([[tank, toon(col)], [valve, toon(Color("c0c8e8"))], [strap, toon(Color("2e3470"))]])))
	return root


# --- Vehicles & mounts ---------------------------------------------------------------------------

## A giant wheeled clam that lobs exploding pufferfish. Push it from behind (-Z).
## Parts: Body, Wheel0-3, Lid (opens to fire), Muzzle.
static func clam_cart() -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "ClamCart"
	rig.style = "roll"
	rig.attack_hit_time = 0.18
	var body := _pivot(rig, "Body")
	_mi(body, _mesh("clam_cart", func():
		var deck := _ell(Vector3(0.36, 0.05, 0.36), Vector3(0, 0.24, 0), 0.45, 8, 16)
		var axles := _tube([Vector3(-0.38, 0.15, 0.2), Vector3(0.38, 0.15, 0.2)], [0.025, 0.025], 8)
		axles.append(_tube([Vector3(-0.38, 0.15, -0.2), Vector3(0.38, 0.15, -0.2)], [0.025, 0.025], 8))
		var bowl := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.27), Vector2(0.22, 0.28),
			Vector2(0.33, 0.33), Vector2(0.37, 0.41), Vector2(0.35, 0.43)]), 2), Color.WHITE, 24, 0.95)
		var ribs := MeshKit.Part.new()
		for k in 10:
			var a := TAU * k / 10.0
			var d := Vector3(cos(a), 0, sin(a) * 0.95)
			ribs.append(_tube([d * 0.12 + Vector3(0, 0.28, 0), d * 0.3 + Vector3(0, 0.33, 0), d * 0.36 + Vector3(0, 0.42, 0)], [0.016, 0.02, 0.016], 6))
		var handle := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			handle.append(_tube([Vector3(0.2 * s, 0.3, -0.33), Vector3(0.22 * s, 0.48, -0.46)], [0.022, 0.02], 6))
		handle.append(_tube([Vector3(0.24, 0.48, -0.46), Vector3(-0.24, 0.48, -0.46)], [0.026, 0.026], 8))
		return MeshKit.to_mesh([[deck, toon(Color("b07e52"))], [axles, toon(Color("6b4a3a"))], [bowl, toon(Color("ffd8e0"))],
			[ribs, toon(Color("ff9ec0"))], [handle, toon(Color("8a5e3c"))]])))
	for i in 4:
		var w := _pivot(body, "Wheel%d" % i, Vector3(0.4 if i % 2 == 0 else -0.4, 0.15, 0.2 if i < 2 else -0.2))
		_mi(w, _mesh("clam_wheel", func():
			var tire := _loop(Vector3.ZERO, Vector2(0.13, 0.13), Vector3.UP, Vector3.BACK, 0.035, 10)
			var hub := _ell(Vector3(0.035, 0.05, 0.05), Vector3.ZERO, 1.0, 8, 10)
			var spokes := MeshKit.Part.new()
			for k in 5:
				var a := TAU * k / 5.0
				spokes.append(_tube([Vector3.ZERO, Vector3(0, cos(a), sin(a)) * 0.12], [0.014, 0.012], 5))
			return MeshKit.to_mesh([[tire, toon(Color("ffd25c"))], [hub, toon(Color("ff7aa6"))], [spokes, toon(Color("fff0f4"))]])))
	var lid := _pivot(body, "Lid", Vector3(0, 0.42, -0.31))
	_mi(lid, _mesh("clam_lid", func():
		var dome := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.16), Vector2(0.2, 0.14),
			Vector2(0.33, 0.06), Vector2(0.37, 0.0), Vector2(0, 0.0)]), 2), Color.WHITE, 24, 0.95, Vector3(0, 0, 0.31))
		var ribs := MeshKit.Part.new()
		for k in 7:
			var a := PI * (0.15 + 0.7 * k / 6.0)
			var d := Vector3(cos(a), 0, sin(a) * 0.95)
			ribs.append(_tube([Vector3(0, 0.16, 0.31), d * 0.22 + Vector3(0, 0.13, 0.31), d * 0.36 + Vector3(0, 0.02, 0.31)], [0.016, 0.02, 0.016], 6))
		return MeshKit.to_mesh([[dome, toon(Color("ffc0d4"))], [ribs, toon(Color("ff9ec0"))]])))
	_eyes(lid, Vector3(0.13, 0.1, 0.6), Vector3(0.35, 0.3, 0.9), 0.8)
	var ammo := _mi(body, puffer_ball_mesh(), Vector3(0, 0.47, 0.05), "Ammo")
	ammo.scale = Vector3.ONE * 1.5
	_marker(body, "Muzzle", Vector3(0, 0.52, 0.22))
	return rig


## A glass-domed water-mech with twin hydro-lasers. The pilot sits on Body/Saddle.
## Parts: Body, Dome, ClawL/ClawR (cannons, with MuzzleL/MuzzleR), LegL/LegR.
static func mech() -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Mech"
	rig.style = "stomp"
	rig.attack_hit_time = 0.15
	var body := _pivot(rig, "Body", Vector3(0, 0.98, 0))
	_mi(body, _mesh("mech_body", func():
		var hull := _ell(Vector3(0.48, 0.3, 0.4), Vector3.ZERO, 0.75, 12, 20)
		var belly := _ell(Vector3(0.34, 0.12, 0.3), Vector3(0, -0.25, 0), 0.8, 8, 14)
		var trim := _loop(Vector3(0, 0.12, 0), Vector2(0.47, 0.39), Vector3.RIGHT, Vector3.BACK, 0.03)
		var lights := MeshKit.Part.new()
		for x: float in [-0.22, -0.11, 0.11, 0.22]:
			lights.append(_decal(Vector3(0.03, 0.03, 0.01), Vector3(x, -0.06, 0.38), Vector3(x, 0, 1)))
		var rim := _loop(Vector3(0, 0.22, 0), Vector2(0.4, 0.4), Vector3.RIGHT, Vector3.BACK, 0.04)
		return MeshKit.to_mesh([[hull, toon(Color("8f86c8"))], [belly, toon(Color("5a5a96"))], [trim, flat(Color("6ff8ff"))],
			[lights, flat(Color("ff6fd0"))], [rim, toon(Color("ffd25c"))]])))
	var dome := _mi(body, _mesh("mech_dome", func():
		return MeshKit.to_mesh([[_ell(Vector3(0.4, 0.5, 0.4), Vector3(0, 0.22, 0), 1.0, 14, 20), glass()]])), Vector3.ZERO, "Dome")
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot(body, "Saddle", Vector3(0, 0.12, 0.0))
	for s: float in [1.0, -1.0]:
		var arm := _pivot(body, "ClawL" if s > 0.0 else "ClawR", Vector3(0.54 * s, -0.02, 0.05))
		_mi(arm, _mesh("mech_cannon", func():
			var shoulder := _ell(Vector3.ONE * 0.13, Vector3.ZERO, 0.8, 10, 14)
			var barrel := _tube([Vector3(0, 0, 0.0), Vector3(0, 0, 0.44)], [0.075, 0.06], 14)
			var tip := _loop(Vector3(0, 0, 0.42), Vector2(0.065, 0.065), Vector3.RIGHT, Vector3.UP, 0.02)
			return MeshKit.to_mesh([[shoulder, toon(Color("5a5a96"))], [barrel, toon(Color("c0c8e8"))], [tip, flat(Color("6ff8ff"))]])))
		_marker(arm, "Muzzle" + ("L" if s > 0.0 else "R"), Vector3(0, 0, 0.48))
		var leg := _pivot(rig, "LegL" if s > 0.0 else "LegR", Vector3(0.25 * s, 0.8, 0))
		_mi(leg, _mesh("mech_leg", func():
			var thigh := _tube([Vector3.ZERO, Vector3(0, -0.35, 0.06), Vector3(0, -0.7, -0.02)], [0.1, 0.085, 0.08], 12)
			var knee := _ell(Vector3.ONE * 0.1, Vector3(0, -0.35, 0.06), 1.0, 8, 12)
			var foot := _ell(Vector3(0.14, 0.07, 0.22), Vector3(0, -0.74, 0.05), 0.7, 8, 14)
			return MeshKit.to_mesh([[thigh, toon(Color("c0c8e8"))], [knee, toon(Color("5a5a96"))], [foot, toon(Color("8f86c8"))]])))
	return rig


# --- Era bases --------------------------------------------------------------------------------------

static func player_base(era: Dictionary) -> Node3D:
	match era.player_base:
		"cave":
			return cave_base()
		"coral":
			return coral_base()
		"tank":
			return glass_tank(false)
		"neon_tank":
			return glass_tank(true)
	return castle()


static func enemy_base(era: Dictionary) -> Node3D:
	match era.enemy_base:
		"submarine":
			return submarine(era)
		"trench":
			return trench(era)
	return fortress(era)


## A coral reef mound with a shell doorway. Gate faces +Z.
static func coral_base() -> Node3D:
	var root := Node3D.new()
	root.name = "CoralBase"
	_mi(root, _mesh("coral_base", func():
		var mound := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0), Vector2(1.45, 0), Vector2(1.4, 0.5),
			Vector2(1.15, 1.4), Vector2(0.8, 2.0), Vector2(0.35, 2.35), Vector2(0, 2.4)]), 3), Color.WHITE, 28, 0.85)
		var bumps := MeshKit.Part.new()
		for d in _sphere_dirs(26):
			if d.y < -0.3 or (d.z > 0.55 and absf(d.x) < 0.45 and d.y < 0.3):
				continue
			bumps.append(_ell(Vector3.ONE * 0.24, Vector3(d.x * 1.05, 0.9 + d.y * 1.3, d.z * 0.88), 0.85, 6, 10))
		var door := _ell(Vector3(0.42, 0.55, 0.07), Vector3(0, 0.5, 1.16), 1.0, 12, 18)
		var arch := _arc(Vector3(0, 0.5, 1.2), Vector2(0.5, 0.62), Vector3.RIGHT, Vector3.UP, 0.075, -0.1, PI + 0.1, 10)
		var windows := MeshKit.Part.new()
		for w: Vector3 in [Vector3(-0.45, 1.5, 0.84), Vector3(0.45, 1.5, 0.84)]:
			windows.append(_decal(Vector3(0.11, 0.15, 0.04), w, Vector3(w.x * 0.6, 0.3, 1.0)))
		var orange := MeshKit.Part.new()
		var purple := MeshKit.Part.new()
		var yellow := MeshKit.Part.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		var branch_spots := [Vector3(0.0, 2.3, 0.0), Vector3(-0.8, 1.7, 0.3), Vector3(0.85, 1.6, 0.2), Vector3(-0.4, 2.0, -0.6),
			Vector3(0.5, 2.0, -0.5), Vector3(-1.2, 0.8, 0.5), Vector3(1.2, 0.9, 0.4), Vector3(0.2, 2.2, 0.5)]
		for i in branch_spots.size():
			var base: Vector3 = branch_spots[i]
			var part: MeshKit.Part = [orange, purple, yellow][i % 3]
			for k in 3:
				var lean := Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)).normalized()
				var h := rng.randf_range(0.35, 0.7)
				part.append(_tube([base, base + lean * h * 0.5 + Vector3(0.08 * (k - 1), 0, 0), base + lean * h + Vector3(0.15 * (k - 1), 0, 0)], [0.07, 0.055, 0.04], 8))
				part.append(_ell(Vector3.ONE * 0.055, base + lean * h + Vector3(0.15 * (k - 1), 0, 0), 1.0, 6, 8))
		var pole := _tube([Vector3(0.0, 2.6, 0.0), Vector3(0, 3.3, 0)], [0.03, 0.025], 6)
		var flag := _ell(Vector3(0.28, 0.15, 0.02), Vector3(0.28, 3.15, 0), 1.0, 6, 12)
		return MeshKit.to_mesh([[mound, toon(Color("ff9eb0"))], [bumps, toon(Color("ffb8c4"))], [door, flat(Color("5b2a45"))],
			[arch, toon(Color("fff0d8"))], [windows, flat(Color("5b2a45"))], [orange, toon(Color("ffa35c"))],
			[purple, toon(Color("b48cff"))], [yellow, toon(Color("ffd25c"))], [pole, toon(CREAM)], [flag, toon(Color("58d6c2"))]])))
	return root


## A decorated glass aquarium on a little stand. `neon` = the Cyber-Neon version.
static func glass_tank(neon := false) -> Node3D:
	var root := Node3D.new()
	root.name = "GlassTank"
	var w := 3.0
	var h := 2.0
	var d := 1.7
	var y0 := 0.5
	var frame_col := Color("2e3470") if neon else Color("58d6c2")
	var trim := Color("ff6fd0") if neon else Color("ffd25c")
	_mi(root, _mesh("tank%s" % neon, func():
		var stand := _ell(Vector3(w * 0.53, y0 * 0.5, d * 0.56), Vector3(0, y0 * 0.5, 0), 0.25, 8, 16)
		var frame := MeshKit.Part.new()
		for x: float in [-w * 0.5, w * 0.5]:
			for z: float in [-d * 0.5, d * 0.5]:
				frame.append(_tube([Vector3(x, y0, z), Vector3(x, y0 + h, z)], [0.05, 0.05], 8))
		for y: float in [y0, y0 + h]:
			for z: float in [-d * 0.5, d * 0.5]:
				frame.append(_tube([Vector3(-w * 0.5, y, z), Vector3(w * 0.5, y, z)], [0.05, 0.05], 8))
			for x: float in [-w * 0.5, w * 0.5]:
				frame.append(_tube([Vector3(x, y, -d * 0.5), Vector3(x, y, d * 0.5)], [0.05, 0.05], 8))
		var sand := _ell(Vector3(w * 0.48, 0.15, d * 0.46), Vector3(0, y0 + 0.1, 0), 0.3, 8, 16)
		var lid := _ell(Vector3(w * 0.53, 0.06, d * 0.54), Vector3(0, y0 + h + 0.05, 0), 0.25, 6, 16)
		var lamp := _ell(Vector3(w * 0.36, 0.05, d * 0.22), Vector3(0, y0 + h + 0.12, 0), 0.4, 6, 12)
		# Ornaments: a mini castle, plants, gravel and an air-stone bubble column.
		var tower := MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.22, 0), Vector2(0.2, 0.75), Vector2(0.25, 0.8),
			Vector2(0.25, 0.9), Vector2(0, 0.9)]), Color.WHITE, 16, 1.0, Vector3(-0.75, y0 + 0.15, -0.2))
		tower.append(MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.16, 0), Vector2(0.15, 0.5), Vector2(0.19, 0.55),
			Vector2(0.19, 0.62), Vector2(0, 0.62)]), Color.WHITE, 16, 1.0, Vector3(-0.35, y0 + 0.15, -0.35)))
		var roofs := MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.27, 0), Vector2(0, 0.35)]), Color.WHITE, 16, 1.0, Vector3(-0.75, y0 + 1.05, -0.2))
		roofs.append(MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.21, 0), Vector2(0, 0.28)]), Color.WHITE, 16, 1.0, Vector3(-0.35, y0 + 0.77, -0.35)))
		var plants := MeshKit.Part.new()
		for p: Vector3 in [Vector3(0.6, 0, -0.3), Vector3(0.95, 0, 0.1), Vector3(1.2, 0, -0.45), Vector3(-1.2, 0, 0.3)]:
			for k in 3:
				var top := p + Vector3(0.12 * (k - 1), 0.9 + 0.25 * (k % 2), 0.05 * k)
				plants.append(_tube([p + Vector3(0, y0 + 0.15, 0), p + Vector3(0.06 * (k - 1), y0 + 0.6, 0), top + Vector3(0, y0, 0)], [0.05, 0.04, 0.02], 6))
		var gravel := MeshKit.Part.new()
		var gravel2 := MeshKit.Part.new()
		for k in 18:
			var a := k * 2.4
			var gp := Vector3(cos(a) * (0.3 + 0.07 * k) * 0.9, y0 + 0.24, sin(a) * 0.55)
			(gravel if k % 2 == 0 else gravel2).append(_ell(Vector3(0.07, 0.04, 0.06), gp, 0.8, 4, 8))
		var bubbles := MeshKit.Part.new()
		for k in 6:
			bubbles.append(_ell(Vector3.ONE * (0.05 + 0.015 * (k % 3)), Vector3(0.25 + sin(k * 1.7) * 0.05, y0 + 0.35 + k * 0.27, 0.25), 1.0, 6, 10))
		var stone := _ell(Vector3(0.12, 0.07, 0.1), Vector3(0.25, y0 + 0.24, 0.25), 0.8, 6, 10)
		var surfaces := [[stand, toon(Color("ffd8e0") if not neon else Color("3d3f6e"))], [frame, toon(frame_col)],
			[sand, toon(Color("ffe8b0") if not neon else Color("5a5c96"))], [lid, toon(frame_col)],
			[lamp, flat(trim)], [tower, toon(Color("ffc0d4"))], [roofs, toon(Color("58d6c2"))],
			[plants, toon(Color("7fdc6a") if not neon else Color("3fbfa0"))], [gravel, toon(Color("b48cff") if not neon else Color("ff6fd0"))],
			[gravel2, toon(Color("7fe0e8") if not neon else Color("3ff0ff"))], [bubbles, glass()], [stone, toon(Color("b8b4c8"))]]
		if neon:
			var strips := MeshKit.Part.new()
			for z: float in [-d * 0.5 - 0.06, d * 0.5 + 0.06]:
				strips.append(_tube([Vector3(-w * 0.5, y0 + h + 0.02, z), Vector3(w * 0.5, y0 + h + 0.02, z)], [0.025, 0.025], 6))
				strips.append(_tube([Vector3(-w * 0.5, y0 - 0.02, z), Vector3(w * 0.5, y0 - 0.02, z)], [0.025, 0.025], 6))
			surfaces.append([strips, flat(Color("3ff0ff"))])
		return MeshKit.to_mesh(surfaces)))
	var water := MeshInstance3D.new()
	water.name = "Water"
	var water_box := BoxMesh.new()
	water_box.size = Vector3(w - 0.06, h * 0.86, d - 0.06)
	water.mesh = water_box
	water.material_override = flat(Color(0.55, 0.88, 1.0, 0.22) if not neon else Color(0.45, 0.5, 1.0, 0.25), true)
	water.position = Vector3(0, y0 + h * 0.43, 0)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(water)
	var pane := MeshInstance3D.new()
	pane.name = "Glass"
	var glass_box := BoxMesh.new()
	glass_box.size = Vector3(w, h, d)
	pane.mesh = glass_box
	pane.material_override = glass()
	pane.position = Vector3(0, y0 + h * 0.5, 0)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pane)
	return root


## The crab navy's mechanical submarine. Grumpy face (and claws) toward +Z;
## the "Prop" node is spun by ArmyBase.
static func submarine(era: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Submarine"
	var col: Color = era.fortress
	var accent: Color = era.accent
	var claw: Color = era.crab[0]
	_mi(root, _mesh("submarine" + era.id, func():
		var hull := _ell(Vector3(0.95, 0.9, 1.85), Vector3(0, 1.05, -0.2), 1.0, 16, 24)
		var stripes := _loop(Vector3(0, 1.05, 0.9), Vector2(0.77, 0.73), Vector3.RIGHT, Vector3.UP, 0.07)
		stripes.append(_loop(Vector3(0, 1.05, -1.0), Vector2(0.86, 0.81), Vector3.RIGHT, Vector3.UP, 0.07))
		var tower := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0), Vector2(0.42, 0), Vector2(0.4, 0.55),
			Vector2(0.32, 0.62), Vector2(0, 0.64)]), 2), Color.WHITE, 20, 1.5, Vector3(0, 1.75, -0.4))
		var scope := _tube([Vector3(0.12, 2.3, -0.55), Vector3(0.12, 2.95, -0.55), Vector3(0.12, 3.05, -0.35)], [0.05, 0.05, 0.045], 8)
		var portholes := MeshKit.Part.new()
		var glassy := MeshKit.Part.new()
		for z: float in [-1.1, -0.5, 0.1]:
			var dz := (z + 0.2) / 1.85
			var x := 0.95 * sqrt(maxf(1.0 - 0.03 - dz * dz, 0.0))
			var p := Vector3(x, 1.2, z)
			var n := Vector3(x / 0.9, 0.15 / 0.81, (z + 0.2) / 3.4).normalized()
			var b := MeshKit.basis_facing(n)
			portholes.append(_loop(p, Vector2(0.14, 0.14), b.x, b.y, 0.035))
			glassy.append(_ell(Vector3(0.13, 0.13, 0.02), Vector3.ZERO, 1.0, 8, 12).transformed(Transform3D(b, p)))
		var fins := _ell(Vector3(0.05, 0.45, 0.32), Vector3(0, 1.35, -1.85), 1.0, 8, 12)
		fins.append(_ell(Vector3(0.6, 0.05, 0.3), Vector3(0, 1.05, -1.8), 1.0, 8, 12))
		var mouth := _ell(Vector3(0.42, 0.14, 0.06), Vector3(0, 0.78, 1.42), 1.0, 10, 16)
		var teeth := MeshKit.Part.new()
		for x: float in [-0.25, -0.08, 0.08, 0.25]:
			teeth.append(MeshKit.tube(PackedVector3Array([Vector3(x, 0.9, 1.45), Vector3(x, 0.74, 1.49)]),
				PackedFloat32Array([0.05, 0.008]), Vector3.RIGHT, 8, Vector2(1.0, 0.6), PackedColorArray(), 2, 0.5))
		var claws := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			claws.append(_tube([Vector3(0.7 * s, 0.8, 0.9), Vector3(1.0 * s, 0.62, 1.4)], [0.09, 0.07], 10))
			claws.append(_ell(Vector3(0.2, 0.16, 0.26), Vector3(1.05 * s, 0.62, 1.65), 1.0, 10, 14))
			claws.append(_ell(Vector3(0.09, 0.07, 0.17), Vector3(0.95 * s, 0.55, 1.95), 1.0, 8, 10))
		var skids := _both(_ell(Vector3(0.12, 0.1, 1.4), Vector3(0.5, 0.12, -0.2), 0.7, 6, 14))
		skids.append(_both(_tube([Vector3(0.5, 0.18, -0.9), Vector3(0.45, 0.45, -0.9)], [0.05, 0.05], 6)))
		skids.append(_both(_tube([Vector3(0.5, 0.18, 0.5), Vector3(0.45, 0.45, 0.5)], [0.05, 0.05], 6)))
		var brows := _both(_tube([Vector3(0.14, 1.72, 1.38), Vector3(0.62, 1.86, 1.12)], [0.065, 0.05], 8))
		return MeshKit.to_mesh([[hull, toon(col)], [stripes, toon(accent)], [tower, toon(col.darkened(0.1))], [scope, toon(Color("5a5a72"))],
			[portholes, toon(accent)], [glassy, glass()], [fins, toon(col.darkened(0.2))], [mouth, flat(Color("2a1626"))],
			[teeth, toon(CREAM)], [claws, toon(claw)], [skids, toon(Color("5a5a72"))], [brows, flat(Color("2a1626"))]])))
	_eyes(root, Vector3(0.36, 1.36, 1.43), Vector3(0.35, 0.15, 1.0), 2.4)
	var prop := _pivot(root, "Prop", Vector3(0, 1.05, -2.08))
	_mi(prop, _mesh("sub_prop", func():
		var p := _ell(Vector3.ONE * 0.1, Vector3.ZERO, 1.0, 6, 10)
		for k in 3:
			p.append(_rotated(_ell(Vector3(0.08, 0.32, 0.02), Vector3(0, 0.25, 0), 1.0, 6, 10), Vector3(0, 0.3, TAU * k / 3.0)))
		return MeshKit.to_mesh([[p, toon(GOLD)]])))
	return root


## A glowing deep-sea trench: a jagged cliff with a fanged maw and eyes in the dark.
static func trench(era: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Trench"
	var rock_col := Color("2c2f5e")
	var rock2 := Color("3d4180")
	var glow: Color = era.accent
	_mi(root, _mesh("trench" + era.id, func():
		var cliff := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0), Vector2(1.6, 0), Vector2(1.5, 0.8),
			Vector2(1.25, 1.8), Vector2(1.0, 2.6), Vector2(0.6, 3.1), Vector2(0, 3.2)]), 3), Color.WHITE, 24, 0.85)
		var lumps := MeshKit.Part.new()
		for d in _sphere_dirs(24):
			if d.y < -0.3 or (d.z > 0.35 and absf(d.y) < 0.45):
				continue
			lumps.append(_ell(Vector3.ONE * 0.28, Vector3(d.x * 1.2, 1.3 + d.y * 1.6, d.z * 1.0), 0.75, 6, 10))
		var spires := MeshKit.Part.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		for k in 7:
			var a := TAU * k / 7.0
			var base := Vector3(cos(a) * 0.55, 2.8, sin(a) * 0.45)
			var tip := base + Vector3(cos(a) * 0.25, rng.randf_range(0.6, 1.2), sin(a) * 0.2)
			spires.append(MeshKit.tube(PackedVector3Array([base, tip]), PackedFloat32Array([0.2, 0.02]), Vector3.RIGHT, 8,
				Vector2.ONE, PackedColorArray(), 2, 0.5))
		var maw := _ell(Vector3(0.78, 0.62, 0.14), Vector3(0, 1.05, 1.18), 1.0, 12, 18)
		var teeth := MeshKit.Part.new()
		for i in 6:
			var x := -0.55 + i * 0.22
			teeth.append(MeshKit.tube(PackedVector3Array([Vector3(x, 1.6 - absf(x) * 0.4, 1.28), Vector3(x, 1.35 - absf(x) * 0.35, 1.32)]),
				PackedFloat32Array([0.06, 0.008]), Vector3.RIGHT, 8, Vector2.ONE, PackedColorArray(), 2, 0.5))
			teeth.append(MeshKit.tube(PackedVector3Array([Vector3(x + 0.1, 0.5 + absf(x) * 0.4, 1.28), Vector3(x + 0.1, 0.72 + absf(x) * 0.35, 1.32)]),
				PackedFloat32Array([0.05, 0.008]), Vector3.RIGHT, 8, Vector2.ONE, PackedColorArray(), 2, 0.5))
		var spots := MeshKit.Part.new()
		for d in _sphere_dirs(30):
			if d.y < -0.2 or (d.z > 0.4 and absf(d.y) < 0.5):
				continue
			var p := Vector3(d.x * 1.32, 1.3 + d.y * 1.55, d.z * 1.1)
			spots.append(_decal(Vector3(0.045, 0.045, 0.02), p, d))
		var worms := MeshKit.Part.new()
		var plumes := MeshKit.Part.new()
		for w: Vector3 in [Vector3(1.3, 0, 0.7), Vector3(1.55, 0, 0.3), Vector3(-1.35, 0, 0.65), Vector3(-1.5, 0, 0.1)]:
			var top := w + Vector3(0, 0.7 + absf(w.z) * 0.4, 0)
			worms.append(_tube([w, top], [0.06, 0.05], 8))
			plumes.append(_ell(Vector3(0.1, 0.12, 0.1), top + Vector3(0, 0.08, 0), 1.0, 6, 10))
		var stalk := _tube([Vector3(0, 3.1, 0.15), Vector3(0, 3.7, 0.7), Vector3(0, 3.45, 1.1)], [0.05, 0.04, 0.03], 8)
		var orb := _ell(Vector3.ONE * 0.14, Vector3(0, 3.35, 1.15), 1.0, 8, 12)
		return MeshKit.to_mesh([[cliff, toon(rock_col)], [lumps, toon(rock2)], [spires, toon(rock2)],
			[maw, flat(Color("0b0b24"))], [teeth, flat(glow)], [spots, flat(Color("ff6fd0"))],
			[worms, toon(Color("e8e4f8"))], [plumes, flat(Color("ff5a8a"))], [stalk, toon(rock2)], [orb, flat(Color("fff27a"))]])))
	_eyes(root, Vector3(0.28, 1.2, 1.31), Vector3(0.15, 0.0, 1.0), 2.2, era.eyes)
	_brows(root, Vector3(0.1, 1.55, 1.3), Vector3(0.58, 1.74, 1.16), 0.07)
	return root


# --- Projectiles --------------------------------------------------------------------------------

## Kelp-strung harpoon, pointing along +Z (projectiles orient to their flight).
static func harpoon_mesh() -> Mesh:
	return _mesh("harpoon", func():
		var shaft := _tube([Vector3(0, 0, -0.22), Vector3(0, 0, 0.12)], [0.014, 0.014], 6)
		var tip := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.1), Vector3(0, 0, 0.22)]), PackedFloat32Array([0.04, 0.003]),
			Vector3.UP, 8, Vector2(1.0, 0.35), PackedColorArray(), 2, 0.4)
		var line := _tube([Vector3(0, 0, -0.22), Vector3(0.02, 0.02, -0.32), Vector3(-0.02, 0.0, -0.42)], [0.008, 0.008, 0.006], 5)
		return MeshKit.to_mesh([[shaft, toon(Color("b98a5e"))], [tip, toon(GOLD)], [line, toon(Color("6fbf73"))]]))


static func ink_mesh() -> Mesh:
	return _mesh("ink", func():
		var b := _ell(Vector3(0.08, 0.07, 0.08), Vector3.ZERO, 1.0, 10, 14)
		b.append(_ell(Vector3.ONE * 0.04, Vector3(0.06, 0.04, -0.03), 1.0, 6, 8))
		b.append(_ell(Vector3.ONE * 0.03, Vector3(-0.05, -0.04, 0.04), 1.0, 6, 8))
		var shine := _ell(Vector3(0.022, 0.022, 0.01), Vector3(-0.03, 0.04, 0.07), 1.0, 6, 8)
		return MeshKit.to_mesh([[b, toon(Color("4a3a6a"))], [shine, flat(Color.WHITE)]]))


## A little angry pufferfish cannonball.
static func puffer_ball_mesh() -> Mesh:
	return _mesh("puffer_ball", func():
		var b := _ell(Vector3.ONE * 0.07, Vector3.ZERO, 1.0, 10, 14)
		var spikes := MeshKit.Part.new()
		for d in _sphere_dirs(18):
			if d.z > 0.6:
				continue
			spikes.append(MeshKit.tube(PackedVector3Array([d * 0.065, d * 0.1]), PackedFloat32Array([0.014, 0.003]),
				Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT, 5, Vector2.ONE, PackedColorArray(), 2, 0.6))
		var face := _both(_ell(Vector3(0.012, 0.016, 0.006), Vector3(0.025, 0.018, 0.066), 1.0, 6, 8))
		face.append(_loop(Vector3(0, -0.02, 0.068), Vector2(0.01, 0.008), Vector3.RIGHT, Vector3.UP, 0.004, 5))
		return MeshKit.to_mesh([[b, toon(Color("ffd25c"))], [spikes, toon(Color("e0a83a"))], [face, flat(LINE)]]))


static func bathbomb_mesh() -> Mesh:
	return _mesh("bathbomb", func():
		var b := _ell(Vector3.ONE * 0.08, Vector3.ZERO, 1.0, 10, 14)
		var flecks := MeshKit.Part.new()
		var flecks2 := MeshKit.Part.new()
		var dirs := _sphere_dirs(16)
		for i in dirs.size():
			(flecks if i % 2 == 0 else flecks2).append(_decal(Vector3(0.016, 0.016, 0.006), dirs[i] * 0.078, dirs[i]))
		return MeshKit.to_mesh([[b, toon(Color("ffb0d8"))], [flecks, toon(Color("c9b3ff"), false)], [flecks2, toon(Color("9cefc4"), false)]]))


## Stretched water jet from the super soaker.
static func jet_mesh() -> Mesh:
	return _mesh("jet", func():
		var b := _ell(Vector3(0.04, 0.04, 0.16), Vector3.ZERO, 1.0, 8, 12)
		var core := _ell(Vector3(0.018, 0.018, 0.1), Vector3(0, 0.012, 0.02), 1.0, 6, 8)
		return MeshKit.to_mesh([[b, toon(Color("9fe8ff"), true, false, Color("2f8fb0"))], [core, flat(Color.WHITE)]]))


# --- Scenery for the new eras --------------------------------------------------------------------

## Pond reeds with a fuzzy cattail on top.
static func reed(height: float, seed_value: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Reed"
	_mi(root, _mesh("reed%s%d" % [snappedf(height, 0.5), seed_value % 3], func():
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value % 3 + 20
		var stems := MeshKit.Part.new()
		var tails := MeshKit.Part.new()
		for k in 3:
			var lean := Vector3(rng.randf_range(-0.15, 0.15), 1.0, rng.randf_range(-0.1, 0.1)).normalized()
			var base := Vector3(0.08 * (k - 1), 0, 0.05 * k)
			var h := height * rng.randf_range(0.7, 1.0)
			stems.append(_tube([base, base + lean * h * 0.5, base + lean * h], [0.035, 0.03, 0.02], 6))
			if k != 1:
				tails.append(_ell(Vector3(0.05, 0.16, 0.05), base + lean * (h - 0.2), 1.0, 6, 10))
		return MeshKit.to_mesh([[stems, toon(Color("8aa858"))], [tails, toon(Color("8a5e3c"))]])))
	return root


## An aquarium air-stone with a frozen column of bubbles.
static func air_stone_prop() -> Node3D:
	var root := Node3D.new()
	root.name = "AirStone"
	_mi(root, _mesh("air_stone_prop", func():
		var stone := _ell(Vector3(0.16, 0.09, 0.13), Vector3(0, 0.07, 0), 0.8, 8, 12)
		var tube := _tube([Vector3(0.12, 0.08, 0), Vector3(0.5, 0.05, -0.2), Vector3(0.8, 0.3, -0.6)], [0.02, 0.02, 0.02], 6)
		var bubbles := MeshKit.Part.new()
		for k in 9:
			bubbles.append(_ell(Vector3.ONE * (0.04 + 0.02 * (k % 3)), Vector3(sin(k * 1.9) * 0.06, 0.25 + k * 0.3, cos(k * 1.3) * 0.04), 1.0, 6, 10))
		return MeshKit.to_mesh([[stone, toon(Color("b8b4c8"))], [tube, toon(Color("e0f4ff"))], [bubbles, glass()]])))
	return root


# =============================================================================================
# Ages update: Stone Age / Medieval / Military / Sci-Fi rosters, new pets and the lobby.
# =============================================================================================

# --- Held gear (+Z of the item = along the arm; the hand is at the origin) -----------------------

## A big knobbly bone (Cave Axolotl, Dino-Rider).
static func bone_club() -> Node3D:
	var root := Node3D.new()
	root.name = "BoneClub"
	_mi(root, _mesh("bone_club", func():
		var bone := _tube([Vector3(0, 0, -0.04), Vector3(0, 0.004, 0.12), Vector3(0, 0.008, 0.25)], [0.024, 0.02, 0.027], 10)
		for s: float in [1.0, -1.0]:
			bone.append(_ell(Vector3.ONE * 0.045, Vector3(0.032 * s, 0.008, 0.285), 1.0, 8, 10))
			bone.append(_ell(Vector3.ONE * 0.03, Vector3(0.022 * s, 0.0, -0.06), 1.0, 6, 8))
		var binding := _loop(Vector3(0, 0, 0.0), Vector2(0.03, 0.03), Vector3.RIGHT, Vector3.UP, 0.011)
		binding.append(_loop(Vector3(0, 0, 0.035), Vector2(0.029, 0.029), Vector3.RIGHT, Vector3.UP, 0.011))
		return MeshKit.to_mesh([[bone, toon(Color("f4ead2"))], [binding, toon(Color("8a5e3c"))]])))
	return root


## A wooden practice sword (Squire).
static func wood_sword() -> Node3D:
	var root := Node3D.new()
	root.name = "WoodSword"
	_mi(root, _mesh("wood_sword", func():
		var grip := _tube([Vector3(0, 0, -0.06), Vector3(0, 0, 0.035)], [0.018, 0.018], 8)
		var guard := _tube([Vector3(-0.08, 0, 0.045), Vector3(0.08, 0, 0.045)], [0.021, 0.021], 8)
		guard.append(_ell(Vector3.ONE * 0.026, Vector3(0, 0, -0.07), 1.0, 6, 10))
		var blade := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.06), Vector3(0, 0, 0.26), Vector3(0, 0, 0.34)]),
			PackedFloat32Array([0.036, 0.033, 0.012]), Vector3.RIGHT, 10, Vector2(1.0, 0.32), PackedColorArray(), 3, 0.4)
		return MeshKit.to_mesh([[grip, toon(Color("6b4a3a"))], [guard, toon(Color("9a6a45"))], [blade, toon(Color("e8bf86"))]])))
	return root


## A bow carved from pink coral (Archer), held at its grip with the arrow nocked along +Z.
static func coral_bow() -> Node3D:
	var root := Node3D.new()
	root.name = "CoralBow"
	_mi(root, _mesh("coral_bow", func():
		var limb := _tube([Vector3(0, -0.27, -0.11), Vector3(0, -0.15, -0.03), Vector3(0, 0, 0.0), Vector3(0, 0.15, -0.03), Vector3(0, 0.27, -0.11)],
			[0.016, 0.024, 0.03, 0.024, 0.016], 8)
		var tips := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			tips.append(_ell(Vector3.ONE * 0.03, Vector3(0, 0.28 * s, -0.115), 1.0, 6, 8))
		var string := _tube([Vector3(0, -0.27, -0.11), Vector3(0, 0.27, -0.11)], [0.005, 0.005], 4)
		var arrow := _tube([Vector3(0, 0.0, -0.11), Vector3(0, 0.0, 0.15)], [0.009, 0.009], 5)
		var head := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.14), Vector3(0, 0, 0.22)]), PackedFloat32Array([0.028, 0.002]),
			Vector3.UP, 6, Vector2(1.0, 0.35), PackedColorArray(), 2, 0.4)
		var grip := _tube([Vector3(0, -0.045, 0.0), Vector3(0, 0.045, 0.0)], [0.036, 0.036], 8)
		return MeshKit.to_mesh([[limb, toon(Color("ff8fb4"))], [tips, toon(Color("ffd0e0"))], [string, flat(Color("fff6e8"))],
			[arrow, toon(Color("b98a5e"))], [head, toon(Color("7fe0e8"))], [grip, toon(Color("e8679c"))]])))
	_marker(root, "Muzzle", Vector3(0, 0, 0.26))
	return root


## A chunky bubble rifle (Trooper).
static func rifle() -> Node3D:
	var root := Node3D.new()
	root.name = "Rifle"
	_mi(root, _mesh("rifle_gear", func():
		var stock := _ell(Vector3(0.035, 0.06, 0.1), Vector3(0, 0.04, -0.14), 0.6, 8, 10)
		var body := _ell(Vector3(0.042, 0.052, 0.15), Vector3(0, 0.075, 0.04), 0.5, 8, 12)
		var barrel := _tube([Vector3(0, 0.085, 0.15), Vector3(0, 0.085, 0.36)], [0.021, 0.019], 10)
		var dark := _ell(Vector3(0.026, 0.06, 0.03), Vector3(0, 0.0, 0.08), 0.6, 6, 8)
		dark.append(_ell(Vector3(0.012, 0.025, 0.04), Vector3(0, 0.135, 0.05), 0.6, 6, 8))
		dark.append(_tube([Vector3(0, -0.04, -0.02), Vector3(0, 0.04, 0.0)], [0.022, 0.022], 8))
		var tip := _loop(Vector3(0, 0.085, 0.35), Vector2(0.024, 0.024), Vector3.RIGHT, Vector3.UP, 0.01)
		return MeshKit.to_mesh([[stock, toon(Color("8a9a5a"))], [body, toon(Color("6a7a44"))], [barrel, toon(Color("3a4250"))],
			[dark, toon(Color("3a4250"))], [tip, toon(Color("7fe0e8"))]])))
	_marker(root, "Muzzle", Vector3(0, 0.085, 0.4))
	return root


# --- Head-wear and armour ------------------------------------------------------------------------

## A little bone tied into the hair (Cave Axolotl).
static func bone_hair() -> Node3D:
	var root := Node3D.new()
	root.name = "BoneHair"
	_mi(root, _mesh("bone_hair", func():
		var bone := _tube([Vector3(-0.1, 0.03, 0.0), Vector3(0.1, 0.05, 0.0)], [0.02, 0.02], 8)
		for s: float in [1.0, -1.0]:
			bone.append(_ell(Vector3.ONE * 0.032, Vector3(0.11 * s, 0.04 + 0.01 * s + 0.02, 0.02), 1.0, 6, 8))
			bone.append(_ell(Vector3.ONE * 0.032, Vector3(0.11 * s, 0.04 + 0.01 * s - 0.01, -0.02), 1.0, 6, 8))
		var tuft := _ell(Vector3(0.06, 0.05, 0.05), Vector3(0, 0.0, 0.0), 1.0, 6, 10)
		return MeshKit.to_mesh([[bone, toon(Color("f4ead2"))], [tuft, toon(Color("8a5e3c"))]])))
	return root


## A headband of pond leaves (Pebble-Slinger).
static func leaf_band() -> Node3D:
	var root := Node3D.new()
	root.name = "LeafBand"
	_mi(root, _mesh("leaf_band", func():
		var band := _loop(AXO_HEAD + Vector3(0, 0.13, 0), Vector2(0.35, 0.272), Vector3.RIGHT, Vector3.BACK, 0.026, 8)
		var leaves := MeshKit.Part.new()
		for k in 3:
			var th := PI * 0.5 + (k - 1) * 0.55
			var dir := Vector3(cos(th), 0.0, sin(th))
			var at := AXO_HEAD + Vector3(0, 0.13, 0) + Vector3(cos(th) * 0.35, 0.09, sin(th) * 0.272)
			var leaf := _ell(Vector3(0.045, 0.1, 0.014), Vector3.ZERO, 1.0, 6, 10)
			leaves.append(leaf.transformed(Transform3D(MeshKit.basis_facing(dir + Vector3(0, 0.3, 0)) * Basis(Vector3.BACK, (k - 1) * -0.35), at)))
		return MeshKit.to_mesh([[band, toon(Color("8a5e3c"))], [leaves, toon(Color("7fcf6a"))]])))
	return root


## A pointy green archer's cap with a pink feather.
static func archer_hood() -> Node3D:
	var root := Node3D.new()
	root.name = "ArcherHat"
	_mi(root, _mesh("archer_hat", func():
		var cap_part := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.24), Vector2(0.07, 0.16),
			Vector2(0.16, 0.06), Vector2(0.215, -0.01), Vector2(0, -0.01)]), 3), Color.WHITE, 20)
		cap_part = _rotated(cap_part, Vector3(-0.3, 0, 0))
		var band := _loop(Vector3(0, 0.005, 0), Vector2(0.215, 0.215), Vector3.RIGHT, Vector3.BACK, 0.018)
		var feather := _rotated(_ell(Vector3(0.028, 0.13, 0.012), Vector3.ZERO, 1.0, 6, 10), Vector3(-0.6, 0, -0.5), Vector3(0.15, 0.12, -0.06))
		return MeshKit.to_mesh([[cap_part, toon(Color("5fbf73"))], [band, toon(Color("8a5e3c"))], [feather, toon(Color("ff7aa6"))]])))
	return root


## A dented green combat helmet (Military era; enemies wear a small one too).
static func combat_helmet() -> Node3D:
	var root := Node3D.new()
	root.name = "CombatHelmet"
	_mi(root, _mesh("combat_helmet", func():
		var dome := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.15), Vector2(0.13, 0.13),
			Vector2(0.21, 0.06), Vector2(0.24, -0.02), Vector2(0.255, -0.04), Vector2(0, -0.035)]), 3), Color.WHITE, 24)
		var rim := _loop(Vector3(0, -0.035, 0), Vector2(0.252, 0.252), Vector3.RIGHT, Vector3.BACK, 0.018)
		var spots := MeshKit.Part.new()
		for d: Vector3 in [Vector3(0.6, 0.6, 0.5), Vector3(-0.5, 0.7, 0.3), Vector3(0.1, 0.9, -0.4), Vector3(-0.4, 0.5, -0.8), Vector3(0.7, 0.4, -0.5)]:
			var n := d.normalized()
			spots.append(_decal(Vector3(0.05, 0.035, 0.012), Vector3(n.x * 0.205, 0.0 + n.y * 0.14, n.z * 0.205), n))
		return MeshKit.to_mesh([[dome, toon(Color("7a9a5a"))], [rim, toon(Color("5f7a44"))], [spots, toon(Color("55703c"), false)]])))
	return root


## A glowing visor across both eyes (Cyber Axolotl).
static func visor(glow := Color("6ff8ff")) -> Node3D:
	var root := Node3D.new()
	root.name = "Visor"
	_mi(root, _mesh("visor" + glow.to_html(), func():
		var lens := _arc(Vector3(0, AXO_EYE.y, 0), Vector2(0.43, 0.335), Vector3.RIGHT, Vector3.BACK, 0.045, PI * 0.27, PI * 0.73, 10)
		var ends := MeshKit.Part.new()
		for a: float in [PI * 0.27, PI * 0.73]:
			ends.append(_ell(Vector3.ONE * 0.055, Vector3(cos(a) * 0.43, AXO_EYE.y, sin(a) * 0.335), 1.0, 6, 10))
		var strap := _arc(AXO_HEAD + Vector3(0, -0.035, 0), Vector2(0.4, 0.31), Vector3.RIGHT, Vector3.BACK, 0.02, PI * 0.8, PI * 2.2)
		return MeshKit.to_mesh([[lens, flat(glow)], [ends, toon(Color("c0c8e8"))], [strap, toon(Color("2e3470"))]])))
	return root


## Heavy scallop-shell armour, strapped round the torso (Knight). Goes on the hips.
static func shell_armor() -> Node3D:
	var root := Node3D.new()
	root.name = "ShellArmor"
	_mi(root, _mesh("shell_armor", func():
		var back := _ell(Vector3(0.22, 0.19, 0.08), Vector3(0, 0.19, -0.2), 0.9, 10, 16)
		var breastplate := _ell(Vector3(0.19, 0.15, 0.06), Vector3(0, 0.15, 0.15), 0.9, 10, 16)
		var ridges := MeshKit.Part.new()
		for k in 5:
			var x := (k - 2) * 0.075
			ridges.append(_tube([Vector3(x, 0.04, -0.24), Vector3(x * 1.15, 0.2, -0.28), Vector3(x, 0.36, -0.24)], [0.014, 0.018, 0.012], 6))
		var trim := _loop(Vector3(0, 0.05, -0.02), Vector2(0.235, 0.23), Vector3.RIGHT, Vector3.BACK, 0.024)
		var pauldrons := _both(_ell(Vector3(0.1, 0.06, 0.1), Vector3(0.21, 0.33, -0.02), 1.0, 8, 12))
		return MeshKit.to_mesh([[back, toon(Color("e6eef8"))], [breastplate, toon(Color("d8e2f0"))], [ridges, toon(GOLD)],
			[trim, toon(GOLD)], [pauldrons, toon(Color("c0c8e8"))]])))
	return root


## The commander's bicorne hat (your avatar wears it in battle).
static func commander_hat(col := Color("2e3470")) -> Node3D:
	var root := Node3D.new()
	root.name = "CommanderHat"
	_mi(root, _mesh("commander_hat" + col.to_html(), func():
		var crown_part := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.13), Vector2(0.1, 0.12),
			Vector2(0.14, 0.05), Vector2(0.14, 0.0), Vector2(0, 0.0)]), 3), Color.WHITE, 20)
		var brim := _ell(Vector3(0.3, 0.035, 0.12), Vector3(0, 0.03, 0), 1.0, 8, 20)
		brim.append(_both(_rotated(_ell(Vector3(0.1, 0.03, 0.12), Vector3.ZERO, 1.0, 6, 12), Vector3(0, 0, -0.6), Vector3(0.22, 0.08, 0))))
		var trim := _loop(Vector3(0, 0.02, 0), Vector2(0.145, 0.145), Vector3.RIGHT, Vector3.BACK, 0.02)
		var badge := _decal(Vector3(0.05, 0.05, 0.015), Vector3(0, 0.07, 0.14), Vector3(0, 0.2, 1))
		var plume := _tube([Vector3(0, 0.12, -0.02), Vector3(0, 0.24, -0.06), Vector3(0, 0.28, -0.16)], [0.03, 0.04, 0.02], 8)
		return MeshKit.to_mesh([[crown_part, toon(col)], [brim, toon(col)], [trim, toon(GOLD)], [badge, toon(GOLD)],
			[plume, toon(Color("ff7aa6"))]])))
	return root


# --- Mounts and vehicles -------------------------------------------------------------------------

## A chunky mini T-rex for the Dino-Rider. The rider sits on Body/Saddle.
## Parts: Body, Head (Jaw opens on attack), Tail, LegL/LegR, ArmL/ArmR.
static func dino() -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Dino"
	rig.style = "dino"
	rig.attack_hit_time = 0.2
	var skin := Color("7fc06a")
	var belly := Color("eef4bc")
	var body := _pivot(rig, "Body", Vector3(0, 0.62, 0))
	_mi(body, _mesh("dino_body", func():
		var b := _ell(Vector3(0.36, 0.34, 0.48), Vector3(0, 0, -0.02), 1.0, 14, 20)
		var tummy := _ell(Vector3(0.26, 0.24, 0.3), Vector3(0, -0.1, 0.16), 1.0, 10, 16)
		var neck := _tube([Vector3(0, 0.1, 0.3), Vector3(0, 0.3, 0.45)], [0.22, 0.18], 12)
		var spikes := MeshKit.Part.new()
		for k in 3:
			var base := Vector3(0, 0.3 - k * 0.05, -0.28 - k * 0.12)
			spikes.append(MeshKit.tube(PackedVector3Array([base, base + Vector3(0, 0.13, -0.04)]), PackedFloat32Array([0.07, 0.01]),
				Vector3.RIGHT, 6, Vector2(0.5, 1.0), PackedColorArray(), 2, 0.5))
		var saddle := _ell(Vector3(0.27, 0.045, 0.25), Vector3(0, 0.31, 0.0), 1.0, 8, 14)
		var strap := _loop(Vector3(0, 0.0, 0.0), Vector2(0.372, 0.355), Vector3.RIGHT, Vector3.UP, 0.025)
		var spots := MeshKit.Part.new()
		for d: Vector3 in [Vector3(0.8, 0.4, -0.3), Vector3(-0.7, 0.5, -0.45), Vector3(0.75, 0.2, 0.3), Vector3(-0.8, 0.25, 0.1), Vector3(0.3, 0.7, -0.6)]:
			var n := d.normalized()
			spots.append(_decal(Vector3(0.055, 0.05, 0.012), Vector3(n.x * 0.355, n.y * 0.335, n.z * 0.475 - 0.02), n))
		return MeshKit.to_mesh([[b, toon(skin)], [tummy, toon(belly)], [neck, toon(skin)], [spikes, toon(Color("ff9f5a"))],
			[saddle, toon(Color("e0505e"))], [strap, toon(Color("8a5e3c"))], [spots, toon(skin.darkened(0.18), false)]])))
	_pivot(body, "Saddle", Vector3(0, 0.36, -0.02))
	var head := _pivot(body, "Head", Vector3(0, 0.38, 0.48))
	_mi(head, _mesh("dino_head", func():
		var skull := _ell(Vector3(0.24, 0.2, 0.3), Vector3(0, 0.06, 0.12), 1.0, 12, 18)
		var snout := _ell(Vector3(0.2, 0.12, 0.18), Vector3(0, 0.0, 0.32), 1.0, 10, 14)
		var teeth := MeshKit.Part.new()
		for x: float in [-0.12, -0.06, 0.0, 0.06, 0.12]:
			var z := 0.45 - absf(x) * 0.7
			teeth.append(MeshKit.tube(PackedVector3Array([Vector3(x, -0.07, z), Vector3(x, -0.13, z + 0.01)]),
				PackedFloat32Array([0.022, 0.003]), Vector3.RIGHT, 6, Vector2.ONE, PackedColorArray(), 2, 0.5))
		var nostrils := _both(_decal(Vector3(0.018, 0.012, 0.006), Vector3(0.06, 0.07, 0.48), Vector3(0.2, 0.6, 1.0)))
		var cheeks := _both(_ell(Vector3(0.045, 0.028, 0.01), Vector3(0.17, -0.02, 0.3), 1.0, 6, 10))
		return MeshKit.to_mesh([[skull, toon(skin)], [snout, toon(skin)], [teeth, toon(CREAM)], [nostrils, flat(LINE)],
			[cheeks, toon(Color("ff9ebd"), false)]])))
	var jaw := _pivot(head, "Jaw", Vector3(0, -0.07, 0.12))
	_mi(jaw, _mesh("dino_jaw", func():
		return MeshKit.to_mesh([[_ell(Vector3(0.17, 0.06, 0.25), Vector3(0, -0.03, 0.15), 1.0, 10, 14), toon(belly)]])))
	_eyes(head, Vector3(0.14, 0.15, 0.27), Vector3(0.6, 0.35, 0.7), 0.75)
	var tail := _pivot(body, "Tail", Vector3(0, 0.0, -0.42))
	_mi(tail, _mesh("dino_tail", func():
		return MeshKit.to_mesh([[_tube([Vector3(0, 0, 0), Vector3(0, -0.06, -0.3), Vector3(0, -0.14, -0.6)], [0.22, 0.13, 0.03], 12), toon(skin)]])))
	for s: float in [1.0, -1.0]:
		var leg := _pivot(rig, "LegL" if s > 0.0 else "LegR", Vector3(0.22 * s, 0.55, -0.06))
		_mi(leg, _mesh("dino_leg%s" % s, func():
			var thigh := _ell(Vector3(0.14, 0.2, 0.18), Vector3(0.03 * s, -0.1, 0), 1.0, 10, 14)
			var shin := _tube([Vector3(0.03 * s, -0.25, 0.0), Vector3(0.03 * s, -0.48, 0.02)], [0.085, 0.07], 10)
			var foot := _ell(Vector3(0.11, 0.055, 0.17), Vector3(0.03 * s, -0.5, 0.08), 1.0, 8, 12)
			var claws := MeshKit.Part.new()
			for k in 3:
				claws.append(_ell(Vector3(0.026, 0.022, 0.032), Vector3(0.03 * s + (k - 1) * 0.055, -0.51, 0.24), 1.0, 6, 8))
			return MeshKit.to_mesh([[thigh, toon(skin)], [shin, toon(skin)], [foot, toon(skin.darkened(0.08))], [claws, toon(CREAM)]])))
		var arm := _pivot(body, "ArmL" if s > 0.0 else "ArmR", Vector3(0.19 * s, -0.04, 0.4))
		_mi(arm, _mesh("dino_arm%s" % s, func():
			return MeshKit.to_mesh([[_tube([Vector3.ZERO, Vector3(0.04 * s, -0.08, 0.06), Vector3(0.03 * s, -0.1, 0.12)], [0.042, 0.032, 0.026], 8), toon(skin)]])))
	return rig


## A mini armoured tank. The commander pokes out of the turret hatch (Saddle).
## Parts: Body, Wheel0-3, Turret, Barrel (recoils), Muzzle.
static func mini_tank() -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "MiniTank"
	rig.style = "tank"
	rig.attack_hit_time = 0.12
	var body := _pivot(rig, "Body")
	_mi(body, _mesh("mini_tank", func():
		var hull := _ell(Vector3(0.42, 0.17, 0.58), Vector3(0, 0.38, 0), 0.4, 10, 18)
		var treads := MeshKit.Part.new()
		var skirts := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			treads.append(_ell(Vector3(0.12, 0.18, 0.64), Vector3(0.44 * s, 0.2, 0), 0.35, 8, 16))
			skirts.append(_ell(Vector3(0.15, 0.05, 0.62), Vector3(0.44 * s, 0.41, 0), 0.4, 6, 14))
		var star := _decal(Vector3(0.08, 0.08, 0.012), Vector3(0, 0.42, 0.575), Vector3(0, 0.15, 1))
		return MeshKit.to_mesh([[hull, toon(Color("7a9a5a"))], [treads, toon(Color("3a4250"))], [skirts, toon(Color("5f7a44"))],
			[star, toon(GOLD, false)]])))
	for i in 4:
		var w := _pivot(body, "Wheel%d" % i, Vector3(0.57 if i % 2 == 0 else -0.57, 0.18, 0.3 if i < 2 else -0.3))
		_mi(w, _mesh("tank_wheel", func():
			var hub := _ell(Vector3(0.04, 0.12, 0.12), Vector3.ZERO, 1.0, 8, 12)
			var bolt := _ell(Vector3(0.02, 0.04, 0.04), Vector3(0.035, 0, 0), 1.0, 6, 8)
			bolt.append(_ell(Vector3(0.02, 0.04, 0.04), Vector3(-0.035, 0, 0), 1.0, 6, 8))
			return MeshKit.to_mesh([[hub, toon(Color("8a93a8"))], [bolt, toon(GOLD)]])))
	_eyes(body, Vector3(0.17, 0.42, 0.55), Vector3(0.3, 0.25, 0.9), 0.75)
	var turret := _pivot(body, "Turret", Vector3(0, 0.52, -0.06))
	_mi(turret, _mesh("tank_turret", func():
		var dome := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0.0), Vector2(0.32, 0.0), Vector2(0.3, 0.12),
			Vector2(0.22, 0.2), Vector2(0, 0.21)]), 2), Color.WHITE, 22)
		var hatch := _loop(Vector3(0, 0.205, -0.03), Vector2(0.15, 0.15), Vector3.RIGHT, Vector3.BACK, 0.026)
		return MeshKit.to_mesh([[dome, toon(Color("8aaa66"))], [hatch, toon(Color("3a4250"))]])))
	var barrel := _pivot(turret, "Barrel", Vector3(0, 0.1, 0.24))
	_mi(barrel, _mesh("tank_barrel", func():
		var tube := _tube([Vector3(0, 0, 0), Vector3(0, 0, 0.46)], [0.056, 0.05], 12)
		var tip := _tube([Vector3(0, 0, 0.42), Vector3(0, 0, 0.52)], [0.075, 0.075], 12)
		return MeshKit.to_mesh([[tube, toon(Color("6f8a4a"))], [tip, toon(Color("3a4250"))]])))
	_marker(barrel, "Muzzle", Vector3(0, 0, 0.6))
	_pivot(turret, "Saddle", Vector3(0, 0.13, -0.05))
	return rig


# --- Pets ----------------------------------------------------------------------------------------

## A ghostly little glowing axolotl with a halo (Mythic pet). Parts: Body, Tail, FinL/FinR.
static func spirit(col: Color, col2: Color) -> CritterRig:
	var rig := CritterRig.new()
	rig.name = "Spirit"
	rig.style = "swim"
	var body := _pivot(rig, "Body", Vector3(0, 0.2, 0))
	_mi(body, _mesh("spirit" + col.to_html() + col2.to_html(), func():
		var head := _ell(Vector3(0.17, 0.13, 0.15), Vector3(0, 0.04, 0.1), 1.0, 12, 18)
		var torso := _ell(Vector3(0.1, 0.09, 0.15), Vector3(0, -0.01, -0.06), 1.0, 10, 14)
		var gills := MeshKit.Part.new()
		for side: float in [1.0, -1.0]:
			for k in 3:
				var base := Vector3(0.14 * side, 0.09 - k * 0.04, 0.06)
				gills.append(_tube([base, base + Vector3(0.09 * side, 0.06 - k * 0.04, -0.04), base + Vector3(0.12 * side, 0.08 - k * 0.07, -0.08)],
					[0.022, 0.016, 0.008], 6))
		var cheeks := _both(_ell(Vector3(0.03, 0.018, 0.008), Vector3(0.1, 0.0, 0.214), 1.0, 6, 10))
		var halo := _loop(Vector3(0, 0.25, 0.08), Vector2(0.1, 0.1), Vector3.RIGHT, Vector3.BACK, 0.014)
		return MeshKit.to_mesh([[head, toon(col)], [torso, toon(col)], [gills, flat(col2)], [cheeks, toon(Color("ff9ebd"), false)],
			[halo, flat(Color("fff2a8"))]])))
	_eyes(body, Vector3(0.075, 0.06, 0.225), Vector3(0.4, 0.2, 0.9), 0.45)
	_line(body, "spiritsmile", [Vector3(-0.03, 0.0, 0.245), Vector3(0, -0.012, 0.25), Vector3(0.03, 0.0, 0.245)], 0.007)
	var tail := _pivot(body, "Tail", Vector3(0, -0.01, -0.18))
	_mi(tail, _mesh("spirit_tail" + col.to_html(), func():
		return MeshKit.to_mesh([[_ell(Vector3(0.02, 0.08, 0.16), Vector3(0, 0.0, -0.12), 1.0, 8, 14), toon(col2.lerp(col, 0.5))]])))
	for s: float in [1.0, -1.0]:
		var fin := _pivot(body, "FinL" if s > 0.0 else "FinR", Vector3(0.09 * s, -0.06, 0.0))
		_mi(fin, _mesh("spirit_fin%s%s" % [s, col.to_html()], func():
			return MeshKit.to_mesh([[_ell(Vector3(0.06, 0.015, 0.035), Vector3(0.05 * s, -0.01, 0), 1.0, 6, 10), toon(col)]])))
	return rig


## Pets come in very different sizes; this brings them all to roughly tadpole size.
static func _pet_size(model: String) -> float:
	match model:
		"puffer":
			return 0.38
		"turtle":
			return 0.4
		"frog":
			return 1.15
	return 1.0


# --- Projectiles -----------------------------------------------------------------------------------

static func arrow_mesh() -> Mesh:
	return _mesh("arrow", func():
		var shaft := _tube([Vector3(0, 0, -0.2), Vector3(0, 0, 0.12)], [0.011, 0.011], 6)
		var tip := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.1), Vector3(0, 0, 0.19)]), PackedFloat32Array([0.035, 0.003]),
			Vector3.UP, 8, Vector2(1.0, 0.35), PackedColorArray(), 2, 0.4)
		var fletch := MeshKit.Part.new()
		for k in 3:
			fletch.append(_rotated(_ell(Vector3(0.006, 0.035, 0.06), Vector3(0, 0.025, 0), 1.0, 4, 8), Vector3(0, 0, TAU * k / 3.0), Vector3(0, 0, -0.17)))
		return MeshKit.to_mesh([[shaft, toon(Color("b98a5e"))], [tip, toon(Color("7fe0e8"))], [fletch, toon(Color("ff8fb4"))]]))


static func bullet_mesh() -> Mesh:
	return _mesh("bullet", func():
		var b := _ell(Vector3(0.035, 0.035, 0.09), Vector3.ZERO, 1.0, 8, 10)
		var core := _ell(Vector3(0.015, 0.015, 0.05), Vector3(0, 0.01, 0.02), 1.0, 6, 8)
		return MeshKit.to_mesh([[b, toon(Color("9fe8ff"), true, false, Color("2f8fb0"))], [core, flat(Color.WHITE)]]))


static func rocket_mesh() -> Mesh:
	return _mesh("rocket", func():
		var body := _tube([Vector3(0, 0, -0.12), Vector3(0, 0, 0.1)], [0.045, 0.045], 10)
		var nose := MeshKit.tube(PackedVector3Array([Vector3(0, 0, 0.09), Vector3(0, 0, 0.18)]), PackedFloat32Array([0.045, 0.004]),
			Vector3.UP, 10, Vector2.ONE, PackedColorArray(), 2, 0.5)
		var fins := MeshKit.Part.new()
		for k in 4:
			fins.append(_rotated(_ell(Vector3(0.008, 0.05, 0.05), Vector3(0, 0.05, 0), 1.0, 4, 8), Vector3(0, 0, TAU * k / 4.0), Vector3(0, 0, -0.1)))
		var flame := _ell(Vector3(0.035, 0.035, 0.07), Vector3(0, 0, -0.18), 1.0, 6, 8)
		return MeshKit.to_mesh([[body, toon(Color("e8ecf4"))], [nose, toon(Color("ff6f6f"))], [fins, toon(Color("ff6f6f"))], [flame, flat(Color("ffd25c"))]]))


static func tank_shell_mesh() -> Mesh:
	return _mesh("tank_shell", func():
		var b := _ell(Vector3(0.075, 0.075, 0.12), Vector3.ZERO, 1.0, 10, 12)
		var band := _loop(Vector3(0, 0, -0.035), Vector2(0.076, 0.076), Vector3.RIGHT, Vector3.UP, 0.015)
		return MeshKit.to_mesh([[b, toon(Color("8a93a8"))], [band, toon(GOLD)]]))


static func plasma_mesh() -> Mesh:
	return _mesh("plasma", func():
		var core := _ell(Vector3.ONE * 0.06, Vector3.ZERO, 1.0, 10, 12)
		var halo := _ell(Vector3.ONE * 0.11, Vector3.ZERO, 1.0, 10, 12)
		return MeshKit.to_mesh([[core, flat(Color("f0fff6"))], [halo, flat(Color(0.45, 1.0, 0.72, 0.45), true)]]))


# --- Era bases and scenery -------------------------------------------------------------------------

## A stone-age cave mound with mammoth tusks framing the doorway. Gate faces +Z.
static func cave_base() -> Node3D:
	var root := Node3D.new()
	root.name = "CaveBase"
	_mi(root, _mesh("cave_base", func():
		var mound := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0), Vector2(1.6, 0), Vector2(1.55, 0.45),
			Vector2(1.3, 1.3), Vector2(0.9, 1.95), Vector2(0.4, 2.25), Vector2(0, 2.3)]), 3), Color.WHITE, 26, 0.85)
		var boulders := MeshKit.Part.new()
		for d in _sphere_dirs(22):
			if d.y < -0.3 or (d.z > 0.5 and absf(d.x) < 0.5 and d.y < 0.35):
				continue
			boulders.append(_ell(Vector3(0.32, 0.26, 0.3), Vector3(d.x * 1.15, 0.85 + d.y * 1.2, d.z * 0.95), 0.75, 6, 10))
		var door := _ell(Vector3(0.5, 0.62, 0.08), Vector3(0, 0.5, 1.24), 1.0, 12, 18)
		var tusks := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			tusks.append(_tube([Vector3(0.66 * s, 0.05, 1.2), Vector3(0.76 * s, 0.7, 1.46), Vector3(0.5 * s, 1.25, 1.58), Vector3(0.2 * s, 1.4, 1.5)],
				[0.11, 0.1, 0.07, 0.03], 10))
		var moss := MeshKit.Part.new()
		for p: Vector3 in [Vector3(0.0, 2.2, 0.2), Vector3(-0.7, 1.8, 0.5), Vector3(0.8, 1.6, 0.4), Vector3(0.3, 1.9, -0.6)]:
			moss.append(_ell(Vector3(0.3, 0.1, 0.28), p, 0.8, 6, 10))
		var pole := _tube([Vector3(0.2, 2.1, -0.1), Vector3(0.25, 3.0, -0.1)], [0.04, 0.03], 6)
		var flag := _ell(Vector3(0.3, 0.17, 0.02), Vector3(0.55, 2.8, -0.1), 1.0, 6, 12)
		var glow := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			glow.append(_ell(Vector3.ONE * 0.1, Vector3(1.05 * s, 0.12, 1.3), 1.0, 6, 8))
		return MeshKit.to_mesh([[mound, toon(Color("a8957a"))], [boulders, toon(Color("bba68a"))], [door, flat(Color("3a2a2a"))],
			[tusks, toon(Color("fff3e0"))], [moss, toon(Color("8fb85a"))], [pole, toon(Color("8a5e3c"))], [flag, toon(Color("ff9fc6"))],
			[glow, flat(Color("ffd25c"))]])))
	return root


## A royal banner on a pole (Sunken Kingdom scenery). The cloth faces +Z.
static func banner(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Banner"
	_mi(root, _mesh("banner" + col.to_html(), func():
		var pole := _tube([Vector3(0, 0, 0), Vector3(0, 2.6, 0)], [0.05, 0.04], 8)
		var bar := _tube([Vector3(-0.42, 2.45, 0.03), Vector3(0.42, 2.45, 0.03)], [0.03, 0.03], 6)
		var cloth := _ell(Vector3(0.36, 0.6, 0.025), Vector3(0, 1.86, 0.05), 0.5, 8, 12)
		var gold := _ell(Vector3.ONE * 0.08, Vector3(0, 2.66, 0), 1.0, 6, 8)
		gold.append(_ell(Vector3(0.12, 0.12, 0.02), Vector3(0, 1.98, 0.08), 1.0, 6, 10))
		return MeshKit.to_mesh([[pole, toon(Color("8a5e3c"))], [bar, toon(GOLD)], [cloth, toon(col)], [gold, toon(GOLD)]])))
	return root


## A mossy round stone tower with battlements (Sunken Kingdom scenery).
static func stone_tower(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Tower"
	_mi(root, _mesh("tower" + col.to_html(), func():
		var wall := MeshKit.lathe(PackedVector2Array([Vector2(0, 0), Vector2(0.75, 0), Vector2(0.68, 2.4), Vector2(0.8, 2.5),
			Vector2(0.8, 2.65), Vector2(0, 2.65)]), Color.WHITE, 20)
		var merlons := MeshKit.Part.new()
		for k in 8:
			var a := TAU * k / 8.0
			merlons.append(_ell(Vector3(0.17, 0.17, 0.17), Vector3(cos(a) * 0.71, 2.78, sin(a) * 0.71), 0.4, 6, 8))
		var stones := MeshKit.Part.new()
		for k in 10:
			var a := k * 2.1
			var y := 0.3 + fmod(k * 0.77, 2.0)
			var r := 0.75 - y * 0.03
			stones.append(_decal(Vector3(0.14, 0.08, 0.02), Vector3(cos(a) * r, y, sin(a) * r), Vector3(cos(a), 0, sin(a))))
		var window := _decal(Vector3(0.12, 0.22, 0.03), Vector3(0, 1.7, 0.695), Vector3(0, 0, 1))
		var moss := _ell(Vector3(0.55, 0.12, 0.55), Vector3(0.08, 2.68, 0.06), 0.8, 6, 12)
		return MeshKit.to_mesh([[wall, toon(col)], [merlons, toon(col.lightened(0.08))], [stones, toon(col.darkened(0.12), false)],
			[window, flat(Color("2a2440"))], [moss, toon(Color("7fbf5a"))]])))
	return root


# --- Lobby -------------------------------------------------------------------------------------------

## The lobby's centrepiece: a round mosaic of pastel shell tiles in rings, with
## a big starfish in the middle. Lies flat on the sand.
static func plaza_mosaic(radius: float, colors: Array) -> Node3D:
	var root := Node3D.new()
	root.name = "Mosaic"
	_mi(root, _mesh("mosaic%s%s" % [radius, colors.hash()], func():
		var rings := []
		for c in colors:
			rings.append(MeshKit.Part.new())
		var grout := MeshKit.lathe(PackedVector2Array([Vector2(0, 0.0), Vector2(radius + 0.18, 0.0), Vector2(radius + 0.18, 0.025),
			Vector2(0, 0.025)]), Color.WHITE, 48)
		var ring_count := 4
		for r in ring_count:
			var rad := radius * (r + 0.75) / ring_count
			var tiles := int(TAU * rad / 0.55)
			for k in tiles:
				var a := TAU * (k + 0.5 * (r % 2)) / tiles
				var size := 0.22 + 0.04 * r
				var tile := _ell(Vector3(size, 0.035, size * 0.8), Vector3.ZERO, 0.6, 4, 10)
				tile = tile.transformed(Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * rad, 0.04, sin(a) * rad)))
				(rings[(k + r) % colors.size()] as MeshKit.Part).append(tile)
		var star := MeshKit.Part.new()
		for i in 5:
			var a := TAU * i / 5.0 - PI * 0.5
			star.append(_tube([Vector3(0, 0.06, 0), Vector3(cos(a) * radius * 0.2, 0.05, sin(a) * radius * 0.2)], [0.16, 0.05], 8, Vector2(1.0, 0.45), Vector3.UP))
		var surfaces := [[grout, toon(Color("fff3e0"), false)], [star, toon(Color("ffa35c"))]]
		for i in colors.size():
			surfaces.append([rings[i], toon(colors[i])])
		return MeshKit.to_mesh(surfaces)))
	return root


## Flat rounded stepping stones from `from` to `to` (both on the ground).
static func stepping_stones(parent: Node3D, from: Vector3, to: Vector3, col: Color, spacing := 0.75) -> void:
	var dist := Vector2(to.x - from.x, to.z - from.z).length()
	var steps := int(dist / spacing)
	var dir := (to - from).normalized()
	var side := Vector3(-dir.z, 0, dir.x)
	for i in steps + 1:
		var t := float(i) / maxf(steps, 1)
		var wob := sin(i * 2.3) * 0.12
		var size := 0.24 + 0.05 * sin(i * 1.7)
		var stone := _mi(parent, _mesh("stepstone%s%d" % [col.to_html(), i % 3], func():
			var s := _ell(Vector3(0.3, 0.05, 0.24), Vector3(0, 0.02, 0), 0.75, 6, 12)
			return MeshKit.to_mesh([[s, toon(col)]])), from.lerp(to, t) + side * wob, "Stone")
		stone.scale = Vector3.ONE * (size / 0.27)
		stone.rotation.y = randf() * TAU
		stone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## An egg machine: a bubbly pedestal with a big egg under a glass dome.
static func egg_dispenser(shell_col: Color, spot_col: Color, accent: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "EggDispenser"
	_mi(root, _mesh("dispenser" + accent.to_html(), func():
		var base := MeshKit.lathe(MeshKit.smooth2(PackedVector2Array([Vector2(0, 0), Vector2(0.95, 0), Vector2(1.0, 0.12),
			Vector2(0.85, 0.3), Vector2(0.7, 0.75), Vector2(0.8, 0.85), Vector2(0, 0.86)]), 2), Color.WHITE, 28)
		var trim := _loop(Vector3(0, 0.83, 0), Vector2(0.8, 0.8), Vector3.RIGHT, Vector3.BACK, 0.05)
		trim.append(_loop(Vector3(0, 0.12, 0), Vector2(1.0, 1.0), Vector3.RIGHT, Vector3.BACK, 0.05))
		var bubbles := MeshKit.Part.new()
		for k in 8:
			var a := TAU * k / 8.0
			bubbles.append(_ell(Vector3.ONE * 0.075, Vector3(cos(a) * 0.79, 0.5, sin(a) * 0.79), 1.0, 6, 8))
		return MeshKit.to_mesh([[base, toon(accent)], [trim, toon(GOLD)], [bubbles, toon(CREAM)]])))
	var egg_node := egg(shell_col, spot_col)
	egg_node.position = Vector3(0, 0.88, 0)
	egg_node.scale = Vector3.ONE * 1.6
	root.add_child(egg_node)
	var dome := _mi(root, _mesh("dispenser_dome", func():
		return MeshKit.to_mesh([[_ell(Vector3(0.72, 0.86, 0.72), Vector3.ZERO, 1.0, 14, 20), glass()]])), Vector3(0, 1.32, 0), "Dome")
	dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root


## The battle portal: a coral ring standing on its edge with swirling water inside. Faces +Z.
## The "Swirl" child can be spun.
static func portal(col: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Portal"
	_mi(root, _mesh("portal" + col.to_html(), func():
		var ring := _loop(Vector3(0, 1.5, 0), Vector2(1.2, 1.4), Vector3.RIGHT, Vector3.UP, 0.18, 12)
		var studs := MeshKit.Part.new()
		for k in 12:
			var a := TAU * k / 12.0
			studs.append(_ell(Vector3.ONE * 0.12, Vector3(cos(a) * 1.2, 1.5 + sin(a) * 1.4, 0.12), 1.0, 6, 10))
		var feet := MeshKit.Part.new()
		for s: float in [1.0, -1.0]:
			feet.append(_ell(Vector3(0.45, 0.25, 0.5), Vector3(0.95 * s, 0.12, 0), 0.8, 8, 12))
		var step := _ell(Vector3(1.4, 0.06, 0.9), Vector3(0, 0.03, 0.45), 0.5, 8, 18)
		return MeshKit.to_mesh([[ring, toon(col)], [studs, toon(GOLD)], [feet, toon(col.darkened(0.2))], [step, toon(Color("fff0d8"))]])))
	var swirl := Node3D.new()
	swirl.name = "Swirl"
	swirl.position = Vector3(0, 1.5, 0)
	root.add_child(swirl)
	var fill := _mi(swirl, _mesh("portal_fill", func():
		var disc := _ell(Vector3(1.08, 1.28, 0.04), Vector3.ZERO, 1.0, 12, 24)
		return MeshKit.to_mesh([[disc, flat(Color(0.5, 0.92, 1.0, 0.55), true)]])))
	fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var arms := _mi(swirl, _mesh("portal_arms", func():
		var p := MeshKit.Part.new()
		for k in 3:
			var pts := []
			var radii := []
			for i in 9:
				var f := i / 8.0
				var a := TAU * k / 3.0 + f * 2.4
				pts.append(Vector3(cos(a) * f * 1.0, sin(a) * f * 1.15, 0.05))
				radii.append(lerpf(0.02, 0.06, f))
			p.append(_tube(pts, radii, 6, Vector2.ONE, Vector3.BACK))
		return MeshKit.to_mesh([[p, flat(Color(1, 1, 1, 0.8), true)]])))
	arms.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return root
