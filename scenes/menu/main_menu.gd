extends Node3D
## The lobby. Walk around as your axolotl (WASD, Space to jump), hatch pets at
## the egg machines, step up to the battle portal, and open Pets, Quests,
## Upgrades, Evolve, Shop and Codes from the sidebars. Your era's base and
## squad hang out at the back of the plaza.

const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const LOBBY_SCENE := "res://scenes/menu/main_menu.tscn"
const PLAZA_RADIUS := 11.0
const CAMERA_OFFSET := Vector3(0, 7.6, 11.2)
const BASE_SPOT := Vector3(0, 0, -7.8)
const PORTAL_SPOT := Vector3(6.3, 0, -3.4)
const EGG_SPOTS := [Vector3(-5.6, 0, -6.3), Vector3(-7.2, 0, -3.3), Vector3(-7.0, 0, -0.1)]
const EGG_ACCENTS := [Color("ff9fc6"), Color("ff8a80"), Color("a98bff")]
const SQUAD_SPOTS := [Vector3(-2.6, 0, -4.4), Vector3(0.0, 0, -4.9), Vector3(2.7, 0, -4.4)]
const START_SPOT := Vector3(0, 0, 2.2)
const MOSAIC_SPOT := Vector3(0, 0, 0.4)
const MOSAIC_RADIUS := 2.4
## How close the avatar must be to use a machine or the portal.
const REACH := 2.4

var _camera: Camera3D
var _avatar: Commander
var _panels: HubPanels
var _ui: Control
var _coins_c := {}
var _gems_c := {}
var _toast: Label
var _toast_time := 0.0
var _prompt: PanelContainer
var _prompt_icon: Icon
var _prompt_title: Label
var _prompt_sub: Label
var _prompt_button: Button
var _play_button: Button
var _spots: Array[Dictionary] = []     # {kind: "egg"/"portal", id, pos, node, label}
var _near: Dictionary = {}
var _squad: Array[Dictionary] = []
var _portal: Node3D
var _busy := false
var _time := 0.0
var _cheer_timer := 2.0


func _ready() -> void:
	Save.ensure_loaded()
	Engine.time_scale = 1.0
	get_tree().paused = false
	var era := Save.era_info()
	Underwater.create_hub(self, Save.era(), PLAZA_RADIUS, 3 + Save.era())
	_build_world(era)
	_build_avatar()
	_camera = Camera3D.new()
	_camera.fov = 46.0
	add_child(_camera)
	_camera.make_current()
	_place_camera(1.0)
	_build_ui()
	_refresh()
	if Save.just_evolved:
		Save.just_evolved = false
		_toast_text("You evolved! Welcome to the %s!" % era.name)
		for parts in _squad:
			FX.sparkles(self, (parts.holder as Node3D).position + Vector3(0, 1.0, 0), Color("fff2a8"), 10, 1.0)
			(parts.axo as AxolotlRig).cheer()
		_avatar.rig.cheer()


# --- World -------------------------------------------------------------------------------------

