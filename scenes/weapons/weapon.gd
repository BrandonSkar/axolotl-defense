class_name Weapon
extends Node3D
## A gun the axolotl can hold. The scene origin is the grip (where the hand goes)
## and the barrel points along +Z. Needs a Marker3D child called "Muzzle" at the
## barrel tip; an optional "Muzzle/Flash" node is shown briefly on each shot.

signal fired

@export var display_name := "Blaster"
@export var bullet_scene: PackedScene
## Seconds between shots.
@export var fire_interval := 0.16
## Hold the trigger to keep firing.
@export var automatic := true
@export var bullet_speed := 14.0
## How far a shot travels before it pops (metres).
@export var bullet_range := 14.0
@export var damage := 1.0
@export var bullets_per_shot := 1
@export var spread_degrees := 4.0
## How hard the axolotl's arm kicks back on each shot.
@export var recoil_strength := 1.0

@onready var muzzle: Marker3D = $Muzzle
@onready var flash: Node3D = get_node_or_null("Muzzle/Flash")

var _cooldown := 0.0
var _flash_time := 0.0


func _ready() -> void:
	if flash:
		flash.visible = false


func _process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if flash and _flash_time > 0.0:
		_flash_time -= delta
		flash.visible = _flash_time > 0.0


func can_fire() -> bool:
	return _cooldown <= 0.0 and bullet_scene != null


## Fires toward a global point. Shots fly level with the muzzle (top-down style),
## so a point on the ground works fine as a target. Returns true if it fired.
func fire(target: Vector3, projectile_parent: Node) -> bool:
	if not can_fire():
		return false
	_cooldown = fire_interval

	var origin := muzzle.global_position
	var barrel := muzzle.global_basis.z
	barrel.y = 0.0
	if barrel.length() < 0.01:
		barrel = Vector3.BACK
	barrel = barrel.normalized()
	var dir := target - origin
	dir.y = 0.0
	# Target right on top of (or behind) the muzzle: shoot where the barrel points.
	if dir.length() < 0.4 or dir.normalized().dot(barrel) < 0.2:
		dir = barrel
	dir = dir.normalized()

	for i in bullets_per_shot:
		var bullet := bullet_scene.instantiate()
		bullet.direction = dir.rotated(Vector3.UP, deg_to_rad(randf_range(-spread_degrees, spread_degrees)))
		bullet.speed = bullet_speed * randf_range(0.95, 1.05)
		bullet.damage = damage
		bullet.lifetime = bullet_range / bullet_speed
		projectile_parent.add_child(bullet)
		bullet.global_position = origin

	if flash:
		_flash_time = 0.05
		flash.visible = true
		flash.scale = Vector3.ONE * randf_range(0.8, 1.2)
		flash.rotation.z = randf_range(-PI, PI)
	fired.emit()
	return true
