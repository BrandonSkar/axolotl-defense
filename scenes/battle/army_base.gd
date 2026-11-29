class_name ArmyBase
extends Node3D
## A team's home base at one end of the battlefield: your cave / castle / tank,
## or the enemy fortress / submarine / trench. Shakes and flashes when hit,
## wears a big pill health bar, and sinks and tilts when it falls.

var team := 1
var hp := 1000.0
var max_hp := 1000.0
var radius := 1.6
var battle: Node
var model: Node3D
var bar: HpBar

var _shake := 0.0
var _flash := 0.0
var _time := 0.0
var _model_rest := Vector3.ZERO
var _pending_damage := 0.0
var _pending_crit := false
var _damage_cd := 0.0
var _meshes: Array[GeometryInstance3D] = []
var _prop: Node3D
var _last_flash := -9.0


func setup(p_battle: Node, p_team: int, p_hp: float, p_model: Node3D, p_radius: float) -> void:
	battle = p_battle
	team = p_team
	max_hp = p_hp
	hp = p_hp
	radius = p_radius
	model = p_model
	add_child(model)
	_model_rest = model.position
	_prop = model.get_node_or_null("Prop")
	_collect(model)
	bar = HpBar.make(2.4, HpBar.ALLY if team > 0 else HpBar.ENEMY, 0.32)
	bar.position.y = 4.1
	add_child(bar)


func _collect(node: Node) -> void:
	for child in node.get_children():
		if child is GeometryInstance3D:
			_meshes.append(child)
		_collect(child)


func is_alive() -> bool:
	return hp > 0.0


func center() -> Vector3:
	return global_position + Vector3(0, 1.2, 0)


func take_damage(amount: float, crit := false) -> void:
	if hp <= 0.0:
		return
	hp = maxf(hp - amount, 0.0)
	_shake = 0.3
	# Blink rather than glow solid white under constant fire.
	if _time - _last_flash > 0.35 or crit:
		_last_flash = _time
		_flash = 0.1
	_pending_damage += amount
	_pending_crit = _pending_crit or crit
	if hp <= 0.0:
		battle.on_base_destroyed(self)


func _process(delta: float) -> void:
	_time += delta
	_damage_cd -= delta
	if _pending_damage > 0.0 and _damage_cd <= 0.0:
		battle.show_damage(center() + Vector3(0, 1.6, 0), _pending_damage, team, _pending_crit)
		_pending_damage = 0.0
		_pending_crit = false
		_damage_cd = 0.3
	_shake = maxf(_shake - delta, 0.0)
	_flash = maxf(_flash - delta, 0.0)
	model.position = _model_rest + Vector3(sin(_time * 70.0), 0, cos(_time * 53.0)) * 0.06 * (_shake / 0.3)
	if _prop and hp > 0.0:
		_prop.rotation.z += delta * 5.0
	bar.set_health(hp, max_hp)
	if hp <= 0.0:
		bar.opacity = move_toward(bar.opacity, 0.0, delta * 2.0)
		model.position.y = move_toward(model.position.y, -1.6, delta * 1.2)
		model.rotation.z = move_toward(model.rotation.z, 0.25 * team, delta * 0.3)
		if randf() < delta * 10.0:
			var a := randf() * TAU
			FX.splash(battle.world, global_position + Vector3(cos(a) * 1.4, randf_range(0.3, 2.0), sin(a) * 1.4), 1.2)
	for gi in _meshes:
		Toon.set_flash(gi, Color.WHITE, 0.4 if _flash > 0.0 else 0.0)
