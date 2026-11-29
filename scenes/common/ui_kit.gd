class_name UIKit
## Shared look for menus and the battle HUD: soft pastel pinks, aquas, mint
## greens and warm sandy yellows, chunky dark-navy outlines and glossy
## bubble-like buttons with a solid "lip" underneath.

const NAVY := Color("23264f")
const PINK := Color("ff9fc6")
const PINK_DARK := Color("e8679c")
const AQUA := Color("7fe0e8")
const AQUA_DARK := Color("2fb5c2")
const MINT := Color("9cefc4")
const MINT_DARK := Color("33c483")
const SAND := Color("ffe09a")
const SAND_DARK := Color("f2b440")
const LAVENDER := Color("c9b3ff")
const CORAL := Color("ff8a80")
const CREAM := Color("fff8ee")
const INK := NAVY
const MUTED := Color("5f6491")
const PANEL := Color(1.0, 0.98, 0.95, 0.95)
const LOCKED := Color("c4c1d6")
# Older names, still used here and there.
const TEAL := AQUA_DARK
const TEAL_DARK := Color("238f9a")
const GOLD := SAND_DARK

const OUTLINE := 3
const LIP := 5

static var _font: Font


## A chunky rounded system font (falls back to whatever the OS has). Browsers
## don't share their fonts with the game, so the web build uses the bundled
## Nunito (assets/fonts, SIL Open Font License) at the same weight instead.
static func font() -> Font:
	if _font == null and OS.has_feature("web"):
		var v := FontVariation.new()
		v.base_font = load("res://assets/fonts/Nunito.ttf")
		v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 850}
		_font = v
	if _font == null:
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Arial Rounded MT Bold", "Nunito", "Fredoka", "Segoe UI", "Roboto", "Helvetica", "Arial"])
		f.font_weight = 800
		f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		_font = f
	return _font


## 950 -> "950", 12345 -> "12.3K", 2500000 -> "2.5M".
static func short_number(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 10000:
		return "%.1fK" % (n / 1000.0)
	return str(n)


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 18
	t.set_color("font_color", "Label", INK)
	t.set_color("font_outline_color", "Label", NAVY)
	for state in ["normal", "hover", "pressed", "disabled"]:
		t.set_stylebox(state, "Button", button_box(PINK, state))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", Color.WHITE)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_focus_color", "Button", Color.WHITE)
	t.set_color("font_hover_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color("eeeaf6"))
	t.set_color("font_outline_color", "Button", NAVY)
	t.set_constant("outline_size", "Button", 7)
	t.set_stylebox("panel", "PanelContainer", box(PANEL, 22, NAVY, OUTLINE, 14, LIP))
	t.set_stylebox("background", "ProgressBar", box(Color(0.14, 0.15, 0.31, 0.45), 99, NAVY, OUTLINE, 0))
	t.set_stylebox("fill", "ProgressBar", box(AQUA, 99, NAVY, OUTLINE, 0))
	t.set_stylebox("panel", "TooltipPanel", box(CREAM, 12, NAVY, 2, 8))
	t.set_color("font_color", "TooltipLabel", INK)
	t.set_stylebox("scroll", "VScrollBar", box(Color(0.14, 0.15, 0.31, 0.18), 99, Color(0, 0, 0, 0), 0, 4))
	t.set_stylebox("grabber", "VScrollBar", box(PINK, 99, NAVY, 2, 4))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(PINK.lightened(0.15), 99, NAVY, 2, 4))
	t.set_stylebox("grabber_pressed", "VScrollBar", box(PINK_DARK, 99, NAVY, 2, 4))
	return t


