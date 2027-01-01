"""Weapons, off hands, armor and chests.
Weapons point along -Z with the grip at the origin; outlines are written as (ahead, up).
Roles: blade (shared, takes the color of its element), metal and trim (rarity), dye (the item's hue), gem (glows)."""
import math
from kit import Model, V, star, disc, crescent
BONE, GOLD, IRON, WOOD, LEATHER, INK, WHITE, RED = "c_efe3c6", "c_f0b43c", "c_8d96a8", "c_7a4a2c", "c_5a3526", "c_1d1826", "c_fbf7ee", "c_d8354c"
ALL = []

def P(z, up, x=0.0): return V((x, up, -z))

def edge(M, st, mat="blade", tone=1.0):
    """A blade from stations (ahead, low, high, thickness, ridge). ridge 0..1: where it is thickest. low and high may be points."""
    vs, fs = [], []
    for s in st:
        z, lo, hi, t = s[:4]; r = s[4] if len(s) > 4 else 0.5
        lo = P(*lo) if isinstance(lo, tuple) else P(z, lo); hi = P(*hi) if isinstance(hi, tuple) else P(z, hi)
        mid = lo.lerp(hi, r); vs += [lo, mid + V((-t / 2, 0, 0)), hi, mid + V((t / 2, 0, 0))]
    for i in range(len(st) - 1):
        for k in range(4): a, b = i * 4 + k, i * 4 + (k + 1) % 4; fs += [(a, b, b + 4, a + 4)]
    fs += [(0, 1, 2, 3), tuple(range(len(vs) - 4, len(vs)))]
    M.add(vs, fs, mat, tone, 0.05)

def flat(M, pts, thick, mat, bev=0.25, x=0.0, **k): M.slab(pts, thick, mat, (x, 0, 0), (0, math.pi / 2, 0), edge=bev, **k)

def grip(M, back, front, r=0.021, mat="dye", pommel="metal", wraps=None):
    n = wraps or max(3, int((back + front) / 0.035)); path, rad = [], []
    for i in range(n * 2 + 1): path.append(P(-back + (back + front) * i / (n * 2), 0)); rad.append(r * (1.16 if i % 2 else 0.88))
    M.loft(path, rad, mat, 7, vary=0.05)
    if pommel:
        M.loft([P(-back - r * 2.4, 0), P(-back - r * 1.6, 0), P(-back - r * 0.4, 0), P(-back + r * 0.3, 0)], [r * 0.6, r * 1.6, r * 1.7, r], pommel, 6)
        M.gem(P(-back - r * 1.1, 0), r * 1.1, r * 4.2, "gem", 6, rot=(0, 0, math.pi / 2))

def guard(M, z, tall, shape, thick=0.05):
    h = tall / 2
    M.loft([P(z - 0.03, 0), P(z, 0), P(z + 0.05, 0)], [0.03, 0.042, 0.026], "metal", 6)
    for s in (-1, 1):
        if shape == 0:  # a bar that flares
            flat(M, [(z - 0.015, s * 0.015), (z + 0.025, s * 0.015), (z + 0.02, s * h * 0.75), (z + 0.045, s * h), (z - 0.02, s * h * 1.08), (z - 0.03, s * h * 0.85), (z - 0.01, s * h * 0.6)], thick, "metal")
            M.ball(P(z, s * h * 1.0), 0.02, "trim", 0, 0)
        elif shape == 1:  # wings swept ahead
            for k in range(3):
                a = 1 - k * 0.27
                flat(M, [(z - 0.02 + k * 0.012, s * 0.02), (z + 0.02 + k * 0.02, s * h * 0.4 * a), (z + 0.15 * a + k * 0.03, s * h * 1.12 * a), (z + 0.03 + k * 0.01, s * h * 0.95 * a), (z - 0.03, s * h * 0.5 * a)], thick * (0.8 + 0.25 * k), "metal" if k != 1 else "trim")
        else:  # fangs that curl back
            flat(M, [(z + 0.03, s * 0.015), (z + 0.045, s * h * 0.45), (z + 0.0, s * h * 0.85), (z - 0.1, s * h * 1.12), (z - 0.045, s * h * 0.8), (z - 0.015, s * h * 0.45), (z - 0.02, s * 0.015)], thick, "metal")
            flat(M, [(z + 0.03, s * h * 0.3), (z + 0.12, s * h * 0.62), (z + 0.02, s * h * 0.62)], thick * 0.7, "trim")
    M.gem(P(z + 0.005, 0), 0.028, 0.1, "gem", 6, rot=(0, 0, math.pi / 2))

def ornament(M, z, step, n, r=0.012, x=0.03):
    for i in range(n): M.gem(P(z + step * i, 0), r, x * 2, "gem", 4, rot=(0, 0, math.pi / 2))

def longsword(M, k):
    grip(M, 0.13, 0.08); guard(M, 0.1, 0.3, k)
    if k == 0: edge(M, [(0.13, -0.034, 0.034, 0.034), (0.3, -0.04, 0.04, 0.034), (0.95, -0.034, 0.034, 0.026), (1.08, -0.03, 0.03, 0.02), (1.24, 0, 0, 0.002)])
    elif k == 1: edge(M, [(0.13, -0.03, 0.03, 0.034), (0.22, -0.055, 0.055, 0.036), (0.36, -0.036, 0.036, 0.034), (0.9, -0.05, 0.05, 0.028), (1.02, -0.045, 0.045, 0.022), (1.26, 0, 0, 0.002)])
    else:
        w = [(0.13 + i * 0.12, -0.036 + 0.014 * (-1) ** i, 0.036 + 0.014 * (-1) ** i, 0.03) for i in range(9)]; edge(M, w + [(1.25, 0, 0, 0.002)])
    flat(M, [(0.14, -0.012), (0.8, -0.007), (0.86, 0), (0.8, 0.007), (0.14, 0.012)], 0.044, "trim", 0.1)

def katana(M, k):
    grip(M, 0.2, 0.09, 0.02, "dye")
    for i in range(6): M.box(P(-0.15 + i * 0.04, 0), (0.05, 0.016, 0.016), WHITE, (0.78, 0, 0), bevel=0)
    M.slab([disc(0.075, 8), star(0.09, 0.065, 4), star(0.095, 0.06, 6)][k], 0.022, "metal", P(0.1, 0)); M.box(P(0.125, 0), (0.03, 0.06, 0.045), "trim")
    c = lambda z: 0.075 * ((z - 0.1) / 1.1) ** 2
    st = [(0.14 + i * 0.13, c(0.14 + i * 0.13) - 0.026, c(0.14 + i * 0.13) + 0.022, 0.026, 0.72) for i in range(9)]
    edge(M, st + ([(1.26, (1.26, 0.09), (1.2, 0.1), 0.004, 0.7)] if k != 1 else [(1.22, 0.02, 0.135, 0.022, 0.7), (1.3, (1.3, 0.1), (1.27, 0.12), 0.003)]))
    flat(M, [(0.14 + i * 0.13, c(0.14 + i * 0.13) + 0.006) for i in range(8)] + [(0.14 + i * 0.13, c(0.14 + i * 0.13) + 0.013) for i in range(7, -1, -1)], 0.03, "trim", 0.05)
    for s in (-1, 1): M.loft([P(-0.2, -0.01), P(-0.24, -0.09, s * 0.02), P(-0.21, -0.19 - 0.02 * s, s * 0.035)], [0.008, 0.012, 0.018], RED, 4)

