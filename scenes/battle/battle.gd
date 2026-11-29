extends Node3D
## A battle across an open stretch of sea floor (see Arena). Your base (deep
## water) and the enemy base (on the shore) send waves of units at each other
## until one base shatters; the armies spread out, flow around the reefs and
## brawl wherever they meet. You run around as the commander axolotl (WASD,
## Space to jump; the camera turns with right-drag or Q/E) and click enemies to
## slap them. Worms trickle in automatically: spend them on axolotls (cards or
## keys 1-3), or on a faster Worm Farm (F).

const ALLY_HURT := Color("ff9ec8")     # numbers when your axolotls get hit
const ENEMY_HURT := Color("fff2a8")    # numbers when your army hits enemies
const SLAP_HURT := Color("ffffff")     # numbers when you slap
const COMIC_COLORS := [Color("ffe066"), Color("ff9fc6"), Color("7fe0e8"), Color("9cefc4")]
const LOBBY_SCENE := "res://scenes/menu/main_menu.tscn"
## A click picks the enemy closest to the cursor within this many pixels.
const PICK_PIXELS := 70.0
## The camera starts behind your base, looking out across the field toward the enemy.
const START_YAW := -0.85

var era_index := 0
var stage_index := 0
var cfg := {}
var era := {}
var squad: Array = []
var allies: Array[ArmyUnit] = []
var enemies: Array[ArmyUnit] = []
var player_base: ArmyBase
var enemy_base: ArmyBase
var camera: OrbitCamera
var commander: Commander
var worms := 0.0
var worm_level := 1
var cooldowns := {}
## Kept for ArmyUnit's regeneration code (no upgrade grants it any more).
var regen_rate := 0.0
var coins_earned := 0
var gems_earned := 0
var kills := 0
var slaps := 0
var wave := 1
var over := false
var victory := false
var first_clear := false

var _unit_stats := {}
var _spawn_timer := 6.0
var _wave_timer := GameData.WAVE_TIME
var _elapsed := 0.0
var _boss_spawned := false
var _rallied := false
var _slap_cd := 0.0
var _rng := RandomNumberGenerator.new()
var _range_ring: MeshInstance3D

@onready var world: Node3D = $World

# HUD
var _ui: Control
var _panels: HubPanels
var _worms_c := {}
var _coins_c := {}
var _gems_c := {}
var _base_bar: ProgressBar
var _base_label: Label
var _enemy_bar: ProgressBar
var _enemy_label: Label
var _stage_label: Label
var _farm_button: Button
var _farm_title: Label
var _farm_sub: Label
var _speed_button: Button
var _banner: Label
var _banner_time := 0.0
var _cards := {}
var _pause_layer: Control
var _counter_pulse := {}


func _ready() -> void:
	Save.ensure_loaded()
	_rng.randomize()
	get_tree().paused = false
	era_index = Save.era()
	stage_index = clampi(Save.selected_stage, 0, Save.cleared())
	cfg = GameData.stage(era_index, stage_index)
	era = GameData.ERAS[era_index]
	squad = Save.squad()
	for id in squad:
		cooldowns[id] = 0.0
	_refresh_unit_stats()
	worms = float(GameData.START_WORMS)
	_spawn_timer = float(cfg.first_spawn)

	Underwater.create_arena(self, era_index, 11 + era_index * 7 + stage_index)
	_build_bases()
	_spawn_commander()
	camera = OrbitCamera.new()
	camera.follow = commander
	camera.yaw = START_YAW
	camera.ground_height = Arena.height
	add_child(camera)
	camera.make_current()
	_build_ui()
	Engine.time_scale = float(Save.data.speed)
	_show_banner("%s  -  %s%s" % [era.name, cfg.title, "  (Boss!)" if cfg.boss else ""], 2.8)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


# --- Setup ---------------------------------------------------------------------------------

func _build_bases() -> void:
	player_base = ArmyBase.new()
	player_base.name = "PlayerBase"
	player_base.position = Arena.base_position(1)
	world.add_child(player_base)
	var mine := Models.player_base(era)
	mine.rotation.y = 0.9
	player_base.setup(self, 1, Save.base_hp(), mine, GameData.BASE_RADIUS)

	enemy_base = ArmyBase.new()
	enemy_base.name = "EnemyBase"
	enemy_base.position = Arena.base_position(-1)
	world.add_child(enemy_base)
	var theirs := Models.enemy_base(era)
	theirs.rotation.y = -0.9
	enemy_base.setup(self, -1, float(cfg.enemy_base_hp), theirs, GameData.BASE_RADIUS)


