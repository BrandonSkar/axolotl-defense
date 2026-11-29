class_name HpBar
extends Node3D
## A floating pill-shaped health bar (shaders/pill_bar.gdshader) with the
## health written above it as "current / max". One shared material for every
## bar; each bar's look comes from instance uniforms.
## The fill glides down on a hit and leaves a pale "lag" chunk that drains away;
## `shimmer` turns the bar mint with a moving sparkle; `shield` overlays bubble-blue.

const SHADER := preload("res://shaders/pill_bar.gdshader")
const HEIGHT := 0.14
## Green for your side, red for theirs.
const ALLY := Color("6fe07a")
const ENEMY := Color("ff5f5f")
## Numbers fade out on bars further from the camera than this.
const NUMBERS_RANGE := 34.0
## Bars are drawn at their real size this far from the camera; nearer ones
## shrink and further ones grow (within limits) so they stay readable on screen.
const SCALE_DISTANCE := 12.0
const SCALE_MIN := 0.55
const SCALE_MAX := 1.9

static var _mat: ShaderMaterial
static var _quad: QuadMesh

var value := 1.0
var shimmer := 0.0
var shield := 0.0
var opacity := 1.0
var pill: MeshInstance3D
var label: Label3D
var _shown := 1.0
var _lag := 1.0
var _lag_hold := 0.0
var _hp := -1
var _max := -1


## width: bar length in metres. text_size: height of the numbers (0 = no numbers).
static func make(width: float, color: Color, text_size := 0.2) -> HpBar:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat.render_priority = 4
	if _quad == null:
		_quad = QuadMesh.new()
		_quad.size = Vector2.ONE
	var bar := HpBar.new()
	bar.name = "HpBar"
	bar.pill = MeshInstance3D.new()
	bar.pill.mesh = _quad
	bar.pill.material_override = _mat
	bar.pill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bar.pill.scale = Vector3(width, HEIGHT, 1.0)
	bar.pill.set_instance_shader_parameter(&"aspect", width / HEIGHT)
	bar.pill.set_instance_shader_parameter(&"fill_color", color)
	bar.add_child(bar.pill)
	if text_size > 0.0:
		var l := Label3D.new()
		l.font = UIKit.font()
		l.font_size = 40
		l.pixel_size = text_size / 40.0
		l.outline_size = 12
		l.modulate = Color.WHITE
		l.outline_modulate = UIKit.NAVY
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.render_priority = 5
		l.outline_render_priority = 4
		l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		l.position.y = HEIGHT * 0.5 + 0.02
		l.visibility_range_end = NUMBERS_RANGE
		l.visibility_range_end_margin = 4.0
		l.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.label = l
		bar.add_child(l)
	return bar


func set_value(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	if v < value - 0.001:
		_lag_hold = 0.4
	value = v


## Health as a fraction for the bar and as "current / max" in the label.
func set_health(hp: float, max_hp: float) -> void:
	set_value(hp / maxf(max_hp, 0.001))
	if label == null:
		return
	var a := maxi(ceili(hp), 0)
	var b := ceili(max_hp)
	if a == _hp and b == _max:
		return
	_hp = a
	_max = b
	label.text = "%s / %s" % [UIKit.short_number(a), UIKit.short_number(b)]


func _process(delta: float) -> void:
	# The fill slides to its new size quickly; the lag chunk follows slowly.
	_shown = value if value > _shown else lerpf(_shown, value, 1.0 - exp(-16.0 * delta))
	_lag_hold -= delta
	if _lag_hold <= 0.0:
		_lag = move_toward(_lag, value, delta * 1.3)
	_lag = maxf(_lag, _shown)
	pill.set_instance_shader_parameter(&"fill", _shown)
	pill.set_instance_shader_parameter(&"lag", _lag)
	pill.set_instance_shader_parameter(&"shimmer", shimmer)
	pill.set_instance_shader_parameter(&"shield", shield)
	pill.set_instance_shader_parameter(&"opacity", opacity)
	if label:
		label.modulate.a = opacity
		label.outline_modulate.a = opacity
	visible = opacity > 0.01
	var cam := get_viewport().get_camera_3d()
	if cam and visible:
		var d := cam.global_position.distance_to(global_position)
		scale = Vector3.ONE * clampf(d / SCALE_DISTANCE, SCALE_MIN, SCALE_MAX)
