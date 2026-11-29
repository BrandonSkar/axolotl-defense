class_name HubPanels
extends Control
## The sidebars (Pets, Quests, Upgrades on the left; Evolve, Shop, Codes on the
## right) and the pop-up windows they open. Shared by the lobby and battles, so
## you can level units, buy upgrades and claim quests in the middle of a fight.

## Something was bought, claimed, redeemed or equipped (refresh the HUD).
signal changed
## The Evolve button was pressed (the host plays the animation and evolves).
signal evolve_requested
## A stage was picked in the lobby's stage window.
signal stage_chosen(index: int)
## A line for the host's toast.
signal message(text: String)

const LEFT := [["pets", "Pets", "paw", Color("ff9fc6")], ["quests", "Quests", "scroll", Color("f2b440")],
	["upgrades", "Upgrades", "up", Color("33c483")]]
const RIGHT := [["evolve", "Evolve", "axo", Color("a98bff")], ["shop", "Shop", "bag", Color("2fb5c2")],
	["codes", "Codes", "ticket", Color("ff8a80")]]
const TITLES := {"pets": "Pets", "quests": "Quests", "upgrades": "Upgrades", "evolve": "Evolve",
	"shop": "Shop", "codes": "Codes", "stages": "Choose a Stage"}
const STAT_ICONS := {"health": "heart", "damage": "fist", "base": "shell", "coins": "coin"}
const UPGRADE_ICONS := {"food": "worm", "base": "shell", "click": "fist"}

var in_battle := false
## The host is busy animating (hatching, evolving): buttons that start one are off.
var busy := false
var current := ""

var _side := {}            # id -> {"button": Button, "badge": Label, "color": Color}
var _shade: ColorRect
var _panel: PanelContainer
var _title: Label
var _title_icon: Icon
var _scroll: ScrollContainer
var _content: VBoxContainer
var _code_note: Label
var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_sidebar(LEFT, true)
	_build_sidebar(RIGHT, false)
	_build_window()
	refresh_badges()


func _process(delta: float) -> void:
	_t += delta / maxf(Engine.time_scale, 0.01)
	var evolve: Button = _side.evolve.button
	if Save.can_evolve():
		evolve.pivot_offset = evolve.size * 0.5
		evolve.scale = Vector2.ONE * (1.0 + sin(_t * 6.0) * 0.06)
	else:
		evolve.scale = Vector2.ONE


# --- Opening and closing ------------------------------------------------------------------

func is_open() -> bool:
	return current != ""


func toggle(id: String) -> void:
	if current == id:
		close()
	else:
		open(id)


