class_name Lab
extends RefCounted
## AI modunun kuralları: cihazlar, kablolar, ışıklar, ısı, eğitim, sınav, gelir. Sahneye dokunmaz.

const TIERS := ["Nohut kart", "Fındık kart", "Ceviz kart", "Kestane kart"]
const POWER: Array[float] = [1.0, 3.0, 8.0, 20.0]
const LIGHTS: Array[int] = [1, 1, 2, 3]
const PRICES: Array[int] = [60, 220, 750, 2400]
## Kart kaçıncı modelden sonra satılır.
const TIER_GEN: Array[int] = [1, 2, 3, 5]
const CAPS: Array[int] = [10, 20, 40, 80, 130]
const CAP_PRICES: Array[int] = [0, 400, 1800, 7000, 20000]
const RACK_PRICES: Array[int] = [500, 1300, 2800, 5000, 9000, 13000, 18000, 24000, 31000, 40000]
const LAB_RACKS := 4
const HALL_PRICE := 9000
const HALL_GEN := 6
const KLIMA_PRICE := 1500
const FAN_PRICE := 60
const MAX_FANS := 2
## Bir modelin eğitimi için gereken güç x saniye.
const NEED: Array[float] = [55.0, 330.0, 1300.0, 5200.0, 15000.0, 36000.0, 80000.0, 150000.0]
const PRIZE: Array[int] = [160, 420, 950, 2200, 4800, 9000, 15000, 24000]
const RATE: Array[float] = [6.0, 16.0, 38.0, 85.0, 170.0, 320.0, 560.0, 900.0]
const GRADES := {"S": 1.3, "A": 1.0, "B": 0.75, "C": 0.35}
const EXAM_AT := 60.0
const ASK_EVERY := 11.0
const TOPICS := {
	"resim": {"name": "Resim", "note": "Ödülü biraz fazla"},
	"muzik": {"name": "Müzik", "note": "Biraz çabuk öğrenir"},
	"sohbet": {"name": "Sohbet", "note": "Biraz fazla kazandırır"},
	"oyun": {"name": "Oyun", "note": "Cevapların çok işe yarar"},
}

var rng := RandomNumberGenerator.new()
var gen := 1
var ai_name := ""
var topic := ""
var smarts := 0.0
var training := false
var devices: Array[Dictionary] = []
var spare: Array[Dictionary] = []
var cap := 0
var klima := false
var hall := false
## Yayınlanan modeller: {name, topic, gen, grade}
var models: Array[Dictionary] = []
## Yanlış öğretilen soruların sırası.
var wrong: Array[int] = []
var question: Dictionary = {}
var _ask_in := 5.0
var _purse := 0.0


func _init() -> void:
	rng.randomize()
	devices.append(new_device("pc"))
	spare.append(new_card(0))


static func new_device(type: String) -> Dictionary:
	var count := 1 if type == "pc" else 4
	var cards: Array[Dictionary] = []
	var links: Array[bool] = []
	links.resize(count - 1)
	return {"type": type, "brain": type != "pc", "psu": type != "pc", "power": false, "net": false, "cards": cards, "links": links, "fans": 0}


static func new_card(tier: int, own := false, look := {}) -> Dictionary:
	return {
		"tier": tier, "own": own, "shell": int(look.get("shell", [0, 2, 1, 5][tier])),
		"fan_color": int(look.get("fan_color", [5, 0, 0, 0][tier])), "name": str(look.get("name", "")),
	}


static func slots(device: Dictionary) -> int:
	return 1 if device["type"] == "pc" else 4


static func card_power(card: Dictionary) -> float:
	return POWER[card["tier"]] * (1.25 if card["own"] else 1.0)


static func card_title(card: Dictionary) -> String:
	return "%s (%s)" % [card["name"], (TIERS[card["tier"]] as String).split(" ")[0]] if card["name"] != "" else TIERS[card["tier"]]


# --- cihazlar ---------------------------------------------------------------

