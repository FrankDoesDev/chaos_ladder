extends Node3D
## Your character, dressed in what you wear. Feet at the origin, facing -Z.

const D := preload("res://scripts/data.gd")
const Look := preload("res://scripts/look.gd")
const Models := preload("res://scripts/models.gd")
const Fx := preload("res://scripts/fx.gd")
const Holds := preload("res://scripts/holds.gd")
const Limb := preload("res://scripts/limb.gd")
const Dangle := preload("res://scripts/dangle.gd")

const HAIR := [Color(0.12, 0.1, 0.16), Color(0.95, 0.9, 0.95), Color(1, 0.82, 0.4), Color(0.9, 0.3, 0.3), Color(0.4, 0.6, 1), Color(1, 0.6, 0.8), Color(0.45, 0.85, 0.6), Color(0.6, 0.4, 0.9), Color(0.5, 0.3, 0.2), Color(0.98, 0.5, 0.2), Color(0.25, 0.8, 0.85), Color(0.72, 0.74, 0.82), Color(0.16, 0.22, 0.45), Color(0.6, 0.08, 0.2), Color(0.8, 0.95, 0.45), Color(0.78, 0.55, 0.3)]
const EYES := [Color(0.3, 0.6, 1), Color(0.9, 0.25, 0.3), Color(0.35, 0.85, 0.45), Color(1, 0.75, 0.2), Color(0.75, 0.4, 1), Color(0.4, 0.3, 0.25), Color(1, 0.5, 0.75), Color(0.3, 0.9, 0.9), Color(0.75, 0.78, 0.88), Color(1, 0.5, 0.15)]
const SKIN := [Color(0.96, 0.78, 0.66), Color(0.87, 0.65, 0.49), Color(0.72, 0.5, 0.36), Color(0.45, 0.3, 0.22), Color(0.68, 0.73, 0.92), Color(0.99, 0.87, 0.8), Color(0.58, 0.39, 0.28), Color(0.33, 0.21, 0.16), Color(0.66, 0.82, 0.64), Color(0.86, 0.56, 0.6), Color(0.62, 0.55, 0.8)]
const DYES := [null, Color(0.92, 0.2, 0.2), Color(1, 0.55, 0.15), Color(1, 0.85, 0.3), Color(0.35, 0.8, 0.4), Color(0.25, 0.75, 0.85), Color(0.25, 0.4, 0.95), Color(0.6, 0.3, 0.9), Color(1, 0.5, 0.75), Color(0.96, 0.95, 0.92), Color(0.14, 0.13, 0.18)]
const HANGING := ["lantern", "censer", "bell"]  # held from above
# The skeleton, in metres
const HIP := 0.84
const THIGH := 0.4
const UPPER := 0.25       # upper arm
const LOWER := 0.31       # elbow to the middle of the hand
const HAIR_STYLES := ["Spiky", "Long", "Twin tails", "Short", "Ponytail", "Bob", "Braid", "Two buns", "Swept", "Mane", "Topknot", "Curls", "Straight", "Cropped", "Undercut", "Crew cut", "Side part", "Combed back", "Mohawk", "Tousled", "Warrior's tail", "Locs", "Flat top", "Shaved", "Layered"]
const HAIR_ORDER := [0, 19, 3, 13, 14, 16, 17, 15, 22, 23, 18, 20, 21, 24, 10, 8, 9, 11, 4, 6, 5, 1, 12, 7, 2]   # as the wardrobe shows them, short to long
const FACES := ["Even", "Sharp", "Square", "Soft"]
const HEADS := ["h_head_even", "h_head_sharp", "h_head_square", "h_head"]
const BEARDS := ["None", "Stubble", "Moustache", "Goatee", "Short beard", "Full beard", "Braided beard", "Sideburns"]
const BUILDS := ["Medium", "Broad", "Slim"]
const WIDTH := [1.08, 1.2, 1.0]   # of the shoulders and the chest
const MARKS := ["None", "Scar", "Whiskers", "Star", "Painted band", "Freckles", "Tears", "Crest"]
const INKS := [Color(0.85, 0.2, 0.22), Color(0.14, 0.12, 0.2), Color(0.96, 0.95, 0.92), Color(1, 0.78, 0.25), Color(0.25, 0.5, 1), Color(0.3, 0.8, 0.5), Color(0.65, 0.35, 0.95), Color(0.62, 0.32, 0.24)]
const EXTRAS := ["None", "Round glasses", "Eye patch", "Horns", "Cat ears", "Long ears", "Flower", "Fox mask", "Earrings"]
const OVER_HAIR := [3, 4, 6, 7]   # extras that a helmet leaves no room for

