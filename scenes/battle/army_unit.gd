class_name ArmyUnit
extends Node3D
## One fighter on the battlefield: one of your axolotls (team +1) or an enemy
## critter (team -1). Heads for the nearest foe it can see (or the foes' base),
## steering around reef outcrops and its friends and following the hills; fights
## when in range, gets knocked back at HP thresholds, and poofs when defeated.
## Every unit wears a floating health bar with "current / max" over its head
## (green for yours, red for theirs); the commander can slap enemies directly.

enum State { MOVE, FIGHT, KNOCKBACK, STUNNED, DEAD }

const KNOCKBACK_TIME := 0.5
const KNOCKBACK_DISTANCE := 1.3
## How fast units turn to face where they're going (radians per second).
const TURN_RATE := 7.0

var team := 1
var kind := ""
var stats := {}
var hp := 1.0
var max_hp := 1.0
var radius := 0.3
var state := State.MOVE
var battle: Node
## Holds the model; faces the walking direction and squashes and stretches.
var visual: Node3D
var axo: AxolotlRig
var critter: CritterRig
var mount: CritterRig
var vehicle: CritterRig
var muzzles: Array[Node3D] = []
var bar: HpBar
var shield := 0.0
## Rally aura from a Conch Bard (refreshed every frame while in range).
var rally_time := 0.0
var rally_bonus := 0.0
var shots := 0
## Which way the unit faces and walks (flat, unit length).
var heading := Vector3.RIGHT

var _cooldown := 0.0
var _target: Node3D
var _attack_pending := false
var _pending_time := 0.0
var _kb_step := 0.0
var _kb_next := -INF
var _kb_time := 0.0
var _dead_time := 0.0
var _pending_damage := 0.0
var _pending_crit := false
var _damage_cd := 0.0
var _quiet := 99.0            # seconds since last fighting or being hurt
var _regen_fx := 0.0
var _squash := 0.0
var _squash_v := 0.0
var _age := 0.0
var _walk := 0.0
var _support_cd := 1.0
var _fx_cd := 0.0
var _stun := 0.0
var _stun_fx := 0.0
var _slow := 0.0
var _dash := 0.0
var _muzzle_i := 0
var _bar_y := 1.2
var _bubble: MeshInstance3D
var _last_flinch := -9.0
var _ground_y := 0.0
## Each unit crosses the field by its own route: through this point mid-field
## (until it gets there, or a foe shows up), then on to the foes' base.
var _route := Vector2.ZERO
var _routing := true


func setup(p_battle: Node, p_team: int, p_kind: String, p_stats: Dictionary) -> void:
	battle = p_battle
	team = p_team
	kind = p_kind
	stats = p_stats
	max_hp = float(stats.hp)
	hp = max_hp
	var size: float = stats.get("scale", 1.0)
	visual = Node3D.new()
	visual.name = "Visual"
	add_child(visual)
	var goal := Arena.base_position(-team) - position
	goal.y = 0.0
	heading = goal.normalized() if goal.length() > 0.01 else Vector3(team, 0, 0)
	visual.rotation.y = atan2(heading.x, heading.z)
	position = Arena.settle(position, 0.0)
	_ground_y = position.y
	var mid := (Arena.PLAYER_BASE + Arena.ENEMY_BASE) * 0.5
	_route = Vector2(mid.x + randf_range(-6.0, 6.0), randf_range(Arena.MIN.y + 3.0, Arena.MAX.y - 3.0))
	_routing = not stats.get("boss", false)
	if team > 0:
		var parts := Squads.build(kind, visual)
		axo = parts.axo
		mount = parts.mount
		vehicle = parts.vehicle
		muzzles = parts.muzzles
		axo.struck.connect(_on_struck)
		axo.released.connect(_on_released)
		if vehicle:
			vehicle.struck.connect(_on_cart_fire)
		if mount and stats.attack in ["mech", "tank"]:
			mount.struck.connect(_on_mount_fire)
		radius = 0.6 if (mount or vehicle) else 0.3 * size
		_bar_y = float(stats.get("bar_y", 1.12 * size + 0.15))
	else:
		critter = Models.enemy(stats.model, battle.era, stats.get("boss", false))
		critter.scale = Vector3.ONE * size
		visual.add_child(critter)
		critter.struck.connect(_on_struck)
		radius = 0.32 * size
		_bar_y = 1.05 * size + 0.15
	var kb: int = stats.get("knockbacks", 0)
	if kb > 0:
		_kb_step = max_hp / (kb + 1)
		_kb_next = max_hp - _kb_step
	_cooldown = randf_range(0.0, 0.3)
	_squash = -0.5
	var big: bool = stats.get("boss", false) or (team > 0 and stats.get("slot", "") == "heavy")
	var boss: bool = stats.get("boss", false)
	bar = HpBar.make(1.25 if boss else (0.95 if big else 0.8), HpBar.ALLY if team > 0 else HpBar.ENEMY,
		0.36 if boss else (0.3 if big else 0.27))
	bar.position.y = _bar_y
	add_child(bar)
	visual.scale = Vector3.ONE * 0.05


