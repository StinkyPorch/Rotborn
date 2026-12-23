# shape helpers for the map kits (b_altar.py), 2026-12-22.
# Every model is a pile of bevelled pieces with colours painted on the corners (base colour, a
# little noise per piece, light worn edges, dark in the corners by casting rays), and up to four
# materials the game swaps for its own (map_kit.gd): stone, metal, glow, flame.
# Blender is Z up; -Y here is +Z (the front) in Godot.
import bpy, bmesh, math, random
from mathutils import Vector, Matrix, Euler, noise
from mathutils.bvhtree import BVHTree

MATS = ["stone", "metal", "glow", "flame"]
STONE, METAL, GLOW, FLAME = 0, 1, 2, 3

def lin(c):
    return tuple((x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) for x in c)

class Kit:
    def __init__(self):
        for o in list(bpy.data.objects):
            bpy.data.objects.remove(o)
        self.mats = []
        for m in MATS:
            mm = bpy.data.materials.get(m) or bpy.data.materials.new(m)
            self.mats.append(mm)
        self.objs = []

    def export(self, path):
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=False,
            export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_texcoords=False,
            export_animations=False, export_skins=False, export_morph=False)
        tot = 0
        for o in self.objs:
            t = sum(len(p.vertices) - 2 for p in o.data.polygons)
            tot += t
            print("KIT %-16s tris %5d  size %s" % (o.name, t, tuple(round(v, 2) for v in o.dimensions)))
        print("KIT total", tot)