## Kart zincire sarı kabloyla bağlı mı?
static func linked(device: Dictionary, index: int) -> bool:
	for i in index:
		if not device["links"][i]:
			return false
	return index < (device["cards"] as Array).size()


static func live(device: Dictionary) -> bool:
	return device["brain"] and device["psu"] and device["power"] and device["net"]


static func device_lights(device: Dictionary) -> int:
	var sum := 0
	for card: Dictionary in device["cards"]:
		sum += LIGHTS[card["tier"]]
	return sum


## 0 mavi, 1 sarı, 2 kırmızı
func heat(device: Dictionary) -> int:
	var sum := device_lights(device) * (2 if device["type"] == "pc" else 1)
	sum -= int(device["fans"]) * 3 + (2 if klima else 0)
	return 0 if sum <= 2 else (1 if sum <= 4 else 2)


func device_power(device: Dictionary) -> float:
	if not live(device):
		return 0.0
	var sum := 0.0
	for i in (device["cards"] as Array).size():
		if linked(device, i):
			sum += card_power(device["cards"][i])
	return sum * [1.0, 0.8, 0.5][heat(device)]


func power() -> float:
	var sum := 0.0
	for device in devices:
		sum += device_power(device)
	return sum


func used_lights() -> int:
	var sum := 0
	for device in devices:
		if device["power"]:
			sum += device_lights(device)
	return sum


func max_lights() -> int:
	return CAPS[cap]


func racks() -> int:
	return devices.size() - 1


## Parça hangi yuvalara girer? Boş yer varsa sıradakine, yoksa daha zayıf kartın yerine.
func card_homes(device: Dictionary, card: Dictionary) -> Array[int]:
	var homes: Array[int] = []
	var cards: Array = device["cards"]
	if cards.size() < slots(device):
		homes.append(cards.size())
		return homes
	for i in cards.size():
		if card_power(card) > card_power(cards[i]):
			homes.append(i)
	return homes


func fits_lights(device: Dictionary, card: Dictionary, slot: int) -> bool:
	if not device["power"]:
		return true
	var extra := LIGHTS[card["tier"]]
	if slot < (device["cards"] as Array).size():
		extra -= LIGHTS[device["cards"][slot]["tier"]]
	return used_lights() + extra <= max_lights()


func insert_card(device: Dictionary, index: int, slot: int) -> bool:
	if index < 0 or index >= spare.size() or not slot in card_homes(device, spare[index]) or not fits_lights(device, spare[index], slot):
		return false
	var card: Dictionary = spare.pop_at(index)
	if slot < (device["cards"] as Array).size():
		spare.append(device["cards"][slot])
		device["cards"][slot] = card
	else:
		(device["cards"] as Array).append(card)
	return true


func can_plug(device: Dictionary, cable: String) -> bool:
	return cable != "power" or used_lights() + device_lights(device) <= max_lights()


## cable: "power", "net" ya da "link0".."link2"
func plug(device: Dictionary, cable: String) -> bool:
	if not can_plug(device, cable):
		return false
	if cable.begins_with("link"):
		device["links"][int(cable.right(1))] = true
	else:
		device[cable] = true
	return true


func open_cables(device: Dictionary) -> Array[String]:
	var list: Array[String] = []
	if not device["power"]:
		list.append("power")
	if not device["net"]:
		list.append("net")
	for i in (device["cards"] as Array).size() - 1:
		if not device["links"][i]:
			list.append("link%d" % i)
	return list


func complete(device: Dictionary) -> bool:
	return device["brain"] and device["psu"] and not (device["cards"] as Array).is_empty() and open_cables(device).is_empty()


# --- dükkân -----------------------------------------------------------------

func rack_price() -> int:
	if racks() >= (RACK_PRICES.size() if hall else LAB_RACKS):
		return -1
	return RACK_PRICES[racks()]


func cap_price() -> int:
	return CAP_PRICES[cap + 1] if cap < CAPS.size() - 1 else -1


func own_price(tier: int) -> int:
	return PRICES[tier] / 2


