class_name Builder
extends Node3D
## Kart yapımı: tepsiden sürükle, yerine bırak; sonra boya, isim ver, çalıştır.

signal step_changed(step: Step)
signal finished
## Normal mod: seçilen parça yerine oturdu.
signal part_done(kind: String, tier: int)
signal snapped_in
signal dropped
signal picked_up
signal spraying(active: bool)

enum Step { NONE, CHIP, MEMORY, COOLER, SHROUD, FAN, PAINT, NAME, TEST }

const HINTS: Dictionary[Step, String] = {
	Step.CHIP: "Çipi yuvasına koy",
	Step.MEMORY: "Bellekleri çevresine diz",
	Step.COOLER: "Soğutucuyu üstüne oturt",
	Step.SHROUD: "Kapağı kapat",
	Step.FAN: "Bir fan seç, yerine tak",
	Step.PAINT: "Renk seç, parmağınla boya",
	Step.NAME: "Kartına bir isim ver",
	Step.TEST: "Hazır mı bakalım?",
}
## Tepsi tezgâhın önünde, kucakta durur.
const TRAY_POS := Vector3(0.12, 0.95, 0.31)
const HOLD_HEIGHT := 0.34
const SNAP := 0.21
const MEMORY_PAIRS: Array[Array] = [["mem0", "mem1"], ["mem2", "mem3"], ["mem4", "mem5"]]

const KIND_OF: Dictionary[Step, String] = {
	Step.CHIP: "chip", Step.MEMORY: "memory", Step.COOLER: "cooler", Step.SHROUD: "shell", Step.FAN: "fan",
}

@export var card: Card
@export var camera: Camera3D

var step := Step.NONE
## Sürüklenebilir parçalar: {node, rest (karta göre), homes: Array[Vector3], size, style}
var loose: Array[Dictionary] = []
var held: Dictionary = {}
var _goal := Vector3.ZERO
var _over := false
var _marks: Array[MeshInstance3D] = []
var _spray_last := Vector3.INF
var _press := Vector2.ZERO
var _busy := false
var _homes: Array = []
var _brush := -1
## Normal modda parçayı oyuncu seçer (offer), rahat modda tepsi kendi dolar.
var picking := false
var _tier := 0
var _painted := false


func start(pick := false) -> void:
	picking = pick
	_painted = false
	card.reset_parts()
	card.spinning = false
	card.set_shell(0)
	card.set_fan_color(5)
	for kind: String in ["memory", "cooler", "shell"]:
		card.set_part(kind, 0)
	card.set_chip(Game.chip)
	_brush = -1
	card.set_card_name("")
	for fan in card.fans:
		fan.queue_free()
	card.fans.clear()
	for id in card.part_ids():
		if id != "pcb":
			card.parts[id].visible = false
	_bring_tray()
	_enter(Step.CHIP)


func _bring_tray() -> void:
	card.tray.visible = true
	card.tray.global_rotation = Vector3.ZERO
	card.tray.global_position = TRAY_POS + Vector3(0.0, 0.0, 0.9)
	create_tween().tween_property(card.tray, "global_position", TRAY_POS, 0.6) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Tamire gelen kart hazırdır; doğrudan teste geçer.
func start_finished(build: Dictionary, look: Dictionary) -> void:
	picking = true
	_painted = true
	card.reset_parts()
	card.set_shell(int(look["shell"]))
	card.set_fan_color(int(look["fan_color"]))
	card.set_card_name(str(look["name"]))
	for kind: String in build:
		card.set_part(kind, build[kind])
	card.set_fans(build["fan"])
	card.spinning = false
	card.tray.visible = false
	_enter(Step.TEST)


## Seçilen parçayı tepsiye koyar. Takılmaya başlanmış parça değişmez.
func offer(tier: int) -> bool:
	if not KIND_OF.has(step) or _busy or not held.is_empty() or (step == Step.MEMORY and loose.size() in [1, 2]):
		return false
	_clear_loose()
	_tier = tier
	card.set_part(KIND_OF[step], tier)
	_lay_parts([tier])
	return true


