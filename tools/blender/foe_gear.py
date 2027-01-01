# What the ranged enemies are made of: thorn marksman and his rifle, the mortar's horn, the dervish, the spit moth's sac,
# and the burrower's mound of earth. 2027-01-01, from c_items.py (whose pieces of these names are no longer used).
#   blender -b -P foe_gear.py   ->  models/monsters/Gear.glb; then enemy_rigs.py marksman puffball moth, then skin_paint.py
# Colours in the corners (linear), alpha as in item.gdshader (0 matte, .12 shiny, .5 soft glow, 1 glow). For
# shaders/foe_gear.gdshader every corner also keeps the spot it had at rest (UV, UV2.x) and what it is made of (UV2.y). UV2.x lies 10 m
# below zero: the outline and the see-through silhouette take it for cloth that swings when it is above (hero_sway.gdshaderinc). Kinds:
#   0 bark and roots, 1 cloth, 2 horn, thorn, bone, 3 leather, 4 mushroom skin, 5 dull metal, 6 wet skin, 7 soil
# Blender is Z up; -Y here is +Z (the front) in Godot.
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import c_lib
from c_lib import *
K = Kit(); R90 = math.pi / 2
KINDS = {}                 # colour -> what it is
def of(kind, *cols):
    for c in cols: KINDS[tuple(round(x, 3) for x in c)] = kind
    return cols[0]
class I(c_lib.I):
    def __init__(self, *a): super().__init__(*a); self.kd = self.bm.faces.layers.int.new("kd")
    def _add(self, b, col, mat, edge, tone, smooth):
        n = len(self.bm.faces); super()._add(b, col, mat, edge, tone, smooth); k = KINDS.get(tuple(round(x, 3) for x in col), 0); self.bm.faces.ensure_lookup_table()
        for f in self.bm.faces[n:]: f[self.kd] = k
    def fin(self, **a):
        o = super().fin(**a); me = o.data; kd = me.attributes["kd"].data; u = me.uv_layers.new(name="UVMap"); v = me.uv_layers.new(name="spot")
        for p in me.polygons:
            for l in p.loop_indices: c = me.vertices[me.loops[l].vertex_index].co; u.data[l].uv = (c.x, 1 - c.z); v.data[l].uv = (c.y - 10, 1 - kd[p.index].value)   # (the file turns v over)
        flat = {p.index for p in me.polygons if kd[p.index].value in (0, 2, 3, 5)}; of_ = {}; sh = me.attributes.get("sharp_edge")   # cloth, caps and earth have no hard edges
        for p in me.polygons:
            for l in p.loop_indices: of_.setdefault(me.loops[l].edge_index, []).append(p.index)
        if sh:
            for e, ps in of_.items():
                if not any(p in flat for p in ps): sh.data[e].value = False
        me.attributes.remove(me.attributes["kd"]); return o
WOODS = of(0, BARK, WOOD, (.42, .26, .16), (.40, .27, .17), (.30, .33, .15), (.32, .36, .16), (.26, .34, .14), (.45, .30, .18), (.20, .13, .10))
LEATHER = of(3, (.20, .12, .08), (.32, .19, .11), (.36, .22, .14), (.36, .22, .13), (.34, .20, .12), (.30, .18, .11), (.24, .17, .13), (.30, .18, .12), (.16, .09, .06))
THORN, EYE = of(2, (.66, .55, .40)), (1.0, .22, .14); of(2, CREAM, (.93, .86, .70)); BELT = of(3, (.38, .29, .20)); of(4, (.75, .6, .42))
def _loft(m, rings, col, mat=MATTE, inner=None, closed=True):   # rings of points -> a skin; inner: the colour of its other side
    for flip in ((0, 1) if inner else (0,)):
        b = bmesh.new(); rs = []
        for i, r in enumerate(rings):
            c = sum((Vector(p) for p in r), Vector()) / len(r)
            rs.append([b.verts.new(Vector(p) if not flip else c + (Vector(p) - c) * .965) for p in r])
        n = len(rs[0])
        for a, c in zip(rs, rs[1:]):
            for i in range(n if closed else n - 1): q = (a[i], c[i], c[(i + 1) % n], a[(i + 1) % n]); b.faces.new(q if not flip else q[::-1])
        m._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, inner if flip else col, mat, 0, True)
