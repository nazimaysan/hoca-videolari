extends Node3D
## Court Kings - stage 1: shootaround on a full arena court.

const COURT_LEN := 28.0
const COURT_WID := 15.0
const THREE_R := 6.75
const SAVE_PATH := "user://save.cfg"

var hoops: Array[Hoop] = []
var hoop: Hoop
var ball: Ball
var player: Player
var cam: GameCamera
var hud: Hud

var points := 0
var makes := 0
var shots := 0
var streak := 0
var coins := 0
var _shot_from := Vector3.ZERO
var _shot_quality := ""
var _shot_scored := false
var _shot_time := 0.0
var _returning := false
var _playing := false

func _ready() -> void:
	randomize()
	_load()
	_build_environment()
	_build_court()
	_build_stands()
	for side in [1, -1]:
		var h := Hoop.new()
		h.position = Vector3(side * (COURT_LEN * 0.5 - 1.575), 0, 0)
		if side < 0:
			h.rotation.y = PI
		add_child(h)
		h.scored.connect(_on_scored)
		hoops.append(h)
	hoop = hoops[0]

	ball = Ball.new()
	add_child(ball)
	ball.bounced.connect(_on_ball_bounced)

	player = Player.new()
	add_child(player)
	player.position = Vector3(5.5, 0, 2.0)
	player.hoop = hoop
	player.ball = ball
	player.setup({
		"male": true, "dark_skin": true, "skin_tint": Color(0.68, 0.5, 0.4), "hair": "Hair_Buzzed", "beard": true,
		"jersey": Color(0.12, 0.31, 0.62), "shorts": Color(0.12, 0.31, 0.62),
		"shoes": Color(1.0, 0.48, 0.1), "socks": Color(0.96, 0.96, 0.96),
	})
	player.shot_released.connect(_on_shot_released)
	player.meter_changed.connect(_on_meter)

	cam = GameCamera.new()
	add_child(cam)
	cam.target = player
	cam.hoop = hoop
	cam.ball = ball

	hud = Hud.new()
	add_child(hud)
	hud.shoot_down.connect(func(): player.shoot_pressed(true))
	hud.shoot_up.connect(func(): player.shoot_released())
	hud.camera_pressed.connect(_on_camera)
	hud.mute_pressed.connect(_on_mute)
	hud.play_pressed.connect(_on_play)
	hud.set_coins(coins)
	hud.set_score(0, 0, 0)
	hud.set_camera(cam.mode_name())
	player.set_physics_process(false)
	if OS.get_cmdline_user_args().size() > 0:
		var t: Node = load("res://tests/%s_node.gd" % ("traj" if "--traj" in OS.get_cmdline_user_args() else ("shot" if "--shot" in OS.get_cmdline_user_args() else ("hair" if "--hair" in OS.get_cmdline_user_args() else "smoke")))).new()
		t.set("main", self)
		add_child(t)
	await get_tree().process_frame
	cam.snap()

func _on_play() -> void:
	_playing = true
	player.set_physics_process(true)
	Audio.start_crowd()

func _on_camera() -> void:
	Audio.play("click", -6.0)
	hud.set_camera(cam.next_mode())

func _on_mute() -> void:
	Audio.set_muted(not Audio.muted)
	hud.set_muted(Audio.muted)

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.keycode == KEY_C:
		_on_camera()

# --- world ------------------------------------------------------------------------

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.04, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.6, 0.72)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.9
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-62, 25, 0)
	sun.light_energy = 0.9
	sun.light_color = Color(1.0, 0.97, 0.92)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	add_child(sun)
	# Arena light rigs above each half.
	for x in [-8.0, 0.0, 8.0]:
		var l := OmniLight3D.new()
		l.position = Vector3(x, 11, 0)
		l.omni_range = 22.0
		l.light_energy = 0.9
		l.light_color = Color(1.0, 0.96, 0.88)
		add_child(l)

