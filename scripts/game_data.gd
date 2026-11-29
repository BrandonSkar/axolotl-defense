class_name GameData
## Every tunable number for Axolotl Defense, in one place.
##
## A battle is fought across an open stretch of sea floor (see Arena): your base
## sits at the deep end, the enemy base on the shore. Both sides send waves of
## units across the field until one base shatters, while you run around as the
## commander axolotl and slap enemies yourself.

# --- Battlefield ---------------------------------------------------------------------------

const BASE_RADIUS := 1.7
## New units appear this far out from the edge of their base.
const SPAWN_GAP := 0.9
## New units fan out up to this angle (radians) either side of the way to the enemy.
const SPAWN_SPREAD := 0.95

# --- Commander (your avatar) ---------------------------------------------------------------

## Slap damage before upgrades (scaled by the era like unit stats).
const CLICK_BASE := 3.0
## Each Click Damage level adds this much of the base.
const CLICK_PER_LEVEL := 0.25
## How close (along the ground) an enemy must be to slap it.
const CLICK_RANGE := 2.6
const CLICK_COOLDOWN := 0.25

# --- Worm economy (in battle) ------------------------------------------------------------

const BASE_WORM_RATE := 1.0          # worms per second at Worm Farm level 1
const WORM_RATE_MULT := 1.4          # each level multiplies the rate (1.0 -> 1.4 -> 1.96 ...)
const WORM_UPGRADE_BASE := 15        # first upgrade costs 15 worms
const WORM_UPGRADE_SCALE := 1.35     # ... then 20, 27, 36, 49 ...
const WORM_LEVEL_MAX := 10
const START_WORMS := 25              # enough to upgrade once and still send a fighter

# --- Combat ------------------------------------------------------------------------------

const CRIT_CHANCE := 0.08
const CRIT_MULT := 2.0
const BASE_PLAYER_HP := 1000.0
## Seconds without fighting or being hit before a regenerating unit starts healing.
const REGEN_DELAY := 3.0
## A new wave (a burst of enemies and a banner) arrives this often.
const WAVE_TIME := 30.0

# --- Eras & evolving -----------------------------------------------------------------------

const STAGES_PER_ERA := 6
## Gems for evolving to the next era.
const EVOLVE_GEMS := 25
## Unit health/damage per era, and enemy power per era. Units start every era
## at level 1, so each new roster is a little behind the new enemies until you
## level it up with Coins.
const ERA_UNIT_POWER := [1.0, 2.6, 7.0, 19.0]
const ERA_ENEMY_POWER := [1.0, 4.2, 18.0, 50.0]
## Enemy health/damage growth per stage inside an era.
const STAGE_GROWTH := 0.12
## Pet slots per era: evolving unlocks one more.
const PET_SLOTS := [3, 4, 5, 6]

