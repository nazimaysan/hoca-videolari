extends Node
## Simulated finger taps on the SKILL button: tap = crossover, hold = spin.
var main: Node
var f := 0
var seen := {}
func _touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 3
	e.position = pos
	e.pressed = pressed
	main.hud._input(e)
func _physics_process(_d: float) -> void:
	f += 1
	var p: Player = main.player
	if f == 5:
		main._on_start("shootaround", 1, false)
		main.hud._menu.visible = false
	var c: Vector2 = main.hud.skill_rect().c
	if f == 29: print("pre: menu=", main.hud.menu_open(), " ball=", p.has_ball, " state=", p.state, " playing=", main._playing, " c=", c)
	if f == 30: _touch(c, true)
	if f == 33: _touch(c, false)
	if f == 80: _touch(c, true)
	if f == 120: _touch(c, false)
	if p.state == Player.State.SKILL:
		seen[p.skill] = true
	if f == 200:
		print("skill test: seen=", seen.keys())
		get_tree().quit()
