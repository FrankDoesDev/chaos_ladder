"""You: a head with five haircuts, a body, and the hands you see in front of you.
Roles: skin, hair, hair2 (darker), iris, main, main2, accent."""
import math
from kit import Model, V, star
WHITE, INK, SHIRT, PANTS, LEATHER = "c_fbf7ee", "c_1d1826", "c_eeeef8", "c_343a68", "c_5a3526"

def h_torso():
    M = Model("h_torso")
    M.loft([(0, -0.08, 0), (0, 0.04, 0)], [(0.155, 0.125), (0.16, 0.13)], PANTS, 10); M.loft([(0, 0.02, 0), (0, 0.12, 0), (0, 0.28, -0.01), (0, 0.4, 0), (0, 0.49, 0.01)], [(0.155, 0.125), (0.15, 0.12), (0.19, 0.145), (0.2, 0.135), (0.07, 0.07)], SHIRT, 10, wob=0.015)
    M.loft([(0, 0.0, 0), (0, 0.05, 0)], [(0.17, 0.14)] * 2, LEATHER, 10); M.box((0, 0.025, -0.14), (0.06, 0.05, 0.03), "c_f0b43c")
    M.loft([(0, 0.44, 0.005), (0, 0.56, -0.005)], [0.06, 0.055], "skin", 8)
    for s in (-1, 1): M.hull([(s * 0.015, 0.36, -0.15), (s * 0.1, 0.46, -0.1), (s * 0.03, 0.5, -0.08), (s * 0.1, 0.49, 0.0)], SHIRT, tone=0.9)
    M.save()

def h_arm():
    M = Model("h_arm"); M.ball((0, 0, 0), (0.07, 0.065, 0.075), SHIRT, 1, 0.03); M.loft([(0, 0.02, 0), (0, -0.1, 0), (0, -0.22, 0.005), (0, -0.36, 0), (0, -0.46, 0)], [0.062, 0.06, 0.05, 0.057, 0.042], SHIRT, 8, wob=0.03); M.save()

def h_hand():
    M = Model("h_hand"); M.loft([(0, 0.02, 0), (0, -0.03, 0)], 0.035, "skin", 7); M.ball((0, -0.06, 0), (0.042, 0.055, 0.052), "skin", 1, 0.03); M.box((0, -0.105, -0.015), (0.065, 0.055, 0.075), "skin", bevel=0.3); M.save()

def h_leg():
    M = Model("h_leg"); M.loft([(0, 0.02, 0), (0, -0.14, 0), (0, -0.32, -0.01), (0, -0.46, 0.01), (0, -0.62, 0.01)], [0.085, 0.085, 0.062, 0.065, 0.045], PANTS, 8, wob=0.03); M.save()

def h_shoe():
    M = Model("h_shoe"); M.loft([(0, 0.04, 0.02), (0, 0.17, 0.015)], [0.058, 0.066], LEATHER, 8); M.hull([(a * 0.06, y, z) for a in (-1, 1) for y, z in ((0, 0.09), (0, -0.14), (0.09, 0.08), (0.06, -0.12))] + [(0, 0, -0.19), (0, 0.05, -0.17), (0, 0.13, -0.02)], LEATHER, tone=0.85); M.save()

def h_head():
    M = Model("h_head")
    M.loft([(0, -0.26, -0.1), (0, -0.215, -0.07), (0, -0.12, -0.025), (0, 0.0, 0), (0, 0.12, 0), (0, 0.21, 0.01), (0, 0.255, 0.02)], [(0.035, 0.035), (0.115, 0.115), (0.2, 0.185), (0.238, 0.222), (0.235, 0.225), (0.17, 0.17), (0.07, 0.07)], "skin", 14, vary=0.015, spin=0.0)
    M.hull([(-0.014, -0.09, -0.21), (0.014, -0.09, -0.21), (0, -0.045, -0.215), (0, -0.085, -0.245)], "skin", tone=0.88)
    for s in (-1, 1):
        M.ball((s * 0.238, -0.03, 0.01), (0.03, 0.055, 0.04), "skin", 1, 0.0, tone=0.92)
        at = lambda x, y, z: V((s * x, y, z)); r = (0, -s * 0.36, 0)
        M.ball(at(0.1, -0.015, -0.2), (0.062, 0.08, 0.026), WHITE, 1, 0, r, vary=0); M.ball(at(0.095, -0.02, -0.212), (0.044, 0.068, 0.024), "iris", 1, 0, r, vary=0); M.ball(at(0.092, -0.018, -0.226), (0.02, 0.036, 0.014), INK, 1, 0, r, vary=0)
        M.ball(at(0.074, 0.018, -0.24), (0.014, 0.018, 0.008), "g_ffffff", 0, 0, r, vary=0); M.slab([(-0.066, 0), (-0.03, 0.03), (0.03, 0.03), (0.075, -0.012), (0.03, 0.012), (-0.03, 0.012)] if s > 0 else [(0.066, 0), (0.03, 0.03), (-0.03, 0.03), (-0.075, -0.012), (-0.03, 0.012), (0.03, 0.012)], 0.02, INK, at(0.1, 0.05, -0.213), r)
        M.slab([(-0.05, 0), (0.05, 0.012 * s), (0.05, 0.026 * s + 0.004), (-0.05, 0.018)], 0.018, "hair2", at(0.1, 0.118, -0.212), r)
    M.slab([(-0.03, 0.006), (0, 0), (0.03, 0.006), (0.0, -0.01)], 0.012, "c_a8483f", (0, -0.155, -0.178), (0.25, 0, 0)); M.save()

