extends Node
## Oyunun hafızası: para, sahip olunanlar, siparişler, robot ve kayıt dosyası.

signal changed

const SETTINGS_PATH := "user://ayar.json"
## Her modun kaydı ayrıdır.
const OLD_NAME := "Cozy GPU Atölyesi"
const SAVES := {"rahat": "user://atolye.json", "normal": "user://normal.json", "ai": "user://ai.json"}

const COLORS: Array[Dictionary] = [
	{"id": "krem", "name": "Krem", "color": Color("e9dcc3"), "price": 0},
	{"id": "pembe", "name": "Pembe", "color": Color("e6a3a0"), "price": 0},
	{"id": "adacayi", "name": "Adaçayı", "color": Color("93a97c"), "price": 0},
	{"id": "mavi", "name": "Mavi", "color": Color("7ba0bd"), "price": 60},
	{"id": "hardal", "name": "Hardal", "color": Color("e0ae4c"), "price": 60},
	{"id": "turuncu", "name": "Turuncu", "color": Color("d2693a"), "price": 0},
	{"id": "lila", "name": "Lila", "color": Color("a892bd"), "price": 90},
	{"id": "cikolata", "name": "Çikolata", "color": Color("7a5443"), "price": 90},
	{"id": "nane", "name": "Nane", "color": Color("a9d0bd"), "price": 120},
	{"id": "gece", "name": "Gece", "color": Color("454b63"), "price": 120},
]
const FANS: Array[Dictionary] = [
	{"id": "pervane", "name": "Pervane fan", "price": 0},
	{"id": "papatya", "name": "Papatya fan", "price": 100},
	{"id": "ruzgar", "name": "Rüzgâr gülü", "price": 180},
]
## Çip ne kadar iyiyse kart o kadar para eder, robot da o kadar çabuk öğrenir.
const CHIPS: Array[Dictionary] = [
	{"id": "nohut", "name": "Nohut çip", "price": 0, "power": 1.0, "tint": Color("ffffff")},
	{"id": "findik", "name": "Fındık çip", "price": 220, "power": 1.5, "tint": Color("ffd9a8")},
	{"id": "ceviz", "name": "Ceviz çip", "price": 650, "power": 2.2, "tint": Color("bfe3b0")},
	{"id": "kestane", "name": "Kestane çip", "price": 1500, "power": 3.2, "tint": Color("f2a99a")},
]
const DECOR: Array[Dictionary] = [
	{"id": "corner", "name": "Robot köşesi", "price": 300},
	{"id": "lights", "name": "Işık zinciri", "price": 80},
	{"id": "clock", "name": "Duvar saati", "price": 70},
	{"id": "plant", "name": "Salon bitkisi", "price": 90},
	{"id": "poster", "name": "Poster", "price": 60},
	{"id": "mushroom", "name": "Mantar lamba", "price": 140},
	{"id": "fishbowl", "name": "Balık", "price": 160},
	{"id": "record", "name": "Plak çalar", "price": 240},
	{"id": "kitten", "name": "Yavru kedi", "price": 350},
]
const ROOMS: Array[Dictionary] = [
	{"id": "ev", "name": "Ev atölyesi", "price": 0, "bonus": 1.0, "file": "room"},
	{"id": "garaj", "name": "Garaj", "price": 500, "bonus": 1.2, "file": "room1"},
	{"id": "dukkan", "name": "Küçük dükkân", "price": 1200, "bonus": 1.4, "file": "room2"},
	{"id": "tugla", "name": "Tuğla atölye", "price": 2400, "bonus": 1.7, "file": "room3"},
]
const CATALOG := {"color": COLORS, "fan": FANS, "chip": CHIPS, "decor": DECOR, "room": ROOMS}

