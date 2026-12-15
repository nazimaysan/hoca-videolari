extends Node3D
## Court Kings: shootaround, 1v1 against the CPU, Normal and Mini styles.

const COURT_LEN := 28.0
const COURT_WID := 15.0
const THREE_R := 6.75

const USER_LOOK := {
	"male": true, "dark_skin": true, "skin_tint": Color(0.68, 0.5, 0.4), "hair": "Hair_Buzzed", "beard": true,
	"jersey": Color(0.12, 0.31, 0.62), "shorts": Color(0.12, 0.31, 0.62), "trim": Color.WHITE,
	"shoes": Color(1.0, 0.48, 0.1), "socks": Color(0.96, 0.96, 0.96), "number": "23",
	"mini_body": "medium", "mini_skin_tone": Color(0.45, 0.28, 0.18), "hair_color": Color(0.06, 0.045, 0.035),
}
const CPU_LOOKS := [
	{"male": true, "dark_skin": false, "skin_tint": Color(1.0, 0.95, 0.9), "hair": "Hair_SimpleParted",
		"hair_color": Color(0.35, 0.2, 0.1), "beard": false, "mini_body": "large", "mini_skin_tone": Color(0.98, 0.76, 0.62)},
	{"male": false, "dark_skin": true, "skin_tint": Color(0.75, 0.56, 0.45), "hair": "Hair_Buns",
		"hair_color": Color(0.05, 0.04, 0.03), "mini_body": "feminine", "mini_skin_tone": Color(0.6, 0.4, 0.28)},
	{"male": true, "dark_skin": false, "skin_tint": Color(0.92, 0.78, 0.62), "hair": "Hair_Long",
		"hair_color": Color(0.12, 0.08, 0.05), "beard": true, "mini_body": "small", "mini_skin_tone": Color(0.9, 0.68, 0.5)},
	{"male": false, "dark_skin": false, "skin_tint": Color(1.0, 0.92, 0.85), "hair": "Hair_Long",
		"hair_color": Color(0.75, 0.55, 0.25), "mini_body": "feminine", "mini_skin_tone": Color(0.98, 0.78, 0.65)},
]
const CPU_KIT := [
	[Color(0.78, 0.12, 0.15), Color.WHITE, Color.WHITE],
	[Color(0.1, 0.1, 0.12), Color(1.0, 0.48, 0.1), Color(0.95, 0.95, 0.95)],
	[Color(0.95, 0.95, 0.95), Color(0.78, 0.12, 0.15), Color(0.1, 0.1, 0.12)],
	[Color(0.2, 0.55, 0.3), Color(0.95, 0.8, 0.2), Color.WHITE],
]

var hoops: Array[Hoop] = []
var hoop: Hoop
var ball: Ball
var player: Player       # the user
var cpu: Player
var brain: RobotBrain
var director: MatchDirector
var cam: GameCamera
var hud: Hud
var arena: Arena

var mode := "shootaround"
var mini := false
var difficulty := 1
var points := 0
var makes := 0
var shots := 0
var streak := 0
var store := Store.new()
var coins: int:
	get: return store.coins
	set(v): store.coins = v
var _celebrate_pending := false
var _match_streak := 0
var _shooter: Player
var _shot_from := Vector3.ZERO
var _shot_quality := ""
var _shot_kind := "jumper"
var _shot_scored := false
var _shot_time := 0.0
var _returning := false
var _playing := false
var _built_style := ""

