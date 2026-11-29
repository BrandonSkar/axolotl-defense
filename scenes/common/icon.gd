class_name Icon
extends Control
## Little hand-drawn HUD icons with chunky navy outlines, to match the bubble UI:
## worm (wiggles), coin, gem, shell, pearl, egg, axo (Evolve), heart, crab, lock, and the sidebar
## icons: paw (Pets), scroll (Quests), up (Upgrades), bag (Shop), ticket (Codes), fist (slaps).

const NAVY := Color("23264f")

var kind := "worm"
var tint := Color(0, 0, 0, 0)
var _t := 0.0


static func make(p_kind: String, px := 32.0, p_tint := Color(0, 0, 0, 0)) -> Icon:
	var i := Icon.new()
	i.kind = p_kind
	i.tint = p_tint
	i.custom_minimum_size = Vector2(px, px)
	i.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return i


func _ready() -> void:
	_t = randf() * 5.0


func _process(delta: float) -> void:
	if kind == "worm" or kind == "axo":
		_t += delta
		queue_redraw()


func _draw() -> void:
	var s := minf(size.x, size.y)
	var c := size * 0.5
	match kind:
		"worm":
			_worm(c, s)
		"shell":
			_shell(c, s)
		"pearl":
			_pearl(c, s)
		"egg":
			_egg(c, s)
		"axo":
			_axo(c, s)
		"heart":
			_heart(c, s, tint if tint.a > 0.0 else Color("ff7aa6"))
		"crab":
			_crab(c, s)
		"lock":
			_lock(c, s)
		"coin":
			_coin(c, s)
		"gem":
			_gem(c, s)
		"paw":
			_paw(c, s)
		"scroll":
			_scroll(c, s)
		"up":
			_up(c, s)
		"bag":
			_bag(c, s)
		"ticket":
			_ticket(c, s)
		"fist":
			_fist(c, s)


func _outlined(points: PackedVector2Array, fill: Color, width := 2.5) -> void:
	draw_colored_polygon(points, fill)
	var closed := points.duplicate()
	closed.append(points[0])
	draw_polyline(closed, NAVY, width, true)


func _ellipse(center: Vector2, radius: Vector2, steps := 28) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in steps:
		var a := TAU * i / steps
		pts.append(center + Vector2(cos(a) * radius.x, sin(a) * radius.y))
	return pts


## A pink bloodworm that wiggles: a chain of circles along a moving sine wave.
func _worm(c: Vector2, s: float) -> void:
	var pts: Array[Vector2] = []
	var n := 14
	for i in n:
		var f := float(i) / (n - 1)
		var x := lerpf(-0.4, 0.4, f) * s
		var y := sin(f * 7.0 - _t * 7.0) * s * 0.12 * (0.5 + f * 0.5)
		pts.append(c + Vector2(x, y))
	var r := s * 0.12
	for p in pts:
		draw_circle(p, r + 2.0, NAVY)
	for i in pts.size():
		var col := Color("ff7aa6") if i % 3 != 0 else Color("ff5f93")
		draw_circle(pts[i], r, col)
	var head := pts[pts.size() - 1]
	draw_circle(head + Vector2(-r * 0.3, -r * 0.45), r * 0.35, Color(1, 1, 1, 0.75))
	draw_circle(head + Vector2(r * 0.25, -r * 0.1), r * 0.22, NAVY)


func _shell(c: Vector2, s: float) -> void:
	var base := c + Vector2(0, s * 0.3)
	var pts := PackedVector2Array()
	var steps := 40
	for i in steps + 1:
		var f := float(i) / steps
		var a := lerpf(PI * 1.08, PI * 1.92, f)
		var r := s * (0.4 + 0.035 * absf(sin(f * PI * 6.0)))
		pts.append(base + Vector2(cos(a), sin(a)) * r)
	pts.append(base + Vector2(s * 0.1, s * 0.05))
	pts.append(base + Vector2(-s * 0.1, s * 0.05))
	_outlined(pts, tint if tint.a > 0.0 else Color("ffcfa0"))
	for k in 5:
		var a := lerpf(PI * 1.18, PI * 1.82, k / 4.0)
		draw_line(base, base + Vector2(cos(a), sin(a)) * s * 0.36, Color(NAVY, 0.55), 1.8, true)
	draw_circle(c + Vector2(-s * 0.12, -s * 0.08), s * 0.06, Color(1, 1, 1, 0.7))


