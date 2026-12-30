"""What waits on the roof (v0.12.0). Front is -Z."""
import math
from kit import Model, V, star, disc
from enemies import GOLD, IRON, INK, BONE, EYE, WOOD, arm

S2 = (-1, 1)

def rungs(M, a, b, wide, mat, step=0.42, thick=0.07, side=(1, 0, 0)):
    """A ladder from a to b."""
    a, b, side = V(a), V(b), V(side) * wide / 2
    for s in S2: M.loft([tuple(a + side * s), tuple(b + side * s)], thick * 0.62, mat, 5)
    n = max(2, int((b - a).length / step))
    for k in range(n):
        p = a + (b - a) * ((k + 0.5) / n)
        M.loft([tuple(p - side), tuple(p + side)], thick * 0.45, mat, 5)

def wright():
    """The one who has been letting the ladders down. A robe of them hangs from its shoulders."""
    M = Model("wright"); R, D = "main", "main2"
    # the robe: narrow above, wide and torn below
    M.loft([(0, 0.75, 0.06), (0, 1.5, 0.02), (0, 2.3, -0.02), (0, 3.0, -0.04), (0, 3.5, 0.0), (0, 3.72, 0.04)],
           [(0.95, 0.86), (0.72, 0.64), (0.5, 0.42), (0.62, 0.42), (0.6, 0.36), (0.2, 0.2)], R, 14, wob=0.03)
    for k in range(13):
        a = math.tau * k / 13; long = 0.95 + 0.35 * (k % 3)
        M.slab([(-0.24, 0), (0.24, 0), (0.2, -long * 0.7), (0.05, -long), (-0.09, -long * 0.78), (-0.2, -long * 0.9)], 0.05, D if k % 2 else R, (math.sin(a) * 0.9, 1.02, math.cos(a) * 0.82), (-0.2, a, 0))
    # ladders let down from its belt, all around, some of them broken
    for k in range(9):
        a = math.tau * (k + 0.5) / 9; out = V((math.sin(a), 0, math.cos(a))); side = (math.cos(a), 0, -math.sin(a))
        low = 0.12 + 0.3 * (k * 5 % 4)
        rungs(M, V((0, 2.15, 0)) + out * 0.56, V((0, low, 0)) + out * 1.12, 0.36, GOLD if k % 3 else "g_ffe9a0", 0.3, 0.06, side)
    M.ring((0, 2.2, 0), 0.58, 0.07, GOLD, 16, 5)
    M.slab(star(0.24, 0.1, 8), 0.12, "g_fff0b8", (0, 2.2, -0.62))
    # chest: an open cage of ribs with a light in it
    for k in range(4):
        y = 2.55 + k * 0.23; w = 0.5 + 0.05 * k
        M.horn([(-w, y + 0.06, -0.1), (-w * 0.6, y, -0.5), (0, y - 0.05, -0.58), (w * 0.6, y, -0.5), (w, y + 0.06, -0.1)], 0.045, GOLD, 5)
    M.gem((0, 2.9, -0.36), 0.17, 0.5, "g_fff3c8", 6)
    # shoulders, and the great ladder it carries across them
    for s in S2:
        for k in range(3): M.hull([(s * (0.5 + k * 0.16), 3.62 - k * 0.12, -0.36), (s * (0.5 + k * 0.16), 3.62 - k * 0.12, 0.36), (s * (0.92 + k * 0.16), 3.4 - k * 0.2, -0.3), (s * (0.92 + k * 0.16), 3.4 - k * 0.2, 0.3), (s * (0.7 + k * 0.16), 3.76 - k * 0.12, 0)], GOLD if k == 1 else D)
    rungs(M, (-2.0, 4.0, 0.5), (2.0, 3.35, 0.5), 0.6, WOOD, 0.36, 0.1, (0, 1, 0.1))
    for k in range(5):  # small ladders and tools swing from it
        x = -1.6 + k * 0.8; y = 3.45 - (x + 2) * 0.16
        rungs(M, (x, y, 0.52), (x + 0.03, y - 0.65 - 0.2 * (k % 2), 0.56), 0.17, GOLD, 0.15, 0.035)
    # two small lower arms that never stop working
    for s in S2:
        M.loft([(s * 0.46, 2.75, -0.12), (s * 0.72, 2.4, -0.36), (s * 0.42, 2.42, -0.78)], [0.1, 0.075, 0.06], D, 7)
        M.ball((s * 0.4, 2.42, -0.82), 0.09, BONE, 1)
    M.loft([(0.4, 2.3, -0.84), (0.4, 2.62, -0.84)], 0.03, WOOD, 6); M.box((0.4, 2.66, -0.84), (0.12, 0.13, 0.32), IRON)   # a mallet
    M.loft([(-0.62, 2.42, -0.86), (-0.12, 2.42, -0.86)], 0.035, "g_ffe9a0", 6)                                          # and a rung
    # the great arms
    arm(M, -1, (-0.98, 3.4, 0), 0.17, D, 2.1, cuff=GOLD, hand=BONE, elbow_out=0.34, fist=0.21)
    h = arm(M, 1, (0.98, 3.4, 0), 0.17, D, 2.1, cuff=GOLD, hand=BONE, elbow_out=0.34, fist=0.21); x, y, z = h
    rungs(M, (x, y, z + 1.1), (x, y, z - 2.0), 0.44, "weapon", 0.38, 0.12)   # a ladder for a halberd
    M.slab([(-0.05, 0), (0.62, 0.42), (0.9, 0.05), (0.66, -0.5), (0.2, -0.3)], 0.1, "weapon", (x, y, z - 1.75), (0, math.pi / 2, 0), edge=0.9)
    M.horn([(x, y, z - 1.95), (x, y, z - 2.7)], 0.13, "weapon", 6)
    # head: a lantern in a hood, with a wheel of rungs behind it
    M.part("head", (0, 3.72, 0))
    M.loft([(0, 3.62, 0.06), (0, 3.85, 0.02), (0, 4.2, 0.06), (0, 4.52, 0.16), (0, 4.72, 0.34)], [(0.26, 0.26), (0.36, 0.33), (0.36, 0.35), (0.24, 0.25), (0.05, 0.06)], R, 11)
    M.loft([(0, 3.8, -0.2), (0, 3.86, -0.2), (0, 4.24, -0.2), (0, 4.32, -0.2)], [0.13, 0.2, 0.2, 0.1], "g_fff3c8", 8)
    for k in range(8): a = math.tau * k / 8; M.box((math.sin(a) * 0.22, 4.05, -0.2 + math.cos(a) * 0.22), (0.035, 0.46, 0.035), INK)
    for y in (3.82, 4.28): M.ring((0, y, -0.2), 0.22, 0.03, GOLD, 12, 4)
    for s in S2: M.slab([(-0.07, 0.03), (0.07, 0.065), (0.05, -0.05), (-0.05, -0.04)], 0.03, EYE, (s * 0.09, 4.07, -0.43), (0, 0, 0 if s > 0 else 0))
    for q, r in ((0, 0.78), (1, 1.0)): M.ring((0, 4.15, 0.34), r, 0.04, GOLD, 28, 5, rot=(math.pi / 2, 0, 0))
    for k in range(16):
        a = math.tau * k / 16; M.loft([(math.sin(a) * 0.78, 4.15 + math.cos(a) * 0.78, 0.34), (math.sin(a) * (1.0 if k % 2 else 1.22), 4.15 + math.cos(a) * (1.0 if k % 2 else 1.22), 0.34)], 0.032, "g_ffe9a0" if k % 2 == 0 else GOLD, 5)
    M.save()

ALL = [wright]
