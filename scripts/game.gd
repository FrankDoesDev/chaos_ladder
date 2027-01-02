extends Node3D
## Runs the climb: floors, rooms, loot, relic effects, death, and what carries over.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Save := preload("res://scripts/save.gd")
const Settings := preload("res://scripts/settings.gd")
const Music := preload("res://scripts/music.gd")
const Player := preload("res://scripts/player.gd")
const Enemy := preload("res://scripts/enemy.gd")
const Summon := preload("res://scripts/summon.gd")
const Shot := preload("res://scripts/shot.gd")
const Shockwave := preload("res://scripts/shockwave.gd")
const Pickup := preload("res://scripts/pickup.gd")
const Arena := preload("res://scripts/arena.gd")
const Hud := preload("res://scripts/hud.gd")
const Menus := preload("res://scripts/menus.gd")
const Zone := preload("res://scripts/zone.gd")
const Thumbs := preload("res://scripts/thumbs.gd")
const Foot := preload("res://scripts/foot.gd")
const Pace := preload("res://scripts/curve.gd")
const Wild := preload("res://scripts/wild.gd")
const Events := preload("res://scripts/events.gd")
const Feats := preload("res://scripts/feats.gd")
const Secrets := preload("res://scripts/secrets.gd")
const Threats := preload("res://scripts/threats.gd")
const Rooms := preload("res://scripts/rooms.gd")

const MENUS := ["title", "files", "setup", "hub"]  # outside a climb
const RUN_FACTS := ["floor_number", "changes", "danger", "prize", "scars", "omen", "gifts_of_run", "score", "nerve", "climbed", "hatching", "last_boss", "next_grim", "endless", "won", "pains", "mood", "missed", "region", "kills", "parries", "reflects", "run_time", "art_start", "secret_state", "threat_state"]
const RUN_KIT := ["gear", "bag", "relics", "runes", "powers", "book", "hp", "wounds", "mana", "flasks", "gold"]

var mode := "title"  # one of MENUS, or play, boon, forge, event, sheet, dead
var save
var settings
var music
var foot = null      # what you see behind the menus
var fx
var hud
var menus
var sky: Environment
var sun: DirectionalLight3D
var hub_camera: Camera3D

var player = null
var world: Node3D = null
var arena
var enemies := []
var summons := []
var pickups := []
var shots := []
var boss = null
var focus = null

var floor_number := 0  # in the endless climb it starts again at 1
var endless := false
var pains := []        # curses the endless climb has laid on you for good
var won := false       # you have beaten what waits on the roof
var changes := []
var danger := 0        # of the ladder that led here, 0 to 3
var prize := "none"    # what it promised, see wild.gd
var scars := []        # these stay for the whole climb
var omen := "o_clear"
var gifts_of_run := {} # stats that strangers and fountains gave you
var score := 0.0
var nerve := 1.0       # multiplies your score. Dangerous ladders raise it
var climbed := 0       # floors climbed: a leap counts once
var hatching := 0      # floors you have carried the strange egg
var last_boss := ""
var delayed_news := ""  # said once the next floor has begun
var next_grim := false # the next ladders are worse than usual
var next_ladder := {}
var deep = Secrets.new()    # what opens to you every five floors
var dread = Threats.new()   # and what the tower sends in return
var secret_state := {}:     # both are saved with the climb
	set(v): secret_state = v; deep.state = v
var threat_state := {}:
	set(v): threat_state = v; dread.state = v
var stranger = null    # the event you stand before
var spins := 0
var owed := 0          # relics due once an ambush is over
var prowl_wait := 40.0
var prowls := 0
var sun_kills := 0
var beaten := false    # this climb has passed your best score
var boon_offer := []
var room = null        # the room you are locked in, see arena.gd
var region := 0
var roof := false      # you stand on it
var next_group := 1
var rebuilds := 0  # floors thrown away because a room or a large corner was cut off
var dragon_wait := 8.0
var thunder_wait := 0.8
var star_kills := 0
var sky_skin: ShaderMaterial
var wave_wait := 0.0
var cleared := false
var delayed := []  # {time, run}: stops while paused, unlike scene timers
var kills := 0
var parries := 0
var reflects := 0
var run_time := 0.0
var killed_by := ""
var earned := 0
var art_start := {}
var reactions_seen := {}
var slow_until := 0

func _ready() -> void:
	randomize()
	deep.game = self
	dread.game = self
	add_inputs()
	Engine.time_scale = 1.0
	Save.adopt()
	settings = Settings.new()
	save = Save.new(maxi(1, Save.latest()))
	fx = Fx.new()
	add_child(fx)
	sky = Environment.new()
	sky_skin = ShaderMaterial.new()
	sky_skin.shader = load("res://shaders/sky.gdshader")
	sky.background_mode = Environment.BG_SKY
	sky.sky = Sky.new()
	sky.sky.sky_material = sky_skin
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	sky.glow_enabled = true
	sky.glow_intensity = 0.35
	sky.glow_hdr_threshold = 1.1
	sky.fog_enabled = true
	var we := WorldEnvironment.new()
	we.environment = sky
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 34, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 70.0
	add_child(sun)
	hub_camera = Camera3D.new()
	hub_camera.fov = 60
	add_child(hub_camera)
	Fx.add_ink(hub_camera)
	add_child(Thumbs.new())
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.game = self
	layer.add_child(hud)
	menus = Menus.new()
	menus.game = self
	layer.add_child(menus)
	go_to_hub("title")
	music = Music.new()
	music.game = self
	add_child(music)

func add_inputs() -> void:
	var keys := {left = KEY_A, right = KEY_D, forward = KEY_W, back = KEY_S, jump = KEY_SPACE, dash = KEY_SHIFT, sprint = KEY_CTRL,
		power_1 = KEY_Q, power_2 = KEY_E, power_3 = KEY_X, power_4 = KEY_C, view = KEY_V, map = KEY_M, interact = KEY_F, interact_2 = KEY_G, flask = KEY_R, sheet = KEY_TAB, menu = KEY_ESCAPE, domain = KEY_T}
	var mouse := {attack = MOUSE_BUTTON_LEFT, guard = MOUSE_BUTTON_RIGHT}
	var pad := {sprint = JOY_BUTTON_LEFT_STICK, jump = JOY_BUTTON_A, dash = JOY_BUTTON_B, interact = JOY_BUTTON_X, flask = JOY_BUTTON_Y,
		power_1 = JOY_BUTTON_LEFT_SHOULDER, power_2 = JOY_BUTTON_RIGHT_SHOULDER, interact_2 = JOY_BUTTON_DPAD_UP, power_3 = JOY_BUTTON_DPAD_LEFT, power_4 = JOY_BUTTON_DPAD_RIGHT, map = JOY_BUTTON_DPAD_DOWN, view = JOY_BUTTON_RIGHT_STICK,
		sheet = JOY_BUTTON_BACK, menu = JOY_BUTTON_START}
	var sticks := {left = [JOY_AXIS_LEFT_X, -1], right = [JOY_AXIS_LEFT_X, 1], forward = [JOY_AXIS_LEFT_Y, -1], back = [JOY_AXIS_LEFT_Y, 1],
		look_left = [JOY_AXIS_RIGHT_X, -1], look_right = [JOY_AXIS_RIGHT_X, 1], look_up = [JOY_AXIS_RIGHT_Y, -1], look_down = [JOY_AXIS_RIGHT_Y, 1],
		attack = [JOY_AXIS_TRIGGER_RIGHT, 1], guard = [JOY_AXIS_TRIGGER_LEFT, 1]}
	if InputMap.has_action("attack"):
		return
	for a in keys:
		var e := InputEventKey.new()
		e.physical_keycode = keys[a]
		bind(a, e)
	for a in mouse:
		var e := InputEventMouseButton.new()
		e.button_index = mouse[a]
		bind(a, e)
	for a in pad:
		var e := InputEventJoypadButton.new()
		e.button_index = pad[a]
		bind(a, e)
	for a in sticks:
		var e := InputEventJoypadMotion.new()
		e.axis = sticks[a][0]
		e.axis_value = sticks[a][1]
		bind(a, e)
	for a in ["attack", "guard"]:
		InputMap.action_set_deadzone(a, 0.35)
	# Godot's menus have no controller confirm button, and listen to pad 0 only.
	var confirm := InputEventJoypadButton.new()
	confirm.button_index = JOY_BUTTON_A
	bind("ui_accept", confirm)
	for a in ["ui_left", "ui_right", "ui_up", "ui_down"]:
		for e in InputMap.action_get_events(a):
			if e is InputEventJoypadButton or e is InputEventJoypadMotion: e.device = -1
	var steps := {ui_up = KEY_W, ui_down = KEY_S, ui_left = KEY_A, ui_right = KEY_D}
	for a in steps:
		var e := InputEventKey.new()
		e.physical_keycode = steps[a]
		bind(a, e)
	Input.joy_connection_changed.connect(_on_pad_changed)

func bind(action: String, event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.2)
	event.device = -1  # any keyboard, mouse or controller
	InputMap.action_add_event(action, event)

func _on_pad_changed(_device: int, connected: bool) -> void:
	if not connected and hud.pad and mode == "play":
		set_mode("sheet")

func rumble(weak: float, strong: float, seconds: float) -> void:
	if hud.pad:
		Input.start_joy_vibration(hud.pad_device, weak, strong, seconds)

func playing() -> bool:
	return mode == "play"

func set_mode(new_mode: String) -> void:
	mode = new_mode
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if mode == "play" else Input.MOUSE_MODE_VISIBLE
	hud.visible = mode == "play"
	menus.show_page(mode)

func _notification(what: int) -> void:
	# Alt-tabbing away pauses the fight.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and mode == "play" and player != null and not player.bot:
		set_mode("sheet")
	if what == NOTIFICATION_WM_CLOSE_REQUEST and save != null and Save.exists(save.slot): save.write()

# --- Hub and runs ---

func new_world(boss_floor: bool, hub := false) -> void:
	if world != null:
		world.queue_free()
	enemies = []
	summons = []
	pickups = []
	shots = []
	delayed = []
	boss = null
	focus = null
	room = null
	# A different part of the tower every floor.
	region = pick_region()
	roof = boss_floor and not hub and is_roof()
	world = Node3D.new()
	add_child(world)
	var dark := change("w_dark") > 0
	for attempt in 6:
		if arena != null and is_instance_valid(arena): arena.queue_free()
		Rooms.resting = attempt > 2   # a room laid out by hand may block the way. Then do without
		arena = Arena.new()
		arena.fx = fx
		world.add_child(arena)
		arena.gifts = gifts
		arena.game = self
		arena.secret = not hub and change("w_nomap") > 0
		arena.build(maxi(1, known()), boss_floor, dark, region, hub, roof)
		if arena.whole: break
		rebuilds += 1
	light_world()

func light_world() -> void:
	## The sky, the fog, the sun and the outlines of this region.
	var info := region_info()
	var dark := change("w_dark") > 0
	Fx.motes = D.LOOK.motes
	Fx.ink_skin.set_shader_parameter("width", 1.3 * D.LOOK.ink)
	sky.glow_intensity = 0.35 * D.LOOK.glow
	sky_skin.set_shader_parameter("top", info.sky)
	sky_skin.set_shader_parameter("horizon", info.horizon)
	sky_skin.set_shader_parameter("accent", info.accent)
	sky_skin.set_shader_parameter("stars", info.stars)
	sky_skin.set_shader_parameter("dim", 0.12 if dark else 1.0)
	Fx.ink_skin.set_shader_parameter("ink", info.ink)
	sky.fog_light_color = Color.BLACK if dark else info.horizon
	sky.fog_sky_affect = 0.0
	sky.fog_density = (0.09 if dark else 0.0032) * D.LOOK.fog
	sky.ambient_light_color = info.sky.lerp(Color.WHITE, 0.62)
	sky.ambient_light_energy = (0.14 if dark else 0.6) * D.LOOK.shade
	sun.light_energy = (0.05 if dark else 0.85) * D.LOOK.sun
	sun.light_color = info.light

