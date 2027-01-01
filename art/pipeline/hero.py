"""You: four faces, twenty-five haircuts, beards, face marks and extras, a body, and the hands you see in front of you.
Roles: skin, hair, hair2 (darker), iris, irisdark, scarf, main, main2, accent."""
import math
from kit import Model, V, star, turn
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
    """The soft face. The other three are in head() below."""
    M = Model("h_head"); M.smooth = True
    M.loft([(0, -0.262, -0.125), (0, -0.243, -0.11), (0, -0.19, -0.07), (0, -0.115, -0.03), (0, -0.03, -0.008), (0, 0.07, 0), (0, 0.17, 0.008), (0, 0.24, 0.018), (0, 0.262, 0.02)], [(0.02, 0.018), (0.056, 0.052), (0.122, 0.118), (0.185, 0.178), (0.214, 0.205), (0.226, 0.218), (0.198, 0.196), (0.11, 0.11), (0.03, 0.03)], "skin", 20, vary=0.0)
    M.smooth = False; M.slab([(-0.007, -0.004), (0.009, -0.006), (0.004, 0.012)], 0.008, "blush", (0.002, -0.098, -0.211), (0.2, 0, 0), vary=0)
    for s in (-1, 1):
        M.smooth = True; M.hull([(s * 0.2, 0.02, 0.0), (s * 0.2, -0.075, -0.01), (s * 0.245, 0.03, 0.03), (s * 0.25, -0.02, 0.025), (s * 0.215, -0.08, 0.01), (s * 0.21, 0.0, 0.05)], "skin", tone=0.92, vary=0); M.smooth = False
        r = (-0.03, -s * 0.5, 0); c = V((s * 0.1, -0.03, -0.185)); out = V((s * 0.479, 0.02, -0.877)); side = V((s * 0.877, 0, 0.479))
        put = lambda dx, dy, k: c + side * dx + V((0, dy, 0)) + out * k
        flat = lambda pts, mat, at, thick=0.008, **kw: M.slab([(s * x, y) for x, y in pts], thick, mat, at, r, edge=0.2, rim=0.6, vary=0, **kw)
        flat(pane(0.05, 0.05), WHITE, put(0.0, -0.004, 0.002)); flat(pane(0.038, 0.05), INK, put(-0.003, 0.0, 0.007)); flat(pane(0.034, 0.045), "iris", put(-0.003, -0.002, 0.011)); flat(pane(0.034, 0.026), "irisdark", put(-0.003, 0.017, 0.0145)); flat(pane(0.014, 0.019), INK, put(-0.003, -0.001, 0.018))
        flat(pane(0.0115, 0.015, 8), "g_ffffff", put(-0.016, 0.017, 0.021)); flat(pane(0.006, 0.007, 6), "g_ffffff", put(0.012, -0.024, 0.019))
        flat([(-0.056, 0.018), (-0.045, 0.043), (-0.01, 0.058), (0.03, 0.054), (0.058, 0.034), (0.074, 0.036), (0.064, 0.008), (0.052, 0.006), (0.03, 0.027), (-0.01, 0.034), (-0.042, 0.024)], INK, put(0.0, 0.0, 0.016), 0.014)
        flat([(-0.018, -0.057), (0.026, -0.056), (0.042, -0.044), (0.026, -0.052), (-0.016, -0.053)], "blush", put(0.0, 0.0, 0.006))
        M.slab([(s * x, y) for x, y in ((-0.05, -0.004), (-0.046, 0.012), (0.0, 0.022), (0.05, 0.012), (0.066, -0.004), (0.045, -0.001), (0.0, 0.008))], 0.016, "hair2", put(-0.002, 0.082, 0.008), (-0.12, -s * 0.5, -s * 0.1), vary=0)
    M.slab([(-0.03, 0.004), (-0.01, -0.001), (0.012, 0.0), (0.034, 0.009), (0.012, -0.007), (-0.01, -0.008)], 0.01, "c_9a3f3a", (0, -0.165, -0.187), (0.42, 0, 0), vary=0); M.save()

# (y, z, half the width, half the depth) from the chin up. All faces are the same from the cheeks up, so that hair, marks and extras fit them all.
UP = [(-0.03, -0.008, 0.214, 0.205), (0.07, 0.0, 0.226, 0.218), (0.17, 0.008, 0.198, 0.196), (0.24, 0.018, 0.11, 0.11), (0.262, 0.02, 0.03, 0.03)]
JAW = {
    "soft": [(-0.262, -0.125, 0.02, 0.018), (-0.243, -0.11, 0.056, 0.052), (-0.19, -0.07, 0.122, 0.118), (-0.115, -0.03, 0.185, 0.178)] + UP,
    "even": [(-0.264, -0.118, 0.032, 0.022), (-0.244, -0.108, 0.074, 0.057), (-0.19, -0.07, 0.134, 0.121), (-0.115, -0.03, 0.186, 0.178)] + UP,
    "sharp": [(-0.276, -0.12, 0.042, 0.026), (-0.252, -0.107, 0.088, 0.062), (-0.19, -0.067, 0.15, 0.126), (-0.115, -0.029, 0.19, 0.179)] + UP,
    "square": [(-0.28, -0.113, 0.066, 0.034), (-0.254, -0.098, 0.118, 0.072), (-0.19, -0.06, 0.172, 0.134), (-0.115, -0.028, 0.197, 0.18)] + UP}
FACES = ["even", "sharp", "square", "soft"]   # the order of FACES in doll.gd

def clip(pts, top, low): return [(x, max(low, min(top, y))) for x, y in pts]

