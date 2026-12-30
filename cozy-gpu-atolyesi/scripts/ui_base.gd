class_name UiBase
extends Control
## Arayüzün ortak kısmı ve rahat modun pencereleri: etiketler, siparişler, dükkân.

signal closed_sheet

const INK := Color("453026")
const FADED := Color("8a705a")
const PAPER := Color("f5e9d1")
const PAPER_DARK := Color("e8d7b7")
const ORANGE := Color("bf5427")
const TABS: Array[Array] = [["color", "Boyalar"], ["fan", "Fanlar"], ["chip", "Çipler"], ["decor", "Eşyalar"], ["room", "Mekânlar"]]

var _actions := HBoxContainer.new()
var _coin_label := Label.new()
var _money := HBoxContainer.new()
var _corner := HBoxContainer.new()
var _hint := PanelContainer.new()
var _hint_label := Label.new()
var _hint_dots: Array[Panel] = []
var _slip := PanelContainer.new()
var _paint := PanelContainer.new()
var _dim := ColorRect.new()
var _sheet := PanelContainer.new()
var _bubble := PanelContainer.new()
var _bubble_label := Label.new()
var _toast := PanelContainer.new()
var _toast_label := Label.new()
var _fade := ColorRect.new()
var _shown_coins := 0
var _coin_tween: Tween
var _toast_tween: Tween
var _tab := "color"
var _toast_top := 100.0


func _ready() -> void:
	_build_corners()
	_build_hint()
	_slip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT, Control.PRESET_MODE_MINSIZE)
	_slip.position = Vector2(28, 96)
	_slip.mouse_filter = MOUSE_FILTER_IGNORE
	_slip.rotation = -0.02
	_slip.add_theme_stylebox_override("panel", _paper(PAPER, 14))
	add_child(_slip)
	_paint.add_theme_stylebox_override("panel", _paper(PAPER, 12))
	_anchor(_paint, 0.5, 1.0, Vector2(0, -112))
	add_child(_paint)
	_actions.add_theme_constant_override("separation", 20)
	_anchor(_actions, 0.5, 1.0, Vector2(0, -28))
	add_child(_actions)
	_bubble.add_theme_stylebox_override("panel", _paper(PAPER, 20))
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	_bubble_label = label("", 30)
	_bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_bubble_label.custom_minimum_size = Vector2(380, 0)
	_bubble.add_child(_bubble_label)
	add_child(_bubble)
	_dim.color = Color(0.09, 0.05, 0.04, 0.55)
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.gui_input.connect(_on_dim_input)
	add_child(_dim)
	_sheet.add_theme_stylebox_override("panel", _paper(PAPER, 28))
	add_child(_sheet)
	_toast.add_theme_stylebox_override("panel", _paper(PAPER, 14))
	_toast.mouse_filter = MOUSE_FILTER_IGNORE
	_toast_label = label("", 28)
	_toast.add_child(_toast_label)
	_anchor(_toast, 0.5, 0.0, Vector2(0, 100))
	add_child(_toast)
	_fade.color = Color(0.09, 0.06, 0.05, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fade)
	for node: Control in [_slip, _paint, _bubble, _dim, _sheet, _toast, _hint]:
		node.visible = false
	_shown_coins = Game.coins
	_coin_label.text = str(Game.coins)
	Game.changed.connect(_on_game_changed)


# --- küçük parçalar ---------------------------------------------------------

func label(text: String, font_size := 28, color := INK) -> Label:
	var node := Label.new()
	node.text = text
	node.add_theme_font_size_override("font_size", font_size)
	node.add_theme_color_override("font_color", color)
	node.mouse_filter = MOUSE_FILTER_IGNORE
	return node