## Eras in evolution order. Colours tint the water, sand, backdrop and enemies.
const ERAS := [
	{
		"id": "pond", "name": "Prehistoric Pond", "tag": "Stone Age",
		"blurb": "Muddy reeds, fossil shells and very old, very grumpy crayfish.",
		"water": Color("5fae9c"), "deep": Color("2d6a6e"), "shallow": Color("a8e0c4"), "fog": Color("6fbaa8"),
		"floor": Color("c4a878"), "sand": Color("ead7a0"),
		"crab": [Color("b7895c"), Color("8e6544")], "fish": [Color("a9b3a0"), Color("7d8c76")],
		"puffer": [Color("9aa36a"), Color("6e7a46")], "squid": [Color("c7a3b7"), Color("9a7090")],
		"glow": false, "eyes": Color("2b1631"), "hat": "",
		"player_base": "cave", "base_name": "Stone Cave", "enemy_base": "fortress",
		"fortress": Color("8b7a66"), "accent": Color("d9b98a"), "boss_name": "Trilo-King",
	},
	{
		"id": "medieval", "name": "Sunken Kingdom", "tag": "Medieval Age",
		"blurb": "Mossy towers, royal banners and crab knights in tiny tin helmets.",
		"water": Color("3fb6d4"), "deep": Color("1f6f9a"), "shallow": Color("a6f0ec"), "fog": Color("62c8e0"),
		"floor": Color("d9c49a"), "sand": Color("f4e2b4"),
		"crab": [Color("ff6b5e"), Color("e04848")], "fish": [Color("b48cff"), Color("8a62e0")],
		"puffer": [Color("ffd25c"), Color("e0a83a")], "squid": [Color("ff9ec8"), Color("d9709e")],
		"glow": false, "eyes": Color("2b1631"), "hat": "knight",
		"player_base": "castle", "base_name": "Coral Castle", "enemy_base": "fortress",
		"fortress": Color("9a94a8"), "accent": Color("ffd25c"), "boss_name": "Sir Pinchalot",
	},
	{
		"id": "aquarium", "name": "Modern Aquarium Base", "tag": "Modern / Military Age",
		"blurb": "Plastic plants, bubbling air-stones and a crab navy in a mechanical submarine.",
		"water": Color("58b8e8"), "deep": Color("2c5f9e"), "shallow": Color("b8ecff"), "fog": Color("7cc8ee"),
		"floor": Color("9d8cc8"), "sand": Color("c7b9e8"),
		"crab": [Color("ff8f6b"), Color("d9604a")], "fish": [Color("7fd6ff"), Color("3fa0d9")],
		"puffer": [Color("ffb0d8"), Color("e07ab0")], "squid": [Color("b8f0a0"), Color("7fc070")],
		"glow": false, "eyes": Color("2b1631"), "hat": "army",
		"player_base": "tank", "base_name": "Glass Tank HQ", "enemy_base": "submarine",
		"fortress": Color("8f9bb8"), "accent": Color("ffd25c"), "boss_name": "Sub-Commander Pinch",
	},
	{
		"id": "cyber", "name": "Neon Future Trench", "tag": "Sci-Fi / Future Age",
		"blurb": "Glowing trenches, neon kelp and robo-critters from the abyss.",
		"water": Color("3a3f96"), "deep": Color("161a4a"), "shallow": Color("6a6fd0"), "fog": Color("4a54a8"),
		"floor": Color("3d3f6e"), "sand": Color("5a5c96"),
		"crab": [Color("9fb4d9"), Color("6f86b8")], "fish": [Color("ff7ad9"), Color("c24fae")],
		"puffer": [Color("7fffd4"), Color("3fbfa0")], "squid": [Color("c39bff"), Color("8a62e0")],
		"glow": true, "eyes": Color("3ff0ff"), "hat": "antenna",
		"player_base": "neon_tank", "base_name": "Neon Tank Citadel", "enemy_base": "trench",
		"fortress": Color("4a4f80"), "accent": Color("3ff0ff"), "boss_name": "Mecha-Crab 9000",
	},
]

# --- Units --------------------------------------------------------------------------------

const SLOTS := ["melee", "ranged", "heavy"]
const SLOT_NAMES := {"melee": "Cheap Melee", "ranged": "Ranged", "heavy": "Heavy / Tank"}

## Each era's roster, in dock order (keys 1-3). The first unit is free; the
## 2nd and 3rd are unlocked with Coins.
const ERA_SQUADS := [
	["cave", "slinger", "dino"],
	["squire", "archer", "knight"],
	["trooper", "bazooka", "tank"],
	["cyber", "plasma", "mecha"],
]

## Coins to unlock each dock slot (times the era's coin multiplier).
const UNLOCK_COST := [0, 150, 600]
## Coins for a unit's first level-up, per slot; each level costs LEVEL_COST_SCALE x more.
const LEVEL_COST := [30, 45, 70]
const LEVEL_COST_SCALE := 1.2
const UNIT_LEVEL_MAX := 25
## Health and damage gained per unit level (level 1 = +0%).
const UNIT_LEVEL_BONUS := 0.1