def head(face):
    """Plainer faces: lower lids, straight thick brows, a nose and a real jaw. No lashes and no blush."""
    wide, low, lid, slope, brow_y, brow, nose = {"even": (1.0, -0.046, 0.036, 0.04, 0.074, 0.0135, 0.008), "sharp": (1.0, -0.038, 0.024, 0.16, 0.06, 0.017, 0.016), "square": (0.94, -0.034, 0.019, 0.1, 0.056, 0.022, 0.024)}[face]
    def make():
        M = Model("h_head_" + face); M.smooth = True; M.loft([(0, y, z) for y, z, a, b in JAW[face]], [(a, b) for y, z, a, b in JAW[face]], "skin", 20, vary=0.0); M.smooth = False
        if face == "even": M.slab([(-0.007, -0.004), (0.009, -0.006), (0.004, 0.012)], 0.008, "blush", (0.002, -0.098, -0.211), (0.2, 0, 0), vary=0)
        else: w = 0.013 if face == "sharp" else 0.02; M.hull([(0, -0.02, -0.208), (-w * 0.5, -0.03, -0.2), (w * 0.5, -0.03, -0.2), (-w, -0.108, -0.19), (w, -0.108, -0.19), (0, -0.095, -0.212 - nose), (0, -0.112, -0.2)], "skin", tone=0.95, vary=0.02)
        for s in (-1, 1):
            M.smooth = True; M.hull([(s * 0.2, 0.02, 0.0), (s * 0.2, -0.075, -0.01), (s * 0.245, 0.03, 0.03), (s * 0.25, -0.02, 0.025), (s * 0.215, -0.08, 0.01), (s * 0.21, 0.0, 0.05)], "skin", tone=0.92, vary=0); M.smooth = False
            r = (-0.03, -s * 0.5, 0); c = V((s * 0.1, -0.03, -0.185)); out = V((s * 0.479, 0.02, -0.877)); side = V((s * 0.877, 0, 0.479))
            put = lambda dx, dy, k: c + side * dx + V((0, dy, 0)) + out * k
            flat = lambda pts, mat, at, thick=0.008, **kw: M.slab([(s * x * wide, y + slope * x) for x, y in pts], thick, mat, at, r, edge=0.2, rim=0.6, vary=0, **kw)
            flat(clip(pane(0.05, 0.05), lid, low), WHITE, put(0, 0, 0.002)); flat(clip(pane(0.034, 0.048), lid, low), INK, put(-0.003, 0, 0.007)); flat(clip(pane(0.030, 0.043), lid, low + 0.004), "iris", put(-0.003, 0, 0.011))
            flat(clip(pane(0.030, 0.043), lid, 0.004), "irisdark", put(-0.003, 0, 0.0145)); flat(clip(pane(0.0125, 0.017), lid, -0.02), INK, put(-0.003, -0.002, 0.018)); flat(pane(0.009, 0.01, 8), "g_ffffff", put(-0.014, lid - 0.016, 0.021))
            flat([(-0.058, lid - 0.014), (-0.032, lid + 0.007), (0.018, lid + 0.011), (0.062, lid + 0.001), (0.056, lid - 0.013), (0.018, lid - 0.003), (-0.032, lid - 0.005)], INK, put(0, 0, 0.016), 0.014)
            flat([(-0.01, low - 0.001), (0.03, low + 0.001), (0.047, low + 0.011), (0.034, low - 0.005), (-0.008, low - 0.007)], INK if face != "even" else "blush", put(0, 0, 0.007))
            flat([(-0.054, brow_y - brow * 0.9), (-0.05, brow_y + brow), (0.012, brow_y + brow * 1.0 + 0.008), (0.07, brow_y), (0.012, brow_y - brow * 0.8 + 0.006)], "hair2", put(-0.002, 0, 0.007), 0.018)
        m = {"even": 0.9, "sharp": 1.05, "square": 1.25}[face]; M.slab([(-0.034 * m, 0.002), (0.0, 0.0035), (0.034 * m, 0.003 if face != "sharp" else 0.008), (0.012 * m, -0.006), (-0.012 * m, -0.006)], 0.01, "c_7c3c36", (0, -0.166, -0.192 if face != "square" else -0.195), (0.42, 0, 0), vary=0); M.save()
    make.__name__ = "h_head_" + face; return make

def round_head(y, rows):
    """Half the width and depth of a head at a height, and where its middle is."""
    for (y0, z0, a0, b0), (y1, z1, a1, b1) in zip(rows, rows[1:]):
        if y <= y1 or y1 == rows[-1][0]: break
    t = max(0.0, min(1.0, (y - y0) / (y1 - y0))); return a0 + (a1 - a0) * t, b0 + (b1 - b0) * t, z0 + (z1 - z0) * t

def along(line, deg):
    for (d0, y0), (d1, y1) in zip(line, line[1:]):
        if deg <= d1: break
    return y0 + (y1 - y0) * max(0.0, min(1.0, (deg - d0) / (d1 - d0)))

HAIRLINE = [(0, 0.165), (32, 0.155), (50, 0.1), (68, 0.07), (76, -0.045), (86, -0.05), (92, 0.045), (110, 0.05), (124, -0.05), (150, -0.13), (180, -0.15)]   # degrees from the nose: brow, temple, sideburn, over the ear, nape
def shell(M, out, mat, line=HAIRLINE, n=40, rows=12):
    """Hair that lies close to the skull and leaves face and ears free."""
    vs, fs = [], []
    for j in range(rows + 1):
        for i in range(n):
            a = math.tau * i / n; d = abs(math.degrees(a)); d = min(d, 360 - d); y0 = along(line, d)
            o = -0.02 if j == 0 else out; f = max(0, j - 1) / rows; y = y0 + (0.258 - y0) * math.sin(f * math.pi / 2); w, b, z = round_head(y, JAW["even"]); up = out * max(0.0, (y - 0.1) / 0.16) * (j > 0)
            vs.append((math.sin(a) * (w + o), y + up, z - math.cos(a) * (b + o)))
    vs.append((0, 0.264 + out, 0.02)); fs = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(rows) for i in range(n)] + [(rows * n + i, rows * n + (i + 1) % n, len(vs) - 1) for i in range(n)]
    M.add(vs, fs, mat, vary=0.03)

def lock(M, path, w, d, tone=1.0, mat="hair"):
    """One strand. The last part of it is "tips", which can have a color of its own."""
    n = len(path) - 1; before = len(M.at["bm"].faces)
    M.loft(path, [(max(0.003, w * k), max(0.003, d * k)) for k in [(0.75, 1.0, 0.8, 0.45, 0.02) if n == 4 else (0.8, 1.0, 0.65, 0.02) if n == 3 else (0.9, 0.85, 0.02)][0]], mat, 5, tone=tone, vary=0.05)
    if mat != "hair" or n < 3: return
    if "tips" not in M.at["mats"]: M.at["mats"].append("tips")
    bm = M.at["bm"]; bm.faces.ensure_lookup_table(); tips = M.at["mats"].index("tips")
    for f in bm.faces[before + (n - 1) * 10: before + n * 10]: f.material_index = tips

