"""Makes every sound effect from the CC0 recordings in sounds/source.
Usage: python build.py [folder with the unpacked packs, or -] [names]   (the folder is only needed for recordings not in source/ yet)
Without names everything is made anew.

A sound has a few variants, so that it never repeats exactly. A variant is a list of layers:
(recording, loudness, pitch, delay in seconds). Recordings are trimmed to their first audible moment.
"""
import os, sys, glob, shutil
import numpy as np, soundfile as sf
from scipy.signal import resample_poly, butter, sosfilt

HERE = os.path.dirname(os.path.abspath(__file__)); SRC = HERE + "/source"; OUT = HERE + "/../assets/sounds"; RATE = 44100
PACKS = sys.argv[1] if len(sys.argv) > 1 and sys.argv[1] != "-" else None; ONLY = sys.argv[2:]

def L(*layers): return list(layers)
SOUNDS = {  # id: (loudness in dB, [variants])
 # --- your blade ---
 "swing": (-23, [L(("swish-%d" % a, 1, .62, 0), ("sword.%d" % b, .28, .9, 0)) for a, b in ((1, 2), (9, 3), (3, 4), (4, 7))]),
 "heavy": (-20, [L(("swish-1", 1, .4, 0), ("air_03", .5, .7, 0), ("sword.%d" % b, .3, .65, 0)) for b in (1, 3, 7)]),
 "hit": (-17, [L((a, 1, 1, 0), (b, .5, 1.1, 0), ("wood_hit_02", .7, .8, 0)) for a, b in (("hit_01", "blade_01"), ("wood_hit_01", "blade_03"), ("hit_01", "sword.6"), ("creature_misc_01", "blade_02"))]),
 "crit": (-14, [L(("hit_01", 1, .75, 0), (b, .6, 1, 0), ("wood_hit_02", 1, .55, 0), ("glass_04", .3, 1.2, .01)) for b in ("sword.5", "sword.8", "sword_clash.2")]),
 "parry": (-13, [L((a, 1, 1, 0), (b, .5, 1.5, .012), ("metal_hit_01", .8, 1.3, 0)) for a, b in (("sword_clash.1", "sword_clash.9"), ("sword_clash.10", "sword_clash.3"), ("sword_clash.9", "sword_clash.1"))]),
 "block": (-17, [L((a, 1, .8, 0), ("wood_hit_03", .7, .8, 0)) for a in ("sword_clash.4", "sword_clash.7", "metal_hit_01")]),
 "dash": (-22, [L(("air_03", 1, 1.1, 0), ("swish-9", .8, .5, 0)), L(("air_03", 1, .95, 0), ("swish-3", .8, .55, 0))]),
 "hurt": (-15, [L(("hurt_04", .8, 1, 0), ("hit_01", 1, .7, 0)), L(("hurt_05", .6, .9, 0), ("hit_01", 1, .65, 0)), L(("grunt_03", .5, 1, 0), ("wood_hit_01", 1, .8, 0))]),
 # --- moving ---
 "step": (-33, [L((a, 1, p, 0)) for a, p in (("footstep_01", 1), ("footstep_02", 1), ("footstep_01", .9), ("footstep_02", 1.1))]),
 "jump": (-29, [L(("swish-13", .7, .5, 0), ("footstep_02", 1, 1.2, 0)), L(("swish-12", .7, .5, 0), ("footstep_01", 1, 1.2, 0))]),
 "land": (-26, [L(("footstep_wood_01", 1, .9, 0), ("footstep_01", .8, .8, 0)), L(("footstep_wood_02", 1, .8, 0), ("footstep_02", .8, .8, 0))]),
 "chain": (-32, [L(("chain_01", 1, 1, 0)), L(("chain_02", 1, 1, 0))]),
 # --- magic ---
 "cast": (-19, [L(("spell_01", 1, 1, 0), ("air_03", .3, 1, 0)), L(("spell_02", 1, .8, 0), ("spell_01", .5, 1.2, 0))]),
 "fire": (-18, [L(("spell_fire_0%d" % i, 1, 1, 0)) for i in (2, 6, 4)]),
 "boom": (-12, [L(("stones_0%d" % i, .6, .7, 0), ("spell_fire_07", 1, .7, 0), ("wood_hit_02", 1.2, .4, 0)) for i in (1, 2, 3)]),
 "ice": (-17, [L(("glass_05", 1, 1, 0), ("glass_02", .5, 1.3, .03)), L(("glass_06", 1, .9, 0), ("glass_03", .5, 1.4, .02))]),
 "zap": (-17, [L(("misc_27", .8, .8, 0), ("alien_06", .7, .6, 0), ("bug_03", .5, 1.3, .02)), L(("misc_26", .8, .7, 0), ("alien_05", .7, .8, 0))]),
 "thunder": (-13, [L(("thunder_01", 1, 1.6, 0), ("alien_06", .5, .5, 0))]),
 # --- enemies ---
 "die": (-19, [L(("creature_hurt_02", 1, .8, 0), ("stones_04", .5, 1, .05)), L(("hurt_03", 1, .7, 0), ("creature_slime_02", .5, 1, .04)), L(("creature_hurt_01", 1, 1, 0), ("wood_04", .5, .8, .05))]),
 "warn": (-23, [L(("metal_hit_01", .8, 2.2, 0), ("glass_01", .5, 1.6, 0))]),
 "glint": (-19, [L(("item_gem_01", 1, 2.1, 0), ("sword_clash.9", .25, 1.9, 0)), L(("item_gem_01", 1, 2.25, 0), ("sword_clash.1", .25, 1.9, 0))]),   # now is the time to parry
 "v_husk": (-25, [L((a, 1, 1, 0)) for a in ("creature_monster_03", "creature_monster_04", "grunt_04")]),
 "v_skitter": (-26, [L((a, 1, 1.1, 0)) for a in ("bug_02", "bug_04", "monster_02")]),
 "v_hexer": (-26, [L((a, 1, .9, 0)) for a in ("alien_02", "alien_03", "weird_01")]),
 "v_wisp": (-27, [L((a, 1, 1.3, 0)) for a in ("cute_04", "cute_05")]),
 "v_brute": (-21, [L((a, 1, .85, 0)) for a in ("troll_01", "grunt_02", "troll_02")]),
 "v_bulwark": (-24, [L((a, 1, .8, 0), ("metal_05", .3, .8, 0)) for a in ("grunt_05", "troll_03")]),
 "v_oracle": (-24, [L((a, 1, .7, 0)) for a in ("alien_03", "monster_01")]),
 "v_mimic": (-20, [L(("eat_01", 1, .8, 0), ("creature_roar_02", 1, 1.2, .05))]),
 "v_thief": (-23, [L((a, 1, 1.2, 0)) for a in ("cute_01", "cute_08", "cute_07")]),
 "v_heron": (-25, [L((a, 1, p, 0)) for a, p in (("alien_05", 1.2), ("alien_06", 1.3))]),
 "v_toad": (-20, [L((a, 1, p, 0)) for a, p in (("burp_01", .8), ("burp_02", .75))]),
 "v_jar": (-23, [L((a, 1, .7, 0), ("glass_01", .5, .7, 0)) for a in ("burble_01", "ooh")]),
 "v_jarling": (-27, [L((a, 1, 1.35, 0)) for a in ("cute_02", "cute_03", "cute_06")]),
 "v_crane": (-26, [L((a, 1, 1.2, 0)) for a in ("book_01", "book_03")]),
 "v_digger": (-22, [L((a, 1, .8, 0), ("stones_01", .4, .9, 0)) for a in ("nose", "grunt_01")]),
 "v_dancer": (-25, [L((a, 1, 1.1, 0), ("metal_02", .3, 1.6, 0)) for a in ("ooh", "cute_09")]),
 "v_crab": (-24, [L((a, 1, .7, 0), ("metal_03", .5, .8, 0)) for a in ("bug_01", "bug_03")]),
 "v_scarecrow": (-24, [L((a, 1, .8, 0), ("item_wood_01", .4, .8, 0)) for a in ("cough_01", "cough_03")]),
 "v_chanter": (-24, [L((a, 1, .6, 0), ("metal_hit_01", .15, 1.8, 0)) for a in ("ooh", "breath")]),
 "v_watchstone": (-24, [L((a, 1, .6, 0), ("stones_03", .5, .7, 0)) for a in ("weird_03", "weird_04")]),
 "v_boss": (-15, [L((a, 1, .8, 0), (b, .8, .9, 0)) for a, b in (("creature_roar_01", "roar_02"), ("creature_roar_03", "monster_04"), ("roar_02", "creature_roar_02"))]),
 "slam": (-13, [L(("door_03", 1, .6, 0), ("stones_04", .6, .7, .01)), L(("door_03", 1, .5, 0), ("stones_01", .5, .8, .01))]),
 # --- things ---
 "pickup": (-22, [L(("item_misc_02", 1, 1, 0), ("item_gem_01", .6, 1.5, .03)), L(("items_01", .8, 1, 0), ("item_gem_01", .6, 1.7, .03))]),
 "gold": (-23, [L(("item_coins_0%d" % i, 1, 1, 0)) for i in (1, 2, 3)]),
 "relic": (-19, [L(("item_gem_01", 1, 1, 0), ("item_gem_01", .8, 1.26, .08), ("item_gem_01", .8, 1.5, .16), ("spell_01", .3, 1.2, 0))]),
 "drink": (-21, [L(("burble_02", 1, 1.2, 0), ("glass_01", .5, 1.3, 0))]),
 "chest": (-19, [L(("lock_01", .7, 1, 0), ("wood_01", 1, .8, .1), ("item_coins_03", .6, 1, .28))]),
 "door": (-25, [L(("stones_03", 1, .6, 0), ("door_05", .4, .7, 0)), L(("stones_02", 1, .55, 0), ("door_02", .4, .7, 0))]),
 "lock": (-15, [L(("door_03", 1, .7, 0), ("chain_03", .8, .8, .02), ("lock_02", 1, .8, .2))]),
 "anvil": (-16, [L(("metal_hit_01", 1, 1.1, 0), ("sword_clash.8", .4, .8, 0)), L(("metal_hit_01", 1, 1.3, 0), ("sword_clash.5", .4, .7, 0))]),
 "page": (-24, [L(("book_02", 1, 1, 0)), L(("book_04", 1, 1, 0))]),
 "tick": (-30, [L(("switch_01", 1, 1.2, 0))]),
 "click": (-25, [L(("switch_02", 1, 1, 0), ("wood_02", .4, 1.2, 0))]),
 "deny": (-22, [L(("wood_03", 1, .7, 0), ("wood_03", .9, .55, .09))]),
 "clear": (-15, [L(("item_gem_01", 1, .75, 0), ("item_gem_01", 1, 1, .11), ("item_gem_01", 1, 1.125, .22), ("item_gem_01", 1.2, 1.5, .33), ("lock_open_01", .5, .8, 0), ("spell_01", .5, .8, .3))]),
 "level": (-16, [L(("item_gem_01", 1, 1, 0), ("item_gem_01", 1, 1.26, .07), ("item_gem_01", 1, 1.5, .14), ("item_gem_01", 1.1, 2, .21), ("spell_02", .4, 1, .15))]),
 "omen": (-14, [L(("thunder_01", 1, 1.1, 0), ("metal_hit_01", .8, .4, .1), ("weird_05", .7, .6, .2))]),
}