func pick_region() -> int:
	return wrapi(region + randi_range(1, D.REGIONS.size() - 1), 0, D.REGIONS.size())

func region_info() -> Dictionary:
	return D.ROOF if roof else D.REGIONS[region]

func go_to_hub(page := "hub") -> void:
	if player != null:
		player.queue_free()
		player = null
	floor_number = 0
	changes = []
	new_world(false, true)
	foot = Foot.new()
	foot.game = self
	world.add_child(foot)
	hub_camera.make_current()
	set_mode(page)
	foot.jump()

func open_file(n: int) -> void:
	## Loads a save file, or begins one.
	save = Save.new(n)
	save.write()
	menus.tab.hub = "climb"
	if player != null: go_to_hub()
	else: set_mode("hub")

func leave_file() -> void:
	## Back to the title. A climb goes on from the start of its floor.
	save.write()
	if player != null: go_to_hub("title")
	else: set_mode("title")

func start_run() -> void:
	kills = 0
	parries = 0
	reflects = 0
	run_time = 0.0
	earned = 0
	floor_number = 1
	mood = ""
	missed = {}
	D.bonus = 0
	changes = []
	danger = 0
	prize = "none"
	scars = []
	gifts_of_run = {}
	secret_state = Secrets.fresh()
	threat_state = Threats.fresh()
	score = 0.0
	climbed = 0
	hatching = 0
	last_boss = ""
	next_grim = false
	endless = false
	pains = []
	won = false
	beaten = false
	save.runs += 1
	for what in ["relic:", "rune:", "power:"]: save.saw(what)
	new_feats = []
	D.locked = Feats.locked(save)
	omen = "o_clear" if save.best_floor < 5 else Wild.roll_omen()   # the sky says nothing to those it does not know yet
	nerve = 1.0 + Wild.OMENS[omen].nerve
	art_start = {}
	for a in save.arts: art_start[a] = save.arts[a].level
	arrive()
	var start: Dictionary = Wild.OMENS[omen]
	for tier in start.get("relics", []): take_relic(D.loose(tier).pick_random())
	player.flasks = maxi(0, player.flasks + start.get("flasks", 0))
	player.refresh()
	player.hp = player.max_hp
	load_floor()

func arrive() -> void:
	player = Player.new()
	add_child(player)
	player.setup(self)
	player.camera.make_current()

func resume_run() -> void:
	## Goes on with the saved climb, at the start of its floor.
	var old: Dictionary = save.run.duplicate(true)
	D.bonus = 0
	new_feats = []
	D.locked = Feats.locked(save)
	earned = 0
	danger = 0; prize = "none"; scars = []; omen = "o_clear"; gifts_of_run = {}; score = 0.0; nerve = 1.0; secret_state = Secrets.fresh(); threat_state = Threats.fresh()  # a climb from before 0.9 has none of these
	climbed = int(old.floor_number) - 1; hatching = 0; last_boss = ""; next_grim = false; endless = false; pains = []; won = false; beaten = false
	for k in RUN_FACTS: if old.has(k): set(k, old[k])
	arrive()
	for k in RUN_KIT: if old.kit.has(k): player.set(k, old.kit[k])
	player.refresh()
	for k in ["hp", "wounds", "mana"]: player.set(k, old.kit[k])  # refresh() scales these
	player.redress()
	load_floor(old.luck)

func keep_run(luck_seed: int) -> void:
	## Notes the climb as it stands on arrival. The seed brings the same floor back,
	## so leaving and returning is no way to look for a better one.
	var now := {version = D.RUN_VERSION, luck = luck_seed, kit = {}}
	for k in RUN_FACTS: now[k] = get(k)
	for k in RUN_KIT: now.kit[k] = player.get(k)
	save.run = now.duplicate(true)
	save.write()

func is_boss_floor() -> bool:
	return floor_number % 5 == 0

func is_roof() -> bool:
	return not endless and floor_number == Pace.TOP

func known() -> int:
	## The floor as the tower counts: the endless climb goes on above the roof.
	return floor_number + (Pace.TOP if endless else 0)

var gifts := []       # rooms without a fight on this floor
var mood := ""        # lean, fair or rich
var missed := {}      # floors since you last saw each kind of room

func choose_gifts() -> void:
	## Nobody knows what a floor holds. Lean floors give almost nothing, rich ones a lot,
	## never two rich ones in a row, and nothing stays away for more than four floors.
	var was := mood
	mood = "lean" if randf() < 0.35 else ("rich" if randf() < 0.25 and was != "rich" and known() > 4 else "fair")
	if known() == 1 or is_boss_floor(): mood = "lean"
	var kinds := ["treasure", "shop", "forge", "shrine"].filter(func(k): return k == "treasure" or D.open(k))
	kinds.shuffle()
	for k in kinds: missed[k] = missed.get(k, 0) + 1
	kinds.sort_custom(func(a, b): return missed[a] > 4 and missed[b] <= 4)
	gifts = kinds.slice(0, {lean = 1, fair = 2, rich = 3}[mood])
	for k in gifts: missed[k] = 0
	# Then one or two rooms nobody can plan for.
	var odd := []
	for k in {event = 5, trial = 2, miniboss = 2, vault = 2, rest = 1, library = 1, gamble = 1}:
		if D.open(k): for i in {event = 5, trial = 2, miniboss = 2, vault = 2, rest = 1, library = 1, gamble = 1}[k]: odd.append(k)
	odd.shuffle()
	var wonders: int = 0 if is_roof() else 1 if is_boss_floor() else [1, 2, 2, 3].pick_random()
	while wonders > 0 and odd:
		var k: String = odd.pop_back()
		if k in gifts and k != "event": continue
		gifts.append(k)
		wonders -= 1