func _build_court() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(32, 19)
	mi.mesh = pm
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/court/floor.png")
	m.roughness = 0.45
	m.metallic_specular = 0.6
	mi.material_override = m
	add_child(mi)
	var floor_body := StaticBody3D.new()
	var fpm := PhysicsMaterial.new()
	fpm.bounce = 0.8
	fpm.friction = 0.8
	floor_body.physics_material_override = fpm
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(60, 1, 40)
	cs.shape = sh
	cs.position.y = -0.5
	floor_body.add_child(cs)
	add_child(floor_body)
	# Invisible walls around the arena floor so loose balls stay close.
	for w in [[Vector3(17, 3, 0), Vector3(0.5, 6, 22)], [Vector3(-17, 3, 0), Vector3(0.5, 6, 22)],
			[Vector3(0, 3, 10.5), Vector3(36, 6, 0.5)], [Vector3(0, 3, -10.5), Vector3(36, 6, 0.5)]]:
		var b := StaticBody3D.new()
		b.position = w[0]
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = w[1]
		c.shape = s
		b.add_child(c)
		add_child(b)

func _build_stands() -> void:
	var crowd := StandardMaterial3D.new()
	crowd.albedo_texture = load("res://assets/court/crowd.png")
	crowd.uv1_scale = Vector3(6, 1, 1)
	crowd.roughness = 0.9
	var seat := StandardMaterial3D.new()
	seat.albedo_color = Color(0.1, 0.13, 0.22)
	var make := func(pos: Vector3, size: Vector3, rot: float) -> void:
		for tier in 5:
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(size.x, 0.9, 1.2)
			mi.mesh = bm
			mi.material_override = seat
			var front := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(size.x, 0.9)
			front.mesh = q
			front.material_override = crowd
			var n := Node3D.new()
			n.position = pos
			n.rotation.y = rot
			add_child(n)
			mi.position = Vector3(0, 0.45 + tier * 0.9, tier * 1.2)
			front.position = Vector3(0, 0.45 + tier * 0.9 + 0.9, tier * 1.2 - 0.61)
			n.add_child(mi)
			n.add_child(front)
	make.call(Vector3(0, 0, 10.2), Vector3(34, 0, 0), 0.0)
	make.call(Vector3(0, 0, -10.2), Vector3(34, 0, 0), PI)
	make.call(Vector3(-16.8, 0, 0), Vector3(20, 0, 0), -PI / 2)
	make.call(Vector3(16.8, 0, 0), Vector3(20, 0, 0), PI / 2)
	# Floor LED boards along the sidelines.
	var led := StandardMaterial3D.new()
	led.albedo_color = Color(1.0, 0.48, 0.1)
	led.emission_enabled = true
	led.emission = Color(1.0, 0.45, 0.1)
	led.emission_energy_multiplier = 0.7
	for z in [-8.9, 8.9]:
		var bmi := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(26, 0.7, 0.1)
		bmi.mesh = bx
		bmi.material_override = led
		bmi.position = Vector3(0, 0.35, z)
		add_child(bmi)

# --- shooting ------------------------------------------------------------------------

func _on_meter(active: bool, value: float, lo: float, hi: float) -> void:
	var head := player.global_position + Vector3.UP * 1.6
	var sp := cam.unproject_position(head)
	hud.show_meter(active, value, lo, hi, sp)

func _make_chance(d: float, quality: String) -> float:
	match quality:
		"green": return 1.0
		"early", "late": return clampf(0.62 - (d - 2.0) * 0.05, 0.22, 0.6)
		_: return clampf(0.12 - d * 0.01, 0.02, 0.1)