func _pearl(c: Vector2, s: float) -> void:
	var r := s * 0.36
	draw_circle(c, r + 2.5, NAVY)
	draw_circle(c, r, Color("f1e8ff"))
	draw_circle(c + Vector2(r * 0.12, r * 0.15), r * 0.8, Color("e4d4ff"))
	draw_circle(c + Vector2(-r * 0.05, -r * 0.05), r * 0.72, Color("f6f0ff"))
	draw_circle(c + Vector2(-r * 0.35, -r * 0.38), r * 0.24, Color.WHITE)


func _egg(c: Vector2, s: float) -> void:
	var pts := PackedVector2Array()
	for i in 32:
		var a := TAU * i / 32.0
		var y := sin(a)
		var rx := s * (0.3 if y > 0.0 else 0.26)
		pts.append(c + Vector2(cos(a) * rx, y * s * 0.4 + s * 0.02))
	var shell := tint if tint.a > 0.0 else Color("fff1d6")
	_outlined(pts, shell)
	for p: Vector2 in [Vector2(-0.1, -0.12), Vector2(0.11, 0.02), Vector2(-0.06, 0.18), Vector2(0.08, -0.25)]:
		draw_circle(c + p * s, s * 0.05, shell.darkened(0.25))
	draw_circle(c + Vector2(-s * 0.1, -s * 0.2), s * 0.05, Color(1, 1, 1, 0.7))


## A little pink axolotl face with waving gills (the Metamorphosis icon).
func _axo(c: Vector2, s: float) -> void:
	var head := c + Vector2(0, s * 0.06)
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var a := -0.7 + k * 0.55 + sin(_t * 3.0 + k) * 0.08
			var from := head + Vector2(side * s * 0.26, -s * 0.06 + k * s * 0.08)
			var to := from + Vector2(side * cos(a), sin(a) - 0.3).normalized() * s * 0.2
			draw_line(from, to, NAVY, s * 0.11 + 2.0, true)
			draw_line(from, to, Color("ff5f93"), s * 0.11, true)
	var face := _ellipse(head, Vector2(s * 0.32, s * 0.24))
	_outlined(face, Color("ffc0d4"))
	draw_circle(head + Vector2(-s * 0.13, -s * 0.02), s * 0.045, NAVY)
	draw_circle(head + Vector2(s * 0.13, -s * 0.02), s * 0.045, NAVY)
	draw_arc(head + Vector2(0, s * 0.02), s * 0.07, 0.3, PI - 0.3, 10, NAVY, 2.0, true)
	draw_circle(head + Vector2(-s * 0.2, s * 0.06), s * 0.04, Color("ff8fb4"))
	draw_circle(head + Vector2(s * 0.2, s * 0.06), s * 0.04, Color("ff8fb4"))


