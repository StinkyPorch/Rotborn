# Everything small in play: drops, shots, blades, the Rot Heart, the cursed shrine, enemy gear.
#   blender -b -P tools/blender/c_items.py   ->  models/items/Items.glb   (item_kit.gd)
# Blender is Z up; -Y here is +Z (the front, and the way a shot flies is -Z = +Y here) in Godot.
import os, sys, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c_lib import *
K = Kit()
R90 = math.pi / 2
rnd = random.Random(5)

# ---------------- Drops ----------------
def xp():   # a glowing soul seed cupped by three curling petals
    m = I(K, "xp")
    m.gem(.10, .15, .19, (0, 0, .0), T, n=5)
    for k in range(3):
        a = k * math.tau / 3
        c, s = math.cos(a), math.sin(a)
        m.tube([(0, 0, -.2), (c * .12, s * .12, -.13), (c * .185, s * .185, .0), (c * .13, s * .13, .14)], .034, (.62, .74, .72), n=4, mat=SOFT, taper=.15)
    m.fin()

def coin():
    m = I(K, "coin")
    m.lathe([(.235, -.028), (.262, -.045), (.30, -.028), (.30, .028), (.262, .045), (.235, .028)], (0, 0, 0), GOLD, n=18, mat=SHINY, rot=(R90, 0, 0), tone=0)
    m.cyl(.238, .238, .05, (0, 0, 0), (.86, .52, .10), n=18, mat=SHINY, bevel=0, rot=(R90, 0, 0), smooth=False)
    for s in (-1, 1):   # a mushroom stamped on both sides
        cap = [(-.15, .0), (-.02, -.015), (.02, -.015), (.15, .0), (.12, .09), (.05, .14), (-.05, .14), (-.12, .09)]
        m.poly(cap, .03, (0, s * .032, 0), (1.0, .88, .45), mat=SOFT, bevel=.008)
        m.poly([(-.045, -.15), (.045, -.15), (.03, -.01), (-.03, -.01)], .03, (0, s * .032, 0), (1.0, .82, .36), mat=SOFT, bevel=.006)
    m.fin(ao=.3)

def potion():
    m = I(K, "potion")
    m.lathe([(0, -.29), (.13, -.28), (.24, -.18), (.285, -.03), (.25, .10), (.14, .20), (.085, .25)], (0, 0, 0), (1.0, .10, .20), n=12, mat=SOFT)
    m.lathe([(.085, .24), (.08, .36), (.115, .38), (.115, .42), (.08, .43)], (0, 0, 0), (1.0, .55, .58), n=10, mat=SHINY)
    m.lathe([(.07, .40), (.085, .50), (.07, .55), (0, .56)], (0, 0, 0), (.62, .42, .24), n=8)
    m.ring(.098, .022, (0, 0, .27), GOLD, n=12, k=5)
    for s in (-1, 1):   # a heart on each side
        h = [(0, -.13), (.12, .0), (.125, .07), (.065, .11), (0, .06), (-.065, .11), (-.125, .07), (-.12, .0)]
        m.poly(h, .05, (0, s * .265, -.04), (1.0, .86, .84), mat=GLOW, bevel=.012, rot=(0, 0, 0))
    m.shroom((.09, -.05, .27), .07, .07, rot=(.5, .7, 0), n=7, spots=3)
    m.fin(ao=.3)

def rush():   # a slim vial of something that glows, gripped by a root
    m = I(K, "rush")
    m.lathe([(0, -.27), (.09, -.26), (.135, -.18), (.12, .02), (.14, .14), (.07, .23)], (0, 0, 0), (.55, 1.0, .10), n=10, mat=SOFT)
    m.lathe([(.07, .22), (.065, .29), (.095, .30), (.09, .33), (0, .33)], (0, 0, 0), (.62, .42, .24), n=8)
    pts = [(math.cos(a) * .15, math.sin(a) * .15, -.27 + a * .042) for a in [i * .75 for i in range(13)]]
    m.tube(pts, .026, BARK, n=5, mat=MATTE, taper=.35)
    z = [(-.02, -.15), (.06, .0), (.015, .0), (.045, .13), (-.055, -.02), (-.005, -.02)]
    for s in (-1, 1): m.poly(z, .04, (0, s * .125, -.03), (.95, 1.0, .75), mat=GLOW)
    m.fin(ao=.3)

def chest():
    m = I(K, "chest")
    dk = (.33, .19, .11)
    for i in range(3):   # planks
        m.box((.78, .54, .155), (0, 0, -.265 + i * .16), WOOD if i % 2 else (.36, .23, .14), bevel=.02, chip=.006)
    m.box((.72, .48, .44), (0, 0, -.12), dk, bevel=0)
    n = 7
    for i in range(n):   # the curved lid, plank by plank
        a = math.pi * (i + .5) / n
        m.box((.80, .135, .06), (0, -math.cos(a) * .255, .145 + math.sin(a) * .235), WOOD if i % 2 else (.36, .23, .14), bevel=.015, rot=(math.pi / 2 - a if False else a - math.pi / 2, 0, 0), chip=.005)
    m.box((.74, .44, .12), (0, 0, .17), dk, bevel=.03)
    for sx in (-1, 1):
        e = [(-math.cos(math.pi * i / 8) * .28, .15 + math.sin(math.pi * i / 8) * .275) for i in range(9)]
        for (y0, z0), (y1, z1) in zip(e, e[1:]):   # gold bands over the top
            m.box((.085, math.hypot(y1 - y0, z1 - z0) + .012, .035), (sx * .27, (y0 + y1) / 2, (z0 + z1) / 2), GOLD, mat=SHINY, bevel=.01, rot=(math.atan2(z1 - z0, y1 - y0), 0, 0))
        for sy in (-1, 1):
            m.box((.085, .035, .50), (sx * .27, sy * .28, -.10), GOLD, mat=SHINY, bevel=.01)
            m.box((.07, .07, .52), (sx * .39, sy * .265, -.10), (.80, .52, .16), mat=SHINY, bevel=.015)
    m.box((.82, .575, .05), (0, 0, .115), GOLD, mat=SHINY, bevel=.012)
    m.box((.19, .06, .20), (0, -.30, .09), GOLD, mat=SHINY, bevel=.025)
    m.cyl(.035, .035, .03, (0, -.335, .11), (1.0, .95, .6), n=8, mat=GLOW, rot=(R90, 0, 0), bevel=0)
    m.box((.022, .03, .07), (0, -.332, .06), (1.0, .95, .6), mat=GLOW, bevel=0)
    m.shroom((-.14, .10, .38), .10, .10, rot=(.2, -.3, 0)); m.shroom((.02, .12, .38), .07, .07, rot=(-.2, .2, 0), n=7, spots=3)
    m.shroom((.36, -.2, -.22), .08, .08, rot=(.5, .9, 0), n=7, spots=3)
    m.shroom((-.38, -.12, -.3), .06, .07, rot=(.3, -.9, 0), n=7, spots=2, cap=(.25, .62, .60))
    m.fin(ao=.6, ao_dist=.4, floor=True)

