extends Node3D
## Sahnenin yöneticisi: kamera, dokunma, yapım akışı, mekân, sesler.

enum View { ROOM, BENCH, OPEN, BUILD, FINISH, ROBOT, DEPOT, MENU, LAB, HALL, RIG }

## Kamera: konum, hedef, yatay görüş açısı (derece). Işık bu açılara göre işlendi.
const CAMERAS: Array[Array] = [
	[Vector3(3.3, 4.9, 6.6), Vector3(-0.1, 1.12, -0.45), 46.4],
	[Vector3(0.75, 2.95, 1.75), Vector3(0.13, 1.10, -0.60), 48.5],
	[Vector3(1.40, 4.60, 2.70), Vector3(0.16, 1.60, -0.66), 48.5],
	[Vector3(0.42, 3.60, 1.78), Vector3(0.12, 0.98, -0.17), 50.0],
	[Vector3(0.62, 3.10, 1.45), Vector3(0.13, 1.10, -0.56), 47.0],
	[Vector3(2.95, 2.25, 1.55), Vector3(2.85, 1.42, -1.42), 42.0],
	[Vector3(45.6, 6.2, 5.2), Vector3(42.95, 0.35, -1.75), 48.5],
	[Vector3(3.5, 4.6, 6.9), Vector3(0.2, 1.55, -0.45), 46.4],
	[Vector3(86.1, 4.4, 5.9), Vector3(84.25, 1.10, -3.0), 49.0],
	[Vector3(106.1, 4.4, 5.9), Vector3(104.25, 1.10, -3.0), 49.0],
]
const LAB_VIEWS := [View.LAB, View.HALL, View.RIG]
## Odadaki eşyaların zemindeki yumuşak gölgesi: x, y, z ve genişlik, derinlik.
const KITTEN_SHIFT := Vector3(0.22, 0.0, -1.02)
const SHADOWS := {
	"corner": [[2.65, 0.012, -1.35, 1.45, 1.0], [3.42, 0.012, -1.35, 0.75, 1.1]],
	"plant": [[2.44, 0.012, 0.50, 0.75, 0.7]],
	"record": [[3.15, 0.012, -0.12, 1.2, 1.1]],
	"mushroom": [[-1.05, 0.06, 1.94, 0.7, 0.6]],
	"kitten": [[1.77, 0.06, 0.55, 1.0, 0.85]],
}

@onready var camera: Camera3D = $Camera
@onready var card: Card = $Gpu
@onready var builder: Builder = $Builder
@onready var robot: Robot = $Robot
@onready var ui: Ui = $Ui/Root
@onready var depot: Depot = $Depot
@onready var normal: Normal = $Normal
@onready var lab_room: LabRoom = $Lab
@onready var ai: Ai = $Ai
@onready var cat: Node3D = $Bench/cat_001
@onready var decor: Node3D = $Decor
@onready var shadow: MeshInstance3D = $GpuShadow
@onready var fan_sound: AudioStreamPlayer = $Sounds/Fan
@onready var purr_sound: AudioStreamPlayer = $Sounds/Purr
@onready var spray_sound: AudioStreamPlayer = $Sounds/Spray
@onready var music: AudioStreamPlayer = $Sounds/Music

var view := View.ROOM
var order: Dictionary = {}
var _items: Dictionary[String, Node3D] = {}
var _shadows: Dictionary[String, Node3D] = {}
@onready var _room: Node3D = $Room
var _camera_from := Transform3D()
var _fov := 46.4
var _move: Tween
var _purr: Tween
var _spraying := false
var _track := 0


