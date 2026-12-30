extends Node3D
## Your character, dressed in what you wear. Feet at the origin, facing -Z.

const D := preload("res://scripts/data.gd")
const Look := preload("res://scripts/look.gd")
const Models := preload("res://scripts/models.gd")
const Fx := preload("res://scripts/fx.gd")
const Dangle := preload("res://scripts/dangle.gd")

const HAIR := [Color(0.12, 0.1, 0.16), Color(0.95, 0.9, 0.95), Color(1, 0.82, 0.4), Color(0.9, 0.3, 0.3), Color(0.4, 0.6, 1), Color(1, 0.6, 0.8), Color(0.45, 0.85, 0.6), Color(0.6, 0.4, 0.9), Color(0.5, 0.3, 0.2)]
const EYES := [Color(0.3, 0.6, 1), Color(0.9, 0.25, 0.3), Color(0.35, 0.85, 0.45), Color(1, 0.75, 0.2), Color(0.75, 0.4, 1), Color(0.4, 0.3, 0.25)]
const SKIN := [Color(1, 0.87, 0.77), Color(0.93, 0.74, 0.58), Color(0.72, 0.5, 0.36), Color(0.45, 0.3, 0.22), Color(0.8, 0.85, 1)]
const DYES := [null, Color(0.92, 0.2, 0.2), Color(1, 0.55, 0.15), Color(1, 0.85, 0.3), Color(0.35, 0.8, 0.4), Color(0.25, 0.75, 0.85), Color(0.25, 0.4, 0.95), Color(0.6, 0.3, 0.9), Color(1, 0.5, 0.75), Color(0.96, 0.95, 0.92), Color(0.14, 0.13, 0.18)]
const HANGING := ["lantern", "censer", "bell"]  # held from above
const HAIR_STYLES := ["Spiky", "Long", "Twin tails", "Short", "Ponytail"]

var head: Node3D
var torso: Node3D
var legs := []
var left_arm: Node3D
var right_arm: Node3D
var cape: Node3D
var relics: Node3D
var time := 0.0

func dress(gear: Dictionary, look: Dictionary, owned := {}, armed := false) -> void:
	## armed: the player holds the weapons, the hands here stay empty.
	for c in get_children(): c.queue_free()
	legs = []
	cape = null
	var skin: Color = SKIN[look.skin]
	torso = Node3D.new()
	torso.position.y = 0.72
	add_child(torso)
	var flesh := {skin = Models.paint(skin)}
	torso.add_child(Models.build("h_torso", flesh))
	for x in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(x * 0.1, 0.7, 0)
		add_child(leg)
		leg.add_child(Models.build("h_leg"))
		var b := worn(gear, look, "boots")
		if b.is_empty():
			var shoe := Models.build("h_shoe")
			shoe.position.y = -0.7
			leg.add_child(shoe)
		else:
			var boot := Look.boot(b[0], b[1], b[2])
			boot.position.y = -0.7
			leg.add_child(boot)
		legs.append(leg)
		var arm := Node3D.new()
		arm.position = Vector3(x * 0.24, 0.42, 0)
		torso.add_child(arm)
		arm.add_child(Models.build("h_arm"))
		var g := worn(gear, look, "gloves")
		if g.is_empty():
			var hand := Models.build("h_hand", flesh)
			hand.position.y = -0.44
			arm.add_child(hand)
		else:
			var glove := Look.glove(g[0], g[1], g[2])
			glove.position.y = -0.46
			arm.add_child(glove)
		if x < 0: left_arm = arm
		else: right_arm = arm
	var c := worn(gear, look, "chest")
	if not c.is_empty(): torso.add_child(Look.chest(c[0], c[1], c[2]))
	var k := worn(gear, look, "cape")
	if not k.is_empty():
		cape = Look.cape(k[0], k[1], k[2])
		cape.position = Vector3(0, 0.46, 0.2)
		torso.add_child(cape)
	if gear.has("amulet"): Look.part(torso, "gem", Vector3(0.045, 0.11, 0), Vector3(0, 0.36, -0.22), Color.from_hsv(gear.amulet.hue, 0.75, 1), Vector3.ZERO, 0.8)
	build_head(skin, HAIR[look.hair_color], EYES[look.eyes], look.hair, worn(gear, look, "helm"))
	if gear.has("offhand") and twin(gear):  # both hands are full: it hangs from the belt
		var off := Look.offhand(gear.offhand)
		off.position = Vector3(-0.24, -0.1, 0.1)
		off.rotation.y = PI / 2
		off.scale = Vector3.ONE * 0.6
		torso.add_child(off)
	elif not armed and (gear.has("offhand") or twin(gear)):
		var hand := left_hold(gear, null if not twin(gear) else Look.blade_skin(gear.weapon))
		hand.position = Vector3(0, -0.52, -0.02)
		hand.scale *= 1.3
		left_arm.add_child(hand)
	relics = Node3D.new()  # your rarest relics float around you
	relics.position.y = 1.15
	add_child(relics)
	var ids: Array = owned.keys()
	ids.sort_custom(func(a, b): return D.RELICS[a].rarity > D.RELICS[b].rarity)
	ids = ids.slice(0, 8)
	for i in ids.size():
		var r := Look.relic(ids[i])
		r.scale = Vector3.ONE * 0.24
		r.position = Vector3(sin(TAU * i / ids.size()), sin(i * 2.4) * 0.2, cos(TAU * i / ids.size())) * 0.85
		relics.add_child(r)

