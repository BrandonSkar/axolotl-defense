class_name Axolotl
extends CharacterBody3D
## Player-controlled axolotl: the army commander in battles (and the hero in the
## sandbox). Walks with WASD relative to the camera, aims a gun at the mouse
## and lobs bubble bombs. All animation lives in the AxolotlRig child "Visual".

signal fired(weapon: Weapon)
signal grenade_thrown(grenade: Node3D)
signal weapon_changed(weapon: Weapon)
signal damaged(amount: float)
signal died

@export_group("Control")
@export var player_controlled := true
@export var move_speed := 3.4
@export var acceleration := 26.0
@export var friction := 32.0
@export var gravity := 22.0

@export_group("Combat")
@export var max_health := 10.0
## Weapons the player cycles through with "next_weapon". The first is equipped on spawn.
@export var weapon_loadout: Array[PackedScene] = []
## Let the player cycle to "no weapon" too.
@export var allow_unarmed := true
@export var grenade_scene: PackedScene
@export var grenade_cooldown := 0.8
@export var max_throw_distance := 9.0
## Multiplies every equipped weapon's damage (battles scale this with upgrades).
@export var weapon_damage_scale := 1.0
## Multiplies bomb damage.
@export var grenade_damage_scale := 1.0
## Where bullets and grenades are spawned. Defaults to this node's parent.
@export var projectile_parent: Node

## World-space direction to walk in (y is ignored, length 0..1).
var move_direction := Vector3.ZERO
## Global point being aimed and thrown at (usually on the ground).
var aim_target := Vector3.ZERO
var health := 0.0
var weapon: Weapon
## Size used by battle targeting.
var radius := 0.3

@onready var rig: AxolotlRig = $Visual

var _throw_target := Vector3.ZERO
var _grenade_cd := 0.0
var _loadout_index := 0


func _ready() -> void:
	health = max_health
	aim_target = global_position + Vector3(0.0, 0.0, -3.0)
	rig.released.connect(_on_throw_released)
	if player_controlled:
		ensure_input_actions()
	if not weapon_loadout.is_empty():
		equip_weapon(weapon_loadout[0])


func _physics_process(delta: float) -> void:
	if player_controlled and is_alive():
		_read_player_input()
	elif not is_alive():
		move_direction = Vector3.ZERO
	var dir := Vector3(move_direction.x, 0.0, move_direction.z).limit_length(1.0)
	var flat := Vector3(velocity.x, 0.0, velocity.z)
	var rate := acceleration if dir != Vector3.ZERO else friction
	flat = flat.move_toward(dir * move_speed, rate * delta)
	velocity.x = flat.x
	velocity.z = flat.z
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()


func _process(delta: float) -> void:
	_grenade_cd = maxf(_grenade_cd - delta, 0.0)
	var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
	rig.move_amount = clampf(flat_vel.length() / move_speed, 0.0, 1.0)
	rig.aiming = weapon != null and is_alive()
	rig.aim_target = aim_target
	# Face whatever we're throwing/shooting at, otherwise where we're walking.
	var face := Vector3.ZERO
	if rig.is_throwing():
		face = _throw_target - global_position
	elif weapon:
		face = aim_target - global_position
	elif flat_vel.length() > 0.3:
		face = flat_vel
	face.y = 0.0
	if face.length() > 0.05:
		rig.target_yaw = atan2(face.x, face.z)


# --- Public API ---------------------------------------------------------------

func is_alive() -> bool:
	return health > 0.0


func center() -> Vector3:
	return global_position + Vector3(0, 0.5, 0)


func grenade_ready() -> float:
	return 1.0 - _grenade_cd / maxf(grenade_cooldown, 0.01)


## Pull the trigger once. For automatic weapons call this every frame while held.
func shoot() -> bool:
	if weapon == null or not is_alive():
		return false
	if weapon.fire(aim_target, _projectile_parent()):
		rig.kick(weapon.recoil_strength)
		fired.emit(weapon)
		return true
	return false


## Starts an overhand throw at a global point. Returns false while on cooldown.
func throw_grenade(target: Vector3) -> bool:
	if grenade_scene == null or _grenade_cd > 0.0 or not is_alive():
		return false
	if not rig.throw_toward(target):
		return false
	_throw_target = target
	_grenade_cd = grenade_cooldown
	return true