func _ready() -> void:
	get_tree().quit_on_go_back = false
	for node: Node in decor.find_children("*", "MeshInstance3D", true, false):
		_items[String(node.name)] = node
	robot.setup(_items["robot_head"])
	_items["kitten"].position += KITTEN_SHIFT
	_make_shadows()
	_make_bulbs()
	card.tray.visible = false
	depot.setup()
	normal.setup(self)
	lab_room.setup()
	ai.setup(self)
	depot.picked_up.connect(sound.bind("Clip"))
	depot.put_down.connect(func(ok: bool) -> void: sound("Snap" if ok else "Drop"))
	builder.step_changed.connect(_on_step)
	builder.finished.connect(_on_finished)
	builder.snapped_in.connect(func() -> void: _play($Sounds/Snap))
	builder.dropped.connect(func() -> void: _play($Sounds/Drop))
	builder.picked_up.connect(func() -> void: _play($Sounds/Clip))
	builder.spraying.connect(func(active: bool) -> void: _spraying = active)
	Game.changed.connect(_refresh_decor)
	get_viewport().size_changed.connect(_fit_camera)
	for player: AudioStreamPlayer in [$Sounds/Rain, fan_sound, purr_sound, spray_sound]:
		(player.stream as AudioStreamOggVorbis).loop = true
		player.volume_db = -80.0 if player != $Sounds/Rain else player.volume_db
		player.play()
	music.finished.connect(_next_track)
	_next_track()
	apply_sound()
	load_room()
	_refresh_decor()
	go(View.MENU, 0.0)


func _process(delta: float) -> void:
	var near := 16.0 if view == View.ROOM or view == View.ROBOT else 8.0
	var hum := card.fan_speed / 9.0
	if view in LAB_VIEWS and Game.ai():
		hum = 0.0 if Game.lab.power() <= 0.0 else (0.9 if Game.lab.training else 0.4)
	fan_sound.volume_db = linear_to_db(maxf(hum, 0.001)) - near
	spray_sound.volume_db = lerpf(spray_sound.volume_db, -14.0 if _spraying else -80.0, minf(1.0, delta * (18.0 if _spraying else 6.0)))
	var t := Time.get_ticks_msec() * 0.001
	_breathe(cat, sin(t * 1.4))
	if view == View.ROBOT:
		ui.place_bubble(camera.unproject_position(robot.mouth_point()))
	elif view == View.LAB or (view == View.RIG and ai.device == 0):
		ui.place_bubble(camera.unproject_position(lab_room.mouth_point()))


func _breathe(node: Node3D, amount: float) -> void:
	node.scale = Vector3(1.0 + amount * 0.006, 1.0 + amount * 0.022, 1.0 + amount * 0.006)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()


func go_back() -> void:
	if ui.sheet_open():
		if ui.sheet_closable():
			ui.close_sheet()
	elif view == View.MENU:
		get_tree().quit()
	elif view == View.ROOM:
		open_menu()
	elif view == View.BUILD or view == View.FINISH:
		cancel_build()
	elif view == View.LAB:
		open_menu()
	elif view == View.HALL or view == View.RIG:
		ai.back()
	else:
		go(View.BENCH if view == View.OPEN else View.ROOM)


# --- dokunma ----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if view == View.BUILD or view == View.FINISH:
		if tap and tap.button_index == MOUSE_BUTTON_LEFT:
			if tap.pressed:
				builder.press(tap.position)
			else:
				builder.release(tap.position)
		elif motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			builder.drag(motion.position)
		return
	if view == View.DEPOT:
		if tap and tap.button_index == MOUSE_BUTTON_LEFT:
			if tap.pressed:
				depot.press(tap.position)
			else:
				depot.release()
		elif motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			depot.drag(motion.position)
		return
	if view in LAB_VIEWS:
		if tap and tap.button_index == MOUSE_BUTTON_LEFT:
			if tap.pressed:
				ai.press(tap.position)
			else:
				lab_room.release()
		elif motion and motion.button_mask & MOUSE_BUTTON_MASK_LEFT:
			lab_room.drag(motion.position)
		return
	if tap == null or not tap.pressed or tap.button_index != MOUSE_BUTTON_LEFT:
		return
	if _hit(cat, tap.position):
		_pet(cat)
	elif view == View.ROBOT:
		talk()
	elif view == View.ROOM:
		if _shown("corner") and _hit(_items["robot_head"], tap.position):
			go(View.ROBOT)
		elif _shown("kitten") and _hit(_items["kitten"], tap.position):
			_pet(_items["kitten"])
		elif _shown("record") and _hit(_items["record"], tap.position):
			Game.music_on = not Game.music_on
			apply_sound()
			_play($Sounds/Clip)
			ui.toast("Plak çalıyor" if Game.music_on else "Plak durdu")
		else:
			_play($Sounds/Tap)
			go(View.BENCH)