def rapier(M, k):
    grip(M, 0.11, 0.07, 0.016)
    if k == 0: M.loft([P(0.07, 0), P(0.11, 0), P(0.13, 0)], [0.095, 0.07, 0.02], "metal", 10)
    elif k == 1: [M.slab([(0.012, 0), (0.05, 0.05), (0.02, 0.12), (-0.012, 0.09)], 0.02, "metal", P(0.09, 0), (0, 0, i * math.tau / 6)) for i in range(6)]
    else: [M.ring(P(0.1 - i * 0.03, 0), 0.08 - i * 0.014, 0.009, "metal", 12, 4, rot=(math.pi / 2 + 0.25 * (i - 1), 0.3 * i, 0)) for i in range(3)]
    M.loft([P(0.09, -0.07), P(0.03, -0.09), P(-0.06, -0.075), P(-0.12, -0.02)], 0.0085, "trim", 5); M.loft([P(0.09, 0.02, 0.07), P(0.02, -0.03, 0.08), P(-0.09, -0.05, 0.03)], 0.007, "metal", 5)
    edge(M, [(0.12, -0.02, 0.02, 0.026), (0.3, -0.016, 0.016, 0.022), (1.0, -0.01, 0.01, 0.015), (1.34, 0, 0, 0.002)])
    M.gem(P(0.16, 0), 0.02, 0.06, "gem", 5, rot=(0, 0, math.pi / 2))

def greatsword(M, k):
    grip(M, 0.3, 0.09, 0.026); guard(M, 0.11, 0.46, k, 0.07)
    if k == 0: st = [(0.15, -0.06, 0.06, 0.05), (0.3, -0.065, 0.065, 0.05), (0.36, -0.13, 0.13, 0.052), (1.2, -0.105, 0.105, 0.044), (1.42, -0.09, 0.09, 0.036), (1.68, 0, 0, 0.003)]
    elif k == 1: st = [(0.15, -0.05, 0.08, 0.05, 0.7), (0.32, -0.08, 0.1, 0.055, 0.75), (0.6, -0.15, 0.09, 0.055, 0.75), (1.15, -0.18, 0.09, 0.05, 0.78), (1.45, -0.13, 0.1, 0.04, 0.8), (1.68, 0.1, 0.115, 0.004, 0.8)]
    else: st = [(0.15, -0.06, 0.06, 0.05), (0.32, -0.15, 0.15, 0.055), (0.4, -0.09, 0.09, 0.055), (0.62, -0.13, 0.13, 0.052), (0.7, -0.085, 0.085, 0.05), (0.95, -0.12, 0.12, 0.046), (1.03, -0.08, 0.08, 0.044), (1.3, -0.1, 0.1, 0.04), (1.66, 0, 0, 0.003)]
    edge(M, st); flat(M, [(0.2, -0.03), (1.15, -0.022), (1.3, 0), (1.15, 0.022), (0.2, 0.03)], 0.068, "dye", 0.15); flat(M, [(0.19, -0.04), (0.42, -0.038), (0.5, 0), (0.42, 0.038), (0.19, 0.04)], 0.08, "metal", 0.15)
    ornament(M, 0.58, 0.2, 4, 0.026, 0.045)

def daggers(M, k):
    grip(M, 0.07, 0.07, 0.018, pommel=None); M.ring(P(-0.1, 0), 0.034, 0.01, "metal", 10, 5, rot=(0, 0, math.pi / 2)); guard(M, 0.09, 0.17, k, 0.04)
    if k == 0: edge(M, [(0.11, -0.026, 0.026, 0.03), (0.2, -0.045, 0.038, 0.03, 0.6), (0.38, -0.036, 0.034, 0.024, 0.6), (0.6, 0.02, 0.022, 0.002)])
    elif k == 1: edge(M, [(0.11, -0.026, 0.026, 0.03, 0.7), (0.25, -0.05, 0.012, 0.03, 0.7), (0.42, -0.035, 0.022, 0.024, 0.7), (0.6, 0.075, 0.08, 0.002)])
    else: edge(M, [(0.11, -0.03, 0.03, 0.03), (0.22, -0.055, 0.055, 0.03), (0.29, -0.028, 0.028, 0.028), (0.4, -0.042, 0.042, 0.022), (0.62, 0, 0, 0.002)])
    flat(M, [(0.12, -0.007), (0.38, 0.002), (0.12, 0.009)], 0.036, "trim", 0.05)

def shaft(M, back, front, r=0.019):
    M.loft([P(-back, 0), P(front, 0)], r, WOOD, 7); grip(M, 0.12, 0.12, r * 1.15, pommel=None); M.horn([P(-back, 0), P(-back - 0.1, 0)], r * 1.5, "metal", 6)
    for z in (-back + 0.1, front - 0.3): M.loft([P(z, 0), P(z + 0.06, 0)], r * 1.4, "metal", 7)

def tassel(M, z, mat="dye", n=5):
    for i in range(n): a = i * math.tau / n; M.loft([P(z, 0), P(z - 0.05, math.cos(a) * 0.05 - 0.03, math.sin(a) * 0.05), P(z - 0.1, math.cos(a) * 0.045 - 0.13, math.sin(a) * 0.05)], [0.012, 0.022, 0.004], mat, 5)

def spear(M, k):
    shaft(M, 0.4, 1.1); M.loft([P(1.02, 0), P(1.08, 0), P(1.18, 0)], [0.026, 0.042, 0.022], "metal", 7); tassel(M, 1.04)
    if k == 0: st = [(1.15, -0.02, 0.02, 0.03), (1.24, -0.075, 0.075, 0.036), (1.4, -0.045, 0.045, 0.03), (1.64, 0, 0, 0.002)]
    elif k == 1: st = [(1.15, -0.02, 0.02, 0.03), (1.3, -0.045, 0.045, 0.034), (1.45, -0.04, 0.04, 0.026), (1.7, 0, 0, 0.002)]
    else: st = [(1.15, -0.03, 0.03, 0.03), (1.22, -0.06, 0.06, 0.034), (1.3, -0.03, 0.03, 0.03), (1.4, -0.05, 0.05, 0.028), (1.66, 0, 0, 0.002)]
    edge(M, st); M.gem(P(1.2, 0), 0.022, 0.09, "gem", 5, rot=(0, 0, math.pi / 2))
    if k == 1:
        for s in (-1, 1): edge(M, [(1.14, s * 0.02, s * 0.05, 0.026), (1.22, s * 0.11, s * 0.16, 0.026), (1.34, s * 0.13, s * 0.17, 0.02), (1.44, s * 0.11, s * 0.112, 0.002)])
    if k == 2:
        for s in (-1, 1): flat(M, [(1.12, s * 0.02), (1.18, s * 0.09), (1.08, s * 0.17), (1.09, s * 0.08)], 0.035, "metal")

def glaive(M, k):
    shaft(M, 0.45, 1.02); M.loft([P(0.98, 0), P(1.04, 0), P(1.14, 0)], [0.026, 0.045, 0.026], "metal", 7); tassel(M, 1.0, "dye")
    tip = [(1.12, -0.03, 0.03, 0.036, 0.7), (1.22, -0.075, 0.04, 0.038, 0.72), (1.38, -0.11, 0.05, 0.034, 0.75), (1.52, -0.085, 0.08, 0.026, 0.8), (1.68, 0.09, 0.14, 0.004)]
    if k == 1: tip = [(1.12, -0.03, 0.03, 0.036, 0.7), (1.25, -0.05, 0.06, 0.036, 0.6), (1.4, -0.1, 0.03, 0.034, 0.75), (1.55, -0.04, 0.09, 0.026, 0.75), (1.68, 0.14, 0.18, 0.004)]
    edge(M, tip)
    if k != 1: edge(M, [(1.24, 0.03, 0.06, 0.02), (1.18, 0.11, 0.125, 0.014), (1.12, 0.17, 0.172, 0.002)])
    if k == 2: M.ring(P(1.3, 0.09), 0.035, 0.008, "trim", 8, 4, rot=(0, 0, math.pi / 2)); M.ring(P(1.4, 0.1), 0.035, 0.008, "trim", 8, 4, rot=(0, 0, math.pi / 2))
    M.gem(P(1.16, 0), 0.024, 0.09, "gem", 5, rot=(0, 0, math.pi / 2)); flat(M, [(1.2, 0), (1.38, 0.015), (1.52, 0.055), (1.38, 0.028), (1.2, 0.015)], 0.045, "trim", 0.05)

