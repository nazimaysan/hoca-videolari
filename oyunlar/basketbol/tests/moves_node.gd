extends Node
## Screenshots: menu, match HUD, crossover, dunk hang, layup; run with --mini_style for Mini.
var main: Node
var f := 0
var shots_taken := {}
var mini := false
var stage := 0
func _ready() -> void:
	mini = "--mini_style" in OS.get_cmdline_user_args()
func _snap(n: String) -> void:
	if shots_taken.has(n):
		return
	shots_taken[n] = true
	get_viewport().get_texture().get_image().save_png("user://shots/%s%s.png" % ["mini_" if mini else "", n])
func _physics_process(_d: float) -> void:
	f += 1
	var p: Player = main.player
	if f == 4:
		main.hud._sel_mode = "match"
		main.hud._sel_mini = mini
		main.hud._sel_diff = 0
		main.hud._refresh_menu()
	if f == 8:
		_snap("menu")
		main.hud._on_play()
	if f == 30:
		main.brain.set_physics_process(false)   # keep the CPU still for clean shots
		main.cam.mode = 2
		main.cpu.global_position = main.hoop.rim_center * Vector3(1, 0, 1) + Vector3(-4.0, 0, 1.2)
	if f == 40:
		_snap("match_start")
	# Drive straight at the rim with sprint.
	if f > 40 and stage == 0:
		var h: Vector3 = main.hoop.rim_center
		var dir := Vector3(h.x - p.global_position.x, 0, h.z - p.global_position.z).normalized()
		var cb: Basis = main.cam.global_transform.basis
		var fw := -cb.z; fw.y = 0; fw = fw.normalized()
		var rt := cb.x; rt.y = 0; rt = rt.normalized()
		main.hud.move = Vector2(dir.dot(rt), -dir.dot(fw))
		main.hud.sprint = true
		if f == 52:
			p.skill_tap()
		if p.state == Player.State.SKILL and p._skill_t > 0.14:
			_snap("crossover")
		if p.distance_to_hoop() < 2.4 and p.state == Player.State.MOVE and f > 70:
			p.shoot_pressed(true)
		if p.state == Player.State.HANG and p._jump_t > 0.1:
			_snap("dunk_hang")
			pass
		if shots_taken.has("dunk_hang") and p.state == Player.State.MOVE:
			stage = 1
			main.hud.move = Vector2.ZERO
			main.hud.sprint = false
	if stage == 1:
		stage = 2
		f = 1000
	if f == 1100:
		_snap("after")
		get_tree().quit()
	if f > 1600:
		get_tree().quit()
