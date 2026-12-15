extends Node
## Portrait phone screenshots: menu, shootaround, match, shop.
var main: Node
var f := 0
func _snap(n: String) -> void:
	get_viewport().get_texture().get_image().save_png("user://shots/portrait_%s.png" % n)
func _physics_process(_d: float) -> void:
	f += 1
	if f == 10: _snap("menu")
	if f == 12: main.hud._on_play()
	if f == 60: _snap("shootaround")
	if f == 62: main.player.shoot_pressed(true)
	if f == 80: _snap("meter")
	if f == 81: main.player.shoot_released()
	if f == 140:
		main._go_menu()
		main.hud._sel_mode = "match"
		main.hud._on_play()
	if f == 220: _snap("match")
	if f == 222:
		main._go_menu()
		main.hud.shop_pressed.emit()
	if f == 240:
		_snap("shop")
		get_tree().quit()