_have = {}
def load(name):
    if name in _have: return _have[name]
    hit = glob.glob(f"{SRC}/{name}.*")
    if not hit:
        hit = [f for f in glob.glob(PACKS + "/**/*.*", recursive=True) if os.path.basename(f).replace("sfx100v2_", "").rsplit(".", 1)[0] == name and "__MACOSX" not in f and f.lower().endswith((".ogg", ".wav"))]
        # Two packs share some names (misc, monster ...). The one named sfx100v2 wins, then the first.
        hit.sort(key=lambda f: "sfx100v2" not in f)
        shutil.copy(hit[0], f"{SRC}/{name}.{hit[0].rsplit('.', 1)[1].lower()}")
    x, r = sf.read(hit[0], always_2d=True); x = x.mean(axis=1)
    if r != RATE: x = resample_poly(x, RATE, r)
    a = np.abs(x); on = np.argmax(a > a.max() * .06); end = len(a) - np.argmax(a[::-1] > a.max() * .01)
    x = x[max(0, on - 60):end] / a.max()
    x[:40] *= np.linspace(0, 1, min(40, len(x))); x[-200:] *= np.linspace(1, 0, len(x[-200:]))
    _have[name] = x; return x

def pitched(x, p): return x if p == 1 else np.interp(np.arange(0, len(x) - 1, p), np.arange(len(x)), x)

