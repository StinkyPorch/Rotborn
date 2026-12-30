"""Rounder, richer models for the things that still looked low-poly (models/caverns/sculpt.glb), 2026-12-29.
Run:  blender -b -P tools/blender/cavern_sculpt.py
"Finer_X" takes the place of X once the map's collision is built from X (cavern_kit.gd finer()): same size and place.
Rocks and dead trees start from X itself: melted together (voxels), rounded, grooved, then thinned out again.
"Updraft" is the vent of map_rides.gd."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "sculpt"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
ONLY = os.environ.get("ONLY", "").split(",") if os.environ.get("ONLY") else None

# ---------------- Tools ----------------
def load_old(*files):
    """name -> (vertices, faces, uvs per vertex) of the models as they are"""
    out = {}
    for f in files:
        had = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=os.path.join(OUT, f + ".glb"))
        for o in [o for o in bpy.data.objects if o not in had]:
            if o.type == 'MESH':
                bm = bmesh.new(); bm.from_mesh(o.data); bm.transform(o.matrix_world)
                uv = bm.loops.layers.uv.active; g = {}
                if uv:
                    for fa in bm.faces:
                        for l in fa.loops: g[l.vert] = (l[uv].uv[0], 1.0 - l[uv].uv[1])
                t = bm.verts.layers.float_vector.new("mask")
                for v in bm.verts: q = g.get(v, (0, 0)); v[t] = (q[0], q[1], 0)
                bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4); bm.verts.index_update()
                out[o.name.split(".")[0]] = ([v.co.copy() for v in bm.verts], [tuple(v.index for v in fa.verts) for fa in bm.faces], [tuple(v[t])[:2] for v in bm.verts])
                bm.free()
            bpy.data.objects.remove(o)
    return out

def box_of(vs): return [min(p[k] for p in vs) for k in range(3)], [max(p[k] for p in vs) for k in range(3)]
def into(vs, old):   # stretched into the old model's box
    a, b = box_of(vs); c, d = box_of(old)
    return [Vector([c[k] + (p[k] - a[k]) * (d[k] - c[k]) / max(b[k] - a[k], 1e-6) for k in range(3)]) for p in vs]

def mesh_of(vs, fs):
    me = bpy.data.meshes.new("t"); me.from_pydata([tuple(v) for v in vs], [], fs); me.update()
    ob = bpy.data.objects.new("t", me); bpy.context.collection.objects.link(ob); return ob
def baked(ob):
    dg = bpy.context.evaluated_depsgraph_get(); me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg)); old = ob.data
    ob.modifiers.clear(); ob.data = me; bpy.data.meshes.remove(old)
def melt(vs, fs, voxel, soft=5, shape=None, tris=3000):
    """One skin round everything, its edges rounded, pushed about by shape(p, n) -> metres, thinned to `tris`"""
    ob = mesh_of(vs, fs); m = ob.modifiers.new("r", 'REMESH'); m.mode = 'VOXEL'; m.voxel_size = voxel; baked(ob)
    bm = bmesh.new(); bm.from_mesh(ob.data)
    for _ in range(soft): bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    if shape:
        bm.normal_update(); mv = [v.normal * shape(v.co, v.normal) for v in bm.verts]
        for v, d in zip(bm.verts, mv): v.co += d
        bmesh.ops.smooth_vert(bm, verts=bm.verts, factor=0.5, use_axis_x=True, use_axis_y=True, use_axis_z=True)
    bm.to_mesh(ob.data); bm.free()
    n = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if n > tris: m = ob.modifiers.new("d", 'DECIMATE'); m.ratio = tris / n; baked(ob)
    bm = bmesh.new(); bm.from_mesh(ob.data); seen = set(); bad = []   # (no doubled faces, all of them looking out)
    for f in bm.faces:
        k = frozenset(v.index for v in f.verts); (bad.append(f) if k in seen else seen.add(k))
    bmesh.ops.delete(bm, geom=bad, context='FACES_ONLY'); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    vol = bm.calc_volume(signed=True)
    if vol < 0: bmesh.ops.reverse_faces(bm, faces=bm.faces)
    print('   melt: %d doubled, volume %.2f' % (len(bad), vol)); bm.to_mesh(ob.data); bm.free()
    out = [v.co.copy() for v in ob.data.vertices], [tuple(p.vertices) for p in ob.data.polygons]
    bpy.data.objects.remove(ob); return out

def lumps(vs, fs):   # the separate stones a model was put together from, each closed again
    bm = bmesh.new(); bv = [bm.verts.new(p) for p in vs]; V, F, seen = [], [], set()
    for f in fs:
        try: bm.faces.new([bv[k] for k in f])
        except ValueError: pass
    for v in bv:
        if v in seen or not v.link_edges: continue
        seen.add(v); todo, isl = [v], []
        while todo:
            q = todo.pop(); isl.append(q.co.copy())
            for e in q.link_edges:
                w = e.other_vert(q)
                if w not in seen: seen.add(w); todo.append(w)
        if len(isl) > 3: a, b = hull(isl); F += [tuple(len(V) + k for k in f) for f in b]; V += a
    bm.free(); return V, F

def spline(pts, sub):   # a soft curve through the points (tuples of any length)
    out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(sub):
            t = k / sub; out.append(tuple(0.5 * (2 * q + (r - p) * t + (2 * p - 5 * q + 4 * r - s) * t * t + (3 * q - p - 3 * r + s) * t ** 3) for p, q, r, s in zip(a, b, c, d)))
    return out + [tuple(pts[-1])]
def cells(p):   # distance to the seam between lumps: 0 in the seam
    d = noise.voronoi(Vector(p))[0]; return d[1] - d[0]
def grid(nu, nv, fn, wrap=False):
    vs = [fn(i, j) for i in range(nu) for j in range(nv)]; w = nv if wrap else nv - 1
    return vs, [(i * nv + j, i * nv + (j + 1) % nv, (i + 1) * nv + (j + 1) % nv, (i + 1) * nv + j) for i in range(nu - 1) for j in range(w)]
def ramp(stops, t):
    for (a, c), (b, d) in zip(stops, stops[1:]):
        if t <= b: return mix(c, d, sstep(a, b, t))
    return stops[-1][1]
def facing(vs, fs, out):   # turned so that they look along out(middle of the face)
    t = 0.0
    for f in fs:
        p = [Vector(vs[k]) for k in f[:3]]; t += (p[1] - p[0]).cross(p[2] - p[0]).dot(out((p[0] + p[1] + p[2]) / 3))
    return fs if t >= 0 else [f[::-1] for f in fs]
MOSS_A, MOSS_B = (0.20, 0.27, 0.09), (0.53, 0.62, 0.23)
want = lambda n: ONLY is None or n in ONLY

# ---------------- The updraft vent ----------------
def updraft():
    """A ring of mossy boulders grown round a fleshy mouth: folded lips, a lit throat with turning ribs, tube sponges beside it"""
    m = M(); rr = random.Random(11)
    vs, fs = revolve([(2.42, -0.12), (2.25, 0.08), (1.9, 0.26), (1.5, 0.30), (1.2, 0.1), (1.2, -0.12)], 40); V, F = list(map(Vector, vs)), list(fs)
    for k in range(13):   # boulders
        a = k * TAU / 13 + rr.uniform(-0.12, 0.12); s = rr.uniform(0.30, 0.50) * (1.15 if k % 3 == 0 else 0.9)
        q, f = chisel(rr, s * 1.15, s, s * 0.85, 18, 0.55, 0.12); x = Matrix.Translation((math.cos(a) * 1.98, math.sin(a) * 1.98, s * 0.35)) @ Matrix.Rotation(a + rr.uniform(-0.3, 0.3), 4, 'Z') @ Matrix.Rotation(rr.uniform(-0.3, 0.3), 4, 'X')
        F += [tuple(len(V) + i for i in g) for g in f]; V += [x @ p for p in q]
    vs, fs = melt(V, F, 0.05, 4, lambda p, n: 0.03 * n3(p, 2.2, 3) - 0.045 * (1 - sstep(0.0, 0.10, cells((p.x * 1.5, p.y * 1.5, p.z * 1.9)))), 5200)
    def moss(p): return sstep(0.10, 0.30, n3(p, 1.25, 8) + 0.55 * clamp(p.z * 1.6) - 0.10)
    def stone(i, p): return mix(mix((0.33, 0.29, 0.35), (0.62, 0.53, 0.60), clamp(0.5 + 0.9 * n3(p, 1.7, 2) + 0.5 * p.z)), mix(MOSS_A, MOSS_B, clamp(0.5 + n3(p, 5, 1))), moss(p))
    m.add(vs, fs, stone, lambda i, p: 0.6 * (moss(p) > 0.5), 0.0)
    # the mouth: nine plump lips folding outwards, ribs running down inside
    L = 9; seg = L * 12
    pr = spline([(1.72, 0.12), (1.62, 0.40), (1.70, 0.62), (1.58, 0.75), (1.34, 0.70), (1.16, 0.48), (1.02, 0.22), (0.80, 0.10)], 4); N = len(pr) - 1
    def lip(k): return abs(math.sin(k * TAU / seg * L / 2)) ** 0.55   # 0 in the fold between two lips
    def mouth(i, k):
        r, z = pr[i]; t = i / N; a = k * TAU / seg; b = lip(k); w = math.sin(math.pi * clamp(t / 0.72)) ; sw = a + 0.9 * sstep(0.55, 1.0, t)
        rib = math.sin(a * 27) * 0.02 * sstep(0.5, 0.7, t)
        r = r * (1 + 0.035 * math.sin(a * 2 + 1)) + (b - 0.55) * 0.20 * w * (1 if t < 0.5 else -0.5) + rib; z = z + (b - 0.6) * 0.26 * w + 0.03 * math.sin(a * 3) * w
        return Vector((math.cos(sw) * r, math.sin(sw) * r, z))
    vs, fs = grid(N + 1, seg, mouth, True)
    FL = [(0.0, (0.34, 0.17, 0.33)), (0.22, (0.56, 0.26, 0.46)), (0.42, (0.93, 0.52, 0.62)), (0.56, (1.0, 0.80, 0.80)), (0.70, (0.86, 0.95, 0.98)), (1.0, (0.95, 1.0, 1.0))]
    def mc(i, p):
        t = (i // seg) / N; k = i % seg; c = ramp(FL, t); c = mix(c, mix(c, (0.25, 0.08, 0.25), 0.7), (1 - lip(k)) * (1 - sstep(0.6, 0.8, t)))
        return mix(c, (0.25, 0.55, 0.70), 0.55 * sstep(0.55, 0.75, t) * (0.5 - 0.5 * math.sin(k * TAU / seg * 27)))
    m.add(vs, fs, mc, lambda i, p: 0.10 + 0.20 * sstep(0.35, 0.5, (i // seg) / N) + 0.6 * sstep(0.6, 0.85, (i // seg) / N), lambda i, p: 0.85 * sstep(0.58, 0.74, (i // seg) / N))
    vs, fs = grid(5, 36, lambda i, k: Vector((math.cos(k * TAU / 36) * [0.02, 0.25, 0.5, 0.72, 0.86][i], math.sin(k * TAU / 36) * [0.02, 0.25, 0.5, 0.72, 0.86][i], 0.09)), True); fs = [f[::-1] for f in fs]   # the light at the bottom, with spiral arms
    m.add(vs, fs, lambda i, p: mix((0.55, 0.8, 0.9), (1, 1, 1), 0.5 + 0.5 * math.sin(math.atan2(p.y, p.x) * 3 + math.hypot(p.x, p.y) * 7)), 0.95, 1.0)
    # tube sponges, in families
    for a0, fam in ((0.5, ((0, 1.38, 0.24), (0.27, 0.92, 0.19), (-0.24, 0.62, 0.15))), (2.35, ((0, 1.05, 0.21), (0.23, 0.66, 0.17))), (3.75, ((0, 1.22, 0.22), (-0.26, 0.84, 0.19), (0.22, 0.50, 0.14))), (5.25, ((0, 0.86, 0.20), (0.22, 0.54, 0.15)))):
        for j, (da, h, r) in enumerate(fam):
            a = a0 + da; d = Vector((math.cos(a), math.sin(a), 0)); b = d * (2.0 + 0.12 * (j % 2)); lean = 0.30 * h; s2 = 22; ph = rr.random() * 6
            q = spline([(r * 1.35, 0.0), (r * 0.92, h * 0.28), (r * 0.94, h * 0.66), (r * 1.22, h * 0.93), (r * 1.30, h * 1.0), (r * 1.08, h * 1.03), (r * 0.78, h * 0.92), (r * 0.62, h * 0.72)], 3); n2 = len(q) - 1
            def tb(i, k): 
                R, z = q[i]; t = i / n2; w = k * TAU / s2; R *= 1 + 0.07 * math.sin(z * 26 + 0.5 * math.sin(w * 2 + ph)) * (1 - sstep(0.5, 0.7, t)) + 0.05 * math.sin(w * 3 + ph)
                e = lean * (z / h) ** 2; return Vector((math.cos(w) * R + d.x * e, math.sin(w) * R + d.y * e, z + 0.03 * r * math.sin(w * 2 + ph))) + b + Vector((0, 0, 0.12))
            vs, fs = grid(n2 + 1, s2, tb, True); fs.append(tuple(n2 * s2 + k for k in range(s2)))
            T = [(0.0, (0.34, 0.20, 0.44)), (0.35, (0.60, 0.38, 0.72)), (0.62, (0.92, 0.62, 0.82)), (0.76, (1.0, 0.90, 0.92)), (0.9, (0.6, 0.85, 0.95)), (1.0, (0.7, 0.95, 1.0))]
            m.add(vs, fs, lambda i, p: mix(ramp(T, (i // s2) / n2), (0.3, 0.15, 0.4), 0.35 * clamp(-math.sin(q[i // s2][1] * 26)) * (1 - sstep(0.4, 0.6, (i // s2) / n2))), lambda i, p: 0.08 + 0.75 * sstep(0.7, 0.95, (i // s2) / n2), lambda i, p: sstep(0.72, 0.9, (i // s2) / n2))
    finish(m, "Updraft", 180, ao=0.55, reach=0.6, recalc=False)

# ---------------- Logs ----------------
def log2(name, seed, hollow):
    """A fallen log, made at its real proportions and squeezed to length 1, radius 1 as the game stretches it:
    round, long plates of bark with grooves between, growth rings on the cut, plump moss in clumps on top"""
    LEN = 8.1 if hollow else 9.4; rr = random.Random(seed); m = M(); o = seed * 1.37
    seg, rows = (84, 72) if hollow else (64, 60)
    knots = [(rr.uniform(-0.32, 0.32), rr.uniform(0, TAU)) for _ in range(3)]
    def plate(a, x):   # 0 in a groove, 1 on a plate; long plates, a little wavy
        w = a + 0.10 * math.sin(x * LEN * 0.9 + o) + 0.07 * n3((x * LEN, math.cos(a), math.sin(a)), 0.7, o)
        return cells((math.cos(w) * 2.3 + o, math.sin(w) * 2.3, x * LEN * 0.42 + o))
    def bark(a, x):
        r = 0.90 + 0.10 * sstep(0.0, 0.26, plate(a, x)) + 0.045 * n3((math.cos(a) * 1.2, math.sin(a) * 1.2, x * LEN * 0.35), 1, o)
        for kx, ka in knots:
            d = ((x - kx) * LEN) ** 2 * 1.4 + (math.atan2(math.sin(a - ka), math.cos(a - ka)) * 1.5) ** 2; r += 0.10 * math.exp(-d * 1.6)
        e = (0.5 - abs(x)) * LEN; return r * (1 + 0.05 * math.exp(-e * 2.5)) - 0.10 * math.exp(-e * 14)   # flared, then rounded over at the cut
    def end(a, s):   # how far this side of the end reaches
        if hollow: return s * (0.5 + (0.13 * math.sin(a * 2 + s + o) + 0.11 * math.sin(a * 5 + o * 2) + 0.04 * math.sin(a * 9 + s * 2)) / LEN)
        return s * (0.5 + 0.03 * math.sin(a * 3 + o + s) / LEN)
    def u_of(i): return -math.cos(math.pi * i / rows) * 0.18 + (i / rows * 2 - 1) * 0.82   # rows closer together at the ends
    def side(i, k):
        a = TAU * k / seg; u = u_of(i); x = u * abs(end(a, 1 if u > 0 else -1)); r = bark(a, u * 0.5)
        return Vector((x, math.cos(a) * r, math.sin(a) * r))
    vs, fs = grid(rows + 1, seg, side, True); fs = facing(vs, fs, lambda p: Vector((0, p.y, p.z)))
    LIGHT, MID, DEEP = (0.56, 0.41, 0.28), (0.40, 0.27, 0.17), (0.15, 0.095, 0.06)
    def bc(i, p):
        a, x = TAU * (i % seg) / seg, u_of(i // seg) * 0.5; q = plate(a, x)
        return mix(DEEP, mix(MID, LIGHT, clamp(sstep(0.12, 0.45, q) * 0.7 + 0.8 * n3((x * LEN, p.y, p.z), 0.8, o + 3))), sstep(0.0, 0.17, q))
    m.add(vs, fs, bc)
    for s in (-1, 1):
        rim = [vs[(rows if s > 0 else 0) * seg + k] for k in range(seg)]
        if hollow:   # a thick wall, then the dark inside, closed off a good way in
            R = [(0.93, 0.02, LIGHT), (0.86, 0.0, HEART), (0.80, -0.06, HEART_D), (0.77, -0.30, (0.30, 0.19, 0.12)), (0.75, -0.8, (0.15, 0.095, 0.065)), (0.68, -1.25, (0.06, 0.04, 0.03)), (0.42, -1.5, (0.03, 0.02, 0.016)), (0.01, -1.56, (0.02, 0.014, 0.01))]
        else:   # year rings: soft ripples, light and dark
            R = [(0.965, 0.035, MID), (0.90, 0.045, DEEP)] + [(0.87 * (1 - q / 18) + 0.012, 0.045 + 0.02 * math.sin(q * math.pi / 1.5) + 0.05 * (q / 18), mix(HEART, HEART_D, 0.75 if q % 3 == 1 else 0.12 * (q % 3))) for q in range(18)] + [(0.004, 0.10, HEART_D)]
        def cut(j, k):
            f, dx, _ = R[j]; p = rim[k]; a = TAU * k / seg; f2 = f * (1 + (0.025 * math.sin(a * 3 + o) + 0.02 * math.sin(a * 5 + j * 0.15)) * sstep(1.0, 0.8, f) * (f > 0.02))
            c = 0.0 if hollow else 0.05 * math.exp(-(math.atan2(math.sin(a - o), math.cos(a - o)) * 9 * f) ** 2) * sstep(0.95, 0.6, f)   # one drying crack
            ex = lerp(s * 0.5, p.x, sstep(0.5, 0.9, f) if not hollow else 1.0)
            return Vector((ex + s * (dx - c) / LEN, p.y * f2 / (1 if j == 0 else 0.96), p.z * f2 / (1 if j == 0 else 0.96)))
        v2, f2 = grid(len(R), seg, cut, True); v2 = list(rim) + v2; f2 = [((j) * seg + k, j * seg + (k + 1) % seg, (j + 1) * seg + (k + 1) % seg, (j + 1) * seg + k) for j in range(len(R)) for k in range(seg)]
        f2 = facing(v2, f2[:seg * 2], lambda p: Vector((s, 0, 0))) + facing(v2, f2[seg * 2:], (lambda p: Vector((0, -p.y, -p.z))) if hollow else (lambda p: Vector((s, 0, 0))))
        m.add(v2, f2, lambda i, p: MID if i < seg else mix(R[i // seg - 1][2], (0.30, 0.19, 0.11), 0.35 * clamp(n3((p.y, p.z, o), 5)) if not hollow else 0.0))
    for kx, ka in knots[:2]:   # snapped branches, rounded, with their own rings
        d = Vector((0.12, math.cos(ka), math.sin(ka))).normalized(); q = spline([tuple(Vector((kx * LEN, 0, 0)) + d * t) + (r,) for t, r in ((0.75, 0.46), (0.98, 0.32), (1.2, 0.25), (1.42, 0.25))], 3); n = len(q)
        v2, f2 = tube([p[:3] for p in q] + [Vector(q[-1][:3]) + d * e for e in (0.03, 0.02, 0.035)], [p[3] for p in q] + [0.20, 0.13, 0.02], 14, lambda k, i: 1 + 0.05 * math.sin(k * TAU / 14 * 4 + i * 0.4))
        for p in v2: p.x /= LEN
        m.add(v2, f2, lambda i, p: mix(MID, DEEP, 0.5 - 0.5 * math.sin((i % 14) * TAU / 14 * 4 + (i // 14) * 0.4)) if i // 14 < n else HEART if i // 14 != n + 1 else HEART_D)
    # moss: a plump quilt of clumps, its edge running down the sides in tongues
    nu, nv = (76, 40) if hollow else (60, 30)
    def cover(a, x):   # a = 0 at the top
        half = 0.74 + 0.30 * n3((x * LEN, o, 0), 0.42, 3) + 0.20 * n3((x * LEN, o, 5), 1.15, 1) + 0.09 * math.sin(x * LEN * 3.1 + o)
        ends = (0.445 + 0.03 * math.sin(a * 4 + o) - abs(x)) * LEN * 0.9
        return min(half - abs(a + 0.25 * n3((x * LEN, 9, o), 0.5)), ends)
    def quilt(a, x): return sstep(0.0, 0.42, cells((x * LEN * 1.25 + o, a * 1.6, o)))
    def ms(i, j):
        x = -0.49 + 0.98 * i / (nu - 1); a = (j / (nv - 1) - 0.5) * 2 * 1.42; c = clamp(cover(a, x) / 0.30); b = math.pi / 2 - a
        r = bark(b, x); r = lerp(r - 0.10, max(r, 0.99) + 0.06 + 0.11 * quilt(a, x) + 0.03 * n3((x * LEN, a * 2, 1), 3), math.sqrt(c * (2 - c)))
        return Vector((x, math.cos(b) * r, math.sin(b) * r))
    v2, f2 = grid(nu, nv, ms); keep = [cover((j / (nv - 1) - 0.5) * 2.84, -0.49 + 0.98 * i / (nu - 1)) > -0.10 for i in range(nu) for j in range(nv)]
    f2 = [f for f in f2 if any(keep[k] for k in f)]; use = sorted({k for f in f2 for k in f}); at = {k: n for n, k in enumerate(use)}
    def mc(i, p):
        k = use[i]; x = -0.49 + 0.98 * (k // nv) / (nu - 1); a = ((k % nv) / (nv - 1) - 0.5) * 2.84
        return mix(MOSS_A, MOSS_B, clamp(0.15 + 0.65 * quilt(a, x) * sstep(0.0, 0.25, cover(a, x)) + 0.5 * n3((x * LEN, a, 2), 1.3)))
    f2 = facing(v2, f2, lambda p: Vector((0, p.y, p.z)))
    m.add([v2[k] for k in use], [tuple(at[k] for k in f) for f in f2], mc, 0.6)
    finish(m, "Finer_" + name, 180, ao=0.0, recalc=False)
if want("logs"):
    for v in range(3): log2("Log_" + "abc"[v], 900 + v, False)
    log2("LogHollow", 910, True)

# ---------------- Rocks ----------------
def rock(name, vs, fs, seed, tris, crack=1.0, up=0.0):
    """X itself, melted into one stone: rounded shoulders, soft dents, a few deep cracks"""
    a, b = box_of(vs); s = min(b[0] - a[0], b[1] - a[1]); f = 2.1 / s; mid = [(p + q) / 2 for p, q in zip(a, b)]
    def seam(p): return cells(((p.x - mid[0]) * f * 0.8 + seed, (p.y - mid[1]) * f * 0.8, (p.z - mid[2]) * f * (0.8 - up) + 0.25 * n3(p, f, seed)))
    def shape(p, n): return s * (0.016 * n3(p, f * 1.3, seed) + 0.005 * n3(p, f * 4, seed) - 0.022 * crack * (1 - sstep(0.0, 0.11, seam(p))))
    V, F = lumps(vs, fs)
    if name.startswith('Rock'):   # a heart that fills the undercuts between its slabs
        c = Vector(mid); q, g = hull([c + (Vector(p) - c) * 0.80 for p in vs]); F += [tuple(len(V) + k for k in f) for f in g]; V += q
    v2, f2 = melt(V, F, s / 62, 6 if name.startswith('Rock') else 4, shape, tris)
    if name.startswith('Rock'):   # (a domed top, not a cut one)
        for p in v2: p.z -= (b[2] - a[2]) * 0.13 * sstep(0.45, 1.0, (p.z - a[2]) / (b[2] - a[2])) * min(1.0, ((p.x - mid[0]) ** 2 + (p.y - mid[1]) ** 2) * 5 / s ** 2)
    v2 = into(v2, vs)
    m = M(); m.add(v2, f2, lambda i, p: (lambda c: (c, c, c))(lerp(0.60, 1.0, sstep(0.0, 0.13, seam(p))) if crack else 1.0)); finish(m, "Finer_" + name, 180, ao=0.5, reach=s * 0.22, recalc=False)
if want("rocks"):
    OLD = load_old("rocks")
    for n in sorted(OLD):
        vs, fs, _ = OLD[n]
        if n.startswith("Rock_"): rock(n, vs, fs, sum(map(ord, n)), 4200 if "Big" in n else 2800, 0.55)
        if n.startswith("Spire_"): rock(n, vs, fs, sum(map(ord, n)), 5200, 0.8, 0.25)

# ---------------- Bracket fungi ----------------
def bracket(m, pos, w, d, th, seed, seg):
    """One bracket: a thick fan with soft lobes, bands of colour, a rolled pale lip and gills underneath"""
    rr = random.Random(seed); ph = rr.random() * 9; droop = rr.uniform(-0.08, 0.10); nl = 3 + seed % 2
    P = [(0.10, 0.62, 0), (0.38, 0.92, 0), (0.62, 0.86, 0), (0.80, 0.86, 0), (0.93, 0.72, 0), (1.0, 0.25, 0), (0.985, -0.12, 0), (0.92, -0.34, 1), (0.62, -0.30, 1), (0.12, -0.55, 1)]
    def pt(i, k):
        f, z, un = P[i]; a = lerp(-0.42, math.pi + 0.42, k / seg); lob = abs(math.sin(a * nl + ph)); s = 1 + (0.17 * lob ** 0.6 - 0.12) * f * f
        zz = z * th + d * droop * f * f + th * 0.45 * (lob ** 0.6 - 0.6) * f * f + (th * 0.17 * (1 if k % 2 else -1) if i == 8 else 0)
        tp = clamp(min(k, seg - k) / seg * 7) ** 0.5; zz = lerp(0.12 * th, zz, tp); s *= lerp(0.55, 1.0, clamp(min(k, seg - k) / seg * 6) ** 0.5)   # (thin and round at both corners, so it closes)
        return Vector((pos[0] - math.cos(a) * w * 0.5 * f * s, pos[1] + math.sin(a) * d * f * s - d * 0.06, pos[2] + zz))
    n = seg + 1; vs, fs = grid(len(P), n, pt)
    C = [(0.42, 0.17, 0.09), (0.66, 0.29, 0.13), (0.88, 0.45, 0.19), (0.76, 0.34, 0.14), (0.97, 0.66, 0.38), (1.0, 0.86, 0.64), (0.98, 0.78, 0.55)]
    m.add(vs, facing(vs, fs[:seg * 4], lambda p: Vector((0, 0, 1))) + [f for f in facing(vs, fs[:seg * 4] + fs[seg * 4:], lambda p: Vector((0, 0, 1 if p.z > pos[2] + th * 0.5 else -1)))[seg * 4:]], lambda i, p: C[i // n] if i // n < 7 else mix((0.93, 0.76, 0.58), (0.45, 0.26, 0.18), 0.75 * ((i % n) % 2 == 0) + 0.25 * (i // n == 9)),
        lambda i, p: [0.06, 0.08, 0.14, 0.10, 0.24, 0.36, 0.40, 0.55, 0.40, 0.15][i // n] * (1 if i // n < 7 or i % n % 2 else 0.5), 1.0)
if want("shelf"):
    for v in range(3):
        m = M(); rr = random.Random(140 + v)   # (placed as in cavern_finer.py)
        for k in range(5):
            w = [1.05, 0.8, 0.66, 0.5, 0.42][k] * rr.uniform(0.92, 1.05); x = 0 if k == 0 else [-0.27, 0.3, -0.12, 0.22][k - 1] * rr.uniform(0.8, 1.2)
            bracket(m, (x, 0, [0.16, 0.34, 0.03, 0.5, -0.1][k]), w, w * 0.72, 0.105 * w ** 0.5, 120 + 10 * v + k, [26, 22, 18, 14, 14][k])
        for p in m.v: p.y = -p.y
        m.f = [f[::-1] for f in m.f]; lo, hi = m.box()
        for p in m.v: p.x *= 1.37 / (hi[0] - lo[0]); p.z = (p.z - lo[2]) * 0.77 / (hi[2] - lo[2]); p.y = (p.y - hi[1]) / (hi[1] - lo[1]) + 0.33
        for k in range(3):
            x = (-0.25, 0.05, 0.3)[k]; z = (0.2, 0.45, 0.15)[k]
            vs, fs = tube([(x, 0.40, z - 0.03), (x, 0.31, z), (x * 0.95, 0.12, z + 0.04), (x * 0.9, -0.08, z + 0.09)], [0.13, 0.18, 0.12, 0.015], 10); m.add(vs, fs, (0.74, 0.50, 0.34), 0.25, 1.0)
        finish(m, "Finer_Mushroom_Laetiporus_" + "abc"[v], 180, ao=0.5, recalc=False, ground=False)
if want("vent"): updraft()
export("sculpt")