def axehead(M, z, s, w, big=1.0, t=0.05):
    """A bearded head on side s."""
    edge(M, [(0, (z - 0.06, s * 0.02), (z + 0.09, s * 0.02), t), (0, (z - 0.05, s * 0.12 * big), (z + 0.1, s * 0.12 * big), t * 0.9), (0, (z - 0.14 * w, s * 0.22 * big), (z + 0.18 * w, s * 0.2 * big), t * 0.6), (0, (z - 0.27 * w, s * 0.3 * big), (z + 0.27 * w, s * 0.27 * big), t * 0.3), (0, (z - 0.17 * w, s * 0.4 * big), (z + 0.18 * w, s * 0.38 * big), 0.003)])

def axe(M, k):
    shaft(M, 0.25, 0.85, 0.022); z = 0.68; M.box(P(z + 0.01, 0), (0.075, 0.11, 0.2), "metal", bevel=0.25)
    axehead(M, z, 1, 1.0)
    if k == 1: axehead(M, z, -1, 0.75, 0.75)
    elif k == 2: M.horn([P(z, -0.04), P(z + 0.02, -0.15), P(z - 0.06, -0.26)], 0.04, "blade", 5)
    else: M.box(P(z + 0.01, -0.09), (0.07, 0.07, 0.12), "metal")
    if k: M.horn([P(z + 0.1, 0), P(z + 0.32, 0)], 0.028, "blade", 4)
    M.gem(P(z + 0.01, 0.01), 0.035, 0.12, "gem", 6, rot=(0, 0, math.pi / 2)); flat(M, [(z - 0.03, 0.09), (z + 0.06, 0.09), (z + 0.1, 0.2), (z + 0.01, 0.16), (z - 0.08, 0.21)], 0.055, "trim", 0.1); tassel(M, 0.5)

def hammer(M, k):
    shaft(M, 0.25, 0.75, 0.024); z = 0.83
    if k == 0: M.box(P(z, 0), (0.22, 0.4, 0.24), "blade", bevel=0.2); [M.box(P(z, s * 0.2), (0.27, 0.09, 0.29), "metal") for s in (-1, 1)]
    elif k == 1:
        M.loft([P(z, -0.27), P(z, -0.2), P(z, 0.2), P(z, 0.27)], [0.12, 0.16, 0.16, 0.12], "blade", 8); [M.loft([P(z, s * 0.14), P(z, s * 0.2)], 0.172, "metal", 8) for s in (-1, 1)]; M.loft([P(z, -0.05), P(z, 0.05)], 0.17, "trim", 8)
    else:
        M.box(P(z, 0.1), (0.21, 0.26, 0.24), "blade", bevel=0.2); M.box(P(z, 0.22), (0.26, 0.08, 0.29), "metal"); M.horn([P(z, -0.02), P(z + 0.02, -0.18), P(z - 0.05, -0.36)], 0.1, "metal", 6); M.horn([P(z + 0.1, 0.04), P(z + 0.3, 0.04)], 0.05, "metal", 5)
    for s in (-1, 1): M.slab(star(0.085, 0.04, 4), 0.03, "gem", (s * (0.115 if k != 1 else 0.165), 0.06 if k == 2 else 0, -z), (0, math.pi / 2, 0))
    M.loft([P(z - 0.2, 0), P(z - 0.12, 0)], [0.03, 0.055], "metal", 7)

def scythe(M, k):
    M.loft([P(-0.4, 0.05), P(0.0, 0), P(0.5, 0.02), P(1.0, -0.01), P(1.2, 0.0)], [0.017, 0.02, 0.021, 0.024, 0.022], WOOD, 7); grip(M, 0.12, 0.12, 0.023, pommel=None); M.box(P(0.55, 0.06), (0.03, 0.1, 0.035), "metal")
    z = 1.18; M.loft([P(z - 0.1, 0), P(z, 0), P(z + 0.08, 0)], [0.03, 0.055, 0.03], "metal", 7); M.gem(P(z, 0), 0.045, 0.14, "gem", 6, rot=(0, 0, math.pi / 2))
    st, n = [], 8
    for i in range(n + 1):
        f = i / n; a = -0.35 + f * 1.75; r = 0.78; c = (z - 0.02 - 0.75, -0.0)
        o = (c[0] + math.cos(a) * r + 0.02, 0.27 + math.sin(a) * r); w = (0.11 + 0.05 * math.sin(f * 3.1)) * (1 - f ** 3) + 0.002
        if k == 2 and i % 2 and i < n: w *= 1.3
        st.append((0, (o[0] - math.cos(a) * w, o[1] - math.sin(a) * w), o, 0.036 * (1 - f * 0.8), 0.72))
    edge(M, st)
    if k: M.horn([P(z, -0.03), P(z + 0.05, -0.16), P(z - 0.04, -0.3)], 0.035, "metal" if k == 1 else "blade", 5)
    tassel(M, 1.02, "dye", 6)

def runeblade(M, k):
    grip(M, 0.13, 0.08); guard(M, 0.1, 0.32, k); e = [0.0, 0.03, 0.02][k]
    for s in (-1, 1): edge(M, [(0.13, s * 0.018, s * 0.055, 0.034), (0.35, s * 0.016, s * (0.062 + e), 0.034), (0.6, s * 0.018, s * (0.055 + (0.02 if k == 2 else 0)), 0.03), (0.98, s * 0.016, s * (0.062 + e * 0.6), 0.026), (1.22, s * 0.008, s * 0.012, 0.003)])
    for i in range(5): M.gem(P(0.22 + i * 0.17, 0), 0.02, 0.12, "rune", 4, rot=(math.pi / 2, 0, 0))

def claws(M, k):
    M.loft([P(0, 0.0, -0.05), P(0, 0.0, 0.05)], 0.018, "dye", 6); M.box(P(0.05, 0.035), (0.13, 0.05, 0.07), "metal", bevel=0.25); M.box(P(-0.06, 0.05), (0.11, 0.035, 0.16), "dye", bevel=0.25); M.gem(P(0.02, 0.07), 0.024, 0.05, "gem", 6)
    n = [3, 4, 3][k]
    for i in range(n):
        x = (i - (n - 1) / 2) * (0.125 / n) * 1.15; w = 0.024 if k != 2 else 0.036; far = 0.56 - 0.05 * abs(i - (n - 1) / 2)
        q = [V((x, 0.035, -0.07)), V((x * 1.2, 0.075, -0.2)), V((x * 1.45, 0.07, -0.38)), V((x * 1.5, 0.0, -far))]
        M.loft(q, [(0.012, w), (0.012, w * 1.15), (0.009, w * 0.85), (0.001, 0.002)], "blade", 4)
        M.loft([q[0] + V((0, 0, 0.02)), q[0] - V((0, -0.01, 0.03))], 0.022, "trim", 5)

def nodachi(M, k):
    grip(M, 0.36, 0.1, 0.023); M.slab([disc(0.1, 8), star(0.115, 0.08, 4), star(0.12, 0.075, 6)][k], 0.026, "metal", P(0.11, 0)); M.loft([P(0.12, 0), P(0.24, 0.003)], [(0.02, 0.04)] * 2, "trim", 6)
    c = lambda z: 0.17 * ((z - 0.1) / 1.6) ** 2; st = []
    for i in range(11): z = 0.14 + i * 0.145; st.append((z, c(z) - 0.036, c(z) + 0.03 + (0.02 if k == 2 and i % 2 else 0), 0.032, 0.72))
    edge(M, st + [(1.76, (1.76, 0.19), (1.7, 0.2), 0.004, 0.7)])
    flat(M, [(0.24 + i * 0.13, c(0.24 + i * 0.13) + 0.004) for i in range(9)] + [(0.24 + i * 0.13, c(0.24 + i * 0.13) + 0.013) for i in range(8, -1, -1)], 0.036, "gem" if k == 1 else "trim", 0.05)
    for s in (-1, 1): M.loft([P(0.1, -0.02), P(0.05, -0.12, s * 0.03), P(0.07, -0.26 - 0.03 * s, s * 0.05)], [0.01, 0.016, 0.022], RED if k != 1 else "dye", 4)

