class_name Sim
extends RefCounted
## Normal modun kuralları: malzeme, ısı, siparişler, depo düzeni, günler. Ekranla ilgisi yoktur.

const KINDS: Array[String] = ["chip", "memory", "cooler", "shell", "fan"]
const KIND_NAMES := {"chip": "Çip", "memory": "Bellek", "cooler": "Soğutucu", "shell": "Kapak", "fan": "Fan"}
## speed hız, heat ısı, cool soğutma, noise ses, watt elektrik, star kaçıncı yıldızda gelir.
const PARTS := {
	"chip": [
		{"name": "Nohut çip", "price": 30, "speed": 20, "heat": 24, "watt": 40, "star": 0, "tint": Color("ffffff")},
		{"name": "Fındık çip", "price": 58, "speed": 36, "heat": 42, "watt": 70, "star": 0, "tint": Color("ffd9a8")},
		{"name": "Ceviz çip", "price": 95, "speed": 56, "heat": 66, "watt": 115, "star": 1, "tint": Color("bfe3b0")},
		{"name": "Kestane çip", "price": 150, "speed": 82, "heat": 96, "watt": 180, "star": 3, "tint": Color("f2a99a")},
	],
	"memory": [
		{"name": "Küçük bellek", "price": 12, "speed": 5, "heat": 3, "watt": 5, "star": 0, "tint": Color("ffffff")},
		{"name": "Orta bellek", "price": 24, "speed": 12, "heat": 6, "watt": 10, "star": 0, "tint": Color("9fc4e8")},
		{"name": "Büyük bellek", "price": 42, "speed": 21, "heat": 10, "watt": 18, "star": 2, "tint": Color("e8a36f")},
	],
	"cooler": [
		{"name": "İnce soğutucu", "price": 12, "cool": 20, "star": 0, "tint": Color("ffffff")},
		{"name": "Bakır soğutucu", "price": 27, "cool": 40, "star": 0, "tint": Color("f0b088")},
		{"name": "Kalın soğutucu", "price": 52, "cool": 66, "star": 2, "tint": Color("8d97a8")},
	],
	"shell": [
		{"name": "Düz kapak", "price": 10, "star": 0},
		{"name": "Delikli kapak", "price": 17, "cool": 9, "noise": 5, "star": 0},
		{"name": "Kalın kapak", "price": 19, "cool": -5, "noise": -8, "star": 1},
	],
	"fan": [
		{"name": "Pervane fan", "price": 8, "cool": 13, "noise": 20, "watt": 5, "star": 0},
		{"name": "Papatya fan", "price": 15, "cool": 10, "noise": 9, "watt": 4, "star": 0},
		{"name": "Rüzgâr gülü", "price": 22, "cool": 24, "noise": 27, "watt": 12, "star": 1},
	],
}
const STAR_STEPS: Array[int] = [0, 5, 14, 30, 55, 90]
const HOT := 85
const BASE_TEA := 3

## Depo: 7 sütun, 5 sıra. Kapı sol duvarda, varil yerinden oynamaz.
const GRID := Vector2i(7, 5)
const DOOR := Vector2i(0, 3)
const BARREL := Vector2i(3, 2)
const STATIONS := {
	"raf": {"name": "Raf", "size": Vector2i(2, 1), "price": 90, "max": 3, "note": "12 parça daha sığar"},
	"tezgah": {"name": "Tezgâh", "size": Vector2i(2, 1), "price": 0, "max": 1, "note": "Kartlar burada yapılır"},
	"test": {"name": "Test masası", "size": Vector2i(1, 1), "price": 120, "max": 1, "note": "Değerleri daha yaparken gösterir"},
	"boya": {"name": "Boya köşesi", "size": Vector2i(1, 1), "price": 110, "max": 1, "note": "Doğru renge iki kat bahşiş"},
	"paket": {"name": "Paket masası", "size": Vector2i(2, 1), "price": 160, "max": 1, "note": "Her satışa %12 fazla para"},
}
## Parça depoya girer, sırayla bunlara uğrar, kapıdan çıkar.
const ROUTE: Array[String] = ["raf", "tezgah", "test", "boya", "paket"]

