# Root arches, round stones and small growths for the tunnels (2026-12-29; was timbers, rubble and spikes).
#   blender -b -P tools/blender/b_tunnel.py  ->  models/tunnel/Tunnel.glb
# Placed by tunnels.gd through map_kit.gd. Looks only, heroes and enemies pass them: so everything hugs
# the walls, and nothing hangs where the camera goes. Blender is Z up; -Y here is +Z (the front) in Godot.
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from b_lib import *

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "tunnel")
os.makedirs(OUT, exist_ok=True)
K = Kit()
BARK = [(.52, .37, .25), (.6, .44, .3), (.45, .32, .22)]
RK, RL, RD = (.42, .34, .27), (.52, .43, .33), (.33, .27, .23)
MO, ML = (.2, .31, .1), (.3, .42, .14)
SH = [(.95, .62, .34), (1.0, .78, .5), (.9, .5, .3)]
WH = (.9, .84, .7)

def limb(m, pts, rad, col, n=8, knots=.17):
    """a root through pts, rad(t) thick, a little lumpy"""
    b = bmesh.new()
    pts = [Vector(p) for p in pts]
    rings, up, off = [], None, Vector((m.r.random() * 50, m.r.random() * 50, 0))
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        if up is None: up = d.orthogonal().normalized()
        up = (up - d * up.dot(d)).normalized(); sd = d.cross(up)     # (no twist along the way)
        r = rad(i / (len(pts) - 1))
        ring = []
        for k in range(n):
            a = k * math.tau / n; v = up * math.cos(a) + sd * math.sin(a)
            ring.append(b.verts.new(p + v * r * (1 + knots * 2 * noise.noise((p + v * .3) * 1.9 + off))))
        rings.append(ring)
    for a, c in zip(rings, rings[1:]):
        for i in range(n): b.faces.new((a[i], a[(i + 1) % n], c[(i + 1) % n], c[i]))
    b.faces.new(list(reversed(rings[0]))); b.faces.new(rings[-1])
    for f in b.faces: f.tag = False
    m._add(b, col, STONE, 0.0, .07, True)

def stone(m, size, pos, col, rot=(0, 0, 0), sub=3):
    """a round, water-worn stone"""
    b = bmesh.new()
    bmesh.ops.create_icosphere(b, subdivisions=sub, radius=.5)
    off = Vector((m.r.random() * 50, m.r.random() * 50, 0))
    for v in b.verts:
        v.co *= 1 + .34 * noise.noise(v.co * 1.7 + off) + .1 * noise.noise(v.co * 4.5 + off)
        v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
    for f in b.faces: f.tag = False
    b.transform(Matrix.Translation(Vector(pos)) @ Euler(rot, "XYZ").to_matrix().to_4x4())
    m._add(b, col, STONE, 0.0, .1, True)

def moss(m, pos, r, h):
    b = bmesh.new()
    bmesh.ops.create_icosphere(b, subdivisions=2, radius=1.0)
    for v in b.verts:
        v.co *= 1 + .3 * noise.noise(v.co * 2.3 + Vector(pos) * 3)
        v.co = Vector((v.co.x * r, v.co.y * r, v.co.z * h)) + Vector(pos)
    for f in b.faces: f.tag = False
    m._add(b, (MO, ML)[m.r.random() < .4], STONE, 0.0, .12, True)

def shelf(m, pos, r, face, col):
    """a bracket fungus growing out of pos towards face (angle round z)"""
    cx, cy = math.cos(face) * r * .45, math.sin(face) * r * .45
    p = (pos[0] + cx, pos[1] + cy, pos[2])
    m.lathe([(0, -r * .5), (r * .4, -r * .42), (r * .88, -r * .08), (r, r * .06), (r * .93, r * .17), (r * .55, r * .34), (0, r * .42)], p, col, n=14, tone=.08, squash=(1, 1))
    m.lathe([(r * .9, r * .0), (r * 1.015, r * .035), (r * 1.015, r * .07), (r * .94, r * .15)], p, WH, n=14, tone=.04)

def bud(m, pos, r):
    m.lathe([(0, -r), (r * .7, -r * .7), (r, 0), (r * .7, r * .7), (0, r)], pos, (1, 1, 1), n=8, mat=GLOW, tone=0)

def way(a):
    """the vault's line across the corridor: a 0 at the right foot, pi at the left"""
    c, s = math.cos(a), math.sin(a)
    return Vector((math.copysign(abs(c) ** (2 / 2.6), c) * 3.08, 0, s ** (2 / 2.3) * 7.2 if s > 0 else 0))