def cap(M, big=1.0):
    vs, fs, n, rows = [], [], 14, 5
    for j in range(rows):
        f = j / rows
        for i in range(n): a = math.tau * i / n; ahead = max(0, -math.cos(a)); y0 = -0.17 + 0.32 * min(1, ahead * 1.5); y = y0 + (0.31 * big - y0) * math.sin(f * math.pi / 2); r = 0.27 * math.cos(f * math.pi / 2) ** 0.65; vs.append((math.sin(a) * r, y, 0.03 + math.cos(a) * r * 0.97))
    vs.append((0, 0.31 * big, 0.03)); fs = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(rows - 1) for i in range(n)] + [((rows - 1) * n + i, (rows - 1) * n + (i + 1) % n, len(vs) - 1) for i in range(n)] + [tuple(range(n))]
    M.add(vs, fs, "hair")

def bangs(M, n=6, long=0.2, sides=True):
    for i in range(n): u = (i - (n - 1) / 2) / ((n - 1) / 2); lock(M, [(u * 0.15, 0.27, -0.12), (u * 0.21, 0.2, -0.235 + abs(u) * 0.07), (u * 0.225 + 0.02, 0.1, -0.265 + abs(u) * 0.1), (u * 0.23 + 0.045 * (1 if i % 2 else -0.4), 0.2 - long - 0.06 * abs(u) + 0.03 * (i % 2), -0.25 + abs(u) * 0.12)], 0.062, 0.03, 0.94 + 0.05 * (i % 2))
    for s in (-1, 1) if sides else (): lock(M, [(s * 0.22, 0.16, -0.08), (s * 0.27, 0.04, -0.1), (s * 0.27, -0.1, -0.11), (s * 0.23, -0.23, -0.13)], 0.04, 0.045)

