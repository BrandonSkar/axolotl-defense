extends Area3D
## A bubble shot. Damages anything with a take_damage(amount) method, then pops.

var direction := Vector3.BACK
var speed := 14.0
var damage := 1.0
var lifetime := 1.0

@onready var model: Node3D = $Model

var _age := 0.0


func _ready() -> void:
	body_entered.connect(_on_hit)
	area_entered.connect(_on_hit)


func _physics_process(delta: float) -> void:
	_age += delta
	global_position += direction * speed * delta
	# Jelly wobble so it reads as a bubble, not a bullet.
	var w := sin(_age * 30.0) * 0.12
	model.scale = Vector3(1.0 + w, 1.0 - w, 1.0 + w)
	if _age >= lifetime:
		_pop()


func _on_hit(other: Node3D) -> void:
	# Hitboxes are often children of the thing that takes damage, so look upward.
	var target: Node = other
	while target and not target.has_method("take_damage"):
		target = target.get_parent()
	# Only hurt enemies (never your own castle or army).
	if target and target.is_in_group("enemies"):
		target.take_damage(damage)
	_pop()


func _pop() -> void:
	if is_queued_for_deletion():
		return
	BurstEffect.spawn(get_parent(), global_position, 0.25, BurstEffect.BUBBLE_COLORS, 0.25)
	queue_free()