func _ready() -> void:
	randomize()
	store.load_save()
	_build_environment()
	_build_court()
	arena = Arena.new()
	add_child(arena)
	arena.build()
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

	player = _make_player()
	player.position = Vector3(5.5, 0, 2.0)
	cpu = _make_player()
	cpu.world_input = true
	cpu.has_ball = false
	cpu.position = Vector3(8.0, 0, -2.0)
	brain = RobotBrain.new()
	brain.me = cpu
	brain.foe = player
	brain.ball = ball
	add_child(brain)
	director = MatchDirector.new()
	director.main = self
	director.user = player
	director.cpu = cpu
	director.ball = ball
	director.hoop = hoop
	director.brain = brain
	brain.director = director
	add_child(director)
	director.finished.connect(_on_match_finished)
	for p in [player, cpu]:
		p.shot_released.connect(_on_shot_released.bind(p))
		p.finish_released.connect(_on_finish.bind(p))
		p.skill_used.connect(func(n: String): director.on_skill(p, n))
		p.steal_attempt.connect(func(): if mode == "match": director.on_steal_attempt(p))
		p.block_attempt.connect(func(): if mode == "match": director.on_block_attempt(p))
	player.meter_changed.connect(_on_meter)
	_dress_players()

	cam = GameCamera.new()
	add_child(cam)
	cam.target = player
	cam.hoop = hoop
	cam.ball = ball

	hud = Hud.new()
	add_child(hud)
	hud.shoot_down.connect(func():
		if not _playing:
			return
		if not player.has_ball and mode == "match":
			player.defend_pressed(_block_time())
		else:
			player.shoot_pressed(true))
	hud.shoot_up.connect(func(): player.shoot_released())
	hud.skill_tap.connect(func(): if _playing: player.skill_tap())
	hud.skill_hold.connect(func(): if _playing: player.skill_hold())
	hud.camera_pressed.connect(_on_camera)
	hud.mute_pressed.connect(_on_mute)
	hud.start_pressed.connect(_on_start)
	hud.menu_pressed.connect(_go_menu)
	hud.shop_pressed.connect(func(): hud.open_shop(store))
	hud.shop_changed.connect(on_shop_changed)
	hud.set_coins(coins)
	get_window().size_changed.connect(_fit_orientation)
	_fit_orientation()
	hud.set_score(0, 0, 0)
	hud.set_camera(cam.mode_name())
	player.set_physics_process(false)
	_set_cpu_active(false)
	if OS.get_cmdline_user_args().size() > 0:
		var names := ["traj", "shot", "hair", "arena", "drive", "mini", "match", "moves", "number", "pose", "skill", "dribble", "shop", "celeb", "reb", "block", "portrait"]
		var pick := "smoke"
		for n in names:
			if ("--" + n) in OS.get_cmdline_user_args():
				pick = n
		var t: Node = load("res://tests/%s_node.gd" % pick).new()
		t.set("main", self)
		add_child(t)
	await get_tree().process_frame
	cam.snap()

## Phones held upright: lay the HUD out on a 720x1280 canvas and keep the court's width in view.
func _fit_orientation() -> void:
	var w := get_window()
	var portrait := w.size.y > w.size.x
	w.content_scale_size = Vector2i(720, 1280) if portrait else Vector2i(1280, 720)
	if cam:
		cam.keep_aspect = Camera3D.KEEP_WIDTH if portrait else Camera3D.KEEP_HEIGHT
		cam.fov = 54.0 if portrait else 48.0
	if hud:
		hud.set_portrait(portrait)
	if hud and hud.shop:
		hud.shop.refresh()

func _make_player() -> Player:
	var p := Player.new()
	add_child(p)
	p.hoop = hoops[0]
	p.ball = ball
	return p

func _dress_players() -> void:
	var style := "mini" if mini else "normal"
	var cpu_look: Dictionary = CPU_LOOKS[randi() % CPU_LOOKS.size()].duplicate()
	var kit: Array = CPU_KIT[randi() % CPU_KIT.size()]
	var mine: Color = store.item("jersey").col
	for tries in 8:
		var c: Color = kit[0]
		if Vector3(c.r - mine.r, c.g - mine.g, c.b - mine.b).length() > 0.3:
			break
		kit = CPU_KIT[randi() % CPU_KIT.size()]
	cpu_look["jersey"] = kit[0]
	cpu_look["shorts"] = kit[0]
	cpu_look["trim"] = kit[1]
	cpu_look["shoes"] = kit[2]
	cpu_look["socks"] = Color(0.95, 0.95, 0.95)
	cpu_look["number"] = str([3, 7, 11, 30, 0][randi() % 5])
	if _built_style != style:
		player.setup(_user_look(), mini)
	cpu.setup(cpu_look, mini)
	_built_style = style

