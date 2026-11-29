class_name Toon
## Material helpers for the game's soft toon look (see res://shaders/toon.gdshader).

const TOON_SHADER := preload("res://shaders/toon.gdshader")
const OUTLINE_SHADER := preload("res://shaders/outline.gdshader")

static var _flashes := {}
static var _calm := {}


## A cartoon outline pass to hang off a toon material's next_pass.
static func outline(color: Color, width_px := 2.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = OUTLINE_SHADER
	mat.set_shader_parameter("outline_color", color)
	mat.set_shader_parameter("width_px", width_px)
	return mat


## A toon material. Pass an outline material (or null for none).
static func material(color: Color, outline_mat: Material = null, vertex_colors := false,
		shade := Color(0.7, 0.55, 0.72)) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TOON_SHADER
	mat.set_shader_parameter("albedo", color)
	mat.set_shader_parameter("use_vertex_color", vertex_colors)
	mat.set_shader_parameter("shade_color", shade)
	mat.next_pass = outline_mat
	return mat


## Hit flash: draws the mesh again on top in `color` at `amount` (0..1, 0 = off).
## A handful of shared overlay materials (amount rounded to tenths) cover every
## flash, so it costs nothing per object (the web renderer can only hold a few
## thousand per-object shader values, and the battlefield has more objects).
static func set_flash(gi: GeometryInstance3D, color: Color, amount: float) -> void:
	var step := int(round(clampf(amount, 0.0, 1.0) * 10.0))
	var mat: Material = null
	if step > 0:
		var key := "%s%d" % [color.to_html(false), step]
		mat = _flashes.get(key)
		if mat == null:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			m.albedo_color = Color(color, step / 10.0)
			_flashes[key] = m
			mat = m
	if gi.material_overlay != mat:
		gi.material_overlay = mat


## The same toon material without underwater caustics (for UI portraits, where
## a frozen caustic pattern looks like smudges). Non-toon materials come back as is.
static func without_caustics(mat: Material) -> Material:
	if not (mat is ShaderMaterial and (mat as ShaderMaterial).shader == TOON_SHADER):
		return mat
	var calm: Material = _calm.get(mat)
	if calm == null:
		calm = mat.duplicate()
		(calm as ShaderMaterial).set_shader_parameter("caustic_strength", 0.0)
		_calm[mat] = calm
	return calm


## Flat unshaded colour (effects, HP bars...).
static func flat(color: Color, transparent := false) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat
