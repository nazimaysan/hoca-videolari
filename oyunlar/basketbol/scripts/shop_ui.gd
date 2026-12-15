class_name ShopUI
extends ColorRect
## Coin shop: category tabs and a grid of item cards. Buy with coins, then equip.

signal changed
signal closed

var store: Store
var hud: Hud
var _cat := "green_call"
var _tabs := {}
var _grid: GridContainer
var _coin_lbl: Label
var _toast: Label

func build(h: Hud, s: Store) -> void:
	hud = h
	store = s
	color = Color(0.03, 0.05, 0.1, 0.97)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	col.offset_left = 40
	col.offset_right = -40
	col.offset_top = 22
	col.offset_bottom = -16
	col.add_theme_constant_override("separation", 14)
	add_child(col)
	# Header: title, coins, back.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	col.add_child(head)
	var title := hud._label("SHOP", 64, Hud.ORANGE, hud.font_display)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Hud.NAVY)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var coin := Hud.CoinIcon.new()
	coin.custom_minimum_size = Vector2(40, 40)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(coin)
	_coin_lbl = hud._label("0", 44, Color(1.0, 0.85, 0.3), hud.font_display)
	head.add_child(_coin_lbl)
	var back := hud._button("BACK", Hud.BLUE)
	back.custom_minimum_size = Vector2(150, 56)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(func():
		Audio.play("click", -6.0)
		visible = false
		closed.emit())
	head.add_child(back)
	# Category tabs.
	var tabs := HFlowContainer.new()
	tabs.add_theme_constant_override("h_separation", 8)
	tabs.add_theme_constant_override("v_separation", 8)
	col.add_child(tabs)
	for c in Store.CATEGORIES:
		var b := hud._button(c[1], Hud.BLUE)
		b.add_theme_font_size_override("font_size", 24)
		b.custom_minimum_size = Vector2(180, 50)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func():
			Audio.play("click", -6.0)
			_cat = c[0]
			refresh())
		tabs.add_child(b)
		_tabs[c[0]] = b
	# Item grid.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_grid = GridContainer.new()
	_grid.columns = 4
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 16)
	_grid.add_theme_constant_override("v_separation", 16)
	scroll.add_child(_grid)
	_toast = hud._label("", 40, Color.WHITE, hud.font_display)
	_toast.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.position = Vector2(-400, -80)
	_toast.size = Vector2(800, 60)
	_toast.add_theme_constant_override("outline_size", 10)
	_toast.add_theme_color_override("font_outline_color", Hud.NAVY)
	_toast.modulate.a = 0.0
	add_child(_toast)

func open() -> void:
	visible = true
	refresh()

func refresh() -> void:
	_coin_lbl.text = hud._thousands(store.coins)
	var vp := get_viewport_rect().size
	_grid.columns = 2 if vp.y > vp.x else 4
	for k in _tabs:
		hud._style_sel(_tabs[k], k == _cat)
	for c in _grid.get_children():
		c.queue_free()
	for id in store.items_in(_cat):
		_grid.add_child(_card(id))

func _card(id: String) -> Control:
	var it: Dictionary = Store.ITEMS[id]
	var owned := store.is_owned(id)
	var on := store.is_equipped(id) if store.can_equip(id) else owned
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, 236)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := hud._pill(Color(0.08, 0.12, 0.22), 18)
	if on:
		sb.border_color = Hud.ORANGE
		sb.set_border_width_all(4)
	card.add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	card.add_child(v)
	var icon := ItemIcon.new()
	icon.item = it
	icon.custom_minimum_size = Vector2(0, 92)
	v.add_child(icon)
	var name_lbl := hud._label(it.name, 28, Color.WHITE, hud.font_display)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(name_lbl)
	var sub := ""
	if it.cat == "moves":
		sub = it.how
	elif it.get("sound", "") != "":
		sub = "TAP ICON TO HEAR"
	elif it.cat == "announcer":
		sub = "NO CALLS"
	elif it.cat == "celebration":
		sub = "AFTER 3s, DUNKS & WINS"
	var sub_lbl := hud._label(sub, 16, Color(0.65, 0.72, 0.85), hud.font_body)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub_lbl)
	var btn: Button
	if not owned:
		btn = hud._button("%s  COINS" % hud._thousands(it.price), Hud.ORANGE if store.coins >= it.price else Color(0.3, 0.32, 0.38))
	elif not store.can_equip(id):
		btn = hud._button("UNLOCKED", Hud.GREEN.darkened(0.3))
	elif on:
		btn = hud._button("EQUIPPED", Hud.GREEN.darkened(0.3))
	else:
		btn = hud._button("EQUIP", Hud.BLUE)
	btn.add_theme_font_size_override("font_size", 24)
	btn.custom_minimum_size = Vector2(0, 48)
	btn.pressed.connect(_on_item.bind(id))
	v.add_child(btn)
	if it.get("sound", "") != "":
		icon.mouse_filter = Control.MOUSE_FILTER_STOP
		icon.gui_input.connect(func(e: InputEvent):
			if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
				Audio.play(it.sound, 0.0, 0.0))
	return card

