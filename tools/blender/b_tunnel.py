# Tunnel timbers and rubble, and the things inside the sealed room (2026-12-22).
#   blender -b -P tools/blender/b_tunnel.py  ->  models/tunnel/Tunnel.glb
# Placed by tunnels.gd and sanctum.gd through map_kit.gd. Looks only: none of it has collision,
# so everything hugs the walls or the ceiling. Blender is Z up; -Y here is +Z (the front) in Godot.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from b_lib import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "tunnel")
os.makedirs(OUT, exist_ok=True)
K = Kit()
WD, WL, WK = (.36, .24, .14), (.45, .32, .19), (.2, .13, .08)      # wood
IR, RP = (.2, .19, .2), (.52, .42, .26)                            # iron, rope
RK, RL, RD = (.42, .34, .27), (.52, .43, .33), (.27, .22, .19)     # rock
ST, SL, SD, DK = (.5, .47, .42), (.6, .56, .49), (.36, .34, .31), (.06, .05, .05)
MO, WX, GO = (.2, .3, .1), (.82, .76, .6), (.62, .45, .16)
FL = (1.0, .62, .22)

def timber(name, brace):
    """a pit prop frame across the corridor: x = across (posts at 1.78), z 0 = floor"""
    m = M(K, name)
    for s in (-1, 1):
        lean = s * -.045
        m.box((.27, .3, 3.75), (s * 1.74, 0, 1.87), WD, bevel=.05, chip=.035, rot=(0, lean, m.r.uniform(-.06, .06)), top=(.88, .9))
        m.rock((.6, .6, .3), (s * 1.78, 0, .1), RD, cuts=6)
        for k in range(3): m.box((.29, .012, .5), (s * 1.72 + m.r.uniform(-.06, .06), -.155, .8 + k * 1.0), WK, bevel=0, tone=.2, rot=(0, lean, 0)) if k == 1 else None
        for z in (3.28, 3.44): m.box((.33, .36, .07), (s * 1.655, 0, z), RP, bevel=.03, rot=(0, lean, 0))
        m.box((.16, .2, 1.05), (s * 1.24, 0, 3.32), WL, bevel=.035, chip=.02, rot=(0, s * -.8, 0))
        if brace: m.box((.13, .1, 1.1), (s * 1.78, -.2, .62), WL, bevel=.03, chip=.02, rot=(.3, 0, 0))
    m.box((3.6, .32, .3), (0, 0, 3.86), WL, bevel=.05, chip=.05, rot=(0, .012, 0))
    for x in (-.95, .1, 1.0): m.box((.24, .9, .1), (x, 0, 4.06), WD, bevel=.025, chip=.03, rot=(0, m.r.uniform(-.05, .05), m.r.uniform(-.25, .25)))
    m.done(ao=.6, ao_dist=.7, floor=False)
timber("timber_a", False); timber("timber_b", True)

def rubble(name, n, seed):
    """stones along the foot of a wall: x along it, the wall behind at +y"""
    m = M(K, name, seed)
    for i in range(n):
        x = -1.5 + 3.0 * (i + .5) / n + m.r.uniform(-.12, .12); s = m.r.uniform(.2, .52) * (1.0 - .3 * abs(x) / 1.5)
        m.rock((s * m.r.uniform(.9, 1.4), s, s * m.r.uniform(.6, .95)), (x, m.r.uniform(-.02, .14), s * .26), (RK, RL, RD)[i % 3], cuts=7, rot=(m.r.uniform(-.3, .3), m.r.uniform(-.3, .3), m.r.uniform(0, 6)))
        if i % 2: m.rock((s * .45, s * .4, s * .3), (x + .2, -.2 - m.r.uniform(0, .12), .04), RL, cuts=4, rot=(0, 0, m.r.uniform(0, 6)))
    m.done(ao=.6, ao_dist=.5)
rubble("rubble_a", 8, 1); rubble("rubble_b", 6, 5); rubble("rubble_c", 10, 9)

