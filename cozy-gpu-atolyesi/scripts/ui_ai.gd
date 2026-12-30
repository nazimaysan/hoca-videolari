class_name UiAi
extends UiBase
## AI modunun pencereleri: tek görev kâğıdı, eğitim çubuğu, soru, sınav, dükkân.

const RIGHT := Color("5d7a48")
const WRONG := Color("b3402a")

var _task := PanelContainer.new()
var _task_label: Label
var _meter := Control.new()
var _meter_fill := Panel.new()
var _meter_label: Label
var _ask := PanelContainer.new()
var _lab_tab := "card"
var _exam_tween: Tween


func _ready() -> void:
	super()
	_task.add_theme_stylebox_override("panel", _paper(PAPER, 12))
	_task.mouse_filter = MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	_task_label = label("", 32)
	_task_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_task_label)
	_meter.custom_minimum_size = Vector2(380, 30)
	_meter.mouse_filter = MOUSE_FILTER_IGNORE
	var back := Panel.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_theme_stylebox_override("panel", _meter_box(Color("d9c69f")))
	_meter_fill.add_theme_stylebox_override("panel", _meter_box(Color("e59a58")))
	_meter_fill.anchor_bottom = 1.0
	_meter_label = label("", 22)
	_meter_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_meter_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for node: Control in [back, _meter_fill, _meter_label]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
		_meter.add_child(node)
	column.add_child(_meter)
	_task.add_child(column)
	add_child(_task)
	_ask.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 18))
	add_child(_ask)
	_task.visible = false
	_ask.visible = false


func _meter_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(6)
	return box


func hide_lab() -> void:
	_task.visible = false
	_ask.visible = false
	_toast_top = 100.0


# --- görev ------------------------------------------------------------------

func set_task(lab: Lab, coins: int) -> void:
	_task.visible = true
	_task_label.text = lab.task(coins)["text"]
	_meter.visible = lab.ai_name != ""
	move_bar(lab)
	_place_task.call_deferred()


## Sığarsa üst sırada, para ile köşe düğmelerinin arasında; sığmazsa altlarında durur.
func _place_task() -> void:
	_task.reset_size()
	var left := _money.position.x + _money.get_combined_minimum_size().x + 14.0
	var right := size.x - 28.0 - _corner.get_combined_minimum_size().x - 14.0
	var fits := right - left >= _task.size.x
	var middle := clampf(size.x * 0.5, left + _task.size.x * 0.5, right - _task.size.x * 0.5) if fits else size.x * 0.5
	_anchor(_task, 0.5, 0.0, Vector2(middle - size.x * 0.5, 24.0 if fits else 104.0))
	_toast_top = (24.0 if fits else 104.0) + _task.size.y + 14.0


func move_bar(lab: Lab) -> void:
	if not _meter.visible:
		return
	_meter_fill.offset_right = maxf(14.0, _meter.size.x * lab.smarts / 100.0)
	var text := "%%%d akıllı" % floori(lab.smarts)
	if lab.training:
		var left := lab.seconds_left()
		if left < 0.0:
			text += ", güç yok"
		elif left < 60.0:
			text += ", %d sn" % ceili(left)
		else:
			text += ", %d dk" % ceili(left / 60.0)
	_meter_label.text = text


## Balon görev kâğıdının altına girmesin.
func place_bubble(at: Vector2) -> void:
	super(at)
	if _task.visible and _bubble.visible and _bubble.get_rect().grow(8.0).intersects(_task.get_rect()):
		_bubble.position.x = maxf(28.0, _task.position.x - _bubble.size.x - 12.0)
		if _bubble.position.x + _bubble.size.x > _task.position.x:
			_bubble.position.y = _task.position.y + _task.size.y + 8.0


# --- soru -------------------------------------------------------------------

func show_question(lab: Lab, on_answer: Callable) -> void:
	_clear(_ask)
	_ask.visible = true
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(label(lab.question["q"], 25, FADED))
	words.add_child(label("%s: %s" % [lab.ai_name, lab.question["said"]], 32))
	row.add_child(words)
	row.add_child(button("Doğru", func() -> void: on_answer.call(true)))
	row.add_child(button("Yanlış", func() -> void: on_answer.call(false)))
	_ask.add_child(row)
	_ask.reset_size()
	_anchor(_ask, 0.5, 1.0, Vector2(0, -112))


func hide_question() -> void:
	_ask.visible = false


# --- karşılama --------------------------------------------------------------

