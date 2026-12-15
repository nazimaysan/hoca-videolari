extends Node
## Screenshots of the dribble stance, each skill move mid-way and each celebration.
## Run with --mini_style for Mini.
var main: Node
var f := 0
var mini := false
var steps := [["idle", ""], ["crossover", "s"], ["behind_back", "s"], ["spin", "s"], ["stepback", "s"], ["euro", "s"],
	["flex", "c"], ["too_small", "c"], ["goggles", "c"], ["calm", "c"], ["dance", "c"]]
var i := -1
var t0 := 0
func _ready() -> void:
	mini = "--mini_style" in OS.get_cmdline_user_args()
func _physics_process(_d: float) -> void:
	f += 1
	var p: Player = main.player
	if f == 3:
		main.hud._menu.visible = false
		if mini:
			main.mini = true
			main._dress_players()
		main.cam.set_process(false)
		main._playing = false
		p.set_physics_process(true)
		p.allow_dunk = true
		p.give_ball()
	if f < 6:
		return
	if i < 0 or f - t0 > 70:
		i += 1
		if i >= steps.size():
			get_tree().quit()
			return
		t0 = f
		p.reset_state()
		p.give_ball()
		p.global_position = Vector3(0, 0, 0)
		p.rotation.y = 0
		p.velocity = Vector3.ZERO
		main.cam.global_position = Vector3(2.4, 1.5, 3.2) * (0.8 if mini else 1.0)
		main.cam.look_at(Vector3(0, 0.9 * p.body_scale, 0))
	var s: Array = steps[i]
	var k := f - t0
	if k == 20:
		if s[1] == "s":
			p._hand = 1.0
			p._start_skill(s[0])
		elif s[1] == "c":
			p.celebrate(s[0], 2.0)
	var snap_at := 20
	if s[1] == "s":
		snap_at = 20 + int(Player.SKILL_TIME[s[0]] * 60.0 * 0.45)
	elif s[1] == "c":
		snap_at = 20 + 40
	if k == snap_at:
		main.cam.look_at(p.global_position + Vector3(0, 0.9 * p.body_scale, 0))
	if k == snap_at + 1:
		get_viewport().get_texture().get_image().save_png("user://shots/%sdrb_%02d_%s.png" % ["mini_" if mini else "", i, s[0]])