func _build_world(era: Dictionary) -> void:
	var base := Models.player_base(era)
	base.position = BASE_SPOT
	add_child(base)
	# A shell-tile mosaic in the middle of the plaza, with stepping-stone paths
	# out to the base, each egg machine and the portal.
	var mosaic := Models.plaza_mosaic(MOSAIC_RADIUS, [Color("ffb3cf"), Color("9fe8ef"), Color("fff0c8"), Color("d8c4ff")])
	mosaic.position = MOSAIC_SPOT
	add_child(mosaic)
	var stone: Color = (era.sand as Color).darkened(0.18).lerp(Color("c9c3dc"), 0.4)
	var paths := Node3D.new()
	paths.name = "Paths"
	add_child(paths)
	var targets: Array = [BASE_SPOT + Vector3(0, 0, 3.0), PORTAL_SPOT]
	targets.append_array(EGG_SPOTS)
	for t: Vector3 in targets:
		var dir := (t - MOSAIC_SPOT).normalized()
		Models.stepping_stones(paths, MOSAIC_SPOT + dir * (MOSAIC_RADIUS + 0.55), t - dir * 1.3, stone)
	_label3d("Your %s" % era.base_name, 30, Color("fff2a8")).position = BASE_SPOT + Vector3(0, 3.3, 1.2)

	for i in GameData.EGG_ORDER.size():
		var egg_id: String = GameData.EGG_ORDER[i]
		var egg: Dictionary = GameData.EGGS[egg_id]
		var machine := Models.egg_dispenser(egg.shell, egg.spots, EGG_ACCENTS[i])
		machine.position = EGG_SPOTS[i]
		add_child(machine)
		var label := _label3d("", 30, Color.WHITE)
		label.position = EGG_SPOTS[i] + Vector3(0, 2.75, 0)
		_spots.append({"kind": "egg", "id": egg_id, "pos": EGG_SPOTS[i], "node": machine, "label": label})

	_portal = Models.portal(Color("7fe0e8") if era.id != "cyber" else Color("ff6fd0"))
	_portal.position = PORTAL_SPOT
	var to_center := -PORTAL_SPOT
	_portal.rotation.y = atan2(to_center.x, to_center.z)
	add_child(_portal)
	var portal_label := _label3d("", 34, Color("fff2a8"))
	portal_label.position = PORTAL_SPOT + Vector3(0, 3.6, 0)
	_spots.append({"kind": "portal", "id": "", "pos": PORTAL_SPOT + to_center.normalized() * 0.6, "node": _portal, "label": portal_label})
	_build_squad()


func _build_squad() -> void:
	for parts in _squad:
		(parts.holder as Node3D).queue_free()
	_squad.clear()
	var ids := Save.squad()
	for i in ids.size():
		var holder := Node3D.new()
		holder.position = SQUAD_SPOTS[i]
		add_child(holder)
		holder.rotation.y = 0.15 * (1 - i)
		var parts := Squads.build(ids[i], holder)
		parts["holder"] = holder
		Squads.aim_ahead(parts)
		var id: String = ids[i]
		var unlocked := Save.unit_unlocked(id)
		var tag := "%s  Lv %d" % [GameData.UNITS[id].short, Save.unit_level(id)] if unlocked else "%s  (locked)" % GameData.UNITS[id].short
		var height: float = float(GameData.UNITS[id].get("bar_y", 1.1)) + 0.35
		parts["label"] = _label3d(tag, 22, Color.WHITE if unlocked else Color("c4c1d6"))
		(parts.label as Label3D).position = SQUAD_SPOTS[i] + Vector3(0, height, 0)
		if not unlocked:
			holder.scale = Vector3.ONE * 0.85
		_squad.append(parts)


func _build_avatar() -> void:
	_avatar = Commander.new()
	_avatar.name = "Avatar"
	_avatar.position = START_SPOT
	_avatar.bounds_x = Vector2(-PLAZA_RADIUS, PLAZA_RADIUS)
	_avatar.bounds_z = Vector2(-PLAZA_RADIUS, PLAZA_RADIUS)
	_avatar.max_radius = PLAZA_RADIUS - 0.4
	var blockers := [[BASE_SPOT, 1.9]]
	for p in EGG_SPOTS:
		blockers.append([p, 1.05])
	for p in SQUAD_SPOTS:
		blockers.append([p, 0.55])
	_avatar.blockers = blockers
	add_child(_avatar)
	_avatar.dress(false)
	_avatar.face(PI)
	_avatar.spawn_pets(Save.equipped_pets(), 1.1)


