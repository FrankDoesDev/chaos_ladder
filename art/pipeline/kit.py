"""Small modelling kit on top of Blender: chunky, faceted shapes in the look of art/reference.

Everything is written in the game's own space: X right, Y up, -Z forward, in metres.
A Model has parts (separate nodes with their own pivot, so that the game can move them).
Materials are only names. The game swaps them for its own cel shaded ones (scripts/models.gd):
  main, main2, dark, blade, dye, trim, metal, eye, weapon   roles, colored by the game
  c_rrggbb                                                  a fixed color
  g_rrggbb                                                  a fixed color that glows
"""
import math, os, random
import bpy, bmesh
from mathutils import Matrix, Vector, noise

V = Vector
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models")

def turn(rx=0, ry=0, rz=0):
    return Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rx, 3, "X") @ Matrix.Rotation(rz, 3, "Z")

class Model:
    def __init__(self, name, seed=1):
        self.name = name
        self.rnd = random.Random(name + str(seed))
        self.parts = {}
        self.smooth = False   # round instead of faceted, for whatever is added while it is on
        self.at = None
        self.part("body")

    def part(self, name, pivot=(0, 0, 0)):
        if name not in self.parts: self.parts[name] = dict(pivot=V(pivot), bm=bmesh.new(), mats=[])
        self.at = self.parts[name]
        self.at["bm"].loops.layers.color.verify() if False else None
        return self

    def add(self, verts, faces, mat, tone=1.0, vary=0.07):
        p = self.at
        bm = p["bm"]
        tone_of = bm.faces.layers.float.get("tone") or bm.faces.layers.float.new("tone")
        if mat not in p["mats"]: p["mats"].append(mat)
        new = [bm.verts.new(V(v) - p["pivot"]) for v in verts]
        made = []
        for f in faces:
            try: made.append(bm.faces.new([new[i] for i in f]))
            except ValueError: pass
        bmesh.ops.recalc_face_normals(bm, faces=made)
        for f in made:
            f.material_index = p["mats"].index(mat)
            f.smooth = self.smooth
            f[tone_of] = tone * (1.0 - self.rnd.random() * vary * 2)
        return self

    # --- Shapes ---

    def loft(self, path, radii, mat, n=7, tone=1.0, wob=0.0, vary=0.07, spin=0.0, cap=True):
        """A tube along a path. radii: a number, or (across, deep) at each point."""
        path = [V(p) for p in path]
        verts, faces = [], []
        for i, p in enumerate(path):
            t = (path[min(i + 1, len(path) - 1)] - path[max(i - 1, 0)]).normalized()
            ref = V((0, 0, 1)) if abs(t.z) < 0.85 else V((0, 1, 0))
            v = (ref - t * ref.dot(t)).normalized()
            u = v.cross(t).normalized()
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rx, rz = r if isinstance(r, (list, tuple)) else (r, r)
            for k in range(n):
                a = math.tau * (k + 0.5) / n + spin
                w = 1.0 + (self.rnd.random() - 0.5) * 2 * wob
                verts.append(p + u * math.sin(a) * rx * w + v * math.cos(a) * rz * w)
        for i in range(len(path) - 1):
            for k in range(n):
                a, b = i * n + k, i * n + (k + 1) % n
                c, d = b + n, a + n
                faces += [(a, b, c), (a, c, d)] if (i + k) % 2 else [(a, b, d), (b, c, d)]
        if cap: faces += [tuple(range(n)), tuple(range(len(verts) - n, len(verts)))]
        return self.add(verts, faces, mat, tone, vary)

    def horn(self, path, r, mat, n=6, **kw):
        """Tapers to a point."""
        last = len(path) - 1
        return self.loft(path, [max(0.004, r * (1 - (i / last) ** 1.3)) for i in range(last + 1)], mat, n, **kw)

    def ball(self, at, size, mat, sub=1, wob=0.05, rot=(0, 0, 0), **kw):
        size = (size,) * 3 if not isinstance(size, (tuple, list)) else size
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=sub + 1, radius=1)
        r = turn(*rot)
        vs = [V(at) + r @ V([v.co[i] * size[i] * (1 + (self.rnd.random() - 0.5) * 2 * wob) for i in range(3)]) for v in bm.verts]
        fs = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
        return self.add(vs, fs, mat, **kw)

    def box(self, at, size, mat, rot=(0, 0, 0), bevel=0.18, taper=1.0, **kw):
        """bevel: part of the shortest side. taper: size of the top against the bottom."""
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if v.co.y > 0 else 1.0
            v.co = V((v.co.x * size[0] * k, v.co.y * size[1], v.co.z * size[2] * k))
        if bevel > 0: bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(size) * bevel, segments=1, affect="EDGES")
        bm.verts.index_update()
        r = turn(*rot)
        vs = [V(at) + r @ v.co for v in bm.verts]
        fs = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
        return self.add(vs, fs, mat, **kw)

    def hull(self, points, mat, **kw):
        bm = bmesh.new()
        for p in points: bm.verts.new(p)
        bm.verts.ensure_lookup_table()
        res = bmesh.ops.convex_hull(bm, input=bm.verts[:])
        bm.verts.index_update()
        keep = {v.index for f in bm.faces for v in f.verts}
        vs = [v.co.copy() for v in bm.verts]
        fs = [[v.index for v in f.verts] for f in bm.faces]
        bm.free()
        order = sorted(keep)
        back = {o: i for i, o in enumerate(order)}
        return self.add([vs[i] for i in order], [[back[i] for i in f] for f in fs], mat, **kw)

    def slab(self, shape, thick, mat, at=(0, 0, 0), rot=(0, 0, 0), edge=0.3, rim=0.25, **kw):
        """A flat outline in X and Y with bevelled edges. edge: how far the bevel reaches in, rim: how thick it is at its edge (0 is sharp)."""
        shape = [V((p[0], p[1])) for p in shape]
        n = len(shape)
        area = sum(shape[i].x * shape[(i + 1) % n].y - shape[(i + 1) % n].x * shape[i].y for i in range(n))
        if area < 0: shape.reverse()
        inner = []
        for i, p in enumerate(shape):
            a, b = (p - shape[i - 1]).normalized(), (shape[(i + 1) % n] - p).normalized()
            na, nb = V((-a.y, a.x)), V((-b.y, b.x))
            m = na + nb
            m = m.normalized() / max(0.45, m.normalized().dot(na)) if m.length > 0.01 else na
            inner.append(p + m * edge * thick)
        r = turn(*rot)
        put = lambda p, z: V(at) + r @ V((p.x, p.y, z))
        h = thick / 2
        rings = [[put(p, -h) for p in inner], [put(p, -h * rim) for p in shape], [put(p, h * rim) for p in shape], [put(p, h) for p in inner]]
        vs = [v for g in rings for v in g]
        fs = [tuple(range(n)), tuple(range(3 * n, 4 * n))]
        for g in range(3):
            for i in range(n): fs.append((g * n + i, g * n + (i + 1) % n, (g + 1) * n + (i + 1) % n, (g + 1) * n + i))
        return self.add(vs, fs, mat, **kw)

    def ring(self, at, r, thick, mat, n=14, m=5, rot=(0, 0, 0), arc=math.tau, flat=1.0, **kw):
        """Lies flat like a plate, axis Y."""
        rt = turn(*rot)
        vs, fs = [], []
        whole = arc > 6.2
        steps = n if whole else n + 1
        for i in range(steps):
            a = arc * i / n
            for k in range(m):
                b = math.tau * k / m
                rr = r + math.cos(b) * thick
                vs.append(V(at) + rt @ V((math.sin(a) * rr, math.sin(b) * thick * flat, math.cos(a) * rr)))
        for i in range(n if whole else steps - 1):
            for k in range(m):
                j = (i + 1) % steps
                fs.append((i * m + k, i * m + (k + 1) % m, j * m + (k + 1) % m, j * m + k))
        if not whole: fs += [tuple(range(m)), tuple(range(len(vs) - m, len(vs)))]
        return self.add(vs, fs, mat, **kw)

    def gem(self, at, r, tall, mat, n=6, rot=(0, 0, 0), waist=0.35, **kw):
        """A cut crystal along Y."""
        rt = turn(*rot)
        vs = [V(at) + rt @ V((0, tall / 2, 0)), V(at) + rt @ V((0, -tall / 2, 0))]
        for y in (waist, -waist * 0.6):
            for k in range(n): vs.append(V(at) + rt @ V((math.sin(math.tau * k / n) * r, y * tall / 2, math.cos(math.tau * k / n) * r)))
        fs = []
        for k in range(n):
            a, b = 2 + k, 2 + (k + 1) % n
            fs += [(0, a, b), (a, b, b + n, a + n), (1, a + n, b + n)]
        return self.add(vs, fs, mat, **kw)

    # --- Out ---

    def objects(self):
        out = []
        for name, p in self.parts.items():
            bm = p["bm"]
            if not bm.faces: continue
            me = bpy.data.meshes.new(name)
            tone = bm.faces.layers.float["tone"]
            bmesh.ops.transform(bm, matrix=Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1))), verts=bm.verts)
            col = bm.loops.layers.float_color.new("Color")
            for f in bm.faces:
                k = max(0.0, min(1.0, f[tone]))
                for l in f.loops: l[col] = (k, k, k, 1)
            bm.to_mesh(me)
            me.color_attributes.active_color = me.color_attributes["Color"]
            for m in p["mats"]: me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
            o = bpy.data.objects.new(name, me)
            o.location = (p["pivot"].x, -p["pivot"].z, p["pivot"].y)
            bpy.context.scene.collection.objects.link(o)
            out.append(o)
        return out

    def save(self):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        for m in list(bpy.data.materials): bpy.data.materials.remove(m)
        for o in self.objects(): o.select_set(True)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, self.name + ".glb"), export_format="GLB", export_vertex_color="ACTIVE", export_animations=False, export_yup=True, export_texcoords=False)
        tris = sum(len(o.data.loop_triangles) or sum(len(f.vertices) - 2 for f in o.data.polygons) for o in bpy.data.objects)
        print("MODEL", self.name, tris)

def star(outer, inner, tips, spin=0.0):
    return [((outer if i % 2 == 0 else inner) * math.sin(math.pi * i / tips + spin), (outer if i % 2 == 0 else inner) * math.cos(math.pi * i / tips + spin)) for i in range(tips * 2)]

def disc(r, n=12): return [(math.sin(math.tau * i / n) * r, math.cos(math.tau * i / n) * r) for i in range(n)]

def crescent(r, thick, a0, a1, steps=10):
    out = [(math.sin(a0 + (a1 - a0) * i / steps) * r, math.cos(a0 + (a1 - a0) * i / steps) * r) for i in range(steps + 1)]
    for i in range(steps, -1, -1):
        a = a0 + (a1 - a0) * i / steps
        rr = r - thick * math.sin(math.pi * i / steps)
        if 0 < i < steps: out.append((math.sin(a) * rr, math.cos(a) * rr))
    return out