## Satınca yarı fiyatın biraz altı geri gelir.
func sell_price(card: Dictionary) -> int:
	return roundi(PRICES[card["tier"]] * (0.35 if not card["own"] else 0.45))


func unlocked(tier: int) -> bool:
	return gen >= TIER_GEN[tier]


func best_tier() -> int:
	var best := 0
	for i in TIERS.size():
		if unlocked(i):
			best = i
	return best


# --- eğitim -----------------------------------------------------------------

static func _grow(list: Array, index: int, factor: float) -> float:
	return float(list[index]) if index < list.size() else float(list[-1]) * pow(factor, index - list.size() + 1)


func need() -> float:
	return _grow(NEED, gen - 1, 1.7)


func prize(grade: String) -> int:
	return roundi(_grow(PRIZE, gen - 1, 1.5) * float(GRADES[grade]) * (1.15 if topic == "resim" else 1.0))


static func model_rate(model: Dictionary) -> float:
	return _grow(RATE, int(model["gen"]) - 1, 1.5) * float(GRADES[model["grade"]]) * (1.15 if model["topic"] == "sohbet" else 1.0)


## Saniyede kaç puan akıllanır?
func speed() -> float:
	return power() * (1.12 if topic == "muzik" else 1.0) / need() * 100.0


func seconds_left() -> float:
	return (100.0 - smarts) / speed() if speed() > 0.0 else -1.0


## Dakikada kazanılan para (elektrik düşülmüş).
func income() -> float:
	var sum := 0.0
	for model in models:
		sum += model_rate(model)
	return maxf(0.0, sum - (used_lights() * 0.4 if training else 0.0))


func start(new_name: String, new_topic: String) -> void:
	ai_name = new_name
	topic = new_topic
	smarts = 0.0
	wrong.clear()
	resume()


func resume() -> void:
	# Tam akıllı ama yanlış öğrenmişse geri dönüp düzeltebilsin.
	if smarts >= 100.0:
		smarts = 75.0
	training = true
	question = {}
	_ask_in = 5.0


func can_exam() -> bool:
	return ai_name != "" and smarts >= EXAM_AT


## Kazanılan tam parayı döndürür.
func tick(delta: float, asking := true) -> int:
	if training:
		smarts = minf(100.0, smarts + speed() * delta)
		if smarts >= 100.0:
			training = false
			question = {}
		elif asking and question.is_empty() and power() > 0.0:
			_ask_in -= delta
			if _ask_in <= 0.0:
				_new_question()
	_purse += income() * delta / 60.0
	var whole := floori(_purse)
	_purse -= whole
	return whole


func _new_question() -> void:
	_ask_in = ASK_EVERY
	var bank: Array = LabTalk.BANK[topic]
	var index := rng.randi_range(0, bank.size() - 1)
	if not wrong.is_empty() and rng.randf() < 0.7:
		index = wrong[rng.randi_range(0, wrong.size() - 1)]
	var right := rng.randf() < 0.5
	question = {"index": index, "q": bank[index][0], "said": bank[index][1 if right else 2], "right": right}


## Oyuncu "Doğru" ya da "Yanlış" dedi. İyi öğrettiyse true.
func answer(says_right: bool) -> bool:
	if question.is_empty():
		return false
	var index: int = question["index"]
	var good: bool = says_right == question["right"]
	question = {}
	_ask_in = ASK_EVERY
	if good:
		wrong.erase(index)
		smarts = minf(99.9, smarts + speed() * (12.0 if topic == "oyun" else 7.0))
	elif not index in wrong:
		wrong.append(index)
	return good


# --- sınav ------------------------------------------------------------------