func open(id: String) -> void:
	current = id
	_shade.visible = true
	_scroll.custom_minimum_size = Vector2(590, clampf(get_viewport_rect().size.y - 190.0, 220.0, 620.0))
	_render()
	_panel.pivot_offset = _panel.size * 0.5
	_panel.scale = Vector2(0.85, 0.85)
	_panel.create_tween().tween_property(_panel, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	refresh_badges()


func close() -> void:
	current = ""
	_shade.visible = false
	get_viewport().gui_release_focus()
	refresh_badges()


## Re-draws the open window (after a purchase) and the sidebar badges.
func refresh() -> void:
	if is_open():
		var keep := _scroll.scroll_vertical
		_render()
		_scroll.set_deferred("scroll_vertical", keep)
	refresh_badges()


func refresh_badges() -> void:
	for id in _side:
		var s: Dictionary = _side[id]
		UIKit.tint_button(s.button, (s.color as Color).darkened(0.25) if id == current else s.color)
	_set_badge("quests", Save.claimable_quests())
	_set_badge("pets", Save.free_egg_total())
	_set_badge("evolve", 1 if Save.can_evolve() else 0, "!")
	var affordable := 0
	for id in Save.squad():
		if not Save.unit_unlocked(id):
			affordable += 1 if Save.coins() >= GameData.unlock_cost(id) else 0
		elif Save.unit_level(id) < GameData.UNIT_LEVEL_MAX and Save.coins() >= GameData.level_cost(id, Save.unit_level(id)):
			affordable += 1
	_set_badge("upgrades", affordable, "+")


func _set_badge(id: String, count: int, text := "") -> void:
	var badge: Label = _side[id].badge
	badge.visible = count > 0
	badge.text = text if text != "" else str(count)


# --- Building ------------------------------------------------------------------------------

func _build_sidebar(list: Array, left: bool) -> void:
	var box := UIKit.vbox(10)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if left:
		box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
		box.offset_left = 12
	else:
		box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
		box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		box.offset_right = -12
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(box)
	for spec in list:
		var id: String = spec[0]
		var b := UIKit.button("", spec[3], 13, Vector2(84, 78))
		b.tooltip_text = spec[1]
		b.pressed.connect(toggle.bind(id))
		box.add_child(b)
		var v := UIKit.vbox(0)
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(v)
		var icon := Icon.make(spec[2], 40)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(icon)
		var l := UIKit.hud_label(spec[1], 14)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
		var badge := UIKit.label("", 13, Color.WHITE)
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_theme_stylebox_override("normal", UIKit.box(Color("ff4f7a"), 99, UIKit.NAVY, 2, 0))
		badge.position = Vector2(62, -8)
		badge.size = Vector2(28, 28)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = false
		b.add_child(badge)
		_side[id] = {"button": b, "badge": badge, "color": spec[3]}


func _build_window() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(0.1, 0.1, 0.25, 0.35)
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.visible = false
	_shade.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(_shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.add_child(center)
	_panel = UIKit.panel()
	center.add_child(_panel)
	var v := UIKit.vbox(10)
	_panel.add_child(v)
	var head := UIKit.hbox(8)
	v.add_child(head)
	_title_icon = Icon.make("paw", 40)
	head.add_child(_title_icon)
	_title = UIKit.label("", 28, UIKit.PINK_DARK)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_title)
	var x := UIKit.button("X", UIKit.CORAL, 20, Vector2(48, 44))
	x.tooltip_text = "Close (Esc)"
	x.pressed.connect(close)
	head.add_child(x)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(_scroll)
	_content = UIKit.vbox(10)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_content)


func _render() -> void:
	for child in _content.get_children():
		child.queue_free()
	_title.text = TITLES.get(current, current.capitalize())
	var icons := {"pets": "paw", "quests": "scroll", "upgrades": "up", "evolve": "axo", "shop": "bag", "codes": "ticket", "stages": "crab"}
	_title_icon.kind = icons.get(current, "axo")
	_title_icon.queue_redraw()
	match current:
		"pets":
			_pets()
		"quests":
			_quests()
		"upgrades":
			_upgrades()
		"evolve":
			_evolve()
		"shop":
			_shop()
		"codes":
			_codes()
		"stages":
			_stages()


func _after_change(text := "") -> void:
	if text != "":
		message.emit(text)
	refresh()
	changed.emit()


# --- Small helpers -----------------------------------------------------------------------------

func _card(color := Color(1, 1, 1, 0.8)) -> VBoxContainer:
	var p := UIKit.panel(color, UIKit.NAVY, 18, 4)
	_content.add_child(p)
	var v := UIKit.vbox(6)
	p.add_child(v)
	return v