func load_floor(luck_seed := randi()) -> void:
	D.depth = known()
	keep_run(luck_seed)
	seed(luck_seed)
	choose_gifts()
	choose_cast()
	new_world(is_boss_floor())
	player.refresh()
	player.position = arena.start_spot() + Vector3(0, 0.1, 0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	arena.player_at = player.position
	player.head.rotation = Vector3.ZERO
	player.act = "ready"
	player.dash_left = 0.0
	player.sprinting = false
	player.pull = Vector3.ZERO
	player.dashes = player.max_dashes()
	player.phoenix_left = int(player.s("phoenix"))
	player.safe_spot = player.position
	cleared = false
	spins = 0
	owed = 0
	prowls = 0
	prowl_wait = randf_range(25.0, 60.0)
	player.leave_ladder()
	stock_rooms()
	if roof and won:
		var top: Dictionary = arena.exit_room()
		top.state = "done"
		cleared = true
		add_pickup("event", "home", top.center + Vector3(-9.0, 0.05, -2.0))
		add_pickup("event", "suffering", top.center + Vector3(0, 0.05, -14.0))
	if player.s("r_map") > 0:
		var dark: Array = arena.rooms.filter(func(x): return not x.seen)
		dark.shuffle()
		for x in dark.slice(0, int(3 * player.s("r_map"))): x.seen = true
	pay_prize()
	deep.arrive()
	dread.arrive()
	if player.bot: deep.settle()
	var words: String = {lean = "There is little to find here", fair = D.WHISPERS.pick_random(), rich = "Riches lie on this floor"}[mood]
	if known() == 1 and omen != "o_clear":
		hud.banner(Wild.OMENS[omen].name.to_upper(), Wild.OMENS[omen].text, "This omen hangs over the whole climb")
		fx.sound("omen")
	else: hud.banner(Pace.floor_name(known()).to_upper(), region_info().name, Pace.NEWS.get(known(), words))
	if delayed_news != "":
		var words_later := delayed_news
		delayed_news = ""
		delayed.append({time = 3.8, run = func(): hud.banner("THE SUFFERING GROWS", words_later, ""); fx.sound("omen", 0.7)})
	set_mode("play")

func price_at_floor(base: float) -> int:
	return int(base * Pace.DIALS.prices * (1.0 + 0.2 * (floor_number - 1)) * pow(0.85, player.s("r_cheap") if player != null else 0.0))

func stock_rooms() -> void:
	## Everything that waits on a floor apart from its enemies.
	## Two of a floor's fights hold a relic, gear or magic, sometimes three. The others pay gold.
	var deck := ["relic", "gear", "magic"]
	deck.shuffle()
	if mood != "rich" and randf() < 0.7: deck.pop_back()
	var fights: Array = arena.rooms.filter(func(r): return r.kind == "fight")
	while deck.size() < fights.size(): deck.append("gold")
	deck.shuffle()
	for r in arena.rooms:
		if r.kind == "fight": r.reward = deck.pop_back()
	for r in arena.rooms:
		var c: Vector3 = r.center
		match r.kind:
			"start":
				if floor_number == 1:
					var types := D.WEAPONS.keys().filter(func(x): return not D.locked.has(x))
					types.shuffle()
					offer(range(3).map(func(i): return ["item", D.make_item(1, 0.0, "weapon", 1, types[i], 1)]), c + Vector3(0, 0, -1))
			"treasure":  # one key: open one chest and the others stay shut
				next_group += 1
				for rank in 3:
					var box = add_pickup("chest", rank, c + Vector3((rank - 1) * 3.4, 0, -1.0 if rank == 1 else 0.5))
					box.set_cost(price_at_floor([0, 60, 170][rank]))
					box.group = next_group
			"forge": add_pickup("forge", null, c)
			"shop":
				var goods := [["item", D.make_item(floor_number, luck() + 0.4, "", 1)], ["relic", D.roll_relic(luck() + 0.3, 1)], magic(), ["flask", null]]
				for i in goods.size():
					var g: Array = goods[i]
					var worth: float = {item = 40.0, relic = 50.0, tome = 75.0, rune = 65.0, flask = 45.0}[g[0]]
					if g[0] == "item": worth *= [0.7, 1.2, 2.2, 3.8, 6.0][g[1].rarity]
					if g[0] == "relic": worth *= [1.0, 1.5, 2.6, 4.2, 7.0][D.RELICS[g[1]].rarity]
					add_pickup(g[0], g[1], c + Vector3((i - 1.5) * 2.6, 0, 0)).set_cost(price_at_floor(worth))
			"shrine":
				var kinds := ["blood", "chance", "mirror"]
				for i in 3:
					var p = add_pickup("shrine", kinds[i], c + Vector3((i - 1) * 3.6, 0, -absf(i - 1) * 1.0))
					p.group = next_group + 1  # one prayer a room
					if kinds[i] != "blood": p.set_cost(price_at_floor(50 if kinds[i] == "chance" else 150))
				next_group += 1
			_: stock_wonder(r)

func stock_wonder(r: Dictionary) -> void:
	var c: Vector3 = r.center
	match r.kind:
		"event":
			var ids := Events.LIST.keys().filter(func(x): return x not in Events.OWN_ROOM and not (x == "bridge" and floor_number % 5 in [4, 0]))
			add_pickup("event", ids.pick_random(), c)
		"rest": add_pickup("event", "campfire", c)
		"gamble": add_pickup("event", "wheel", c)
		"library": offer(magic_choice(), c)
		"trial": r.trial = ["swift", "untouched", "survive"].pick_random()
		"vault":  # take one, and the doors shut
			offer([["item", D.lay_curse(D.make_item(floor_number, luck() + 0.5, "", 2))], ["relic", D.roll_relic(luck() + 0.6, 2)], ["relic", a_pact()]], c)
			for x in pickups: if x.group == next_group: x.trap = true

func offer(list: Array, at: Vector3) -> void:
	## Several things side by side, of which you may take one.
	next_group += 1
	for i in list.size():
		add_pickup(list[i][0], list[i][1], at + Vector3((i - (list.size() - 1) / 2.0) * 2.3, 0.05, 0)).group = next_group

func plan_waves(r: Dictionary) -> void:
	r.waves = []
	if r.kind == "boss":
		var next: Array = D.BOSSES.filter(func(b): return b != last_boss)
		last_boss = "wright" if roof else "keeper" if known() == 5 and save.best_floor <= 5 else next.pick_random()
		r.waves = [[last_boss]]
		return
	if r.kind == "miniboss":
		r.waves = [[D.MINIS.pick_random()]]
		return
	var total := maxi(2, int(minf(20.0, 4.5 + floor_number * 0.8) * Pace.DIALS.enemy_count * (1.0 + change("e_count")) * {fight = 1.0, elite = 0.6, exit = 1.35, trial = 0.8, vault = 1.1}[r.kind]))
	var pool := kinds_here()
	if randf() < 0.22:  # a themed fight: mostly one kind
		var one: String = pool.pick_random()
		if one not in ["wisp", "oracle", "watchstone", "chanter", "heron"]: for i in pool.size() * 2: pool.append(one)
	var parts := 1 + int(total > 5) + int(total > 11)
	for i in parts: r.waves.append([])
	for i in total: r.waves[i % parts].append(pool.pick_random())
	var made: Dictionary = Rooms.ROOMS.get(r.get("made", ""), {})
	if made.get("foes", []):   # laid out by hand: these first, where they were put
		if not made.get("more", true): r.waves = []
		r.waves.push_front(made.foes.map(func(x): return x[0] if D.ENEMIES.has(x[0]) else pool.pick_random()))
		r.spots = made.foes.map(func(x): return r.center + Vector3(x[1], 0.1, x[2]))
	if change("w_wisps") > 0: for w in r.waves: for i in 2: w.append("wisp")
	if change("w_hunted") > 0 and r.kind in ["fight", "exit"] and randf() < (0.35 if r.kind == "fight" else 1.0): r.waves[-1].append(D.MINIS.pick_random())

var cast := []         # who lives on this floor
var cast_floor := 0

func choose_cast() -> void:
	## Every floor has its own people: husks and a few other kinds, so that no two floors fight alike
	## and none throws everything at you at once.
	cast = ["husk"]
	cast_floor = known()
	var left := []
	for k in D.ENEMIES:
		var e: Dictionary = D.ENEMIES[k]
		if k != "husk" and e.has("from") and e.weight > 0 and known() >= e.from:
			for i in e.weight + (3 if e.from == known() else 0): left.append(k)  # newcomers like to show themselves
	left.shuffle()
	var far := 0
	for k in left:
		if cast.size() >= mini(6, 2 + int((known() + 2) / 3.0)): break   # one more kind every three floors
		if k in cast or (k in D.FAR_OFF and far >= 2): continue
		far += int(k in D.FAR_OFF)
		cast.append(k)

func kinds_here() -> Array:
	## The enemies of this floor, common ones more than once.
	if cast.is_empty() or cast_floor != known(): choose_cast()
	var pool := []
	for k in cast: for i in D.ENEMIES[k].weight: pool.append(k)
	return pool

func pack(count: int) -> Array:
	var pool := kinds_here()
	return range(count).map(func(_i): return pool.pick_random())

func enter_room(r: Dictionary) -> void:
	room = r
	r.state = "fight"
	for e in enemies: e.position = arena.free_spot(6.0, player.position, r)  # a mimic you ran from follows you in
	for d in r.doors: d.locked = true
	plan_waves(r)
	dread.plan(r)
	player.first_cast = true
	wave_wait = 0.5
	r.clean = true
	r.clock = 0.0
	hail_wait = 3.0
	if r.kind == "trial":
		var sum: int = r.waves.reduce(func(a, w): return a + w.size(), 0)
		r.clock = {swift = 14.0 + sum * 3.2, untouched = 0.0, survive = 25.0}[r.trial]
		hud.banner("A TRIAL", {swift = "Win within %d seconds" % r.clock, untouched = "Win without being hit", survive = "Stay alive for 25 seconds"}[r.trial], "Three fine relics if you do")
	elif r.kind == "vault": hud.banner("THE DOORS SHUT", "Of course they do", "")
	elif r.kind == "miniboss": hud.banner(D.ENEMIES[r.waves[0][0]].name.to_upper(), "Has been waiting for you", "")
	if player.s("shepherd") > 0: summon("wolf", D.UNIQUES.shepherd.wolves)
	fx.sound("lock")
	if r.kind == "boss": fx.sound("v_boss")
	delayed.append({time = 1.5, run = func(): if room == r: deep.event("enter")})
	if r.kind == "elite": hud.banner("A FIERCE FOE", "It guards something good", "")
	elif roof and r.kind == "boss": hud.banner("THE LADDERWRIGHT", "It made every ladder you ever climbed", "It would like them back")
	elif r.kind == "boss": hud.banner(D.ENEMIES[r.waves[0][0]].name.to_upper(), "Guards the way up", "")
	elif r.kind == "exit": hud.banner("THE WAY UP", "Win here and the ladders come down", "")

func fetch_lost() -> void:
	## Once a second. Whoever cannot walk to you for a while is brought back into the fight, or a door
	## could stay locked for ever.
	if room == null: return
	var map := get_world_3d().navigation_map
	for e in enemies:
		if e.dead or e.flees or e.info.get("fixed", false) or e.state not in ["chase", "rest"]: continue
		var path := NavigationServer3D.map_get_path(map, e.position, player.position, true)
		var lost: bool = arena.room_at(e.position) != room or path.is_empty() or Vector2(path[-1].x - player.position.x, path[-1].z - player.position.z).length() > 3.0
		e.astray = e.astray + 1 if lost and player.is_on_floor() else 0
		if e.astray < 7: continue
		e.astray = 0
		fx.burst(e.middle(), Color(0.5, 0.4, 0.7), 10, 3.0)
		e.position = arena.free_spot(5.0, player.position, room)
		e.velocity = Vector3.ZERO
		fx.burst(e.middle(), Color(0.5, 0.4, 0.7), 10, 3.0)

func watch_room(dt: float) -> void:
	arena.player_at = player.position
	var here = arena.room_at(player.position)
	if here != null: here.seen = true
	for b in arena.beacons: b.ray.visible = b.room != here
	if room == null:
		prowl(dt, here)
		if here != null and here.kind in arena.FIGHTS and here.state == "new" and here.doors.all(func(d): return Vector2(d.body.position.x - player.position.x, d.body.position.z - player.position.z).length() > 2.6):
			enter_room(here)
		return
	wave_wait -= dt
	if change("w_hail") > 0: fall_stars(dt)
	if room.clock > 0.0:
		room.clock -= dt
		if room.trial == "survive":
			if room.clock <= 0.0:
				for e in enemies.duplicate(): kill_enemy(e, "none")
				finish_room()
				return
			if enemies.size() < 5 + int(floor_number / 4.0) and wave_wait <= 0.0:
				wave_wait = 0.7
				spawn_enemy(pack(1)[0], arena.free_spot(7.0, player.position, room))
			return
		if room.clock <= 0.0: say("Too slow. The trial is lost, the fight is not", Color.TOMATO)
	if room.waves.is_empty():
		if enemies.is_empty(): finish_room()
	elif enemies.size() <= 1 and wave_wait <= 0.0:
		wave_wait = 1.0
		var first := true
		for kind in room.waves.pop_front():
			var e = spawn_enemy(kind, room.spots.pop_front() if room.get("spots", []) else arena.free_spot(8.0, player.position, room), room.kind == "elite" and first and room.waves.is_empty())
			first = false
			if e.mini and room.kind == "miniboss": boss = e
			if e.boss:
				e.position = room.center + Vector3(0, 1.6, -4)
				boss = e

func finish_room() -> void:
	var r: Dictionary = room
	room = null
	r.state = "done"
	if player.hp < player.max_hp * 0.1: tally("thread")
	if r.kind == "elite" and r.clean: tally("clean")
	if r.kind == "boss": tally("bosses")
	if roof and r.kind == "boss":
		win_tower(r)
		return
	for d in r.doors: d.locked = false
	fx.sound("clear")
	var at := reward_spot(r)
	fx.sphere(at + Vector3.UP, 3.0, Color(1, 0.9, 0.6))
	match r.kind:
		"fight":
			match r.reward:
				"relic": offer(D.roll_relics(luck()).map(func(x): return ["relic", x]), at)
				"gear": offer(gear_choice(3, luck() + 0.2, 0), at)
				"magic": offer(magic_choice(), at)
				"gold": purse(22)
		"elite":
			offer(D.roll_relics(luck() + 0.7, 2).map(func(x): return ["relic", x]) + gear_choice(1, luck() + 0.7, 2), at)
			purse(20)
		"miniboss":
			offer(D.roll_relics(luck() + 0.5, 2, 1).map(func(x): return ["relic", x]) + gear_choice(1, luck() + 0.5, 2), at)
			purse(30)
		"trial":
			var passed: bool = {swift = r.clock > 0.0, untouched = r.clean, survive = true}[r.trial]
			tally("trials", int(passed))
			if passed: offer(D.roll_relics(luck() + 0.4, 3, 1).map(func(x): return ["relic", x]), at)
			else: say("The trial is lost", Color.TOMATO)
			purse(25 if passed else 10)
			add_score(120.0 if passed else 0.0)
		"vault": purse(15)
		"exit": purse(18)
		"boss":
			D.bonus = 1  # one rarity better than the floor allows
			offer(gear_choice(3, luck() + 0.4, 3), at)
			offer(D.roll_relics(luck() + 1.0, 3, 2).map(func(x): return ["relic", x]), at + Vector3(0, 0, 2.8))
			D.bonus = 0
			purse(60)
			player.flasks += 1
			player.heal(player.max_hp * 0.5, true)
			dread.boss_down()
	if r.kind != "boss": dread.room_won()
	if player.s("r_cup") > 0: purse(randf_range(0.0, 22.0) * player.s("r_cup"))
	if player.s("r_tea") > 0: player.heal(player.max_hp * 0.05 * player.s("r_tea"), true)
	add_score({fight = 25.0, elite = 60.0, miniboss = 120.0, trial = 0.0, vault = 60.0, exit = 40.0, boss = 400.0}[r.kind])
	if r.kind in ["exit", "boss"]:
		cleared = true
		var secret: String = deep.floor_won(r.kind == "boss")
		if secret != "":
			add_pickup("secret", secret, r.center + Vector3(0, 0.05, 1.5 if r.kind == "boss" else -4.0))
			delayed.append({time = 4.0, run = func():
				hud.banner(deep.info(secret).big, deep.info(secret).name, "Go and see")
				fx.sound("omen", 1.5)})
		if player.bot: deep.settle()
		var ways := roll_ladders()
		hud.banner("THE WAY UP IS OPEN", "%s ladder%s down" % [["No", "One", "Two", "Three", "Four", "Five"][ways.size()], " comes" if ways.size() == 1 else "s come"], "Not one of them is calm" if ways[0].danger > 0 and not ways[0].hidden else "" if known() == 1 else "Look at what each one promises")
		for w in ways: teach("ladder_" + w.kind, "%s: %s" % [Wild.LADDERS[w.kind].name, Wild.LADDERS[w.kind].text])
		for i in ways.size(): add_pickup("ladder", ways[i], arena.ladder_spot(i, ways.size()))

# --- Feats ---

var new_feats := []   # done on this climb
var feat_wait := 1.0

func tally(what: String, n := 1) -> void:
	save.tally[what] = int(save.tally.get(what, 0)) + n

func most(what: String, n: int) -> void:
	save.tally[what] = maxi(int(save.tally.get(what, 0)), n)

func look_for_feats() -> void:
	most("floor", known())
	most("carried", player.relics.size())
	if player.gold >= 500: tally("rich")
	for id in Feats.check(save):
		new_feats.append(id)
		save.mark("feat:" + id)
		D.locked = Feats.locked(save)
		fx.sound("level")
		say("Feat: %s. New in the tower: %s" % [Feats.LIST[id].name, Feats.gift_words(id)], Color(1, 0.85, 0.5))

# --- The roof, and what comes after ---

func win_tower(r: Dictionary) -> void:
	## Nothing is above you any more. One way leads home, the other one does not.
	won = true
	cleared = true
	# Nobody dies of something that was still in the air.
	delayed = []
	player.hurt_safe = 3.0
	for x in shots: if is_instance_valid(x): x.queue_free()
	shots = []
	save.wins += 1
	tally("roofs")
	add_score(3000.0)
	player.heal(player.max_hp, true)
	for d in r.doors: d.locked = false
	fx.sound("level", 0.7)
	fx.sound("clear")
	for i in 12: fx.burst(r.center + Vector3(sin(i * TAU / 12) * 9.0, 2.0 + i % 3, cos(i * TAU / 12) * 9.0), Color(1, 0.85, 0.45), 26, 9.0)
	hud.banner("THERE IS NOTHING ABOVE YOU", "You have climbed the tower", "Nobody is left who could let down another ladder")
	add_pickup("event", "home", r.center + Vector3(-9.0, 0.05, -2.0))
	save.run.won = true   # leaving now and coming back finds the roof as you left it
	delayed.append({time = 5.0, run = func():
		add_pickup("event", "suffering", r.center + Vector3(0, 0.05, -14.0))
		fx.sound("omen", 0.5)
		hud.banner("SOMETHING OPENS", "The Endless Suffering", "You do not have to go in")})
	save.write()

func go_home() -> void:
	## The climb ends here, and it was a good one.
	die()

func enter_endless() -> void:
	## Everything you carry stays behind. What you know does not, and your scars close.
	endless = true
	won = false
	floor_number = 1
	climbed += 1
	changes = []
	danger = 0
	prize = "none"
	scars = []
	pains = []
	gifts_of_run = {}
	hatching = 0
	missed = {}
	mood = ""
	sun_kills = 0
	threat_state = Threats.fresh()
	var known_forms: Array = secret_state.get("forms", [])
	var known_ends: Array = secret_state.get("ends", [])
	secret_state = Secrets.fresh()
	secret_state.forms = known_forms
	secret_state.ends = known_ends
	if not known_forms.is_empty(): secret_state.open.append("forms")
	save.best_floor = maxi(save.best_floor, known())
	nerve += 1.0
	player.begin_again()
	hud.veil = Color(0.75, 0.05, 0.15, 1.0)
	load_floor()
	delayed.append({time = 3.8, run = func(): hud.banner("YOU HAVE NOTHING", "It has you", "All five great secrets are still yours. Everybody here is stronger")})

func reward_spot(r: Dictionary) -> Vector3:
	## On top of whatever stands in the middle of the room.
	var hit := ray(r.center + Vector3.UP * 4.5, r.center - Vector3.UP)
	return hit.position + Vector3.UP * 0.05 if hit else r.center

func gear_choice(count: int, luck_now: float, lowest: int) -> Array:
	## Different slots, so that the choice is what to improve.
	var slots := ["weapon", "weapon", "offhand", "helm", "chest", "gloves", "boots", "cape", "amulet", "ring"]
	slots.shuffle()
	var out := []
	for slot in slots:
		if out.size() < count and not out.any(func(x): return x[1].slot == slot): out.append(["item", D.make_item(floor_number, luck_now, slot, lowest)])
	return out

func magic(kind := "") -> Array:
	if not D.open("rune"): kind = "tome"
	if kind == "": kind = ["tome", "rune"].pick_random()
	return [kind, D.draw(D.POWERS if kind == "tome" else D.RUNES)]

func magic_choice() -> Array:
	var out := []
	while out.size() < 3:
		var m := magic(["tome", "rune", ""][out.size()])
		if m not in out: out.append(m)
	return out

func purse(base: float) -> void:
	var sum := int(price_at_floor(base) / Pace.DIALS.prices * Pace.DIALS.gold * (1.0 + player.s("gold")))
	player.gold += sum
	fx.sound("gold")
	say("+%d gold" % sum, Color.GOLD)

func burdens() -> Array:
	## Everything outside your gear that changes the rules: the floor, the omen, scars and gifts.
	return burden_sources().map(func(x): return x[2])

func burden_sources() -> Array:
	## The same with names: [name, icon, mods].
	return changes.map(func(c): return ["This floor: " + D.CHANGES[c].name, c, D.CHANGES[c].mods]) + pains.map(func(c): return ["For good: " + D.CHANGES[c].name, c, D.CHANGES[c].mods]) + scars.map(func(x): return ["Scar: " + Wild.SCARS[x].name, "cursed", Wild.SCARS[x].mods]) + [["Omen: " + Wild.OMENS[omen].name, omen, Wild.OMENS[omen].mods], ["Gifts and prices of this climb", "boon", gifts_of_run]] + deep.mods().map(func(m): return ["Your secrets", "hidden", m]) + dread.mods().map(func(m): return ["Hollowed", "skull", m])

func hardness() -> float:
	## How much harder everything hits than on the first floor.
	return Pace.strength(floor_number) * (Pace.HARD.strength if endless else 1.0)

func teach(id: String, words: String) -> void:
	## Something you meet for the first time is explained once.
	if id in save.learned: return
	save.learned.append(id)
	say(words, Color(1, 0.85, 0.5))

func suffer() -> void:
	## Every fifth floor of the endless climb adds a curse that never leaves.
	var all := D.CHANGES.keys().filter(func(c): return D.CHANGES[c].has("grim"))
	var free := all.filter(func(c): return c not in pains)
	var id: String = (free if free else ["brutal", "hulking"]).pick_random()
	pains.append(id)
	player.refresh()
	delayed_news = "It adds: %s. %s, for good" % [D.CHANGES[id].name, D.CHANGES[id].text]

func change(key: String) -> float:
	var sum := 0.0
	for mods in burdens(): sum += mods.get(key, 0.0)
	if player != null: for id in player.relics: sum += D.RELICS[id].mods.get(key, 0.0) * player.relics[id] if key.begins_with("e_") else 0.0
	return sum + {e_damage = 0.12, e_hp = 0.18}.get(key, 0.0) * danger

func scar() -> String:
	## A new lasting scar.
	var free := Wild.SCARS.keys().filter(func(x): return x not in scars)
	var id: String = (free if free else Wild.SCARS.keys()).pick_random()
	scars.append(id)
	player.refresh()
	return id

func blessing(mods: Dictionary) -> void:
	for k in mods: gifts_of_run[k] = gifts_of_run.get(k, 0.0) + mods[k]
	player.refresh()

func a_pact() -> String:
	var all := D.RELICS.keys().filter(func(x): return D.RELICS[x].has("pact"))
	var free := all.filter(func(x): return player == null or not player.relics.has(x))
	return (free if free else all).pick_random()

func like(id: String) -> String:
	## Another relic of the same rarity.
	return D.loose(D.RELICS[id].rarity).filter(func(x): return x != id).pick_random()

func front() -> Vector3:
	## A clear place for a reward, beside the player.
	var r = arena.room_at(player.position)
	for i in 12:
		var at: Vector3 = player.position + player.flat_aim().rotated(Vector3.UP, i * 0.52) * 3.4
		if arena.room_at(at) == r and arena.solid_ground(at, 2.4) and arena.is_clear(at, 0.4): return ground(at)
	return ground(player.position)

# --- Score ---

func add_score(points: float) -> void:
	score += points * nerve * (1.0 + 0.12 * (floor_number - 1))
	if not beaten and save.best_score() > 0 and score > save.best_score():
		beaten = true
		fx.sound("level")
		hud.banner("A NEW RECORD", "Nobody in this file has done better", "Every point from here on is yours")

# --- Ladders ---

func roll_ladders() -> Array:
	## The ways up. How many, and of which kinds, is a matter of how far you are: see curve.gd.
	var f := known()
	var count := Pace.ladder_count(f)
	var kinds: Array = Wild.pick_kinds(f, count, next_grim, not changes.is_empty())
	next_grim = false
	var out := []
	for k in kinds: out.append(roll_way(k, out.map(func(w): return w.prize)))
	return out

func roll_way(kind: String, not_these := []) -> Dictionary:
	var l: Dictionary = Wild.LADDERS[kind]
	var way := {kind = kind, danger = l.danger, hidden = false, scar = "", changes = [], prize = Wild.prize_for(l.tier, not_these), gold = 0, blood = 0.0, guard = false}
	if kind != "plain": way.changes = roll_changes(maxi(int(kind == "trade"), Pace.conditions(known())))
	way.changes += roll_perils(l.danger)
	if l.has("gold"): way.gold = price_at_floor(l.gold)
	way.blood = l.get("blood", 0.0)
	match kind:
		"toll": way.gold = price_at_floor(45.0)
		"guarded": way.guard = true
		"blood": way.blood = 0.1
		"long": way.prize = "leap"
		"familiar":
			way.changes = changes.duplicate()
			way.danger = mini(3, changes.filter(func(c): return D.CHANGES[c].has("grim")).size())
			way.prize = Wild.prize_for(clampi(changes.size(), 1, 3), not_these)
		"mad":
			var free := Wild.SCARS.keys().filter(func(x): return x not in scars)
			if free: way.scar = free.pick_random()
		"black":  # half are as bad as they look, some are the best thing that can happen
			var r := randf()
			way = roll_way("mad" if r < 0.4 else "risky" if r < 0.7 else "kind")
			way.kind = kind
			way.hidden = true
			way.prize = "none" if r < 0.3 else ("hoard" if r < 0.6 else "wonder" if r < 0.85 else "triple")
	return way

func roll_perils(count: int) -> Array:
	var grim := D.CHANGES.keys().filter(func(c): return D.CHANGES[c].has("grim") and D.depth >= D.CHANGES[c].get("from", 1))
	grim.shuffle()
	return grim.slice(0, count)

func pay_prize() -> void:
	## What the ladder promised lies where you arrive.
	var at: Vector3 = arena.start_spot() + Vector3(0, 0, -5.5)
	var fine := func(more: float, lowest: int, where: Vector3) -> void: offer(D.roll_relics(luck() + more, 3, lowest).map(func(x): return ["relic", x]), where)
	var gold_box := func(where: Vector3) -> void: add_pickup("chest", 2, where)
	match prize:
		"rest": player.heal(player.max_hp * 0.33, true)
		"coins": purse(28)
		"flask": player.flasks += 1
		"purse": purse(75)
		"relic": fine.call(0.1, 0, at)
		"gear": offer(gear_choice(3, luck() + 0.4, 1), at)
		"magic": offer(magic_choice(), at)
		"flasks": player.flasks += 2
		"fine": fine.call(0.3, 2, at)
		"golden": gold_box.call(at)
		"double": for i in 2: fine.call(0.1, 0, at + Vector3(0, 0, i * 2.6))
		"triple": for i in 3: fine.call(0.2, 1, at + Vector3(0, 0, i * 2.6))
		"smith":
			purse(90)
			add_pickup("forge", null, at)
		"wonder":
			D.bonus = 1
			fine.call(0.5, 4, at)
			D.bonus = 0
		"hoard":
			purse(60)
			gold_box.call(at)
			fine.call(0.3, 2, at + Vector3(0, 0, 3.0))

func leap_out() -> void:
	## Leaves the floor without its exit.
	next_ladder = {danger = 1, hidden = false, scar = "", prize = "none", changes = roll_changes(maxi(1, Pace.conditions(known()))), kind = "risky", gold = 0, blood = 0.0, guard = false}
	climb()

# --- Things that find you between fights ---

var hail_wait := 3.0

func fall_stars(dt: float) -> void:
	hail_wait -= dt
	if hail_wait > 0.0: return
	hail_wait = 1.5
	var aim_at: Vector3 = player.position if randf() < 0.45 or enemies.is_empty() else enemies.pick_random().position
	falling_star(ground(aim_at + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))), 16.0 * hardness(), true)

