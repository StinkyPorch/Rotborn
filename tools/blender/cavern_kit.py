"""Builds the Fungal Caverns models (models/caverns/*.glb).
Run:  blender -b -P tools/blender/cavern_kit.py -- [shrooms rocks ruins props trees ground landmarks]
Each .glb holds many named meshes; cavern_kit.gd picks them by name ("Rock_a", "Rock_b"...).
No textures: colour is in the vertices (sRGB numbers, with baked occlusion), and the UVs carry
two masks for shaders/fungus.gdshader: U = how much it glows, V = how much it takes the tint."""
import bpy, bmesh, sys, os, math, random
from mathutils import Vector, Matrix, Quaternion, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "models", "caverns")
TAU = math.tau
R = random.Random(1)

def lerp(a, b, t): return a + (b - a) * t
def mix(a, b, t): return tuple(lerp(x, y, t) for x, y in zip(a, b))
def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def sstep(a, b, x):
    t = clamp((x - a) / (b - a)); return t * t * (3 - 2 * t)
def n3(p, f=1.0, o=0.0): return noise.noise(Vector((p[0] * f + o, p[1] * f + o * 1.7, p[2] * f - o)))

class M:
    """A mesh being put together: vertices with colour, glow and tint, and faces"""
    def __init__(s): s.v, s.f, s.c, s.g, s.t = [], [], [], [], []
    def add(s, vs, fs, col, glow=0.0, tint=0.0, xf=None):
        """col/glow/tint: a value, or a function (index, position) -> value"""
        b = len(s.v)
        for i, p in enumerate(vs):
            p = Vector(p)
            s.c.append(col(i, p) if callable(col) else col)
            s.g.append(glow(i, p) if callable(glow) else glow)
            s.t.append(tint(i, p) if callable(tint) else tint)
            s.v.append(xf @ p if xf else p)
        s.f += [tuple(b + k for k in f) for f in fs]
    def join(s, o, xf):
        s.add(o.v, o.f, lambda i, p: o.c[i], lambda i, p: o.g[i], lambda i, p: o.t[i], xf)
    def box(s):
        lo = [min(p[k] for p in s.v) for k in range(3)]; hi = [max(p[k] for p in s.v) for k in range(3)]
        return lo, hi

def revolve(prof, seg, mod=None, bend=None, close0=True, close1=True):
    """Profile [(radius, z)] turned round z. mod(k, i) scales the radius, bend(z) shifts x/y"""
    vs, fs = [], []
    for i, (r, z) in enumerate(prof):
        ox, oy = bend(z) if bend else (0, 0)
        for k in range(seg):
            a = TAU * k / seg
            rr = r * (mod(k, i) if mod else 1.0)
            vs.append((math.cos(a) * rr + ox, math.sin(a) * rr + oy, z))
    for i in range(len(prof) - 1):
        for k in range(seg):
            k1 = (k + 1) % seg
            fs.append((i * seg + k, i * seg + k1, (i + 1) * seg + k1, (i + 1) * seg + k))
    if close0: fs.append(tuple(range(seg))[::-1])
    if close1: fs.append(tuple((len(prof) - 1) * seg + k for k in range(seg)))
    return vs, fs

def tube(pts, rad, seg, mod=None):
    """A tube along points; rad per point; mod(k, i) scales it"""
    pts = [Vector(p) for p in pts]
    vs, fs = [], []
    n = len(pts)
    t0 = (pts[1] - pts[0]).normalized()
    u = t0.orthogonal().normalized()
    for i in range(n):
        t = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        q = t0.rotation_difference(t); u = q @ u; t0 = t
        w = t.cross(u).normalized()
        for k in range(seg):
            a = TAU * k / seg
            rr = rad[i] * (mod(k, i) if mod else 1.0)
            vs.append(pts[i] + (u * math.cos(a) + w * math.sin(a)) * rr)
    for i in range(n - 1):
        for k in range(seg):
            k1 = (k + 1) % seg
            fs.append((i * seg + k, i * seg + k1, (i + 1) * seg + k1, (i + 1) * seg + k))
    fs.append(tuple(range(seg))[::-1]); fs.append(tuple((n - 1) * seg + k for k in range(seg)))
    return vs, fs

def ico(sub):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    vs = [v.co.copy() for v in bm.verts]; fs = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free(); return vs, fs

def blob(sub, scale, amp, freq, seed):
    vs, fs = ico(sub)
    out = []
    for p in vs:
        d = 1.0 + amp * n3(p, freq, seed)
        out.append(Vector((p.x * scale[0], p.y * scale[1], p.z * scale[2])) * d)
    return out, fs

def hull(points, bevel=0.0, segs=1):
    """A chiselled stone: the convex hull of some points with bevelled edges"""
    bm = bmesh.new()
    for p in points: bm.verts.new(p)
    r = bmesh.ops.convex_hull(bm, input=bm.verts)
    bad = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=bad, context='VERTS')
    bmesh.ops.dissolve_limit(bm, angle_limit=0.12, verts=bm.verts, edges=bm.edges)
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segs, affect='EDGES', profile=0.6, clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.verts.index_update()
    vs = [v.co.copy() for v in bm.verts]; fs = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free(); return vs, fs

OBJS = []
def finish(m, name, angle=40.0, ao=1.0, reach=None, fit=None, tri=True, recalc=True, ground=True):
    """Turns an M into an object: normals out, occlusion baked into the colours, sharp edges by angle.
    fit: ((sx, sy, sz), z0): stretch the whole thing into that box, centred on x/y, foot at z0"""
    if fit:
        lo, hi = m.box(); (sx, sy, sz), z0 = fit
        k = [sx / max(hi[0] - lo[0], 1e-6), sy / max(hi[1] - lo[1], 1e-6), sz / max(hi[2] - lo[2], 1e-6)]
        for p in m.v:
            p.x = (p.x - (lo[0] + hi[0]) / 2) * k[0]; p.y = (p.y - (lo[1] + hi[1]) / 2) * k[1]; p.z = (p.z - lo[2]) * k[2] + z0
    me = bpy.data.meshes.new(name)
    me.from_pydata(m.v, [], m.f)
    bm = bmesh.new(); bm.from_mesh(me)
    if recalc: bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if tri: bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(me)
    bm.normal_update()
    lo, hi = m.box()
    size = max(hi[k] - lo[k] for k in range(3))
    reach = reach or size * 0.3
    occ = [1.0] * len(m.v)
    if ao > 0:
        tree = BVHTree.FromBMesh(bm)
        rr = random.Random(5)
        dirs = []
        for i in range(26):
            z = 1 - (i + 0.5) / 26 * 2; a = i * 2.39996
            q = math.sqrt(1 - z * z); dirs.append(Vector((q * math.cos(a), q * math.sin(a), z)))
        for v in bm.verts:
            hit = tot = 0.0
            for d in dirs:
                w = d.dot(v.normal)
                if w <= 0.05: continue
                tot += w
                o = v.co + v.normal * size * 0.004
                h = tree.ray_cast(o, d, reach)
                if h[0] is not None: hit += w * (1 - 0.6 * h[3] / reach)
                elif ground and d.z < -0.05 and (o.z - lo[2]) / -d.z < reach: hit += w * 0.6
            occ[v.index] = 1.0 - ao * 0.8 * (hit / max(tot, 1e-6))
    bm.free()
    ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
    for i in range(len(m.v)):
        o = occ[i]; c = m.c[i]
        ca.data[i].color = (clamp(c[0] * o), clamp(c[1] * o), clamp(c[2] * o), 1.0)
    me.color_attributes.active_color = ca
    uv = me.uv_layers.new(name="UVMap")
    for l in me.loops: uv.data[l.index].uv = (m.g[l.vertex_index], 1.0 - m.t[l.vertex_index])
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(angle))
    ob = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(ob)
    OBJS.append(ob)
    print("  %-22s %5d tris  %.2f x %.2f x %.2f" % (name, len(me.polygons), hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2]))

def export(fname):
    global OBJS
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.object.select_all(action='DESELECT')
    for i, o in enumerate(OBJS): o.select_set(True)
    p = os.path.join(OUT, fname + ".glb")
    bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_yup=True, export_materials='NONE',
        export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False, export_normals=True)
    print("%s: %d meshes, %.0f KB" % (fname, len(OBJS), os.path.getsize(p) / 1024))
    for o in OBJS: bpy.data.objects.remove(o)
    OBJS = []

