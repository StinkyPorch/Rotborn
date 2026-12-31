"""The gloves you see in first person (view_arms.gd), 2026-12-30: one pair per hero, modelled round that hero's own finger
bones and skinned to them, with a cuff that bends with the wrist. (The body's own hands were made to be seen from behind.)
Metres, Z up, arms straight out, palms down, like the heroes themselves. Colours are painted on the corners; their alpha says
what it is (shaders/hero_glove.gdshader): 0 leather, 0.35 metal or horn, 0.7 cloth. The rest position goes along in UV and UV2
for the grain. Out: models/heroes/gloves/<hero>.glb
Run:  blender -b -P tools/blender/hero_gloves.py -- [hero ...]"""
import bpy, bmesh, sys, os, math
from mathutils import Vector as V, Matrix, noise
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__))
HEROES = os.path.join(HERE, "..", "..", "models", "heroes")
LEATHER, METAL, CLOTH = 0.0, 0.35, 0.7
def h(s): return tuple(((int(s[i:i + 2], 16) / 255) ** 2.2) for i in (0, 2, 4))
# col: the glove, dark: seams and palm, cuff, strap, trim (buckle, studs); fat: how thick; tip: how thin the fingertips get
SPEC = {
    "delver": dict(col=h("5a3a26"), dark=h("33201a"), cuff=h("7b4d2c"), strap=h("3d2720"), trim=h("e2bd74"), fat=1.10, tip=.86, pads="leather", long=.085, rim=.036),
    "huntress": dict(col=h("6d4a2c"), dark=h("38261a"), cuff=h("4f6034"), strap=h("8a5a30"), trim=h("d8c79a"), tips=h("452c1c"), fat=1.0, tip=.80, pads="leather", long=.052, rim=.047),
    "bulwark": dict(col=h("4f3424"), dark=h("2c1d17"), cuff=h("66452c"), strap=h("3a63b0"), trim=h("626c76"), hem=h("c99a3e"), sew=None, fat=1.14, tip=.90, pads="plate", long=.046, rim=.059),
    "sellsword": dict(col=h("4a2d20"), dark=h("291914"), cuff=h("63391f"), strap=h("a8321f"), trim=h("5f6770"), hem=h("b98d3a"), sew=None, fat=1.12, tip=.90, pads="plate", long=.042, rim=.061),
    "emily": dict(col=h("33439c"), dark=h("1f2866"), cuff=h("4356b4"), strap=h("e8ecff"), trim=h("ffe08a"), fat=.96, tip=.80, pads="", long=.06, rim=.022),
    "witch": dict(col=h("5a3474"), dark=h("2f1a42"), cuff=h("70409a"), strap=h("2c1838"), trim=h("d9b45c"), fat=.90, tip=.62, pads="rings", long=.052, rim=.042),
    "reaper": dict(col=h("3a2c33"), dark=h("1d1519"), cuff=h("55202c"), strap=h("8c1f33"), trim=h("d8cdb6"), sew=None, fat=.98, tip=.70, pads="bones", long=.052, rim=.047),
}
FINGERS = ["index", "middle", "ring", "pinky"]

def ball(bm, p, r, sub=2, sq=(1, 1, 1), rot=None):
    m = Matrix.Translation(p) @ (rot.to_4x4() if rot else Matrix()) @ Matrix.Diagonal((r * sq[0], r * sq[1], r * sq[2], 1))
    return bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0, matrix=m)["verts"]

def capsule(bm, a, b, ra, rb, n=14):
    """from a to b, round at both ends: the hull of two balls"""
    t = bmesh.new(); ball(t, a, ra); ball(t, b, rb); hull(bm, t)

def hull(bm, t):
    r = bmesh.ops.convex_hull(t, input=t.verts)
    bmesh.ops.delete(t, geom=list({v for v in r["geom_interior"] if isinstance(v, bmesh.types.BMVert)}), context="VERTS")
    me = bpy.data.meshes.new("t"); t.to_mesh(me); t.free(); bm.from_mesh(me); bpy.data.meshes.remove(me)

