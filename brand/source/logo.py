"""Draws every Chaos Ladder logo file. Needs fontTools. Usage: python logo.py"""
import math, os
from fontTools.ttLib import TTFont
from fontTools.varLib.instancer import instantiateVariableFont
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.svgPathPen import SVGPathPen

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "logo")
GOLD, BLADE, STONE, PARCHMENT, INK = "#FFDB8C", "#E8383B", "#15141F", "#F0E3C9", "#09080D"
ANGLE = 24  # the slipped rung, in degrees. The H of the wordmark uses the same idea

# --- The mark: 240 x 320. Unit u = 20
def poly(points): return "M" + "L".join("%.2f %.2f" % p for p in points) + "Z"

def turned(points, cx=120, cy=134, a=-ANGLE):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return [(cx + x * c - y * s, cy + x * s + y * c) for x, y in points]

RAIL, RUNG = 25, 21
def rung(y): return poly([(70, y), (170, y), (170, y + RUNG), (70, y + RUNG)])
LADDER = [  # four even places for a rung. The sword has left the second one
    poly([(70 - RAIL, RAIL), (70, 0), (70, 320), (70 - RAIL, 320 - RAIL)]),        # rails, cut like chisels
    poly([(170, 0), (170 + RAIL, RAIL), (170 + RAIL, 320 - RAIL), (170, 320)]),
    rung(37), rung(187), rung(262)]
B, G = 13, 32  # half the width of the blade, half the length of the guard
def sword(g=0.0):
    """The outline, or with g the gap cut around it."""
    q = lambda x, y: (x, y)
    return [q(156 + g * 2, 0), q(116 + g * .6, -B - g), q(-6 + g, -B - g), q(-6 + g, -G - g), q(-26 - g, -G - g), q(-26 - g, -9 - g),
            q(-100, -9 - g), q(-112, -19 - g), q(-131 - g * 1.4, 0), q(-112, 19 + g), q(-100, 9 + g), q(-26 - g, 9 + g), q(-26 - g, G + g), q(-6 + g, G + g), q(-6 + g, B + g), q(116 + g * .6, B + g)]

count = 0
def mark(ladder, blade, gap=9, at=""):
    global count; count += 1
    return (f'<g {at}><mask id="m{count}" maskUnits="userSpaceOnUse" x="-60" y="-20" width="360" height="360"><rect x="-60" y="-20" width="360" height="360" fill="#fff"/>'
            f'<path d="{poly(turned(sword(gap)))}" fill="#000"/></mask><path mask="url(#m{count})" fill="{ladder}" d="{"".join(LADDER)}"/>'
            f'<path fill="{blade}" d="{poly(turned(sword()))}"/></g>')

# --- The wordmark: Cinzel, with a rung slipped in the H
font = instantiateVariableFont(TTFont(os.path.join(HERE, "../../assets/fonts/Cinzel.ttf")), {"wght": 800})
glyphs, cmap, hmtx = font.getGlyphSet(), font.getBestCmap(), font["hmtx"]
CAP = font["OS/2"].sCapHeight

def slipped_h():
    pen = DecomposingRecordingPen(glyphs); glyphs[cmap[ord("H")]].draw(pen)
    return pen.value

def letter(ch):
    pen = SVGPathPen(glyphs, lambda v: "%.1f" % v)
    if ch == "H":
        ops = slipped_h()
        pts = [p for _, a in ops for p in a]
        mid = [p for p in pts if CAP * .3 < p[1] < CAP * .72]
        xs = sorted({p[0] for p in mid}); half = (xs[0] + xs[-1]) / 2
        lift = CAP * .11
        level = sum(p[1] for p in mid) / len(mid); fat = CAP * .022
        def move(p): return (p[0], p[1] + (lift if p[0] > half else -lift) + (fat if p[1] > level else -fat)) if p in mid else p
        for op, a in ops: getattr(pen, op)(*[move(p) for p in a])
    else: glyphs[cmap[ord(ch)]].draw(pen)
    return pen.getCommands(), hmtx[cmap[ord(ch)]][0]

def word(text, size, color, x=0, y=0, track=.06, anchor="start"):
    k = size / CAP; parts = []; w = 0
    for ch in text:
        if ch == " ": w += CAP * .42; continue
        d, adv = letter(ch); parts.append(f'<path transform="translate({w:.1f} 0)" d="{d}"/>'); w += adv + CAP * track
    w = (w - CAP * track) * k
    x -= {"start": 0, "middle": w / 2, "end": w}[anchor]
    return f'<g fill="{color}" transform="translate({x:.2f} {y:.2f}) scale({k:.5f} {-k:.5f})">{"".join(parts)}</g>', w

def svg(w, h, body, back=None):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:.0f} {h:.0f}">' + (f'<rect width="{w:.0f}" height="{h:.0f}" fill="{back}"/>' if back else "") + body + "</svg>"

def stacked(l, b, t):
    top, w1 = word("CHAOS", 96, t); low, w2 = word("LADDER", 96, t)
    w = max(w1, w2); wide = w + 80
    k = w1 / w2 if w1 < w2 else 1  # both lines equally wide
    a, _ = word("CHAOS", 96 / k, t, wide / 2, 470 + 96 / k, anchor="middle"); c, _ = word("LADDER", 96, t, wide / 2, 470 + 96 / k + 36 + 96, anchor="middle")
    return wide, 470 + 96 / k + 36 + 96 + 40, mark(l, b, at=f'transform="translate({wide / 2 - 144:.1f} 40) scale(1.2)"') + a + c

def lettering(t):
    """The two lines of the stacked logo without the mark."""
    _, w1 = word("CHAOS", 96, t); _, w = word("LADDER", 96, t); k = w1 / w
    a, _ = word("CHAOS", 96 / k, t, w / 2 + 10, 10 + 96 / k, anchor="middle"); c, _ = word("LADDER", 96, t, w / 2 + 10, 10 + 96 / k + 132, anchor="middle")
    return w + 20, 96 / k + 152, a + c

def wide_logo(l, b, t):
    a, w = word("CHAOS LADDER", 110, t, 330, 215)
    return 330 + w + 40, 320, mark(l, b, at='transform="translate(20 20) scale(.875)"') + a

def icon(rounded=True):
    r = 112 if rounded else 0
    return (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512"><defs><linearGradient id="s" x1="0" y1="0" x2="0" y2="1"><stop stop-color="#2A2836"/><stop offset="1" stop-color="{STONE}"/></linearGradient></defs>'
            f'<rect width="512" height="512" rx="{r}" fill="url(#s)"/>' + mark(GOLD, BLADE, at='transform="translate(82.8 26.5) scale(1.434)"') + "</svg>")

SETS = {"color": (GOLD, BLADE, GOLD), "white": ("#fff",) * 3, "ink": (INK,) * 3, "on-light": (INK, BLADE, INK)}
if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    def save(name, text): open(os.path.join(OUT, name + ".svg"), "w", encoding="utf8", newline="\n").write(text)
    for name, (l, b, t) in SETS.items():
        save(f"mark-{name}", svg(280, 320, mark(l, b, at='transform="translate(16 0)"')))
        for kind, f in (("stacked", stacked), ("wide", wide_logo)):
            w, h, body = f(l, b, t); save(f"{kind}-{name}", svg(w, h, body))
        w, h, body = lettering(t); save(f"lettering-{name}", svg(w, h, body))
        b2, w = word("CHAOS LADDER", 100, t, 10, 110); save(f"wordmark-{name}", svg(w + 20, 120, b2))
    save("app-icon", icon()); save("app-icon-square", icon(False))