const CUSTOMERS: Array[Dictionary] = [
	{"name": "Selin", "animal": "rabbit", "color": Color("d9b8a0")},
	{"name": "Tarık", "animal": "bear", "color": Color("9a6b4c")},
	{"name": "Defne", "animal": "fox", "color": Color("d07a45")},
	{"name": "Osman", "animal": "frog", "color": Color("8fab6c")},
	{"name": "Mila", "animal": "cat", "color": Color("8d8793")},
	{"name": "Baran", "animal": "bear", "color": Color("d8c6a6")},
	{"name": "Ece", "animal": "cat", "color": Color("e3b57a")},
	{"name": "Kerem", "animal": "fox", "color": Color("b9aeb0")},
	{"name": "Zeynep", "animal": "rabbit", "color": Color("f0e4d4")},
	{"name": "Yusuf", "animal": "frog", "color": Color("6f9aa0")},
]
const REASONS: Array[String] = [
	"Bilgisayarım çizgi film açarken bile terliyor.",
	"Kardeşimin doğum günü, sürpriz olacak.",
	"Balıkçılık oyunum hep donuyor da.",
	"Masama yakışsın istiyorum.",
	"Dedem fotoğraflarını düzenleyecek.",
	"Yağmurlu günlerde film izleyeceğim.",
	"Eskisinin fanı uçak gibi ses çıkarıyor.",
	"Köyün haritasını çiziyorum, çok büyük oldu.",
	"Kasamın camı var, içi güzel görünsün.",
	"Arkadaşımda gördüm, çok sevdim.",
]
const THANKS: Array[String] = [
	"Tam hayal ettiğim gibi!", "Buna isim vermen çok hoş.", "Hemen eve gidip takacağım.",
	"Ellerine sağlık!", "Sesi ne kadar yumuşak.", "Kutusunu bile saklarım.",
]
const NAMES: Array[String] = [
	"Fıstık", "Pamuk", "Zeytin", "Karamel", "Boncuk", "Tarçın", "Limon", "Şeker", "Ponçik", "Bulut",
	"Kurabiye", "Çakıl", "Minik", "Duman", "Pekmez", "Leblebi", "Susam", "Poyraz", "Nane", "Kestane",
]
const ROBOT_STEPS: Array[int] = [0, 2, 5, 10, 18, 30]
const ROBOT_TITLES: Array[String] = ["Uyuyor", "Uyandı", "Sayı sayıyor", "Şaka yapıyor", "Şiir yazıyor", "Hayal kuruyor"]
const ROBOT_LINES: Array[Array] = [
	["...", "Zzz. Kasada kart yok."],
	["Bip. Merhaba. Ben kimim?", "Işık. Güzel. Işık.", "Sen... iyi insan. Bip."],
	["Bir, iki, üç, beş... Dördü unuttum.", "Çekmecede on yedi vida var. Saydım.", "Kedi bugün dokuz saat uyudu."],
	["Fan neden üşümüş? Kendine esmiş.", "Çipin en sevdiği yemek ne? Çips.", "Kabloyu bağladım ama fiyonk oldu."],
	["Yağmur cama yazıyor, ben okuyorum.", "Her vida bir yıldız, tepside küçük bir gece.", "Lamba sarı, çay sıcak, acelemiz yok."],
	["Dün gece rüyamda deniz gördüm. Kabloları maviydi.", "Büyüyünce ben de atölye açacağım.", "Beni parça parça sen yaptın. Teşekkür ederim."],
]

var mode := "rahat"
var sim: Sim
var lab: Lab
## AI modunda yokken olanlar: {coins, smarts}
var away: Dictionary = {}
var coins := 0
var served := 0
var owned: Dictionary[String, bool] = {}
var hidden: Dictionary[String, bool] = {}
var chip := 0
var room := 0
var design := {"fan": 0, "shell": 0, "fan_color": 5, "name": "Fıstık"}
var orders: Array[Dictionary] = []
var robot_points := 0
var robot_time := 0.0
var sound_on := true
var music_on := true
var saving := true


func _ready() -> void:
	_bring_old_saves()
	load_game()
	_load_settings()


## Oyunun adı değişince kayıt klasörü de değişir; eski adla yapılan kayıtları getirir.
func _bring_old_saves() -> void:
	var old := OS.get_user_data_dir().get_base_dir().path_join(OLD_NAME)
	if old == OS.get_user_data_dir() or not DirAccess.dir_exists_absolute(old):
		return
	for path: String in SAVES.values() + [SETTINGS_PATH]:
		var from := old.path_join(path.get_file())
		if FileAccess.file_exists(from) and not FileAccess.file_exists(path):
			DirAccess.copy_absolute(from, path)