func is_alive() -> bool:
	return state != State.DEAD


## Where projectiles, beams and damage numbers aim.
func center() -> Vector3:
	return global_position + Vector3(0, _bar_y * 0.45, 0)


func forward() -> Vector3:
	return heading


func _process(delta: float) -> void:
	_age += delta
	_flush_numbers(delta)
	_animate_body(delta)
	_update_bar(delta)

	match state:
		State.DEAD:
			_dead_time += delta
			var k := _dead_time / 0.35
			visual.scale = Vector3.ONE * maxf(1.0 - k, 0.01) * (1.0 + sin(minf(k, 1.0) * PI) * 0.5)
			position.y = _ground_y + sin(minf(k, 1.0) * PI) * 0.35
			if k >= 1.0:
				queue_free()
			return
		State.KNOCKBACK:
			_kb_time += delta
			var k := minf(_kb_time / KNOCKBACK_TIME, 1.0)
			var p := Arena.settle(position - heading * KNOCKBACK_DISTANCE * delta / KNOCKBACK_TIME * 2.0 * (1.0 - k), radius)
			_ground_y = p.y
			position = Vector3(p.x, _ground_y + sin(k * PI) * 0.45, p.z)
			if k >= 1.0:
				position.y = _ground_y
				state = State.MOVE
			return

	_stun -= delta
	if _stun > 0.0:
		state = State.STUNNED
		_set_move(0.0)
		_stun_fx -= delta
		if _stun_fx <= 0.0:
			_stun_fx = 0.5
			FX.stun_stars(battle.world, global_position + Vector3(0, _bar_y - 0.1, 0))
		return
	rally_time -= delta
	_slow -= delta
	_cooldown = maxf(_cooldown - delta, 0.0)
	_quiet += delta
	if team > 0:
		_regen(delta)
	if stats.has("support"):
		_support(delta)
	if _attack_pending:
		_pending_time += delta
		if _pending_time > 1.2:
			_attack_pending = false

	_target = battle.find_target(self)
	if _target and battle.gap(self, _target) <= float(stats.range):
		state = State.FIGHT
		_set_move(0.0)
		_turn(_target.global_position - position, delta)
		_nudge(delta)
		_aim(_target.center() if _target.has_method("center") else _target.global_position)
		if _cooldown <= 0.0 and not _attack_pending:
			_start_attack()
		return
	if _attack_pending:
		_set_move(0.0)
		return
	state = State.MOVE
	_advance(delta)


func _advance(delta: float) -> void:
	var speed: float = float(stats.speed) * (0.5 if _slow > 0.0 else 1.0)
	if stats.get("dash", false):
		# Dash in quick bursts, stretching out on each one.
		_dash += delta
		var burst := pow(maxf(sin(_dash * 3.4), 0.0), 3.0)
		speed *= 0.35 + 2.4 * burst
		if burst > 0.6 and randf() < delta * 14.0:
			FX.sprite(battle.world, center() - heading * 0.3, FX.SPARKLE, Color("6ff8ff"), 0.14, -heading * 0.8 + Vector3(0, 0.3, 0), 0.0, 0.3)
	# Head for the target (or the foes' base, by way of this unit's route), around
	# outcrops and through friends.
	var goal: Vector3 = _target.global_position if _target else Arena.base_position(-team)
	if _routing and (_target == null or _target is ArmyBase):
		if (position.x - _route.x) * team > -1.5:
			_routing = false
		else:
			goal = Vector3(_route.x, 0, _route.y)
	elif _target is ArmyUnit:
		_routing = false
	var to := Vector2(goal.x - position.x, goal.z - position.z)
	var dir := to.normalized() if to.length() > 0.01 else Vector2(heading.x, heading.z)
	dir = Arena.avoid(Vector2(position.x, position.z), dir, radius)
	var steer: Vector2 = dir + battle.crowd_push(self)
	if steer.length() > 0.01:
		dir = steer.normalized()
	_turn(Vector3(dir.x, 0, dir.y), delta)
	var p := Arena.settle(position + heading * speed * delta, radius)
	_ground_y = p.y
	position = p
	_set_move(1.0)
	_aim(global_position + heading * 3.0 + Vector3(0, 0.6, 0))


