"""You: a head with five haircuts, a body, and the hands you see in front of you.
Roles: skin, hair, hair2 (darker), iris, irisdark, scarf, main, main2, accent."""
import math
from kit import Model, V, star
WHITE, INK, SHIRT, PANTS, LEATHER = "c_fbf7ee", "c_1d1826", "c_3a3448", "c_3b3f5c", "c_5a3526"
COAT, GOLD, IRON, ROPE, WRAP = "c_2f4a7c", "c_f0b43c", "c_9aa4ba", "c_d2ab6a", "c_ddcfb0"

def h_torso():
    """What is under everything: hips, a dark shirt and the neck. The waist is the origin."""
    M = Model("h_torso"); M.loft([(0, -0.1, 0), (0, -0.02, 0), (0, 0.04, 0)], [(0.115, 0.1), (0.15, 0.12), (0.142, 0.115)], PANTS, 10)
    M.loft([(0, 0.0, 0), (0, 0.1, 0), (0, 0.27, -0.012), (0, 0.38, -0.005), (0, 0.45, 0.005), (0, 0.5, 0.01)], [(0.14, 0.112), (0.13, 0.105), (0.178, 0.135), (0.19, 0.125), (0.13, 0.095), (0.06, 0.06)], SHIRT, 10, wob=0.01)
    M.smooth = True; M.loft([(0, 0.44, 0.012), (0, 0.58, -0.004)], [0.056, 0.052], "skin", 9); M.smooth = False
    M.slab([(-0.055, 0.0), (0.055, 0.0), (0.0, -0.1)], 0.03, "skin", (0, 0.475, -0.075), (-0.5, 0, 0)); M.save()

def h_coat():
    """The climber's own clothes, worn while no body armor is."""
    M = Model("h_coat")
    for s in (-1, 1):  # an open coat: front panel, collar, tail
        M.hull([(s * x, y, z) for x, y, z in ((0.05, 0.02, -0.135), (0.16, 0.02, -0.09), (0.17, 0.02, 0.06), (0.065, 0.27, -0.168), (0.2, 0.27, -0.09), (0.205, 0.28, 0.06), (0.09, 0.45, -0.105), (0.2, 0.42, -0.04), (0.2, 0.42, 0.06), (0.12, 0.47, 0.03))], COAT)
        M.slab([(-0.013, -0.235), (0.013, -0.235), (0.013, 0.2), (-0.013, 0.2)], 0.022, GOLD, (s * 0.062, 0.25, -0.162), (0.08, 0, -s * 0.05))
        M.slab([(s * x, y) for x, y in ((-0.02, 0.0), (0.12, 0.0), (0.2, -0.38), (0.13, -0.47), (0.03, -0.42))], 0.026, COAT, (s * 0.03, 0.03, 0.125), (-0.2, 0, 0)); M.slab([(s * x, y) for x, y in ((0.13, -0.43), (0.2, -0.35), (0.205, -0.39), (0.135, -0.49), (0.028, -0.44), (0.028, -0.4))], 0.034, GOLD, (s * 0.03, 0.03, 0.125), (-0.2, 0, 0), edge=0.1)
        M.slab([(s * x, y) for x, y in ((-0.03, 0.0), (0.07, 0.0), (0.12, -0.3), (0.05, -0.4), (-0.02, -0.33))], 0.024, COAT, (s * 0.15, 0.03, -0.045), (0.12, -s * 1.15, 0), tone=0.93)
    M.hull([(s * 0.17, y, z) for s in (-1, 1) for y, z in ((0.02, 0.1), (0.3, 0.12))] + [(s * 0.13, 0.46, 0.09) for s in (-1, 1)] + [(0, 0.02, 0.135), (0, 0.3, 0.155), (0, 0.44, 0.125)] + [(s * 0.17, y, 0.02) for s in (-1, 1) for y in (0.02, 0.4)], COAT)
    # belt, strap and what a climber carries
    M.loft([(0, 0.0, 0), (0, 0.06, 0)], [(0.176, 0.146)] * 2, LEATHER, 12); M.box((0.0, 0.03, -0.148), (0.075, 0.07, 0.03), GOLD); M.box((0.0, 0.03, -0.162), (0.035, 0.034, 0.02), LEATHER, bevel=0)
    M.slab([(-0.022, -0.27), (0.022, -0.27), (0.022, 0.27), (-0.022, 0.27)], 0.022, LEATHER, (0.0, 0.25, -0.176), (0.06, 0, -0.62)); M.box((0.05, 0.31, -0.19), (0.05, 0.055, 0.02), GOLD, (0, 0, -0.62))
    M.box((0.185, -0.045, -0.03), (0.075, 0.12, 0.13), LEATHER, (0, 0, 0.1), taper=1.1); M.box((0.19, 0.0, -0.03), (0.085, 0.045, 0.14), "c_7a4a2c", (0, 0, 0.1)); M.ball((0.232, -0.015, -0.03), 0.014, GOLD, 0, 0)
    for k in range(3): M.ring((-0.2 - k * 0.006, -0.06, 0.035 + (k - 1) * 0.03), 0.075, 0.016, ROPE, 11, 5, rot=(0.1 * (k - 1), 0, math.pi / 2 - 0.12))
    M.slab([(-0.045, 0), (0.045, 0), (0.06, -0.26), (0.0, -0.33), (-0.05, -0.24)], 0.022, "scarf", (-0.1, 0.02, -0.15), (0.1, 0.25, 0.08))
    # one shoulder guard
    for k in range(3): M.hull([(-0.15 - k * 0.022, 0.485 - k * 0.055, z) for z in (-0.095, 0.105)] + [(-0.285 - k * 0.012, 0.425 - k * 0.062, z) for z in (-0.095, 0.1)] + [(-0.292 - k * 0.01, 0.36 - k * 0.055, 0), (-0.22 - k * 0.012, 0.51 - k * 0.06, 0)], [IRON, "c_6f7890", IRON][k])
    M.ball((-0.262, 0.45, -0.07), 0.016, GOLD, 0, 0); M.ball((-0.262, 0.45, 0.075), 0.016, GOLD, 0, 0)
    # the scarf, wound twice
    M.loft([(0, 0.435, -0.01), (0, 0.475, -0.012), (0, 0.515, -0.01), (0, 0.535, -0.006)], [(0.13, 0.125), (0.155, 0.15), (0.14, 0.135), (0.1, 0.1)], "scarf", 11, wob=0.05); M.loft([(0.015, 0.5, -0.02), (0.01, 0.54, -0.022), (0.0, 0.565, -0.012)], [(0.118, 0.122), (0.136, 0.138), (0.105, 0.105)], "scarf", 11, wob=0.05, tone=0.9)
    M.hull([(-0.1, 0.49, -0.12), (0.1, 0.49, -0.11), (0.03, 0.34, -0.19), (-0.03, 0.42, -0.2), (0.05, 0.44, -0.19)], "scarf", tone=0.95); M.save()