def relic():   # an old idol: a crystal held in a gold ring by living root
    m = I(K, "relic")
    m.gem(.17, .27, .30, (0, 0, 0), T, n=6, tone=.1)
    m.ring(.45, .045, (0, 0, 0), GOLD, n=24, k=6, rot=(R90, 0, 0), sq=1.5)
    for i in range(8):   # studs
        a = i * math.tau / 8 + math.tau / 16
        m.gem(.045, .035, .035, (math.cos(a) * .45, -.055, math.sin(a) * .45), (1.0, .93, .65), n=4, mat=SOFT, rot=(R90, 0, 0))
    for k in range(4):   # claws of root from the ring to the gem
        a = k * math.tau / 4 + .4
        P = lambda r, y, b: (math.cos(a + b) * r, y, math.sin(a + b) * r)
        s = 1 if k % 2 else -1
        m.tube([P(.44, 0, 0), P(.34, s * .10, .22), P(.24, s * .16, .42), P(.13, s * .13, .7)], .038, BARK, n=5, mat=MATTE, taper=.25)
        m.tube([P(.43, 0, -.35), P(.47, s * .06, -.15), P(.46, s * .03, .12), P(.42, -s * .05, .35)], .024, (.33, .23, .16), n=5, mat=MATTE, taper=.4)
    m.shroom((0, 0, .48), .12, .07, n=9); m.shroom((.14, 0, .45), .07, .05, rot=(0, .5, 0), n=7, spots=3); m.shroom((-.15, .01, .45), .06, .05, rot=(0, -.5, 0), n=7, spots=3)
    m.tube([(0, 0, -.46), (0, 0, -.60)], .045, GOLD, n=6, mat=SHINY, taper=.2)
    m.fin(ao=.35)

def pouch():   # base at 0.34 below the middle
    m = I(K, "pouch")
    import bmesh
    b = bmesh.new(); n = 20
    prof = [(.0, -.29), (.20, -.285), (.31, -.20), (.345, -.05), (.31, .10), (.20, .22), (.115, .285), (.12, .32), (.20, .42), (.235, .47), (.19, .46), (.09, .36), (0, .34)]
    rs = []
    for i, (r, z) in enumerate(prof):
        f = min(1, max(0, (z + .05) / .3))   # folds gather towards the neck
        rs.append([b.verts.new((0, 0, z))] if r == 0 else [b.verts.new((math.cos(k * math.tau / n) * r * (1 + (.09 if k % 2 else -.09) * f), math.sin(k * math.tau / n) * r * (1 + (.09 if k % 2 else -.09) * f), z)) for k in range(n)])
    for a, c in zip(rs, rs[1:]):
        for i in range(n):
            j = (i + 1) % n
            if len(a) == 1: b.faces.new((a[0], c[j], c[i]))
            elif len(c) == 1: b.faces.new((a[i], a[j], c[0]))
            else: b.faces.new((a[i], a[j], c[j], c[i]))
    m._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, (.62, .34, .36), MATTE, 0, True)
    m.ring(.135, .03, (0, 0, .295), (.95, .72, .25), n=14, k=6)
    m.tube([(.12, -.06, .29), (.19, -.12, .2), (.2, -.17, .08)], .018, (.95, .72, .25), n=5, taper=.8)
    m.gem(.04, .05, .04, (.2, -.18, .05), T, n=5)
    for k, (a, z) in enumerate([(.2, 0), (1.3, -.12), (2.2, .08), (3.4, -.05), (4.3, .1), (5.3, -.14), (5.9, .1), (2.9, -.17)]):
        r = .345 - abs(z + .05) * .25
        s = .05 if k % 2 else .034
        q = Vector((math.cos(a), math.sin(a), 0)).to_track_quat("Z", "Y").to_euler()
        m.lathe([(s, -.01), (s * .7, s * .35), (0, s * .5)], (math.cos(a) * r, math.sin(a) * r, z), T, n=7, mat=GLOW, rot=tuple(q))
    m.shroom((-.24, -.12, .1), .09, .09, rot=(.3, -.8, 0), n=8, spots=4); m.shroom((-.27, .03, .06), .06, .07, rot=(-.1, -.9, 0), n=7, spots=3)
    m.blob(.10, (0, 0, .39), T, sub=1, mat=SOFT, sc=(1, 1, .5))
    m.fin(ao=.5, floor=True)

# ---------------- Heroes' shots: +Y is forward ----------------
def tail(m, y, r, l, col=T): m.lathe([(r, 0), (r * .5, l * .4), (0, l)], (0, y, 0), col, n=5, mat=SOFT, rot=(R90, 0, 0))
def shard():
    m = I(K, "shard"); m.gem(.10, .30, .24, (0, .08, 0), T, n=5, rot=(-R90, 0, 0), tone=.15)
    m.gem(.045, .12, .10, (.10, -.02, .03), T, n=4, rot=(-R90, 0, 0)); m.gem(.04, .10, .09, (-.08, -.08, -.06), T, n=4, rot=(-R90, 0, 0)); tail(m, -.2, .05, .45); m.fin()
def arrow():
    m = I(K, "arrow"); m.cyl(.016, .016, .8, (0, 0, 0), (.55, .38, .22), n=5, bevel=0, rot=(-R90, 0, 0))
    m.gem(.06, .05, .20, (0, .38, 0), T, n=4, rot=(-R90, 0, 0))
    for k in range(3):
        m.box((.008, .20, .085), (0, 0, 0), T, mat=SOFT, bevel=0) if False else m.poly([(-.10, 0), (.12, 0), (.02, .08), (-.14, .08)], .008, (math.sin(k * 2.094) * .0, -.32, 0), T, mat=SOFT, rot=(k * 2.094, 0, R90) if False else (0, 0, R90)) if k == 0 else None
    m.poly([(-.10, 0), (.12, 0), (.02, -.08), (-.14, -.08)][::-1], .008, (0, -.32, 0), T, mat=SOFT, rot=(0, 0, R90))
    b = [(-.08, -.44), (0, -.40), (.08, -.44), (.08, -.28), (0, -.20), (-.08, -.28)]
    m.poly(b, .008, (0, 0, 0), T, mat=SOFT, rot=(-R90, 0, 0))
    tail(m, -.42, .022, .7); m.fin(ao=.2)
def knife():
    m = I(K, "knife"); m.poly([(-.045, -.02), (.045, -.02), (.06, .14), (0, .34), (-.06, .14)], .022, (0, 0, 0), (.80, .86, .92), mat=SHINY, bevel=.008, rot=(-R90, 0, 0))
    m.poly([(-.016, .0), (.016, .0), (.02, .14), (0, .29), (-.02, .14)], .034, (0, 0, 0), T, mat=GLOW, rot=(-R90, 0, 0))
    m.box((.15, .035, .035), (0, -.03, 0), GOLD, mat=SHINY, bevel=.01); m.cyl(.018, .022, .14, (0, -.11, 0), BARK, n=6, bevel=0, rot=(R90, 0, 0)); tail(m, -.18, .025, .4); m.fin(ao=.2)
def star():   # turns about its flight line, so it lies across it
    m = I(K, "star"); n = 5
    for s in (1, -1):
        for k in range(2 * n):
            f = bmesh.new()
            P = lambda k: (math.sin(k * math.pi / n) * (.27 if k % 2 == 0 else .125), 0, math.cos(k * math.pi / n) * (.27 if k % 2 == 0 else .125))
            v = [f.verts.new(P(k)), f.verts.new(P(k + 1)), f.verts.new((0, s * .10, 0))]
            f.faces.new(v if s < 0 else v[::-1]); f.faces.ensure_lookup_table(); f.faces[0].tag = False
            m._add(f, T if k % 2 else (.86, .80, .84), GLOW, 0, 0, False)
    m.ring(.31, .012, (0, 0, 0), (1.0, .85, .45), n=16, k=4, mat=GLOW, rot=(R90, 0, 0)); m.fin()
def orb():   # the witch's: a spore inside three bent hoops
    m = I(K, "orb"); m.blob(.16, (0, 0, 0), T, sub=2, bump=.25, mat=GLOW)
    for k in range(3): m.ring(.25, .02, (0, 0, 0), T, n=14, k=4, mat=SOFT, rot=(k * 1.05 + .3, k * 2.1, 0))
    for k in range(6):
        d = Vector((math.cos(k * 2.4), math.sin(k * 2.4), 1 - k * .4)).normalized()
        m.blob(.035, d * .26, T, sub=1, mat=GLOW)
    m.fin()