static func twin(gear: Dictionary) -> bool:
	return gear.has("weapon") and D.WEAPONS[gear.weapon.type].get("twin", false)

static func left_hold(gear: Dictionary, blade: Material) -> Node3D:
	## What the left hand holds, with the hand at the origin. Blades point ahead, a lantern hangs from its ring.
	if twin(gear): return Look.weapon(gear.weapon, blade)
	var root := Node3D.new()
	var off := Look.offhand(gear.offhand)
	off.scale = Vector3.ONE * 0.62
	match gear.offhand.type:
		"dagger":
			off.rotation.x = -PI / 2
			off.position = Vector3(0, 0, -0.08)
			off.scale = Vector3.ONE * 0.72
		"lantern":
			root.free()
			root = Dangle.new()
			root.position = Vector3(0, -0.04, -0.07)
			off.position.y = -0.24
			off.scale = Vector3.ONE * 0.75
		"shield": off.position = Vector3(0, 0.04, -0.12)
		"orb": off.position = Vector3(0, 0.24, -0.05)
		"fan": off.position = Vector3(0, 0.14, -0.04)
		"grimoire": off.position = Vector3(0, 0.16, -0.05)
		"bell": off.position = Vector3(0, -0.12, 0)
		"skull":
			off.position = Vector3(0, 0.2, -0.05)
			off.rotation.y = PI - 0.5  # it likes to look at you
		"banner": off.position = Vector3(0, 0.12, 0)
		"censer":
			root.free()
			root = Dangle.new()
			root.position = Vector3(0, -0.04, -0.07)
			off.position.y = -0.3
	root.add_child(off)
	return root

static func worn(gear: Dictionary, look: Dictionary, slot: String) -> Array:
	## Style and colors to show for a slot, or nothing. The wardrobe can override both.
	var style: String = gear[slot].style if gear.has(slot) else ""
	var chosen: String = look.get(slot, "")
	if chosen == "hidden": return []
	if chosen != "": style = chosen
	if style == "": return []
	var s: Dictionary = D.SETS[style]
	return [style, s.main if look.main == 0 else DYES[look.main], s.accent if look.accent == 0 else DYES[look.accent]]

func build_head(skin: Color, hair: Color, eyes: Color, style: int, hat: Array) -> void:
	head = Node3D.new()
	head.position = Vector3(0, 0.76, 0)
	torso.add_child(head)
	var dark := Models.paint(hair.darkened(0.35))
	head.add_child(Models.build("h_head", {skin = Models.paint(skin), iris = Fx.glow(eyes, 0.5), hair2 = dark}))
	head.add_child(Models.build("hair_%d%s" % [style, "" if hat.is_empty() else "_hat"], {hair = Models.paint(hair), hair2 = dark, accent = Models.paint(hat[2] if not hat.is_empty() else Color(0.9, 0.25, 0.3))}))
	if not hat.is_empty(): head.add_child(Look.helm(hat[0], hat[1], hat[2]))

func pose(dt: float, p) -> void:
	## Follows the player's state. Without a player it just breathes.
	time += dt
	if relics != null: relics.rotation.y += dt * 0.8
	var swing := 0.0
	var lean := 0.0
	var air := false
	if p != null:
		var fast := Vector2(p.velocity.x, p.velocity.z).length()
		air = not p.is_on_floor()
		swing = sin(p.bob * 1.6) * clampf(fast / 8.0, 0, 1) * 0.85
		lean = -clampf(-p.velocity.dot(p.global_basis.z), -9, 14) * 0.022
		if p.sprinting: lean = -0.42
	var w := minf(1.0, 14.0 * dt)
	for i in 2:
		var goal := swing * (1 if i else -1)
		if air: goal = 0.5 if i else -0.35
		legs[i].rotation.x = lerpf(legs[i].rotation.x, goal, w)
	torso.rotation.x = lerpf(torso.rotation.x, lean, w)
	torso.position.y = 0.72 + sin(time * 2.4) * 0.008
	left_arm.rotation = left_arm.rotation.lerp(Vector3(1.2 if p != null and p.act == "guard" else -swing * 0.8 + 0.12, 0, -0.18), w)
	if cape != null: cape.rotation.x = lerpf(cape.rotation.x, 0.12 + absf(lean) * 2.6 + sin(time * 3.0) * 0.05 + (0.5 if air else 0.0), w * 0.6)

func reach_for(arm: Node3D, at: Vector3) -> void:
	## Points an arm at a place, given in the torso's space.
	var way := at - arm.position
	arm.quaternion = Quaternion(Vector3.DOWN, way.normalized()) if way.length() > 0.05 else Quaternion.IDENTITY
	arm.scale = Vector3(1, clampf(way.length() / 0.5, 0.7, 1.5), 1)
