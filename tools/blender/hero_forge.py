"""What the seven heroes are made with (hero_<name>.py), 2026-12-27: a body with real mass under clothes that are cut
from it, worn in layers, painted by Blender's shader nodes and baked into three pictures per hero.

Metres, Z up, facing -Y (Godot +Z), arms straight out: the rest pose of models/heroes/Superhero_*.glb, whose bones and
clips the game uses. Face and hands are the ones of that model (or models/heroes/rot/<hero>.glb), the rest is made here.
Out: models/heroes/forged/<hero>.glb (one skinned mesh) and textures/heroes/<hero>_color, _normal and
_mask (red: glow, green: how rough, blue: how much of a metal).
Run:  blender -b -P tools/blender/hero_sellsword.py -- [size=1024] [samples=8]"""
import bpy, bmesh, sys, os, math, random, time
from mathutils import Vector, Matrix, Quaternion, Euler, noise
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree
from mathutils.geometry import convex_hull_2d
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
_src = open(os.path.join(HERE, "boss_carve.py"), encoding="utf-8").read()
exec(compile("class N:" + _src.split("class N:")[1].split("def paint_rock")[0], "nodes", "exec"))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
HEROES = os.path.join(HERE, "..", "..", "models", "heroes")
PICS = os.path.join(HERE, "..", "..", "textures", "heroes")
V = Vector; TAU = math.tau
def opt(k, d):
    for a in ARGS:
        if a.startswith(k + "="): return type(d)(a.split("=", 1)[1])
    return d