def blade():   # a crescent that flies tip first; -Y is the way it goes, +X is outward
    m = I(K, "blade"); n = 8; o, i = [], []
    for k in range(n + 1):
        t = k / n; a = -1.15 + 2.1 * t
        w = .15 * math.sin(math.pi * min(1, t * .8 + .12)) ** .8 * (1 if t < 1 else 0)
        c = (math.cos(a) * .52 - .42, math.sin(a) * .52)
        o.append((c[0] + math.cos(a) * w * .5, -c[1] )); i.append((c[0] - math.cos(a) * w * .5, -c[1]))
    def strip(p, q, z, col, mat):
        b = bmesh.new()
        for k in range(n):
            for s in (1, -1):
                v = [b.verts.new((*p[k], 0)), b.verts.new((*p[k + 1], 0)), b.verts.new((*q[k + 1], s * z)), b.verts.new((*q[k], s * z))]
                b.faces.new(v if s < 0 else v[::-1])
        m._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, col, mat, .02, False)
    mid = [((p[0] * .62 + q[0] * .38), (p[1] * .62 + q[1] * .38)) for p, q in zip(o, i)]
    strip(o, mid, .028, T, GLOW); strip(mid[::-1], i[::-1], .0, (.78, .84, .92), SHINY)
    b = bmesh.new()
    for k in range(n):   # the thick back
        for s in (1, -1):
            v = [b.verts.new((*mid[k], s * .028)), b.verts.new((*mid[k + 1], s * .028)), b.verts.new((*i[k + 1], 0)), b.verts.new((*i[k], 0))]
            b.faces.new(v if s < 0 else v[::-1])
    m._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, (.62, .68, .78), SHINY, .02, False)
    m.cyl(.03, .03, .12, (.02, .46, 0), BARK, n=6, bevel=.01, rot=(R90, 0, .2)); m.ring(.05, .02, (-.02, .38, 0), GOLD, n=8, k=5, rot=(R90, 0, 0))
    m.fin(ao=.2)

# ---------------- Enemies' shots: all with the hot rim ----------------
def spiky(m, r, col, core, nsp, l, w):
    m.blob(r, (0, 0, 0), core, sub=2, bump=.2, mat=GLOW)
    for k in range(nsp):
        z = 1 - (2 * k + 1) / nsp; a = k * 2.39996; q = math.sqrt(1 - z * z)
        d = Vector((q * math.cos(a), q * math.sin(a), z))
        m.lathe([(w, 0), (w * .55, l * .5), (0, l)], d * r * .82, col, n=5, rot=tuple(d.to_track_quat("Z", "Y").to_euler()), mat=MATTE)
def glob():
    m = I(K, "glob"); spiky(m, .28, (.46, .14, .56), (.90, .34, 1.0), 14, .26, .062); m.hull(.035); m.fin(ao=.2)
def spit():   # the toad's: a clump of spores
    m = I(K, "spit"); m.blob(.19, (0, 0, 0), (.80, .35, 1.0), sub=2, bump=.4, mat=GLOW)
    for k in range(6):
        a = k * 2.4; m.blob(.085, Vector((math.cos(a), math.sin(a), .9 - k * .36)).normalized() * .19, (.42, .12, .55) if k % 2 else (.95, .72, 1.0), sub=1, mat=SOFT)
    m.hull(.032); m.fin(ao=.2)
def thorn():
    m = I(K, "thorn"); m.lathe([(.0, -.62), (.055, -.5), (.075, -.1), (.05, .35), (0, .8)], (0, 0, 0), (1.0, .50, .35), n=6, mat=GLOW, rot=(-R90, 0, 0))
    for k in range(4):
        a = k * 1.9; d = Vector((math.cos(a), -.9, math.sin(a))).normalized()
        m.lathe([(.035, 0), (0, .2)], Vector((math.cos(a) * .05, -.1 - k * .1, math.sin(a) * .05)), (.35, .10, .08), n=4, rot=tuple(d.to_track_quat("Z", "Y").to_euler()))
    m.hull(.028); m.fin(ao=0)
def mote():
    m = I(K, "mote"); m.gem(.15, .20, .20, (0, 0, 0), (.45, .82, 1.0), n=5, tone=.12); m.hull(.045); m.fin(ao=0)
def curse():   # a little violet death's head
    m = I(K, "curse"); m.lathe([(0, -.20), (.12, -.19), (.17, -.08), (.23, .04), (.21, .18), (.12, .27), (0, .30)], (0, 0, 0), (.62, .22, .95), n=10, mat=SOFT)
    for s in (-1, 1):
        for y in (-1, 1):   # (it has a face on both sides)
            m.blob(.062, (s * .09, y * .185, .06), (1.0, .85, 1.0), sub=1, mat=GLOW); 
        m.tube([(s * .16, 0, .16), (s * .28, 0, .24), (s * .27, 0, .40)], .045, (.24, .08, .34), n=5, taper=.1, mat=MATTE)
    for k in range(3): m.lathe([(.035, 0), (0, -.14)][::-1], ((k - 1) * .09, 0, -.17), (.24, .08, .34), n=4)
    m.hull(.032); m.fin(ao=.2)
def shell():   # the mortar's
    m = I(K, "shell"); m.blob(.27, (0, 0, 0), (.34, .20, .13), sub=2, bump=.2)
    for k in range(9):
        z = 1 - (2 * k + 1) / 9; a = k * 2.39996; q = math.sqrt(1 - z * z); d = Vector((q * math.cos(a), q * math.sin(a), z))
        m.blob(.085, d * .24, (1.0, .55, .15), sub=1, mat=GLOW)
    m.hull(.04); m.fin(ao=.2)

# ---------------- Rot Heart (middle at 0, about 0.95 across) ----------------
def hsurf(d):   # heart outline: two lobes on top, a point below, a cleft between
    x, y, z = d
    r = .93 + .10 * noise.noise(d * 2.2) + .045 * noise.noise(d * 5.1)
    up = max(0, z)
    r += .22 * up * min(1, abs(x) * 1.9) - .30 * math.exp(-(x / .24) ** 2) * up ** 2
    r += .24 * max(0, -z) ** 3 - .10 * max(0, -z) * (1 - max(0, -z))
    return r * (1 - .10 * abs(y))
def heart():
    m = I(K, "heart")
    m.blob(1, (0, 0, 0), (.44, .055, .085), sub=4, surf=hsurf, mat=SHINY, tone=0)
    for v in range(15):   # veins crawling over it, forking
        d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.9, .3))).normalized(); go = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), 1.4))
        pts = []
        for i in range(9):
            pts.append(d * (hsurf(d) + .012)); go += Vector((rnd.uniform(-.8, .8), rnd.uniform(-.8, .8), rnd.uniform(-.3, .3))); d = (d + go.normalized() * .17).normalized()
        m.tube(pts, .035 if v % 3 else .055, (1.0, .22, .10) if v % 3 else (.26, .03, .07), n=5, mat=SOFT if v % 3 else SHINY, taper=.25)
    for k in range(18):   # boils
        d = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-.8, .8))).normalized(); s = rnd.uniform(.05, .13); e = tuple(d.to_track_quat("Z", "Y").to_euler())
        m.lathe([(s * 1.5, -.03), (s * 1.15, s * .35), (s * .85, s * .5)], d * hsurf(d), (.30, .05, .06), n=8, rot=e)
        m.lathe([(s * .9, s * .4), (s * .6, s * .85), (0, s)], d * hsurf(d), (1.0, .42, .10) if k % 3 else (.72, 1.0, .22), n=8, rot=e, mat=GLOW)
    for x, y, l, r, bend in [(-.28, .05, .75, .17, -.35), (.12, -.1, .85, .20, .15), (.42, .1, .55, .13, .5)]:   # severed arteries
        p = [Vector((x, y, .72)), Vector((x + bend * .3, y, 1.0)), Vector((x + bend * .8, y, .85 + l * .55)), Vector((x + bend * 1.5, y - .1, .8 + l * .75))]
        m.tube(p, r, (.50, .09, .11), n=18, mat=SHINY, taper=.8)
        dr = (p[-1] - p[-2]).normalized(); e = tuple(dr.to_track_quat("Z", "Y").to_euler())
        m.ring(r * .80, r * .24, p[-1], (.66, .16, .16), n=20, k=8, rot=e, mat=SHINY); m.cyl(r * .70, r * .70, .02, p[-1] - dr * .02, (.05, .004, .008), n=18, mat=MATTE, bevel=0, rot=e)
    for a, z, r in [(.4, .35, .34), (.75, .10, .26), (.2, -.10, .2), (2.6, .30, .36), (2.95, .02, .27), (4.4, .42, .30), (4.75, .15, .22), (5.6, -.2, .24)]:   # shelf fungus
        d = Vector((math.cos(a), math.sin(a), z)).normalized(); p = d * (hsurf(d) - .03)
        m.lathe([(r * .25, -r * .28), (r * .92, -.02), (r, .03), (r * .75, r * .2), (0, r * .3)], p, (.86, .58, .34) if r > .25 else (.95, .72, .45), n=11, squash=(1, 1)); m.ring(r * .97, .02, p + Vector((0, 0, .012)), CREAM, n=11, k=4, mat=MATTE)
    m.fin(ao=.45, ao_dist=.5, grime=.45)