def cleaver(M, k):
    grip(M, 0.16, 0.08, 0.024); M.loft([P(0.07, 0), P(0.13, 0)], [0.032, 0.045], "metal", 6)
    tips = [[(0.12, -0.05, 0.05, 0.05, 0.8), (0.22, -0.17, 0.065, 0.05, 0.85), (0.6, -0.2, 0.08, 0.046, 0.86), (0.86, -0.2, 0.09, 0.04, 0.86), (0.98, -0.1, 0.05, 0.03, 0.8)],
            [(0.12, -0.05, 0.05, 0.05, 0.8), (0.2, -0.14, 0.065, 0.05, 0.85), (0.55, -0.2, 0.06, 0.046, 0.86), (0.85, -0.17, 0.1, 0.04, 0.86), (1.05, 0.08, 0.13, 0.006, 0.8)],
            [(0.12, -0.05, 0.05, 0.05, 0.8), (0.2, -0.19, 0.065, 0.05, 0.85), (0.4, -0.15, 0.1, 0.046, 0.86), (0.6, -0.2, 0.07, 0.046, 0.86), (0.78, -0.16, 0.11, 0.04, 0.86), (0.98, -0.2, 0.06, 0.02, 0.8)]][k]
    edge(M, tips); M.ring(P(0.84, 0.03), 0.032, 0.014, "metal", 10, 4, rot=(0, 0, math.pi / 2)); flat(M, [(0.15, 0.02), (0.7, 0.045), (0.7, 0.028), (0.15, 0.0)], 0.058, "trim", 0.1); ornament(M, 0.22, 0.14, 3, 0.02, 0.034)

def weapon(kind, k):
    def make(): M = Model("w_%s_%d" % (kind.__name__, k)); kind(M, k); M.save()
    make.__name__ = "w_%s_%d" % (kind.__name__, k); ALL.append(make)
for kind in (longsword, katana, rapier, greatsword, daggers, spear, axe, hammer, scythe, runeblade, glaive, claws, nodachi, cleaver):
    for k in range(3): weapon(kind, k)

# --- Off hands: upright, about as tall as 0.8 ---

def off(name):
    def wrap(f):
        def make(): M = Model("o_" + name); f(M); M.save()
        make.__name__ = "o_" + name; ALL.append(make); return f
    return wrap

def shield(k):
    out = [disc(0.32, 10), [(-0.28, 0.27), (-0.14, 0.34), (0, 0.3), (0.14, 0.34), (0.28, 0.27), (0.27, -0.06), (0.15, -0.32), (0, -0.46), (-0.15, -0.32), (-0.27, -0.06)], star(0.4, 0.27, 6)][k]
    @off("shield_%d" % k)
    def f(M):
        M.slab(out, 0.07, "trim"); M.slab([(x * 0.84, y * 0.84) for x, y in out], 0.1, "dye"); M.slab([(x * 0.6, y * 0.6) for x, y in out], 0.12, "metal", edge=0.2)
        M.slab(star(0.17, 0.065, 4), 0.17, WHITE); M.gem((0, 0, 0), 0.05, 0.22, "gem", 6, rot=(math.pi / 2, 0, 0))
        for i in range(6): a = i * math.tau / 6 + 0.5; M.ball((math.sin(a) * 0.23, math.cos(a) * 0.23, -0.05), 0.018, "metal", 0, 0)
for k in range(3): shield(k)

@off("dagger")
def f(M):
    M.loft([(0, -0.2 + i * 0.02, 0) for i in range(10)], [0.024 if i % 2 else 0.018 for i in range(10)], "dye", 6); M.ball((0, -0.22, 0), 0.032, "metal", 0, 0)
    for s in (-1, 1): M.slab([(0, -0.02), (s * 0.1, -0.015), (s * 0.15, 0.12), (s * 0.09, 0.03), (0, 0.035)], 0.045, "trim")
    M.slab([(-0.03, 0.02), (0.03, 0.02), (0.038, 0.2), (0.022, 0.4), (0, 0.55), (-0.022, 0.4), (-0.038, 0.2)], 0.03, "c_dbe5f7", edge=0.9, rim=0.05); M.gem((0, 0.01, 0), 0.025, 0.08, "gem", 6, rot=(math.pi / 2, 0, 0))

@off("orb")
def f(M):
    M.ball((0, 0, 0), 0.165, "gem", 1, 0.0); M.ring((0, 0, 0), 0.24, 0.016, "trim", 20, 4, rot=(0.5, 0, 0.3)); M.ring((0, 0, 0), 0.29, 0.013, "metal", 20, 4, rot=(-0.6, 0, 0.9))
    for i in range(4): a = i * math.tau / 4; M.gem((math.sin(a) * 0.29, 0.12 * math.cos(a * 2), math.cos(a) * 0.29), 0.028, 0.1, "dye", 5)

@off("lantern")
def f(M):
    M.gem((0, 0, 0), 0.095, 0.29, "gem", 6)
    M.loft([(0, -0.24, 0), (0, -0.2, 0), (0, -0.15, 0)], [0.15, 0.19, 0.16], "metal", 6); M.loft([(0, 0.15, 0), (0, 0.19, 0), (0, 0.27, 0), (0, 0.3, 0)], [0.17, 0.2, 0.07, 0.03], "metal", 6)
    for i in range(6): a = (i + 0.5) * math.tau / 6; M.loft([(math.sin(a) * 0.16, -0.17, math.cos(a) * 0.16), (math.sin(a) * 0.18, 0, math.cos(a) * 0.18), (math.sin(a) * 0.165, 0.17, math.cos(a) * 0.165)], 0.013, "trim", 5); M.horn([(math.sin(a) * 0.17, 0.18, math.cos(a) * 0.17), (math.sin(a) * 0.23, 0.25, math.cos(a) * 0.23)], 0.02, "trim", 4)
    M.ring((0, 0.345, 0), 0.055, 0.011, "trim", 12, 5, rot=(math.pi / 2, 0, 0)); M.gem((0, -0.28, 0), 0.03, 0.1, "dye", 5)

@off("fan")
def f(M):
    for i in range(9):
        a = (i - 4) * 0.27; M.slab([(-0.012, 0), (0.012, 0), (0.06, 0.4), (0, 0.47), (-0.06, 0.4)], 0.02, "dye" if i % 2 else WHITE, (0, -0.2, i * 0.004), (0, 0, -a)); M.slab([(-0.01, 0.05), (0.01, 0.05), (0.008, 0.5), (0, 0.53), (-0.008, 0.5)], 0.03, "trim", (0, -0.2, i * 0.004), (0, 0, -a))
    M.ball((0, -0.2, 0.015), 0.04, "metal", 1, 0); M.loft([(0, -0.23, 0), (0.03, -0.34, 0), (0, -0.44, 0)], [0.008, 0.012, 0.025], RED, 4)

@off("grimoire")
def f(M):
    M.box((0, 0, 0), (0.36, 0.48, 0.13), "dye", bevel=0.15); M.box((0.022, 0, 0), (0.35, 0.44, 0.095), "c_f5e9cf", bevel=0.05)
    for x in (-0.15, 0.15):
        for y in (-0.21, 0.21): M.box((x, y, 0), (0.09, 0.09, 0.15), "metal", bevel=0.2)
    for y in (-0.12, 0, 0.12): M.box((-0.178, y, 0), (0.035, 0.035, 0.15), "trim")
    M.slab(star(0.13, 0.055, 6), 0.165, "trim"); M.gem((0, 0, 0), 0.055, 0.23, "gem", 6, rot=(math.pi / 2, 0, 0)); M.slab([(-0.02, 0), (0.02, 0), (0.02, -0.16), (0, -0.12), (-0.02, -0.16)], 0.02, RED, (0.08, -0.2, 0))

