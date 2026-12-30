extends Node3D
## One floor of the tower: rooms on a grid, joined by corridors and ramps.
## Rooms are made of 4 m tiles. Each has a kind, a shape, a height and doors.

const D := preload("res://scripts/data.gd")
const Fx := preload("res://scripts/fx.gd")
const Look := preload("res://scripts/look.gd")

const TILE := 4.0
const PITCH := 10         # tiles from one room's middle to the next
const WALL := 6.0
const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const FIGHTS := ["fight", "elite", "exit", "boss", "trial", "miniboss"]
const Hazard := preload("res://scripts/hazard.gd")
const KIND := {  # color and icon of the doors, and of the map
	start = [Color(0.8, 0.85, 0.95), "climb"], fight = [Color(1, 0.36, 0.32), "fight"], elite = [Color(1, 0.55, 0.1), "skull"],
	treasure = [Color(1, 0.82, 0.25), "chest_box"], forge = [Color(0.35, 0.7, 1), "temper"], shop = [Color(0.4, 0.95, 0.5), "shop"],
	shrine = [Color(0.8, 0.5, 1), "shrine"], exit = [Color(1, 1, 1), "climb"], boss = [Color(1, 0.15, 0.3), "skull"],
	event = [Color(0.7, 0.55, 1), "event"], trial = [Color(0.3, 0.9, 0.95), "trial"], vault = [Color(0.95, 0.35, 0.75), "vault"], miniboss = [Color(0.95, 0.25, 0.15), "miniboss"],
	rest = [Color(1, 0.62, 0.3), "rest"], library = [Color(0.45, 0.55, 1), "library"], gamble = [Color(0.95, 0.75, 0.2), "gamble"], hidden = [Color(0.45, 0.42, 0.5), "hidden"],
}

var region: Dictionary
var rooms := []     # {id, slot, kind, center, y, box, tiles, links, state, seen, doors, waves}
var halls := []     # {a, b, axis, shift, tiles, from, to}: from and to are floor points
var tiles := {}     # Vector2i: {room, pit, hall}
var doors := []
var braziers := []  # {at, element, wait, flame}: cut one to charge your blade
var blocks := []    # {at, radius}: keeps things from overlapping
var solids: StaticBody3D
var barrier: StaticBody3D  # unseen walls above the walls
var player_at := Vector3.ZERO
var fx              # sounds
var plans := {}     # walker: the path it is on
var gifts := ["treasure"]   # rooms without a fight, chosen by the game
var whole := true   # every room can be walked to
var plan_kind := ""  # how the rooms are strung together
var secret := false  # doors do not say what is behind them
var game             # vents need it
var depth := 1

var floor_skin: Material
var wall_skin: Material
var trim_skin: Material
var dark_skin: Material
var light_skin: Material

func build(floor_number: int, boss: bool, dark: bool, region_index: int, hub := false) -> void:
	region = D.REGIONS[region_index]
	depth = floor_number
	solids = StaticBody3D.new()
	solids.collision_layer = 1
	solids.collision_mask = 0
	add_child(solids)
	barrier = StaticBody3D.new()
	barrier.collision_layer = 1
	barrier.collision_mask = 0
	add_child(barrier)
	floor_skin = Fx.pattern(region.floor, region.floor2, region.floor2.lerp(region.ink, 0.45), region.pattern)
	wall_skin = Fx.pattern(region.wall, region.wall.darkened(0.08), region.wall.lerp(region.ink, 0.3), [1, 4, 1, 2, 3, 0, 3, 5][region_index])
	trim_skin = Fx.stone(region.accent)
	dark_skin = Fx.stone(region.wall.lerp(region.ink, 0.55))
	light_skin = Fx.glow(region.accent.lightened(0.25), 0.5 if dark else 1.4)
	if hub: rooms = [new_room(Vector2i.ZERO, "start")]
	else: plan(floor_number, boss)
	shape_rooms(hub)
	for r in rooms: raise_room(r)
	for h in halls: raise_hall(h, dark)
	for r in rooms: furnish(r, hub, dark)
	backdrop()
	bake_paths()

# --- Planning ---

func new_room(slot: Vector2i, kind: String) -> Dictionary:
	return {id = rooms.size(), slot = slot, kind = kind, center = Vector3.ZERO, y = 0.0, box = Rect2i(), tiles = [], links = [], state = "new", seen = false, doors = [], waves = [], shape = "", reward = ""}

func link(a: int, b: int) -> void:
	halls.append({a = a, b = b, shift = randi_range(-1, 1), tiles = [], from = Vector3.ZERO, to = Vector3.ZERO})
	rooms[a].links.append(b)
	rooms[b].links.append(a)

func can_build(slot: Vector2i, taken: Dictionary) -> bool:
	return not taken.has(slot) and absi(slot.x) <= 3 and slot.y <= 1 and slot.y >= -4