func falling_star(at: Vector3, hurt: float, everyone := false, wait := 1.1) -> void:
	## A marked spot that is about to be hit.
	var mark := Fx.disc(2.1, Color(1, 0.14, 0.1), {fill = 0.45, energy = 1.4})
	mark.position = at + Vector3.UP * 0.08
	var rock := Fx.mesh(Fx.gem(0.4, 1.0), Fx.glow(Color(1, 0.75, 0.5), 1.8), at + Vector3(2, 22, 0))
	rock.add_child(Fx.puffs(Color(1, 0.45, 0.2), {ragged = 0.9, add = true, size = 1.3, amount = 16, life = 0.4, speed = 0.6, grow = 0.3}))
	world.add_child(mark)
	world.add_child(rock)
	rock.create_tween().tween_property(rock, "position", at, wait).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	delayed.append({time = wait, run = func():
		mark.queue_free()
		rock.queue_free()
		fx.sphere(at, 2.3, Color(1, 0.4, 0.2))
		fx.sound("boom", 1.4, at)
		if everyone: blast(at, 2.1, player.magic_power() * 1.5, "echo", 2.0)
		if Vector2(player.position.x - at.x, player.position.z - at.z).length() < 2.1 and player.position.y - at.y < 1.8: player.take_hit(hurt, at, false)})