func _set_cpu_active(on: bool) -> void:
	cpu.visible = on
	cpu.set_physics_process(on)
	brain.set_physics_process(on)
	cpu.collision_layer = 2 if on else 0
	if not on:
		cpu.global_position = Vector3(0, 0, -30)

func _on_start(m: String, diff: int, is_mini: bool) -> void:
	mode = m
	difficulty = diff
	if is_mini != mini or m == "match":
		mini = is_mini
		_dress_players()
	_playing = true
	player.moves = store.moves()
	_celebrate_pending = false
	_match_streak = 0
	player.set_physics_process(true)
	player.reset_state()
	Audio.start_crowd()
	points = 0
	makes = 0
	shots = 0
	streak = 0
	_returning = false
	ball.in_shot = false
	if mode == "match":
		_set_cpu_active(true)
		hud.set_match_mode(true)
		director.start(difficulty)
	else:
		_set_cpu_active(false)
		director.phase = "off"
		hud.set_match_mode(false)
		player.global_position = Vector3(5.5, 0, 2.0)
		player.give_ball()
		_update_hud()
	cam.snap()

## On defence the action button blocks when the CPU is shooting or attacking the rim.
func _block_time() -> bool:
	return cpu.is_shooting() or (cpu.has_ball and cpu.distance_to_hoop() < 2.6)

func _go_menu() -> void:
	_playing = false
	director.phase = "off"
	player.set_physics_process(false)
	_set_cpu_active(false)
	player.reset_state()
	hud.open_menu()

func _on_match_finished(won: bool, u: int, c: int) -> void:
	var reward: int = [100, 175, 250][difficulty] if won else 25
	reward += u * 2
	coins += reward
	var key := "wins_%d" % difficulty
	if won:
		store.best[key] = store.best.get(key, 0) + 1
	_save()
	hud.set_coins(coins)
	Audio.play("buzzer", -2.0)
	Audio.play("cheer" if won else "applause", -2.0, 0.0)
	hype("game_over")
	if won:
		arena.cheer(1.0)
		var cel := store.celebration()
		player.celebrate("dance" if cel == "none" else cel, 3.0)
	hud.show_result(won, u, c, reward)

func _on_camera() -> void:
	Audio.play("click", -6.0)
	hud.set_camera(cam.next_mode())

func _on_mute() -> void:
	Audio.set_muted(not Audio.muted)
	hud.set_muted(Audio.muted)

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo:
		match k.keycode:
			KEY_C: _on_camera()
			KEY_Q: if _playing: player.skill_tap()
			KEY_E: if _playing: player.skill_hold()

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

# --- shooting ------------------------------------------------------------------------

func shot_scored() -> bool:
	return _shot_scored

func _on_meter(active: bool, value: float, lo: float, hi: float) -> void:
	var head := player.global_position + Vector3.UP * 1.6 * player.body_scale
	var sp := cam.unproject_position(head)
	hud.show_meter(active, value, lo, hi, sp)

func _make_chance(d: float, quality: String, contest: float) -> float:
	var c := 0.0
	match quality:
		"green": c = 1.0 - 0.3 * contest
		"early", "late": c = clampf(0.62 - (d - 2.0) * 0.05, 0.22, 0.6) * (1.0 - 0.5 * contest)
		_: c = clampf(0.12 - d * 0.01, 0.02, 0.1)
	return c

func _begin_shot(shooter: Player, quality: String, kind: String) -> void:
	_shooter = shooter
	_shot_from = shooter.global_position
	_shot_quality = quality
	_shot_kind = kind
	_shot_scored = false
	_shot_time = 0.0
	if shooter == player:
		shots += 1
	if mode == "match":
		director.on_shot(shooter)

