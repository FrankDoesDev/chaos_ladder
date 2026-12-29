extends SceneTree
## Opens a window briefly and saves pictures of each part of the game.
## godot --path . --script res://tests/screenshots.gd -- <output folder>

var main

func _initialize() -> void:
	create_timer(20.0, true, false, true).timeout.connect(quit.bind(1))  # never hang
	run()

func snap(label: String) -> void:
	await create_timer(0.12, true, false, true).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OS.get_cmdline_user_args()[0].path_join(label + ".png"))

func run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var p = main.player
	p.bot = true
	await create_timer(0.5).timeout
	await snap("1_menu")
	main.screen = ""
	p.position = main.SMITH + Vector2(-30, 50)
	await create_timer(1.0).timeout
	await snap("2_town")
	p.position = Vector2(2250, 300)
	main.partner.position = Vector2(2200, 340)
	p.hp = 1000.0
	await create_timer(0.8).timeout
	await snap("3_field")
	p.hp = 1000.0
	p.position = Vector2(3900, 450)
	await create_timer(1.0).timeout
	main.boss.state = "windup"
	main.boss.attack = "slam"
	main.boss.timer = 0.4
	await snap("4_slam")
	main.boss.poise = 1
	main.boss.lose_poise()
	await snap("5_switch")
	p.hp = 1.0
	p.hurt_safe = 0.0
	p.state = "free"
	p.take_hit(50, main.boss, false)
	await create_timer(0.3).timeout
	await snap("6_dead")
	quit()