@off("bell")
def f(M):
    M.loft([(0, -0.3, 0), (0, -0.26, 0), (0, -0.16, 0), (0, 0.0, 0), (0, 0.06, 0)], [0.25, 0.22, 0.16, 0.12, 0.05], "metal", 10); M.ring((0, -0.27, 0), 0.225, 0.022, "trim", 14, 5); M.ring((0, -0.1, 0), 0.142, 0.014, "trim", 12, 4); M.ball((0, -0.31, 0), 0.06, "gem", 1, 0)
    M.loft([(0, 0.05, 0), (0, 0.09, 0), (0, 0.2, 0), (0, 0.32, 0)], [0.035, 0.022, 0.032, 0.026], "dye", 7); M.ball((0, 0.35, 0), 0.042, "trim", 1, 0)

@off("skull")
def f(M):
    M.hull([(s * 0.21, 0.1, 0.02) for s in (-1, 1)] + [(s * 0.18, 0.22, -0.1) for s in (-1, 1)] + [(s * 0.16, -0.06, -0.16) for s in (-1, 1)] + [(0, 0.33, 0.02), (0, 0.02, 0.22), (0, 0.25, 0.17), (0, 0.27, -0.16)], BONE)
    M.hull([(s * 0.12, -0.13, -0.19) for s in (-1, 1)] + [(s * 0.1, -0.27, -0.2) for s in (-1, 1)] + [(s * 0.14, -0.2, 0.0) for s in (-1, 1)], BONE, tone=0.9)
    for i in range(6): M.box(((i - 2.5) * 0.036, -0.07, -0.18), (0.028, 0.05, 0.03), WHITE); M.box(((i - 2.5) * 0.034, -0.135, -0.2), (0.026, 0.045, 0.03), WHITE)
    for s in (-1, 1): M.ball((s * 0.09, 0.08, -0.155), (0.065, 0.06, 0.04), INK, 1, 0, vary=0); M.gem((s * 0.09, 0.08, -0.185), 0.025, 0.06, "gem", 5); M.horn([(s * 0.16, 0.24, 0), (s * 0.3, 0.32, 0), (s * 0.32, 0.46, -0.03)], 0.05, "dye", 6)
    M.hull([(-0.025, -0.02, -0.18), (0.025, -0.02, -0.18), (0, 0.03, -0.18), (0, 0, -0.14)], INK); M.slab([(-0.18, 0.2), (0.18, 0.2), (0.18, 0.24), (-0.18, 0.24)], 0.02, "trim", (0, 0, -0.13))

@off("banner")
def f(M):
    M.loft([(0, -0.55, 0), (0, 0.62, 0)], 0.018, WOOD, 7); M.gem((0, 0.68, 0), 0.045, 0.18, "gem", 6); M.loft([(-0.24, 0.52, 0), (0.24, 0.52, 0)], 0.014, "metal", 6)
    M.slab([(-0.21, 0.51), (0.21, 0.51), (0.21, 0.0), (0.12, -0.12), (0.07, -0.02), (0, -0.16), (-0.07, -0.02), (-0.12, -0.12), (-0.21, 0.0)], 0.03, "dye", (0, 0, -0.025)); M.slab([(-0.21, 0.51), (0.21, 0.51), (0.21, 0.45), (-0.21, 0.45)], 0.045, "trim", (0, 0, -0.025)); M.slab(star(0.12, 0.05, 5), 0.06, WHITE, (0, 0.22, -0.025))
    for s in (-1, 1): M.ball((s * 0.25, 0.52, 0), 0.03, "trim", 0, 0)

@off("censer")
def f(M):
    M.loft([(0, -0.32, 0), (0, -0.27, 0), (0, -0.15, 0), (0, -0.08, 0)], [0.05, 0.13, 0.19, 0.18], "metal", 9); M.ring((0, -0.08, 0), 0.185, 0.02, "trim", 14, 5); M.ball((0, -0.06, 0), (0.15, 0.08, 0.15), "gem", 1, 0.03)
    M.loft([(0, 0.05, 0), (0, 0.09, 0), (0, 0.17, 0), (0, 0.2, 0)], [0.15, 0.14, 0.05, 0.02], "metal", 9)
    for i in range(3):
        a = i * math.tau / 3; M.loft([(math.sin(a) * 0.18, -0.08, math.cos(a) * 0.18), (math.sin(a) * 0.14, 0.06, math.cos(a) * 0.14), (0, 0.42, 0)], 0.009, "trim", 4); M.horn([(math.sin(a) * 0.05, -0.28, math.cos(a) * 0.05), (math.sin(a) * 0.13, -0.4, math.cos(a) * 0.13)], 0.03, "metal", 5)
    M.ring((0, 0.45, 0), 0.04, 0.01, "metal", 10, 4, rot=(math.pi / 2, 0, 0))
    for i in range(3): M.ball((0.05 * math.sin(i * 2), 0.0 + 0.0 * i, 0.05 * math.cos(i * 2)), 0.05, "dye", 1, 0.1)

# --- Armor. main and accent come from the set, main2 is a darker main ---

STYLES = ("ember", "frost", "storm", "venom", "shadow", "holy", "beast", "star")

def wing(M, at, s, size, mat=WHITE, n=3, yaw=0.5, thick=0.03):
    for i in range(n): f = 1 - i * 0.24; M.slab([(0, -0.05 - i * 0.04), (s * 0.35 * f, 0.02 + 0.35 * f - i * 0.12), (s * 0.95 * f, 0.9 * f - i * 0.2), (s * 0.62 * f, 0.32 * f - i * 0.16), (s * 0.25 * f, -0.02 - i * 0.12)], thick / size, mat, at, (0, s * yaw, 0)) if size == 1 else M.slab([(x * size, y * size) for x, y in [(0, -0.05 - i * 0.04), (s * 0.35 * f, 0.02 + 0.35 * f - i * 0.12), (s * 0.95 * f, 0.9 * f - i * 0.2), (s * 0.62 * f, 0.32 * f - i * 0.16), (s * 0.25 * f, -0.02 - i * 0.12)]], thick * (1 + i * 0.3), mat, at, (0, s * yaw, 0), tone=1 - i * 0.08)

def shell(M, mat, low=-0.05, r=0.3, front=-0.13, n=12, top=0.37):
    """A cap over the hair that leaves the face free."""
    vs, fs, rows = [], [], 5
    for j in range(rows):
        f = j / rows
        for i in range(n):
            a = math.tau * i / n; ahead = max(0, -math.cos(a)); y0 = low + (0.2 - low) * min(1, ahead * 1.6); y = y0 + (top - y0) * math.sin(f * math.pi / 2); rr = r * math.cos(f * math.pi / 2) ** 0.7
            vs.append((math.sin(a) * rr, y, 0.05 + math.cos(a) * rr * 0.97))
    vs.append((0, top, 0.05))
    for j in range(rows - 1):
        for i in range(n): a, b = j * n + i, j * n + (i + 1) % n; fs += [(a, b, b + n, a + n)]
    fs += [((rows - 1) * n + i, (rows - 1) * n + (i + 1) % n, len(vs) - 1) for i in range(n)] + [tuple(range(n))]
    M.add(vs, fs, mat)