func button(text: String, action: Callable, main := false) -> Button:
	var node := Button.new()
	node.text = text
	node.custom_minimum_size = Vector2(150, 64)
	node.focus_mode = Control.FOCUS_NONE
	node.pressed.connect(action)
	if main:
		for state: String in ["normal", "hover", "pressed"]:
			var box := (get_theme_stylebox(state, "Button") as StyleBoxFlat).duplicate() as StyleBoxFlat
			box.bg_color = ORANGE if state != "pressed" else ORANGE.darkened(0.12)
			box.border_color = ORANGE.darkened(0.35)
			node.add_theme_stylebox_override(state, box)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			node.add_theme_color_override(state, Color("fff3df"))
	return node


func _paper(color: Color, margin: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_content_margin_all(margin)
	box.corner_radius_top_left = 5
	box.corner_radius_top_right = 9
	box.corner_radius_bottom_right = 6
	box.corner_radius_bottom_left = 10
	box.shadow_color = Color(0.08, 0.04, 0.03, 0.35)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 4)
	return box


func _swatch(index: int, side := 28) -> Panel:
	var node := Panel.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Game.COLORS[index]["color"]
	box.set_corner_radius_all(side / 2)
	box.set_border_width_all(2)
	box.border_color = (Game.COLORS[index]["color"] as Color).darkened(0.28)
	node.add_theme_stylebox_override("panel", box)
	node.custom_minimum_size = Vector2(side, side)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = MOUSE_FILTER_IGNORE
	return node


func _anchor(node: Control, x: float, y: float, offset: Vector2) -> void:
	node.anchor_left = x
	node.anchor_right = x
	node.anchor_top = y
	node.anchor_bottom = y
	node.offset_left = offset.x
	node.offset_right = offset.x
	node.offset_top = offset.y
	node.offset_bottom = offset.y
	node.grow_horizontal = GROW_DIRECTION_BOTH if x == 0.5 else (GROW_DIRECTION_BEGIN if x == 1.0 else GROW_DIRECTION_END)
	node.grow_vertical = GROW_DIRECTION_BOTH if y == 0.5 else (GROW_DIRECTION_BEGIN if y == 1.0 else GROW_DIRECTION_END)


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


func _price(amount: int, font_size := 26, color := INK) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Coin.new(font_size * 0.95))
	row.add_child(label(str(amount), font_size, color))
	return row


# --- sabit köşeler ----------------------------------------------------------

func _build_corners() -> void:
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", _paper(PAPER, 10))
	_money.position = Vector2(28, 24)
	_money.add_theme_constant_override("separation", 12)
	_money.mouse_filter = MOUSE_FILTER_IGNORE
	tag.mouse_filter = MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(Coin.new(30))
	_coin_label = label("0", 32)
	_coin_label.custom_minimum_size = Vector2(56, 0)
	row.add_child(_coin_label)
	tag.add_child(row)
	_money.add_child(tag)
	add_child(_money)
	_corner.add_theme_constant_override("separation", 14)
	_anchor(_corner, 1.0, 0.0, Vector2(-28, 24))
	add_child(_corner)


func set_corner(items: Array) -> void:
	_clear(_corner)
	for item: Array in items:
		_corner.add_child(button(item[0], item[1]))


func set_actions(items: Array) -> void:
	_clear(_actions)
	for item: Array in items:
		_actions.add_child(button(item[0], item[1], item.size() > 2 and item[2]))


func _on_game_changed() -> void:
	if _coin_tween:
		_coin_tween.kill()
	_coin_tween = create_tween()
	_coin_tween.tween_method(func(value: float) -> void:
		_shown_coins = roundi(value)
		_coin_label.text = str(_shown_coins), float(_shown_coins), float(Game.coins), 0.6)


func _build_hint() -> void:
	_hint.add_theme_stylebox_override("panel", _paper(PAPER, 12))
	_hint.mouse_filter = MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_hint_label = label("", 32)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_hint_label)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 7)
	for i in 8:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(9, 9)
		_hint_dots.append(dot)
		row.add_child(dot)
	column.add_child(row)
	_hint.add_child(column)
	_anchor(_hint, 0.5, 0.0, Vector2(0, 24))
	add_child(_hint)


