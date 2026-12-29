extends SceneTree
## Pictures of corners, doorways and corridors, to look for flicker. Two frames a hair apart
## are compared, so that shimmer shows up as a number.
## Usage: godot --path . --resolution 1280x720 --script res://tests/closeups.gd -- <folder> [seed]
func _init() -> void: run()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[1]) if args.size() > 1 else 5)
	create_timer(50.0).timeout.connect(quit.bind(1))
	load("res://scripts/save.gd").path = "user://test_closeups.json"
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 3: await process_frame
	game.start_run("swordsman")
	game.player.bot = true
	game.hud.visible = false
	for n in 8:
		game.floor_number = n + 1
		game.region = (n + 7) % 8
		game.load_floor()
		game.player.arm.visible = false; game.player.off_arm.visible = false
		var a = game.arena
		var p = game.player
		var h: Dictionary = a.halls[n % a.halls.size()]
		var r: Dictionary = a.rooms[h.a]
		var way: Vector3 = ((h.to - h.from) * Vector3(1, 0, 1)).normalized()
		var spots := [[r.center + Vector3(0.5, 0.05, 0.5), h.from + way.cross(Vector3.UP) * 5 + Vector3.UP * 2.5], [h.from - way * 5 + way.cross(Vector3.UP) * 3 + Vector3.UP * 0.05, h.from + Vector3.UP * 2.5], [h.from + way * 1.5 + Vector3.UP * 0.05, h.to + Vector3.UP * 2]]
		for k in 3:
			p.position = spots[k][0]; p.velocity = Vector3.ZERO
			var gap: Vector3 = spots[k][1] - (p.position + Vector3.UP * 1.62)
			p.rotation.y = atan2(-gap.x, -gap.z)
			p.head.rotation.x = atan2(gap.y, Vector2(gap.x, gap.z).length())
			game.set_mode("sheet"); game.menus.visible = false
			for i in 12: await process_frame
			var one := root.get_texture().get_image()
			p.rotation.y += 0.0003
			for i in 2: await process_frame
			var two := root.get_texture().get_image()
			one.save_png("%s/c%d_%d.png" % [args[0], n, k])
			var bad := 0
			var spark := Image.create_empty(one.get_width(), one.get_height(), false, Image.FORMAT_L8)
			for y in range(0, one.get_height(), 2):
				for x in range(0, one.get_width(), 2):
					var c := one.get_pixel(x, y); var d := two.get_pixel(x, y)
					var diff := absf(c.r - d.r) + absf(c.g - d.g) + absf(c.b - d.b)
					if diff > 0.35: bad += 1; spark.fill_rect(Rect2i(x - 1, y - 1, 3, 3), Color.WHITE)
			spark.save_png("%s/d%d_%d.png" % [args[0], n, k])
			print("SHIMMER %d_%d %d" % [n, k, bad])
			game.set_mode("play")
	print("RESULT closeups done")
	quit()