func exam() -> Dictionary:
	training = false
	question = {}
	var bank: Array = LabTalk.BANK[topic]
	var picks: Array[int] = []
	for index in wrong:
		if picks.size() < 5:
			picks.append(index)
	var bad := picks.size()
	while picks.size() < 5:
		var index := rng.randi_range(0, bank.size() - 1)
		if not index in picks:
			picks.append(index)
	bad = maxi(bad, 0 if smarts >= 97.0 else (1 if smarts >= 80.0 else 2))
	var rows: Array[Dictionary] = []
	for i in 5:
		rows.append({"q": bank[picks[i]][0], "said": bank[picks[i]][2 if i < bad else 1], "ok": i >= bad})
	# Yanlışlar hep başta gelmesin.
	for i in range(4, 0, -1):
		var j := rng.randi_range(0, i)
		var swap := rows[i]
		rows[i] = rows[j]
		rows[j] = swap
	var score := 5 - bad
	var grade: String = {5: "S", 4: "A", 3: "B"}.get(score, "C")
	return {"rows": rows, "score": score, "grade": grade, "prize": prize(grade)}


func publish(result: Dictionary) -> int:
	models.append({"name": ai_name, "topic": topic, "gen": gen, "grade": result["grade"]})
	gen += 1
	ai_name = ""
	smarts = 0.0
	training = false
	wrong.clear()
	question = {}
	return int(result["prize"])


# --- tek görev --------------------------------------------------------------

## Ekranda hep tek iş yazar. device: hangi cihazla ilgili (-1 = yok).
func task(coins: int) -> Dictionary:
	for i in devices.size():
		var device := devices[i]
		var text := _device_task(device)
		if text != "":
			return {"text": text, "device": i}
	if training:
		if question.is_empty():
			for i in devices.size():
				if heat(devices[i]) == 2 and int(devices[i]["fans"]) < MAX_FANS and coins >= FAN_PRICE:
					return {"text": "Burası çok ısındı, yanına fan koy", "device": i}
		return {"text": "%s öğreniyor, sorularını cevapla" % ai_name, "device": -1}
	if can_exam() and smarts >= 100.0:
		return {"text": "%s hazır, sınava sok" % ai_name, "device": -1}
	if ai_name != "":
		return {"text": "Eğitime devam et", "device": -1}
	for i in devices.size():
		for k in spare.size():
			for slot in card_homes(devices[i], spare[k]):
				if fits_lights(devices[i], spare[k], slot):
					return {"text": "Yeni kartını tak", "device": i}
	if gen >= 3:
		for i in devices.size():
			if heat(devices[i]) > 0 and int(devices[i]["fans"]) < MAX_FANS and coins >= FAN_PRICE:
				return {"text": "Isınan cihazın yanına fan koy", "device": i}
	if gen == 2 and best_owned() == 0 and coins >= PRICES[1]:
		return {"text": "Dükkândan daha güçlü bir kart al", "device": -1}
	if gen >= 4 and racks() == 0 and coins >= RACK_PRICES[0]:
		return {"text": "Dükkândan sunucu dolabı al", "device": -1}
	return {"text": "%d. modelini eğit" % gen, "device": -1}


func best_owned() -> int:
	var best := 0
	for card in spare:
		best = maxi(best, card["tier"])
	for device in devices:
		for card: Dictionary in device["cards"]:
			best = maxi(best, card["tier"])
	return best


func _device_task(device: Dictionary) -> String:
	if not device["brain"]:
		return "Beyni kasaya tak"
	if not device["psu"]:
		return "Güç kutusunu yerine koy"
	if (device["cards"] as Array).is_empty():
		if not spare.is_empty():
			return "Ekran kartını tak" if device["type"] == "pc" else "Dolaba kart tak"
		return "" if device["type"] != "pc" else "Dükkândan bir kart al"
	for cable in open_cables(device):
		if not can_plug(device, cable):
			return "Işık yetmiyor, dükkândan hat al"
		return {"power": "Turuncu kabloyu prize tak", "net": "Mavi kabloyu tak"}.get(cable, "Sarı kabloyla kartları bağla")
	return ""


# --- kayıt ------------------------------------------------------------------

func to_data() -> Dictionary:
	return {
		"gen": gen, "name": ai_name, "topic": topic, "smarts": smarts, "training": training, "devices": devices, "spare": spare,
		"cap": cap, "klima": klima, "hall": hall, "models": models, "wrong": wrong, "time": Time.get_unix_time_from_system(),
	}


static func _yes(value: Variant) -> bool:
	return value is bool and value


