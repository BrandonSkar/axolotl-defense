class_name UnitCard
extends Button
## A unit card in the bottom dock: a translucent glass card filled with water.
## Deploying drains it like an emptying fish tank; it then refills with rising
## bubbles over the cooldown and pops when ready. Dim with a red cost while you
## can't afford it (clicking anyway gives it a little "nope" wobble). A clock-wipe
## sweep and a countdown show the cooldown; locked units show a padlock.

const NAVY := Color("23264f")
const WATER := Color(0.42, 0.85, 0.95, 0.6)
const WATER_TOP := Color(0.85, 0.98, 1.0, 0.95)

var unit_id := ""
var hotkey := 1
var cost := 10

var _level := 1.0          # water shown, 0..1
var _progress := 1.0       # cooldown progress, 1 = ready
var _draining := false
var _ready_pop := 0.0
var _shake := 0.0
var _affordable := true
var _bubbles: Array = []   # [x 0..1, y 0..1 from the bottom, radius px, speed]
var _t := 0.0
var _cost_label: Label
var _portrait: Portrait
var _lock: Icon
var _lvl_label: Label
var _cd_label: Label
var _locked := false


static func make(id: String, key: int) -> UnitCard:
	var c := UnitCard.new()
	c.unit_id = id
	c.hotkey = key
	return c


func _ready() -> void:
	var info: Dictionary = GameData.UNITS[unit_id]
	cost = int(info.cost)
	custom_minimum_size = Vector2(128, 138)
	focus_mode = Control.FOCUS_NONE
	tooltip_text = "%s  (%s)\n%s" % [info.name, GameData.SLOT_NAMES[info.slot], info.desc]
	add_theme_stylebox_override("normal", UIKit.box(Color(0.86, 0.97, 1.0, 0.3), 20, NAVY, 3, 6, 5))
	add_theme_stylebox_override("hover", UIKit.box(Color(0.92, 0.99, 1.0, 0.42), 20, NAVY, 3, 6, 5))
	add_theme_stylebox_override("pressed", UIKit.box(Color(0.8, 0.95, 1.0, 0.45), 20, NAVY, 3, 6, 2))
	add_theme_stylebox_override("disabled", UIKit.box(Color(0.86, 0.97, 1.0, 0.3), 20, NAVY, 3, 6, 5))
	pivot_offset = custom_minimum_size * 0.5

	_portrait = Portrait.of_unit(unit_id, 86.0)
	_portrait.position = Vector2(21, 6)
	_portrait.size = Vector2(86, 86)
	add_child(_portrait)

	var badge := Label.new()
	badge.text = str(hotkey)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	badge.add_theme_font_size_override("font_size", 15)
	badge.add_theme_color_override("font_color", Color.WHITE)
	var badge_box := UIKit.box(NAVY, 99, Color(0, 0, 0, 0), 0, 0)
	badge.add_theme_stylebox_override("normal", badge_box)
	badge.position = Vector2(7, 7)
	badge.size = Vector2(24, 24)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(badge)

	var name_label := UIKit.hud_label(info.get("short", info.name), 13)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.position = Vector2(2, 88)
	name_label.size = Vector2(124, 18)
	name_label.clip_text = true
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(name_label)

	var cost_row := UIKit.hbox(2)
	cost_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cost_row.position = Vector2(4, 106)
	cost_row.size = Vector2(120, 26)
	cost_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(cost_row)
	cost_row.add_child(Icon.make("worm", 24))
	_cost_label = UIKit.hud_label(str(cost), 19)
	_cost_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cost_row.add_child(_cost_label)
	_lock = Icon.make("lock", 46)
	_lock.position = Vector2(41, 24)
	_lock.size = Vector2(46, 46)
	_lock.visible = false
	add_child(_lock)
	_lvl_label = UIKit.hud_label("Lv 1", 12, UIKit.SAND)
	_lvl_label.position = Vector2(80, 6)
	_lvl_label.size = Vector2(42, 18)
	_lvl_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lvl_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lvl_label)
	_cd_label = UIKit.hud_label("", 26)
	_cd_label.position = Vector2(0, 30)
	_cd_label.size = Vector2(128, 34)
	_cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_label.visible = false
	add_child(_cd_label)
	UIKit.add_shine(self, 0.28)


## Called every frame by the battle HUD.
func refresh(cooldown_left: float, cooldown_total: float, worms: float) -> void:
	_progress = 1.0 - cooldown_left / cooldown_total if cooldown_left > 0.0 else 1.0
	_affordable = worms >= cost and not _locked
	_cd_label.visible = cooldown_left > 0.0 and not _locked
	_cd_label.text = "%.0f" % ceilf(cooldown_left) if cooldown_left >= 1.0 else "%.1f" % cooldown_left