func _heart(c: Vector2, s: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var t := TAU * i / 40.0
		var x := 16.0 * pow(sin(t), 3.0)
		var y := 13.0 * cos(t) - 5.0 * cos(2.0 * t) - 2.0 * cos(3.0 * t) - cos(4.0 * t)
		pts.append(c + Vector2(x, -y) * s * 0.024)
	_outlined(pts, col)
	draw_circle(c + Vector2(-s * 0.16, -s * 0.12), s * 0.06, Color(1, 1, 1, 0.7))


func _crab(c: Vector2, s: float) -> void:
	var col := tint if tint.a > 0.0 else Color("ff7a6e")
	for side: float in [-1.0, 1.0]:
		var claw := c + Vector2(side * s * 0.3, -s * 0.12)
		draw_circle(claw, s * 0.13 + 2.0, NAVY)
		draw_circle(claw, s * 0.13, col)
		draw_line(claw + Vector2(0, -s * 0.02), claw + Vector2(side * -s * 0.02, -s * 0.15), NAVY, 2.5, true)
	_outlined(_ellipse(c + Vector2(0, s * 0.08), Vector2(s * 0.3, s * 0.2)), col)
	draw_circle(c + Vector2(-s * 0.09, s * 0.03), s * 0.04, NAVY)
	draw_circle(c + Vector2(s * 0.09, s * 0.03), s * 0.04, NAVY)


func _lock(c: Vector2, s: float) -> void:
	draw_arc(c + Vector2(0, -s * 0.06), s * 0.17, PI, TAU, 16, NAVY, s * 0.1 + 2.0, true)
	draw_arc(c + Vector2(0, -s * 0.06), s * 0.17, PI, TAU, 16, Color("c4c1d6"), s * 0.1, true)
	var body := PackedVector2Array([c + Vector2(-s * 0.26, -s * 0.06), c + Vector2(s * 0.26, -s * 0.06),
		c + Vector2(s * 0.26, s * 0.32), c + Vector2(-s * 0.26, s * 0.32)])
	_outlined(body, Color("ffe09a"))
	draw_circle(c + Vector2(0, s * 0.1), s * 0.05, NAVY)


## A chunky gold coin with an embossed axolotl-gill ring.
func _coin(c: Vector2, s: float) -> void:
	var r := s * 0.38
	draw_circle(c, r + 2.5, NAVY)
	draw_circle(c, r, Color("f2b440"))
	draw_circle(c + Vector2(0, -r * 0.08), r * 0.86, Color("ffd65c"))
	draw_arc(c, r * 0.6, 0.0, TAU, 24, Color("e09a2a"), maxf(s * 0.05, 1.5), true)
	draw_circle(c, r * 0.22, Color("e09a2a"))
	draw_circle(c + Vector2(-r * 0.4, -r * 0.45), r * 0.18, Color(1, 1, 1, 0.75))


## A faceted pink gem.
func _gem(c: Vector2, s: float) -> void:
	var top := c + Vector2(0, -s * 0.26)
	var pts := PackedVector2Array([
		c + Vector2(-s * 0.22, -s * 0.26), c + Vector2(s * 0.22, -s * 0.26), c + Vector2(s * 0.38, -s * 0.06),
		c + Vector2(0, s * 0.38), c + Vector2(-s * 0.38, -s * 0.06)])
	_outlined(pts, Color("ff6fb0"))
	var facet := PackedVector2Array([c + Vector2(-s * 0.38, -s * 0.06), c + Vector2(s * 0.38, -s * 0.06), c + Vector2(0, s * 0.38)])
	draw_colored_polygon(facet, Color("e8479a"))
	draw_colored_polygon(PackedVector2Array([top + Vector2(-s * 0.22, 0), top + Vector2(-s * 0.05, 0), c + Vector2(-s * 0.15, -s * 0.06)]), Color("ffb0d8"))
	draw_line(c + Vector2(-s * 0.38, -s * 0.06), c + Vector2(s * 0.38, -s * 0.06), Color(NAVY, 0.6), 1.5, true)
	draw_circle(c + Vector2(-s * 0.12, -s * 0.16), s * 0.05, Color(1, 1, 1, 0.8))


## A paw print (Pets).
func _paw(c: Vector2, s: float) -> void:
	var col := tint if tint.a > 0.0 else Color("ffb3cf")
	_outlined(_ellipse(c + Vector2(0, s * 0.12), Vector2(s * 0.22, s * 0.18)), col)
	for p: Vector2 in [Vector2(-0.27, -0.08), Vector2(-0.1, -0.25), Vector2(0.1, -0.25), Vector2(0.27, -0.08)]:
		_outlined(_ellipse(c + p * s, Vector2(s * 0.09, s * 0.11), 16), col)


## A rolled-up quest scroll.
func _scroll(c: Vector2, s: float) -> void:
	var body := PackedVector2Array([c + Vector2(-s * 0.26, -s * 0.3), c + Vector2(s * 0.26, -s * 0.3),
		c + Vector2(s * 0.26, s * 0.3), c + Vector2(-s * 0.26, s * 0.3)])
	_outlined(body, Color("fff1d6"))
	for k in 3:
		var y := -s * 0.12 + k * s * 0.12
		draw_line(c + Vector2(-s * 0.15, y), c + Vector2(s * 0.15, y), Color(NAVY, 0.55), 2.0, true)
	for y: float in [-0.32, 0.32]:
		_outlined(_ellipse(c + Vector2(0, y * s), Vector2(s * 0.34, s * 0.08), 18), Color("e0b07a"))


## A green "level up" arrow in a bubble.
func _up(c: Vector2, s: float) -> void:
	draw_circle(c, s * 0.4 + 2.5, NAVY)
	draw_circle(c, s * 0.4, Color("9cefc4"))
	var arrow := PackedVector2Array([c + Vector2(0, -s * 0.28), c + Vector2(s * 0.24, -s * 0.02), c + Vector2(s * 0.1, -s * 0.02),
		c + Vector2(s * 0.1, s * 0.26), c + Vector2(-s * 0.1, s * 0.26), c + Vector2(-s * 0.1, -s * 0.02), c + Vector2(-s * 0.24, -s * 0.02)])
	_outlined(arrow, Color("33c483"), 2.0)
	draw_circle(c + Vector2(-s * 0.2, -s * 0.2), s * 0.06, Color(1, 1, 1, 0.7))


## A little shopping bag (Shop).
func _bag(c: Vector2, s: float) -> void:
	draw_arc(c + Vector2(0, -s * 0.12), s * 0.14, PI, TAU, 14, NAVY, s * 0.07 + 2.0, true)
	draw_arc(c + Vector2(0, -s * 0.12), s * 0.14, PI, TAU, 14, Color("ffe09a"), s * 0.07, true)
	var body := PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.12), c + Vector2(s * 0.3, -s * 0.12),
		c + Vector2(s * 0.34, s * 0.34), c + Vector2(-s * 0.34, s * 0.34)])
	_outlined(body, Color("7fe0e8"))
	_coin(c + Vector2(0, s * 0.12), s * 0.42)


