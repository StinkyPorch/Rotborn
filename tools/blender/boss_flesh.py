"""What the big rigged bosses are made with (boss_matriarch.py, boss_king.py), 2026-12-26.
Metres, up is up, facing -Y (Godot +Z). A model is a list of pieces; every vertex knows its colour (sRGB), how much it
glows, how rough it is and which bones move it. `flesh` runs balls and limbs into one skin (voxel remesh) and hands
their bones on to it, so a knee bends and the thigh beside it doesn't. The file has one skinned mesh; all bones stand
upright at rest, so in Godot a turn of (x, y, z) always means: bow, turn, tilt (boss_rig.gd).
What shaders/boss_skin.gdshader reads: COLOR.rgb with occlusion baked in, COLOR.a relief (0 smooth and wet .. 1 bark),
UV and UV2.x the spot it had at rest, UV2.y what it is made of (0 skin, wood, bone; 1 cracked crust with fire under it;
2 metal; 3 cloth) + 0.9 x glow (crust: how far its cracks may open). COLOR.a of metal: how worn; of cloth: how torn."""
import sys, os, math, random
HERE_ = os.path.dirname(os.path.abspath(__file__))
sys.argv = [sys.argv[0]] + [a for a in sys.argv[1:] if a != "--"] + ["--", "none"]
_kit = os.path.join(HERE_, "cavern_kit.py")
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
from mathutils.kdtree import KDTree
OUT = os.path.join(HERE_, "..", "..", "models", "enemies")
V = Vector
def RX(a): return Matrix.Rotation(a, 4, 'X')
def RY(a): return Matrix.Rotation(a, 4, 'Y')
def RZ(a): return Matrix.Rotation(a, 4, 'Z')
def T(p): return Matrix.Translation(V(p))
def S_(k): return Matrix.Scale(k, 4)
def al(p, d): return T(p) @ V((0, 0, 1)).rotation_difference(V(d).normalized()).to_matrix().to_4x4()
def ridge(p, f, o=0.0): return 1.0 - abs(n3(p, f, o)) * 2.0
def spline(pts, n):
    """n+1 points on a smooth line through pts (each a tuple of numbers of any length)"""
    pts = [tuple(p) for p in pts]; out = []; m = len(pts) - 1
    for i in range(n + 1):
        t = i / n * m; k = min(int(t), m - 1); f = t - k
        a, b, c, d = pts[max(k - 1, 0)], pts[k], pts[k + 1], pts[min(k + 2, m)]
        out.append(tuple(0.5 * (2 * b[j] + (c[j] - a[j]) * f + (2 * a[j] - 5 * b[j] + 4 * c[j] - d[j]) * f * f + (3 * b[j] - a[j] - 3 * c[j] + d[j]) * f ** 3) for j in range(len(b))))
    return out
def wmix(a, b, t):
    o = {k: v * (1 - t) for k, v in a.items()}
    for k, v in b.items(): o[k] = o.get(k, 0.0) + v * t
    return o
def W(b): return {b: 1.0} if isinstance(b, str) else dict(b)

