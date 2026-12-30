extends RefCounted
## How every weapon is held and swung, after how people really do it: a sword's front hand sits under
## the guard and the other on the pommel, a spear is pushed by the rear hand and slides through the
## front one, an axe's upper hand slides down as it falls, claws grow from the knuckles.
## A pose is [position, rotation in degrees] of the place where the right hand holds the weapon, in
## front of the eyes. The weapon points along -Z.

const STYLE := {longsword = "sword", runeblade = "sword", cleaver = "sword", katana = "sword", rapier = "rapier", greatsword = "great", nodachi = "great", daggers = "knives",
	spear = "spear", glaive = "glaive", axe = "axe", hammer = "axe", scythe = "scythe", claws = "claws"}
const BOTH := ["greatsword", "nodachi", "spear", "glaive", "scythe", "hammer"]   # always two hands: what the off hand had hangs from the belt
const BOTH_IF_FREE := ["longsword", "katana", "axe"]

# Where the hands are along the shaft, forward positive: [at rest, as it hits]
const RIGHT := {axe = [0.27, 0.03], hammer = [0.27, 0.03]}
const LEFT := {longsword = [-0.105, -0.105], katana = [-0.13, -0.13], greatsword = [-0.21, -0.21], nodachi = [-0.25, -0.25], spear = [0.42, 0.16], glaive = [0.4, 0.27],
	axe = [-0.14, -0.14], hammer = [-0.15, -0.15], scythe = [-0.4, -0.4]}
const SHIFT := {scythe = 0.3}   # held this much farther up its shaft

const REST := {
	sword = [Vector3(0.31, -0.35, -0.58), Vector3(44, 2, 0)],
	great = [Vector3(0.3, -0.37, -0.54), Vector3(56, -8, 0)],
	rapier = [Vector3(0.27, -0.3, -0.66), Vector3(14, 3, 0)],
	knives = [Vector3(0.32, -0.32, -0.55), Vector3(34, 24, 0)],
	spear = [Vector3(0.33, -0.38, -0.24), Vector3(9, 4, 0)],
	glaive = [Vector3(0.32, -0.42, -0.26), Vector3(20, 2, 0)],
	axe = [Vector3(0.2, -0.52, -0.46), Vector3(58, -22, 0)],
	scythe = [Vector3(0.24, -0.34, -0.52), Vector3(48, -30, 0)],
	claws = [Vector3(0.28, -0.29, -0.5), Vector3(30, 12, 0)],
}
const TURN := {sword = -28.0, great = -30.0, rapier = -25.0, knives = -30.0, spear = 20.0, glaive = -15.0, axe = 150.0, scythe = 165.0, claws = 0.0}  # how it lies in the hand at rest
const EDGE_ON_TOP := ["axe", "scythe"]   # as they are modelled. All others cut with the lower edge

const GUARD := {
	any = [Vector3(0.26, -0.24, -0.55), Vector3(20, 66, 0)],
	spear = [Vector3(0.28, -0.34, -0.45), Vector3(22, 58, 0)],
	glaive = [Vector3(0.28, -0.34, -0.45), Vector3(22, 58, 0)],
	scythe = [Vector3(0.12, -0.24, -0.5), Vector3(18, 55, 0)],
	axe = [Vector3(0.22, -0.34, -0.45), Vector3(25, 60, 0)],
	claws = [Vector3(0.13, -0.17, -0.48), Vector3(62, 38, 0)],
}
const CHARGE := {
	any = [Vector3(0.3, -0.1, -0.36), Vector3(104, -22, 0)],
	great = [Vector3(0.27, -0.08, -0.38), Vector3(112, -28, 0)],
	rapier = [Vector3(0.32, -0.16, -0.3), Vector3(6, 2, 0)],
	spear = [Vector3(0.32, -0.22, -0.12), Vector3(3, 3, 0)],
	glaive = [Vector3(0.22, -0.2, -0.38), Vector3(70, -50, 0)],
	scythe = [Vector3(0.26, -0.16, -0.44), Vector3(56, -62, 0)],
	claws = [Vector3(0.32, -0.06, -0.3), Vector3(68, -14, 0)],
}
const PLUNGE := [Vector3(0.05, -0.26, -0.5), Vector3(-78, 0, 0)]

