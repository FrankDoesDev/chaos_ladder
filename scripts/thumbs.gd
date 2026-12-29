extends Node
## Takes a picture of each item's model the first time a menu needs its icon.

const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")
const D := preload("res://scripts/data.gd")

static var ready_made := {}   # key: Texture2D
static var line := []
static var blank: Texture2D

const BOOTHS := 3
var booths := []   # {stage, holder, wait, key}

static func fetch(key: String) -> Texture2D:
	if ready_made.has(key): return ready_made[key]
	if blank == null: blank = ImageTexture.create_from_image(Image.create_empty(4, 4, false, Image.FORMAT_RGBA8))
	if key not in line: line.append(key)
	return blank

static func model(key: String) -> Node3D:
	var a := key.trim_prefix("@").split("/")
	match a[0]:
		"relic": return Look.relic(a[1])
		"rune": return Look.rune(a[1])
		"item": return Look.item({slot = a[1], type = a[2], style = a[3], rarity = int(a[4]), hue = float(a[5]), shape = int(a[6])})
	return Node3D.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for id in D.RELICS: fetch("@relic/" + id)  # these are needed at a moment's notice
	for i in BOOTHS:
		var stage := SubViewport.new()
		stage.size = Vector2i(160, 160)
		stage.transparent_bg = true
		stage.own_world_3d = true
		stage.msaa_3d = Viewport.MSAA_4X
		stage.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(stage)
		add_studio(stage, Vector3(0, 0, 3), 24)
		var holder := Node3D.new()
		stage.add_child(holder)
		booths.append({stage = stage, holder = holder, wait = 0, key = ""})

static func add_studio(view: SubViewport, at: Vector3, fov: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.position = at
	cam.fov = fov
	view.add_child(cam)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 38, 0)
	view.add_child(sun)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.95)
	env.ambient_light_energy = 0.75
	cam.environment = env
	return cam

func _process(_dt: float) -> void:
	if DisplayServer.get_name() == "headless":
		line.clear()
		return
	for b in booths:
		if b.key != "":
			b.wait -= 1
			if b.wait > 0: continue
			ready_made[b.key] = ImageTexture.create_from_image(outlined(b.stage.get_texture().get_image()))
			b.key = ""
		if line:
			b.key = line.pop_back()  # the newest wish is what is on screen now
			for c in b.holder.get_children(): c.free()
			var m := model(b.key)
			b.holder.add_child(m)
			m.rotation = Vector3(0, 0, -0.75) if b.key.begins_with("@item/weapon") else Vector3(0.12, 0.35, 0)
			b.stage.render_target_update_mode = SubViewport.UPDATE_ONCE
			b.wait = 2

static func outlined(img: Image) -> Image:
	## A dark edge, so that icons read on any background.
	var shade := img.duplicate()
	shade.adjust_bcs(0.0, 1.0, 1.0)
	var all := Rect2i(Vector2i.ZERO, img.get_size())
	var out := Image.create_empty(img.get_width(), img.get_height(), false, img.get_format())
	for o in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3), Vector2i(2, 2), Vector2i(-2, 2), Vector2i(2, -2), Vector2i(-2, -2)]: out.blend_rect(shade, all, o)
	out.blend_rect(img, all, Vector2i.ZERO)
	return out
