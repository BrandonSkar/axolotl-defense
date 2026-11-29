class_name Save
## Persistent progress: Coins, Gems, the current era and how far through it you
## are, unit unlocks and levels, permanent upgrades, pets, free eggs, quests and
## redeemed codes. Static so every scene can read it without an autoload.

const PATH := "user://axolotl_defense_v2.json"
const VERSION := 3

static var data := {}
static var _loaded := false
## Stage picked in the lobby, read by the battle scene (not saved).
static var selected_stage := 0
## Set right after evolving so the lobby can celebrate (not saved).
static var just_evolved := false
## Tools (tools/balance_sim.gd) set this so they never touch the real save file.
static var read_only := false


static func defaults() -> Dictionary:
	return {
		"version": VERSION,
		"coins": 0,
		"gems": 0,
		"era": 0,                 # current era
		"cleared": 0,             # stages cleared in this era (next playable = this index)
		"upgrades": {"food": 0, "base": 0, "click": 0},
		"units": {},              # unit id -> level (missing/0 = locked; each era's first unit is free)
		"pets": [],               # [{"uid": int, "id": String, "level": int}]
		"equipped": [],           # uids
		"next_uid": 1,
		"free_eggs": {},          # egg id -> count (from quests and codes)
		"stats": {"kills": 0, "deployed": 0, "wins": 0, "bosses": 0, "metamorphs": 0, "crits": 0,
			"worm_upgrades": 0, "slaps": 0, "hatched": 0},
		"quests": {},             # quest id -> {"level": int, "base": int}
		"codes": [],              # redeemed codes
		"speed": 1,
	}


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	data = defaults()
	if not FileAccess.file_exists(PATH):
		return
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		apply(parsed)


## Loads a parsed save file into `data` (upgrading older versions first).
static func apply(parsed: Dictionary) -> void:
	data = defaults()
	if int(parsed.get("version", 2)) < VERSION:
		parsed = _migrate_v2(parsed)
	for key in parsed:
		if not data.has(key):
			continue
		if key in ["upgrades", "stats"] and parsed[key] is Dictionary:
			for sub in parsed[key]:
				if data[key].has(sub):
					data[key][sub] = parsed[key][sub]
		else:
			data[key] = parsed[key]
	# JSON numbers come back as floats; tidy up the ones used as ints.
	for key in ["coins", "gems", "era", "cleared", "next_uid", "speed"]:
		data[key] = int(data[key])
	for dict_key in ["upgrades", "stats", "units", "free_eggs"]:
		for key in data[dict_key]:
			data[dict_key][key] = int(data[dict_key][key])
	for id in data.quests:
		var q: Dictionary = data.quests[id]
		data.quests[id] = {"level": int(q.get("level", 0)), "base": int(q.get("base", 0))}
	var pets := []
	for pet in data.pets:
		if GameData.PETS.has(pet.id):
			pets.append({"uid": int(pet.uid), "id": pet.id, "level": int(pet.level)})
	data.pets = pets
	var eq: Array = []
	for uid in data.equipped:
		if not pet_by_uid(int(uid)).is_empty():
			eq.append(int(uid))
	data.equipped = eq
	data.era = clampi(data.era, 0, GameData.last_era())
	data.version = VERSION


## The tug-of-war save (Shells, Pearls, global attack/health upgrades) to this one:
## Shells become Coins, Pearls become Gems, and coins spent on upgrades that no
## longer exist are refunded.
static func _migrate_v2(old: Dictionary) -> Dictionary:
	var out := old.duplicate(true)
	out.coins = int(old.get("shells", 0))
	out.gems = int(old.get("pearls", 0))
	out.erase("shells")
	out.erase("pearls")
	var ups: Dictionary = old.get("upgrades", {})
	var refund_costs := {"attack": [25.0, 1.22], "health": [25.0, 1.22], "start_worms": [100.0, 1.4], "regen": [150.0, 1.9]}
	var refund := 0
	for id in refund_costs:
		for level in int(ups.get(id, 0)):
			refund += int(round(refund_costs[id][0] * pow(refund_costs[id][1], level)))
	out.coins = int(out.coins) + refund
	out.upgrades = {"food": 0, "base": int(ups.get("base", 0)), "click": 0}
	# Older pet ids that no longer exist are dropped in ensure_loaded().
	out.erase("quests_claimed")
	# Start the repeatable quests from today's totals.
	var quests := {}
	var stats: Dictionary = old.get("stats", {})
	for quest in GameData.QUESTS:
		quests[quest.id] = {"level": 0, "base": int(stats.get(quest.stat, 0))}
	out.quests = quests
	out.version = VERSION
	return out


