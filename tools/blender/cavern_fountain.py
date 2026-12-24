"""Builds models/caverns/fountain.glb: the mushroom fountain south-east of the start and the stones round its pool (fountain.gd).
Run:  blender -b -P tools/blender/cavern_fountain.py -- fountain
Uses the helpers and the colour/UV rules of cavern_kit.py."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "fountain"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
PALE = (0.97, 0.93, 0.82); ROCK = (0.47, 0.41, 0.35); ROCK_D = (0.31, 0.27, 0.24); MOSS = (0.30, 0.40, 0.14)
def at(x, y, z): return Matrix.Translation((x, y, z))
def rz(a): return Matrix.Rotation(a, 4, 'Z')
def ball(m, p, r, c, g=0.0, t=0.0, sub=2):
    vs, fs = blob(sub, r if isinstance(r, tuple) else (r, r, r), 0, 1, 0); m.add([v + Vector(p) for v in vs], fs, c, g, t)
def stone(m, rr, c, s, moss=0.6):
    pts = [Vector(c) + Vector((rr.uniform(-s[0], s[0]), rr.uniform(-s[1], s[1]), rr.uniform(-s[2], s[2]))) for _ in range(16)]; vs, fs = hull(pts, min(s) * 0.35, 2); k = rr.uniform(0.85, 1.1); top = max(p.z for p in pts)
    m.add(vs, fs, lambda i, p: mix(tuple(clamp(x * k) for x in mix(ROCK_D, ROCK, clamp(0.8 + n3(p, 1.1, 3)))), MOSS, moss * sstep(-0.35, 0.0, p.z - top + 0.3 * n3(p, 1.7, 8))))
def rim():   # low mossy stones round radius 8.4 with little lit caps between, open to walk over
    m = M(); rr = random.Random(3); n = 46
    for k in range(n):
        a = TAU * k / n + rr.uniform(-0.03, 0.03); q = 8.45 + rr.uniform(-0.15, 0.2); s = rr.uniform(0.35, 0.6); stone(m, rr, (math.cos(a) * q, math.sin(a) * q, 0.02), (s, s, 0.24))
    for k in range(34):
        a = rr.random() * TAU; q = rr.uniform(8.8, 9.5); h = rr.uniform(0.25, 0.7); x, y = math.cos(a) * q, math.sin(a) * q
        vs, fs = tube([(x, y, -0.05), (x, y, h)], [0.05, 0.035], 6); m.add(vs, fs, PALE, 0.2, 0.2)
        vs, fs = revolve([(0.02, -0.02), (0.17, -0.05), (0.19, 0), (0.15, 0.09), (0.07, 0.15), (0.01, 0.17)], 12); m.add(vs, fs, (0.85, 0.7, 0.62), 0.7, 1.0, at(x, y, h))
    finish(m, "FountainRim", 60, ao=0.6, reach=0.5)
def fountain():   # three upturned caps on a ribbed stem, 5.2 tall. The water is added in the game
    m = M(); seg = 48
    vs, fs = revolve([(1.7, -0.1), (1.35, 0.1), (0.8, 0.5), (0.6, 1.2), (0.5, 2.2), (0.42, 3.2), (0.35, 4.2), (0.3, 4.9)], 28, lambda k, i: 1 + 0.07 * (k % 2)); m.add(vs, fs, lambda i, p: mix(mix(MOSS, STEM_LO, sstep(0, 0.7, p.z)), STEM, 0.7 if i % 2 else 0.1), 0.05)
    for z, r in ((1.35, 3.0), (3.0, 2.0), (4.55, 1.15)):
        pr = [(0.4, -0.45 * r * 0.5), (0.55 * r, -0.36 * r * 0.5), (0.9 * r, -0.05), (1.0 * r, 0.14), (0.95 * r, 0.17), (0.85 * r, 0.02), (0.5 * r, -0.12), (0.2 * r, -0.16)]
        vs, fs = revolve(pr, seg, lambda k, i, r=r: 1 + (0.02 * math.cos(TAU * k / seg * 8) if i > 1 else 0) - (0.05 if i < 3 and k % 2 else 0)); m.add(vs, fs, lambda i, p: (GILL if i % 2 else (0.5, 0.36, 0.28)) if i // seg < 3 else (1, 0.95, 0.85) if i // seg in (3, 4) else (0.75, 0.5, 0.4), lambda i, p: 0.75 if i // seg in (3, 4) else 0.3 if i // seg < 3 and i % 2 else 0.2, lambda i, p: 1.0 if i // seg >= 2 else 0.5, at(0, 0, z))
    rr = random.Random(9)
    for k in range(9): a = k * TAU / 9 + 0.2; stone(m, rr, (math.cos(a) * 1.7, math.sin(a) * 1.7, 0.1), (0.5, 0.5, 0.35))
    ball(m, (0, 0, 5.15), 0.5, PALE, 1.0, 0.7, 3)
    finish(m, "Fountain", 60, ao=0.5, reach=0.9)

rim(); fountain()
export("fountain")