func plan(floor_number: int, boss: bool) -> void:
	## A few ways to string rooms together, so that floors differ in more than their colors.
	var count := 7 if boss else 8 + mini(4, int(floor_number / 3.0)) + randi_range(0, 2)
	plan_kind = "wander" if floor_number == 1 else ["wander", "spine", "ring", "star", "block", "snake"].pick_random()
	var taken := {Vector2i.ZERO: 0}
	rooms = [new_room(Vector2i.ZERO, "start")]
	var add := func(from: Dictionary, way: Vector2i) -> bool:
		var slot: Vector2i = from.slot + way
		if not can_build(slot, taken): return false
		taken[slot] = rooms.size()
		rooms.append(new_room(slot, "fight"))
		link(from.id, rooms[-1].id)
		return true
	var up := Vector2i(0, -1)
	match plan_kind:
		"spine":  # one long way, with rooms at its sides
			for i in 4: add.call(rooms[-1], up)
		"ring":  # all the way around and back
			var wide: int = [1, 2].pick_random()
			var side: int = [1, -1].pick_random()
			var steps := []
			for i in wide: steps.append(Vector2i(side, 0))
			for i in 2: steps.append(up)
			for i in wide: steps.append(Vector2i(-side, 0))
			for s in steps: add.call(rooms[-1], s)
			link(rooms[-1].id, 0) if rooms[-1].slot + Vector2i(0, 1) == Vector2i.ZERO else null
			if rooms[-1].slot == Vector2i(0, -2) and add.call(rooms[-1], Vector2i(0, 1)): link(rooms[-1].id, 0)
		"star":  # arms from one middle room
			add.call(rooms[0], up)
			for w in [Vector2i(1, 0), Vector2i(-1, 0), up]:
				var last: Dictionary = rooms[1]
				for i in 2:
					if rooms.size() < count and add.call(last, w): last = rooms[-1]
		"block":  # a dense quarter with many ways through
			for i in 60:
				if rooms.size() >= count: break
				var from: Dictionary = rooms.pick_random()
				var way: Vector2i = DIRS.pick_random()
				if absi(from.slot.x + way.x) <= 1 and from.slot.y + way.y <= 0 and from.slot.y + way.y >= -3: add.call(from, way)
	for attempt in 600:
		if rooms.size() >= count: break
		var from: Dictionary = rooms[-1] if plan_kind == "snake" and attempt % 9 or randf() < 0.4 else rooms.pick_random()
		add.call(from, DIRS.pick_random())
	# The way up is as far from the start as possible.
	var far := distances(0)
	var by_far := rooms.filter(func(r): return r.id != 0)
	by_far.sort_custom(func(a, b): return far[a.id] + (0.5 if a.links.size() == 1 else 0.0) > far[b.id] + (0.5 if b.links.size() == 1 else 0.0))
	by_far[0].kind = "boss" if boss else "exit"
	var special := gifts
	var spots := rooms.filter(func(r): return r.links.size() == 1 and r.kind == "fight" and r.id != 0)
	var others := rooms.filter(func(r): return r.id != 0 and r.kind == "fight" and r not in spots)
	spots.shuffle()
	others.shuffle()
	spots.append_array(others)
	var room_for := mini(special.size(), rooms.size() - 5)  # at least three fights remain
	for i in room_for: spots[i].kind = special[i]
	if floor_number >= D.FROM.elite and not boss and randf() < 0.75:
		var fights := rooms.filter(func(r): return r.kind == "fight")
		fights.pick_random().kind = "elite"
	# A few loops, so that the floor is not only branches.
	var loops: float = {block = 0.75, wander = 0.35, star = 0.15, spine = 0.25, ring = 0.2, snake = 0.0}[plan_kind]
	for r in rooms:
		for way in [Vector2i(1, 0), Vector2i(0, 1)]:
			var o: int = taken.get(r.slot + way, -1)
			if o >= 0 and o not in r.links and rooms[o].kind not in ["exit", "boss"] and r.kind not in ["exit", "boss"] and randf() < loops:
				link(r.id, o)

func distances(from: int) -> Dictionary:
	var far := {from: 0}
	var line := [from]
	while line:
		var now: int = line.pop_front()
		for n in rooms[now].links:
			if not far.has(n):
				far[n] = far[now] + 1
				line.append(n)
	return far

func shape_rooms(hub: bool) -> void:
	for r in rooms:
		var w := randi_range(5, 8)
		var d := randi_range(5, 8)
		if r.kind not in FIGHTS:
			w = 5
			d = 5
		if r.kind == "exit":
			w = 7
			d = 7
		if r.kind == "boss" or hub:
			w = 9
			d = 9
		if r.kind == "miniboss":
			w = 7
			d = 7
		r.shape = ["square", "eight", "cross", "bridge", "moat", "hall", "corner", "pits"].pick_random()
		if r.kind not in FIGHTS or r.kind in ["boss", "miniboss"]: r.shape = "eight"
		if r.kind == "exit": r.shape = "square"
		if r.shape == "hall":
			w = 5
			d = 9
			if randf() < 0.5:
				w = 9
				d = 5
		if r.shape == "moat":
			w = 9
			d = 9
		var mid: Vector2i = r.slot * PITCH
		r.box = Rect2i(mid.x - w / 2, mid.y - d / 2, w, d)
		r.y = 0.0 if r.id == 0 else [0.0, 1.5, 3.0].pick_random()
		r.center = Vector3((mid.x + 0.5) * TILE, r.y, (mid.y + 0.5) * TILE)
		if r.shape in ["bridge", "corner", "pits"] and mini(w, d) < 6: r.shape = "cross"
		var gone := Vector2i([1, -1].pick_random(), [1, -1].pick_random())
		for x in range(r.box.position.x, r.box.end.x):
			for z in range(r.box.position.y, r.box.end.y):
				var ex: int = mini(x - r.box.position.x, r.box.end.x - 1 - x)
				var ez: int = mini(z - r.box.position.y, r.box.end.y - 1 - z)
				var pit := false
				match r.shape:
					"eight":
						if ex + ez < (2 if mini(w, d) > 6 else 1): continue
					"cross":
						if ex < (w - 3) / 2 and ez < (d - 3) / 2: continue
					"bridge":
						pit = ex > 0 and ez > 0 and x != mid.x and z != mid.y
					"moat":  # an island in the middle
						pit = mini(ex, ez) == 2 and x != mid.x and z != mid.y
					"corner":  # one quarter is missing
						if (x - mid.x) * gone.x > 1 and (z - mid.y) * gone.y > 1: continue
					"pits":
						pit = absi(x - mid.x) == 2 and absi(z - mid.y) == 2 and mini(ex, ez) > 0
				set_tile(Vector2i(x, z), r, pit)
	for h in halls:
		var a: Dictionary = rooms[h.a]
		var b: Dictionary = rooms[h.b]
		var way: Vector2i = b.slot - a.slot
		var side: Vector2i = Vector2i(way.y, way.x).abs() * h.shift
		var first := Vector2i.ZERO
		var last := Vector2i.ZERO
		for i in PITCH + 1:
			var t: Vector2i = a.slot * PITCH + side + way * i
			if a.box.has_point(t): set_tile(t, a, false)
			elif b.box.has_point(t): set_tile(t, b, false)
			else:
				if h.tiles.is_empty(): first = t
				last = t
				tiles[t] = {room = -1, pit = false, hall = h}
				h.tiles.append(t)
		var half := Vector3(way.x, 0, way.y) * TILE / 2
		h.from = middle_of(first, a.y) - half
		h.to = middle_of(last, b.y) + half