class M:
    """One model being built"""
    def __init__(self, kit, name, seed=0):
        self.kit, self.name = kit, name
        self.bm = bmesh.new()
        self.base = self.bm.faces.layers.float_vector.new("base")
        self.edge = self.bm.faces.layers.float.new("edge")
        self.r = random.Random(name + str(seed))

    def _add(self, b, col, mat, edge, tone, smooth):
        """copy piece b into the model with its colour"""
        t = 1.0 + self.r.uniform(-tone, tone)
        c = Vector(col) * t
        vs = {}
        for v in b.verts:
            vs[v] = self.bm.verts.new(v.co)
        for f in b.faces:
            try:
                nf = self.bm.faces.new([vs[v] for v in f.verts])
            except ValueError:
                continue
            nf.material_index = mat
            nf[self.base] = c
            nf[self.edge] = edge if f.tag else 0.0
            nf.smooth = smooth
        b.free()

    def _finish(self, b, pos, rot, bevel, chip, col, mat, tone, smooth, segs=1, taper=None):
        for f in b.faces:
            f.tag = False
        if bevel > 0:
            es = [e for e in b.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.5]
            res = bmesh.ops.bevel(b, geom=es, offset=bevel, segments=segs, affect="EDGES", profile=0.5, clamp_overlap=True)
            for f in res["faces"]:
                f.tag = True
        if chip > 0:
            off = Vector((self.r.random() * 90, self.r.random() * 90, 0))
            for v in b.verts:
                n = noise.noise_vector(v.co * 1.7 + off)
                v.co += n * chip
        m = Matrix.Translation(Vector(pos)) @ Euler(rot, "XYZ").to_matrix().to_4x4()
        b.transform(m)
        self._add(b, col, mat, 1.0 if mat in (STONE, METAL) else 0.0, tone, smooth)

    def box(self, size, pos, col, mat=STONE, bevel=0.05, chip=0.0, rot=(0, 0, 0), tone=0.08, top=None):
        """top = (sx, sy) scales the top face; pos is the centre"""
        b = bmesh.new()
        bmesh.ops.create_cube(b, size=1.0)
        for v in b.verts:
            if top and v.co.z > 0:
                v.co.x *= top[0]; v.co.y *= top[1]
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
        self._finish(b, pos, rot, min(bevel, min(size) * 0.3), chip, col, mat, tone, False)
        return self

    def cyl(self, r0, r1, h, pos, col, n=10, mat=STONE, bevel=0.04, chip=0.0, rot=(0, 0, 0), tone=0.08, smooth=None, spin=0.0):
        """pos is the centre; r0 bottom, r1 top"""
        b = bmesh.new()
        bmesh.ops.create_cone(b, cap_ends=True, segments=n, radius1=r0, radius2=max(r1, 0.0001), depth=h, matrix=Matrix.Rotation(spin, 4, "Z"))
        for f in b.faces: f.tag = False
        es = [e for e in b.edges if len(e.link_faces) == 2 and (e.calc_face_angle(0) > 0.9 if n > 6 else e.calc_face_angle(0) > 0.5)]
        if bevel > 0 and es:
            res = bmesh.ops.bevel(b, geom=es, offset=min(bevel, h * 0.3, max(r0, r1) * 0.4), segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
            for f in res["faces"]: f.tag = True
        if chip > 0:
            off = Vector((self.r.random() * 90, self.r.random() * 90, 0))
            for v in b.verts: v.co += noise.noise_vector(v.co * 1.7 + off) * chip
        b.transform(Matrix.Translation(Vector(pos)) @ Euler(rot, "XYZ").to_matrix().to_4x4())
        self._add(b, col, mat, 1.0 if mat in (STONE, METAL) else 0.0, tone, (n > 6) if smooth is None else smooth)
        return self

    def lathe(self, prof, pos, col, n=12, mat=STONE, tone=0.05, smooth=True, squash=(1, 1), rot=(0, 0, 0)):
        """prof: [(r, z)...] from bottom to top"""
        b = bmesh.new()
        rings = []
        for r, z in prof:
            rings.append([b.verts.new((math.cos(i * math.tau / n) * r * squash[0], math.sin(i * math.tau / n) * r * squash[1], z)) for i in range(n)] if r > 0.001 else [b.verts.new((0, 0, z))])
        for a, c in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                if len(a) == 1 and len(c) == 1: continue
                if len(a) == 1: b.faces.new((a[0], c[j], c[i]))
                elif len(c) == 1: b.faces.new((a[i], a[j], c[0]))
                else: b.faces.new((a[i], a[j], c[j], c[i]))
        if len(rings[0]) > 1: b.faces.new(list(reversed(rings[0])))
        if len(rings[-1]) > 1: b.faces.new(rings[-1])
        for f in b.faces: f.tag = False
        b.transform(Matrix.Translation(Vector(pos)) @ Euler(rot, "XYZ").to_matrix().to_4x4())
        self._add(b, col, mat, 0.0, tone, smooth)
        return self

    def rock(self, size, pos, col, seed=None, mat=STONE, rough=0.35, sub=1, cuts=5, rot=(0, 0, 0)):
        """a faceted boulder: an icosphere cut by random planes"""
        b = bmesh.new()
        bmesh.ops.create_icosphere(b, subdivisions=sub + 1, radius=0.62)
        for _ in range(cuts):
            n = Vector((self.r.uniform(-1, 1), self.r.uniform(-1, 1), self.r.uniform(-0.8, 1))).normalized()
            d = self.r.uniform(0.3, 0.46)
            for v in b.verts:
                e = v.co.dot(n) - d
                if e > 0: v.co -= n * e
        bmesh.ops.dissolve_limit(b, angle_limit=0.18, verts=b.verts, edges=b.edges)
        self._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, col, mat, 0.1, False) if False else None
        lo = Vector((min(v.co.x for v in b.verts), min(v.co.y for v in b.verts), min(v.co.z for v in b.verts)))
        hi = Vector((max(v.co.x for v in b.verts), max(v.co.y for v in b.verts), max(v.co.z for v in b.verts)))
        for v in b.verts:
            v.co = Vector(((v.co[k] - (lo[k] + hi[k]) / 2) / (hi[k] - lo[k]) * size[k] for k in range(3)))
        self._finish(b, pos, rot, min(size) * 0.03, 0, col, mat, 0.1, False)
        return self

    def tube(self, pts, r, col, n=6, mat=METAL, taper=1.0):
        """a bent pipe through pts"""
        b = bmesh.new()
        pts = [Vector(p) for p in pts]
        rings = []
        for i, p in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            q = d.to_track_quat("Z", "Y")
            rr = r * (1 + (taper - 1) * i / max(1, len(pts) - 1))
            rings.append([b.verts.new(p + q @ Vector((math.cos(k * math.tau / n) * rr, math.sin(k * math.tau / n) * rr, 0))) for k in range(n)])
        for a, c in zip(rings, rings[1:]):
            for i in range(n):
                b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
        b.faces.new(list(reversed(rings[0]))); b.faces.new(rings[-1])
        for f in b.faces: f.tag = False
        self._add(b, col, mat, 0.0, 0.05, True)
        return self

    def poly(self, pts, depth, pos, col, mat=STONE, bevel=0.0, rot=(0, 0, 0), chip=0.0, tone=0.06):
        """a flat outline [(x, z)...] (counter-clockwise from the front) pushed back by depth, centred on y"""
        b = bmesh.new()
        f0 = [b.verts.new((x, -depth / 2, z)) for x, z in pts]
        f1 = [b.verts.new((x, depth / 2, z)) for x, z in pts]
        b.faces.new(f0); b.faces.new(list(reversed(f1)))
        n = len(pts)
        for i in range(n):
            b.faces.new((f0[(i + 1) % n], f0[i], f1[i], f1[(i + 1) % n]))
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        self._finish(b, pos, rot, bevel, chip, col, mat, tone, False)
        return self

    def chain(self, a, b_, col, link=0.22, r=0.03):
        a, b_ = Vector(a), Vector(b_)
        n = max(2, int((b_ - a).length / (link * 0.75)))
        d = (b_ - a).normalized()
        q = d.to_track_quat("Z", "Y")
        for i in range(n):
            c = a.lerp(b_, (i + 0.5) / n)
            w = link * 0.3
            ax = q @ (Vector((1, 0, 0)) if i % 2 else Vector((0, 1, 0)))
            h = link * 0.5
            ring = [c + ax * w * s + d * h * t for s, t in ((1, -.55), (1, .55), (0, 1), (-1, .55), (-1, -.55), (0, -1), (1, -.55))]
            self.tube(ring, r, col, n=4)
        return self

    def skull(self, pos, s, col, rot=0.0):
        """a small skull facing -Y"""
        c, sn = math.cos(rot), math.sin(rot)
        def P(x, y, z): return (pos[0] + (x * c - y * sn) * s, pos[1] + (x * sn + y * c) * s, pos[2] + z * s)
        self.lathe([(0, -.42), (.3, -.36), (.46, -.1), (.48, .12), (.36, .36), (0, .48)], P(0, .05, .1), col, n=8, squash=(s * .92, s * 1.1)) if False else None
        prof = [(0, -.3 * s), (.34 * s, -.22 * s), (.46 * s, .02 * s), (.44 * s, .22 * s), (.28 * s, .4 * s), (0, .47 * s)]
        self.lathe(prof, P(0, .04, .12), col, n=8)
        self.box((.5 * s, .4 * s, .3 * s), P(0, -.2, -.24), col, bevel=.05 * s, rot=(0, 0, rot))
        dark = (0.05, 0.04, 0.035)
        for sx in (-1, 1):
            self.box((.17 * s, .1 * s, .17 * s), P(sx * .17, -.4, .06), dark, bevel=.03 * s, rot=(0, 0, rot), tone=0)
        self.box((.08 * s, .08 * s, .1 * s), P(0, -.42, -.12), dark, bevel=0, rot=(0, 0, rot), tone=0)
        return self

    def flame(self, pos, h, r):
        """three crossed tongues of flame; the game's shader sways the tips"""
        for k in range(3):
            a = k * 2.1
            hh = h * (1.0, .72, .55)[k]
            o = Vector((math.cos(a), math.sin(a), 0)) * r * (.0 if k == 0 else .45)
            self.lathe([(0, 0), (r * .62, hh * .16), (r * .7, hh * .32), (r * .38, hh * .66), (0, hh)], Vector(pos) + o, (1.0, .62 - .1 * k, .2), n=6, mat=FLAME, tone=0)
        return self

    def done(self, ao=0.55, ao_dist=1.2, grime=0.25, floor=True):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=[f for f in bm.faces]) if False else None
        bm.normal_update()
        bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
        for e in bm.edges:
            if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.62: e.smooth = False
        tree = BVHTree.FromBMesh(bm)
        zs = [v.co.z for v in bm.verts]
        z0, z1 = min(zs), max(zs)
        dirs = []
        for i in range(14):
            z = (i + .5) / 14
            a = i * 2.39996
            q = math.sqrt(1 - z * z)
            dirs.append(Vector((q * math.cos(a), q * math.sin(a), z)))
        me = bpy.data.meshes.new(self.name)
        cl = bm.loops.layers.float_color.new("Col")
        cache = {}
        for f in bm.faces:
            q = f.normal.to_track_quat("Z", "Y")
            for l in f.loops:
                v = l.vert
                if f.material_index in (GLOW, FLAME):
                    k = 1.0
                    a = 0.0 if f.material_index == GLOW else 0.0
                else:
                    key = (round(v.co.x, 3), round(v.co.y, 3), round(v.co.z, 3), round(f.normal.x, 1), round(f.normal.y, 1), round(f.normal.z, 1))
                    k = cache.get(key)
                    if k is None:
                        p = v.co.lerp(f.calc_center_median(), 0.12) + f.normal * 0.015
                        hit = 0.0
                        for d in dirs:
                            w = q @ d
                            h = tree.ray_cast(p, w, ao_dist)
                            if h[0] is not None:
                                if h[1].dot(w) < 0: hit += 1.0 - h[3] / ao_dist   # (a back face: this corner is buried in another piece)
                            elif floor and w.z < -0.01 and (p.z - z0) / -w.z < ao_dist: hit += 0.7 * (1 - (p.z - z0) / -w.z / ao_dist)
                        k = 1.0 - ao * min(1.0, hit / len(dirs) * 1.7)
                        n = noise.noise(v.co * 0.9 + Vector((7, 3, 1))) * 0.5 + noise.noise(v.co * 3.1) * 0.25
                        k *= 1.0 + n * grime
                        cache[key] = k
                    k *= 1.0 + 0.38 * f[self.edge]
                c = lin([min(1.0, max(0.0, x)) for x in f[self.base]])
                kk = k * k if k < 1 else k   # (linear space: a stronger curve reads the same)
                # flame: alpha is how far up the tongue the point is, for the sway
                al = 1.0
                if f.material_index == FLAME:
                    al = max(0.0, min(1.0, (v.co.z - min(x.co.z for x in f.verts)) * 0.0 + (v.co.z - self._flame_base(v)) / 0.8))
                l[cl] = (c[0] * kk, c[1] * kk, c[2] * kk, al)
        bm.faces.layers.float.remove(self.edge)
        bm.to_mesh(me); bm.free()
        me.color_attributes.active_color_index = 0
        me.color_attributes.render_color_index = 0
        for m in self.kit.mats: me.materials.append(m)
        o = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(o)
        self.kit.objs.append(o)
        return o

    def _flame_base(self, v):
        if not hasattr(self, "_fz"):
            self._fz = min(x.co.z for f in self.bm.faces if f.material_index == FLAME for x in f.verts)
        return self._fz