var head: Node3D
var torso: Node3D
var legs := []
var knees := []
var left_arm: Node3D      # from the shoulder. Its forearm is "Fore", and "Hand" is where it holds things
var right_arm: Node3D
var left_hand: Node3D
var right_hand: Node3D
var fists := []           # the hands themselves, right and left
var tail: Node3D          # the loose ends of the scarf
var cape: Node3D
var gloved := false       # a glove goes up the forearm, a bare hand can turn freely
var wide := 1.0           # your build: how broad the chest is
var gown := false         # a long skirt shortens your stride
var relics: Node3D
var time := 0.0

func dress(gear: Dictionary, look: Dictionary, owned := {}, armed := false) -> void:
	## armed: the player holds the weapons, the hands here stay empty.
	for c in get_children(): c.queue_free()
	legs = []
	knees = []
	cape = null
	tail = null
	fists = [null, null]
	wide = WIDTH[look.get("build", 0)]
	var bulk := Vector3(wide, 1.0, 1.0 + (wide - 1.0) * 0.5)
	var skin: Color = SKIN[look.skin]
	torso = Node3D.new()
	torso.position.y = HIP + 0.02
	add_child(torso)
	var flesh := {skin = Models.paint(skin)}
	var body := Node3D.new()   # clothes and armor grow with you
	body.scale = bulk
	torso.add_child(body)
	body.add_child(Models.build("h_torso", flesh))
	for x in [-1, 1]:
		var leg := joint(self, Vector3(x * 0.088, HIP, 0), "h_leg")
		var shin := joint(leg, Vector3(0, -THIGH, 0), "h_shin")
		var b := worn(gear, look, "boots")
		var boot: Node3D = Models.build("h_shoe") if b.is_empty() else Look.boot(b[0], b[1], b[2])
		boot.position.y = THIGH - HIP
		shin.add_child(boot)
		legs.append(leg)
		knees.append(shin)
		var arm := joint(torso, Vector3(x * 0.215 * wide, 0.41, 0), "h_arm", flesh)
		arm.get_child(0).scale = Vector3(wide, 1.0, wide)
		var fore := joint(arm, Vector3(0, -UPPER, 0), "h_fore", flesh)
		fore.name = "Fore"
		var g := worn(gear, look, "gloves")
		gloved = not g.is_empty()
		var hand: Node3D = Models.build("h_hand", flesh) if g.is_empty() else Look.glove(g[0], g[1], g[2])
		hand.position.y = -0.23
		if x < 0: hand.scale.x = -1.0
		fore.add_child(hand)
		fists[0 if x > 0 else 1] = hand
		if not armed and gear.has("weapon") and D.form(gear.weapon.type) == "claws": hand.rotation.y = -PI / 2 * x
		var hold := Node3D.new()
		hold.position.y = -LOWER
		fore.add_child(hold)
		if x < 0:
			left_arm = arm
			left_hand = hold
		else:
			right_arm = arm
			right_hand = hold
	var c := worn(gear, look, "chest")
	gown = not c.is_empty() and D.SETS[c[0]].get("like", c[0]) in ["frost", "venom", "star"]
	if not c.is_empty(): body.add_child(Look.chest(c[0], c[1], c[2]))
	else:
		var red := {scarf = Models.paint(DYES[look.main] if look.main > 0 else Color(0.86, 0.2, 0.2))}
		body.add_child(Models.build("h_coat", red))
		tail = Models.build("h_tail", red)
		tail.position = Vector3(-0.04, 0.5, 0.17)
		torso.add_child(tail)
	var k := worn(gear, look, "cape")
	if not k.is_empty():
		cape = Look.cape(k[0], k[1], k[2])
		cape.position = Vector3(0, 0.46, 0.2)
		torso.add_child(cape)
	if gear.has("amulet"): Look.part(torso, "gem", Vector3(0.045, 0.11, 0), Vector3(0, 0.36, -0.22), Color.from_hsv(gear.amulet.hue, 0.75, 1), Vector3.ZERO, 0.8)
	build_head(skin, look, worn(gear, look, "helm"))
	if gear.has("offhand") and full(gear):  # both hands are full: it hangs from the belt
		var off := Look.offhand(gear.offhand)
		off.position = Vector3(-0.24, -0.1, 0.1)
		off.rotation.y = PI / 2
		off.scale = Vector3.ONE * 0.6
		torso.add_child(off)
	if not armed and (gear.has("offhand") and not full(gear) or twin(gear)):
		var hand := left_hold(gear, null if not twin(gear) else Look.blade_skin(gear.weapon))
		hand.scale *= 1.15
		if twin(gear): hand.rotation.x = -PI / 2 if D.form(gear.weapon.type) == "claws" else -1.05
		left_hand.add_child(hand)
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

