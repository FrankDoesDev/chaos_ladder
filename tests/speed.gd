extends SceneTree
## How long a frame takes, and what a floor costs to build. Uncapped frames in a real window:
## godot --disable-vsync --path . --script res://tests/speed.gd
var game
func _initialize() -> void:
	create_timer(40.0).timeout.connect(quit.bind(1))
	run()
func average(label: String, n := 150) -> void:
	for i in 20: await process_frame
	var t := Time.get_ticks_usec()
	var p := 0.0
	var h := 0.0
	for i in n:
		await process_frame
		p += Performance.get_monitor(Performance.TIME_PROCESS)
		h += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
	print("%s: %.1f ms a frame, process %.2f, physics step %.2f, draws %d, nodes %d" % [label, (Time.get_ticks_usec() - t) / 1000.0 / n, p * 1000 / n, h * 1000 / n, Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
func run() -> void:
	load("res://scripts/save.gd").path = "user://test_speed.json"
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start_run("swordsman")
	game.player.bot = true
	for i in 3:
		game.floor_number = 5 + i * 3
		var t := Time.get_ticks_msec()
		game.load_floor()
		print("floor %d built in %d ms, %d rooms" % [game.floor_number, Time.get_ticks_msec() - t, game.arena.rooms.size()])
	await average("still")
	game.hud.visible = false
	await average("no hud")
	game.hud.visible = true
	var r: Dictionary = game.arena.rooms.filter(func(x): return x.kind == "fight")[0]
	game.player.position = game.arena.free_spot(0, r.center, r)
	r.state = "done"
	game.player.hurt_safe = 999.0
	for i in 14: game.spawn_enemy(["husk", "hexer", "skitter", "brute"][i % 4], game.arena.free_spot(5, r.center, r))
	await average("14 enemies")
	DirAccess.remove_absolute("user://test_speed.json")
	quit()
