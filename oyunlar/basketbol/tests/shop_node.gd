extends Node
## Shop: screenshot each category, buy an item, fail to buy with no coins, equip.
var main: Node
var f := 0
func _snap(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://shots/shop_%s.png" % n)
func _physics_process(_d: float) -> void:
	f += 1
	var s: Store = main.store
	if f == 4:
		_snap("menu")
		s.coins = 1000
		s.owned = {}
		s.equipped = Store.DEFAULTS.duplicate()
		main.hud.shop_pressed.emit()
	var cats := Store.CATEGORIES
	if f >= 10 and f < 10 + cats.size() * 10:
		var k := (f - 10) / 10
		if (f - 10) % 10 == 0:
			main.hud.shop._cat = cats[k][0]
			main.hud.shop.refresh()
		if (f - 10) % 10 == 6:
			_snap("%d_%s" % [k, cats[k][0]])
	if f == 80:
		main.hud.shop._cat = "jersey"
		main.hud.shop._on_item("js_crimson")
		main.hud.shop._on_item("sh_gold")
		main.hud.shop._on_item("mv_spin")
		print("after buys coins=", s.coins, " owned=", s.owned.keys(), " eq=", s.equipped)
		s.coins = 10
		main.hud.shop._on_item("gc_huss")
		print("poor buy owned huss? ", s.is_owned("gc_huss"), " moves=", s.moves())
	if f == 90:
		_snap("bought")
	if f == 95:
		main.hud.shop.visible = false
		main.hud._on_play()
	if f == 130:
		print("player moves=", main.player.moves)
		_snap("ingame_kit")
		get_tree().quit()