func joint(root: Node3D, at: Vector3, model: String, roles := {}) -> Node3D:
	var n := Node3D.new()
	n.position = at
	root.add_child(n)
	n.add_child(Models.build(model, roles))
	return n

static func twin(gear: Dictionary) -> bool:
	return gear.has("weapon") and D.WEAPONS[gear.weapon.type].get("twin", false)

static func full(gear: Dictionary) -> bool:
	## True when the weapon needs both hands. An off hand item then hangs from the belt.
	return twin(gear) or gear.has("weapon") and Holds.full(D.form(gear.weapon.type))

static func left_hold(gear: Dictionary, blade: Material) -> Node3D:
	## What the left hand holds, with the hand at the origin. Blades point ahead, a lantern hangs from its ring.
	if twin(gear): return Look.weapon(gear.weapon, blade)
	var root := Node3D.new()
	var off := Look.offhand(gear.offhand)
	off.scale = Vector3.ONE * 0.62
	match D.OFFHANDS[gear.offhand.type].get("like", gear.offhand.type):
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

func build_head(skin: Color, look: Dictionary, hat: Array) -> void:
	head = Node3D.new()
	head.position = Vector3(0, 0.755, -0.005)
	head.scale = Vector3.ONE * (0.86 - (wide - 1.0) * 0.2)
	torso.add_child(head)
	var hair: Color = HAIR[look.hair_color]
	var eyes: Color = EYES[look.eyes]
	var tips: int = look.get("tips", 0)
	var dark := Models.paint(hair.darkened(0.35))
	var face := Models.paint(skin)
	face.disable_receive_shadows = true  # the hair would smear shadows all over it
	var roles := {skin = face, hair = Models.paint(hair), hair2 = dark, tips = Models.paint(HAIR[tips - 1] if tips > 0 else hair), metal = Models.paint(Color(0.95, 0.78, 0.38)),
		accent = Models.paint(hat[2] if not hat.is_empty() else Color(0.9, 0.25, 0.3)), mark = Models.paint(INKS[look.get("mark_color", 0)]), stubble = Models.paint(skin.lerp(hair.darkened(0.35), 0.32))}
	roles.mark.disable_receive_shadows = true
	roles.stubble.disable_receive_shadows = true
	var shape: int = look.get("face", 0)
	head.add_child(Models.build(HEADS[shape], roles.merged({blush = Models.paint(skin.lerp(Color(0.85, 0.2, 0.25), 0.3)), iris = Fx.glow(eyes, 0.45), irisdark = Fx.glow(eyes.darkened(0.55), 0.2)})))
	head.add_child(Models.build("hair_%d%s" % [look.hair, "" if hat.is_empty() else "_hat"], roles))
	if look.get("beard", 0) > 0: head.add_child(Models.build("beard_%d_%d" % [look.beard, shape], roles))
	if look.get("mark", 0) > 0: head.add_child(Models.build("mark_%d" % look.mark, roles))
	var extra: int = look.get("extra", 0)
	if extra > 0 and (hat.is_empty() or extra not in OVER_HAIR): head.add_child(Models.build("extra_%d" % extra, roles))
	if not hat.is_empty(): head.add_child(Look.helm(hat[0], hat[1], hat[2]))