func prowl(dt: float, here) -> void:
	## Now and then something finds you while you walk.
	if owed > 0 and enemies.is_empty():
		owed = 0
		offer(D.roll_relics(luck() + 0.3, 3, 1).map(func(x): return ["relic", x]), front())
	if player.bot and prowls < 0: return
	prowl_wait -= dt
	if prowl_wait > 0.0 or known() < 2 or here == null or here.kind == "start" or prowls >= 2 or not enemies.is_empty() or cleared: return
	if here.kind in arena.FIGHTS and here.state == "new" or here.kind in ["shop", "vault", "boss"]: return
	prowls += 1
	prowl_wait = randf_range(50.0, 100.0)
	var what: String = ["pack", "pack", "thief", "thief", "peddler", "star", "hunter"].filter(func(w): return known() >= Pace.PROWL_FROM[w]).pick_random()
	if change("w_hunted") > 0: what = "hunter"
	meet(what)

func meet(what: String) -> void:
	match what:
		"pack":
			hud.banner("AMBUSH", "", "")
			Events.ambush(self, pack(3 + int(floor_number / 4.0)))
		"hunter":
			if known() < Pace.PROWL_FROM.hunter:
				meet("pack")
				return
			hud.banner("SOMETHING FOUND YOU", "", "")
			Events.ambush(self, [D.MINIS.pick_random()])
		"thief":
			say("A loot goblin! It is getting away!", Color.GOLD)
			spawn_enemy("thief", arena.free_spot(7.0, player.position))
			fx.sound("v_thief")
		"peddler":
			say("A peddler puts down a blanket. Best prices", Color.LIGHT_GREEN)
			var at := front()
			var goods := [["relic", D.roll_relic(luck() + 0.2)], ["flask", null]]
			for i in 2: add_pickup(goods[i][0], goods[i][1], at + Vector3(i * 1.8 - 0.9, 0.05, 0)).set_cost(price_at_floor([40, 25][i]))
			fx.sound("gold")
		"star":
			say("Something falls out of the sky", Color.LIGHT_YELLOW)
			var at := front()
			falling_star(at, 0.0)
			delayed.append({time = 1.2, run = func(): offer([["relic", D.roll_relic(luck())], ["item", D.make_item(floor_number, luck() + 0.2, "", 1)]], at)})

func roll_changes(count: int) -> Array:
	var pool := D.CHANGES.keys()
	pool.shuffle()
	pool = pool.filter(func(c): return c not in changes and not D.CHANGES[c].has("grim") and D.depth >= D.CHANGES[c].get("from", 1))  # always something new
	var out := []
	for c in pool:
		if out.size() >= count:
			break
		if (c == "giants" and "swarm" in out) or (c == "swarm" and "giants" in out):
			continue
		out.append(c)
	return out

func luck() -> float:
	return player.s("luck") + Pace.DIALS.luck + 0.03 * floor_number + 0.18 * danger

func _process(dt: float) -> void:
	if Engine.time_scale < 1.0 and Time.get_ticks_msec() >= slow_until:
		Engine.time_scale = 1.0

func _physics_process(dt: float) -> void:
	if mode != "play" and menus.holds_back(): pass  # the small menu over an item closes first
	elif mode in MENUS:
		if Input.is_action_just_pressed("dash") if hud.pad else Input.is_action_just_pressed("menu"): menus.back()
	elif Input.is_action_just_pressed("sheet") or Input.is_action_just_pressed("menu"):
		if mode == "play": set_mode("sheet")
		elif mode in ["sheet", "forge", "event"]: set_mode("play")
	elif Input.is_action_just_pressed("map") and change("w_nomap") <= 0 and mode in ["play", "sheet"] and not (mode == "sheet" and hud.pad):
		var close: bool = mode == "sheet" and menus.tab.sheet == "map"
		menus.tab.sheet = "map"
		set_mode("play" if close else "sheet")
	if not playing():
		return
	run_time += dt
	save.played += dt
	feat_wait -= dt
	if feat_wait <= 0.0:
		feat_wait = 1.0
		fetch_lost()
		look_for_feats()
	for d in delayed.duplicate():
		d.time -= dt
		if d.time <= 0.0:
			delayed.erase(d)
			d.run.call()
			if not playing():
				return
	watch_room(dt)
	if not playing():
		return
	deep.tick(dt)
	dread.tick(dt)
	if not playing():
		return
	if player.s("r_thunderhead") > 0 and player.sprinting and enemies:
		thunder_wait -= dt * (1.0 + 0.5 * (player.s("r_thunderhead") - 1))
		if thunder_wait <= 0.0:
			thunder_wait = 0.8
			lightning(player.position + Vector3.UP * 4.0, player.magic_power() * 0.9, 2, "echo", null, "storm")
	if player.s("r_trail") > 0 and player.sprinting:
		for e in enemies: if e.position.distance_to(player.position) < 2.2 + 0.8 * player.s("r_trail") + e.radius: e.apply_element("fire")
	if player.s("r_dragon") > 0 and enemies:
		dragon_wait -= dt * (1.0 + 0.3 * (player.s("r_dragon") - 1))
		if dragon_wait <= 0.0:
			dragon_wait = 8.0
			meteor(ground(enemies.pick_random().position), player.magic_power() * 3.0, "fire")
	find_focus()
	if focus != null and not player.bot:
		if Input.is_action_just_pressed("interact"): use(focus, 0)
		elif Input.is_action_just_pressed("interact_2"): use(focus, 1)

func add_pickup(kind: String, content, at: Vector3):
	var p = Pickup.new()
	world.add_child(p)
	p.setup(self, kind, content)
	p.position = at
	if kind != "orb":
		pickups.append(p)
	return p

func find_focus() -> void:
	focus = null
	if player.ladder: return
	var best := 3.0
	for p in pickups:
		var gap: Vector3 = p.position - player.position
		gap.y = 0
		if gap.length() < best and (gap.length() < 0.8 or player.flat_aim().angle_to(gap) < 0.7):
			best = gap.length()
			focus = p

func use(p, slot: int) -> void:
	## slot 1 is the second button: wear now.
	if p.kind == "shrine":
		pray(p)
		return
	if player.gold < p.cost:
		fx.sound("deny")
		say("You need %d gold" % p.cost, Color.TOMATO)
		return
	match p.kind:
		"item":
			if slot == 0 and player.gear.has(player.slot_for(p.item)):
				if player.bag.size() >= player.BAG_SIZE:
					fx.sound("deny")
					say("Your bag is full. Open it to scrap something.", Color.TOMATO)
					return
				p.item.fresh = true
				player.bag.append(p.item)
				if p.item.style != "": save.found_style(p.item.style)
				say("%s goes in your bag" % p.item.name, p.color)
			else:
				var old = player.equip(p.item)
				if old != null:
					if player.bag.size() < player.BAG_SIZE: player.bag.append(old)
					else: add_pickup("item", old, p.position + Vector3(0, 0, 1))
				say("You wear %s" % p.item.name, p.color)
			fx.sound("pickup")
		"relic":
			take_relic(p.id)
		"rune":
			player.runes.append(p.id)
			save.mark("rune:" + p.id)
			say("%s: put it in a power on the Grimoire page" % D.RUNES[p.id].name, p.color)
			fx.sound("pickup", 1.2)
		"flask":
			player.flasks += 1
			fx.sound("pickup")
		"tome":
			say({level = "%s is stronger now", ready = "%s is ready", book = "%s is in your grimoire. Open it to put it on a button"}[player.learn(p.power)] % D.POWERS[p.power].name, p.color)
			save.mark("power:" + p.power)
			fx.sound("pickup", 1.3)
		"forge":
			if p.heat <= 0:
				fx.sound("deny")
				say("This forge has gone cold", Color.LIGHT_GRAY)
				return
			fx.sound("anvil", 0.8)
			anvil = p
			set_mode("forge")
			return
		"secret":
			menus.secret = p.id
			menus.tab.sheet = "secrets"
			fx.sound("level")
			drop_pickup(p)
			set_mode("sheet")
			return
		"event":
			stranger = p
			fx.sound("page", 0.8)
			menus.story = ""
			set_mode("event")
			return
		"chest":
			player.gold -= p.cost
			p.keys -= 1
			if p.group > 0 and p.keys >= 0:  # the Crooked Key: the others stay
				for o in pickups: if o.group == p.group: o.keys = p.keys
			else: take_group(p)
			open_chest(p)
			return
		"ladder":
			if p.way.get("guard", false) and not wake_guard(p): return
			player.gold -= p.cost
			next_ladder = p.way
			ladder_used = p
			fx.sound("level", 0.8)
			save.write()
			if not is_boss_floor():
				go_up()
				return
			boon_offer = D.roll_relics(luck() + 0.3)  # a gift for beating a boss
			set_mode("boon")
			return
	player.gold -= p.cost
	var trapped: bool = p.trap
	take_group(p)
	drop_pickup(p)
	var here = arena.room_at(player.position)
	if trapped and room == null and here != null and here.kind == "vault" and here.state == "new": enter_room(here)