## A ticket with notched sides (Codes).
func _ticket(c: Vector2, s: float) -> void:
	var pts := PackedVector2Array()
	var w := s * 0.4
	var h := s * 0.26
	pts.append(c + Vector2(-w, -h))
	pts.append(c + Vector2(w, -h))
	for k in 7:
		var a := -PI * 0.5 + PI * k / 6.0
		pts.append(c + Vector2(w - cos(a) * s * 0.1, sin(a) * s * 0.1))
	pts.append(c + Vector2(w, h))
	pts.append(c + Vector2(-w, h))
	for k in 7:
		var a := PI * 0.5 - PI * k / 6.0
		pts.append(c + Vector2(-w + cos(a) * s * 0.1, sin(a) * s * 0.1))
	_outlined(pts, Color("c9b3ff"))
	for k in 3:
		draw_circle(c + Vector2(-s * 0.12 + k * s * 0.12, 0), s * 0.04, NAVY)


## A pink slapping hand (Click Damage).
func _fist(c: Vector2, s: float) -> void:
	var col := Color("ffc0d4")
	_outlined(_ellipse(c + Vector2(0, s * 0.06), Vector2(s * 0.28, s * 0.24)), col)
	for k in 4:
		_outlined(_ellipse(c + Vector2(-s * 0.18 + k * s * 0.12, -s * 0.2), Vector2(s * 0.07, s * 0.11), 14), col)
	_outlined(_ellipse(c + Vector2(s * 0.3, s * 0.02), Vector2(s * 0.08, s * 0.12), 14), col)
	for p: Vector2 in [Vector2(-0.42, -0.3), Vector2(0.44, -0.34), Vector2(-0.4, 0.3)]:
		draw_line(c + p * s, c + p * s * 0.8, NAVY, 2.5, true)