## Your avatar pops out of the base in a burst of bubbles, now wearing the
## commander's hat, with its pets in tow.
func _spawn_commander() -> void:
	commander = Commander.new()
	commander.name = "Commander"
	commander.position = Arena.settle(player_base.position + Vector3(4.2, 0, 2.2), 0.3)
	commander.bounds_x = Vector2(Arena.MIN.x, Arena.MAX.x)
	commander.bounds_z = Vector2(Arena.MIN.y, Arena.MAX.y)
	commander.blockers = Arena.blockers()
	commander.ground_height = Arena.height
	world.add_child(commander)
	commander.dress(true)
	commander.face(PI * 0.5 - 0.45)
	commander.spawn_pets(Save.equipped_pets(), 0.85)
	BurstEffect.spawn(world, commander.position + Vector3(0, 0.6, 0), 0.8, BurstEffect.BUBBLE_COLORS, 0.5)
	FX.sparkles(world, commander.position + Vector3(0, 0.8, 0), Color("fff2a8"), 10, 0.8)
	commander.rig.cheer()
	# A faint ring at the commander's feet shows how far a slap reaches.
	var torus := TorusMesh.new()
	torus.inner_radius = GameData.CLICK_RANGE - 0.06
	torus.outer_radius = GameData.CLICK_RANGE
	torus.rings = 48
	torus.ring_segments = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.22)
	mat.disable_fog = true
	mat.no_depth_test = true
	_range_ring = MeshInstance3D.new()
	_range_ring.mesh = torus
	_range_ring.material_override = mat
	_range_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_range_ring.scale = Vector3(1, 0.05, 1)
	world.add_child(_range_ring)


func _refresh_unit_stats() -> void:
	for id in squad:
		_unit_stats[id] = Save.unit_stats(id)


# --- Loop -------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_slap_cd = maxf(_slap_cd - delta / maxf(Engine.time_scale, 0.01), 0.0)
	if not over:
		_elapsed += delta
		worms += worm_rate() * delta
		for id in cooldowns:
			cooldowns[id] = maxf(cooldowns[id] - delta, 0.0)
		_update_spawner(delta)
	commander.view_yaw = camera.yaw
	_range_ring.position = Vector3(commander.position.x, Arena.height(commander.position.x, commander.position.z) + 0.05, commander.position.z)
	_update_ui(delta)


## Worms per second right now (Worm Farm level x Food Production).
func worm_rate() -> float:
	return GameData.worm_rate(worm_level) * Save.worm_multiplier()


func _update_spawner(delta: float) -> void:
	var ramp := clampf(_elapsed / float(cfg.ramp_time), 0.0, 1.0)
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = lerpf(float(cfg.spawn_start), float(cfg.spawn_min), ramp) * _rng.randf_range(0.75, 1.25)
		var count := 1
		if _rng.randf() < float(cfg.group_chance):
			count = 2 + (1 if _rng.randf() < ramp * 0.5 else 0)
		for i in count:
			spawn_enemy(_pick_enemy(), i * 0.7)
	# Every WAVE_TIME seconds a new wave rolls in with a burst of enemies.
	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_wave_timer = GameData.WAVE_TIME
		wave += 1
		for i in mini(1 + int(wave / 2.0), 4):
			spawn_enemy(_pick_enemy(), i * 0.65)
		_show_banner("Wave %d!" % wave, 1.6)
	if cfg.boss and not _boss_spawned and (enemy_base.hp <= enemy_base.max_hp * 0.65 or _elapsed > 80.0):
		_boss_spawned = true
		spawn_enemy("boss")
		_show_banner("%s appears!" % era.boss_name, 2.5)
		camera.shake(0.5)
	if not _rallied and enemy_base.hp <= enemy_base.max_hp * 0.5:
		_rallied = true
		for i in 3 + int(stage_index / 2.0):
			spawn_enemy(_pick_enemy(), i * 0.6)
		_show_banner("The enemy rallies!", 1.6)


func _pick_enemy() -> String:
	var pool: Dictionary = cfg.pool
	var total := 0.0
	for k in pool:
		total += float(pool[k])
	var roll := _rng.randf() * total
	for k in pool:
		roll -= float(pool[k])
		if roll <= 0.0:
			return k
	return "crab"


func spawn_enemy(kind: String, offset := 0.0) -> ArmyUnit:
	var s: Dictionary = GameData.ENEMIES[kind].duplicate()
	var power: float = cfg.power
	s.hp = float(s.hp) * power
	s.damage = float(s.damage) * power
	var unit := ArmyUnit.new()
	unit.position = _spawn_point(-1, kind == "boss", offset)
	world.add_child(unit)
	unit.setup(self, -1, kind, s)
	enemies.append(unit)
	return unit