def hair(k, hat):
    """hat: only what shows from under a helmet."""
    def make():
        M = Model("hair_%d%s" % (k, "_hat" if hat else "")); cap(M, 0.95 if hat else 1.0); bangs(M, 6, [0.2, 0.2, 0.18, 0.15, 0.2, 0.15, 0.19, 0.16, 0.1, 0.24, 0.07, 0.1, 0.17, 0.02][k], k not in (0, 3, 10, 13))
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
        elif k == 5:  # bob: a smooth bell that ends at the jaw
            for i in range(11): u = (i - 5) / 5; a = u * 2.0; lock(M, [(math.sin(a) * 0.2, 0.2, 0.05 + math.cos(a) * 0.18), (math.sin(a) * 0.3, 0.03, 0.04 + math.cos(a) * 0.28), (math.sin(a) * 0.33, -0.15, 0.03 + math.cos(a) * 0.3), (math.sin(a) * 0.27, -0.29, 0.0 + math.cos(a) * 0.25)], 0.1, 0.06, 0.93 + 0.07 * (i % 2))
        elif k == 6:  # one long braid
            for i in range(7): u = (i - 3) / 3; a = u * 1.6; lock(M, [(math.sin(a) * 0.22, 0.14, 0.05 + math.cos(a) * 0.2), (math.sin(a) * 0.28, 0.0, 0.05 + math.cos(a) * 0.25), (math.sin(a) * 0.2, -0.13, 0.08 + math.cos(a) * 0.2), (math.sin(a) * 0.06, -0.24, 0.22)], 0.09, 0.055, 0.92 + 0.08 * (i % 2))
            for i in range(7):
                y = -0.2 - i * 0.085; r = 0.075 - 0.005 * i
                for s in (-1, 1): M.ball((s * r * 0.5, y, 0.27 + 0.012 * i), (r * 0.85, 0.062, r * 0.8), "hair" if i < 5 else "tips", 0, 0.04, rot=(0, 0, s * 0.6), tone=0.94 + 0.06 * (i % 2))
            M.loft([(0, -0.775, 0.35), (0, -0.805, 0.355)], [0.046, 0.046], "accent", 8); lock(M, [(0, -0.79, 0.35), (0.01, -0.85, 0.36), (0, -0.9, 0.37), (-0.01, -0.97, 0.38)], 0.05, 0.05)
        elif k == 7:  # two buns
            for i in range(7): u = (i - 3) / 3; a = u * 1.7; lock(M, [(math.sin(a) * 0.2, 0.16, 0.05 + math.cos(a) * 0.19), (math.sin(a) * 0.29, 0.02, 0.05 + math.cos(a) * 0.26), (math.sin(a) * 0.28, -0.1, 0.05 + math.cos(a) * 0.25), (math.sin(a) * 0.2, -0.19, 0.04 + math.cos(a) * 0.19)], 0.1, 0.06, 0.92 + 0.08 * (i % 2))
            if not hat:
                for s in (-1, 1):
                    M.ball((s * 0.21, 0.32, 0.07), 0.115, "hair", 1, 0.04); M.ring((s * 0.175, 0.26, 0.06), 0.085, 0.022, "accent", 10, 4, rot=(0, 0, -s * 0.7))
                    for j in range(3): a = j * 2.1; M.loft([(s * 0.21 + math.cos(a + t) * 0.108, 0.3 + 0.05 * t, 0.07 + math.sin(a + t) * 0.108) for t in (0, 0.6, 1.2, 1.8)], [0.02, 0.032, 0.032, 0.012], "tips", 5)
            for s in (-1, 1): lock(M, [(s * 0.25, 0.05, 0.02), (s * 0.3, -0.12, 0.0), (s * 0.29, -0.3, -0.02), (s * 0.33, -0.44, -0.03)], 0.04, 0.035)
        elif k == 8:  # swept to one side, short on the other
            for i in range(6): u = i / 5; lock(M, [(-0.17 + 0.05 * u, 0.27, -0.14 + 0.28 * u), (0.03, 0.36 - 0.02 * u, -0.2 + 0.3 * u), (0.22, 0.25 - 0.03 * u, -0.2 + 0.3 * u), (0.31, 0.02 - 0.05 * u, -0.17 + 0.3 * u), (0.3 + 0.03 * (i % 2), -0.2 + 0.04 * (i % 2), -0.14 + 0.26 * u)] if not hat else [(0.2, 0.1, -0.16 + 0.3 * u), (0.29, 0.0, -0.17 + 0.3 * u), (0.3, -0.1, -0.16 + 0.3 * u), (0.31, -0.22, -0.14 + 0.28 * u)], 0.085, 0.06, 0.92 + 0.08 * (i % 2))
            for i in range(5): u = (i - 2) / 2; lock(M, [(u * 0.17, 0.02, 0.24), (u * 0.2, -0.08, 0.27), (u * 0.19, -0.15, 0.25), (u * 0.18, -0.21, 0.24)], 0.07, 0.04)
        elif k == 9:  # a mane down the back, all points
            for row in range(3):
                for i in range(7): u = (i - 3) / 3; a = u * (1.5 - 0.15 * row); y = 0.18 - 0.17 * row; out = 1.0 + 0.12 * row; lock(M, [(math.sin(a) * 0.19, y, 0.07 + math.cos(a) * 0.17), (math.sin(a) * 0.31 * out, y - 0.06, 0.1 + math.cos(a) * 0.29 * out), (math.sin(a) * 0.37 * out, y - 0.26, 0.12 + math.cos(a) * 0.34 * out), (math.sin(a) * 0.43 * out, y - 0.42 - 0.05 * (i % 2), 0.16 + math.cos(a) * 0.43 * out)], 0.1, 0.065, 0.9 + 0.1 * ((i + row) % 2))
            if not hat:
                for i in range(5): u = (i - 2) / 2; lock(M, [(u * 0.15, 0.26, 0.0), (u * 0.22, 0.37, 0.05), (u * 0.29, 0.44, 0.13), (u * 0.33, 0.47, 0.24)], 0.085, 0.06, 0.92 + 0.08 * (i % 2))
        elif k == 10:  # a topknot
            for i in range(7): u = (i - 3) / 3; a = u * 1.5; lock(M, [(math.sin(a) * 0.25, -0.1, 0.05 + math.cos(a) * 0.23), (math.sin(a) * 0.27, 0.05, 0.05 + math.cos(a) * 0.25), (math.sin(a) * 0.2, 0.2, 0.05 + math.cos(a) * 0.2), (math.sin(a) * 0.08, 0.32, 0.09)], 0.08, 0.04, 0.92 + 0.08 * (i % 2))
            if not hat:
                M.loft([(0, 0.3, 0.09), (0, 0.37, 0.1)], [0.058, 0.05], "accent", 8)
                for j in range(5): a = math.tau * j / 5; lock(M, [(0, 0.35, 0.1), (math.sin(a) * 0.07, 0.43, 0.11 + math.cos(a) * 0.07), (math.sin(a) * 0.13, 0.49, 0.14 + math.cos(a) * 0.12), (math.sin(a) * 0.2, 0.46, 0.19 + math.cos(a) * 0.2)], 0.05, 0.035, 0.92 + 0.08 * (j % 2))
            else: lock(M, [(0, -0.05, 0.27), (0, -0.14, 0.33), (0.02, -0.27, 0.34), (0, -0.4, 0.37)], 0.06, 0.05)
        elif k == 11:  # curls
            for j in range(5):
                n = (12, 12, 11, 8, 4)[j]; f = j * 0.36
                for i in range(n):
                    a = math.tau * (i + 0.5 * (j % 2)) / n
                    if (hat and j > 1) or (j < 2 and math.cos(a) < -0.35): continue
                    M.ball((math.sin(a) * 0.285 * math.cos(f), -0.13 + 0.46 * math.sin(f), 0.04 + math.cos(a) * 0.28 * math.cos(f)), 0.088 + 0.014 * ((i + j) % 3), "tips" if (i + j) % 4 == 0 else "hair", 1, 0.06, tone=0.92 + 0.08 * ((i + j) % 2))
        elif k == 12:  # straight and very long, cut even
            for i in range(11): u = (i - 5) / 5; a = u * 1.7; lock(M, [(math.sin(a) * 0.22, 0.12, 0.05 + math.cos(a) * 0.2), (math.sin(a) * 0.29, -0.15, 0.07 + math.cos(a) * 0.25), (math.sin(a) * 0.3, -0.45, 0.09 + math.cos(a) * 0.25), (math.sin(a) * 0.3, -0.75, 0.1 + math.cos(a) * 0.25), (math.sin(a) * 0.3, -1.02, 0.1 + math.cos(a) * 0.25)], 0.085, 0.05, 0.94 + 0.06 * (i % 2))
            for s in (-1, 1): M.slab([(-0.045, 0.2), (0.045, 0.2), (0.05, -0.2), (-0.05, -0.2)], 0.05, "hair", (s * 0.265, -0.09, -0.12), (0.05, s * 0.9, 0))
        elif k == 13:  # cropped close
            for i in range(9): u = (i - 4) / 4; a = u * 1.9; lock(M, [(math.sin(a) * 0.22, 0.12, 0.04 + math.cos(a) * 0.2), (math.sin(a) * 0.265, 0.0, 0.04 + math.cos(a) * 0.245), (math.sin(a) * 0.25, -0.09, 0.04 + math.cos(a) * 0.235), (math.sin(a) * 0.22, -0.16, 0.04 + math.cos(a) * 0.21)], 0.085, 0.035, 0.94 + 0.06 * (i % 2))
        else:
            y = 0.2 if not hat else -0.02; M.ring((0, y, 0.29), 0.06, 0.024, "accent", 9, 4, rot=(1.1, 0, 0))
            for j in range(4): u = j - 1.5; lock(M, [(0, y, 0.27), (u * 0.05, y + 0.06, 0.41), (u * 0.09, y - 0.2, 0.52), (u * 0.09, y - 0.5, 0.5), (u * 0.12, y - 0.74 - 0.05 * (j % 2), 0.56)], 0.08, 0.06, 0.92 + 0.08 * (j % 2))
        M.save()
    make.__name__ = "hair_%d%s" % (k, "_hat" if hat else ""); return make