func _label3d(text: String, size: int, color: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UIKit.font()
	l.font_size = size
	l.outline_size = 12
	l.pixel_size = 0.01
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = color
	l.outline_modulate = UIKit.NAVY
	l.render_priority = 3
	l.outline_render_priority = 2
	add_child(l)
	return l


func _place_camera(blend: float) -> void:
	var focus: Vector3 = _avatar.position * Vector3(1, 0, 1) * 0.55 + Vector3(0, 0, -1.6)
	var target: Vector3 = focus + CAMERA_OFFSET
	_camera.position = _camera.position.lerp(target, blend)
	_camera.look_at(_camera.position - CAMERA_OFFSET + Vector3(0, 0.9, 0))


# --- Loop ----------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_time += delta
	_place_camera(1.0 - exp(-5.0 * delta))
	(_portal.get_node("Swirl") as Node3D).rotation.z -= delta * 1.6
	for s in _spots:
		if s.kind == "egg":
			var egg := (s.node as Node3D).get_node("Egg") as Node3D
			egg.rotation.y += delta * 0.8
			egg.position.y = 0.88 + sin(_time * 2.0 + float(s.pos.z)) * 0.04
	_cheer_timer -= delta
	if _cheer_timer <= 0.0 and not _squad.is_empty() and not _busy:
		_cheer_timer = randf_range(1.5, 3.5)
		var pick: Dictionary = _squad[randi() % _squad.size()]
		(pick.axo as AxolotlRig).cheer()
	_update_prompt()
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast.modulate.a = clampf(_toast_time * 2.0, 0.0, 1.0)


func _update_prompt() -> void:
	var best: Dictionary = {}
	var best_d := REACH
	for s in _spots:
		var d := Vector2(_avatar.position.x - s.pos.x, _avatar.position.z - s.pos.z).length()
		if s.kind == "egg":
			d -= 1.0
		if d < best_d:
			best = s
			best_d = d
	if best != _near:
		_near = best
		_fill_prompt()
	_prompt.visible = not _near.is_empty() and not _panels.is_open()


func _fill_prompt() -> void:
	if _near.is_empty():
		return
	_prompt.pivot_offset = _prompt.size * 0.5
	_prompt.scale = Vector2(0.85, 0.85)
	_prompt.create_tween().tween_property(_prompt, "scale", Vector2.ONE, 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _near.kind == "portal":
		_prompt_icon.kind = "crab"
		_prompt_icon.tint = Color(0, 0, 0, 0)
		_prompt_title.text = "[E]  Battle!"
		_prompt_sub.text = "%s  -  pick a stage" % Save.era_info().name
		_prompt_button.text = "Enter"
	else:
		var egg: Dictionary = GameData.EGGS[_near.id]
		_prompt_icon.kind = "egg"
		_prompt_icon.tint = egg.shell
		_prompt_title.text = "[E]  Hatch a %s" % egg.name
		var odds := []
		for r in egg.odds:
			odds.append("%s %d%%" % [r, egg.odds[r]])
		_prompt_sub.text = "  ".join(odds)
		_prompt_button.text = "Hatch (free)" if Save.free_eggs(_near.id) > 0 else "Hatch  %d %s" % [
			GameData.egg_price(_near.id, Save.era()), "Gems" if egg.currency == "gems" else "Coins"]
	_prompt_icon.queue_redraw()


func _interact() -> void:
	if _near.is_empty() or _busy or _panels.is_open():
		return
	if _near.kind == "portal":
		_panels.open("stages")
	else:
		_hatch(_near.id)


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		if event is InputEventJoypadButton and event.pressed and (event as InputEventJoypadButton).button_index == JOY_BUTTON_X:
			_interact()
		return
	match (event as InputEventKey).physical_keycode:
		KEY_E, KEY_ENTER:
			_interact()
		KEY_ESCAPE:
			if _panels.is_open():
				_panels.close()


# --- Hatching & evolving ---------------------------------------------------------------------------

## The machine's egg wobbles, pops, and the new pet hops out in front of you.
func _hatch(egg_id: String) -> void:
	if _busy:
		return
	var egg_info: Dictionary = GameData.EGGS[egg_id]
	if not Save.can_hatch(egg_id):
		_toast_text("Not enough %s for a %s!" % ["Gems" if egg_info.currency == "gems" else "Coins", egg_info.name])
		return
	var pet := Save.hatch_egg(egg_id)
	if pet.is_empty():
		return
	_busy = true
	_panels.busy = true
	var info: Dictionary = GameData.PETS[pet.id]
	var spot: Vector3 = EGG_SPOTS[GameData.EGG_ORDER.find(egg_id)]
	var at := spot + (Vector3(0, 0, 1.0) - spot).normalized() * 1.7
	_avatar.face(atan2(at.x - _avatar.position.x, at.z - _avatar.position.z))
	var egg := Models.egg(egg_info.shell, egg_info.spots)
	egg.position = at
	egg.scale = Vector3.ONE * 1.3
	add_child(egg)
	var tw := create_tween()
	for i in 7:
		tw.tween_property(egg, "rotation:z", 0.28 if i % 2 == 0 else -0.28, 0.08 + i * 0.015)
	tw.tween_property(egg, "scale", Vector3(1.6, 1.0, 1.6), 0.12)
	tw.tween_callback(func():
		BurstEffect.spawn(self, at + Vector3(0, 0.4, 0), 0.9, BurstEffect.BOOM_COLORS, 0.5)
		FX.sparkles(self, at + Vector3(0, 0.5, 0), GameData.RARITY_COLORS[info.rarity], 14 if info.rarity in ["Legendary", "Mythic"] else 10, 1.0)
		egg.queue_free()
		var critter := Models.pet(pet.id)
		critter.position = at + Vector3(0, 0.2, 0)
		critter.target_yaw = atan2(_camera.position.x - at.x, _camera.position.z - at.z)
		critter.scale = Vector3.ONE * 2.0
		add_child(critter)
		critter.cheer()
		_toast_text("You hatched %s %s %s!" % ["an" if String(info.rarity)[0] in "AEIOU" else "a", info.rarity, info.name])
		get_tree().create_timer(2.2).timeout.connect(func():
			if is_instance_valid(critter):
				critter.queue_free()
			_avatar.spawn_pets(Save.equipped_pets(), 1.1)
			_busy = false
			_panels.busy = false
			_refresh()))


## Everyone glows, spins and pops into bubbles, then the next era loads in.
func _play_evolve() -> void:
	if _busy or not Save.can_evolve():
		return
	_busy = true
	_panels.busy = true
	for parts in _squad:
		var holder: Node3D = parts.holder
		var tw := holder.create_tween()
		tw.tween_property(holder, "scale", Vector3(1.3, 0.7, 1.3), 0.25)
		tw.parallel().tween_property(holder, "rotation:y", holder.rotation.y + TAU * 2.0, 1.0)
		tw.tween_property(holder, "scale", Vector3(0.6, 1.6, 0.6), 0.35)
		tw.tween_callback(func():
			BurstEffect.spawn(self, holder.position + Vector3(0, 0.6, 0), 1.0, BurstEffect.BUBBLE_COLORS, 0.6)
			FX.sparkles(self, holder.position + Vector3(0, 0.8, 0), Color("fff2a8"), 10, 1.0)
			holder.visible = false)
	_avatar.rig.cheer()
	_toast_text("Evolving...")
	Save.evolve()
	Save.just_evolved = true
	get_tree().create_timer(1.8).timeout.connect(func(): get_tree().change_scene_to_file(LOBBY_SCENE))


func _start_battle(stage: int) -> void:
	if _busy:
		return
	Save.selected_stage = stage
	get_tree().change_scene_to_file(BATTLE_SCENE)


# --- UI ---------------------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_ui = Control.new()
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.theme = UIKit.theme()
	layer.add_child(_ui)

	var title := UIKit.hud_label("Axolotl Defense", 40)
	title.position = Vector2(22, 8)
	_ui.add_child(title)
	var era := Save.era_info()
	var era_label := UIKit.hud_label("Era %d  -  %s  (%s)" % [Save.era() + 1, era.name, era.tag], 17, UIKit.SAND)
	era_label.position = Vector2(26, 58)
	_ui.add_child(era_label)
	var wallet := UIKit.hbox(10)
	wallet.position = Vector2(22, 90)
	wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(wallet)
	_coins_c = UIKit.counter("coin", 130)
	wallet.add_child(_coins_c.root)
	_gems_c = UIKit.counter("gem", 100)
	wallet.add_child(_gems_c.root)

	# Top-centre: how far through the era you are.
	var prog := PanelContainer.new()
	prog.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.88), 99, UIKit.NAVY, 3, 12, 4))
	prog.set_anchors_preset(Control.PRESET_CENTER_TOP)
	prog.grow_horizontal = Control.GROW_DIRECTION_BOTH
	prog.offset_top = 12
	prog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(prog)
	var prow := UIKit.hbox(8)
	prog.add_child(prow)
	prow.add_child(Icon.make("axo", 30))
	var bar := SegmentBar.new()
	bar.segments = GameData.STAGES_PER_ERA
	bar.custom_minimum_size = Vector2(170, 18)
	bar.fill = UIKit.MINT
	bar.value = float(GameData.STAGES_PER_ERA) if Save.is_final_era() else float(Save.cleared())
	bar.glow = Save.can_evolve()
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prow.add_child(bar)
	prow.add_child(UIKit.label("Evolve ready!" if Save.can_evolve() else ("Endless" if Save.is_final_era() else "%d / %d stages" % [Save.cleared(), GameData.STAGES_PER_ERA]), 14, UIKit.MUTED))

	_panels = HubPanels.new()
	_ui.add_child(_panels)
	_panels.changed.connect(_refresh)
	_panels.message.connect(_toast_text)
	_panels.evolve_requested.connect(_play_evolve)
	_panels.stage_chosen.connect(_start_battle)

	# Bottom-centre: the "press E" prompt near a machine or the portal.
	_prompt = PanelContainer.new()
	_prompt.add_theme_stylebox_override("panel", UIKit.box(Color(1, 0.98, 0.95, 0.95), 22, UIKit.NAVY, 3, 12, 5))
	_prompt.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt.offset_bottom = -22
	_prompt.visible = false
	_ui.add_child(_prompt)
	var ph := UIKit.hbox(10)
	_prompt.add_child(ph)
	_prompt_icon = Icon.make("egg", 52)
	ph.add_child(_prompt_icon)
	var pv := UIKit.vbox(0)
	pv.custom_minimum_size = Vector2(270, 0)
	ph.add_child(pv)
	_prompt_title = UIKit.label("", 19, UIKit.PINK_DARK)
	pv.add_child(_prompt_title)
	_prompt_sub = UIKit.label("", 12, UIKit.MUTED)
	pv.add_child(_prompt_sub)
	_prompt_button = UIKit.button("Hatch", UIKit.AQUA_DARK, 16, Vector2(150, 50))
	_prompt_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt_button.pressed.connect(_interact)
	ph.add_child(_prompt_button)

	# Bottom-right: jump straight into the next stage.
	_play_button = UIKit.button("", UIKit.SAND_DARK, 22, Vector2(230, 64))
	_play_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_play_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_play_button.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_play_button.offset_right = -22
	_play_button.offset_bottom = -22
	_play_button.pressed.connect(func(): _start_battle(Save.next_stage()))
	_ui.add_child(_play_button)

	var hint := UIKit.hud_label("WASD move  -  Space jump  -  E use", 14)
	hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.offset_left = 22
	hint.offset_bottom = -22
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.add_child(hint)

	_toast = UIKit.hud_label("", 24)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 70
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	_ui.add_child(_toast)