## hp/damage below are era-1 values; ERA_UNIT_POWER scales them for later eras.
## attack: swing (melee hit), throw (lobbed by hand), shoot (gun, bow or launcher),
## tank (the mini tank's turret fires), mech (twin hydro-lasers).
const UNITS := {
	# Era 1: Prehistoric / Stone Age
	"cave": {
		"name": "Cave Axolotl", "short": "Cave Lotl", "era": 0, "slot": "melee", "cost": 10, "cooldown": 2.0,
		"hp": 72.0, "damage": 10.0, "range": 0.55, "speed": 1.5, "interval": 0.9, "knockbacks": 2,
		"attack": "swing", "crit_text": "BONK!", "morph": "wild", "gear": ["bone_club", "bone_hair"], "scale": 0.85,
		"desc": "Bonks enemies with a big bone club. Cheap, brave and a bit muddy.",
	},
	"slinger": {
		"name": "Pebble-Slinger Axolotl", "short": "Pebble-Slinger", "era": 0, "slot": "ranged", "cost": 35, "cooldown": 4.0,
		"hp": 42.0, "damage": 13.0, "range": 4.2, "speed": 1.25, "interval": 1.5, "knockbacks": 1,
		"attack": "throw", "projectile": "pebble", "crit_text": "CLONK!", "morph": "leucistic", "gear": ["leaf_band"], "scale": 0.85,
		"desc": "Hurls river rocks from behind the front line. Squishy, so keep it covered!",
	},
	"dino": {
		"name": "Dino-Rider Axolotl", "short": "Dino-Rider", "era": 0, "slot": "heavy", "cost": 100, "cooldown": 8.0,
		"hp": 470.0, "damage": 28.0, "range": 0.95, "speed": 0.75, "interval": 1.7, "knockbacks": 3,
		"attack": "swing", "area": true, "crit_text": "CHOMP!", "morph": "copper", "gear": ["bone_club"],
		"mount": "dino", "mount_scale": 1.0, "scale": 1.0, "bar_y": 2.25,
		"desc": "Rides a stompy mini T-rex into battle. Flattens whole groups.",
	},
	# Era 2: Medieval Age
	"squire": {
		"name": "Squire Axolotl", "short": "Squire", "era": 1, "slot": "melee", "cost": 10, "cooldown": 2.0,
		"hp": 80.0, "damage": 10.0, "range": 0.6, "speed": 1.55, "interval": 0.85, "knockbacks": 2,
		"attack": "swing", "crit_text": "CLANG!", "morph": "leucistic", "gear": ["wood_sword", "shell_shield"], "scale": 0.85,
		"desc": "A wooden sword, a scallop-shell shield and a LOT of enthusiasm.",
	},
	"archer": {
		"name": "Archer Axolotl", "short": "Archer", "era": 1, "slot": "ranged", "cost": 35, "cooldown": 4.0,
		"hp": 46.0, "damage": 15.0, "range": 5.0, "speed": 1.3, "interval": 1.5, "knockbacks": 1,
		"attack": "shoot", "projectile": "arrow", "crit_text": "THWIP!", "morph": "lavender",
		"gear": ["coral_bow", "archer_hood"], "scale": 0.85,
		"desc": "Looses arrows from a bow carved out of pink coral. Never misses (mostly).",
	},
	"knight": {
		"name": "Knight Axolotl", "short": "Knight", "era": 1, "slot": "heavy", "cost": 100, "cooldown": 8.0,
		"hp": 520.0, "damage": 30.0, "range": 1.0, "speed": 0.65, "interval": 1.8, "knockbacks": 3,
		"attack": "swing", "area": true, "crit_text": "JOUST!", "morph": "golden",
		"gear": ["lance", "knight_helmet", "shell_armor"], "scale": 1.15, "bar_y": 1.6,
		"desc": "Clanks forward in heavy shell armour and skewers enemies with a lance.",
	},
	# Era 3: Modern / Military Age
	"trooper": {
		"name": "Trooper Axolotl", "short": "Trooper", "era": 2, "slot": "melee", "cost": 10, "cooldown": 2.0,
		"hp": 78.0, "damage": 11.0, "range": 1.4, "speed": 1.6, "interval": 0.85, "knockbacks": 2,
		"attack": "shoot", "projectile": "bullet", "crit_text": "BLAM!", "morph": "wild",
		"gear": ["rifle", "combat_helmet"], "scale": 0.85,
		"desc": "Combat helmet, bubble rifle, zero fear. Holds the front line up close.",
	},
	"bazooka": {
		"name": "Bazooka Axolotl", "short": "Bazooka", "era": 2, "slot": "ranged", "cost": 35, "cooldown": 4.0,
		"hp": 44.0, "damage": 21.0, "range": 5.2, "speed": 1.2, "interval": 2.4, "knockbacks": 1,
		"attack": "shoot", "projectile": "rocket", "splash": 1.4, "crit_text": "KA-BOOM!", "morph": "melanoid",
		"gear": ["bazooka", "combat_helmet"], "scale": 0.85,
		"desc": "Shoulder rocket launcher. Splashes everything near the target.",
	},
	"tank": {
		"name": "Tank-Commander Axolotl", "short": "Tank-Commander", "era": 2, "slot": "heavy", "cost": 100, "cooldown": 8.0,
		"hp": 540.0, "damage": 28.0, "range": 4.4, "speed": 0.6, "interval": 2.6, "knockbacks": 3,
		"attack": "tank", "projectile": "shell", "splash": 1.4, "crit_text": "KA-BLAM!", "morph": "golden",
		"gear": ["cap"], "mount": "tank", "mount_scale": 1.0, "scale": 0.7, "bar_y": 1.75,
		"desc": "Drives a mini armoured tank and lobs explosive shells over the front line.",
	},
	# Era 4: Sci-Fi / Future Age
	"cyber": {
		"name": "Cyber Axolotl", "short": "Cyber Lotl", "era": 3, "slot": "melee", "cost": 10, "cooldown": 2.0,
		"hp": 80.0, "damage": 7.5, "range": 0.6, "speed": 2.4, "interval": 0.45, "knockbacks": 2,
		"attack": "swing", "dash": true, "crit_text": "SHING!",
		"morph": "holo", "gear": ["plasma_blade", "visor"], "scale": 0.85,
		"desc": "Dashes in with a humming laser blade and slices very, very fast.",
	},
	"plasma": {
		"name": "Plasma-Blaster Axolotl", "short": "Plasma-Blaster", "era": 3, "slot": "ranged", "cost": 35, "cooldown": 4.0,
		"hp": 52.0, "damage": 18.0, "range": 5.6, "speed": 1.3, "interval": 1.4, "knockbacks": 1,
		"attack": "shoot", "projectile": "plasma", "crit_text": "ZZAP!",
		"morph": "gfp", "gear": ["energy_cannon", "antenna"], "scale": 0.85,
		"desc": "Hefts an energy cannon that fires glowing balls of plasma.",
	},
	"mecha": {
		"name": "Mecha-Axolotl", "short": "Mecha-Axolotl", "era": 3, "slot": "heavy", "cost": 100, "cooldown": 8.0,
		"hp": 540.0, "damage": 20.0, "range": 4.2, "speed": 0.6, "interval": 1.8, "knockbacks": 3,
		"attack": "mech", "beam_color": Color("6ff8ff"), "crit_text": "KRAKA-ZAP!",
		"morph": "cyber", "gear": [], "mount": "mech", "mount_scale": 1.15, "scale": 0.6, "bar_y": 2.3,
		"desc": "Pilots a giant glass-domed hydro-mech with twin water lasers.",
	},
}