def heart_roots():   # floor at 0; the heart hangs at 1.5
    m = I(K, "heart_roots")
    for i in range(9):
        a = i * math.tau / 9 + rnd.uniform(-.15, .15); l = rnd.uniform(1.5, 2.3); s = rnd.uniform(-.25, .25)
        P = lambda r, z, t=0: (math.cos(a + t) * r, math.sin(a + t) * r, z)
        m.tube([P(.45, 1.15), P(.85, .95, s * .3), P(1.1, .5, s * .6), P(1.3, .14, s), P(l * .82, .05, s * 1.5), P(l, -.04, s * 2.2)], .16, (.30, .09, .11) if i % 2 else (.24, .10, .10), n=7, mat=MATTE, taper=.16)
        m.tube([P(1.12, .42, s * .6 + .06), P(1.32, .20, s + .05), P(l * .8, .11, s * 1.5 + .02)], .03, (1.0, .22, .10), n=4, mat=SOFT, taper=.3)
        if i % 2 == 0: m.shroom(P(1.35, .12, s + .08), .13, .12, cap=(.55, .10, .12), spot=(1.0, .5, .3), n=8, spots=4, glow=True, rot=(math.sin(a) * -.2, math.cos(a) * .2, 0))
    m.blob(1.0, (0, 0, .02), (.20, .06, .07), sub=3, bump=.3, sc=(1.05, 1.05, .16)); m.fin(ao=.5, ao_dist=.8, grime=.4, floor=True)

# ---------------- Cursed shrine (floor at 0, bowl at 2.0) ----------------
def shrine():
    m = I(K, "shrine"); st, lt, V = (.37, .33, .42), (.46, .41, .50), (.72, .35, 1.0)
    for r, h, z, c in [(.98, .20, .10, st), (.76, .18, .29, lt), (.56, .16, .46, st)]: m.cyl(r, r * .95, h, (0, 0, z), c, n=8, bevel=.04, chip=.02, smooth=False, spin=math.pi / 8)
    m.box((.50, .50, 1.05), (0, 0, 1.05), st, bevel=.05, chip=.02, top=(.78, .78)); m.box((.62, .62, .12), (0, 0, .58), lt, bevel=.03); m.box((.56, .56, .10), (0, 0, 1.60), lt, bevel=.03)
    for k in range(4):   # a rune cut in each face
        a = k * R90; q = Matrix.Rotation(a, 3, "Z")
        for p in ([(0, 1.36), (0, .84)], [(0, 1.30), (.12, 1.18), (0, 1.06)], [(0, 1.14), (-.12, 1.0), (0, .90)]):
            m.tube([q @ Vector((x, -.246 + (z - .55) * .05, z)) for x, z in p], .020, V, n=4, mat=GLOW)
    m.lathe([(.18, 1.62), (.30, 1.70), (.50, 1.86), (.54, 1.97), (.46, 1.98), (.34, 1.88), (0, 1.84)], (0, 0, 0), (.30, .26, .35), n=12); m.cyl(.36, .36, .03, (0, 0, 1.89), V, n=12, mat=SOFT, bevel=0)
    for i in range(4):   # horns round the bowl
        a = i * R90 + math.pi / 4; P = lambda r, z: (math.cos(a) * r, math.sin(a) * r, z)
        m.tube([P(.42, 1.86), P(.62, 1.98), P(.70, 2.18), P(.62, 2.42), P(.46, 2.62)], .085, (.80, .72, .60), n=7, mat=SHINY, taper=.08)
    m.skull((0, -.72, .34), .26, BONE); m.skull((.42, -.60, .30), .20, BONE, rot=.7); m.skull((-.60, .38, .42), .22, BONE, rot=-2.2)
    for i in range(4):   # roots climbing it
        a = i * R90 + .5; P = lambda r, z, t: (math.cos(a + t) * r, math.sin(a + t) * r, z)
        m.tube([P(1.15, 0, 0), P(.95, .16, .1), P(.72, .42, .25), P(.40, .62, .5), P(.33, 1.0, .9), P(.30, 1.35, 1.2)], .055, (.25, .16, .20), n=5, mat=MATTE, taper=.25)
    for p, r, h, e in [((.66, .30, .36), .16, .16, (0, .2, 0)), ((.80, .12, .18), .11, .12, (0, .3, 0)), ((-.62, -.40, .36), .14, .15, (.2, -.2, 0)), ((-.80, -.22, .18), .10, .1, (0, -.3, 0)), ((.1, .74, .36), .12, .14, (-.2, 0, 0))]:
        m.shroom(p, r, h, cap=(.42, .20, .62), spot=(.85, .55, 1.0), glow=True, rot=e)
    for i in range(5): m.cyl(.035, .03, .10 + .02 * (i % 3), (math.cos(i * 1.2 + 3.6) * .86, math.sin(i * 1.2 + 3.6) * .86, .26), CREAM, n=6, bevel=.005); m.gem(.02, .02, .06, (math.cos(i * 1.2 + 3.6) * .86, math.sin(i * 1.2 + 3.6) * .86, .36 + .01 * (i % 3)), (.90, .60, 1.0), n=4)
    m.fin(ao=.6, ao_dist=.6, grime=.35, floor=True)
def flame():
    m = I(K, "flame")
    for k in range(4):
        a = k * 1.7; h = (.80, .56, .48, .40)[k]; o = (0 if k == 0 else .13); r = (.19, .13, .12, .1)[k]
        m.lathe([(0, 0), (r * .8, h * .12), (r, h * .3), (r * .6, h * .62), (0, h)], (math.cos(a) * o, math.sin(a) * o, -.36), (.86, .62, 1.0) if k == 0 else (.62, .26, 1.0), n=7, mat=GLOW if k == 0 else SOFT, rot=(math.sin(a) * -.12, math.cos(a) * .12, 0))
    m.fin(ao=0)