func _on_item(id: String) -> void:
	if store.is_owned(id):
		if store.can_equip(id) and not store.is_equipped(id):
			store.equip(id)
			Audio.play("click", -4.0)
			_show_toast("EQUIPPED", Hud.GREEN)
			changed.emit()
		refresh()
		return
	match store.buy(id):
		"bought":
			Audio.play("buy", -2.0, 0.0)
			Audio.play("unlock", -6.0, 0.0)
			var it: Dictionary = Store.ITEMS[id]
			if it.get("sound", "") != "":
				get_tree().create_timer(0.6).timeout.connect(func(): Audio.play(it.sound, 0.0, 0.0))
			_show_toast("UNLOCKED: " + it.name, Hud.ORANGE)
			changed.emit()
		"poor":
			Audio.play("deny", -2.0, 0.0)
			_show_toast("NOT ENOUGH COINS", Color(1, 0.4, 0.35))
	refresh()

func _show_toast(t: String, c: Color) -> void:
	_toast.text = t
	_toast.add_theme_color_override("font_color", c)
	var tw := create_tween()
	_toast.modulate.a = 1.0
	tw.tween_interval(1.1)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.4)

## Simple drawn icons: jersey, shoe, speaker, move arrows, celebration star.
class ItemIcon extends Control:
	var item := {}
	func _draw() -> void:
		var c := size * 0.5
		var font: Font = ThemeDB.fallback_font
		match item.cat:
			"jersey":
				var col: Color = item.col
				var w := 64.0
				var h := 82.0
				var o := c - Vector2(w * 0.5, h * 0.5)
				var pts := PackedVector2Array([o + Vector2(14, 0), o + Vector2(24, 0), o + Vector2(32, 10), o + Vector2(40, 0),
					o + Vector2(50, 0), o + Vector2(w, 18), o + Vector2(w - 4, h), o + Vector2(4, h), o + Vector2(0, 18)])
				draw_colored_polygon(pts, col)
				var outline := pts.duplicate()
				outline.append(pts[0])
				draw_polyline(outline, item.trim, 3.0, true)
				draw_string(load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"), o + Vector2(14, 64), "23",
					HORIZONTAL_ALIGNMENT_CENTER, 36, 34, item.trim)
			"shoes":
				var col: Color = item.col
				var o := c + Vector2(-46, 6)
				var pts := PackedVector2Array([o + Vector2(0, -22), o + Vector2(30, -30), o + Vector2(48, -12), o + Vector2(92, 0),
					o + Vector2(92, 14), o + Vector2(0, 14)])
				draw_colored_polygon(pts, col)
				draw_rect(Rect2(o + Vector2(0, 14), Vector2(92, 8)), Color(0.95, 0.95, 0.95))
				draw_line(o + Vector2(28, -24), o + Vector2(44, -8), Color(1, 1, 1, 0.8), 3.0)
			"green_call", "announcer":
				var on: bool = item.get("sound", "") != ""
				var col := Hud.GREEN if on else Color(0.45, 0.5, 0.6)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-34, -12), c + Vector2(-20, -12), c + Vector2(-2, -30),
					c + Vector2(-2, 30), c + Vector2(-20, 12), c + Vector2(-34, 12)]), col)
				if on:
					for i in 3:
						draw_arc(c + Vector2(-4, 0), 14.0 + i * 11.0, -0.8, 0.8, 12, col, 4.0, true)
			"moves":
				var col := Hud.PURPLE.lightened(0.25)
				draw_circle(c, 40, Color(Hud.PURPLE, 0.35))
				var label: String = {"crossover": "X", "behind_back": "BTB", "spin": "360", "stepback": "SB", "euro": "EU"}.get(item.move, "?")
				draw_string(load("res://assets/fonts/BarlowCondensed-ExtraBold.ttf"), c + Vector2(-40, 14), label,
					HORIZONTAL_ALIGNMENT_CENTER, 80, 40, col)
			"celebration":
				var pts := PackedVector2Array()
				for i in 10:
					var r := 40.0 if i % 2 == 0 else 17.0
					var a := -PI * 0.5 + i * TAU / 10.0
					pts.append(c + Vector2(cos(a), sin(a)) * r)
				draw_colored_polygon(pts, Hud.ORANGE if item.pose != "none" else Color(0.45, 0.5, 0.6))
			_:
				draw_string(font, c, "?")