func set_tile(t: Vector2i, r: Dictionary, pit: bool) -> void:
	if not tiles.has(t): r.tiles.append(t)
	tiles[t] = {room = r.id, pit = pit, hall = null}

func middle_of(t: Vector2i, y: float) -> Vector3:
	return Vector3((t.x + 0.5) * TILE, y, (t.y + 0.5) * TILE)

func tile_of(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / TILE), floori(at.z / TILE))

func room_at(at: Vector3):
	## The room at a point, or null in a corridor or outside.
	var t = tiles.get(tile_of(at))
	return rooms[t.room] if t != null and t.room >= 0 else null

func over_pit(at: Vector3) -> bool:
	var t = tiles.get(tile_of(at))
	return t == null or t.pit

func ground_y(at: Vector3) -> float:
	var t = tiles.get(tile_of(at))
	if t == null: return 0.0
	if t.room >= 0: return rooms[t.room].y
	var h: Dictionary = t.hall
	var run: Vector3 = h.to - h.from
	run.y = 0
	return lerpf(h.from.y, h.to.y, clampf((at - h.from).dot(run) / run.length_squared(), 0, 1))

# --- Building ---

func raise_room(r: Dictionary) -> void:
	var thick := 7.0 if r.shape in ["bridge", "moat", "pits"] else 1.5
	var box: Rect2i = r.box
	for z in range(box.position.y, box.end.y):  # floor, one strip at a time
		var x := box.position.x
		while x < box.end.x:
			if not is_floor(Vector2i(x, z), r.id):
				x += 1
				continue
			var from := x
			while x < box.end.x and is_floor(Vector2i(x, z), r.id): x += 1
			add_box(Vector3((from + x) * TILE / 2, r.y - thick / 2, (z + 0.5) * TILE), Vector3((x - from) * TILE, thick, TILE), 0, floor_skin)
	var edges := {}
	for t in r.tiles:
		for i in 4:
			if not tiles.has(t + DIRS[i]): edges[[t, i]] = true
	for e in edges.keys():
		if not edges.has(e): continue
		var step: Vector2i = Vector2i(DIRS[e[1]].y, DIRS[e[1]].x).abs()
		var from: Vector2i = e[0]
		while edges.has([from - step, e[1]]): from -= step
		var count := 0
		while edges.has([from + step * count, e[1]]):
			edges.erase([from + step * count, e[1]])
			count += 1
		raise_wall(r, from, step, count, DIRS[e[1]])
	for h in halls:
		if r.id not in [h.a, h.b]: continue
		var here: Vector3 = h.from if h.a == r.id else h.to
		var out: Vector3 = (h.to - h.from) * (1 if h.a == r.id else -1)
		add_door(r, rooms[h.b if h.a == r.id else h.a], here, atan2(out.x, out.z))

func is_floor(t: Vector2i, id: int) -> bool:
	return tiles.has(t) and tiles[t].room == id and not tiles[t].pit

func wall_end(t: Vector2i, step: Vector2i, out: Vector2i) -> String:
	## What a wall runs into past its last tile: a doorway, an inner corner of the room or an outer one.
	if not tiles.has(t + step): return "inner"
	return "door" if tiles[t].room != tiles[t + step].room or not tiles.has(t + step + out) or tiles[t + step + out].hall != null else "outer"

func raise_wall(r: Dictionary, from: Vector2i, step: Vector2i, count: int, out: Vector2i) -> void:
	## Walls meet without overlapping: at a corner the one along x runs through and the
	## other stops at it. Two surfaces in one place would flicker.
	var long := count * TILE
	var away := Vector3(out.x, 0, out.y)
	var along := Vector3(step.x, 0, step.y)
	var start := middle_of(from, r.y) + away * TILE / 2 - along * TILE / 2
	var mid := start + along * long / 2 + away * 0.3
	var turn := 0.0 if step.x else PI / 2
	var ends := [wall_end(from, -step, out), wall_end(from + step * (count - 1), step, out)]
	# kind of end: how far past it a layer reaches, given how far its inner and outer face are out
	var strip := func(inner: float, outer: float, y: float, tall: float, skin: Material) -> void:
		var past := []
		for e in ends:
			match e:
				"door": past.append(0.0)
				"inner": past.append(outer if step.x else inner)
				"outer": past.append(-inner if step.x else -outer)
		add_part(Fx.box(Vector3(long + past[0] + past[1], tall, outer - inner)), skin,
			start + along * (long + past[1] - past[0]) / 2 + away * (inner + outer) / 2 + Vector3.UP * y, turn)
	strip.call(0.0, 0.6, WALL / 2 - 1.0, WALL + 2.0, wall_skin)
	strip.call(-0.2, 0.8, WALL + 0.2, 0.4, trim_skin)
	strip.call(-0.2, 0.5, 0.2, 0.5, dark_skin)
	var solid := BoxShape3D.new()
	solid.size = Vector3(long + 0.6, WALL + 2.0, 0.6)
	add_solid(solid, mid + Vector3.UP * (WALL / 2 - 1.0), turn)
	var tall := BoxShape3D.new()
	tall.size = Vector3(long + 0.6, 60, 0.6)
	add_solid(tall, mid + Vector3.UP * (WALL + 30), turn, barrier)
	# Dressing: posts between tiles, then windows and banners in turn. Doors have frames of
	# their own, and the wall along x brings the post of a shared corner.
	for i in count + 1:
		var at := start + along * i * TILE
		var edge: String = ends[0] if i == 0 else (ends[1] if i == count else "")
		if edge == "": add_part(Fx.box(Vector3(0.6, WALL + 0.9, 0.8)), dark_skin, at + Vector3.UP * (WALL / 2 + 0.2), turn)
		elif edge != "door" and step.x: add_part(Fx.box(Vector3(0.8, WALL + 0.9, 0.8)), dark_skin, at + Vector3.UP * (WALL / 2 + 0.2), turn)
		if i == count: break
		var face := at + along * TILE / 2
		if (i + from.x + from.y) % 2 == 0: banner(face, turn, away)
		else: window(face, turn)