## Verilen parçaya kadar söker; üstündekiler sırayla yeniden takılır.
func rework(kind: String) -> void:
	var target: Step = KIND_OF.find_key(kind)
	card.spinning = false
	for fan in card.fans:
		fan.queue_free()
	card.fans.clear()
	if target <= Step.SHROUD:
		card.parts["shroud"].visible = false
	if target <= Step.COOLER:
		card.parts["cooler"].visible = false
	if target <= Step.MEMORY:
		for i in 6:
			card.parts["mem%d" % i].visible = false
	if target <= Step.CHIP:
		card.parts["chip"].visible = false
	_bring_tray()
	_enter(target)


## Parça yerine otururken bırakılmaz; olmadıysa false döner.
func cancel() -> bool:
	if _busy:
		return false
	step = Step.NONE
	held = {}
	_busy = false
	_clear_loose()
	_clear_marks()
	card.tray.visible = false
	card.reset_parts()
	card.load_design()
	card.spinning = true
	spraying.emit(false)
	return true


func _enter(next: Step) -> void:
	step = next
	held = {}
	_clear_loose()
	_clear_marks()
	if KIND_OF.has(step):
		if not picking:
			_lay_parts(Game.owned_list("fan") if step == Step.FAN else ([0] as Array[int]))
	elif step == Step.PAINT or (step == Step.TEST and card.tray.visible):
		create_tween().tween_property(card.tray, "global_position", TRAY_POS + Vector3(0.0, 0.0, 0.9), 0.5) \
			.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	step_changed.emit(step)


func _lay_parts(styles: Array) -> void:
	match step:
		Step.CHIP:
			_lay(card.parts["chip"], Vector3(0.0, 0.0, 0.0), [card.homes["chip"]], Vector2(0.30, 0.30))
		Step.MEMORY:
			for i in MEMORY_PAIRS.size():
				var pair: Array = MEMORY_PAIRS[i]
				var first := card.parts[pair[0]]
				var second := card.parts[pair[1]]
				_lay(first, Vector3((i - 1) * 0.42, 0.0, 0.0), [card.homes[pair[0]], card.homes[pair[1]]], Vector2(0.14, 0.14))
				loose[i]["twin"] = second
				second.visible = true
				second.position = _tray_local(Vector3((i - 1) * 0.42 + 0.14, 0.0, 0.0))
		Step.COOLER:
			_lay(card.parts["cooler"], Vector3.ZERO, [card.homes["cooler"]], Vector2(1.04, 0.48))
		Step.SHROUD:
			_lay(card.parts["shroud"], Vector3(0.0, 0.03, 0.0), [card.homes["shroud"]], Vector2(1.24, 0.60))
		Step.FAN:
			for i in styles.size():
				_lay(card.make_fan(styles[i]), Vector3((i - (styles.size() - 1) * 0.5) * 0.46, 0.0, 0.0), Card.FAN_HOMES, Vector2(0.44, 0.44))
				loose[i]["style"] = styles[i]


func _tray_local(offset: Vector3) -> Vector3:
	return card.to_local(TRAY_POS + Vector3(0.0, 0.024, 0.0) + offset)


