"""Builds models/caverns/ring.glb: what replaced the upper ring (walkable caps, springs, vines, job marks, ore...).
Run:  blender -b -P tools/blender/cavern_ring.py -- ring
Uses the helpers and the colour/UV rules of cavern_kit.py."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "ring"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))

PALE = (0.97, 0.93, 0.82); ROCK = (0.47, 0.41, 0.35); ROCK_D = (0.31, 0.27, 0.24); MOSS = (0.30, 0.40, 0.14); BARK = (0.38, 0.29, 0.20)
def at(x, y, z): return Matrix.Translation((x, y, z))
def rotz(a): return Matrix.Rotation(a, 4, 'Z')

def walkcap(name, seed, kind):
    """A cap to stand on: radius 1, top at 0 and flat out to 0.93, pale lit rim, gills underneath down to -0.3"""
    m = M(); rr = random.Random(seed); ph = rr.random() * 9; seg = 56
    lob = [1.0 + 0.022 * math.sin(TAU * k / seg * 3 + ph) + (0.03 * math.sin(TAU * k / seg * 8 + ph) if kind == "band" else 0.012 * math.sin(TAU * k / seg * 7 + ph)) for k in range(seg)]
    prof = [(0.02, 0.0), (0.1, 0.0), (0.2, 0.0), (0.3, -0.002), (0.4, -0.003), (0.5, -0.003), (0.6, -0.003), (0.7, -0.003), (0.8, -0.002), (0.875, 0.0), (0.93, -0.004), (0.975, -0.022), (1.0, -0.058), (0.985, -0.095), (0.94, -0.112)]
    n = len(prof); prof += [(0.80, -0.135), (0.55, -0.185), (0.33, -0.25), (0.2, -0.3)]
    vs, fs = revolve(prof, seg, lambda k, i: lerp(1.0, lob[k], sstep(0.4, 0.95, prof[i][0])), None, True, True)
    vs = [(x, y, z - (0.05 if n <= i // seg < n + 3 and i % seg % 2 == 0 else 0)) for i, (x, y, z) in enumerate(vs)]
    BASE = (0.62, 0.54, 0.48); DK = (0.36, 0.30, 0.27); LT = (0.86, 0.79, 0.70)
    def cc(i, p):
        j, k = i // seg, i % seg; r = prof[j][0]
        if j >= n: return mix(GILL, (1, 1, 1), 0.35) if k % 2 == 0 else (0.28, 0.22, 0.19)
        if j >= 10: return mix(LT, PALE, sstep(0.9, 1.0, r)) if j < 13 else mix(BASE, DK, 0.5)
        if kind == "band": c = mix(BASE, [DK, BASE, LT, BASE, DK, LT, BASE, DK, BASE, LT][min(j, 9)], 0.7)
        elif kind == "ray": c = mix(mix(LT, BASE, sstep(0.0, 0.5, r)), DK, (0.45 if k % 4 == 0 else 0.0) * sstep(0.15, 0.5, r))
        elif kind == "scale": c = mix(BASE, DK, 0.55 * (1 - sstep(0.1, 0.75, r)))
        else: c = mix(BASE, LT, 0.35 * sstep(0.3, 0.85, r))
        if kind == "ray": c = mix(c, (0.52, 0.60, 0.26), 0.75 * sstep(0.02, 0.35, n3(p, 4.0, 9)) * sstep(0.2, 0.5, r))   # soft moss
        return mix(c, DK, 0.4 * clamp(n3(p, 3.0, seed) + 0.1))
    def gg(i, p):
        j = i // seg
        if j >= n: return 0.7 if i % seg % 2 == 0 else 0.15
        return 0.9 if j in (11, 12) else 0.4 if j in (10, 13) else 0.12
    m.add(vs, fs, cc, gg, lambda i, p: 0.45 if 10 < i // seg < 13 else 1.0)
    def plate(x, y, s, h, c, g, t, sides=11, sq=1.0, a=0.0):
        v2, f2 = revolve([(s, -0.006), (s * 0.94, h * 0.55), (s * 0.7, h), (s * 0.1, h)], sides, lambda k, i: 1 + 0.08 * math.sin(k * 2.3 + x * 31))
        m.add(v2, f2, c, g, t, at(x, y, 0) @ rotz(a) @ Matrix.Diagonal((sq, 1, 1, 1)))
    if kind == "spot":
        for k in range(17):
            a = k * 2.39996 + rr.uniform(-0.2, 0.2); q = 0.84 * math.sqrt((k + 0.6) / 17)
            plate(math.cos(a) * q, math.sin(a) * q, rr.uniform(0.035, 0.085), 0.008, PALE, 0.4, 0.25)
    if kind == "scale":
        for ring, cnt in ((0.2, 6), (0.38, 11), (0.56, 16), (0.73, 21)):
            for k in range(cnt):
                a = TAU * (k + ring * 7 % 1) / cnt + rr.uniform(-0.05, 0.05); q = ring + rr.uniform(-0.02, 0.02)
                plate(math.cos(a) * q, math.sin(a) * q, 0.055, 0.007, mix(DK, BASE, 0.2 + rr.random() * 0.5), 0.05, 1.0, 8, 1.35, a)
        plate(0, 0, 0.11, 0.008, DK, 0.1, 1.0, 14)
    for k in range(10):   # threads and drops under the rim
        a = TAU * (k + rr.random() * 0.6) / 10; L = rr.uniform(0.05, 0.16); x, y = math.cos(a) * 0.9, math.sin(a) * 0.9
        v2, f2 = tube([(x, y, -0.11), (x, y, -0.11 - L)], [0.005, 0.003], 4); m.add(v2, f2, PALE, 0.4, 0.6)
        v2, f2 = blob(1, (0.013, 0.013, 0.022), 0, 1, 0); m.add([p + Vector((x, y, -0.12 - L)) for p in v2], f2, PALE, 1.0, 0.7)
    finish(m, name, 60, ao=0.7, reach=0.35, ground=False)

def walkstem(name, seed):
    """Radius 1 half way up, 0..1 tall: ribbed, flared foot, a torn skirt"""
    m = M(); rr = random.Random(seed); ph = rr.random() * 9; seg = 32
    prof = [(1.5, -0.02), (1.38, 0.02), (1.16, 0.07), (1.02, 0.16), (0.95, 0.32), (0.9, 0.5), (0.88, 0.7), (0.92, 0.85), (1.1, 0.95), (1.4, 1.0)]
    vs, fs = revolve(prof, seg, lambda k, i: 1 + 0.05 * math.sin(k * TAU / seg * 3 + ph + i * 0.35) + (0.05 if k % 2 else -0.02) + (0.10 * max(0, math.sin(k * TAU / seg * 5 + ph)) if i < 2 else 0))
    m.add(vs, fs, lambda i, p: mix(mix(mix(MOSS, STEM_LO, sstep(0.02, 0.14, p.z + 0.05 * n3(p, 2, seed))), STEM, sstep(0.05, 0.6, p.z)), STEM_LO, 0.0 if i % 2 else 0.5), lambda i, p: 0.10 * sstep(0.6, 1.0, p.z))
    vs, fs = revolve([(0.9, 0.86), (1.35, 0.84), (1.75, 0.80), (1.62, 0.805), (0.9, 0.83)], seg, lambda k, i: 1 + (0.10 if k % 2 else -0.05) * (i in (2, 3)) + 0.06 * math.sin(k * 0.9 + ph), None, False, False)
    m.add(vs, fs, lambda i, p: mix(STEM, PALE, 0.4) if i % 2 else STEM_LO, 0.12, 0.15)
    finish(m, name, 70, ao=0.7, reach=0.8, ground=False)

def bounce():
    """The spring: a fat ribbed bellows with a plump swirled cushion on it; radius 1.5, 0.9 tall. Squashed by the game"""
    m = M(); seg = 48
    prof = [(1.25, -0.05), (1.32, 0.03), (1.08, 0.09), (1.30, 0.16), (1.05, 0.23), (1.27, 0.30), (1.02, 0.36)]
    vs, fs = revolve(prof, seg, None, None, True, False); m.add(vs, fs, lambda i, p: PALE if (i // seg) in (1, 3, 5) else (0.40, 0.27, 0.28), lambda i, p: 0.5 if (i // seg) in (1, 3, 5) else 0.0, 0.5)
    pr = [(1.02, 0.36), (1.32, 0.37), (1.48, 0.44), (1.5, 0.54), (1.42, 0.66), (1.24, 0.77), (0.98, 0.85), (0.7, 0.90), (0.42, 0.90), (0.2, 0.86), (0.05, 0.83)]
    vs, fs = revolve(pr, seg, lambda k, i: 1 + 0.035 * math.cos(TAU * k / seg * 8 - i * 0.35), None, False, True)
    def sw(i): j = i // seg; return 0.5 + 0.5 * math.sin(TAU * (i % seg) / seg * 4 + j * 0.62)
    m.add(vs, fs, lambda i, p: mix((0.46, 0.37, 0.37), PALE, sstep(0.4, 0.65, sw(i))), lambda i, p: 0.35 + 0.65 * sstep(0.4, 0.65, sw(i)), 1.0)
    for k in range(12):
        a = k * TAU / 12; v2, f2 = blob(2, (0.11, 0.11, 0.09), 0, 1, 0); m.add([p + Vector((math.cos(a) * 1.5, math.sin(a) * 1.5, 0.47)) for p in v2], f2, (1, 1, 0.9), 1.0, 0.3)
    finish(m, "Bounce", 75, ao=0.6, reach=0.5, ground=False)

def vines():
    m = M(); q = 0.045   # one stretch of rope, z 0..1, radius 1: three strands, a whole turn, so stretches join up
    for s in range(3):   # (made as thin as it hangs in the game, then widened to radius 1)
        pts = [(math.cos(TAU * (i / 12 + s / 3)) * 0.5 * q, math.sin(TAU * (i / 12 + s / 3)) * 0.5 * q, i / 12) for i in range(13)]
        vs, fs = tube(pts, [0.55 * q] * 13, 6); vs = [Vector((p.x / q, p.y / q, p.z)) for p in vs]; m.add(vs, fs, [(0.62, 0.72, 0.36), (0.42, 0.40, 0.22), (0.80, 0.90, 0.55)][s], 0, [0.5, 0.0, 1.0][s]); m.g[-len(vs):] = [[0.35, 0.0, 0.95][s]] * len(vs)
    finish(m, "VineRope", 80, ao=0, ground=False)
    m = M(); rr = random.Random(31)   # leaves and a lit bud that hang on it, 0.6 across
    for k in range(5): blade(m, (0, 0, 0), k * TAU / 5 + rr.uniform(-0.3, 0.3), 0.42, 0.10, 0.1, 1.5, (0.34, 0.5, 0.18), n=3, tint=0.35, glow=0.2)
    v2, f2 = revolve([(0.02, 0), (0.07, -0.12), (0.10, -0.24), (0.05, -0.36), (0.01, -0.38)], 8); m.add(v2, f2, PALE, 1.0, 0.9)
    finish(m, "VineTuft", 80, ao=0, recalc=False, ground=False)
    m = M()   # the root it's tied to: bends over at 2.5 m, foot spread out
    pts = [(0, 0.55, -0.1), (0, 0.42, 0.5), (0.06, 0.3, 1.1), (0.02, 0.3, 1.7), (0, 0.22, 2.2), (0, 0.02, 2.45), (0, -0.18, 2.36)]
    vs, fs = tube(pts, [0.26, 0.17, 0.14, 0.13, 0.13, 0.11, 0.05], 10, lambda k, i: 1 + 0.12 * (k % 3 == 0)); m.add(vs, fs, lambda i, p: mix(BARK, (0.55, 0.44, 0.3), clamp(0.4 + n3(p, 3, 2))))
    for k in range(5):
        a = k * TAU / 5 + 0.3; vs, fs = tube([(0, 0.5, 0.35), (math.cos(a) * 0.35, 0.5 + math.sin(a) * 0.35, 0.10), (math.cos(a) * 0.75, 0.5 + math.sin(a) * 0.75, -0.06)], [0.12, 0.10, 0.03], 7); m.add(vs, fs, BARK)
    for k in range(4):   # the knot
        vs, fs = revolve([(0.16, -0.04), (0.20, 0), (0.16, 0.04)], 10); m.add(vs, fs, (0.8, 0.9, 0.55), 0.8, 1.0, at(0, 0.05 + 0.055 * (k - 1.5), 2.40) @ Matrix.Rotation(math.pi / 2, 4, 'X'))
    finish(m, "VinePost", 70, ao=0.6, reach=0.5)

def puffcap():
    """The floating raft: collision radius 2.43, top at 0.41 and flat, a ring of air bladders, bright spots"""
    m = M(); rr = random.Random(41); seg = 60; Y = (0.95, 0.70, 0.26); YD = (0.68, 0.43, 0.14)
    prof = [(0.05, 0.40), (0.5, 0.41), (1.0, 0.405), (1.5, 0.40), (1.95, 0.40), (2.3, 0.41), (2.45, 0.39), (2.56, 0.31), (2.55, 0.18), (2.35, 0.04), (1.6, -0.04), (0.6, -0.16)]
    vs, fs = revolve(prof, seg, lambda k, i: 1 + 0.012 * math.sin(k * TAU / seg * 10) * (i > 5))
    def cc(i, p):
        j, k = i // seg, i % seg
        c = [YD, Y, mix(YD, Y, 0.4), Y, mix(Y, YD, 0.3), Y, (1.0, 0.92, 0.62), (1.0, 0.86, 0.5), Y, YD, YD, YD][j]
        return mix(mix(c, YD, 0.3 if k % 5 == 0 and 1 < j < 5 else 0), YD, 0.35 * clamp(n3(p, 1.3, 2)))
    m.add(vs, fs, cc, lambda i, p: [0.1, 0.15, 0.1, 0.15, 0.15, 0.4, 0.95, 0.7, 0.3, 0.2, 0.2, 0.2][i // seg], 0.0)
    for k in range(14):
        a = k * TAU / 14; vs, fs = revolve([(0.03, -0.24), (0.2, -0.18), (0.29, -0.02), (0.27, 0.13), (0.14, 0.23), (0.02, 0.24)], 12)
        m.add(vs, fs, lambda i, p: mix((0.80, 0.42, 0.12), (1.0, 0.88, 0.5), i // 12 / 5), lambda i, p: 0.25 + 0.12 * (i // 12), 0.0, at(math.cos(a) * 2.52, math.sin(a) * 2.52, 0.12))
    for k in range(13):
        a = k * 2.39996; q = 2.05 * math.sqrt((k + 0.8) / 13); s = rr.uniform(0.13, 0.27)
        vs, fs = revolve([(s, 0.38), (s * 0.95, 0.42), (s * 0.7, 0.432), (s * 0.1, 0.432)], 13, lambda k2, i: 1 + 0.06 * math.sin(k2 * 2.1 + k)); m.add(vs, fs, (1.0, 0.95, 0.76), 0.6, 0.0, at(math.cos(a) * q, math.sin(a) * q, 0))
    finish(m, "PuffCap", 70, ao=0.6, reach=0.5, ground=False)

def rockpile(m, rr, c, s, n=16, bev=0.1, moss=0.55, col=ROCK, flat=None):
    """One rounded stone"""
    pts = [Vector(c) + Vector((rr.uniform(-s[0], s[0]), rr.uniform(-s[1], s[1]), rr.uniform(-s[2], s[2]))) for _ in range(n)]
    if flat is not None: pts = [Vector((p.x, p.y, min(p.z, flat))) for p in pts]
    vs, fs = hull(pts, min(bev, min(s) * 0.45), 2); k = rr.uniform(0.88, 1.1); top = max(p.z for p in pts); h = max(top - min(p.z for p in pts), 0.01)
    m.add(vs, fs, lambda i, p: mix(tuple(clamp(x * k) for x in mix(ROCK_D, col, clamp(0.85 + n3(p, 1.1, 3)))), MOSS, moss * sstep(0.5, 0.95, 1 - (top - p.z) / h + 0.5 * n3(p, 1.7, 8))))

def lips():
    for v in range(3):   # the ledge's edge: x along it (2.6 long), -y out over the drop, floor at 0. Rounded stones, moss, roots
        m = M(); rr = random.Random(50 + v)
        for k in range(4): rockpile(m, rr, (-1.05 + k * 0.7, rr.uniform(-0.05, 0.1), -0.34), (0.56, 0.5, 0.42), 20, 0.16, 0.9, flat=rr.uniform(0.02, 0.06))
        for k in range(11):   # moss hanging in tongues
            x = rr.uniform(-1.3, 1.3); L = rr.uniform(0.5, 1.7); w = rr.uniform(0.14, 0.30); y0 = -0.50; vs = []
            for j in range(5):
                t = j / 4
                for s in (-1, 0, 1): vs.append((x + s * w * (1 - t) ** 0.6, y0 - 0.06 * (s == 0) + 0.10 * t, -0.02 - L * t))
            fs = [(j * 3 + q, j * 3 + q + 1, j * 3 + q + 4, j * 3 + q + 3) for j in range(4) for q in (0, 1)]
            c0 = lambda i, p, L=L: mix((0.42, 0.52, 0.20), (0.18, 0.27, 0.11), clamp(-p.z / L)); g0 = lambda i, p, L=L: 0.35 * sstep(0.6, 1.0, -p.z / L)
            m.add(vs, fs, c0, g0, 0.35); m.add(vs, [f[::-1] for f in fs], c0, g0, 0.35)
        for k in range(4):
            x = rr.uniform(-1.2, 1.2); L = rr.uniform(1.2, 3.4); pts = [Vector((x + 0.12 * math.sin(i * 1.3 + k), -0.44 + 0.08 * math.sin(i + k), -0.3 - L * i / 6)) for i in range(7)]
            vs, fs = tube(pts, [0.07 * (1 - i / 7.5) for i in range(7)], 6); m.add(vs, fs, BARK)
            if k % 2: vs, fs = blob(1, (0.07, 0.07, 0.11), 0, 1, 0); m.add([p + pts[-1] for p in vs], fs, PALE, 1.0, 1.0)
        finish(m, "Lip_" + "abc"[v], 70, ao=0.2, reach=0.4, recalc=False, ground=False)
    for v in range(2):   # what seems to hold it up: roots gripping the face with big brackets growing on them. 0 = the ledge's floor, 6 m down
        m = M(); rr = random.Random(60 + v)
        for s in (-1, 0, 1):
            for q in range(2):
                pts = [Vector((s * (1.5 - 0.17 * i) + 0.3 * (q - 0.5) + 0.16 * math.sin(i * 1.5 + q + s), -0.28 + 0.035 * i, -0.3 - i * (0.76 + 0.1 * q))) for i in range(8)]
                vs, fs = tube(pts, [0.30, 0.28, 0.25, 0.21, 0.18, 0.14, 0.10, 0.03], 8, lambda k, i: 1 + 0.10 * (k % 2)); m.add(vs, fs, lambda i, p: mix((0.46, 0.36, 0.25), (0.70, 0.58, 0.40), clamp(0.5 + n3(p, 2, 5))))
        for k in range(5): oshelf(m, (0.9 * math.sin(k * 2.2 + v), -0.18, -1.2 - k * 1.05), lerp(3.0, 1.2, k / 4), lerp(1.8, 0.8, k / 4), 0.26, 70 + k + v * 9, (0.82, 0.60, 0.42), 16, 1.0, 0.6)
        finish(m, "Corbel_" + "ab"[v], 65, ao=0.35, reach=0.8, ground=False)
    for v in range(3):   # growth on the bare cliff where the ring used to be. 6 wide, 7 tall, 0 = middle
        m = M(); rr = random.Random(80 + v)
        for k in range(9):
            t = k / 8; w = lerp(3.2, 0.9, t) * rr.uniform(0.8, 1.15); x0 = math.sin(k * 1.9 + v) * 1.7; z0 = 2.9 - t * 5.8
            oshelf(m, (x0, 0.15, z0), w, w * 0.62, 0.14 + w * 0.09, 90 + k + v * 11, (0.82, 0.58, 0.40), 16, 1.0, 0.6)
            for q in range(2):   # beads on threads under the rim
                x = x0 + rr.uniform(-0.3, 0.3) * w; y = 0.15 - w * 0.4; L = rr.uniform(0.3, 0.9)
                vs, fs = tube([(x, y, z0), (x, y, z0 - L)], [0.018, 0.012], 4); m.add(vs, fs, PALE, 0.3, 0.6); vs, fs = blob(1, (0.055, 0.055, 0.085), 0, 1, 0); m.add([p + Vector((x, y, z0 - L)) for p in vs], fs, PALE, 1.0, 0.9)
        for k in range(6):
            x = rr.uniform(-2.8, 2.8); st = rr.uniform(0.7, 0.95); pts = [Vector((x + 0.35 * math.sin(i * 0.8 + k * 2), -0.12 - 0.12 * abs(math.sin(i * 1.1 + k)), 3.4 - i * st)) for i in range(9)]
            vs, fs = tube(pts, [0.17 * (1 - i / 9.5) for i in range(9)], 7); m.add(vs, fs, lambda i, p: mix(BARK, (0.5, 0.4, 0.27), clamp(0.4 + n3(p, 2, 5))))
        finish(m, "WallGrowth_" + "abc"[v], 65, ao=0.7, reach=1.0, ground=False)

def jobs():
    m = M(); rr = random.Random(120)   # healing pool: rounded stones, radius 1 inside, 1.35 out. The water is a disc of its own
    for k in range(13):
        a = k * TAU / 13; v = M(); rockpile(v, rr, (0, 0, 0.08), (0.17, 0.26, 0.16), 18, 0.07, 0.6, (0.60, 0.57, 0.50)); m.join(v, rotz(a) @ at(1.16, 0, 0))
    finish(m, "PoolRim", 70, ao=0.7, reach=0.4)
    m = M()   # three tall lit bells bending over the pool, to find it by from afar; same middle as the rim, 2.6 tall at scale 1
    for k in range(3):
        a = k * TAU / 3 + 0.5; x, y = math.cos(a) * 1.45, math.sin(a) * 1.45
        pts = [(x, y, -0.05), (x * 1.08, y * 1.08, 0.7), (x * 0.98, y * 0.98, 1.5), (x * 0.72, y * 0.72, 2.05), (x * 0.46, y * 0.46, 2.1), (x * 0.38, y * 0.38, 1.92)]
        vs, fs = tube(pts, [0.09, 0.06, 0.05, 0.045, 0.04, 0.03], 8); m.add(vs, fs, (0.45, 0.60, 0.38), 0.15, 0.3)
        vs, fs = revolve([(0.03, 0.05), (0.13, 0.0), (0.18, -0.14), (0.19, -0.3), (0.27, -0.42), (0.17, -0.34), (0.05, -0.1)], 14, lambda k2, i: 1 + (0.08 * math.cos(k2 * TAU / 14 * 7) if i in (4,) else 0)); m.add(vs, fs, lambda i, p: mix(PALE, (0.6, 0.75, 0.7), 0.4 if i < 28 else 0), lambda i, p: 0.6 if i < 42 else 1.0, 1.0, at(x * 0.38, y * 0.38, 1.9))
        for q in range(4): blade(m, (x, y, 0), a + (q - 1.5) * 0.8, 0.5, 0.10, 0.8, 1.3, (0.32, 0.5, 0.25), n=4, tint=0.3)
    finish(m, "PoolBells", 75, ao=0.4, reach=0.4, recalc=False)
    m = M()   # its water: rings of light, radius 1.05
    vs, fs = revolve([(1.05, 0.0), (0.9, 0.004), (0.72, 0.0), (0.55, 0.004), (0.36, 0.0), (0.2, 0.004), (0.03, 0.0)], 40, lambda k, i: 1 + 0.03 * math.sin(k * 0.7 + i) * (0 < i), None, False, True)
    m.add(vs, fs, lambda i, p: (0.62, 0.90, 0.86) if (i // 40) % 2 else (0.30, 0.55, 0.54), lambda i, p: 0.9 if (i // 40) % 2 else 0.5, 0.8); finish(m, "PoolWater", 80, ao=0, ground=False)
    m = M(); rr = random.Random(130)   # chime: a bent root 2.9 m tall with crystal bells of three lengths, foot at 0
    pts = [(0.75, 0, -0.1), (0.72, 0, 0.7), (0.86, 0.04, 1.5), (0.62, 0, 2.3), (0.1, 0, 2.85), (-0.5, 0, 2.8), (-0.85, 0, 2.45)]
    vs, fs = tube(pts, [0.24, 0.16, 0.14, 0.13, 0.11, 0.08, 0.03], 9, lambda k, i: 1 + 0.1 * (k % 2)); m.add(vs, fs, lambda i, p: mix(BARK, (0.55, 0.44, 0.3), clamp(0.4 + n3(p, 3, 2))))
    for k in range(5): rockpile(m, rr, (0.72 + math.cos(k * 1.26) * 0.3, math.sin(k * 1.26) * 0.3, 0.05), (0.2, 0.2, 0.16), 14, 0.06)
    for x, z0, L, r in ((0.32, 2.68, 1.15, 0.13), (-0.08, 2.84, 1.6, 0.16), (-0.5, 2.78, 0.9, 0.12)):
        vs, fs = tube([(x, 0, z0), (x, 0, z0 - 0.3)], [0.015, 0.015], 4); m.add(vs, fs, PALE)
        vs, fs = revolve([(0.02, 0), (r, -0.16), (r * 1.05, -L * 0.65), (0.01, -L)], 6); m.add(vs, fs, lambda i, p: mix(PALE, (0.6, 0.55, 0.65), 0.5 if 6 <= i < 18 else 0), lambda i, p: 0.95 if i < 6 or i > 17 else 0.45, 1.0, at(x, 0, z0 - 0.3))
    finish(m, "Chime", 40, ao=0.5, reach=0.5)
    m = M(); rr = random.Random(140)   # old grave: a long mound edged with stones, a leaning headstone, bones, candles. 2.4 x 3.6
    vs, fs = blob(3, (0.95, 1.5, 0.42), 0.1, 1.6, 3); m.add(vs, fs, lambda i, p: mix((0.30, 0.23, 0.16), MOSS, sstep(0.0, 0.5, n3(p, 1.5, 4) + 0.2)))
    for k in range(16): a = k * TAU / 16; rockpile(m, rr, (math.cos(a) * 1.05, math.sin(a) * 1.65, 0.06), (0.2, 0.2, 0.17), 14, 0.07, 0.6)
    vs, fs = hull([(x * 0.62, y, z) for x in (-1, 1) for y in (-0.13, 0.13) for z in (-0.1, 1.3)] + [(x * 0.45, y, 1.6) for x in (-1, 1) for y in (-0.13, 0.13)] + [(0, y, 1.74) for y in (-0.13, 0.13)], 0.09, 3); hs = at(0, 1.72, 0) @ Matrix.Rotation(-0.13, 4, 'X') @ Matrix.Rotation(0.06, 4, 'Y')
    m.add(vs, fs, lambda i, p: mix((0.54, 0.51, 0.45), MOSS, 0.7 * sstep(0.0, 0.45, n3(p, 1.8, 6))), xf=hs)
    for a, b in (((0, -0.15, 1.35), (0, -0.15, 0.55)), ((-0.26, -0.15, 1.08), (0.26, -0.15, 1.08))): v2, f2 = tube([a, b], [0.045, 0.045], 6); m.add(v2, f2, (1, 0.85, 0.55), 0.9, 1.0, hs)
    for k in range(6):
        a = [0.7, 2.4, 3.6, 5.6, 1.9, 1.2][k]; h = rr.uniform(0.18, 0.42); x, y = math.cos(a) * 1.28, math.sin(a) * 1.85
        v2, f2 = revolve([(0.085, 0), (0.075, h), (0.02, h - 0.02)], 8); m.add(v2, f2, (0.88, 0.82, 0.68), xf=at(x, y, 0)); v2, f2 = revolve([(0.01, h), (0.035, h + 0.05), (0.004, h + 0.17)], 6); m.add(v2, f2, (1, 0.8, 0.4), 1.0, 0.0, at(x, y, 0))
    for k in range(5):
        a = rr.random() * TAU; p0 = Vector((rr.uniform(-0.5, 0.5), rr.uniform(-1.1, 0.7), 0.36)); d = Vector((math.cos(a), math.sin(a), 0.3)) * 0.3; v2, f2 = tube([p0 - d, p0 - d * 0.8, p0 + d * 0.8, p0 + d], [0.07, 0.035, 0.035, 0.07], 7); m.add(v2, f2, (0.84, 0.80, 0.68))
    finish(m, "Grave", 65, ao=0.7, reach=0.7)
    m = M()   # start of the jump run: an arch of two leaning mushrooms with a lit garland, 4 wide, along x
    for s in (-1, 1): shroom(m, (s * 2.0, 0, 0), 3.4, 0.85, "dome", 24, 0.2, (-s * 0.5, 0), (0.85, 0.6, 0.45), 6, True, 5 + s, glow=0.5)
    gp = [Vector((lerp(-1.65, 1.65, t), 0, 2.75 - 0.75 * math.sin(t * math.pi))) for t in [i / 12 for i in range(13)]]
    vs, fs = tube(gp, [0.03] * 13, 6); m.add(vs, fs, (0.4, 0.5, 0.25))
    for i in range(1, 12):
        vs, fs = revolve([(0.01, 0), (0.09, -0.08), (0.10, -0.18), (0.01, -0.3 - 0.08 * (i % 2))], 8); m.add([Vector(p) + gp[i] for p in vs], fs, PALE, 1.0, 0.5 + 0.5 * (i % 2))
    finish(m, "RunArch", 65, ao=0.6, reach=0.8)

def small():
    for v in range(2):   # ore: gold growing out of a split rock, about 1.6 tall, back to the wall at +y
        m = M(); rr = random.Random(170 + v)
        for k in range(7): a = k * TAU / 7; rockpile(m, rr, (math.cos(a) * 0.5, math.sin(a) * 0.36 + 0.1, 0.2 + 0.25 * (math.sin(a) > 0)), (0.34, 0.3, 0.34), 18, 0.11, 0.1, (0.42, 0.37, 0.33))
        for k in range(13):
            a = k * 2.39996; q = 0.38 * math.sqrt(k / 13); L = rr.uniform(0.6, 1.05) * (1.4 - q * 1.6); r = L * 0.17
            d = Vector((math.cos(a) * q * 1.7, math.sin(a) * q * 1.7 - 0.25, 1)).normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
            vs, fs = revolve([(r * 0.7, 0), (r, L * 0.68), (r * 0.55, L * 0.9), (0.01, L)], 6); m.add(vs, fs, lambda i, p: (0.60, 0.38, 0.09) if i < 6 else (0.98, 0.76, 0.24) if i < 12 else (1, 0.95, 0.65), lambda i, p: 0.15 if i < 6 else 0.6 if i < 12 else 1.0, 0.0, at(math.cos(a) * q, math.sin(a) * q, 0.28) @ d)
        for k in range(9): a = rr.random() * TAU; zz = rr.uniform(0.1, 0.45); vs, fs = blob(1, (0.07, 0.07, 0.06), 0.25, 9, k); m.add([p + Vector((math.cos(a) * 0.74, math.sin(a) * 0.6 + 0.05, zz)) for p in vs], fs, (1.0, 0.8, 0.3), 0.7)
        finish(m, "Ore_" + "ab"[v], 40, ao=0.7, reach=0.5)
    m = M()   # bloom: petals open round a lit heart, 1.2 tall
    for r, cnt, L, up in ((0, 7, 0.62, 0.35), (1, 6, 0.52, 0.8), (2, 5, 0.40, 1.2)):
        for k in range(cnt): blade(m, (0, 0, 0.32), (k + r * 0.5) * TAU / cnt, L, 0.17 - r * 0.03, up, 0.9 - 0.5 * r, (0.92, 0.62, 0.70), n=5, fold=0.35, tint=1.0, glow=0.75)
    vs, fs = revolve([(0.16, -0.02), (0.09, 0.15), (0.12, 0.34)], 9); m.add(vs, fs, (0.36, 0.46, 0.2))
    vs, fs = blob(2, (0.15, 0.15, 0.18), 0.12, 6, 1); m.add([p + Vector((0, 0, 0.50)) for p in vs], fs, (1, 0.93, 0.75), 1.0, 0.15)
    for k in range(7): a = k * TAU / 7; q = [Vector((math.cos(a) * w, math.sin(a) * w, z)) for w, z in ((0.05, 0.55), (0.14, 0.9), (0.24, 1.08))]; vs, fs = tube(q, [0.012, 0.01, 0.008], 4); m.add(vs, fs, PALE, 0.6); vs, fs = blob(1, (0.04,) * 3, 0, 1, 0); m.add([p + q[-1] for p in vs], fs, PALE, 1.0, 0.3)
    for k in range(6): blade(m, (0, 0, 0), k * TAU / 6 + 0.3, 0.5, 0.12, 0.5, 1.1, (0.28, 0.42, 0.16), n=4)
    finish(m, "Bloom", 80, ao=0.5, reach=0.4, recalc=False)
    for v in range(3):   # falling stalactite: point at 0, 4.5 tall, 1 wide at the top
        m = M(); ph = v * 3.1; seg = 12
        prof = [(0.02, 0), (0.09, 0.5), (0.15, 1.1), (0.18, 1.3), (0.24, 1.95), (0.29, 2.35), (0.33, 2.95), (0.41, 3.35), (0.48, 3.95), (0.45, 4.3), (0.2, 4.5)]
        vs, fs = revolve(prof, seg, lambda k, i: 1 + 0.10 * math.sin(k * TAU / seg * 3 + ph + i * 0.5) + 0.04 * math.sin(k * TAU / seg * 5 + i * 1.3)); m.add(vs, fs, lambda i, p: mix(mix((0.64, 0.54, 0.44), (0.40, 0.34, 0.29), clamp(0.45 + 0.8 * n3((p.x * 2, p.y * 2, p.z * 1.6), 1.2, ph))), (0.80, 0.68, 0.54), sstep(1.1, 0.1, p.z) * 0.6))
        for k in range(4): a = k * 1.6 + ph; L = 0.9 + 0.15 * k; vs, fs = revolve([(0.01, -L), (0.07, -L * 0.4), (0.13, 0), (0.05, 0.25)], 8); m.add(vs, fs, (0.50, 0.42, 0.35), xf=at(math.cos(a) * 0.32, math.sin(a) * 0.32, 3.2 + 0.12 * k))
        finish(m, "Stalactite_" + "abc"[v], 65, ao=0.6, reach=0.6, ground=False)
    m = M(); rr = random.Random(200)   # ember vent: a low cone of baked mud, radius 1.9, a hot throat, cracks that glow
    seg = 36; prof = [(1.9, -0.03), (1.6, 0.10), (1.2, 0.30), (0.85, 0.58), (0.62, 0.74), (0.48, 0.72), (0.38, 0.45), (0.05, 0.36)]
    vs, fs = revolve(prof, seg, lambda k, i: 1 + 0.06 * math.sin(k * TAU / seg * 4 + i) + 0.04 * math.sin(k * TAU / seg * 9 + i * 2), None, True, True); hot = lambda i: i // seg >= 6
    crackk = lambda i: i % seg % 6 == 0 and 1 <= i // seg <= 4
    m.add(vs, fs, lambda i, p: (1.0, 0.62, 0.25) if hot(i) else (0.95, 0.45, 0.16) if crackk(i) else mix((0.42, 0.29, 0.25), (0.28, 0.20, 0.19), clamp(0.5 + n3(p, 1.6, 4))), lambda i, p: 1.0 if hot(i) else 0.7 if crackk(i) else 0.0, 0.0)
    for k in range(9): a = k * TAU / 9 + 0.2; q = rr.uniform(1.35, 1.75); rockpile(m, rr, (math.cos(a) * q, math.sin(a) * q, 0.05), (0.2, 0.2, 0.14), 14, 0.07, 0.0, (0.45, 0.32, 0.27))
    finish(m, "Vent", 70, ao=0.6, reach=0.6)

for v, k in enumerate(("spot", "band", "scale", "ray")): walkcap("WalkCap_" + "abcd"[v], 10 + v, k)
for v in range(3): walkstem("WalkStem_" + "abc"[v], 20 + v)
bounce(); vines(); puffcap(); lips(); jobs(); small()
export("ring")