func wake_guard(p) -> bool:
	## The guarded ladder: whoever sleeps above it comes down first. True once they are beaten.
	if not p.way.has("woken"):
		p.way.woken = true
		var who: String = D.MINIS.pick_random()
		hud.banner(D.ENEMIES[who].name.to_upper(), "Was asleep up there", "")
		Events.ambush(self, [who])
		return false
	if not enemies.is_empty():
		fx.sound("deny")
		say("Not while somebody is after you", Color.TOMATO)
		return false
	return true

func take_group(p) -> void:
	## You took one of several things: the others vanish.
	if p.group == 0: return
	for o in pickups.duplicate():
		if o != p and o.group == p.group:
			fx.burst(o.position + Vector3.UP, o.color, 8, 3.0)
			drop_pickup(o)

func drop_pickup(p) -> void:
	pickups.erase(p)
	p.queue_free()
	if focus == p: focus = null

func take_relic(id: String) -> void:
	player.add_relic(id)
	if id not in save.relics_seen: save.relics_seen.append(id)
	if id == "phoenix": player.phoenix_left += 1
	save.mark("relic:" + id)
	hud.toast(id)
	fx.sound("relic", 0.85 + 0.08 * D.RELICS[id].rarity)

func open_chest(p) -> void:
	pickups.erase(p)
	focus = null
	if p.rank == 1 and p.group > 0 and randf() < 0.1:
		fx.sound("v_mimic")
		say("The chest has teeth!", Color.TOMATO)
		var e = spawn_enemy("mimic", p.position + Vector3.UP * 0.1)
		e.set_meta("loot", true)
		p.queue_free()
		return
	p.opened()
	p.cost = 0
	for c in p.get_children():
		if c is Label3D: c.queue_free()
	fx.sound("chest", 1.0 - 0.06 * p.rank)
	fx.burst(p.position + Vector3.UP, p.color, 20, 7.0)
	var f := floor_number
	var loot: Array = [
		[["relic", D.roll_relic(luck())]] if randf() < 0.5 else [["item", D.make_item(f, luck() + 0.2)]],
		[["relic", D.roll_relic(luck() + 0.4, 1)]] if randf() < 0.5 else [["item", D.make_item(f, luck() + 0.4, "", 2)]],
		[["relic", D.roll_relic(luck() + 0.6, 2)], ["item", D.make_item(f, luck() + 0.6, "", 2)]]][p.rank]
	for i in loot.size():
		var n = add_pickup(loot[i][0], loot[i][1], p.position + Vector3((i - (loot.size() - 1) / 2.0) * 1.7, 0, -1.6))
		n.rise = 0.5

func pray(p) -> void:
	match p.id:
		"blood":
			var toll: float = player.max_hp * 0.35
			if player.hp <= toll:
				fx.sound("deny")
				say("You have too little blood to give", Color.TOMATO)
				return
			player.hp -= toll
			player.wounds += toll
			take_group(p)
			offer(D.roll_relics(luck() + 0.4).map(func(x): return ["relic", x]), p.position + Vector3(0, 0, 2.6))
			fx.sound("hurt")
			drop_pickup(p)
			return
		"mirror":
			if player.relics.is_empty() or player.gold < p.cost:
				fx.sound("deny")
				say("You need %d gold and a relic to copy" % p.cost, Color.TOMATO)
				return
			player.gold -= p.cost
			take_relic(player.relics.keys().pick_random())
		"chance":
			if player.gold < p.cost:
				fx.sound("deny")
				say("You need %d gold" % p.cost, Color.TOMATO)
				return
			player.gold -= p.cost
			if randf() < 0.55:
				take_relic(D.roll_relic(luck() + 0.4))
			else:
				say("The shrine keeps your gold", Color.LIGHT_GRAY)
				fx.sound("deny", 0.8)
	take_group(p)
	p.cost = int(p.cost * 2.0)
	for c in p.signs:
		if c is Label3D: c.text = "%d gold" % p.cost
	fx.burst(p.position + Vector3.UP * 2, p.color, 16, 5.0)

func scrap(i: int) -> void:
	player.gold += D.scrap_value(player.bag[i])
	player.bag.remove_at(i)
	fx.sound("gold")

func is_weak(it: Dictionary) -> bool:
	## Nothing with a green arrow, and nothing better than what salvaging asks about. Never a legendary.
	return it.rarity <= clampi(settings.ask_from - 1, 1, 3) and D.item_worth(it) <= D.item_worth(player.rival(it)) * D.BETTER

func scrap_weak() -> int:
	## How many pieces it destroyed.
	var weak: Array = player.bag.filter(is_weak)
	for it in weak: scrap(player.bag.find(it))
	return weak.size()

func drop_item(i: int) -> void:
	## Out of the bag and onto the floor, where you can pick it up again.
	var it: Dictionary = player.bag[i]
	player.bag.remove_at(i)
	var way: Vector3 = player.flat_aim().rotated(Vector3.UP, randf_range(-0.7, 0.7)) * 1.6
	var at: Vector3 = player.position + way
	if not arena.solid_ground(at, 0.4) or not arena.is_clear(at, 0.2): at = player.position
	add_pickup("item", it, ground(at))
	fx.sound("click", 0.7)

# --- The forge ---

const WORKS := 2   # how much one forge does before it is cold
var ladder_used = null   # the ladder you chose
var watch_climb := false # for tests: bots climb rung by rung too
var anvil = null   # the forge you are at

func hot() -> bool:
	return anvil == null or not is_instance_valid(anvil) or anvil.heat > 0

func cool() -> void:
	if anvil != null and is_instance_valid(anvil): anvil.heat -= 1

func fusion_price() -> int:
	return price_at_floor(100)

func temper_price(it: Dictionary) -> int:
	return int((40 + 9 * floor_number) * pow(1.4, it.plus) * (1.0 if it.slot == "weapon" else 0.6))

func reforge_price(it: Dictionary) -> int:
	return int(price_at_floor(30) * [1, 1.3, 1.8, 2.6, 4.0][it.rarity])

func temper(it: Dictionary) -> bool:
	return pay(temper_price(it), func(): it.plus += 1; dread.clean(it))

func reforge(it: Dictionary) -> bool:
	return pay(reforge_price(it), func(): D.roll_affixes(it); dread.clean(it))

func pay(cost: int, run: Callable) -> bool:
	if player.gold < cost or not hot():
		fx.sound("deny")
		return false
	player.gold -= cost
	cool()
	run.call()
	player.refresh()
	player.redress()
	fx.sound("anvil")
	return true

func to_fuse(rarity: int) -> Array:
	## The three weakest things of a rarity in your bag, or nothing.
	var list: Array = player.bag.filter(func(it): return it.rarity == rarity)
	list.sort_custom(func(a, b): return D.item_worth(a) < D.item_worth(b))
	return list.slice(0, 3) if list.size() >= 3 and rarity < 4 else []

func can_fuse(rarity: int) -> bool:
	return D.open("fuse_gear") and rarity < D.top_rarity()

func fuse_items(rarity: int) -> Variant:
	var parts := to_fuse(rarity)
	if parts.is_empty() or not hot() or not can_fuse(rarity): return null
	cool()
	for it in parts: player.bag.remove_at(player.bag.find(it))
	var made := D.make_item(floor_number, 0.0, parts.pick_random().slot, 0, "", rarity + 1)
	made.fresh = true
	player.bag.append(made)
	fx.sound("level")
	return made

func fuse_relics(id: String) -> bool:
	if not D.open("fuse_relics") or id not in D.fusions_for(player.relics) or player.gold < fusion_price() or not hot(): return false
	player.gold -= fusion_price()
	cool()
	for x in D.RELICS[id].fused: player.add_relic(x, -1)
	tally("fused")
	take_relic(id)
	fx.sound("level", 0.8)
	return true

func take_boon(i: int) -> void:
	take_relic(boon_offer[i])
	if mode != "play": set_mode("play")
	go_up()

func go_up() -> void:
	## You climb hand over hand into the cloud, then the next floor begins. Bots don't watch.
	if (player.bot and not watch_climb) or not is_instance_valid(ladder_used): climb()
	else: player.take_ladder(ladder_used)

func climb() -> void:
	var way := next_ladder
	danger = way.danger
	if way.danger >= 3 or way.hidden: tally("daring")
	prize = way.prize
	changes = way.changes
	if way.scar != "": scars.append(way.scar)
	add_score(100.0 + 50.0 * danger)
	nerve = maxf(1.0, nerve - 0.25) if danger == 0 and not way.hidden else nerve + 0.25 * danger + (0.25 if way.hidden else 0.0)
	climbed += 1
	floor_number += 2 if prize == "leap" else 1
	if way.get("blood", 0.0) > 0.0: blessing({health_pct = -way.blood})
	var dark: String = Wild.OMENS[omen].get("often", "")
	if dark != "" and floor_number % 3 == 0 and dark not in changes: changes = changes + [dark]
	player.refresh()
	player.heal(player.max_hp * 0.2, true)
	if player.relics.has("egg"):
		hatching += 1
		if hatching >= 3:
			hatching = 0
			player.add_relic("egg", -1)
			var born: String = D.loose(4).pick_random() if randf() < 0.6 else "dragon"
			take_relic(born)
			say("The egg hatches! Inside is: %s" % D.RELICS[born].name, Color.GOLD)
	for i in int(player.s("r_wheel")): take_relic(D.loose(0).pick_random())
	save.best_floor = maxi(save.best_floor, known())
	if endless and floor_number % 5 == 1: suffer()
	load_floor()

func price(what: String) -> int:
	return {temper = temper_price(player.gear.weapon), flask = 40 + 5 * floor_number, heal = 20 + 4 * floor_number}[what]

func buy(what: String) -> bool:
	var cost := price(what)
	if player.gold < cost or (what == "heal" and player.hp >= player.max_hp):
		fx.sound("deny")
		return false
	player.gold -= cost
	match what:
		"temper": player.gear.weapon.plus += 1
		"flask": player.flasks += 1
		"heal": player.heal(player.max_hp, true)
	fx.sound("pickup")
	return true

var rank := 0   # place of the last climb among the records, from 1. 0: not among them

func die() -> void:
	tally("ended")
	look_for_feats()
	earned = known() * 6 + int(kills / 2.0) + int((known() - 1) / 5.0) * 25 + (150 if won else 0)
	save.run = {}
	save.echoes += earned
	rank = save.enter_score({score = int(score), floor = known(), won = won, kills = kills, time = int(run_time), weapon = player.gear.weapon.name, omen = omen, day = Time.get_date_string_from_system()})
	save.best_floor = maxi(save.best_floor, known())
	save.write()
	set_mode("dead")