var day := 1
var tea := BASE_TEA
var points := 0
var debt := 0
## "chip:1" -> kaç tane. shaky: bunların kaçı gizli bozuk.
var stock: Dictionary[String, int] = {}
var shaky: Dictionary[String, int] = {}
var prices: Dictionary[String, float] = {}
var orders: Array[Dictionary] = []
var layout: Array[Dictionary] = []
var ledger := {"income": 0, "parts": 0, "cards": 0}
## Masada yarım duran kart: uygulama kapanırsa parçaları ve çayı geri gelsin.
var busy := false
var on_bench: Dictionary = {}
var bench_broken: Array = []
var rng := RandomNumberGenerator.new()


func _init() -> void:
	rng.randomize()
	reset()


func reset() -> void:
	day = 1
	points = 0
	debt = 0
	busy = false
	stock.clear()
	shaky.clear()
	orders.clear()
	ledger = {"income": 0, "parts": 0, "cards": 0}
	layout = [
		{"id": "raf", "cell": Vector2i(5, 0), "turn": 0},
		{"id": "tezgah", "cell": Vector2i(0, 0), "turn": 0},
	]
	# İlk iki kartın malzemesi hazır gelir.
	for kind in KINDS:
		stock[key(kind, 0)] = 2
	_new_prices()
	fill_orders()
	tea = tea_per_day()


static func key(kind: String, tier: int) -> String:
	return "%s:%d" % [kind, tier]


# --- yıldız -----------------------------------------------------------------

func stars() -> int:
	var count := 0
	for i in STAR_STEPS.size():
		if points >= STAR_STEPS[i]:
			count = i
	return count


func points_to_next() -> int:
	var now := stars()
	return STAR_STEPS[now + 1] - points if now < STAR_STEPS.size() - 1 else 0


func unlocked(kind: String, tier: int) -> bool:
	return int(PARTS[kind][tier]["star"]) <= stars()


# --- kartın değerleri -------------------------------------------------------

## build: {"chip": 0, "memory": 1, ...}. Eksik parça sayılmaz.
static func stats(build: Dictionary) -> Dictionary:
	var sum := {"speed": 0, "heat": 0, "cool": 0, "noise": 0, "watt": 0}
	for kind: String in build:
		if int(build[kind]) < 0:
			continue
		var part: Dictionary = PARTS[kind][build[kind]]
		for name: String in sum:
			sum[name] += int(part.get(name, 0))
	var temp := maxi(32, 50 + int(sum["heat"]) - int(sum["cool"]))
	var speed: int = sum["speed"]
	# Çok ısınan kart kendini yavaşlatır.
	if temp > HOT:
		speed = roundi(speed * 0.55)
	return {"speed": speed, "temp": temp, "noise": maxi(5, int(sum["noise"])), "watt": sum["watt"]}


static func cost(build: Dictionary) -> int:
	var total := 0
	for kind: String in build:
		total += int(PARTS[kind][build[kind]]["price"])
	return total


## İsteğe uymayan başlıklar. bad: takılı bozuk parça türü ya da "".
static func problems(build: Dictionary, order: Dictionary, bad: String) -> Array[String]:
	var list: Array[String] = []
	if bad != "":
		list.append("broken")
	var now := stats(build)
	if int(now["temp"]) > HOT:
		list.append("hot")
	if now["speed"] < int(order.get("speed", 0)):
		list.append("speed")
	for name: String in ["temp", "noise", "watt"]:
		if order.has(name) and now[name] > int(order[name]):
			list.append(name)
	return list


# --- stok -------------------------------------------------------------------

func count(kind: String, tier: int) -> int:
	return stock.get(key(kind, tier), 0)


func stock_total() -> int:
	var sum := 0
	for id in stock:
		sum += stock[id]
	return sum


func capacity() -> int:
	var shelves := 0
	for item in layout:
		shelves += 1 if item["id"] == "raf" else 0
	return 12 + shelves * 12


func price(kind: String, tier: int, used := false) -> int:
	var today: float = prices.get(key(kind, tier), 1.0)
	return maxi(3, roundi(int(PARTS[kind][tier]["price"]) * today * (0.55 if used else 1.0)))