def h_tail():
    """The loose ends of the scarf. They hang from the neck and fly behind you."""
    M = Model("h_tail")
    for i, (x, long, tone) in enumerate(((-0.04, 0.56, 1.0), (0.05, 0.42, 0.88))):
        for j in range(4): f = j / 4; g = (j + 1) / 4; w0, w1 = 0.038 + 0.028 * f, 0.038 + 0.028 * g; z0, z1 = 0.02 * math.sin(f * 5 + i), 0.02 * math.sin(g * 5 + i); M.add([(x - w0, -long * f, z0), (x + w0, -long * f, z0 + 0.012), (x + w1, -long * g - (0.05 if j == 3 else 0), z1 + 0.012), (x - w1, -long * g, z1), (x - w0, -long * f, z0 + 0.016), (x + w0, -long * f, z0 + 0.028), (x + w1, -long * g - (0.05 if j == 3 else 0), z1 + 0.028), (x - w1, -long * g, z1 + 0.016)], [(0, 1, 2, 3), (4, 5, 6, 7), (0, 1, 5, 4), (2, 3, 7, 6), (1, 2, 6, 5), (0, 3, 7, 4)], "scarf", tone=tone * (1 - 0.06 * (j % 2)))
    M.save()

def h_arm():
    """Shoulder to elbow, 0.25 long. The sleeve is rolled up."""
    M = Model("h_arm"); M.ball((0, -0.005, 0), (0.07, 0.066, 0.074), COAT, 1, 0.02); M.loft([(0, 0.0, 0), (0, -0.08, 0), (0, -0.17, 0), (0, -0.21, 0)], [0.064, 0.063, 0.053, 0.055], COAT, 9, wob=0.02); M.loft([(0, -0.185, 0), (0, -0.2, 0), (0, -0.235, 0)], [0.058, 0.068, 0.064], "c_e9dcc0", 9); M.smooth = True; M.ball((0, -0.25, 0), 0.043, "skin", 1, 0); M.save()