## Turn (smoothly) to face `dir` on the ground.
func _turn(dir: Vector3, delta: float) -> void:
	if Vector2(dir.x, dir.z).length() < 0.001:
		return
	var yaw := rotate_toward(atan2(heading.x, heading.z), atan2(dir.x, dir.z), TURN_RATE * delta)
	heading = Vector3(sin(yaw), 0.0, cos(yaw))
	visual.rotation.y = yaw


## While fighting, shuffle aside a little so friends don't stand inside each other.
func _nudge(delta: float) -> void:
	var push: Vector2 = battle.crowd_push(self)
	if push.length() < 0.01:
		return
	var p := Arena.settle(position + Vector3(push.x, 0, push.y) * delta * 0.9, radius)
	_ground_y = p.y
	position = p


func _aim(at: Vector3) -> void:
	if axo and axo.aiming:
		axo.aim_target = at


func _set_move(amount: float) -> void:
	if mount:
		mount.move_amount = amount
	if vehicle:
		vehicle.move_amount = amount
	if axo:
		axo.move_amount = amount
	if critter:
		critter.move_amount = amount


# --- Attacks -----------------------------------------------------------------------------

func _start_attack() -> void:
	_cooldown = float(stats.interval) * randf_range(0.95, 1.05)
	_attack_pending = true
	_pending_time = 0.0
	_quiet = 0.0
	_squash_v -= 2.5
	match stats.get("attack", "bite"):
		"swing":
			axo.swing()
			if mount:
				mount.attack()
		"spit":
			axo.spit()
		"shoot":
			axo.kick(1.2)
			_attack_pending = false
			battle.fire_projectile(self, _next_muzzle(), _target)
		"beam":
			axo.kick(0.5)
			axo.happy(0.3)
			_attack_pending = false
			_fire_beam(_next_muzzle(), _target)
		"cart":
			vehicle.attack()
			axo.kick(0.6)
		"mech":
			mount.attack()
		"tank":
			mount.attack()
			axo.kick(0.4)
		"throw":
			var aim: Vector3 = _target.center() if _target.has_method("center") else _target.global_position
			axo.throw_toward(aim, false)
		_:
			critter.attack()


func _next_muzzle() -> Vector3:
	if muzzles.is_empty():
		return axo.mouth_position() if axo else center()
	_muzzle_i = (_muzzle_i + 1) % muzzles.size()
	return muzzles[_muzzle_i].global_position


