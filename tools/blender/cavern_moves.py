"""Builds models/caverns/moves.glb: the updraft vent and spinning cap (2026-12-28), used by map_rides.gd.   blender -b -P tools/blender/cavern_moves.py -- moves"""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "moves"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
PALE = (0.97, 0.93, 0.82); BARK = (0.30, 0.20, 0.13); BARK2 = (0.46, 0.32, 0.20); MOSS = (0.30, 0.46, 0.16); DARK = (0.12, 0.09, 0.08)
def ball(m, p, r, c, g=0.0, t=0.0, sub=2):
    vs, fs = blob(sub, r if isinstance(r, tuple) else (r, r, r), 0, 1, 0); m.add([v + Vector(p) for v in vs], fs, c, g, t)
def cap(m, p, r, c, g=0.3, t=0.6, stem=0.3, up=Vector((0, 0, 1))):
    xf = Matrix.Translation(p) @ up.to_track_quat('Z', 'Y').to_matrix().to_4x4()
    vs, fs = revolve([(r * 0.24, -0.02), (r * 0.18, stem), (r * 0.2, stem + r * 0.1)], 8); m.add(vs, fs, STEM, 0.1, 0.1, xf)
    vs, fs = revolve([(r * 0.2, stem + r * 0.02), (r * 0.95, stem - r * 0.05), (r, stem + r * 0.08), (r * 0.82, stem + r * 0.42), (r * 0.45, stem + r * 0.62), (r * 0.05, stem + r * 0.68)], 14); m.add(vs, fs, lambda i, q: GILL if i < 28 else c, lambda i, q: g * (0.5 if i < 28 else 1), t, xf)
def smooth(P, n):
    P = [Vector(p) for p in P]; out = []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(0, i - 1)], P[i], P[i + 1], P[min(len(P) - 1, i + 2)]
        for k in range(n):
            t = k / n; out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t * t * t))
    return out + [P[-1]]