def helm(M, s):
    band = lambda mat, y=0.12, w=0.035, r=0.285: M.ring((0, y, 0.03), r, 0.022, mat, 16, 4, flat=w / 0.022)
    if s == "ember":
        band("accent"); M.gem((0, 0.16, -0.28), 0.045, 0.13, "gem", 6)
        for i in range(5): d = i - 2; M.slab([(-0.05, 0), (0.05, 0), (0.055, 0.1), (0.01, 0.34 - abs(d) * 0.05), (-0.045, 0.12)], 0.035, "main", (d * 0.1, 0.13, -0.25 + abs(d) * 0.05), (0.2, 0, -d * 0.25)); M.slab([(-0.025, 0), (0.025, 0), (0.0, 0.2 - abs(d) * 0.03)], 0.055, "accent", (d * 0.1, 0.13, -0.25 + abs(d) * 0.05), (0.2, 0, -d * 0.25))
        for q in (-1, 1): wing(M, (q * 0.28, 0.1, 0.05), q, 0.3, "main", 3, 0.9)
    elif s == "frost":
        shell(M, "main"); M.slab(star(0.13, 0.045, 6), 0.035, "accent", (0, 0.27, -0.27), (0.3, 0, 0)); M.gem((0, 0.27, -0.29), 0.03, 0.07, "gem", 6)
        for q in (-1, 1): M.ball((q * 0.3, 0.02, -0.02), 0.085, WHITE, 1, 0.12); [M.gem((q * (0.12 + i * 0.09), 0.38 - i * 0.07, 0.02), 0.035, 0.22 - i * 0.04, "accent", 5, rot=(0, 0, -q * (0.25 + i * 0.3))) for i in range(3)]
        for i in range(9): a = math.pi * (i / 8 - 0.5) * 1.3; M.ball((math.sin(a) * 0.29, -0.06, 0.06 + math.cos(a) * 0.27), 0.055, WHITE, 0, 0.1)
    elif s == "storm":
        band("main", 0.11, 0.05); M.slab([(-0.15, 0), (0.15, 0), (0.1, 0.12), (0, 0.17), (-0.1, 0.12)], 0.05, "main", (0, 0.1, -0.28), (0.15, 0, 0)); M.gem((0, 0.18, -0.31), 0.035, 0.12, "gem", 5)
        for q in (-1, 1): M.horn([(q * 0.13, 0.2, -0.2), (q * 0.24, 0.32, -0.23), (q * 0.29, 0.48, -0.22), (q * 0.2, 0.64, -0.2)], 0.065, "accent", 6); M.loft([(q * 0.13, 0.2, -0.2), (q * 0.17, 0.25, -0.215)], 0.075, "main", 6); M.slab([(q * 0, 0.06), (q * 0.13, 0.12), (q * 0.09, 0.02), (q * 0.2, 0.03), (q * 0.05, -0.12), (q * 0.07, -0.01), (0, -0.03)], 0.035, "accent", (q * 0.29, 0.1, 0.03), (0, q * 0.9, 0))
    elif s == "venom":
        M.loft([(0, 0.12, 0.02), (0, 0.15, 0.02), (0, 0.19, 0.02)], [0.54, 0.5, 0.3], "main", 13, wob=0.05); M.loft([(0, 0.17, 0.02), (0, 0.36, 0.03), (0.03, 0.55, 0.07), (0.12, 0.7, 0.12), (0.25, 0.72, 0.14)], [0.285, 0.2, 0.12, 0.07, 0.01], "main", 9, wob=0.04)
        M.loft([(0, 0.19, 0.02), (0, 0.26, 0.022)], [0.295, 0.262], "accent", 10); M.box((0, 0.225, -0.285), (0.1, 0.1, 0.03), GOLD, (0.3, 0, 0)); M.loft([(0.2, 0.2, -0.22), (0.2, 0.27, -0.23)], [0.02, 0.018], WHITE, 6); M.loft([(0.2, 0.26, -0.23), (0.2, 0.31, -0.23)], [0.055, 0.02], RED, 8)
    elif s == "shadow":
        shell(M, "main", low=-0.12, r=0.31)
        for q in (-1, 1): M.hull([(q * 0.08, 0.32, -0.06), (q * 0.27, 0.22, -0.06), (q * 0.2, 0.28, 0.1), (q * 0.24, 0.52, -0.02)], "main"); M.hull([(q * 0.12, 0.31, -0.075), (q * 0.24, 0.24, -0.075), (q * 0.215, 0.45, -0.045)], "accent")
        M.loft([(0, -0.24, -0.06), (0, -0.14, -0.05), (0, -0.07, -0.04)], [(0.19, 0.18), (0.25, 0.22), (0.262, 0.215)], "accent", 9)
        for q in (-1, 1): M.loft([(0.05 * q, -0.1, 0.28), (0.12 * q, -0.24, 0.42), (0.1 * q, -0.4, 0.5)], [(0.04, 0.015), (0.06, 0.012), (0.03, 0.005)], "accent", 5)
    elif s == "holy":
        shell(M, "main"); M.loft([(0, 0.24, -0.24), (0, 0.4, -0.12), (0, 0.44, 0.06), (0, 0.32, 0.27), (0, 0.1, 0.35)], [(0.03, 0.03), (0.035, 0.05), (0.035, 0.05), (0.03, 0.04), (0.02, 0.02)], "accent", 5); band("accent", 0.17, 0.025, 0.295); M.slab(star(0.09, 0.035, 4), 0.04, "accent", (0, 0.24, -0.28), (0.25, 0, 0)); M.gem((0, 0.24, -0.3), 0.025, 0.07, "gem", 5)
        for q in (-1, 1): wing(M, (q * 0.29, 0.08, 0.04), q, 0.42, WHITE, 3, 0.7)
    elif s == "beast":
        for i in range(13): a = math.pi * (i / 12 - 0.5) * 1.35; M.horn([(math.sin(a) * 0.24, 0.12 + 0.12 * math.cos(a), 0.05 + math.cos(a) * 0.23), (math.sin(a) * 0.36, 0.1 + 0.12 * math.cos(a), 0.09 + math.cos(a) * 0.34), (math.sin(a) * 0.4, -0.02, 0.12 + math.cos(a) * 0.4)], 0.08, "main", 5)
        shell(M, "main", low=0.05); M.hull([(-0.12, 0.38, -0.18), (0.12, 0.38, -0.18), (-0.08, 0.28, -0.35), (0.08, 0.28, -0.35), (-0.09, 0.22, -0.28), (0.09, 0.22, -0.28), (0, 0.42, -0.05)], "main"); M.box((0, 0.31, -0.355), (0.07, 0.04, 0.04), INK)
        for q in (-1, 1): M.hull([(q * 0.09, 0.32, -0.04), (q * 0.27, 0.24, -0.04), (q * 0.2, 0.28, 0.08), (q * 0.27, 0.48, 0)], "main"); M.hull([(q * 0.13, 0.32, -0.055), (q * 0.245, 0.26, -0.055), (q * 0.25, 0.43, -0.02)], "accent"); M.horn([(q * 0.06, 0.24, -0.33), (q * 0.055, 0.17, -0.34)], 0.02, WHITE, 4); M.ball((q * 0.1, 0.355, -0.27), 0.025, "accent", 0, 0)
    else:
        M.loft([(0, 0.13, 0.03), (0, 0.18, 0.03), (0, 0.28, 0.04), (0, 0.33, 0.04)], [0.295, 0.31, 0.27, 0.2], "main", 11); band(GOLD, 0.15, 0.025, 0.305); M.slab(star(0.13, 0.055, 5), 0.045, "accent", (0, 0.23, -0.29), (0.1, 0, 0)); M.ring((0, 0.5, 0.05), 0.3, 0.014, "g_ffd35a", 22, 4, rot=(0.25, 0, 0))
        for i in range(5): a = i * math.tau / 5; M.slab(star(0.05, 0.022, 4), 0.02, "g_fff0a8", (math.sin(a) * 0.3, 0.5 - math.cos(a) * 0.075, 0.05 + math.cos(a) * 0.29), (0, a, 0))

def plates(M, q, mats, spike=None):
    for k in range(len(mats)): M.hull([(q * (0.17 + k * 0.03), 0.55 - k * 0.07, z) for z in (-0.12, 0.13)] + [(q * (0.37 + k * 0.02), 0.45 - k * 0.07, z) for z in (-0.11, 0.12)] + [(q * (0.36 + k * 0.02), 0.35 - k * 0.07, 0), (q * 0.29, 0.58 - k * 0.07, 0)], mats[k])
    if spike: M.horn([(q * 0.3, 0.52, 0), (q * 0.4, 0.6, 0), (q * 0.42, 0.74, 0)], 0.045, spike, 5)

def skirt(M, mat, mat2, long=0.3, n=6, w=0.13):
    for i in range(n): a = (i + 0.5) * math.tau / n; M.slab([(-w * 0.8, 0), (w * 0.8, 0), (w, -long * 0.75), (0, -long), (-w, -long * 0.75)], 0.03, mat if i % 2 else mat2, (math.sin(a) * 0.19, 0.02, math.cos(a) * 0.15), (-0.32, a + math.pi, 0) if False else (0.32, a + math.pi, 0))

