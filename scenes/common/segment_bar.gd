class_name SegmentBar
extends Control
## A chunky segmented pill bar (the Metamorphosis progress bar): one bubble per
## stage, filled ones glow, the next one fills partially, all with navy outlines.

const NAVY := Color("23264f")

var segments := 6
## 0..segments (fractions fill the next segment partway).
var value := 0.0
var fill := Color("9cefc4")
var glow := false
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if custom_minimum_size == Vector2.ZERO:
		custom_minimum_size = Vector2(150, 18)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	var gap := 4.0
	var n := maxi(segments, 1)
	var w := (size.x - gap * (n - 1)) / n
	var h := size.y
	for i in n:
		var r := Rect2(Vector2(i * (w + gap), 0), Vector2(w, h))
		var back := StyleBoxFlat.new()
		back.bg_color = Color(0.14, 0.15, 0.31, 0.45)
		back.set_corner_radius_all(int(h * 0.5))
		back.border_color = NAVY
		back.set_border_width_all(2)
		back.anti_aliasing = true
		draw_style_box(back, r)
		var f := clampf(value - i, 0.0, 1.0)
		if f > 0.0:
			var fr := Rect2(r.position + Vector2(2, 2), Vector2(maxf((r.size.x - 4) * f, h - 4), r.size.y - 4))
			var sb := StyleBoxFlat.new()
			var c := fill
			if glow:
				c = fill.lightened(0.15 + 0.15 * sin(_t * 5.0 + i * 0.7))
			sb.bg_color = c
			sb.set_corner_radius_all(int((h - 4) * 0.5))
			sb.anti_aliasing = true
			draw_style_box(sb, fr)
			draw_rect(Rect2(fr.position + Vector2(3, 1), Vector2(maxf(fr.size.x - 6, 0), fr.size.y * 0.32)), Color(1, 1, 1, 0.35))