# --- Enemies --------------------------------------------------------------------------------

## Era-1 stage-1 values, scaled by stage() for everything later. coins = drop on defeat.
const ENEMIES := {
	"crab": {"name": "Grumpy Crab", "hp": 44.0, "damage": 5.0, "range": 0.55, "speed": 1.0,
		"interval": 1.1, "knockbacks": 1, "coins": 2, "model": "crab", "scale": 0.85},
	"fish": {"name": "Snappy Fish", "hp": 26.0, "damage": 4.5, "range": 0.5, "speed": 2.1,
		"interval": 0.8, "knockbacks": 1, "coins": 2, "model": "fish", "scale": 0.85},
	"puffer": {"name": "Spiky Puffer", "hp": 210.0, "damage": 12.0, "range": 0.8, "speed": 0.55,
		"interval": 1.8, "knockbacks": 2, "coins": 7, "model": "puffer", "scale": 0.9},
	"squid": {"name": "Inky Squid", "hp": 40.0, "damage": 7.0, "range": 4.0, "speed": 0.9,
		"interval": 1.9, "knockbacks": 1, "coins": 4, "model": "squid", "scale": 0.85, "projectile": "ink"},
	"boss": {"name": "Boss", "hp": 1500.0, "damage": 30.0, "range": 1.1, "speed": 0.5,
		"interval": 2.2, "knockbacks": 4, "coins": 60, "model": "crab", "scale": 1.9, "area": true, "boss": true},
}

# --- Permanent upgrades (Coins) -------------------------------------------------------------

const UPGRADES := {
	"food": {"name": "Food Production", "desc": "Every battle starts with faster Worm generation", "base_cost": 50, "scale": 1.28, "max": 30},
	"base": {"name": "Base Health", "desc": "More health for your home base", "base_cost": 40, "scale": 1.25, "max": 30},
	"click": {"name": "Click Damage", "desc": "Harder slaps when you click enemies", "base_cost": 35, "scale": 1.24, "max": 40},
}
const UPGRADE_ORDER := ["food", "base", "click"]
## Food Production: worms per second x (1 + this x level).
const FOOD_PER_LEVEL := 0.05
## Base Health: + this x level.
const BASE_PER_LEVEL := 0.1

