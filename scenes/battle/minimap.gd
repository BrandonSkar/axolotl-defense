class_name Minimap
extends Control
## The whole battlefield from above: reef outcrops, your base (left), the enemy
## base (right), your army (green dots), enemies (red dots, bosses bigger), you
## (the pink star) and a soft cone showing which way the camera looks.

const NAVY := Color("23264f")
const SIZE := Vector2(196, 106)
const PAD := 8.0

var battle: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


## Battlefield (x, z) -> pixels.
func _to_px(x: float, z: float) -> Vector2:
	var lo := Arena.MIN - Vector2(1.5, 1.5)
	var span := Arena.size() + Vector2(3.0, 3.0)
	var inner := size - Vector2(PAD, PAD) * 2.0
	return Vector2(PAD, PAD) + Vector2((x - lo.x) / span.x * inner.x, (z - lo.y) / span.y * inner.y)


func _scale() -> float:
	return (size.x - PAD * 2.0) / (Arena.size().x + 3.0)


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0.14, 0.2, 0.38, 0.6), 18, NAVY, 3, 0), r)
	if battle == null:
		return
	var k := _scale()
	for o in Arena.OBSTACLES:
		draw_circle(_to_px(o[0].x, o[0].y), float(o[1]) * k, Color(0.75, 0.72, 0.9, 0.55))
	if battle.camera and battle.commander:
		# The camera's view: a soft cone out of the commander.
		var at := _to_px(battle.commander.position.x, battle.commander.position.z)
		var yaw: float = battle.camera.yaw
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var cone := PackedVector2Array([at, at + fwd.rotated(-0.5) * 46.0, at + fwd.rotated(0.5) * 46.0])
		draw_colored_polygon(cone, Color(1, 1, 1, 0.13))
	_base_icon(battle.player_base, HpBar.ALLY)
	_base_icon(battle.enemy_base, HpBar.ENEMY)
	for e in battle.enemies:
		if e.is_alive():
			var boss: bool = e.kind == "boss"
			var p := _to_px(e.position.x, e.position.z)
			draw_circle(p, 5.5 if boss else 3.2, NAVY)
			draw_circle(p, 4.0 if boss else 2.2, HpBar.ENEMY)
	for u in battle.allies:
		if u.is_alive():
			var p := _to_px(u.position.x, u.position.z)
			draw_circle(p, 3.2, NAVY)
			draw_circle(p, 2.2, HpBar.ALLY)
	if battle.commander:
		var p := _to_px(battle.commander.position.x, battle.commander.position.z)
		var star := PackedVector2Array()
		for i in 10:
			var a := -PI * 0.5 + TAU * i / 10.0
			star.append(p + Vector2(cos(a), sin(a)) * (7.0 if i % 2 == 0 else 3.2))
		draw_colored_polygon(star, Color("ff9fc6"))
		star.append(star[0])
		draw_polyline(star, NAVY, 1.5, true)


func _base_icon(base: Node3D, col: Color) -> void:
	var p := _to_px(base.position.x, base.position.z)
	draw_circle(p, 8.0, NAVY)
	draw_circle(p, 6.2, col if base.is_alive() else Color("9a92b0"))
	draw_circle(p + Vector2(-2.0, -2.2), 2.0, Color(1, 1, 1, 0.6))