def rifle():
    m = I(K, "rifle"); E = (1.0, .24, .14)
    m.tube([(0, .42, -.12), (0, .22, -.04), (0, 0, 0), (0, -.4, .015), (0, -.8, 0), (0, -1.28, .02)], .085, BARK, n=7, mat=MATTE, taper=.5)
    m.tube([(.05, .1, .05), (.07, -.2, -.05), (-.06, -.45, -.04), (-.03, -.7, .06), (.05, -.95, .02), (0, -1.2, -.03)], .032, (.42, .26, .16), n=5, mat=MATTE, taper=.6)
    m.poly([(-.10, -.16), (.10, -.2), (.06, .05), (-.06, .06)], .08, (0, .42, -.12), (.36, .22, .14), bevel=.02, rot=(0, 0, R90))
    for k in range(5): m.lathe([(.035, 0), (.02, .1), (0, .22)], (0, -.25 - k * .2, .05), THORN, n=5, rot=(-.5, 0, 0), mat=SHINY)
    m.blob(.11, (0, -.02, .12), E, sub=2, bump=.15, mat=SOFT, sc=(.9, 1.3, .9)); m.ring(.085, .025, (0, -.16, .12), BARK, n=9, k=5, rot=(R90, 0, 0), mat=MATTE); m.blob(.06, (0, -.19, .12), (1.0, .75, .6), sub=1, mat=GLOW)
    for k in range(4): a = k * R90; m.tube([(math.cos(a) * .04, -1.2, math.sin(a) * .04), (math.cos(a) * .1, -1.33, math.sin(a) * .1), (math.cos(a) * .05, -1.46, math.sin(a) * .05)], .022, THORN, n=4, taper=.2)
    m.blob(.055, (0, -1.35, .0), E, sub=1, mat=GLOW); m.fin(ao=.4)
HORN, INSIDE, RIDGE = of(4, (.62, .41, .25)), of(4, (.46, .25, .16)), of(4, (.50, .31, .20))
def mortar():   # a trumpet mushroom you could post a melon in, with a thick rolled lip; base at 0
    m = I(K, "mortar"); n = 30
    prof = [(.30, -.12), (.262, .05), (.272, .25), (.325, .45), (.42, .62), (.53, .715), (.615, .735), (.668, .765), (.672, .805), (.635, .832), (.575, .822), (.49, .765), (.39, .63), (.325, .5)]
    def row(r, z): w = max(0, min(1, z / .7)); return [(math.cos(a) * r * (1 + .05 * w * math.sin(a * 5 + .6) + .02 * w * math.sin(a * 11)), math.sin(a) * r * (1 + .05 * w * math.sin(a * 5 + .6) + .02 * w * math.sin(a * 11)), z + .035 * w * w * math.sin(a * 3 + 1)) for a in [k * math.tau / n for k in range(n)]]
    rs = [row(r, z) for r, z in prof]; rs = [r[::-1] for r in rs]; _loft(m, rs[:10], HORN); _loft(m, rs[9:], INSIDE)
    m.cyl(.36, .36, .02, (0, 0, .55), (.95, .46, .12), n=14, mat=SOFT, bevel=0)
    for k in range(10):   # folds running up the outside, as on a chanterelle
        a = k * math.tau / 10 + .1; m.tube([(math.cos(a + t * .12) * r, math.sin(a + t * .12) * r, z) for t, (r, z) in enumerate(((.268, .06), (.285, .28), (.345, .47), (.47, .65), (.585, .715)))], .022, RIDGE, n=4, mat=MATTE, taper=.5)
    for k in range(5): a = k * 1.3; m.blob(.045, (math.cos(a) * .18, math.sin(a) * .18, .58 + .03 * (k % 2)), (1.0, .66, .26), sub=1, mat=SOFT)
    m.ring(.29, .05, (0, 0, .02), BARK, n=14, k=5, mat=MATTE); CAP = of(4, (.56, .15, .11)); CAP2 = of(4, (.24, .46, .45)); m.shroom((.28, -.12, .1), .11, .1, cap=CAP, rot=(.5, .9, 0), n=10); m.shroom((-.26, -.18, .02), .08, .08, rot=(.6, -.8, 0), n=9, spots=3, cap=CAP2); m.fin(ao=.5)