# --- Eggs & pets ----------------------------------------------------------------------------

const RARITIES := ["Common", "Rare", "Epic", "Legendary", "Mythic"]
const RARITY_COLORS := {
	"Common": Color("a9c4cf"), "Rare": Color("6fb8ff"), "Epic": Color("c27dff"), "Legendary": Color("ffc23d"),
	"Mythic": Color("ff6fb0"),
}
## Coin eggs get pricier in later eras (times the era's coin multiplier).
const EGGS := {
	"pond": {"name": "Pond Egg", "price": 250, "currency": "coins", "shell": Color("fff1d6"), "spots": Color("c9b48a"),
		"odds": {"Common": 70, "Rare": 25, "Epic": 5}},
	"coral": {"name": "Coral Egg", "price": 1500, "currency": "coins", "shell": Color("ffc4d6"), "spots": Color("ff7a8a"),
		"odds": {"Common": 15, "Rare": 45, "Epic": 32, "Legendary": 7, "Mythic": 1}},
	"mythic": {"name": "Mythic Egg", "price": 60, "currency": "gems", "shell": Color("c9b3ff"), "spots": Color("fff2a8"),
		"odds": {"Rare": 10, "Epic": 50, "Legendary": 34, "Mythic": 6}},
}
const EGG_ORDER := ["pond", "coral", "mythic"]
## Pet bonuses (fractions, 0.1 = +10%): health = axolotl health, damage = unit damage,
## base = base health, coins = bonus Coins.
const PET_STATS := ["health", "damage", "base", "coins"]
const PET_STAT_NAMES := {"health": "Axolotl Health", "damage": "Unit Damage", "base": "Base Health", "coins": "Coins"}
const PETS := {
	# Common
	"pond_tadpole": {"name": "Pond Tadpole", "rarity": "Common", "model": "tadpole", "coins": 0.10,
		"colors": [Color("6f7a5a"), Color("a9b38a")]},
	"baby_frog": {"name": "Baby Frog", "rarity": "Common", "model": "frog", "health": 0.10,
		"colors": [Color("7fcf6a"), Color("4f9a4a")]},
	"pebble_snail": {"name": "Baby Pebble Snail", "rarity": "Common", "model": "snail", "damage": 0.08,
		"colors": [Color("b9a58a"), Color("e0d0b8")]},
	"ghost_shrimp": {"name": "Ghost Shrimp", "rarity": "Common", "model": "shrimp", "base": 0.12,
		"colors": [Color("d9eef2"), Color("a9cfd8")]},
	# Rare
	"snapping_turtle": {"name": "Snapping Turtle", "rarity": "Rare", "model": "turtle", "base": 0.25, "health": 0.10,
		"colors": [Color("5f7a4a"), Color("8fae6a")]},
	"cherry_shrimp": {"name": "Cherry Shrimp", "rarity": "Rare", "model": "shrimp", "damage": 0.2,
		"colors": [Color("ff5a6e"), Color("d93a52")]},
	"speckled_tadpole": {"name": "Speckled Tadpole", "rarity": "Rare", "model": "tadpole", "coins": 0.25,
		"colors": [Color("e0a878"), Color("ffe0b8")]},
	"tree_frog": {"name": "Tree Frog", "rarity": "Rare", "model": "frog", "health": 0.22,
		"colors": [Color("5fe0a0"), Color("ff7a5a")]},
	"mystery_snail": {"name": "Mystery Snail", "rarity": "Rare", "model": "snail", "coins": 0.12, "damage": 0.12,
		"colors": [Color("f2c14e"), Color("c9a37a")]},
	# Epic
	"pufferfish": {"name": "Pufferfish", "rarity": "Epic", "model": "puffer", "damage": 0.35, "health": 0.15,
		"colors": [Color("ffd25c"), Color("ff9f5a")]},
	"glow_tadpole": {"name": "Glow Tadpole", "rarity": "Epic", "model": "tadpole", "coins": 0.3, "damage": 0.25,
		"colors": [Color("7fffd4"), Color("e0fff4")]},
	"coral_shrimp": {"name": "Coral Shrimp", "rarity": "Epic", "model": "shrimp", "coins": 0.2, "damage": 0.3,
		"colors": [Color("ff9e6e"), Color("ffd0a0")]},
	"rainbow_snail": {"name": "Rainbow Snail", "rarity": "Epic", "model": "snail", "health": 0.3, "base": 0.3,
		"colors": [Color("c39bff"), Color("ffc0e0")]},
	# Legendary
	"golden_turtle": {"name": "Golden Turtle", "rarity": "Legendary", "model": "turtle", "base": 0.8, "health": 0.4,
		"colors": [Color("ffcf4a"), Color("ffe9a0")]},
	"crystal_shrimp": {"name": "Crystal Shrimp", "rarity": "Legendary", "model": "shrimp", "damage": 0.9,
		"colors": [Color("bff4ff"), Color("ffffff")]},
	"golden_tadpole": {"name": "Golden Tadpole", "rarity": "Legendary", "model": "tadpole", "coins": 1.2,
		"colors": [Color("ffd84a"), Color("fff2b0")]},
	"pearl_snail": {"name": "Pearl Snail", "rarity": "Legendary", "model": "snail", "coins": 0.5, "base": 0.6,
		"colors": [Color("f4eefc"), Color("ffd8ec")]},
	# Mythic
	"axolotl_spirit": {"name": "Axolotl Spirit", "rarity": "Mythic", "model": "spirit",
		"health": 0.8, "damage": 0.8, "base": 0.8, "coins": 0.8, "colors": [Color("bff6ff"), Color("ff9fd8")]},
	"abyss_puffer": {"name": "Abyss Puffer", "rarity": "Mythic", "model": "puffer", "damage": 1.6, "health": 0.6,
		"colors": [Color("6a5acd"), Color("3ff0ff")]},
}

