extends SceneTree
## Do the chests flicker? Every chest from many sides, each time in two frames a hair apart: no patch
## may change its color. Usage: godot --path . --resolution 1280x720 --script res://tests/chests.gd
func _init() -> void: run()
func run() -> void:
	create_timer(50.0).timeout.connect(quit.bind(1))
	load("res://scripts/save.gd").path = "user://test_chests.json"
	var Look = load("res://scripts/look.gd")
	var worst := 0
	for i in 2: await process_frame
	var world := Node3D.new(); root.add_child(world)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.6, 0); world.add_child(sun)
	var cam := Camera3D.new(); world.add_child(cam); cam.make_current()
	for rank in 3:
		var chest: Node3D = Look.box_chest(rank); world.add_child(chest)
		for open in 2:
			if open: chest.get_node("Lid").rotation.x = 1.9
			for far in [2.5, 9.0]:
				for i in 10:
					var a := i * TAU / 10.0 + 0.1
					var shots := []
					for k in 2:
						cam.look_at_from_position(Vector3(sin(a + k * 0.0004), 0.45, cos(a + k * 0.0004)) * far, Vector3(0, 0.45, 0))
						await process_frame; await RenderingServer.frame_post_draw
						shots.append(root.get_texture().get_image())
					var bad := 0
					for y in range(1, 719, 2):
						for x in range(300, 980, 2):
							var gap: Color = shots[0].get_pixel(x, y) - shots[1].get_pixel(x, y)
							if absf(gap.r) + absf(gap.g) + absf(gap.b) < 0.25: continue
							# An edge that moved is one pixel wide; flicker fills patches.
							var side: Color = shots[0].get_pixel(x + 1, y + 1) - shots[1].get_pixel(x + 1, y + 1)
							var back: Color = shots[0].get_pixel(x - 1, y - 1) - shots[1].get_pixel(x - 1, y - 1)
							if absf(side.r) + absf(side.g) + absf(side.b) > 0.25 and absf(back.r) + absf(back.g) + absf(back.b) > 0.25: bad += 1
					worst = maxi(worst, bad)
					if bad > 12: print("FAIL  chest %d open %d from %.1f m, side %d: %d" % [rank, open, far, i, bad])
		chest.queue_free()
	print("RESULT chests: worst view has %d flickering spots" % worst)
	quit()
