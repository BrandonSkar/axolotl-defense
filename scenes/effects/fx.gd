class_name FX
## Battle juice: splashy water droplets on every hit, comic "SPLASH!"/"BONK!"
## popups on crits, rising hearts and sparkles when axolotls regenerate, music
## notes, laser beams and floating "+3" shell text. All sprites share one
## billboard material (shaders/fx_sprite.gdshader), styled per instance.

const SPRITE_SHADER := preload("res://shaders/fx_sprite.gdshader")
const NAVY := Color("23264f")
const DROP := 0
const HEART := 1
const SPARKLE := 2
const NOTE := 3
const STAR := 4
const DOT := 5
## Hard cap so a screen-filling swarm can't drown the frame rate in sprites.
const MAX_SPRITES := 280

const WATER: Array[Color] = [Color("bff6ff"), Color("7fe0f0"), Color("e9fdff")]
const INK: Array[Color] = [Color("5a4a7a"), Color("3a3058"), Color("8a7aa8")]

static var live := 0
static var _quad: QuadMesh
static var _mat: ShaderMaterial
static var _beam_mats := {}
static var _cylinder: CylinderMesh


## One billboard sprite that flies, falls/rises, spins and fades.
class Sprite extends MeshInstance3D:
	var vel := Vector3.ZERO
	var gravity := 0.0
	var drag := 0.0
	var life := 0.5
	var age := 0.0
	var size := 0.15
	var spin_speed := 0.0
	var sway := 0.0

	func _process(delta: float) -> void:
		age += delta
		var t := age / life
		if t >= 1.0:
			FX.live -= 1
			queue_free()
			return
		vel.y -= gravity * delta
		vel *= maxf(1.0 - drag * delta, 0.0)
		position += vel * delta
		if sway > 0.0:
			position.x += sin(age * 6.0) * sway * delta
		var grow := minf(age / 0.08, 1.0)
		scale = Vector3.ONE * size * grow * (1.0 - t * 0.35)
		set_instance_shader_parameter(&"opacity", 1.0 - smoothstep(0.55, 1.0, t))
		if spin_speed != 0.0:
			set_instance_shader_parameter(&"spin", age * spin_speed)


static func _sprite_mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SPRITE_SHADER
		_mat.render_priority = 2
	return _mat


static func sprite(parent: Node, at: Vector3, shape: int, color: Color, size: float, vel: Vector3,
		gravity := 0.0, life := 0.5) -> Sprite:
	if live >= MAX_SPRITES or parent == null:
		return null
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	var s := Sprite.new()
	s.mesh = _quad
	s.material_override = _sprite_mat()
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	s.vel = vel
	s.gravity = gravity
	s.life = life
	s.size = size
	s.scale = Vector3.ONE * 0.001
	parent.add_child(s)
	s.global_position = at
	s.set_instance_shader_parameter(&"tint", color)
	s.set_instance_shader_parameter(&"shape", float(shape))
	live += 1
	return s


## Water droplets bursting out of a hit.
static func splash(parent: Node, at: Vector3, strength := 1.0, palette: Array[Color] = WATER) -> void:
	var count := clampi(int(3 + strength * 3.0), 3, 9)
	for i in count:
		var a := randf() * TAU
		var out := Vector3(cos(a), 0.0, sin(a) * 0.5) * randf_range(0.8, 2.0) * strength
		var vel := out + Vector3(0, randf_range(1.6, 3.2) * (0.6 + 0.4 * strength), 0)
		var s := sprite(parent, at, DROP, palette[i % palette.size()], randf_range(0.09, 0.15) * (0.8 + 0.3 * strength),
			vel, 9.0, randf_range(0.35, 0.55))
		if s:
			s.drag = 1.5
	sprite(parent, at, DOT, Color(1, 1, 1, 0.8), 0.45 * strength, Vector3.ZERO, 0.0, 0.14)


## Comic-book popup for critical hits ("SPLASH!", "BONK!" ...).
static func comic(parent: Node, at: Vector3, text: String, color := Color("ffe066")) -> void:
	if parent == null:
		return
	var burst := sprite(parent, at + Vector3(0, 0, -0.05), STAR, Color(1, 1, 1, 0.95), 0.9, Vector3(0, 0.5, 0), 0.0, 0.32)
	if burst:
		burst.spin_speed = 3.0
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.font()
	l.font_size = 92
	l.outline_size = 30
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = color
	l.outline_modulate = NAVY
	l.render_priority = 9
	l.outline_render_priority = 8
	parent.add_child(l)
	l.global_position = at + Vector3(randf_range(-0.2, 0.2), 0.25, 0.5)
	l.rotation.z = randf_range(-0.25, 0.25)
	l.scale = Vector3(0.2, 0.2, 0.2)
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3(1.35, 1.15, 1.0), 0.1).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector3(0.95, 1.08, 1.0), 0.08)
	tw.tween_property(l, "scale", Vector3.ONE, 0.08)
	tw.parallel().tween_property(l, "position:y", l.position.y + 0.45, 0.6).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 0.0, 0.25)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.25)
	tw.tween_callback(l.queue_free)