static func save() -> void:
	if read_only:
		return
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data, "\t"))


static func reset() -> void:
	data = defaults()
	_loaded = true
	save()


# --- Currency -----------------------------------------------------------------------------

static func coins() -> int:
	return int(data.coins)


static func gems() -> int:
	return int(data.gems)


static func add_coins(amount: int) -> void:
	data.coins = coins() + amount


static func add_gems(amount: int) -> void:
	data.gems = gems() + amount


static func can_afford(amount: int, currency: String) -> bool:
	return (gems() if currency == "gems" else coins()) >= amount


static func spend(amount: int, currency: String) -> bool:
	if not can_afford(amount, currency):
		return false
	if currency == "gems":
		data.gems = gems() - amount
	else:
		data.coins = coins() - amount
	return true


# --- Eras, stages & evolving --------------------------------------------------------------

static func era() -> int:
	return int(data.era)


static func era_info() -> Dictionary:
	return GameData.ERAS[era()]


static func cleared() -> int:
	return int(data.cleared)


static func is_final_era() -> bool:
	return era() >= GameData.last_era()


## How many stages this era shows (the final era keeps going forever).
static func stage_count() -> int:
	if is_final_era():
		return maxi(GameData.STAGES_PER_ERA, cleared() + 1)
	return GameData.STAGES_PER_ERA


static func stage_unlocked(index: int) -> bool:
	return index <= cleared() and index < stage_count()


## The stage the lobby suggests: the next uncleared one.
static func next_stage() -> int:
	return mini(cleared(), stage_count() - 1)


## 0..1, how close you are to evolving into the next era.
static func evolve_progress() -> float:
	if is_final_era():
		return 1.0
	return clampf(float(cleared()) / GameData.STAGES_PER_ERA, 0.0, 1.0)


static func can_evolve() -> bool:
	return not is_final_era() and cleared() >= GameData.STAGES_PER_ERA


## Evolve: next era, stage progress resets, the roster becomes the new era's,
## the base changes and a pet slot opens.
static func evolve() -> bool:
	if not can_evolve():
		return false
	data.era = era() + 1
	data.cleared = 0
	add_gems(GameData.EVOLVE_GEMS)
	add_stat("metamorphs")
	save()
	return true


## Called by the battle when a stage is beaten. Returns true on a first clear.
static func record_clear(index: int) -> bool:
	if index == cleared():
		data.cleared = cleared() + 1
		return true
	return false


static func squad() -> Array:
	return GameData.ERA_SQUADS[era()]


# --- Units: unlocking and levels -----------------------------------------------------------

## 0 = still locked. Each era's first unit is always at least level 1.
static func unit_level(id: String) -> int:
	var level := int(data.units.get(id, 0))
	if GameData.slot_index(id) == 0:
		level = maxi(level, 1)
	return level


static func unit_unlocked(id: String) -> bool:
	return unit_level(id) >= 1


static func unlock_unit(id: String) -> bool:
	if unit_unlocked(id) or not spend(GameData.unlock_cost(id), "coins"):
		return false
	data.units[id] = 1
	save()
	return true


static func level_up_unit(id: String) -> bool:
	var level := unit_level(id)
	if level < 1 or level >= GameData.UNIT_LEVEL_MAX:
		return false
	if not spend(GameData.level_cost(id, level), "coins"):
		return false
	data.units[id] = level + 1
	save()
	return true


## A roster unit's battle stats with its level and pet bonuses applied.
static func unit_stats(id: String) -> Dictionary:
	var s := GameData.unit_stats(id, maxi(unit_level(id), 1))
	s.hp = float(s.hp) * health_multiplier()
	s.damage = float(s.damage) * damage_multiplier()
	return s


# --- Stats ---------------------------------------------------------------------------------

static func add_stat(key: String, amount := 1) -> void:
	data.stats[key] = int(data.stats.get(key, 0)) + amount


