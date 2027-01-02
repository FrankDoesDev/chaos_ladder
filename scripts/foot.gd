extends Node3D
## The foot of the ladder: what you see behind the title and between climbs.
## The title looks up the tower. Opening a save file lowers the view to your character.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")
const Doll := preload("res://scripts/doll.gd")

const LADDER := Vector3(3.6, 0, 0.9)
const HERO := Vector3(1.05, 0, 3.2)
const UP := [Vector3(-1.0, 1.0, 6.4), Vector3(-0.8, 11.5, -2.5)]       # from, toward
const ROLL := deg_to_rad(20.0)   # tips the title view, so that the ladder clears the name
const LEVEL := [Vector3(0.1, 1.5, 7.4), Vector3(0.35, 1.45, 0.0)]

var game
var hero: Node3D
var low := 0.0      # 0 looks up, 1 looks at your character
var time := 0.0

func _ready() -> void:
	ladder()
	motes()

func ladder() -> void:
	## Every rung was a sword once.
	var gold := Fx.glow(Color(1.0, 0.78, 0.4), 0.35)
	var root := Node3D.new()
	root.position = LADDER
	root.rotation.y = -0.32
	add_child(root)
	for x in [-0.62, 0.62]: root.add_child(Fx.mesh(Fx.box(Vector3(0.13, 70, 0.13)), gold, Vector3(x, 35, 0)))
	for i in 90:
		var y := 0.55 + i * 0.75
		if i > 21:
			root.add_child(Fx.mesh(Fx.box(Vector3(1.24, 0.09, 0.09)), gold, Vector3(0, y, 0)))
			continue
		var item := D.make_item(1 + i, 0.0, "weapon", 0, ["longsword", "katana", "greatsword", "rapier"][i % 4], 2)
		var sword := Look.weapon(item, Look.blade_skin(item))
		sword.rotation = Vector3(0, -PI / 2 if i % 2 else PI / 2, 0)
		sword.position = Vector3(-0.55 if i % 2 else 0.55, y, 0)
		root.add_child(sword)

func motes() -> void:
	## Sparks drifting up the tower.
	if DisplayServer.get_name() == "headless": return
	var p := CPUParticles3D.new()
	p.amount = 70
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(9, 0.5, 4)
	p.position.z = -3.5
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.7
	p.scale_amount_min = 0.4
	p.angular_velocity_min = -90
	p.angular_velocity_max = 90
	p.mesh = Fx.box(Vector3.ONE * 0.05)
	p.material_override = Fx.glow(game.region_info().accent.lightened(0.45), 1.6, 0.9)
	add_child(p)

func dress() -> void:
	## Your character, in what the climb you are on has given you.
	if hero != null: hero.queue_free()
	hero = Doll.new()
	hero.position = HERO
	hero.rotation.y = PI - 0.3
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.6, 1.9, -1.9)
	lamp.omni_range = 4.5
	lamp.light_energy = 1.1
	lamp.light_color = Color(1, 0.93, 0.82)
	add_child(hero)
	wear(hero, game.save)
	hero.add_child(lamp)

static func wear(doll: Node3D, save) -> void:
	var kit: Dictionary = save.run.get("kit", {})
	var gear: Dictionary = kit.get("gear", {})
	if gear.is_empty(): gear = {weapon = D.make_item(1, 0.0, "weapon", 0, D.START.weapon, 0)}
	doll.dress(gear, save.look, kit.get("relics", {}))
	hold(doll, gear.weapon)

static func hold(doll: Node3D, item: Dictionary) -> void:
	var w := Look.weapon(item, Look.blade_skin(item))
	w.rotation = Vector3(-PI / 2 if D.form(item.type) == "claws" else -1.05, 0, 0)
	doll.right_hand.add_child(w)

func goal() -> float:
	return 1.0 if game.mode == "hub" else 0.0

func jump() -> void:
	low = goal()
	aim()

func _process(dt: float) -> void:
	if game.mode not in game.MENUS: return
	time += dt
	low = move_toward(low, goal(), dt / 1.1)
	if hero != null: hero.pose(dt, null)
	aim()

func aim() -> void:
	var t := smoothstep(0.0, 1.0, low)
	var sway := Vector3(sin(time * 0.17) * 0.5, sin(time * 0.23) * 0.15, 0) * (1.0 - 0.6 * t)
	var cam: Camera3D = game.hub_camera
	cam.fov = lerpf(72.0, 46.0, t)
	cam.position = UP[0].lerp(LEVEL[0], t) + sway
	var a := Basis.looking_at(UP[1] - UP[0]).get_rotation_quaternion() * Quaternion(Vector3.BACK, ROLL)
	var b := Basis.looking_at(LEVEL[1] - LEVEL[0]).get_rotation_quaternion()
	cam.quaternion = a.slerp(b, t)