func window(at: Vector3, turn: float) -> void:
	var arch := PackedVector2Array([Vector2(-0.6, 0), Vector2(0.6, 0), Vector2(0.6, 1.8), Vector2(0.35, 2.4), Vector2(0, 2.7), Vector2(-0.35, 2.4), Vector2(-0.6, 1.8)])
	add_part(Fx.plate(arch, 0.3), trim_skin, at + Vector3.UP * 2.0, turn)
	var inner := PackedVector2Array()
	for p in arch: inner.append(p * 0.78 + Vector2(0, 0.24))
	add_part(Fx.plate(inner, 0.5), light_skin, at + Vector3.UP * 2.0, turn)

func banner(at: Vector3, turn: float, _away: Vector3) -> void:
	add_part(Fx.box(Vector3(1.7, 0.16, 0.6)), dark_skin, at + Vector3.UP * 5.0, turn)
	add_part(Fx.plate(PackedVector2Array([Vector2(-0.7, 0), Vector2(0.7, 0), Vector2(0.7, -2.6), Vector2(0, -3.2), Vector2(-0.7, -2.6)]), 0.3), trim_skin, at + Vector3.UP * 4.95, turn)
	add_part(Fx.plate(Look.star(0.42, 0.2, 4), 0.5), light_skin, at + Vector3.UP * 3.6, turn)

func raise_hall(h: Dictionary, dark: bool) -> void:
	var run: Vector3 = h.to - h.from
	var mid: Vector3 = (h.from + h.to) / 2
	var turn := atan2(run.x, run.z)
	var shape := BoxShape3D.new()
	shape.size = Vector3(TILE, 1.0, run.length() + 0.1)
	var c := CollisionShape3D.new()
	c.shape = shape
	c.basis = Basis.looking_at(-run.normalized())
	c.position = mid - c.basis.y * 0.5
	solids.add_child(c)
	var m := Fx.mesh(Fx.box(shape.size), floor_skin, c.position)
	m.basis = c.basis
	add_child(m)
	var flat := Vector3(run.x, 0, run.z)
	var side := flat.normalized().cross(Vector3.UP)
	var low := minf(h.from.y, h.to.y)
	var tall := absf(run.y) + WALL + 1.0
	for s in [-1, 1]:
		var at: Vector3 = Vector3(mid.x, low - 1.0 + tall / 2, mid.z) + side * s * (TILE / 2 + 0.3)
		var solid := BoxShape3D.new()
		solid.size = Vector3(0.6, tall, flat.length())
		add_solid(solid, at, turn)
		add_part(Fx.box(Vector3(0.6, tall, flat.length() - 1.2)), wall_skin, at, turn)
		add_part(Fx.box(Vector3(1.0, 0.4, flat.length() - 1.62)), trim_skin, at + Vector3.UP * (tall / 2 + 0.2), turn)
		var shape2 := BoxShape3D.new()
		shape2.size = Vector3(0.6, 60, flat.length())
		add_solid(shape2, at + Vector3.UP * (tall / 2 + 30), turn, barrier)
		add_part(Fx.ball(0.22), light_skin, mid + side * s * (TILE / 2 - 0.25) + Vector3.UP * 2.6, 0)
	# An arch halfway
	add_part(Fx.box(Vector3(TILE + 1.4, 0.7, 0.8)), trim_skin, mid + Vector3.UP * 4.6, turn)
	if not dark: lamp(mid + Vector3.UP * 3.0, region.light, 9.0, 0.8)