# Where a cut begins and ends. What is not here uses "any".
const PATHS := {
	any = {
		right = [[Vector3(0.42, -0.14, -0.42), Vector3(28, -82, 0)], [Vector3(-0.22, -0.36, -0.56), Vector3(-14, 76, 0)]],
		left = [[Vector3(-0.18, -0.16, -0.48), Vector3(26, 80, 0)], [Vector3(0.42, -0.36, -0.48), Vector3(-14, -72, 0)]],
		down = [[Vector3(0.17, 0.02, -0.4), Vector3(118, -6, 0)], [Vector3(0.06, -0.44, -0.6), Vector3(-44, 4, 0)]],
		charged = [[Vector3(0.32, 0.04, -0.38), Vector3(116, -28, 0)], [Vector3(-0.12, -0.46, -0.6), Vector3(-44, 28, 0)]],
		thrust = [[Vector3(0.28, -0.24, -0.22), Vector3(4, 3, 0)], [Vector3(0.08, -0.2, -0.92), Vector3(2, 1, 0)]],
		stab = [[Vector3(0.3, -0.28, -0.3), Vector3(6, 5, 0)], [Vector3(0.1, -0.21, -0.92), Vector3(2, 0, 0)]],
		riser = [[Vector3(0.18, -0.5, -0.46), Vector3(-52, -10, 0)], [Vector3(0.12, 0.02, -0.5), Vector3(102, 4, 0)]],
		spin = [[Vector3(0.44, -0.24, -0.4), Vector3(4, -92, 0)], [Vector3(-0.26, -0.3, -0.48), Vector3(0, 112, 0)]],
	},
	spear = {
		stab = [[Vector3(0.32, -0.27, -0.1), Vector3(4, 4, 0)], [Vector3(0.17, -0.23, -0.72), Vector3(2, 2, 0)]],
		thrust = [[Vector3(0.32, -0.24, -0.06), Vector3(3, 3, 0)], [Vector3(0.14, -0.2, -0.8), Vector3(1, 1, 0)]],
		charged = [[Vector3(0.32, -0.2, -0.04), Vector3(2, 3, 0)], [Vector3(0.12, -0.2, -0.86), Vector3(0, 1, 0)]],
		spin = [[Vector3(0.24, -0.26, -0.38), Vector3(8, -70, 0)], [Vector3(-0.02, -0.32, -0.36), Vector3(0, 86, 0)]],
	},
	glaive = {
		right = [[Vector3(0.2, -0.22, -0.36), Vector3(26, -66, 0)], [Vector3(0.06, -0.38, -0.36), Vector3(-10, 62, 0)]],
		left = [[Vector3(0.08, -0.24, -0.38), Vector3(22, 66, 0)], [Vector3(0.24, -0.38, -0.36), Vector3(-10, -58, 0)]],
		spin = [[Vector3(0.24, -0.26, -0.38), Vector3(8, -70, 0)], [Vector3(-0.02, -0.32, -0.36), Vector3(0, 86, 0)]],
		thrust = [[Vector3(0.32, -0.24, -0.1), Vector3(3, 3, 0)], [Vector3(0.15, -0.21, -0.72), Vector3(1, 1, 0)]],
	},
	axe = {
		right = [[Vector3(0.36, -0.1, -0.36), Vector3(38, -80, 0)], [Vector3(-0.14, -0.4, -0.54), Vector3(-16, 66, 0)]],
		down = [[Vector3(0.18, 0.04, -0.36), Vector3(124, -8, 0)], [Vector3(0.05, -0.48, -0.56), Vector3(-46, 4, 0)]],
		charged = [[Vector3(0.26, 0.06, -0.34), Vector3(128, -20, 0)], [Vector3(0.0, -0.5, -0.58), Vector3(-50, 16, 0)]],
	},
	scythe = {  # low and wide from the hips, the blade flat and ahead of the arms
		right = [[Vector3(0.36, -0.3, -0.42), Vector3(2, -78, 0)], [Vector3(-0.12, -0.36, -0.58), Vector3(-10, 58, 0)]],
		left = [[Vector3(-0.08, -0.28, -0.52), Vector3(4, 64, 0)], [Vector3(0.36, -0.36, -0.48), Vector3(-10, -66, 0)]],
		spin = [[Vector3(0.38, -0.26, -0.42), Vector3(4, -88, 0)], [Vector3(-0.16, -0.32, -0.52), Vector3(-4, 88, 0)]],
		charged = [[Vector3(0.22, 0.0, -0.4), Vector3(100, -24, 0)], [Vector3(0.0, -0.44, -0.58), Vector3(-30, 14, 0)]],
		down = [[Vector3(0.2, 0.0, -0.4), Vector3(104, -8, 0)], [Vector3(0.05, -0.44, -0.58), Vector3(-32, 4, 0)]],
	},
	knives = {
		right = [[Vector3(0.44, -0.1, -0.38), Vector3(24, -68, 0)], [Vector3(-0.14, -0.3, -0.6), Vector3(-10, 58, 0)]],
		left = [[Vector3(0.44, -0.34, -0.38), Vector3(-6, -64, 0)], [Vector3(-0.12, -0.12, -0.6), Vector3(28, 52, 0)]],
	},
	claws = {  # rakes from the shoulder, down and across. The other hand does the same mirrored
		right = [[Vector3(0.4, 0.02, -0.34), Vector3(66, -16, 0)], [Vector3(-0.06, -0.4, -0.62), Vector3(-34, 26, 0)]],
		left = [[Vector3(0.44, -0.14, -0.36), Vector3(26, -48, 0)], [Vector3(-0.1, -0.24, -0.64), Vector3(4, 46, 0)]],
		down = [[Vector3(0.24, 0.08, -0.34), Vector3(84, -4, 0)], [Vector3(0.08, -0.44, -0.62), Vector3(-46, 6, 0)]],
		charged = [[Vector3(0.36, 0.08, -0.32), Vector3(84, -14, 0)], [Vector3(-0.1, -0.44, -0.64), Vector3(-44, 30, 0)]],
		thrust = [[Vector3(0.28, -0.22, -0.24), Vector3(8, 6, 0)], [Vector3(0.1, -0.18, -0.9), Vector3(4, 2, 0)]],
		riser = [[Vector3(0.22, -0.46, -0.42), Vector3(-34, 4, 0)], [Vector3(0.14, 0.02, -0.56), Vector3(74, 6, 0)]],
		spin = [[Vector3(0.44, -0.2, -0.4), Vector3(8, -70, 0)], [Vector3(-0.2, -0.24, -0.54), Vector3(4, 70, 0)]],
	},
}
# Turns the edge into the cut, for weapons that cut with the lower edge. The others are half a turn away.
const ROLL := {right = -85.0, left = 85.0, spin = -85.0, down = 0.0, charged = -30.0, riser = 180.0, thrust = -10.0, stab = -10.0}

static func style(type: String) -> String: return STYLE.get(type, "sword")
static func full(type: String) -> bool: return type in BOTH
static func of(table: Dictionary, type: String): return table.get(style(type), table.get("any"))
static func path(type: String, move: String) -> Array: return PATHS.get(style(type), {}).get(move, PATHS.any.get(move))

static func along(table: Dictionary, type: String, hit: float) -> float:
	var at: Array = table.get(type, [0.0, 0.0])
	return lerpf(at[0], at[1], hit)

static func roll(type: String, move: String) -> float:
	## How far the weapon is turned in the hand during a move. "" is at rest.
	if style(type) == "claws": return 0.0
	if move == "": return TURN[style(type)]
	var by: float = ROLL.get(move, 0.0)
	return wrapf(by + 180.0, -180.0, 180.0) if style(type) in EDGE_ON_TOP else by