def h_fore():
    """Elbow to wrist, 0.23 long, wound in cloth."""
    M = Model("h_fore"); M.smooth = True; M.loft([(0, 0.01, 0), (0, -0.06, 0.004), (0, -0.14, 0.002), (0, -0.23, 0)], [0.042, 0.049, 0.042, 0.031], "skin", 10); M.smooth = False
    for k in range(4): y = -0.1 - k * 0.032; M.loft([(0, y + 0.014, 0.002), (0, y - 0.019, 0.002)], [0.0505 - k * 0.0035, 0.049 - k * 0.0035], WRAP, 9, tone=1.0 - 0.07 * (k % 2), spin=k * 0.3)
    M.loft([(0, -0.05, 0.004), (0, -0.085, 0.003)], [0.056, 0.055], LEATHER, 9); M.box((0, -0.068, -0.055), (0.03, 0.026, 0.014), GOLD); M.save()

def h_hand():
    """A closed hand. The wrist is the origin, whatever it holds goes through (0, -0.08, 0) along Z."""
    M = Model("h_hand"); M.smooth = True; M.loft([(0, 0.015, 0), (0, -0.025, 0)], [0.031, 0.034], "skin", 8); M.smooth = False
    M.loft([(0, -0.012, 0), (0, -0.035, 0)], [0.037, 0.043], LEATHER, 8); M.box((0.012, -0.068, 0), (0.05, 0.075, 0.088), LEATHER, bevel=0.3)
    for i in range(4): z = -0.034 + i * 0.0225; M.loft([(0.026, -0.1, z), (0.0, -0.119, z), (-0.026, -0.106, z), (-0.032, -0.08, z), (-0.018, -0.066, z)], [0.0125, 0.013, 0.0125, 0.012, 0.009], "skin", 6, tone=1 - 0.04 * (i % 2))
    M.loft([(0.008, -0.045, -0.04), (-0.014, -0.066, -0.054), (-0.034, -0.086, -0.045)], [0.016, 0.015, 0.011], "skin", 6); M.save()

def h_leg():
    """Hip to knee, 0.4 long."""
    M = Model("h_leg"); M.loft([(0, 0.03, 0), (0, -0.08, 0), (0, -0.22, -0.004), (0, -0.35, 0), (0, -0.41, 0)], [(0.082, 0.09), (0.092, 0.098), (0.078, 0.084), (0.06, 0.066), (0.055, 0.06)], PANTS, 9, wob=0.025)
    M.ball((0, -0.4, 0), 0.057, PANTS, 1, 0.02); M.hull([(a * 0.046, y, -0.05) for a in (-1, 1) for y in (-0.35, -0.44)] + [(0, -0.33, -0.062), (0, -0.4, -0.094), (0, -0.47, -0.062)], LEATHER); M.loft([(0, -0.345, 0), (0, -0.365, 0)], [0.067, 0.066], "c_7a4a2c", 9); M.save()

def h_shin():
    """Knee to ankle, 0.44 down to the sole."""
    M = Model("h_shin"); M.loft([(0, 0.0, 0), (0, -0.1, 0.012), (0, -0.24, 0.008), (0, -0.36, 0.004)], [0.053, 0.061, 0.048, 0.04], PANTS, 9, wob=0.02); M.save()

def h_shoe():
    """A boot, sole at the origin."""
    M = Model("h_shoe"); M.loft([(0, 0.05, 0.015), (0, 0.12, 0.012), (0, 0.2, 0.012), (0, 0.27, 0.012)], [(0.052, 0.062), (0.05, 0.056), (0.062, 0.066), (0.07, 0.074)], LEATHER, 9); M.loft([(0, 0.245, 0.012), (0, 0.255, 0.012), (0, 0.3, 0.012)], [0.074, 0.086, 0.08], "c_e9dcc0", 9, wob=0.03)
    M.hull([(a * w, y, z) for a in (-1, 1) for w, y, z in ((0.05, 0.02, 0.085), (0.056, 0.02, -0.12), (0.045, 0.1, 0.075), (0.05, 0.062, -0.11), (0.048, 0.13, -0.02))] + [(0, 0.02, -0.19), (0, 0.056, -0.175)], LEATHER, tone=0.92)
    M.hull([(a * w, y, z) for a in (-1, 1) for w, z in ((0.054, 0.092), (0.061, -0.125)) for y in (0, 0.024)] + [(0, y, -0.2) for y in (0, 0.024)], INK)
    for y, z in ((0.12, 0.0), (0.185, 0.01)): M.loft([(0, y - 0.012, z), (0, y + 0.012, z)], [(0.06, 0.07)] * 2, "c_7a4a2c", 9); M.box((0.05, y, z - 0.045), (0.02, 0.028, 0.026), GOLD, (0, -0.8, 0))
    M.save()