func _lay(node: Node3D, offset: Vector3, places: Array, size: Vector2) -> void:
	var rest := _tray_local(offset)
	node.visible = true
	node.position = rest + Vector3(0.0, 0.0, 0.9 if step == Step.CHIP else 0.0)
	var slide := create_tween()
	slide.tween_property(node, "position", rest, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# Büyük parçalar tepsiye sığsın diye biraz küçük durur, ele alınca büyür.
	var resting := Vector3.ONE * (0.8 if size.x > 1.0 else 1.0)
	node.scale = resting * 0.6
	slide.parallel().tween_property(node, "scale", resting, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	loose.append({"node": node, "rest": rest, "homes": places, "size": size, "slide": slide, "scale": resting})


func _clear_loose() -> void:
	for item in loose:
		if item.has("style") and not (item["node"] in card.fans):
			(item["node"] as Node3D).queue_free()
	loose.clear()


func _clear_marks() -> void:
	for mark in _marks:
		mark.queue_free()
	_marks.clear()


func _show_marks(item: Dictionary) -> void:
	_clear_marks()
	for home: Vector3 in item["homes"]:
		var mark := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		var size: Vector2 = item["size"]
		plane.size = size + Vector2.ONE * 0.08
		var material := ShaderMaterial.new()
		material.shader = load("res://shaders/target.gdshader")
		material.set_shader_parameter("size", size)
		material.render_priority = 5
		plane.material = material
		mark.mesh = plane
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.add_child(mark)
		mark.position = home + Vector3(0.0, 0.012, 0.0)
		_marks.append(mark)


## Parmağın altındaki nokta, verilen yükseklikteki düzlemde (kart koordinatı).
func _on_plane(screen: Vector2, height: float) -> Vector3:
	var hit: Variant = Plane(Vector3.UP, card.to_global(Vector3(0.0, height, 0.0)).y) \
		.intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return card.to_local(hit) if hit is Vector3 else Vector3.ZERO


func press(screen: Vector2) -> void:
	_press = screen
	if _busy:
		return
	if step == Step.PAINT:
		_spray_last = Vector3.INF
		drag(screen)
		return
	var best := INF
	var chosen := {}
	for item in loose:
		var node: Node3D = item["node"]
		var p := _on_plane(screen, node.position.y)
		var size: Vector2 = item["size"]
		var gap := Vector2(maxf(absf(p.x - node.position.x) - size.x * 0.5, 0.0), maxf(absf(p.z - node.position.z) - size.y * 0.5, 0.0)).length()
		if item.has("twin"):
			gap = minf(gap, Vector2(p.x - (item["twin"] as Node3D).position.x, p.z - (item["twin"] as Node3D).position.z).length() - 0.07)
		if gap < 0.12 and gap < best:
			best = gap
			chosen = item
	if chosen.is_empty():
		return
	held = chosen
	(held["slide"] as Tween).kill()
	_homes = held["homes"]
	_show_marks(held)
	picked_up.emit()
	drag(screen)


func drag(screen: Vector2) -> void:
	if step == Step.PAINT:
		var at := _on_plane(screen, 0.345)
		if absf(at.x) > 0.75 or absf(at.z) > 0.45 or screen.distance_to(_press) < 6.0 and _spray_last == Vector3.INF:
			return
		spraying.emit(true)
		var from := at if _spray_last == Vector3.INF else _spray_last
		var count := maxi(1, ceili(from.distance_to(at) / 0.06))
		for i in count:
			card.spray(from.lerp(at, float(i + 1) / count))
		_spray_last = at
		return
	if held.is_empty():
		return
	# Parça parmağın biraz üstünde durur ki el onu kapatmasın.
	var p := _on_plane(screen, HOLD_HEIGHT) + Vector3(0.0, 0.0, -0.07)
	var home := _nearest_home(p)
	_over = Vector2(p.x - home.x, p.z - home.z).length() < SNAP
	_goal = home + Vector3(0.0, 0.10, 0.0) if _over else p


func release(screen: Vector2) -> void:
	if step == Step.PAINT:
		spraying.emit(false)
		if _spray_last == Vector3.INF:
			_dab_fan(screen)
		elif card.coverage() > 0.80:
			card.finish_paint()
		return
	if held.is_empty() or _busy:
		return
	drag(screen)
	var item := held
	held = {}
	_clear_marks()
	if _over:
		_place(item, _nearest_home(_goal))
	else:
		dropped.emit()
		var back := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		back.tween_property(item["node"], "position", item["rest"], 0.35)
		back.tween_property(item["node"], "rotation", Vector3.ZERO, 0.35)
		back.tween_property(item["node"], "scale", item["scale"], 0.35)
		if item.has("twin"):
			back.tween_property(item["twin"], "position", (item["rest"] as Vector3) + Vector3(0.14, 0.0, 0.0), 0.4)
		item["slide"] = back


func _nearest_home(p: Vector3) -> Vector3:
	var best: Vector3 = _homes[0]
	for home: Vector3 in _homes:
		if Vector2(p.x - home.x, p.z - home.z).length() < Vector2(p.x - best.x, p.z - best.z).length():
			best = home
	return best


func _place(item: Dictionary, home: Vector3) -> void:
	_busy = true
	loose.erase(item)
	var node: Node3D = item["node"]
	await _drop_in(node, home)
	if step == Step.NONE:
		return
	# Çiftin eşi kendi kendine karşı yuvaya zıplar.
	var other := Vector3.INF
	for place: Vector3 in item["homes"]:
		if not place.is_equal_approx(home):
			other = place
	if item.has("twin"):
		await _hop(item["twin"], other)
	elif item.has("style"):
		var style: int = item["style"]
		card.fan_style = style
		var twin := card.make_fan(style)
		twin.position = item["rest"]
		card.fans.assign([node, twin] if home.x < 0.0 else [twin, node])
		await _hop(twin, other)
	if step == Step.NONE:
		return
	_busy = false
	if loose.is_empty() or step == Step.FAN:
		if picking:
			part_done.emit(KIND_OF[step], _tier)
		_enter(Step.TEST if step == Step.FAN and _painted else (step + 1) as Step)


func _drop_in(node: Node3D, home: Vector3) -> void:
	var tween := create_tween()
	tween.tween_property(node, "position", home, 0.13).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.parallel().tween_property(node, "rotation", Vector3.ZERO, 0.13)
	tween.tween_callback(func() -> void: snapped_in.emit())
	tween.tween_property(node, "scale", Vector3(1.05, 0.86, 1.05), 0.06)
	tween.tween_property(node, "scale", Vector3.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished


func _hop(node: Node3D, home: Vector3) -> void:
	var from := node.position
	var tween := create_tween()
	tween.tween_method(func(t: float) -> void:
		node.position = from.lerp(home, t) + Vector3.UP * sin(t * PI) * 0.28, 0.0, 0.92, 0.34)
	await tween.finished
	await _drop_in(node, home)


func _dab_fan(screen: Vector2) -> void:
	var at := _on_plane(screen, 0.30)
	for home in Card.FAN_HOMES:
		if Vector2(at.x - home.x, at.z - home.z).length() < 0.21:
			card.set_fan_color(card.shell_color if _brush < 0 else _brush)
			snapped_in.emit()
			for fan in card.fans:
				var tween := create_tween()
				tween.tween_property(fan, "rotation:y", fan.rotation.y + TAU / 3.0, 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			return


## fans = true ise renk doğrudan fanlara gider.
func choose_color(index: int, fans := false) -> void:
	if fans:
		card.set_fan_color(index)
		return
	_brush = index
	card.start_paint(index)


func paint_done() -> void:
	card.finish_paint()
	_enter(Step.NAME)


func choose_name(text: String) -> void:
	card.set_card_name(text)
	_painted = true
	snapped_in.emit()
	_enter(Step.TEST)


func test_card() -> void:
	step = Step.NONE
	card.tray.visible = false
	card.spinning = true
	var tween := create_tween()
	tween.tween_property(card, "position:y", card.position.y + 0.09, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(card, "position:y", card.position.y, 0.20).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	finished.emit()


func _process(delta: float) -> void:
	if held.is_empty():
		return
	var node: Node3D = held["node"]
	var pull := 1.0 - exp(-delta * 18.0)
	var before := node.position
	node.position = node.position.lerp(_goal, pull)
	node.scale = node.scale.lerp(Vector3.ONE, pull)
	# Hareket yönüne hafif yatma; elde duran bir şey gibi.
	var sway := (node.position - before) / maxf(delta, 0.001)
	var tilt := Vector3(clampf(sway.z * 0.05, -0.16, 0.16), 0.0, clampf(-sway.x * 0.05, -0.16, 0.16))
	node.rotation = node.rotation.lerp(tilt, pull)
	if held.has("twin"):
		var twin: Node3D = held["twin"]
		twin.position = twin.position.lerp(node.position + Vector3(0.14, 0.0, 0.0), 1.0 - exp(-delta * 12.0))