## used: ikinci el. Yarı fiyatına yakındır ama dörtte biri bozuk çıkar.
func add_part(kind: String, tier: int, used := false) -> void:
	var id := key(kind, tier)
	stock[id] = stock.get(id, 0) + 1
	if used and rng.randf() < 0.25:
		shaky[id] = shaky.get(id, 0) + 1


## Raftan bir parça alır; bozuksa true döner.
func take_part(kind: String, tier: int) -> bool:
	var id := key(kind, tier)
	var have: int = stock.get(id, 0)
	if have <= 0:
		return false
	var broken := rng.randf() < float(shaky.get(id, 0)) / have
	stock[id] = have - 1
	if broken:
		shaky[id] -= 1
	return broken


func put_back(kind: String, tier: int, broken: bool) -> void:
	var id := key(kind, tier)
	stock[id] = stock.get(id, 0) + 1
	if broken:
		shaky[id] = shaky.get(id, 0) + 1


## Tam bir kart çıkacak kadar malzeme var mı? Eksik türleri verir.
func missing() -> Array[String]:
	var list: Array[String] = []
	for kind in KINDS:
		var any := false
		for tier in (PARTS[kind] as Array).size():
			any = any or count(kind, tier) > 0
		if not any:
			list.append(kind)
	return list


func _new_prices() -> void:
	prices.clear()
	for kind in KINDS:
		for tier in (PARTS[kind] as Array).size():
			prices[key(kind, tier)] = snappedf(rng.randf_range(0.78, 1.28), 0.01)


# --- siparişler -------------------------------------------------------------

func fill_orders() -> void:
	while orders.size() < 3:
		orders.append(new_order())
	# Parasız kalan da oynayabilsin: hep bir tamir işi bulunur.
	for order in orders:
		if order["type"] == "repair":
			return
	orders[2] = _repair_order()


func _customer_name() -> String:
	var busy: Array[String] = []
	for order in orders:
		busy.append(str(order["name"]))
	var name: String = Game.CUSTOMERS[rng.randi() % Game.CUSTOMERS.size()]["name"]
	while name in busy:
		name = Game.CUSTOMERS[rng.randi() % Game.CUSTOMERS.size()]["name"]
	return name


func _random_build() -> Dictionary:
	while true:
		var build := {}
		for kind in KINDS:
			var tiers: Array[int] = []
			for tier in (PARTS[kind] as Array).size():
				if unlocked(kind, tier):
					tiers.append(tier)
			build[kind] = tiers[rng.randi() % tiers.size()]
		if stats(build)["temp"] <= HOT - 5:
			return build
	return {}


## Önce gerçekten yapılabilen bir kart düşünülür, istekler ondan çıkar. Böylece her sipariş çözülür.
func new_order() -> Dictionary:
	var build := _random_build()
	var now := stats(build)
	var order := {"type": "build", "name": _customer_name(), "days": 3, "speed": maxi(15, int(now["speed"]) - rng.randi_range(0, 5))}
	var extras: Array[String] = ["temp", "noise", "watt"]
	for i in extras.size():
		var j := rng.randi_range(i, extras.size() - 1)
		var swap := extras[i]
		extras[i] = extras[j]
		extras[j] = swap
	var wishes := 1 if stars() < 2 else (2 if stars() < 4 else 3)
	if points == 0 and orders.is_empty():
		wishes = 0
	for i in wishes:
		var slack := {"temp": 6, "noise": 3, "watt": 10}
		var limit: int = now[extras[i]] + rng.randi_range(0, slack[extras[i]])
		order[extras[i]] = ceili(limit / 5.0) * 5
	order["shell"] = Game.owned_list("color").pick_random()
	order["fan_color"] = Game.owned_list("color").pick_random() if rng.randf() < 0.4 else -1
	order["fan"] = -1
	order["reason"] = Game.REASONS[rng.randi() % Game.REASONS.size()]
	order["pay"] = roundi((cheapest(order) * 1.06 + 26 + 8 * stars() + 6 * wishes) / 5.0) * 5
	return order