func normal() -> bool:
	return mode == "normal"


func ai() -> bool:
	return mode == "ai"


func select(next: String) -> void:
	mode = next
	load_game()
	changed.emit()


## Mod kartında göstermek için kayda kısaca bakar.
func peek(which: String) -> String:
	var data := _read(SAVES[which])
	if data.is_empty():
		return "Yeni oyun"
	var money := Sim._int(data, "coins", 0)
	if which == "normal":
		return "%d. gün, %d para" % [Sim._int(Sim._dict(data, "sim"), "day", 1), money]
	if which == "ai":
		return "%d. model, %d para" % [Sim._int(Sim._dict(data, "lab"), "gen", 1), money]
	return "%d kart, %d para" % [Sim._int(data, "served", 0), money]


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_game()


func reset() -> void:
	sim = null
	lab = null
	away = {}
	coins = 0
	served = 0
	owned.clear()
	hidden.clear()
	chip = 0
	room = 0
	design = {"fan": 0, "shell": 0, "fan_color": 5, "name": "Fıstık"}
	orders.clear()
	robot_points = 0
	robot_time = 0.0
	for kind: String in CATALOG:
		for item: Dictionary in CATALOG[kind]:
			if item["price"] == 0:
				owned[kind + ":" + str(item["id"])] = true
	if normal():
		coins = 120
		sim = Sim.new()
	if ai():
		lab = Lab.new()
	fill_orders()


func has(kind: String, index: int) -> bool:
	return owned.has(kind + ":" + str(CATALOG[kind][index]["id"]))


func has_decor(id: String) -> bool:
	return owned.has("decor:" + id)


func owned_list(kind: String) -> Array[int]:
	var list: Array[int] = []
	for i in (CATALOG[kind] as Array).size():
		if has(kind, i):
			list.append(i)
	return list


func buy(kind: String, index: int) -> bool:
	var item: Dictionary = CATALOG[kind][index]
	if has(kind, index) or coins < int(item["price"]):
		return false
	coins -= int(item["price"])
	owned[kind + ":" + str(item["id"])] = true
	if kind == "chip":
		chip = maxi(chip, index)
	elif kind == "room":
		room = index
	elif item["id"] == "corner":
		robot_time = Time.get_unix_time_from_system()
	save_game()
	changed.emit()
	return true


func earn(amount: int) -> void:
	coins += amount
	save_game()
	changed.emit()


func fill_orders() -> void:
	while orders.size() < 3:
		orders.append(_new_order())


func _new_order() -> Dictionary:
	var busy: Array[String] = []
	for order in orders:
		busy.append(str(order["name"]))
	var who: Dictionary = CUSTOMERS.pick_random()
	while who["name"] in busy:
		who = CUSTOMERS.pick_random()
	# İlk müşteriler sade ister, sonra istekler çoğalır.
	return {
		"name": who["name"],
		"reason": REASONS.pick_random(),
		"shell": owned_list("color").pick_random(),
		"fan": owned_list("fan").pick_random() if owned_list("fan").size() > 1 and randf() < 0.7 else -1,
		"fan_color": owned_list("color").pick_random() if served >= 2 and randf() < 0.6 else -1,
	}


func customer(who: String) -> Dictionary:
	for item in CUSTOMERS:
		if item["name"] == who:
			return item
	return CUSTOMERS[0]


func base_pay() -> int:
	return roundi(45.0 * float(CHIPS[chip]["power"]) * float(ROOMS[room]["bonus"]))


## Siparişle kartı karşılaştırır. Yanlış renk ceza değildir, yalnızca bahşiş azalır.
func judge(order: Dictionary, made: Dictionary) -> Dictionary:
	var wishes := 0
	var met := 0
	for key: String in ["shell", "fan", "fan_color"]:
		if int(order.get(key, -1)) >= 0:
			wishes += 1
			met += 1 if int(order[key]) == int(made[key]) else 0
	return {"wishes": wishes, "met": met, "pay": base_pay(), "tip": roundi(base_pay() * 0.35 * met)}


func order_reward(order: Dictionary) -> int:
	var result := judge(order, order)
	return int(result["pay"]) + int(result["tip"])