func add_door(r: Dictionary, next: Dictionary, at: Vector3, turn: float) -> void:
	## Each side shows the room you would walk into: the next one from within, this one from the corridor.
	var side := Vector3(cos(turn), 0, -sin(turn))
	var out := Vector3(sin(turn), 0, cos(turn))
	at += out * 0.3
	for s in [-1, 1]: add_part(Fx.box(Vector3(0.8, 4.3, 1.3)), trim_skin, at + side * s * (TILE / 2 + 0.15) + Vector3.UP * 2.1, turn)
	add_box(at + Vector3.UP * (WALL + 4.0) / 2, Vector3(TILE, WALL - 4.0, 0.6), turn, wall_skin)
	add_part(Fx.box(Vector3(TILE + 1.8, 0.7, 1.6)), trim_skin, at + Vector3.UP * 4.15, turn)
	add_part(Fx.box(Vector3(TILE, 0.4, 1.0)), trim_skin, at + Vector3.UP * (WALL + 0.2), turn)
	var over := BoxShape3D.new()
	over.size = Vector3(TILE, 60, 0.6)
	add_solid(over, at + Vector3.UP * (WALL + 30), turn, barrier)
	var gate := StaticBody3D.new()
	gate.collision_layer = 1
	gate.collision_mask = 0
	gate.position = at
	gate.rotation.y = turn
	var shape := BoxShape3D.new()
	shape.size = Vector3(TILE, 4.0, 0.3)
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position.y = 2.0
	gate.add_child(c)
	for z in [-1, 1]:
		var ahead: Dictionary = r if z > 0 else next
		var face: Array = KIND.hidden if secret and ahead.kind not in ["start", "exit", "boss"] else KIND[ahead.kind]
		var color: Color = face[0]
		for x in [-1, 1]:
			gate.add_child(Fx.mesh(Fx.box(Vector3(1.94, 3.8, 0.12)), Fx.stone(color.darkened(0.25)), Vector3(x, 1.95, z * 0.06)))
			gate.add_child(Fx.mesh(Fx.box(Vector3(1.4, 3.1, 0.06)), Fx.stone(color), Vector3(x, 1.95, z * 0.14)))
		var sign := Sprite3D.new()  # what waits behind the door
		sign.texture = load("res://assets/icons/%s.svg" % face[1])
		sign.pixel_size = 0.011
		sign.modulate = Color.WHITE
		sign.position = Vector3(0, 2.1, z * 0.22)
		gate.add_child(sign)
	add_child(gate)
	var door := {body = gate, room = r, next = next, base = at.y, open = 0.0, locked = false, shape = c}
	doors.append(door)
	r.doors.append(door)

func _physics_process(dt: float) -> void:
	for d in doors:
		var near: bool = d.body.position.distance_to(player_at) < 6.5 + d.open * 1.5
		var goal := 1.0 if near and not d.locked else 0.0
		if d.open != goal:
			if fx != null and d.open == 0.0 and not d.locked: fx.sound("door", 1.0, d.body.position)
			d.open = move_toward(d.open, goal, dt * 4.5)
			d.body.position.y = d.base - 4.05 * d.open
			d.shape.disabled = d.open > 0.6
	for b in braziers:
		b.wait -= dt
		b.flame.visible = b.wait <= 0.0
		var t: float = Time.get_ticks_msec() * 0.001 + b.at.x
		b.flame.scale = Vector3(1.0 + sin(t * 9.0) * 0.06, 1.0 + sin(t * 13.0) * 0.14, 1.0 + cos(t * 11.0) * 0.06)

# --- Furnishing ---

func furnish(r: Dictionary, hub: bool, dark: bool) -> void:
	lamp(r.center + Vector3.UP * 5.0, region.light.lerp(KIND[r.kind][0], 0.35), 20.0, 0.35 if dark else 1.1)
	blocks.append({at = r.center, radius = 3.0 if r.kind in FIGHTS else 5.0})
	for d in r.doors: blocks.append({at = d.body.position, radius = 3.4})
	if r.kind in ["exit", "boss"]: for i in 4: blocks.append({at = ladder_spot(i, 4), radius = 2.2})
	if r.kind in ["fight", "trial", "elite"] and depth >= 3 and randf() < 0.3: for i in randi_range(2, 4): vent(r)
	if r.kind in FIGHTS and r.shape not in ["bridge", "moat", "pits", "hall"] and not hub:
		match randi() % (5 if r.kind != "boss" else 1) if mini(r.box.size.x, r.box.size.y) > 5 else randi_range(2, 3):
			0:
				for i in 6: pillar(r, r.center + Vector3(sin(TAU * i / 6), 0, cos(TAU * i / 6)) * r.box.size.x * TILE * 0.31)
			1: dais(r)
			2:  # cover to fight around
				for i in 5: cover(r)
			3:
				for x in [-1, 1]:
					for z in [-1, 1]: pillar(r, r.center + Vector3(x, 0, z) * 6.0)
			4:
				dais(r)
				for i in 2: cover(r)
	for i in (3 if r.kind == "boss" else 1 if r.kind in FIGHTS else 0): place_brazier(r)
	for i in (10 if hub else 5):  # the region's own scenery, near the edges
		var at := edge_spot(r)
		if at != Vector3.INF: prop(region.prop, at)

func vent(r: Dictionary) -> void:
	for attempt in 12:
		var at := middle_of(r.tiles.pick_random(), r.y)
		if not is_clear(at, 1.6) or not solid_ground(at, 2.1): continue
		var h := Hazard.new()
		h.game = game
		h.color = [Color(1, 0.4, 0.1), Color(0.5, 0.9, 0.3), Color(0.6, 0.7, 1)][int(depth / 4.0) % 3]
		h.position = at
		add_child(h)
		blocks.append({at = at, radius = 1.9})
		return

func edge_spot(r: Dictionary) -> Vector3:
	for attempt in 12:
		var t: Vector2i = r.tiles.pick_random()
		if tiles[t].pit or DIRS.all(func(w): return tiles.has(t + w)): continue
		var at := middle_of(t, r.y) + Vector3(randf_range(-0.8, 0.8), 0, randf_range(-0.8, 0.8))
		if is_clear(at, 1.3): return at
	return Vector3.INF

func is_clear(at: Vector3, radius: float) -> bool:
	return not blocks.any(func(b): return Vector2(b.at.x - at.x, b.at.z - at.z).length() < b.radius + radius)

func solid_ground(at: Vector3, radius: float) -> bool:
	for w in [Vector3.ZERO, Vector3(radius, 0, 0), Vector3(-radius, 0, 0), Vector3(0, 0, radius), Vector3(0, 0, -radius)]:
		if over_pit(at + w): return false
	return true