def pane(w, h, n=14, square=2.6):
    """A rounded shape for eyes."""
    out = []
    for i in range(n): a = math.tau * i / n; s, c = math.sin(a), math.cos(a); out.append((w * math.copysign(abs(s) ** (2 / square), s), h * math.copysign(abs(c) ** (2 / square), c)))
    return out

def h_head():
    M = Model("h_head"); M.smooth = True
    M.loft([(0, -0.262, -0.125), (0, -0.243, -0.11), (0, -0.19, -0.07), (0, -0.115, -0.03), (0, -0.03, -0.008), (0, 0.07, 0), (0, 0.17, 0.008), (0, 0.24, 0.018), (0, 0.262, 0.02)], [(0.02, 0.018), (0.056, 0.052), (0.122, 0.118), (0.185, 0.178), (0.214, 0.205), (0.226, 0.218), (0.198, 0.196), (0.11, 0.11), (0.03, 0.03)], "skin", 20, vary=0.0)
    M.hull([(-0.011, -0.098, -0.2), (0.011, -0.098, -0.2), (0, -0.05, -0.208), (0, -0.092, -0.226)], "skin", tone=0.9, vary=0)
    for s in (-1, 1):
        M.smooth = True; M.hull([(s * 0.2, 0.02, 0.0), (s * 0.2, -0.075, -0.01), (s * 0.245, 0.03, 0.03), (s * 0.25, -0.02, 0.025), (s * 0.215, -0.08, 0.01), (s * 0.21, 0.0, 0.05)], "skin", tone=0.92, vary=0); M.smooth = False
        r = (-0.03, -s * 0.5, 0); c = V((s * 0.1, -0.03, -0.185)); out = V((s * 0.479, 0.02, -0.877)); side = V((s * 0.877, 0, 0.479))
        put = lambda dx, dy, k: c + side * dx + V((0, dy, 0)) + out * k
        flat = lambda pts, mat, at, thick=0.008, **kw: M.slab([(s * x, y) for x, y in pts], thick, mat, at, r, edge=0.2, rim=0.6, vary=0, **kw)
        flat(pane(0.052, 0.06), WHITE, put(0.0, 0.0, 0.002)); flat(pane(0.036, 0.054), "hair2" if False else INK, put(-0.004, 0.002, 0.007)); flat(pane(0.031, 0.048), "iris", put(-0.004, -0.001, 0.011)); flat([(x, y) for x, y in pane(0.031, 0.03) ], "irisdark", put(-0.004, 0.016, 0.0145)); flat(pane(0.013, 0.021), INK, put(-0.004, 0.0, 0.018))
        flat(pane(0.0115, 0.015, 8), "g_ffffff", put(-0.017, 0.022, 0.021)); flat(pane(0.006, 0.007, 6), "g_ffffff", put(0.011, -0.024, 0.019))
        flat([(-0.056, 0.036), (-0.045, 0.058), (-0.01, 0.075), (0.03, 0.068), (0.062, 0.046), (0.083, 0.05), (0.066, 0.022), (0.054, 0.028), (0.026, 0.05), (-0.01, 0.056), (-0.042, 0.042)], INK, put(0.0, 0.0, 0.012), 0.014)
        flat([(-0.03, -0.062), (0.03, -0.06), (0.05, -0.044), (0.03, -0.053), (-0.028, -0.055)], "c_8a4a48", put(0.0, 0.0, 0.006))
        M.slab([(s * x, y) for x, y in ((-0.05, -0.004), (-0.046, 0.012), (0.0, 0.022), (0.05, 0.012), (0.066, -0.004), (0.045, -0.001), (0.0, 0.008))], 0.016, "hair2", put(-0.002, 0.108, 0.006), (-0.12, -s * 0.5, -s * 0.12), vary=0)
    M.slab([(-0.03, 0.004), (-0.01, -0.001), (0.012, 0.0), (0.034, 0.009), (0.012, -0.007), (-0.01, -0.008)], 0.01, "c_9a3f3a", (0, -0.165, -0.187), (0.42, 0, 0), vary=0); M.save()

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
            if not hat:
                for row, (n, y, z, r, up, back, long, w) in enumerate(((5, 0.24, -0.1, 0.15, 1.0, 0.1, 0.27, 0.085), (6, 0.25, 0.03, 0.2, 0.95, 0.5, 0.33, 0.1), (6, 0.14, 0.13, 0.23, 0.5, 0.95, 0.33, 0.1), (5, 0.0, 0.17, 0.2, 0.0, 1.0, 0.27, 0.09))):
                    for i in range(n): u = (i - (n - 1) / 2) / ((n - 1) / 2); d = V((u * 0.8, up - 0.35 * abs(u), back)).normalized(); b = V((u * r, y - 0.12 * u * u, z - 0.05 * u * u)); m = 1 + 0.18 * ((i + row) % 2); lock(M, [b - d * 0.05, b + d * long * 0.35 * m, b + d * long * 0.72 * m + V((0, 0.01, 0.02)), b + d * long * m * 1.08 + V((u * 0.03, -0.01, 0.05))], w, w * 0.72, 0.9 + 0.1 * ((i + row) % 2))
            for i in range(5): u = (i - 2) / 2; lock(M, [(u * 0.17, -0.02, 0.2), (u * 0.21, -0.12, 0.25), (u * 0.22, -0.2, 0.25), (u * 0.24, -0.3, 0.28)], 0.065, 0.045)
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
    """A right hand closed around a grip that runs along Z. +X is its back, -Y the knuckles, -Z the thumb. The wrist leaves toward +Y, see WRIST in limb.gd."""
    def make():
        name = "fist_armored" if armored else "fist_bare"; M = Model(name); h = "main2" if armored else LEATHER; tip = h if armored else "skin"
        M.hull([(0.044, y, z) for y in (-0.036, 0.03) for z in (-0.041, 0.047)] + [(0.026, -0.05, z) for z in (-0.036, 0.042)] + [(x, 0.066, z) for x in (0.006, 0.036) for z in (-0.026, 0.032)] + [(-0.008, 0.044, z) for z in (-0.03, 0.045)] + [(0.018, 0.022, z) for z in (-0.036, 0.047)], h)
        for i in range(4): z = -0.034 + i * 0.0255; s = (1.0, 1.06, 1.0, 0.86)[i]; M.loft([(0.036, -0.034 * s, z), (0.012, -0.05 * s, z), (-0.026, -0.042 * s, z), (-0.039, -0.006, z), (-0.025, 0.02, z)], [0.0135 * s, 0.0145 * s, 0.014 * s, 0.013 * s, 0.009], tip, 6, tone=0.96 + 0.04 * (i % 2))
        M.loft([(0.02, 0.05, 0.0), (0.004, 0.046, -0.034), (-0.022, 0.03, -0.05), (-0.04, 0.004, -0.05), (-0.044, -0.014, -0.044)], [0.021, 0.0195, 0.0165, 0.014, 0.009], tip, 7)
        M.loft([(0.02, 0.05, 0.003), (0.02, 0.1, 0.004)], [(0.03, 0.033), (0.029, 0.032)], "main" if armored else "skin", 9)
        if armored:
            M.loft([(0.02, 0.068, 0.004), (0.02, 0.09, 0.004)], [(0.041, 0.044)] * 2, "accent", 9)
            M.hull([(0.052, y, z) for y in (-0.028, 0.028) for z in (-0.034, 0.04)] + [(0.066, 0, 0.003), (0.05, 0.05, 0.003)], "main"); [M.ball((0.036, -0.04, -0.034 + i * 0.0255), 0.0125, "accent", 0, 0) for i in range(4)]; M.gem((0.063, 0, 0.003), 0.012, 0.03, "gem", 5, rot=(0, 0, math.pi / 2))
        else: M.loft([(0.02, 0.066, 0.004), (0.02, 0.084, 0.004)], [(0.036, 0.039), (0.037, 0.04)], LEATHER, 9)
        M.save()
    make.__name__ = "fist_armored" if armored else "fist_bare"; return make