func deliver(order: Dictionary, made: Dictionary) -> Dictionary:
	var result := judge(order, made)
	orders.erase(order)
	served += 1
	fill_orders()
	earn(int(result["pay"]) + int(result["tip"]))
	return result


func robot_level() -> int:
	var level := 0
	for i in ROBOT_STEPS.size():
		if robot_points >= ROBOT_STEPS[i]:
			level = i
	return level if robot_points > 0 else 0


func feed_robot() -> bool:
	var before := robot_level()
	robot_points += 1 + chip
	if before == 0:
		robot_time = Time.get_unix_time_from_system()
	save_game()
	changed.emit()
	return robot_level() > before


## Robot kasadaki kartlarla küçük işler yapar; kazandığını kutuda biriktirir.
func robot_savings() -> int:
	var level := robot_level()
	if level == 0 or not has_decor("corner"):
		return 0
	var minutes := maxf(0.0, Time.get_unix_time_from_system() - robot_time) / 60.0
	return mini(floori(minutes * level * 5.0), level * 60)


func collect_robot() -> int:
	var amount := robot_savings()
	if amount > 0:
		robot_time = Time.get_unix_time_from_system()
		earn(amount)
	return amount


func save_game() -> void:
	if not saving:
		return
	var data := {
		"version": 1, "coins": coins, "served": served, "owned": owned.keys(), "hidden": hidden.keys(),
		"chip": chip, "room": room, "design": design, "orders": orders, "robot_points": robot_points,
		"robot_time": robot_time,
	}
	if normal():
		data["sim"] = sim.to_data()
	if ai():
		data["lab"] = lab.to_data()
	_write(SAVES[mode], data)


func save_settings() -> void:
	if saving:
		_write(SETTINGS_PATH, {"sound": sound_on, "music": music_on})


func _load_settings() -> void:
	# İlk sürümde ses ayarı oyunun kaydındaydı.
	var data := _read(SETTINGS_PATH if FileAccess.file_exists(SETTINGS_PATH) else SAVES["rahat"])
	sound_on = data.get("sound", true) == true
	music_on = data.get("music", true) == true


func _write(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Kayıt yazılamadı: %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(JSON.stringify(data))


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		push_warning("Kayıt okunamadı, yeni oyun açılıyor.")
		return {}
	return json.data


func load_game() -> void:
	reset()
	var data := _read(SAVES[mode])
	if data.is_empty():
		return
	coins = maxi(0, int(data.get("coins", 0)))
	served = maxi(0, int(data.get("served", 0)))
	for key: Variant in _array(data, "owned"):
		owned[str(key)] = true
	for key: Variant in _array(data, "hidden"):
		hidden[str(key)] = true
	chip = clampi(int(data.get("chip", 0)), 0, CHIPS.size() - 1)
	room = clampi(int(data.get("room", 0)), 0, ROOMS.size() - 1)
	robot_points = maxi(0, int(data.get("robot_points", 0)))
	robot_time = float(data.get("robot_time", 0.0))
	if data.get("design") is Dictionary:
		design = _clean(data["design"])
	orders.clear()
	for item: Variant in _array(data, "orders"):
		if item is Dictionary and orders.size() < 3:
			var order := _clean(item)
			order["name"] = str(item.get("name", "Selin"))
			order["reason"] = str(item.get("reason", REASONS[0]))
			orders.append(order)
	fill_orders()
	if normal() and data.get("sim") is Dictionary:
		sim.from_data(data["sim"])
	if ai() and data.get("lab") is Dictionary:
		away = lab.from_data(data["lab"])
		coins += int(away.get("coins", 0))


func _array(data: Dictionary, key: String) -> Array:
	return data[key] if data.get(key) is Array else []


func _clean(from: Dictionary) -> Dictionary:
	return {
		"fan": clampi(int(from.get("fan", 0)), -1, FANS.size() - 1),
		"shell": clampi(int(from.get("shell", 0)), 0, COLORS.size() - 1),
		"fan_color": clampi(int(from.get("fan_color", 5)), -1, COLORS.size() - 1),
		"name": str(from.get("name", "Fıstık")).left(12),
	}
