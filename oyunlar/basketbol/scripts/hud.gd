class_name Hud
extends CanvasLayer
## Touch HUD: floating joystick, SHOOT / SPRINT buttons, shot meter, score, coins, camera mode.

signal shoot_down
signal shoot_up
signal skill_tap
signal skill_hold
signal camera_pressed
signal start_pressed(mode: String, difficulty: int, mini: bool)
signal menu_pressed
signal mute_pressed
signal shop_pressed
signal shop_changed

const ORANGE := Color(1.0, 0.48, 0.1)
const BLUE := Color(0.12, 0.31, 0.62)
const NAVY := Color(0.08, 0.13, 0.24)
const GREEN := Color(0.24, 0.86, 0.43)
const PURPLE := Color(0.5, 0.28, 0.78)
const RED := Color(0.85, 0.22, 0.22)

var move := Vector2.ZERO
var sprint := false

var font_display: Font
var font_body: Font
var _root: Control
var _score_lbl: Label
var _streak_lbl: Label
var _coin_lbl: Label
var _cam_btn: Button
var _mute_btn: Button
var _feedback: Label
var _hint: Label
var _meter: MeterBar
var _pad: PadOverlay
var _menu: Control

var _joy_touch := -1
var _joy_center := Vector2.ZERO
var _shoot_touch := -1
var _sprint_touch := -1
var _skill_touch := -1
var _skill_t := 0.0
var _skill_fired := false
var action_label := "SHOOT"
var action_offense := true
var match_mode := false
var _score_box: Control
var _match_box: Control
var _match_lbl: Label
var _clock_lbl: Label
var _shot_lbl: Label
var _result: Control
var _sel_mode := "shootaround"
var _sel_diff := 1
var _sel_mini := false
var _mode_btns := {}
var _diff_btns: Array[Button] = []
var _style_btns: Array[Button] = []
var _diff_row: Control
var shop: ShopUI
var _right: Control

func _ready() -> void:
	font_display = load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")
	font_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_pad = PadOverlay.new()
	_pad.hud = self
	_pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_pad)
	_build_top_bar()
	_meter = MeterBar.new()
	_meter.visible = false
	_meter.size = Vector2(26, 150)
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_meter)
	_feedback = _label("", 96, Color.WHITE, font_display)
	_feedback.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.position = Vector2(-400, 110)
	_feedback.size = Vector2(800, 120)
	_feedback.pivot_offset = Vector2(400, 60)
	_feedback.add_theme_constant_override("outline_size", 14)
	_feedback.add_theme_color_override("font_outline_color", NAVY)
	_feedback.modulate.a = 0.0
	_root.add_child(_feedback)
	_hint = _label("HOLD SHOOT  •  RELEASE IN THE GREEN", 26, Color(1, 1, 1, 0.85), font_body)
	_hint.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.position = Vector2(-300, -60)
	_hint.size = Vector2(600, 40)
	_root.add_child(_hint)
	_hint.visible = false
	_build_menu()

func _label(t: String, size: int, col: Color, f: Font) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _pill(col: Color, radius := 18) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb

func _button(t: String, col: Color) -> Button:
	var b := Button.new()
	b.text = t
	b.add_theme_font_override("font", font_display)
	b.add_theme_font_size_override("font_size", 30)
	b.add_theme_color_override("font_color", Color.WHITE)
	for st in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(st, _pill(col, 22))
	b.add_theme_stylebox_override("pressed", _pill(col.darkened(0.25), 22))
	b.custom_minimum_size = Vector2(0, 52)
	return b