## Eşyanın ekrandaki kutusuna dokunuldu mu?
func _hit(node: Node3D, at: Vector2) -> bool:
	var box := (node as MeshInstance3D).get_aabb()
	var area := Rect2(camera.unproject_position(node.to_global(box.get_center())), Vector2.ZERO)
	for i in 8:
		var corner := node.to_global(box.get_endpoint(i))
		if camera.is_position_behind(corner):
			return false
		area = area.expand(camera.unproject_position(corner))
	return area.grow(6.0).has_point(at)


# --- görünümler -------------------------------------------------------------

func go(next: View, time := 1.1) -> void:
	# AI modunda oda da masa da laboratuvardır.
	if Game.ai() and next in [View.ROOM, View.BENCH]:
		next = View.LAB
	# Depo ve laboratuvar başka odalardır; oraya kamera uçmaz, ekran kararıp açılır.
	if time > 0.0 and _place(view) != _place(next):
		if view == View.DEPOT:
			normal.leave_depot()
		ui.fade(go.bind(next, 0.0))
		return
	var was_open := view == View.OPEN
	view = next
	depot.visible = view == View.DEPOT
	lab_room.visible = view in LAB_VIEWS
	ui.hide_lab()
	ui.hide_menu()
	ui.hide_picker()
	ui.hide_test()
	ui.set_status(normal.status() if Game.normal() and view in [View.ROOM, View.BENCH] else "")
	if was_open != (view == View.OPEN):
		_set_open(view == View.OPEN)
	ui.say("")
	ui.hide_paint()
	ui.set_hint("")
	ui.set_slip({})
	ui.set_corner([])
	_refresh_actions()
	_move_camera(view, time)
	if view == View.ROBOT:
		talk()
	elif view == View.DEPOT:
		normal.enter_depot()
	elif view == View.MENU:
		ui.show_menu(choose_mode)
	elif view in LAB_VIEWS:
		ai.enter()


func _place(which: View) -> int:
	return 1 if which == View.DEPOT else (2 if which in LAB_VIEWS else 0)


func open_menu() -> void:
	Game.save_game()
	go(View.MENU)


func choose_mode(mode: String) -> void:
	_play($Sounds/Bell)
	ui.fade(func() -> void:
		Game.select(mode)
		card.load_design()
		load_room()
		_refresh_decor()
		go(View.ROOM, 0.0)
		if Game.normal() and Game.sim.day == 1 and Game.sim.points == 0:
			ui.show_welcome()
		if Game.ai():
			ai.greet())


func _refresh_actions() -> void:
	match view:
		View.ROOM:
			if Game.normal():
				ui.set_actions(normal.room_actions())
				ui.set_corner([["Dükkân", open_shop], ["Ayarlar", open_settings]])
				return
			var items: Array = [["Masaya otur", go.bind(View.BENCH), true]]
			if _shown("corner"):
				items.append(["Robotla konuş", go.bind(View.ROBOT)])
			ui.set_actions(items)
			ui.set_corner([["Dükkân", open_shop], ["Ayarlar", open_settings]])
		View.LAB, View.HALL, View.RIG:
			ai.refresh()
		View.MENU:
			ui.set_actions([])
		View.BENCH:
			if Game.normal():
				ui.set_actions(normal.bench_actions())
				ui.set_corner([["Parçalarına ayır", go.bind(View.OPEN)]])
				return
			ui.set_actions([["Odaya dön", go.bind(View.ROOM)], ["Yeni kart yap", open_orders, true], ["Parçalarına ayır", go.bind(View.OPEN)]])
			ui.set_corner([["Dükkân", open_shop]])
		View.OPEN:
			ui.set_actions([["Yerine tak", go.bind(View.BENCH), true]])
		View.ROBOT:
			_robot_actions()