func pose(dt: float, p) -> void:
	## Follows the player's state. Without a player it stands at ease.
	time += dt
	if relics != null: relics.rotation.y += dt * 0.8
	var w := minf(1.0, 14.0 * dt)
	var goals := [0.1, -0.06]      # thighs: forward is positive
	var bends := [-0.14, -0.05]    # knees
	var lean := 0.0
	var twist := -0.12
	var drop := 0.0
	var wind := 0.0
	var air := false
	if p != null:
		var fast := Vector2(p.velocity.x, p.velocity.z).length()
		var pace := clampf(fast / 8.0, 0.0, 1.0)
		var beat: float = p.bob * 1.6
		air = not p.is_on_floor()
		lean = -clampf(-p.velocity.dot(p.global_basis.z), -9, 14) * 0.02
		if p.sprinting: lean = -0.42
		twist = sin(beat) * 0.14 * pace
		wind = pace
		for i in 2:
			var phase: float = beat + PI * i
			goals[i] = sin(phase) * 0.85 * pace + (0.1 if i == 0 else -0.06) * (1.0 - pace) - lean * 0.3
			bends[i] = -0.14 - (0.95 * maxf(0.0, cos(phase)) + 0.15) * pace
		drop = -absf(cos(beat)) * 0.03 * pace
		if p.act in ["cut", "charge", "guard"] and pace < 0.3:  # a fighter's stance
			goals = [0.42, -0.3]
			bends = [-0.5, -0.32]
			drop = -0.07
		if air:
			goals = [0.75, -0.15]
			bends = [-1.15, -0.6]
		if p.act == "plunge" or p.comet:
			goals = [0.25, -0.35]
			bends = [-0.4, -0.3]
			wind = 1.4
			lean = -0.75 if p.comet else 0.0
	if p != null and p.ladder and p.ladder.time > 0.2:  # one foot after the other
		lean = -0.1
		twist = 0.0
		wind = 0.3
		air = false
		for i in 2:
			var step: float = sin(p.ladder.high / 1.2 * TAU + PI * i) * 0.5 + 0.5
			goals[i] = 0.35 + 0.85 * step
			bends[i] = -0.55 - 1.05 * step
	if gown:
		goals = [clampf(goals[0], -0.3, 0.42), clampf(goals[1], -0.3, 0.42)]
		bends = [maxf(bends[0], -0.55), maxf(bends[1], -0.55)]
	for i in 2:
		legs[i].rotation.x = lerpf(legs[i].rotation.x, goals[i], w)
		legs[i].rotation.z = (0.05 if i else -0.05)
		legs[i].position.y = lerpf(legs[i].position.y, HIP + drop, w)
		knees[i].rotation.x = lerpf(knees[i].rotation.x, bends[i], w)
	torso.rotation.x = lerpf(torso.rotation.x, lean, w)
	torso.rotation.y = lerpf(torso.rotation.y, twist, w)
	torso.position.y = lerpf(torso.position.y, HIP + 0.02 + drop + sin(time * 2.4) * 0.006, w)
	if head != null: head.rotation = head.rotation.lerp(Vector3(-lean * 0.6 + sin(time * 1.3) * 0.015, -twist * 0.8, 0.0), w)
	if p == null:  # at ease, elbows a little bent
		for a in [left_arm, right_arm]:
			var s := -1.0 if a == left_arm else 1.0
			a.rotation = Vector3(0.05 + sin(time * 1.6) * 0.02, 0, s * 0.27)
			a.get_node("Fore").rotation = Vector3(0.38, 0, -s * 0.14)
	var flutter := sin(time * 7.0) * 0.12 * wind + sin(time * 2.1) * 0.04
	if cape != null:  # negative is away from your back, and it never comes closer than CAPE_REST
		var fly := CAPE_REST + wind * 0.3 + lean * 0.35 + flutter * 0.35 + (0.3 if air else 0.0)
		cape.rotation.x = lerpf(cape.rotation.x, -clampf(fly, CAPE_REST, 0.75), w * 0.5)
		cape.rotation.z = lerpf(cape.rotation.z, twist * 0.35 + sin(time * 2.6) * 0.03 * (0.4 + wind), w * 0.4)
	if tail != null:
		tail.rotation.x = lerpf(tail.rotation.x, -maxf(0.08, 0.1 + wind * 0.75 + flutter + (0.5 if air else 0.0)), w * 0.6)
		tail.rotation.z = lerpf(tail.rotation.z, 0.12 + sin(time * 3.1) * 0.12 * (0.3 + wind), w)