## Puts a weapon scene (root must be a Weapon) in the right hand. Pass null to go unarmed.
func equip_weapon(scene: PackedScene) -> void:
	weapon = scene.instantiate() as Weapon if scene else null
	if weapon:
		weapon.damage *= weapon_damage_scale
	rig.hold(weapon)
	if weapon:
		rig.happy(0.45)
	weapon_changed.emit(weapon)


func next_weapon() -> void:
	var slots := weapon_loadout.size() + (1 if allow_unarmed else 0)
	if slots <= 1:
		return
	_loadout_index = (_loadout_index + 1) % slots
	equip_weapon(weapon_loadout[_loadout_index] if _loadout_index < weapon_loadout.size() else null)


func take_damage(amount: float) -> void:
	if health <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	rig.hurt()
	damaged.emit(amount)
	if health <= 0.0:
		died.emit()


func heal(amount: float) -> void:
	health = minf(health + amount, max_health)
	rig.happy(0.8)


## Back on your feet with full health (battles respawn the commander at the castle).
func revive(at: Vector3) -> void:
	health = max_health
	global_position = at
	velocity = Vector3.ZERO
	visible = true
	rig.cheer()


func celebrate() -> void:
	rig.cheer()


## Registers default key bindings unless the project already defines them.
static func ensure_input_actions() -> void:
	_add_action(&"move_left", [KEY_A, KEY_LEFT])
	_add_action(&"move_right", [KEY_D, KEY_RIGHT])
	_add_action(&"move_up", [KEY_W, KEY_UP])
	_add_action(&"move_down", [KEY_S, KEY_DOWN])
	_add_action(&"shoot", [], [MOUSE_BUTTON_LEFT])
	_add_action(&"throw_grenade", [KEY_G, KEY_SPACE])
	_add_action(&"next_weapon", [KEY_TAB])
	_add_action(&"celebrate", [KEY_C])


static func _add_action(action: StringName, keys: Array, mouse_buttons: Array = []) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
	for button in mouse_buttons:
		var mb := InputEventMouseButton.new()
		mb.button_index = button
		InputMap.action_add_event(action, mb)


# --- Internals -----------------------------------------------------------------

func _read_player_input() -> void:
	var input := Input.get_vector(&"move_left", &"move_right", &"move_up", &"move_down")
	var cam := get_viewport().get_camera_3d()
	if cam:
		var forward := -cam.global_basis.z
		forward.y = 0.0
		var right := cam.global_basis.x
		right.y = 0.0
		if forward.length() < 0.01:
			forward = Vector3.FORWARD
		move_direction = right.normalized() * input.x - forward.normalized() * input.y
		var mouse := get_viewport().get_mouse_position()
		var hit = Plane(Vector3.UP, global_position.y).intersects_ray(
			cam.project_ray_origin(mouse), cam.project_ray_normal(mouse))
		if hit != null:
			aim_target = hit
	else:
		move_direction = Vector3(input.x, 0.0, input.y)

	# Clicking a HUD button shouldn't also fire the gun.
	var over_ui := get_viewport().gui_get_hovered_control() != null
	if weapon and not over_ui:
		if weapon.automatic and Input.is_action_pressed(&"shoot"):
			shoot()
		elif Input.is_action_just_pressed(&"shoot"):
			shoot()
	if Input.is_action_just_pressed(&"throw_grenade"):
		throw_grenade(aim_target)
	if Input.is_action_just_pressed(&"next_weapon"):
		next_weapon()
	if Input.is_action_just_pressed(&"celebrate"):
		celebrate()


func _projectile_parent() -> Node:
	if projectile_parent:
		return projectile_parent
	return get_parent() if get_parent() else get_tree().current_scene


func _on_throw_released(hand_position: Vector3) -> void:
	var target := _throw_target
	var offset := target - global_position
	offset.y = 0.0
	if offset.length() > max_throw_distance:
		var clamped := global_position + offset.limit_length(max_throw_distance)
		target = Vector3(clamped.x, target.y, clamped.z)
	var grenade := grenade_scene.instantiate()
	grenade.damage *= grenade_damage_scale
	_projectile_parent().add_child(grenade)
	grenade.launch(hand_position, target)
	grenade_thrown.emit(grenade)