## İsteği karşılayan en ucuz kartın liste fiyatı. Müşteri fazlasını ödemez.
func cheapest(order: Dictionary) -> int:
	var best := 9999
	for item in _catalog():
		if int(item["cost"]) >= best or int(item["star"]) > stars():
			continue
		var now: Dictionary = item["now"]
		if now["temp"] <= mini(HOT, order.get("temp", 999)) and now["speed"] >= order["speed"] \
				and now["noise"] <= order.get("noise", 999) and now["watt"] <= order.get("watt", 999):
			best = item["cost"]
	return best


static var _all: Array[Dictionary] = []


## Yapılabilecek bütün kartlar; bir kez hesaplanır.
static func _catalog() -> Array[Dictionary]:
	if not _all.is_empty():
		return _all
	var list: Array[Dictionary] = [{}]
	for kind in KINDS:
		var next: Array[Dictionary] = []
		for build in list:
			for tier in (PARTS[kind] as Array).size():
				var more := build.duplicate()
				more[kind] = tier
				next.append(more)
		list = next
	for build in list:
		var star := 0
		for kind: String in build:
			star = maxi(star, PARTS[kind][build[kind]]["star"])
		_all.append({"build": build, "now": stats(build), "cost": cost(build), "star": star})
	return _all


## Tamir: kart hazır gelir, içinde bir parça bozuktur. Yedeği müşteri getirir.
func _repair_order() -> Dictionary:
	return {
		"type": "repair", "name": _customer_name(), "days": 3, "build": _random_build(),
		"bad": KINDS[rng.randi() % KINDS.size()], "pay": 28 + 4 * stars(),
		"look": {"shell": rng.randi() % Game.COLORS.size(), "fan_color": rng.randi() % Game.COLORS.size(), "name": Game.NAMES[rng.randi() % Game.NAMES.size()]},
		"reason": ["Dün çalışıyordu, bugün açılmadı.", "Üstüne çay döküldü galiba.", "Kedi üstünde uyumuş."][rng.randi() % 3],
	}


## Kart teslim edilince ne olur. Uymayan istek varsa müşteri yarısını verir.
func settle(order: Dictionary, build: Dictionary, look: Dictionary) -> Dictionary:
	var pay: int = order["pay"]
	if order["type"] == "repair":
		return {"pay": pay, "tip": 0, "met": 1, "wishes": 1, "points": 1, "missed": []}
	var missed := problems(build, order, "")
	missed.erase("hot")
	var tip := 0
	var colors := 0
	for wish: String in ["shell", "fan_color"]:
		if int(order.get(wish, -1)) >= 0 and int(order[wish]) == int(look[wish]):
			colors += 1
	tip = roundi(pay * 0.08) * colors * (2 if has_station("boya") else 1)
	if not missed.is_empty():
		pay = roundi(pay * 0.5)
		tip = 0
	if has_station("paket"):
		pay = roundi(pay * 1.12)
	pay = roundi(pay * (1.0 + 0.08 * Game.room))
	return {"pay": pay, "tip": tip, "met": 0 if missed.size() > 0 else 1, "wishes": 1, "points": 2 if missed.is_empty() else -1, "missed": missed}


func finish_order(order: Dictionary, result: Dictionary) -> void:
	orders.erase(order)
	points = maxi(0, points + int(result["points"]))
	ledger["cards"] += 1
	ledger["income"] += int(result["pay"]) + int(result["tip"])
	fill_orders()


## Siparişsiz kartın vitrindeki fiyatı.
func shelf_price(build: Dictionary) -> int:
	var now := stats(build)
	var value := 18.0 + int(now["speed"]) * 2.45 - maxi(0, int(now["noise"]) - 20) * 0.6
	if int(now["temp"]) > HOT:
		value *= 0.4
	return maxi(10, roundi(value * (1.12 if has_station("paket") else 1.0)))


# --- günler -----------------------------------------------------------------

func rent() -> int:
	return 25 + 15 * Game.room + 9 * stars()


func power_bill() -> int:
	return 4 * layout.size() + 3 * int(ledger["cards"])


