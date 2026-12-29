extends SceneTree
## Sends real key and mouse events and checks that the game responds.
## godot --headless --fixed-fps 60 --path . --script res://tests/input.gd

var main
var fails := 0
var passes := 0

func _initialize() -> void:
	create_timer(20.0).timeout.connect(quit.bind(1))  # never hang
	run()

func check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if ok: passes += 1
	else: fails += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func tap(code: Key) -> void:
	key(code, true)
	await frames(3)
	key(code, false)
	await frames(1)

func mouse(button: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = button
	e.pressed = down
	Input.parse_input_event(e)

func run() -> void:
	change_scene_to_file("res://main.tscn")
	await frames(3)
	main = current_scene
	var p = main.player
	await tap(KEY_TAB)
	check(main.screen == "", "Tab closes the menu")
	var x: float = p.position.x
	key(KEY_D, true)
	await frames(20)
	key(KEY_D, false)
	check(p.position.x > x + 40, "D moves right")
	await tap(KEY_SPACE)
	check(p.state == "dash", "Space dashes")
	await frames(30)
	await tap(KEY_F)
	check(p.parry_time > 0.0, "F parries")
	mouse(MOUSE_BUTTON_LEFT, true)
	await frames(3)
	mouse(MOUSE_BUTTON_LEFT, false)
	check(p.state == "swing", "left click attacks")
	await frames(40)
	mouse(MOUSE_BUTTON_RIGHT, true)
	await frames(37)
	mouse(MOUSE_BUTTON_RIGHT, false)
	await frames(3)
	check(main.stats.perfects == 1, "right click hold and release makes a perfect skill")
	await frames(30)
	p.hp = 20.0
	await tap(KEY_Q)
	check(p.state == "drink" and p.potions == 1, "Q drinks")
	await frames(60)
	p.position = main.SMITH + Vector2(0, 40)
	await tap(KEY_1)
	check(p.potions == 2, "1 buys a potion")
	var g = main.spawn("guard", Vector2(1450, 500), main.FIELD)
	p.position = Vector2(1400, 500)
	g.lose_poise()
	await tap(KEY_E)
	check(main.stats.switches == 1, "E switches")
	p.hurt_safe = 0.0
	p.parry_time = 0.0
	p.state = "free"
	p.take_hit(9999, g, false)
	await tap(KEY_R)
	await frames(5)
	check(current_scene != null and current_scene != main and current_scene.player.hp == 100.0, "R starts a new life")
	print("RESULT: %d passed, %d failed" % [passes, fails])
	quit(1 if fails > 0 or passes < 10 else 0)