func set_hint(text: String, step := 0) -> void:
	_hint.visible = text != ""
	_hint_label.text = text
	for i in _hint_dots.size():
		var box := StyleBoxFlat.new()
		box.set_corner_radius_all(5)
		box.bg_color = ORANGE if i < step else Color("cdb891")
		_hint_dots[i].add_theme_stylebox_override("panel", box)


func toast(text: String) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast.reset_size()
	_anchor(_toast, 0.5, 0.0, Vector2(0, _toast_top))
	if _toast_tween:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.4)
	_toast_tween.tween_callback(_toast.hide)


func fade(middle: Callable) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, 0.25)
	tween.tween_callback(middle)
	tween.tween_interval(0.1)
	tween.tween_property(_fade, "color:a", 0.0, 0.35)


# --- robot balonu -----------------------------------------------------------

func say(text: String) -> void:
	_bubble.visible = text != ""
	_bubble_label.text = text
	_bubble.reset_size()


func place_bubble(at: Vector2) -> void:
	if _bubble.visible:
		var area := get_rect().size
		_bubble.position = Vector2(
			clampf(at.x - _bubble.size.x * 0.5, 28.0, area.x - _bubble.size.x - 28.0),
			clampf(at.y - _bubble.size.y, 100.0, area.y - 260.0))


# --- sipariş ----------------------------------------------------------------

func _wishes(order: Dictionary, column: VBoxContainer, font_size := 25) -> void:
	var rows: Array[Array] = [["Kapak", int(order["shell"])]]
	if int(order["fan_color"]) >= 0:
		rows.append(["Fan rengi", int(order["fan_color"])])
	for row: Array in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.add_child(_swatch(row[1], 26))
		line.add_child(label("%s: %s" % [row[0], Game.COLORS[row[1]]["name"]], font_size))
		column.add_child(line)
	if int(order["fan"]) >= 0:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		line.mouse_filter = MOUSE_FILTER_IGNORE
		line.add_child(_picture("fan_%d" % order["fan"], 28))
		line.add_child(label(Game.FANS[order["fan"]]["name"], font_size))
		column.add_child(line)


func _picture(id: String, side: float) -> TextureRect:
	var node := TextureRect.new()
	node.texture = load("res://textures/shop/%s.png" % id)
	node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	node.custom_minimum_size = Vector2(side, side)
	node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	node.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	node.mouse_filter = MOUSE_FILTER_IGNORE
	return node


func set_slip(order: Dictionary) -> void:
	_clear(_slip)
	_slip.visible = not order.is_empty()
	if order.is_empty():
		return
	var column := VBoxContainer.new()
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var face := Portrait.new()
	face.custom_minimum_size = Vector2(56, 56)
	face.setup(Game.customer(order["name"]))
	top.add_child(face)
	var who := label(order["name"], 30)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(who)
	column.add_child(top)
	_wishes(order, column, 23)
	_slip.add_child(column)
	_slip.reset_size()


func show_orders(on_order: Callable, on_free: Callable) -> void:
	var column := _open_sheet("Bekleyen siparişler")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	column.add_child(row)
	for i in Game.orders.size():
		var order := Game.orders[i]
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 18))
		note.custom_minimum_size = Vector2(300, 380)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 8)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 12)
		var face := Portrait.new()
		face.custom_minimum_size = Vector2(84, 84)
		face.setup(Game.customer(order["name"]))
		top.add_child(face)
		var who := label(order["name"], 36)
		who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(who)
		inner.add_child(top)
		var reason := label(order["reason"], 23, FADED)
		reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		reason.custom_minimum_size = Vector2(262, 62)
		inner.add_child(reason)
		_wishes(order, inner)
		var space := Control.new()
		space.size_flags_vertical = Control.SIZE_EXPAND_FILL
		inner.add_child(space)
		var bottom := HBoxContainer.new()
		var price := _price(Game.order_reward(order), 30)
		price.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price.alignment = BoxContainer.ALIGNMENT_BEGIN
		bottom.add_child(price)
		bottom.add_child(button("Yap", func() -> void:
			close_sheet()
			on_order.call(order), true))
		inner.add_child(bottom)
		note.add_child(inner)
		row.add_child(note)
	var free := button("Sipariş değil, canım istediği gibi yapayım", func() -> void:
		close_sheet()
		on_free.call())
	free.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(free)
	_center_sheet()