func _move_camera(to: View, time := 0.9) -> void:
	var spot: Array = CAMERAS[to] if to != View.RIG else [lab_room.shot(ai.device)[0], lab_room.shot(ai.device)[1], 48.5]
	var goal := Transform3D(Basis(), spot[0]).looking_at(spot[1])
	var fov: float = spot[2]
	if _move:
		_move.kill()
	if time <= 0.0:
		camera.global_transform = goal
		_fov = fov
		_fit_camera()
		return
	_camera_from = camera.global_transform
	var fov_from := _fov
	_move = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_move.tween_method(func(t: float) -> void:
		camera.global_transform = _camera_from.interpolate_with(goal, t)
		_fov = lerpf(fov_from, fov, t)
		_fit_camera(), 0.0, 1.0, time)


## Geniş telefonda yükseklik, kareye yakın tablette genişlik sabit kalır; kenar kesilmez.
func _fit_camera() -> void:
	var size := get_viewport().get_visible_rect().size
	if size.x / size.y >= 16.0 / 9.0:
		camera.keep_aspect = Camera3D.KEEP_HEIGHT
		camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_fov) * 0.5) * 9.0 / 16.0))
	else:
		camera.keep_aspect = Camera3D.KEEP_WIDTH
		camera.fov = _fov


func _set_open(open: bool) -> void:
	card.spinning = not open
	card.set_open(open, func() -> void: _play($Sounds/Snap))
	create_tween().tween_property(shadow, "transparency", 0.25 if open else 0.0, 0.6)
	_play($Sounds/Drill if open else $Sounds/Tap)


# --- kart yapımı ------------------------------------------------------------

func open_orders() -> void:
	_play($Sounds/Bell)
	ui.show_orders(start_build, start_build.bind({}))


func start_build(chosen: Dictionary) -> void:
	order = chosen
	enter_build()
	ui.set_slip(order)
	builder.start()


func enter_build() -> void:
	view = View.BUILD
	ui.set_status("")
	ui.set_corner([])
	ui.set_actions([])
	_move_camera(View.BUILD)


func cancel_build() -> void:
	if not builder.cancel():
		return
	if normal.active:
		normal.cancel()
	if Game.ai():
		ai.cancel_own()
	order = {}
	_spraying = false
	go(View.BENCH)


func _on_step(step: Builder.Step) -> void:
	if step == Builder.Step.NONE:
		return
	ui.set_hint(Builder.HINTS[step], step)
	ui.hide_paint()
	ui.set_corner([["Vazgeç", cancel_build]])
	match step:
		Builder.Step.PAINT:
			view = View.FINISH
			_move_camera(View.FINISH)
			_play($Sounds/Shake)
			ui.show_paint(func(index: int, fans: bool) -> void:
				builder.choose_color(index, fans)
				_play($Sounds/Tap))
			ui.set_actions([["Boya tamam", builder.paint_done, true]])
		Builder.Step.NAME:
			ui.set_corner([])
			ui.set_actions([])
			ui.show_name(builder.choose_name)
		Builder.Step.TEST:
			if view != View.FINISH:
				view = View.FINISH
				_move_camera(View.FINISH)
			if not normal.active:
				ui.set_corner([])
			ui.set_actions([["Çalıştır", builder.test_card, true]])
		_:
			ui.set_actions([])
	if normal.active:
		normal.on_step(step)


func _on_finished() -> void:
	if normal.active:
		normal.on_tested()
		return
	_play($Sounds/Done)
	if Game.ai():
		ui.set_hint("%s çalışıyor!" % card.card_name, 8)
		ui.set_corner([])
		ui.set_actions([["Kartlarıma ekle", ai.keep_own, true]])
		return
	ui.set_hint("%s çalışıyor!" % card.card_name, 8)
	var items: Array = []
	if not order.is_empty():
		items.append(["%s için paketle" % order["name"], give_order, true])
	else:
		items.append(["Sat (+%d)" % Game.base_pay(), sell_card, true])
		items.append(["Masamda kalsın", keep_card])
	if _shown("corner"):
		items.append(["Robota tak", feed_robot])
	ui.set_actions(items)