def geyser():
    m = M(); seg = 36
    vs, fs = revolve([(2.7, -0.1), (2.35, 0.16), (1.9, 0.42), (1.55, 0.72), (1.32, 0.92), (1.12, 0.90), (1.0, 0.7), (0.9, 0.45), (0.05, 0.38)], seg, lambda k, i: 1 + 0.07 * math.sin(k * TAU / seg * 5 + i) + (0.05 if k % 2 and i < 5 else 0))
    m.add(vs, fs, lambda i, p: (0.75, 1.0, 1.0) if i // seg >= 5 else mix(mix((0.30, 0.25, 0.32), (0.50, 0.40, 0.48), 0.5 + 0.5 * n3(p, 2, 1)), MOSS, sstep(0.0, 0.4, n3(p, 1.3, 4) + 0.2 - p.z * 0.4)), lambda i, p: 0.9 if i // seg >= 6 else 0.35 if i // seg == 5 else 0.03, lambda i, p: 0.6 if i // seg >= 5 else 0.0)
    rr = random.Random(5)
    for k in range(9):   # hollow fingers round the mouth
        a = k * TAU / 9 + rr.uniform(-0.15, 0.15); h = rr.uniform(0.7, 1.9); r = rr.uniform(0.2, 0.34); d = Vector((math.cos(a), math.sin(a), 0)); b = d * rr.uniform(1.75, 2.1); lean = 0.25 * h
        pr = [(r * 1.25, 0), (r * 0.95, h * 0.35), (r, h * 0.75), (r * 1.28, h), (r * 0.98, h * 1.0), (r * 0.7, h * 0.85), (0.02, h * 0.8)]
        vs, fs = revolve(pr, 12, bend=lambda z: (d.x * lean * (z / h) ** 2, d.y * lean * (z / h) ** 2)); m.add([Vector(v) + b + Vector((0, 0, 0.2)) for v in vs], fs, lambda i, p: (0.8, 1, 1) if i // 12 >= 4 else mix((0.42, 0.22, 0.5), (0.85, 0.5, 0.85), i // 12 / 3), lambda i, p: 0.95 if i // 12 >= 5 else 0.15 + 0.12 * (i // 12), 0.5)
    finish(m, "Geyser", 60, ao=0.6, reach=0.8)

def spinner():
    """A bracket fungus grown as a pinwheel: seven banded leaves, each lying over the next, on a twisted foot (Spin turns, SpinFoot stays)"""
    m = M(); L = 7; per = 22; seg = L * per; rings = 26; R = 3.0; vs, fs = [], []
    def leaf(k, u):   # 0..1 across a leaf: the seams swirl outward
        return (k / per + 1.25 * u * u) % 1.0
    def edge(k): f = (k / per + 1.25) % 1.0; return R * (0.86 + 0.14 * math.sin(math.pi * min(1.0, f * 1.08)) ** 0.55 + 0.012 * math.sin(k * 1.9))
    def top(k, j):
        u = j / (rings - 1); r = 0.5 + (edge(k) - 0.5) * u; a = TAU * k / seg; f = leaf(k, u)
        z = 0.66 - 0.12 * u * u + 0.15 * (1 - f) * sstep(0.05, 0.4, u) + 0.018 * math.sin(u * 40) * sstep(0.2, 0.5, u) - 0.10 * sstep(0.9, 1.0, u)
        return Vector((math.cos(a) * r, math.sin(a) * r, z))
    vs = [top(k, j) for j in range(rings) for k in range(seg)]
    F = [(j * seg + k, (j + 1) * seg + k, (j + 1) * seg + (k + 1) % seg, j * seg + (k + 1) % seg) for j in range(rings - 1) for k in range(seg)]
    B = [(0.0, (0.34, 0.20, 0.13)), (0.22, (0.50, 0.30, 0.17)), (0.40, (0.30, 0.19, 0.15)), (0.52, (0.62, 0.42, 0.24)), (0.64, (0.36, 0.30, 0.27)), (0.76, (0.70, 0.47, 0.27)), (0.88, (0.88, 0.74, 0.52)), (1.0, (0.96, 0.90, 0.74))]
    def col(i, p):
        k, j = i % seg, i // seg; u = clamp(j / (rings - 1) + 0.035 * n3(p, 1.6, 2)); f = leaf(k, j / (rings - 1))
        for (a, c), (b, d) in zip(B, B[1:]):
            if u <= b: base = mix(c, d, sstep(a, b, u)); break
        return mix(base, (0.16, 0.10, 0.08), 0.65 * sstep(0.86, 1.0, f) * sstep(0.1, 0.3, u))
    band = lambda i: (lambda u: sstep(0.42, 0.52, u) * sstep(0.62, 0.55, u) + sstep(0.70, 0.77, u) * sstep(0.88, 0.80, u))(i // seg / (rings - 1))
    m.add(vs, F, col, lambda i, p: 0.04 + 0.26 * band(i) + 0.22 * sstep(0.93, 1.0, i // seg / (rings - 1)), lambda i, p: 0.75 * band(i))
    low = [Vector((vs[(rings - 1) * seg + k].x * q, vs[(rings - 1) * seg + k].y * q, z)) for q, z in ((1.0, 0.0), (0.985, -0.09), (0.7, -0.14), (0.3, -0.2)) for k in range(seg)]
    for k in range(seg): low[k] = vs[(rings - 1) * seg + k]
    for i in range(seg, len(low)): low[i].z += vs[(rings - 1) * seg + i % seg].z
    m.add(low, [(j * seg + k, (j + 1) * seg + k, (j + 1) * seg + (k + 1) % seg, j * seg + (k + 1) % seg) for j in range(3) for k in range(seg)], lambda i, p: mix(GILL, (0.55, 0.40, 0.28), i % 2), 0.08, 0.05)
    v2, f2 = revolve([(0.62, 0.60), (0.66, 0.72), (0.56, 0.86), (0.34, 0.96), (0.03, 1.0)], 24, lambda k, i: 1 + 0.05 * math.sin(k * TAU / 24 * 5)); m.add(v2, f2, lambda i, p: mix((0.42, 0.25, 0.15), (0.80, 0.60, 0.38), sstep(0.7, 1.0, p.z)), 0.08, 0.15)
    for a, r, s in ((0.5, 1.55, 0.24), (0.72, 1.85, 0.16), (2.9, 1.7, 0.2), (4.7, 1.45, 0.17), (4.9, 1.75, 0.25)): cap(m, Vector((math.cos(a) * r, math.sin(a) * r, 0.66)), s, (0.9, 0.7, 0.42), 0.3, 0.6, s * 0.8)
    finish(m, "Spin", 40, ao=0.6, reach=0.5, recalc=False, ground=False)
    m = M(); v2, f2 = revolve([(1.5, -0.1), (1.0, 0.08), (0.78, 0.28), (0.95, 0.5)], 28, lambda k, i: 1 + 0.10 * math.sin(k * TAU / 28 * 7 + i * 0.9)); m.add(v2, f2, lambda i, p: mix(BARK, BARK2, 0.5 + 0.5 * n3(p, 2, 1)))
    rr = random.Random(4)
    for k in range(7):   # roots curling the way it turns
        a = k * TAU / 7; c = smooth([Vector((math.cos(a + 0.35 * t) * r, math.sin(a + 0.35 * t) * r, z)) for t, r, z in ((0, 0.7, 0.3), (1, 1.5, 0.12), (2, 2.4, 0.1), (3, 3.2 + rr.random() * 0.4, -0.1))], 5); v2, f2 = tube(c, [0.2 - 0.008 * t for t in range(len(c))], 7); m.add(v2, f2, lambda i, p: mix(mix(BARK, BARK2, 0.5 + 0.5 * n3(p, 2, 3)), MOSS, sstep(0.0, 0.4, n3(p, 1.1, 6))))
        if k % 2: b = a + 1.15; cap(m, Vector((math.cos(b) * 3.25, math.sin(b) * 3.25, 0)), 0.2 + 0.1 * rr.random(), (0.85, 0.6, 0.35), 0.3, 0.6, 0.2)
    finish(m, "SpinFoot", 50, ao=0.6, reach=0.8)

for f in (geyser, spinner): f()
export("moves")
