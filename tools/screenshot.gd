extends SceneTree
## Renders the battle or the lobby for a while (with a bot playing) and saves
## screenshots, for checking visuals. Never touches the real save file.
##
##   godot --path . --script res://tools/screenshot.gd -- scene=battle era=0 stage=0 at=4,20 out=C:/tmp/shot
##   (writes C:/tmp/shot_4.png, C:/tmp/shot_20.png)
##
## scene = battle | lobby. panel = pets | quests | upgrades | evolve | shop | codes | stages
## (opens that sidebar window after 0.3 s). near = egg | portal (lobby: walk the avatar
## there to show the prompt). end = win | lose (battle: end after 3 s to see the result).
## action = evolve | hatch (lobby, after 1 s). fresh=1: a brand-new save (no coins, no pets).
## Battle camera: yaw=radians (turn), pitch=radians, dist=metres. renderer info is printed per shot.

var scene_name := "battle"
var era := 0
var stage := 0
var panel := ""
var near := ""
var end := ""
var action := ""
var fresh := false
var out := "user://shot"
var times: Array[float] = [6.0]
var cam_yaw := INF
var cam_pitch := INF
var cam_dist := INF
var _cam_set := false
var _node: Node
var _t := 0.0
var _shot := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		var kv := arg.split("=")
		if kv.size() != 2:
			continue
		match kv[0]:
			"scene":
				scene_name = "lobby" if kv[1] == "menu" else kv[1]
			"era":
				era = int(kv[1])
			"stage":
				stage = int(kv[1])
			"panel", "tab":
				panel = kv[1].to_lower()
			"near":
				near = kv[1]
			"end":
				end = kv[1]
			"action":
				action = kv[1]
			"fresh":
				fresh = kv[1] == "1"
			"out":
				out = kv[1]
			"yaw":
				cam_yaw = float(kv[1])
			"pitch":
				cam_pitch = float(kv[1])
			"dist":
				cam_dist = float(kv[1])
			"at":
				times.clear()
				for t in kv[1].split(","):
					times.append(float(t))
	Save.read_only = true
	Save.data = Save.defaults()
	Save._loaded = true
	Save.data.era = era
	Save.data.speed = 1
	if not fresh:
		Save.data.cleared = maxi(stage, 3)
		Save.data.coins = 4321
		Save.data.gems = 120
		Save.data.upgrades = {"food": 4 + era * 3, "base": 6 + era * 4, "click": 5 + era * 4}
		var ids: Array = GameData.ERA_SQUADS[era]
		Save.data.units[ids[0]] = 6
		Save.data.units[ids[1]] = 4
		if scene_name == "battle":
			Save.data.units[ids[2]] = 3
		Save.data.free_eggs = {"pond": 2}
		Save.data.stats.kills = 55
		var uid := 1
		for pet_id in ["axolotl_spirit", "pufferfish", "snapping_turtle", "baby_frog", "baby_frog", "baby_frog"]:
			Save.data.pets.append({"uid": uid, "id": pet_id, "level": 1})
			if uid <= 3:
				Save.data.equipped.append(uid)
			uid += 1
	Save.selected_stage = stage
	if action == "evolve":
		Save.data.cleared = GameData.STAGES_PER_ERA
	var path := "res://scenes/battle/battle.tscn" if scene_name == "battle" else "res://scenes/menu/main_menu.tscn"
	_node = load(path).instantiate()
	root.add_child(_node)
	current_scene = _node


func _process(delta: float) -> bool:
	_node = current_scene
	if not is_instance_valid(_node) or not _node.is_node_ready():
		return false
	_t += delta
	if scene_name == "battle":
		_play(delta)
	else:
		_lobby()
	if panel != "" and _t > 0.3 and _node._panels.current != panel:
		_node._panels.open(panel)
	if _shot < times.size() and _t >= times[_shot]:
		var img := root.get_texture().get_image()
		var file := "%s_%d.png" % [out, int(times[_shot])]
		img.save_png(file)
		print("saved ", file, "  fps=%d draw_calls=%d objects=%d" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		_shot += 1
	return _shot >= times.size()


func _lobby() -> void:
	var avatar: Commander = _node._avatar
	if near == "egg":
		avatar.position = avatar.position.move_toward(Vector3(-5.2, 0, -2.8), 0.15)
	elif near == "portal":
		avatar.position = avatar.position.move_toward(Vector3(4.6, 0, -2.0), 0.15)
	if action == "evolve" and _t > 1.0:
		action = ""
		_node._play_evolve()
	elif action == "hatch" and _t > 1.0:
		action = ""
		_node._hatch("mythic")


## A generous bot so the screenshot shows a lively battle.
func _play(delta: float) -> void:
	var b: Node = _node
	if b.over:
		return
	if end != "" and _t > 3.0:
		(b.enemy_base if end == "win" else b.player_base).take_damage(1e12)
		return
	if not _cam_set:
		_cam_set = true
		if cam_yaw != INF:
			b.camera.yaw = cam_yaw
		if cam_pitch != INF:
			b.camera.pitch = cam_pitch
		if cam_dist != INF:
			b.camera.distance = cam_dist
	b.worms += 25.0 * delta
	if b.worm_level < 6:
		b.upgrade_worms()
	for id in b.squad:
		b.deploy(id)
	# Walk the commander along just behind the ally furthest out, slapping as it goes.
	var front: ArmyUnit = null
	for a in b.allies:
		if a.is_alive() and (front == null or a.position.x > front.position.x):
			front = a
	var c: Commander = b.commander
	var spot := Vector2(maxf(front.position.x - 1.0, 6.0), front.position.z + 1.0) if front else Vector2(6.0, 1.0)
	var to := spot - Vector2(c.position.x, c.position.z)
	if to.length() > 0.3:
		var step := to.normalized() * minf(4.0 * delta, to.length())
		c.position = Arena.settle(c.position + Vector3(step.x, 0, step.y), 0.3)
	var nearest: ArmyUnit = null
	for e in b.enemies:
		if e.is_alive() and (nearest == null or e.position.distance_to(c.position) < nearest.position.distance_to(c.position)):
			nearest = e
	if nearest and b._slap_cd <= 0.0:
		b._slap_cd = GameData.CLICK_COOLDOWN * 2.0
		b.slap(nearest)
