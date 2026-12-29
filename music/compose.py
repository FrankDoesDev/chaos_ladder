"""The soundtrack of Chaos Ladder: written, played and mixed by this script. Nothing is sampled.
Usage: python compose.py [song ...]     Needs numpy, scipy, soundfile.

Every song has two layers of equal length that loop together: "calm" for exploring, and "fight",
which the game fades in on top when a room locks. Melodies are scale degrees of a minor key on a
grid: 8 is the root an octave up, # raises a note, - holds it, . is silence. One bar per |.
"""
import os, sys, zlib
import numpy as np, soundfile as sf
from scipy.signal import butter, sosfilt

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/music")
MINOR = [0, 2, 3, 5, 7, 8, 10]

def semis(token):
    d = int(token.rstrip("#")) - 1
    return 12 * (d // 7) + MINOR[d % 7] + token.count("#")

def freq(note): return 440.0 * 2 ** ((note - 69) / 12)

# --- Voices. Edges are rounded off (polyBLEP), so high notes stay clean ---

def blep(ph, dt):
    out = np.zeros_like(ph)
    a = ph < dt; t = ph[a] / dt[a]; out[a] = 2 * t - t * t - 1
    b = ph > 1 - dt; t = (ph[b] - 1) / dt[b]; out[b] = t * t + 2 * t + 1
    return out

def phase(f, n, vib=0.0, start=0.0):
    t = np.arange(n) / RATE
    dt = f * (1 + vib * np.sin(2 * np.pi * 5.8 * t) * np.clip((t - .16) * 5, 0, 1)) / RATE
    return (start + np.cumsum(dt)) % 1, dt

def saw(f, n, start=0.0):
    ph, dt = phase(f, n, 0, start); return 2 * ph - 1 - blep(ph, dt)

def pulse(f, n, duty=.25, vib=0.0):
    ph, dt = phase(f, n, vib)
    return np.where(ph < duty, 1.0, -1.0) + blep(ph, dt) - blep((ph - duty) % 1, dt) + (1 - 2 * duty)

def triangle(f, n):  # sixteen steps, like the old consoles
    ph, _ = phase(f, n); return np.round((4 * np.abs(ph - .5) - 1) * 7.5) / 7.5

def shape(n, attack=.003, fall=0.0, release=.02):
    t = np.arange(n) / RATE
    return np.minimum(1, t / attack) * np.exp(-fall * t) * np.clip((n / RATE - t) / release, 0, 1)

def filt(x, kind, hz, order=2): return sosfilt(butter(order, hz, kind, fs=RATE, output="sos"), x, axis=0)

# --- A song ---

class Song:
    def __init__(s, name, bpm, root, bars):
        s.name, s.beat, s.root, s.bars = name, 60 / bpm, root, bars
        s.n = int(round(bars * 4 * s.beat * RATE))
        s.rng = np.random.default_rng(zlib.crc32(name.encode()))
        s.tracks = {k: np.zeros((s.n, 2)) for k in ("arp", "low", "tick", "pad", "soft", "guitar", "bass", "drums", "lead")}
        s.up = 0
        s.drum = s.make_drums()

    def put(s, track, x, at, gain=1.0, pan=0.0):
        """Adds a sound at a beat. What rings past the end comes back at the start: loops have no seam."""
        i = (int(round(at * s.beat * RATE)) + np.arange(len(x))) % s.n
        s.tracks[track][i, 0] += x * gain * np.sqrt((1 - pan) / 2) * 1.414
        s.tracks[track][i, 1] += x * gain * np.sqrt((1 + pan) / 2) * 1.414

    def length(s, beats): return int(beats * s.beat * RATE)

    def make_drums(s):
        t = lambda sec: np.arange(int(sec * RATE)) / RATE
        def hiss(sec, hz):  # noise held for a few samples: the chip's noise channel
            n = int(sec * RATE); k = max(1, int(RATE / hz)); return np.repeat(s.rng.choice([-1., 1.], n // k + 1), k)[:n]
        k = t(.17); kick = np.sin(2 * np.pi * np.cumsum(48 + 190 * np.exp(-k * 48)) / RATE) * np.exp(-k * 17) + .3 * hiss(.17, 14000) * np.exp(-k * 320)
        q = t(.22); snare = .62 * hiss(.22, 15000) * np.exp(-q * 17) + .75 * np.sin(2 * np.pi * np.cumsum(185 + 120 * np.exp(-q * 60)) / RATE) * np.exp(-q * 22)
        h = t(.05); hat = filt(hiss(.05, 30000), "high", 7000) * np.exp(-h * 75)
        r = t(.3); ride = filt(hiss(.3, 40000), "high", 6000) * np.exp(-r * 14)
        c = t(1.6); crash = filt(hiss(1.6, 24000), "high", 3500) * np.exp(-c * 2.8)
        def tom(f): x = t(.24); return np.sin(2 * np.pi * np.cumsum(f * (1 + .9 * np.exp(-x * 28))) / RATE) * np.exp(-x * 12)
        return dict(kick=kick, snare=snare, hat=hat, ride=ride, crash=crash, tom1=tom(170), tom2=tom(125), tom3=tom(88))

    # Harmony: chords are roots as scale degrees. "5#" is the major fifth chord of a minor key.
    def chord(s, c):
        d = int(c[0]); return [semis(str(d)), semis(str(d + 2) + ("#" if c.endswith("#") else "")), semis(str(d + 4))]

    def notes(s, line):
        """[(beat, length, token)] of a melody written on a grid."""
        out = []
        for b, bar in enumerate(line.split("|")):
            cells = bar.split(); step = 4 / len(cells)
            for i, c in enumerate(cells):
                if c == "-": out[-1][1] += step
                elif c != ".": out.append([b * 4 + i * step, step, c])
        return out

    def lead(s, bar, line, harmony=0, octave=5, track="lead", gain=.3, duty=.25):
        for at, beats, tok in s.notes(line):
            voices = [(tok, 1.0, -.12 if harmony else 0)]
            if harmony:  # the second guitar, a third away, as twin leads do
                d = int(tok.rstrip("#")) + harmony
                voices.append((str(d) + ("#" if d % 7 == 0 and "#" in s.now(bar + at / 4) else ""), .72, .34))
            for v, g, pan in voices:
                n = s.length(beats * .96); f = freq(12 * octave + s.root + s.up + semis(v) - 12)
                x = (pulse(f, n, duty, .006) + .55 * pulse(f * 1.004, n, .5, .006)) * shape(n, .004, .9, .03)
                s.put(track, x, bar * 4 + at, gain * g, pan)
                for e, eg in ((.75, .26), (1.5, .11)): s.put(track, x, bar * 4 + at + e, gain * g * eg, .55 if e < 1 else -.55)

    def now(s, bar): return s.chords[int(bar) % len(s.chords)]

    def strum(s, at, beats, chord, mute=False, gain=1.0):
        n = s.length(beats * (.8 if mute else .98)); base = 36 + s.root + s.up + s.chord(chord)[0]
        while base > 47: base -= 12
        for side in (-1, 1):
            f = freq(base) * (1 + side * .0016); x = np.zeros(n)
            for k, g in ((1, 1.), (1.4983, .8), (2, .55)): x += g * saw(f * k, n, s.rng.random()) + .35 * g * pulse(f * k * 1.002, n, .5)
            s.put("guitar", x * shape(n, .002, 17 if mute else .7, .012), at, gain * (.8 if mute else .7), side * .85)

    def riff(s, bar, count, style):
        """Rhythm guitars and bass, one chord a bar."""
        for b in range(bar, bar + count):
            c = s.now(b); at = b * 4
            grid = {"gallop": "x.xxx.xxx.xxx.xx", "open": "O.....O.....O...", "drive": "O.xxx.xxO.xxx.xx", "storm": "xxxxxxxxxxxxxxxx", "stab": "O..xO..xO.xxxxxx"}[style]
            for i, ch in enumerate(grid):
                if ch == ".": continue
                hold = 1
                while ch == "O" and i + hold < 16 and grid[i + hold] == ".": hold += 1
                s.strum(at + i / 4, hold / 4, c, ch == "x", 1.0 if i % 4 == 0 else .82)
            for i in range(8):
                f = freq(24 + s.root + s.up + s.chord(c)[0] + (12 if i % 4 == 3 else 0)); f = f if f > 38 else f * 2
                n = s.length(.46); s.put("bass", (triangle(f, n) + .35 * pulse(f, n, .5)) * shape(n, .002, 3), at + i / 2, .55)

    def beat_(s, bar, count, style, fill=True, crash=True):
        if crash: s.put("drums", s.drum["crash"], bar * 4, .4, -.3); s.put("drums", s.drum["crash"], bar * 4, .3, .4)
        for b in range(bar, bar + count):
            last = fill and b == bar + count - 1
            kicks = {"gallop": "x.xx..xxx.xx..xx", "double": "xxxxxxxxxxxxxxxx", "blast": "x.x.x.x.x.x.x.x.", "half": "x.....x.x.x....."}[style]
            snares = {"blast": "..x...x...x...x.", "half": "........x......."}.get(style, "....x.......x...")
            for i in range(16):
                at = b * 4 + i / 4
                if last and i >= 8:
                    s.put("drums", s.drum[["snare", "tom1", "tom2", "tom3"][(i - 8) // 2]], at, .75, [0, -.4, 0, .4][(i - 8) // 2])
                    if i % 2 == 0: s.put("drums", s.drum["kick"], at, .6)
                    continue
                if kicks[i] == "x": s.put("drums", s.drum["kick"], at, .95 if i % 4 == 0 else .7)
                if snares[i] == "x": s.put("drums", s.drum["snare"], at, .85)
                if i % 4 == 0 and style in ("double", "half"): s.put("drums", s.drum["ride"], at, .3, .3)
                elif i % 2 == 0: s.put("drums", s.drum["hat"], at, .3, .3)

    def solo(s, bar, count):
        """Fast broken chords, then a run into the next bar."""
        for b in range(bar, bar + count):
            c = s.now(b); tri = s.chord(c); d = int(c[0]); high = 60 + s.root + s.up - 12
            tones = [t + 12 * o for o in (0, 1, 2) for t in tri]
            while tones[0] > 7: tones = [t - 12 for t in tones]
            if (b - bar) % 4 == 3:
                run = [semis(str(d + 14 - i) + ("#" if (d + 14 - i) % 7 == 0 and "#" in c else "")) for i in range(8)]
                line = run + [run[i] for i in (7, 5, 6, 4, 5, 3, 4, 2)]
            elif (b - bar) % 2: line = [tones[i] for i in (8, 7, 6, 7, 6, 5, 6, 5, 4, 5, 4, 3, 4, 3, 2, 3)]
            else: line = [tones[i] for i in (0, 1, 2, 3, 2, 3, 4, 5, 4, 5, 6, 7, 6, 7, 8, 7)]
            for i, note in enumerate(line):
                n = s.length(.245); f = freq(high + 12 + note)
                x = (pulse(f, n, .25) + .5 * pulse(f * 1.004, n, .5)) * shape(n, .002, 5, .01)
                s.put("lead", x, b * 4 + i / 4, .25, .1); s.put("lead", x, b * 4 + i / 4 + .75, .06, -.6)

    def calm(s, bar, count, melody=None, busy=1):
        """The layer without guitars: arpeggio, soft bass, a light beat."""
        for b in range(bar, bar + count):
            c = s.now(b); tri = s.chord(c); up = tri + [tri[0] + 12]
            for i in range(16):
                note = up[(0, 1, 2, 3, 2, 1, 2, 3)[i % 8]] + (12 if i >= 8 and b % 2 else 0)
                n = s.length(.22); x = pulse(freq(48 + s.root + s.up + note), n, .125) * shape(n, .002, 9, .01)
                s.put("arp", x, b * 4 + i / 4, .19, -.45 if i % 2 else .45); s.put("arp", x, b * 4 + i / 4 + .75, .06, .5 if i % 2 else -.5)
            for at, beats in ((0, 1.5), (1.5, 1), (2.5, 1.5)):
                f = freq(24 + s.root + s.up + tri[0]); f = f if f > 38 else f * 2
                n = s.length(beats * .94); s.put("low", triangle(f, n) * shape(n, .004, 1.2), b * 4 + at, .5)
            n = s.length(4)
            for t, pan in zip(tri, (-.5, 0, .5)):
                x = .5 * (pulse(freq(48 + s.root + s.up + t), n, .5) + pulse(freq(48 + s.root + s.up + t) * 1.006, n, .5)) * shape(n, .25, .1, .2)
                s.put("pad", x, b * 4, .07, pan)
            if busy:
                for i in range(8): s.put("tick", s.drum["hat"], b * 4 + i / 2, .16 if i % 2 else .09, .3)
                s.put("tick", s.drum["kick"], b * 4, .45); s.put("tick", s.drum["kick"], b * 4 + 2.5, .3); s.put("tick", s.drum["snare"], b * 4 + 2, .2)
        if melody: s.lead(bar, melody, 0, 4, "soft", .15, .5)

    def finish(s):
        def ring(x, *steps):  # filters start "in the middle of the loop", for a clean seam
            y = np.concatenate([x[-RATE:], x])
            for st in steps: y = st(y)
            return y[RATE:]
        t = s.tracks
        t["guitar"] = ring(t["guitar"], lambda y: filt(y, "high", 95), lambda y: np.tanh(y * 1.7), lambda y: filt(y, "low", 4600, 3), lambda y: y + .6 * filt(filt(y, "high", 1500), "low", 3400), lambda y: filt(y, "high", 80))
        t["pad"] = ring(t["pad"], lambda y: filt(y, "low", 1800))
        t["soft"] = ring(t["soft"], lambda y: filt(y, "low", 3800))
        t["lead"] = ring(t["lead"], lambda y: filt(y, "low", 9000), lambda y: filt(y, "high", 180))
        calm = t["arp"] + t["low"] + t["tick"] + t["pad"] + t["soft"]
        fight = .60 * t["guitar"] + .85 * t["bass"] + .85 * t["drums"] + .9 * t["lead"]
        return calm, fight

def write(name, x):
    os.makedirs(OUT, exist_ok=True)
    with sf.SoundFile(os.path.join(OUT, name + ".ogg"), "w", RATE, 2, format="OGG", subtype="VORBIS", compression_level=.6) as f:
        for i in range(0, len(x), 8192): f.write(x[i:i + 8192].astype(np.float32))

def limit(x, others=None):
    """A gentle limiter: the gain follows the loudest layer sum, and is the same for both layers."""
    whole = x + (others if others is not None else 0); need = np.maximum(1, np.abs(whole).max(axis=1) / .8)
    k = 256; m = len(need) // k + 1; blocks = np.array([need[i * k:(i + 1) * k].max(initial=1) for i in range(m)])
    blocks = np.maximum.reduce([np.roll(blocks, j) for j in range(-3, 4)]); blocks = np.convolve(np.concatenate([blocks[-6:], blocks, blocks[:6]]), np.ones(7) / 7, "same")[6:-6]
    return 1 / np.interp(np.arange(len(x)), np.arange(m) * k + k / 2, blocks)[:, None]

def level(x): return np.sqrt((filt(x, "high", 60) ** 2).mean())

# --- The songs ---

E, A, D, B = 4, -3, 2, -1   # keys, in semitones from C

def title():
    """Every Rung Was a Sword. E minor, then F sharp minor for the last chorus."""
    s = Song("title", 152, E, 64)
    verse = "5 - 8 - 7 8 5 -|3 - 5 - 8 - . .|6 - 8 - 10 9 8 -|9 - 7 - 4 - . .|5 - 8 - 10 9 10 8|12 - 10 - 8 - . .|11 - 10 - 8 - 6 -|9 - - - 7# - - -"
    hook = "8 - - 9 10 - 9 8|10 - - 9 8 - 6 -|7 - - 8 10 - 12 -|11 - 10 9 - - 7 -|12 - - 11 10 - 9 10|13 - - 12 10 - 8 -|"
    one, two = hook + "11 - 10 11 13 - 11 -|12 - - - 14# - - -", hook + "11 - 12 13 14 - 11 -|15 - - - - - - -"
    v, c1, c2, br = "1 1 6 7 1 1 4 5#", "1 6 3 7 1 6 4 5#", "1 6 3 7 1 6 7 1", "6 7 1 1 4 1 5# 5#"
    s.chords = " ".join([c1, v, v, c1, c2, br, c1, c2]).split()
    s.calm(0, 8, None, 0); s.calm(8, 8, verse); s.calm(16, 8, verse); s.calm(24, 8, one); s.calm(32, 8, two); s.calm(40, 8)
    s.riff(0, 8, "open"); s.beat_(0, 8, "half"); s.lead(4, "|".join(one.split("|")[4:]), 0, gain=.22)
    s.riff(8, 8, "gallop"); s.beat_(8, 8, "gallop"); s.lead(8, verse)
    s.riff(16, 8, "gallop"); s.beat_(16, 8, "gallop"); s.lead(16, verse, 2)
    s.riff(24, 16, "drive"); s.beat_(24, 8, "double"); s.beat_(32, 8, "double"); s.lead(24, one, 2); s.lead(32, two, -2)
    s.riff(40, 8, "stab"); s.beat_(40, 8, "gallop"); s.solo(40, 8)
    s.up = 2
    s.calm(48, 8, one); s.calm(56, 8, two); s.riff(48, 16, "drive"); s.beat_(48, 8, "double"); s.beat_(56, 8, "double"); s.lead(48, one, 2); s.lead(56, two, 2)
    return s

def climb_1():
    """Steps of Steel. A minor, galloping."""
    s = Song("climb_1", 172, A, 72)
    verse = "8 . 8 9 10 - 8 -|5 - 8 - 10 9 8 .|7 . 7 8 9 - 7 -|4 - 7 - 9 8 7 .|6 . 6 8 10 - 8 -|10 - 9 - 8 - 6 .|5 - 7# - 9 - 12 -|11 - 9 - 7# - 5 -"
    hook = "10 - 10 9 8 - 6 -|9 - 9 8 7 - 9 -|10 - - 9 8 - 5 -|8 - 9 - 10 - 12 -|13 - 13 12 10 - 8 -|11 - 11 12 11 - 9 -|"
    one, two = hook + "12 - - - 10 - 7 -|9 - 12 - 14# - 12 -", hook + "9 - 12 - 14# - 12 -|15 - - - - - . ."
    v, c1, c2, br = "1 1 7 7 6 6 5# 5#", "6 7 1 1 6 7 3 5#", "6 7 1 1 6 7 5# 1", "4 4 1 1 6 7 5# 5#"
    s.chords = " ".join([v, v, c1, c2, v, br, br, c1, c2]).split()
    for b, m in ((0, None), (8, verse), (16, one), (24, two), (32, None), (40, None), (48, None), (56, one), (64, two)): s.calm(b, 8, m)
    s.riff(0, 16, "gallop"); s.beat_(0, 8, "gallop"); s.beat_(8, 8, "gallop"); s.lead(0, verse); s.lead(8, verse, 2)
    s.riff(16, 16, "drive"); s.beat_(16, 8, "double"); s.beat_(24, 8, "double"); s.lead(16, one, 2); s.lead(24, two, 2)
    s.riff(32, 8, "stab"); s.beat_(32, 8, "half"); s.lead(32, verse, -2, 6, gain=.2)
    s.riff(40, 16, "gallop"); s.beat_(40, 8, "gallop"); s.beat_(48, 8, "double"); s.solo(40, 16)
    s.riff(56, 16, "drive"); s.beat_(56, 8, "double"); s.beat_(64, 8, "double"); s.lead(56, one, 2); s.lead(64, two, 2)
    return s

def climb_2():
    """No Two Floors Alike. D minor, faster."""
    s = Song("climb_2", 184, D, 72)
    verse = "8 10 12 10 - 8 5 -|6 8 10 13 - 10 8 -|8 10 12 10 - 8 5 -|7 9 11 14 - 11 9 -|8 10 12 15 - 12 10 -|13 12 10 8 - 10 8 -|11 - 8 - 6 - 8 -|9 - 7# - 5 - . ."
    hook = "12 - - 10 12 - 15 -|14 - - 11 14 - 13 -|13 - - 10 13 - 12 -|11 - 12 - 11 - 9 -|10 - - 8 10 - 12 -|14 - - 12 10 - 12 -|"
    one, two = hook + "11 - 12 11 9 - 7 -|9 - - - 7# - 9 -", hook + "9 - 12 - 14# - 16 -|15 - - - - - . ."
    v, c1, c2, br = "1 6 1 7 1 6 4 5#", "1 7 6 7 1 3 7 5#", "1 7 6 7 1 3 5# 1", "6 6 7 7 1 5# 1 5#"
    s.chords = " ".join([v, v, c1, c2, br, br, v, c1, c2]).split()
    for b, m in ((0, None), (8, verse), (16, one), (24, two), (32, None), (40, None), (48, verse), (56, one), (64, two)): s.calm(b, 8, m)
    s.riff(0, 16, "drive"); s.beat_(0, 8, "gallop"); s.beat_(8, 8, "gallop"); s.lead(0, verse); s.lead(8, verse, 2)
    s.riff(16, 16, "open"); s.beat_(16, 8, "double"); s.beat_(24, 8, "double"); s.lead(16, one, 2); s.lead(24, two, -2)
    s.riff(32, 16, "gallop"); s.beat_(32, 8, "blast"); s.beat_(40, 8, "double"); s.solo(32, 16)
    s.riff(48, 8, "stab"); s.beat_(48, 8, "half"); s.lead(48, verse, 2, gain=.24)
    s.riff(56, 16, "drive"); s.beat_(56, 8, "double"); s.beat_(64, 8, "double"); s.lead(56, one, 2); s.lead(64, two, 2)
    return s

def boss():
    """It Guards the Way Up. B minor, the fastest."""
    s = Song("boss", 200, B, 72)
    verse = "8 . . 8 . . 9 .|10 . . 9 . 8 . .|8 . . 8 . . 10 .|9 . . 7# . 5 . .|12 . . 12 . . 13 .|12 . . 10 . 8 . .|11 . . 11 . . 13 .|12 - - - 14# - - -"
    one = "15 14# 15 12 10 12 8 -|9 8 9 7# 5 7# 9 -|10 9 10 12 15 - 12 -|14# - 12 - 9 - 7# -|13 12 13 10 8 10 6 -|12 11 12 10 7 10 12 -|11 - 13 - 15 - 13 -|14# - - - 12 - 14# -"
    v, c, br = "1 1 6 5# 1 1 4 5#", "1 5# 1 5# 6 3 4 5#", "1 6 4 5# 1 3 4 5#"
    s.chords = " ".join([v, v, c, c, br, br, v, c, c]).split()
    s.riff(0, 8, "stab"); s.beat_(0, 8, "gallop"); s.lead(0, verse, gain=.2)
    s.riff(8, 8, "storm"); s.beat_(8, 8, "double"); s.lead(8, verse, 2)
    s.riff(16, 16, "drive"); s.beat_(16, 8, "blast"); s.beat_(24, 8, "double"); s.lead(16, one); s.lead(24, one, -2)
    s.riff(32, 16, "gallop"); s.beat_(32, 8, "double"); s.beat_(40, 8, "blast"); s.solo(32, 16)
    s.riff(48, 8, "open"); s.beat_(48, 8, "half"); s.lead(48, verse, 2)
    s.riff(56, 16, "drive"); s.beat_(56, 16, "double"); s.lead(56, one, -2); s.lead(64, one, 2)
    for b in range(0, 72, 8): s.calm(b, 8, None, 0)
    return s

def fallen():
    """You Fell. The title's hook, slow and alone. Plays once."""
    s = Song("fallen", 76, E, 10)
    s.chords = "1 6 3 7 1 6 4 5# 1 1".split()
    for b in range(9):
        tri = s.chord(s.chords[b]); f = freq(36 + s.root + tri[0]); n = s.length(3.9); s.put("low", triangle(f, n) * shape(n, .02, .5, .3), b * 4, .5)
        for i in range(8 if b < 8 else 1):
            n = s.length(1.2 if b < 8 else 4); s.put("arp", pulse(freq(48 + s.root + (tri + [tri[0] + 12])[(0, 1, 2, 3, 2, 1, 2, 1)[i]]), n, .125) * shape(n, .004, 3, .1), b * 4 + i / 2, .2, (-1) ** i * .4)
    s.lead(0, "8 - - 9 10 - 9 8|10 - - 9 8 - 6 -|7 - - 8 10 - 12 -|11 - 10 9 - - 7 -|12 - - 11 10 - 9 10|13 - - 12 10 - 8 -|11 - 10 11 8 - 6 -|9 - - - 7# - - -|8 - - - - - - -", 0, 5, "soft", .2, .5)
    return s

if __name__ == "__main__":
    for name in sys.argv[1:] or ["title", "climb_1", "climb_2", "boss", "fallen"]:
        calm, fight = globals()[name]().finish()
        if name == "fallen":
            calm *= .12 / level(calm); write(name, calm * limit(calm)); continue
        calm *= .085 / level(calm); fight *= .20 / level(fight)
        if name == "boss": both = calm * .8 + fight; write(name, both * limit(both)); continue
        g = limit(calm, fight); write(name + "_calm", calm * limit(calm)); write(name + "_fight", fight * g)