# ---------------- Mushrooms ----------------
STEM = (0.86, 0.80, 0.68); STEM_LO = (0.52, 0.45, 0.36); GILL = (0.80, 0.66, 0.50)
def shroom(m, base, h, r, style="dome", seg=14, stem_r=None, lean=(0, 0), col=(0.8, 0.4, 0.2), warts=0, skirt=False, seed=0, cap_h=None, rings=5, tint=1.0, glow=0.25):
    """One mushroom: flared, leaning stem, a cap with a rolled lip, pleated gills underneath, warts"""
    rr = random.Random(seed)
    stem_r = stem_r or r * 0.2
    cap_h = cap_h or {"dome": 0.85, "flat": 0.42, "bell": 1.35, "funnel": 0.5}[style] * r
    zc = h - cap_h           # the lip's height
    def bend(z):
        f = clamp(z / h) ; return (lean[0] * f * f + base[0], lean[1] * f * f + base[1])
    sseg = max(6, seg * 2 // 3)
    ph = rr.random() * 9
    prof = [(1.75, -0.02), (1.25, 0.07), (0.95, 0.2), (0.82, 0.45), (0.86, 0.75), (1.1, 1.0)] if seg > 8 else [(1.6, -0.02), (0.95, 0.2), (0.9, 1.0)]
    vs, fs = revolve([(stem_r * a, base[2] + (zc + cap_h * 0.2) * b) for a, b in prof], sseg, lambda k, i: 1 + 0.1 * math.sin(k * TAU / sseg * 3 + ph) + (0.05 if k % 2 and seg > 16 else 0), lambda z: bend(z - base[2]))
    m.add(vs, fs, lambda i, p: mix(mix(STEM_LO, STEM, sstep(0.0, 0.45, (p.z - base[2]) / h)), STEM_LO, 0.55 if seg > 16 and i % sseg % 2 == 0 else 0.0), lambda i, p: 0.12 * sstep(0.5, 1.0, (p.z - base[2]) / zc if zc else 0))
    cx, cy = bend(h * 0.9)
    q = Quaternion(Vector((0, 0, 1)).cross(Vector((lean[0], lean[1], h))).normalized() if abs(lean[0]) + abs(lean[1]) > 1e-4 else Vector((1, 0, 0)), min(0.5, math.hypot(*lean) / h * 1.3))
    xf = Matrix.Translation((cx, cy, base[2] + zc)) @ q.to_matrix().to_4x4()
    # cap, from the tip down round the lip
    prof = []
    for i in range(rings + 1):
        t = i / rings
        if style == "dome":   z, x = math.cos(t * math.pi / 2) ** 0.85, math.sin(t * math.pi / 2)
        elif style == "flat": z, x = 1 - t ** 2.6 * 0.95, t ** 0.8
        elif style == "bell": z, x = (1 - t) ** 0.8 + 0.12 * math.sin(t * math.pi), t ** 0.72 * (1 + 0.1 * t * t)
        else:                 z, x = 0.75 + 0.25 * t - 0.5 * (1 - t) ** 1.5 - 0.15 * t ** 6, t   # a dished funnel
        prof.append((max(x, 0.02) * r, z * cap_h))
    lip = prof[-1][1]
    prof += [(r * 1.0, lip - cap_h * 0.09), (r * 0.93, lip - cap_h * 0.12)]
    wob = [1 + 0.05 * math.sin(k * TAU / seg * 2 + ph) + 0.035 * math.sin(k * TAU / seg * 5 + ph * 2) for k in range(seg)]
    n = len(prof)
    # the underside is part of the same solid: pleated gills running in to the stem (2026-12-23)
    gl = lip - cap_h * 0.1; inner = max(stem_r * 1.02, r * 0.16)
    prof += [(r * 0.8, gl + cap_h * 0.07), (r * 0.5, gl + cap_h * 0.17), (inner, gl + cap_h * 0.1)]
    vs, fs = revolve(prof, seg, lambda k, i: lerp(1.0, wob[k], min(i / (n - 1), 1.0)), None, False, True)
    vs = [(v[0], v[1], v[2] + (cap_h * 0.2 if n <= i // seg < n + 2 and i % seg % 2 else 0)) for i, v in enumerate(vs)]
    dark, light = mix(col, (0, 0, 0), 0.35), mix(col, (1, 1, 1), 0.22)
    def cc(i, p):
        if i // seg >= n: return mix(dark, (0, 0, 0), 0.35) if i % seg % 2 else mix(GILL, (1, 1, 1), 0.3)
        t = (i // seg) / (n - 1)
        c = mix(light, col, sstep(0.0, 0.5, t)); c = mix(c, dark, sstep(0.5, 0.86, t))
        c = mix(c, light, sstep(0.86, 1.0, t))       # a pale lip
        return mix(c, dark, 0.35 * clamp(n3(p, 3.2 / r, seed) * 2))
    m.add(vs, fs, cc, lambda i, p: (0.2 if i % seg % 2 else 1.0) if i // seg >= n else glow * (0.35 + 0.65 * sstep(0.55, 0.95, (i // seg) / (n - 1))), tint, xf)
    if skirt:
        zz = zc * 0.72; b = bend(zz)
        vs, fs = revolve([(stem_r * 0.8, zz + stem_r * 0.7), (stem_r * 1.7, zz + stem_r * 0.1), (stem_r * 2.1, zz - stem_r * 0.5), (stem_r * 1.4, zz - stem_r * 0.2), (stem_r * 0.8, zz + stem_r * 0.1)], sseg,
            lambda k, i: 1 + (0.12 if k % 2 else -0.08) * (i in (2, 3)), lambda z: b, False, False)
        m.add(vs, fs, STEM, 0.1, 0.0, Matrix.Translation((0, 0, base[2])))
    for w in range(warts):
        a = w * 2.4 + rr.random(); t = lerp(0.12, 0.82, ((w + 0.5) / warts) ** 0.6)
        k = t * (n - 3); i = int(k); f = k - i
        px = lerp(prof[i][0], prof[i + 1][0], f); pz = lerp(prof[i][1], prof[i + 1][1], f)
        s = r * rr.uniform(0.055, 0.11) * (1.15 - t * 0.5)
        vs, fs = revolve([(s, -s * 0.4), (s * 0.8, s * 0.35), (s * 0.35, s * 0.6)], 6)
        nrm = Vector((prof[i][1] - prof[i + 1][1], 0, prof[i + 1][0] - prof[i][0])).normalized()
        qx = Matrix.Rotation(a, 4, 'Z') @ Matrix.Translation((px, 0, pz)) @ Vector((0, 0, 1)).rotation_difference(nrm).to_matrix().to_4x4()
        m.add(vs, fs, (0.95, 0.9, 0.78), 0.55, 0.25, xf @ qx)

def shelf(m, pos, w, d, th, seed=0, col=(0.85, 0.45, 0.18), seg=9, tint=1.0, glow=0.3):
    """A bracket fungus: a fan growing out along +y from pos, scalloped rim, growth rings, pored underside"""
    rr = random.Random(seed); ph = rr.random() * 9
    rows = [(0.12, 0.55), (0.5, 0.75), (0.82, 0.55), (1.0, 0.12)]
    vs, fs = [], []
    dark = mix(col, (0, 0, 0), 0.45); light = mix(col, (1, 0.95, 0.8), 0.55)
    cols, gl = [], []
    def rim(k):
        a = math.pi * k / seg
        return 1 + 0.07 * math.sin(a * 5 + ph) + 0.05 * math.sin(a * 9 + ph * 3), a
    droop = rr.uniform(-0.1, 0.12)
    for side in (1, -1):
        for j, (f, z) in enumerate(rows):
            for k in range(seg + 1):
                s, a = rim(k)
                x = -math.cos(a) * w * 0.5 * f * s; y = math.sin(a) * d * f * s - d * 0.1
                zz = (z if side > 0 else -z * 0.75) * th + d * droop * f * f + th * 0.35 * (j % 2) * (side > 0)
                vs.append((pos[0] + x, pos[1] + y, pos[2] + zz))
                if side > 0: cols.append(mix(mix(dark, col, f), light, sstep(0.8, 1.0, f))); gl.append(glow * (0.3 + 0.7 * sstep(0.7, 1.0, f)))
                else: cols.append(mix(GILL, dark, 0.5 * (k % 2))); gl.append(0.75 * f)
    n = (seg + 1)
    for j in range(3):
        for k in range(seg):
            a, b, c, e = j * n + k, j * n + k + 1, (j + 1) * n + k + 1, (j + 1) * n + k
            fs.append((a, b, c, e)); o = 4 * n; fs.append((a + o, e + o, c + o, b + o))
    for k in range(seg):   # rim, back
        fs.append((3 * n + k, 3 * n + k + 1, 7 * n + k + 1, 7 * n + k)); fs.append((k, 4 * n + k, 4 * n + k + 1, k + 1))
    for e in (0, seg):
        for j in range(3): fs.append((j * n + e, (j + 1) * n + e, (4 + j + 1) * n + e, (4 + j) * n + e))
    m.add(vs, fs, lambda i, p: cols[i], lambda i, p: gl[i], tint)

ORANGE = (0.86, 0.42, 0.16); BUFF = (0.78, 0.58, 0.40); RUST = (0.72, 0.30, 0.16); MAUVE = (0.66, 0.50, 0.56)
def shrooms():
    for v in range(3):   # small clumps for the floor
        rr = random.Random(100 + v)
        m = M()
        n = 3 + v % 2
        for k in range(n):
            a = k * TAU / n + rr.random(); d = 0 if k == 0 else rr.uniform(0.17, 0.25)
            h = 0.46 if k == 0 else rr.uniform(0.2, 0.36)
            shroom(m, (math.cos(a) * d, math.sin(a) * d, 0), h, h * rr.uniform(0.36, 0.44), "dome", 10 if k else 12, None, (math.cos(a) * d * 0.4, math.sin(a) * d * 0.4), BUFF, 0, False, 10 * v + k, rings=3)
        finish(m, "Mushroom_Common_" + "abc"[v], 50, fit=((0.62, 0.68, 0.46), 0))
        m = M()
        for k in range(n):
            a = k * TAU / n + rr.random(); d = 0.1 if k == 0 else rr.uniform(0.42, 0.55)
            h = 0.92 if k == 0 else rr.uniform(0.38, 0.66)
            shroom(m, (math.cos(a) * d, math.sin(a) * d, 0), h, h * rr.uniform(0.5, 0.62), "flat" if v != 1 else "dome", 11 if k else 14, h * 0.085, (math.cos(a) * d * 0.4, math.sin(a) * d * 0.4), ORANGE, 5 if k < 2 else 0, k == 0, 40 + 10 * v + k, h * 0.3, rings=3)
        finish(m, "Mushroom_RedCap_" + "abc"[v], 50, fit=((1.66, 1.68, 0.92), 0))
        m = M()   # oyster: a sheaf of funnels leaning out from one foot
        for k in range(5):
            a = k * 2.4 + v; ln = 0.0 if k == 0 else rr.uniform(0.5, 0.85); h = [1.7, 1.45, 1.2, 0.95, 0.7][k]
            shroom(m, (math.cos(a) * 0.12, math.sin(a) * 0.12, 0), h, rr.uniform(0.42, 0.6), "funnel", 11, 0.1, (math.cos(a) * ln, math.sin(a) * ln * 0.6), MAUVE, 0, False, 80 + 10 * v + k, 0.3, rings=3)
        finish(m, "Mushroom_Oyster_" + "abc"[v], 50, fit=((2.2, 1.5, 1.78), 0))
        m = M()   # shelf fungus: staggered brackets growing out of the wall (+z in the game = -y here)
        for k in range(5):
            w = [1.05, 0.8, 0.66, 0.5, 0.42][k] * rr.uniform(0.92, 1.05)
            x = 0 if k == 0 else [-0.27, 0.3, -0.12, 0.22][k - 1] * rr.uniform(0.8, 1.2)
            shelf(m, (x, 0, [0.16, 0.34, 0.03, 0.5, -0.1][k]), w, w * 0.72, 0.125 * w ** 0.5, 120 + 10 * v + k, (0.88, 0.46, 0.2), 10 if k == 0 else 8)
        for p in m.v: p.y = -p.y
        m.f = [f[::-1] for f in m.f]
        lo, hi = m.box()
        for p in m.v:
            p.x *= 1.37 / (hi[0] - lo[0]); p.z = (p.z - lo[2]) * 0.77 / (hi[2] - lo[2])
            p.y = (p.y - hi[1]) * 1.0 / (hi[1] - lo[1]) + 0.33   # back edge 0.33 into the wall
        for k in range(3):   # the roots they grow from, reaching back into the rock
            x = (-0.25, 0.05, 0.3)[k]; z = (0.2, 0.45, 0.15)[k]
            vs, fs = tube([(x, 0.62, z - 0.03), (x, 0.35, z), (x * 0.9, -0.05, z + 0.08)], [0.13, 0.19, 0.1], 7); m.add(vs, fs, (0.42, 0.27, 0.16), 0.0, 0.4)
        finish(m, "Mushroom_Laetiporus_" + "abc"[v], 45, ground=False)
    # giants, drawn at the proportions they are used at: s(hort) 1.2 : 1, m(id) 2.2 : 1, t(all) 4 : 1
    for si, (sname, style, col) in enumerate([("Common", "dome", (0.74, 0.50, 0.40)), ("RedCap", "flat", (0.84, 0.36, 0.18)), ("Oyster", "funnel", (0.64, 0.46, 0.58))]):
        for ai, (asp, asn) in enumerate([(1.2, "s"), (2.2, "m"), (4.0, "t")]):
            rr = random.Random(300 + si * 10 + ai)
            H = 1.0 * asp * 5; Rm = 2.2
            m = M()
            shroom(m, (0, 0, 0), H, Rm, "bell" if style == "dome" and asp > 2 else style, 44, 0.36 + 0.07 * asp, (rr.uniform(-0.6, 0.6), rr.uniform(-0.6, 0.6)), col, [7, 16, 0][si], True, 300 + si * 10 + ai,
                [1.7, 1.15, 1.2][si] * (1.3 if style == "dome" and asp > 2 else 1), rings=8)
            for k in range(3):   # younger ones off the same foot
                a = k * 2.2 + rr.random() + si; hh = H * [0.62, 0.42, 0.26][k]; rad = Rm * [0.5, 0.4, 0.3][k]
                shroom(m, (math.cos(a) * 0.75, math.sin(a) * 0.75, 0), hh, rad, style, 24 if k < 2 else 18, 0.2 - 0.03 * k, (math.cos(a) * 0.9, math.sin(a) * 0.9), mix(col, (1, 0.8, 0.6), 0.12 * k), [0, 7, 0][si], False, 340 + si * 10 + ai * 3 + k, rad * [0.75, 0.5, 0.55][si], rings=5)
            for k in range(3):   # brackets on the stem
                a = k * 2.5 + 1; z = H * rr.uniform(0.12, 0.5)
                s2 = M(); shelf(s2, (0, 0, 0), 0.8, 0.55, 0.07, 380 + k, mix(col, ORANGE, 0.5), 7)
                m.join(s2, Matrix.Translation((math.cos(a) * 0.42, math.sin(a) * 0.42, z)) @ Matrix.Rotation(a - math.pi / 2, 4, 'Z'))
            finish(m, "Giant_%s_%s" % (sname, asn), 45, reach=1.8)
    # little bright ones (unit size: 1 tall, cap radius 1): glow clusters, tunnels
    for v in range(2):
        m = M()
        shroom(m, (0, 0, 0), 1.0, 1.0, ["dome", "flat"][v], 16, 0.2, (0.05, 0.03), (0.92, 0.92, 0.92), 0, False, 400 + v, [0.32, 0.26][v], rings=3, glow=0.9)
        finish(m, "GlowCap_" + "ab"[v], 50, ao=0.6)
    # ledge you can walk on (radius 1, top at 0, 1 deep): the ring's fungal shelves, the bridge trees' platforms
    for v in range(2):
        seg = 40; ph = v * 2.0
        wob = lambda k: 1 + 0.035 * math.sin(k * TAU / seg * 5 + ph) + 0.02 * math.sin(k * TAU / seg * 11 + ph * 2)
        prof = [(0.03, 0.0), (0.3, 0.0), (0.33, -0.05), (0.56, -0.02), (0.6, -0.07), (0.82, -0.03), (0.92, -0.08), (1.0, -0.25), (0.985, -0.38), (0.9, -0.42)]
        m = M()
        vs, fs = revolve(prof, seg, lambda k, i: lerp(1, wob(k), clamp((i - 2) / 5)), None, True, False)
        band = [(0.80, 0.55, 0.32), (0.74, 0.47, 0.26), (0.5, 0.28, 0.15), (0.80, 0.52, 0.28), (0.5, 0.27, 0.14), (0.78, 0.46, 0.22), (0.86, 0.62, 0.38), (0.93, 0.80, 0.58), (0.9, 0.7, 0.45), (0.7, 0.5, 0.35)]
        m.add(vs, fs, lambda i, p: mix(band[i // seg], (0.3, 0.2, 0.12), clamp(n3(p, 3.0, v) * 0.9)), lambda i, p: 0.35 if i // seg == 7 else 0.0, 0.0)
        g = seg * 2
        gp = [(0.9, -0.42), (0.55, -0.68), (0.2, -0.95)]
        vs = []
        for i, (gr, z) in enumerate(gp):
            for k in range(g):
                a = TAU * k / g; w = (wob(k / 2) if i == 0 else 1)
                vs.append((math.cos(a) * gr * w, math.sin(a) * gr * w, z + (0.09 if k % 2 and i < 2 else 0)))
        fs = [(i * g + k, (i + 1) * g + k, (i + 1) * g + (k + 1) % g, i * g + (k + 1) % g) for i in range(2) for k in range(g)] + [tuple(2 * g + k for k in range(g))]
        m.add(vs, fs, lambda i, p: (0.95, 0.9, 0.8) if i % 2 == 0 else (0.4, 0.34, 0.3), lambda i, p: 0.8 if i % 2 == 0 else 0.25, 1.0)
        finish(m, "Ledge_" + "ab"[v], 35, ground=False, ao=0.7)
    # hanging spore sac (hangs from 0 down to -1)
    m = M()
    vs, fs = tube([(0, 0, 0.05), (0.02, 0, -0.25), (0, 0.01, -0.5)], [0.035, 0.016, 0.03], 5); m.add(vs, fs, STEM_LO)
    vs, fs = revolve([(0.03, -0.48), (0.14, -0.58), (0.2, -0.76), (0.13, -0.93), (0.02, -1.0)], 10, lambda k, i: 1.0 + 0.08 * (k % 2)); m.add(vs, fs, (0.95, 0.95, 0.95), lambda i, p: sstep(-0.5, -0.9, p.z) * 0.6 + 0.4 if p.z < -0.5 else 0.3, 1.0)
    for k in range(4):
        a = k * TAU / 4; vs, fs = tube([(0.05 * math.cos(a), 0.05 * math.sin(a), -0.5), (0.16 * math.cos(a), 0.16 * math.sin(a), -0.55), (0.23 * math.cos(a), 0.23 * math.sin(a), -0.68)], [0.03, 0.025, 0.008], 4); m.add(vs, fs, STEM)
    finish(m, "Sac", 50, ground=False)
    export("shrooms")

# ---------------- Rock ----------------
def chisel(rr, sx, sy, sz, n, flat=0.72, bevel=0.05, taper=0.0):
    """Random points on a rounded box, hulled and bevelled"""
    pts = []
    for i in range(n):
        d = Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1))).normalized()
        k = max(abs(d.x), abs(d.y), abs(d.z)); p = d.lerp(d / k, flat)
        t = 1 - taper * (p.z * 0.5 + 0.5)
        pts.append((p.x * sx * t, p.y * sy * t, p.z * sz))
    return hull(pts, bevel * min(sx, sy, sz) * 2)
GREY = (1, 1, 1)
def rough(vs, amp, freq, seed): return [Vector(p) * (1 + amp * n3(p, freq, seed)) for p in vs]

def cliffbox(name, seed, nx, nz, ny, inset, top_rough):
    """A slab of cliff filling the box x,y -0.5..0.5, z 0..1 (front = -y): broken blocks, ledges, cracks"""
    rr = random.Random(seed)
    cells = []
    for i in range(nz // 2 + 6):   # blocks: a centre, a facing plane
        cells.append((rr.uniform(-0.5, 0.5), rr.uniform(0, 1), rr.uniform(0.0, 1.0), rr.uniform(-0.35, 0.35), rr.uniform(-0.9, 0.9)))
    def depth(x, z):
        ds = sorted((((x - c[0]) * 1.0) ** 2 + ((z - c[1]) * 4.5) ** 2, i) for i, c in enumerate(cells))
        d1, i1 = ds[0]; d2, _ = ds[1]
        c = cells[i1]
        e = math.sqrt(d2) - math.sqrt(d1)
        v = c[2] * 0.8 + c[3] * (x - c[0]) + c[4] * (z - c[1])
        crack = (1 - sstep(0.0, 0.2, e)) * 0.25
        return clamp(v, 0, 1) + crack * 0.8
    m = M(); vs = []; idx = {}
    def put(x, y, z):   # box point -> pushed-in point
        key = (round(x, 4), round(y, 4), round(z, 4))
        if key in idx: return idx[key]
        u = x if y < 0.499 else x
        dfront = depth(x, z) * inset
        sidef = abs(x) / 0.5
        px = x * (1 - 0.10 * depth(x * 0.7 + (3 if x > 0 else -3) * 0.01 + y * 0.4, z) * sstep(0.7, 1.0, sidef) - 0.10 * sstep(0.85, 1.0, sidef) * sstep(-0.2, -0.5, y))
        py = y + (dfront * sstep(0.2, -0.5, y))
        pz = z
        if z > 0.999: pz = 1 - top_rough * (0.5 + 0.5 * n3((x * 4, y * 2, 0), 1.0, seed)) * (1 if top_rough < 0.03 else 0.35 + abs(x) * 1.3)
        idx[key] = len(vs); vs.append(Vector((px, py, pz))); return idx[key]
    fs = []
    X = [-0.5 + i / nx + (rr.uniform(-0.25, 0.25) / nx if 0 < i < nx else 0) for i in range(nx + 1)]
    Z = [i / nz + (rr.uniform(-0.3, 0.3) / nz if 0 < i < nz else 0) for i in range(nz + 1)]
    Y = [-0.5 + i / ny for i in range(ny + 1)]
    for i in range(nx):
        for k in range(nz): fs.append((put(X[i], -0.5, Z[k]), put(X[i + 1], -0.5, Z[k]), put(X[i + 1], -0.5, Z[k + 1]), put(X[i], -0.5, Z[k + 1])))
        for j in range(ny): fs.append((put(X[i], Y[j], 1), put(X[i + 1], Y[j], 1), put(X[i + 1], Y[j + 1], 1), put(X[i], Y[j + 1], 1)))
    for j in range(ny):
        for k in range(nz):
            fs.append((put(-0.5, Y[j + 1], Z[k]), put(-0.5, Y[j], Z[k]), put(-0.5, Y[j], Z[k + 1]), put(-0.5, Y[j + 1], Z[k + 1])))
            fs.append((put(0.5, Y[j], Z[k]), put(0.5, Y[j + 1], Z[k]), put(0.5, Y[j + 1], Z[k + 1]), put(0.5, Y[j], Z[k + 1])))
    def col(i, p):   # cracks and undercuts darker
        c = 1.0 - 0.3 * (1 - sstep(0.0, 0.2, _edge(cells, p.x, p.z)))
        return (c, c, c)
    m.add(vs, fs, col)
    finish(m, name, 60, ao=0.0, recalc=False, ground=False)
def _edge(cells, x, z):
    ds = sorted(((x - c[0]) ** 2 + ((z - c[1]) * 4.5) ** 2) for c in cells)
    return math.sqrt(ds[1]) - math.sqrt(ds[0])

def boulder(name, seed, size, z0, parts, bev=0.13):
    """A few chiselled lumps leaning together; close to convex, so its collision wrap fits"""
    rr = random.Random(seed); m = M()
    z = -1.0; k = 0   # tilted slabs of strata, each a little further in
    for r, hh in ((1.0, 0.8), (0.93, 0.7), (0.76, 0.5)):
        vs, fs = chisel(rr, r, r, hh * 0.62, 22 if r == 1.0 else 15, 0.85 if r == 1.0 else 0.5, bev, 0.12)
        m.add(vs, fs, GREY, xf=Matrix.Translation((rr.uniform(-0.05, 0.05), rr.uniform(-0.05, 0.05), z + hh * 0.5)) @ Matrix.Rotation(rr.uniform(-0.1, 0.1), 4, 'X') @ Matrix.Rotation(rr.uniform(-0.08, 0.08), 4, 'Y')); z += hh * 0.93
    for k in range(parts):
        a = rr.random() * TAU; s = rr.uniform(0.42, 0.6)
        vs, fs = chisel(rr, s, s, s * rr.uniform(0.7, 1.1), 16, 0.6, bev, 0.1)
        m.add(vs, fs, GREY, xf=Matrix.Translation((math.cos(a) * 0.62, math.sin(a) * 0.62, -1 + s * 0.8)) @ Matrix.Rotation(rr.uniform(-0.3, 0.3), 4, 'X'))
    for p in m.v: p.z = max(p.z, -0.95)   # sits flat on the ground
    finish(m, name, 58, ao=0.7, reach=0.6, fit=(size, z0))

def rocks():
    big = [(5.2, 4.45, 4.58), (5.77, 5.82, 3.81)]
    for b in range(2):
        for v in range(3): boulder("Rock_Big_%d_%s" % (b + 1, "abc"[v]), 500 + b * 10 + v, big[b], -0.1, 3)
    med = [(3.23, 2.99, 2.26), (3.05, 2.48, 1.9), (3.42, 3.48, 2.32), (3.78, 3.61, 2.48)]
    for b in range(4):
        for v in range(2): boulder("Rock_Medium_%d_%s" % (b + 1, "ab"[v]), 540 + b * 10 + v, med[b], -0.1, 2)
    for v in range(4):   # stalagmites, 1 wide, 3 tall: stacked, tapering, twisted strata
        rr = random.Random(600 + v); m = M()
        z = -0.05; r = 0.5; ox = oy = 0.0; k = 0
        while z < 2.75:
            hh = rr.uniform(0.35, 0.62); t = clamp(z / 3.0); r = lerp(0.47, 0.1, t ** 1.15) * rr.uniform(0.92, 1.08)
            vs, fs = chisel(rr, r, r, hh * 0.85, 15, 0.35, 0.11, 0.3 + 0.3 * t)
            m.add(rough(vs, 0.05, 4, v), fs, GREY, xf=Matrix.Translation((ox, oy, z + hh * 0.5)) @ Matrix.Rotation(rr.uniform(-0.09, 0.09), 4, 'X') @ Matrix.Rotation(rr.random() * TAU, 4, 'Z'))
            z += hh * 0.72; ox += rr.uniform(-0.035, 0.035); oy += rr.uniform(-0.035, 0.035); k += 1
        for k in range(3):   # small ones round its foot
            a = k * TAU / 3 + rr.random(); hh = rr.uniform(0.45, 0.95)
            vs, fs = chisel(rr, 0.17, 0.17, hh * 0.5, 14, 0.3, 0.1, 0.75)
            m.add(vs, fs, GREY, xf=Matrix.Translation((math.cos(a) * 0.36, math.sin(a) * 0.36, hh * 0.45)))
        finish(m, "Spire_" + "abcd"[v], 60, ao=0.7, reach=0.4, fit=((1, 1, 3), 0))
    for v in range(4): cliffbox("Cliff_" + "abcd"[v], 620 + v, 7, 24, 2, 0.3, 0.0)
    for v in range(3): cliffbox("Crag_" + "abc"[v], 640 + v, 7, 14, 3, 0.26, 0.09)
    for v in range(4):   # the low wall along the ring's edge: two or three rough stones, box -0.5..0.5, z 0..1
        rr = random.Random(660 + v); m = M()
        cuts = [-0.5, rr.uniform(-0.2, 0.05), 0.5] if v % 2 else [-0.5, rr.uniform(-0.25, -0.12), rr.uniform(0.12, 0.25), 0.5]
        for row, (z0, z1) in enumerate([(0, 0.56), (0.5, 1.0)]):
            cs = cuts if row == 0 else [-0.5] + [c + 0.13 for c in cuts[1:-1]] + [0.5]
            for i in range(len(cs) - 1):
                w = cs[i + 1] - cs[i]; vs, fs = chisel(rr, w * 0.53, 0.5 if row == 0 else 0.44, (z1 - z0) * 0.55, 13, 0.8, 0.09)
                m.add(vs, fs, GREY, xf=Matrix.Translation(((cs[i] + cs[i + 1]) / 2, 0, (z0 + z1) / 2)))
        finish(m, "Rim_" + "abcd"[v], 58, reach=0.3, fit=((1, 1, 1), 0))
    for v in range(3):   # overhanging ledge of rock, radius 1 (fits its ellipsoid collision)
        rr = random.Random(680 + v); vs, fs = ico(3); m = M(); out = []
        planes = [(Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 0.8))).normalized(), rr.uniform(0.84, 0.97)) for _ in range(26)]
        for p in vs:
            q = p * 1.04
            for nrm, d in planes:
                e = q.dot(nrm) - d
                if e > 0: q = q - nrm * e
            out.append(q * (1 + 0.03 * n3(p, 4, v)))
        m.add(out, fs, lambda i, p: (lambda c: (c, c, c))(lerp(0.62, 1.0, sstep(-0.7, 0.3, p.z))))
        finish(m, "Lump_" + "abc"[v], 60, ao=0, ground=False)
    for v in range(2):   # moss draped over a ledge (radius 1): a soft top with ragged tongues hanging off the rim
        seg = 30; rr = random.Random(690 + v); hang = [rr.uniform(0.1, 0.75) if k % 2 else rr.uniform(0.0, 0.18) for k in range(seg)]
        prof = [(0.05, 0.98), (0.45, 0.9), (0.8, 0.62), (1.0, 0.18)]
        vs, fs = revolve(prof, seg, lambda k, i: 1 + 0.05 * math.sin(k * 1.9 + i * 2), None, True, False); b = len(vs)
        for k in range(seg):
            a = TAU * k / seg; vs.append((math.cos(a) * 1.02, math.sin(a) * 1.02, 0.18 - hang[k]))
        for k in range(seg): fs.append((3 * seg + k, 3 * seg + (k + 1) % seg, b + (k + 1) % seg, b + k))
        m = M(); m.add([Vector(p) * (1 + 0.05 * n3(p, 5, v)) for p in vs], [f[::-1] for f in fs], lambda i, p: mix((0.10, 0.16, 0.05), (0.27, 0.38, 0.12), clamp(0.55 * sstep(-0.6, 0.9, p.z) + 0.6 * n3(p, 4, 3) + 0.2)))
        finish(m, "MossCap_" + "ab"[v], 60, ao=0, recalc=False, ground=False)
    m = M()   # a cushion of moss for the floor (radius 1, multimesh): bumpy, with a fringe
    rr = random.Random(699)
    vs, fs = revolve([(1.0, 0.0), (0.86, 0.45), (0.55, 0.85), (0.15, 1.0)], 12, lambda k, i: 1 + 0.16 * math.sin(k * 2.6 + i * 1.7), None, False, True)
    m.add(vs, [f[::-1] for f in fs[:-1]] + [fs[-1]], lambda i, p: (lambda c: (c, c, c))(lerp(0.45, 1.25, p.z) * (0.85 + 0.3 * (i % 2))))
    finish(m, "MossPad", 70, ao=0, recalc=False)
    export("rocks")

# ---------------- Crystals ----------------
def crystal(name, seed, sides):
    """One crystal, 1 tall and 0.18 round: uneven prism, shoulder, off-centre point, a twin growing from its side.
    Colour red = height (crystal.gdshader)"""
    rr = random.Random(seed); m = M()
    def one(h, r, xf, sd):
        q = random.Random(sd)
        ang = sorted((k + q.uniform(-0.22, 0.22)) * TAU / sides for k in range(sides))
        rad = [q.uniform(0.84, 1.1) for _ in range(sides)]
        body = q.uniform(0.58, 0.72)
        sh = [body + q.uniform(-0.07, 0.07) for _ in range(sides)]
        pts = [(math.cos(a) * r * k * 0.86, math.sin(a) * r * k * 0.86, -0.06 * h) for a, k in zip(ang, rad)]
        pts += [(math.cos(a) * r * k, math.sin(a) * r * k, s * h) for a, k, s in zip(ang, rad, sh)]
        tip = (q.uniform(-0.3, 0.3) * r, q.uniform(-0.3, 0.3) * r)
        pts += [(tip[0] + r * 0.12, tip[1], h * 0.985), (tip[0] - r * 0.08, tip[1] + r * 0.1, h), (tip[0], tip[1] - r * 0.1, h * 0.97)]
        vs, fs = hull(pts)
        m.add(vs, fs, lambda i, p: (clamp(p.z / h) * 0.999,) * 3, xf=xf)
    one(1.0, 0.18, Matrix.Identity(4), seed)
    for k in range(1):
        a = rr.random() * TAU; h = rr.uniform(0.3, 0.42)
        one(h, 0.075, Matrix.Translation((math.cos(a) * 0.13, math.sin(a) * 0.13, rr.uniform(0.0, 0.12))) @ Matrix.Rotation(rr.uniform(0.25, 0.45), 4, Vector((-math.sin(a), math.cos(a), 0))), seed + 50 + k)
    finish(m, name, 1, ao=0, ground=False)

# ---------------- Ruins (worked stone: ruin.gdshader draws the courses) ----------------
def ruins():
    for v in range(3):   # a dressed block, 9-sliced to size in the game: chipped corners, worn edges
        rr = random.Random(700 + v); bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.045, segments=2, affect='EDGES', profile=0.6)
        for c in range(3):   # knock corners off
            s = Vector((rr.choice((-1, 1)), rr.choice((-1, 1)), rr.choice((-1, 1, 1)))); nrm = Vector((s.x * rr.uniform(0.6, 1), s.y * rr.uniform(0.6, 1), s.z * rr.uniform(0.6, 1))).normalized()
            co = s * 0.5 - nrm * rr.uniform(0.07, 0.13)
            g = bmesh.ops.bisect_plane(bm, geom=list(bm.verts) + list(bm.edges) + list(bm.faces), plane_co=co, plane_no=nrm, clear_outer=True)
            es = [e for e in g['geom_cut'] if isinstance(e, bmesh.types.BMEdge)]
            if es: bmesh.ops.contextual_create(bm, geom=es)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.004)
        bm.verts.index_update(); m = M(); m.add([x.co.copy() for x in bm.verts], [tuple(x.index for x in f.verts) for f in bm.faces], GREY); bm.free()
        finish(m, "Block_" + "abc"[v], 32, ao=0, ground=False)
    for v in range(2):   # column shaft: 1 tall, radius 1, fluted drums with worn joints
        seg = 32; m = M(); rr = random.Random(720 + v); prof = []
        nd = 4
        for d in range(nd):
            z0, z1 = d / nd, (d + 1) / nd; r0, r1 = lerp(1.0, 0.88, z0), lerp(1.0, 0.88, z1)
            prof += [(r0 * 0.95, z0), (r0, z0 + 0.012), (lerp(r0, r1, 0.5), (z0 + z1) / 2), (r1, z1 - 0.012), (r1 * 0.95, z1)]
        tw = [rr.uniform(-0.03, 0.03) for _ in range(nd)]
        vs, fs = revolve(prof, seg, lambda k, i: (1.0 if k % 2 else 0.915) * (1 - 0.10 * max(0, n3((k * 0.5, i * 1.3, v), 1, 7) - 0.15) * 2))
        m.add([Vector((p[0] + tw[min(nd - 1, (i // seg) // 5)], p[1], p[2])) for i, p in enumerate(vs)], fs, lambda i, p: GREY if (i % seg) % 2 else (0.68,) * 3)
        finish(m, "Shaft_" + "ab"[v], 40, ao=0, ground=False)
    m = M()   # the same, snapped off: a slanted, splintered top
    seg = 32; rr = random.Random(730)
    prof = [(0.95, 0), (1, 0.02), (0.97, 0.45), (0.93, 0.46), (0.96, 0.48), (0.94, 0.86)]
    vs, fs = revolve(prof, seg, lambda k, i: 1.0 if k % 2 else 0.915, None, True, False); b = len(vs)
    for rad, zz in [(0.55, 0.92), (0.05, 0.9)]:
        for k in range(seg): a = TAU * k / seg; vs.append((math.cos(a) * rad, math.sin(a) * rad, zz + rad * 0.09 * math.cos(a) + 0.05 * n3((math.cos(a) * 2, math.sin(a) * 2, rad), 1, 5)))
    for k in range(seg): a = TAU * k / seg; p = vs[5 * seg + k]; vs[5 * seg + k] = (p[0], p[1], 0.9 + 0.09 * math.cos(a) + rr.uniform(-0.03, 0.02))
    for j in range(5, 7):
        for k in range(seg): fs.append((j * seg + k, j * seg + (k + 1) % seg, (j + 1) * seg + (k + 1) % seg, (j + 1) * seg + k))
    m.add(vs, fs, lambda i, p: GREY if (i % seg) % 2 or i >= 6 * seg else (0.68,) * 3); finish(m, "ShaftBroken", 38, ao=0, ground=False)
    # base and capital: 1 wide, 1 tall
    for nm, prof in [("Base", [(0.66, 0.42), (0.7, 0.5), (0.66, 0.6), (0.56, 0.66), (0.56, 0.74), (0.62, 0.84), (0.56, 0.95), (0.5, 1.0)]), ("Capital", [(0.44, 0.0), (0.5, 0.05), (0.46, 0.14), (0.5, 0.3), (0.62, 0.52), (0.64, 0.6)])]:
        m = M(); vs, fs = revolve([(r * 0.72, z) for r, z in prof], 24); m.add(vs, fs, GREY)
        z0, z1 = (0, 0.44) if nm == "Base" else (0.58, 1.0)
        pts = [(x, y, z) for x in (-0.5, 0.5) for y in (-0.5, 0.5) for z in (z0, z1)]
        if nm == "Capital": pts = [(x * (0.86 if z == z0 else 1), y * (0.86 if z == z0 else 1), z) for x, y, z in pts]
        vs, fs = hull(pts, 0.05, 2); m.add(vs, fs, GREY)
        finish(m, nm, 35, reach=0.3, ground=False)
    m = M()   # obelisk: 1 tall, 1.06 across the flats at the foot, stepped plinth cut separately
    for z0, z1, a, b in [(0.0, 0.30, 0.53, 0.45), (0.31, 0.62, 0.45, 0.365), (0.63, 0.90, 0.365, 0.29)]:
        vs, fs = hull([(x * w, y * w, z) for x in (-1, 1) for y in (-1, 1) for z, w in ((z0, a), (z1, b))], 0.03, 2); m.add(vs, fs, GREY)
    for z0, z1, a in [(0.295, 0.315, 0.41), (0.615, 0.635, 0.33)]:
        vs, fs = hull([(x * a, y * a, z) for x in (-1, 1) for y in (-1, 1) for z in (z0, z1)]); m.add(vs, fs, (0.4,) * 3)
    vs, fs = hull([(x * 0.33, y * 0.33, z) for x in (-1, 1) for y in (-1, 1) for z in (0.9, 0.915)] + [(0.02, 0, 1), (-0.02, 0.02, 1)], 0.012); m.add(vs, fs, GREY)
    finish(m, "Obelisk", 30, ao=0, ground=False)
    # moss on a column (radius 1, z 0..1): cushions, crowded low down and scattered higher up (2026-12-23: was a jagged collar)
    m = M(); rr = random.Random(760)
    for k in range(64):
        t = rr.random() ** 1.9 * 0.93 if k > 15 else 0.03 + 0.07 * (k % 2); a = k * 2.39996 + rr.uniform(-0.3, 0.3); s = lerp(0.36, 0.13, t) * rr.uniform(0.75, 1.25)
        vs, fs = blob(1, (0.12 + s * 0.2, s, s * 0.26), 0.3, 3.0, k); c = mix((0.27, 0.36, 0.13), (0.55, 0.62, 0.26), rr.random())
        m.add(vs, fs, lambda i, p, c=c, s=s: mix(mix(c, (0.06, 0.09, 0.04), 0.5), c, sstep(-s * 0.4, s * 0.35, p.z)), xf=Matrix.Rotation(a, 4, 'Z') @ Matrix.Translation((0.93, 0, t)))
    finish(m, "MossSleeve", 80, ao=0.7, reach=0.3, ground=False)
    export("ruins")

# ---------------- Wood ----------------
BARK = (0.36, 0.25, 0.17); BARK_D = (0.13, 0.085, 0.055); HEART = (0.72, 0.53, 0.33); HEART_D = (0.46, 0.31, 0.18); MOSS = (0.24, 0.36, 0.12)
def bark_col(seg, seed, moss=0.0):
    def f(i, p):
        c = BARK if (i % seg) % 2 else BARK_D
        c = mix(c, mix(BARK, (0.5, 0.42, 0.33), 0.6), clamp(n3(p, 1.3, seed) * 0.8))
        return c
    return f

def log(name, seed, hollow):
    """Fallen log: length 1 along x, radius 1 (y/z), centre at the origin"""
    seg = 24; rr = random.Random(seed); m = M(); L = 10
    knots = [(rr.uniform(-0.35, 0.35), rr.uniform(0, TAU)) for _ in range(3)]
    def mod(k, i):
        x = -0.5 + i / L; a = TAU * k / seg; b = 1.0 if k % 2 else 0.9
        b += 0.05 * n3((math.cos(a) * 1.5, math.sin(a) * 1.5, x * 6), 1, seed)
        for kx, ka in knots:
            d = ((x - kx) * 9) ** 2 + (math.atan2(math.sin(a - ka), math.cos(a - ka)) * 1.8) ** 2; b += 0.13 * math.exp(-d * 2)
        return b * (1.06 if i in (0, L) else 1)
    pts = [(-0.5 + i / L, 0.0, 0.0) for i in range(L + 1)]
    vs, fs = tube(pts, [0.93] * (L + 1), seg, mod); fs = fs[:-2]
    jag = {0: [rr.uniform(-0.012, 0.03) for _ in range(seg)], L: [rr.uniform(-0.03, 0.012) for _ in range(seg)]}
    vs = [Vector((p.x + (jag[i // seg][i % seg] if i // seg in jag else 0), p.y, p.z)) for i, p in enumerate(vs)]
    m.add(vs, fs, bark_col(seg, seed))
    for e, s in ((0, -1), (L, 1)):   # the ends: rings of heartwood, or a dark hollow
        rim = vs[e * seg:(e + 1) * seg]
        rings = [(1.0, 0.0, BARK), (0.86, 0.0, HEART), (0.62, 0.004, HEART_D), (0.58, 0.004, HEART), (0.32, 0.008, HEART_D), (0.28, 0.008, HEART), (0.03, 0.01, HEART_D)] if not hollow else [(1.0, 0, BARK), (0.84, 0.0, HEART_D), (0.76, -0.02, BARK_D), (0.72, -0.2, (0.03, 0.02, 0.015)), (0.05, -0.24, (0.015, 0.01, 0.01))]
        v2, c2 = [], []
        for f, dx, c in rings:
            for p in rim: v2.append(Vector((p.x * (1 if f > 0.8 else 0) + (s * 0.5) * (0 if f > 0.8 else 1) + s * dx, p.y * f, p.z * f))); c2.append(c)
        f2 = [((j) * seg + k, j * seg + (k + 1) % seg, (j + 1) * seg + (k + 1) % seg, (j + 1) * seg + k) for j in range(len(rings) - 1) for k in range(seg)]
        if s > 0: f2 = [q[::-1] for q in f2] if False else f2
        else: f2 = [q[::-1] for q in f2]
        m.add(v2, f2, lambda i, p: c2[i])
    for kx, ka in knots[:2]:   # snapped branches (drawn squashed along x: logs are stretched 3 to 8 times)
        d = Vector((0.0, math.cos(ka), math.sin(ka)))
        vs, fs = tube([Vector((kx, 0, 0)) + d * 0.8, Vector((kx + 0.02, 0, 0)) + d * 1.25, Vector((kx + 0.05, 0, 0)) + d * 1.5], [0.26, 0.2, 0.15], 7)
        for p in vs: p.x = kx + (p.x - kx) * 0.28
        m.add(vs, fs, lambda i, p: BARK if i < 14 else HEART)
    # moss blanket along the top
    n = 13; w = 7; vs = []
    for i in range(n):
        x = -0.46 + 0.92 * i / (n - 1); half = 0.75 + 0.45 * n3((x * 5, seed, 0), 1, 3)
        for j in range(w):
            a = math.pi / 2 + (j / (w - 1) - 0.5) * 2 * half * (0.25 if i in (0, n - 1) else 1) + (0.12 * n3((x * 14, j, 0), 1, seed) if j in (0, w - 1) else 0)
            r = 1.01 + (0.09 if 0 < j < w - 1 and 0 < i < n - 1 else -0.08) + 0.05 * n3((x * 12, j * 0.9, 2), 1, 4); vs.append((x, math.cos(a) * r, math.sin(a) * r))
    fs = [(i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j) for i in range(n - 1) for j in range(w - 1)]
    m.add(vs, fs, lambda i, p: mix((0.12, 0.19, 0.06), (0.33, 0.45, 0.15), clamp(0.5 + n3((p.x * 12, p.y * 3, p.z * 3), 1, 7))))
    finish(m, name, 38, ao=0.0, recalc=False)

def tree(name, seed, height, spread, canopy, dead=False):
    """A twisted cave tree. canopy: pads of glowing spore-growth with threads hanging from them, on the branch ends"""
    rr = random.Random(seed); m = M()
    tips = []
    def limb(p, d, r, ln, depth, seg):
        n = 6 if depth == 0 else 4
        pts, rad = [p.copy()], [r]
        dd = d.copy(); tw = rr.uniform(0, 9)
        for i in range(n):
            dd = (dd + Vector((rr.uniform(-1, 1), rr.uniform(-1, 1), rr.uniform(-0.25, 0.6))) * (0.2 if depth == 0 else 0.34)).normalized()
            p = p + dd * ln / n; pts.append(p.copy()); rad.append(r * lerp(1, 0.55 if depth == 0 else 0.35, (i + 1) / n))
        if depth == 0: rad[0] *= 1.9; rad[1] *= 1.12
        vs, fs = tube(pts, rad, seg, (lambda k, i: 1 + 0.17 * math.sin(k * TAU / seg * 4 + i * 0.8 + tw) + (0.3 * max(0, math.sin(k * TAU / seg * 5 + tw)) if i == 0 else 0)) if depth == 0 else None)
        m.add(vs, fs, lambda i, q: mix(mix(BARK_D, BARK, 0.5 + 0.5 * math.sin((i % seg) * TAU / seg * 4 + (i // seg) * 0.8 + tw)), (0.45, 0.38, 0.34), clamp(n3(q, 0.8, seed))) if depth == 0 else mix(BARK, BARK_D, 0.3 + 0.4 * n3(q, 1.5, seed)))
        if depth < (3 if dead else 2):
            kids = (4 if depth == 0 else 3 if not dead else 2)
            for k in range(kids):
                a = k * TAU / kids + rr.uniform(-0.5, 0.5) + depth
                out = Vector((math.cos(a), math.sin(a), rr.uniform(0.35, 0.95))).normalized()
                j = n if k > 0 or depth else n - 1
                start = pts[min(n, max(2, n - k % 3))] if depth == 0 else pts[n - k % 2]
                limb(start, (out * 0.75 + dd * 0.45).normalized(), rad[-1] * rr.uniform(0.62, 0.8), ln * rr.uniform(0.5, 0.68), depth + 1, max(5, seg - 4))
        else: tips.append((pts[-1], dd))
    limb(Vector((0, 0, -0.1)), Vector((0, 0, 1)), 0.62, height * 0.42, 0, 14)
    for k in range(5):   # roots
        a = k * TAU / 5 + rr.uniform(-0.3, 0.3); u = Vector((math.cos(a), math.sin(a), 0))
        vs, fs = tube([u * 0.35 + Vector((0, 0, 0.8)), u * 0.85 + Vector((0, 0, 0.3)), u * 1.25 + Vector((0, 0, 0.04)), u * 1.6 + Vector((0, 0, -0.12))], [0.3, 0.26, 0.17, 0.06], 6)
        m.add(vs, fs, lambda i, q: mix(BARK_D, BARK, 0.3 + 0.7 * (i % 2)))
    if canopy:
        rr.shuffle(tips); used = []
        for p, d in tips:
            if any((p - q).length < 1.7 for q in used): continue
            used.append(p)
        used.append(Vector((0, 0, max(q.z for q in used) + 0.4)))
        for i, p in enumerate(used):
            s = rr.uniform(1.25, 2.0)
            # a pad: lumpy dome on top, darker frilled skirt under it
            seg = 16; ph = rr.random() * 9
            prof = [(0.05, 0.62), (0.45, 0.55), (0.8, 0.33), (1.0, 0.02), (0.96, -0.1), (0.6, -0.02), (0.1, -0.12)]
            lob = lambda k, j: 1 + (0.13 * math.sin(k * TAU / seg * 4 + ph) + 0.06 * math.sin(k * TAU / seg * 7 + ph * 2)) * clamp(j / 3)
            vs, fs = revolve(prof, seg, lob)
            vs = [Vector(q) * s * (1 + 0.1 * n3(q, 2.5, seed + i)) for q in vs]
            tilt = Matrix.Rotation(rr.uniform(-0.22, 0.22), 4, 'X') @ Matrix.Rotation(rr.uniform(-0.22, 0.22), 4, 'Y')
            def cc(j, q): return [(1, 1, 1), (0.95, 0.95, 0.95), (0.8, 0.8, 0.8), (0.95, 0.95, 0.95), (0.5, 0.45, 0.45), (0.28, 0.25, 0.25), (0.2, 0.17, 0.17)][j // seg]
            m.add(vs, fs, cc, lambda j, q: [0.10, 0.12, 0.2, 0.6, 0.75, 0.3, 0.15][j // seg], 1.0, Matrix.Translation(p) @ tilt)
            for k in range(3):   # small bumps growing on it
                a = rr.random() * TAU; q = rr.uniform(0.3, 0.7); b = s * rr.uniform(0.22, 0.36)
                vs, fs = revolve([(1, -0.2), (0.9, 0.35), (0.5, 0.75), (0.08, 0.9)], 8); m.add([Vector(x) * b for x in vs], fs, (1, 1, 1), 0.18, 1.0, Matrix.Translation(p) @ tilt @ Matrix.Translation((math.cos(a) * q * s, math.sin(a) * q * s, s * 0.42)))
            for k in range(5):   # threads with a bead of light
                a = rr.random() * TAU; q = rr.uniform(0.45, 0.92) * s; l = rr.uniform(0.7, 2.4); b = p + Vector((math.cos(a) * q, math.sin(a) * q, -0.05))
                vs, fs = tube([b, b + Vector((0.05, 0.03, -l * 0.5)), b + Vector((0, 0.05, -l))], [0.03, 0.02, 0.015], 3); m.add(vs, fs, (0.6, 0.6, 0.6), 0.35, 1.0)
                vs, fs = revolve([(0.01, 0.1), (0.07, 0), (0.01, -0.11)], 5); m.add(vs, fs, (1, 1, 1), 1.0, 1.0, Matrix.Translation(b + Vector((0, 0.05, -l))))
    lo, hi = m.box(); k = (height + 0.2) / (hi[2] - lo[2]); w = spread / max(hi[0] - lo[0], hi[1] - lo[1])
    for p in m.v: p.x *= w; p.y *= w; p.z = (p.z - lo[2]) * k - 0.2
    finish(m, name, 45, reach=2.5, ao=0.9)

def trees():
    for v in range(4): tree("Sporewood_" + "abcd"[v], 800 + v, 17.0, 10.5, True)
    for v in range(3): tree("Deadwood_" + "abc"[v], 830 + v, 12.5, 6.6, False, True)
    # the bridge trees' trunk (0 .. 18 m, 2.2 m round at the foot) with buttress roots, and a branch bridge
    seg = 40; m = M(); H = 18.0; N = 16
    pr = [(lerp(2.35, 1.2, (i / N) ** 0.8) * (1.18 if i == 0 else 1.06 if i == 1 else 1), H * i / N) for i in range(N + 1)]
    def mod(k, i):
        a = TAU * k / seg + i * 0.05; root = max(0, math.sin(a * 6)) ** 2 * (0.42 * math.exp(-i * 0.9))
        return (1.0 if k % 2 else 0.93) * (1 + 0.06 * math.sin(a * 3 + i * 0.5) + 0.04 * n3((math.cos(a) * 2, math.sin(a) * 2, i * 0.5), 1, 3)) + root
    pr += [(0.95, H + 0.35), (0.45, H + 0.6)]
    vs, fs = revolve(pr, seg, mod); m.add(vs, fs, lambda i, p: (0.55,) * 3 if not (i % seg) % 2 else (1, 1, 1))
    for k in range(6):
        a = (k + 0.25) * TAU / 6; u = Vector((math.cos(a), math.sin(a), 0)); w = Vector((-u.y, u.x, 0)); s = [-1, 1, 0.5, -0.6, 0.8, -0.3][k]
        vs, fs = tube([u * 1.5 + Vector((0, 0, 1.9)), u * 2.4 + Vector((0, 0, 0.95)), u * 3.3 + w * 0.25 * s + Vector((0, 0, 0.35)), u * 4.2 + w * 0.7 * s + Vector((0, 0, 0.05)), u * 4.8 + w * 1.1 * s + Vector((0, 0, -0.25))], [0.75, 0.62, 0.42, 0.25, 0.1], 9, lambda k2, i: 1 + 0.1 * (k2 % 2))
        m.add(vs, fs, lambda i, p: (0.6,) * 3 if i % 2 else (1, 1, 1))
    finish(m, "BridgeTrunk", 45, reach=1.5)
    m = M(); seg = 22; N = 10   # branch bridge: length 1 along -y .. so +z in the game, top at 0
    pts = [(0, -14.0 * i / N, -1.32 - 0.12 * math.sin(math.pi * i / N)) for i in range(N + 1)]
    vs, fs = tube(pts, [lerp(1.6, 1.4, i / N) for i in range(N + 1)], seg, lambda k, i: (1.0 if k % 2 else 0.93) * (1 + 0.04 * n3((k * 0.6, i * 1.1, 0), 1, 9)))
    for p in vs:
        if p.z > -0.1: p.z = -0.02 - 0.05 * abs(p.x) + 0.02 * n3((p.x * 3, p.y * 2, 0), 1, 1)   # worn flat where you walk
        p.y /= 14.0
    m.add(vs, fs, lambda i, p: (0.6,) * 3 if not (i % seg) % 2 else (1, 1, 1)); finish(m, "BridgeBranch", 45, ao=0, ground=False)
    export("trees")

# ---------------- Mine things, leaves ----------------
IRON = (0.30, 0.26, 0.23); RUSTY = (0.45, 0.24, 0.13); WOOD = (0.44, 0.31, 0.20); WOOD_D = (0.24, 0.16, 0.10)
def beam(m, a, b, w, h, col, seed=0, bev=0.18):
    """A squared timber from a to b"""
    a, b = Vector(a), Vector(b); d = b - a; q = Vector((1, 0, 0)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    vs, fs = hull([(x, y * w / 2, z * h / 2) for x in (0, d.length) for y in (-1, 1) for z in (-1, 1)], min(w, h) * bev)
    m.add(vs, fs, lambda i, p: mix(col, mix(col, (0, 0, 0), 0.5), clamp(0.3 + n3((p.x * 2, p.y * 9, p.z * 9), 1, seed))), xf=Matrix.Translation(a) @ q)
def props():
    for v in range(3): log("Log_" + "abc"[v], 900 + v, False)
    log("LogHollow", 910, True)
    for v in range(4): crystal("Crystal_" + "abcd"[v], 920 + v * 7, 6 + v % 2)
    m = M()   # mine cart: runs along y, 1.3 wide, 1.7 long, wheels on 0
    def ring(z, w, l): return [(sx * w, sy * l, z) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    out = ring(0.32, 0.4, 0.6) + ring(1.0, 0.62, 0.86); inn = ring(0.42, 0.34, 0.54) + ring(1.0, 0.56, 0.8)
    q = lambda b: [(b + k, b + (k + 1) % 4, b + 4 + (k + 1) % 4, b + 4 + k) for k in range(4)]
    m.add(out + inn, q(0) + [f[::-1] for f in q(8)] + [(3, 2, 1, 0), (8, 9, 10, 11)] + [(4 + k, 4 + (k + 1) % 4, 12 + (k + 1) % 4, 12 + k) for k in range(4)], lambda i, p: mix(IRON, RUSTY, clamp(0.4 + n3(p, 3, 1))) if i < 8 else (0.12, 0.1, 0.09))
    for z, w, l in [(1.0, 0.64, 0.88), (0.68, 0.53, 0.75)]:
        r = ring(z, w, l)
        for k in range(4): beam(m, r[k], r[(k + 1) % 4], 0.09, 0.07, mix(IRON, (0.6, 0.55, 0.5), 0.2), k)
    for sx in (-1, 1):
        beam(m, (sx * 0.36, -0.78, 0.29), (sx * 0.36, 0.78, 0.29), 0.1, 0.12, WOOD_D)
        for sy in (-1, 0, 1):   # ribs with rivets
            beam(m, (sx * 0.41, sy * 0.5, 0.33), (sx * 0.64, sy * 0.62, 0.99), 0.07, 0.05, RUSTY)
        for sy in (-0.48, 0.48):
            vs, fs = revolve([(0.05, -0.07), (0.21, -0.06), (0.21, -0.03), (0.175, -0.02), (0.175, 0.05), (0.13, 0.05), (0.11, 0.015), (0.05, 0.03), (0.045, 0.07)], 16)
            m.add(vs, fs, lambda i, p: mix(IRON, (0.55, 0.5, 0.45), 0.4 if 16 <= i < 64 else 0), xf=Matrix.Translation((sx * 0.45, sy, 0.19)) @ Matrix.Rotation(sx * math.pi / 2, 4, 'Y'))
    for sy in (-0.48, 0.48): beam(m, (-0.45, sy, 0.19), (0.45, sy, 0.19), 0.06, 0.06, IRON)
    finish(m, "MineCart", 35, reach=0.6)
    for v in range(2):   # 4 m of track along y
        m = M(); rr = random.Random(940 + v)
        for sx in (-0.45, 0.45):
            beam(m, (sx, -2.0, 0.17), (sx, 2.0, 0.17), 0.05, 0.1, (0.42, 0.34, 0.29), 1); beam(m, (sx, -2.0, 0.125), (sx, 2.0, 0.125), 0.13, 0.03, RUSTY, 2)
        for k in range(5):
            y = -1.6 + k * 0.8; a = rr.uniform(-0.07, 0.07)
            if v and k == 2: beam(m, (-0.65, y, 0.04), (0.05, y + 0.12, 0.05), 0.2, 0.1, WOOD, k); continue
            beam(m, (-0.68, y - a, 0.05 + rr.uniform(-0.015, 0.01)), (0.68, y + a, 0.05), rr.uniform(0.2, 0.26), 0.11, WOOD if k % 2 else mix(WOOD, WOOD_D, 0.4), k)
            for sx in (-0.45, 0.45): vs, fs = hull([(sx + x, y + yy, z) for x in (-0.11, 0.11) for yy in (-0.05, 0.05) for z in (0.09, 0.13)]); m.add(vs, fs, IRON)
        finish(m, "Track_" + "ab"[v], 30, ao=0.8, reach=0.3)
    m = M()   # iron lantern, hangs from 0 down 1.1 m
    vs, fs = tube([(0, 0, 0.35), (0, 0, -0.32)], [0.02, 0.02], 5); m.add(vs, fs, IRON)
    vs, fs = revolve([(0.02, -0.28), (0.09, -0.36), (0.24, -0.46), (0.25, -0.5), (0.16, -0.5)], 6); m.add(vs, fs, IRON)
    vs, fs = revolve([(0.1, -0.5), (0.13, -0.62), (0.12, -0.82), (0.09, -0.92)], 8); m.add(vs, fs, (1.0, 0.72, 0.35), 1.0)
    vs, fs = revolve([(0.21, -0.92), (0.22, -0.96), (0.12, -1.03), (0.03, -1.08)], 6); m.add(vs, fs, IRON)
    for k in range(6): a = k * TAU / 6; beam(m, (math.cos(a) * 0.19, math.sin(a) * 0.19, -0.5), (math.cos(a) * 0.19, math.sin(a) * 0.19, -0.93), 0.03, 0.03, IRON)
    finish(m, "Lantern", 30, ao=0, ground=False)
    m = M()   # wall lamp: an iron bracket with a flame bowl (sticks out along -y, 0.5 tall)
    beam(m, (0, 0.05, -0.12), (0, -0.16, 0.0), 0.06, 0.06, IRON); vs, fs = revolve([(0.04, 0), (0.13, 0.08), (0.15, 0.17), (0.12, 0.17), (0.08, 0.1)], 8); m.add(vs, fs, IRON, xf=Matrix.Translation((0, -0.17, 0)))
    vs, fs = revolve([(0.09, 0.12), (0.11, 0.24), (0.06, 0.38), (0.01, 0.5)], 7, lambda k, i: 1 + 0.12 * (k % 2)); m.add(vs, fs, (1.0, 0.68, 0.3), 1.0, xf=Matrix.Translation((0, -0.17, 0)))
    finish(m, "WallLamp", 30, ao=0, ground=False)
    m = M()   # a vine leaf (pointed, folded along its rib), 0.32 long
    m.add([tuple(c * 1.6 for c in q) for q in [(0, 0, 0), (0.07, -0.09, 0.02), (0.06, -0.2, 0.0), (0, -0.33, -0.06), (-0.06, -0.2, 0.0), (-0.07, -0.09, 0.02), (0, -0.1, -0.02), (0, -0.2, -0.03)]],
        [(0, 6, 1), (1, 6, 7, 2), (2, 7, 3), (0, 5, 6), (5, 4, 7, 6), (4, 3, 7)], lambda i, p: (1.0,) * 3 if i not in (0, 6, 7) else (0.6,) * 3)
    finish(m, "Leaf", 60, ao=0, recalc=False)
    m = M()   # skull
    vs, fs = blob(2, (0.13, 0.16, 0.13), 0.08, 3, 1); m.add([p + Vector((0, 0, 0.16)) for p in vs], fs, (0.86, 0.82, 0.70))
    vs, fs = hull([(x * 0.075, y, z) for x in (-1, 1) for y, z in ((-0.17, 0.02), (-0.17, 0.13), (-0.02, 0.05), (-0.02, 0.14))], 0.015); m.add(vs, fs, (0.8, 0.76, 0.64))
    for sx in (-1, 1): vs, fs = blob(1, (0.038, 0.03, 0.04), 0, 1, 0); m.add([p + Vector((sx * 0.055, -0.135, 0.165)) for p in vs], fs, (0.04, 0.03, 0.03))
    finish(m, "Skull", 60, reach=0.1)
    m = M(); vs, fs = tube([(0, -0.5, 0), (0, -0.42, 0), (0, -0.2, 0.01), (0, 0.2, 0.01), (0, 0.42, 0), (0, 0.5, 0)], [0.05, 0.11, 0.055, 0.055, 0.11, 0.05], 6, lambda k, i: 1.25 if k % 3 == 0 and i in (1, 4) else 0.95)
    m.add(vs, fs, (0.84, 0.80, 0.68)); finish(m, "Bone", 60, ao=0.5)
    export("props")

# ---------------- Ground cover ----------------
def blade(m, base, a, L, w, up, droop, col, n=3, fold=0.25, tint=0.0, glow=0.0, both=True):
    """A folded leaf growing out from base towards angle a: up = how steep, droop = how far it bends over"""
    vs, fs = [], []; x, y, z = base; pit = up
    for i in range(n + 1):
        k = i / n; ww = w * (math.sin(math.pi * min(0.12 + k * 0.88, 1.0)) ** 0.7 if i < n else 0.02)
        for s in (-1, 0, 1):
            vs.append((x - math.sin(a) * s * ww, y + math.cos(a) * s * ww, z + (abs(s) * ww * fold * 2)))
        x += math.cos(a) * math.cos(pit) * L / n; y += math.sin(a) * math.cos(pit) * L / n; z += math.sin(pit) * L / n; pit -= droop / n
    for i in range(n):
        for j in (0, 1): fs.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
    c = lambda i, p: mix(mix(col, (0.05, 0.06, 0.03), 0.45), mix(col, (1, 1, 0.8), 0.18), (i // 3) / n) if i % 3 != 1 else mix(col, (0.9, 0.95, 0.7), 0.25)
    g = (lambda i, p: glow * (i // 3) / n) if glow else 0.0
    m.add(vs, fs, c, g, tint)
    if both: m.add(vs, [f[::-1] for f in fs], c, g, tint)

def ground():
    G1, G2, G3 = (0.24, 0.40, 0.14), (0.34, 0.48, 0.20), (0.16, 0.36, 0.26)
    for v in range(3):   # broad leaves round a glowing heart
        rr = random.Random(1200 + v); m = M()
        for k in range(8): blade(m, (0, 0, 0), k * TAU / 8 + rr.uniform(-0.2, 0.2), rr.uniform(0.45, 0.62), rr.uniform(0.10, 0.14), rr.uniform(0.7, 1.15), rr.uniform(1.2, 1.9), mix(G1, G2, rr.random()), tint=0.45)
        for k in range(4): blade(m, (0, 0, 0.02), k * TAU / 4 + 0.5, 0.36, 0.06, 1.35, 0.5, mix(G2, (0.7, 0.8, 0.4), 0.4), n=2, tint=0.8, glow=0.5)
        finish(m, "Plant_1_" + "abc"[v], 70, ao=0.5, recalc=False)
        m = M()   # rosette of fat pointed leaves, tips light up
        for r in range(2):
            for k in range(7): blade(m, (0, 0, 0.01), (k + r * 0.5) * TAU / 7 + rr.uniform(-0.1, 0.1), 0.42 - r * 0.12, 0.075, 0.35 + r * 0.55, -0.4, mix(G3, G2, rr.random() * 0.5), n=3, fold=0.5, tint=0.7, glow=0.55)
        finish(m, "Plant_7_" + "abc"[v], 70, ao=0.6, recalc=False)
        m = M()   # pitcher stalks: tall stems ending in small lit cups
        for k in range(5):
            a = rr.random() * TAU; h = rr.uniform(0.35, 0.7); q = [(math.cos(a) * h * 0.35 * t * t, math.sin(a) * h * 0.35 * t * t, h * t) for t in (0, 0.5, 1)]
            vs, fs = tube(q, [0.018, 0.014, 0.012], 4); m.add(vs, fs, G3)
            vs, fs = revolve([(0.012, 0), (0.05, 0.05), (0.045, 0.12), (0.075, 0.15), (0.03, 0.11)], 6); m.add([Vector(q[2]) + Vector(p) for p in vs], fs, (0.62, 0.6, 0.45), lambda i, p: 0.9 if i >= 18 else 0.25, 1.0)
        for k in range(5): blade(m, (0, 0, 0), k * TAU / 5, 0.3, 0.05, 0.6, 1.2, G1, n=2)
        finish(m, "Plant_2_" + "abc"[v], 60, ao=0.4, recalc=False)
        for nm, nf, spread in (("Fern_1", 7, 0.95), ("Fern_2", 5, 1.25)):   # fronds with leaflets both sides
            m = M()
            for k in range(nf):
                a = k * TAU / nf + rr.uniform(-0.25, 0.25); L = rr.uniform(0.6, 0.85); pit = spread; x = y = 0.0; z = 0.0; seg = 7
                for i in range(seg):
                    nx, ny, nz = x + math.cos(a) * math.cos(pit) * L / seg, y + math.sin(a) * math.cos(pit) * L / seg, z + math.sin(pit) * L / seg
                    w = L * 0.24 * math.sin(math.pi * (0.2 + 0.78 * i / seg)); c = mix(G1, G2, i / seg + rr.uniform(-0.1, 0.1))
                    for s in (-1, 1):
                        tip = (nx - math.sin(a) * s * w, ny + math.cos(a) * s * w, nz - w * 0.25)
                        f = [(0, 1, 2)]; pv = [(x, y, z), (nx, ny, nz), tip]
                        m.add(pv, f + [(2, 1, 0)], lambda i2, p, c=c: mix(c, (0.8, 0.9, 0.5), 0.2) if i2 == 2 else mix(c, (0.05, 0.07, 0.03), 0.3), 0.0, 0.35)
                    x, y, z = nx, ny, nz; pit -= 1.9 / seg
            finish(m, "%s_%s" % (nm, "abc"[v]), 80, ao=0.3, recalc=False)
        for n, r in ((1, 0.5), (2, 0.4), (3, 0.6)):   # little heaps of broken stone with moss
            m = M(); q = random.Random(1300 + v * 3 + n)
            for k in range(3 + n % 2):
                s = r * (1.0 if k == 0 else q.uniform(0.3, 0.55)); a = q.random() * TAU; d = 0 if k == 0 else r * 1.1; pts = []
                for _ in range(9):
                    p = Vector((q.gauss(0, 1), q.gauss(0, 1), q.gauss(0, 1))).normalized(); pts.append((p.x * s * 1.2 + math.cos(a) * d, p.y * s + math.sin(a) * d, p.z * s * 0.75 + s * 0.45))
                vs, fs = hull(pts, s * 0.1); c = q.choice([(0.44, 0.39, 0.33), (0.36, 0.34, 0.32), (0.48, 0.41, 0.31)])
                m.add(vs, fs, lambda i, p, c=c, s=s: mix(c, (0.22, 0.32, 0.10), sstep(0.55, 0.9, p.z / s * 0.75 + n3(p, 4, 3) * 0.4)))
            finish(m, "Pebble_Round_%d_%s" % (n, "abc"[v]), 35)
        m = M()   # grass
        for k in range(8): blade(m, (rr.uniform(-0.05, 0.05), rr.uniform(-0.05, 0.05), 0), k * TAU / 8 + rr.uniform(-0.3, 0.3), rr.uniform(0.3, 0.52), 0.017, rr.uniform(1.05, 1.4), rr.uniform(0.5, 1.3), (0.62, 0.66, 0.5), n=2, fold=0.0, both=False)
        finish(m, "GrassTuft_" + "abc"[v], 80, ao=0, recalc=False)
        m = M()   # coral finger: forked, 1 tall
        def arm(p, d, L, r, dep):
            q = [Vector(p)]; dd = Vector(d).normalized()
            for i in range(3): dd = (dd + Vector((rr.uniform(-0.2, 0.2), rr.uniform(-0.2, 0.2), 0.12))).normalized(); q.append(q[-1] + dd * L / 3)
            vs, fs = tube(q, [r, r * 0.85, r * 0.75, r * 0.6 if dep else r * 0.45], 6); m.add(vs, fs, lambda i, p: mix((0.45, 0.36, 0.32), (1.0, 0.92, 0.85), clamp(p.z)), lambda i, p: sstep(0.35, 0.95, p.z), 1.0)
            if dep:
                for s in range(2): a = rr.random() * TAU; arm(q[2 + s % 2], dd + Vector((math.cos(a), math.sin(a), 0)) * 0.6, L * 0.55, r * 0.62, dep - 1)
        arm((0, 0, -0.03), (0, 0, 1), 0.72, 0.085, 1); finish(m, "Coral_" + "abc"[v], 70, ao=0.5, fit=((0.5, 0.5, 1.0), 0.0))
        m = M()   # puffball with a puckered mouth, radius 1, centred
        sq = 0.8 + v * 0.06; pr = [(math.sin(t) * (1 + 0.04 * math.sin(t * 5)), -math.cos(t) * sq) for t in (0.35, 0.8, 1.25, 1.7, 2.15, 2.55, 2.85)] + [(0.16, sq * 1.04), (0.08, sq * 0.82)]
        vs, fs = revolve(pr, 12, lambda k, i: 1 + 0.03 * math.sin(k * 2.1 + i + v)); m.add(vs, fs, lambda i, p: mix((0.7, 0.62, 0.55), (1, 0.97, 0.9), sstep(-0.6, 0.6, p.z)) if (i * 7 + i // 12) % 9 else (0.6, 0.5, 0.45), lambda i, p: 0.35 + 0.65 * sstep(-0.7, 0.5, p.z), 1.0)
        finish(m, "Puffball_" + "abc"[v], 80, ao=0.5)
        m = M()   # tiny cap on a thin stem, 1 tall, cap radius 0.45
        vs, fs = revolve([(0.10, 0), (0.07, 0.4), (0.06, 0.8)], 5); m.add(vs, fs, (0.86, 0.82, 0.7), 0.05, 0.1)
        vs, fs = revolve([(0.08, 0.72), (0.43, 0.66), (0.45, 0.74), (0.3, 0.92), (0.1, 1.0)], 8); m.add(vs, fs, lambda i, p: (0.95, 0.9, 0.8) if i > 7 else (0.6, 0.5, 0.4), 0.8, 1.0)
        finish(m, "TinyCap_" + "abc"[v], 60, ao=0.4)
    export("ground")

# ---------------- Four landmarks, one high on each outer wall ----------------
def oshelf(m, pos, *a):
    """A bracket growing out along -y instead"""
    t = M(); shelf(t, (0, 0, 0), *a); m.join(t, Matrix.Translation(Vector(pos)) @ Matrix.Rotation(math.pi, 4, "Z"))

def landmarks():
    # all: x along the wall, -y out of the wall, 0 = middle of the wall's face
    BONE = (0.80, 0.74, 0.60); m = M(); rr = random.Random(1400)   # the great worm: skull, spine and ribs half in the rock, 34 m
    sp = [Vector((-14 + 28 * t, -0.6 - 1.2 * math.sin(t * math.pi), 3.4 * math.sin(t * 5.4) * (1 - 0.35 * t))) for t in [i / 26 for i in range(27)]]
    for i in range(len(sp) - 1):
        a, b = sp[i], sp[i + 1]; d = (b - a).normalized(); k = i / 26; r = lerp(0.85, 0.3, k); q = d.to_track_quat('Z', 'Y').to_matrix().to_4x4()
        vs, fs = revolve([(r * 0.6, -0.45), (r, -0.34), (r * 0.72, 0), (r, 0.34), (r * 0.6, 0.45)], 8); m.add(vs, fs, lambda i2, p: mix(BONE, (0.42, 0.34, 0.24), clamp(0.35 + n3(p, 1.5, 3))), xf=Matrix.Translation((a + b) / 2) @ q)
        vs, fs = hull([Vector((x * 0.13, y, z)) for x in (-1, 1) for y, z in ((-r * 0.6, -0.3), (-r * 0.6, 0.3), (-r * 1.9, 0.25))], 0.03); m.add(vs, fs, BONE, xf=Matrix.Translation((a + b) / 2))
        if 1 < i < 21 and i % 2 == 0:   # a pair of ribs, some snapped off
            up = d.cross(Vector((0, -1, 0))).normalized(); L = 4.6 * math.sin(math.pi * (0.18 + 0.72 * k))
            for s in (-1, 1):
                cut = rr.choice([1.0, 1.0, 0.9, 0.55]); pts = [(a + b) / 2 + up * s * (0.4 + L * math.sin(t * 1.75) ) + Vector((0, -2.6 * math.sin(t * 2.4), 0)) + d * t * 0.9 for t in [j / 7 * cut for j in range(8)]]
                vs, fs = tube(pts, [0.27, 0.25, 0.24, 0.22, 0.2, 0.17, 0.13, 0.07 if cut == 1 else 0.13], 7); m.add(vs, fs, lambda i2, p: mix(BONE, (0.40, 0.33, 0.22), clamp(0.3 + n3(p, 0.9, 5))))
    O = Vector((-16.6, -1.9, 0.0))   # skull, jaw open
    vs, fs = blob(3, (3.1, 1.9, 1.75), 0.10, 0.7, 4); m.add([Vector((p.x * (1.25 if p.x < 0 else 0.9), p.y, p.z * (0.62 if p.x < -0.8 else 1.0) + 0.7)) + O for p in vs], fs, lambda i, p: mix(BONE, (0.45, 0.36, 0.25), clamp(0.3 + n3(p, 0.8, 9))))
    jaw = [O + Vector((x, y, z)) for x, y, z in ((1.6, -1.2, -0.5), (1.6, 1.2, -0.5), (1.4, -1.0, -1.5), (1.4, 1.0, -1.5), (-3.2, -0.55, -2.4), (-3.2, 0.55, -2.4), (-3.3, -0.4, -2.9), (-3.3, 0.4, -2.9))]
    vs, fs = hull(jaw, 0.15); m.add(vs, fs, mix(BONE, (0.4, 0.3, 0.2), 0.3))
    for k in range(7):
        for z0, dz, xx in ((0.05, -0.85, -3.4 + k * 0.62), (-2.2 + k * 0.22, 0.75, -3.0 + k * 0.6)):
            vs, fs = revolve([(0.16, 0), (0.1, dz * 0.55), (0.01, dz)], 5); m.add([O + Vector((xx, -1.25 + 0.05 * k * 0, z0)) + Vector(p) for p in vs], fs, (0.92, 0.87, 0.74))
    for e, r in ((Vector((0.1, -1.62, 1.15)), 0.62), (Vector((-3.0, -1.0, 0.95)), 0.26)):
        vs, fs = blob(2, (r, r * 0.5, r * 0.8), 0.05, 1, 2); m.add([O + e + p for p in vs], fs, (0.55, 1.0, 0.5), 1.0, 1.0)
    for k in range(16): p = sp[rr.randint(2, 24)] + Vector((rr.uniform(-1, 1), -0.9, rr.uniform(0.2, 0.9))); oshelf(m, p, rr.uniform(0.5, 1.2), rr.uniform(0.5, 0.9), 0.16, k, (0.7, 0.75, 0.5), 7, 1.0, 0.8)
    finish(m, "Fossil", 42, ao=0.7, reach=1.5, ground=False)
    m = M(); rr = random.Random(1410)   # the mother bracket: stacked shelves up to 12 m wide
    for x, z, w, d in ((0, 0, 12, 5.0), (-3.6, 3.6, 8.5, 4.2), (4.0, 4.6, 7.5, 3.8), (0.4, 7.4, 6.5, 3.4), (-5.6, -2.6, 5.0, 3.0), (5.8, -2.0, 4.5, 2.8), (1.0, 10.2, 4.0, 2.4), (-8.5, 1.4, 3.2, 2.0), (8.6, 2.2, 3.0, 1.8)):
        oshelf(m, Vector((x, 0.2, z)), w, d, 0.55 + w * 0.05, int(x * 10 + z), (0.88, 0.46, 0.18), 22, 1.0, 0.85)
        for k in range(int(w * 1.3)):   # drops hanging under the rim
            a = rr.uniform(-1.2, 1.2); q = Vector((x + math.sin(a) * w * 0.42, -math.cos(a) * d * 0.8, z - 0.1)); L = rr.uniform(0.5, 2.2)
            vs, fs = tube([q, q - Vector((0, 0, L))], [0.03, 0.015], 4); m.add(vs, fs, (0.5, 0.35, 0.22)); vs, fs = blob(1, (0.12, 0.12, 0.2), 0, 1, 0); m.add([q - Vector((0, 0, L)) + p for p in vs], fs, (1, 0.8, 0.5), 1.0, 1.0)
    finish(m, "Mother", 50, ao=0.8, reach=2.5, ground=False)
    m = M(); rr = random.Random(1420)   # the geode: a cracked rock mouth full of crystals, 13 x 10 m
    for k in range(26):
        a = k * TAU / 26; c = Vector((math.cos(a) * 6.0, -0.5, math.sin(a) * 4.6)); s = rr.uniform(0.9, 1.7)
        vs, fs = hull([c + Vector((rr.uniform(-s, s), rr.uniform(-1.6, 0.8), rr.uniform(-s, s))) for _ in range(14)], 0.07); m.add(vs, fs, lambda i, p: mix((0.34, 0.29, 0.26), (0.5, 0.42, 0.36), clamp(0.5 + n3(p, 0.8, 2))))
    vs, fs = blob(3, (5.6, 0.5, 4.2), 0.06, 0.6, 3); m.add(vs, fs, (0.35, 0.2, 0.5), 0.25, 1.0)
    for k in range(120):
        a = rr.random() * TAU; q = math.sqrt(rr.random()); c = Vector((math.cos(a) * 5.3 * q, -0.2, math.sin(a) * 4.0 * q)); L = rr.uniform(0.9, 2.2) * (1.35 - 0.5 * q) * (1.5 if rr.random() < 0.12 else 1); r = L * rr.uniform(0.13, 0.19)
        d = Vector((-math.cos(a) * q * 0.55 + rr.uniform(-0.25, 0.25), -1, -math.sin(a) * q * 0.55 + rr.uniform(-0.25, 0.25))).normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
        vs, fs = revolve([(r * 0.8, 0), (r, L * 0.7), (0.01, L)], 6); m.add(vs, fs, lambda i, p: (0.45, 0.4, 0.5) if i < 6 else (0.8, 0.75, 0.85) if i < 12 else (1, 1, 1), lambda i, p: 0.15 if i < 6 else 0.45 if i < 12 else 1.0, 1.0, xf=Matrix.Translation(c) @ d)
    finish(m, "Geode", 25, ao=0.6, reach=1.5, ground=False)
    m = M(); rr = random.Random(1430)   # the spring: a rock lip with roots, the water itself is a moving sheet in the game
    for k in range(20):
        x = rr.uniform(-5, 5); s = rr.uniform(0.8, 1.6); c = Vector((x, -0.6, 1.4 + rr.uniform(-0.3, 0.3) + abs(x) * 0.18) if k < 11 else (math.copysign(rr.uniform(3.7, 5.2), x), -0.5, -rr.uniform(0, 12)))
        vs, fs = hull([c + Vector((rr.uniform(-s, s) * 1.2, rr.uniform(-1.7, 0.6), rr.uniform(-s, s) * 0.7)) for _ in range(14)], 0.08); m.add(vs, fs, lambda i, p: mix((0.36, 0.34, 0.32), (0.18, 0.32, 0.14), sstep(0.1, 0.5, n3(p, 0.7, 4) + 0.2)))
    for k in range(12): x = rr.choice([-1, 1]) * rr.uniform(3.0, 5.5); L = rr.uniform(4, 10); pts = [Vector((x + math.sin(i * 0.9 + k) * 0.25, -1.3 - 0.1 * i, 1.5 - L * i / 7)) for i in range(8)]; vs, fs = tube(pts, [0.13 * (1 - 0.1 * i) for i in range(8)], 5); m.add(vs, fs, (0.36, 0.27, 0.18))
    for k in range(9): oshelf(m, Vector((rr.choice([-1, 1]) * rr.uniform(3.6, 5.6), -0.9, rr.uniform(-10, 1.5))), rr.uniform(1.0, 2.2), rr.uniform(0.8, 1.5), 0.25, k, (0.6, 0.8, 0.85), 9, 1.0, 0.8)
    finish(m, "Spring", 35, ao=0.7, reach=1.5, ground=False)
    export("landmarks")

bpy.ops.wm.read_factory_settings(use_empty=True)
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for k, fn in (("shrooms", shrooms), ("rocks", rocks), ("ruins", ruins), ("props", props), ("trees", trees), ("ground", ground), ("landmarks", landmarks)):
    if not args or k in args: fn()