func pillar(r: Dictionary, at: Vector3) -> void:
	if not is_clear(at, 0.9) or not solid_ground(at, 1.8): return
	var c := CylinderShape3D.new()
	c.radius = 0.8
	c.height = 7
	add_solid(c, at + Vector3.UP * 3.5, 0)
	add_part(Fx.tube(0.75, 7, 0.65), wall_skin, at + Vector3.UP * 3.5, 0)
	add_part(Fx.tube(1.1, 0.5, 0.9), trim_skin, at + Vector3.UP * 0.25, 0)
	add_part(Fx.tube(0.7, 0.6, 1.15), trim_skin, at + Vector3.UP * 6.7, 0)
	blocks.append({at = at, radius = 1.2})

func slab_mesh(p: PackedVector3Array) -> ArrayMesh:
	## A six-sided block from its corners: near and far face, each [foot low, top low, foot high, top high].
	var middle := Vector3.ZERO
	for v in p: middle += v / 8.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		var normal := (p[f[1]] - p[f[0]]).cross(p[f[3]] - p[f[0]]).normalized()
		var away: bool = normal.dot(p[f[0]] - middle) > 0
		st.set_normal(normal if away else -normal)
		for i in ([0, 3, 2, 0, 2, 1] if away else [0, 1, 2, 0, 2, 3]): st.add_vertex(p[f[i]])
	return st.commit()

func dais(r: Dictionary) -> void:
	## A raised stage with a ramp on two sides.
	var side := Vector3(7, 0, 0) if randf() < 0.5 else Vector3(0, 0, 7)
	var tall := 1.4
	var wide := 7.0
	add_box(r.center + Vector3.UP * tall / 2, Vector3(wide, tall, wide), 0, floor_skin)
	add_part(Fx.box(Vector3(wide + 0.3, 0.25, wide + 0.3)), trim_skin, r.center + Vector3.UP * (tall - 0.2), 0)
	for s in [-1, 1]:
		var top: Vector3 = r.center + side.normalized() * s * wide / 2 + Vector3.UP * tall
		var foot: Vector3 = top + side.normalized() * s * 3.4 - Vector3.UP * tall
		var run := foot - top
		var shape := BoxShape3D.new()
		shape.size = Vector3(4.0, 0.4, run.length())
		var c := CollisionShape3D.new()
		c.shape = shape
		c.basis = Basis.looking_at(-run.normalized())
		c.position = (top + foot) / 2 - c.basis.y * 0.2
		solids.add_child(c)
		var m := Fx.mesh(Fx.box(shape.size), floor_skin, c.position)
		m.basis = c.basis
		add_child(m)
		for x in [-1, 1]:  # solid sides with upright ends: nobody catches on them or gets wedged below
			var out: Vector3 = c.basis.x * x
			var points := PackedVector3Array()
			for o in [1.95, 2.25]:
				for y in [-0.1, 0.55]:
					points.append(foot + out * o + Vector3.UP * y)
					points.append(top + out * o + Vector3.UP * (y if y > 0 else y - tall))
			var side_shape := ConvexPolygonShape3D.new()
			side_shape.points = points
			var sc := CollisionShape3D.new()
			sc.shape = side_shape
			solids.add_child(sc)
			add_child(Fx.mesh(slab_mesh(points), trim_skin, Vector3.ZERO))
	blocks.append({at = r.center, radius = 7.5})

func cover(r: Dictionary) -> void:
	for attempt in 10:
		var at := middle_of(r.tiles.pick_random(), r.y) + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1))
		if not is_clear(at, 2.0) or not solid_ground(at, 3.5): continue
		var turn := PI / 2 * (randi() % 2)
		add_box(at + Vector3.UP * 0.65, Vector3(3.4, 1.3, 0.9), turn, wall_skin)
		add_part(Fx.box(Vector3(3.7, 0.25, 1.15)), trim_skin, at + Vector3.UP * 1.35, turn)
		blocks.append({at = at, radius = 2.0})
		return

func place_brazier(r: Dictionary) -> void:
	for attempt in 30:
		var at := middle_of(r.tiles.pick_random(), r.y) + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
		if not is_clear(at, 1.0) or not solid_ground(at, 1.4): continue
		var element: String = D.ELEMENTS.keys().pick_random()
		var color: Color = D.ELEMENTS[element].color
		var c := CylinderShape3D.new()
		c.radius = 0.4
		c.height = 1.1
		add_solid(c, at + Vector3(0, 0.55, 0), 0)
		add_part(Fx.tube(0.14, 1.0, 0.1), dark_skin, at + Vector3(0, 0.5, 0), 0)
		add_part(Fx.tube(0.22, 0.3, 0.5), trim_skin, at + Vector3(0, 1.05, 0), 0)
		add_part(Fx.tube(0.45, 0.12), trim_skin, at + Vector3(0, 0.06, 0), 0)
		var flame := Node3D.new()
		flame.position = at + Vector3(0, 1.2, 0)
		add_child(flame)
		flame.add_child(Fx.mesh(Fx.tube(0.34, 1.0, 0.0), Fx.glow(color, 1.6), Vector3(0, 0.45, 0)))
		flame.add_child(Fx.mesh(Fx.tube(0.2, 0.6, 0.0), Fx.glow(color.lightened(0.7), 2.0), Vector3(0, 0.3, 0.12)))
		var light := OmniLight3D.new()
		light.light_color = color
		light.omni_range = 6
		light.position.y = 0.6
		flame.add_child(light)
		braziers.append({at = at, element = element, wait = 0.0, flame = flame})
		blocks.append({at = at, radius = 0.6})
		return