func _on_shot_released(quality: String, _timing: float, shooter: Player) -> void:
	_begin_shot(shooter, quality, "jumper")
	var d := shooter.distance_to_hoop()
	var will := randf() < _make_chance(d, quality, shooter.contest)
	var rim := hoop.rim_center
	var from := ball.global_position
	var to_hoop := Vector3(rim.x - from.x, 0, rim.z - from.z).normalized()
	var side := to_hoop.cross(Vector3.UP)
	var target := rim + Vector3.UP * 0.02
	if not will:
		match quality:
			"early", "very_early":
				target -= to_hoop * randf_range(0.36, 0.5)
			"late", "very_late":
				target += to_hoop * randf_range(0.44, 0.58)
			_:
				target += side * (randf_range(0.34, 0.46) * (1.0 if randf() < 0.5 else -1.0)) + to_hoop * randf_range(-0.1, 0.15)
	var t := clampf(0.95 + d * 0.06, 1.0, 1.75)
	_launch(from, target, t, will)
	if shooter != player:
		return
	match quality:
		"green":
			hud.feedback("GREEN!", Hud.GREEN)
			Audio.play(store.green_sound(), -2.0 if store.green_sound() == "green" else 1.0, 0.0)
			cam.add_trauma(0.25)
		"early": hud.feedback("SLIGHTLY EARLY", Color(1, 0.85, 0.4), false)
		"late": hud.feedback("SLIGHTLY LATE", Color(1, 0.85, 0.4), false)
		"very_early": hud.feedback("VERY EARLY", Color(1, 0.4, 0.35), false)
		"very_late": hud.feedback("VERY LATE", Color(1, 0.4, 0.35), false)
	_update_hud()

func _launch(from: Vector3, target: Vector3, t: float, will: bool) -> void:
	var g := Vector3(0, -ProjectSettings.get_setting("physics/3d/default_gravity", 9.8), 0)
	var vel := ((target - from) - 0.5 * g * t * t) / t
	ball.launch(vel, will, hoop.rim_center)

func _on_finish(kind: String, shooter: Player) -> void:
	_begin_shot(shooter, kind, kind)
	var rim := hoop.rim_center
	if kind == "dunk":
		var will := randf() < 0.97 - 0.25 * shooter.contest
		ball.global_position = rim + Vector3.UP * 0.28
		ball.mark_above_rim()
		if will:
			ball.launch(Vector3(0, -4.5, 0), true, rim)
		else:
			ball.launch(-shooter.dir_to_hoop() * 2.5 + Vector3(0, 3.0, 0), false, rim)
		hoop_shake()
		Audio.play("rim_1", 0.0)
		cam.add_trauma(0.6)
		arena.cheer(1.0)
		if shooter == player:
			hud.feedback("DUNK!", Hud.ORANGE)
	else:
		var will := randf() < 0.9 - 0.45 * shooter.contest
		var from := ball.global_position
		var target := rim + Vector3.UP * 0.02
		if not will:
			var to_hoop := Vector3(rim.x - from.x, 0, rim.z - from.z).normalized()
			target += to_hoop.cross(Vector3.UP) * 0.38 * (1.0 if randf() < 0.5 else -1.0)
		_launch(from, target, 0.55, will)
		if shooter == player:
			hud.feedback("LAYUP", Color.WHITE, false)

func hoop_shake() -> void:
	var tw := create_tween()
	var base := hoop.rotation.z
	for i in 4:
		tw.tween_property(hoop, "rotation:z", base + (0.04 if i % 2 == 0 else -0.04) * (1.0 - i * 0.2), 0.05)
	tw.tween_property(hoop, "rotation:z", base, 0.06)

