"""Nothing but the game itself may be in its download. python release/check.py <folder of the build>
Every file in the .pck has to come from a file of the game that is committed in git, and from a folder
that belongs in a download. Anything else, whatever it is called, stops the release."""
import os, re, struct, subprocess, sys

HOME = ("scripts/", "shaders/", "assets/", "main.tscn", "project.godot")
MADE = (".godot/uid_cache.bin", ".godot/global_script_class_cache.cfg", "project.binary")   # written by Godot for every export
BESIDE = {"Chaos Ladder.exe", "Chaos Ladder.pck", "READ ME.txt", "CREDITS.txt", "LICENSES.txt"}

def inside(pck):
    with open(pck, "rb") as f:
        assert f.read(4) == b"GDPC", "not a pck"
        version = struct.unpack("<4I", f.read(16))[0]
        flags = struct.unpack("<I", f.read(4))[0]
        assert version in (3, 4) and not flags & 1, "a pck of a new kind: teach this script to read it"
        f.seek(struct.unpack("<2Q", f.read(16))[1])
        names = []
        for _ in range(struct.unpack("<I", f.read(4))[0]):
            names.append(f.read(struct.unpack("<I", f.read(4))[0]).rstrip(b"\0").decode().removeprefix("res://"))
            f.read(8 + 8 + 16 + 4)
        return names

def strangers(names, known):
    """Files that do not come from a committed file of the game."""
    ours = {k for k in known if k.startswith(HOME)}
    stems = {os.path.basename(k) for k in ours}
    out = []
    for n in names:
        if n in MADE: continue
        plain = re.sub(r"\.(remap|import)$", "", n)
        plain = re.sub(r"\.gdc$", ".gd", plain)
        if plain in ours: continue
        m = re.match(r"\.godot/(?:imported|exported/\d+)/(?:export-[0-9a-f]{32}-)?(.+)$", n)
        if m:
            name = re.sub(r"-[0-9a-f]{32}.*$", "", m.group(1))
            if name in stems or any(name.rsplit(".", 1)[0] == s.rsplit(".", 1)[0] for s in stems): continue
        out.append(n)
    return out

if __name__ == "__main__":
    folder = sys.argv[1]
    git = lambda *a: subprocess.run(["git", *a], capture_output=True, text=True, check=True).stdout
    known = set(git("-c", "core.quotepath=off", "ls-files").splitlines())
    wrong = []
    if "--any-state" not in sys.argv:
        loose = [l for l in git("status", "--porcelain").splitlines() if l[3:].strip('"').startswith(HOME)]
        if loose: wrong.append("The game has changes that are not committed: " + ", ".join(l[3:] for l in loose[:8]))
    names = inside(os.path.join(folder, "Chaos Ladder.pck"))
    odd = strangers(names, known)
    if odd: wrong.append("Files that are not the game's: " + ", ".join(odd[:12]))
    if len(names) < 100: wrong.append("Only %d files" % len(names))
    beside = set(os.listdir(folder)) - BESIDE
    if beside: wrong.append("Beside the game: " + ", ".join(sorted(beside)))
    for w in wrong: print("STOPPED. " + w)
    if not wrong: print("Only the game: %d files, all from committed files" % len(names))
    sys.exit(bool(wrong))