def short(k, hat):
    """Haircuts that leave the face, the ears and the jaw free."""
    def make():
        M = Model("hair_%d%s" % (k, "_hat" if hat else "")); shaved = k in (14, 15, 18, 20, 21, 22, 23); tone = lambda i: 0.91 + 0.09 * (i % 2)
        shell(M, 0.015 if shaved else 0.02, "hair2" if shaved else "hair")
        nape = lambda n, y, out=0.02: [lock(M, [(math.sin(a) * 0.2, 0.02, 0.01 + math.cos(a) * 0.2), (math.sin(a) * 0.225, -0.07, 0.01 + math.cos(a) * 0.225), (math.sin(a) * 0.21, -0.14, 0.01 + math.cos(a) * 0.22), (math.sin(a) * (0.21 + out), y - 0.02 * (i % 2), 0.01 + math.cos(a) * (0.22 + out))], 0.06, 0.035, tone(i)) for i in range(n) for a in [(i / (n - 1) - 0.5) * 2.0]]
        fringe = lambda xs, low: [lock(M, [(x * 0.8, 0.25, -0.12), (x, 0.24, -0.225), (x * 1.05 + 0.015, 0.16, -0.247 + abs(x) * 0.25), (x * 1.1 + 0.035 * (1 if i % 2 else -0.5), low + 0.025 * (i % 2), -0.236 + abs(x) * 0.3)], 0.05, 0.028, tone(i)) for i, x in enumerate(xs)]
        if k == 14 and not hat:  # undercut: long on top and thrown back, shaved at the sides
            for i in range(7): u = (i - 3) / 3; lock(M, [(u * 0.13, 0.17, -0.2 + 0.03 * u * u), (u * 0.15, 0.335 - 0.05 * u * u, -0.19), (u * 0.17, 0.375 - 0.07 * u * u, -0.03), (u * 0.17, 0.3 - 0.06 * u * u, 0.15), (u * 0.14, 0.17, 0.28 + 0.03 * (i % 2))], 0.055, 0.045, tone(i))
        elif k == 15 and not hat:  # crew cut: a short brush
            shell(M, 0.04, "hair", [(0, 0.17), (40, 0.16), (70, 0.13), (110, 0.13), (180, 0.1)])
            for j in range(5):
                for i in range(5): u, w = (i - 2) / 2, (j - 2) / 2; y = 0.285 - 0.05 * u * u - 0.05 * w * w; lock(M, [(u * 0.125, y - 0.03, w * 0.13), (u * 0.14, y + 0.025, w * 0.145 - 0.012), (u * 0.15, y + 0.058 + 0.012 * ((i + j) % 2), w * 0.15 - 0.03)], 0.036, 0.034, tone(i + j))
        elif k == 16:  # a side part
            if not hat:
                for i in range(6): z = -0.19 + i * 0.072; f = 1 - abs(i - 2) * 0.07; lock(M, [(-0.1, 0.235 * f + 0.015, z * 0.9), (0.02, 0.345 * f, z - 0.035), (0.17, 0.3 * f, z - 0.03), (0.245, 0.17 * f, z * 0.85), (0.255, 0.05 * f, z * 0.8 + 0.01)], 0.06, 0.042, tone(i))
                for i in range(5): z = -0.15 + i * 0.075; lock(M, [(-0.09, 0.27, z), (-0.18, 0.255, z), (-0.235, 0.16, z), (-0.243, 0.075, z + 0.01)], 0.05, 0.032, tone(i + 1))
            nape(6, -0.17, 0.0)
        elif k == 17:  # combed back
            if not hat:
                for i in range(9): u = (i - 4) / 4; lock(M, [(u * 0.18, 0.155 - 0.05 * u * u, -0.195 + 0.1 * u * u), (u * 0.21, 0.29 - 0.12 * u * u, -0.13 + 0.05 * u * u), (u * 0.22, 0.31 - 0.13 * u * u, 0.05), (u * 0.2, 0.17 - 0.08 * u * u, 0.22), (u * 0.15, -0.05 - 0.03 * (i % 2), 0.28)], 0.05, 0.034, tone(i))
            nape(7, -0.22, 0.03)
        elif k == 18 and not hat:  # mohawk
            for i in range(9):
                t = math.radians(-58 + i * 21); d = V((0, math.cos(t), math.sin(t))); b = V((0, 0.02, 0.01)) + d * 0.225; m = 0.2 - 0.012 * abs(i - 3)
                for q in (-1, 1): lock(M, [b + V((q * 0.022, 0, 0)), b + d * m * 0.45 + V((q * 0.03, 0, 0.012)), b + d * m + V((q * 0.012, -0.005, 0.05 + 0.015 * (q > 0)))], 0.045, 0.06, tone(i + (q > 0)))
        elif k == 19:  # tousled: short, and it never lies flat
            if not hat:
                for j in range(3):
                    n = (6, 7, 6)[j]
                    for i in range(n): u = (i - (n - 1) / 2) / ((n - 1) / 2); d = V((u * 0.85, (0.95, 0.8, 0.3)[j] - 0.3 * abs(u), (-0.35, 0.35, 0.9)[j])).normalized(); b = V((u * 0.17, (0.25, 0.25, 0.13)[j] - 0.1 * u * u, (-0.1, 0.05, 0.16)[j])); m = 0.15 + 0.035 * ((i + j) % 2); lock(M, [b - d * 0.04, b + d * m * 0.5, b + d * m * 0.9 + V((0.012, 0, 0.01)), b + d * m * 1.3 + V((0.035 if i % 2 else -0.01, -0.01, 0.0))], 0.066, 0.052, tone(i + j))
            fringe([-0.15, -0.09, -0.03, 0.03, 0.09, 0.15], 0.07); nape(6, -0.2, 0.04)
        elif k == 20:  # shaved sides, the rest tied back
            if not hat:
                for i in range(7): u = (i - 3) / 3; lock(M, [(u * 0.14, 0.165, -0.2 + 0.03 * u * u), (u * 0.16, 0.285 - 0.03 * u * u, -0.11), (u * 0.13, 0.3, 0.06), (u * 0.04, 0.24, 0.215)], 0.05, 0.035, tone(i))
            y = 0.22 if not hat else -0.02; M.ring((0, y, 0.24), 0.045, 0.022, "accent", 9, 4, rot=(1.1, 0, 0))
            for j in range(4): u = j - 1.5; lock(M, [(0, y, 0.22), (u * 0.04, y + 0.03, 0.33), (u * 0.06, y - 0.13, 0.4), (u * 0.055, y - 0.28, 0.37), (u * 0.07, y - 0.4 - 0.05 * (j % 2), 0.39)], 0.055, 0.045, tone(j))
        elif k == 21:  # locs, pulled back
            for i in range(9):
                u = (i - 4) / 4; a = u * 1.35; ends = [(math.sin(a) * 0.24, 0.02, 0.03 + math.cos(a) * 0.24), (math.sin(a) * 0.27, -0.14, 0.05 + math.cos(a) * 0.25), (math.sin(a) * 0.25, -0.32 - 0.05 * (i % 2), 0.07 + math.cos(a) * 0.23)]
                path = ends if hat else [(u * 0.13, 0.17, -0.195 + 0.05 * u * u), (u * 0.17, 0.3 - 0.07 * u * u, -0.08), (u * 0.21, 0.26 - 0.08 * u * u, 0.1)] + ends
                M.loft(path, 0.03, "hair", 6, wob=0.12, tone=tone(i)); e = V(path[-1]); M.loft([e + V((0, 0.035, 0)), e + V((0, 0.01, 0))], 0.035, "metal" if i % 3 == 1 else "hair", 6); M.loft([e, e + V((0, -0.05, 0.006))], [0.029, 0.014], "tips", 6)
                if i < 8: b = a + 0.17; M.loft([(math.sin(b) * 0.215, 0.1, 0.02 + math.cos(b) * 0.215), (math.sin(b) * 0.235, -0.08, 0.02 + math.cos(b) * 0.235), (math.sin(b) * 0.23, -0.25, 0.04 + math.cos(b) * 0.22)], [0.029, 0.029, 0.018], "hair", 6, wob=0.12, tone=tone(i + 1))
        elif k == 22 and not hat:  # flat top
            M.hull([(q * x, y, z) for q in (-1, 1) for x, y, z in ((0.17, 0.15, -0.14), (0.1, 0.16, -0.2), (0.185, 0.305, -0.13), (0.12, 0.32, -0.22), (0.19, 0.14, 0.1), (0.1, 0.1, 0.2), (0.185, 0.295, 0.12), (0.11, 0.29, 0.2))], "hair"); M.hull([(q * x, y, z) for q in (-1, 1) for x, y, z in ((0.175, 0.307, -0.12), (0.11, 0.32, -0.205), (0.175, 0.297, 0.11), (0.1, 0.292, 0.185), (0.16, 0.34, -0.1), (0.1, 0.345, -0.18), (0.16, 0.33, 0.1), (0.09, 0.325, 0.165))], "tips")
        elif k == 24:  # layers down to the neck, off the face
            if not hat:
                for i in range(7): u = (i - 3) / 3; lock(M, [(u * 0.1, 0.27, -0.03), (u * 0.2, 0.3 - 0.06 * u * u, 0.02 + 0.05 * (1 - abs(u))), (u * 0.3, 0.16, 0.05 + 0.18 * (1 - abs(u))), (u * 0.34, 0.03 - 0.03 * (i % 2), 0.05 + 0.27 * (1 - abs(u)))], 0.085, 0.05, tone(i))
                for s in (-1, 1): [lock(M, [(s * 0.02, 0.265, -0.15 + 0.05 * j), (s * 0.1, 0.305, -0.22 + 0.06 * j), (s * 0.21, 0.19, -0.2 + 0.08 * j), (s * 0.285, 0.05 - 0.02 * j, -0.14 + 0.09 * j)], 0.055, 0.035, tone(j)) for j in range(2)]
            for i in range(8): a = (i / 7 - 0.5) * 2.7; lock(M, [(math.sin(a) * 0.21, 0.08, 0.02 + math.cos(a) * 0.21), (math.sin(a) * 0.27, -0.06, 0.02 + math.cos(a) * 0.26), (math.sin(a) * 0.25, -0.19, 0.03 + math.cos(a) * 0.25), (math.sin(a) * 0.31, -0.33 - 0.04 * (i % 2), 0.04 + math.cos(a) * 0.32)], 0.08, 0.045, tone(i))
        M.save()
    make.__name__ = "hair_%d%s" % (k, "_hat" if hat else ""); return make