def sac():
    m = I(K, "sac"); f = lambda d: .36 * (1 + .06 * noise.noise(d * 3)) * (1 + .25 * max(0, -d.z)); m.blob(1, (0, 0, 0), (.50, .72, .14), sub=3, surf=f, mat=SHINY, sc=(1, 1.25, .92))
    for k in range(7):
        a = k * math.tau / 7; pts = []
        for i in range(6): t = .25 + i * .42; d = Vector((math.sin(t) * math.cos(a + i * .1), math.sin(t) * math.sin(a + i * .1), math.cos(t))); q = d * (f(d) + .004); pts.append((q.x, q.y * 1.25, q.z * .92))
        m.tube(pts, .022, (.22, .32, .06), n=4, mat=MATTE, taper=.3)
    for k in range(6): a = k * 1.05; d = Vector((math.cos(a) * .7, math.sin(a) * .7, -.7)); q = d * f(d); m.blob(.042, (q.x, q.y * 1.25, q.z * .92), (.55, .68, .22), sub=2, mat=MATTE)
    m.fin(ao=.2)

# ---------------- Spore dervish: its own body, nothing of the shaman's ----------------
NAVY, ROYAL, SKY, BRASS, SKIN, THREAD, VOID = of(1, (.12, .14, .29)), of(1, (.16, .19, .41)), of(1, (.22, .29, .48)), of(5, (.56, .43, .24)), of(6, (.20, .22, .36)), of(1, (.52, .57, .66)), of(6, (.035, .04, .10)); ICE = (.45, .84, 1.0)
HEM = of(1, (.44, .36, .25))   # a stitched border, dull gold thread
def _shade(o, f):   # f(where) -> a multiplier for the cloth (not for what glows)
    me = o.data; at = me.color_attributes[0].data
    for l in me.loops:
        c = at[l.index].color
        if c[3] < .3: k = f(me.vertices[l.vertex_index].co); at[l.index].color = (min(1, c[0] * k), min(1, c[1] * k), min(1, c[2] * k), c[3])