func _fire_beam(from: Vector3, target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	var to: Vector3 = target.center() if target.has_method("center") else target.global_position
	FX.beam(battle.world, from, to, stats.get("beam_color", Color("6fffb0")))
	battle.hit(self, target, float(stats.damage), to)


## A melee hit lands (axolotl swing or critter bite). Squids shoot instead.
func _on_struck() -> void:
	_attack_pending = false
	if not _can_act():
		return
	var target: Node3D = battle.find_target(self)
	if target == null:
		return
	if stats.has("projectile"):
		battle.fire_projectile(self, center() + forward() * 0.3, target)
		return
	if battle.gap(self, target) > float(stats.range) + 0.4:
		return
	var at: Vector3 = global_position.lerp(target.global_position, 0.6) + Vector3(0, 0.5, 0)
	if stats.get("area", false):
		battle.hit_area(self, global_position + heading * (radius + float(stats.range) * 0.5), float(stats.range) * 0.5 + 0.8, float(stats.damage), at)
	else:
		battle.hit(self, target, float(stats.damage), at)
	if stats.has("stun") and randf() < float(stats.get("stun_chance", 1.0)) and target.has_method("apply_stun"):
		target.apply_stun(float(stats.stun))
		FX.sparkles(battle.world, at, Color("6ff8ff"), 4, 0.4)


## A spit bubble leaves the mouth.
func _on_released(from: Vector3) -> void:
	_attack_pending = false
	if not _can_act():
		return
	var target: Node3D = battle.find_target(self)
	if target:
		battle.fire_projectile(self, from, target)


## The clam cart lid snaps open: fire a pufferfish.
func _on_cart_fire() -> void:
	_attack_pending = false
	if not _can_act():
		return
	var target: Node3D = battle.find_target(self)
	if target:
		battle.fire_projectile(self, _next_muzzle(), target)


## The mount fires: the mech's twin hydro-lasers, or the mini tank's turret.
func _on_mount_fire() -> void:
	_attack_pending = false
	if not _can_act():
		return
	var target: Node3D = battle.find_target(self)
	if target == null:
		return
	if stats.attack == "tank":
		var muzzle := _next_muzzle()
		battle.fire_projectile(self, muzzle, target)
		FX.splash(battle.world, muzzle, 0.9)
		battle.camera.shake(0.05)
		return
	for m in muzzles:
		_fire_beam(m.global_position, target)
	battle.camera.shake(0.06)


func _can_act() -> bool:
	return state != State.DEAD and state != State.KNOCKBACK and state != State.STUNNED


# --- Support specials ----------------------------------------------------------------------

func _support(delta: float) -> void:
	var sup: Dictionary = stats.support
	_fx_cd -= delta
	if sup.type == "rally":
		for a in battle.allies_near(global_position, float(sup.radius)):
			a.rally_time = 0.3
			a.rally_bonus = float(sup.bonus)
		if _fx_cd <= 0.0:
			_fx_cd = 0.55
			FX.notes(battle.world, global_position + Vector3(0, _bar_y * 0.8, 0))
		return
	_support_cd -= delta
	if _support_cd > 0.0:
		return
	match sup.type:
		"heal":
			var hurt: Array = battle.allies_near(global_position, float(sup.radius)).filter(func(a): return a.hp < a.max_hp)
			if hurt.is_empty():
				_support_cd = 0.4
				return
			for a in hurt:
				a.heal(float(sup.amount))
			axo.happy(0.6)
			axo.cheer()
			_support_cd = float(sup.every)
		"shield":
			var bare: Array = battle.allies_near(global_position, float(sup.radius)).filter(func(a): return a.shield <= 0.0)
			if bare.is_empty():
				_support_cd = 0.5
				return
			bare.sort_custom(func(a, b): return a.position.distance_squared_to(position) < b.position.distance_squared_to(position))
			for i in mini(int(sup.targets), bare.size()):
				bare[i].add_shield(float(sup.amount))
			axo.kick(0.6)
			FX.sparkles(battle.world, center(), Color("bff6ff"), 6, 0.5)
			_support_cd = float(sup.every)
		"pulse":
			var foes: Array = battle.foes_near(team, global_position, float(sup.radius))
			if foes.is_empty():
				_support_cd = 0.4
				return
			for f in foes:
				battle.hit(self, f, float(sup.damage), f.center(), false)
				f.apply_stun(float(sup.stun))
			axo.cheer()
			BurstEffect.spawn(battle.world, global_position + Vector3(0, 0.3, 0), float(sup.radius) * 0.55,
				[Color("f4e8ff"), Color("c39bff"), Color("ff9ef0")] as Array[Color], 0.5)
			battle.camera.shake(0.12)
			_support_cd = float(sup.every)


# --- Health ------------------------------------------------------------------------------------

func take_damage(amount: float, crit := false) -> void:
	if state == State.DEAD:
		return
	_quiet = 0.0
	if shield > 0.0:
		var absorbed := minf(shield, amount)
		shield -= absorbed
		amount -= absorbed
		if shield <= 0.0:
			_pop_bubble()
		if amount <= 0.0:
			return
	hp -= amount
	_pending_damage += amount
	_pending_crit = _pending_crit or crit
	_squash_v += 5.0 if crit else 3.0
	# Flinch + flash at most every so often, so units under constant fire
	# blink instead of staying white.
	if _age - _last_flinch > 0.3 or crit:
		_last_flinch = _age
		if axo:
			axo.hurt()
		if critter:
			critter.hurt()
		if mount:
			mount.hurt()
		if vehicle:
			vehicle.hurt()
	if hp <= 0.0:
		_die()
	elif hp <= _kb_next:
		_kb_next -= _kb_step
		state = State.KNOCKBACK
		_kb_time = 0.0
		_attack_pending = false
		_set_move(0.0)


func heal(amount: float) -> void:
	if state == State.DEAD or hp >= max_hp:
		return
	hp = minf(hp + amount, max_hp)
	FX.hearts(battle.world, global_position + Vector3(0, _bar_y * 0.75, 0), 2)
	_squash_v -= 2.0


func apply_stun(seconds: float) -> void:
	if state == State.DEAD:
		return
	_stun = maxf(_stun, seconds)
	_attack_pending = false


func apply_slow(seconds: float) -> void:
	_slow = maxf(_slow, seconds)


func add_shield(amount: float) -> void:
	if state == State.DEAD:
		return
	shield = maxf(shield, amount)
	if _bubble == null:
		_bubble = MeshInstance3D.new()
		_bubble.mesh = Models.bubble_mesh(0.5)
		_bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_bubble)
	_bubble.visible = true
	_bubble.position.y = _bar_y * 0.45
	_bubble.scale = Vector3.ONE * 0.2
	_bubble.create_tween().tween_property(_bubble, "scale", Vector3.ONE * (_bar_y * 1.05), 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _pop_bubble() -> void:
	shield = 0.0
	if _bubble:
		_bubble.visible = false
		FX.splash(battle.world, global_position + Vector3(0, _bar_y * 0.45, 0), 1.2)


## Regeneration upgrade: heal slowly after a few quiet seconds, with a mint shimmer.
func _regen(delta: float) -> void:
	var rate: float = battle.regen_rate
	var regenerating := rate > 0.0 and hp < max_hp and _quiet >= GameData.REGEN_DELAY
	if regenerating:
		hp = minf(hp + max_hp * rate * delta, max_hp)
		_regen_fx -= delta
		if _regen_fx <= 0.0:
			_regen_fx = 0.28
			FX.regen_puff(battle.world, global_position + Vector3(0, _bar_y * 0.6, 0))
	bar.shimmer = move_toward(bar.shimmer, 1.0 if regenerating else 0.0, delta * 4.0)


func _update_bar(_delta: float) -> void:
	if bar == null:
		return
	bar.set_health(hp, max_hp)
	bar.shield = clampf(shield / max_hp, 0.0, 1.0)
	if state == State.DEAD:
		bar.opacity = 0.0
	if _bubble and _bubble.visible:
		_bubble.position.y = _bar_y * 0.45 + sin(_age * 3.0) * 0.03


## Wobbly squash-and-stretch: a pop-in on spawn, a bounce on every step, a
## squish on every hit and a spring that wobbles it all back into shape.
func _animate_body(delta: float) -> void:
	_squash_v += (-170.0 * _squash - 9.0 * _squash_v) * delta
	_squash += _squash_v * delta
	var step := 0.0
	var roll := 0.0
	if state == State.MOVE:
		_walk += delta * TAU * clampf(float(stats.speed) * 1.3, 1.2, 3.0)
		step = absf(sin(_walk)) * 0.09 - 0.045
		roll = sin(_walk) * 0.06
	if state == State.DEAD:
		return
	var s := clampf(_squash + step, -0.5, 0.5)
	var t := clampf(_age / 0.3, 0.0, 1.0)
	var pop := 1.0 + 2.70158 * pow(t - 1.0, 3.0) + 1.70158 * pow(t - 1.0, 2.0)
	visual.scale = Vector3(1.0 + s * 0.5, 1.0 - s, 1.0 + s * 0.5) * maxf(pop, 0.05)
	visual.rotation.z = lerpf(visual.rotation.z, roll, 1.0 - exp(-12.0 * delta))


func _flush_numbers(delta: float) -> void:
	_damage_cd -= delta
	if _pending_damage > 0.0 and _damage_cd <= 0.0:
		battle.show_damage(center() + Vector3(0, _bar_y * 0.6, 0), _pending_damage, team, _pending_crit)
		_pending_damage = 0.0
		_pending_crit = false
		_damage_cd = 0.25


func _die() -> void:
	state = State.DEAD
	_dead_time = 0.0
	_squash = 0.0
	if _bubble:
		_bubble.visible = false
	var size: float = stats.get("scale", 1.0)
	BurstEffect.spawn(battle.world, center(), 0.55 * size, BurstEffect.BUBBLE_COLORS if team > 0 else BurstEffect.BOOM_COLORS, 0.4)
	FX.splash(battle.world, center(), 1.4 * size)
	battle.on_unit_defeated(self)