def beard(k, f):
    """Grown for each face, because every jaw is different."""
    face = FACES[f]; rows = JAW[face]; low = rows[0][0]
    def skin_at(deg, y, out):
        w, b, z = round_head(max(low, y), rows); a = math.radians(deg); return V((math.sin(a) * (w + out), y - (out if y <= low + 0.03 else 0), z - math.cos(a) * (b + out)))
    def grow(M, top, out, mat, wide=84, drop=0.0, edge=0.0, n=26, steps=6):
        """A sheet over the jaw. top: where it begins, by degrees from the nose."""
        vs, fs = [], []
        for i in range(n + 1):
            deg = -wide + 2 * wide * i / n; y0 = along(top, abs(deg)); front = max(0.0, 1 - (abs(deg) / 60) ** 2)
            for j in range(steps + 1):
                t = j / steps; y = y0 + (low - y0) * t; o = (edge if j == 0 else out * (0.65 + 0.35 * math.sin(t * math.pi))) * (1.0 if abs(deg) < wide - 1 or not out > 0.01 else 0.15); v = skin_at(deg, y, o); v.y -= drop * front * t * t; vs.append(v)
        m = steps + 1; fs = [(i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1) for i in range(n) for j in range(steps)]
        c = len(vs); vs.append(V((0, low - drop * 0.6, rows[0][1] + 0.05))); fs += [(i * m + steps, (i + 1) * m + steps, c) for i in range(n)]; M.add(vs, fs, mat, vary=0.02 if out < 0.01 else 0.07)
    def lip(M, w, h, curl=0.0):
        for s in (-1, 1): M.hull([V((s * x, y, z)) for x, y, z in ((0.002, -0.122, -0.206), (0.002, -0.146, -0.208), (0.006, -0.134, -0.228), (w * 0.55, -0.125, -0.207), (w * 0.6, -0.13 - h, -0.204), (w * 0.55, -0.136, -0.222), (w, -0.15 - h * 0.6 + curl, -0.172))], "hair2")
    def make():
        M = Model("beard_%d_%d" % (k, f)); full = [(0, -0.187), (14, -0.184), (19, -0.15), (24, -0.137), (34, -0.14), (52, -0.12), (68, -0.07), (84, -0.01)]
        if k == 1: grow(M, [(0, -0.187), (16, -0.184), (20, -0.13), (30, -0.128), (50, -0.115), (68, -0.07), (84, -0.02)], 0.0035, "stubble", edge=0.0025); M.slab([(-0.05, 0.0), (-0.03, 0.013), (0.03, 0.013), (0.05, 0.0), (0.035, -0.008), (-0.035, -0.008)], 0.005, "stubble", (0, -0.139, -0.2), (0.35, 0, 0), vary=0)
        elif k == 2: lip(M, 0.085, 0.012, 0.012)
        elif k == 3: lip(M, 0.055, 0.02); grow(M, [(0, -0.186), (16, -0.184), (22, -0.165), (34, -0.2)], 0.018, "hair2", 34, 0.03, n=12); lock(M, [(0, low + 0.005, -0.15), (0, low - 0.04, -0.158), (0, low - 0.085, -0.15)], 0.036, 0.03, mat="hair2")
        elif k == 4: lip(M, 0.06, 0.014); grow(M, full, 0.016, "hair2", drop=0.012)
        elif k == 5:
            lip(M, 0.075, 0.02); grow(M, full, 0.036, "hair2", drop=0.07)
            for i in range(7): u = (i - 3) / 3; lock(M, [(u * 0.13, low + 0.045, -0.15 + 0.1 * u * u), (u * 0.135, low - 0.03 + 0.04 * u * u, -0.165 + 0.1 * u * u), (u * 0.1, low - 0.12 + 0.07 * u * u - 0.02 * (i % 2), -0.15 + 0.08 * u * u)], 0.06, 0.045, 0.9 + 0.1 * (i % 2), "hair2")
        elif k == 6:
            lip(M, 0.1, 0.03, -0.02); grow(M, full, 0.03, "hair2", drop=0.05)
            for i in range(4): y = low - 0.07 - i * 0.055; [M.ball((q * 0.02, y, -0.155 + 0.004 * i), (0.032 - 0.003 * i, 0.038, 0.032 - 0.003 * i), "hair2", 0, 0.04, rot=(0, 0, q * 0.6), tone=0.92 + 0.08 * (i % 2)) for q in (-1, 1)]
            y = low - 0.28; M.loft([(0, y + 0.012, -0.14), (0, y - 0.014, -0.14)], 0.032, "metal", 8); lock(M, [(0, y, -0.14), (0, y - 0.045, -0.14), (0, y - 0.085, -0.138)], 0.033, 0.03, mat="hair2")
        elif k == 7:
            for s in (-1, 1): M.hull([skin_at(s * d, y, o) for d, y, o in ((86, 0.03, 0.0), (74, 0.03, 0.002), (86, -0.1, 0.004), (62, -0.07, 0.004), (48, -0.15, 0.004), (60, -0.19, 0.006), (80, -0.15, 0.006), (68, -0.1, 0.03), (62, -0.15, 0.032), (80, -0.03, 0.02))], "hair2")
        M.save()
    make.__name__ = "beard_%d_%d" % (k, f); return make