# --- Quests (repeatable) ---------------------------------------------------------------------

## stat = Save stats key. Each claim raises the goal by `grow` (and the Coin reward
## by 25%). A quest pays some mix of coins, gems and a free egg.
const QUESTS := [
	{"id": "defeat", "name": "Crab Cracker", "desc": "Defeat %d enemies", "stat": "kills", "goal": 40, "grow": 20, "coins": 120, "gems": 1},
	{"id": "spawn", "name": "Rally the Troops", "desc": "Spawn %d axolotls", "stat": "deployed", "goal": 30, "grow": 15, "coins": 100, "gems": 1},
	{"id": "clear", "name": "Stage Sweeper", "desc": "Clear %d stages", "stat": "wins", "goal": 2, "grow": 1, "coins": 80, "egg": "pond"},
	{"id": "slap", "name": "Slap Happy", "desc": "Slap enemies %d times", "stat": "slaps", "goal": 60, "grow": 30, "coins": 80, "gems": 2},
	{"id": "farm", "name": "Worm Wrangler", "desc": "Upgrade the Worm Farm %d times", "stat": "worm_upgrades", "goal": 8, "grow": 4, "coins": 90},
	{"id": "boss", "name": "Boss Buster", "desc": "Defeat %d bosses", "stat": "bosses", "goal": 1, "grow": 1, "gems": 5},
	{"id": "hatch", "name": "Egg Collector", "desc": "Hatch %d eggs", "stat": "hatched", "goal": 3, "grow": 2, "gems": 3},
]

# --- Shop & codes ----------------------------------------------------------------------------

## Gems for Coins (times the era's coin multiplier) or eggs.
const SHOP := [
	{"id": "pouch", "name": "Coin Pouch", "gems": 10, "coins": 600},
	{"id": "chest", "name": "Treasure Chest", "gems": 40, "coins": 3000},
	{"id": "voucher", "name": "Coral Egg", "gems": 25, "egg": "coral"},
]
## Redeemable once each (typed in the Codes panel, any case).
const CODES := {
	"AXOLOTL": {"gems": 25},
	"BLOOP": {"coins": 500},
	"WIGGLE": {"egg": "pond"},
	"MYTHIC": {"egg": "mythic"},
}


# --- Formulas --------------------------------------------------------------------------------

static func last_era() -> int:
	return ERAS.size() - 1


## Worms per second at a Worm Farm level (1-based), before Food Production.
static func worm_rate(level: int) -> float:
	return BASE_WORM_RATE * pow(WORM_RATE_MULT, level - 1)