class Boss:
    def __init__(s, name, bones, seed=3):
        """bones: [(name, parent or None, (x, y, z))]"""
        s.name = name; s.bones = bones; s.at = {b[0]: V(b[2]) for b in bones}
        s.v, s.f, s.c, s.g, s.r, s.w = [], [], [], [], [], []
        s.k = []; s.kind = 0; s.src = []; s.rr = random.Random(seed)
    # ---- hard pieces
    def add(s, vs, fs, col, w, glow=0.0, rel=0.35, xf=None):
        """col, glow, rel, w: a value, or a function (index, position). w: a bone or {bone: share}"""
        b = len(s.v); q = lambda x, i, p: x(i, p) if callable(x) else x
        for i, p in enumerate(vs):
            p = V(p); s.k.append(s.kind); s.c.append(q(col, i, p)); s.g.append(q(glow, i, p)); s.r.append(q(rel, i, p))
            p = xf @ p if xf else p
            s.w.append(W(q(w, i, p))); s.v.append(p)
        s.f += [tuple(b + k for k in f) for f in fs]
    def join(s, m, w, rel=0.35, xf=None, glow=1.0):
        s.add(m.v, m.f, lambda i, p: m.c[i], w, lambda i, p: m.g[i] * glow, rel, xf)
    def ball(s, p, r, col, w, glow=0.0, rough=0.05, seed=0, sq=(1, 1, 1), rel=0.35, sub=None, xf=None):
        vs, fs = blob(sub if sub is not None else (1 if r < 0.06 else (2 if r < 0.3 else 3)), (r * sq[0], r * sq[1], r * sq[2]), rough, 3, seed)
        s.add([V(p) + (xf @ v if xf else v) for v in vs], fs, col, w, glow, rel)
    def rod(s, pts, r, col, w, glow=0.0, seg=8, rel=0.35, n=0, mod=None):
        """a tube; r and w may be lists (one per point). n: smoothed to that many pieces"""
        k = len(pts); r = r if isinstance(r, (list, tuple)) else [r] * k; ws = [W(x) for x in w] if isinstance(w, (list, tuple)) else [W(w)] * k
        if n:
            q = spline([tuple(p) + (rr,) for p, rr in zip(pts, r)], n); ws2 = []
            for i in range(n + 1):
                t = i / n * (k - 1); j = min(int(t), k - 2); ws2.append(wmix(ws[j], ws[j + 1], t - j))
            pts = [x[:3] for x in q]; r = [max(x[3], 0.002) for x in q]; ws = ws2
        vs, fs = tube(pts, r, seg, mod); s.add(vs, fs, col, lambda i, p: ws[i // seg], glow, rel)
    def spike(s, p, d, h, r, col, w, glow=0.0, seg=6, bend=0.0, rel=0.1):
        d = V(d).normalized(); u = V((0, 0, 1)) - d * d.z
        u = u.normalized() if u.length > 0.05 else V((0, -1, 0)); p = V(p)
        s.rod([p - d * r * 0.6, p + d * h * 0.35, p + d * h * 0.7 + u * bend * h * 0.35, p + d * h + u * bend * h], [r, r * 0.78, r * 0.42, 0.004], col, w, glow, seg, rel)
    def cap(s, p, d, h, r, col, w, style="dome", seed=0, warts=6, glow=0.3, seg=14, ch=None, rel=0.12, rings=5):
        m = M(); shroom(m, (0, 0, 0), h, r, style, seg, None, (0, 0), col, warts, False, seed, ch, rings, 0.0, glow); s.join(m, w, rel, al(p, d))
    def shelf(s, at, turn, tilt, w, d, th, col, bone, seed, glow=0.35, seg=12, rel=0.3):
        m = M(); shelf(m, (0, 0, 0), w, d, th, seed, col, seg, 0.0, glow); s.join(m, bone, rel, T(at) @ RZ(turn) @ RX(tilt))
    def cloth(s, fn, nu, nv, col, w, glow=0.0, rel=0.6, thick=0.05):
        """fn(u, v) for u, v in 0..1; col, glow, w: functions (u, v). Two sides, closed at the edges"""
        q = lambda x, u, v: x(u, v) if callable(x) else x
        P = [[V(fn(i / nu, j / nv)) for i in range(nu + 1)] for j in range(nv + 1)]
        N = [[None] * (nu + 1) for _ in P]
        for j in range(nv + 1):
            for i in range(nu + 1):
                a = P[j][min(i + 1, nu)] - P[j][max(i - 1, 0)]; b = P[min(j + 1, nv)][i] - P[max(j - 1, 0)][i]
                x = a.cross(b); N[j][i] = x.normalized() if x.length > 1e-9 else V((0, 1, 0))
        vs, uv = [], []
        for side in (0.5, -0.5):
            for j in range(nv + 1):
                for i in range(nu + 1):
                    e = min(1.0, 5.0 * min(i / nu, 1 - i / nu, 1 - j / nv) + 0.12)
                    vs.append(P[j][i] + N[j][i] * side * thick * e); uv.append((i / nu, j / nv))
        a = nu + 1; k = a * (nv + 1); fs = []
        for j in range(nv):
            for i in range(nu):
                x = j * a + i; fs.append((x, x + 1, x + a + 1, x + a)); fs.append((x + k, x + a + k, x + a + 1 + k, x + 1 + k))
        for i in range(nu): fs.append((i, i + k, i + 1 + k, i + 1)); x = nv * a + i; fs.append((x, x + 1, x + 1 + k, x + k))
        for j in range(nv):
            x = j * a; fs.append((x, x + a, x + a + k, x + k)); x += nu; fs.append((x, x + k, x + a + k, x + a))
        s.add(vs, fs, lambda i, p: q(col, *uv[i]), lambda i, p: q(w, *uv[i]), lambda i, p: q(glow, *uv[i]), lambda i, p: q(rel, *uv[i]))
    def plate(s, fn, nu, nv, col, w, thick=0.09, trim=0.05, gold=(0.8, 0.52, 0.18), rel=0.12, sides="uUvV", nt=0):
        """a sheet of metal with a raised gilded border. sides: which edges have one (u: u=0, U: u=1, v: v=0, V: v=1)"""
        was = s.kind; s.kind = 2; n0 = len(s.v)
        s.cloth(fn, nu, nv, col, w, 0.0, rel, thick)
        P = [[V(fn(i / nu, j / nv)) for i in range(nu + 1)] for j in range(nv + 1)]
        wq = w if callable(w) else (lambda u, v: w)
        for e in sides:
            if e in "vV": j = 0 if e == "v" else nv; pts = P[j]; ws = [wq(i / nu, j / nv) for i in range(nu + 1)]
            else: i = 0 if e == "u" else nu; pts = [P[j][i] for j in range(nv + 1)]; ws = [wq(i / nu, j / nv) for j in range(nv + 1)]
            if trim: s.rod(pts, trim, gold, ws, 0, 7, 0.35, nt or max(len(pts), 10))
        s.kind = was
    # ---- flesh: put these in, then melt()
    def meat(s, p, r, w, sq=(1, 1, 1), rot=None):
        vs, fs = blob(3, (r * sq[0], r * sq[1], r * sq[2]), 0.0, 1, 0)
        s.src.append(([V(p) + (rot @ v if rot else v) for v in vs], fs, [W(w)] * len(vs)))
    def limb(s, pts, r, w, n=14, seg=14, flat=None):
        """pts, radii and bones along it; flat(k, i): scales the radius round it"""
        ws = [W(x) for x in w]; k = len(pts); q = spline([tuple(p) + (rr,) for p, rr in zip(pts, r)], n); wo = []
        for i in range(n + 1):
            t = i / n * (k - 1); j = min(int(t), k - 2); wo.append(wmix(ws[j], ws[j + 1], t - j))
        vs, fs = tube([x[:3] for x in q], [max(x[3], 0.01) for x in q], seg, flat)
        s.src.append((vs, fs, [wo[i // seg] for i in range(len(vs))]))
    def melt(s, voxel, col, glow=0.0, rel=0.8, smooth=3, push=None, soft=4):
        """One skin over all the meat. push(position, normal) -> how far out; soft: rounds of blurring the bones"""
        vs, fs, ws = [], [], []
        for a, b, c in s.src: k = len(vs); vs += a; fs += [tuple(k + i for i in f) for f in b]; ws += c
        s.src = []
        me = bpy.data.meshes.new("melt"); me.from_pydata(vs, [], fs)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
        ob = bpy.data.objects.new("melt", me); bpy.context.collection.objects.link(ob)
        a = ob.modifiers.new("r", 'REMESH'); a.mode = 'VOXEL'; a.voxel_size = voxel
        b = ob.modifiers.new("s", 'SMOOTH'); b.iterations = smooth; b.factor = 0.5
        ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); g = ev.to_mesh()
        P = [v.co.copy() for v in g.vertices]; N = [v.normal.copy() for v in g.vertices]; F = [tuple(f.vertices) for f in g.polygons]
        E_ = [tuple(e.vertices) for e in g.edges]; ev.to_mesh_clear(); bpy.data.objects.remove(ob)
        kd = KDTree(len(vs))
        for i, p in enumerate(vs): kd.insert(p, i)
        kd.balance(); wt = []
        for p in P:
            o = {}
            for _, i, d in kd.find_n(p, 8):
                k = 1.0 / (d + 0.03) ** 3
                for n_, x in ws[i].items(): o[n_] = o.get(n_, 0.0) + x * k
            t = sum(o.values()); wt.append({a: b / t for a, b in o.items()})
        nb = [[] for _ in P]
        for a, b in E_: nb[a].append(b); nb[b].append(a)
        for _ in range(soft):
            new = []
            for i, o in enumerate(wt):
                q = {k: x * 0.5 for k, x in o.items()}; f = 0.5 / max(len(nb[i]), 1)
                for j in nb[i]:
                    for k, x in wt[j].items(): q[k] = q.get(k, 0.0) + x * f
                new.append(q)
            wt = new
        if push: P = [p + n * push(p, n) for p, n in zip(P, N)]
        cf = lambda x, i: x(P[i], N[i]) if callable(x) else x
        s.add(P, F, lambda i, p: cf(col, i), lambda i, p: wt[i], lambda i, p: cf(glow, i), lambda i, p: cf(rel, i))
    # ---- out
    def done(s, ao=0.85, reach=0.9, sharp=55, fname=None):
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
        me = bpy.data.meshes.new(s.name); me.from_pydata(s.v, [], s.f)
        bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3]); bm.to_mesh(me); bm.normal_update()
        tree = BVHTree.FromBMesh(bm); dirs = []; occ = [1.0] * len(s.v)
        for i in range(30):
            z = 1 - (i + 0.5) / 30 * 2; a = i * 2.39996; q = math.sqrt(1 - z * z); dirs.append(V((q * math.cos(a), q * math.sin(a), z)))
        for v in bm.verts:
            hit = tot = 0.0
            for d in dirs:
                w = d.dot(v.normal)
                if w <= 0.05: continue
                w *= 0.75 + 0.25 * d.z; tot += w; h = tree.ray_cast(v.co + v.normal * 0.02, d, reach)
                if h[0] is not None: hit += w * (1 - 0.6 * h[3] / reach)
            occ[v.index] = 1.0 - ao * 0.8 * hit / max(tot, 1e-6)
        for v in bm.verts:   # metal shines where it is rubbed: along its edges
            if s.k[v.index] == 2 and v.link_edges:
                d = sum((e.other_vert(v).co - v.co).normalized().dot(v.normal) for e in v.link_edges) / len(v.link_edges)
                s.r[v.index] = clamp(max(s.r[v.index], (-d - 0.12) * 2.6))
        bm.free()
        ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
        for i in range(len(s.v)):
            o = lerp(occ[i], 1.0, clamp(s.g[i])); c = s.c[i]; ca.data[i].color = (clamp(c[0] * o), clamp(c[1] * o), clamp(c[2] * o), clamp(s.r[i]))
        me.color_attributes.active_color = ca
        u1 = me.uv_layers.new(name="Rest"); u2 = me.uv_layers.new(name="More")
        for l in me.loops:
            p = s.v[l.vertex_index]
            u1.data[l.index].uv = (p.x * 0.1 + 0.5, p.y * 0.1 + 0.5); u2.data[l.index].uv = (p.z * 0.1, 1.0 - (s.k[l.vertex_index] + 0.9 * clamp(s.g[l.vertex_index])))
        me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(sharp))
        ob = bpy.data.objects.new(s.name, me); bpy.context.collection.objects.link(ob)
        ar = bpy.data.armatures.new("rig"); ao_ = bpy.data.objects.new("rig", ar); bpy.context.collection.objects.link(ao_)
        bpy.context.view_layer.objects.active = ao_; bpy.ops.object.mode_set(mode='EDIT'); eb = {}
        for n_, par, at in s.bones:
            b = ar.edit_bones.new(n_); b.head = V(at); b.tail = V(at) + V((0, 0, 0.2)); b.roll = 0.0; eb[n_] = b
            if par: b.parent = eb[par]
        bpy.ops.object.mode_set(mode='OBJECT')
        gr = {b[0]: ob.vertex_groups.new(name=b[0]) for b in s.bones}
        for i, w in enumerate(s.w):
            top = sorted(w.items(), key=lambda x: -x[1])[:4]; t = sum(x for _, x in top)
            for k, x in top:
                if x / t > 0.01: gr[k].add([i], x / t, 'REPLACE')
        ob.parent = ao_; mo = ob.modifiers.new("rig", 'ARMATURE'); mo.object = ao_
        bpy.ops.object.select_all(action='SELECT')
        p = os.path.join(OUT, (fname or s.name) + ".glb")
        bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_yup=True, export_materials='NONE', export_vertex_color='ACTIVE',
            export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False, export_normals=True, export_skins=True, export_def_bones=False)
        lo = [min(q[k] for q in s.v) for k in range(3)]; hi = [max(q[k] for q in s.v) for k in range(3)]
        print("BOSS %s: %d tris, %d verts, %d bones, %.0f KB, box %s %s" % (s.name, len(me.polygons), len(s.v), len(s.bones), os.path.getsize(p) / 1024, [round(x, 2) for x in lo], [round(x, 2) for x in hi]))

def fronds(b, root, down, out, bones, l, r, col, tip, seed, n=5, glow=0.2):
    """A tuft of hanging threads on a chain of bones: root at bones[0], spread sideways along `out`"""
    rr = random.Random(seed); root = V(root); down = V(down); out = V(out)
    for i in range(n):
        k = (i - (n - 1) / 2) / max(n - 1, 1); ll = l * rr.uniform(0.72, 1.0) * (1 - 0.35 * abs(k)); q = root + out * k
        pts = [q, q + down * ll * 0.35 + out * k * 0.15, q + down * ll * 0.7 + V((rr.uniform(-.06, .06), rr.uniform(-.06, .06), 0)), q + down * ll + V((rr.uniform(-.1, .1), rr.uniform(-.1, .1), 0))]
        ws = [bones[0]] + [bones[min(int(t * len(bones)), len(bones) - 1)] for t in (0.35, 0.7, 0.99)]
        b.rod(pts, [r, r * 0.9, r * 0.7, 0.008], lambda i, p, z=q.z, L=ll: mix(col, tip, clamp((z - p.z) / L)), ws, lambda i, p, z=q.z, L=ll: glow * clamp((z - p.z) / L * 1.6 - 0.4), 6, 0.4, 8)