static func stat(key: String) -> int:
	if key == "era":
		return era()
	return int(data.stats.get(key, 0))


# --- Permanent upgrades & derived bonuses ------------------------------------------------------

static func upgrade_level(id: String) -> int:
	return int(data.upgrades.get(id, 0))


static func buy_upgrade(id: String) -> bool:
	var level := upgrade_level(id)
	if level >= int(GameData.UPGRADES[id].max):
		return false
	if not spend(GameData.upgrade_cost(id, level), "coins"):
		return false
	data.upgrades[id] = level + 1
	save()
	return true


static func damage_multiplier() -> float:
	return 1.0 + pet_total("damage")


static func health_multiplier() -> float:
	return 1.0 + pet_total("health")


static func coin_multiplier() -> float:
	return 1.0 + pet_total("coins")


## Food Production: multiplies every Worm Farm level's rate.
static func worm_multiplier(level := -1) -> float:
	if level < 0:
		level = upgrade_level("food")
	return 1.0 + GameData.FOOD_PER_LEVEL * level


static func base_hp(level := -1) -> float:
	if level < 0:
		level = upgrade_level("base")
	return GameData.BASE_PLAYER_HP * float(GameData.ERA_ENEMY_POWER[era()]) \
		* (1.0 + GameData.BASE_PER_LEVEL * level) * (1.0 + pet_total("base"))


static func click_damage(level := -1) -> float:
	if level < 0:
		level = upgrade_level("click")
	return GameData.click_damage(level, era())


# --- Eggs & pets -------------------------------------------------------------------------------

static func pet_by_uid(uid: int) -> Dictionary:
	for pet in data.pets:
		if int(pet.uid) == uid:
			return pet
	return {}


static func pet_slots() -> int:
	return GameData.pet_slots(era())


static func equipped_pets() -> Array:
	var out := []
	for uid in data.equipped:
		var pet := pet_by_uid(uid)
		if not pet.is_empty():
			out.append(pet)
		if out.size() >= pet_slots():
			break
	return out


static func pet_total(stat_name: String) -> float:
	var total := 0.0
	for pet in equipped_pets():
		total += GameData.pet_bonus(pet.id, int(pet.level), stat_name)
	return total


static func free_eggs(egg_id: String) -> int:
	return int(data.free_eggs.get(egg_id, 0))


static func free_egg_total() -> int:
	var n := 0
	for id in data.free_eggs:
		n += int(data.free_eggs[id])
	return n


static func add_free_egg(egg_id: String, count := 1) -> void:
	data.free_eggs[egg_id] = free_eggs(egg_id) + count


static func can_hatch(egg_id: String) -> bool:
	return free_eggs(egg_id) > 0 or can_afford(GameData.egg_price(egg_id, era()), GameData.EGGS[egg_id].currency)


## Hatches an egg (a free one if you have it, otherwise buys one). Returns the
## new pet ({} if you can't afford it).
static func hatch_egg(egg_id: String) -> Dictionary:
	var egg: Dictionary = GameData.EGGS[egg_id]
	if free_eggs(egg_id) > 0:
		data.free_eggs[egg_id] = free_eggs(egg_id) - 1
	elif not spend(GameData.egg_price(egg_id, era()), egg.currency):
		return {}
	var rarity := _roll_rarity(egg.odds)
	var choices := GameData.pets_of_rarity(rarity)
	var pet := {"uid": int(data.next_uid), "id": choices[randi() % choices.size()], "level": 1}
	data.next_uid = int(data.next_uid) + 1
	data.pets.append(pet)
	if data.equipped.size() < pet_slots():
		data.equipped.append(pet.uid)
	add_stat("hatched")
	save()
	return pet


static func _roll_rarity(odds: Dictionary) -> String:
	var total := 0.0
	for r in odds:
		total += float(odds[r])
	var roll := randf() * total
	for r in odds:
		roll -= float(odds[r])
		if roll <= 0.0:
			return r
	return odds.keys()[0]


static func toggle_equip(uid: int) -> void:
	if uid in data.equipped:
		data.equipped.erase(uid)
	elif data.equipped.size() < pet_slots():
		data.equipped.append(uid)
	save()


## Pets of the same kind and tier, ready to fuse.
static func fuse_group(pet_id: String, level: int) -> Array:
	var group := []
	for pet in data.pets:
		if pet.id == pet_id and int(pet.level) == level:
			group.append(pet)
	return group