# ---------------- Enemy gear (in the enemy's own metres; -Y is ahead) ----------------
def rifle():
    m = I(K, "rifle"); E = (1.0, .28, .18)
    m.tube([(0, .42, -.12), (0, .22, -.04), (0, 0, 0), (0, -.4, .015), (0, -.8, 0), (0, -1.28, .02)], .085, BARK, n=7, mat=MATTE, taper=.5)
    m.tube([(.05, .1, .05), (.07, -.2, -.05), (-.06, -.45, -.04), (-.03, -.7, .06), (.05, -.95, .02), (0, -1.2, -.03)], .032, (.42, .26, .16), n=5, mat=MATTE, taper=.6)
    m.poly([(-.10, -.16), (.10, -.2), (.06, .05), (-.06, .06)], .08, (0, .42, -.12), (.36, .22, .14), bevel=.02, rot=(0, 0, R90))
    for k in range(5): m.lathe([(.035, 0), (.02, .1), (0, .22)], (0, -.25 - k * .2, .05), (.80, .66, .48), n=5, rot=(-.5, 0, 0), mat=SHINY)
    m.blob(.11, (0, -.02, .12), E, sub=2, bump=.15, mat=SOFT, sc=(.9, 1.3, .9)); m.ring(.085, .025, (0, -.16, .12), BARK, n=9, k=5, rot=(R90, 0, 0), mat=MATTE); m.blob(.06, (0, -.19, .12), (1.0, .75, .6), sub=1, mat=GLOW)
    for k in range(4): a = k * R90; m.tube([(math.cos(a) * .04, -1.2, math.sin(a) * .04), (math.cos(a) * .1, -1.33, math.sin(a) * .1), (math.cos(a) * .05, -1.46, math.sin(a) * .05)], .022, (.80, .66, .48), n=4, taper=.2)
    m.blob(.055, (0, -1.35, .0), E, sub=1, mat=GLOW); m.fin(ao=.4)
def mortar():   # a trumpet mushroom you could post a melon in; base at 0
    m = I(K, "mortar"); n = 18; b = bmesh.new()
    prof = [(.30, -.12), (.26, .05), (.27, .25), (.33, .48), (.44, .66), (.60, .76), (.66, .74), (.63, .80), (.50, .78), (.38, .62), (.32, .5)]
    rs = [[b.verts.new((math.cos(k * math.tau / n) * r * (1 + (.05 if k % 2 else -.05) * min(1, z * 1.6 if z > 0 else 0)), math.sin(k * math.tau / n) * r * (1 + (.05 if k % 2 else -.05)), z + (.03 * math.sin(k * 1.4) if r > .55 else 0))) for k in range(n)] for r, z in prof]
    for a, c in zip(rs, rs[1:]):
        for i in range(n): b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
    m._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, (.74, .46, .24), MATTE, 0, True)
    m.cyl(.36, .36, .02, (0, 0, .55), (1.0, .55, .14), n=14, mat=GLOW, bevel=0)
    for k in range(9): a = k * math.tau / 9; m.tube([(math.cos(a) * .27, math.sin(a) * .27, .1), (math.cos(a) * .34, math.sin(a) * .34, .44), (math.cos(a) * .58, math.sin(a) * .58, .70)], .018, (1.0, .50, .14), n=4, mat=SOFT, taper=.8)
    for k in range(5): a = k * 1.3; m.blob(.05, (math.cos(a) * .18, math.sin(a) * .18, .60 + .03 * (k % 2)), (1.0, .72, .3), sub=1, mat=GLOW)
    m.ring(.29, .05, (0, 0, .02), BARK, n=12, k=5, mat=MATTE); m.shroom((.28, -.12, .1), .11, .1, rot=(.5, .9, 0), n=8); m.shroom((-.26, -.18, .02), .08, .08, rot=(.6, -.8, 0), n=7, spots=3, cap=(.25, .62, .60)); m.fin(ao=.5)
def sac():
    m = I(K, "sac"); f = lambda d: .36 * (1 + .06 * noise.noise(d * 3)) * (1 + .25 * max(0, -d.z)); m.blob(1, (0, 0, 0), (.50, .72, .14), sub=3, surf=f, mat=SHINY, sc=(1, 1.25, .92))
    for k in range(7):
        a = k * math.tau / 7; pts = []
        for i in range(6): t = .25 + i * .42; d = Vector((math.sin(t) * math.cos(a + i * .1), math.sin(t) * math.sin(a + i * .1), math.cos(t))); q = d * (f(d) + .004); pts.append((q.x, q.y * 1.25, q.z * .92))
        m.tube(pts, .022, (.22, .32, .06), n=4, mat=MATTE, taper=.3)
    for k in range(6): a = k * 1.05; d = Vector((math.cos(a) * .7, math.sin(a) * .7, -.7)); q = d * f(d); m.blob(.05, (q.x, q.y * 1.25, q.z * .92), (.95, 1.0, .5), sub=1, mat=GLOW)
    m.fin(ao=.2)

# ---------------- Spore dervish: its own body, nothing of the shaman's ----------------
NAVY, ROYAL, SKY, ICE, BRASS = (.09, .11, .30), (.15, .20, .52), (.34, .50, .86), (.45, .84, 1.0), (.90, .68, .30)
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
def _shade(o, f):   # f(where) -> a multiplier for the cloth (not for what glows)
    me = o.data; at = me.color_attributes[0].data
    for l in me.loops:
        c = at[l.index].color
        if c[3] < .3: k = f(me.vertices[l.vertex_index].co); at[l.index].color = (min(1, c[0] * k), min(1, c[1] * k), min(1, c[2] * k), c[3])
def dervish():   # chest, shoulder cape, hooded head and hat; the waist is at .98. No legs: it hangs over the floor in its robe
    m = I(K, "dervish")
    m.lathe([(.135, .93), (.15, 1.0), (.185, 1.12), (.215, 1.26), (.19, 1.38), (.10, 1.46)], (0, 0, 0), ROYAL, n=18, squash=(1.12, .86))
    for s in (-1, 1): m.tube([(s * .15, -.115, 1.36), (s * .085, -.178, 1.23), (s * .01, -.163, 1.08)], .024, BRASS, n=6, mat=SHINY)   # crossed collar
    m.ring(.158, .05, (0, 0, .985), BRASS, n=20, k=6, mat=SHINY, sq=1.25, rot=(0, 0, 0)); m.gem(.055, .065, .065, (0, -.19, .985), ICE, n=6)
    n = 40   # the shoulder cape: eight soft points
    ring = lambda r, z, w, d: [(math.cos(k * math.tau / n) * r * (1 + w * math.cos(k * math.tau / n * 8)) * 1.12, math.sin(k * math.tau / n) * r * (1 + w * math.cos(k * math.tau / n * 8)), z - d * (.5 + .5 * math.cos(k * math.tau / n * 8))) for k in range(n)]
    rings = [ring(.095, 1.47, 0, 0), ring(.17, 1.435, 0, 0), ring(.25, 1.36, .015, .01), ring(.315, 1.25, .03, .04), ring(.35, 1.16, .05, .085)]
    _loft(m, rings, NAVY, inner=SKY); m.tube([Vector(p) for p in rings[-1]] + [Vector(rings[-1][0])], .012, BRASS, n=4, mat=SHINY)
    m.lathe([(.10, 1.42), (.15, 1.46), (.165, 1.52), (.15, 1.55), (.11, 1.53)], (0, 0, 0), ROYAL, n=16)   # neck scarf
    m.blob(.155, (0, .012, 1.655), (.035, .04, .10), sub=3, sc=(1, 1, 1.12))   # a face of shadow
    hood = [[(math.cos(a) * r, math.sin(a) * r * .98 + .02, z) for a in [math.radians(-52 + (284 * k / 22)) for k in range(23)]] for r, z in ((.165, 1.50), (.188, 1.58), (.196, 1.67), (.188, 1.76), (.165, 1.84))]
    _loft(m, hood, ROYAL, inner=NAVY, closed=False)
    for s in (0, -1): m.tube([Vector(r[s]) for r in hood], .017, BRASS, n=5, mat=SHINY)
    for s in (-1, 1): m.blob(.034, (s * .058, -.138, 1.675), ICE, sub=2, mat=GLOW, sc=(1.15, .5, .85), rot=(0, s * .30, 0))
    n = 28; q = Euler((-.09, 0, 0)).to_matrix(); O = Vector((0, .01, 1.80))   # the hat: a broad brim that dips and rises
    br = lambda r, z, w: [O + q @ Vector((math.cos(k * math.tau / n) * r, math.sin(k * math.tau / n) * r, z + w * math.cos(k * math.tau / n * 2 + .5))) for k in range(n)]
    brim = [br(.15, .02, 0), br(.24, .0, .004), br(.33, -.018, .018), br(.375, -.012, .03)]
    _loft(m, brim, NAVY, inner=SKY); m.tube([Vector(p) for p in brim[-1]] + [Vector(brim[-1][0])], .014, BRASS, n=5, mat=SHINY)
    pts = [(0, .01, 1.80), (0, .02, 1.92), (0, .045, 2.05), (.015, .10, 2.18), (.05, .19, 2.27), (.10, .29, 2.27), (.13, .35, 2.19)]; rad = [.185, .158, .125, .092, .062, .038, .018]; rs = []
    for i, p in enumerate(pts):
        d = (Vector(pts[min(i + 1, 6)]) - Vector(pts[max(i - 1, 0)])).normalized(); u = Vector((1, 0, 0)); u = (u - d * u.dot(d)).normalized(); v = d.cross(u)
        rs.append([Vector(p) + (u * math.cos(k * math.tau / 18) + v * math.sin(k * math.tau / 18)) * rad[i] for k in range(18)])
    _loft(m, [r[::-1] for r in rs][::-1], NAVY); m.ring(.178, .024, (0, .013, 1.845), BRASS, n=20, k=6, mat=SHINY, rot=(-.09, 0, 0)); m.blob(.045, (.135, .365, 2.13), ICE, sub=2, mat=GLOW)
    m.gem(.036, .05, .05, (0, -.178, 1.862), ICE, n=5)
    o = m.fin(ao=.45, ao_dist=.3); _shade(o, lambda p: 1.0 + .35 * max(0, (p.z - 1.85) / .4) if p.z > 1.85 else .85 + .3 * max(0, min(1, (p.z - .95) / .5)))