def gown(M, mat, trim, y0=-0.5, r=0.35, n=9):
    vs, fs, m = [], [], n * 2
    for i, (y, rr) in enumerate(((0.04, 0.17), (-0.14, 0.23), (-0.34, 0.3), (y0 + 0.07, r))):
        for k in range(m): a = math.tau * k / m; f = 1 + (0.1 if k % 2 else -0.05) * i / 3; vs.append((math.sin(a) * rr * f, y, math.cos(a) * rr * f * 0.9))
    for i in range(3):
        for k in range(m): a, b = i * m + k, i * m + (k + 1) % m; fs.append((a, b, b + m, a + m))
    M.add(vs, fs + [tuple(range(m))], mat); lo = vs[-m:]; M.add(lo + [(x * 1.06, y - 0.075, z * 1.06) for x, y, z in lo], [(k, (k + 1) % m, m + (k + 1) % m, m + k) for k in range(m)] + [tuple(range(m, 2 * m))], trim)

def chest(M, s):
    M.loft([(0, -0.02, 0), (0, 0.1, 0), (0, 0.26, -0.01), (0, 0.4, 0), (0, 0.5, 0.01)], [(0.18, 0.145), (0.17, 0.14), (0.215, 0.165), (0.225, 0.155), (0.1, 0.09)], "main", 10, wob=0.015)
    M.loft([(0, -0.02, 0), (0, 0.055, 0)], [(0.195, 0.16), (0.19, 0.155)], "accent" if s not in ("beast",) else LEATHER, 10); M.box((0, 0.018, -0.16), (0.085, 0.075, 0.035), GOLD); M.gem((0, 0.018, -0.18), 0.02, 0.05, "gem", 5)
    if s in ("ember", "holy", "storm"):
        M.hull([(-0.16, 0.42, -0.135), (0.16, 0.42, -0.135), (0.12, 0.2, -0.17), (-0.12, 0.2, -0.17), (0, 0.11, -0.145), (0, 0.32, -0.215)], "accent" if s != "holy" else "main"); M.slab(star(0.07, 0.03, {"ember": 5, "holy": 4, "storm": 3}[s]), 0.05, "gem", (0, 0.31, -0.205)); skirt(M, "main", "main2" if s != "holy" else "accent")
        for q in (-1, 1): plates(M, q, ["main", "accent"] if s != "holy" else ["main", "accent", "main"], "accent" if s == "storm" else None)
        if s == "ember": [M.slab([(0, 0), (q * 0.09, 0.05), (q * 0.13, 0.22), (q * 0.05, 0.12)], 0.03, "accent", (q * 0.32, 0.5, 0.02)) for q in (-1, 1)]
    elif s in ("frost", "venom", "star"):
        gown(M, "main", "accent"); collar = WHITE if s == "frost" else "accent"
        for q in (-1, 1):
            M.slab([(-0.035, 0.42), (0.035, 0.44), (0.02, -0.44), (-0.035, -0.4)], 0.03, "accent", (q * 0.055, 0.03, -0.185), (-0.12, 0, 0) if False else (0.06, 0, 0)) if s != "venom" else M.box((q * 0.07, 0.27, -0.17), (0.05, 0.36, 0.03), LEATHER, (0, 0, -q * 0.3))
            M.ball((q * 0.26, 0.42, 0), (0.1, 0.09, 0.11), "main", 1, 0.04)
        if s == "frost": [M.ball((math.sin(i * 0.63) * 0.17, 0.47, math.cos(i * 0.63) * 0.14), 0.07, WHITE, 1, 0.1) for i in range(10)]
        elif s == "venom": [M.loft([(q * 0.15, -0.02, -0.14), (q * 0.15, -0.12, -0.19)], [0.025, 0.04], "gem", 6) for q in (-1, 1)]; M.ring((0, 0.45, 0), 0.15, 0.045, collar, 10, 5)
        else: M.hull([(q * 0.33, 0.33, z) for q in (-1, 1) for z in (-0.12, 0.14)] + [(q * 0.12, 0.54, 0.01) for q in (-1, 1)] + [(0, 0.27, -0.21), (0, 0.24, 0.22)], "main2"); M.slab(star(0.075, 0.032, 5), 0.04, "gem", (0, 0.37, -0.19)); [M.slab(star(0.04, 0.017, 4), 0.02, "g_fff0a8", (math.sin(a) * 0.29, -0.28, -math.cos(a) * 0.26), (0, -a, 0)) for a in (-0.9, -0.3, 0.3, 0.9)]
    elif s == "shadow":
        skirt(M, "main", "main2", 0.34, 6); M.ring((0, 0.47, 0), 0.155, 0.05, "accent", 10, 5); M.slab([(-0.025, -0.3), (0.025, -0.3), (0.025, 0.3), (-0.025, 0.3)], 0.03, "accent", (0, 0.22, -0.175), (0, 0, 0.6))
        for k in range(3): M.slab([(-0.012, 0), (0.012, 0), (0.02, 0.07), (0, 0.13), (-0.02, 0.07)], 0.02, "c_dbe5f7", (-0.08 + k * 0.07, 0.12 + k * 0.1, -0.195), (0, 0, -0.95))
        plates(M, 1, ["main2", "accent"])
    else:
        skirt(M, "main", "main2", 0.28, 7, 0.12); M.gem((0, 0.3, -0.19), 0.045, 0.13, "gem", 6)
        for i in range(12): a = i * math.tau / 12; M.horn([(math.sin(a) * 0.12, 0.5, math.cos(a) * 0.1), (math.sin(a) * 0.24, 0.47, math.cos(a) * 0.2), (math.sin(a) * 0.3, 0.33, math.cos(a) * 0.25)], 0.075, "c_f2e2c0", 5)
        for q in (-1, 1): [M.horn([(q * 0.06 * k, 0.4, -0.19), (q * 0.065 * k, 0.32, -0.21)], 0.016, BONE, 4) for k in (1, 2)]

def glove(M, s):
    M.loft([(0, -0.02, 0), (0, 0.05, 0), (0, 0.2, 0)], [(0.045, 0.05), (0.058, 0.062), (0.08, 0.085)], "main", 8); M.loft([(0, 0.17, 0), (0, 0.23, 0)], [0.09, 0.1], "accent", 8)
    h = "main2" if s not in ("shadow", "beast") else "accent"; M.ball((0, -0.065, 0), (0.052, 0.066, 0.062), h, 1, 0.05); M.box((0, -0.115, -0.02), (0.08, 0.06, 0.085), h, bevel=0.3)
    M.hull([(a, y, -0.05) for a in (-0.04, 0.04) for y in (0.0, 0.16)] + [(0, 0.1, -0.1), (0, 0.2, -0.085)], "accent")
    if s in ("ember", "storm", "holy"): M.slab([(0, 0), (0.05, 0.04), (0.09, 0.19), (0.0, 0.09)], 0.025, "accent", (0.06, 0.1, 0))
    if s == "beast": [M.horn([((i - 1) * 0.03, -0.12, -0.05), ((i - 1) * 0.034, -0.21, -0.07)], 0.017, WHITE, 4) for i in range(3)]; [M.ball((math.sin(i) * 0.085, 0.21, math.cos(i) * 0.085), 0.045, "c_f2e2c0", 0, 0.1) for i in range(6)]
    if s in ("frost", "star", "venom"): M.gem((0, 0.09, -0.09), 0.02, 0.07, "gem", 5)