## Rounded box with an optional outline and a solid navy lip underneath.
static func box(color: Color, radius := 14, border := Color(0, 0, 0, 0), border_w := 3, pad := 10, lip := 0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(border_w)
	if lip > 0:
		sb.shadow_color = NAVY
		sb.shadow_size = 1
		sb.shadow_offset = Vector2(0, lip)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.6
	sb.content_margin_bottom = pad * 0.6
	sb.anti_aliasing = true
	return sb


## The glossy bubble button look, per state.
static func button_box(color: Color, state := "normal") -> StyleBoxFlat:
	var c := color
	var lip := LIP
	match state:
		"hover":
			c = color.lightened(0.12)
		"pressed":
			c = color.darkened(0.1)
			lip = 2
		"disabled":
			c = LOCKED
	var sb := box(c, 18, NAVY, OUTLINE, 12, lip)
	if state == "pressed":
		sb.content_margin_top += 3
		sb.expand_margin_top = -2
	return sb


static func label(text: String, size := 18, color := INK, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", NAVY if color.get_luminance() > 0.45 else Color.WHITE)
	return l


## White text with a fat navy outline, for reading over the 3D scene.
static func hud_label(text: String, size := 18, color := Color.WHITE) -> Label:
	return label(text, size, color, maxi(6, int(size / 3.0)))


static func button(text: String, color := PINK, size := 18, min_size := Vector2(0, 46)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", size)
	b.focus_mode = Control.FOCUS_NONE
	if color != PINK:
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, button_box(color, state))
	add_shine(b)
	return b


## Recolours an existing button (keeps its shine).
static func tint_button(b: Button, color: Color) -> void:
	for state in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(state, button_box(color, state))


## The glossy highlight across the top half of a bubble button or counter.
static func add_shine(c: Control, alpha := 0.32) -> Panel:
	var shine := Panel.new()
	shine.name = "Shine"
	shine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shine.anchor_left = 0.0
	shine.anchor_right = 1.0
	shine.anchor_top = 0.0
	shine.anchor_bottom = 0.42
	shine.offset_left = 9
	shine.offset_right = -9
	shine.offset_top = 5
	shine.offset_bottom = 0
	shine.add_theme_stylebox_override("panel", box(Color(1, 1, 1, alpha), 12, Color(0, 0, 0, 0), 0, 0))
	c.add_child(shine)
	return shine


## Pill-shaped progress bar with a navy outline.
static func bar(fill: Color, height := 16.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.show_percentage = false
	p.custom_minimum_size = Vector2(0, height)
	p.add_theme_stylebox_override("fill", box(fill, 99, NAVY, OUTLINE, 0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func panel(color := PANEL, border := NAVY, radius := 22, lip := LIP) -> PanelContainer:
	var p := PanelContainer.new()
	if color != PANEL or border != NAVY or radius != 22 or lip != LIP:
		p.add_theme_stylebox_override("panel", box(color, radius, border, OUTLINE, 14, lip))
	return p


## A rounded "bubble" counter: icon + big number (+ optional small line).
## Returns {root, value, sub}.
static func counter(icon_kind: String, min_width := 120.0) -> Dictionary:
	var p := PanelContainer.new()
	var sb := box(Color(1, 1, 1, 0.92), 99, NAVY, OUTLINE, 10, 4)
	sb.content_margin_left = 6
	sb.content_margin_right = 16
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", sb)
	p.custom_minimum_size = Vector2(min_width, 0)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := hbox(6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(row)
	var icon := Icon.make(icon_kind, 34)
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(col)
	var value := label("0", 22, INK)
	col.add_child(value)
	var sub := label("", 13, MUTED)
	sub.visible = false
	col.add_child(sub)
	add_shine(p, 0.4)
	return {"root": p, "value": value, "sub": sub, "icon": icon}


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


## Floating number above something that got hit.
static func damage_number(parent: Node, at: Vector3, amount: float, color: Color, big := false) -> void:
	var l := Label3D.new()
	l.text = str(int(round(amount)))
	l.font = font()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.fixed_size = false
	l.font_size = 64 if big else 48
	l.outline_size = 16
	l.pixel_size = 0.005
	l.modulate = color
	l.outline_modulate = NAVY
	l.render_priority = 6
	l.outline_render_priority = 5
	parent.add_child(l)
	l.global_position = at + Vector3(randf_range(-0.3, 0.3), randf_range(0.0, 0.3), 0.4)
	l.scale = Vector3.ONE * 0.4
	var tw := l.create_tween()
	tw.tween_property(l, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "position:y", l.position.y + 0.55, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.3).set_delay(0.3)
	tw.parallel().tween_property(l, "outline_modulate:a", 0.0, 0.3).set_delay(0.3)
	tw.tween_callback(l.queue_free)