func _wrap(text: String, size := 15, color := UIKit.INK, width := 520.0) -> Label:
	var l := UIKit.label(text, size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


func _icon_row(icon: String, text: String, size := 16, color := UIKit.INK) -> HBoxContainer:
	var h := UIKit.hbox(4)
	h.add_child(Icon.make(icon, size + 10))
	h.add_child(UIKit.label(text, size, color))
	return h


func _section(text: String) -> void:
	var l := UIKit.hud_label(text, 20, UIKit.SAND)
	_content.add_child(l)


## A bubbly buy button: "Label  (icon) price".
func _buy_button(text: String, icon: String, price: int, color: Color, enabled: bool, on_press: Callable, width := 0.0) -> Button:
	var b := UIKit.button("", color, 16, Vector2(width, 44))
	b.disabled = not enabled
	b.pressed.connect(on_press)
	var inner := UIKit.hbox(5)
	inner.alignment = BoxContainer.ALIGNMENT_CENTER
	inner.set_anchors_preset(Control.PRESET_FULL_RECT)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_child(UIKit.hud_label(text, 16))
	if price >= 0:
		inner.add_child(Icon.make(icon, 26))
		inner.add_child(UIKit.hud_label(_short(price), 16))
	b.add_child(inner)
	return b


func _reward_row(reward: Dictionary, size := 15) -> HBoxContainer:
	var row := UIKit.hbox(10)
	if int(reward.get("coins", 0)) > 0:
		row.add_child(_icon_row("coin", "+%s" % _short(int(reward.coins)), size, UIKit.MUTED))
	if int(reward.get("gems", 0)) > 0:
		row.add_child(_icon_row("gem", "+%d" % int(reward.gems), size, UIKit.MUTED))
	if String(reward.get("egg", "")) != "":
		var egg: Dictionary = GameData.EGGS[reward.egg]
		var h := UIKit.hbox(4)
		h.add_child(Icon.make("egg", size + 10, egg.shell))
		h.add_child(UIKit.label(egg.name, size, UIKit.MUTED))
		row.add_child(h)
	return row


static func _short(n: int) -> String:
	if n >= 1000000:
		return "%.1fM" % (n / 1000000.0)
	if n >= 10000:
		return "%.1fK" % (n / 1000.0)
	return str(n)


# --- Pets ---------------------------------------------------------------------------------------

func _pets() -> void:
	var top := _card()
	top.add_child(_wrap("Equipped pets follow you around and boost your whole army. Fuse 3 identical pets into a stronger tier.", 14, UIKit.MUTED))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	top.add_child(grid)
	for stat in GameData.PET_STATS:
		grid.add_child(_icon_row(STAT_ICONS[stat], "+%d%% %s" % [roundi(Save.pet_total(stat) * 100.0), GameData.PET_STAT_NAMES[stat]], 15, UIKit.AQUA_DARK))
	top.add_child(UIKit.label("Equipped %d / %d pet slots  (evolve for more)" % [mini(Save.data.equipped.size(), Save.pet_slots()), Save.pet_slots()], 14, UIKit.MUTED))
	if Save.free_egg_total() > 0:
		var eggs := []
		for egg_id in GameData.EGG_ORDER:
			if Save.free_eggs(egg_id) > 0:
				eggs.append("%d %s%s" % [Save.free_eggs(egg_id), GameData.EGGS[egg_id].name, "s" if Save.free_eggs(egg_id) > 1 else ""])
		top.add_child(_wrap("Free eggs waiting: %s. Hatch them at the egg machines in the lobby!" % ", ".join(eggs), 14, UIKit.PINK_DARK))

	var groups := {}
	for pet in Save.data.pets:
		var key := "%s|%d" % [pet.id, int(pet.level)]
		if not groups.has(key):
			groups[key] = []
		groups[key].append(pet)
	if groups.is_empty():
		_content.add_child(_wrap("No pets yet. Walk up to an egg machine in the lobby to hatch one!", 16, UIKit.CREAM))
		return
	var keys := groups.keys()
	keys.sort_custom(func(a, b):
		var ra := GameData.RARITIES.find(GameData.PETS[a.split("|")[0]].rarity)
		var rb := GameData.RARITIES.find(GameData.PETS[b.split("|")[0]].rarity)
		return ra > rb if ra != rb else a < b)
	for key in keys:
		_pet_card(groups[key])


func _pet_card(list: Array) -> void:
	var first: Dictionary = list[0]
	var info: Dictionary = GameData.PETS[first.id]
	var level := int(first.level)
	var equipped := 0
	for pet in list:
		if int(pet.uid) in Save.data.equipped:
			equipped += 1
	var rarity_col: Color = GameData.RARITY_COLORS[info.rarity]
	var v := _card(Color(1, 1, 1, 0.85) if equipped == 0 else Color(0.9, 1.0, 0.95, 0.9))
	var row := UIKit.hbox(10)
	v.add_child(row)
	row.add_child(Portrait.of_pet(first.id, 72.0))
	var col := UIKit.vbox(3)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var head := UIKit.hbox(8)
	col.add_child(head)
	head.add_child(UIKit.label("%s  Tier %d" % [info.name, level], 17, UIKit.INK))
	head.add_child(UIKit.label(info.rarity, 14, rarity_col.darkened(0.25)))
	head.add_child(UIKit.label("x%d" % list.size(), 15, UIKit.MUTED))
	var bonus := []
	for stat in GameData.PET_STATS:
		var amount := GameData.pet_bonus(first.id, level, stat)
		if amount > 0.0:
			bonus.append("+%d%% %s" % [roundi(amount * 100.0), GameData.PET_STAT_NAMES[stat]])
	col.add_child(_wrap("  ".join(bonus) + ("   (equipped %d)" % equipped if equipped > 0 else ""), 13, UIKit.AQUA_DARK, 380.0))
	var buttons := UIKit.hbox(6)
	col.add_child(buttons)
	var unequipped := list.filter(func(p): return not (int(p.uid) in Save.data.equipped))
	var eq := UIKit.button("Equip", UIKit.AQUA_DARK, 14, Vector2(90, 36))
	eq.disabled = unequipped.is_empty() or Save.data.equipped.size() >= Save.pet_slots()
	eq.pressed.connect(func():
		Save.toggle_equip(int(unequipped[0].uid))
		_after_change())
	buttons.add_child(eq)
	var uneq := UIKit.button("Unequip", UIKit.CORAL, 14, Vector2(100, 36))
	uneq.disabled = equipped == 0
	uneq.pressed.connect(func():
		for pet in list:
			if int(pet.uid) in Save.data.equipped:
				Save.toggle_equip(int(pet.uid))
				break
		_after_change())
	buttons.add_child(uneq)
	var fuse := UIKit.button("Fuse 3 > Tier %d" % (level + 1), UIKit.LAVENDER.darkened(0.2), 14, Vector2(140, 36))
	fuse.disabled = list.size() < 3
	fuse.pressed.connect(func():
		var fused := Save.fuse(first.id, level)
		if not fused.is_empty():
			_after_change("Fused into a Tier %d %s!" % [int(fused.level), info.name]))
	buttons.add_child(fuse)


# --- Quests -------------------------------------------------------------------------------------

func _quests() -> void:
	var intro := _card(Color(1, 1, 1, 0.6))
	intro.add_child(_wrap("Quests repeat forever: every claim raises the goal and the reward.", 14, UIKit.MUTED))
	for quest in GameData.QUESTS:
		var v := _card()
		var goal := Save.quest_goal(quest)
		var have := Save.quest_progress(quest)
		var head := UIKit.hbox(8)
		v.add_child(head)
		var n := UIKit.label(quest.name, 18, UIKit.PINK_DARK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(n)
		head.add_child(UIKit.label("Round %d" % (Save.quest_level(quest) + 1), 14, UIKit.MUTED))
		v.add_child(_wrap(quest.desc % goal, 15))
		var bar := UIKit.bar(UIKit.MINT, 16)
		bar.value = minf(float(have) / float(goal), 1.0) * 100.0
		v.add_child(bar)
		var row := UIKit.hbox(8)
		v.add_child(row)
		var count := UIKit.label("%d / %d" % [mini(have, goal), goal], 14, UIKit.MUTED)
		row.add_child(count)
		var reward := _reward_row(Save.quest_reward(quest), 14)
		reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reward.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_child(reward)
		var b := UIKit.button("Claim", UIKit.SAND_DARK, 15, Vector2(100, 36))
		b.disabled = not Save.quest_done(quest)
		b.pressed.connect(func():
			var got := Save.claim_quest(quest)
			if not got.is_empty():
				_after_change("%s! %s" % [quest.name, Save.reward_text(got)]))
		row.add_child(b)
		if Save.quest_done(quest):
			b.pivot_offset = Vector2(50, 18)
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "scale", Vector2(1.06, 1.06), 0.4).set_trans(Tween.TRANS_SINE)
			tw.tween_property(b, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_SINE)


# --- Upgrades: roster unlocks/levels and permanent stats ------------------------------------------

func _upgrades() -> void:
	_section("%s squad" % Save.era_info().tag)
	for id in Save.squad():
		_unit_card(id)
	_section("Permanent upgrades")
	_content.add_child(_wrap("Kept forever, even after you evolve.", 14, UIKit.CREAM))
	for id in GameData.UPGRADE_ORDER:
		_upgrade_card(id)


func _unit_card(id: String) -> void:
	var info: Dictionary = GameData.UNITS[id]
	var level := Save.unit_level(id)
	var unlocked := level >= 1
	var v := _card(Color(1, 1, 1, 0.85) if unlocked else Color(0.88, 0.87, 0.94, 0.85))
	var row := UIKit.hbox(10)
	v.add_child(row)
	var pic := Portrait.of_unit(id, 96.0, false)
	if not unlocked:
		pic.modulate = Color(0.45, 0.45, 0.6, 0.9)
	row.add_child(pic)
	var col := UIKit.vbox(2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var head := UIKit.hbox(8)
	col.add_child(head)
	var name_label := UIKit.label(info.name, 18, UIKit.PINK_DARK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	head.add_child(UIKit.label("Lv %d / %d" % [level, GameData.UNIT_LEVEL_MAX] if unlocked else "Locked", 15, UIKit.MUTED))
	col.add_child(UIKit.label("%s  -  %d worms" % [GameData.SLOT_NAMES[info.slot], int(info.cost)], 13, UIKit.AQUA_DARK))
	col.add_child(_wrap(info.desc, 13, UIKit.INK, 360.0))
	var now := Save.unit_stats(id)
	if unlocked and level < GameData.UNIT_LEVEL_MAX:
		var mult := GameData.level_mult(level + 1) / GameData.level_mult(level)
		col.add_child(UIKit.label("HP %d > %d   Damage %d > %d" % [now.hp, float(now.hp) * mult, now.damage, float(now.damage) * mult], 13, UIKit.MUTED))
	else:
		col.add_child(UIKit.label("HP %d   Damage %d" % [now.hp, now.damage], 13, UIKit.MUTED))
	if not unlocked:
		var cost := GameData.unlock_cost(id)
		v.add_child(_buy_button("Unlock", "coin", cost, UIKit.SAND_DARK, Save.coins() >= cost, func():
			if Save.unlock_unit(id):
				_after_change("%s unlocked!" % info.name)))
	elif level >= GameData.UNIT_LEVEL_MAX:
		v.add_child(UIKit.label("Max level!", 16, UIKit.MINT_DARK))
	else:
		var cost := GameData.level_cost(id, level)
		v.add_child(_buy_button("Level up", "coin", cost, UIKit.AQUA_DARK, Save.coins() >= cost, func():
			if Save.level_up_unit(id):
				_after_change("%s reached level %d!" % [info.short, Save.unit_level(id)])))


func _upgrade_card(id: String) -> void:
	var info: Dictionary = GameData.UPGRADES[id]
	var level := Save.upgrade_level(id)
	var v := _card()
	var head := UIKit.hbox(8)
	v.add_child(head)
	head.add_child(Icon.make(UPGRADE_ICONS[id], 34))
	var name_label := UIKit.label(info.name, 19, UIKit.PINK_DARK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	head.add_child(UIKit.label("Lv %d / %d" % [level, info.max], 15, UIKit.MUTED))
	v.add_child(_wrap(info.desc, 14))
	v.add_child(_wrap(_upgrade_effect(id, level), 14, UIKit.AQUA_DARK))
	if level >= int(info.max):
		v.add_child(UIKit.label("Maxed out!", 16, UIKit.MINT_DARK))
		return
	var cost := GameData.upgrade_cost(id, level)
	v.add_child(_buy_button("Upgrade", "coin", cost, UIKit.AQUA_DARK, Save.coins() >= cost, func():
		if Save.buy_upgrade(id):
			_after_change("%s upgraded!" % info.name)))


func _upgrade_effect(id: String, level: int) -> String:
	match id:
		"food":
			return "Worms per second x%.2f  >  x%.2f" % [Save.worm_multiplier(level), Save.worm_multiplier(level + 1)]
		"base":
			return "Base health %d  >  %d" % [Save.base_hp(level), Save.base_hp(level + 1)]
		"click":
			return "Slap damage %d  >  %d" % [roundi(Save.click_damage(level)), roundi(Save.click_damage(level + 1))]
	return ""


# --- Evolve -------------------------------------------------------------------------------------------

func _evolve() -> void:
	var era := Save.era_info()
	var v := _card()
	var head := UIKit.hbox(8)
	v.add_child(head)
	head.add_child(Icon.make("axo", 44))
	var hv := UIKit.vbox(0)
	head.add_child(hv)
	hv.add_child(UIKit.label("Era %d: %s" % [Save.era() + 1, era.name], 22, UIKit.PINK_DARK))
	hv.add_child(UIKit.label(era.tag, 14, UIKit.MUTED))
	var prog := UIKit.hbox(8)
	v.add_child(prog)
	var bar := SegmentBar.new()
	bar.segments = GameData.STAGES_PER_ERA
	bar.custom_minimum_size = Vector2(260, 20)
	bar.fill = UIKit.MINT
	bar.value = float(GameData.STAGES_PER_ERA) if Save.is_final_era() else float(Save.cleared())
	bar.glow = Save.can_evolve()
	prog.add_child(bar)
	prog.add_child(UIKit.label("Endless depths" if Save.is_final_era() else "%d / %d stages" % [mini(Save.cleared(), GameData.STAGES_PER_ERA), GameData.STAGES_PER_ERA], 15, UIKit.MUTED))
	if Save.is_final_era():
		var f := _card(Color(1, 0.97, 0.88, 0.85))
		f.add_child(UIKit.label("Apex Axolotl", 20, UIKit.PINK_DARK))
		f.add_child(_wrap("You've evolved all the way to the final era. The stages here never end - how deep can you go?", 15))
		return
	var next_index := Save.era() + 1
	var next: Dictionary = GameData.ERAS[next_index]
	var m := _card(Color(1, 0.97, 0.88, 0.9))
	m.add_child(UIKit.label("Next: %s  (%s)" % [next.name, next.tag], 19, UIKit.PINK_DARK))
	var preview := UIKit.hbox(6)
	m.add_child(preview)
	for id in GameData.ERA_SQUADS[next_index]:
		var col := UIKit.vbox(0)
		var pic := Portrait.of_unit(id, 92.0, false)
		if not Save.can_evolve():
			pic.modulate = Color(0.4, 0.4, 0.55, 0.85)
		col.add_child(pic)
		var n := UIKit.label(GameData.UNITS[id].short, 12, UIKit.MUTED)
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		n.custom_minimum_size = Vector2(110, 0)
		col.add_child(n)
		preview.add_child(col)
	for line in ["A stronger roster: " + ", ".join(GameData.ERA_SQUADS[next_index].map(func(id): return GameData.UNITS[id].name)),
			"Your base becomes the %s" % next.base_name,
			"Pet slots %d  >  %d" % [GameData.pet_slots(Save.era()), GameData.pet_slots(next_index)],
			"+%d Gems" % GameData.EVOLVE_GEMS]:
		m.add_child(_wrap("- " + line, 14, UIKit.INK))
	m.add_child(_wrap("Stage progress resets. Coins, permanent upgrades and pets stay.", 13, UIKit.MUTED))
	var can_go := Save.can_evolve()
	var label := "Clear all %d stages to evolve" % GameData.STAGES_PER_ERA
	if can_go:
		label = "Evolve! (ends this battle)" if in_battle else "Evolve!"
	var go := UIKit.button(label, UIKit.SAND_DARK, 20, Vector2(0, 54))
	go.disabled = not can_go or busy
	go.pressed.connect(func():
		close()
		evolve_requested.emit())
	m.add_child(go)
	if can_go:
		go.pivot_offset = Vector2(270, 27)
		var tw := go.create_tween().set_loops()
		tw.tween_property(go, "scale", Vector2(1.04, 1.04), 0.4).set_trans(Tween.TRANS_SINE)
		tw.tween_property(go, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_SINE)


# --- Shop & codes ----------------------------------------------------------------------------------------

func _shop() -> void:
	var intro := _card(Color(1, 1, 1, 0.6))
	intro.add_child(_icon_row("gem", "You have %d Gems. Earn more from quests, bosses, first clears and codes." % Save.gems(), 14, UIKit.MUTED))
	for item in GameData.SHOP:
		var v := _card()
		var row := UIKit.hbox(10)
		v.add_child(row)
		var reward := Save.shop_reward(item)
		var egg_id: String = reward.get("egg", "")
		row.add_child(Icon.make("egg" if egg_id != "" else ("bag" if int(item.gems) >= 40 else "coin"), 54,
			GameData.EGGS[egg_id].shell if egg_id != "" else Color(0, 0, 0, 0)))
		var col := UIKit.vbox(2)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(col)
		col.add_child(UIKit.label(item.name, 19, UIKit.PINK_DARK))
		if egg_id != "":
			col.add_child(_wrap("A free %s to hatch at the egg machines." % GameData.EGGS[egg_id].name, 14, UIKit.MUTED, 300.0))
		else:
			col.add_child(_icon_row("coin", "+%s Coins" % _short(int(reward.coins)), 15, UIKit.MUTED))
		row.add_child(_buy_button("", "gem", int(item.gems), UIKit.PINK_DARK, Save.gems() >= int(item.gems), func():
			var got := Save.buy_shop(item)
			if not got.is_empty():
				_after_change("Bought %s! %s" % [item.name, Save.reward_text(got)]), 120.0))


func _codes() -> void:
	var v := _card()
	v.add_child(UIKit.label("Redeem a code", 19, UIKit.PINK_DARK))
	v.add_child(_wrap("Codes give free Coins, Gems and eggs. Each one works once.", 14, UIKit.MUTED))
	var row := UIKit.hbox(8)
	v.add_child(row)
	var edit := LineEdit.new()
	edit.placeholder_text = "Type a code (try AXOLOTL)"
	edit.custom_minimum_size = Vector2(340, 46)
	edit.add_theme_font_size_override("font_size", 18)
	edit.add_theme_stylebox_override("normal", UIKit.box(Color.WHITE, 14, UIKit.NAVY, 3, 12))
	edit.add_theme_stylebox_override("focus", UIKit.box(Color.WHITE, 14, UIKit.AQUA_DARK, 3, 12))
	edit.add_theme_color_override("font_color", UIKit.INK)
	edit.add_theme_color_override("font_placeholder_color", UIKit.MUTED)
	row.add_child(edit)
	var go := UIKit.button("Redeem", UIKit.AQUA_DARK, 17, Vector2(120, 46))
	row.add_child(go)
	_code_note = UIKit.label("", 15, UIKit.MUTED)
	v.add_child(_code_note)
	var redeem := func():
		var got := Save.redeem_code(edit.text)
		if got.has("error"):
			_code_note.text = got.error
			_code_note.add_theme_color_override("font_color", UIKit.CORAL.darkened(0.2))
			return
		edit.text = ""
		message.emit("Code redeemed! %s" % Save.reward_text(got))
		changed.emit()
		refresh_badges()
		_code_note.text = "Redeemed! %s" % Save.reward_text(got)
		_code_note.add_theme_color_override("font_color", UIKit.MINT_DARK)
	go.pressed.connect(redeem)
	edit.text_submitted.connect(func(_t: String): redeem.call())
	if not Save.data.codes.is_empty():
		v.add_child(UIKit.label("Redeemed so far: %d" % Save.data.codes.size(), 13, UIKit.MUTED))


# --- Stage select (the lobby portal) -------------------------------------------------------------------

func _stages() -> void:
	var era := Save.era_info()
	var v := _card()
	v.add_child(UIKit.label("Era %d: %s" % [Save.era() + 1, era.name], 20, UIKit.PINK_DARK))
	v.add_child(_wrap(era.blurb, 14, UIKit.MUTED))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	for s in Save.stage_count():
		var cleared := s < Save.cleared()
		var boss := GameData.is_boss_stage(s)
		var next := s == Save.cleared()
		var tag := "Cleared" if cleared else ("BOSS" if boss else ("Play!" if next else "Locked"))
		var color := UIKit.MINT_DARK if cleared else (UIKit.CORAL if boss else UIKit.PINK)
		var b := UIKit.button("Stage %d\n%s" % [s + 1, tag], color, 15, Vector2(170, 58))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not Save.stage_unlocked(s) or busy
		b.pressed.connect(func():
			close()
			stage_chosen.emit(s))
		grid.add_child(b)
		if next and not b.disabled:
			b.pivot_offset = Vector2(85, 29)
			var tw := b.create_tween().set_loops()
			tw.tween_property(b, "scale", Vector2(1.04, 1.04), 0.5).set_trans(Tween.TRANS_SINE)
			tw.tween_property(b, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)
	if Save.can_evolve():
		v.add_child(_wrap("Every stage is cleared - open Evolve to move on to the next era!", 14, UIKit.PINK_DARK))