SKULL = [(-0.19, -0.07, 0.122, 0.118), (-0.115, -0.03, 0.185, 0.178), (-0.03, -0.008, 0.214, 0.205), (0.07, 0.0, 0.226, 0.218), (0.17, 0.008, 0.198, 0.196)]
def on_face(x, y, out=0.004):
    """A point on the face, and the way it looks there. The same numbers as in h_head."""
    for (y0, z0, a0, b0), (y1, z1, a1, b1) in zip(SKULL, SKULL[1:]):
        if y <= y1 or y1 == 0.17: break
    t = (y - y0) / (y1 - y0); z, a, b = z0 + (z1 - z0) * t, a0 + (a1 - a0) * t, b0 + (b1 - b0) * t
    k = math.sqrt(max(0.05, 1 - (x / a) ** 2)); n = V((x / a / a, -0.25 * (1 if y < -0.03 else 0), -k / b)).normalized()
    return V((x, y, z - b * k)) + n * out, (math.asin(max(-1, min(1, -n.y))), math.atan2(-n.x, -n.z), 0)

def mark(M, shape, x, y, roll=0.0, mat="mark", thick=0.008):
    at, r = on_face(x, y); M.slab(shape, thick, mat, at, (r[0], r[1], roll), edge=0.2, rim=0.5, vary=0)

def marks(k):
    def make():
        M = Model("mark_%d" % k); line = lambda w, h: [(-w, 0), (-w * 0.3, h), (w * 0.5, h * 0.8), (w, 0), (w * 0.5, -h * 0.8), (-w * 0.3, -h)]
        if k == 1: [mark(M, line(0.012, 0.05), x, y, r) for x, y, r in ((0.1, 0.085, 0.2), (0.118, -0.115, 0.2))]; mark(M, line(0.024, 0.006), 0.118, -0.12, 0.25)   # a scar through one eye
        elif k == 2: [mark(M, line(0.034, 0.008), s * 0.135, -0.105 - 0.027 * j, s * (0.2 - 0.2 * j)) for s in (-1, 1) for j in range(3)]   # whiskers
        elif k == 3: mark(M, [(0.032 * (1 if i % 2 == 0 else 0.42) * math.sin(i * math.pi / 5), 0.032 * (1 if i % 2 == 0 else 0.42) * math.cos(i * math.pi / 5)) for i in range(10)], 0.118, -0.118)   # a star
        elif k == 4: [mark(M, [(-0.02, 0.013), (0.02, 0.013), (0.02, -0.013), (-0.02, -0.013)], x * 0.032, -0.092 - 0.004 * abs(x), 0, thick=0.007) for x in range(-5, 6) if x]   # a band of paint
        elif k == 5: [mark(M, pane(0.0065, 0.0065, 6, 2), s * x, y) for s in (-1, 1) for x, y in ((0.07, -0.1), (0.095, -0.09), (0.12, -0.1), (0.085, -0.118), (0.11, -0.122))]   # freckles
        elif k == 6: [mark(M, [(0, 0.03), (0.011, -0.004), (0.008, -0.018), (0, -0.024), (-0.008, -0.018), (-0.011, -0.004)], s * 0.1, -0.118) for s in (-1, 1)]   # tears
        elif k == 7: mark(M, [(0, 0.036), (0.014, 0), (0, -0.036), (-0.014, 0)], 0, 0.09); [mark(M, line(0.022, 0.007), s * 0.036, 0.088, s * 0.5) for s in (-1, 1)]   # a crest on the brow
        M.save()
    make.__name__ = "mark_%d" % k; return make