func show_lab_welcome(on_close: Callable) -> void:
	var column := _open_sheet("Kendi yapay zekânı yap", false)
	for line: String in [
		"Parçaları kasaya sürükle, kabloları parmağınla çekip tak.",
		"Sonra Eğit'e bas. Sorduğu şeylere doğru ya da yanlış de.",
		"Sınavı geçince yayınla, senin için para kazansın.",
	]:
		column.add_child(label(line, 28))
	var ok := button("Başlayalım", func() -> void:
		close_sheet()
		on_close.call(), true)
	ok.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(ok)
	_center_sheet()


func show_away(away: Dictionary, who: String) -> void:
	var column := _open_sheet("Sen yokken")
	if int(away["coins"]) > 0:
		var line := HBoxContainer.new()
		var what := label("Modellerin kazandı", 30)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		what.custom_minimum_size.x = 340
		line.add_child(what)
		line.add_child(_price(int(away["coins"]), 30))
		column.add_child(line)
	if int(away["smarts"]) > 0:
		column.add_child(label("%s %d puan daha akıllandı" % [who, int(away["smarts"])], 30))
	_center_sheet()


# --- konu -------------------------------------------------------------------

func show_topics(on_pick: Callable) -> void:
	var column := _open_sheet("Ne öğrensin?")
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	for id: String in Lab.TOPICS:
		var note := PanelContainer.new()
		note.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 16))
		note.custom_minimum_size = Vector2(228, 0)
		var inner := VBoxContainer.new()
		inner.add_theme_constant_override("separation", 8)
		inner.add_child(label(Lab.TOPICS[id]["name"], 36))
		var line := label("\"%s\"" % LabTalk.LINES[id][0], 23)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size = Vector2(196, 96)
		inner.add_child(line)
		inner.add_child(label(Lab.TOPICS[id]["note"], 21, FADED))
		inner.add_child(button("Bunu öğret", func() -> void:
			close_sheet()
			on_pick.call(id), true))
		note.add_child(inner)
		row.add_child(note)
	column.add_child(row)
	_center_sheet()


# --- sınav ------------------------------------------------------------------

func show_exam(lab: Lab, result: Dictionary, on_row: Callable, on_publish: Callable, on_more: Callable) -> void:
	var column := _open_sheet("%s sınavda" % lab.ai_name, false)
	column.add_theme_constant_override("separation", 10)
	if _exam_tween:
		_exam_tween.kill()
	_exam_tween = create_tween()
	_exam_tween.tween_interval(0.3)
	for item: Dictionary in result["rows"]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 18)
		var ask := label(item["q"], 25, FADED)
		ask.custom_minimum_size = Vector2(350, 0)
		line.add_child(ask)
		var said := label(item["said"], 29)
		said.custom_minimum_size = Vector2(350, 0)
		line.add_child(said)
		line.add_child(label("Doğru" if item["ok"] else "Yanlış", 27, RIGHT if item["ok"] else WRONG))
		line.modulate.a = 0.0
		column.add_child(line)
		_exam_tween.tween_property(line, "modulate:a", 1.0, 0.2)
		_exam_tween.tween_callback(on_row.bind(item["ok"]))
		_exam_tween.tween_interval(0.65)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 18)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	words.add_child(label("Not: %s" % result["grade"], 44, ORANGE))
	var note: String = {"S": "Hepsini bildi.", "A": "Neredeyse kusursuz.", "B": "Fena değil, daha iyisi olur."}.get(result["grade"], "Biraz daha çalışsa iyi olur.")
	if not lab.wrong.is_empty():
		note = "Ona birkaç şeyi yanlış öğretmişsin."
	words.add_child(label(note, 24, FADED))
	bottom.add_child(words)
	if int(result["score"]) < 5:
		bottom.add_child(button("Biraz daha eğit", func() -> void:
			close_sheet()
			on_more.call()))
	bottom.add_child(button("Yayınla (+%d)" % result["prize"], func() -> void:
		close_sheet()
		on_publish.call(), true))
	bottom.modulate.a = 0.0
	# Sonuç yazılmadan düğmelere basılmasın.
	for node in bottom.get_children():
		if node is Button:
			node.disabled = true
	column.add_child(bottom)
	_exam_tween.tween_callback(func() -> void:
		for node in bottom.get_children():
			if node is Button:
				node.disabled = false)
	_exam_tween.tween_property(bottom, "modulate:a", 1.0, 0.3)
	_center_sheet()


# --- dükkân -----------------------------------------------------------------