const CAPE_REST := 0.17  # how far the cape stands off at least, so that it never cuts into you
const WRIST := 0.23      # elbow to wrist

func take(right: bool, at: Vector3, thumb: Vector3, wrist_way := Vector3.ZERO) -> void:
	## Closes a hand around something, wherever it is in the world, and brings the arm along.
	var arm := right_arm if right else left_arm
	var hand: Node3D = fists[0 if right else 1]
	var side := 1.0 if right else -1.0
	var into := torso.global_transform.affine_inverse()
	var spot := outside(into * at)
	var turn := into.basis.orthonormalized()
	var elbow: Vector3 = Limb.bend(arm.position, spot, Vector3(side * 0.6, -1.0, 0.3), UPPER, LOWER).elbow
	var frame := Limb.frame(turn * thumb, turn * wrist_way if wrist_way != Vector3.ZERO else elbow - spot)
	var fore: Node3D = arm.get_node("Fore")
	if gloved:
		reach_for(arm, spot, WRIST + 0.09)
		var into_fore := (arm.basis * fore.basis).orthonormalized().inverse()
		var out := into_fore * frame.x  # the back of the hand, seen along the forearm
		hand.transform = Transform3D(Basis(Vector3.UP, atan2(-out.z, out.x) * 0.5).scaled_local(Vector3(side, 1, 1)), Vector3(0, -WRIST, 0))
		return
	var wrist := outside(spot + frame.y * 0.08)
	reach_for(arm, wrist, WRIST)
	hand.transform = (arm.transform * fore.transform).affine_inverse() * Transform3D(frame * Basis.from_scale(Vector3(side, 1, 1)), wrist)

func outside(spot: Vector3) -> Vector3:
	## Never into the chest: a hand slides around it, to the front.
	if spot.y <= 0.0 or spot.y >= 0.52 or absf(spot.x) >= 0.17 * wide: return spot
	var deep := 0.13 * sqrt(1.0 - pow(spot.x / (0.17 * wide), 2))
	spot.z = minf(spot.z, -deep) if spot.z < 0.1 else maxf(spot.z, deep)
	return spot

func reach_for(arm: Node3D, at: Vector3, low := LOWER) -> void:
	## Puts a hand at a place given in the torso's space. The elbow bends down and outward.
	var way := at - arm.position
	var far := maxf(0.08, way.length())
	var size := clampf(far / (UPPER + low) * 1.01, 1.0, 1.6)
	var a := UPPER * size
	var b := low * size
	far = clampf(far, absf(a - b) + 0.01, a + b - 0.002)
	var ahead := way.normalized()
	var side := 1.0 if arm == right_arm else -1.0
	var pole := Vector3(side * 0.55, -1.0, 0.35)
	pole = (pole - ahead * pole.dot(ahead)).normalized()
	var turn := acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	var elbow := ahead * cos(turn) + pole * sin(turn)          # directions
	var lower := (ahead * far - elbow * a).normalized()
	arm.basis = along(elbow, pole)
	arm.get_child(0).scale.y = size
	var fore: Node3D = arm.get_node("Fore")
	fore.position.y = -a
	fore.scale = Vector3.ONE
	fore.basis = (along(elbow, pole).inverse() * along(lower, pole)).orthonormalized().scaled_local(Vector3(1, size, 1))

static func along(down: Vector3, back: Vector3) -> Basis:
	## A limb that points one way, with its back (+Z) as near to another as it can be.
	var y := -down
	var z := (back - y * back.dot(y))
	z = z.normalized() if z.length() > 0.01 else y.cross(Vector3.RIGHT).normalized()
	return Basis(y.cross(z), y, z)