def lock(M, path, w, d, tone=1.0, mat="hair"):
    n = len(path) - 1; M.loft(path, [(max(0.003, w * k), max(0.003, d * k)) for k in [(0.75, 1.0, 0.8, 0.45, 0.02) if n == 4 else (0.8, 1.0, 0.65, 0.02) if n == 3 else (0.9, 0.85, 0.02)][0]], mat, 5, tone=tone, vary=0.05)

def cap(M, big=1.0):
    vs, fs, n, rows = [], [], 14, 5
    for j in range(rows):
        f = j / rows
        for i in range(n): a = math.tau * i / n; ahead = max(0, -math.cos(a)); y0 = -0.17 + 0.32 * min(1, ahead * 1.5); y = y0 + (0.31 * big - y0) * math.sin(f * math.pi / 2); r = 0.27 * math.cos(f * math.pi / 2) ** 0.65; vs.append((math.sin(a) * r, y, 0.03 + math.cos(a) * r * 0.97))
    vs.append((0, 0.31 * big, 0.03)); fs = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(rows - 1) for i in range(n)] + [((rows - 1) * n + i, (rows - 1) * n + (i + 1) % n, len(vs) - 1) for i in range(n)] + [tuple(range(n))]
    M.add(vs, fs, "hair")

def bangs(M, n=6, long=0.2):
    for i in range(n): u = (i - (n - 1) / 2) / ((n - 1) / 2); lock(M, [(u * 0.15, 0.27, -0.12), (u * 0.21, 0.2, -0.235 + abs(u) * 0.07), (u * 0.225 + 0.02, 0.1, -0.265 + abs(u) * 0.1), (u * 0.23 + 0.045 * (1 if i % 2 else -0.4), 0.2 - long - 0.06 * abs(u) + 0.03 * (i % 2), -0.25 + abs(u) * 0.12)], 0.062, 0.03, 0.94 + 0.05 * (i % 2))
    for s in (-1, 1): lock(M, [(s * 0.22, 0.16, -0.08), (s * 0.27, 0.04, -0.1), (s * 0.27, -0.1, -0.11), (s * 0.23, -0.23, -0.13)], 0.04, 0.045)

