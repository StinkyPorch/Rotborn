# Extra shapes for the small things in play (c_items.py), on top of b_lib.py, 2026-12-22.
# One material per model: the corner's alpha says what it is (shaders/item.gdshader):
#   0 matte, 0.12 shiny (metal, glass, horn), 0.5 soft glow, 1 full glow.
# Glowing parts painted white (T) take the colour the game asks for.
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy, bmesh
from mathutils import Vector, Matrix, Euler, noise
from b_lib import Kit, M, STONE, METAL, GLOW, FLAME

MATTE, SHINY, SOFT = STONE, METAL, FLAME
ALPHA = {STONE: 0.0, METAL: 0.12, FLAME: 0.5, GLOW: 1.0}
T = (1, 1, 1)
WOOD, BARK = (.42, .27, .16), (.27, .18, .13)
GOLD, BONE = (.98, .70, .20), (.86, .79, .64)
RED, CREAM = (.80, .16, .10), (.93, .86, .70)
HOT = (1.0, .13, .04)   # the rim every shot that can hurt you has

class I(M):
    def fin(self, ao=.5, ao_dist=.5, grime=.2, floor=False):
        o = self.done(ao, ao_dist, grime, floor)
        me = o.data
        at = me.color_attributes[0].data
        for p in me.polygons:
            for li in p.loop_indices:
                c = at[li].color
                at[li].color = (c[0], c[1], c[2], ALPHA[p.material_index])
            p.material_index = 0
        me.materials.clear()
        m = bpy.data.materials.get("item") or bpy.data.materials.new("item")
        me.materials.append(m)
        return o

    def _flame_base(self, v): return 0.0

    def blob(self, r, pos, col, sub=2, bump=.0, freq=2.0, sc=(1, 1, 1), mat=MATTE, rot=(0, 0, 0), surf=None, tone=.05):
        """a lumpy ball; surf(dir) gives the distance from the middle instead of r"""
        b = bmesh.new()
        bmesh.ops.create_icosphere(b, subdivisions=sub, radius=1.0)
        off = Vector((self.r.random() * 50, self.r.random() * 50, 3))
        for v in b.verts:
            d = v.co.normalized()
            k = surf(d) if surf else r * (1 + noise.noise(d * freq + off) * bump)
            v.co = Vector((d.x * k * sc[0], d.y * k * sc[1], d.z * k * sc[2]))
        self._finish(b, pos, rot, 0, 0, col, mat, tone, True)
        return self

    def shroom(self, pos, r, h, cap=RED, spot=CREAM, rot=(0, 0, 0), n=9, stem=CREAM, gill=(.75, .6, .42), glow=False, spots=5):
        """a small mushroom growing from pos along its own up"""
        q = Euler(rot, "XYZ").to_matrix()
        P = lambda x, y, z: Vector(pos) + q @ Vector((x, y, z))
        self.lathe([(r * .3, 0), (r * .2, h * .5), (r * .24, h)], pos, stem, n=6, rot=rot)
        self.lathe([(r * .22, h * .98), (r * .95, h - r * .12), (r, h), (r * .86, h + r * .34), (r * .5, h + r * .6), (0, h + r * .68)], pos, cap, n=n, rot=rot)
        for k in range(spots):
            a = k * 2.4 + self.r.random()
            f = (.0, .52, .5, .55, .72, .7, .66)[k % 7]
            zz = h + r * (.68 if f == 0 else .62 if f < .6 else .5)
            s = r * (.2 if f else .24)
            self.lathe([(s, -s * .3), (s * .7, s * .35), (0, s * .5)], P(math.cos(a) * r * f, math.sin(a) * r * f, zz), spot, n=5, rot=rot, mat=GLOW if glow else MATTE)
        return self

    def ring(self, R, r, pos, col, n=20, k=6, mat=SHINY, rot=(0, 0, 0), sq=1.0, tone=.03):
        b = bmesh.new()
        rs = []
        for i in range(n):
            a = i * math.tau / n
            rs.append([b.verts.new(((R + math.cos(j * math.tau / k) * r) * math.cos(a), (R + math.cos(j * math.tau / k) * r) * math.sin(a), math.sin(j * math.tau / k) * r * sq)) for j in range(k)])
        for i in range(n):
            for j in range(k):
                b.faces.new((rs[i][j], rs[(i + 1) % n][j], rs[(i + 1) % n][(j + 1) % k], rs[i][(j + 1) % k]))
        self._finish(b, pos, rot, 0, 0, col, mat, tone, True)
        return self

    def gem(self, r, h0, h1, pos, col, n=6, mat=GLOW, rot=(0, 0, 0), tone=.12):
        """a crystal: a belt with a point below (h0) and above (h1), every facet its own tone"""
        b = bmesh.new()
        ring = [b.verts.new((math.cos(i * math.tau / n) * r, math.sin(i * math.tau / n) * r, 0)) for i in range(n)]
        t, d = b.verts.new((0, 0, h1)), b.verts.new((0, 0, -h0))
        q = Matrix.Translation(Vector(pos)) @ Euler(rot, "XYZ").to_matrix().to_4x4()
        b.free()
        for i in range(n):
            a0, a1 = i * math.tau / n, (i + 1) * math.tau / n
            for top in (h1, -h0):
                f = bmesh.new()
                A = f.verts.new((math.cos(a0) * r, math.sin(a0) * r, 0)); B = f.verts.new((math.cos(a1) * r, math.sin(a1) * r, 0)); C = f.verts.new((0, 0, top))
                f.faces.new((A, B, C) if top > 0 else (B, A, C))
                f.transform(q)
                f.faces.ensure_lookup_table(); f.faces[0].tag = False
                self._add(f, col, mat, 0, tone * 2, False)
        return self

    def hull(self, w, col=HOT):
        """an inside-out shell round everything so far: shows as a rim of light round the shape"""
        self.bm.normal_update()
        b = bmesh.new(); vs = {}
        for f in self.bm.faces:
            for v in f.verts:
                k = tuple(round(x, 3) for x in v.co)
                n = vs.setdefault(k, [v.co.copy(), Vector()]); n[1] += f.normal
        nv = {k: b.verts.new(p + (n.normalized() if n.length > 0 else Vector((0, 0, 1))) * w) for k, (p, n) in vs.items()}
        for f in self.bm.faces:
            a = [nv[tuple(round(x, 3) for x in v.co)] for v in f.verts]
            if len(set(a)) == len(a):
                try: b.faces.new(list(reversed(a)))
                except ValueError: pass
        for f in b.faces: f.tag = False
        self._add(b, col, GLOW, 0, 0, True)
        return self