## Worms needed to go from `level` to level + 1 (15 -> 20 -> 27 -> 36 ...).
static func worm_upgrade_cost(level: int) -> int:
	return int(WORM_UPGRADE_BASE * pow(WORM_UPGRADE_SCALE, level - 1))


static func upgrade_cost(id: String, level: int) -> int:
	var info: Dictionary = UPGRADES[id]
	return int(round(info.base_cost * pow(info.scale, level)))


## Coin rewards and coin prices grow with each era.
static func era_coin_mult(era: int) -> float:
	return 1.0 + 0.75 * era


## Slap damage at a Click Damage level in an era.
static func click_damage(level: int, era: int) -> float:
	return CLICK_BASE * float(ERA_UNIT_POWER[era]) * (1.0 + CLICK_PER_LEVEL * level)


static func pet_slots(era: int) -> int:
	return int(PET_SLOTS[clampi(era, 0, PET_SLOTS.size() - 1)])


static func is_boss_stage(index: int) -> bool:
	return index == STAGES_PER_ERA - 1 or (index >= STAGES_PER_ERA and (index + 1) % 3 == 0)


## Settings for one stage. In the last era the stages never end.
static func stage(era: int, index: int) -> Dictionary:
	var boss := is_boss_stage(index)
	var pool := {
		"crab": 10.0,
		"fish": 2.0 + index * 1.2,
		"puffer": 0.0 if index < 1 else 1.0 + index * 0.6,
		"squid": 0.0 if index < 2 else 1.5 + index * 0.5,
	}
	return {
		"era": era,
		"index": index,
		"title": "Stage %d" % (index + 1),
		"power": float(ERA_ENEMY_POWER[era]) * (1.0 + STAGE_GROWTH * index),
		"enemy_base_hp": (700.0 + 170.0 * index) * float(ERA_ENEMY_POWER[era]),
		"first_spawn": maxf(10.0 - index * 0.6, 5.0),
		"spawn_start": maxf(8.5 - 0.5 * index, 4.5),
		"spawn_min": maxf(2.9 - 0.15 * index, 1.5),
		"ramp_time": 170.0,
		"group_chance": minf(0.06 + 0.035 * index, 0.4),
		"pool": pool,
		"boss": boss,
		"clear_coins": int((40 + 14 * index) * era_coin_mult(era)),
		"first_clear_gems": 10 if boss else 2,
	}


## Which dock slot (0-2) a unit fills.
static func slot_index(id: String) -> int:
	return SLOTS.find(UNITS[id].slot)


static func unlock_cost(id: String) -> int:
	return int(round(UNLOCK_COST[slot_index(id)] * era_coin_mult(int(UNITS[id].era))))


## Coins to go from `level` to level + 1.
static func level_cost(id: String, level: int) -> int:
	var base: float = LEVEL_COST[slot_index(id)]
	return int(round(base * pow(LEVEL_COST_SCALE, level - 1) * era_coin_mult(int(UNITS[id].era))))


static func level_mult(level: int) -> float:
	return 1.0 + UNIT_LEVEL_BONUS * (level - 1)


## A unit's stats for its era at a level (before pets).
static func unit_stats(id: String, level := 1) -> Dictionary:
	var s: Dictionary = UNITS[id].duplicate(true)
	var power: float = float(ERA_UNIT_POWER[int(s.era)]) * level_mult(level)
	s.hp = float(s.hp) * power
	s.damage = float(s.damage) * power
	return s


static func egg_price(egg_id: String, era: int) -> int:
	var egg: Dictionary = EGGS[egg_id]
	if egg.currency == "coins":
		return int(round(float(egg.price) * era_coin_mult(era)))
	return int(egg.price)


## Pet bonuses grow 50% per fusion tier.
static func pet_bonus(pet_id: String, level: int, stat: String) -> float:
	return float(PETS[pet_id].get(stat, 0.0)) * (1.0 + 0.5 * (level - 1))


static func pets_of_rarity(rarity: String) -> Array:
	var out := []
	for id in PETS:
		if PETS[id].rarity == rarity:
			out.append(id)
	return out


static func quest_goal(quest: Dictionary, level: int) -> int:
	return int(quest.goal) + int(quest.grow) * level


static func quest_coins(quest: Dictionary, level: int, era: int) -> int:
	return int(round(float(quest.get("coins", 0)) * (1.0 + 0.25 * level) * era_coin_mult(era)))