def dervish_robe():   # hung at the waist (0), hem .86 below; it turns, and flares when it spins
    m = I(K, "dervish_robe"); n = 60; F = 10
    def row(r, z, w, tw=0.0, dip=0.0): return [(math.cos(k * math.tau / n + tw) * r * (1 + w * math.cos(k * math.tau / n * F)), math.sin(k * math.tau / n + tw) * r * (1 + w * math.cos(k * math.tau / n * F)), z - dip * math.cos(k * math.tau / n * F)) for k in range(n)]
    under = [row(.145, .02, 0), row(.20, -.10, .02, .03), row(.29, -.28, .05, .07), row(.39, -.48, .075, .12), row(.49, -.67, .09, .18), row(.56, -.81, .10, .23, .015), row(.60, -.87, .11, .26, .02)]
    _loft(m, under, ROYAL, inner=(.07, .09, .22)); m.tube([Vector(p) for p in under[-1]] + [Vector(under[-1][0])], .015, ICE, n=4, mat=SOFT)
    band = [[(p[0] * 1.012, p[1] * 1.012, p[2]) for p in row(.49 + .07 * t, -.67 - .14 * t, .09 + .01 * t, .18 + .05 * t, .015 * t)] for t in (.35, .62)]; _loft(m, band, BRASS, mat=SHINY)
    P = 10; N = 60   # over it, petals with a gold edge
    pet = lambda r, z, d, w: [(math.cos(k * math.tau / N + .1) * r * (1 + w * math.cos(k * math.tau / N * P)), math.sin(k * math.tau / N + .1) * r * (1 + w * math.cos(k * math.tau / N * P)), z - d * (abs(math.cos(k * math.tau / N * P / 2)) ** 1.4)) for k in range(N)]
    over = [pet(.155, .03, 0, 0), pet(.225, -.075, 0, .015), pet(.30, -.18, .05, .03), pet(.365, -.27, .14, .04)]
    _loft(m, over, NAVY, inner=SKY); m.tube([Vector(p) for p in over[-1]] + [Vector(over[-1][0])], .010, BRASS, n=4, mat=SHINY)
    q = random.Random(8)
    for k in range(20):   # a scatter of small stars on the cloth
        a = q.random() * math.tau; t = q.uniform(.0, .8); i = 3 + min(2, int(t * 3)); j = int(a / math.tau * n) % n; A, B = Vector(under[i][j]), Vector(under[i + 1][j]); p = A.lerp(B, q.random()); m.blob(q.uniform(.009, .017), p + Vector((p.x, p.y, 0)).normalized() * .006, (.80, .94, 1.0), sub=1, mat=SOFT)
    o = m.fin(ao=.45, ao_dist=.25); _shade(o, lambda p: .72 + .75 * max(0, min(1, -p.z / .87)))
def dervish_arms():   # each from its shoulder (0) out along X: a wide hanging sleeve and an open hand
    for s, name in ((-1, "dervish_arm_l"), (1, "dervish_arm_r")):
        m = I(K, name); n = 20; rings = []
        for x, r, drop, y in ((-.05, .075, 0, 0), (.06, .095, .0, 0), (.17, .10, .015, -.01), (.28, .115, .05, -.025), (.37, .145, .10, -.045), (.43, .175, .155, -.06)):
            rings.append([(s * (x + (.05 * max(0, -math.sin(a)) if x > .3 else 0)), y + math.cos(a) * r * .72, -drop * .55 + math.sin(a) * r * (1 + (drop * 3.2 if math.sin(a) < 0 else -drop * .8))) for a in [k * math.tau / n for k in range(n)]])
        if s > 0: rings = [r[::-1] for r in rings]
        _loft(m, rings, ROYAL, inner=SKY); m.tube([Vector(p) for p in rings[-1]] + [Vector(rings[-1][0])], .015, BRASS, n=5, mat=SHINY)
        m.tube([(s * .10, 0, 0), (s * .33, -.03, -.01), (s * .50, -.07, .015)], .046, (.10, .11, .24), n=9, mat=MATTE, taper=.8); m.ring(.043, .013, (s * .475, -.063, .012), BRASS, n=12, k=5, mat=SHINY, rot=(0, R90, 0))
        h = Vector((s * .54, -.078, .022)); m.blob(.052, h, (.16, .19, .38), sub=2, sc=(1.15, 1.0, .6))
        for f in range(4): y = (f - 1.5) * .027; m.tube([h + Vector((s * .03, y, 0)), h + Vector((s * .085, y * 1.35, .012)), h + Vector((s * .125, y * 1.5, .05))], .0145, (.16, .19, .38), n=6, mat=MATTE, taper=.6)
        m.tube([h + Vector((0, -.04, .01)), h + Vector((s * .03, -.075, .035)), h + Vector((s * .055, -.08, .07))], .015, (.16, .19, .38), n=6, mat=MATTE, taper=.6)
        o = m.fin(ao=.4, ao_dist=.25); _shade(o, lambda p: .9 + .5 * min(1, abs(p.x) / .45))
def dervish_orb():   # three of these go round it
    m = I(K, "dervish_orb"); m.blob(.062, (0, 0, 0), ICE, sub=2, mat=GLOW); m.ring(.098, .009, (0, 0, 0), BRASS, n=18, k=5, mat=SHINY, rot=(.5, .3, 0)); m.fin(ao=0)

# ---------------- Thorn marksman: a hunter grown out of bramble, one red eye under a wide cap ----------------
BRAM, CLOAK, CLOAK2, THORN, EYE = (.29, .19, .14), (.34, .10, .12), (.22, .07, .10), (.82, .69, .50), (1.0, .22, .14)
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
            m._finish(b, (0, 0, 0), (0, 0, 0), 0, 0, tuple(c * (1 if f > 0 else .6) for c in col), MATTE, .05, False)