static func _num(from: Dictionary, key: String, low: int, high: int, fallback := 0) -> int:
	var value: Variant = from.get(key)
	return clampi(int(value), low, high) if value is float or value is int else fallback


static func _card(from: Variant) -> Dictionary:
	if not from is Dictionary:
		return {}
	var card := new_card(_num(from, "tier", 0, 3), _yes(from.get("own")))
	card["shell"] = _num(from, "shell", 0, Game.COLORS.size() - 1)
	card["fan_color"] = _num(from, "fan_color", 0, Game.COLORS.size() - 1)
	card["name"] = str(from.get("name", "")).left(12)
	return card


static func _list(from: Dictionary, key: String) -> Array:
	return from[key] if from.get(key) is Array else []


## Bozuk kayıtta bile oynanabilir bir durum kurar. Yokken olanları döndürür: {coins, smarts}
func from_data(data: Dictionary) -> Dictionary:
	gen = _num(data, "gen", 1, 999, 1)
	topic = str(data.get("topic", ""))
	ai_name = str(data.get("name", "")).left(12) if TOPICS.has(topic) else ""
	smarts = float(_num(data, "smarts", 0, 100)) if ai_name != "" else 0.0
	training = _yes(data.get("training")) and ai_name != ""
	cap = _num(data, "cap", 0, CAPS.size() - 1)
	klima = _yes(data.get("klima"))
	hall = _yes(data.get("hall"))
	devices.clear()
	spare.clear()
	models.clear()
	wrong.clear()
	for item: Variant in _list(data, "devices"):
		if not item is Dictionary:
			continue
		var type := "pc" if devices.is_empty() else "rack"
		if devices.size() > (RACK_PRICES.size() if hall else LAB_RACKS):
			break
		var device := new_device(type)
		for key: String in ["brain", "psu", "power", "net"]:
			device[key] = device[key] or _yes(item.get(key))
		device["fans"] = _num(item, "fans", 0, MAX_FANS)
		for card: Variant in _list(item, "cards"):
			if (device["cards"] as Array).size() < slots(device) and not _card(card).is_empty():
				(device["cards"] as Array).append(_card(card))
		var links := _list(item, "links")
		for i in (device["links"] as Array).size():
			device["links"][i] = i < links.size() and links[i] is bool and links[i]
		devices.append(device)
	if devices.is_empty():
		devices.append(new_device("pc"))
	for item: Variant in _list(data, "spare"):
		if not _card(item).is_empty():
			spare.append(_card(item))
	if best_owned() == 0 and spare.is_empty() and (devices[0]["cards"] as Array).is_empty():
		spare.append(new_card(0))
	for device in devices:
		if used_lights() > max_lights():
			device["power"] = false
	for item: Variant in _list(data, "models"):
		if item is Dictionary and item.get("topic") is String and item.get("grade") is String and TOPICS.has(item.get("topic")) and GRADES.has(item.get("grade")):
			models.append({"name": str(item.get("name", "")).left(12), "topic": item["topic"], "gen": _num(item, "gen", 1, 999, 1), "grade": item["grade"]})
	for item: Variant in _list(data, "wrong"):
		if topic != "" and TOPICS.has(topic) and (item is float or item is int):
			var index := clampi(int(item), 0, (LabTalk.BANK[topic] as Array).size() - 1)
			if not index in wrong:
				wrong.append(index)
	var time: Variant = data.get("time")
	return away(Time.get_unix_time_from_system() - (float(time) if time is float or time is int else INF))


## Oyun kapalıyken yavaşça öğrenir, biraz da kazanır.
func away(seconds: float) -> Dictionary:
	if not is_finite(seconds) or seconds < 60.0:
		return {}
	var before := smarts
	var coins := roundi(income() * minf(seconds, 7200.0) / 60.0 * 0.5)
	if training:
		smarts = minf(100.0, smarts + speed() * 0.25 * minf(seconds, 28800.0))
		training = smarts < 100.0
	return {"coins": coins, "smarts": roundi(smarts - before)}
