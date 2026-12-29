extends Node3D
## Görünüm denemesi: atölye, tezgâh ve parçalarına ayrılabilen GPU.

enum View { ROOM, BENCH, OPEN }

## Kamera: konum, hedef, yatay görüş açısı (derece). Işık bu açılara göre işlendi.
const CAMERAS: Array[Array] = [
	[Vector3(3.3, 4.9, 6.6), Vector3(-0.1, 1.12, -0.45), 46.4],
	[Vector3(0.75, 2.95, 1.75), Vector3(0.13, 1.10, -0.60), 48.5],
	[Vector3(1.40, 4.60, 2.70), Vector3(0.16, 1.60, -0.66), 48.5],
]
## Açılınca: yükselme, takılma sırası (0 = ilk takılan), geriye kayma.
const LIFT := {"chip": [0.20, 0, 0.0], "memory": [0.09, 1, 0.0], "cooler": [0.46, 2, 0.34], "shroud": [0.78, 3, 0.46], "fan": [0.99, 4, 0.46]}

@onready var camera: Camera3D = $Camera
@onready var gpu: Node3D = $Gpu
@onready var cat: Node3D = $Bench/cat_001
@onready var shadow: MeshInstance3D = $GpuShadow
@onready var button_view: Button = %ViewButton
@onready var button_open: Button = %OpenButton
@onready var fan_sound: AudioStreamPlayer = $Sounds/Fan
@onready var purr_sound: AudioStreamPlayer = $Sounds/Purr

var view := View.ROOM
var fans_on := true
var _fan_speed := 0.0
var _home: Dictionary[Node3D, Vector3] = {}
var _fans: Array[Node3D] = []
var _camera_from := Transform3D()
var _fov := 46.4
var _move: Tween
var _parts: Tween


func _ready() -> void:
	_prepare_gpu()
	button_view.pressed.connect(_on_view_pressed)
	button_open.pressed.connect(_on_open_pressed)
	get_viewport().size_changed.connect(_fit_camera)
	_go(View.ROOM, 0.0)
	for player: AudioStreamPlayer in [$Sounds/Rain, fan_sound, purr_sound]:
		(player.stream as AudioStreamOggVorbis).loop = true
		player.play()
	purr_sound.volume_db = -60.0
	if "--shots" in OS.get_cmdline_user_args():
		_take_shots()


func _process(delta: float) -> void:
	_fan_speed = move_toward(_fan_speed, 9.0 if fans_on else 0.0, delta * 6.0)
	for fan in _fans:
		fan.rotate_object_local(Vector3.UP, _fan_speed * delta)
	fan_sound.volume_db = linear_to_db(maxf(_fan_speed / 9.0, 0.001)) - (16.0 if view == View.ROOM else 8.0)
	var breath := sin(Time.get_ticks_msec() * 0.0014)
	cat.scale = Vector3(1.0 + breath * 0.006, 1.0 + breath * 0.022, 1.0 + breath * 0.006)


func _unhandled_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap == null or not tap.pressed or tap.button_index != MOUSE_BUTTON_LEFT:
		return
	var at := camera.unproject_position(cat.global_position + Vector3.UP * 0.12)
	var reach := get_viewport().get_visible_rect().size.y * 0.11
	if at.distance_to(tap.position) < reach:
		_pet_cat()
	elif view == View.ROOM:
		_play($Sounds/Tap)
		_go(View.BENCH)


func _prepare_gpu() -> void:
	for child: Node in gpu.find_children("*", "MeshInstance3D", true, false):
		var part := child as MeshInstance3D
		_home[part] = part.position
		if String(part.name).begins_with("fan"):
			_fans.append(part)


func _lift_of(part: Node3D) -> Array:
	for key: String in LIFT:
		if String(part.name).begins_with(key) or (key == "memory" and String(part.name).begins_with("mem")):
			return LIFT[key]
	return [0.0, 0, 0.0]


func _on_view_pressed() -> void:
	_play($Sounds/Tap)
	_go(View.BENCH if view == View.ROOM else View.ROOM)


func _on_open_pressed() -> void:
	_play($Sounds/Tap)
	_go(View.BENCH if view == View.OPEN else View.OPEN)


func _go(next: View, time := 1.1) -> void:
	var was_open := view == View.OPEN
	view = next
	fans_on = view != View.OPEN
	button_view.text = "Masaya otur" if view == View.ROOM else "Odaya dön"
	button_open.text = "Yerine tak" if view == View.OPEN else "Parçalarına ayır"
	button_open.visible = view != View.ROOM
	if was_open != (view == View.OPEN):
		_set_open(view == View.OPEN)
	var goal := Transform3D(Basis(), CAMERAS[view][0]).looking_at(CAMERAS[view][1])
	var fov: float = CAMERAS[view][2]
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
	if _parts:
		_parts.kill()
	_parts = create_tween().set_parallel(true)
	for part: Node3D in _home:
		var lift := _lift_of(part)
		var order: int = lift[1]
		var goal := _home[part] + (Vector3(0.0, lift[0], -float(lift[2])) if open else Vector3.ZERO)
		if open:
			_parts.tween_property(part, "position", goal, 0.65).set_delay((4 - order) * 0.11) \
				.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		else:
			_parts.tween_property(part, "position", goal, 0.38).set_delay(order * 0.24) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_parts.tween_property(shadow, "transparency", 0.25 if open else 0.0, 0.6)
	if open:
		_play($Sounds/Drill)
		return
	for i in 5:
		_parts.tween_callback(_play.bind($Sounds/Snap)).set_delay(i * 0.24 + 0.33)
	_parts.tween_callback(_play.bind($Sounds/Done)).set_delay(1.7)


func _pet_cat() -> void:
	var tween := create_tween()
	tween.tween_property(purr_sound, "volume_db", 0.0, 0.5)
	tween.tween_interval(3.5)
	tween.tween_property(purr_sound, "volume_db", -60.0, 2.0)
	var nudge := create_tween().set_trans(Tween.TRANS_SINE)
	nudge.tween_property(cat, "rotation:z", 0.035, 0.18)
	nudge.tween_property(cat, "rotation:z", 0.0, 0.45)


func _play(player: AudioStreamPlayer) -> void:
	player.pitch_scale = randf_range(0.95, 1.05)
	player.play()


## Geliştirme aracı: "godot --path . -- --shots" her görünümün resmini build/ içine yazar.
func _take_shots() -> void:
	DirAccess.make_dir_recursive_absolute("res://build")
	for shot in 3:
		_go(shot as View, 0.0)
		if _parts:
			_parts.custom_step(5.0)
		for i in 4:
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/shot_%d.png" % shot)
	get_tree().quit()