def marksman():   # floor at 0, 2.1 tall. The rifle (rifle(), at x .28, 1.35 up) lies in its hands
    m = I(K, "marksman")
    m.lathe([(.10, .82), (.19, .90), (.20, 1.02), (.235, 1.22), (.27, 1.40), (.20, 1.52), (.09, 1.58)], (0, .02, 0), BRAM, n=12, squash=(1.1, .85))
    for k in range(5):   # stems wound up the body
        a = k * 1.26; m.tube([(math.cos(a + i * .5) * (.19 + .02 * i), (math.sin(a + i * .5) * (.19 + .02 * i)) * .85 + .02, .86 + i * .14) for i in range(5)], .032, (.40, .27, .17) if k % 2 else (.30, .33, .15), n=5, mat=MATTE, taper=.6)
    m.ring(.225, .045, (0, .02, .93), (.20, .12, .08), n=16, k=6, mat=MATTE, sq=1.4); m.blob(.06, (0, -.225, .93), THORN, sub=1, mat=SHINY, sc=(1.1, .5, 1))
    for s in (-1, 1): m.poly([(-.06, 0), (.06, 0), (.05, -.16), (-.05, -.16)], .07, (s * .19, -.10, .90), (.32, .19, .11), bevel=.012, rot=(R90, 0, s * .9))
    _rags(m, 1.02, .25, .62, 13, CLOAK2, .20, seed=3, back=1); _rags(m, 1.30, .30, .50, 13, CLOAK, .16, seed=4, back=1); _rags(m, 1.56, .16, .36, 12, (.42, .13, .13), .24, seed=5)
    m.tube([(.0, -.26, 1.46), (-.17, -.17, 1.50), (-.24, .02, 1.54), (-.12, .2, 1.56), (.12, .2, 1.56), (.24, .02, 1.54), (.17, -.17, 1.50), (0, -.26, 1.46)], .065, CLOAK, n=8, mat=MATTE)   # scarf
    m.tube([(-.05, -.27, 1.45), (-.09, -.31, 1.32), (-.07, -.30, 1.18)], .05, CLOAK, n=6, mat=MATTE, taper=.5)
    m.blob(.165, (0, -.06, 1.70), (.20, .13, .10), sub=3, bump=.12, sc=(.95, 1.0, 1.05))   # face: bark in shade
    m.ring(.072, .022, (.045, -.205, 1.70), (.45, .30, .18), n=12, k=5, mat=MATTE, rot=(R90, 0, 0)); m.blob(.058, (.045, -.20, 1.70), EYE, sub=2, mat=GLOW, sc=(1, .6, 1)); m.blob(.022, (.045, -.238, 1.70), (1, .9, .7), sub=1, mat=GLOW)
    m.tube([(-.11, -.19, 1.73), (-.07, -.215, 1.70), (-.03, -.22, 1.71)], .016, (.10, .06, .05), n=4, mat=MATTE)   # the other one: shut
    for k in range(5): m.lathe([(.016, 0), (0, -.06)], (-.07 + k * .035, -.205, 1.615), THORN, n=4, mat=SHINY)
    # the hat: a wide red cap, its front edge pulled down, a band of vine and three long thorns
    rt = (.04, .05, 0)
    m.lathe([(.10, -.02), (.34, -.055), (.43, -.045), (.445, -.015), (.40, .035), (.27, .075), (.21, .13), (.185, .24), (.12, .325), (0, .35)], (0, .0, 1.845), (.66, .13, .10), n=22, rot=rt); m.lathe([(.10, .0), (.33, -.03), (.425, -.035), (.33, -.062), (.10, -.03)], (0, .0, 1.837), (.86, .70, .52), n=22, rot=rt)
    m.ring(.215, .024, (0, -.005, 1.955), (.26, .34, .14), n=16, k=5, mat=MATTE, rot=rt)
    for a, r, z, s in ((.3, .33, .055, .042), (1.5, .36, .045, .05), (2.6, .32, .06, .036), (3.7, .37, .04, .045), (5.3, .35, .05, .04), (4.4, .15, .29, .036), (.9, .13, .30, .034)): m.blob(s, (math.cos(a) * r, math.sin(a) * r - .04 * z, 1.845 + z + .04 * math.sin(a) * r), CREAM, sub=1, sc=(1, 1, .5))
    for k in range(3): m.lathe([(.024, 0), (.018, .16), (0, .34)], (.15 + k * .035, .05 + k * .04, 1.95), THORN, n=5, mat=SHINY, rot=(-.5 - k * .16, .35 + k * .12, 0))
    # a bundle of thorns on its back
    m.lathe([(.075, 0), (.10, .10), (.105, .42), (.115, .46), (.08, .46)], (-.10, .30, 1.05), (.30, .18, .11), n=9, rot=(.12, -.35, 0))
    for k in range(5): a = k * 1.26; m.lathe([(.018, 0), (.014, .20), (0, .32)], (-.255 + math.cos(a) * .045, .25 + math.sin(a) * .045, 1.45), THORN, n=4, mat=SHINY, rot=(.12, -.35, 0))
    # arms on the rifle: the right hand at the lock, the left one out under the barrel
    for pts, r in (([(.24, .02, 1.42), (.44, .06, 1.24), (.41, -.12, 1.16), (.30, -.27, 1.27)], .068), ([(-.24, .0, 1.42), (-.31, -.22, 1.22), (-.06, -.52, 1.18), (.22, -.76, 1.29)], .066)):
        m.tube(pts, r, BRAM, n=8, mat=MATTE, taper=.75); m.tube([Vector(pts[0]), Vector(pts[0]).lerp(Vector(pts[1]), .75)], r * 1.35, CLOAK, n=8, mat=MATTE, taper=1.1)
        h = Vector(pts[-1]); w = Vector(pts[-2]); m.tube([w.lerp(h, .25), w.lerp(h, .62)], r * 1.18, (.36, .22, .13), n=8, mat=MATTE)
        for f in range(4): y = (f - 1.5) * .038; m.tube([h + Vector((-.02, y, -.01)), h + Vector((.05, y, .0)), h + Vector((.055, y, .085)), h + Vector((.0, y, .115))], .019, BRAM, n=4, mat=MATTE, taper=.7)
        for k in range(3): t = Vector(pts[1]).lerp(Vector(pts[2]), k / 2); m.lathe([(.018, 0), (0, .10)], t + Vector((0, .03, -.02)), THORN, n=4, mat=SHINY, rot=(-1.9, 0, .4 * k))
    for s in (-1, 1):
        for k in range(3): m.lathe([(.03, 0), (.018, .10), (0, .22 - k * .04)], (s * (.20 + k * .035), .04 - k * .06, 1.52 - k * .02), THORN, n=5, mat=SHINY, rot=(.2 + k * .25, s * (.45 + k * .25), 0))
    m.fin(ao=.5, ao_dist=.35)
def marksman_leg():   # hangs from the hip (0), foot at -.88, toes to -Y; the same one both sides
    m = I(K, "marksman_leg")
    m.tube([(0, 0, .02), (.015, -.05, -.22), (0, -.03, -.42), (0, .05, -.64), (0, .03, -.80)], .095, BRAM, n=8, mat=MATTE, taper=.62); m.tube([(0, 0, .04), (.01, -.045, -.2), (.003, -.035, -.36)], .108, (.24, .17, .13), n=8, mat=MATTE, taper=.85)
    m.tube([(.05, -.06, -.1), (-.06, -.09, -.25), (.05, -.08, -.42), (-.04, .0, -.58), (.03, .06, -.72)], .026, (.32, .36, .16), n=5, mat=MATTE, taper=.6)
    m.lathe([(.075, -.72), (.095, -.62), (.10, -.52), (.085, -.50)], (0, .03, 0), (.34, .20, .12), n=9); m.ring(.098, .016, (0, .03, -.56), (.16, .09, .06), n=9, k=4, mat=MATTE)
    m.blob(.10, (0, -.02, -.82), (.30, .18, .11), sub=2, bump=.1, sc=(.85, 1.35, .62))
    for k in range(3): m.tube([(.05 * (k - 1), -.09, -.83), (.075 * (k - 1), -.17, -.845), (.09 * (k - 1), -.24, -.872)], .034, BRAM, n=5, mat=MATTE, taper=.35)
    m.lathe([(.024, 0), (0, .12)], (0, -.11, -.38), THORN, n=5, mat=SHINY, rot=(1.1, 0, 0)); m.fin(ao=.4, ao_dist=.3)