def drips(name, n, seed):
    """stalactites; z 0 = the ceiling"""
    m = M(K, name, seed)
    for i in range(n):
        a, d = i * 2.4, .16 * math.sqrt(i); h = m.r.uniform(.45, 1.15) * (1 - .06 * i); r = h * .17
        m.lathe([(r * 1.9, .15), (r * 1.15, -.04), (r * .8, -h * .3), (r * .55, -h * .5), (r * .28, -h * .8), (0, -h)], (math.cos(a) * d * 1.5, math.sin(a) * d * 1.5, 0), (RL, RK)[i % 2], n=7, smooth=False, tone=.14, squash=(1, m.r.uniform(.8, 1.1)))
    m.done(ao=.35, ao_dist=.6, floor=False)
drips("drips_a", 6, 2); drips("drips_b", 9, 7)

def roots(name, n, seed):
    """roots out of the ceiling; z 0 = the ceiling"""
    m = M(K, name, seed)
    for i in range(n):
        x, y = m.r.uniform(-.5, .5), m.r.uniform(-.25, .25); h = m.r.uniform(.5, 1.5); pts = []
        for k in range(6):
            t = k / 5; pts.append((x + math.sin(t * 5 + i) * .13 * t + x * t * .4, y + math.cos(t * 4 + i * 2) * .1 * t, .12 - h * t))
        m.tube(pts, m.r.uniform(.03, .06), (WD, WK, WL)[i % 3], n=5, mat=STONE, taper=.2)
        if i % 2 == 0: p = pts[3]; m.tube([p, (p[0] + .12, p[1], p[2] - .1), (p[0] + .2, p[1] + .05, p[2] - .32)], .02, WD, n=4, mat=STONE, taper=.3)
    m.done(ao=.2, ao_dist=.4, floor=False)
roots("roots_a", 9, 3); roots("roots_b", 13, 8)

# ---- the sealed room ----
def candle(m, x, y, z, h, r=.05):
    m.lathe([(r * 1.5, 0), (r * 1.2, .02), (r, .05), (r * .95, h), (r * .4, h + .01)], (x, y, z), WX, n=8)
    m.lathe([(0, 0), (r * .55, .05), (r * .4, .1), (0, .2)], (x, y, z + h), FL, n=6, mat=FLAME, tone=0)

m = M(K, "shrine")   # against the back wall: 2.6 wide, .9 deep, back at y = +.4
m.box((2.6, .95, .2), (0, 0, .1), SD, bevel=.05, chip=.02)
m.box((2.1, .66, .62), (0, .03, .5), ST, bevel=.05, chip=.02)
m.box((2.4, .84, .16), (0, 0, .88), SL, bevel=.05, chip=.02)
for x in (-.92, -.31, .31, .92): m.box((.14, .1, .6), (x, -.33, .5), SL, bevel=.03)
for x in (-.62, 0, .62): m.box((.26, .04, .05), (x, -.31, .56), (1, 1, 1), GLOW, bevel=0, rot=(0, .78, 0)); m.box((.26, .04, .05), (x, -.31, .56), (1, 1, 1), GLOW, bevel=0, rot=(0, -.78, 0))
m.poly([(-.95, 0), (.95, 0), (.95, .75), (.62, 1.2), (.0, 1.42), (-.62, 1.2), (-.95, .75)], .2, (0, .34, .94), ST, bevel=.05, chip=.02)
m.poly([(-.66, .1), (.66, .1), (.66, .68), (.42, .98), (0, 1.13), (-.42, .98), (-.66, .68)], .06, (0, .22, .94), DK)
m.lathe([(.07, 0), (.1, .3), (.08, .5)], (0, .1, .96), (.8, .76, .64), n=8)                      # a stone mushroom idol
m.lathe([(.05, .42), (.36, .44), (.34, .56), (.2, .72), (0, .78)], (0, .1, .96), (1, 1, 1), n=12, mat=GLOW, tone=0)
m.lathe([(.08, 0), (.2, .05), (.24, .13), (.2, .12), (0, .07)], (-.46, -.18, .96), GO, n=10, mat=METAL)
for i in range(9): m.cyl(.045, .045, .014, (.42 + m.r.uniform(-.14, .14), -.2 + m.r.uniform(-.1, .1), .968 + i * .008), GO, n=8, mat=METAL, bevel=0, rot=(m.r.uniform(-.2, .2), 0, 0))
for x, h in ((-1.02, .34), (-.86, .2), (-.98, .13), (.8, .15), (.95, .3), (1.08, .18)): candle(m, x, -.12 + (h * 7 % 1) * .3 - .1, .96, h)
m.done(ao=.6, ao_dist=.7)

