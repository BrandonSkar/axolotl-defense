extends SceneTree
## Headless balance check: plays one battle with a simple bot and prints how it
## went. Never touches the real save file.
##
##   godot --headless --path . --fixed-fps 20 --script res://tools/balance_sim.gd -- era=0 stage=0 lvl=1 up=0 bot=greedy slap=0
##
## lvl = level of all three roster units (all unlocked). up = level of the Food
## Production, Base Health and Click Damage upgrades. units = how many roster units
## are unlocked (1 = a brand-new save). bot = greedy | eco
## (upgrades the Worm Farm harder before spending). slap=1: the commander stands
## behind the front line and slaps the closest enemy whenever it can.

var battle: Node
var era := 0
var stage := 0
var lvl := 1
var up := 0
var slap := false
var bot := "greedy"
## How many roster units are unlocked (1 = a brand-new save).
var units := 3
var _t := 0.0
var _next_log := 0.0
var _deployed := {}


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"era":
				era = int(kv[1])
			"stage":
				stage = int(kv[1])
			"lvl":
				lvl = int(kv[1])
			"up":
				up = int(kv[1])
			"slap":
				slap = kv[1] == "1"
			"units":
				units = int(kv[1])
			"bot":
				bot = kv[1]
	Save.read_only = true
	Save.data = Save.defaults()
	Save._loaded = true
	Save.data.era = era
	Save.data.cleared = stage
	for id in GameData.UPGRADE_ORDER:
		Save.data.upgrades[id] = up
	for i in units:
		Save.data.units[GameData.ERA_SQUADS[era][i]] = lvl
	Save.selected_stage = stage
	battle = load("res://scenes/battle/battle.tscn").instantiate()
	root.add_child(battle)
	print("SIM era=%d stage=%d lvl=%d up=%d units=%d slap=%s bot=%s" % [era, stage, lvl, up, units, slap, bot])


func _process(delta: float) -> bool:
	if battle == null or not is_instance_valid(battle) or not battle.is_node_ready():
		return false
	_t += delta
	if not battle.over:
		_play()
		if slap:
			_slap()
	if _t >= _next_log:
		_next_log += 20.0
		_log()
	if battle.over:
		print("RESULT %s at %.0fs  wave=%d kills=%d slaps=%d coins=%d gems=%d  deployed=%s" % [
			"WIN" if battle.victory else "LOSS", _t, battle.wave, battle.kills, battle.slaps, battle.coins_earned, battle.gems_earned, _deployed])
		return true
	if _t > 900.0:
		print("RESULT TIMEOUT")
		return true
	return false


func _play() -> void:
	var target_level := 6 if bot == "greedy" else 8
	var cost := GameData.worm_upgrade_cost(battle.worm_level)
	# Threat = an enemy in our half of the field.
	var threat := false
	for e in battle.enemies:
		if e.position.x < Arena.ENEMY_BASE.x * 0.45:
			threat = true
	if battle.worm_level < target_level:
		if battle.worms >= cost and (not threat or battle.allies.size() >= 3):
			battle.upgrade_worms()
			return
		if not threat and battle.allies.size() >= 1:
			return   # save up for the next Worm Farm level
	var squad: Array = battle.squad
	var melee := 0
	for a in battle.allies:
		if a.stats.slot == "melee":
			melee += 1
	if _try(squad[2]):
		return
	# Save up for a heavy when the base isn't in immediate danger.
	var danger := false
	for e in battle.enemies:
		if e.position.x < 14.0:
			danger = true
	if bot == "eco" and battle.cooldowns[squad[2]] <= 0.0 and melee >= 2 and not danger:
		return
	if melee >= 1 and _try(squad[1]):
		return
	if (threat or melee < 2) and (melee < 4 or battle.worms > 60.0):
		_try(squad[0])


## Walk up to the enemy closest to our base and slap it.
func _slap() -> void:
	var home: Vector3 = battle.player_base.position
	var front: ArmyUnit = null
	for e in battle.enemies:
		if e.is_alive() and (front == null or e.position.distance_to(home) < front.position.distance_to(home)):
			front = e
	if front == null:
		return
	var c: Commander = battle.commander
	var to: Vector3 = front.position - c.position
	to.y = 0.0
	if to.length() > 1.6:
		c.position = Arena.settle(c.position + to.normalized() * minf(4.0 * 0.05, to.length() - 1.6), 0.3)
	if battle._slap_cd <= 0.0:
		battle._slap_cd = GameData.CLICK_COOLDOWN
		battle.slap(front)


func _try(id: String) -> bool:
	if battle.cooldowns[id] > 0.0 or battle.worms < float(GameData.UNITS[id].cost):
		return false
	if battle.deploy(id):
		_deployed[id] = int(_deployed.get(id, 0)) + 1
		return true
	return false


func _log() -> void:
	print("  t=%3.0fs worms=%4d lv=%d (%.1f/s) allies=%2d enemies=%2d  base %4d/%4d  enemy %5d/%5d" % [
		_t, int(battle.worms), battle.worm_level, battle.worm_rate(), battle.allies.size(), battle.enemies.size(),
		int(battle.player_base.hp), int(battle.player_base.max_hp), int(battle.enemy_base.hp), int(battle.enemy_base.max_hp)])
