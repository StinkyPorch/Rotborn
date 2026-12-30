"""Rounder trees, grass, ferns, leaves and small mushrooms (models/caverns/plants.glb), 2026-12-29.
Run:  blender -b -P tools/blender/cavern_plants.py
"Finer_X" takes the place of the model X once the map's collision is built from X (cavern_kit.gd finer()), so nothing
solid moves. Same size and place as X. The alpha of a vertex is 1 minus how much it sways (shaders/fungus.gdshader)."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "plants"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))

def swap(text, pairs):
    for a, b in pairs:
        assert a in text, a
        text = text.replace(a, b)
    return text

def curve(pts, rad, k):
    """A smooth curve through points (and their thickness), k steps for each piece"""
    P = [pts[0] * 2 - pts[1]] + list(pts) + [pts[-1] * 2 - pts[-2]]; out, r2 = [], []
    for i in range(len(pts) - 1):
        a, b, c, d = P[i:i + 4]
        for j in range(k):
            t = j / k
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)); r2.append(lerp(rad[i], rad[i + 1], t * t * (3 - 2 * t)))
    return out + [pts[-1].copy()], r2 + [rad[-1]]

# ---------------- Trees: the same limbs as before, round, with ridges of bark winding up from the root flares ----------------
WOODS = ((0.17, 0.105, 0.075), (0.43, 0.29, 0.19), (0.56, 0.43, 0.31))   # in a groove, on a ridge, worn high spots
def wood(m, pts, rad, depth, seg, seed, tw):
    k = [4, 3, 2, 2][depth]; sg = [30, 14, 8, 6][depth]
    pts, rad = curve(pts, rad, k)
    if depth: rad[0] *= 1.3; rad[1] *= 1.12    # a collar where it leaves the bigger limb
    rad[-1] *= 0.6; hi = []
    amp = [0.10, 0.07, 0.0, 0.0][depth]
    def mod(q, i):
        a = q * TAU / sg; u = i / k
        r = math.sin(a * 3 + u * 0.55 + tw) * 0.6 + math.sin(a * 7 - u * 0.35 + tw * 2) * 0.55 * sstep(-1.0, 0.6, math.sin(u * 1.3 + a * 2))
        fl = max(0.0, math.sin(a * 5 + tw)) ** 1.4 * math.exp(-u * 1.5) if depth == 0 else 0.0
        hi.append(clamp(0.5 + 0.55 * r + 0.3 * fl)); return 1 + amp * r + 0.62 * fl
    vs, fs = tube(pts, rad, sg, mod)
    m.add(vs, fs, lambda i, p: mix(mix(WOODS[0], WOODS[1], hi[i]), WOODS[2], 0.6 * sstep(0.7, 1.0, hi[i]) + 0.35 * clamp(n3(p, 0.8, seed))) if depth < 2 else mix(WOODS[1], WOODS[0], 0.35 + 0.4 * n3(p, 1.5, seed)))

LIMB_A = "vs, fs = tube(pts, rad, seg, (lambda k, i: 1 + 0.17"
def round_limbs(src):
    a = src.index(LIMB_A); b = src.index("        if depth < (3 if dead else 2):")
    src = src[:a] + "wood(m, pts, rad, depth, seg, seed, tw)\n" + src[b:]
    a = src.index("        vs, fs = tube([u * 0.35"); b = src.index("    if canopy:")
    root = """        w = Vector((-u.y, u.x, 0)) * 0.35 * math.sin(k * 2.3 + seed)   # (no dice: the crown is rolled after this)
        rp, rq = curve([u * 0.2 + Vector((0, 0, 1.25)), u * 0.62 + Vector((0, 0, 0.55)), u * 1.05 + w * 0.4 + Vector((0, 0, 0.14)), u * 1.6 + w + Vector((0, 0, -0.14))], [0.24, 0.30, 0.20, 0.05], 3)
        vs, fs = tube(rp, rq, 10, lambda k2, i: 1 + 0.10 * math.sin(k2 * TAU / 10 * 3 + i * 0.5))
        m.add(vs, fs, lambda i, q: mix(WOODS[0], WOODS[1], 0.45 + 0.5 * math.sin((i % 10) * TAU / 10 * 3 + (i // 10) * 0.5) + 0.2 * n3(q, 2, seed)))
"""
    return swap(src[:a] + root + src[b:], [("finish(m, name, 45, reach=2.5, ao=0.9)", "finish(m, name, 100, reach=2.5, ao=0.75)")] if "name, 45" in src else [("finish(m, name, 70, reach=2.5, ao=0.9)", "finish(m, name, 100, reach=2.5, ao=0.75)")])

_text = open(_kit, encoding="utf-8").read()
_tree = _text[_text.index("def tree("):_text.index("def trees()")]
exec(round_limbs(_tree))
for v in range(3): tree("Finer_Deadwood_" + "abc"[v], 830 + v, 12.5, 6.6, False, True)
# the sporewoods' lobed crowns come from cavern_finer.py: run that part, up to where it builds the trees
_f = open(os.path.join(os.path.dirname(_kit), "cavern_finer.py"), encoding="utf-8").read()
_f = _f[_f.index("src = open(_kit"):_f.index("exec(src)")]
_swap = swap; exec(_f); swap = _swap; exec(round_limbs(src))
for v in range(4): tree("Finer_Sporewood_" + "abcd"[v], 800 + v, 17.0, 10.5, True)

# ---------------- Leaves ----------------
SWAY = {}
def leaf(m, base, a, L, w, up, droop, lo, hi, n=5, cup=0.35, tint=0.0, glow=0.0, bulge=0.45, sway=0.0, twist=0.0, rib=0.25):
    """A curved, tapered leaf with a pale rib: lo at its foot, hi at its tip. bulge: where it is widest"""
    vs, cs, gs, sw = [], [], [], []; x, y, z = base; pit = up; p = math.log(0.5) / math.log(bulge)
    for i in range(n + 1):
        k = i / n; ww = w * max(math.sin(math.pi * clamp(0.06 + 0.94 * k) ** p) ** 0.8, 0.0) if i < n else 0.0; a2 = a + twist * k * k
        for s in ((-1, 0, 1) if i < n else (0,)):
            vs.append((x - math.sin(a2) * s * ww, y + math.cos(a2) * s * ww, z + abs(s) * ww * cup * 2 * math.cos(pit)))
            c = mix(lo, hi, sstep(0.0, 1.0, k)); cs.append(mix(c, (0.95, 1.0, 0.70), rib) if s == 0 else mix(c, (1.0, 1.0, 0.75), 0.10 * k)); gs.append(glow * k * k); sw.append(sway * k * k)
        x += math.cos(a2) * math.cos(pit) * L / n; y += math.sin(a2) * math.cos(pit) * L / n; z += math.sin(pit) * L / n; pit -= droop / n
    fs = [(i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3) for i in range(n - 1) for j in (0, 1)] + [((n - 1) * 3 + j, (n - 1) * 3 + j + 1, n * 3) for j in (0, 1)]
    for f2, dim in ((fs, 1.0), ([f[::-1] for f in fs], 0.72)):   # (seen from behind: its shady side)
        SWAY.setdefault(id(m), {}).update({len(m.v) + i: q for i, q in enumerate(sw)})
        m.add(vs, f2, lambda i, p: mix((0, 0, 0), cs[i], dim), lambda i, p: gs[i], tint)

_finish = finish
def finish(m, name, *a, **k):
    _finish(m, name, *a, **k); s = SWAY.pop(id(m), None)
    if s:
        ca = bpy.data.meshes[OBJS[-1].data.name].color_attributes["Col"]
        for i, q in s.items(): c = ca.data[i].color; ca.data[i].color = (c[0], c[1], c[2], 1.0 - q)
def fitted(m, name, size, *a, **k):
    """finish(), at the size of the model it replaces (x, z, height), growing out of 0"""
    lo, hi = m.box(); q = size[2] / hi[2]; r = 0.5 * (size[0] + size[1]) / max(hi[0] - lo[0], hi[1] - lo[1])
    for p in m.v: p.x *= r; p.y *= r; p.z *= q
    finish(m, name, *a, **k)

D1, L1 = (0.10, 0.32, 0.17), (0.68, 0.86, 0.36); D2, L2 = (0.08, 0.33, 0.27), (0.48, 0.84, 0.50); L3 = (0.84, 0.88, 0.40)
for v in range(3):
    ab = "_" + "abc"[v]; rr = random.Random(2200 + v)
    m = M()   # broad leaves round a glowing heart
    for k in range(9): leaf(m, (0, 0, 0), k * TAU / 9 + rr.uniform(-0.2, 0.2), rr.uniform(0.46, 0.60), rr.uniform(0.09, 0.12), rr.uniform(0.75, 1.15), rr.uniform(1.3, 1.9), mix(D1, D2, rr.random()), mix(L1, L3, rr.random()), 5, 0.3, 0.35, 0.0, 0.55, 0.35, rr.uniform(-0.3, 0.3))
    for k in range(5): leaf(m, (0, 0, 0.02), k * TAU / 5 + 0.5, 0.34, 0.045, 1.3, 0.6, L1, (0.85, 0.95, 0.5), 4, 0.5, 0.8, 0.5, 0.5, 0.3)
    fitted(m, "Finer_Plant_1" + ab, (0.94, 0.86, 0.357), 180, ao=0.45, recalc=False)
    m = M()   # rosette of fat pointed leaves, tips light up
    for r in range(3):
        for k in range(8 - r): leaf(m, (0, 0, 0.01), (k + r * 0.5) * TAU / (8 - r) + rr.uniform(-0.1, 0.1), 0.42 - r * 0.08, 0.066 - r * 0.008, 0.28 + r * 0.42, -0.45, mix(D2, D1, 0.4 * rr.random()), mix(L2, L1, 0.6 * rr.random()), 4, 0.55, 0.6, 0.55, 0.42, 0.1)
    fitted(m, "Finer_Plant_7" + ab, (0.71, 0.72, 0.258), 180, ao=0.5, recalc=False)
    m = M()   # little bell flowers on bending stems over a tuft of leaves
    for k in range(5):
        a = k * TAU / 5 + rr.uniform(-0.4, 0.4); h = rr.uniform(0.42, 0.72); q = [Vector((math.cos(a) * h * 0.4 * t * t, math.sin(a) * h * 0.4 * t * t, h * (t - 0.1 * t ** 4))) for t in (0, 0.25, 0.5, 0.75, 1)]
        vs, fs = tube(q, [0.018, 0.015, 0.013, 0.012, 0.011], 6); m.add(vs, fs, lambda i, p, h=h: mix(D2, L2, p.z / h))
        sg = 10; tilt = Matrix.Translation(q[-1]) @ Matrix.Rotation(a, 4, 'Z') @ Matrix.Rotation(0.55, 4, 'Y')   # five round petals, a lit throat
        vs, fs = revolve([(0.012, -0.02), (0.045, 0.02), (0.052, 0.07), (0.075, 0.115), (0.118, 0.13), (0.075, 0.108), (0.03, 0.06)], sg, lambda k2, i: 1 + (0.24 if k2 % 2 == 0 else -0.20) * (i == 4))
        m.add(vs, fs, lambda i, p: [(0.42, 0.50, 0.28), (0.60, 0.56, 0.50), (0.80, 0.74, 0.72), (0.92, 0.88, 0.86), (1, 0.97, 0.92), (0.95, 0.85, 0.7), (1.0, 0.85, 0.5)][i // sg], lambda i, p: [0.05, 0.1, 0.15, 0.2, 0.3, 0.6, 0.9][i // sg], 1.0, tilt)
    for k in range(7): leaf(m, (0, 0, 0), k * TAU / 7 + rr.uniform(-0.2, 0.2), rr.uniform(0.26, 0.34), 0.035, 0.9, 1.2, D1, L1, 4, 0.4, 0.2, 0.0, 0.45, 0.2)
    fitted(m, "Finer_Plant_2" + ab, (0.54, 0.52, (0.8466, 0.7327, 0.8431)[v]), 100, ao=0.35, recalc=False)
    for nm, nf, up, size in (("Fern_1", 8, 0.95, (1.17, 1.24, 0.230)), ("Fern_2", 7, 1.25, (1.10, 1.19, 0.357))):   # arching fronds, their leaflets shrinking to a curled tip
        m = M()
        for k in range(nf):
            a = k * TAU / nf + rr.uniform(-0.22, 0.22); L = rr.uniform(0.62, 0.85); n = 9; pit = up; p = Vector((0, 0, 0)); lo, hi = mix(D1, D2, rr.random()), mix(L1, L3, rr.random()); pts = [p]
            for i in range(n):
                p = p + Vector((math.cos(a) * math.cos(pit), math.sin(a) * math.cos(pit), math.sin(pit))) * L / n; pts.append(p); pit -= 1.95 / n
            side = Vector((-math.sin(a), math.cos(a), 0))
            for i in range(1, n + 1):
                t = i / n; w = L * 0.27 * math.sin(math.pi * (0.16 + 0.80 * t)) ** 0.8; d = (pts[i] - pts[i - 1]).normalized(); c0, c1 = mix(lo, hi, t * 0.6), mix(lo, hi, 0.35 + 0.65 * t)
                for s in (-1, 1):
                    o = side * s; b = pts[i - 1].lerp(pts[i], 0.3); wd = L / n * 0.62; e = o * 0.92 + d * 0.55 - Vector((0, 0, 0.30))
                    pv = [b - d * wd * 0.45, b + d * wd * 0.55, b + e * w * 0.55 - d * wd * 0.42, b + e * w * 0.50 + d * wd * 0.50, b + e * w]
                    ff = [(0, 1, 3, 2), (2, 3, 4)]; ff = ff if s < 0 else [f[::-1] for f in ff]
                    for f2, dim in ((ff, 1.0), ([f[::-1] for f in ff], 0.7)):
                        SWAY.setdefault(id(m), {}).update({len(m.v) + j: 0.45 * t * t for j in range(5)})
                        m.add(pv, f2, lambda j, q, c0=c0, c1=c1, dim=dim: mix((0, 0, 0), mix(c0, c1, (0, 0, 0.6, 0.6, 1)[j]), dim), 0.0, 0.3)
        fitted(m, "Finer_" + nm + ab, size, 180, ao=0.25, recalc=False)

    # grass: curved blades, dark at the foot, light at the tip. "_a" near, "Far" the same clump in a few wide blades
    for far in (False, True):
        rr = random.Random(2300 + v); m = M(); nb = 6 if far else 15; n = 1 if far else 4
        for k in range(nb):
            a = k * 2.39996 + rr.uniform(-0.3, 0.3); q = math.sqrt((k + 0.5) / nb); L = rr.uniform(0.34, 0.54) * (1.05 - 0.35 * q); w = rr.uniform(0.013, 0.019) * (1.7 if far else 1); pit = 1.5 - 0.45 * q; dr = rr.uniform(0.5, 1.5) * q + 0.15
            x, y, z = math.cos(a) * 0.075 * q, math.sin(a) * 0.075 * q, -0.02; vs = []; warm = rr.random(); a += rr.uniform(-0.5, 0.5)
            if far: pit -= dr * 0.4
            for i in range(n + 1):
                t = i / n; ww = w * (1 - t ** 1.6) * (0.75 + 0.6 * t)
                vs += [(x + math.sin(a) * ww, y - math.cos(a) * ww, z), (x - math.sin(a) * ww, y + math.cos(a) * ww, z)] if i < n else [(x, y, z)]
                x += math.cos(a) * math.cos(pit) * L / n; y += math.sin(a) * math.cos(pit) * L / n; z += math.sin(pit) * L / n; pit -= dr / n
            fs = [(i * 2, i * 2 + 1, i * 2 + 3, i * 2 + 2) for i in range(n - 1)] + [(n * 2 - 2, n * 2 - 1, n * 2)]
            m.add(vs, fs, lambda i, p, warm=warm: mix(mix((0.20, 0.27, 0.26), (0.74, 0.80, 0.52), sstep(0, 0.6, (i // 2) / n)), mix((1.0, 1.0, 0.62), (0.86, 1.0, 0.80), warm), sstep(0.45, 1, (i // 2) / n)))
        finish(m, ("GrassFar" if far else "GrassBlades") + ab, 180, ao=0, recalc=False)

    for n, r in ((1, 0.5), (2, 0.4), (3, 0.6)):   # river-worn pebbles with a cap of moss, in place of the chipped slabs
        m = M(); q = random.Random(1300 + v * 3 + n); size = {(1, 0): (1.30, 1.13, .538), (1, 1): (1.33, 1.0, .685), (1, 2): (1.21, .94, .609), (2, 0): (1.01, .77, .529), (2, 1): (.95, .90, .443), (2, 2): (1.10, .78, .488), (3, 0): (1.39, 1.36, .675), (3, 1): (1.58, 1.19, .633), (3, 2): (1.62, 1.13, .565)}[(n, v)]
        for k in range(3 + n % 2):
            s = r * (1.0 if k == 0 else q.uniform(0.3, 0.55)); a = q.random() * TAU; d = 0 if k == 0 else r * 1.1
            vs, fs = blob(3 if k == 0 else 2, (s * 1.15, s * 0.95, s * 0.72), 0.22, 1.3, n * 7 + v * 3 + k); c = q.choice([(0.52, 0.45, 0.38), (0.42, 0.42, 0.44), (0.56, 0.47, 0.36)])
            m.add([Vector((p.x + math.cos(a) * d, p.y + math.sin(a) * d, max(p.z, -s * 0.4) + s * 0.42)) for p in vs], fs, lambda i, p, c=c, s=s: mix(mix(c, (1, 0.95, 0.85), 0.25 * clamp(n3(p, 2.5, 1) + 0.3)), (0.28, 0.42, 0.13), sstep(0.62, 0.92, p.z / s * 0.75 + n3(p, 3, 3) * 0.4)))
        finish(m, "Finer_Pebble_Round_%d%s" % (n, ab), 180, ao=0.7, fit=(size, 0))

    rr = random.Random(2400 + v); m = M()   # coral finger: forked, round tips
    def arm(p, d, L, r, dep):
        q = [Vector(p)]; dd = Vector(d).normalized()
        for i in range(3): dd = (dd + Vector((rr.uniform(-0.2, 0.2), rr.uniform(-0.2, 0.2), 0.12))).normalized(); q.append(q[-1] + dd * L / 3)
        rd = [r, r * 0.85, r * 0.8, r * 0.75]; pts, rad = curve(q, rd, 2); e = pts[-1]; pts += [e + dd * r * 0.45, e + dd * r * 0.72]; rad += [r * 0.52, r * 0.12]
        vs, fs = tube(pts, rad, 9); m.add(vs, fs, lambda i, p: mix((0.45, 0.36, 0.32), (1.0, 0.92, 0.85), clamp(p.z)), lambda i, p: sstep(0.35, 0.95, p.z), 1.0)
        if dep:
            for s in range(2): a = rr.random() * TAU; arm(q[2 + s % 2] - dd * r * 0.4, dd + Vector((math.cos(a), math.sin(a), 0)) * 0.6, L * 0.55, r * 0.66, dep - 1)
    arm((0, 0, -0.03), (0, 0, 1), 0.72, 0.085, 1); finish(m, "Finer_Coral" + ab, 180, ao=0.5, fit=((0.5, 0.5, 1.0), 0.0))
    m = M(); sg = 12   # tiny cap on a thin stem
    vs, fs = revolve([(0.12, 0), (0.075, 0.2), (0.06, 0.5), (0.07, 0.8)], 6); m.add(vs, fs, (0.86, 0.82, 0.7), 0.05, 0.1)
    vs, fs = revolve([(0.08, 0.72), (0.40, 0.655), (0.45, 0.70), (0.42, 0.80), (0.30, 0.92), (0.14, 0.985), (0.03, 1.0)], sg); m.add(vs, fs, lambda i, p: mix((0.95, 0.9, 0.8), (1, 1, 1), sstep(0.7, 1, p.z)) if i >= sg else (0.6, 0.5, 0.4), 0.8, 1.0)
    finish(m, "Finer_TinyCap" + ab, 180, ao=0.4)

# small mushrooms: the same clumps, rounder caps and stems
_s = _text[_text.index("def shrooms():"):_text.index("        m = M()   # shelf fungus")]
_s = swap(_s, [("def shrooms", "def small"), ("10 if k else 12", "14 if k else 20"), ("11 if k else 14", "16 if k else 24"), ('"funnel", 11', '"funnel", 18'), ("rings=3", "rings=5"), ('"Mushroom_', '"Finer_Mushroom_'), ('[v], 50,', '[v], 75,')])
# (their dished caps: the gills came up through the dish and turned it black)
_g = _text[_text.index("def shroom("):_text.index("def shelf(")]
exec(swap(_g, [("    prof += [(r * 0.8, gl", "    if style == 'funnel': prof += [(r * 0.8, cap_h * 0.72), (r * 0.5, cap_h * 0.50), (inner, cap_h * 0.12)]\n    else: prof += [(r * 0.8, gl"),
    ("(cap_h * 0.2 if n <=", "(cap_h * (0.06 if style == 'funnel' else 0.2) if n <=")]))
exec(_s); small()

m = M()   # a cushion of moss for the floor (radius 1, multimesh): soft lumps
sg = 28; vs, fs = revolve([(1.0, 0.0), (0.98, 0.20), (0.86, 0.48), (0.66, 0.74), (0.40, 0.92), (0.14, 1.0)], sg, None, None, False, True)
vs = [Vector((p[0] * k, p[1] * k, p[2] * (0.75 + 0.25 * k))) for p in vs for k in [1 + 0.24 * n3((p[0], p[1], p[2] * 0.4), 2.1, 4) + 0.10 * n3((p[0], p[1], p[2] * 0.4), 5.0, 1)]]
m.add(vs, fs, lambda i, p: (lambda c: (c, c, c))(clamp(lerp(0.38, 0.95, p.z) + 0.35 * n3(p, 3.5, 2)))); finish(m, "MossPad", 180, ao=0, recalc=False)

for v in range(3):   # a worn flagstone for the tower's path: radius 1, 1 thick, its middle at 0
    m = M(); sg = 28; rr = random.Random(2500 + v); ph = rr.random() * 9
    pr = [(0.90, -0.5), (0.98, -0.1), (1.0, 0.16), (0.975, 0.34), (0.92, 0.46), (0.84, 0.5), (0.5, 0.47), (0.15, 0.45)]
    vs, fs = revolve(pr, sg, lambda k, i: 1 + 0.045 * math.sin(k * TAU / sg * 3 + ph) + 0.03 * math.sin(k * TAU / sg * 5 + ph * 2), None, True, True)
    m.add(vs, fs, lambda i, p: mix((lambda c: (c, c, c))(clamp([0.45, 0.6, 0.85, 1, 1, 0.92, 0.86, 0.86][i // sg] + 0.12 * n3(p, 3, v))), (0.42, 0.62, 0.22), 0.75 * sstep(0.05, 0.4, n3((p[0], p[1], 0), 1.7, 5 + v) + 0.25 * (i // sg < 4))))
    finish(m, "Flag_" + "abc"[v], 180, ao=0, ground=False)

m = M(); rr = random.Random(200)   # ember vent: a soft cone of baked mud, crusted plates round a hot throat, cracks that wander down it
sg = 96; pr = [Vector(p) for p in ((1.9, -0.03, 0), (1.74, 0.045, 0), (1.5, 0.15, 0), (1.2, 0.31, 0), (0.95, 0.49, 0), (0.74, 0.67, 0), (0.62, 0.745, 0), (0.52, 0.735, 0), (0.44, 0.60, 0), (0.36, 0.43, 0), (0.05, 0.36, 0))]
pr, _ = curve(pr, [0] * 11, 2); rows = len(pr); cold = 14
def crack(i):   # 0 .. 1: how deep in a crack
    row, k = divmod(i, sg); u = row / cold
    if u > 1.15: return 0.0
    best = 0.0
    for c in range(6):
        a = (c + 0.5) * TAU / 6 + 0.22 * math.sin(u * 5 + c * 2.1) + 0.10 * math.sin(u * 13 + c); d = abs(math.atan2(math.sin(k * TAU / sg - a), math.cos(k * TAU / sg - a)))
        best = max(best, (1 - sstep(0.02, 0.05 + 0.09 * u, d)) * sstep(0.02 + 0.10 * (c % 3), 0.30 + 0.10 * (c % 3), u))
    return best
vs, fs = revolve([(p.x, p.y) for p in pr], sg, lambda k, i: 1 + 0.05 * math.sin(k * TAU / sg * 4 + i * 0.35) * (1 - i / rows) + 0.03 * math.sin(k * TAU / sg * 9 + i * 0.7), None, True, True)
cr = [crack(i) for i in range(len(vs))]; out = []
for i, p in enumerate(vs):
    p = Vector(p); up = Vector((p.x * 0.3, p.y * 0.3, 1)).normalized(); row = i // sg
    out.append(p + up * ((0.05 * n3(p, 2.6, 3) + 0.025 * n3(p, 6, 8)) * (1 if 1 < row < 13 else 0) - 0.05 * cr[i]))
MUD, MUD_D, MUD_L = (0.46, 0.31, 0.29), (0.24, 0.16, 0.18), (0.70, 0.48, 0.38)
def vent_col(i, p):
    if i // sg >= 15: return mix((1.0, 0.50, 0.16), (1.0, 0.80, 0.40), sstep(15, 20, i // sg))
    c = mix(MUD_D, MUD, clamp(0.55 + 1.1 * n3(p, 2.6, 3) + 0.4 * sstep(0.1, 0.6, p.z))); c = mix(c, MUD_L, 0.7 * sstep(0.62, 0.76, p.z))
    return mix(c, (1.0, 0.55, 0.18), sstep(0.25, 0.8, cr[i]))
m.add(out, fs, vent_col, lambda i, p: 1.0 if i // sg >= 15 else max(0.13, 0.8 * sstep(0.3, 0.9, cr[i])), 0.0)
for k in range(9):
    a = k * TAU / 9 + 0.2; q = rr.uniform(1.4, 1.72); t = rr.uniform(0.13, 0.21); vs, fs = blob(2, (t * 1.15, t, t * 0.75), 0.2, 1.4, k)
    m.add([p + Vector((math.cos(a) * q, math.sin(a) * q, 0.10)) for p in vs], fs, lambda i, p: mix(MUD_D, MUD_L, clamp(0.35 + 2 * (p.z - 0.05) + 0.4 * n3(p, 3, 2))), 0.13)
finish(m, "Finer_Vent", 180, ao=0.55, reach=0.6)

export("plants")