def tube(pts, rs, n=8, closed=False, sq=1.0, up=V((0, 0, 1))):
    b = bmesh.new(); rings = []; m = len(pts)
    for i, p in enumerate(pts):
        d = (pts[(i + 1) % m] - pts[i - 1]) if closed else (pts[min(i + 1, m - 1)] - pts[max(i - 1, 0)])
        d.normalize(); x = d.cross(up)
        if x.length < 1e-4: x = d.cross(V((0, 1, 0)))
        x.normalize(); y = x.cross(d); r = rs[i] if isinstance(rs, list) else rs
        rings.append([b.verts.new(p + x * math.cos(k * math.tau / n) * r + y * math.sin(k * math.tau / n) * r * sq) for k in range(n)])
    for i in range(m if closed else m - 1):
        q, w = rings[i], rings[(i + 1) % m]
        for k in range(n): b.faces.new((q[k], q[(k + 1) % n], w[(k + 1) % n], w[k]))
    if not closed: b.faces.new(rings[0][::-1]); b.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(b, faces=b.faces)
    return b

class Glove:
    def __init__(self, arm, s, spec):
        self.b = {b.name: arm.matrix_world @ b.head_local for b in arm.data.bones}
        self.s, self.q, self.parts, self.caps = s, spec, [], []; spec.setdefault('sew', spec['trim']); spec.setdefault('tips', spec['cuff']); spec.setdefault('hem', spec['dark'])
        self.out = 1.0 if self.p("hand").x > 0 else -1.0
        self.pitch = (self.p("index_01") - self.p("pinky_01")).length / 3.0
        self.r = self.pitch * .56 * spec["fat"]; self.R = max(1.78, spec['rim'] / (self.r * 1.03))
    def p(self, n): return self.b[n + "_" + self.s].copy()
    def add(self, bm, col, kind, weights=None, shade=True):
        self.parts.append((bm, col, kind, weights, shade))

    def skin(self):
        q, r, b = self.q, self.r, bmesh.new(); w = self.p("hand"); kn = {f: self.p(f + "_01") for f in FINGERS}
        for i, f in enumerate(FINGERS):
            k = r * (.98, 1.04, 1.0, .88)[i]; pts = [self.p(f + "_0%d" % n) for n in (1, 2, 3)] + [self.p(f + "_04_leaf")]
            rs = [k * 1.08, k * 1.02, k * .96, k * q["tip"] * .92]
            for a in range(3): capsule(b, pts[a], pts[a + 1], rs[a], rs[a + 1])
        t = bmesh.new()   # the palm: thick at the heel, flatter at the knuckles
        for i, f in enumerate(FINGERS): ball(t, kn[f] + V((-self.out * .004, 0, 0)), r * (1.12, 1.16, 1.1, 1.0)[i])
        mid = (kn["index"] + kn["pinky"]) * .5; side = (kn["index"] - kn["pinky"]).normalized()
        for k in (-1, 1): ball(t, w + V((self.out * .010, 0, 0)) + side * k * self.pitch * .72, r * 1.42)
        hull(b, t)
        th = [self.p("thumb_01"), self.p("thumb_02"), self.p("thumb_03"), self.p("thumb_04_leaf")]
        capsule(b, w.lerp(mid, .30) + side * self.pitch * .5 - V((0, 0, r * .3)), th[0].lerp(th[1], .35), r * 1.25, r * 1.30)
        for a, (ra, rb) in enumerate([(1.32, 1.16), (1.16, 1.08), (1.08, .95 * q["tip"])]): capsule(b, th[a], th[a + 1], r * ra, r * rb)
        capsule(b, w - V((self.out * .035, 0, 0)), w + V((self.out * .02, 0, 0)), r * 1.55, r * 1.62)   # the wrist itself, all of leather
        me = bpy.data.meshes.new("g"); b.to_mesh(me); b.free(); o = bpy.data.objects.new("g", me); bpy.context.scene.collection.objects.link(o)
        for kind, a in (("REMESH", dict(mode="VOXEL", voxel_size=.0021)), ("SMOOTH", dict(factor=.5, iterations=7)), ("DECIMATE", dict(ratio=.42))):
            m = o.modifiers.new(kind, kind)
            for k, v in a.items(): setattr(m, k, v)
        e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); bm = bmesh.new(); bm.from_mesh(e.to_mesh()); bpy.data.objects.remove(o)
        # creases where it bends
        joints = [(self.p(f + "_0%d" % n), r * .55) for f in FINGERS for n in (2, 3)] + [(self.p("thumb_0%d" % n), r * .6) for n in (2, 3)]
        bm.normal_update()
        for v in bm.verts:
            for j, wd in joints:
                d = v.co - j
                if d.length < r * 1.7: v.co += v.normal * (math.cos(min(abs(d.x) / wd, 1.0) * math.pi * 3) * .00035 if v.normal.z > .1 else 0)
            v.co += v.normal * noise.noise(v.co * 95) * .0005
        self.body = bm; self.bvh = BVHTree.FromBMesh(bm)
        self.add(bm, q["col"], LEATHER)

    def top(self, x, y, lift=0.0):
        """the back of the glove under (x, y)"""
        hit = self.bvh.ray_cast(V((x, y, 9)), V((0, 0, -1)))
        return hit[0] + V((0, 0, lift)) if hit[0] else V((x, y, self.p("hand").z))

    def details(self):
        q, r = self.q, self.r; w = self.p("hand"); kn = [self.p(f + "_01") for f in FINGERS]
        for i in range(3):   # the three seams on the back
            a = (kn[i] + kn[i + 1]) * .5; e = w.lerp(kn[1].lerp(kn[2], .5), .42); e.y = e.y * .45 + a.y * .55
            pts = [self.top(*a.lerp(e, t / 9.0).xy, .0002) for t in range(10)]
            self.add(tube(pts, [.0006 + .0011 * math.sin(math.pi * min(1, (t + 1) / 9.5)) for t in range(10)], 6), q["dark"], LEATHER)
        def skinpt(c, d, lift=.0004):   # from inside a finger straight out to its skin
            hit = self.bvh.ray_cast(c, d); return hit[0] + d * lift if hit[0] and (hit[0] - c).length < r * 1.9 else c + d * (r * 1.02 + lift)
        up = V((0, 0, 1))
        for f in FINGERS + ["thumb"]:
            j = [self.p(f + "_0%d" % n) for n in (1, 2, 3)] + [self.p(f + "_04_leaf")]
            ax = (j[3] - j[2]).normalized(); sd = ax.cross(up).normalized(); u2 = sd.cross(ax).normalized()
            c = j[2].lerp(j[3], .30)   # the fingertip's own piece of leather, sewn on
            self.caps.append((c, ax, (j[3] - j[2]).length))
            self.add(tube([skinpt(c, sd * math.cos(t * math.tau / 20) + u2 * math.sin(t * math.tau / 20)) for t in range(20)], .0009, 5, True, up=ax), q["dark"], LEATHER)
            for side in (-1, 1):   # a seam down both sides, with its stitches
                line = []
                for a in range(3):
                    x2 = (j[a + 1] - j[a]).normalized(); s2 = x2.cross(up).normalized() * side; dn = (s2 + x2.cross(s2).normalized() * .0 + up * .25).normalized()
                    line += [skinpt(j[a].lerp(j[a + 1], t / 7), dn) for t in range(1 if a == 0 and f != "thumb" else 0, 7 if a < 2 else 3)]
                if f != "thumb" and not ((f == "index" and (line[0] - j[0]).dot(j[0] - self.p("pinky_01")) > 0) or (f == "pinky" and (line[0] - j[0]).dot(j[0] - self.p("index_01")) > 0)): line = line[5:]
                if len(line) > 3:
                    self.add(tube(line, .0007, 5), q["dark"], LEATHER)
                    if q["sew"]:
                        for a, b in zip(line, line[1:]):
                            o = up * .0016; a2, b2 = a.lerp(b, .15) + o * .8, a.lerp(b, .72) + o * .8; self.add(tube([a2, b2], .00055, 4), q["sew"], CLOTH)
        # a band of leather round the palm, behind the knuckles
        if q["pads"] in ("leather", "rings"):
            m = kn[1].lerp(kn[2], .5); c0 = w.lerp(m, .66); wid = (kn[0] - kn[3]).length * .5; side = (kn[0] - kn[3]).normalized(); b = bmesh.new(); rg = []
            for t in range(40):
                a = t * math.tau / 40; d = (side * math.cos(a) * 1.5 + up * math.sin(a)).normalized(); rr = []
                for u, v in ((-1, .0000), (-.9, .0012), (.9, .0012), (1, .0000)):
                    hit = self.bvh.ray_cast(c0 + V((self.out * u * .0075, 0, 0)), d); rr.append(b.verts.new((hit[0] if hit[0] else c0 + d * wid) + d * v))
                rg.append(rr)
            for t in range(40):
                for i in range(3): b.faces.new((rg[t][i], rg[t][i + 1], rg[(t + 1) % 40][i + 1], rg[(t + 1) % 40][i]))
            b.normal_update()
            if sum(f.normal.dot(f.calc_center_median() - c0) for f in b.faces) < 0: bmesh.ops.reverse_faces(b, faces=b.faces)
            self.add(b, q["cuff"], LEATHER)
        if q["pads"] in ("leather", "plate", "bones"):
            for i, k in enumerate(kn):
                if q["pads"] == "plate": self.plate(V((k.x - self.out * .001, k.y, 0)), .0105, self.pitch * .43, False); continue   # flat guards, side by side
                b = bmesh.new(); c = self.top(k.x - self.out * .002, k.y); z = {"leather": .42, "plate": .50, "bones": .8}[q["pads"]]
                ball(b, c - V((0, 0, r * .12)), r * (.78 if q["pads"] != "bones" else .52), 3, (1.15, .92, z))
                self.add(b, q["cuff"] if q["pads"] == "leather" else q["trim"], LEATHER if q["pads"] == "leather" else METAL)
        if q["pads"] == "plate":   # a steel plate over the back of the hand
            self.plate(w.lerp(kn[1].lerp(kn[2], .5), .56), .026, .034)
        if q["pads"] == "rings":
            for f, a in (("index", "_01"), ("ring", "_01"), ("middle", "_02")):
                m = self.p(f + a).lerp(self.p(f + ("_02" if a == "_01" else "_03")), .55)
                self.add(tube([m + V((0, math.cos(t * math.tau / 18), math.sin(t * math.tau / 18))) * r * 1.03 for t in range(18)], .0017, 6, True, up=V((1, 0, 0))), q["trim"], METAL)
        if q["pads"] in ("rings", "bones"):   # nails, claws
            for f in FINGERS + ["thumb"]:
                a, e = self.p(f + "_03"), self.p(f + "_04_leaf"); d = (e - a).normalized(); up = V((0, 0, 1)) if f != "thumb" else V((0, -.55, .75)).normalized()
                k = 1.0 if q["pads"] == "bones" else .72; s = e + up * r * .22 - d * r * .1
                self.add(tube([s, s + d * r * .8 * k + up * r * .12, s + d * r * 1.6 * k - up * r * .05, s + d * r * 2.3 * k - up * r * .45], [r * .50, r * .44, r * .28, r * .04], 10, sq=.6), q["trim"] if q["pads"] == "bones" else q["dark"], METAL)

    def plate(self, c, lx, ly, studs=True):
        b = bmesh.new(); n = 10; g = []
        for i in range(n + 1):
            for j in range(n + 1):
                u, v = i / n * 2 - 1, j / n * 2 - 1; k = 1 - .22 * abs(v) ** 2 * (1 if u * self.out > 0 else .4)
                p = self.top(c.x + u * lx * k, c.y + v * ly * (1 - .15 * abs(u) ** 3)); edge = max(abs(u), abs(v))
                p.z += .0034 - .0028 * max(0, (edge - .86) / .14); g.append(b.verts.new(p))
        for i in range(n):
            for j in range(n): b.faces.new((g[i * (n + 1) + j], g[(i + 1) * (n + 1) + j], g[(i + 1) * (n + 1) + j + 1], g[i * (n + 1) + j + 1]))
        bmesh.ops.recalc_face_normals(b, faces=b.faces)
        if sum(f.normal.z for f in b.faces) < 0: bmesh.ops.reverse_faces(b, faces=b.faces)
        bmesh.ops.smooth_vert(b, verts=[v for v in b.verts if not v.is_boundary], factor=.5, use_axis_z=True); self.add(b, self.q["trim"], METAL)
        for u, v in ((-.7, -.7), (-.7, .7), (.7, -.62), (.7, .62)) if studs else ():
            t = bmesh.new(); ball(t, self.top(c.x + u * lx, c.y + v * ly, .0030), .0026, 2); self.add(t, tuple(x * .75 for x in self.q["trim"]), METAL)

    def cuff(self):
        """round the wrist: a rolled hem on the hand, folds, a strap with a buckle, and wide enough behind to swallow the sleeve's end"""
        q, r, w, n = self.q, self.r, self.p("hand"), 40; L = q["long"]
        prof = [(.016, 1.50), (.0185, 1.62), (.0165, 1.74), (.0125, 1.74), (.009, 1.68)]   # hem
        k = 14
        for i in range(k + 1):
            t = i / k; prof.append((.006 - t * L, 1.70 + (self.R - .05 - 1.70) * t ** 1.35 + .055 * math.sin(t * math.tau * 2.6) * (1 - t * .6)))
        e = prof[-1][0]; R = self.R; prof += [(e - .0015, R + .07), (e - .005, R + .09), (e - .007, R), (e - .004, R - .14)]
        rad = lambda x: 1.70 + (R - .05 - 1.70) * max(0, min(1, (.006 - x) / L)) ** 1.35 + .02
        def at(x, rr, a): return V((w.x + self.out * x, w.y + math.cos(a) * rr * r * 1.10, w.z + math.sin(a) * rr * r * .96))
        b = bmesh.new(); rings = [[b.verts.new(at(x, rr + .035 * noise.noise(V((x * 60, math.cos(a) * 1.4, math.sin(a) * 1.4 + 7))), a)) for a in [j * math.tau / n for j in range(n)]] for x, rr in prof]
        for a, c in zip(rings, rings[1:]):
            for j in range(n): b.faces.new((a[j], a[(j + 1) % n], c[(j + 1) % n], c[j]))
        bmesh.ops.recalc_face_normals(b, faces=b.faces); b.normal_update()
        if sum(f.normal.dot(f.calc_center_median() - V((f.calc_center_median().x, w.y, w.z))) for f in b.faces) < 0: bmesh.ops.reverse_faces(b, faces=b.faces)
        self.add(b, q["cuff"], CLOTH if self.name in ("emily", "witch", "reaper") else LEATHER, "cuff")
        b = bmesh.new(); rg = [[b.verts.new(at(x, rr, j * math.tau / n)) for j in range(n)] for x, rr in ((e - .0045, R - .10), (e + .008, 1.6 + (R - 1.6) * .6), (e + .018, 1.5), (e + .024, .3))]   # the lining: never a hole to look through
        for a, c in zip(rg, rg[1:]):
            for j in range(n): b.faces.new((a[j], a[(j + 1) % n], c[(j + 1) % n], c[j]))
        b.faces.new(rg[-1]); bmesh.ops.recalc_face_normals(b, faces=b.faces); b.normal_update()
        if sum(f.normal.x * self.out for f in b.faces) > 0: bmesh.ops.reverse_faces(b, faces=b.faces)
        self.add(b, tuple(x * .5 for x in q["dark"]), LEATHER, "cuff")
        for x0, s in ((.0135, 1.80), (-L + .003, self.R + .085)):   # stitches along both hems
            for j in range(0, 26):
                a0, a1 = (j + .15) * math.tau / 26, (j + .7) * math.tau / 26
                self.add(tube([at(x0, s, a0), at(x0, s + .02, (a0 + a1) / 2), at(x0, s, a1)], .0007, 5, up=V((1, 0, 0))), q["trim"] if self.name in ("huntress", "delver") else q["dark"], CLOTH, "cuff")
        if q["pads"] == "plate":   # a metal hem on the tanks' gauntlets
            self.add(tube([at(e - .004, self.R + .07, j * math.tau / 48) for j in range(48)], .0030, 8, True, up=V((1, 0, 0))), q["hem"], METAL, "cuff")
        def strap(x, wd, rr, tilt=.0):
            b = bmesh.new(); pr = [(-1, 0), (-.94, .07), (-.5, .105), (.5, .105), (.94, .07), (1, 0)]; rg = []
            for j in range(n):
                a = j * math.tau / n; rg.append([b.verts.new(at(x + u * wd + math.sin(a) * tilt, rr + v, a)) for u, v in pr])
            for j in range(n):
                for i in range(5): b.faces.new((rg[j][i], rg[j][i + 1], rg[(j + 1) % n][i + 1], rg[(j + 1) % n][i]))
            b.normal_update()
            if sum(f.normal.dot(f.calc_center_median() - V((f.calc_center_median().x, w.y, w.z))) for f in b.faces) < 0: bmesh.ops.reverse_faces(b, faces=b.faces)
            self.add(b, q["strap"], CLOTH if self.name != "delver" else LEATHER, "cuff")
        if self.name == "emily": return   # (her wide sleeve hides the rest)
        two = self.name in ("huntress", "reaper", "delver")
        x0 = -.002 if self.name == "delver" else -L * .36; strap(x0, .0072, rad(x0))
        if two: strap(-L * .74, .0050, rad(-L * .74), .002)
        for x, rr in ([(x0, rad(x0) + .11)] + ([(-L * .74, rad(-L * .74) + .11)] if two else [])):   # the buckle, on the back a little to the thumb's side
            a = math.pi * .5; y = 1 if self.p("thumb_01").y > w.y else -1; a -= y * .35; c = at(x, rr + .03, a); nrm = V((0, math.cos(a), math.sin(a))); sd = V((1, 0, 0)).cross(nrm)
            hw, hh = .0098, .0092
            pts = [c + V((1, 0, 0)) * hw * u + sd * hh * v for u, v in ((-1, -.7), (-.7, -1), (.7, -1), (1, -.7), (1, .7), (.7, 1), (-.7, 1), (-1, .7))]
            self.add(tube(pts, .0019, 7, True, up=nrm), q["trim"], METAL); self.add(tube([c - sd * hh, c + sd * hh * .9 + nrm * .001], .0012, 6, up=nrm), q["trim"], METAL)

    def build(self, name):
        self.name = name; self.skin(); self.details(); self.cuff()
        w = self.p("hand"); allv = bmesh.new(); segs = []
        for f in FINGERS + ["thumb"]:
            for a, e in (("_01", "_02"), ("_02", "_03"), ("_03", "_04_leaf")): segs.append((f + a, self.p(f + a), self.p(f + e)))
        kn = (self.p("index_01") + self.p("pinky_01")) * .5
        def dist(p, a, b): t = max(0, min(1, (p - a).dot(b - a) / (b - a).length_squared)); return (p - a - (b - a) * t).length
        def weights(p, cuff=False):
            x = (p.x - w.x) * self.out
            if cuff: t = max(0, min(1, (x + .010) / .028)); t = t * t * (3 - 2 * t); return {"hand": t, "lowerarm": 1 - t}
            if x < .022:
                t = max(0, min(1, (x + .034) / .052)); t = t * t * (3 - 2 * t); return {"hand": t, "lowerarm": 1 - t}
            d = {"hand": max(0.0, min(dist(p, w, self.p(f + "_01")) for f in FINGERS) - .001)}
            for n, a, b in segs: d[n] = dist(p, a, b)
            # along a finger the joint takes over within a few millimetres; between fingers only the nearest counts
            near = min(d.values()); u = {n: math.exp(-((v - near) / .0032)) for n, v in d.items() if v - near < .014}
            base = min((n for n in d if n != "hand"), key=lambda n: d[n]).split("_")[0]
            u = {n: v for n, v in u.items() if n == "hand" or n.split("_")[0] == base} or {"hand": 1.0}
            t = sum(u.values()); return {n: v / t for n, v in u.items()}
        verts, faces, cols, W, smooth = [], [], [], [], []
        for bm, col, kind, how, _ in self.parts:
            bm.normal_update(); bm.verts.ensure_lookup_table(); o = len(verts); main = bm is self.body
            whole = weights(sum((v.co for v in bm.verts), V()) / len(bm.verts), sum(v.co.x for v in bm.verts) / len(bm.verts) * self.out < w.x * self.out + .015) if kind == METAL and how is None else None   # hard: it moves as one piece
            for v in bm.verts:
                k = 1.0
                if main or len(bm.verts) > 300:   # worn pale on what stands out, dark in the folds and between the fingers
                    c = sum((e.other_vert(v).co - v.co).dot(v.normal) / max(e.calc_length(), 1e-6) for e in v.link_edges) / max(1, len(v.link_edges))
                    occ = sum(1 for d in ((0, 0, 1), (.7, 0, .7), (-.7, 0, .7), (0, .7, .7), (0, -.7, .7)) if (V(d).dot(v.normal) > -.2 and self.bvh.ray_cast(v.co + v.normal * .001, (V(d) + v.normal).normalized(), .02)[0])) / 5.0
                    k = max(.45, min(1.45, 1.0 - c * 1.5)) * (1 - .45 * occ) * (1 + .10 * noise.noise(v.co * 60))
                cc = col
                if main and v.normal.z < -.35 and (v.co.x - w.x) * self.out > 0: t = min(1, (-.35 - v.normal.z) * 2.5); cc = tuple(a + (b - a) * t * .7 for a, b in zip(col, self.q["dark"]))
                if main:
                    for c, ax, ln in self.caps:
                        e = (v.co - c).dot(ax)
                        if e > 0 and (v.co - c - ax * e).length < self.r * 1.5 and e < ln * 1.6: cc = self.q["tips"]
                verts.append(v.co.copy()); cols.append((*[max(0, min(1, x * k)) for x in cc], kind)); W.append(whole or weights(v.co, how == "cuff"))
            for f in bm.faces: faces.append([o + v.index for v in f.verts])
            bm.free()
        me = bpy.data.meshes.new(name); me.from_pydata(verts, [], faces); me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        ca = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER"); u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2")
        for l in me.loops:
            c = verts[l.vertex_index]; ca.data[l.index].color = cols[l.vertex_index]; u1.data[l.index].uv = (c.x * 10, c.y * 10); u2.data[l.index].uv = (c.z * 10, 0)
        o = bpy.data.objects.new("glove_" + self.s, me); bpy.context.scene.collection.objects.link(o); gs = {}
        for i, ww in enumerate(W):
            for n, x in ww.items():
                if x > .004:
                    g = gs.get(n) or o.vertex_groups.new(name=n + "_" + self.s); gs[n] = g; g.add([i], x, "REPLACE")
        return o

os.makedirs(os.path.join(HEROES, "gloves"), exist_ok=True)
want = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name in want or SPEC:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(HEROES, "forged", name + ".glb"))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in [o for o in bpy.data.objects if o.type == "MESH"]: bpy.data.objects.remove(o)
    if arm.animation_data: arm.animation_data_clear()
    arm.data.pose_position = "REST"
    gl = [Glove(arm, s, SPEC[name]).build(name) for s in ("r", "l")]
    m = bpy.data.materials.new("glove"); bpy.ops.object.select_all(action="DESELECT")
    for o in gl: o.data.materials.append(m); o.parent = arm; o.modifiers.new("a", "ARMATURE").object = arm; o.select_set(True)
    arm.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(HEROES, "gloves", name + ".glb"), export_format="GLB", use_selection=True, export_animations=False, export_skins=True, export_def_bones=False,
        export_vertex_color="ACTIVE", export_all_vertex_colors=True, export_materials="EXPORT", export_yup=True, export_influence_nb=4)
    print("GLOVES", name, [len(o.data.vertices) for o in gl], [len(o.data.polygons) for o in gl])