def hair(k, hat):
    """hat: only what shows from under a helmet."""
    def make():
        M = Model("hair_%d%s" % (k, "_hat" if hat else "")); cap(M, 0.95 if hat else 1.0); bangs(M, 6, [0.2, 0.2, 0.18, 0.15, 0.2][k])
        if k == 0:
            for i in range(17 if not hat else 0):
                a = i * 2.4; f = i / 17; r = 0.08 + 0.2 * f; y = 0.3 - 0.33 * f ** 1.6; d = V((math.sin(a), 1.15 - 1.5 * f, math.cos(a) + 0.35)).normalized()
                if math.cos(a) < -0.55 and f > 0.35: continue
                b = V((math.sin(a) * r, y - 0.06, 0.03 + math.cos(a) * r)); lock(M, [b, b + d * 0.12, b + d * 0.23 + V((0, 0.0, 0.03)), b + d * 0.36 + V((0, -0.05, 0.06))], 0.085, 0.07, 0.92 + 0.08 * (i % 3) / 2)
            for i in range(5): u = (i - 2) / 2; lock(M, [(u * 0.17, -0.02, 0.24), (u * 0.22, -0.13, 0.31), (u * 0.24, -0.22, 0.31), (u * 0.27, -0.33, 0.36)], 0.07, 0.05)
        elif k == 1:
            for i in range(9): u = (i - 4) / 4; a = u * 1.75; lock(M, [(math.sin(a) * 0.24, 0.1, 0.05 + math.cos(a) * 0.22), (math.sin(a) * 0.3, -0.15, 0.07 + math.cos(a) * 0.25), (math.sin(a) * 0.31, -0.38, 0.08 + math.cos(a) * 0.25), (math.sin(a) * 0.27, -0.6, 0.08 + math.cos(a) * 0.24), (math.sin(a) * 0.3, -0.76 + 0.07 * (i % 2), 0.1 + math.cos(a) * 0.27)], 0.1, 0.055, 0.92 + 0.08 * (i % 2))
        elif k == 2:
            for s in (-1, 1):
                M.ring((s * 0.27, 0.13, 0.08), 0.055, 0.022, "accent", 9, 4, rot=(0, 0, s * 1.2))
                for j in range(3): lock(M, [(s * 0.27, 0.14, 0.08), (s * (0.38 + 0.03 * j), 0.05, 0.08 + (j - 1) * 0.07), (s * (0.43 + 0.02 * j), -0.2, 0.09 + (j - 1) * 0.09), (s * (0.4 + 0.03 * j), -0.42, 0.1 + (j - 1) * 0.08), (s * (0.46 + 0.02 * j), -0.62 + 0.05 * j, 0.12 + (j - 1) * 0.1)], 0.075, 0.07, 0.92 + 0.04 * j)
        elif k == 3:
            for i in range(9): u = (i - 4) / 4; a = u * 1.7; lock(M, [(math.sin(a) * 0.2, 0.16, 0.05 + math.cos(a) * 0.19), (math.sin(a) * 0.3, 0.02, 0.05 + math.cos(a) * 0.27), (math.sin(a) * 0.3, -0.14, 0.05 + math.cos(a) * 0.26), (math.sin(a) * 0.22, -0.25, 0.04 + math.cos(a) * 0.2)], 0.095, 0.06, 0.92 + 0.08 * (i % 2))
            if not hat: lock(M, [(0, 0.28, 0.02), (0.02, 0.38, -0.01), (0.07, 0.43, -0.03), (0.13, 0.4, -0.05)], 0.025, 0.02)
        else:
            y = 0.2 if not hat else -0.02; M.ring((0, y, 0.29), 0.06, 0.024, "accent", 9, 4, rot=(1.1, 0, 0))
            for j in range(4): u = j - 1.5; lock(M, [(0, y, 0.27), (u * 0.05, y + 0.06, 0.41), (u * 0.09, y - 0.2, 0.52), (u * 0.09, y - 0.5, 0.5), (u * 0.12, y - 0.74 - 0.05 * (j % 2), 0.56)], 0.08, 0.06, 0.92 + 0.08 * (j % 2))
        M.save()
    make.__name__ = "hair_%d%s" % (k, "_hat" if hat else ""); return make

def fist(armored):
    """A right hand around a grip that runs along Z. The arm goes down and back."""
    def make():
        name = "fist_armored" if armored else "fist_bare"; M = Model(name); h = "main2" if armored else "skin"
        M.hull([(0.044, y, z) for y in (-0.035, 0.035) for z in (-0.04, 0.055)] + [(0.0, -0.05, z) for z in (-0.03, 0.055)] + [(0.012, 0.047, z) for z in (-0.035, 0.05)] + [(0.02, -0.05, 0.075)], h)
        for i in range(4): z = -0.036 + i * 0.027; M.loft([(0.036, -0.026, z), (0.012, -0.05, z), (-0.026, -0.043, z), (-0.04, -0.008, z), (-0.026, 0.022, z)], [0.0135, 0.015, 0.0145, 0.0135, 0.009], h, 6, tone=0.96)
        M.loft([(0.034, 0.026, 0.045), (0.02, 0.046, 0.012), (-0.008, 0.043, -0.03), (-0.024, 0.03, -0.045)], [0.018, 0.0175, 0.0155, 0.01], h, 6)
        a, b, c = V((0.016, -0.02, 0.06)), V((0.03, -0.085, 0.115)), V((0.09, -0.4, 0.34)); M.loft([a, b, b.lerp(c, 0.5), c], [0.034, 0.034, 0.046, 0.055], "main" if armored else SHIRT, 8)
        if armored:
            M.loft([a.lerp(b, 0.75), b.lerp(c, 0.12)], [0.046, 0.052], "accent", 8); M.loft([b.lerp(c, 0.42), b.lerp(c, 0.5)], [0.058, 0.062], "accent", 8)
            M.hull([(0.052, y, z) for y in (-0.03, 0.03) for z in (-0.03, 0.045)] + [(0.066, 0, 0.01), (0.05, 0.0, 0.065)], "main"); [M.ball((0.036, -0.03, -0.036 + i * 0.027), 0.0125, "accent", 0, 0) for i in range(4)]; M.gem((0.062, 0, 0.012), 0.012, 0.03, "gem", 5, rot=(0, 0, math.pi / 2))
        else: M.loft([a.lerp(b, 0.7), b.lerp(c, 0.08)], [0.04, 0.042], SHIRT, 8, tone=0.9)
        M.save()
    make.__name__ = "fist_armored" if armored else "fist_bare"; return make

ALL = [h_torso, h_arm, h_hand, h_leg, h_shoe, h_head] + [hair(k, hat) for k in range(5) for hat in (False, True)] + [fist(False), fist(True)]