func _build_top_bar() -> void:
	var score_box := PanelContainer.new()
	score_box.add_theme_stylebox_override("panel", _pill(Color(0.04, 0.07, 0.13, 0.82), 14))
	score_box.position = Vector2(24, 20)
	_root.add_child(score_box)
	_score_box = score_box
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", -6)
	score_box.add_child(v)
	_score_lbl = _label("PTS 0", 46, Color.WHITE, font_display)
	v.add_child(_score_lbl)
	_streak_lbl = _label("MAKES 0/0", 22, Color(0.75, 0.8, 0.92), font_body)
	v.add_child(_streak_lbl)

	var right := HBoxContainer.new()
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.position = Vector2(-560, 20)
	right.size = Vector2(536, 52)
	_right = right
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_theme_constant_override("separation", 12)
	_root.add_child(right)
	_mute_btn = _button("SOUND ON", Color(0.2, 0.24, 0.33))
	_mute_btn.add_theme_font_size_override("font_size", 22)
	_mute_btn.pressed.connect(func(): mute_pressed.emit())
	right.add_child(_mute_btn)
	_cam_btn = _button("CAM: BROADCAST", BLUE)
	_cam_btn.add_theme_font_size_override("font_size", 24)
	_cam_btn.pressed.connect(func(): camera_pressed.emit())
	right.add_child(_cam_btn)
	var coin_box := PanelContainer.new()
	coin_box.add_theme_stylebox_override("panel", _pill(BLUE, 26))
	right.add_child(coin_box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	coin_box.add_child(h)
	var coin := CoinIcon.new()
	coin.custom_minimum_size = Vector2(30, 30)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(coin)
	_coin_lbl = _label("0", 32, Color(1.0, 0.85, 0.3), font_display)
	h.add_child(_coin_lbl)
	# Back to menu.
	var mb := _button("MENU", Color(0.2, 0.24, 0.33))
	mb.add_theme_font_size_override("font_size", 22)
	mb.position = Vector2(24, 124)
	mb.pressed.connect(func():
		Audio.play("click", -6.0)
		menu_pressed.emit())
	_root.add_child(mb)
	# Match scoreboard (top centre).
	_match_box = PanelContainer.new()
	_match_box.add_theme_stylebox_override("panel", _pill(Color(0.04, 0.07, 0.13, 0.88), 14))
	_match_box.position = Vector2(24, 16)
	_match_box.size = Vector2(380, 90)
	_match_box.visible = false
	_root.add_child(_match_box)
	var mv := VBoxContainer.new()
	mv.add_theme_constant_override("separation", -8)
	_match_box.add_child(mv)
	_match_lbl = _label("YOU 0  -  0 CPU", 44, Color.WHITE, font_display)
	_match_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mv.add_child(_match_lbl)
	var ch := HBoxContainer.new()
	ch.alignment = BoxContainer.ALIGNMENT_CENTER
	ch.add_theme_constant_override("separation", 28)
	mv.add_child(ch)
	_clock_lbl = _label("3:00", 28, Color(0.8, 0.85, 0.95), font_display)
	ch.add_child(_clock_lbl)
	_shot_lbl = _label("24", 28, ORANGE, font_display)
	ch.add_child(_shot_lbl)

func _build_menu() -> void:
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0.03, 0.05, 0.1, 0.78)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_menu)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-360, -330)
	box.size = Vector2(720, 660)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	_menu.add_child(box)
	var t1 := _label("COURT", 130, ORANGE, font_display)
	var t2 := _label("KINGS", 84, Color.WHITE, font_display)
	for t in [t1, t2]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_constant_override("outline_size", 12)
		t.add_theme_color_override("font_outline_color", NAVY)
		box.add_child(t)
	box.add_child(_row_label("GAME MODE"))
	var modes := HBoxContainer.new()
	modes.alignment = BoxContainer.ALIGNMENT_CENTER
	modes.add_theme_constant_override("separation", 14)
	box.add_child(modes)
	for m in [["shootaround", "SHOOTAROUND"], ["match", "1v1 VS CPU"]]:
		var b := _button(m[1], BLUE)
		b.custom_minimum_size = Vector2(250, 60)
		b.pressed.connect(func():
			_sel_mode = m[0]
			Audio.play("click", -6.0)
			_refresh_menu())
		modes.add_child(b)
		_mode_btns[m[0]] = b
	_diff_row = VBoxContainer.new()
	_diff_row.add_theme_constant_override("separation", 6)
	box.add_child(_diff_row)
	_diff_row.add_child(_row_label("CPU LEVEL"))
	var diffs := HBoxContainer.new()
	diffs.alignment = BoxContainer.ALIGNMENT_CENTER
	diffs.add_theme_constant_override("separation", 12)
	_diff_row.add_child(diffs)
	for i in 3:
		var b := _button(["EASY", "MEDIUM", "HARD"][i], BLUE)
		b.custom_minimum_size = Vector2(160, 54)
		b.pressed.connect(func():
			_sel_diff = i
			Audio.play("click", -6.0)
			_refresh_menu())
		diffs.add_child(b)
		_diff_btns.append(b)
	box.add_child(_row_label("STYLE"))
	var styles := HBoxContainer.new()
	styles.alignment = BoxContainer.ALIGNMENT_CENTER
	styles.add_theme_constant_override("separation", 12)
	box.add_child(styles)
	for i in 2:
		var b := _button(["NORMAL", "MINI"][i], BLUE)
		b.custom_minimum_size = Vector2(200, 54)
		b.pressed.connect(func():
			_sel_mini = i == 1
			Audio.play("click", -6.0)
			_refresh_menu())
		styles.add_child(b)
		_style_btns.append(b)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 8)
	box.add_child(spacer)
	var play := _button("PLAY", ORANGE)
	play.add_theme_font_size_override("font_size", 48)
	play.custom_minimum_size = Vector2(300, 84)
	play.pressed.connect(_on_play)
	var bottom := HBoxContainer.new()
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 18)
	box.add_child(bottom)
	var shop_btn := _button("SHOP", Hud.PURPLE)
	shop_btn.add_theme_font_size_override("font_size", 40)
	shop_btn.custom_minimum_size = Vector2(200, 84)
	shop_btn.pressed.connect(func():
		Audio.play("click", -6.0)
		shop_pressed.emit())
	bottom.add_child(shop_btn)
	bottom.add_child(play)
	_refresh_menu()
	_build_result()

