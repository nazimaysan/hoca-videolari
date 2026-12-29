extends Node
## Zorluk ölçümü: basit bir oyuncu Normal modu 30 gün oynar, para ve yıldız nasıl gidiyor bakılır.
## Çalıştırma: godot --headless --path . res://tests/bot.tscn -- dikkatli   (ya da düzenli, savruk)

const RUNS := 20

var _known: Array[Dictionary] = []


func _ready() -> void:
	Game.saving = false
	Game.mode = "normal"
	_known = Sim._catalog()
	var asked := OS.get_cmdline_user_args()
	for style: String in (asked if not asked.is_empty() else PackedStringArray(["dikkatli", "düzenli", "savruk"])):
		var rows := {}
		var broke := 0
		var unsolved := 0
		var cards := 0
		for run in RUNS:
			Game.reset()
			Game.sim.rng.seed = run
			Game.sim.reset()
			var sim := Game.sim
			if style == "düzenli":
				# Tezgâhı ve rafı kapıya yaklaştırır.
				var near: Array[Dictionary] = [{"id": "raf", "cell": Vector2i(0, 2), "turn": 0}, {"id": "tezgah", "cell": Vector2i(1, 4), "turn": 0}]
				sim.layout = near
				sim.tea = sim.tea_per_day()
			for day in 30:
				while sim.tea > 0:
					if not _work(sim, style == "savruk"):
						unsolved += 1
						break
					cards += 1
				Game.coins -= int(sim.end_day(Game.coins)["paid"])
				broke += 1 if sim.debt > 0 else 0
				if day + 1 in [1, 3, 5, 10, 20, 30]:
					(rows.get_or_add(day + 1, []) as Array).append([Game.coins, sim.stars()])
		print("== %s: borçlu gün %d/600, boş kalan gün %d, kart %d" % [style, broke, unsolved, cards])
		for day: int in rows:
			var money: Array = (rows[day] as Array).map(func(r: Array) -> int: return r[0])
			money.sort()
			var stars: float = (rows[day] as Array).reduce(func(sum: float, r: Array) -> float: return sum + r[1], 0.0) / RUNS
			print("  gün %2d: para en az %d, orta %d, en çok %d, yıldız %.1f" % [day, money[0], money[RUNS / 2], money[-1], stars])
	get_tree().quit()


## Bir çaylık iş: kârı en yüksek siparişi en ucuz uygun kartla yapar. Savruk oyuncu isteğe bakmaz.
func _work(sim: Sim, careless: bool) -> bool:
	var best := {}
	var best_gain := -INF
	for order in sim.orders:
		if order["type"] == "repair":
			if float(order["pay"]) > best_gain:
				best_gain = order["pay"]
				best = {"order": order, "build": order["build"], "cost": 0}
			continue
		for item in _known:
			if int(item["star"]) > sim.stars() or (not careless and not _suits(item["now"], order)):
				continue
			var build: Dictionary = item["build"]
			var need := 0
			for kind: String in build:
				need += sim.price(kind, build[kind]) if sim.count(kind, build[kind]) == 0 else 0
			var gain := float(order["pay"]) - need - int(item["cost"]) * 0.2
			if careless:
				gain = randf() * 100.0
			if need <= Game.coins and gain > best_gain:
				best_gain = gain
				best = {"order": order, "build": build, "cost": need}
	if best.is_empty():
		return false
	var chosen: Dictionary = best["order"]
	if chosen["type"] != "repair":
		for kind: String in best["build"]:
			var tier: int = best["build"][kind]
			if sim.count(kind, tier) == 0:
				Game.coins -= sim.price(kind, tier)
				sim.add_part(kind, tier)
			sim.take_part(kind, tier)
	var result := sim.settle(chosen, best["build"], {"shell": chosen.get("shell", 0), "fan_color": chosen.get("fan_color", 5)})
	sim.finish_order(chosen, result)
	Game.coins += int(result["pay"]) + int(result["tip"])
	sim.tea -= 1
	return true


func _suits(now: Dictionary, order: Dictionary) -> bool:
	return now["temp"] <= mini(Sim.HOT, order.get("temp", 999)) and now["speed"] >= order["speed"] \
		and now["noise"] <= order.get("noise", 999) and now["watt"] <= order.get("watt", 999)