def dervish():   # chest, shoulder cape, hooded head and hat; the waist is at .98. No legs: it hangs over the floor in its robe
    m = I(K, "dervish")
    m.lathe([(.135, .93), (.15, 1.0), (.185, 1.12), (.215, 1.26), (.19, 1.38), (.10, 1.46)], (0, 0, 0), ROYAL, n=18, squash=(1.12, .86))
    for s in (-1, 1): m.tube([(s * .15, -.115, 1.36), (s * .085, -.178, 1.23), (s * .01, -.163, 1.08)], .020, HEM, n=6, mat=MATTE)   # crossed collar
    m.ring(.158, .05, (0, 0, .985), BELT, n=20, k=6, mat=MATTE, sq=1.25, rot=(0, 0, 0)); m.gem(.055, .065, .065, (0, -.19, .985), ICE, n=6)
    n = 40   # the shoulder cape: eight soft points
    ring = lambda r, z, w, d: [(math.cos(k * math.tau / n) * r * (1 + w * math.cos(k * math.tau / n * 8)) * 1.12, math.sin(k * math.tau / n) * r * (1 + w * math.cos(k * math.tau / n * 8)), z - d * (.5 + .5 * math.cos(k * math.tau / n * 8))) for k in range(n)]
    rings = [ring(.095, 1.47, 0, 0), ring(.17, 1.435, 0, 0), ring(.25, 1.36, .015, .01), ring(.315, 1.25, .03, .04), ring(.35, 1.16, .05, .085)]
    _loft(m, rings, NAVY, inner=SKY); m.tube([Vector(p) for p in rings[-1]] + [Vector(rings[-1][0])], .010, HEM, n=4, mat=MATTE)
    m.lathe([(.10, 1.42), (.15, 1.46), (.165, 1.52), (.15, 1.55), (.11, 1.53)], (0, 0, 0), ROYAL, n=16)   # neck scarf
    m.blob(.155, (0, .012, 1.655), VOID, sub=3, sc=(1, 1, 1.12))   # a face of shadow
    hood = [[(math.cos(a) * r, math.sin(a) * r * .98 + .02, z) for a in [math.radians(-52 + (284 * k / 22)) for k in range(23)]] for r, z in ((.165, 1.50), (.188, 1.58), (.196, 1.67), (.188, 1.76), (.165, 1.84))]
    _loft(m, hood, ROYAL, inner=NAVY, closed=False)
    for s in (0, -1): m.tube([Vector(r[s]) for r in hood], .013, HEM, n=5, mat=MATTE)
    for s in (-1, 1): m.blob(.034, (s * .058, -.138, 1.675), ICE, sub=2, mat=GLOW, sc=(1.15, .5, .85), rot=(0, s * .30, 0))
    n = 28; q = Euler((-.09, 0, 0)).to_matrix(); O = Vector((0, .01, 1.80))   # the hat: a broad brim that dips and rises
    br = lambda r, z, w: [O + q @ Vector((math.cos(k * math.tau / n) * r, math.sin(k * math.tau / n) * r, z + w * math.cos(k * math.tau / n * 2 + .5))) for k in range(n)]
    brim = [br(.15, .02, 0), br(.24, .0, .004), br(.33, -.018, .018), br(.375, -.012, .03)]
    _loft(m, brim, NAVY, inner=SKY); m.tube([Vector(p) for p in brim[-1]] + [Vector(brim[-1][0])], .011, HEM, n=5, mat=MATTE)
    pts = [(0, .01, 1.80), (0, .02, 1.92), (0, .045, 2.05), (.015, .10, 2.18), (.05, .19, 2.27), (.10, .29, 2.27), (.13, .35, 2.19)]; rad = [.185, .158, .125, .092, .062, .038, .018]; rs = []
    for i, p in enumerate(pts):
        d = (Vector(pts[min(i + 1, 6)]) - Vector(pts[max(i - 1, 0)])).normalized(); u = Vector((1, 0, 0)); u = (u - d * u.dot(d)).normalized(); v = d.cross(u)
        rs.append([Vector(p) + (u * math.cos(k * math.tau / 18) + v * math.sin(k * math.tau / 18)) * rad[i] for k in range(18)])
    _loft(m, [r[::-1] for r in rs][::-1], NAVY); m.ring(.178, .024, (0, .013, 1.845), BELT, n=20, k=6, mat=MATTE, rot=(-.09, 0, 0)); m.blob(.045, (.135, .365, 2.13), ICE, sub=2, mat=GLOW)
    m.gem(.036, .05, .05, (0, -.178, 1.862), ICE, n=5)
    o = m.fin(ao=.45, ao_dist=.3); _shade(o, lambda p: 1.0 + .35 * max(0, (p.z - 1.85) / .4) if p.z > 1.85 else .85 + .3 * max(0, min(1, (p.z - .95) / .5)))
def dervish_robe():   # hung at the waist (0), hem .86 below; it turns, and flares when it spins
    m = I(K, "dervish_robe"); n = 60; F = 10
    def row(r, z, w, tw=0.0, dip=0.0): return [(math.cos(k * math.tau / n + tw) * r * (1 + w * math.cos(k * math.tau / n * F)), math.sin(k * math.tau / n + tw) * r * (1 + w * math.cos(k * math.tau / n * F)), z - dip * math.cos(k * math.tau / n * F)) for k in range(n)]
    under = [row(.145, .02, 0), row(.20, -.10, .02, .03), row(.29, -.28, .05, .07), row(.39, -.48, .075, .12), row(.49, -.67, .09, .18), row(.56, -.81, .10, .23, .015), row(.60, -.87, .11, .26, .02)]
    _loft(m, under, ROYAL, inner=of(1, (.10, .12, .22))); m.tube([Vector(p) for p in under[-1]] + [Vector(under[-1][0])], .012, SKY, n=4, mat=MATTE)
    band = [[(p[0] * 1.012, p[1] * 1.012, p[2]) for p in row(.49 + .07 * t, -.67 - .14 * t, .09 + .01 * t, .18 + .05 * t, .015 * t)] for t in (.35, .62)]; _loft(m, band, HEM, mat=MATTE)
    P = 10; N = 60   # over it, petals with a gold edge
    pet = lambda r, z, d, w: [(math.cos(k * math.tau / N + .1) * r * (1 + w * math.cos(k * math.tau / N * P)), math.sin(k * math.tau / N + .1) * r * (1 + w * math.cos(k * math.tau / N * P)), z - d * (abs(math.cos(k * math.tau / N * P / 2)) ** 1.4)) for k in range(N)]
    over = [pet(.155, .03, 0, 0), pet(.225, -.075, 0, .015), pet(.30, -.18, .05, .03), pet(.365, -.27, .14, .04)]
    _loft(m, over, NAVY, inner=SKY); m.tube([Vector(p) for p in over[-1]] + [Vector(over[-1][0])], .009, HEM, n=4, mat=MATTE)
    q = random.Random(8)
    for k in range(20):   # a scatter of small stars on the cloth
        a = q.random() * math.tau; t = q.uniform(.0, .8); i = 3 + min(2, int(t * 3)); j = int(a / math.tau * n) % n; A, B = Vector(under[i][j]), Vector(under[i + 1][j]); p = A.lerp(B, q.random()); m.blob(q.uniform(.009, .017), p + Vector((p.x, p.y, 0)).normalized() * .006, THREAD, sub=1, mat=MATTE)
    o = m.fin(ao=.45, ao_dist=.25); _shade(o, lambda p: .78 + .42 * max(0, min(1, -p.z / .87)))
