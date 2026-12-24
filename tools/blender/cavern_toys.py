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
    m = M()   # the stalk and its leaves; the head sits at (0, -0.25, 1.75)
    pts = [(0, 0.15, -0.05), (0, 0.32, 0.4), (0, 0.38, 0.9), (0, 0.22, 1.4), (0, -0.15, 1.72)]
    vs, fs = tube(pts, [0.24, 0.17, 0.15, 0.15, 0.17], 12, lambda k, i: 1 + 0.08 * (k % 2)); m.add(vs, fs, lambda i, p: mix((0.22, 0.34, 0.14), (0.45, 0.58, 0.24), sstep(0, 1.7, p.z)), 0.05, 0.2)
    for k in range(8): blade(m, (0, 0.1, 0.02), k * TAU / 8 + 0.2, 1.15 - 0.2 * (k % 2), 0.24, 0.7, 1.0, LEAF, n=5, fold=0.35, tint=0.3, glow=0.12)
    for k in range(6): a = k * 1.3; i = 0.5 + k * 0.2; ball(m, (0.16 * math.cos(a), 0.36 + 0.16 * math.sin(a) - 0.12 * max(0, i - 1.1), i), 0.05, PALE, 0.8, 0.5, 1)
    finish(m, "SnapStem", 75, ao=0.6, reach=0.5, recalc=False)
    for up in (True, False):   # half a head: hinge at 0, 1.15 long towards -y. The flat inside faces the other half
        m = M(); s = 1 if up else -1; A, B = 20, 7; L, Wd, Ht = 1.15, 0.62, 0.50 if up else 0.34
        vs, fs = [], []
        for j in range(B):   # rings from the lip (j 0) to the crown
            e = j / (B - 1) * math.pi / 2
            for k in range(A):
                a = TAU * k / A; vs.append((math.cos(a) * Wd * math.cos(e), -L / 2 + math.sin(a) * L / 2 * math.cos(e), s * Ht * math.sin(e)))
        for j in range(B - 1):
            for k in range(A): k1 = (k + 1) % A; f = (j * A + k, j * A + k1, j * A + A + k1, j * A + A + k); fs.append(f if up else f[::-1])
        m.add(vs, fs, lambda i, p: mix((0.62, 0.80, 0.30), (0.40, 0.18, 0.42), sstep(0.05, 0.42, abs(p.z) + 0.1 * n3(p, 4, 3))), lambda i, p: 0.5 if i < A else 0.14, lambda i, p: 0.5)
        mv = [(math.cos(TAU * k / A) * Wd * q, -L / 2 + math.sin(TAU * k / A) * L / 2 * q, s * d) for q, d in ((1.0, 0.0), (0.84, 0.03), (0.5, 0.14), (0.05, 0.18)) for k in range(A)]
        mf = [(j * A + k, j * A + (k + 1) % A, j * A + A + (k + 1) % A, j * A + A + k) for j in range(3) for k in range(A)]; mf = [f[::-1] for f in mf] if up else mf
        m.add(mv, mf, lambda i, p: mix((1.0, 0.45, 0.45), (0.55, 0.06, 0.14), min(1, i // A / 2)), lambda i, p: 0.55, 0.0)
        for k in range(13):   # teeth, all round but the hinge
            a = math.pi * (1.10 + 0.80 * k / 12) if False else -math.pi / 2 + (k - 6) * 0.36; x, y = math.cos(a) * Wd * 0.95, -L / 2 + math.sin(a) * L / 2 * 0.95; h = (0.24 if k % 2 == (0 if up else 1) else 0.15)
            v2, f2 = revolve([(0.055, 0), (0.045, h * 0.5), (0.004, h)], 7); m.add(v2, f2, (1.0, 0.97, 0.86), 0.25, 0, at(x, y, 0) @ (Matrix.Rotation(math.pi, 4, 'X') if up else Matrix.Identity(4)))
        if up:
            for x in (-1, 1):   # eyes on top
                ball(m, (x * 0.30, -0.42, 0.44), 0.15, (0.97, 0.95, 0.75), 0.75, 0, 3); ball(m, (x * 0.32, -0.545, 0.47), (0.065, 0.045, 0.09), DARK)
            for k in range(7): a = k * 2.4; ball(m, (math.cos(a) * 0.3, -0.25 - 0.5 * (k / 7), 0.44 * math.sqrt(max(0.1, 1 - (0.3 * math.cos(a) / 0.62) ** 2 - ((0.325 - 0.5 * k / 7) / 0.6) ** 2))), 0.05, PALE, 0.6, 0, 1)
        finish(m, "SnapUp" if up else "SnapLow", 60, ao=0.4, reach=0.3, recalc=False, ground=False)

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