func prop(kind: String, at: Vector3) -> void:
	var p := Node3D.new()
	p.position = at
	p.rotation.y = randf() * TAU
	p.scale = Vector3.ONE * randf_range(0.85, 1.25)
	add_child(p)
	var ink: Color = region.ink
	var acc: Color = region.accent
	match kind:
		"cherry":
			Look.part(p, "tube", Vector3(0.28, 2.6, 0.16), Vector3(0, 1.3, 0), Color(0.42, 0.24, 0.22), Vector3(0, 0, 0.12))
			for b in [Vector3(0, 3.2, 0), Vector3(0.9, 2.7, 0.3), Vector3(-0.8, 2.8, -0.3), Vector3(0.1, 2.9, 0.9), Vector3(0, 3.8, -0.2)]:
				Look.part(p, "ball", Vector3.ONE * randf_range(0.8, 1.2), b, Color(1, 0.62, 0.76).lerp(Color(1, 0.85, 0.9), randf()))
		"coral":
			for i in 5:
				var a := TAU * i / 5
				Look.part(p, "tube", Vector3(0.2, randf_range(1.2, 2.6), 0.08), Vector3(sin(a) * 0.35, 0.9, cos(a) * 0.35), acc.lerp(Color(1, 0.8, 0.5), i * 0.18), Vector3(cos(a) * 0.35, 0, -sin(a) * 0.35))
			Look.part(p, "ball", Vector3(1.0, 0.5, 1.0), Vector3(0, 0.15, 0), Color(0.9, 0.55, 0.8))
		"furnace":
			Look.part(p, "box", Vector3(1.7, 1.9, 1.5), Vector3(0, 0.95, 0), Color(0.3, 0.26, 0.34))
			Look.part(p, "box", Vector3(1.0, 0.8, 0.2), Vector3(0, 0.75, -0.72), Color(1, 0.6, 0.15), Vector3.ZERO, 2.2)
			Look.part(p, "tube", Vector3(0.45, 2.4, 0.3), Vector3(0.3, 3.0, 0), Color(0.5, 0.3, 0.3))
			Look.part(p, "ring", Vector3(0.36, 0, 0.52), Vector3(0.3, 4.2, 0), acc)
		"crystal":
			for i in 5:
				var a := TAU * i / 5
				Look.part(p, "gem", Vector3(0.32, randf_range(1.4, 3.4), 0), Vector3(sin(a) * 0.45 * mini(i, 1), 0.8, cos(a) * 0.45 * mini(i, 1)), acc.lerp(Color(0.8, 0.4, 1), i * 0.2), Vector3(cos(a), 0, -sin(a)) * 0.35 * mini(i, 1), 0.35)
		"stall":
			Look.part(p, "box", Vector3(2.2, 0.9, 1.1), Vector3(0, 0.45, 0), Color(0.6, 0.35, 0.2))
			for x in [-1, 1]: Look.part(p, "tube", Vector3(0.06, 2.5, 0.06), Vector3(x, 1.25, -0.4), Color(0.35, 0.2, 0.15))
			for i in 5: Look.part(p, "box", Vector3(0.48, 0.1, 1.7), Vector3(-0.96 + i * 0.48, 2.6, 0), Color(0.95, 0.3, 0.3) if i % 2 else Color(1, 0.96, 0.88), Vector3(0.25, 0, 0))
			for i in 3: Look.part(p, "ball", Vector3.ONE * 0.2, Vector3(-0.6 + i * 0.6, 1.05, 0), [Color(1, 0.6, 0.1), Color(0.4, 0.85, 0.4), Color(0.9, 0.3, 0.6)][i])
		"mushroom":
			Look.part(p, "tube", Vector3(0.3, 2.0, 0.2), Vector3(0, 1.0, 0), Color(0.95, 0.92, 0.85))
			Look.part(p, "ball", Vector3(1.3, 0.7, 1.3), Vector3(0, 2.1, 0), [Color(0.35, 0.8, 0.95), Color(0.85, 0.4, 0.95), Color(0.45, 0.95, 0.6)].pick_random(), Vector3.ZERO, 0.3)
			for i in 5: Look.part(p, "ball", Vector3.ONE * 0.2, Vector3(sin(i * 1.26) * 0.85, 2.5, cos(i * 1.26) * 0.85), Color(1, 1, 0.9), Vector3.ZERO, 0.8)
		"statue":
			Look.part(p, "box", Vector3(1.4, 0.8, 1.4), Vector3(0, 0.4, 0), acc)
			Look.part(p, "tube", Vector3(0.55, 1.7, 0.3), Vector3(0, 1.6, 0), Color(0.86, 0.9, 1))
			Look.part(p, "ball", Vector3.ONE * 0.36, Vector3(0, 2.75, 0), Color(0.86, 0.9, 1))
			for x in [-1, 1]: p.add_child(Look.board(PackedVector2Array([Vector2(0, 0), Vector2(x * 1.2, 0.9), Vector2(x * 1.3, 0.2), Vector2(x * 0.9, -0.5)]), 0.1, Color(1, 1, 1), Vector3(x * 0.2, 2.1, 0.25)))
			Look.part(p, "box", Vector3(0.12, 1.9, 0.05), Vector3(0, 1.7, -0.5), acc)
		"torii":
			for x in [-1, 1]: Look.part(p, "tube", Vector3(0.16, 3.0, 0.13), Vector3(x * 0.9, 1.5, 0), acc, Vector3(0, 0, x * 0.05), 0.5)
			Look.part(p, "box", Vector3(2.8, 0.28, 0.35), Vector3(0, 3.05, 0), ink, Vector3.ZERO, 0.4)
			Look.part(p, "box", Vector3(2.2, 0.16, 0.2), Vector3(0, 2.45, 0), acc, Vector3.ZERO, 0.5)
	var c := CylinderShape3D.new()
	c.radius = 0.9 if kind in ["furnace", "stall"] else 0.5
	c.height = 4
	add_solid(c, at + Vector3.UP * 2, 0)
	blocks.append({at = at, radius = 1.3})