def dervish_arms():   # each from its shoulder (0) out along X: a wide hanging sleeve and an open hand
    for s, name in ((-1, "dervish_arm_l"), (1, "dervish_arm_r")):
        m = I(K, name); n = 20; rings = []
        for x, r, drop, y in ((-.05, .075, 0, 0), (.06, .095, .0, 0), (.17, .10, .015, -.01), (.28, .115, .05, -.025), (.37, .145, .10, -.045), (.43, .175, .155, -.06)):
            rings.append([(s * (x + (.05 * max(0, -math.sin(a)) if x > .3 else 0)), y + math.cos(a) * r * .72, -drop * .55 + math.sin(a) * r * (1 + (drop * 3.2 if math.sin(a) < 0 else -drop * .8))) for a in [k * math.tau / n for k in range(n)]])
        if s > 0: rings = [r[::-1] for r in rings]
        _loft(m, rings, ROYAL, inner=SKY); m.tube([Vector(p) for p in rings[-1]] + [Vector(rings[-1][0])], .012, HEM, n=5, mat=MATTE)
        m.tube([(s * .10, 0, 0), (s * .33, -.03, -.01), (s * .50, -.07, .015)], .046, NAVY, n=9, mat=MATTE, taper=.8); m.ring(.043, .013, (s * .475, -.063, .012), BRASS, n=12, k=5, mat=SHINY, rot=(0, R90, 0))
        h = Vector((s * .54, -.078, .022)); m.blob(.052, h, SKIN, sub=2, sc=(1.15, 1.0, .6))
        for f in range(4): y = (f - 1.5) * .027; m.tube([h + Vector((s * .03, y, 0)), h + Vector((s * .085, y * 1.35, .012)), h + Vector((s * .125, y * 1.5, .05))], .0145, SKIN, n=6, mat=MATTE, taper=.6)
        m.tube([h + Vector((0, -.04, .01)), h + Vector((s * .03, -.075, .035)), h + Vector((s * .055, -.08, .07))], .015, SKIN, n=6, mat=MATTE, taper=.6)
        o = m.fin(ao=.4, ao_dist=.25); _shade(o, lambda p: .9 + .5 * min(1, abs(p.x) / .45))
def dervish_orb():   # three of these go round it
    m = I(K, "dervish_orb"); m.blob(.062, (0, 0, 0), ICE, sub=2, mat=GLOW); m.ring(.098, .009, (0, 0, 0), BRASS, n=18, k=5, mat=SHINY, rot=(.5, .3, 0)); m.fin(ao=0)

# ---------------- Thorn marksman: a hunter grown out of bramble, one red eye under a wide cap ----------------
BRAM, CLOAK, CLOAK2, CLOAK3, HAT, GILL = of(0, (.33, .24, .18)), of(1, (.40, .17, .15)), of(1, (.29, .13, .14)), of(1, (.47, .22, .18)), of(4, (.42, .135, .11)), of(4, (.70, .57, .43))
def _rags(m, z, r, l, n, col, out, sq=.82, seed=0, back=0):   # a row of torn cloth points hanging round the body
    q = random.Random(seed)
    for k in range(n):
        a = k * math.tau / n + q.uniform(-.06, .06); w = math.pi / n * 1.35; L = l * q.uniform(.8, 1.2)
        if back and math.sin(a) < -.35: continue   # open at the front (-Y)
        P = lambda a, r, z: (math.cos(a) * r, math.sin(a) * r * sq, z)
        for f in (1, -1):
            b = bmesh.new(); vs = [b.verts.new(p) for p in (P(a - w, r, z), P(a + w, r, z), P(a + w * .8, r + out * .6, z - L * .55), P(a + w * .1, r + out, z - L), P(a - w * .8, r + out * .6, z - L * .55), P(a, r + .035 + out * .5, z - L * .4))]
            for t in ((0, 1, 5), (1, 2, 5), (2, 3, 5), (3, 4, 5), (4, 0, 5)): b.faces.new([vs[i] for i in (t if f > 0 else t[::-1])])
            if f < 0:
                for v in vs: v.co *= .992
            m._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, tuple(c * (1 if f > 0 else .6) for c in col), MATTE, .05, True)