## Somewhere in a fan in front of a team's base (big units come out the middle).
## `extra` pushes it a little further out, so groups don't pop out in one spot.
func _spawn_point(team: int, big: bool, extra := 0.0) -> Vector3:
	var base := Arena.base_position(team)
	var out := (Arena.base_position(-team) - base)
	out.y = 0.0
	var spread := GameData.SPAWN_SPREAD * (0.3 if big else 1.0)
	var dir := out.normalized().rotated(Vector3.UP, _rng.randf_range(-spread, spread))
	return Arena.settle(base + dir * (GameData.BASE_RADIUS + GameData.SPAWN_GAP + extra * 0.6), 0.3)


## Sends a roster unit out of your base. Returns true on success.
func deploy(id: String) -> bool:
	if over or not cooldowns.has(id):
		return false
	var card: UnitCard = _cards.get(id)
	if not Save.unit_unlocked(id):
		if card:
			card.nope()
		return false
	var s: Dictionary = _unit_stats[id]
	if cooldowns[id] > 0.0 or worms < float(s.cost):
		if card:
			card.nope()
		return false
	worms -= float(s.cost)
	cooldowns[id] = float(s.cooldown)
	var unit := ArmyUnit.new()
	var at := _spawn_point(1, s.slot == "heavy")
	unit.position = at
	world.add_child(unit)
	unit.setup(self, 1, id, s.duplicate(true))
	allies.append(unit)
	Save.add_stat("deployed")
	FX.splash(world, at + Vector3(0, 0.5, 0), 1.3)
	FX.sparkles(world, at + Vector3(0, 0.6, 0), Color("bff6ff"), 5, 0.5)
	if card:
		card.deployed()
	return true


func upgrade_worms() -> bool:
	if over or worm_level >= GameData.WORM_LEVEL_MAX:
		return false
	var cost := GameData.worm_upgrade_cost(worm_level)
	if worms < cost:
		_farm_button.rotation = 0.0
		var tw := _farm_button.create_tween()
		for i in 4:
			tw.tween_property(_farm_button, "rotation", 0.06 if i % 2 == 0 else -0.06, 0.04)
		tw.tween_property(_farm_button, "rotation", 0.0, 0.04)
		return false
	worms -= cost
	worm_level += 1
	Save.add_stat("worm_upgrades")
	FX.sparkles(world, player_base.center() + Vector3(0, 1.0, 0), Color("ff9ec8"), 8, 0.8)
	_pulse(_worms_c.root)
	_pulse(_farm_button)
	return true


# --- Slapping (click-to-attack) -----------------------------------------------------------------

## The enemy under the cursor (closest on screen within PICK_PIXELS), or null.
func enemy_at_screen(pos: Vector2) -> ArmyUnit:
	var best: ArmyUnit = null
	var best_d := PICK_PIXELS * get_viewport().get_visible_rect().size.y / 648.0
	for e in enemies:
		if not e.is_alive() or camera.is_position_behind(e.center()):
			continue
		var d := camera.unproject_position(e.center()).distance_to(pos)
		var size_bonus := 30.0 if e.kind == "boss" else 0.0
		if d < best_d + size_bonus:
			best = e
			best_d = d
	return best


## Slap whatever is under the cursor. Returns true if an enemy got slapped.
func slap_at(screen_pos: Vector2) -> bool:
	if over or _slap_cd > 0.0:
		return false
	_slap_cd = GameData.CLICK_COOLDOWN
	var target := enemy_at_screen(screen_pos)
	if target == null:
		var ground = Plane(Vector3.UP, commander.position.y).intersects_ray(camera.project_ray_origin(screen_pos), camera.project_ray_normal(screen_pos))
		commander.slap_toward(ground if ground != null else commander.position + Vector3(1, 0, 0))
		return false
	return slap(target)


## The commander slaps one enemy (if it's within reach).
func slap(target: ArmyUnit) -> bool:
	var flat := Vector2(target.position.x - commander.position.x, target.position.z - commander.position.z)
	if flat.length() - target.radius > GameData.CLICK_RANGE:
		FX.reward(world, commander.position + Vector3(0, 1.6, 0), "Too far!", Color("bff6ff"))
		commander.slap_toward(target.position)
		return false
	commander.slap_toward(target.position)
	var crit := _rng.randf() < 0.12
	var dmg := Save.click_damage() * (GameData.CRIT_MULT if crit else 1.0)
	var at := target.center()
	target.take_damage(dmg, crit)
	if target.is_alive() and target.kind != "boss":
		var away := target.position - commander.position
		away.y = 0.0
		if away.length() > 0.01:
			target.position = Arena.settle(target.position + away.normalized() * 0.12, target.radius)
	UIKit.damage_number(world, at + Vector3(0, 0.35, 0), dmg, SLAP_HURT, true)
	FX.splash(world, at, 1.2)
	if crit:
		FX.comic(world, at + Vector3(0, 0.45, 0), "SLAP!", COMIC_COLORS[_rng.randi() % COMIC_COLORS.size()])
		camera.shake(0.12)
	else:
		camera.shake(0.04)
	slaps += 1
	Save.add_stat("slaps")
	return true


