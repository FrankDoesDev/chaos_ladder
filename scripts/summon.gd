extends CharacterBody3D
## Fights for the player: wolf, blade or golem.

const Fx := preload("res://scripts/fx.gd")
const KINDS := {
	wolf = {life = 30.0, speed = 8.5, hit = 0.75, every = 0.7, reach = 1.5, color = Color(0.4, 0.9, 0.9)},
	blade = {life = 20.0, speed = 11.0, hit = 0.42, every = 0.55, reach = 1.3, color = Color(1, 0.85, 0.5)},
	golem = {life = 25.0, speed = 3.4, hit = 2.2, every = 1.6, reach = 2.3, color = Color(0.7, 0.65, 0.55)},
}

var game
var kind := ""
var info: Dictionary
var life := 1.0
var wait := 0.0
var power := 1.0
var hp := 9999.0
var body: Node3D
var time := randf() * 10.0

func setup(new_game, new_kind: String, level: int) -> void:
	wall_min_slide_angle = 0.0
	floor_block_on_wall = false
	game = new_game
	kind = new_kind
	info = KINDS[kind]
	life = info.life
	power = 1.0 + 0.35 * (level - 1)
	collision_layer = 0
	collision_mask = 1
	if kind == "golem":
		hp = game.player.max_hp * 2.5 * power
	var shape := CollisionShape3D.new()
	var b := SphereShape3D.new()
	b.radius = 0.35
	shape.shape = b
	shape.position.y = 0.4
	add_child(shape)
	body = Node3D.new()
	add_child(body)
	var skin := Fx.glow(info.color, 0.9 if kind != "golem" else 0.15)
	match kind:
		"wolf":
			body.add_child(Fx.mesh(Fx.box(Vector3(0.35, 0.4, 1.0)), skin, Vector3(0, 0.65, 0)))
			body.add_child(Fx.mesh(Fx.box(Vector3(0.28, 0.3, 0.45)), skin, Vector3(0, 0.9, -0.65)))
			for x in [-0.13, 0.13]:
				for z in [-0.38, 0.38]:
					body.add_child(Fx.mesh(Fx.box(Vector3(0.09, 0.5, 0.09)), skin, Vector3(x, 0.25, z)))
		"blade":
			body.add_child(Fx.mesh(Fx.box(Vector3(0.03, 0.08, 0.9)), skin, Vector3(0, 1.4, 0)))
			body.add_child(Fx.mesh(Fx.box(Vector3(0.05, 0.28, 0.05)), skin, Vector3(0, 1.4, 0.35)))
		"golem":
			body.add_child(Fx.mesh(Fx.box(Vector3(1.3, 1.2, 0.8)), skin, Vector3(0, 1.5, 0)))
			body.add_child(Fx.mesh(Fx.box(Vector3(0.5, 0.45, 0.5)), skin, Vector3(0, 2.35, 0)))
			for x in [-1, 1]:
				body.add_child(Fx.mesh(Fx.box(Vector3(0.4, 1.4, 0.4)), skin, Vector3(x * 0.9, 1.2, 0)))
				body.add_child(Fx.mesh(Fx.box(Vector3(0.45, 0.9, 0.45)), skin, Vector3(x * 0.35, 0.45, 0)))

func _physics_process(dt: float) -> void:
	if not game.playing():
		return
	life -= dt
	wait -= dt
	time += dt
	if life <= 0.0 or hp <= 0.0:
		game.lose_summon(self)
		return
	var foe = null
	var near := 40.0
	for e in game.enemies:
		var d: float = position.distance_to(e.position) - e.radius
		if d < near:
			near = d
			foe = e
	var goal: Vector3 = foe.position if foe != null else game.player.position
	var gap := goal - position
	gap.y = 0
	var way := gap.normalized()
	var go := Vector3.ZERO
	if (foe != null and near > info.reach * 0.7) or (foe == null and gap.length() > 3.0):
		go = game.arena.way_to(position, goal, self) * info.speed
	elif foe != null and wait <= 0.0:
		wait = info.every
		body.position.z = -0.5
		var hit: float = game.player.magic_power() / (1.0 + game.player.s("spell") + game.player.s("damage") * 0.4)
		game.hurt_enemy(foe, hit * info.hit * power * (1.0 + game.player.s("summon")), "summon", 3.0 if kind == "golem" else 0.4)
	if gap.length() > 0.2:
		rotation.y = lerp_angle(rotation.y, atan2(-way.x, -way.z), minf(1.0, 12.0 * dt))
	velocity = Vector3(go.x, velocity.y - 17.0 * dt, go.z)
	move_and_slide()
	body.position = body.position.lerp(Vector3(0, sin(time * 9.0) * 0.07, 0), minf(1.0, 8.0 * dt))
	if gap.length() > 45.0 or position.y < game.arena.ground_y(game.player.position) - 9.0:
		position = game.player.position

func take_hit(amount: float, _from: Vector3, _can_parry: bool, _attacker = null) -> String:
	hp -= amount
	return "hit"
