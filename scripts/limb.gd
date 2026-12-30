extends Node3D
## One of your own arms, as you see it in front of you: a hand that closes around what it holds,
## a forearm and a sleeve. The hand turns so that the wrist lies toward the elbow, as a real one must.

const Models := preload("res://scripts/models.gd")
const UPPER := 0.35
const LOWER := 0.33
const WRIST := Vector3(0.02, 0.095, 0.004)       # in the closed hand: +X its back, -Y the knuckles, -Z the thumb
const WRIST_OPEN := Vector3(0.0, -0.004, 0.09)   # in the open one: +Y the palm, -Z the fingers

var side := 1.0           # -1 for the left
var fist: Node3D
var palm: Node3D
var fore: Node3D
var upper: Node3D
var last := Vector3.ZERO  # which way the wrist lay, so that it never flips over

func build(new_side: float, armored: bool, colors: Dictionary) -> void:
	side = new_side
	var kind := "armored" if armored else "bare"
	fist = Models.build("fist_" + kind, colors)
	palm = Models.build("palm_" + kind, colors)
	fore = Models.build("fore_" + kind, colors)
	upper = Models.build("sleeve_" + kind, colors)
	for part in [fist, palm, fore, upper]: add_child(part)
	for part in find_children("*", "MeshInstance3D", true, false): part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func frame(thumb: Vector3, wrist_way: Vector3, before := Vector3.ZERO) -> Basis:
	## A right hand around a bar: the thumb points along it, the wrist lies as near to wrist_way as it can.
	var z := -thumb.normalized()
	var y := wrist_way.normalized() + before * 0.25
	y -= z * y.dot(z)
	if y.length() < 0.02: y = Vector3.DOWN - z * Vector3.DOWN.dot(z)
	y = y.normalized()
	return Basis(y.cross(z), y, z)

static func bend(shoulder: Vector3, hand: Vector3, pole: Vector3, upper_long: float, lower_long: float) -> Dictionary:
	## Where the elbow goes, and how much the arm has to stretch.
	var way := hand - shoulder
	var far := maxf(0.08, way.length())
	var size := maxf(1.0, far / (upper_long + lower_long) * 1.01)
	var a := upper_long * size
	var b := lower_long * size
	far = clampf(far, absf(a - b) + 0.01, a + b - 0.002)
	var ahead := way.normalized()
	var out := (pole - ahead * pole.dot(ahead)).normalized()
	var turn := acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	return {elbow = shoulder + (ahead * cos(turn) + out * sin(turn)) * a, size = size}

func pole() -> Vector3: return Vector3(side * 0.6, -1.0, 0.3)

func hold(shoulder: Vector3, at: Vector3, thumb: Vector3, open := false, wrist_way := Vector3.ZERO) -> void:
	## Everything in the parent's space. thumb: which way the thumb points along the thing held.
	var elbow: Vector3 = bend(shoulder, at, pole(), UPPER, LOWER).elbow
	var hand: Basis
	var wrist: Vector3
	fist.visible = not open
	palm.visible = open
	if open:
		var back := elbow - at
		back.y *= 0.35
		back = back.normalized()
		var across := Vector3.UP.cross(back).normalized()
		hand = Basis(across, back.cross(across), back)
		wrist = at + hand * WRIST_OPEN
	else:
		hand = frame(thumb, wrist_way if wrist_way != Vector3.ZERO else elbow - at, last if wrist_way == Vector3.ZERO else Vector3.ZERO)
		last = hand.y
		wrist = at + hand * (WRIST * Vector3(side, 1, 1))
	(palm if open else fist).transform = Transform3D(hand * Basis.from_scale(Vector3(side, 1, 1)), at)
	var bent := bend(shoulder, wrist, pole(), UPPER, LOWER)
	lay(fore, wrist, bent.elbow, LOWER, hand.x * side)
	lay(upper, bent.elbow, shoulder, UPPER, hand.x * side)

func lay(part: Node3D, from: Vector3, to: Vector3, long: float, near: Vector3) -> void:
	var z := (to - from)
	var size := z.length() / long
	z = z.normalized()
	var x := near - z * near.dot(z)
	x = x.normalized() if x.length() > 0.05 else z.cross(Vector3.UP).normalized()
	part.transform = Transform3D(Basis(x, z.cross(x), z) * Basis.from_scale(Vector3(side, 1, size)), from)
