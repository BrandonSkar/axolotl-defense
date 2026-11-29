class_name Commander
extends Node3D
## Your avatar: an axolotl you run around with (WASD / arrow keys / left stick,
## relative to where the camera looks; Space or the pad's A button to jump).
## It walks over hills when given a ground_height. In the lobby it wears a cap; in battle
## it transforms into the commander (bicorne hat) and slaps the enemies you
## click. Equipped pets bob along behind it.

const AXO_MODEL := preload("res://scenes/characters/axolotl_model.tscn")

var speed := 4.6
var acceleration := 30.0
var jump_speed := 6.4
var gravity := 18.0
## Walkable rectangle: x within bounds_x, z within bounds_z.
var bounds_x := Vector2(-12, 12)
var bounds_z := Vector2(-12, 12)
## If above 0, also keep within this distance of the origin (the round lobby plaza).
var max_radius := 0.0
## Round things to slide around: [[Vector3 center, float radius], ...].
var blockers: Array = []
var input_enabled := true
## The camera's yaw (see OrbitCamera): "forward" on the keys walks away from the camera.
var view_yaw := 0.0
## Callable(x, z) -> float: the ground height (flat at 0 when not set).
var ground_height: Callable
var velocity := Vector3.ZERO
var rig: AxolotlRig

var _pets: Array[CritterRig] = []
var _pet_fx := 2.0
var _time := 0.0
var _on_ground := true
var _hat: Node3D


func _ready() -> void:
	rig = AXO_MODEL.instantiate()
	add_child(rig)


## Lobby look (cap) or battle look (commander's bicorne).
func dress(commander: bool) -> void:
	if _hat:
		_hat.queue_free()
	if commander:
		_hat = Models.commander_hat()
		_hat.scale = Vector3.ONE * 1.45
		_hat.position = Vector3(0, -0.01, -0.02)
	else:
		_hat = Models.cap(Color("ff9fc6"))
	rig.wear(_hat)


func face(yaw: float) -> void:
	rig.target_yaw = yaw


## Height of the sand under the avatar.
func ground_y() -> float:
	return float(ground_height.call(position.x, position.z)) if ground_height.is_valid() else 0.0


func is_on_ground() -> bool:
	return _on_ground


func jump() -> void:
	if _on_ground and input_enabled:
		velocity.y = jump_speed
		_on_ground = false
		rig.happy(0.3)


## Slap animation toward a point (the battle deals the damage).
func slap_toward(at: Vector3) -> void:
	var to := at - global_position
	to.y = 0.0
	if to.length() > 0.05:
		rig.target_yaw = atan2(to.x, to.z)
	if rig.is_swinging():
		rig.kick(1.2)
	else:
		rig.swing()
	rig.happy(0.25)


## Spawns the equipped pets next to the avatar (in the avatar's parent).
func spawn_pets(list: Array, size := 1.0) -> void:
	for p in _pets:
		if is_instance_valid(p):
			p.queue_free()
	_pets.clear()
	for i in list.size():
		var pet := Models.pet(list[i].id)
		pet.scale = Vector3.ONE * size * (1.0 + 0.1 * (int(list[i].level) - 1))
		get_parent().add_child(pet)
		pet.global_position = global_position + _pet_offset(i)
		_pets.append(pet)


func pets() -> Array[CritterRig]:
	return _pets


func _unhandled_input(event: InputEvent) -> void:
	if not input_enabled:
		return
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).physical_keycode == KEY_SPACE:
		jump()
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_A:
		jump()


func _process(delta: float) -> void:
	# The avatar ignores the battle speed-up so it always handles the same.
	var dt := delta / maxf(Engine.time_scale, 0.01)
	_time += dt
	var dir := _read_input() if input_enabled else Vector2.ZERO
	var fwd := Vector3(-sin(view_yaw), 0.0, -cos(view_yaw))
	var right := Vector3(cos(view_yaw), 0.0, -sin(view_yaw))
	var want := (right * dir.x - fwd * dir.y) * speed
	velocity.x = move_toward(velocity.x, want.x, acceleration * dt)
	velocity.z = move_toward(velocity.z, want.z, acceleration * dt)
	velocity.y -= gravity * dt
	position += velocity * dt
	position.x = clampf(position.x, bounds_x.x, bounds_x.y)
	position.z = clampf(position.z, bounds_z.x, bounds_z.y)
	if max_radius > 0.0:
		var flat_pos := Vector2(position.x, position.z).limit_length(max_radius)
		position.x = flat_pos.x
		position.z = flat_pos.y
	for b in blockers:
		var c: Vector3 = b[0]
		var r: float = float(b[1]) + 0.3
		var d := Vector2(position.x - c.x, position.z - c.z)
		if d.length() < r:
			var push := (d.normalized() if d.length() > 0.001 else Vector2.DOWN) * r
			position.x = c.x + push.x
			position.z = c.z + push.y
	# Land on the sand (and stick to it walking downhill, unless jumping).
	var floor_y := ground_y()
	if position.y <= floor_y or (velocity.y <= 0.0 and _on_ground and position.y - floor_y < 0.25):
		position.y = floor_y
		velocity.y = 0.0
		_on_ground = true
	else:
		_on_ground = false
	var flat := Vector2(velocity.x, velocity.z)
	rig.move_amount = clampf(flat.length() / speed, 0.0, 1.0) if _on_ground else 0.3
	if flat.length() > 0.4 and not rig.is_swinging():
		rig.target_yaw = atan2(flat.x, flat.y)
	_update_pets(dt)


func _read_input() -> Vector2:
	# Don't walk while typing into a text box (the Codes panel).
	if get_viewport().gui_get_focus_owner() is LineEdit:
		return Vector2.ZERO
	var v := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		v.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		v.x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		v.y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		v.y += 1.0
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.2:
		v += stick
	return v.limit_length(1.0)


## Pets hover in a little V behind the avatar.
func _pet_offset(i: int) -> Vector3:
	var row := int(i / 2.0)
	var side := -1.0 if i % 2 == 0 else 1.0
	var yaw := rig.rotation.y if rig else 0.0
	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	var right := Vector3(fwd.z, 0.0, -fwd.x)
	return -fwd * (0.75 + row * 0.55) + right * side * (0.65 + row * 0.2) \
		+ Vector3(0, 1.0 + sin(_time * 2.0 + i * 1.7) * 0.15 + row * 0.12, 0)


func _update_pets(dt: float) -> void:
	_pet_fx -= dt
	for i in _pets.size():
		var pet := _pets[i]
		if not is_instance_valid(pet):
			continue
		var target := global_position + _pet_offset(i)
		var to := target - pet.global_position
		pet.global_position = pet.global_position.lerp(target, 1.0 - exp(-4.0 * dt))
		pet.move_amount = clampf(to.length(), 0.2, 1.0)
		var flat := Vector2(to.x, to.z)
		pet.target_yaw = atan2(flat.x, flat.y) if flat.length() > 0.3 else rig.rotation.y
		if _pet_fx <= 0.0 and i == randi() % _pets.size():
			FX.sparkles(get_parent(), pet.global_position + Vector3(0, 0.2, 0), Color("ffe066"), 3, 0.3)
	if _pet_fx <= 0.0:
		_pet_fx = randf_range(1.5, 3.0)
