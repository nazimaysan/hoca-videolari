class_name Store
extends RefCounted
## Coins, the shop catalogue, owned items and what is equipped. Saved in user://save.cfg.

const SAVE_PATH := "user://save.cfg"

const CATEGORIES := [
	["green_call", "GREEN CALL"],
	["announcer", "ANNOUNCER"],
	["moves", "MOVES"],
	["celebration", "CELEBRATIONS"],
	["jersey", "JERSEYS"],
	["shoes", "SHOES"],
]

## id -> {cat, name, price, ...}. Price 0 = owned from the start.
const ITEMS := {
	# Plays when you release a green.
	"gc_ding": {"cat": "green_call", "name": "CLASSIC DING", "price": 0, "sound": "green"},
	"gc_green": {"cat": "green_call", "name": "\"GREEN!\"", "price": 150, "sound": "v_green"},
	"gc_splash": {"cat": "green_call", "name": "\"SPLASH!\"", "price": 200, "sound": "v_splash"},
	"gc_cash": {"cat": "green_call", "name": "\"CASH!\"", "price": 200, "sound": "v_cash"},
	"gc_bang": {"cat": "green_call", "name": "\"BANG!\"", "price": 200, "sound": "v_bang"},
	"gc_money": {"cat": "green_call", "name": "\"MONEY!\"", "price": 250, "sound": "v_money"},
	"gc_net": {"cat": "green_call", "name": "\"NOTHING BUT NET!\"", "price": 300, "sound": "v_nothing_but_net"},
	"gc_huss": {"cat": "green_call", "name": "HUSS HUSS", "price": 500, "sound": "huss_huss"},
	# Hype man: shouts on ankle breaks, dunks, blocks, streaks and the final buzzer.
	"an_off": {"cat": "announcer", "name": "OFF", "price": 0, "sound": ""},
	"an_hype": {"cat": "announcer", "name": "HYPE MAN", "price": 0, "sound": "v_ankle_breaker"},
	# Skill moves.
	"mv_crossover": {"cat": "moves", "name": "CROSSOVER", "price": 0, "move": "crossover", "how": "TAP SKILL"},
	"mv_behind_back": {"cat": "moves", "name": "BEHIND THE BACK", "price": 250, "move": "behind_back", "how": "TAP SKILL TWICE"},
	"mv_spin": {"cat": "moves", "name": "SPIN MOVE", "price": 400, "move": "spin", "how": "HOLD SKILL"},
	"mv_stepback": {"cat": "moves", "name": "STEP-BACK", "price": 500, "move": "stepback", "how": "PULL BACK + SKILL"},
	"mv_euro": {"cat": "moves", "name": "EURO STEP", "price": 500, "move": "euro", "how": "DRIVE + SKILL"},
	# Celebrations after a made three, a dunk and a win.
	"cel_none": {"cat": "celebration", "name": "NONE", "price": 0, "pose": "none"},
	"cel_flex": {"cat": "celebration", "name": "FLEX", "price": 200, "pose": "flex"},
	"cel_too_small": {"cat": "celebration", "name": "TOO SMALL", "price": 300, "pose": "too_small"},
	"cel_goggles": {"cat": "celebration", "name": "3 GOGGLES", "price": 300, "pose": "goggles"},
	"cel_calm": {"cat": "celebration", "name": "CALM DOWN", "price": 350, "pose": "calm"},
	"cel_dance": {"cat": "celebration", "name": "SHIMMY", "price": 400, "pose": "dance"},
	# Kits.
	"js_royal": {"cat": "jersey", "name": "ROYAL", "price": 0, "col": Color(0.12, 0.31, 0.62), "trim": Color.WHITE},
	"js_crimson": {"cat": "jersey", "name": "CRIMSON", "price": 300, "col": Color(0.72, 0.1, 0.14), "trim": Color.WHITE},
	"js_black": {"cat": "jersey", "name": "BLACK GOLD", "price": 300, "col": Color(0.08, 0.08, 0.1), "trim": Color(0.98, 0.78, 0.2)},
	"js_white": {"cat": "jersey", "name": "HOME WHITE", "price": 300, "col": Color(0.94, 0.94, 0.94), "trim": Color(0.12, 0.31, 0.62)},
	"js_emerald": {"cat": "jersey", "name": "EMERALD", "price": 300, "col": Color(0.05, 0.45, 0.25), "trim": Color(0.98, 0.9, 0.7)},
	"js_purple": {"cat": "jersey", "name": "PURPLE", "price": 350, "col": Color(0.36, 0.16, 0.58), "trim": Color(0.98, 0.75, 0.15)},
	"js_sunset": {"cat": "jersey", "name": "SUNSET", "price": 400, "col": Color(0.98, 0.45, 0.08), "trim": Color(0.25, 0.08, 0.35)},
	"sh_orange": {"cat": "shoes", "name": "ORANGE", "price": 0, "col": Color(1.0, 0.48, 0.1)},
	"sh_white": {"cat": "shoes", "name": "CLEAN WHITE", "price": 150, "col": Color(0.95, 0.95, 0.95)},
	"sh_black": {"cat": "shoes", "name": "BLACKOUT", "price": 150, "col": Color(0.07, 0.07, 0.08)},
	"sh_red": {"cat": "shoes", "name": "RED", "price": 150, "col": Color(0.85, 0.1, 0.12)},
	"sh_neon": {"cat": "shoes", "name": "NEON", "price": 200, "col": Color(0.65, 1.0, 0.15)},
	"sh_gold": {"cat": "shoes", "name": "GOLD", "price": 300, "col": Color(0.95, 0.72, 0.15)},
}