func _on_scored(b: Node) -> void:
	if b != ball or _shot_scored or not ball.in_shot:
		return
	_shot_scored = true
	var flat := Vector2(_shot_from.x - hoop.rim_center.x, _shot_from.z - hoop.rim_center.z)
	var is_three := _shot_kind == "jumper" and (flat.length() > THREE_R or absf(_shot_from.z) > 6.6)
	var pts := 3 if is_three else 2
	Audio.play("swish_%d" % (randi() % 2 + 1), 0.0)
	if mode == "match":
		director.on_scored(pts)
		var mine := _shooter == player
		if mine:
			_match_streak += 1
			hud.feedback("+%d" % pts if _shot_kind != "dunk" else "DUNK!  +2", Hud.ORANGE)
			_score_calls(is_three, _match_streak)
			Audio.play("cheer" if is_three or _shot_kind == "dunk" else "applause", -6.0, 0.0)
			arena.cheer(1.0 if is_three else 0.6)
		else:
			_match_streak = 0
			hud.feedback("CPU +%d" % pts, Color(1, 0.4, 0.35), false)
			Audio.play("applause", -14.0, 0.0)
		cam.add_trauma(0.25 if mine else 0.05)
		return
	points += pts
	makes += 1
	streak += 1
	var earned := (15 if is_three else 10) + (5 if _shot_quality == "green" else 0)
	if _shot_kind == "dunk":
		earned += 5
	if streak >= 3:
		earned += 5
	coins += earned
	_save()
	Audio.play("cheer" if is_three or _shot_kind == "dunk" else "applause", -6.0, 0.0)
	Audio.play("coin", -4.0, 0.0)
	_score_calls(is_three, streak)
	var msg := "+%d" % pts
	if streak == 3:
		msg = "HEATING UP!"
	elif streak >= 5:
		msg = "ON FIRE!"
	if _shot_kind != "dunk":
		hud.feedback(msg + "   +%d" % earned if streak >= 3 else msg, Hud.ORANGE)
	cam.add_trauma(0.35 if is_three else 0.15)
	arena.cheer(1.0 if (is_three or streak >= 3 or _shot_kind == "dunk") else 0.5)
	_update_hud()

## Announcer calls and the celebration after one of the user's buckets.
func _score_calls(is_three: bool, run: int) -> void:
	if _shot_kind == "dunk":
		hype("posterized")
	elif _shot_kind == "layup" and _shooter.contest > 0.35:
		hype("and_one")
	elif run == 3:
		hype("cooking")
	elif run == 5 or run == 8:
		hype("too_easy")
	if (is_three or _shot_kind == "dunk") and store.celebration() != "none":
		_celebrate_pending = true

func _on_ball_bounced(strength: float, on_rim: bool) -> void:
	var db := linear_to_db(clampf(strength / 8.0, 0.15, 1.0))
	if on_rim:
		Audio.play("rim_%d" % (randi() % 2 + 1), db - 2.0)
	else:
		Audio.play("bounce_%d" % (randi() % 3 + 1), db)

func _update_hud() -> void:
	hud.set_score(points, makes, shots)
	if arena:
		arena.set_score(points, makes, shots)
	hud.set_coins(coins)

func _physics_process(delta: float) -> void:
	if not _playing:
		return
	player.cam_basis = cam.global_transform.basis
	player.input_move = hud.move
	player.input_sprint = hud.sprint
	if _celebrate_pending and mode == "match" and director.phase != "pause":
		_celebrate_pending = false
	if _celebrate_pending and player.state == Player.State.MOVE and player.is_on_floor():
		_celebrate_pending = false
		player.celebrate(store.celebration(), 1.4)
	if player.state == Player.State.GATHER:
		_on_meter(true, player.meter, player.green_lo, player.green_hi)
	if mode == "match":
		var label := "SHOOT"
		if not player.has_ball:
			label = "BLOCK" if _block_time() else "STEAL"
		hud.set_action(label, player.has_ball)
		arena.set_match(director.score[0], director.score[1])
		return
	hud.set_action("SHOOT", true)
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
		var end := player.global_position + Vector3.UP * 1.1 * player.body_scale + player.global_transform.basis.z * 0.4
		var p := start.lerp(end, t)
		p.y += sin(t * PI) * 1.5
		ball.global_position = p, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func():
		if mode == "shootaround" and _playing:
			player.give_ball()
		_returning = false)

# --- save -----------------------------------------------------------------------------

func _save() -> void:
	store.save()

## Announcer shout, if the Hype Man is equipped.
func hype(name_: String) -> void:
	if store.hype_on():
		Audio.play("v_" + name_, 1.0, 0.0)

func _user_look() -> Dictionary:
	var look := USER_LOOK.duplicate()
	var js := store.item("jersey")
	look["jersey"] = js.col
	look["shorts"] = js.col
	look["trim"] = js.trim
	look["shoes"] = store.item("shoes").col
	return look

## Called by the shop after something was bought or equipped.
func on_shop_changed() -> void:
	hud.set_coins(store.coins)
	_built_style = ""
	_dress_players()