def extra(k):
    def make():
        M = Model("extra_%d" % k)
        if k == 1:  # round glasses
            for s in (-1, 1): M.ring((s * 0.1, -0.03, -0.225), 0.064, 0.0075, "metal", 16, 5, rot=(math.pi / 2, 0, -s * 0.0)); M.loft([(s * 0.164, -0.02, -0.222), (s * 0.235, -0.01, -0.13), (s * 0.24, 0.0, 0.02)], 0.006, "metal", 5)
            M.loft([(-0.037, -0.02, -0.227), (0, -0.008, -0.232), (0.037, -0.02, -0.227)], 0.0065, "metal", 5)
        elif k == 2:  # an eye patch
            at, r = on_face(-0.1, -0.03, 0.026); M.slab([(-0.062, 0.05), (0.062, 0.045), (0.066, 0.0), (0.03, -0.062), (-0.03, -0.062), (-0.066, 0.0)], 0.016, "c_2a2430", at, r)
            M.ring((0, 0.03, 0.005), 0.236, 0.011, "c_2a2430", 24, 4, rot=(0.0, 0, 0.2))
        elif k == 3:  # horns
            for s in (-1, 1): M.horn([(s * 0.13, 0.22, -0.11), (s * 0.19, 0.33, -0.14), (s * 0.2, 0.43, -0.11), (s * 0.16, 0.51, -0.06)], 0.045, "accent", 7); M.loft([(s * 0.128, 0.215, -0.11), (s * 0.145, 0.25, -0.12)], [0.056, 0.05], "metal", 8)
        elif k == 4:  # the ears of a cat
            for s in (-1, 1):
                M.hull([(s * 0.07, 0.25, -0.02), (s * 0.25, 0.19, -0.01), (s * 0.15, 0.24, 0.06), (s * 0.15, 0.22, -0.07), (s * 0.22, 0.46, 0.0)], "hair"); M.hull([(s * 0.105, 0.265, -0.075), (s * 0.215, 0.235, -0.07), (s * 0.16, 0.26, -0.03), (s * 0.208, 0.415, -0.025)], "c_f2a0ae")
        elif k == 5:  # long ears
            for s in (-1, 1): M.hull([(s * 0.2, 0.04, 0.0), (s * 0.2, -0.08, -0.01), (s * 0.23, 0.0, 0.05), (s * 0.3, 0.05, 0.0), (s * 0.29, -0.03, 0.02), (s * 0.45, 0.13, 0.09)], "skin", vary=0); M.ball((s * 0.27, -0.07, 0.005), 0.018, "metal", 1, 0)
        elif k == 6:  # a flower over the ear
            for i in range(5): a = math.tau * i / 5; M.ball((0.265 + 0.01 * math.sin(a), 0.12 + math.cos(a) * 0.05, -0.1 + math.sin(a) * 0.05), (0.022, 0.04, 0.04), "accent", 1, 0.03)
            M.ball((0.29, 0.12, -0.1), 0.024, "metal", 1, 0); M.slab([(0, 0), (0.03, 0.05), (0, 0.11), (-0.03, 0.05)], 0.012, "c_4f9a55", (0.27, 0.07, -0.05), (1.3, math.pi / 2, 0.3))
        elif k == 7:  # a fox mask, pushed up to one side
            at, r = V((0.235, 0.2, -0.09)), (0.35, -1.05, -0.25); R = turn(*r); put = lambda x, y, z: at + R @ V((x, y, z))
            M.hull([put(*q) for q in ((-0.1, 0.06, 0), (0.1, 0.06, 0), (-0.11, -0.01, 0), (0.11, -0.01, 0), (-0.05, -0.1, 0), (0.05, -0.1, 0), (0, 0.05, -0.05), (0, -0.07, -0.085), (-0.06, 0, -0.035), (0.06, 0, -0.035))], "c_f6f1e8", vary=0.02)
            for s in (-1, 1): M.hull([put(s * x, y, z) for x, y, z in ((0.03, 0.055, -0.01), (0.1, 0.05, -0.01), (0.06, 0.055, 0.02), (0.088, 0.155, 0.0))], "c_f6f1e8"); M.slab([(-0.026, 0.0), (0.0, 0.012), (0.03, 0.014), (0.002, -0.006)], 0.01, "c_2a2430", put(s * 0.052, 0.012, -0.045), (r[0], r[1] + s * 0.35, r[2] + (0.25 if s > 0 else math.pi - 0.25))); M.slab([(-0.008, 0.02), (0.008, 0.02), (0.012, -0.02), (-0.004, -0.02)], 0.01, "accent", put(s * 0.066, -0.028, -0.042), (r[0], r[1] + s * 0.4, r[2] + s * 0.5))
            M.ball(put(0, -0.068, -0.088), 0.012, "c_2a2430", 1, 0); M.ring((0, 0.13, 0.01), 0.262, 0.008, "accent", 24, 4, rot=(0.0, 0, 0.35))
        elif k == 8:  # earrings
            for s in (-1, 1): M.ring((s * 0.243, -0.115, 0.01), 0.026, 0.006, "metal", 12, 4, rot=(0, 0, math.pi / 2)); M.gem((s * 0.243, -0.17, 0.01), 0.016, 0.06, "accent", 6)
        M.save()
    make.__name__ = "extra_%d" % k; return make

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

ALL = [h_torso, h_coat, h_tail, h_arm, h_fore, h_hand, h_leg, h_shin, h_shoe, h_head] + [hair(k, hat) for k in range(14) for hat in (False, True)] + [short(k, hat) for k in range(14, 25) for hat in (False, True)] + [head(f) for f in FACES[:3]] + [beard(k, f) for k in range(1, 8) for f in range(4)] + [marks(k) for k in range(1, 8)] + [extra(k) for k in range(1, 9)] + [f(a) for f in (fist, palm, forearm, sleeve) for a in (False, True)]