## Default equipped item per category (all free).
const DEFAULTS := {"green_call": "gc_ding", "announcer": "an_hype", "celebration": "cel_none",
	"jersey": "js_royal", "shoes": "sh_orange"}

var coins := 0
var best := {}
var owned := {}
var equipped := DEFAULTS.duplicate()

func load_save() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		coins = cf.get_value("player", "coins", 0)
		best = cf.get_value("player", "best", {})
		for id in cf.get_value("shop", "owned", []):
			if ITEMS.has(id):
				owned[id] = true
		var eq: Dictionary = cf.get_value("shop", "equipped", {})
		for k in eq:
			if ITEMS.has(eq[k]) and is_owned(eq[k]):
				equipped[k] = eq[k]
		# v2: the Hype Man became free and on by default.
		if int(cf.get_value("shop", "version", 1)) < 2:
			equipped["announcer"] = "an_hype"

func save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("player", "coins", coins)
	cf.set_value("player", "best", best)
	cf.set_value("shop", "owned", owned.keys())
	cf.set_value("shop", "equipped", equipped)
	cf.set_value("shop", "version", 2)
	cf.save(SAVE_PATH)

func is_owned(id: String) -> bool:
	return int(ITEMS[id].price) == 0 or owned.has(id)

func is_equipped(id: String) -> bool:
	return equipped.get(ITEMS[id].cat, "") == id

## Moves are owned, not equipped: every owned move works.
func can_equip(id: String) -> bool:
	return ITEMS[id].cat != "moves"

## Returns "bought", "poor" or "owned".
func buy(id: String) -> String:
	if is_owned(id):
		return "owned"
	var price: int = ITEMS[id].price
	if coins < price:
		return "poor"
	coins -= price
	owned[id] = true
	if can_equip(id):
		equipped[ITEMS[id].cat] = id
	save()
	return "bought"

func equip(id: String) -> void:
	if is_owned(id) and can_equip(id):
		equipped[ITEMS[id].cat] = id
		save()

func items_in(cat: String) -> Array:
	var out := []
	for id in ITEMS:
		if ITEMS[id].cat == cat:
			out.append(id)
	return out

func item(cat: String) -> Dictionary:
	return ITEMS[equipped[cat]]

func moves() -> Dictionary:
	var m := {}
	for id in items_in("moves"):
		m[ITEMS[id].move] = is_owned(id)
	return m

func green_sound() -> String:
	return item("green_call").sound

func hype_on() -> bool:
	return equipped["announcer"] == "an_hype"

func celebration() -> String:
	return item("celebration").pose