func give_order() -> void:
	var done := order
	var result := Game.deliver(done, card.design())
	order = {}
	ui.set_actions([])
	ui.set_hint("")
	ui.set_slip({})
	send_away(func() -> void:
		_play($Sounds/Bell)
		ui.show_thanks(done, result, back_to_bench))


func sell_card() -> void:
	ui.set_actions([])
	Game.earn(Game.base_pay())
	send_away(func() -> void:
		_play($Sounds/Bell)
		back_to_bench())


func keep_card() -> void:
	Game.design = card.design()
	Game.save_game()
	back_to_bench()
	ui.toast("%s artık masanda" % card.card_name)


func feed_robot() -> void:
	var made := card.card_name
	ui.set_actions([])
	var learned := Game.feed_robot()
	order = {}
	send_away(func() -> void:
		card.load_design()
		_show_card()
		go(View.ROBOT)
		robot.cheer()
		_play($Sounds/Done)
		if learned:
			ui.toast("Cıvata yeni bir şey öğrendi: %s" % Game.ROBOT_TITLES[Game.robot_level()].to_lower())
		else:
			ui.toast("%s kasaya takıldı" % made))


func send_away(then: Callable) -> void:
	var home := card.position
	var tween := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(card, "position", home + Vector3(2.4, 1.5, 0.6), 0.6)
	tween.tween_property(shadow, "transparency", 1.0, 0.4)
	tween.chain().tween_callback(func() -> void:
		card.visible = false
		card.position = home
		then.call())


func _show_card() -> void:
	card.visible = true
	card.spinning = true
	shadow.transparency = 0.0


func back_to_bench() -> void:
	card.reset_parts()
	card.load_design()
	_show_card()
	go(View.BENCH)


# --- robot ------------------------------------------------------------------

func talk() -> void:
	var lines: Array = Game.ROBOT_LINES[Game.robot_level()]
	ui.say(lines.pick_random())
	robot.say_for(1.6 if Game.robot_level() > 0 else 0.0)
	_robot_actions()
	if Game.robot_level() == 0:
		ui.set_hint("Uyandırmak için bir kart yap ve robota tak")
	else:
		var level := Game.robot_level()
		var text := "Cıvata: %s" % Game.ROBOT_TITLES[level].to_lower()
		if level < Game.ROBOT_STEPS.size() - 1:
			text += ", yenisine %d puan kaldı" % (Game.ROBOT_STEPS[level + 1] - Game.robot_points)
		ui.set_hint(text, roundi(8.0 * level / (Game.ROBOT_STEPS.size() - 1)))


func _robot_actions() -> void:
	var items: Array = [["Odaya dön", go.bind(View.ROOM)]]
	if Game.robot_level() > 0:
		items.append(["Konuş", talk])
	if Game.robot_savings() > 0:
		items.append(["Kumbarasını al (+%d)" % Game.robot_savings(), collect_robot, true])
	ui.set_actions(items)


func collect_robot() -> void:
	var amount := Game.collect_robot()
	_play($Sounds/Bell)
	robot.cheer()
	ui.say("Senin için %d para biriktirdim." % amount)
	robot.say_for(1.6)
	_robot_actions()


# --- dükkân, mekân, ayarlar -------------------------------------------------

func open_shop() -> void:
	_play($Sounds/Tap)
	ui.show_shop(buy, use_item)


func buy(kind: String, index: int) -> void:
	if not Game.buy(kind, index):
		return
	_play($Sounds/Done)
	if kind == "room":
		ui.close_sheet()
		move_to(index)
		return
	if kind == "chip":
		card.set_chip(Game.chip)
	open_shop()
	_refresh_actions()


func use_item(kind: String, index: int) -> void:
	if kind == "room":
		ui.close_sheet()
		move_to(index)
		return
	var id: String = Game.DECOR[index]["id"]
	if Game.hidden.has(id):
		Game.hidden.erase(id)
	else:
		Game.hidden[id] = true
	Game.save_game()
	_refresh_decor()
	open_shop()
	_refresh_actions()