if __name__ == "__main__":
    os.makedirs(SRC, exist_ok=True); os.makedirs(OUT, exist_ok=True)
    for f in glob.glob(OUT + "/*.ogg"):
        if not ONLY or os.path.basename(f).rsplit("_", 1)[0] in ONLY: os.remove(f)
    low = butter(2, 45, "high", fs=RATE, output="sos")
    for name, (loud, variants) in SOUNDS.items():
        if ONLY and name not in ONLY: continue
        for i, layers in enumerate(variants):
            parts = [(pitched(load(n), p) * g, int(d * RATE)) for n, g, p, d in layers]
            y = np.zeros(max(len(x) + d for x, d in parts))
            for x, d in parts: y[d:d + len(x)] += x
            y = sosfilt(low, y)
            k = int(.05 * RATE); power = np.sqrt(np.convolve(y ** 2, np.ones(k) / k, "same").max())  # loudness of its loudest moment
            y *= 10 ** (loud / 20) * 1.9 / (power + 1e-9)
            m = np.abs(y).max(); y = np.tanh(y * 1.1) * .82 if m > .8 else y
            sf.write(f"{OUT}/{name}_{i}.ogg", y.astype(np.float32), RATE, format="OGG", subtype="VORBIS")
    print(len(SOUNDS), "sounds,", sum(len(v) for _, v in SOUNDS.values()), "files, peak", max(np.abs(sf.read(f)[0]).max() for f in glob.glob(OUT + "/*.ogg")).round(2))