# --- Combat services (used by ArmyUnit) ------------------------------------------------------

func foes_of(team: int) -> Array:
	return enemies if team > 0 else allies


## Distance along the ground between two things' edges.
func gap(unit: Node3D, target: Node3D) -> float:
	return _flat(target.position - unit.position).length() - float(target.radius) - float(unit.radius)


static func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


## The closest foe `unit` can see, or the foes' base if none is in sight (or the
## base is closer).
func find_target(unit: ArmyUnit) -> Node3D:
	var best: Node3D = null
	var best_gap := Arena.SIGHT + float(unit.stats.range)
	for foe in foes_of(unit.team):
		if not foe.is_alive():
			continue
		var g := gap(unit, foe)
		if g < best_gap:
			best = foe
			best_gap = g
	var base := enemy_base if unit.team > 0 else player_base
	if base.is_alive() and (best == null or gap(unit, base) < best_gap):
		best = base
	return best


## A gentle shove away from friends `unit` is standing too close to (on the ground plane).
func crowd_push(unit: ArmyUnit) -> Vector2:
	var push := Vector2.ZERO
	var p := _flat(unit.position)
	for other in (allies if unit.team > 0 else enemies):
		if other == unit or not other.is_alive():
			continue
		var d := p - _flat(other.position)
		var r: float = unit.radius + other.radius + 0.3
		var dist := d.length()
		if dist < r:
			push += (d / dist if dist > 0.001 else Vector2.from_angle(unit.get_instance_id() % 628 / 100.0)) * (1.0 - dist / r)
	return push * 1.6


func allies_near(at: Vector3, r: float) -> Array:
	return allies.filter(func(a): return a.is_alive() and _flat(a.position - at).length() <= r)


func foes_near(team: int, at: Vector3, r: float) -> Array:
	return foes_of(team).filter(func(f): return f.is_alive() and _flat(f.position - at).length() - f.radius <= r)


func _bonus(attacker: ArmyUnit) -> float:
	return attacker.rally_bonus if attacker.rally_time > 0.0 else 0.0


## A single hit from `attacker` (rolls crits for your axolotls).
func hit(attacker: ArmyUnit, target: Node3D, damage: float, at: Vector3, splash := true) -> void:
	_apply_hit(attacker.team, attacker.stats, _bonus(attacker), target, damage, at, splash)


## Hits every foe of `attacker` within r of `center` on the ground (bases too).
func hit_area(attacker: ArmyUnit, center: Vector3, r: float, damage: float, at: Vector3) -> void:
	_apply_area(attacker.team, attacker.stats, _bonus(attacker), center, r, damage, at)


func _roll_crit(team: int, stats: Dictionary, at: Vector3) -> bool:
	if team < 0 or _rng.randf() >= float(stats.get("crit", GameData.CRIT_CHANCE)):
		return false
	FX.comic(world, at + Vector3(0, 0.45, 0), stats.get("crit_text", "SPLASH!"), COMIC_COLORS[_rng.randi() % COMIC_COLORS.size()])
	Save.add_stat("crits")
	return true


func _apply_hit(team: int, stats: Dictionary, bonus: float, target: Node3D, damage: float, at: Vector3, splash := true) -> void:
	if not is_instance_valid(target) or not target.is_alive():
		return
	var crit := _roll_crit(team, stats, at)
	var dmg := damage * (1.0 + bonus) * (GameData.CRIT_MULT if crit else 1.0)
	target.take_damage(dmg, crit)
	if splash:
		FX.splash(world, at, 1.4 if crit else 0.8)
	if crit:
		camera.shake(0.08)


func _apply_area(team: int, stats: Dictionary, bonus: float, center: Vector3, r: float, damage: float, at: Vector3) -> void:
	var crit := _roll_crit(team, stats, at)
	var dmg := damage * (1.0 + bonus) * (GameData.CRIT_MULT if crit else 1.0)
	for foe in foes_of(team).duplicate():
		if foe.is_alive() and _flat(foe.position - center).length() - foe.radius <= r:
			foe.take_damage(dmg, crit)
	var base := enemy_base if team > 0 else player_base
	if base.is_alive() and _flat(base.position - center).length() - base.radius <= r:
		base.take_damage(dmg, crit)
	FX.splash(world, at, 1.6 if crit else 1.1)