func _row_label(t: String) -> Label:
	var l := _label(t, 22, Color(0.7, 0.76, 0.88), font_body)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _style_sel(b: Button, on: bool) -> void:
	var col := ORANGE if on else Color(0.16, 0.2, 0.3)
	for st in ["normal", "hover", "focus"]:
		b.add_theme_stylebox_override(st, _pill(col, 22))

func _refresh_menu() -> void:
	for k in _mode_btns:
		_style_sel(_mode_btns[k], k == _sel_mode)
	for i in _diff_btns.size():
		_style_sel(_diff_btns[i], i == _sel_diff)
	for i in _style_btns.size():
		_style_sel(_style_btns[i], (i == 1) == _sel_mini)
	_diff_row.modulate.a = 1.0 if _sel_mode == "match" else 0.35

func _build_result() -> void:
	_result = ColorRect.new()
	(_result as ColorRect).color = Color(0.03, 0.05, 0.1, 0.8)
	_result.set_anchors_preset(Control.PRESET_FULL_RECT)
	_result.visible = false
	_root.add_child(_result)

func show_result(won: bool, you: int, cpu: int, reward: int) -> void:
	for c in _result.get_children():
		c.queue_free()
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-320, -230)
	box.size = Vector2(640, 460)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	_result.add_child(box)
	var head := _label("YOU WIN!" if won else "CPU WINS", 120, ORANGE if won else Color(0.9, 0.9, 0.95), font_display)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_theme_constant_override("outline_size", 12)
	head.add_theme_color_override("font_outline_color", NAVY)
	box.add_child(head)
	var sc := _label("%d  -  %d" % [you, cpu], 72, Color.WHITE, font_display)
	sc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sc)
	var rw := HBoxContainer.new()
	rw.alignment = BoxContainer.ALIGNMENT_CENTER
	rw.add_theme_constant_override("separation", 12)
	box.add_child(rw)
	var coin := CoinIcon.new()
	coin.custom_minimum_size = Vector2(44, 44)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rw.add_child(coin)
	rw.add_child(_label("+%d" % reward, 56, Color(1.0, 0.85, 0.3), font_display))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	box.add_child(row)
	var again := _button("PLAY AGAIN", ORANGE)
	again.custom_minimum_size = Vector2(240, 70)
	again.pressed.connect(func():
		_result.visible = false
		Audio.play("whistle", -4.0)
		start_pressed.emit(_sel_mode, _sel_diff, _sel_mini))
	row.add_child(again)
	var menu := _button("MENU", BLUE)
	menu.custom_minimum_size = Vector2(200, 70)
	menu.pressed.connect(func():
		_result.visible = false
		menu_pressed.emit())
	row.add_child(menu)
	_result.visible = true
	_result.modulate.a = 0.0
	create_tween().tween_property(_result, "modulate:a", 1.0, 0.35)