func _toast_text(text: String) -> void:
	_toast.text = text
	_toast_time = 3.2


## Wallet, machine price tags, portal sign, squad tags and pets after any change.
func _refresh() -> void:
	_coins_c.value.text = HubPanels._short(Save.coins())
	_gems_c.value.text = str(Save.gems())
	_play_button.text = "Battle!  Stage %d" % (Save.next_stage() + 1)
	for s in _spots:
		var label: Label3D = s.label
		if s.kind == "portal":
			label.text = "BATTLE\nStage %d" % (Save.next_stage() + 1)
		else:
			var egg: Dictionary = GameData.EGGS[s.id]
			var free := Save.free_eggs(s.id)
			label.text = "%s\n%s" % [egg.name, "FREE x%d" % free if free > 0 else "%d %s" % [
				GameData.egg_price(s.id, Save.era()), "Gems" if egg.currency == "gems" else "Coins"]]
			label.modulate = Color("9cefc4") if free > 0 else Color.WHITE
	for i in _squad.size():
		var id: String = Save.squad()[i]
		var label: Label3D = _squad[i].label
		var unlocked := Save.unit_unlocked(id)
		label.text = "%s  Lv %d" % [GameData.UNITS[id].short, Save.unit_level(id)] if unlocked else "%s  (locked)" % GameData.UNITS[id].short
		label.modulate = Color.WHITE if unlocked else Color("c4c1d6")
		(_squad[i].holder as Node3D).scale = Vector3.ONE * (1.0 if unlocked else 0.85)
	_avatar.spawn_pets(Save.equipped_pets(), 1.1)
	_fill_prompt()