## Locked cards show a padlock (clicking one opens Upgrades to unlock it).
func set_locked(locked: bool, level: int) -> void:
	var info: Dictionary = GameData.UNITS[unit_id]
	_locked = locked
	_lock.visible = locked
	_portrait.modulate = Color(0.4, 0.4, 0.55, 0.9) if locked else Color.WHITE
	_lvl_label.text = "" if locked else "Lv %d" % level
	tooltip_text = "%s  (%s)\n%s%s" % [info.name, GameData.SLOT_NAMES[info.slot], info.desc,
		"\nLocked: unlock it with Coins in Upgrades." if locked else ""]


## The unit just went out: drain the tank.
func deployed() -> void:
	_draining = true
	for i in 6:
		_bubbles.append([randf_range(0.15, 0.85), randf_range(0.1, 0.6), randf_range(2.5, 5.0), randf_range(0.9, 1.4)])


## Tried to deploy without enough worms (or while cooling down).
func nope() -> void:
	_shake = 0.35


func _process(delta: float) -> void:
	_t += delta
	if _draining:
		_level = move_toward(_level, 0.0, delta * 5.0)
		if _level <= 0.0:
			_draining = false
	else:
		var was := _level
		_level = move_toward(_level, _progress, delta * 3.0) if _progress > _level else _progress
		if was < 0.999 and _level >= 0.999:
			_ready_pop = 0.35
	# Bubbles rise while refilling; an occasional one when full.
	var rate := 12.0 if _progress < 1.0 else 0.8
	if randf() < delta * rate:
		_bubbles.append([randf_range(0.12, 0.88), 0.0, randf_range(2.0, 4.5), randf_range(0.35, 0.7)])
	for b in _bubbles:
		b[1] += b[3] * delta
		b[0] += sin(_t * 6.0 + b[2]) * delta * 0.03
	_bubbles = _bubbles.filter(func(b): return b[1] < _level - 0.02)
	_ready_pop = maxf(_ready_pop - delta, 0.0)
	_shake = maxf(_shake - delta, 0.0)
	rotation = sin(_t * 55.0) * 0.06 * (_shake / 0.35)
	scale = Vector2.ONE * (1.0 + sin(_ready_pop / 0.35 * PI) * 0.08)
	modulate = Color.WHITE if _affordable else Color(0.7, 0.7, 0.8)
	_cost_label.add_theme_color_override("font_color", Color.WHITE if _affordable else Color("ff8a80"))
	queue_redraw()


func _draw() -> void:
	var inner := Rect2(Vector2(5, 5), size - Vector2(10, 10))
	var glass := _rounded(inner, 15.0)
	if _level > 0.01:
		var top := inner.end.y - inner.size.y * _level
		var wave := PackedVector2Array()
		var steps := 12
		for i in steps + 1:
			var x := inner.position.x + inner.size.x * i / steps
			wave.append(Vector2(x, top + sin(_t * 4.0 + i * 0.9) * 2.5 * minf(_level * 8.0, 1.0)))
		var water := wave.duplicate()
		water.append(Vector2(inner.end.x, inner.end.y + 4))
		water.append(Vector2(inner.position.x, inner.end.y + 4))
		var shapes := Geometry2D.intersect_polygons(glass, _reverse(water))
		for poly in shapes:
			draw_colored_polygon(poly, WATER)
		if _level < 0.995:
			draw_polyline(wave, WATER_TOP, 2.5, true)
	for b in _bubbles:
		var p := Vector2(inner.position.x + inner.size.x * b[0], inner.end.y - inner.size.y * b[1])
		draw_circle(p, b[2], Color(1, 1, 1, 0.55))
		draw_arc(p, b[2], 0.0, TAU, 12, Color(NAVY, 0.35), 1.0, true)
	if _ready_pop > 0.0:
		var flash := _rounded(inner, 15.0)
		draw_colored_polygon(flash, Color(1, 1, 1, _ready_pop * 1.5))
	if _progress < 1.0 and not _draining:
		# Clock-wipe: the part of the cooldown still to go is shaded.
		var c := inner.get_center()
		var pie := PackedVector2Array([c])
		var from := -PI * 0.5 + TAU * _progress
		for k in 33:
			var a := lerpf(from, PI * 1.5, k / 32.0)
			pie.append(c + Vector2(cos(a), sin(a)) * 140.0)
		for poly in Geometry2D.intersect_polygons(glass, pie):
			draw_colored_polygon(poly, Color(NAVY, 0.3))


static func _rounded(r: Rect2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var corners := [
		[Vector2(r.end.x - radius, r.position.y + radius), -PI * 0.5],
		[Vector2(r.end.x - radius, r.end.y - radius), 0.0],
		[Vector2(r.position.x + radius, r.end.y - radius), PI * 0.5],
		[Vector2(r.position.x + radius, r.position.y + radius), PI],
	]
	for c in corners:
		for k in 6:
			var a: float = c[1] + PI * 0.5 * k / 5.0
			pts.append(c[0] + Vector2(cos(a), sin(a)) * radius)
	return pts


static func _reverse(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in range(p.size() - 1, -1, -1):
		out.append(p[i])
	return out