def palm(armored):
    """An open right hand that carries something: the palm up (+Y), the fingers ahead (-Z), the thumb outward."""
    def make():
        name = "palm_armored" if armored else "palm_bare"; M = Model(name); h = "main2" if armored else LEATHER; tip = h if armored else "skin"
        M.hull([(x, y, z) for x, z in ((-0.042, -0.04), (0.042, -0.044), (0.044, 0.02), (-0.038, 0.03)) for y in (-0.024, -0.004)] + [(x, y, 0.062) for x in (-0.026, 0.026) for y in (-0.024, 0.008)], h)
        for i in range(4): x = -0.034 + i * 0.0235; s = (0.84, 1.0, 1.06, 0.96)[i]; M.loft([(x, -0.013, -0.036), (x * 1.12, -0.008, -0.036 - 0.04 * s), (x * 1.16, 0.01, -0.036 - 0.068 * s), (x * 1.1, 0.032, -0.036 - 0.082 * s)], [0.0135, 0.0125, 0.0115, 0.0085], tip, 6, tone=0.96 + 0.04 * (i % 2))
        M.loft([(0.03, -0.01, 0.03), (0.058, -0.004, 0.004), (0.074, 0.01, -0.024), (0.076, 0.028, -0.042)], [0.021, 0.0175, 0.014, 0.009], tip, 7)
        M.loft([(0, -0.006, 0.05), (0, -0.004, 0.095)], [(0.032, 0.028), (0.031, 0.028)], "main" if armored else "skin", 9); M.loft([(0, -0.006, 0.06), (0, -0.005, 0.082)], [(0.042, 0.038)] * 2, "accent" if armored else LEATHER, 9)
        M.save()
    make.__name__ = "palm_armored" if armored else "palm_bare"; return make