def cluster():   # a few mushrooms on a mossy lump, to grow on big shoulders and heads
    m = I(K, "cluster"); m.blob(.34, (0, 0, -.06), (.28, .34, .14), sub=3, bump=.5, freq=3, sc=(1.1, 1, .5))
    for p, r, h, e, c in [((0, 0, .05), .24, .32, (0, .1, 0), RED), ((.2, -.06, .02), .15, .2, (.2, .5, 0), RED), ((-.2, -.02, .02), .17, .22, (0, -.5, 0), (.20, .60, .58)), ((-.02, -.22, .0), .12, .15, (.6, 0, 0), (.92, .55, .18)), ((.06, .2, .0), .13, .18, (-.6, .1, 0), (.20, .60, .58))]: m.shroom(p, r, h, cap=c, rot=e, n=10, spots=6)
    m.fin(ao=.5)

# ---------------- Heroes' weapons (Z is along the handle; same length and grip as the ones they replace) ----------------
STEEL, DARK = (.62, .67, .76), (.30, .32, .38)
def grip(m, z0, z1, r, col=(.40, .24, .15)):   # a leather-wound handle
    m.cyl(r * .85, r * .85, z1 - z0, (0, 0, (z0 + z1) / 2), BARK, n=8, bevel=0)
    n = int((z1 - z0) / (r * 1.5))
    for k in range(n): m.ring(r * .92, r * .30, (0, 0, z0 + (k + .5) * (z1 - z0) / n), col, n=8, k=4, mat=MATTE, sq=1.9, rot=(.22, 0, 0))
def hammer():   # z -1.777 .. 3.194: a block of quake stone in iron, glowing where it's cracked
    m = I(K, "w_hammer"); C = (.40, .78, 1.0); st = (.46, .48, .55)
    m.gem(.17, .28, .24, (0, 0, -1.497), GOLD, n=6, mat=SHINY); grip(m, -1.35, .55, .15); m.cyl(.125, .14, 1.4, (0, 0, 1.2), BARK, n=8, bevel=0)
    for z in (.6, 1.45): m.ring(.17, .055, (0, 0, z), GOLD, n=10, k=5)
    m.box((1.2, .62, .86), (0, 0, 2.36), st, bevel=.07, chip=.03)
    for s in (-1, 1):
        m.box((.20, .78, 1.04), (s * .56, 0, 2.36), DARK, mat=SHINY, bevel=.05); m.box((.34, .74, .98), (s * .80, 0, 2.36), st, bevel=.12, chip=.035); m.box((.12, .80, 1.06), (s * 1.0, 0, 2.36), DARK, mat=SHINY, bevel=.05)
        for y in (-1, 1):
            for z in (-1, 1): m.gem(.055, .03, .05, (s * .56, y * .395, 2.36 + z * .36), GOLD, n=6, mat=SHINY, rot=(-y * R90 if False else (R90 if y < 0 else -R90), 0, 0))
        y = s * .335   # a glowing crack on both broad faces
        m.tube([(-.42, y, 2.10), (-.2, y, 2.34), (-.06, y, 2.26), (.10, y, 2.50), (.22, y, 2.42), (.42, y, 2.62)], .035, C, n=4, mat=GLOW); m.tube([(-.06, y, 2.26), (.04, y, 2.08)], .025, C, n=4, mat=GLOW); m.tube([(.10, y, 2.50), (.02, y, 2.66)], .025, C, n=4, mat=GLOW)
    m.box((.40, .70, .16), (0, 0, 1.90), DARK, mat=SHINY, bevel=.04); m.lathe([(.20, 2.78), (.16, 2.95), (0, 3.194)], (0, 0, 0), DARK, n=8, mat=SHINY)
    m.shroom((.28, .05, 2.76), .17, .15, rot=(0, .25, 0)); m.shroom((.46, -.12, 2.72), .11, .11, rot=(.2, .5, 0), n=8, cap=(.25, .62, .60)); m.shroom((-.33, -.05, 2.76), .13, .12, rot=(0, -.3, 0), n=8, spots=4)
    m.fin(ao=.5, ao_dist=.6)
def claymore():   # z -.322 .. 6.273, edges along X
    m = I(K, "w_claymore"); E = (1.0, .42, .16)
    m.gem(.17, .15, .15, (0, 0, -.172), GOLD, n=6, mat=SHINY); grip(m, -.03, 1.40, .115, (.52, .14, .10)); m.box((.26, .22, .30), (0, 0, 1.52), GOLD, mat=SHINY, bevel=.05)
    for s in (-1, 1):   # a guard like two curled roots
        m.tube([(s * .08, 0, 1.52), (s * .30, 0, 1.50), (s * .48, 0, 1.62), (s * .489 - s * .05, 0, 1.80)], .085, (.70, .50, .22), n=6, taper=.35)
        m.gem(.075, .05, .06, (0, s * .12, 1.52), E, n=6, rot=(-R90 if s > 0 else R90, 0, 0))
    # the blade: a ridge down the middle, ground edges and a few nicks
    L = [(1.66, .20), (1.95, .235), (2.6, .215), (3.4, .205), (4.4, .195), (5.4, .17), (5.85, .13), (6.273, 0)]
    for (z0, w0), (z1, w1) in zip(L, L[1:]):
        for s in (-1, 1):
            for y in (-1, 1):
                t0, t1 = (.055 if w0 else 0), (.055 if w1 else 0)
                for a, b2, col, mt in ((0, .62, STEEL, SHINY), (.62, 1.0, (.90, .93, .98), SHINY)):
                    f = bmesh.new(); th = lambda q, t: y * t * (1 - q) ** .7
                    v = [f.verts.new((s * a * w0, th(a, t0), z0)), f.verts.new((s * b2 * w0, th(b2, t0), z0)), f.verts.new((s * b2 * w1, th(b2, t1), z1)), f.verts.new((s * a * w1, th(a, t1), z1))]
                    f.faces.new(v if s * y < 0 else v[::-1])
                    bmesh.ops.remove_doubles(f, verts=f.verts, dist=1e-5); f.faces.ensure_lookup_table()
                    if f.faces: f.faces[0].tag = False; m._add(f, col, mt, 0, .02, False)
                    else: f.free()
    for y in (-1, 1):   # ember runes in the fuller
        for k in range(6):
            z = 2.05 + k * .42; x = .05 if k % 2 else -.05
            m.tube([(-x, y * .058, z), (x, y * .058, z + .12), (-x * .4, y * .058, z + .24)], .020, E, n=4, mat=GLOW)
    m.tube([(.11, -.09, 1.62), (.16, -.02, 1.9), (0, .09, 2.1), (-.16, 0, 2.3), (-.06, -.08, 2.5)], .035, (.28, .38, .16), n=5, mat=MATTE, taper=.3); m.shroom((-.15, -.03, 1.70), .10, .10, rot=(.3, -.7, 0), n=8, spots=4)
    m.fin(ao=.35, ao_dist=.4)

for f in (hammer, claymore, xp, coin, potion, rush, chest, relic, pouch, shard, arrow, knife, star, orb, blade, glob, spit, thorn, mote, curse, shell, heart, heart_roots, shrine, flame, rifle, mortar, sac, dervish, dervish_robe, dervish_arms, dervish_orb, marksman, marksman_leg, cluster): f()
K.export(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../models/items/Items.glb"))
