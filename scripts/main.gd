extends Node2D
## Floor 1 graybox: builds the world and holds the run's state.

const Player := preload("res://scripts/player.gd")
const Partner := preload("res://scripts/partner.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Townsfolk := preload("res://scripts/townsfolk.gd")
const Fx := preload("res://scripts/fx.gd")
const Hud := preload("res://scripts/hud.gd")

const TOWN := Rect2(0, 0, 1000, 900)
const FIELD := Rect2(1200, -200, 2000, 1300)
const BOSS_ROOM := Rect2(3500, 0, 1000, 900)
const PATHS := [Rect2(940, 380, 320, 140), Rect2(3140, 380, 420, 140)]
const BOSS_DOOR := Rect2(3440, 380, 40, 140)
const BLOCKS := [  # buildings, then rocks
	Rect2(120, 100, 220, 140), Rect2(620, 90, 240, 150), Rect2(140, 640, 200, 150), Rect2(640, 660, 200, 140),
	Rect2(1600, 100, 120, 90), Rect2(2050, 620, 150, 110), Rect2(2500, 60, 100, 160), Rect2(1750, 860, 180, 70), Rect2(2800, 780, 110, 110),
]
const SMITH := Vector2(740, 275)
const SPAWNS := [
	["boar", Vector2(1480, 300)], ["boar", Vector2(1500, 720)], ["boar", Vector2(1850, 380)], ["boar", Vector2(1900, 0)], ["boar", Vector2(2000, 960)],
	["guard", Vector2(2300, 250)], ["guard", Vector2(2380, 800)], ["guard", Vector2(2750, 450)], ["guard", Vector2(2900, 100)],
]
const RESPAWN_TIME := 15.0
const POTION_COST := 25
const BOSS_LEVEL := 4  # recommended, not enforced

const NAMES := ["Mirelle", "Toma_77", "Bracken", "Ysolde", "KettleKnight", "Orrin"]
const SMALL_TALK := [
	"anyone selling boar hides?", "still no log out button. day 31.", "LF1M for the Warden, need a parry",
	"don't fight the Warden under level 4. please.", "the bread here actually tastes like bread",
	"red circle means MOVE", "my partner switched in and saved my life today", "how many floors does this thing even have",
]
const REACTIONS := {
	"level": ["grats!", "gz", "leveling fast, nice"],
	"boss": ["someone just went into the boss room...", "good luck in there"],
	"clear": ["THE WARDEN IS DOWN", "FLOOR 2 IS OPEN!!", "who did it?? who cleared it??"],
	"death": ["...another name crossed out.", "rest easy."],
}

var player
var partner
var fx
var hud
var camera: Camera2D
var boss = null
var enemies := []
var respawns := []
var chat := []
var stats := {time = 0.0, kills = 0, parries = 0, switches = 0, perfects = 0}
var screen := "menu"  # "", menu, dead, clear
var killer := ""
var door_shut := false
var shake := 0.0
var chat_timer := 4.0
var slow_until := 0

func _ready() -> void:
	randomize()
	add_inputs()
	Engine.time_scale = 1.0
	for i in NAMES.size():
		var t = add_actor(Townsfolk, Vector2(200 + i * 110, 450 + (i % 3) * 50))
		t.title = NAMES[i]
		t.color = Color.from_hsv(i / 6.0, 0.25, 0.6)
	for s in SPAWNS:
		spawn(s[0], s[1], FIELD)
	partner = add_actor(Partner, Vector2(440, 500))
	player = add_actor(Player, Vector2(500, 450))
	fx = Fx.new()
	add_child(fx)
	camera = Camera2D.new()
	add_child(camera)
	camera.position = player.position
	camera.make_current()
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(hud)
	say("Wren", "Ready? Parry, then call the switch. I'll be right there.")

func add_inputs() -> void:
	var keys := {left = KEY_A, right = KEY_D, up = KEY_W, down = KEY_S, dash = KEY_SPACE, parry = KEY_F,
		switch = KEY_E, potion = KEY_Q, menu = KEY_TAB, buy_1 = KEY_1, buy_2 = KEY_2, restart = KEY_R,
		town = KEY_T, cheat_level = KEY_F2, cheat_boss = KEY_F3}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var e := InputEventKey.new()
			e.physical_keycode = keys[action]
			InputMap.action_add_event(action, e)
	var buttons := {attack = MOUSE_BUTTON_LEFT, skill = MOUSE_BUTTON_RIGHT}
	for action in buttons:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
			var e := InputEventMouseButton.new()
			e.button_index = buttons[action]
			InputMap.action_add_event(action, e)

func add_actor(script: Script, at: Vector2):
	var a = script.new()
	a.main = self
	a.position = at
	add_child(a)
	return a

func spawn(kind: String, at: Vector2, zone: Rect2):
	var e = Enemy.new()
	e.main = self
	e.setup(kind, at, zone)
	add_child(e)
	if fx != null:
		move_child(fx, -1)
	enemies.append(e)
	return e

func active() -> bool:
	return screen == ""

func walkable(p: Vector2, r: float) -> bool:
	for b in BLOCKS:
		if b.grow(r).has_point(p):
			return false
	if door_shut and BOSS_DOOR.grow(r).has_point(p):
		return false
	for area in [TOWN, FIELD, BOSS_ROOM] + PATHS:
		if area.grow(-r).has_point(p):
			return true
	return false

func _process(dt: float) -> void:
	# Hit-stop ends on real time, because game time is what it slows down.
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= slow_until:
		Engine.time_scale = 1.0
	shake = move_toward(shake, 0.0, 40.0 * dt)
	camera.position = camera.position.lerp(player.position, minf(1.0, 9.0 * dt))
	camera.offset = Vector2(randf_range(-shake, shake), randf_range(-shake, shake))
	queue_redraw()

func _physics_process(dt: float) -> void:
	read_buttons()
	if not active():
		return
	stats.time += dt
	if TOWN.has_point(player.position):
		player.hp = minf(player.max_hp, player.hp + 12.0 * dt)
	if not door_shut and BOSS_ROOM.grow(-60).has_point(player.position):
		start_boss()
	for r in respawns.duplicate():
		r.time -= dt
		if r.time <= 0.0 and r.at.distance_to(player.position) > 500:
			respawns.erase(r)
			spawn(r.kind, r.at, FIELD)
	chat_timer -= dt
	if chat_timer <= 0.0:
		chat_timer = randf_range(9.0, 18.0)
		say(NAMES.pick_random(), SMALL_TALK.pick_random())

func read_buttons() -> void:
	if Input.is_action_just_pressed("menu") and screen in ["", "menu"]:
		screen = "menu" if screen == "" else ""
	if screen in ["dead", "clear"] and Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
	if screen == "dead" and Input.is_action_just_pressed("town"):
		return_to_town()
	if active():
		if Input.is_action_just_pressed("buy_1"): buy_potion()
		if Input.is_action_just_pressed("buy_2"): sharpen()
		if Input.is_action_just_pressed("cheat_level"): player.level_up()
		if Input.is_action_just_pressed("cheat_boss") and not door_shut:
			player.position = Vector2(3300, 450)
			partner.position = Vector2(3260, 470)

func objective() -> String:
	if boss != null:
		return "Defeat the Hollow Warden"
	if player.level < BOSS_LEVEL:
		return "Hunt in the field to the east (boss: level %d advised)" % BOSS_LEVEL
	return "Enter the boss room at the far east. The door locks behind you."

# --- Combat helpers ---

func hit_enemies(from: Vector2, dir: Vector2, reach: float, half_angle: float, damage: float, breaks_poise: bool) -> int:
	var hits := 0
	for e in enemies.duplicate():
		var gap: Vector2 = e.position - from
		# Touching enemies always count, whatever the angle.
		if gap.length() < reach + e.radius and (absf(dir.angle_to(gap)) < half_angle or gap.length() < e.radius + 18):
			e.take_damage(damage, breaks_poise)
			hits += 1
	if hits > 0:
		impact(3.0, 0.03)
	return hits

func nearest_enemy(from: Vector2, limit: float):
	var best = null
	for e in enemies:
		var d: float = e.position.distance_to(from)
		if d < limit:
			limit = d
			best = e
	return best

func impact(strength: float, stop_seconds: float) -> void:
	shake = maxf(shake, strength)
	if stop_seconds > 0.0 and DisplayServer.get_name() != "headless":
		Engine.time_scale = 0.05
		slow_until = Time.get_ticks_msec() + int(stop_seconds * 1000)

func enemy_died(e) -> void:
	enemies.erase(e)
	e.queue_free()
	stats.kills += 1
	fx.ring(e.position, e.radius * 2, Color.LIGHT_SKY_BLUE)
	player.gain(e.info.xp, e.info.col)
	if e == boss:
		boss = null
		door_shut = false
		screen = "clear"
		crowd_reacts("clear")
	elif e.zone == FIELD:
		respawns.append({kind = e.kind, at = e.home, time = RESPAWN_TIME})

# --- Boss, death ---

func start_boss() -> void:
	door_shut = true
	partner.position = player.position + Vector2(0, 40)
	boss = spawn("boss", BOSS_ROOM.get_center() + Vector2(200, 0), BOSS_ROOM)
	boss.state = "rest"
	boss.timer = 1.2
	crowd_reacts("boss")

func boss_enraged() -> void:
	say("Wren", "It's getting faster! Watch the guards!")
	for y in [150, 750]:
		spawn("guard", Vector2(4300, y), BOSS_ROOM)

func player_died(by: String) -> void:
	killer = by
	screen = "dead"
	crowd_reacts("death")

func return_to_town() -> void:
	for e in enemies.duplicate():
		if e.zone == BOSS_ROOM:
			enemies.erase(e)
			e.queue_free()
	boss = null
	door_shut = false
	player.position = Vector2(500, 450)
	player.hp = player.max_hp
	player.state = "free"
	partner.position = Vector2(440, 500)
	partner.aggro = 0.0
	screen = ""

# --- Town ---

func near_smith() -> bool:
	return player.position.distance_to(SMITH) < 90

func sharpen_cost() -> int:
	return 60 + player.sword_bonus * 10

func buy_potion() -> bool:
	if not near_smith() or player.col < POTION_COST:
		return false
	player.col -= POTION_COST
	player.potions += 1
	return true

func sharpen() -> bool:
	if not near_smith() or player.col < sharpen_cost():
		return false
	player.col -= sharpen_cost()
	player.sword_bonus += 4
	fx.text(player.position, "Attack +4", Color.YELLOW)
	return true

func say(who: String, words: String) -> void:
	chat.append({who = who, words = words})
	if chat.size() > 6:
		chat.pop_front()

func crowd_reacts(event: String) -> void:
	say(NAMES.pick_random(), REACTIONS[event].pick_random())

# --- World drawing ---

func _draw() -> void:
	for p in PATHS:
		draw_rect(p, Color(0.27, 0.27, 0.27))
	draw_rect(TOWN, Color(0.3, 0.32, 0.36))
	draw_rect(FIELD, Color(0.2, 0.26, 0.21))
	draw_rect(BOSS_ROOM, Color(0.25, 0.19, 0.22))
	for area in [TOWN, FIELD, BOSS_ROOM]:  # grid, so that movement is readable
		for x in range(int(area.position.x), int(area.end.x), 100):
			draw_line(Vector2(x, area.position.y), Vector2(x, area.end.y), Color(1, 1, 1, 0.04), 2)
		for y in range(int(area.position.y), int(area.end.y), 100):
			draw_line(Vector2(area.position.x, y), Vector2(area.end.x, y), Color(1, 1, 1, 0.04), 2)
	for b in BLOCKS:
		draw_rect(b, Color(0.45, 0.45, 0.48))
		draw_rect(b, Color(0.15, 0.15, 0.17), false, 3)
	draw_rect(BOSS_DOOR, Color.DARK_RED if door_shut else Color(0.6, 0.2, 0.2, 0.25))
	draw_circle(SMITH, 18, Color.GOLDENROD)
	sign_text(SMITH + Vector2(0, -26), "Smith", 14)
	sign_text(Vector2(500, 40), "SAFE ZONE", 22)
	sign_text(Vector2(1100, 370), "Field  >", 18)
	sign_text(Vector2(3330, 370), "BOSS  >   Level %d advised" % BOSS_LEVEL, 18)

func sign_text(at: Vector2, words: String, size_px: int) -> void:
	draw_string(ThemeDB.fallback_font, at - Vector2(150, 0), words, HORIZONTAL_ALIGNMENT_CENTER, 300, size_px, Color(1, 1, 1, 0.75))
