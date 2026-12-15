extends Node
## Saves screenshots of each camera mode (run with a real renderer, not --headless).
var main: Node
var frame := 0
const OUT := "user://shots/"
func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(OUT)
func _snap(n: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(OUT + n + ".png")
	print("saved ", ProjectSettings.globalize_path(OUT + n + ".png"))
func _process(_d: float) -> void:
	frame += 1
	if frame == 20: _snap("00_menu")
	if frame == 25: main.hud._on_play()
	if frame == 30: main.player.global_position = Vector3(6.0, 0, 3.0)
	if frame == 60: main.hud.move = Vector2(0.3, -0.6)
	if frame == 110:
		main.hud.move = Vector2.ZERO
		_snap("01_broadcast_dribble")
	if frame == 120: main.player.shoot_pressed(true)
	if frame == 150: _snap("02_shot_meter")
	if frame == 160: main.player.shoot_released()
	if frame == 178: _snap("03_release")
	if frame == 230: _snap("04_ball_flight")
	if frame == 300:
		main._on_camera()
	if frame == 360: _snap("05_cam_2k")
	if frame == 362: main._on_camera()
	if frame == 420: _snap("06_cam_close")
	if frame == 422: main._on_camera()
	if frame == 480: _snap("07_cam_top")
	if frame == 482: main._on_camera()
	if frame == 486: main.cam.global_position = main.player.global_position + Vector3(0, 1.4, 2.6); main.cam.set_process(false); main.cam.look_at(main.player.global_position + Vector3.UP * 1.1)
	if frame == 500: _snap("08_player_closeup")
	if frame == 510: get_tree().quit()