func train(art: String, amount: float) -> void:
	var known: int = save.techniques().size()
	if not save.train(art, amount):
		return
	fx.sound("level")
	say("%s is now level %d" % [D.ARTS[art].name, save.arts[art].level], Color.GOLD)
	if save.techniques().size() > known:
		for t in D.TECHNIQUES:
			if t[0] == art and player.s(t[4]) == 0 and save.arts[art].level >= t[1]:
				hud.banner("NEW TECHNIQUE", t[2], t[3])
				save.mark("tech:" + t[4])
	player.refresh()

func say(words: String, color := Color.WHITE) -> void:
	hud.say(words, color)

# --- Combat services ---

func ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))

func clear_path(from: Vector3, to: Vector3) -> bool:
	return ray(from, to).is_empty()

func may_attack() -> bool:
	## Only a few enemies attack at once, so that crowds stay readable.
	var busy := 0
	for e in enemies:
		if e.state in ["windup", "lunge", "leap", "under"] and e.attack not in e.KEEP_AWAY: busy += 1
	return busy < 2 + mini(6, int(known() / 3.0)) + int(danger / 2.0) + (Pace.HARD.attackers if endless else 0)

func spawn_enemy(kind: String, at: Vector3, fierce := false):
	var e = Enemy.new()
	e.position = at
	world.add_child(e)
	var chance := 0.0 if known() < Pace.FROM.elite else minf(0.35, 0.03 + 0.01 * known()) + (Pace.HARD.fierce if endless else 0.0)
	var info: Dictionary = D.ENEMIES[kind]
	chance += change("e_fierce")
	e.setup(self, kind, not info.has("mini") and (fierce or (randf() < chance and not info.has("boss") and kind not in ["wisp", "thief"])))
	enemies.append(e)
	if info.has("hint") and kind not in save.met:
		save.met.append(kind)
		say("%s: %s" % [info.name, info.hint], Color(1, 0.85, 0.5))
	fx.burst(at + Vector3.UP * 0.3, Color(0.5, 0.4, 0.7), 10, 3.0)
	return e

func hurt_enemy(e, power: float, kind: String, poise: float, element := "") -> void:
	## kind: blade, power, summon, echo (bonus damage that triggers nothing), tick.
	if e.dead or player == null or e.out_of_reach():
		return
	e.hurt_time = 4.0
	var hot := kind in ["blade", "power"]
	if hot and e.turns_blades(player.position):
		power *= 0.5 if poise >= 3.0 else 0.15
		fx.sound("block", 1.1)
		fx.burst(e.middle(), Color(0.8, 0.85, 1), 6)
	if e.warded > 0.0:
		power *= 0.35
		if hot: fx.burst(e.middle(), Color(1, 0.85, 0.35), 5)
	if hot and e.shielded_from(player.position):
		if poise >= 3.0:
			e.break_shield()
			power *= 0.5
		else:
			power *= 0.1
			poise = 0.0
			element = ""
			fx.sound("block", 1.3)
			fx.burst(e.middle(), Color(0.8, 0.85, 1), 6)
	var crit: bool = hot and randf() < 0.05 + player.s("crit")
	if crit: power *= 1.6 + player.s("crit_damage")
	if element != "" and e.element != "":
		if e.element == element: power *= 0.5
		elif D.ELEMENTS[element].against == e.element: power *= 1.5
	var plain := power   # what repeats this cut starts from here, or every bonus below would count twice
	if e.exposed_left > 0.0: power *= 1.4
	if hot and e.hp >= e.max_hp: power *= 1.0 + player.s("opener")
	if e.elite or e.boss or e.mini: power *= 1.0 + player.s("slayer")
	if e.status: power *= 1.0 + 0.12 * e.status.size() * player.s("r_pepper")
	poise *= 1.0 + player.s("stagger")
	if e.state in ["stagger", "air", "frozen"] and kind != "tick": power *= 1.35 + 0.35 * player.s("r_belt")
	if e.brittle_left > 0.0 and poise >= 3.0:
		power *= 3.0
		e.brittle_left = 0.0
		if e.state == "frozen": e.timer = 0.0
		fx.sound("ice", 0.7)
		fx.burst(e.middle(), Color(0.7, 1, 0.95), 24, 7.0)
	power *= randf_range(0.92, 1.08) * dread.resists(kind)
	if e.boss:
		# A boss braces itself: what it loses in a second counts in full only up to a point, whatever you carry.
		var free: float = 0.022 if e.kind == "wright" else 0.045
		power = minf(power / (1.0 + maxf(0.0, e.braced - free) / 0.004), e.max_hp * 0.12)
		e.braced += power / e.max_hp
	dread.dealt(kind, minf(power, e.hp))
	e.hp -= power
	if e.kind == "wright" and e.phase < 2 and e.hp <= e.max_hp * (2 - e.phase) / 3.0:
		e.hp = e.max_hp * (2 - e.phase) / 3.0   # no blow is big enough to skip what comes next
		e.next_phase()
		return
	if kind != "tick": e.flash = 0.07
	if e.state == "air" and kind == "blade":
		e.cut_in_air()
	var away: Vector3 = e.position - player.position
	away.y = 0
	if kind not in ["summon", "tick"] and e.state != "air":
		if e.boss: e.knock += away.normalized() * poise * 0.4
		else: e.shoved(away.normalized(), poise)
	var color := Color(1, 0.8, 0.2) if crit else (Color(0.6, 1, 0.8) if kind == "summon" else Color.WHITE)
	if element != "" and not crit: color = D.ELEMENTS[element].color.lightened(0.25)
	fx.number(e.position + Vector3(0, e.height, 0), str(maxi(1, roundi(power))), color, crit)
	match kind:
		"blade":
			fx.sound("crit" if crit else "hit")
			fx.burst(e.middle(), Color(1, 0.35, 0.25) if element == "" else color, 12 if crit else 7)
			player.drain(minf(power, e.max_hp) * player.s("leech"))
			train("blade", 1.5)
			if e.status.has("storm"): arc_from(e, plain * 0.35)
			if crit and player.s("wolf_crit") > 0 and randf() < D.UNIQUES.wolf_crit.chance:
				summon("wolf", 1)
			on_cut(e, plain, crit)
			if player.s("r_yarn") + player.s("r_silk") > 0:
				var tied := 0
				for x in enemies.duplicate():
					if x == e or x.dead or tied >= 5 or x.position.distance_to(e.position) > 10.0 or (x.kind != e.kind and player.s("r_silk") <= 0): continue
					tied += 1
					fx.beam(e.middle(), x.middle(), Color(1, 0.3, 0.4), 0.03)
					hurt_enemy(x, plain * (0.12 * player.s("r_yarn") + 0.2 * player.s("r_silk")), "echo", 0.0)
			if e.dead: return
		"power": train("sorcery", 2.0)
		"summon": train("calling", 1.0)
	if e.hp <= 0.0:
		if e.gets_up(poise, element): return
		kill_enemy(e, kind)
		return
	if poise > 0.0: e.lose_poise(poise)
	if kind != "tick": e.apply_element(element)
	deep.hurt(e, kind)

# --- Relic effects ---
# Chances add up without a limit: 130% means one for certain and a 30% chance of a second.

func roll_times(chance: float) -> int:
	return int(chance) + int(randf() < fmod(chance, 1.0))

func on_cut(e, power: float, crit: bool) -> void:
	var p = player
	if p.s("skyfall") > 0 and p.cuts_landed % D.UNIQUES.skyfall.every == 0: meteor(ground(e.position), p.magic_power() * D.UNIQUES.skyfall.strength, "fire")
	var fate: float = 1.0 + p.s("r_fate")
	for pair in [["r_foxfire", "fire"], ["r_icicle", "frost"], ["r_bell", "storm"], ["r_toad", "venom"]]:
		if p.s(pair[0]) > 0 and not e.dead and randf() < 0.1 * p.s(pair[0]) * fate: e.apply_element(pair[1])
	if p.s("r_kite") > 0 and p.air_time > 0.1 and randf() < 0.35 * p.s("r_kite") * fate: lightning(e.middle(), p.magic_power() * 0.7, 2, "echo", null, "storm")
	if p.s("r_weather") > 0 and not e.dead and randf() < 0.12 * p.s("r_weather") * fate: e.apply_element(D.ELEMENTS.keys().pick_random())
	if p.s("r_talisman") > 0:
		for i in mini(6, roll_times(0.08 * p.s("r_talisman") * fate)): homing("talisman", p.eye() + Vector3.UP * 0.4, power * 0.5)
	if p.s("r_chain") > 0 and randf() < 0.2 * fate and not e.dead: lightning(e.middle(), power * 0.4, 2 + int(p.s("r_chain")), "echo", null, "storm")
	if p.s("r_twin") > 0 and not e.dead:
		for i in mini(3, roll_times(0.1 * p.s("r_twin") * fate)):
			if not e.dead: hurt_enemy(e, power, "echo", 0.0)
	if crit and p.s("r_dice") > 0:
		for x in p.powers:
			if x != null: x.wait -= 0.4 * p.s("r_dice")
	if p.s("r_needle") > 0 and not e.dead and not e.boss and e.hp < e.max_hp * minf(0.25, 0.06 * p.s("r_needle")):
		fx.number(e.middle(), "EXECUTED", Color(1, 0.3, 0.4), true)
		kill_enemy(e, "echo")

func homing(kind: String, at: Vector3, power: float) -> void:
	shoot(player, kind, at, Vector3(randf_range(-1, 1), randf_range(0.2, 0.8), randf_range(-1, 1)).normalized(), power, "fire" if kind == "foxfire" else "")

func on_dash(way: Vector3) -> void:
	var p = player
	if p.s("r_kunai") > 0:
		var count := mini(15, int(3 * p.s("r_kunai")))
		for i in count: shoot(p, "kunai", p.eye() - Vector3.UP * 0.3, way.rotated(Vector3.UP, (i - (count - 1) / 2.0) * 0.12), p.cut_power() * 0.35, "")
	if p.s("r_decoy") > 0 and p.decoy_wait <= run_time:
		p.decoy_wait = run_time + 6.0 / (0.7 + 0.3 * p.s("r_decoy"))
		summon("double", 1, p.position)
	if p.s("r_tails") > 0:
		for i in 9: shoot(p, "foxfire", p.eye(), Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 9) + Vector3.UP * 0.3, p.cut_power() * 0.3 * p.s("r_tails"), "fire")
	if p.s("dash_blast") > 0:
		var at: Vector3 = p.position
		delayed.append({time = 0.2, run = func():
			fx.sphere(at + Vector3.UP, 3.5 * p.area(), Color(1, 0.7, 0.3))
			fx.sound("boom", 1.3)
			blast(at, 3.5 * p.area(), p.cut_power() * D.UNIQUES.dash_blast.strength, "echo", 3.0)})