## Launches the shooter's projectile at the target. Damage is decided when it lands,
## using values captured now (the shooter may be gone by then).
func fire_projectile(shooter: ArmyUnit, from: Vector3, target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		return
	var team := shooter.team
	var stats := shooter.stats
	var bonus := _bonus(shooter)
	var damage: float = stats.damage
	var splash: float = stats.get("splash", 0.0)
	var to: Vector3 = target.center() if target.has_method("center") else target.global_position
	var mesh: Mesh
	var speed := 10.0
	var arc := 0.0
	var orient := false
	var slow := 0.0
	var boom := false
	match stats.get("projectile", "bubble"):
		"pebble":
			mesh = Models.pebble_mesh()
			speed = 9.0
			arc = 0.45
		"arrow":
			mesh = Models.arrow_mesh()
			speed = 15.0
			arc = 0.25
			orient = true
		"bullet":
			mesh = Models.bullet_mesh()
			speed = 20.0
			orient = true
		"rocket":
			mesh = Models.rocket_mesh()
			speed = 11.0
			arc = 0.15
			orient = true
			boom = true
		"shell":
			mesh = Models.tank_shell_mesh()
			speed = 9.0
			arc = 1.0
			orient = true
			boom = true
		"plasma":
			mesh = Models.plasma_mesh()
			speed = 12.0
		"puffer":
			mesh = Models.puffer_ball_mesh()
			speed = 7.0
			arc = 1.3
			boom = true
		"ink":
			mesh = Models.ink_mesh()
			speed = 7.5
			arc = 0.6
			slow = 1.5
		_:
			mesh = Models.bubble_mesh(0.12)
			speed = 9.0
	var target_ref: WeakRef = weakref(target)
	var p := Projectile.launch(world, mesh, from, to, speed, arc, func():
		if splash > 0.0:
			_apply_area(team, stats, bonus, to, splash, damage, to)
			BurstEffect.spawn(world, to, splash * 0.6, BurstEffect.BOOM_COLORS if boom else BurstEffect.BUBBLE_COLORS, 0.4)
			camera.shake(0.1)
			return
		var tgt = target_ref.get_ref()
		if tgt != null and tgt.is_alive():
			_apply_hit(team, stats, bonus, tgt, damage, to)
			if slow > 0.0 and tgt.has_method("apply_slow"):
				tgt.apply_slow(slow)
				FX.splash(world, to, 1.0, FX.INK)
		else:
			FX.splash(world, to, 0.5))
	p.orient = orient


func show_damage(at: Vector3, amount: float, team: int, crit := false) -> void:
	UIKit.damage_number(world, at, amount, ALLY_HURT if team > 0 else ENEMY_HURT, crit)


func on_unit_defeated(unit: ArmyUnit) -> void:
	if unit.team > 0:
		allies.erase(unit)
		return
	enemies.erase(unit)
	if over:
		return
	kills += 1
	Save.add_stat("kills")
	var coins := maxi(1, int(round(float(unit.stats.coins) * GameData.era_coin_mult(era_index) * Save.coin_multiplier())))
	coins_earned += coins
	FX.reward(world, unit.center(), "+%d" % coins, Color("ffd65c"))
	_pulse(_coins_c.root)
	if unit.kind == "boss":
		gems_earned += 5
		Save.add_stat("bosses")
		FX.reward(world, unit.center() + Vector3(0, 0.5, 0), "+5 gems", Color("ff9fd8"))
		_pulse(_gems_c.root)
		camera.shake(0.5)
	elif _rng.randf() < 0.015:
		gems_earned += 1
		FX.reward(world, unit.center() + Vector3(0, 0.4, 0), "+1 gem", Color("ff9fd8"))
		_pulse(_gems_c.root)


func on_base_destroyed(base: ArmyBase) -> void:
	if not over:
		_finish(base == enemy_base)


# --- Input --------------------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			slap_at(mb.position)
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		slap_at((event as InputEventScreenTouch).position)
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var key := (event as InputEventKey).physical_keycode
	if key >= KEY_1 and key <= KEY_3:
		var i := key - KEY_1
		if i < squad.size():
			if not Save.unit_unlocked(squad[i]):
				_show_banner("Unlock the %s in Upgrades!" % GameData.UNITS[squad[i]].short, 1.6)
			deploy(squad[i])
	elif key == KEY_F:
		upgrade_worms()
	elif key == KEY_ESCAPE or key == KEY_P:
		if _panels.is_open():
			_panels.close()
		else:
			_toggle_pause()


# --- Panels (sidebars) ------------------------------------------------------------------------------

## Something was bought mid-battle: new unit levels apply to the next
## deployments, extra base health applies right away, pets swap in.
func _on_panels_changed() -> void:
	_refresh_unit_stats()
	var new_max := Save.base_hp()
	if new_max > player_base.max_hp and player_base.is_alive():
		player_base.hp += new_max - player_base.max_hp
		player_base.max_hp = new_max
	commander.spawn_pets(Save.equipped_pets(), 0.85)
	for id in _cards:
		(_cards[id] as UnitCard).set_locked(not Save.unit_unlocked(id), Save.unit_level(id))
	_pulse(_coins_c.root)


func _evolve_now() -> void:
	if not Save.can_evolve():
		return
	# Bank what this battle earned so far, then evolve and head to the lobby.
	Save.add_coins(coins_earned)
	Save.add_gems(gems_earned)
	coins_earned = 0
	gems_earned = 0
	over = true
	Save.evolve()
	Save.just_evolved = true
	_go_menu()


# --- Ending ---------------------------------------------------------------------------------------

func _finish(won: bool) -> void:
	over = true
	victory = won
	_panels.close()
	var coin_mult := Save.coin_multiplier()
	if won:
		for e in enemies.duplicate():
			e.take_damage(1e9)
		for a in allies:
			a.axo.cheer()
		commander.rig.cheer()
		coins_earned += int(round(float(cfg.clear_coins) * coin_mult))
		first_clear = Save.record_clear(stage_index)
		if first_clear:
			gems_earned += int(cfg.first_clear_gems)
		Save.add_stat("wins")
		camera.pan_to(enemy_base.position)
		camera.shake(0.8)
		_show_banner("Base shattered!", 2.0)
	else:
		var dealt := 1.0 - enemy_base.hp / enemy_base.max_hp
		coins_earned += int(round(float(cfg.clear_coins) * 0.4 * dealt * coin_mult))
		for e in enemies:
			if e.critter:
				e.critter.cheer()
		camera.pan_to(player_base.position)
		camera.shake(0.6)
		_show_banner("Your base cracked!", 2.0)
	Save.add_coins(coins_earned)
	Save.add_gems(gems_earned)
	Save.save()
	get_tree().create_timer(2.2 * Engine.time_scale).timeout.connect(_show_result)


# --- HUD ------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = UIKit.theme()
	layer.add_child(_ui)

	# Top-left: wallet.
	var counters := UIKit.hbox(8)
	counters.position = Vector2(14, 12)
	counters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(counters)
	_coins_c = UIKit.counter("coin", 112)
	counters.add_child(_coins_c.root)
	_gems_c = UIKit.counter("gem", 86)
	counters.add_child(_gems_c.root)

	# Top-right: speed and pause.
	var right := UIKit.hbox(8)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.offset_top = 12
	right.offset_right = -14
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(right)
	_speed_button = UIKit.button("x%d" % int(Save.data.speed), UIKit.AQUA_DARK, 18, Vector2(58, 50))
	_speed_button.tooltip_text = "Battle speed"
	_speed_button.pressed.connect(_toggle_speed)
	right.add_child(_speed_button)
	var pause := UIKit.button("II", UIKit.PINK, 18, Vector2(50, 50))
	pause.tooltip_text = "Pause (Esc)"
	pause.pressed.connect(_toggle_pause)
	right.add_child(pause)

	# Top-centre: your base | stage and wave | enemy base.
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.88), 24, UIKit.NAVY, 3, 10, 4))
	top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	top.grow_horizontal = Control.GROW_DIRECTION_BOTH
	top.offset_top = 10
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(top)
	var row := UIKit.hbox(12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(row)
	var mine := _hp_box("heart", UIKit.MINT_DARK)
	_base_bar = mine[1]
	_base_label = mine[2]
	row.add_child(mine[0])
	var mid := UIKit.vbox(2)
	mid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mid)
	_stage_label = UIKit.label("", 15, UIKit.PINK_DARK)
	_stage_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_stage_label.custom_minimum_size = Vector2(190, 0)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_child(_stage_label)

	# Top-right, under the buttons: a map of the whole battlefield.
	var field_map := Minimap.new()
	field_map.battle = self
	field_map.custom_minimum_size = Minimap.SIZE
	field_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	field_map.offset_left = -14 - Minimap.SIZE.x
	field_map.offset_right = -14
	field_map.offset_top = 72
	field_map.offset_bottom = 72 + Minimap.SIZE.y
	_ui.add_child(field_map)
	var theirs := _hp_box("crab", Color("ff5f5f"))
	_enemy_bar = theirs[1]
	_enemy_label = theirs[2]
	row.add_child(theirs[0])

	# Left/right sidebars and their windows.
	_panels = HubPanels.new()
	_panels.in_battle = true
	_ui.add_child(_panels)
	_panels.changed.connect(_on_panels_changed)
	_panels.evolve_requested.connect(_evolve_now)
	_panels.message.connect(func(text: String): _show_banner(text, 2.0))

	# Bottom dock: worms, the Worm Farm button and one glass card per roster unit.
	var dock := UIKit.hbox(10)
	dock.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dock.grow_horizontal = Control.GROW_DIRECTION_BOTH
	dock.grow_vertical = Control.GROW_DIRECTION_BEGIN
	dock.offset_bottom = -14
	dock.alignment = BoxContainer.ALIGNMENT_CENTER
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(dock)
	_worms_c = UIKit.counter("worm", 118)
	_worms_c.sub.visible = true
	_worms_c.root.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dock.add_child(_worms_c.root)
	_farm_button = UIKit.button("", UIKit.PINK, 16, Vector2(150, 138))
	_farm_button.tooltip_text = "Spend worms to make worms faster (F)"
	_farm_button.pressed.connect(upgrade_worms)
	dock.add_child(_farm_button)
	var fv := UIKit.vbox(0)
	fv.set_anchors_preset(Control.PRESET_FULL_RECT)
	fv.alignment = BoxContainer.ALIGNMENT_CENTER
	fv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_farm_button.add_child(fv)
	var ficon := Icon.make("worm", 40)
	ficon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	fv.add_child(ficon)
	_farm_title = UIKit.hud_label("Worm Farm", 17)
	_farm_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(_farm_title)
	_farm_sub = UIKit.hud_label("", 13)
	_farm_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(_farm_sub)
	var fkey := UIKit.hud_label("F", 12, UIKit.SAND)
	fkey.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fv.add_child(fkey)
	_farm_button.pivot_offset = Vector2(75, 69)
	for i in squad.size():
		var card := UnitCard.make(squad[i], i + 1)
		card.pressed.connect(_on_card.bind(squad[i]))
		dock.add_child(card)
		_cards[squad[i]] = card
		card.set_locked(not Save.unit_unlocked(squad[i]), Save.unit_level(squad[i]))

	var hint := UIKit.hud_label("WASD move  -  Space jump  -  Right-drag or Q/E turn camera  -  Wheel zoom  -  Click enemies to SLAP  -  1-3 deploy  -  F Worm Farm  -  Esc pause", 13)
	hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	hint.offset_top = -182
	hint.offset_bottom = -162
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.modulate.a = 0.9
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(hint)
	hint.create_tween().tween_property(hint, "modulate:a", 0.0, 1.5).set_delay(12.0)

	_banner = UIKit.hud_label("", 34)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.offset_top = 112
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.pivot_offset = Vector2(0, 20)
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(_banner)