def forearm(armored):
    """From the wrist at the origin to the elbow at z = 0.33."""
    def make():
        name = "fore_armored" if armored else "fore_bare"; M = Model(name); skin = "main" if armored else "skin"; M.smooth = not armored
        M.ball((0, 0, 0), 0.031, "main2" if armored else "skin", 1, 0); M.loft([(0, 0, 0), (0, 0, 0.07), (0, 0.004, 0.18), (0, 0.004, 0.27), (0, 0, 0.33)], [(0.03, 0.033), (0.035, 0.037), (0.05, 0.052), (0.054, 0.055), (0.05, 0.05)], skin, 10); M.smooth = False
        if armored:
            for z, r in ((0.035, 0.042), (0.15, 0.056), (0.27, 0.066)): M.loft([(0, 0.003, z), (0, 0.003, z + 0.026)], [r, r * 1.08], "accent", 9)
            M.hull([(0.045 + a, y, z) for a, z in ((0.0, 0.06), (0.014, 0.25)) for y in (-0.026, 0.026)] + [(0.074, 0, 0.2), (0.058, 0, 0.09)], "main2")
        else:
            for k in range(5): z = 0.03 + k * 0.03; M.loft([(0, 0.002, z), (0, 0.002, z + 0.033)], [0.0365 + 0.0038 * k, 0.0378 + 0.0038 * k], WRAP, 9, tone=1.0 - 0.07 * (k % 2), spin=k * 0.3)
            M.loft([(0, 0.004, 0.185), (0, 0.004, 0.215)], [0.0585, 0.0595], LEATHER, 9); M.box((0.058, 0.004, 0.2), (0.014, 0.03, 0.026), GOLD); M.loft([(0, 0.002, 0.262), (0, 0.002, 0.278), (0, 0, 0.315)], [0.06, 0.071, 0.07], "c_e9dcc0", 10)
        M.ball((0, 0, 0.33), 0.06, "main2" if armored else COAT, 1, 0.02); M.save()
    make.__name__ = "fore_armored" if armored else "fore_bare"; return make

def sleeve(armored):
    """From the elbow at the origin to the shoulder at z = 0.35."""
    def make(): name = "sleeve_armored" if armored else "sleeve_bare"; M = Model(name); M.loft([(0, 0, -0.01), (0, 0, 0.12), (0, 0, 0.35)], [0.06, 0.068, 0.08], "main2" if armored else COAT, 9, wob=0.02); M.save()
    make.__name__ = "sleeve_armored" if armored else "sleeve_bare"; return make

ALL = [h_torso, h_coat, h_tail, h_arm, h_fore, h_hand, h_leg, h_shin, h_shoe, h_head] + [hair(k, hat) for k in range(5) for hat in (False, True)] + [f(a) for f in (fist, palm, forearm, sleeve) for a in (False, True)]