def marksman():   # floor at 0, 2.1 tall. The rifle (rifle(), at x .28, 1.35 up) lies in its hands
    m = I(K, "marksman")
    m.lathe([(.10, .82), (.19, .90), (.20, 1.02), (.235, 1.22), (.27, 1.40), (.20, 1.52), (.09, 1.58)], (0, .02, 0), BRAM, n=12, squash=(1.1, .85))
    for k in range(5):   # stems wound up the body
        a = k * 1.26; m.tube([(math.cos(a + i * .5) * (.19 + .02 * i), (math.sin(a + i * .5) * (.19 + .02 * i)) * .85 + .02, .86 + i * .14) for i in range(5)], .032, (.40, .27, .17) if k % 2 else (.30, .33, .15), n=5, mat=MATTE, taper=.6)
    m.ring(.225, .045, (0, .02, .93), (.20, .12, .08), n=16, k=6, mat=MATTE, sq=1.4); m.blob(.06, (0, -.225, .93), THORN, sub=1, mat=MATTE, sc=(1.1, .5, 1))
    for s in (-1, 1): m.poly([(-.06, 0), (.06, 0), (.05, -.16), (-.05, -.16)], .07, (s * .19, -.10, .90), (.32, .19, .11), bevel=.012, rot=(R90, 0, s * .9))
    _rags(m, 1.02, .25, .62, 13, CLOAK2, .20, seed=3, back=1); _rags(m, 1.30, .30, .50, 13, CLOAK, .16, seed=4, back=1); _rags(m, 1.56, .16, .36, 12, CLOAK3, .24, seed=5)
    m.tube([(.0, -.26, 1.46), (-.17, -.17, 1.50), (-.24, .02, 1.54), (-.12, .2, 1.56), (.12, .2, 1.56), (.24, .02, 1.54), (.17, -.17, 1.50), (0, -.26, 1.46)], .065, CLOAK, n=8, mat=MATTE)   # scarf
    m.tube([(-.05, -.27, 1.45), (-.09, -.31, 1.32), (-.07, -.30, 1.18)], .05, CLOAK, n=6, mat=MATTE, taper=.5)
    m.blob(.165, (0, -.06, 1.70), (.20, .13, .10), sub=3, bump=.12, sc=(.95, 1.0, 1.05))   # face: bark in shade
    m.ring(.072, .022, (.045, -.205, 1.70), (.45, .30, .18), n=12, k=5, mat=MATTE, rot=(R90, 0, 0)); m.blob(.058, (.045, -.20, 1.70), EYE, sub=2, mat=GLOW, sc=(1, .6, 1)); m.blob(.022, (.045, -.238, 1.70), (1, .9, .7), sub=1, mat=GLOW)
    m.tube([(-.11, -.19, 1.73), (-.07, -.215, 1.70), (-.03, -.22, 1.71)], .016, (.10, .06, .05), n=4, mat=MATTE)   # the other one: shut
    for k in range(5): m.lathe([(.016, 0), (0, -.06)], (-.07 + k * .035, -.205, 1.615), THORN, n=4, mat=MATTE)
    # the hat: a wide red cap, its front edge pulled down, a band of vine and three long thorns
    rt = (.04, .05, 0)
    m.lathe([(.10, -.02), (.34, -.055), (.43, -.045), (.445, -.015), (.40, .035), (.27, .075), (.21, .13), (.185, .24), (.12, .325), (0, .35)], (0, .0, 1.845), HAT, n=30, rot=rt); m.lathe([(.10, .0), (.33, -.03), (.425, -.035), (.33, -.062), (.10, -.03)], (0, .0, 1.837), GILL, n=30, rot=rt)
    m.ring(.215, .024, (0, -.005, 1.955), (.26, .34, .14), n=16, k=5, mat=MATTE, rot=rt)
    for a, r, z, s in ((.3, .33, .055, .042), (1.5, .36, .045, .05), (2.6, .32, .06, .036), (3.7, .37, .04, .045), (5.3, .35, .05, .04), (4.4, .15, .29, .036), (.9, .13, .30, .034)): m.blob(s, (math.cos(a) * r, math.sin(a) * r - .04 * z, 1.845 + z + .04 * math.sin(a) * r), CREAM, sub=1, sc=(1, 1, .5))
    for k in range(3): m.lathe([(.024, 0), (.018, .16), (0, .34)], (.15 + k * .035, .05 + k * .04, 1.95), THORN, n=5, mat=MATTE, rot=(-.5 - k * .16, .35 + k * .12, 0))
    # a bundle of thorns on its back
    m.lathe([(.075, 0), (.10, .10), (.105, .42), (.115, .46), (.08, .46)], (-.10, .30, 1.05), (.30, .18, .11), n=9, rot=(.12, -.35, 0))
    for k in range(5): a = k * 1.26; m.lathe([(.018, 0), (.014, .20), (0, .32)], (-.255 + math.cos(a) * .045, .25 + math.sin(a) * .045, 1.45), THORN, n=4, mat=MATTE, rot=(.12, -.35, 0))
    # arms on the rifle: the right hand at the lock, the left one out under the barrel
    for pts, r in (([(.24, .02, 1.42), (.44, .06, 1.24), (.41, -.12, 1.16), (.30, -.27, 1.27)], .068), ([(-.24, .0, 1.42), (-.31, -.22, 1.22), (-.06, -.52, 1.18), (.22, -.76, 1.29)], .066)):
        m.tube(pts, r, BRAM, n=8, mat=MATTE, taper=.75); m.tube([Vector(pts[0]), Vector(pts[0]).lerp(Vector(pts[1]), .75)], r * 1.35, CLOAK, n=8, mat=MATTE, taper=1.1)
        h = Vector(pts[-1]); w = Vector(pts[-2]); m.tube([w.lerp(h, .25), w.lerp(h, .62)], r * 1.18, (.36, .22, .13), n=8, mat=MATTE)
        for f in range(4): y = (f - 1.5) * .038; m.tube([h + Vector((-.02, y, -.01)), h + Vector((.05, y, .0)), h + Vector((.055, y, .085)), h + Vector((.0, y, .115))], .019, BRAM, n=4, mat=MATTE, taper=.7)
        for k in range(3): t = Vector(pts[1]).lerp(Vector(pts[2]), k / 2); m.lathe([(.018, 0), (0, .10)], t + Vector((0, .03, -.02)), THORN, n=4, mat=MATTE, rot=(-1.9, 0, .4 * k))
    for s in (-1, 1):
        for k in range(3): m.lathe([(.03, 0), (.018, .10), (0, .22 - k * .04)], (s * (.20 + k * .035), .04 - k * .06, 1.52 - k * .02), THORN, n=5, mat=MATTE, rot=(.2 + k * .25, s * (.45 + k * .25), 0))
    m.fin(ao=.5, ao_dist=.35)