# --- boya -------------------------------------------------------------------

func show_paint(on_color: Callable) -> void:
	_clear(_paint)
	_paint.visible = true
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var state := {"fans": false}
	var which := button("Kapak", _nothing)
	row.add_child(which)
	_paint.add_child(row)
	which.pressed.connect(func() -> void:
		state["fans"] = not state["fans"]
		which.text = "Fanlar" if state["fans"] else "Kapak")
	for index in Game.owned_list("color"):
		var dab := Button.new()
		dab.custom_minimum_size = Vector2(60, 60)
		dab.focus_mode = Control.FOCUS_NONE
		dab.tooltip_text = Game.COLORS[index]["name"]
		for look: String in ["normal", "hover", "pressed"]:
			var box := StyleBoxFlat.new()
			box.bg_color = Game.COLORS[index]["color"]
			box.set_corner_radius_all(30)
			box.corner_radius_top_right = 24
			box.set_border_width_all(3 if look != "pressed" else 6)
			box.border_color = (Game.COLORS[index]["color"] as Color).darkened(0.3)
			dab.add_theme_stylebox_override(look, box)
		dab.pressed.connect(func() -> void: on_color.call(index, state["fans"]))
		row.add_child(dab)
	_paint.reset_size()
	_anchor(_paint, 0.5, 1.0, Vector2(0, -112))


func hide_paint() -> void:
	_paint.visible = false


# --- isim -------------------------------------------------------------------

func show_name(on_name: Callable, title := "Bu karta ne isim verelim?", pool := Game.NAMES) -> void:
	var column := _open_sheet(title, false)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 16)
	column.add_child(grid)
	var fill := func() -> void:
		_clear(grid)
		var names := pool.duplicate()
		names.shuffle()
		for i in 6:
			var text: String = names[i]
			var pick := button(text, func() -> void:
				close_sheet()
				on_name.call(text))
			pick.custom_minimum_size = Vector2(200, 68)
			grid.add_child(pick)
	fill.call()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	var edit := LineEdit.new()
	edit.placeholder_text = "Kendin yaz"
	edit.max_length = 12
	edit.custom_minimum_size = Vector2(300, 64)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	edit.add_theme_font_size_override("font_size", 30)
	edit.add_theme_color_override("font_color", INK)
	edit.add_theme_color_override("font_placeholder_color", FADED)
	edit.add_theme_color_override("caret_color", INK)
	var line := StyleBoxFlat.new()
	line.bg_color = Color("fffaf0")
	line.border_width_bottom = 3
	line.border_color = Color("c4a67d")
	line.set_content_margin_all(12)
	edit.add_theme_stylebox_override("normal", line)
	edit.add_theme_stylebox_override("focus", line)
	var write := func(_text := "") -> void:
		var text := edit.text.strip_edges()
		if text != "":
			close_sheet()
			on_name.call(text)
	edit.text_submitted.connect(write)
	row.add_child(edit)
	row.add_child(button("Yaz", func() -> void: write.call(), true))
	column.add_child(row)
	var other := button("Başka isimler", fill)
	other.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(other)
	# Klavye açılınca altta kalmasın diye yukarıda durur.
	_center_sheet(true)


# --- teslim -----------------------------------------------------------------