## A locked card opens Upgrades (to unlock it); an unlocked one deploys.
func _on_card(id: String) -> void:
	if not Save.unit_unlocked(id):
		_panels.open("upgrades")
		return
	deploy(id)


func _hp_box(icon: String, color: Color) -> Array:
	var h := UIKit.hbox(6)
	h.custom_minimum_size = Vector2(200, 0)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(Icon.make(icon, 28))
	var v := UIKit.vbox(1)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	var l := UIKit.label("", 12, UIKit.INK)
	v.add_child(l)
	var bar := UIKit.bar(color, 16)
	v.add_child(bar)
	return [h, bar, l]


func _update_ui(delta: float) -> void:
	var rate := worm_rate()
	_worms_c.value.text = str(int(worms))
	_worms_c.sub.text = "+%.1f/s" % rate
	_coins_c.value.text = UIKit.short_number(Save.coins() + (0 if over else coins_earned))
	_gems_c.value.text = str(Save.gems() + (0 if over else gems_earned))
	_stage_label.text = "%s  -  Wave %d%s" % [cfg.title, wave, "  -  Boss" if cfg.boss else ""]

	_base_bar.value = player_base.hp / player_base.max_hp * 100.0
	_enemy_bar.value = enemy_base.hp / enemy_base.max_hp * 100.0
	_base_label.text = "Your Base  %s / %s" % [UIKit.short_number(ceili(player_base.hp)), UIKit.short_number(ceili(player_base.max_hp))]
	_enemy_label.text = "Enemy Base  %s / %s" % [UIKit.short_number(ceili(enemy_base.hp)), UIKit.short_number(ceili(enemy_base.max_hp))]

	if worm_level >= GameData.WORM_LEVEL_MAX:
		_farm_title.text = "Worm Farm MAX"
		_farm_sub.text = "%.1f / s" % rate
		_farm_button.disabled = true
	else:
		var cost := GameData.worm_upgrade_cost(worm_level)
		_farm_title.text = "Worm Farm Lv %d" % worm_level
		_farm_sub.text = "%.1f > %.1f /s\n%d worms" % [rate, GameData.worm_rate(worm_level + 1) * Save.worm_multiplier(), cost]
		_farm_button.modulate = Color.WHITE if worms >= cost else Color(0.78, 0.76, 0.84)
	for id in _cards:
		(_cards[id] as UnitCard).refresh(cooldowns[id], float(_unit_stats[id].cooldown), worms)
	for c in _counter_pulse.keys():
		if not is_instance_valid(c):
			_counter_pulse.erase(c)
			continue
		_counter_pulse[c] = maxf(_counter_pulse[c] - delta / maxf(Engine.time_scale, 0.01), 0.0)
		(c as Control).scale = Vector2.ONE * (1.0 + sin(_counter_pulse[c] / 0.25 * PI) * 0.1)
	if _banner_time > 0.0:
		_banner_time -= delta / maxf(Engine.time_scale, 0.01)
		_banner.modulate.a = clampf(_banner_time * 2.0, 0.0, 1.0)


