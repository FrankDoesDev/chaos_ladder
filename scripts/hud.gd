extends Control

const CONTROLS := [
	"WASD  move          Mouse  aim",
	"Left click  attack (3-hit combo)",
	"Hold right click  sword skill: let go when the ring turns bright cyan",
	"F  parry orange attacks          Space  dash (red attacks can't be parried)",
	"E  SWITCH with Wren while an enemy is staggered",
	"Q  drink potion          1 / 2  buy at the smith          Tab  menu",
	"Testing:  F2 gain a level     F3 jump to the boss door",
]

var main

func _process(_dt: float) -> void:
	queue_redraw()

func write(at: Vector2, words: String, size_px := 16, color := Color.WHITE) -> void:
	draw_string_outline(ThemeDB.fallback_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0, 0, 0, 0.8))
	draw_string(ThemeDB.fallback_font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, color)

func centered(y: float, words: String, size_px: int, color := Color.WHITE) -> void:
	var w := ThemeDB.fallback_font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	write(Vector2((size.x - w) / 2, y), words, size_px, color)

func bar(at: Vector2, width: float, height: float, part: float, color: Color) -> void:
	draw_rect(Rect2(at, Vector2(width, height)), Color(0, 0, 0, 0.65))
	draw_rect(Rect2(at, Vector2(width * clampf(part, 0, 1), height)), color)

func _draw() -> void:
	var p = main.player
	var health: float = p.hp / p.max_hp
	bar(Vector2(20, 20), 300, 20, health, Color.LIME_GREEN if health > 0.5 else (Color.GOLD if health > 0.25 else Color.RED))
	write(Vector2(28, 36), "HP %d / %d" % [ceili(p.hp), int(p.max_hp)], 14)
	bar(Vector2(20, 44), 240, 9, p.stamina / 100.0, Color.DEEP_SKY_BLUE)
	bar(Vector2(20, 57), 240, 5, float(p.xp) / p.xp_needed(), Color.YELLOW)
	write(Vector2(20, 84), "Lv %d    Attack %d    %d col    Potions %d" % [p.level, p.attack_power(), p.col, p.potions])
	write(Vector2(20, 110), main.objective(), 15, Color.LIGHT_GOLDENROD)

	for i in main.chat.size():
		var line: Dictionary = main.chat[i]
		write(Vector2(20, size.y - 24 - 21 * (main.chat.size() - 1 - i)), "[%s] %s" % [line.who, line.words], 14, Color(0.8, 0.95, 0.85))

	if main.boss != null:
		centered(38, main.boss.title, 20)
		bar(Vector2(size.x / 2 - 260, 48), 520, 16, main.boss.hp / main.boss.max_hp, Color.CRIMSON)

	if main.partner.switch_target() != null:
		centered(size.y * 0.7, "E  -  SWITCH!", 34, Color.ORANGE)
	elif main.near_smith():
		centered(size.y * 0.7, "1  Potion (%d col)      2  Sharpen sword, +4 attack (%d col)" % [main.POTION_COST, main.sharpen_cost()], 20)

	match main.screen:
		"menu":
			shade()
			centered(120, "MENU", 36)
			for i in CONTROLS.size():
				centered(190 + i * 34, CONTROLS[i], 18)
			centered(480, "Log Out   (unavailable)", 22, Color.DIM_GRAY)
			centered(540, "Tab to continue", 18, Color.LIGHT_GOLDENROD)
		"dead":
			shade()
			centered(200, "YOU DIED", 56, Color.TOMATO)
			centered(250, "Killed by %s" % main.killer, 20)
			run_stats(310)
			centered(500, "R  -  New life (start over)", 22)
			centered(536, "T  -  Return to town, keep everything (for testing)", 16, Color.GRAY)
		"clear":
			shade()
			centered(200, "FLOOR 1 CLEARED", 56, Color.GOLD)
			run_stats(280)
			centered(500, "R  -  Start again", 22)

func shade() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.78))

func run_stats(y: float) -> void:
	var s: Dictionary = main.stats
	centered(y, "Time %d:%02d      Level %d" % [int(s.time) / 60, int(s.time) % 60, main.player.level], 20)
	centered(y + 34, "Kills %d     Parries %d     Switches %d     Perfect skills %d" % [s.kills, s.parries, s.switches, s.perfects], 20)