def marksman_leg():   # hangs from the hip (0), foot at -.88, toes to -Y; the same one both sides
    m = I(K, "marksman_leg")
    m.tube([(0, 0, .02), (.015, -.05, -.22), (0, -.03, -.42), (0, .05, -.64), (0, .03, -.80)], .095, BRAM, n=8, mat=MATTE, taper=.62); m.tube([(0, 0, .04), (.01, -.045, -.2), (.003, -.035, -.36)], .108, (.24, .17, .13), n=8, mat=MATTE, taper=.85)
    m.tube([(.05, -.06, -.1), (-.06, -.09, -.25), (.05, -.08, -.42), (-.04, .0, -.58), (.03, .06, -.72)], .026, (.32, .36, .16), n=5, mat=MATTE, taper=.6)
    m.lathe([(.075, -.72), (.095, -.62), (.10, -.52), (.085, -.50)], (0, .03, 0), (.34, .20, .12), n=9); m.ring(.098, .016, (0, .03, -.56), (.16, .09, .06), n=9, k=4, mat=MATTE)
    m.blob(.10, (0, -.02, -.82), (.30, .18, .11), sub=2, bump=.1, sc=(.85, 1.35, .62))
    for k in range(3): m.tube([(.05 * (k - 1), -.09, -.83), (.075 * (k - 1), -.17, -.845), (.09 * (k - 1), -.24, -.872)], .034, BRAM, n=5, mat=MATTE, taper=.35)
    m.lathe([(.024, 0), (0, .12)], (0, -.11, -.38), THORN, n=5, mat=MATTE, rot=(1.1, 0, 0)); m.fin(ao=.4, ao_dist=.3)

