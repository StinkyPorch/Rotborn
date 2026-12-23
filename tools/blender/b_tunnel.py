# Tunnel timbers, rubble, stalactites and roots (2026-12-22).
#   blender -b -P tools/blender/b_tunnel.py  ->  models/tunnel/Tunnel.glb
# Placed by tunnels.gd through map_kit.gd. Looks only: none of it has collision,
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

K.export(os.path.join(OUT, "Tunnel.glb"))