## Fuses three identical pets into one of the next tier. Returns it (or {}).
static func fuse(pet_id: String, level: int) -> Dictionary:
	var group := fuse_group(pet_id, level)
	if group.size() < 3:
		return {}
	var was_equipped := false
	for i in 3:
		var pet: Dictionary = group[i]
		if pet.uid in data.equipped:
			was_equipped = true
			data.equipped.erase(pet.uid)
		data.pets.erase(pet)
	var fused := {"uid": int(data.next_uid), "id": pet_id, "level": level + 1}
	data.next_uid = int(data.next_uid) + 1
	data.pets.append(fused)
	if was_equipped or data.equipped.size() < pet_slots():
		data.equipped.append(fused.uid)
	save()
	return fused


# --- Quests (repeatable) ------------------------------------------------------------------------

static func _quest_state(quest: Dictionary) -> Dictionary:
	if not data.quests.has(quest.id):
		data.quests[quest.id] = {"level": 0, "base": 0}
	return data.quests[quest.id]


static func quest_level(quest: Dictionary) -> int:
	return int(_quest_state(quest).level)


static func quest_goal(quest: Dictionary) -> int:
	return GameData.quest_goal(quest, quest_level(quest))


static func quest_progress(quest: Dictionary) -> int:
	return maxi(stat(quest.stat) - int(_quest_state(quest).base), 0)


static func quest_done(quest: Dictionary) -> bool:
	return quest_progress(quest) >= quest_goal(quest)


## What claiming the quest right now pays: {coins, gems, egg}.
static func quest_reward(quest: Dictionary) -> Dictionary:
	return {
		"coins": GameData.quest_coins(quest, quest_level(quest), era()),
		"gems": int(quest.get("gems", 0)),
		"egg": quest.get("egg", ""),
	}


## Pays the reward and raises the goal. Returns the reward ({} if not done).
static func claim_quest(quest: Dictionary) -> Dictionary:
	if not quest_done(quest):
		return {}
	var reward := quest_reward(quest)
	var state := _quest_state(quest)
	state.base = int(state.base) + quest_goal(quest)
	state.level = int(state.level) + 1
	grant(reward)
	save()
	return reward


static func claimable_quests() -> int:
	var n := 0
	for quest in GameData.QUESTS:
		if quest_done(quest):
			n += 1
	return n


# --- Rewards, shop & codes ------------------------------------------------------------------------

## Adds {coins, gems, egg} to the wallet.
static func grant(reward: Dictionary) -> void:
	add_coins(int(reward.get("coins", 0)))
	add_gems(int(reward.get("gems", 0)))
	var egg: String = reward.get("egg", "")
	if egg != "":
		add_free_egg(egg)


## Short text for a reward: "+120 Coins, +1 Gem, +1 Pond Egg".
static func reward_text(reward: Dictionary) -> String:
	var parts := []
	if int(reward.get("coins", 0)) > 0:
		parts.append("+%d Coins" % int(reward.coins))
	if int(reward.get("gems", 0)) > 0:
		parts.append("+%d Gem%s" % [int(reward.gems), "" if int(reward.gems) == 1 else "s"])
	if String(reward.get("egg", "")) != "":
		parts.append("+1 %s" % GameData.EGGS[reward.egg].name)
	return ", ".join(parts)


static func shop_reward(item: Dictionary) -> Dictionary:
	return {"coins": int(round(float(item.get("coins", 0)) * GameData.era_coin_mult(era()))), "egg": item.get("egg", "")}


static func buy_shop(item: Dictionary) -> Dictionary:
	if not spend(int(item.gems), "gems"):
		return {}
	var reward := shop_reward(item)
	grant(reward)
	save()
	return reward


## Redeems a code. Returns the reward, or {"error": text}.
static func redeem_code(text: String) -> Dictionary:
	var code := text.strip_edges().to_upper()
	if code == "":
		return {"error": "Type a code first!"}
	if not GameData.CODES.has(code):
		return {"error": "That code doesn't exist."}
	if code in data.codes:
		return {"error": "You already redeemed that code."}
	data.codes.append(code)
	var reward: Dictionary = GameData.CODES[code]
	grant(reward)
	save()
	return reward