func show_thanks(order: Dictionary, result: Dictionary, on_close: Callable) -> void:
	var column := _open_sheet("", false)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	var face := Portrait.new()
	face.custom_minimum_size = Vector2(170, 170)
	face.setup(Game.customer(order["name"]), true)
	top.add_child(face)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(label(order["name"], 28, FADED))
	var full: bool = result["met"] == result["wishes"]
	var text: String = Game.THANKS.pick_random() if full else "İstediğimden farklı ama sevdim."
	var quote := label(text, 36)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quote.custom_minimum_size = Vector2(380, 0)
	words.add_child(quote)
	top.add_child(words)
	column.add_child(top)
	for row: Array in [["Kart", result["pay"]], ["Bahşiş (%d/%d istek)" % [result["met"], result["wishes"]], result["tip"]]]:
		var line := HBoxContainer.new()
		var what := label(row[0], 28)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		line.add_child(_price(row[1], 28))
		column.add_child(line)
	var ok := button("Güle güle kullan", func() -> void:
		close_sheet()
		on_close.call(), true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ok)
	_center_sheet()


# --- dükkân -----------------------------------------------------------------

func show_shop(on_buy: Callable, on_use: Callable, tab := "") -> void:
	if tab != "":
		_tab = tab
	var column := _open_sheet("Dükkân")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	if Game.normal() and _tab in ["fan", "chip"]:
		_tab = "color"
	for item: Array in TABS:
		var id: String = item[0]
		# Normal modda çip ve fan toptancıdan alınır.
		if Game.normal() and id in ["fan", "chip"]:
			continue
		var pick := button(item[1], func() -> void: show_shop(on_buy, on_use, id), id == _tab)
		pick.custom_minimum_size = Vector2(170, 60)
		tabs.add_child(pick)
	column.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(950, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var grid := GridContainer.new()
	grid.columns = 5 if _tab in ["color", "decor"] else (4 if _tab != "fan" else 3)
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	var width := (950.0 - 14.0 * (grid.columns - 1)) / grid.columns
	for i in (Game.CATALOG[_tab] as Array).size():
		if Game.normal() and _tab == "decor" and Game.DECOR[i]["id"] == "corner":
			continue
		grid.add_child(_shop_card(_tab, i, width, on_buy, on_use))
	scroll.add_child(grid)
	column.add_child(scroll)
	_center_sheet()


func _shop_card(kind: String, index: int, width: float, on_buy: Callable, on_use: Callable) -> Control:
	var item: Dictionary = Game.CATALOG[kind][index]
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 10))
	box.custom_minimum_size = Vector2(width, 0)
	box.mouse_filter = MOUSE_FILTER_PASS
	var column := VBoxContainer.new()
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 4)
	match kind:
		"color":
			var pad := CenterContainer.new()
			pad.custom_minimum_size = Vector2(0, 84)
			pad.mouse_filter = MOUSE_FILTER_IGNORE
			pad.add_child(_swatch(index, 68))
			column.add_child(pad)
		"fan":
			column.add_child(_picture("fan_%d" % index, 190))
		"chip":
			var chip := _picture("chip", 170)
			chip.modulate = item["tint"]
			column.add_child(chip)
		"decor":
			column.add_child(_picture("decor_" + str(item["id"]), 112))
		"room":
			column.add_child(_picture("room_%d" % index, 200))
	var title := label(item["name"], 25)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	if kind == "chip" or kind == "room":
		var more := float(item["power"]) if kind == "chip" else float(item["bonus"])
		var note := label("Kart başına x%s" % str(more).replace(".", ","), 21, FADED)
		if Game.normal():
			note.text = "Satış +%%%d, kira +%d" % [index * 8, index * 15]
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(note)
	if not Game.has(kind, index):
		var price: int = item["price"]
		var enough := Game.coins >= price
		var buy := button(str(price), func() -> void: on_buy.call(kind, index), enough)
		buy.disabled = not enough
		buy.add_theme_color_override("font_disabled_color", FADED)
		var coin := Coin.new(24)
		buy.add_child(coin)
		coin.position = Vector2(18, 13)
		_small(buy)
		column.add_child(buy)
	elif kind == "room" or kind == "decor":
		var here := index == Game.room if kind == "room" else not Game.hidden.has(item["id"])
		var text := ("Buradasın" if here else "Taşın") if kind == "room" else ("Kaldır" if here else "Koy")
		var use := button(text, func() -> void: on_use.call(kind, index))
		use.disabled = kind == "room" and here
		use.add_theme_color_override("font_disabled_color", FADED)
		_small(use)
		column.add_child(use)
	else:
		var mine := label("Sende var" if kind != "chip" or index != Game.chip else "Kullanılıyor", 23, FADED)
		mine.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mine.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mine.custom_minimum_size = Vector2(0, 52)
		column.add_child(mine)
	box.add_child(column)
	return box


