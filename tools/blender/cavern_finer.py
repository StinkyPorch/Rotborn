"""Finer looks for small things and the cliffs' mossy shelves (models/caverns/finer.glb), 2026-12-28.
Run:  blender -b -P tools/blender/cavern_finer.py
Each "Finer_X" takes the place of the model X once the map's collision is built from X (cavern_kit.gd finer()),
so nothing solid moves. Same size and place as X."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "finer"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))

def sph(a, el, r): return Vector((math.cos(a) * math.cos(el) * r, math.sin(a) * math.cos(el) * r, math.sin(el) * r))

for v in range(2):   # moss hugging the rock: a thick cushion that runs down it in soft, uneven tongues
    seg, rows = 50, 7; vs, cols = [], []
    rr = random.Random(77 + v); ph = [rr.random() * TAU for _ in range(4)]
    for i in range(rows + 3):
        t = min(i / rows, 1.0)
        for k in range(seg):
            a = TAU * k / seg
            hang = 0.30 + 0.17 * math.sin(a * 3 + ph[0]) + 0.11 * math.sin(a * 7 + ph[1]) + 0.12 * math.sin(a * 13 + ph[2]) + 0.10 * math.sin(a * 23 + ph[3])
            el = lerp(math.pi / 2 - 0.05, -clamp(hang, -0.05, 0.95), t ** 0.9)
            p = sph(a, el, 1.0); lump = n3(p, 3.2, v * 3) * 0.6 + n3(p, 7.5, v + 5) * 0.4
            thick = (0.10 + 0.13 * lump) * (1 - t ** 4 * 0.85)
            r = 1.055 + max(thick, 0.012)
            if i > rows: r = [1.045, 0.98][i - rows - 1]; el -= [0.035, 0.0][i - rows - 1]
            vs.append(sph(a, el, r))
            c = clamp(0.42 + 1.1 * lump + 0.25 * math.sin(el)); c = mix((0.24, 0.28, 0.11), (0.53, 0.60, 0.24), c)
            cols.append(mix(c, (0.57, 0.66, 0.27), 0.4 * sstep(0.75, 1.0, t)) if i <= rows else (0.26, 0.31, 0.13))
    fs = [((i + 1) * seg + k, (i + 1) * seg + (k + 1) % seg, i * seg + (k + 1) % seg, i * seg + k) for i in range(rows + 2) for k in range(seg)]
    fs.append(tuple(range(seg)))
    m = M(); m.add(vs, fs, lambda i, p: cols[i], 0.6); finish(m, "Finer_MossCap_" + "ab"[v], 80, ao=0, recalc=False, ground=False)

for v in range(3):   # the rock under it: a broken corbel growing out of the cliff, not a floating lens
    rr = random.Random(680 + v); vs, fs = ico(3); out = []
    planes = [(Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 0.8))).normalized(), rr.uniform(0.84, 0.97)) for _ in range(26)]
    for p in vs:
        q = p * 1.04
        for nrm, d in planes:
            e = q.dot(nrm) - d
            if e > 0: q = q - nrm * e
        q = q * (1 + 0.03 * n3(p, 4, v))
        if q.z < 0:   # steps back to the wall as it goes down
            u = clamp(-q.z); h = max(math.hypot(q.x, q.y), 1e-5); step = u * 3.2 + 0.35 * n3((q.x / h, q.y / h, 0), 1.6, v + 2)
            w = (math.floor(step) + sstep(0.55, 1.0, step % 1.0)) / 3.2
            want = max(0.0, 1 - 1.02 * max(w, 0.0) ** 0.62 - 0.1 * u ** 3) * (1 + 0.16 * n3(p, 2.4, v + 9)) * (h if u < 0.05 else 1.0) * min(1.0, h / 0.25)
            k = sstep(0.0, 0.2, u); s = lerp(h, min(want, 1.0), k) / h
            q = Vector((q.x * s, q.y * s, q.z * 2.9))
        out.append(q)
    m = M(); m.add(out, fs, lambda i, p: (lambda c: (c, c, c))(lerp(0.55, 1.0, sstep(-2.4, 0.2, p.z)))); finish(m, "Finer_Lump_" + "abc"[v], 40, ao=0, ground=False)

for v in range(2):   # glow caps: round, with a soft lip and fine gills
    m = M()
    shroom(m, (0, 0, 0), 1.0, 1.0, ["dome", "flat"][v], 26, 0.2, (0.05, 0.03), (0.92, 0.92, 0.92), 0, False, 400 + v, [0.32, 0.26][v], rings=6, glow=0.9)
    finish(m, "Finer_GlowCap_" + "ab"[v], 80, ao=0.7)
for v in range(3):   # puffballs: round, freckled, a puckered mouth on top
    m = M(); sq = 0.8 + v * 0.06; seg = 20
    pr = [(math.sin(t) * (1 + 0.04 * math.sin(t * 5)), -math.cos(t) * sq) for t in [0.35 + 2.5 * j / 11 for j in range(12)]] + [(0.17, sq * 1.05), (0.09, sq * 0.82)]
    vs, fs = revolve(pr, seg, lambda k, i: 1 + 0.035 * math.sin(k * TAU / seg * 5 + v) * math.sin(min(i, 11) / 11 * math.pi))
    def c(i, p):
        fr = sstep(0.16, 0.50, n3(p, 4.0, v)) * sstep(-0.5, 0.3, p.z)
        b = mix((0.55, 0.47, 0.44), (1, 0.97, 0.9), sstep(-0.7, 0.5, p.z))
        return (0.30, 0.25, 0.24) if i // seg >= 13 else mix(b, (0.70, 0.60, 0.56), 0.7 * fr)
    m.add(vs, fs, c, lambda i, p: 0.1 if i // seg >= 13 else (0.3 + 0.6 * sstep(-0.7, 0.5, p.z)) * (1 - 0.35 * sstep(0.16, 0.50, n3(p, 4.0, v))), 1.0)
    finish(m, "Finer_Puffball_" + "abc"[v], 80, ao=0.6)
# the sporewoods: the same trees, their crowns rounder and grown in lobes, with dark folds between and a frilled edge
src = open(_kit, encoding="utf-8").read(); src = src[src.index("def tree("):src.index("def trees()")]
def swap(a, b):
    global src
    assert src.count(a) == 1, a
    src = src.replace(a, b)
def lobes(j, q, o):   # 0 in a fold, 1 on top of a lobe
    d = sorted((q - c).length for c in LOBES[o % 4])[:2]
    return sstep(0.0, 0.26, d[1] - d[0])
LOBES = []
for o in range(4):
    lr = random.Random(50 + o); LOBES.append([Vector((math.cos(a) * q, math.sin(a) * q, 0.6 * (1 - q * q))) for a, q in ((k * 2.39996 + lr.uniform(-0.25, 0.25), math.sqrt((k + 0.4) / 13)) for k in range(13))])
swap("seg = 16; ph = rr.random() * 9", "seg = 26; ph = rr.random() * 9")
swap("prof = [(0.05, 0.62), (0.45, 0.55), (0.8, 0.33), (1.0, 0.02), (0.96, -0.1), (0.6, -0.02), (0.1, -0.12)]",
     "prof = [(0.04, 0.62), (0.22, 0.61), (0.42, 0.56), (0.6, 0.47), (0.77, 0.34), (0.91, 0.18), (1.0, 0.02), (0.96, -0.1), (0.78, -0.03), (0.4, -0.03), (0.1, -0.12)]")
swap("clamp(j / 3)", "clamp(j / 6)")
swap("vs = [Vector(q) * s * (1 + 0.1 * n3(q, 2.5, seed + i)) for q in vs]",
     "lb = [lobes(j, Vector(q), i) if j // seg < 7 else 0.5 for j, q in enumerate(vs)]; fold = [(-0.05 if k % 2 else 0.05) * s for k in range(seg)]\n            vs = [Vector(q) * s * (1 + 0.1 * n3(q, 2.5, seed + i) + (0.13 * (lb[j] - 0.6) if j // seg < 6 else 0)) + Vector((0, 0, fold[j % seg] * [0.5, 1, 1, 0.6][j // seg - 6] if 6 <= j // seg < 10 else 0)) for j, q in enumerate(vs)]")
swap("return [(1, 1, 1), (0.95, 0.95, 0.95), (0.8, 0.8, 0.8), (0.95, 0.95, 0.95), (0.5, 0.45, 0.45), (0.28, 0.25, 0.25), (0.2, 0.17, 0.17)][j // seg]",
     "return mix((0.42, 0.38, 0.40), [(1, 1, 1), (1, 1, 1), (0.97,) * 3, (0.92,) * 3, (0.86,) * 3, (0.84,) * 3, (0.97,) * 3][j // seg], lb[j]) if j // seg < 7 else mix((0.5, 0.45, 0.45), (0.2, 0.17, 0.17), clamp((j // seg - 7) / 3 + (0.35 if j % 2 else 0)))")
swap("[0.10, 0.12, 0.2, 0.6, 0.75, 0.3, 0.15][j // seg]", "[0.10, 0.10, 0.11, 0.13, 0.18, 0.3, 0.6, 0.75, 0.45, 0.3, 0.15][j // seg]")
swap("vs, fs = revolve([(1, -0.2), (0.9, 0.35), (0.5, 0.75), (0.08, 0.9)], 8)", "vs, fs = revolve([(1, -0.2), (1.02, 0.12), (0.88, 0.45), (0.6, 0.72), (0.3, 0.86), (0.05, 0.9)], 14)")
swap("finish(m, name, 45, reach=2.5, ao=0.9)", "finish(m, name, 70, reach=2.5, ao=0.9)")
exec(src)
for v in range(4): tree("Finer_Sporewood_" + "abcd"[v], 800 + v, 17.0, 10.5, True)

for v in range(3):   # shelf fungus: rounder brackets, their roots pale and tapered (they showed as black plugs underneath)
    m = M(); rr = random.Random(140 + v)
    for k in range(5):
        w = [1.05, 0.8, 0.66, 0.5, 0.42][k] * rr.uniform(0.92, 1.05)
        x = 0 if k == 0 else [-0.27, 0.3, -0.12, 0.22][k - 1] * rr.uniform(0.8, 1.2)
        shelf(m, (x, 0, [0.16, 0.34, 0.03, 0.5, -0.1][k]), w, w * 0.72, 0.125 * w ** 0.5, 120 + 10 * v + k, (0.88, 0.46, 0.2), 14 if k < 2 else 9)
    for p in m.v: p.y = -p.y
    m.f = [f[::-1] for f in m.f]; lo, hi = m.box()
    for p in m.v:
        p.x *= 1.37 / (hi[0] - lo[0]); p.z = (p.z - lo[2]) * 0.77 / (hi[2] - lo[2]); p.y = (p.y - hi[1]) / (hi[1] - lo[1]) + 0.33
    for k in range(3):
        x = (-0.25, 0.05, 0.3)[k]; z = (0.2, 0.45, 0.15)[k]
        vs, fs = tube([(x, 0.62, z - 0.03), (x, 0.35, z), (x * 0.95, 0.12, z + 0.04), (x * 0.9, -0.08, z + 0.09)], [0.13, 0.18, 0.12, 0.015], 8); m.add(vs, fs, (0.74, 0.50, 0.34), 0.25, 1.0)
    finish(m, "Finer_Mushroom_Laetiporus_" + "abc"[v], 60, ao=0.55, ground=False)

export("finer")