def pillar(name, h, broken):
    m = M(K, name)   # fluted column, r .36
    m.box((.95, .95, .2), (0, 0, .1), SD, bevel=.05, chip=.02); m.lathe([(.46, .2), (.47, .27), (.38, .36)], (0, 0, 0), SL, n=16)
    for i in range(12): a = i * math.tau / 12; m.box((.1, .1, h - .36), (math.cos(a) * .31, math.sin(a) * .31, .36 + (h - .36) / 2), ST, bevel=.03, rot=(0, 0, a), chip=.01)
    m.cyl(.3, .3, h - .34, (0, 0, .36 + (h - .36) / 2), SD, n=12, bevel=0)
    if broken:
        for i in range(5): m.rock((.3, .3, .24), (math.cos(i * 1.3) * .18, math.sin(i * 1.3) * .18, h - .02), (ST, SL)[i % 2], cuts=7, rot=(.3, .2, i))
        for i in range(4): m.rock((.34, .28, .22), (math.cos(i * 1.1 + .6) * .62, -abs(math.sin(i * 1.1 + .6)) * .55, .1), (SL, ST)[i % 2], cuts=7, rot=(0, 0, i))
    else:
        m.lathe([(.36, h - .1), (.48, h + .06), (.48, h + .1)], (0, 0, 0), SL, n=16); m.box((1.0, 1.0, .18), (0, 0, h + .18), SL, bevel=.04, chip=.02)
    m.done(ao=.6, ao_dist=.6)
pillar("column", 1.15, True); pillar("column_full", 2.5, False)

m = M(K, "niche")   # an arched alcove on a wall with two candles in it: 1.1 wide, z 0 = 1 m up the wall, wall at y = 0
m.poly([(-.42, 0), (.42, 0), (.42, .62), (.25, .88), (0, .98), (-.25, .88), (-.42, .62)], .04, (0, -.02, 0), DK)
for s in (-1, 1): m.box((.16, .2, .68), (s * .49, -.08, .33), SL, bevel=.03, chip=.015)
for i in range(5): a = math.pi * (i + .5) / 5; m.box((.31, .22, .17), (math.cos(a) * .47, -.08, .64 + math.sin(a) * .42), (SL, ST)[i % 2], bevel=.03, rot=(0, math.pi / 2 - a, 0))
m.box((1.25, .34, .12), (0, -.13, -.05), SL, bevel=.03, chip=.01); m.box((.9, .2, .1), (0, -.09, -.15), ST, bevel=.03)
candle(m, -.14, -.15, .01, .26); candle(m, .06, -.17, .01, .15); candle(m, .2, -.13, .01, .2, .04)
m.done(ao=.5, ao_dist=.5, floor=False)

m = M(K, "urns")   # three clay jars in a corner
for x, y, s, c in ((0, 0, 1, (.45, .27, .17)), (.44, -.12, .72, (.38, .3, .24)), (.1, -.42, .55, (.5, .33, .2))):
    m.lathe([(.12 * s, 0), (.24 * s, .16 * s), (.27 * s, .36 * s), (.18 * s, .56 * s), (.12 * s, .64 * s), (.17 * s, .7 * s), (.13 * s, .7 * s), (.1 * s, .5 * s)], (x, y, 0), c, n=12)
    m.lathe([(.272 * s, .32 * s), (.28 * s, .35 * s), (.268 * s, .39 * s)], (x, y, 0), SL, n=12)
m.done(ao=.6, ao_dist=.4)
K.export(os.path.join(OUT, "Tunnel.glb"))