func _on_play() -> void:
	Audio.play("whistle", -4.0)
	var tw := create_tween()
	tw.tween_property(_menu, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): _menu.visible = false)
	_hint.text = "HOLD SHOOT  •  RELEASE IN THE GREEN" if _sel_mode == "shootaround" else "FIRST TO 11  •  TAP SKILL = CROSSOVER  •  MORE MOVES IN THE SHOP"
	_hint.visible = true
	get_tree().create_timer(6.0).timeout.connect(func(): _hint.visible = false)
	start_pressed.emit(_sel_mode, _sel_diff, _sel_mini)

func open_menu() -> void:
	_menu.visible = true
	_menu.modulate.a = 1.0
	_result.visible = false
	_meter.visible = false
	set_match_mode(false)

func set_match_mode(on: bool) -> void:
	match_mode = on
	_match_box.visible = on
	_score_box.visible = not on

func set_match(you: int, cpu: int, clock: float, shot: float) -> void:
	_match_lbl.text = "YOU %d  -  %d CPU" % [you, cpu]
	var c := int(ceil(clock))
	_clock_lbl.text = "%d:%02d" % [c / 60, c % 60]
	_shot_lbl.text = str(int(ceil(shot)))

func set_action(label: String, offense: bool) -> void:
	if label != action_label or offense != action_offense:
		action_label = label
		action_offense = offense
		_pad.queue_redraw()

func menu_open() -> bool:
	return _menu.visible or _result.visible or (shop != null and shop.visible)

## Upright phone: drop the top-right buttons below the scoreboard.
func set_portrait(on: bool) -> void:
	_right.position.y = 130 if on else 20

func open_shop(s: Store) -> void:
	if shop == null:
		shop = ShopUI.new()
		_root.add_child(shop)
		shop.build(self, s)
		shop.changed.connect(func(): shop_changed.emit())
		shop.closed.connect(func(): set_coins(s.coins))
	shop.open()

# --- state from the game -------------------------------------------------------

func set_score(pts: int, makes: int, shots: int) -> void:
	_score_lbl.text = "PTS %d" % pts
	_streak_lbl.text = "MAKES %d/%d" % [makes, shots]

func set_coins(c: int) -> void:
	_coin_lbl.text = _thousands(c)

func set_camera(n: String) -> void:
	_cam_btn.text = "CAM: " + n

func set_muted(m: bool) -> void:
	_mute_btn.text = "SOUND OFF" if m else "SOUND ON"

func _thousands(n: int) -> String:
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return s + out

func show_meter(active: bool, value: float, lo: float, hi: float, screen_pos: Vector2) -> void:
	if not active and not _meter.visible:
		return
	_meter.visible = active or _meter.flash > 0.0
	_meter.value = value
	_meter.lo = lo
	_meter.hi = hi
	_meter.position = screen_pos + Vector2(70, -_meter.size.y * 0.5)
	if not active:
		_meter.flash = 0.6
	_meter.queue_redraw()
	if active and _hint.visible:
		_hint.visible = false

func feedback(text: String, col: Color, big := true) -> void:
	_feedback.text = text
	_feedback.add_theme_color_override("font_color", col)
	_feedback.add_theme_font_size_override("font_size", 104 if big else 64)
	_feedback.scale = Vector2(0.6, 0.6)
	_feedback.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_property(_feedback, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.7)
	tw.tween_property(_feedback, "modulate:a", 0.0, 0.35)

# --- touch input ------------------------------------------------------------------

func shoot_rect() -> Dictionary:
	var vp := _root.get_viewport_rect().size
	return {"c": Vector2(vp.x - 150, vp.y - 150), "r": 92.0}

func skill_rect() -> Dictionary:
	var vp := _root.get_viewport_rect().size
	return {"c": Vector2(vp.x - 300, vp.y - 265), "r": 58.0}

func sprint_rect() -> Dictionary:
	var vp := _root.get_viewport_rect().size
	return {"c": Vector2(vp.x - 330, vp.y - 95), "r": 62.0}

func joy_center() -> Vector2:
	return _joy_center if _joy_touch >= 0 else Vector2(170, _root.get_viewport_rect().size.y - 170)

func joy_active() -> bool:
	return _joy_touch >= 0

func _hit(d: Dictionary, p: Vector2) -> bool:
	return p.distance_to(d.c) <= d.r * 1.15

