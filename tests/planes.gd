extends SceneTree
## Finds flickering surfaces: faces of two boxes that share a plane, overlap and can be seen.
## Usage: godot --headless --path . --script res://tests/planes.gd -- [floors] [seed]
var fails := 0
func _init() -> void: run()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	seed(int(args[1]) if args.size() > 1 else 1)
	load("res://scripts/save.gd").path = "user://test_planes.json"  # never touch the real save
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for i in 3: await process_frame
	game.start_run("swordsman")
	var kinds := {}
	for f in (int(args[0]) if args else 16):
		game.floor_number = f + 1
		game.load_floor()
		await process_frame
		look(game.arena, kinds)
	var list := kinds.keys()
	list.sort_custom(func(a, b): return kinds[a][0] > kinds[b][0])
	for k in list.slice(0, 25): print("%5d  %s   e.g. %s" % [kinds[k][0], k, kinds[k][1]])
	print("RESULT planes: %d flickering overlaps of %d kinds" % [fails, kinds.size()])
	quit(1 if fails else 0)

func look(a, kinds: Dictionary) -> void:
	var names := {a.floor_skin: "floor", a.wall_skin: "wall", a.trim_skin: "trim", a.dark_skin: "dark", a.light_skin: "light"}
	var boxes := []
	var sorted := {}   # "axis side plane": faces
	for m in a.find_children("*", "MeshInstance3D", true, false):
		if not (m.mesh is BoxMesh) or not names.has(m.material_override): continue
		var b: Basis = m.global_basis
		var flat := true
		for i in 3: flat = flat and maxf(absf(b[i].x), maxf(absf(b[i].y), absf(b[i].z))) > 0.9999
		if not flat: continue
		var half: Vector3 = (b * (m.mesh.size / 2)).abs()
		boxes.append({low = m.global_position - half, high = m.global_position + half, skin = names[m.material_override], size = m.mesh.size})
	for i in boxes.size():
		for axis in 3:
			for side in [0, 1]:
				var at: float = boxes[i].high[axis] if side else boxes[i].low[axis]
				for near in [0, 1]:
					var key := [axis, side, int(floor(at / 0.03)) + near]
					if not sorted.has(key): sorted[key] = []
					sorted[key].append([i, at])
	var done := {}
	for key in sorted:
		var axis: int = key[0]
		var u := (axis + 1) % 3
		var v := (axis + 2) % 3
		var faces: Array = sorted[key]
		for i in faces.size():
			for j in range(i + 1, faces.size()):
				var p: Dictionary = boxes[faces[i][0]]
				var q: Dictionary = boxes[faces[j][0]]
				if absf(faces[i][1] - faces[j][1]) > 0.012 or p.skin == q.skin: continue
				var pair := [faces[i][0], faces[j][0], axis, key[1]]
				if done.has(pair): continue
				done[pair] = true
				var lo := Vector2(maxf(p.low[u], q.low[u]), maxf(p.low[v], q.low[v]))
				var hi := Vector2(minf(p.high[u], q.high[u]), minf(p.high[v], q.high[v]))
				if hi.x - lo.x < 0.03 or hi.y - lo.y < 0.03: continue
				var seen := false
				for s in 25:  # is any part of it in the open?
					var spot := Vector3.ZERO
					spot[u] = lerpf(lo.x, hi.x, (s % 5 + 0.5) / 5.0)
					spot[v] = lerpf(lo.y, hi.y, (int(s / 5.0) + 0.5) / 5.0)
					spot[axis] = faces[i][1] + (0.03 if key[1] else -0.03)
					var open := func(b): return spot.x > b.low.x and spot.x < b.high.x and spot.y > b.low.y and spot.y < b.high.y and spot.z > b.low.z and spot.z < b.high.z
					if not boxes.any(open): seen = true; break
				if not seen: continue
				fails += 1
				var kind := "%s %s + %s %s, %s" % [p.skin, p.size.snappedf(0.01) * Vector3(0, 1, 1), q.skin, q.size.snappedf(0.01) * Vector3(0, 1, 1), ["side", "top" if key[1] else "bottom", "side"][axis]]
				if not kinds.has(kind): kinds[kind] = [0, Vector3(lo.x, lo.y, faces[i][1]).snappedf(0.01)]
				kinds[kind][0] += 1