def clamp(x, a=0.0, b=1.0): return max(a, min(b, x))
def lerp(a, b, t): return a + (b - a) * t
def sstep(a, b, x): x = clamp((x - a) / (b - a)); return x * x * (3 - 2 * x)
def bump(x, c, w): return math.exp(-((x - c) / w) ** 2)
def T(p): return Matrix.Translation(V(p))
def aim(p, d, spin=0.0): return T(p) @ V((0, 0, 1)).rotation_difference(V(d).normalized()).to_matrix().to_4x4() @ Matrix.Rotation(spin, 4, 'Z')
def hexc(h): h = h.lstrip("#"); return tuple(((int(h[i:i + 2], 16) / 255 + 0.055) / 1.055) ** 2.4 if int(h[i:i + 2], 16) > 10 else int(h[i:i + 2], 16) / 3295 for i in (0, 2, 4))
def spline(pts, n, closed=False):
    pts = [V(p) for p in pts]; m = len(pts) if closed else len(pts) - 1; out = []
    g = (lambda i: pts[i % len(pts)]) if closed else (lambda i: pts[max(0, min(len(pts) - 1, i))])
    for i in range(n + (0 if closed else 1)):
        t = i / n * m; k = min(int(t), m - 1); f = t - k; a, b, c, d = g(k - 1), g(k), g(k + 1), g(k + 2)
        out.append(0.5 * (2 * b + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return out
def ico(r, sub=2, sq=(1, 1, 1)):
    bm = bmesh.new(); bmesh.ops.create_icosphere(bm, subdivisions=sub, radius=1.0)
    vs = [V((v.co.x * r * sq[0], v.co.y * r * sq[1], v.co.z * r * sq[2])) for v in bm.verts]; fs = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return vs, fs
def fast(ob_fn):
    ob = ob_fn; ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); g = ev.to_mesh()
    r = [v.co.copy() for v in g.vertices], [tuple(f.vertices) for f in g.polygons]; ev.to_mesh_clear(); bpy.data.objects.remove(ob); return r
def as_ob(vs, fs, fix=False):
    me = bpy.data.meshes.new("x"); me.from_pydata([tuple(p) for p in vs], [], fs)
    if fix: bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("x", me); bpy.context.collection.objects.link(ob); return ob
def thin(vs, fs, share):
    if share >= 1.0: return vs, fs
    ob = as_ob(vs, fs); d = ob.modifiers.new("d", 'DECIMATE'); d.ratio = share; return fast(ob)
def normals(vs, fs):
    n = [V((0, 0, 0)) for _ in vs]
    for f in fs:
        a = (vs[f[1]] - vs[f[0]]).cross(vs[f[2]] - vs[f[0]])
        if len(f) == 4: a += (vs[f[2]] - vs[f[0]]).cross(vs[f[3]] - vs[f[0]])
        for i in f: n[i] += a
    return [x.normalized() if x.length > 0 else V((0, 0, 1)) for x in n]
def loops(vs, fs):
    """the open edges, as rings of numbers in order"""
    e = {}
    for f in fs:
        for a, b in zip(f, f[1:] + f[:1]):
            if (b, a) in e: del e[(b, a)]
            else: e[(a, b)] = 1
    nx = {}
    for a, b in e: nx.setdefault(a, []).append(b)
    out = []
    while nx:
        s = next(iter(nx)); r = [s]; c = s
        while c in nx:
            d = nx[c].pop()
            if not nx[c]: del nx[c]
            if d == s: break
            r.append(d); c = d
        if len(r) > 5: out.append(r)
    return out

class Skin:
    """a surface that knows its bones"""
    def __init__(s, vs, fs, ws):
        s.v, s.f, s.w = vs, fs, ws; s.kd = KDTree(len(vs))
        for i, p in enumerate(vs): s.kd.insert(p, i)
        s.kd.balance(); s.tree = BVHTree.FromPolygons(vs, fs)
    def at(s, p, k=4):
        o = {}; t = 0.0
        for _, i, d in s.kd.find_n(p, k):
            q = 1.0 / (d + 0.004) ** 2; t += q
            for b, x in s.w[i].items(): o[b] = o.get(b, 0.0) + x * q
        return {b: x / t for b, x in o.items()}

class Hero:
    def __init__(s, name, base="Superhero_Male", face=None):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        s.name = name; s.z = SIZES[base]; s.parts = []; s.eyes = (1, .3, .6); s.mats = []; s.rr = random.Random(5); s.t0 = time.time()
        bpy.ops.import_scene.gltf(filepath=os.path.join(HEROES, base + ".glb"))
        s.arm = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
        s.b = {b.name: s.arm.matrix_world @ b.head_local for b in s.arm.data.bones}
        s.head = []; ob = max((o for o in bpy.data.objects if o.type == 'MESH'), key=lambda o: len(o.data.polygons)); vs, fs, ws, uv, mt = s._read(ob)
        s.body = Skin(vs, fs, ws); s.pics = {}
        s._keep = []
        if face: [bpy.data.objects.remove(o) for o in list(bpy.data.objects) if o.type == 'MESH']; bpy.ops.import_scene.gltf(filepath=os.path.join(HEROES, face + ".glb"))
        for o in [o for o in bpy.data.objects if o.type == 'MESH' and "Ico" not in o.name]: s._keep.append(s._read(o))
        for o in list(bpy.data.objects):
            if o is not s.arm: bpy.data.objects.remove(o)
        s.under = s.body
    def _read(s, o):
        me = o.data; mw = o.matrix_world; g = [x.name for x in o.vertex_groups]; u = me.uv_layers.active.data if me.uv_layers.active else None
        # (split corners are put back together, or the skin would have cracks)
        vs = [mw @ v.co for v in me.vertices]; ws = [{g[x.group]: x.weight for x in v.groups if x.weight > 0.001} for v in me.vertices]; key = {}; to = []
        nv, nw = [], []
        for p, w in zip(vs, ws):
            k = (round(p.x, 5), round(p.y, 5), round(p.z, 5))
            if k not in key: key[k] = len(nv); nv.append(p); nw.append(w)
            to.append(key[k])
        fs, uv, mt = [], [], []
        for p in me.polygons:
            f = tuple(to[i] for i in p.vertices)
            if len(set(f)) < 3: continue
            fs.append(f); uv.append([tuple(u[l].uv) for l in p.loop_indices] if u else None); mt.append(me.materials[p.material_index] if me.materials else None)
        return nv, fs, nw, uv, mt
    # ---- the pile of parts
    def add(s, vs, fs, mat, w, tint=(1, 1, 1), t=0.0, uv=None, soft=True):
        """w: a bone, {bone: share}, a Skin (nearest) or a function(position); tint, t: a value or function(index, position)"""
        if mat not in s.mats: s.mats.append(mat)
        vs = [V(p) for p in vs]
        W = [{w: 1.0}] * len(vs) if isinstance(w, str) else [w] * len(vs) if isinstance(w, dict) else [w.at(p) for p in vs] if isinstance(w, Skin) else w if isinstance(w, list) else [w(p) for p in vs]
        s.parts.append(dict(v=vs, y=[0.0] * len(vs), f=fs, m=mat, w=W, c=[tint(i, p) for i, p in enumerate(vs)] if callable(tint) else [tint] * len(vs), t=[t(i, p) for i, p in enumerate(vs)] if callable(t) else [t] * len(vs), uv=uv, soft=soft))
        return s.parts[-1]
    def flesh_from(s, which, mat_of, move=None, tint=(1, 1, 1), hair=None):
        """faces of the ready-made model: which(centre, material name) -> bool, mat_of(material name) -> what it is painted as"""
        for vs, fs, ws, uv, mt in s._keep:
            by = {}
            for f, u, m in zip(fs, uv, mt):
                c = sum((vs[i] for i in f), V()) / len(f); nm = m.name if m else ""
                if which(c, nm): by.setdefault(m, []).append((f, u))
            for m, q in by.items():
                im = next((n.image for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and any(l.to_socket.name == "Base Color" or l.to_node.type in ("MIX", "MIX_RGB", "VERTEX_COLOR") for l in n.outputs[0].links)), None) if m else None
                kind = mat_of(m.name if m else ""); name = "tex:" + kind + ":" + (m.name if m else "")
                if im: s.pics[name] = im
                used = sorted({i for f, _ in q for i in f}); ix = {i: k for k, i in enumerate(used)}
                if hair and "hair" in m.name.lower() and im: tt = hair
                else: tt = tint
                if not im and m and kind == "eye": s.add([vs[i] for i in used], [tuple(ix[i] for i in f) for f, _ in q], "glow", [ws[i] for i in used], s.eyes); continue
                if not im and m:   # (a plain colour: painted hair)
                    kind = "fur"; bs = next((n for n in m.node_tree.nodes if n.type == 'BSDF_PRINCIPLED'), None); print("  plain", m.name, tuple(round(x, 2) for x in bs.inputs[0].default_value[:3]))
                    s.add([move(vs[i]) if move else vs[i] for i in used], [tuple(ix[i] for i in f) for f, _ in q], kind, [ws[i] for i in used], hair or tuple(bs.inputs[0].default_value[:3]), 0.6); continue
                s.add([move(vs[i]) if move else vs[i] for i in used], [tuple(ix[i] for i in f) for f, _ in q], name if im else kind, [ws[i] for i in used], tt, 0.0, [u for _, u in q])
    # ---- the body under the clothes
    def grow(s, move, meat=(), voxel=0.012, smooth=4, blur=5):
        """move(position, bones) -> position for the ready-made body; meat: [(middle, sizes, turn or None, bones)] melted onto it"""
        vs = [move(p, w) for p, w in zip(s.body.v, s.body.w)]; fs = [tuple(f) for f in s.body.f]; ws = list(s.body.w)
        for at, size, rot, w in meat:
            a, b = ico(1.0, 3, size); k = len(vs); m = Euler(rot).to_matrix() if rot else None
            vs += [V(at) + (m @ p if m else p) for p in a]; fs += [tuple(k + i for i in f) for f in b]; ws += [{w: 1.0} if isinstance(w, str) else w] * len(a)
        src = Skin(vs, fs, ws); ob = as_ob(vs, fs, True); a = ob.modifiers.new("r", 'REMESH'); a.mode = 'VOXEL'; a.voxel_size = voxel
        c = ob.modifiers.new("s", 'SMOOTH'); c.iterations = smooth; c.factor = 0.5; P, F = fast(ob)
        W = [src.at(p, 8) for p in P]; nb = [[] for _ in P]
        for f in F:
            for a_, b_ in zip(f, f[1:] + f[:1]): nb[a_].append(b_)
        for _ in range(blur):
            n = []
            for i, o in enumerate(W):
                q = {k: x * 0.5 for k, x in o.items()}; e = 0.5 / max(1, len(nb[i]))
                for j in nb[i]:
                    for k, x in W[j].items(): q[k] = q.get(k, 0.0) + x * e
                n.append(q)
            W = n
        s.under = Skin(P, F, W); print("  body %d faces, %.0f s" % (len(F), time.time() - s.t0), flush=True); return s.under
    def lump(s, meat, voxel=0.010, smooth=6):
        """a shape of its own out of ellipsoids [(middle, sizes, turn or None)], to cut a hood or a helmet from"""
        vs, fs = [], []
        for at, size, rot in meat:
            a, b = ico(1.0, 3, size); k = len(vs); m = Euler(rot).to_matrix() if rot else None; vs += [V(at) + (m @ p if m else p) for p in a]; fs += [tuple(k + i for i in f) for f in b]
        ob = as_ob(vs, fs, True); a = ob.modifiers.new("r", 'REMESH'); a.mode = 'VOXEL'; a.voxel_size = voxel; c = ob.modifiers.new("s", 'SMOOTH'); c.iterations = smooth; c.factor = 0.5
        P, F = fast(ob); return Skin(P, F, [{"Head": 1.0}] * len(P))
    def hands(s, x, mat, tint, off=0.0025):
        """gloves: the ready-made hands from x on, a little thicker"""
        n = normals(s.body.v, s.body.f); f = [q for q in s.body.f if abs(sum(s.body.v[i].x for i in q) / len(q)) > x]; u = sorted({i for q in f for i in q}); ix = {i: k for k, i in enumerate(u)}
        s.add([s.body.v[i] + n[i] * off for i in u], [tuple(ix[i] for i in q) for q in f], mat, [s.body.w[i] for i in u], tint)
    # ---- cut from it
    def cut(s, planes, keep=None, src=None):
        """a piece of the skin: planes = [(point, way that is cut off)]"""
        src = src or s.under; bm = bmesh.new(); vv = [bm.verts.new(p) for p in src.v]
        for f in src.f:
            if keep is None or keep(sum((src.v[i] for i in f), V()) / len(f)):
                try: bm.faces.new([vv[i] for i in f])
                except ValueError: pass
        for p, n in planes: bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=0.0004, plane_co=V(p), plane_no=V(n).normalized(), clear_outer=True)
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS'); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=0.001)
        bm.verts.index_update(); vs = [v.co.copy() for v in bm.verts]; fs = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free(); return vs, fs
    def coat(s, planes, off, mat, w=None, tint=(1, 1, 1), t=0.0, keep=None, smooth=6, hem=0.012, rim=None, share=0.35, fold=None, src=None, taut=0, stay=True, inside=None):
        """cloth or metal over a piece of the body. off: how far out (a value or function(position)); fold(position, normal) -> more;
        hem: how thick its edge is; rim: (radius, material, tint) a border along its edges; taut: rounds of pulling it straight over dents"""
        vs, fs = s.cut(planes, keep, src); skin = s.under; edge = {i for r in loops(vs, fs) for i in r}; nb = [set() for _ in vs]
        for f in fs:
            for a, b in zip(f, f[1:] + f[:1]): nb[a].add(b); nb[b].add(a)
        def relax(P, n, out=None):
            for _ in range(n):
                Q = []
                for i, p in enumerate(P):
                    q = [j for j in nb[i] if j in edge] if i in edge else list(nb[i])
                    if not q or (i in edge and stay and out is None): Q.append(p); continue
                    m = p.lerp(sum((P[j] for j in q), V()) / len(q), 0.5)
                    if out is not None:   # (only ever outwards)
                        d = (m - p).dot(out[i]); m = p + (m - p if d > 0 else (m - p) - out[i] * d)
                    Q.append(m)
                P = Q
            return P
        N_ = normals(vs, fs)
        for _ in range(6): N_ = [(n + sum((N_[j] for j in nb[i]), V())).normalized() for i, n in enumerate(N_)]
        W0 = [skin.at(p) for p in vs] if w is None else None
        P = [p + n * (off(p) if callable(off) else off) for p, n in zip(vs, N_)]; P = relax(P, taut, N_); P = relax(P, smooth)
        if fold: N2 = normals(P, fs); P = [p + n * fold(p, n) for p, n in zip(P, N2)]
        rest = Skin(P, fs, W0) if W0 else None; P, F = thin(P, fs, share); N3 = normals(P, F); wt = rest if rest else w; rs = loops(P, F); n0 = len(P)
        if hem:
            P = list(P); F = list(F)
            for r in rs:
                k = len(P); P += [P[i] - N3[i] * hem for i in r]
                for a in range(len(r)): b = (a + 1) % len(r); F.append((r[b], r[a], k + a, k + b))
        s.add(P, F, mat, wt, tint, t); out = s.parts[-1]; out["way"] = True   # (faces the right way as it is)
        if inside:   # (what is seen looking into it)
            s.add([p - n * hem for p, n in zip(P[:n0], N3)], [tuple(reversed(f)) for f in F if max(f) < n0], "black", wt, inside)["way"] = True
        if rim:
            for r in rs:
                L = sum((P[r[i]] - P[r[i - 1]]).length for i in range(len(r))); n = max(12, int(L / max(rim[0] * 3.0, 0.017))); q = s.even([P[i] for i in r], n, True)
                s.tube(q, rim[0], rim[1], wt, rim[2] if len(rim) > 2 else (1, 1, 1), closed=True, seg=5)
        return out
    def even(s, pts, n, closed=False):
        """n points the same distance apart along pts, a little smoothed"""
        p = list(pts) + ([pts[0]] if closed else []); d = [0.0]
        for a, b in zip(p, p[1:]): d.append(d[-1] + (b - a).length)
        out = []; k = 0
        for i in range(n):
            x = d[-1] * i / (n if closed else n - 1)
            while k < len(p) - 2 and d[k + 1] < x: k += 1
            out.append(p[k].lerp(p[k + 1], clamp((x - d[k]) / max(d[k + 1] - d[k], 1e-9))))
        for _ in range(2): out = [(out[i - 1] + out[i] * 2 + out[(i + 1) % n]) / 4 if closed or 0 < i < n - 1 else out[i] for i in range(n)]
        return out
    def tube(s, pts, r, mat, w, tint=(1, 1, 1), t=0.0, seg=7, closed=False, flat=1.0, up=None, cap=True):
        """r: a value or list. flat < 1: pressed flat (along `up`)"""
        n = len(pts); R = r if isinstance(r, (list, tuple)) else [r] * n; vs, fs = [], []; u = None; pts = [V(p) for p in pts]
        for i, p in enumerate(pts):
            d = (pts[(i + 1) % n] - pts[i - 1]) if closed else pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]; d = d.normalized() if d.length > 0 else V((0, 0, 1))
            g = up(p) if callable(up) else V(up) if up else u if u else d.orthogonal(); u = (g - d * g.dot(d)); u = u.normalized() if u.length > 1e-5 else d.orthogonal().normalized(); v = d.cross(u)
            for k in range(seg): a = TAU * k / seg; vs.append(p + u * math.cos(a) * R[i] * flat + v * math.sin(a) * R[i])
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            for k in range(seg): l = (k + 1) % seg; fs.append((i * seg + k, i * seg + l, j * seg + l, j * seg + k))
        if not closed and cap: fs += [tuple(reversed(range(seg))), tuple((n - 1) * seg + k for k in range(seg))]
        return s.add(vs, fs, mat, w, tint, (lambda i, p: t(i // seg / max(1, n - 1))) if callable(t) else t)
    def _all(s, only=None, half=0):
        """everything so far, to lay things on. half: only what is on that side (the other leg would be in the way)"""
        if half:
            vs, fs = [], []
            for v_, f_ in [(p["v"], p["f"]) for p in s.parts] + [(s.under.v, s.under.f)]:
                k = len(vs); vs += v_; fs += [tuple(k + i for i in f) for f in f_ if all(v_[i].x * half > 0.004 for i in f)]
            return BVHTree.FromPolygons(vs, fs)
        vs, fs = [], []
        for p in s.parts:
            if only is None or p["m"] in only: k = len(vs); vs += p["v"]; fs += [tuple(k + i for i in f) for f in p["f"]]
        k = len(vs); vs += s.under.v; fs += [tuple(k + i for i in f) for f in s.under.f]; return BVHTree.FromPolygons(vs, fs)
    def strap(s, pts, width, mat="leather", thick=0.012, w=None, tint=(1, 1, 1), n=40, closed=False, lift=0.004, fit=True, tree=None):
        """a band lying on whatever is there, through pts"""
        tree = tree or s._all(); q = spline(pts, n, closed); P, N_ = [], []
        for p in q:
            h = tree.find_nearest(p) if fit else (p, None)
            nn = h[1]
            if fit:   # (from outside, so it lies on the top layer)
                c = h[0]; r = tree.ray_cast(c + nn * 0.12, -nn, 0.2); c, nn = (r[0], r[1]) if r[0] else (c, nn)
            P.append(c if fit else p); N_.append(nn if nn else V((0, -1, 0)))
        m = len(P)
        for _ in range(4):
            g = lambda L, i: L[i % m] if closed else L[max(0, min(m - 1, i))]
            N_ = [(g(N_, i - 1) + g(N_, i) * 2 + g(N_, i + 1)).normalized() for i in range(m)]
            Q = [(g(P, i - 1) + g(P, i) * 2 + g(P, i + 1)) / 4 for i in range(m)]; P = [p + N_[i] * max(0.0, (Q[i] - p).dot(N_[i])) + ((Q[i] - p) - N_[i] * (Q[i] - p).dot(N_[i])) for i, p in enumerate(P)]
        return s.band(P, N_, width, thick, lift, mat, w, tint, closed)
    def band(s, P, N_, width, thick, lift, mat, w, tint=(1, 1, 1), closed=False, t=0.0):
        m = len(P); vs, fs = [], []; h = width / 2; e = min(thick * 0.45, h * 0.3); sec = [(-h, -thick), (-h, thick - e), (-h + e, thick), (h - e, thick), (h, thick - e), (h, -thick)]; k = len(sec)
        for i in range(m):
            d = (P[(i + 1) % m] - P[i - 1]) if closed else P[min(i + 1, m - 1)] - P[max(i - 1, 0)]; d.normalize(); nn = (N_[i] - d * N_[i].dot(d)).normalized(); x = d.cross(nn)
            for a, b in sec: vs.append(P[i] + x * a + nn * (b + lift))
        for i in range(m if closed else m - 1):
            j = (i + 1) % m
            for a in range(k): b = (a + 1) % k; fs.append((i * k + a, j * k + a, j * k + b, i * k + b))
        if not closed: fs += [tuple(range(k)), tuple((m - 1) * k + a for a in reversed(range(k)))]
        s.add(vs, fs, mat, w if w is not None else s.under, tint, t); return P, N_
    def belt(s, z, width, mat="leather", thick=0.014, tint=(1, 1, 1), at=(0, 0), tilt=0.0, roll=0.0, n=56, w=None, lift=0.004, tree=None, reach=0.32):
        """goes round the waist at height z, pulled tight. at: its middle (x, y); tilt: lower in front; roll: lower at one hip"""
        tree = tree or s._all(); pts = []
        for i in range(n):
            a = TAU * i / n; d = V((math.sin(a), -math.cos(a), 0)); zz = z - tilt * math.cos(a) + roll * math.sin(a); r = 0.0
            for dz in (-width * 0.4, 0, width * 0.4):
                h = tree.ray_cast(V((at[0], at[1], zz + dz)) + d * (reach + 0.2), -d, reach + 0.2)
                if h[0]: r = max(r, (h[0] - V((at[0], at[1], zz + dz))).dot(d))
            pts.append((r * d.x, r * d.y, zz))
        hull = convex_hull_2d([V((p[0], p[1])) for p in pts]); H = [V((pts[i][0], pts[i][1], 0)) for i in hull]; P, N_ = [], []
        for i in range(n):
            a = TAU * i / n; d = V((math.sin(a), -math.cos(a), 0)); best = 0.0
            for p, q in zip(H, H[1:] + H[:1]):
                e = q - p; c = d.x * e.y - d.y * e.x
                if abs(c) > 1e-9:
                    r = (p.x * e.y - p.y * e.x) / c; u = (p.x * d.y - p.y * d.x) / c
                    if r > 0 and -1e-4 <= u <= 1.0001: best = max(best, r)
            P.append(V((at[0] + d.x * best, at[1] + d.y * best, z - tilt * math.cos(a) + roll * math.sin(a)))); N_.append(d)
        for _ in range(3): P = [(P[i - 1] + P[i] * 2 + P[(i + 1) % n]) / 4 for i in range(n)]
        N_ = [V((0, 0, 1)).cross(P[i - 1] - P[(i + 1) % n]).normalized() for i in range(n)]; N_ = [a if a.dot(p - V((at[0], at[1], p.z))) > 0 else -a for a, p in zip(N_, P)]
        return s.band(P, N_, width, thick, lift, mat, w, tint, True)
    def hoop(s, bone, k, width, mat="leather", thick=0.01, tint=(1, 1, 1), tree=None, lift=0.003, n=26, w=None, to=None, tilt=0.0):
        """round an arm or a leg: k = how far along the bone"""
        nxt = {"upperarm": "lowerarm", "lowerarm": "hand", "thigh": "calf", "calf": "foot"}; a = s.b[bone]; b = s.b[to or nxt[bone[:-2]] + bone[-2:]]; d = (b - a).normalized(); c = a.lerp(b, k); u = d.orthogonal().normalized(); v = d.cross(u); tree = tree or s._all(half=1 if a.x > 0 else -1); P, N_ = [], []
        for i in range(n):
            q = u * math.cos(TAU * i / n) + v * math.sin(TAU * i / n); r = max(((h[0] - c).dot(q) for h in (tree.ray_cast(c + d * o * width * 0.4 + q * 0.3, -q, 0.3) for o in (-1, 0, 1)) if h[0]), default=0.05); P.append(c + q * r + d * tilt * q.y); N_.append(q)
        for _ in range(3): P = [(P[i - 1] + P[i] * 2 + P[(i + 1) % n]) / 4 for i in range(n)]
        return s.band(P, N_, width, thick, lift, mat, w or bone, tint, True)
    def rivets(s, pts, r, mat, w, tint=(1, 1, 1), ns=None):
        for i, p in enumerate(pts): vs, fs = ico(r, 1); s.add([V(p) + v for v in vs], fs, mat, w, tint)
    def buckle(s, p, n, side, size, mat="brass", w="pelvis", tint=(1, 1, 1), kind="frame"):
        """side: along the belt"""
        n = V(n).normalized(); x = (V(side) - n * n.dot(V(side))).normalized(); y = n.cross(x); p = V(p) + n * 0.012; a, b = size
        if kind == "ring": s.tube([p + x * a * math.cos(TAU * i / 18) + y * b * math.sin(TAU * i / 18) for i in range(18)], min(a, b) * 0.16, mat, w, tint, closed=True, seg=6)
        elif kind == "frame":
            q = [p + x * a * i + y * b * j for i, j in ((-1, -.8), (-.8, -1), (.8, -1), (1, -.8), (1, .8), (.8, 1), (-.8, 1), (-1, .8))]; s.tube(q, min(a, b) * 0.2, mat, w, tint, closed=True, seg=6); s.tube([p - x * a * 0.9 + n * 0.004, p + x * a * 1.0 + n * 0.008], min(a, b) * 0.11, mat, w, tint, seg=6)
        else: s.plate([p + x * a * math.cos(TAU * i / 20) + y * b * math.sin(TAU * i / 20) for i in range(20)], n, 0.012, mat, w, tint, bulge=0.018)
    def plate(s, out, n, thick, mat, w, tint=(1, 1, 1), bulge=0.0, t=0.0):
        """a solid shape: its outline in space, n the way it faces, its middle pushed forward by bulge"""
        out = [V(p) for p in out]; n = V(n).normalized(); m = len(out); c = sum(out, V()) / m; vs = [p - n * thick for p in out] + list(out) + [p.lerp(c, 0.12) + n * thick * 0.6 for p in out] + [p.lerp(c, 0.55) + n * (thick * 0.6 + bulge * 0.75) for p in out] + [c + n * (thick * 0.6 + bulge)]; fs = [tuple(reversed(range(m)))]
        for r in range(3): fs += [(r * m + i, r * m + (i + 1) % m, (r + 1) * m + (i + 1) % m, (r + 1) * m + i) for i in range(m)]
        fs += [(3 * m + i, 3 * m + (i + 1) % m, 4 * m) for i in range(m)]; return s.add(vs, fs, mat, w, tint, t)
    def sheet(s, fn, nu, nv, mat, w, thick=0.01, tint=(1, 1, 1), t=0.0, rim=None, sides="uUvV", wrap=False, swing=None):
        """swing(p): how far each spot swings, in place of the usual. fn(u, v) -> position; closed at its edges. tint, t: may be functions (u, v). rim: (radius, material, tint) along `sides`"""
        P = [[V(fn(i / nu, j / nv)) for i in range(nu + 1)] for j in range(nv + 1)]; vs, uv = [], []; NN = []
        for j in range(nv + 1):
            r = []
            for i in range(nu + 1):
                a = P[j][min(i + 1, nu)] - P[j][max(i - 1, 0)]; b = P[min(j + 1, nv)][i] - P[max(j - 1, 0)][i]; x = a.cross(b); r.append(x.normalized() if x.length > 1e-10 else V((0, 0, 1)))
            NN.append(r)
        for sd in (0.5, -0.5):
            for j in range(nv + 1):
                for i in range(nu + 1): vs.append(P[j][i] + NN[j][i] * sd * thick); uv.append((i / nu, j / nv))
        a = nu + 1; k = a * (nv + 1); fs = []
        for j in range(nv):
            for i in range(nu): x = j * a + i; fs += [(x, x + 1, x + a + 1, x + a), (x + k, x + a + k, x + a + 1 + k, x + 1 + k)]
        for i in range(nu): fs.append((i, i + k, i + 1 + k, i + 1)); x = nv * a + i; fs.append((x, x + 1, x + 1 + k, x + k))
        if not wrap:
            for j in range(nv): x = j * a; fs.append((x, x + a, x + a + k, x + k)); x += nu; fs.append((x, x + k, x + a + k, x + a))
        W = [w(*uv[i], vs[i]) for i in range(len(vs))] if callable(w) and not isinstance(w, Skin) else w
        hang = sum(P[0][i].z - P[nv][i].z for i in range(nu + 1)) / (nu + 1); hang = hang * {"cloth": .30, "rag": .42, "silk": .36, "leaf": .25, "mail": .05}.get(mat, 0) if hang > .10 and thick < .02 else 0.0   # (hero_sway.gdshaderinc: how far it swings)
        s.add(vs, fs, mat, W, (lambda i, p: tint(*uv[i])) if callable(tint) else tint, (lambda i, p: t(*uv[i])) if callable(t) else t)["y"] = [swing(p) if swing else hang * uv[i][1] ** 1.7 for i, p in enumerate(vs)]
        if rim:
            for e in sides:
                L = [P[0 if e == "v" else nv][i] for i in range(nu + 1)] if e in "vV" else [P[j][0 if e == "u" else nu] for j in range(nv + 1)]
                E = [(i / nu, 0.0 if e == "v" else 1.0) for i in range(nu + 1)] if e in "vV" else [(0.0 if e == "u" else 1.0, j / nv) for j in range(nv + 1)]
                q = s.even(L, max(6, len(L))); we = [w(*E[int(i / (len(q) - 1) * (len(E) - 1))], q[i]) for i in range(len(q)) for _ in range(6)] if callable(w) and not isinstance(w, Skin) else w
                s.tube(q, rim[0], rim[1], we, rim[2] if len(rim) > 2 else (1, 1, 1), seg=6)["y"] = [hang * E[int(i / (len(q) - 1) * (len(E) - 1))][1] ** 1.7 for i in range(len(q)) for _ in range(6)]
    def dome(s, at, out, fwd, size, mat, w, arc=(1.25, 1.45), lames=3, step=0.75, thick=0.012, tint=(1, 1, 1), rim=None, flare=0.0, nu=16, nv=6, ridge=0.0):
        """a shoulder plate: a cap over `at` bulging along `out`, then lames down from it. size: (across, up, deep)"""
        o = V(out).normalized(); f = V(fwd); f = (f - o * f.dot(o)).normalized(); u = f.cross(o); at = V(at)
        def piece(v0, v1, k, shift):
            def fn(a, b):
                x = (a - 0.5) * 2 * arc[0]; y = lerp(v0, v1, b); r = k * (1 + flare * b); return at + f * math.sin(x) * math.cos(y * 0.35) * size[0] * r + o * (math.cos(x) * math.cos(y) * size[1] * r * (1 + ridge * max(0.0, 1 - abs(x) * 6))) + u * (-math.sin(y)) * size[2] * r + shift
            s.sheet(fn, nu, nv, mat, w, thick, tint, 0.0, rim)
        piece(-arc[1] * 0.75, 0.35, 1.0, V())
        for i in range(lames): piece(0.2 + i * 0.32, 0.62 + i * 0.32, 0.97 - 0.015 * i, u * -0.02 * step * (i + 1))
    def lathe(s, prof, xf, mat, w, seg=20, tint=(1, 1, 1), t=0.0, sq=(1, 1)):
        """prof: [(radius, height)] turned round"""
        vs, fs = [], []; n = len(prof)
        for r, h in prof: vs += [xf @ V((math.cos(TAU * k / seg) * r * sq[0], math.sin(TAU * k / seg) * r * sq[1], h)) for k in range(seg)]
        for i in range(n - 1): fs += [(i * seg + k, i * seg + (k + 1) % seg, (i + 1) * seg + (k + 1) % seg, (i + 1) * seg + k) for k in range(seg)]
        fs += [tuple(reversed(range(seg))), tuple((n - 1) * seg + k for k in range(seg))]; return s.add(vs, fs, mat, w, tint, (lambda i, p: t(i // seg / (n - 1))) if callable(t) else t)
    def lock(s, p, d, l, r, mat="fur", w="Head", tint=(1, 1, 1), bend=(0, 0, 0), flat=0.45, up=None, n=6, seg=6, wave=0.0):
        """a lock of hair or fur: thick near the root, a point at the end"""
        p = V(p); d = V(d).normalized(); b = V(bend); sd = d.cross(V(up) if up else V((0, 0, 1))); sd = sd.normalized() if sd.length > 1e-4 else V((1, 0, 0))
        pts = [p + d * l * k / n + b * l * (k / n) ** 2 + sd * wave * l * math.sin(k / n * 5) for k in range(n + 1)]; R = [r * (0.55 + 0.45 * math.sin(min(1, k / n * 2.2) * math.pi / 2)) * (1 - (k / n) ** 2.2) + 0.0008 for k in range(n + 1)]
        o = s.tube(pts, R, mat, w, tint, lambda k: k, seg, flat=flat, up=up); o["y"] = [(.30 if mat in ("fur", "leaf") else .15) * l * (i // seg / n) ** 1.6 if l > .05 else 0.0 for i in range(len(o["v"]))]; return o
    def tuft(s, pts, l, r, d, mat="fur", w=None, tint=(1, 1, 1), spread=0.5, seed=1, bend=(0, 0, -0.3), jit=0.35, tones=None, **k):
        """locks at pts; d(position) -> which way"""
        q = random.Random(seed)
        for p in pts:
            dd = V(d(p) if callable(d) else d).normalized() + V((q.uniform(-1, 1), q.uniform(-1, 1), q.uniform(-1, 1))) * spread; c = q.choice(tones) if tones else tint
            s.lock(p, dd, l * q.uniform(1 - jit, 1 + jit), r * q.uniform(0.8, 1.2), mat, s.under.at(V(p)) if w is None else w, c, bend, **k)
    def count(s):
        o = {}
        for p in s.parts: o[p["m"]] = o.get(p["m"], 0) + sum(len(f) - 2 for f in p["f"])
        print("  tris", {k[:14]: v for k, v in sorted(o.items(), key=lambda x: -x[1])}, "biggest", sorted((sum(len(f) - 2 for f in p["f"]), i, p["m"]) for i, p in enumerate(s.parts))[-8:])
    def blade(s, mid, wide, thick, mat="steel", tint=(1, 1, 1), back=0.25, edge=(1, 0, 0), sub=30):
        """mid: points along it; wide, thick: functions of 0..1; back: how blunt its back is (1: both edges sharp). A flat bevel meets a ridge"""
        q = spline(mid, sub); n = len(q); vs, fs = [], []; y = V((0, 1, 0)); k = 8
        for i, p in enumerate(q):
            u = i / (n - 1); d = (q[min(i + 1, n - 1)] - q[max(i - 1, 0)]).normalized(); x = y.cross(d).normalized(); x = x if x.dot(V(edge)) >= 0 else -x; w, t = wide(u), thick(u)
            for a, b in ((1, 0), (.45, 1), (0, .80), (-.45, 1), (-1, 0 if back >= 1 else .8), (-.45, -1), (0, -.80), (.45, -1)): vs.append(p + x * (a * w) + y * (b * t))
        for i in range(n - 1): fs += [(i * k + a, i * k + (a + 1) % k, (i + 1) * k + (a + 1) % k, (i + 1) * k + a) for a in range(k)]
        fs += [tuple(reversed(range(k))), tuple((n - 1) * k + a for a in range(k))]; s.add(vs, fs, mat, "Head", tint); return q
    # ---- out
    def make(s, size=2048, tris=52000, thing=0.0):
        """thing: a weapon, not a body: no bones, and this many times as large in its file"""
        s.count()
        t0 = s.t0; os.makedirs(PICS, exist_ok=True); od = os.path.join(HEROES, "forged"); os.makedirs(od, exist_ok=True); size = opt("size", size)
        v, f, fm, t, c, w, uv, soft = [], [], [], [], [], [], [], []
        for p in s.parts:
            k = len(v); v += p["v"]; f += [tuple(k + i for i in q) for q in p["f"]]; fm += [p["m"]] * len(p["f"]); t += p["t"]; c += p["c"]; w += p["w"]; uv += p["uv"] if p["uv"] else [None] * len(p["f"])
        me = bpy.data.meshes.new(s.name); me.from_pydata([tuple(p) for p in v], [], f); idx = {m: i for i, m in enumerate(s.mats)}
        way = [bool(p.get("way")) or p["m"].startswith("tex:") for p in s.parts for _ in p["f"]]; me.attributes.new("way", 'BOOLEAN', 'FACE').data.foreach_set("value", way)
        for m in s.mats: x = bpy.data.materials.new(m); x.use_nodes = True; me.materials.append(x)
        me.polygons.foreach_set("material_index", [idx[m] for m in fm])
        me.attributes.new("sway", 'FLOAT', 'POINT').data.foreach_set("value", [float(x) for p in s.parts for x in p["y"]]); me.attributes.new("t", 'FLOAT', 'POINT').data.foreach_set("value", [float(x) for x in t]); me.color_attributes.new("tint", 'FLOAT_COLOR', 'POINT').data.foreach_set("color", [y for x in c for y in (*x, 1.0)])
        sl = me.uv_layers.new(name="src").data
        for p, u in zip(me.polygons, uv):
            if u:
                for l, q in zip(p.loop_indices, u): sl[l].uv = q
        ob = bpy.data.objects.new(s.name, me); bpy.context.collection.objects.link(ob); gr = {}
        for i, o in enumerate(w):
            top = sorted(o.items(), key=lambda x: -x[1])[:4]; tt = sum(x for _, x in top) or 1.0
            for b, x in top:
                if x / tt > 0.01:
                    if b not in gr: gr[b] = ob.vertex_groups.new(name=b)
                    gr[b].add([i], x / tt, 'REPLACE')
        bm = bmesh.new(); bm.from_mesh(me); la = bm.faces.layers.bool["way"]; loose = [q for q in bm.faces if not q[la]]; bmesh.ops.recalc_face_normals(bm, faces=loose); bmesh.ops.triangulate(bm, faces=[q for q in bm.faces if len(q.verts) > 3]); bm.to_mesh(me); bm.free()
        bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
        if len(me.polygons) > tris:   # (the face, the hands and their picture stay as they are)
            fixed = {i for p in me.polygons if s.mats[p.material_index].startswith("tex:") for i in p.vertices}; n_ = sum(1 for p in me.polygons if s.mats[p.material_index].startswith("tex:"))
            g = ob.vertex_groups.new(name="_loose"); g.add([i for i in range(len(me.vertices)) if i not in fixed], 1.0, 'REPLACE'); d = ob.modifiers.new("d", 'DECIMATE'); d.vertex_group = "_loose"; d.vertex_group_factor = 10.0; d.ratio = tris / len(me.polygons); bpy.ops.object.modifier_apply(modifier="d"); ob.vertex_groups.remove(ob.vertex_groups["_loose"])
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(62)); hard = {i for i, m in enumerate(s.mats) if m in ("steel", "bone", "wood")}; fur_ = {i for i, m in enumerate(s.mats) if m in ("fur", "leaf", "flesh", "cloth", "quilt")}
        se = me.attributes.get("sharp_edge")
        if se:
            ed = {tuple(sorted(e.vertices)): e.index for e in me.edges}
            for p in me.polygons:
                if p.material_index in fur_:
                    for e in p.edge_keys: se.data[ed[tuple(sorted(e))]].value = False
        bk = me.uv_layers.new(name="UV"); me.uv_layers.active = bk
        bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.002, area_weight=0.5); bpy.ops.object.mode_set(mode='OBJECT')
        # (the face gets more of the picture than its size asks for)
        print("%s: %d tris, uv after %.0f s" % (s.name, len(me.polygons), time.time() - t0), flush=True)
        sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.use_denoising = False
        try:
            pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
            for d in pr.devices: d.use = d.type == 'OPTIX'
            sc.cycles.device = 'GPU'
        except Exception as e: print("CPU", e)
        parts = {}
        for m in s.mats:
            mt = me.materials[idx[m]]; k = N(mt); k.hero = s; k.mat = m; kind = m.split(":")[1] if m.startswith("tex:") else m; c_, g, r, x, h, dist, rad = PAINT[kind](k); out = k.n("OutputMaterial"); em = k.n("Emission"); bs = k.n("BsdfPrincipled"); img = k.n("TexImage"); uvn = k.n("UVMap"); uvn.uv_map = "UV"; k.put(img.inputs[0], uvn.outputs[0]); k.t.nodes.active = img
            mk = k.n("CombineColor"); k.put(mk.inputs[0], g); k.put(mk.inputs[1], r); k.put(mk.inputs[2], x); nrm = None
            if rad > 0: bv = k.n("Bevel", samples=8); bv.inputs["Radius"].default_value = rad; nrm = bv.outputs[0]
            if dist > 0: bu = k.n("Bump"); bu.inputs["Strength"].default_value = 1.0; bu.inputs["Distance"].default_value = dist; k.put(bu.inputs["Height"], h); k.put(bu.inputs["Normal"], nrm); nrm = bu.outputs[0]
            if nrm: k.put(bs.inputs["Normal"], nrm)
            parts[m] = (k, c_, mk.outputs[0], em, bs, img, out)
        for what in ("color", "mask", "normal"):
            im = bpy.data.images.new(s.name + "_" + what, size, size, alpha=False, float_buffer=False); im.colorspace_settings.name = 'sRGB' if what == "color" else 'Non-Color'
            for k, c_, mk, em, bs, img, out in parts.values():
                img.image = im
                if what == "normal": k.t.links.new(bs.outputs[0], out.inputs[0])
                else: k.put(em.inputs[0], c_ if what == "color" else mk); k.t.links.new(em.outputs[0], out.inputs[0])
            sc.cycles.samples = opt("samples", 32) if what == "color" else 8; bpy.ops.object.bake(type='NORMAL' if what == "normal" else 'EMIT', margin=8)
            im.filepath_raw = os.path.join(PICS, "%s_%s.png" % (s.name, what)); im.file_format = 'PNG'; im.save()
        print("  baked, %.0f s" % (time.time() - t0), flush=True)
        me.uv_layers.remove(me.uv_layers["src"]); me.materials.clear(); me.materials.append(bpy.data.materials.new("body")); me.polygons.foreach_set("material_index", [0] * len(me.polygons))
        sw = [x.value for x in me.attributes["sway"].data]; print("  swings up to %.2f m" % max(sw)); u2 = me.uv_layers.new(name="UV2"); u2.data.foreach_set("uv", [y for l in me.loops for y in (sw[l.vertex_index], 0.0)]); me.uv_layers.active_index = 0; me.uv_layers[0].active_render = True
        for a in ("t", "tint", "way", "sway"): me.attributes.remove(me.attributes[a])
        p = os.path.join(od, s.name + ".glb")
        if thing: ob.vertex_groups.clear(); me.transform(Matrix.Scale(thing, 4)); s.arm.select_set(False)
        else: s.arm.animation_data_clear(); ob.parent = s.arm; md = ob.modifiers.new("arm", 'ARMATURE'); md.object = s.arm; s.arm.select_set(True)
        bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_yup=True, export_materials='NONE', export_vertex_color='NONE', export_animations=False, export_normals=True, export_tangents=False, export_skins=True, export_def_bones=False)
        print("%s.glb %.0f KB, all in %.0f s" % (s.name, os.path.getsize(p) / 1024, time.time() - t0), flush=True)

# ---- what things are made of -> colour, glow, roughness, metal, height, how deep, how round the edges
def _shade(k, amt=1.0, cool=(0.10, 0.07, 0.13)):
    """dark and a little cool in the corners, never black"""
    a = k.m('MULTIPLY', k.m('POWER', k.ao(0.30), 1.15), k.m('POWER', k.ao(0.05), 0.9)); k.last = a
    return k.mix(k.m('MULTIPLY', k.m('SUBTRACT', 1.0, a), amt), (1, 1, 1), cool)
N.shade = _shade
def _fall(k, c, lo=0.62):
    """darker towards the feet, lighter up: the eye goes to the face"""
    x = k.n("SeparateXYZ"); k.put(x.inputs[0], k.n("NewGeometry").outputs["Position"]); f = k.m('ADD', lo, k.m('MULTIPLY', k.step(0.0, 1.5, x.outputs[2]), 1.08 - lo)); q = k.n("CombineColor"); [k.put(q.inputs[i], f) for i in range(3)]
    return k.mix(1.0, c, q.outputs[0], 'MULTIPLY')
def _tint(k, c): return k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY')
def _grey(k, f): q = k.n("CombineColor"); [k.put(q.inputs[i], f) for i in range(3)]; return q.outputs[0]
def _out(k, c, shade=1.0, lo=0.62): return _fall(k, k.mix(1.0, c, k.shade(shade), 'MULTIPLY'), lo)
def paint_cloth(k, edges=0.45):
    p = k.pos(); a = k.noise(k.pos((1.6, 1.6, 0.6)), 5, 5, 0.6); f = k.noise(p, 60, 3); e = k.edge(0.012)
    w = [k.n("TexWave", wave_type='BANDS', bands_direction=d) for d in ('Z', 'X')]
    for x in w: k.put(x.inputs["Vector"], p); x.inputs["Scale"].default_value = 95; x.inputs["Distortion"].default_value = 0.6
    wv = k.m('MULTIPLY', w[0].outputs[1], w[1].outputs[1]); v = k.m('ADD', 0.80, k.m('ADD', k.m('MULTIPLY', a, 0.32), k.m('MULTIPLY', wv, 0.10)))
    c = _tint(k, _grey(k, v)); c = k.mix(k.m('MULTIPLY', e, edges), c, k.mix(0.45, k.attr("tint", "Color"), (0.95, 0.9, 0.8)))
    return _out(k, c), 0.0, 0.92, 0.0, k.m('ADD', k.m('MULTIPLY', wv, 0.05), k.m('MULTIPLY', a, 0.4)), 0.004, 0.004
def paint_rag(k): return paint_cloth(k, 0.10)
def paint_leather(k):
    p = k.pos(); a = k.noise(p, 7, 6, 0.62); ce = k.cells(k.warped(p, 20, 0.02), 95); f = k.noise(p, 34, 4); e = k.edge(0.008); worn = k.m('MULTIPLY', k.m('MULTIPLY', e, k.step(0.3, 0.6, f)), 0.7)
    c = _tint(k, _grey(k, k.m('ADD', 0.62, k.m('MULTIPLY', a, 0.75)))); c = k.mix(k.m('MULTIPLY', worn, 0.6), c, k.mix(0.55, k.attr("tint", "Color"), (0.78, 0.52, 0.30)))
    scr = k.step(0.03, 0.0, k.cells(k.warped(k.pos((1, 1, 3)), 6, 0.12), 9)); c = k.mix(k.m('MULTIPLY', scr, 0.25), c, (0.02, 0.012, 0.01))
    return _out(k, c), 0.0, k.m('SUBTRACT', 0.80, k.m('MULTIPLY', worn, 0.16)), 0.0, k.m('ADD', k.m('MULTIPLY', k.step(0.0, 0.12, ce), 0.3), k.m('MULTIPLY', a, 0.5)), 0.004, 0.006
def paint_quilt(k):
    """padded cloth: sewn in diamonds"""
    c, g, r, m, h, d, b = paint_cloth(k); p = k.n("SeparateXYZ"); k.put(p.inputs[0], k.n("NewGeometry").outputs["Position"]); an = k.m('MULTIPLY', k.m('ARCTAN2', p.outputs[0], k.m('MULTIPLY', p.outputs[1], -1.0)), 0.21)
    u, v = [k.m('ABSOLUTE', k.m('SINE', k.m('MULTIPLY', k.m(op, an, p.outputs[2]), 46.0))) for op in ('ADD', 'SUBTRACT')]
    puff = k.m('MULTIPLY', k.m('POWER', u, 0.45), k.m('POWER', v, 0.45)); c = k.mix(k.m('MULTIPLY', k.step(0.55, 0.15, puff), 0.6), c, (0.03, 0.012, 0.008)); return c, 0.0, 0.88, 0.0, k.m('ADD', puff, k.m('MULTIPLY', h, 0.10)), 0.014, 0.004
def paint_steel(k):
    p = k.pos(); a = k.noise(p, 9, 7, 0.65); ham = k.cells(k.warped(p, 8, 0.03), 26, 'SMOOTH_F1'); f = k.noise(p, 45, 4); e = k.edge(0.010); s = k.noise(k.pos((30, 3, 3), 2), 6, 3)
    c = _tint(k, _grey(k, k.m('ADD', 0.42, k.m('ADD', k.m('MULTIPLY', a, 0.45), k.m('MULTIPLY', s, 0.18))))); c = k.mix(k.m('MULTIPLY', e, 0.8), c, k.mix(0.35, k.attr("tint", "Color"), (1.0, 0.98, 0.94)))
    sh = k.shade(1.0); dirt = k.m('MULTIPLY', k.step(0.75, 0.3, k.last), k.step(0.35, 0.65, a)); c = k.mix(k.m('MULTIPLY', dirt, 0.7), c, (0.07, 0.035, 0.018))
    return _fall(k, k.mix(1.0, c, sh, 'MULTIPLY'), 0.7), 0.0, k.m('ADD', 0.30, k.m('ADD', k.m('MULTIPLY', a, 0.22), k.m('MULTIPLY', dirt, 0.35))), k.m('SUBTRACT', 1.0, k.m('MULTIPLY', dirt, 0.7)), k.m('ADD', k.m('MULTIPLY', ham, 0.6), k.m('MULTIPLY', f, 0.06)), 0.006, 0.007
def paint_brass(k):
    p = k.pos(); a = k.noise(p, 14, 6, 0.6); e = k.edge(0.006); c = _tint(k, k.mix(k.step(0.3, 0.7, a), (0.42, 0.22, 0.055), (0.80, 0.50, 0.15))); c = k.mix(k.m('MULTIPLY', e, 0.75), c, (1.0, 0.82, 0.45))
    return _out(k, c, 1.0, 0.75), 0.0, k.m('ADD', 0.28, k.m('MULTIPLY', a, 0.2)), 1.0, a, 0.002, 0.004
def paint_bone(k):
    p = k.pos(); g = k.noise(k.pos((9, 9, 2)), 5, 5, 0.6); f = k.noise(p, 30, 5); e = k.edge(0.008); c = k.mix(k.step(0.3, 0.7, g), (0.46, 0.34, 0.20), (0.80, 0.70, 0.50)); c = k.mix(k.attr("t"), c, (0.93, 0.87, 0.72)); c = _tint(k, c); c = k.mix(k.m('MULTIPLY', e, 0.5), c, (0.97, 0.93, 0.82)); cr = k.step(0.02, 0.0, k.cells(k.warped(p, 14, 0.05), 11)); c = k.mix(k.m('MULTIPLY', cr, 0.5), c, (0.10, 0.06, 0.03))
    return _out(k, c, 1.0, 0.8), 0.0, 0.55, 0.0, k.m('SUBTRACT', k.m('MULTIPLY', g, 0.7), k.m('MULTIPLY', cr, 0.5)), 0.006, 0.004
def paint_fur(k):
    """hair and fur: t runs along a lock"""
    st = k.noise(k.pos((1, 1, 1)), 42, 3); t = k.attr("t"); c = _tint(k, _grey(k, k.m('ADD', k.m('ADD', 0.42, k.m('MULTIPLY', t, 0.62)), k.m('MULTIPLY', st, 0.30))))
    return _out(k, c, 0.9, 0.85), 0.0, 0.78, 0.0, st, 0.004, 0.0
def paint_flesh(k):
    p = k.pos(); a = k.noise(p, 6, 5); f = k.noise(p, 70, 3); c = _tint(k, _grey(k, k.m('ADD', 0.90, k.m('MULTIPLY', k.m('SUBTRACT', a, 0.5), 0.35)))); sh = k.shade(0.85, (0.30, 0.10, 0.08)); c = k.mix(k.m('MULTIPLY', k.step(0.55, 0.75, a), 0.16), c, (0.62, 0.20, 0.13))
    return _fall(k, k.mix(1.0, c, sh, 'MULTIPLY'), 0.8), 0.0, 0.62, 0.0, f, 0.0012, 0.0
def _pic(k):
    im = k.n("TexImage"); im.image = k.hero.pics[k.mat]; u = k.n("UVMap"); u.uv_map = "src"; k.put(im.inputs[0], u.outputs[0]); return im.outputs[0]
def paint_face(k): sh = k.shade(0.6, (0.32, 0.12, 0.10)); return k.mix(1.0, _tint(k, _pic(k)), sh, 'MULTIPLY'), 0.0, 0.58, 0.0, 0.0, 0.0, 0.0
def paint_eye(k): return _tint(k, _pic(k)), 0.0, 0.15, 0.0, 0.0, 0.0, 0.0
def paint_silk(k):
    """thin cloth that glows where t says so (its torn hem)"""
    c, g, r, m, h, d, b = paint_cloth(k, 0.0); t = k.attr("t"); g = k.m('POWER', t, 1.6); return k.mix(g, c, k.mix(0.35, k.attr("tint", "Color"), k.hero.hem)), k.m('MULTIPLY', g, 0.8), 0.7, 0.0, h, 0.003, 0.0
def paint_wood(k):
    g = k.noise(k.warped(k.pos((9, 9, 1.4)), 2.5, 0.2), 6, 6, 0.6); e = k.edge(0.006); c = _tint(k, k.mix(k.step(0.3, 0.7, g), (0.06, 0.03, 0.016), (0.26, 0.14, 0.07))); c = k.mix(k.m('MULTIPLY', e, 0.5), c, (0.5, 0.32, 0.18)); return _out(k, c), 0.0, 0.8, 0.0, g, 0.006, 0.004
def paint_leaf(k):
    p = k.pos(); v = k.noise(k.pos((1, 1, 1)), 30, 4); t = k.attr("t"); c = _tint(k, _grey(k, k.m('ADD', 0.55, k.m('ADD', k.m('MULTIPLY', t, 0.45), k.m('MULTIPLY', v, 0.3))))); return _out(k, c, 1.0, 0.8), 0.0, 0.7, 0.0, v, 0.004, 0.0
def paint_mail(k):
    """rings of iron, dark between them"""
    p = k.pos(); d = k.cells(p, 62); a = k.noise(p, 9, 5); ring = k.m('MULTIPLY', k.step(0.10, 0.26, d), k.step(0.62, 0.46, d)); c = _tint(k, _grey(k, k.m('ADD', 0.55, k.m('MULTIPLY', a, 0.6)))); c = k.mix(ring, (0.014, 0.012, 0.012), c)
    return _out(k, c, 1.0, 0.7), 0.0, 0.42, k.m('MULTIPLY', ring, 0.9), ring, 0.006, 0.0
def paint_glow(k): return k.attr("tint", "Color"), 1.0, 0.35, 0.0, 0.0, 0.0, 0.0
def paint_cap(k):
    """a mushroom's skin; t > 0: the pale spots"""
    p = k.pos(); a = k.noise(p, 8, 5); t = k.attr("t"); c = _tint(k, _grey(k, k.m('ADD', 0.72, k.m('MULTIPLY', a, 0.5)))); c = k.mix(t, c, (0.80, 0.72, 0.60)); return _out(k, c, 1.0, 0.85), 0.0, 0.62, 0.0, a, 0.006, 0.004
def paint_black(k): return k.attr("tint", "Color"), 0.0, 0.95, 0.0, 0.0, 0.0, 0.0
PAINT = {"cloth": paint_cloth, "silk": paint_silk, "quilt": paint_quilt, "leather": paint_leather, "steel": paint_steel, "brass": paint_brass, "bone": paint_bone, "fur": paint_fur, "flesh": paint_flesh, "face": paint_face, "eye": paint_eye, "wood": paint_wood, "leaf": paint_leaf, "glow": paint_glow, "cap": paint_cap, "black": paint_black, "mail": paint_mail, "rag": paint_rag}

# ---- what every hero needs
def side(bone_or_x, s): return bone_or_x + ("_l" if s > 0 else "_r")
def of(w, *names): return sum(x for b, x in w.items() if any(b.startswith(n) for n in names))
def radial(p, a, b, k):
    """p moved k times as far from the line a-b"""
    d = (b - a).normalized(); c = a + d * (p - a).dot(d); return c + (p - c) * k
UP, DN = V((0, 0, 1)), V((0, 0, -1))
def X(s): return V((s, 0, 0))
def nz(p, f, o=0.0): return noise.noise(V(p) * f + V((o, o * 2, -o)))
def legw(p, k=0.75, z0=1.0, z1=0.72, calf=0.0):
    """what hangs from the hips: the pelvis has it at z0, the thighs from z1 down (k: how much of it), the shins a little"""
    s = 1 if p.x > 0 else -1; f = sstep(z0, z1, p.z) * k; m = sstep(0.0, 0.09, abs(p.x)); o = {"pelvis": 1 - f, side("thigh", s): f * (0.5 + 0.5 * m), side("thigh", -s): f * 0.5 * (1 - m)}
    if calf: c = sstep(0.6, 0.25, p.z) * calf; o = {b: x * (1 - c) for b, x in o.items()}; o[side("calf", s)] = c * (0.5 + 0.5 * m); o[side("calf", -s)] = o.get(side("calf", -s), 0) + c * 0.5 * (1 - m)
    return o
SIZES = {"Superhero_Male": dict(wrist=.70, elbow=.463, sh=.212, az=1.456, ay=.066, foot=1.0, fy=0.0), "Superhero_Female": dict(wrist=.637, elbow=.392, sh=.152, az=1.418, ay=.054, foot=.90, fy=.008)}
def shoes(z=0, k=1.0):
    """ellipsoids that make the bare foot a boot"""
    o = []
    for s in (1, -1): o += [((s * .114, z - .028, .044), (.049 * k, .128 * k, .046), None, {side("foot", s): .5, side("ball", s): .5}), ((s * .113, z + .075, .075), (.045 * k, .058 * k, .08), None, side("foot", s))]
    return o
def trousers(h, tint, z0=.36, z1=1.04, off=.010, mat="cloth", folds=1.0, share=.22):
    f = lambda p, n: folds * (.008 * max(0, nz(V((p.x * .6, p.y * .6, p.z)), 15)) * (bump(p.z, .50, .10) + .5 * bump(p.z, .90, .08)) + .004 * nz(p, 7))
    h.coat([((0, 0, z0), DN), ((0, 0, z1), UP)], off, mat, tint=tint, keep=lambda c: abs(c.x) < .4, smooth=5, share=share, fold=f)
def mantle(h, tint, trim, half=.20, low=1.385, slope=.16, off=.032, mat="cloth", fold=.006, inside=(.01, .01, .012), top=1.53):
    """a short cape of cloth over the shoulders only"""
    h.coat([((half + .085, 0, 1.45), V((1, 0, -.25))), ((-half - .085, 0, 1.45), V((-1, 0, -.25))), ((0, 0, low), V((0, slope, -1))), ((0, 0, top), UP)], off, mat, tint=tint, keep=lambda c: abs(c.x) < half + .15, smooth=9, taut=10, share=.3, rim=(.006, mat, trim),
           w=lambda p: (lambda s, k: {"spine_03": 1 - k * .75, side("clavicle", s): k * .40, side("upperarm", s): k * .35})(1 if p.x > 0 else -1, sstep(.10, .26, abs(p.x))), stay=False, inside=inside, fold=lambda p, n: fold * nz(V((p.x * 1.6, p.y * 1.6, p.z * .5)), 11))
def boots(h, z, tint, trim, sole=(.018, .012, .01), toe=None, straps=(), knee=None, cuff=.012, buckle="brass", band=None, mat="leather"):
    """high boots up to z. toe: (material, tint); knee: (material, tint, trim) a pad"""
    for s in (1, -1):
        k = lambda c, s=s: c.x * s > 0 and c.z < z + .15; ca = side("calf", s)
        h.coat([((0, 0, z), UP)], lambda p: .014 + cuff * sstep(z - .07, z, p.z), mat, tint=tint, keep=k, smooth=8, share=.30, rim=(.008, "leather", trim), fold=lambda p, n: .004 * nz(V((p.x, p.y, p.z * 2.2)), 14) * bump(p.z, .15, .09), inside=(.01, .008, .008))
        h.coat([((0, 0, .030), UP)], .018, "leather", tint=sole, keep=k, smooth=8, share=.3, hem=.016)
        if toe: h.coat([((0, -.085, 0), V((0, 1, .35))), ((0, 0, .028), DN)], .022, toe[0], tint=toe[1], keep=k, smooth=8, share=.4, w=side("ball", s), rim=(.005, "brass"))
        tr = h._all(half=s)
        for q in straps:
            h.hoop(ca, (h.b[ca].z - q) / (h.b[ca].z - h.b[side("foot", s)].z), .024, "leather", .006, band or trim, n=20, tree=tr); r = tr.ray_cast(V((s * .30, .03, q)), V((-s, 0, 0)))
            if r[0]: h.buckle(r[0] + V((s * .006, 0, 0)), (s, 0, 0), (0, 1, 0), (.017, .017), buckle, w=ca)
        lt = lambda m: (m, (.10, .055, .035)) if m == "leather" else (m,)
        if knee: r = tr.ray_cast(V((s * .114, -.4, h.b[ca].z - .012)), V((0, 1, 0))); pad = r[0] + V((0, .048, 0)); h.dome(pad, (0, -1, .15), (s, 0, 0), (.066, .060, .072), knee[0], ca, (1.15, 1.3), 1, .4, .009, knee[1], (.005,) + lt(knee[2]), nu=10, nv=5)
def bracers(h, x0, x1, tint, trim, mat="leather", straps=(.1, .5, .9), off=.008, flare=.010, plates=None, rim=None, inside=None):
    """on the forearms from x0 to x1. plates: (material, tint, trim) splints on top"""
    z = h.z
    for s in (1, -1):
        l = side("lowerarm", s); k = lambda c, s=s: c.x * s > .25; a, b = h.b[l].x * s, h.b[side("hand", s)].x * s
        h.coat([((s * x0, 0, 0), -X(s)), ((s * x1, 0, 0), X(s))], lambda p, s=s: off + flare * sstep(x0 + .06, x0, p.x * s), mat, tint=tint, keep=k, smooth=4, share=.4, rim=rim or (.006, "leather", trim), hem=.012, inside=inside); tr = h._all()
        for q in straps: h.hoop(l, (lerp(x0, x1, q) - a) / (b - a), .020, "leather", .005, trim, n=20, tree=tr)
        if plates:
            for a_ in (-.7, 0, .7):
                def fn(u, v, a_=a_):
                    x = lerp(x0 + .012, x1 - .008, v); t_ = a_ + (u - .5) * .52; d = V((0, -math.sin(t_), math.cos(t_))); c = V((s * x, z["ay"], z["az"])); r = tr.ray_cast(c + d * .2, -d, .2); return (r[0] if r[0] else c + d * .06) + d * .008
                h.sheet(fn, 4, 6, plates[0], l, .009, plates[1], rim=(.0035, plates[2], (.10, .055, .035) if plates[2] == "leather" else (1, 1, 1)))
def fringe(h, tint, n=11, part=.02, l=.055, wide=.062, z=.172, mat="fur"):
    """hair over the forehead, parted at x = part and swept to both sides"""
    hd = h.b["Head"]; rr = random.Random(9); tone = [tuple(c * k for c in tint) for k in (.8, 1.0, 1.25)]
    for lay in (0, 1):
        for i in range(n):
            x = lerp(-wide, wide, (i + .5 * lay) / (n - 1)); q = x / .10; p = V((x, hd.y - .082 * math.sqrt(max(.05, 1 - min(.93, q * q))) - .012 - .004 * lay, hd.z + z - .035 * q * q + .006 * lay)); s = 1 if x > part else -1; o = V((x * 1.3, -.09, 0)).normalized()
            h.lock(p, V((s * .55, 0, -.8)) + o * .30, l * (1 + .55 * abs(q)) * rr.uniform(.85, 1.15), .017, mat, "Head", rr.choice(tone), V((s * .1, 0, -.5)) - o * .35, .40, o, n=6, seg=5)
def tatters(h, fn, n, mat, tint, w, thick=.007, nu=5, nv=9, seed=3, t=None, rim=None):
    """a skirt of torn strips: fn(angle, v, strip) -> position, v past 1 at the points"""
    rr = random.Random(seed)
    for i in range(n):
        a = TAU * i / n; ln = rr.uniform(.86, 1.12); wd = TAU / n * .72; tw = rr.uniform(-.12, .12)
        def g(u, v, a=a, ln=ln, wd=wd, tw=tw):
            x = (u - .5) * 2; nar = 1 if v < .62 else 1 - .92 * ((v - .62) / .38) ** 1.3; return fn(a + x * wd * nar + tw * v * v, v * ln, i)
        h.sheet(g, nu, nv, mat, lambda u, v, p: w(p), thick, tint, t if t else 0.0, rim, sides="uU")
def horn(h, pts, r, mat, w, tint, rings=0, ring=None):
    q = spline(pts, 18); h.tube(q, [r * (1 - (i / 18) ** 1.4) + .0015 for i in range(19)], mat, w, tint, lambda k: k, 9)
    for i in range(rings): j = 2 + i * 2; d = (q[j + 1] - q[j]).normalized(); h.lathe([(r * (1 - (j / 18) ** 1.4) * 1.0, -.006), (r * (1 - (j / 18) ** 1.4) * 1.14 + .001, 0), (r * (1 - (j / 18) ** 1.4), .006)], aim(q[j], d), ring[0] if ring else mat, w, 9, ring[1] if ring else tint)
def star(h, p, n, r, mat, w, tint, thick=.004, arms=4, deep=.32, turn=0.0):
    n = V(n).normalized(); x = n.orthogonal().normalized() if abs(n.z) > .95 else V((0, 0, 1)); x = (x - n * x.dot(n)).normalized(); y = n.cross(x)
    h.plate([V(p) + (x * math.cos(turn + math.pi * k / arms) + y * math.sin(turn + math.pi * k / arms)) * (r if k % 2 == 0 else r * deep) for k in range(arms * 2)], n, thick, mat, w, tint, bulge=thick)
def hood(h, tint, trim, peak=.05, open_=(.088, .125), top=1.0, mat="cloth", lift=0.0, neck=.40, deep=(.016, .02, .025)):
    """over the head, open in front, with a soft point behind; its skirt lies on the shoulders"""
    z = h.b["Head"].z + .075 + lift; L = h.lump([((0, .020, z + .012), (.118, .142, .152 * top), None), ((0, .095, z + .045), (.080, .070 + peak, .090), (-.45, 0, 0)), ((0, .035, z - .14), (.100, .100, .12), None), ((0, .055, z - .205), (.150, .100, .055), None)], .009, 16)
    w = lambda p: (lambda k: {"Head": k, "neck_01": (1 - k) * .6, "spine_03": (1 - k) * .4 if p.z > z - .19 else (1 - k) * .4})(sstep(z - .17, z - .06, p.z))
    h.coat([((0, 0, z - .215), DN)], .006, mat, w=w, tint=tint, src=L, keep=lambda c: not (c.y < .045 and (c.x / open_[0]) ** 2 + ((c.z - z + .012) / open_[1]) ** 2 < 1), smooth=6, share=.30, rim=(.0085, "cloth", trim), stay=False, inside=deep, fold=lambda p, n: .006 * nz(V((p.x * 1.4, p.y * .5, p.z * .6)), 13))
    return L, z
def skin_tone(h, k=1.0):
    """the colour of the ready-made arm, so that what is sculpted matches the face"""
    for vs, fs, ws, uv, mt in h._keep:
        for m in {x for x in mt if x}:
            im = next((n.image for n in m.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and any(l.to_socket.name == "Base Color" or l.to_node.type in ("MIX", "MIX_RGB", "VERTEX_COLOR") for l in n.outputs[0].links)), None)
            if not im: continue
            q = [u[0] for f, u, x in zip(fs, uv, mt) if x is m and u and 0.05 < abs(vs[f[0]].x) < 0.09 and vs[f[0]].z > 1.64 and vs[f[0]].y < 0.0]
            if len(q) < 6 or "Hair" in m.name or "hair" in m.name or "Eye" in m.name: continue
            a = np.array(im.pixels[:], dtype=np.float32).reshape(im.size[1], im.size[0], -1); c = np.median(np.array([a[int((y % 1) * im.size[1]) % im.size[1], int((x % 1) * im.size[0]) % im.size[0], :3] for x, y in q]), axis=0)
            print("  skin", m.name, [round(float(x), 3) for x in c]); return tuple(float((x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4) * k) for x in c)
    return (0.5, 0.28, 0.18)