## Günü kapatır. Para yetmezse kalan borç defterine yazılır; oyun bitmez.
func end_day(coins: int) -> Dictionary:
	var due := rent() + power_bill() + debt
	var paid := mini(coins, due)
	var report := {
		"day": day, "income": ledger["income"], "parts": ledger["parts"], "cards": ledger["cards"],
		"rent": rent(), "power": power_bill(), "old_debt": debt, "paid": paid, "left": [],
	}
	debt = due - paid
	report["debt"] = debt
	day += 1
	ledger = {"income": 0, "parts": 0, "cards": 0}
	for order: Dictionary in orders.duplicate():
		order["days"] = int(order["days"]) - 1
		if order["days"] <= 0:
			(report["left"] as Array).append(order["name"])
			orders.erase(order)
	_new_prices()
	fill_orders()
	tea = tea_per_day()
	return report


# --- depo düzeni ------------------------------------------------------------

func has_station(id: String) -> bool:
	return station_count(id) > 0


func station_count(id: String) -> int:
	var sum := 0
	for item in layout:
		sum += 1 if item["id"] == id else 0
	return sum


static func cells_of(item: Dictionary) -> Array[Vector2i]:
	var size: Vector2i = STATIONS[item["id"]]["size"]
	if int(item["turn"]) % 2 == 1:
		size = Vector2i(size.y, size.x)
	var list: Array[Vector2i] = []
	for x in size.x:
		for y in size.y:
			list.append((item["cell"] as Vector2i) + Vector2i(x, y))
	return list


func fits(item: Dictionary, ignore: Dictionary = {}) -> bool:
	var taken: Array[Vector2i] = [BARREL, DOOR]
	for other in layout:
		if not is_same(other, item) and not is_same(other, ignore):
			taken.append_array(cells_of(other))
	for cell in cells_of(item):
		if not Rect2i(Vector2i.ZERO, GRID).has_point(cell) or cell in taken:
			return false
	return true


## Yeni eşya için ilk boş yer; yoksa boş sözlük.
func free_spot(id: String) -> Dictionary:
	for turn in 2:
		for y in GRID.y:
			for x in GRID.x:
				var item := {"id": id, "cell": Vector2i(x, y), "turn": turn}
				if fits(item):
					return item
	return {}


## Kapı → raf → tezgâh → ... → kapı yolu. {"path": hücreler, "steps": adım, "legs": durak, "open": yol var mı}
func walk() -> Dictionary:
	var blocked := {BARREL: true}
	for item in layout:
		for cell in cells_of(item):
			blocked[cell] = true
	var stops: Array[Dictionary] = []
	for id in ROUTE:
		if has_station(id):
			stops.append({"id": id})
	stops.append({"id": "door"})
	var here := DOOR
	var path: Array[Vector2i] = [here]
	var steps := 0
	for stop in stops:
		var goals := {}
		if stop["id"] == "door":
			goals[DOOR] = true
		else:
			for item in layout:
				if item["id"] == stop["id"]:
					for cell in cells_of(item):
						for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
							var near := cell + side
							if Rect2i(Vector2i.ZERO, GRID).has_point(near) and not blocked.has(near):
								goals[near] = true
		var leg := _shortest(here, goals, blocked)
		if leg.is_empty():
			return {"path": path, "steps": 99, "legs": stops.size(), "open": false}
		steps += leg.size() - 1
		path.append_array(leg.slice(1))
		here = leg[-1]
	return {"path": path, "steps": steps, "legs": stops.size(), "open": true}


static func _shortest(from: Vector2i, goals: Dictionary, blocked: Dictionary) -> Array[Vector2i]:
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		if goals.has(at):
			var back: Array[Vector2i] = [at]
			while at != from:
				at = came[at]
				back.push_front(at)
			return back
		for side: Vector2i in [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]:
			var next := at + side
			if Rect2i(Vector2i.ZERO, GRID).has_point(next) and not blocked.has(next) and not came.has(next):
				came[next] = at
				queue.append(next)
	return []


## 0-100. Kısa yol iyi düzen demektir.
func flow() -> int:
	var trip := walk()
	if not trip["open"]:
		return 0
	var average := float(trip["steps"]) / int(trip["legs"])
	return clampi(roundi(100.0 - (average - 1.0) * 30.0), 0, 100)


## Her kart bir bardak çay sürer. Düzen iyiyse güne fazladan çay sığar.
func tea_per_day() -> int:
	var score := flow()
	return BASE_TEA + (1 if score >= 60 else 0) + (1 if score >= 85 else 0)


# --- kayıt ------------------------------------------------------------------