# ---------------- The burrower's mound: earth pushed up from below, clods and torn roots ----------------
def mound():
    SOIL, CLOD, CLOD2, ROOT, WORM = of(7, (.30, .22, .17)), of(7, (.36, .27, .21)), of(7, (.27, .21, .18)), of(0, (.44, .34, .24)), (.95, .30, .22)
    m = I(K, "mound"); q = random.Random(4); n = 26; rs = []
    for r, z in ((1.24, -.10), (1.12, .02), (.92, .11), (.68, .21), (.42, .30), (.18, .345), (.03, .35)):
        rs.append([(math.cos(a) * r * (1 + .10 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, 3)))), math.sin(a) * r * 1.1 * (1 + .10 * noise.noise(Vector((math.cos(a) * 2, math.sin(a) * 2, 3)))), z + (.15 * noise.noise(Vector((math.cos(a) * r * 3.6, math.sin(a) * r * 3.6, 9))) if z > 0 else 0)) for a in [k * math.tau / n for k in range(n)]])
    _loft(m, [r[::-1] for r in rs], SOIL)
    for k in range(17):   # clods, bigger towards the top, crumbs at the foot
        a = k * 2.4 + q.uniform(-.2, .2); d = .16 + .98 * (k / 16) ** .75; z = .345 * (1 - (d / 1.2) ** 1.5); s = q.uniform(.11, .19) * (1.15 - .5 * d)
        m.blob(s, (math.cos(a) * d, math.sin(a) * d * 1.1, z + s * .15), CLOD if k % 3 else CLOD2, sub=3 if k < 3 else 2, bump=.38, freq=1.5, sc=(1.15, 1.0, .72), rot=(q.uniform(-.4, .4), q.uniform(-.4, .4), a), tone=.16)
    for k in range(22): a = k * 2.4 + 1; d = q.uniform(.55, 1.28); m.blob(q.uniform(.035, .07), (math.cos(a) * d, math.sin(a) * d * 1.1, max(.01, .345 * (1 - (d / 1.2) ** 1.5) + .02)), CLOD if k % 2 else CLOD2, sub=1, bump=.3, tone=.2)   # crumbs
    for k in range(7):   # roots it tore through
        a = k * .93 + .3; r0 = q.uniform(.25, .6); z = lambda d: .36 * max(0, 1 - (d / 1.2) ** 1.5); p = [(math.cos(a + i * .16 * (1 if k % 2 else -1)) * (r0 + i * .17), math.sin(a + i * .16 * (1 if k % 2 else -1)) * (r0 + i * .17) * 1.1, z(r0 + i * .17) + (.10 if i in (1, 2) else .0) * (k % 3 > 0) + .015) for i in range(4)]
        m.tube(p, .024, ROOT, n=4, mat=MATTE, taper=.35)
    for k in range(4): a = k * 1.57 + .5; m.tube([(math.cos(a + i * .2) * (.2 + i * .15), math.sin(a + i * .2) * (.2 + i * .15) * 1.1, .352 * (1 - ((.2 + i * .15) / 1.2) ** 1.5) + .012) for i in range(4)], .014, WORM, n=3, mat=SOFT, taper=.4)   # its glow in the cracks
    m.fin(ao=.5, ao_dist=.35)

for f in (rifle, mortar, sac, dervish, dervish_robe, dervish_arms, dervish_orb, marksman, marksman_leg, mound): f()
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../models/monsters/Gear.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=False, export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_texcoords=True, export_animations=False, export_skins=False, export_morph=False)
for o in K.objs: print("GEAR %-14s tris %5d" % (o.name, sum(len(p.vertices) - 2 for p in o.data.polygons)))
