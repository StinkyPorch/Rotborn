"""Builds models/caverns/toys.glb: the things on the floor you can play with (playthings.gd).
Run:  blender -b -P tools/blender/cavern_toys.py -- toys
Uses the helpers and the colour/UV rules of cavern_kit.py. Front is -y (the game's +Z)."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "toys"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
PALE = (0.97, 0.93, 0.82); LEAF = (0.30, 0.44, 0.17); DARK = (0.12, 0.09, 0.08)
def at(x, y, z): return Matrix.Translation((x, y, z))
def ball(m, p, r, c, g=0.0, t=0.0, sub=2):
    vs, fs = blob(sub, r if isinstance(r, tuple) else (r, r, r), 0, 1, 0); m.add([v + Vector(p) for v in vs], fs, c, g, t)

def boom():
    m = M(); seg = 40   # a swollen ball on a stubby foot, cracks of light, warts, a fuse of threads on top. 1.5 tall
    prof = [(0.42, -0.04), (0.34, 0.08), (0.30, 0.22), (0.52, 0.27), (0.76, 0.42), (0.88, 0.66), (0.86, 0.90), (0.70, 1.12), (0.44, 1.26), (0.16, 1.31)]
    vs, fs = revolve(prof, seg, lambda k, i: 1 + (0.05 * math.cos(TAU * k / seg * 8) if 3 <= i <= 8 else 0))
    crack = lambda i: 3 <= i // seg <= 8 and i % seg % 5 == 0
    m.add(vs, fs, lambda i, p: STEM if i // seg < 3 else (1.0, 0.85, 0.5) if crack(i) else mix((0.62, 0.20, 0.12), (0.92, 0.42, 0.20), sstep(0.3, 1.2, p.z)), lambda i, p: 0.0 if i // seg < 3 else 1.0 if crack(i) else 0.22, lambda i, p: 0.0 if i // seg < 3 else 0.35)
    for k in range(16):
        a = k * 2.39996; z = 0.5 + 0.7 * (k / 16); q = 0.89 * math.sqrt(max(0.05, 1 - ((z - 0.74) / 0.62) ** 2)); ball(m, (math.cos(a) * q, math.sin(a) * q, z), 0.05 + 0.035 * (k % 3), PALE, 0.7)
    for k in range(5):
        a = k * TAU / 5; pts = [(0, 0, 1.28), (math.cos(a) * 0.08, math.sin(a) * 0.08, 1.45), (math.cos(a) * 0.2, math.sin(a) * 0.2, 1.56)]; vs, fs = tube(pts, [0.035, 0.025, 0.015], 6); m.add(vs, fs, PALE, 0.3); ball(m, pts[-1], 0.05, (1, 0.8, 0.4), 1.0, 0, 1)
    finish(m, "Boom", 70, ao=0.6, reach=0.4)

def cannon():
    m = M(); rr = random.Random(7)   # leaves flat on the floor round a fat bulb. radius 2
    for k in range(9):
        a = k * TAU / 9; blade(m, (math.cos(a) * 0.95, math.sin(a) * 0.95, 0.06), a, 1.15, 0.42, 0.35, 0.8, LEAF, n=6, fold=0.3, tint=0.3, glow=0.12)
    vs, fs = revolve([(1.18, -0.05), (1.24, 0.06), (1.12, 0.17), (0.95, 0.2), (0.4, 0.16)], 32, lambda k, i: 1 + 0.05 * math.cos(TAU * k / 32 * 8)); m.add(vs, fs, lambda i, p: mix(LEAF, PALE, 0.6 if i // 32 > 2 else 0.1), lambda i, p: 0.6 if i // 32 > 2 else 0.05, 0.5)
    for k in range(24):   # stamens round the edge, a swirl of lit dots in the middle
        a = k * TAU / 24; ball(m, (math.cos(a) * 0.98, math.sin(a) * 0.98, 0.24), 0.06, (1.0, 0.85, 0.45), 0.9, 0, 1)
    for k in range(28):
        a = k * 2.39996; q = 0.8 * math.sqrt((k + 0.5) / 28); ball(m, (math.cos(a) * q, math.sin(a) * q, 0.17), (0.055, 0.055, 0.03), (1.0, 0.9, 0.6), 0.9, 0, 1)
    finish(m, "CannonBase", 75, ao=0.6, reach=0.5, recalc=False)
    m = M(); W, H = 6, 9   # one petal: pivot at 0, stands 2.3 up along z, cupped, inner side faces -y (the middle)
    vs, fs = [], []
    for j in range(H):
        t = j / (H - 1); w = 0.50 * math.sin(math.pi * min(1, 0.22 + t * 0.78)) ** 0.7 + 0.05
        for i in range(W):
            u = i / (W - 1) * 2 - 1; vs.append((u * w, 0.12 * t * t * 2.0 + -0.20 * (1 - u * u) * -1 * 0.6 + 0.04 * math.sin(t * 9) * abs(u), t * 2.3))
    for j in range(H - 1):
        for i in range(W - 1): q = j * W + i; fs.append((q, q + 1, q + W + 1, q + W))
    n = len(vs); vs2 = [(x, y + 0.045, z) for x, y, z in vs]
    vein = lambda i: 0.5 if i % W in (2, 3) else 0.0
    m.add(vs, fs, lambda i, p: mix((0.95, 0.70, 0.80), (0.60, 0.25, 0.45), sstep(0.2, 2.2, p.z)), lambda i, p: 0.35 + 0.5 * vein(i) + 0.4 * sstep(1.7, 2.3, p.z), 0.85)
    m.add(vs2, [f[::-1] for f in fs], lambda i, p: mix(LEAF, (0.66, 0.36, 0.50), sstep(0.1, 1.0, p.z)), lambda i, p: 0.12 + 0.6 * sstep(1.9, 2.3, p.z), lambda i, p: sstep(0.1, 0.8, p.z) * 0.85)
    finish(m, "CannonPetal", 80, ao=0, recalc=False, ground=False)

def snap():
    # a flytrap grown from fungus: two leathery lobes with a curled rim, thorns that cross outside the other lobe, a lit lure
    rr = random.Random(11); MUD = (0.34, 0.20, 0.27); MOSS = (0.44, 0.50, 0.22); RIM = (0.80, 0.68, 0.38); BONE = (0.86, 0.72, 0.46)
    def smooth(pts, n):   # points and radii along a soft curve through pts [(x, y, z, r)]
        out = []
        for i in range(n):
            u = i / (n - 1) * (len(pts) - 1); k = min(int(u), len(pts) - 2); t = u - k; a, b, c, d = (pts[max(0, min(len(pts) - 1, k + j))] for j in (-1, 0, 1, 2))
            out.append([0.5 * (2 * b[j] + (c[j] - a[j]) * t + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * t * t + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * t ** 3) for j in range(4)])
        return [p[:3] for p in out], [max(0.004, p[3]) for p in out]
    m = M()   # the stem; the head's hinge sits at (0, -0.1, 1.75)
    p, r = smooth([(0, 0.12, -0.08, 0.34), (0.03, 0.27, 0.22, 0.20), (-0.05, 0.40, 0.75, 0.145), (0.04, 0.32, 1.25, 0.14), (0, 0.10, 1.62, 0.19), (0, -0.06, 1.76, 0.15)], 20)
    vs, fs = tube(p, r, 15, lambda k, i: 1 + 0.24 * math.cos(TAU * k / 15 * 3 + i * 0.7))
    m.add(vs, fs, lambda i, q: mix(mix(MUD, MOSS, sstep(0.2, 1.5, q.z + 0.4 * n3(q, 3, 2))), RIM, 0.6 * max(0, math.cos(TAU * (i % 15) / 15 * 3 + i // 15 * 0.7)) * sstep(0.1, 1.2, q.z)), 0.10)
    for k in range(6):   # roots that grip the floor
        a = k * TAU / 6 + rr.uniform(-0.3, 0.3); L = rr.uniform(0.5, 0.85); b = a + rr.uniform(-0.5, 0.5)
        p, r = smooth([(0, 0.14, 0.16, 0.10), (math.cos(a) * 0.28, 0.12 + math.sin(a) * 0.28, 0.09, 0.075), (math.cos(b) * L * 0.7, 0.12 + math.sin(b) * L * 0.7, 0.03, 0.05), (math.cos(b) * L, 0.12 + math.sin(b) * L, -0.05, 0.015)], 8)
        vs, fs = tube(p, r, 6); m.add(vs, fs, lambda i, q: mix(MUD, MOSS, 0.5 + 0.8 * n3(q, 4, k)), 0.02)
    for k in range(5):   # ragged leaves, bent to the floor
        a = [0.5, 1.75, 2.75, 3.9, 5.6][k]; L = [1.05, 0.8, 1.1, 0.75, 0.9][k]; n = 9; vs, fs = [], []; x, y, z = 0, 0.14, 0.10; pit = 0.95
        for i in range(n + 1):
            t = i / n; w = 0.23 * math.sin(math.pi * min(1, 0.1 + t * 0.9)) ** 0.8 if i < n else 0.01
            for s in (-1, 0, 1):
                e = w * (rr.uniform(0.6, 1.2) if s else 0); vs.append((x - math.sin(a) * s * e, y + math.cos(a) * s * e, z + (0.55 * e if s else 0) + 0.02 * math.sin(i * 2.1 + s)))
            x += math.cos(a) * math.cos(pit) * L / n; y += math.sin(a) * math.cos(pit) * L / n; z = max(0.03, z + math.sin(pit) * L / n); pit -= 1.75 / n
        for i in range(n):
            for j in (0, 1): fs.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
        c = lambda i, q: mix(mix((0.24, 0.28, 0.13), (0.50, 0.27, 0.25), (i // 3) / n), RIM, 0.4 if i % 3 == 1 else 0.0)
        m.add(vs, fs, c, 0.03); m.add([Vector(v) - Vector((0, 0, 0.006)) for v in vs], [f[::-1] for f in fs], c, 0.02)
    finish(m, "SnapStem", 75, ao=0.6, reach=0.5, recalc=False)
    # (share of the outline, share of the height), crown -> rolled rim -> throat
    prof = [(0.03, 1.0), (0.28, 0.97), (0.50, 0.88), (0.68, 0.75), (0.82, 0.57), (0.91, 0.38), (0.96, 0.23), (1.05, 0.17), (1.14, 0.19), (1.18, 0.09), (1.10, 0.0), (0.98, 0.02), (0.88, 0.14), (0.74, 0.36), (0.52, 0.56), (0.28, 0.66), (0.03, 0.70)]
    A, LIP, L, Wd = 60, 9, 1.18, 0.60
    for up in (True, False):
        m = M(); s = 1 if up else -1; Ht = 0.46 if up else 0.36; o = 3.0 if up else 8.0
        def front(a): return sstep(-0.95, -0.2, -math.sin(a))   # 0 at the hinge, 1 all round the mouth
        def pt(a, q, h, j):
            fr = front(a); q2 = 1 + (q - 1) * fr if q > 1 else q
            if q > 1: q2 += fr * 0.045 * n3((math.cos(a) * 2, math.sin(a) * 2, 0), 1.6, o)
            x = math.cos(a) * Wd * q2 * (1 + 0.10 * math.sin(a)); y = -L / 2 + math.sin(a) * L / 2 * q2 + 0.10 * h
            wave = (0.030 * math.sin(5 * a + 1) + 0.018 * math.sin(8 * a + 0.4)) * fr * max(0, 1 - 2.2 * h)   # the same wave on both rims, so they fit
            rib = math.cos(9 * math.atan2(x, 0.30 - y)); d = 1.0 + (0.13 * rib * sstep(0.02, 0.4, q) * sstep(1.1, 0.9, q) if j < LIP else 0.03 * rib)
            return Vector((x * (1 + (d - 1) * 0.6), y, s * h * Ht * d * (1 + 0.10 * n3((x, y, 0), 3, o)) + wave)), rib
        vs, ribs = [], []
        for j, (q, h) in enumerate(prof):
            for k in range(A): v, rb = pt(TAU * k / A, q, h, j); vs.append(v); ribs.append(rb)
        n = len(prof); fs = [(j * A + k, j * A + (k + 1) % A, j * A + A + (k + 1) % A, j * A + A + k) for j in range(n - 1) for k in range(A)] + [tuple(range(A))[::-1], tuple((n - 1) * A + k for k in range(A))]
        def col(i, p):
            j = i // A; rb = ribs[i]; spot = n3(p, 4.5, o)
            if j <= LIP:
                c = mix(MUD, MOSS, sstep(0.15, 0.75, j / LIP + 0.35 * n3(p, 3, o))); c = mix(c, RIM, 0.55 * max(0, rb) ** 2 * sstep(1, 4, j) + 0.75 * sstep(6, LIP, j)); c = mix(c, (0.42, 0.07, 0.17), 0.75 * sstep(-0.3, -1, rb) * sstep(1, 4, j))
                return mix(c, (0.15, 0.07, 0.12), 0.55 * sstep(0.15, 0.5, spot))
            return mix(mix((0.62, 0.10, 0.17), (0.40, 0.02, 0.17), sstep(10, 13, j)), (0.12, 0.01, 0.07), sstep(12.5, 16, j) * 0.8 + 0.25 * max(0, -rb))
        def glo(i, p):
            j = i // A
            return 0.10 + 0.08 * sstep(6, 9, j) if j <= LIP else 0.20 + 0.18 * max(0, ribs[i]) * sstep(10, 12, j)
        m.add(vs, fs, col, glo)
        T = 15
        for k in range(T):   # thorns: they stand on the rolled rim, lean out and hook back, the two rows half a step apart
            a = -math.pi / 2 + (k - (T - 1) / 2 + (0.25 if up else -0.25)) * 0.315 + rr.uniform(-0.04, 0.04); f = max(0, -math.sin(a)); h = (0.24 + 0.20 * f) * rr.uniform(0.72, 1.12)
            b, _ = pt(a, 1.13, 0.06, LIP); d = Vector((math.cos(a), math.sin(a), 0)); g = Vector((-d.y, d.x, 0)) * rr.uniform(-0.05, 0.05); z = Vector((0, 0, -s))
            p, r = smooth([(*(b - z * 0.03), 0.032), (*(b + z * h * 0.35 + d * 0.055 + g), 0.022), (*(b + z * h * 0.72 + d * 0.065 + g * 2), 0.012), (*(b + z * h + d * 0.02 + g * 2), 0.002)], 6)
            v2, f2 = tube(p, r, 6); m.add(v2, f2, lambda i, q: mix((0.42, 0.22, 0.10), BONE, sstep(0, 2.5, i // 6)), lambda i, q: 0.05 + 0.10 * (i // 6) / 5)
        for k in range(9):   # a few blisters on the back
            a = k * 2.39996 + o; q = 0.2 + 0.6 * ((k * 0.618) % 1); h = lerp(1.0, 0.72, q / 0.72 * q / 0.72); v, _ = pt(a, q, h, 2); w = [0.030, 0.058, 0.040][k % 3]
            ball(m, v, (w, w, w * 0.7), mix(RIM, (0.75, 0.32, 0.16), 0.5), 0.22, 0, 1 if w < 0.05 else 2)
        if not up:
            p, r = smooth([(0, -0.10, -0.12, 0.10), (0, -0.42, -0.10, 0.12), (0.03, -0.74, -0.02, 0.085), (0, -0.92, 0.09, 0.05), (-0.02, -0.90, 0.17, 0.035)], 12)   # the tongue, and the lure on its tip
            vs, fs = tube(p, r, 10, lambda k, i: 1 + 0.10 * (i % 2)); m.add(vs, fs, lambda i, q: mix((0.55, 0.05, 0.20), (1.0, 0.42, 0.30), sstep(3, 11, i // 10)), lambda i, q: 0.25 + 0.5 * sstep(4, 11, i // 10))
            ball(m, (-0.02, -0.89, 0.19), (0.062, 0.062, 0.070), (1.0, 0.72, 0.36), 1.0, 0, 2)
            p, r = smooth([(0, -0.16, -0.08, 0.17), (0, 0.02, -0.07, 0.19), (0, 0.15, -0.18, 0.15), (0, 0.22, -0.36, 0.03)], 8)   # the neck, sunk in the stem
            vs, fs = tube(p, r, 12, lambda k, i: 1 + 0.10 * math.cos(TAU * k / 12 * 3 + i * 0.55)); m.add(vs, fs, lambda i, q: mix(MUD, MOSS, 0.5 + 0.7 * n3(q, 5, 1)), 0.03)
        finish(m, "SnapUp" if up else "SnapLow", 70, ao=0.5, reach=0.3, ground=False)

def ling():
    m = M(); seg = 26   # a little mushroom on two feet, 0.8 tall, big eyes
    vs, fs = revolve([(0.10, 0.07), (0.19, 0.10), (0.225, 0.2), (0.19, 0.34), (0.15, 0.44)], 18); m.add(vs, fs, lambda i, p: mix((0.80, 0.70, 0.55), PALE, sstep(0.1, 0.4, p.z)), 0.12)
    cap = [(0.13, 0.42), (0.36, 0.40), (0.42, 0.44), (0.41, 0.53), (0.33, 0.66), (0.20, 0.75), (0.05, 0.79)]
    vs, fs = revolve(cap, seg, lambda k, i: 1 + 0.03 * math.cos(TAU * k / seg * 5)); m.add(vs, fs, lambda i, p: GILL if i // seg < 1 else mix((0.75, 0.45, 0.35), (0.92, 0.65, 0.45), sstep(0.45, 0.75, p.z)), lambda i, p: 0.6 if i // seg in (1, 2) else 0.4, lambda i, p: 0.0 if i // seg < 1 else 1.0)
    for k in range(9): a = k * 2.39996; z = 0.52 + 0.24 * k / 9; q = [0.41, 0.33, 0.2, 0.1][min(3, int((z - 0.5) / 0.08))]; ball(m, (math.cos(a) * q, math.sin(a) * q, z), (0.055, 0.055, 0.04), PALE, 0.8, 0, 1)
    for x in (-1, 1):
        ball(m, (x * 0.085, -0.185, 0.27), (0.062, 0.04, 0.078), DARK); ball(m, (x * 0.085 + 0.02, -0.222, 0.30), 0.02, (1, 1, 1), 1.0, 0, 1)
        ball(m, (x * 0.15, -0.175, 0.20), (0.035, 0.02, 0.022), (1.0, 0.5, 0.45), 0.3, 0, 1); ball(m, (x * 0.10, -0.04, 0.045), (0.075, 0.11, 0.05), (0.62, 0.50, 0.38)); ball(m, (x * 0.235, -0.03, 0.22), (0.045, 0.045, 0.06), PALE, 0.1)
    finish(m, "Ling", 80, ao=0.5, reach=0.2)

def shy():
    for v in range(3):   # a patch of thin glowing caps, 1.3 across, up to 1 tall, all on one root so it can duck as one
        m = M(); rr = random.Random(30 + v)
        for k in range(9):
            a = k * 2.39996 + v; q = 0.6 * math.sqrt(k / 9); h = rr.uniform(0.45, 1.05) * (1.1 - 0.5 * q); r = rr.uniform(0.11, 0.2); x, y = math.cos(a) * q, math.sin(a) * q; tx, ty = x * 1.3, y * 1.3
            vs, fs = tube([(x, y, -0.05), (lerp(x, tx, 0.3), lerp(y, ty, 0.3), h * 0.55), (tx, ty, h)], [0.03, 0.022, 0.018], 6); m.add(vs, fs, lambda i, p: mix(STEM_LO, PALE, sstep(0, 0.8, p.z)), lambda i, p: 0.3 * sstep(0.2, 0.9, p.z), 0.3)
            vs, fs = revolve([(0.02, -0.02), (r * 0.9, -0.05), (r, -0.02), (r * 0.85, r * 0.45), (r * 0.45, r * 0.85), (0.01, r)], 12); m.add(vs, fs, lambda i, p: PALE if i // 12 in (1, 2) else (0.8, 0.66, 0.6), lambda i, p: 1.0 if i // 12 in (1, 2) else 0.55, 1.0, at(tx, ty, h))
        finish(m, "Shy_" + "abc"[v], 75, ao=0.4, reach=0.3)

boom(); cannon(); snap(); ling(); shy()
export("toys")