def boot(M, s):
    M.loft([(0, 0.05, 0.02), (0, 0.13, 0.02), (0, 0.28, 0.01), (0, 0.37, 0)], [(0.066, 0.075), (0.06, 0.066), (0.083, 0.088), (0.095, 0.1)], "main", 8); M.loft([(0, 0.35, 0), (0, 0.41, 0)], [0.105, 0.112], "accent", 8)
    M.hull([(a * 0.07, y, z) for a in (-1, 1) for y, z in ((0.02, 0.1), (0.02, -0.15), (0.1, 0.09), (0.075, -0.13))] + [(0, 0.02, -0.21), (0, 0.06, -0.19), (0, 0.16, -0.02)], "main2"); M.hull([(a * 0.076, y, z) for a in (-1, 1) for y, z in ((0, 0.11), (0, -0.155), (0.025, 0.11), (0.025, -0.155))] + [(0, 0, -0.222), (0, 0.025, -0.218)], INK)
    M.hull([(a, y, -0.07) for a in (-0.05, 0.05) for y in (0.16, 0.34)] + [(0, 0.25, -0.12), (0, 0.44, -0.1), (0, 0.1, -0.08)], "accent"); M.box((0, 0.115, -0.01), (0.15, 0.03, 0.15), "accent")
    if s in ("holy", "star"): [wing(M, (q * 0.08, 0.2, 0.03), q, 0.19, WHITE, 2, 1.25, 0.018) for q in (-1, 1)]
    if s in ("ember", "storm"): M.horn([(0, 0.4, -0.08), (0, 0.52, -0.12)], 0.035, "accent", 4)
    if s == "beast": [M.ball((math.sin(i) * 0.1, 0.4, math.cos(i) * 0.1), 0.05, "c_f2e2c0", 0, 0.1) for i in range(6)]; [M.horn([((i - 1) * 0.04, 0.04, -0.17), ((i - 1) * 0.045, 0.01, -0.24)], 0.02, WHITE, 4) for i in range(3)]

CUTS = dict(ember=[(-0.2, 0), (0.2, 0), (0.36, -0.9), (0.2, -0.75), (0.1, -1.0), (0, -0.78), (-0.1, -1.0), (-0.2, -0.75), (-0.36, -0.9)], frost=[(-0.24, 0), (0.24, 0), (0.34, -0.6), (0.17, -0.66), (0, -0.62), (-0.17, -0.66), (-0.34, -0.6)], storm=[(-0.2, 0), (0.2, 0), (0.3, -0.5), (0.14, -0.5), (0.34, -1.0), (-0.06, -0.62), (-0.32, -1.0)], venom=[(-0.2, 0), (0.2, 0), (0.4, -0.95), (0.22, -0.85), (0, -1.0), (-0.22, -0.85), (-0.4, -0.95)],
    shadow=[(-0.12, 0), (0.12, 0), (0.28, -0.95), (0.1, -0.62), (-0.1, -1.05), (-0.18, -0.5)], holy=[(-0.22, 0), (0.22, 0), (0.38, -0.98), (0, -1.03), (-0.38, -0.98)], beast=[(-0.25, 0), (0.25, 0), (0.33, -0.6), (0.18, -0.52), (0.1, -0.74), (0, -0.56), (-0.1, -0.74), (-0.18, -0.52), (-0.33, -0.6)], star=[(-0.2, 0), (0.2, 0), (0.42, -0.98), (0, -0.8), (-0.42, -0.98)])

def cape(M, s):
    """Cloth with folds: strips from the shoulders to a cut hem."""
    cut = CUTS[s]; low = cut[2:]; n = 12; lo_x = max(p[0] for p in cut); vs, fs, rows = [], [], 5
    def hem(x):
        pts = sorted(low)
        for a, b in zip(pts, pts[1:]):
            if a[0] <= x <= b[0]: return a[1] + (b[1] - a[1]) * (x - a[0]) / max(1e-6, b[0] - a[0])
        return pts[0][1] if x < pts[0][0] else pts[-1][1]
    top = max(p[0] for p in cut[:2])
    for side in (0, 1):
        for j in range(rows + 1):
            f = j / rows
            for i in range(n + 1): u = i / n * 2 - 1; vs.append((u * (top + (lo_x - top) * f), hem(u * lo_x * 0.999) * f, (0.05 * f * (1 if i % 2 else -1) * 0.7 - 0.09 * abs(u) ** 2 * (1 - f * 0.5) + 0.05 * f) + side * 0.02))
    m = n + 1; half = (rows + 1) * m
    for side in (0, 1):
        for j in range(rows):
            for i in range(n): a = side * half + j * m + i; fs.append((a, a + 1, a + 1 + m, a + m))
    rim = [i for i in range(m)] + [j * m + n for j in range(1, rows + 1)] + [rows * m + i for i in range(n - 1, -1, -1)] + [j * m for j in range(rows - 1, 0, -1)]
    for a, b in zip(rim, rim[1:] + rim[:1]): fs.append((a, b, b + half, a + half))
    q = [f for f in fs]; M.add(vs, q, "main", vary=0.1)
    M.slab(star(0.12, 0.05, dict(ember=5, frost=6, storm=3, venom=7, shadow=4, holy=4, beast=3, star=5)[s]), 0.03, "accent", (0, -0.34, 0.065), (-0.03, 0, 0)); M.loft([(-top - 0.04, 0.0, -0.08), (-top * 0.5, 0.03, 0.0), (top * 0.5, 0.03, 0.0), (top + 0.04, 0.0, -0.08)], [0.035, 0.05, 0.05, 0.035], "accent" if s != "beast" else "c_f2e2c0", 6, wob=0.06)

for part_ in (helm, chest, glove, boot, cape):
    for s_ in STYLES:
        def make(part=part_, s=s_): M = Model("a_%s_%s" % (part.__name__, s)); part(M, s); M.save()
        make.__name__ = "a_%s_%s" % (part_.__name__, s_); ALL.append(make)

def chests(rank):
    def make():
        M = Model("chest_%d" % rank); body, trim, gem = [("c_a5683a", "c_9aa0b0", "g_ffd24a"), ("c_4a66b8", "c_dfe6f2", "g_66e0ff"), ("c_c0283f", "c_f7bd3e", "g_ff6ad0")][rank]
        # No two parts may share a surface, or they flicker: every layer stands at least 2 cm out from the one below.
        for y in range(3): M.box((0, 0.15 + y * 0.165, 0), (1.12, 0.155, 0.72), body, bevel=0.12, tone=0.92 + 0.04 * y)
        for x in (-0.47, 0.47): M.box((x, 0.31, 0), (0.16, 0.5, 0.8), trim, bevel=0.15)
        M.box((0, 0.58, 0), (1.24, 0.09, 0.88), trim, bevel=0.2); M.box((0, 0.045, 0), (1.24, 0.09, 0.88), trim, bevel=0.2)
        for x in (-0.58, 0.58):
            for z in (-0.4, 0.4): M.ball((x, 0.05, z), 0.1, trim, 0, 0)
        for i in range(8):
            if i % 4 not in (1, 2): M.ball(((i % 4 - 1.5) * 0.2, 0.58, -0.445), 0.024, "c_5a3526", 0, 0)
        M.box((0, 0.626, 0), (1.0, 0.03, 0.64), "c_1c1424", bevel=0)   # the dark inside, seen once it is open
        M.part("Lid", (0, 0.645, 0.4)); arch = lambda x, w, r, m, up=0.02: M.hull([(x + a * w, 0.645 + up + math.sin(t) * r * 0.82, -math.cos(t) * r) for a in (-1, 1) for t in [i * math.pi / 7 for i in range(8)]], m)
        arch(0, 0.56, 0.38, body, 0);   # the bands start higher, or the inside of the lid would be one flickering surface
        arch(0, 0.06, 0.41, trim)
        for x in (-0.5, 0.5): arch(x, 0.09, 0.425, trim)
        M.box((0, 0.63, -0.47), (0.26, 0.26, 0.07), trim, bevel=0.25); M.gem((0, 0.63, -0.52), 0.085, 0.22, gem, 6)
        if rank: [M.horn([(q * 0.54, 0.85, 0), (q * 0.66, 1.0, 0), (q * 0.62, 1.18, 0)], 0.07, trim, 5) for q in (-1, 1)]
        M.save()
    make.__name__ = "chest_%d" % rank; ALL.append(make)
for r_ in range(3): chests(r_)