## A quick "boing" on a HUD element when its number changes.
func _pulse(c: Control) -> void:
	if c == null:
		return
	c.pivot_offset = c.size * 0.5
	_counter_pulse[c] = 0.25


func _show_banner(text: String, seconds: float) -> void:
	_banner.text = text
	_banner_time = seconds
	_banner.modulate.a = 1.0
	_banner.scale = Vector2(0.6, 0.6)
	_banner.pivot_offset = Vector2(_banner.size.x * 0.5, 20)
	_banner.create_tween().tween_property(_banner, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _toggle_speed() -> void:
	Save.data.speed = 2 if int(Save.data.speed) == 1 else 1
	Save.save()
	Engine.time_scale = float(Save.data.speed)
	_speed_button.text = "x%d" % int(Save.data.speed)


func _toggle_pause() -> void:
	if over:
		return
	if _pause_layer:
		_pause_layer.queue_free()
		_pause_layer = null
		get_tree().paused = false
		return
	get_tree().paused = true
	_pause_layer = _overlay("Paused", "Take a breath. The crabs will wait.", [], [
		["Keep fighting", UIKit.AQUA_DARK, _toggle_pause],
		["Retreat to the lobby", UIKit.PINK, _go_menu]])


func _show_result() -> void:
	Engine.time_scale = 1.0
	var rows := [["coin", "+%d Coins" % coins_earned], ["gem", "+%d Gems" % gems_earned],
		["crab", "%d enemies defeated" % kills], ["fist", "%d slaps" % slaps]]
	var body := ""
	if victory and first_clear:
		body = "New stage cleared!"
		if Save.can_evolve():
			body = "Every stage cleared! You can Evolve now."
	elif not victory:
		body = "Level up your axolotls in Upgrades and try again."
	var buttons := []
	if victory and Save.stage_unlocked(stage_index + 1):
		buttons.append(["Next stage", UIKit.AQUA_DARK, _go_next])
	if not victory:
		buttons.append(["Try again", UIKit.AQUA_DARK, _retry])
	buttons.append(["Back to the lobby", UIKit.PINK, _go_menu])
	_overlay("Victory!" if victory else "Defeat...", body, rows, buttons)


func _overlay(title: String, body: String, rows: Array, buttons: Array) -> Control:
	var shade := ColorRect.new()
	shade.color = Color(0.1, 0.1, 0.25, 0.5)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.process_mode = Node.PROCESS_MODE_ALWAYS
	_ui.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var p := UIKit.panel()
	p.custom_minimum_size = Vector2(440, 0)
	center.add_child(p)
	var v := UIKit.vbox(12)
	p.add_child(v)
	var t := UIKit.label(title, 38, UIKit.PINK_DARK)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	for r in rows:
		var h := UIKit.hbox(8)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		h.add_child(Icon.make(r[0], 30))
		h.add_child(UIKit.label(r[1], 20))
		v.add_child(h)
	if victory or title == "Defeat...":
		var mrow := UIKit.hbox(8)
		mrow.alignment = BoxContainer.ALIGNMENT_CENTER
		mrow.add_child(Icon.make("axo", 30))
		var bar := SegmentBar.new()
		bar.segments = GameData.STAGES_PER_ERA
		bar.custom_minimum_size = Vector2(220, 20)
		bar.fill = UIKit.MINT
		bar.value = float(GameData.STAGES_PER_ERA) if Save.is_final_era() else float(Save.cleared())
		bar.glow = Save.can_evolve()
		mrow.add_child(bar)
		v.add_child(mrow)
	if body != "":
		var b := UIKit.label(body, 17, UIKit.MUTED)
		b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(b)
	for spec in buttons:
		var button := UIKit.button(spec[0], spec[1], 20, Vector2(0, 52))
		button.pressed.connect(spec[2])
		v.add_child(button)
	p.pivot_offset = Vector2(220, 150)
	p.scale = Vector2(0.7, 0.7)
	p.create_tween().tween_property(p, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return shade


func _go_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(LOBBY_SCENE)


func _retry() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()


func _go_next() -> void:
	Save.selected_stage = stage_index + 1
	get_tree().paused = false
	get_tree().reload_current_scene()