func backdrop() -> void:
	## The tower around you: far pillars and rings, and a beam over the way up.
	var mid := Vector3.ZERO
	for r in rooms: mid += r.center / rooms.size()
	mid.y = 0
	var far: Color = region.horizon.lerp(region.wall, 0.35)
	for i in 14:
		var a := TAU * i / 14
		add_part(Fx.tube(9, 340, 9), Fx.stone(far), mid + Vector3(sin(a), 0, cos(a)) * 190, 0)
	for i in 5:
		var ring := TorusMesh.new()
		ring.inner_radius = 176
		ring.outer_radius = 188
		ring.rings = 40
		ring.ring_segments = 6
		add_part(ring, Fx.stone(far.lerp(region.accent, 0.35)), mid + Vector3.UP * (-60 + i * 55), 0)
	for r in rooms:
		if r.kind in ["exit", "boss"]:
			add_part(Fx.tube(0.5, 160), Fx.glow(Color(1, 0.95, 0.75), 1.2, 0.4), r.center + Vector3.UP * 88, 0)

# --- Small builders ---

func lamp(at: Vector3, color: Color, reach: float, energy: float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = color
	l.omni_range = reach
	l.light_energy = energy
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45
	add_child(l)

func add_part(shape: Mesh, skin: Material, at: Vector3, turn: float) -> MeshInstance3D:
	var m := Fx.mesh(shape, skin, at)
	m.rotation.y = turn
	add_child(m)
	return m

func add_solid(shape: Shape3D, at: Vector3, turn: float, onto = null) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = at
	c.rotation.y = turn
	(solids if onto == null else onto).add_child(c)

func add_box(at: Vector3, dims: Vector3, turn: float, skin: Material) -> void:
	var b := BoxShape3D.new()
	b.size = dims
	add_solid(b, at, turn)
	add_part(Fx.box(dims), skin, at, turn)

# --- Finding the way ---

func bake_paths() -> void:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.cell_size = 0.25
	nav.cell_height = 0.25
	nav.agent_radius = 0.75
	nav.agent_height = 1.75
	nav.agent_max_climb = 0.25
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, source, solids)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	var ground := NavigationRegion3D.new()
	ground.navigation_mesh = nav
	add_child(ground)
	check_paths(nav)

func check_paths(nav: NavigationMesh) -> void:
	## Walks from the start to everywhere on a map of its own. If a doorway cannot be
	## reached, "whole" is false and the game builds another floor.
	var map := NavigationServer3D.map_create()
	NavigationServer3D.map_set_use_async_iterations(map, false)
	NavigationServer3D.map_set_cell_size(map, nav.cell_size)
	NavigationServer3D.map_set_cell_height(map, nav.cell_height)
	NavigationServer3D.map_set_active(map, true)
	var ground := NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(ground, false)
	NavigationServer3D.region_set_map(ground, map)
	NavigationServer3D.region_set_navigation_mesh(ground, nav)
	NavigationServer3D.map_force_update(map)
	var gets_to := func(at: Vector3) -> bool:
		var path := NavigationServer3D.map_get_path(map, start_spot(), at, true)
		return not path.is_empty() and Vector2(path[-1].x - at.x, path[-1].z - at.z).length() < 2.2
	whole = halls.all(func(h): return gets_to.call(h.from) and gets_to.call(h.to))
	if whole:  # small walled-off corners: nothing may appear there
		var cut := 0
		for t in tiles:
			var info: Dictionary = tiles[t]
			if info.room >= 0 and not info.pit and not gets_to.call(middle_of(t, rooms[info.room].y)):
				info.cut = true
				cut += 1
		whole = cut < 8
	NavigationServer3D.free_rid(ground)
	NavigationServer3D.free_rid(map)

func way_to(from: Vector3, to: Vector3, who: Node = null) -> Vector3:
	## Direction of the next step on the walkable path to a point. A walker who gives its
	## name keeps to a path for a moment: with two equally long ways around something it
	## would otherwise change its mind every frame and stand still.
	var id := who.get_instance_id() if who != null else 0
	var now := Engine.get_physics_frames()
	var plan: Dictionary = plans.get(id, {})
	if id == 0 or plan.is_empty() or now > plan.until or to.distance_to(plan.to) > 1.5:
		plan = {path = NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true), to = to, until = now + 45}
		if id != 0: plans[id] = plan
	while plan.path.size() > 0:
		var step := Vector3(plan.path[0].x - from.x, 0, plan.path[0].z - from.z)
		if step.length() > 0.3: return step.normalized()
		plan.path.remove_at(0)
	return Vector3(to.x - from.x, 0, to.z - from.z).normalized()

func start_spot() -> Vector3:
	return rooms[0].center + Vector3(0, 0, 4)

func exit_room() -> Dictionary:
	for r in rooms:
		if r.kind in ["exit", "boss"]: return r
	return rooms[0]

func ladder_spot(i: int, count := 2) -> Vector3:
	return exit_room().center + Vector3((i - (count - 1) / 2.0) * 4.2, 0, -9.5)

func free_spot(away: float, from: Vector3, room = null) -> Vector3:
	## A clear place to stand, in the given room or the one nearest to "from".
	if room == null: room = room_at(from)
	if room == null:
		room = rooms[0]
		for r in rooms:
			if r.center.distance_to(from) < room.center.distance_to(from): room = r
	var best: Vector3 = room.center + Vector3.UP * 1.6
	for i in 50:
		var at := middle_of(room.tiles.pick_random(), room.y + 0.1) + Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
		if tiles[tile_of(at)].get("cut", false) or not solid_ground(at, 0.8) or blocks.any(func(b): return b.radius < 3.0 and Vector2(b.at.x - at.x, b.at.z - at.z).length() < b.radius + 1.0): continue
		if Vector2(at.x - room.center.x, at.z - room.center.z).length() < 7.5 and blocks.any(func(b): return b.radius == 7.5 and b.at == room.center): continue
		best = at
		if at.distance_to(from) >= away: break
	return best