def arch(name, seed, strands):
    """old roots grown over the vault, twisted round each other"""
    m = M(K, name, seed)
    for i in range(strands):
        ph, wide, r0 = i * math.tau / strands, .2 + .07 * (i % 2), (.2, .15, .11, .08)[i]
        tw = 2.2 + .5 * (i % 3)
        full = i < 2
        a1 = math.pi if full else math.pi * m.r.uniform(.45, .7)
        flip = -1 if i % 2 else 1
        pts = []
        for k in range(31):
            t = k / 30; a = max(.002, min(math.pi - .002, a1 * t)); p = way(a)
            q = ph + a * tw + noise.noise(Vector((t * 3, i * 7, seed))) * 2.6
            foot = max(0, 1 - p.z / .9)                       # (spreads at the ground)
            inn = Vector((-math.cos(a), 0, -math.sin(a)))
            p = p + inn * (.03 + math.sin(q) * .11) + Vector((0, math.cos(q) * wide * (1 + 1.3 * foot), -.12 * foot))
            pts.append((p.x * flip, p.y, p.z))
        limb(m, pts, lambda t, r0=r0, full=full: r0 * ((1 + .5 * abs(2 * t - 1) ** 3) if full else (1.25 - 1.1 * t)), BARK[i % 3], n=8 if i < 2 else 6)
    for s in (-1, 1):
        for k in range(4):                                    # toes over the floor, along the wall
            y = (-1, 1)[k % 2] * m.r.uniform(.6, 1.1)
            limb(m, [(s * 2.94, 0, .42), (s * 2.86, y * .4, .17), (s * (2.76 + .06 * k), y * .8, .06), (s * 2.84, y * 1.25, -.05)], lambda t: .1 * (1 - .75 * t), BARK[k % 3], n=6)
        moss(m, (s * 2.9, m.r.uniform(-.2, .2), .1), .26, .13)
        a = m.r.uniform(.5, .8); p = way(a)
        moss(m, (s * p.x, m.r.uniform(-.1, .1), p.z + .1), .16, .1)
        for k in range(5):
            a = m.r.uniform(.2, 1.3); p = way(a)
            bud(m, (s * (p.x - .13), m.r.uniform(-.2, .2), p.z), m.r.uniform(.025, .05))
    m.done(ao=.35, ao_dist=.35)
arch("arch_a", 1, 4); arch("arch_b", 4, 4)

def pebbles(name, n, seed):
    """round stones along the foot of a wall: x along it, the wall behind at +y"""
    m = M(K, name, seed)
    for i in range(n):
        x = -1.35 + 2.7 * (i + .5) / n + m.r.uniform(-.1, .1); s = m.r.uniform(.24, .55) * (1.0 - .35 * abs(x) / 1.35)
        stone(m, (s * m.r.uniform(1, 1.35), s, s * m.r.uniform(.6, .85)), (x, .12 + m.r.uniform(-.03, .05), s * .2), (RK, RL, RD)[i % 3], rot=(m.r.uniform(-.2, .2), m.r.uniform(-.2, .2), m.r.uniform(0, 6)), sub=3 if s > .4 else 2)
        if i % 2: stone(m, (s * .4, s * .36, s * .26), (x + .18, -.13 - m.r.uniform(0, .08), .03), RL, rot=(0, 0, m.r.uniform(0, 6)), sub=2)
        if i % 3 == 0: moss(m, (x + .1, .1, s * .42), s * .36, s * .16)
    m.done(ao=.6, ao_dist=.5)
pebbles("pebbles_a", 7, 1); pebbles("pebbles_b", 5, 5); pebbles("pebbles_c", 9, 9)

def shelves(name, n, seed):
    """bracket fungi up a wall: the wall behind at +y, z 0 the lowest"""
    m = M(K, name, seed)
    for i in range(n):
        x = math.sin(i * 2.1 + seed) * .3; r = .34 * (1 - .09 * i)
        shelf(m, (x, .06, i * .27 + m.r.uniform(-.03, .03)), r, -math.pi / 2, SH[(i + seed) % 3])
        bud(m, (x + r * .9, -.02, i * .27 + .14), .04)
    m.done(ao=.45, ao_dist=.4, floor=False)
shelves("shelves_a", 5, 2); shelves("shelves_b", 4, 6)

K.export(os.path.join(OUT, "Tunnel.glb"))
