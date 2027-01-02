extends RefCounted
## Rooms laid out by hand. They turn up among the rooms the tower makes up itself.
## tiles: one line for each row, . is floor, o is a pit, a space is nothing. A tile is 4 meters wide.
## things: [what, x, z, turn], in meters from the middle and quarter turns. foes: [who, x, z], "" is anyone who lives here.

const CHANCE := 0.3   # that a fight takes place in one of these, if any fits

static var ROOMS := {
}

static var asked := ""   # every fight takes place in this one

static var resting := false   # set when a floor with these did not come out walkable

static func pick(kind: String, depth: int) -> String:
	if asked != "" and ROOMS.has(asked): return asked
	if resting: return ""
	var fit := []
	for id in ROOMS:
		var r: Dictionary = ROOMS[id]
		if kind in r.kinds and depth >= r.from and depth <= r.to: fit.append(id)
	return fit.pick_random() if fit and randf() < CHANCE else ""
