"""Downloads the drawings named in icons.txt: python icons.py <file with a list of author/name of the whole library>
Icons go to assets/icons, drawings for models to art/pipeline/shapes. Prints the credits."""
import re, sys, os, urllib.request, concurrent.futures as cf, collections
here = os.path.dirname(os.path.abspath(__file__)); root = os.path.dirname(os.path.dirname(here))
have = [l.strip() for l in open(sys.argv[1], encoding="utf-8")]
want = [l.split() for l in open(os.path.join(here, "icons.txt"), encoding="utf-8") if l.strip() and l[0] != "#"]
order = ["lorc", "delapouite"]
def find(name):
    c = [p for p in have if p.split("/")[-1] == name]
    return sorted(c, key=lambda p: order.index(p.split("/")[0]) if p.split("/")[0] in order else 9)[0] if c else None
def get(job):
    id, name = job; p = find(name)
    if not p: return "MISSING %s %s" % (id, name)
    svg = urllib.request.urlopen("https://raw.githubusercontent.com/game-icons/icons/master/%s.svg" % p, timeout=30).read().decode()
    svg = re.sub(r'<path d="M0 0h512v512H0z"[^>]*/>', "", svg)
    if "fill=" not in svg: svg = svg.replace("<path ", '<path fill="#fff" ')
    svg = re.sub(r'fill="#(?:000|000000)"', 'fill="#fff"', svg)
    model = id.startswith("relic_")
    d = os.path.join(here, "shapes") if model else os.path.join(root, "assets", "icons"); os.makedirs(d, exist_ok=True)
    open(os.path.join(d, id.replace("relic_", "") + ".svg"), "w", encoding="utf-8").write(svg)
    return p
with cf.ThreadPoolExecutor(8) as ex: got = list(ex.map(get, want))
by = collections.defaultdict(set)
for g in got:
    if g.startswith("MISSING"): print(g)
    else: by[g.split("/")[0]].add(g.split("/")[-1])
for a in sorted(by): print(a + ":", ", ".join(sorted(by[a])))