func _on_shot_released(quality: String, _timing: float) -> void:
	shots += 1
	_shot_from = player.global_position
	_shot_quality = quality
	_shot_scored = false
	_shot_time = 0.0
	var d := player.distance_to_hoop()
	var will := randf() < _make_chance(d, quality)
	var rim := hoop.rim_center
	var from := ball.global_position
	var to_hoop := Vector3(rim.x - from.x, 0, rim.z - from.z).normalized()
	var side := to_hoop.cross(Vector3.UP)
	var target := rim + Vector3.UP * 0.02
	if not will:
		match quality:
			"early", "very_early":
				target -= to_hoop * randf_range(0.36, 0.5)   # front rim
			"late", "very_late":
				target += to_hoop * randf_range(0.44, 0.58)    # back rim / board
			_:
				target += side * (randf_range(0.34, 0.46) * (1.0 if randf() < 0.5 else -1.0)) + to_hoop * randf_range(-0.1, 0.15)
	var t := clampf(0.95 + d * 0.06, 1.0, 1.75)
	var g := Vector3(0, -ProjectSettings.get_setting("physics/3d/default_gravity", 9.8), 0)
	var vel := ((target - from) - 0.5 * g * t * t) / t
	ball.launch(vel, will, rim)
	match quality:
		"green":
			hud.feedback("GREEN!", Hud.GREEN)
			Audio.play("green", -2.0, 0.0)
			cam.add_trauma(0.25)
		"early": hud.feedback("SLIGHTLY EARLY", Color(1, 0.85, 0.4), false)
		"late": hud.feedback("SLIGHTLY LATE", Color(1, 0.85, 0.4), false)
		"very_early": hud.feedback("VERY EARLY", Color(1, 0.4, 0.35), false)
		"very_late": hud.feedback("VERY LATE", Color(1, 0.4, 0.35), false)
	_update_hud()

func _on_scored(b: Node) -> void:
	if b != ball or _shot_scored or not ball.in_shot:
		return
	_shot_scored = true
	var flat := Vector2(_shot_from.x - hoop.rim_center.x, _shot_from.z - hoop.rim_center.z)
	var is_three := flat.length() > THREE_R or absf(_shot_from.z) > 6.6
	var pts := 3 if is_three else 2
	points += pts
	makes += 1
	streak += 1
	var earned := (15 if is_three else 10) + (5 if _shot_quality == "green" else 0)
	if streak >= 3:
		earned += 5
	coins += earned
	_save()
	Audio.play("swish_%d" % (randi() % 2 + 1), 0.0)
	Audio.play("cheer" if is_three else "applause", -6.0, 0.0)
	Audio.play("coin", -4.0, 0.0)
	if _shot_quality == "green" and is_three:
		Audio.play("huss_huss", 0.0, 0.0)
	var msg := "+%d" % pts
	if streak == 3:
		msg = "HEATING UP!"
	elif streak >= 5:
		msg = "ON FIRE!"
	hud.feedback(msg + "   +%d" % earned if streak >= 3 else msg, Hud.ORANGE)
	cam.add_trauma(0.35 if is_three else 0.15)
	_update_hud()

func _on_ball_bounced(strength: float, on_rim: bool) -> void:
	var db := linear_to_db(clampf(strength / 8.0, 0.15, 1.0))
	if on_rim:
		Audio.play("rim_%d" % (randi() % 2 + 1), db - 2.0)
	else:
		Audio.play("bounce_%d" % (randi() % 3 + 1), db)

func _update_hud() -> void:
	hud.set_score(points, makes, shots)
	hud.set_coins(coins)

func _physics_process(delta: float) -> void:
	if not _playing:
		return
	player.cam_basis = cam.global_transform.basis
	player.input_move = hud.move
	player.input_sprint = hud.sprint
	if player.state == Player.State.GATHER:
		_on_meter(true, player.meter, player.green_lo, player.green_hi)
	if ball.in_shot and not _returning:
		_shot_time += delta
		var settled := ball.global_position.y < 0.5 and ball.linear_velocity.length() < 3.0
		if _shot_time > 4.0 or (_shot_time > 1.2 and settled):
			if not _shot_scored:
				streak = 0
				if _shot_quality != "green":
					Audio.play("miss", -10.0, 0.0)
			_return_ball()

func _return_ball() -> void:
	_returning = true
	ball.in_shot = false
	ball.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	ball.freeze = true
	var start := ball.global_position
	var tw := create_tween()
	tw.tween_method(func(t: float):
		var end := player.global_position + Vector3.UP * 1.1 + player.global_transform.basis.z * 0.4
		var p := start.lerp(end, t)
		p.y += sin(t * PI) * 1.5
		ball.global_position = p, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		player.give_ball()
		_returning = false)

# --- save -----------------------------------------------------------------------------

func _load() -> void:
	var cf := ConfigFile.new()
	if cf.load(SAVE_PATH) == OK:
		coins = cf.get_value("player", "coins", 0)

func _save() -> void:
	var cf := ConfigFile.new()
	cf.set_value("player", "coins", coins)
	cf.save(SAVE_PATH)