func _input(event: InputEvent) -> void:
	if menu_open():
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if _hit(shoot_rect(), e.position) and _shoot_touch < 0:
				_shoot_touch = e.index
				shoot_down.emit()
			elif _hit(skill_rect(), e.position) and _skill_touch < 0:
				_skill_touch = e.index
				_skill_t = 0.0
				_skill_fired = false
			elif _hit(sprint_rect(), e.position) and _sprint_touch < 0:
				_sprint_touch = e.index
				sprint = true
			elif e.position.x < _root.get_viewport_rect().size.x * 0.5 and e.position.y > 110 and _joy_touch < 0:
				_joy_touch = e.index
				_joy_center = e.position
				move = Vector2.ZERO
		else:
			if e.index == _shoot_touch:
				_shoot_touch = -1
				shoot_up.emit()
			elif e.index == _skill_touch:
				_skill_touch = -1
				if not _skill_fired:
					skill_tap.emit()
			elif e.index == _sprint_touch:
				_sprint_touch = -1
				sprint = false
			elif e.index == _joy_touch:
				_joy_touch = -1
				move = Vector2.ZERO
		_pad.queue_redraw()
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_touch:
			move = ((d.position - _joy_center) / 80.0).limit_length(1.0)
			_pad.queue_redraw()

func _process(delta: float) -> void:
	if not menu_open():
		_pad.queue_redraw()
	if _skill_touch >= 0 and not _skill_fired:
		_skill_t += delta
		if _skill_t > 0.28:
			_skill_fired = true
			skill_hold.emit()
	if _meter.flash > 0.0:
		_meter.flash -= delta
		_meter.queue_redraw()
		if _meter.flash <= 0.0:
			_meter.visible = false

# --- small drawn widgets ------------------------------------------------------------

class PadOverlay extends Control:
	var hud: Hud
	func _draw() -> void:
		if hud == null or hud.menu_open():
			return
		var c := hud.joy_center()
		draw_circle(c, 80, Color(1, 1, 1, 0.10))
		draw_arc(c, 80, 0, TAU, 48, Color(1, 1, 1, 0.35), 3.0, true)
		draw_circle(c + hud.move * 80.0, 34, Color(1, 1, 1, 0.55 if hud.joy_active() else 0.3))
		var s := hud.shoot_rect()
		draw_circle(s.c, s.r, Color(Hud.ORANGE if hud.action_offense else Hud.RED, 0.92))
		draw_arc(s.c, s.r, 0, TAU, 48, Color(1, 1, 1, 0.6), 4.0, true)
		_text(s.c, hud.action_label, 40)
		var k := hud.skill_rect()
		var ka := 0.85 if hud.action_offense else 0.3
		draw_circle(k.c, k.r, Color(Hud.PURPLE, ka))
		draw_arc(k.c, k.r, 0, TAU, 48, Color(1, 1, 1, 0.5 * ka), 3.0, true)
		_text(k.c, "SKILL", 26)
		var p := hud.sprint_rect()
		draw_circle(p.c, p.r, Color(Hud.BLUE, 0.9 if hud.sprint else 0.7))
		draw_arc(p.c, p.r, 0, TAU, 48, Color(1, 1, 1, 0.5), 3.0, true)
		_text(p.c, "SPRINT", 26)
	func _text(c: Vector2, t: String, sz: int) -> void:
		var f := hud.font_display
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_string(f, c + Vector2(-w * 0.5, sz * 0.36), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color.WHITE)

class MeterBar extends Control:
	var value := 0.0
	var lo := 0.78
	var hi := 0.88
	var flash := 0.0
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r.grow(4), Color(0.04, 0.07, 0.13, 0.85))
		var gy0 := size.y * (1.0 - hi)
		var gy1 := size.y * (1.0 - lo)
		draw_rect(Rect2(0, gy0, size.x, gy1 - gy0), Color(Hud.GREEN, 0.9))
		var v := clampf(value, 0.0, 1.0)
		var in_green := value >= lo and value <= hi
		var col := Hud.GREEN if in_green else Color.WHITE
		if flash > 0.0 and not in_green:
			col = Color(1, 0.3, 0.25)
		draw_rect(Rect2(0, size.y * (1.0 - v), size.x, size.y * v), Color(col, 0.55))
		draw_rect(Rect2(-6, size.y * (1.0 - v) - 3, size.x + 12, 6), col)

class CoinIcon extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5
		draw_circle(c, r, Color(1.0, 0.78, 0.16))
		draw_circle(c, r * 0.7, Color(1.0, 0.86, 0.35))
		draw_arc(c, r * 0.7, 0, TAU, 24, Color(0.85, 0.6, 0.1), 2.0, true)