## Hearts and sparkles floating up off a regenerating axolotl.
static func regen_puff(parent: Node, at: Vector3) -> void:
	var heart := randf() < 0.55
	var s := sprite(parent, at + Vector3(randf_range(-0.25, 0.25), 0, randf_range(0.1, 0.3)),
		HEART if heart else SPARKLE, Color("ff9ec8") if heart else Color("a8ffd8"),
		randf_range(0.13, 0.19), Vector3(0, randf_range(0.6, 0.9), 0), -0.3, 0.95)
	if s:
		s.sway = 0.5


## A burst of hearts (healing spells).
static func hearts(parent: Node, at: Vector3, count := 3) -> void:
	for i in count:
		var s := sprite(parent, at + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.2), 0.2), HEART,
			Color("ff9ec8") if i % 2 == 0 else Color("a8ffd8"), randf_range(0.16, 0.22),
			Vector3(randf_range(-0.3, 0.3), randf_range(1.0, 1.5), 0), -0.2, 0.8)
		if s:
			s.drag = 1.0


## Music notes drifting off the Conch Bard.
static func notes(parent: Node, at: Vector3) -> void:
	var cols := [Color("ffe066"), Color("ff9ec8"), Color("7fe0f0")]
	var s := sprite(parent, at + Vector3(randf_range(-0.2, 0.2), 0, 0.2), NOTE, cols[randi() % cols.size()],
		randf_range(0.18, 0.24), Vector3(randf_range(-0.4, 0.4), randf_range(0.7, 1.0), 0), -0.1, 1.1)
	if s:
		s.sway = 0.8


## Little stars circling a stunned critter's head.
static func stun_stars(parent: Node, at: Vector3) -> void:
	for i in 3:
		var a := TAU * i / 3.0
		var s := sprite(parent, at + Vector3(cos(a) * 0.25, 0, sin(a) * 0.25), STAR, Color("ffe066"),
			0.14, Vector3(-sin(a), 0.2, cos(a)) * 0.9, 0.0, 0.6)
		if s:
			s.spin_speed = 6.0


## A sparkle puff (spawns, shields popping, level ups).
static func sparkles(parent: Node, at: Vector3, color := Color("fff2a8"), count := 6, spread := 0.6) -> void:
	for i in count:
		var a := randf() * TAU
		var s := sprite(parent, at, SPARKLE, color, randf_range(0.12, 0.2),
			Vector3(cos(a), randf_range(0.4, 1.4), sin(a) * 0.4) * spread * 2.0, 1.0, randf_range(0.4, 0.7))
		if s:
			s.drag = 2.0
			s.spin_speed = randf_range(-4.0, 4.0)


## A glowing laser beam from A to B that thins out and vanishes.
static func beam(parent: Node, from: Vector3, to: Vector3, color: Color, width := 0.07, life := 0.22) -> void:
	if parent == null:
		return
	if _cylinder == null:
		_cylinder = CylinderMesh.new()
		_cylinder.top_radius = 1.0
		_cylinder.bottom_radius = 1.0
		_cylinder.height = 1.0
		_cylinder.radial_segments = 8
		_cylinder.rings = 1
	var root := Node3D.new()
	parent.add_child(root)
	var dir := to - from
	var length := maxf(dir.length(), 0.01)
	root.global_position = (from + to) * 0.5
	root.basis = MeshKit.basis_facing(dir / length) * Basis(Vector3.RIGHT, PI / 2.0)
	for layer: Array in [[color, 1.0], [Color(1, 1, 1, 1), 0.4]]:
		var mi := MeshInstance3D.new()
		mi.mesh = _cylinder
		mi.material_override = _beam_mat(layer[0])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3(width * layer[1], length, width * layer[1])
		root.add_child(mi)
		var tw := mi.create_tween()
		tw.tween_property(mi, "scale", Vector3(width * layer[1] * 1.6, length, width * layer[1] * 1.6), life * 0.25)
		tw.tween_property(mi, "scale", Vector3(0.001, length, 0.001), life * 0.75).set_ease(Tween.EASE_IN)
	root.get_tree().create_timer(life + 0.05).timeout.connect(root.queue_free)
	sprite(parent, to, SPARKLE, color.lightened(0.4), 0.3, Vector3(0, 0.4, 0), 0.0, 0.25)
	sprite(parent, from, DOT, color.lightened(0.5), 0.3, Vector3.ZERO, 0.0, 0.15)


static func _beam_mat(color: Color) -> StandardMaterial3D:
	var key := color.to_html()
	if not _beam_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(color, 0.85)
		m.disable_fog = true
		_beam_mats[key] = m
	return _beam_mats[key]


## Floating reward text ("+3" coins, "+1 gem").
static func reward(parent: Node, at: Vector3, text: String, color := Color("ffd27a")) -> void:
	if parent == null:
		return
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.font()
	l.font_size = 50
	l.outline_size = 16
	l.pixel_size = 0.005
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.modulate = color
	l.outline_modulate = NAVY
	l.render_priority = 7
	l.outline_render_priority = 6
	parent.add_child(l)
	l.global_position = at + Vector3(0, 0.2, 0.4)
	var tw := l.create_tween()
	tw.tween_property(l, "position:y", l.position.y + 0.9, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.35).set_delay(0.55)
	tw.tween_callback(l.queue_free)