func _small(node: Button) -> void:
	node.custom_minimum_size = Vector2(0, 52)
	node.add_theme_font_size_override("font_size", 25)
	node.mouse_filter = MOUSE_FILTER_PASS
	var off := StyleBoxFlat.new()
	off.bg_color = PAPER_DARK
	off.set_corner_radius_all(6)
	node.add_theme_stylebox_override("disabled", off)


# --- ayarlar ----------------------------------------------------------------

func show_settings(on_change: Callable, on_menu: Callable, on_reset: Callable) -> void:
	var column := _open_sheet("Ayarlar")
	for row: Array in [["sound_on", "Sesler"], ["music_on", "Müzik"]]:
		var key: String = row[0]
		var line := HBoxContainer.new()
		var what := label(row[1], 32)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		var toggle := button("Açık" if Game.get(key) else "Kapalı", func() -> void:
			Game.set(key, not Game.get(key))
			on_change.call()
			show_settings(on_change, on_menu, on_reset))
		line.add_child(toggle)
		column.add_child(line)
	column.add_child(button("Mod değiştir", func() -> void:
		close_sheet()
		on_menu.call()))
	var state := {"sure": false}
	var wipe := button("Bu modu baştan başlat", _nothing)
	wipe.pressed.connect(func() -> void:
		if state["sure"]:
			close_sheet()
			on_reset.call()
			return
		state["sure"] = true
		wipe.text = "Bu modun kaydı silinsin mi? Tekrar dokun")
	column.add_child(wipe)
	var about := label("Modeller: Kay Lousberg, Kenney, Quaternius. Sesler: Freesound, Kenney. CC0.", 21, FADED)
	column.add_child(about)
	_center_sheet()


func _nothing() -> void:
	pass


# --- kâğıt pencere ----------------------------------------------------------

func _open_sheet(title: String, closable := true) -> VBoxContainer:
	_clear(_sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	if title != "":
		var top := HBoxContainer.new()
		var text := label(title, 40)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(text)
		if closable:
			top.add_child(button("Kapat", close_sheet))
		column.add_child(top)
	_sheet.add_child(column)
	_dim.set_meta("closable", closable)
	_dim.visible = true
	_sheet.visible = true
	return column


func _center_sheet(high := false) -> void:
	_sheet.reset_size()
	if high:
		_anchor(_sheet, 0.5, 0.0, Vector2(0, 40))
	else:
		_anchor(_sheet, 0.5, 0.5, Vector2.ZERO)


func close_sheet() -> void:
	if not _sheet.visible:
		return
	_sheet.visible = false
	_dim.visible = false
	closed_sheet.emit()


func sheet_open() -> bool:
	return _sheet.visible


func sheet_closable() -> bool:
	return _dim.get_meta("closable", true)


func _on_dim_input(event: InputEvent) -> void:
	var tap := event as InputEventMouseButton
	if tap and tap.pressed and sheet_closable():
		close_sheet()