func to_data() -> Dictionary:
	var places: Array = []
	for item in layout:
		places.append([item["id"], item["cell"].x, item["cell"].y, item["turn"]])
	var shelf := stock.duplicate()
	var bad := shaky.duplicate()
	if busy:
		for kind: String in on_bench:
			var id := key(kind, on_bench[kind])
			shelf[id] = shelf.get(id, 0) + 1
			if kind in bench_broken:
				bad[id] = bad.get(id, 0) + 1
	return {"day": day, "tea": tea + (1 if busy else 0), "points": points, "debt": debt, "stock": shelf, "shaky": bad, "prices": prices, "orders": orders, "layout": places, "ledger": ledger}


func from_data(data: Dictionary) -> void:
	reset()
	day = maxi(1, _int(data, "day", 1))
	points = maxi(0, _int(data, "points", 0))
	debt = maxi(0, _int(data, "debt", 0))
	for kind in KINDS:
		for tier in (PARTS[kind] as Array).size():
			var id := key(kind, tier)
			stock[id] = maxi(0, _int(_dict(data, "stock"), id, 0))
			shaky[id] = clampi(_int(_dict(data, "shaky"), id, 0), 0, stock[id])
			var today: Variant = _dict(data, "prices").get(id)
			if today is float or today is int:
				prices[id] = clampf(float(today), 0.5, 2.0)
	for name: String in ledger:
		ledger[name] = _int(_dict(data, "ledger"), name, 0)
	if data.get("layout") is Array:
		var saved: Array[Dictionary] = []
		layout = saved
		for row: Variant in data["layout"]:
			if row is Array and row.size() == 4 and STATIONS.has(str(row[0])):
				var item := {"id": str(row[0]), "cell": Vector2i(int(row[1]), int(row[2])), "turn": posmod(int(row[3]), 4)}
				if fits(item) and station_count(item["id"]) < int(STATIONS[item["id"]]["max"]):
					layout.append(item)
		for id: String in ["raf", "tezgah"]:
			if not has_station(id):
				layout.append(free_spot(id))
	tea = clampi(_int(data, "tea", BASE_TEA), 0, BASE_TEA + 2)
	if data.get("orders") is Array:
		orders.clear()
		for row: Variant in data["orders"]:
			if row is Dictionary and orders.size() < 3:
				var order := _clean_order(row)
				if not order.is_empty():
					orders.append(order)
	fill_orders()


static func _int(from: Dictionary, name: String, other: int) -> int:
	var value: Variant = from.get(name, other)
	return int(value) if value is float or value is int else other


static func _dict(from: Dictionary, name: String) -> Dictionary:
	return from[name] if from.get(name) is Dictionary else {}


static func _clean_order(row: Dictionary) -> Dictionary:
	var order := {"type": "repair" if row.get("type") == "repair" else "build", "name": str(row.get("name", "Selin")), "reason": str(row.get("reason", "")), "days": clampi(_int(row, "days", 3), 1, 3), "pay": clampi(_int(row, "pay", 60), 10, 2000)}
	if order["type"] == "repair":
		var build := {}
		for kind in KINDS:
			build[kind] = clampi(_int(_dict(row, "build"), kind, 0), 0, (PARTS[kind] as Array).size() - 1)
		if not str(row.get("bad", "")) in KINDS or stats(build)["temp"] > HOT:
			return {}
		order["build"] = build
		order["bad"] = str(row["bad"])
		var look := _dict(row, "look")
		order["look"] = {"shell": clampi(_int(look, "shell", 0), 0, Game.COLORS.size() - 1), "fan_color": clampi(_int(look, "fan_color", 5), 0, Game.COLORS.size() - 1), "name": str(look.get("name", "Fıstık")).left(12)}
		return order
	order["speed"] = clampi(_int(row, "speed", 15), 0, 110)
	for name: String in ["temp", "noise", "watt"]:
		if row.has(name):
			order[name] = _int(row, name, 200)
	order["shell"] = clampi(_int(row, "shell", 0), 0, Game.COLORS.size() - 1)
	order["fan_color"] = clampi(_int(row, "fan_color", -1), -1, Game.COLORS.size() - 1)
	order["fan"] = -1
	return order