func show_lab_shop(lab: Lab, coins: int, tab: String, flow: Ai) -> void:
	if tab != "":
		_lab_tab = tab
	var column := _open_sheet("Dükkân")
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	for item: Array in [["card", "Kartlar"], ["gear", "Donanım"], ["mine", "Elimdekiler (%d)" % lab.spare.size()]]:
		tabs.add_child(button(item[1], func() -> void: show_lab_shop(lab, Game.coins, item[0], flow), item[0] == _lab_tab))
	column.add_child(tabs)
	match _lab_tab:
		"card":
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			for tier in Lab.TIERS.size():
				row.add_child(_lab_card(lab, coins, tier, flow))
			column.add_child(row)
		"gear":
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 14)
			row.add_child(_gear_card("rack", "Sunucu dolabı", "4 kart alır", lab.rack_price(), 4, lab, coins, flow, "Yer kalmadı"))
			row.add_child(_gear_card("cap", "Elektrik hattı", "%d ışık olur" % Lab.CAPS[mini(lab.cap + 1, Lab.CAPS.size() - 1)], lab.cap_price(), 1, lab, coins, flow, "En büyüğü"))
			row.add_child(_gear_card("klima", "Klima", "Her cihazı serinletir", -1 if lab.klima else Lab.KLIMA_PRICE, 3, lab, coins, flow, "Sende var"))
			row.add_child(_gear_card("hall", "Büyük salon", "6 dolap yeri daha", -1 if lab.hall else Lab.HALL_PRICE, Lab.HALL_GEN, lab, coins, flow, "Sende var"))
			column.add_child(row)
		_:
			_spare_list(lab, column, flow)
	_center_sheet()


func _shop_note(picture: String, title: String, note: String) -> Array[Container]:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _paper(Color("fffaf0"), 12))
	box.custom_minimum_size = Vector2(228, 330)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	column.add_child(_picture("ai_" + picture, 130))
	for line: Array in [[title, 26, INK], [note, 21, FADED]]:
		var text := label(line[0], line[1], line[2])
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(text)
	var space := Control.new()
	space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(space)
	box.add_child(column)
	return [box, column]


func _buy_button(text: String, enough: bool, action: Callable, main := true) -> Button:
	var buy := button(text, action, main and enough)
	buy.disabled = not enough
	buy.add_theme_color_override("font_disabled_color", FADED)
	_small(buy)
	return buy


func _lab_card(lab: Lab, coins: int, tier: int, flow: Ai) -> Control:
	var lights := Lab.LIGHTS[tier]
	var made := _shop_note("card%d" % tier, Lab.TIERS[tier], "Güç %d, %d ışık" % [Lab.POWER[tier], lights])
	if not lab.unlocked(tier):
		made[1].add_child(_buy_button("%d. modelde" % Lab.TIER_GEN[tier], false, _nothing))
		return made[0]
	made[1].add_child(_buy_button("Al, %d" % Lab.PRICES[tier], coins >= Lab.PRICES[tier], flow.buy_card.bind(tier)))
	made[1].add_child(_buy_button("Kendin yap, %d" % lab.own_price(tier), coins >= lab.own_price(tier), flow.make_own.bind(tier), false))
	return made[0]


func _gear_card(id: String, title: String, note: String, price: int, gen: int, lab: Lab, coins: int, flow: Ai, done: String) -> Control:
	var made := _shop_note(id, title, note)
	if price < 0:
		made[1].add_child(_buy_button(done, false, _nothing))
	elif lab.gen < gen:
		made[1].add_child(_buy_button("%d. modelde" % gen, false, _nothing))
	else:
		made[1].add_child(_buy_button("Al, %d" % price, coins >= price, flow.buy_gear.bind(id)))
	return made[0]


func _spare_list(lab: Lab, column: VBoxContainer, flow: Ai) -> void:
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(954, 330)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	if lab.spare.is_empty():
		list.add_child(label("Boşta kart yok. Hepsi çalışıyor.", 28, FADED))
	for i in lab.spare.size():
		var card := lab.spare[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		line.add_child(_picture("ai_card%d" % card["tier"], 64))
		var name_label := label(Lab.card_title(card), 28)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(name_label)
		line.add_child(label("Güç %s" % str(snappedf(Lab.card_power(card), 0.1)).replace(".", ",").trim_suffix(",0"), 24, FADED))
		var sell := button("Sat, %d" % lab.sell_price(card), flow.sell_card.bind(i))
		_small(sell)
		sell.custom_minimum_size.x = 150
		line.add_child(sell)
		list.add_child(line)
	scroll.add_child(list)
	column.add_child(scroll)
