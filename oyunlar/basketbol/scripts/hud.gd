class_name Hud
extends CanvasLayer
## Touch HUD: floating joystick, SHOOT / SPRINT buttons, shot meter, score, coins, camera mode.

signal shoot_down
signal shoot_up
signal camera_pressed
signal play_pressed
signal mute_pressed

const ORANGE := Color(1.0, 0.48, 0.1)
const BLUE := Color(0.12, 0.31, 0.62)
const NAVY := Color(0.08, 0.13, 0.24)
const GREEN := Color(0.24, 0.86, 0.43)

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

func _build_menu() -> void:
	_menu = ColorRect.new()
	(_menu as ColorRect).color = Color(0.03, 0.05, 0.1, 0.72)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_menu)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-320, -200)
	box.size = Vector2(640, 400)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	_menu.add_child(box)
	var t1 := _label("COURT", 150, ORANGE, font_display)
	var t2 := _label("KINGS", 96, Color.WHITE, font_display)
	for t in [t1, t2]:
		t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		t.add_theme_constant_override("outline_size", 12)
		t.add_theme_color_override("font_outline_color", NAVY)
		box.add_child(t)
	var sub := _label("SHOOTAROUND  •  NORMAL MODE", 26, Color(0.8, 0.85, 0.95), font_body)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 24)
	box.add_child(spacer)
	var play := _button("PLAY", ORANGE)
	play.add_theme_font_size_override("font_size", 48)
	play.custom_minimum_size = Vector2(300, 84)
	play.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	play.pressed.connect(_on_play)
	box.add_child(play)
	var mini := _label("MINI MODE  •  COMING SOON", 22, Color(0.6, 0.65, 0.75), font_body)
	mini.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(mini)

func _on_play() -> void:
	Audio.play("whistle", -4.0)
	var tw := create_tween()
	tw.tween_property(_menu, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): _menu.visible = false)
	_hint.visible = true
	play_pressed.emit()

func menu_open() -> bool:
	return _menu.visible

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
	if _menu.visible:
		return
	if event is InputEventScreenTouch:
		var e := event as InputEventScreenTouch
		if e.pressed:
			if _hit(shoot_rect(), e.position) and _shoot_touch < 0:
				_shoot_touch = e.index
				shoot_down.emit()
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
		draw_circle(s.c, s.r, Color(Hud.ORANGE, 0.92))
		draw_arc(s.c, s.r, 0, TAU, 48, Color(1, 1, 1, 0.6), 4.0, true)
		_text(s.c, "SHOOT", 40)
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