func on_kill(e, at: Vector3, by: String) -> void:
	## Explosions do not set off more explosions, or one cut would clear a room.
	var p = player
	tally("kills")
	var fate: float = 1.0 + p.s("r_fate")
	if p.s("r_gourd") > 0 and by != "echo":
		fx.sphere(at + Vector3.UP, 3.2 * p.area(), Color(1, 0.6, 0.2))
		fx.sound("boom", 1.4)
		# A moment later, so that chains of explosions can be seen.
		delayed.append({time = 0.08, run = func(): blast(at, 3.2 * p.area(), p.cut_power() * 0.5 * p.s("r_gourd"), "echo", 2.0)})
	if p.s("r_firework") > 0 and by != "echo":
		for i in int(3 * p.s("r_firework")): homing("foxfire", at + Vector3.UP * 1.5, p.magic_power() * 0.6)
	if p.s("r_lantern") > 0: p.heal(2.0 * p.s("r_lantern"))
	if p.s("r_wolf") > 0 and randf() < 0.06 * p.s("r_wolf") * fate and summons.size() < 8: summon("wolf", 1, at)
	if p.s("r_void") > 0 and randf() < 0.08 * p.s("r_void") * fate: zone("void", at, 5.0 * p.area(), 2.0, p.magic_power() * 0.5, "")

func zone(kind: String, at: Vector3, size: float, seconds: float, power: float, element: String) -> void:
	var z := Zone.new()
	world.add_child(z)
	z.setup(self, kind, at, size, seconds, power, element)

func ground(at: Vector3) -> Vector3:
	return Vector3(at.x, arena.ground_y(at), at.z)

func arc_from(e, power: float) -> void:
	## Shocked enemies pass part of each cut to the nearest other one.
	var best = null
	var near := 7.0
	for o in enemies:
		var d: float = o.position.distance_to(e.position)
		if o != e and not o.dead and d < near:
			near = d
			best = o
	if best != null:
		fx.bolt(e.middle(), best.middle(), D.ELEMENTS.storm.color)
		hurt_enemy(best, power, "echo", 0.0)

func react(e, a: String, b: String) -> void:
	## Two elements meeting on one enemy.
	var key := D.reaction_key(a, b)
	var info: Dictionary = D.REACTIONS[key]
	var at: Vector3 = e.position
	var power: float = player.magic_power() * (1.0 + 0.5 * player.s("r_prism"))
	fx.number(e.middle() + Vector3.UP * 0.8, info.name, info.color, true)
	fx.burst(e.middle(), info.color, 24, 8.0)
	reactions_seen[key] = true
	tally("reactions")
	train("sorcery", 5.0)
	match key:
		"fire+frost":
			fx.sound("ice", 0.8)
			hurt_enemy(e, power * 2.4, "echo", 6.0)
		"fire+venom":
			fx.sphere(at + Vector3.UP, 4.5, info.color)
			fx.sound("boom")
			blast(at, 4.5, power * 1.6, "echo", 2.0)
		"fire+storm":
			fx.sphere(at + Vector3.UP, 3.5, info.color)
			fx.sound("boom", 1.3)
			for o in blast(at, 3.5, power * 1.0, "echo", 2.0):
				o.launch(9.0)
		"frost+storm":
			fx.sound("zap", 0.7)
			e.exposed_left = 6.0
			hurt_enemy(e, power * 0.8, "echo", 1.0)
		"frost+venom":
			fx.sound("ice")
			e.freeze(2.6)
		"storm+venom":
			fx.sound("zap")
			for o in enemies.duplicate():
				if o != e and not o.dead and o.position.distance_to(at) < 7.5:
					fx.bolt(e.middle(), o.middle(), info.color)
					for el in [a, b]:
						if el != o.element: o.status[el] = o.STATUS_TIME
					hurt_enemy(o, power * 0.7, "echo", 1.0)

func kill_enemy(e, by: String) -> void:
	if e.dead:
		return
	e.dead = true
	enemies.erase(e)
	e.collision_layer = 0
	e.queue_free()
	fx.sound("die", 1.0, e.position)
	if e.boss: fx.sound("v_boss", 0.8)
	fx.burst(e.middle(), e.info.color.lightened(0.4), 26, 7.0)
	if e == boss:
		boss = null
		if e.kind == "wright": for x in enemies.duplicate(): if x != e and not x.dead: kill_enemy(x, "none")
		hit_stop(0.35)
		say("%s falls." % e.title, Color.GOLD)
	if by == "none":
		return
	match e.kind:
		"chanter": for x in enemies: x.warded = 0.0
		"jar": if by != "fall": for i in 2: spawn_enemy.call_deferred("jarling", arena.free_spot(0.0, e.position) if arena.over_pit(e.position) else e.position + Vector3(0.5 if i else -0.5, 0.1, 0))
	kills += 1
	deep.slain(e)
	dread.slain(e)
	var big: bool = e.elite or e.boss or e.mini
	add_score(e.info.gold * (2.0 if e.elite else 1.0))
	player.rush = minf(D.UNIQUES.rush.most / D.UNIQUES.rush.each, player.rush + 1.0)
	if player.s("rush") > 0: player.refresh()
	if player.s("r_sun") > 0:
		sun_kills += 1
		if sun_kills >= 12:
			sun_kills = 0
			fx.sphere(player.position + Vector3.UP, 14.0, Color(1, 0.8, 0.3), 0.7)
			fx.sound("fire", 0.7)
			blast(player.position, 14.0, player.magic_power() * 2.0 * player.s("r_sun"), "echo", 3.0, "fire")
	player.gold += int(ceil(e.info.gold * 0.4 * Pace.DIALS.gold * (1.0 + 0.05 * floor_number) * (2.0 if e.elite else 1.0) * (1.0 + player.s("gold")) * (1.0 + change("w_bounty"))))
	if by == "power" and player.s("overflow") > 0:
		for p in player.powers:
			if p != null: p.wait = minf(p.wait, 0.4)
	var at: Vector3 = ground(e.position) + Vector3.UP * 0.05
	if arena.over_pit(at): at = ground(player.safe_spot) + Vector3.UP * 0.05
	on_kill(e, at, by)
	if kind_of(e) == "thief":
		purse(70)
		offer([["relic", D.roll_relic(luck() + 0.5, 1)], ["item", D.make_item(floor_number, luck() + 0.5, "", 2)]], at)
	elif e.mini and (room == null or room.kind != "miniboss"): add_pickup("relic", D.roll_relic(luck() + 0.4, 1), at)
	if e.has_meta("loot"):
		add_pickup("relic", D.roll_relic(luck() + 1.0, 1), at)
		add_pickup("item", D.make_item(floor_number, luck() + 0.8, "", 2), at + Vector3(1.6, 0, 0))
	if randf() < (0.3 if e.elite else 0.015) * Pace.DIALS.drops * (1.0 + player.s("luck") * 0.5):
		add_pickup("item", D.make_item(floor_number, luck(), "", 1 if e.elite else 0), at)
	elif randf() < 0.006 * Pace.DIALS.drops: add_pickup("relic", D.roll_relic(luck()), at)
	elif randf() < 0.07 + change("w_orbs"): add_pickup("orb", null, at)
	if player.s("kill_blast") > 0 and by != "echo":
		fx.sphere(e.middle(), 3.0, Color.ORANGE)
		blast(at, 3.0, player.magic_power() * D.UNIQUES.kill_blast.strength, "echo", 1.0)
	if change("w_raise") > 0 and randf() < change("w_raise") and summons.size() < 8:
		summon("wolf", 1, at)
	if change("w_volatile") > 0:
		var hurt: float = e.damage * 1.2
		fx.sphere(at + Vector3.UP * 0.2, 1.2, Color.RED, 0.6)
		delayed.append({time = 0.6, run = func():
			fx.sphere(at, 3.0, Color(1, 0.4, 0.1))
			fx.sound("boom")
			blast(at, 3.0, player.magic_power(), "echo", 1.0)
			if player.position.distance_to(at) < 3.0: player.take_hit(hurt, at, false)})

func kind_of(e) -> String: return e.kind

func blast(at: Vector3, reach: float, power: float, kind: String, poise: float, element := "") -> Array:
	var hits := []
	for e in enemies.duplicate():
		if not e.dead and Vector2(e.position.x - at.x, e.position.z - at.z).length() < reach + e.radius:
			hits.append(e)
			hurt_enemy(e, power, kind, poise, element)
	return hits

func lightning(from: Vector3, power: float, count: int, kind: String, aim = null, element := "") -> void:
	fx.sound("zap")
	var done := []
	var at := from
	for i in count:
		var best = null
		var score := 14.0 if i == 0 else 8.0
		for e in enemies:
			if e in done or e.dead:
				continue
			var d: float = at.distance_to(e.middle())
			if i == 0 and aim != null:
				var angle: float = aim.angle_to(e.middle() - at)
				if angle > 0.7 or not clear_path(at, e.middle()):
					continue
				d *= 0.4 + angle
			if d < score:
				score = d
				best = e
		if best == null:
			break
		done.append(best)
		fx.bolt(at, best.middle(), Color(0.75, 0.8, 1))
		at = best.middle()
	for e in done: hurt_enemy(e, power, kind, 1.5, element)

func shoot(from_body, kind: String, at: Vector3, way: Vector3, power: float, element: String, size := 1.0) -> void:
	var shot = Shot.new()
	world.add_child(shot)
	shot.position = at
	shot.size = size
	shot.setup(self, from_body, kind, way, power, element)
	shots.append(shot)

func meteor(at: Vector3, power: float, element := "fire", size := 1.0, fall := 0.9) -> void:
	var color: Color = D.ELEMENTS[element].color if element != "" else Color(1, 0.75, 0.95)
	var rock := Node3D.new()
	rock.position = at + Vector3(4, 26, 0)
	rock.add_child(Fx.mesh(Fx.gem(0.7 * size, 1.5 * size), Fx.glow(color.lightened(0.45), 1.6)))
	rock.add_child(Fx.puffs(color, {ragged = 0.9, add = true, size = 2.6 * size, amount = 22, life = 0.45, speed = 1.0, grow = 0.3, energy = 1.3}))
	world.add_child(rock)
	rock.create_tween().tween_property(rock, "position", at, fall).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	delayed.append({time = fall, run = func():
		rock.queue_free()
		fx.sphere(at, 5.0 * size, color, 0.5)
		fx.sound("boom", 0.8 if size > 0.8 else 1.5)
		if size > 0.8: player.add_shake(0.14)
		blast(at, 5.0 * size, power, "power", 5.0 * minf(1.0, size), element)})

func shockwave(at: Vector3, power: float) -> void:
	var w = Shockwave.new()
	w.game = self
	w.power = power
	world.add_child(w)
	w.position = ground(at)
	fx.sound("boom", 0.8)

func summon(kind: String, level: int, at = null) -> void:
	if summons.size() >= 10:
		lose_summon(summons.filter(func(x): return x.kind != "stray")[0])
	var s = Summon.new()
	world.add_child(s)
	s.setup(self, kind, level)
	s.position = at if at != null else player.position + Vector3(randf_range(-1, 1), 0.2, randf_range(-1, 1))
	summons.append(s)
	fx.burst(s.position + Vector3.UP, s.info.color)

var shaking := false
func on_stagger(e) -> void:
	## The Temple Gong. One stroke, not a chain without end.
	if shaking or player == null or player.s("r_gong") <= 0: return
	shaking = true
	fx.sound("parry", 0.5, e.position)
	fx.sphere(e.middle(), 5.0, Color(1, 0.8, 0.35))
	for x in enemies.duplicate(): if x != e and x.position.distance_to(e.position) < 5.0 + x.radius: x.lose_poise(3.0 * player.s("r_gong"))
	shaking = false

func lose_summon(s) -> void:
	summons.erase(s)
	fx.burst(s.position + Vector3.UP, s.info.color)
	s.queue_free()

func hit_stop(seconds: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Engine.time_scale = 0.05
	slow_until = maxi(slow_until, Time.get_ticks_msec() + int(seconds * 1000))