func move_to(index: int) -> void:
	Game.room = index
	Game.save_game()
	ui.fade(func() -> void:
		load_room()
		go(View.ROOM, 0.0)
		_play($Sounds/Bell))


func sound(id: String) -> void:
	_play($Sounds.get_node(id) as AudioStreamPlayer)


func load_room() -> void:
	var path := "res://models/%s.glb" % Game.ROOMS[Game.room]["file"]
	if _room.scene_file_path == path:
		return
	_room.queue_free()
	_room = (load(path) as PackedScene).instantiate()
	add_child(_room)


func _shown(id: String) -> bool:
	return Game.has_decor(id) and not Game.hidden.has(id)


func _refresh_decor() -> void:
	for id: String in _items:
		var key := "corner" if id.begins_with("robot") else id
		_items[id].visible = _shown(key)
		if _shadows.has(key):
			_shadows[key].visible = _shown(key)


## Işık zinciri: her ampulde küçük bir parıltı.
func _make_bulbs() -> void:
	var glow := ShaderMaterial.new()
	glow.shader = load("res://shaders/glow.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.52, 0.52)
	quad.material = glow
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = quad
	many.instance_count = 16
	for i in 16:
		var t := (i * 2 + 1) / 32.0
		many.set_instance_transform(i, Transform3D(Basis(), Vector3(-0.45 + t * 4.1, 2.805 - 0.16 * absf(sin(t * PI * 4.0)), -1.90)))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_items["lights"].add_child(node)


func _make_shadows() -> void:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(0.06, 0.03, 0.03, 0.62), Color(0.06, 0.03, 0.03, 0.42), Color(0.06, 0.03, 0.03, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var blob := GradientTexture2D.new()
	blob.gradient = fade
	blob.fill = GradientTexture2D.FILL_RADIAL
	blob.fill_from = Vector2(0.5, 0.5)
	blob.fill_to = Vector2(1.0, 0.5)
	var soft := StandardMaterial3D.new()
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.albedo_texture = blob
	for id: String in SHADOWS:
		var group := Node3D.new()
		for spot: Array in SHADOWS[id]:
			var plane := PlaneMesh.new()
			plane.size = Vector2(spot[3], spot[4])
			plane.material = soft
			var node := MeshInstance3D.new()
			node.mesh = plane
			node.position = Vector3(spot[0], spot[1], spot[2])
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(node)
		add_child(group)
		_shadows[id] = group


func open_settings() -> void:
	_play($Sounds/Tap)
	ui.show_settings(apply_sound, open_menu, func() -> void:
		Game.reset()
		Game.save_game()
		Game.changed.emit()
		card.load_design()
		if Game.ai():
			go(View.LAB)
			ai.greet()
		else:
			move_to(0))


# --- ses --------------------------------------------------------------------

func apply_sound() -> void:
	AudioServer.set_bus_mute(0, not Game.sound_on and not Game.music_on)
	for player: AudioStreamPlayer in $Sounds.get_children():
		if player != music:
			player.bus = &"Master" if Game.sound_on else &"Mute"
	music.stream_paused = not Game.music_on
	Game.save_settings()


func _next_track() -> void:
	_track = (_track + 1) % 2
	music.stream = load("res://sounds/music%d.ogg" % (_track + 1))
	music.play()
	music.stream_paused = not Game.music_on


func _pet(node: Node3D) -> void:
	if _purr:
		_purr.kill()
	_purr = create_tween()
	_purr.tween_property(purr_sound, "volume_db", 0.0, 0.4).from(-30.0)
	_purr.tween_interval(3.5)
	_purr.tween_property(purr_sound, "volume_db", -80.0, 2.0)
	var nudge := create_tween().set_trans(Tween.TRANS_SINE)
	nudge.tween_property(node, "rotation:z", 0.035 if node == cat else 0.004, 0.18)
	nudge.tween_property(node, "rotation:z", 0.0, 0.45)


func _play(player: AudioStreamPlayer) -> void:
	player.pitch_scale = randf_range(0.95, 1.05)
	player.play()
