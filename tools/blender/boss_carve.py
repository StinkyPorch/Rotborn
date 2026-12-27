"""What boss_warden.py and boss_keeper.py are built with (2026-12-26): parts hung on real bones, materials painted
by Blender's own shader nodes and baked into three pictures per boss, one skinned mesh out.

Metres, Z up, facing -Y (Godot +Z), feet at z 0. A part is (vertices, faces) plus what it is made of (a material name),
how far along it a spot is ("t", 0..1: crystals get paler, cloth glows) and which bones hold it.
Pictures (textures/bosses): <name>_color (what colour, dark in the corners), <name>_normal, and <name>_mask:
red how much it glows, green how rough, blue how much of a crystal it is.
The bones all stand the same way as the world, so the game's code can turn them with plain angles."""
import bpy, bmesh, sys, os, math, random, time
from mathutils import Vector, Matrix, Quaternion, Euler, noise
HERE = os.path.dirname(os.path.abspath(__file__))
_kit = open(os.path.join(HERE, "cavern_kit.py"), encoding="utf-8").read().split("# ---------------- Mushrooms")[0]
exec(compile(_kit, "cavern_kit.py", "exec"))
_ch = open(os.path.join(HERE, "cavern_kit.py"), encoding="utf-8").read()
exec(compile("def chisel" + _ch.split("def chisel")[1].split("GREY =")[0], "chisel", "exec"))
ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
MODELS = os.path.join(HERE, "..", "..", "models", "enemies")
PICS = os.path.join(HERE, "..", "..", "textures", "bosses")
V = Vector
def opt(k, d):
    for a in ARGS:
        if a.startswith(k + "="): return type(d)(a.split("=", 1)[1])
    return d

class Boss:
    def __init__(s, name, bones):
        """bones: {name: (parent or None, (x, y, z))}, parents first"""
        s.name, s.bones = name, bones
        s.v, s.f, s.fm, s.t, s.tint, s.w, s.smooth = [], [], [], [], [], [], []
        s.mats = []
    def add(s, geo, mat, bone, t=0.0, tint=(1, 1, 1), xf=None, smooth=True):
        """bone: a name, or a function (position) -> {bone: weight}.   t, tint: a value or a function (index, position)"""
        vs, fs = geo; b = len(s.v)
        if mat not in s.mats: s.mats.append(mat)
        for i, p in enumerate(vs):
            p = V(p); q = xf @ p if xf else p
            s.t.append(t(i, p) if callable(t) else t); s.tint.append(tint(i, p) if callable(tint) else tint)
            s.v.append(q); s.w.append(bone(q) if callable(bone) else {bone: 1.0})
        for f in fs: s.f.append(tuple(b + k for k in f)); s.fm.append(mat); s.smooth.append(smooth)
    def at(s, b): return V(s.bones[b][1])

# ---- shapes ----
def T(p): return Matrix.Translation(V(p))
def RX(a): return Matrix.Rotation(a, 4, 'X')
def RY(a): return Matrix.Rotation(a, 4, 'Y')
def RZ(a): return Matrix.Rotation(a, 4, 'Z')
def aim(p, d, spin=0.0):
    """stands at p with its up along d"""
    return T(p) @ V((0, 0, 1)).rotation_difference(V(d).normalized()).to_matrix().to_4x4() @ RZ(spin)
def ball(p, r, sub=3, sq=(1, 1, 1), rough=0.0, freq=3.0, seed=0):
    vs, fs = blob(sub, (r * sq[0], r * sq[1], r * sq[2]), rough, freq, seed); return [v + V(p) for v in vs], fs
def rod(pts, r, seg=8, mod=None):
    if not isinstance(r, (list, tuple)): r = [r] * len(pts)
    return tube([V(p) for p in pts], r, seg, mod)
def rock(at, size, seed, n=18, flat=0.72, bevel=0.05, taper=0.0, turn=(0, 0, 0)):
    vs, fs = chisel(random.Random(seed), *size, n, flat, bevel, taper); m = T(at) @ Euler(turn).to_matrix().to_4x4()
    return [m @ v for v in vs], fs
def plate(out, th, bulge=0.0, inset=0.2, bevel=0.05, chip=0.0, seed=0):
    """an armour plate: outline [(x, z)] seen from the front (-Y), th thick, its middle pushed forward by bulge"""
    r = random.Random(seed); cx = sum(p[0] for p in out) / len(out); cz = sum(p[1] for p in out) / len(out); P = []
    for x, z in out:
        x += r.uniform(-chip, chip); z += r.uniform(-chip, chip)
        P += [(x, th * 0.5, z), (x, -th * 0.12, z), (lerp(x, cx, inset), -th * 0.5 - bulge, lerp(z, cz, inset))]
    return hull(P, bevel)
def crystal(h, r, seg=6, seed=0, tip=0.3, base=0.75, flat=1.0, skew=0.12):
    """a crystal h high along Z: uneven sides, a chisel tip off centre, a waist below the shoulder"""
    q = random.Random(seed * 7 + 1); a0 = q.random() * TAU; ang = [a0 + TAU * (i + q.uniform(-0.18, 0.18)) / seg for i in range(seg)]; k = [q.uniform(0.86, 1.1) for i in range(seg)]
    vs = []; tz = [h * (1 - tip * q.uniform(0.75, 1.25)) for i in range(seg)]
    for z, w in ((0.0, base), (None, 1.0)):
        for i in range(seg): vs.append(V((math.cos(ang[i]) * r * k[i] * w, math.sin(ang[i]) * r * k[i] * w * flat, tz[i] if z is None else z)))
    s = V((q.uniform(-skew, skew) * r * 3, q.uniform(-skew, skew) * r * 3 * flat, h)); e = r * 0.1
    pts = vs + [s + V((e, 0, -e)), s + V((-e, e * flat, 0)), s + V((0, -e * flat, -e * 0.5))]
    return hull(pts, r * 0.09)
def moved(geo, xf): return [xf @ V(p) for p in geo[0]], geo[1]
def cluster(b, bone, at, d, n, h, r, seed, spread=0.55, flat=1.0, mat="crystal", big=True, tint=(1, 1, 1)):
    """a big crystal and n small ones leaning away round its foot"""
    q = random.Random(seed); d = V(d).normalized(); u = d.orthogonal().normalized()
    def one(p, dd, hh, rr, sd): b.add(moved(crystal(hh, rr, 6, sd, flat=flat), aim(p, dd, q.random() * 6)), mat, bone, lambda i, _p, hh=hh, s=b, o=V(p), dd=V(dd).normalized(): clamp((_p - o).dot(dd) / hh), tint)
    if big: one(V(at), d, h, r, seed)
    for i in range(n):
        s = Quaternion(d, TAU * (i + q.uniform(-0.25, 0.25)) / n) @ u; k = q.uniform(0.38, 0.74)
        one(V(at) + s * r * 0.95, d + s * spread * q.uniform(0.7, 1.35), h * k, r * q.uniform(0.5, 0.75), seed * 13 + i)
def melt(geos, voxel, smooth=4, push=None):
    """runs shapes into one skin. push(position, normal) -> how far out"""
    vs, fs = [], []
    for g in geos: b = len(vs); vs += [V(p) for p in g[0]]; fs += [tuple(b + k for k in f) for f in g[1]]
    me = bpy.data.meshes.new("melt"); me.from_pydata(vs, [], fs)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("melt", me); bpy.context.collection.objects.link(ob)
    a = ob.modifiers.new("r", 'REMESH'); a.mode = 'VOXEL'; a.voxel_size = voxel
    c = ob.modifiers.new("s", 'SMOOTH'); c.iterations = smooth; c.factor = 0.5
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); g = ev.to_mesh()
    vs = [v.co.copy() for v in g.vertices]; ns = [v.normal.copy() for v in g.vertices]; fs = [tuple(f.vertices) for f in g.polygons]
    ev.to_mesh_clear(); bpy.data.objects.remove(ob)
    if push: vs = [p + n * push(p, n) for p, n in zip(vs, ns)]
    return vs, fs
def thin(geo, share):
    """fewer triangles, same shape"""
    me = bpy.data.meshes.new("thin"); me.from_pydata([tuple(p) for p in geo[0]], [], geo[1]); ob = bpy.data.objects.new("thin", me); bpy.context.collection.objects.link(ob)
    d = ob.modifiers.new("d", 'DECIMATE'); d.ratio = share
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); g = ev.to_mesh(); vs = [v.co.copy() for v in g.vertices]; fs = [tuple(f.vertices) for f in g.polygons]
    ev.to_mesh_clear(); bpy.data.objects.remove(ob); return vs, fs
def cloth(fn, nu, nv, th=0.02, wrap=False):
    """a sheet with a back: fn(u, v). wrap: u goes all the way round"""
    w = nu if wrap else nu + 1; P = [V(fn(i / nu, j / nv)) for j in range(nv + 1) for i in range(w)]; N = [V((0, 0, 0)) for _ in P]
    quads = [(j * w + i, j * w + (i + 1) % w, (j + 1) * w + (i + 1) % w, (j + 1) * w + i) for j in range(nv) for i in range(nu)]
    for q in quads:
        n = (P[q[1]] - P[q[0]]).cross(P[q[3]] - P[q[0]])
        for k in q: N[k] += n
    o = len(P); vs = P + [p - n.normalized() * th if n.length > 0 else p for p, n in zip(P, N)]
    fs = quads + [tuple(o + k for k in reversed(q)) for q in quads]
    edge = [(i, (i + 1) % w) for i in range(nu)]; edge2 = [((nv) * w + (i + 1) % w, nv * w + i) for i in range(nu)]
    if not wrap: edge2 += [(j * w + nu, (j + 1) * w + nu) for j in range(nv)] + [((j + 1) * w, j * w) for j in range(nv)]
    fs += [(b, a, a + o, b + o) for a, b in edge + edge2]
    return vs, fs

# ---- what things are made of: colour, glow, roughness, crystal and bump, out of nodes ----
class N:
    def __init__(s, mat): s.t = mat.node_tree; s.t.nodes.clear()
    def n(s, kind, **k):
        x = s.t.nodes.new("ShaderNode" + kind)
        for a, v in k.items():
            if hasattr(x, a) and a not in ("Scale",): setattr(x, a, v)
        return x
    def put(s, sock, v):
        if isinstance(v, bpy.types.NodeSocket): s.t.links.new(v, sock)
        elif v is not None: sock.default_value = (tuple(v) + (1.0,))[:4] if isinstance(v, tuple) and sock.type == 'RGBA' else v
    def m(s, op, a, b=None, c=None, sat=False):
        x = s.n("Math", operation=op, use_clamp=sat); s.put(x.inputs[0], a)
        if b is not None: s.put(x.inputs[1], b)
        if c is not None: s.put(x.inputs[2], c)
        return x.outputs[0]
    def step(s, a, b, x):
        r = s.n("MapRange", interpolation_type='SMOOTHSTEP'); s.put(r.inputs[0], x); s.put(r.inputs[1], a); s.put(r.inputs[2], b); return r.outputs[0]
    def mix(s, f, a, b, blend='MIX'):
        x = s.n("Mix", data_type='RGBA', blend_type=blend); s.put(x.inputs[0], f); s.put(x.inputs[6], a); s.put(x.inputs[7], b); return x.outputs[2]
    def pos(s, scale=(1, 1, 1), off=0.0):
        g = s.n("NewGeometry").outputs["Position"]; a = s.n("VectorMath", operation='MULTIPLY'); s.put(a.inputs[0], g); a.inputs[1].default_value = scale
        b = s.n("VectorMath", operation='ADD'); s.put(b.inputs[0], a.outputs[0]); b.inputs[1].default_value = (off, off * 1.3, -off); return b.outputs[0]
    def noise(s, p, scale, detail=5.0, rough=0.55, warp=0.0):
        x = s.n("TexNoise"); s.put(x.inputs["Vector"], p); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = detail; x.inputs["Roughness"].default_value = rough; x.inputs["Distortion"].default_value = warp; return x.outputs[0]
    def cells(s, p, scale, feature='DISTANCE_TO_EDGE', out=0):
        x = s.n("TexVoronoi", feature=feature); s.put(x.inputs["Vector"], p); x.inputs["Scale"].default_value = scale; return x.outputs[out]
    def warped(s, p, scale, amt):
        x = s.n("TexNoise"); s.put(x.inputs["Vector"], p); x.inputs["Scale"].default_value = scale; x.inputs["Detail"].default_value = 3
        a = s.n("VectorMath", operation='MULTIPLY_ADD'); s.put(a.inputs[0], x.outputs[1]); a.inputs[1].default_value = (amt,) * 3; s.put(a.inputs[2], p); return a.outputs[0]
    def ao(s, dist, inside=False, samples=12, local=False):
        x = s.n("AmbientOcclusion", inside=inside, samples=samples, only_local=local); x.inputs["Distance"].default_value = dist; return x.outputs[1]
    def edge(s, r):
        """1 on worn edges, 0 on faces"""
        b = s.n("Bevel", samples=8); b.inputs["Radius"].default_value = r; g = s.n("NewGeometry").outputs["True Normal"]
        d = s.n("VectorMath", operation='DOT_PRODUCT'); s.put(d.inputs[0], b.outputs[0]); s.put(d.inputs[1], g); return s.step(0.995, 0.8, d.outputs["Value"])
    def up(s):
        x = s.n("SeparateXYZ"); s.put(x.inputs[0], s.n("NewGeometry").outputs["Normal"]); return x.outputs[2]
    def attr(s, a, out="Fac"): x = s.n("Attribute", attribute_name=a); return x.outputs[out]

def paint_rock(k, dark=(0.018, 0.022, 0.045), mid=(0.115, 0.14, 0.23), pale=(0.36, 0.40, 0.55), vein=(0.10, 0.42, 1.0), moss=(0.02, 0.10, 0.085)):
    p = k.pos(); w = k.warped(p, 1.3, 0.55)
    big = k.noise(p, 1.1, 4); fine = k.noise(p, 9, 8, 0.65); lay = k.noise(k.pos((0.7, 0.7, 5.0), 3), 1.6, 4, 0.5, 0.6)
    ce = k.cells(w, 1.05); crack = k.step(0.05, 0.0, ce); ce2 = k.cells(k.warped(p, 4, 0.2), 5.2); chip = k.step(0.045, 0.0, ce2)
    gate = k.step(0.50, 0.60, k.noise(p, 0.9, 2)); edge = k.edge(0.035)
    lit = k.m('MULTIPLY', k.m('MULTIPLY', k.step(0.02, 0.004, ce), gate), k.step(0.02, 0.25, k.attr("t")))
    c = k.mix(k.step(0.3, 0.75, k.m('ADD', k.m('MULTIPLY', big, 0.6), k.m('MULTIPLY', fine, 0.4))), dark, mid)
    c = k.mix(k.m('MULTIPLY', k.step(0.5, 0.7, lay), 0.35), c, pale)
    c = k.mix(k.m("MULTIPLY", edge, k.step(0.3, 0.5, fine)), c, (0.42, 0.50, 0.68))
    c = k.mix(k.m('MULTIPLY', k.m('MULTIPLY', k.step(0.45, 0.85, k.up()), k.step(0.48, 0.6, k.noise(p, 2.2, 6))), 0.8), c, moss)
    c = k.mix(k.m('MULTIPLY', k.m('MAXIMUM', crack, k.m('MULTIPLY', chip, 0.45)), 0.85), c, (0.004, 0.006, 0.015))
    c = k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY')
    c = k.mix(1.0, c, k.shade(0.9), 'MULTIPLY')
    c = k.mix(k.m('MULTIPLY', k.step(0.09, 0.0, ce), k.m('MULTIPLY', gate, k.m('MULTIPLY', k.step(0.02, 0.25, k.attr("t")), 0.55))), c, vein)
    c = k.mix(lit, c, (0.35, 0.8, 1.0))
    h = k.m('SUBTRACT', k.m('ADD', k.m('MULTIPLY', fine, 0.35), k.m('ADD', k.m('MULTIPLY', lay, 0.25), k.m('MULTIPLY', big, 0.3))), k.m('ADD', k.m('MULTIPLY', k.step(0.09, 0.0, ce), 0.75), k.m('MULTIPLY', chip, 0.28)))
    return c, k.m('MAXIMUM', lit, k.m('MULTIPLY', k.m('MULTIPLY', k.step(0.09, 0.0, ce), gate), k.m('MULTIPLY', k.step(0.02, 0.25, k.attr("t")), 0.3))), k.m('SUBTRACT', 0.88, k.m('MULTIPLY', edge, 0.25)), 0.0, h, 0.07, 0.016
def paint_crystal(k, deep=(0.004, 0.022, 0.20), mid=(0.02, 0.22, 0.85), pale=(0.42, 0.86, 1.0)):
    p = k.pos(); t = k.attr("t"); st = k.noise(k.warped(k.pos((3.2, 3.2, 0.8)), 2.0, 0.6), 2.2, 3, 0.5); sh = k.cells(k.warped(p, 2.5, 0.25), 3.1, 'F1', 1)
    bw = k.n("RGBToBW"); k.put(bw.inputs[0], sh); tone = bw.outputs[0]
    e = k.edge(0.03); tt = k.m('ADD', t, k.m('MULTIPLY', k.m('SUBTRACT', st, 0.5), 0.7))
    c = k.mix(k.step(0.0, 0.5, tt), deep, mid); c = k.mix(k.step(0.5, 1.15, tt), c, pale)
    c = k.mix(k.m('MULTIPLY', k.step(0.35, 0.75, tone), 0.3), c, pale); c = k.mix(k.m('MULTIPLY', e, 0.75), c, (0.75, 0.96, 1.0))
    c = k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY'); c = k.mix(1.0, c, k.shade(0.5), 'MULTIPLY')
    g = k.m('ADD', k.m('MULTIPLY', k.step(0.15, 1.1, tt), 0.5), k.m('MULTIPLY', e, 0.3), sat=True)
    return c, g, k.m('ADD', 0.12, k.m('MULTIPLY', st, 0.15)), 1.0, k.m('ADD', k.m('MULTIPLY', tone, 0.4), k.m('MULTIPLY', st, 0.3)), 0.035, 0.02
def paint_light(k, a=(0.05, 0.4, 1.0), b=(0.75, 0.97, 1.0)):
    n = k.cells(k.warped(k.pos(), 3, 0.3), 5.0); c = k.mix(k.step(0.0, 0.25, n), b, a)
    c = k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY')
    return c, 1.0, 0.3, 0.6, k.m('MULTIPLY', n, 1.0), 0.03, 0.01
def paint_bone(k, dark=(0.10, 0.065, 0.035), mid=(0.50, 0.40, 0.25), pale=(0.85, 0.78, 0.60)):
    p = k.pos(); f = k.noise(p, 14, 7, 0.6); s = k.noise(k.pos((5, 5, 1.2), 1), 5, 4); c1 = k.step(0.02, 0.0, k.cells(k.warped(p, 5, 0.2), 3.6))
    c1 = k.m('MULTIPLY', c1, k.step(0.45, 0.6, k.noise(p, 2.3, 2)))
    c = k.mix(k.step(0.3, 0.7, s), mid, pale); c = k.mix(k.m('MULTIPLY', k.step(0.55, 0.75, f), 0.45), c, dark); c = k.mix(k.m('MULTIPLY', k.edge(0.02), 0.5), c, (0.95, 0.9, 0.75))
    ao = k.shade(1.0); c = k.mix(k.step(0.75, 0.25, k.last), c, dark); c = k.mix(c1, c, (0.03, 0.02, 0.012)); c = k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY')
    c = k.mix(1.0, c, ao, 'MULTIPLY'); t = k.attr("t"); c = k.mix(t, c, (0.45, 1.0, 0.72))
    return c, t, 0.62, 0.0, k.m('SUBTRACT', k.m('ADD', k.m('MULTIPLY', f, 0.3), k.m('MULTIPLY', s, 0.3)), k.m('MULTIPLY', c1, 0.7)), 0.03, 0.01
def paint_cloth(k, dark=(0.006, 0.013, 0.02), mid=(0.022, 0.055, 0.07), pale=(0.085, 0.16, 0.17), hem=(0.10, 0.75, 0.48)):
    p = k.pos(); a = k.noise(k.pos((2.2, 2.2, 0.5)), 2.0, 6, 0.6); f = k.noise(p, 26, 3); t = k.attr("t")
    wx = k.n("TexWave", wave_type='BANDS', bands_direction='Z'); k.put(wx.inputs["Vector"], p); wx.inputs["Scale"].default_value = 2.2; wx.inputs["Distortion"].default_value = 1.2
    c = k.mix(k.step(0.35, 0.7, a), dark, mid); c = k.mix(k.m('MULTIPLY', k.step(0.5, 0.75, f), 0.35), c, pale); c = k.mix(k.m('MULTIPLY', k.edge(0.03), 0.6), c, pale)
    c = k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY'); c = k.mix(1.0, c, k.shade(1.0), 'MULTIPLY')
    g = k.m('MULTIPLY', k.m('POWER', t, 1.5), k.m('ADD', 0.35, k.m('MULTIPLY', k.step(0.4, 0.65, k.noise(k.pos((3, 3, 0.7)), 3, 4)), 0.65)))
    c = k.mix(k.m('MULTIPLY', g, 0.9, sat=True), c, hem)
    return c, k.m('MULTIPLY', g, 0.6), 0.92, 0.0, k.m('ADD', k.m('MULTIPLY', a, 0.5), k.m('ADD', k.m('MULTIPLY', wx.outputs[1], 0.05), k.m('MULTIPLY', f, 0.25))), 0.035, 0.008
def paint_iron(k):
    p = k.pos(); f = k.noise(p, 12, 8, 0.65); r = k.step(0.5, 0.66, k.noise(p, 4.5, 7, 0.65)); e = k.edge(0.015)
    c = k.mix(k.step(0.3, 0.7, f), (0.018, 0.02, 0.028), (0.06, 0.065, 0.08)); c = k.mix(k.m('MULTIPLY', r, 0.75), c, (0.10, 0.038, 0.014)); c = k.mix(k.m('MULTIPLY', e, 0.7), c, (0.33, 0.33, 0.35)); c = k.mix(1.0, c, k.shade(0.9), 'MULTIPLY')
    t = k.attr("t"); c = k.mix(k.m('MULTIPLY', t, 0.5), c, (0.2, 0.9, 0.6))
    return c, k.m('MULTIPLY', t, 0.35), k.m('ADD', 0.42, k.m('MULTIPLY', r, 0.4)), 0.0, k.m('ADD', k.m('MULTIPLY', f, 0.6), k.m('MULTIPLY', r, 0.3)), 0.02, 0.006
def paint_wood(k, dark=(0.028, 0.017, 0.012), mid=(0.12, 0.075, 0.045), pale=(0.34, 0.24, 0.15)):
    p = k.pos(); g = k.noise(k.warped(k.pos((7, 7, 0.9)), 1.5, 0.5), 2.6, 6, 0.6); f = k.noise(p, 11, 5)
    c = k.mix(k.step(0.35, 0.62, g), dark, mid); c = k.mix(k.m('MULTIPLY', k.edge(0.03), 0.6), c, pale); c = k.mix(k.m('MULTIPLY', k.step(0.55, 0.7, f), 0.3), c, pale)
    c = k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY'); c = k.mix(1.0, c, k.shade(1.0), 'MULTIPLY')
    return c, 0.0, 0.85, 0.0, k.m('ADD', k.m('MULTIPLY', g, 0.8), k.m('MULTIPLY', f, 0.15)), 0.05, 0.02
def paint_wax(k):
    p = k.pos(); f = k.noise(p, 5, 4); t = k.attr("t"); c = k.mix(k.step(0.3, 0.7, f), (0.52, 0.44, 0.30), (0.86, 0.80, 0.62)); c = k.mix(1.0, c, k.shade(0.7), 'MULTIPLY'); c = k.mix(t, c, (0.65, 1.0, 0.75))
    return c, k.m('MULTIPLY', t, 0.7), 0.4, 0.0, f, 0.02, 0.01
def paint_flame(k): return k.mix(k.attr("t"), (0.75, 1.0, 0.85), (0.08, 0.85, 0.5)), 1.0, 0.5, 0.0, 0.0, 0.0, 0.0
def paint_cap(k, dark=(0.012, 0.055, 0.07), mid=(0.03, 0.17, 0.18), pale=(0.42, 0.62, 0.50)):
    """a mushroom's skin: t is how near the rim"""
    p = k.pos(); a = k.noise(k.pos((1, 1, 0.6)), 3.2, 6, 0.6); f = k.noise(p, 15, 5); t = k.attr("t")
    c = k.mix(k.step(0.3, 0.7, a), dark, mid); c = k.mix(k.m('MULTIPLY', k.step(0.75, 1.0, t), 0.85), c, pale); c = k.mix(k.m('MULTIPLY', k.step(0.56, 0.7, f), 0.3), c, pale); c = k.mix(1.0, c, k.attr("tint", "Color"), 'MULTIPLY'); c = k.mix(1.0, c, k.shade(0.9), 'MULTIPLY')
    return c, k.m('MULTIPLY', k.step(0.9, 1.0, t), 0.25), 0.6, 0.0, k.m('ADD', k.m('MULTIPLY', a, 0.8), k.m('MULTIPLY', f, 0.3)), 0.05, 0.015
def paint_gill(k):
    t = k.attr("t"); c = k.mix(t, (0.03, 0.10, 0.09), (0.30, 1.0, 0.68)); return c, k.m('MULTIPLY', t, 0.75), 0.7, 0.0, 0.0, 0.0, 0.0
def paint_dark(k): return k.mix(k.attr("t"), (0.004, 0.006, 0.008), (0.03, 0.35, 0.22)), k.m('MULTIPLY', k.attr("t"), 0.5), 0.95, 0.0, 0.0, 0.0, 0.0
PAINT = {"rock": paint_rock, "crystal": paint_crystal, "light": paint_light, "bone": paint_bone, "cloth": paint_cloth, "iron": paint_iron, "wood": paint_wood, "wax": paint_wax, "flame": paint_flame, "cap": paint_cap, "gill": paint_gill, "dark": paint_dark}
def _shade(k, amt):
    """dark in the corners: a wide one and a tight one"""
    a = k.m('MULTIPLY', k.m('POWER', k.ao(0.9), 1.25), k.m('POWER', k.ao(0.16), 0.8)); k.last = a; b = k.m('ADD', k.m('MULTIPLY', a, amt), 1.0 - amt)
    x = k.n("CombineColor"); [k.put(x.inputs[i], b) for i in range(3)]; return x.outputs[0]
N.shade = _shade

def make(b, size=2048):
    """Mesh, bones, pictures, .glb"""
    t0 = time.time(); os.makedirs(PICS, exist_ok=True); os.makedirs(MODELS, exist_ok=True)
    me = bpy.data.meshes.new(b.name); me.from_pydata([tuple(p) for p in b.v], [], b.f)
    for m in b.mats: x = bpy.data.materials.new(m); x.use_nodes = True; me.materials.append(x)
    idx = {m: i for i, m in enumerate(b.mats)}
    for p, m in zip(me.polygons, b.fm): p.material_index = idx[m]
    at = me.attributes.new("t", 'FLOAT', 'POINT'); at.data.foreach_set("value", [float(x) for x in b.t])
    ti = me.color_attributes.new("tint", 'FLOAT_COLOR', 'POINT')
    for i, c in enumerate(b.tint): ti.data[i].color = (*c, 1.0)
    ob = bpy.data.objects.new(b.name, me); bpy.context.collection.objects.link(ob)
    for name in b.bones: ob.vertex_groups.new(name=name)
    for i, w in enumerate(b.w):
        s = sum(w.values()) or 1.0
        for name, k in sorted(w.items(), key=lambda q: -q[1])[:4]:
            if k / s > 0.004: ob.vertex_groups[name].add([i], k / s, 'REPLACE')
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3])
    bm.to_mesh(me); bm.free(); me.shade_smooth()
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); bpy.context.view_layer.objects.active = ob
    wn = ob.modifiers.new("wn", 'WEIGHTED_NORMAL'); wn.mode = 'FACE_AREA'; wn.weight = 70; bpy.ops.object.modifier_apply(modifier="wn")
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(58), island_margin=0.0025, area_weight=0.6)
    bpy.ops.object.mode_set(mode='OBJECT')
    print("%s: %d tris, %d verts, %d bones, uv after %.0f s" % (b.name, len(me.polygons), len(me.vertices), len(b.bones), time.time() - t0), flush=True)
    if opt("bake", 1):
        sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = opt("samples", 8); sc.cycles.use_denoising = False
        try:
            pr = bpy.context.preferences.addons["cycles"].preferences; pr.compute_device_type = 'OPTIX'; pr.get_devices()
            for d in pr.devices: d.use = d.type == 'OPTIX'
            sc.cycles.device = 'GPU'
        except Exception as e: print("CPU", e)
        sc.render.bake.margin = 8; size = opt("size", size); parts = {}
        for m in b.mats:
            k = N(me.materials[idx[m]]); c, g, r, x, h, dist, rad = PAINT[m](k)
            out = k.n("OutputMaterial"); em = k.n("Emission"); bs = k.n("BsdfPrincipled"); img = k.n("TexImage"); k.t.nodes.active = img
            mk = k.n("CombineColor"); k.put(mk.inputs[0], g); k.put(mk.inputs[1], r); k.put(mk.inputs[2], x)
            nrm = None
            if rad > 0: bv = k.n("Bevel", samples=8); bv.inputs["Radius"].default_value = rad; nrm = bv.outputs[0]
            if dist > 0: bu = k.n("Bump"); bu.inputs["Strength"].default_value = 1.0; bu.inputs["Distance"].default_value = dist; k.put(bu.inputs["Height"], h); k.put(bu.inputs["Normal"], nrm); nrm = bu.outputs[0]
            if nrm: k.put(bs.inputs["Normal"], nrm)
            parts[m] = (k, c, mk.outputs[0], em, bs, img, out)
        for what in ("color", "mask", "normal"):
            im = bpy.data.images.new(b.name + "_" + what, size, size, alpha=False, float_buffer=False); im.colorspace_settings.name = 'sRGB' if what == "color" else 'Non-Color'
            for k, c, mk, em, bs, img, out in parts.values():
                img.image = im
                if what == "normal": k.t.links.new(bs.outputs[0], out.inputs[0])
                else: k.put(em.inputs[0], c if what == "color" else mk) if not isinstance(c if what == "color" else mk, tuple) else None; k.t.links.new(em.outputs[0], out.inputs[0])
            sc.cycles.samples = opt("samples", 24 if what == "color" else 8)
            bpy.ops.object.bake(type='NORMAL' if what == "normal" else 'EMIT', margin=8)
            im.filepath_raw = os.path.join(PICS, "%s_%s.png" % (b.name, what)); im.file_format = 'PNG'; im.save(); print("  baked", what, "%.0f s" % (time.time() - t0), flush=True)
    # one material out, bones that stand like the world
    me.materials.clear(); me.materials.append(bpy.data.materials.new("body"))
    for p in me.polygons: p.material_index = 0
    for a in ("t", "tint"): me.attributes.remove(me.attributes[a])
    arm = bpy.data.armatures.new("Bones"); ao = bpy.data.objects.new("Bones", arm); bpy.context.collection.objects.link(ao)
    ob.select_set(False); bpy.context.view_layer.objects.active = ao; ao.select_set(True); bpy.ops.object.mode_set(mode='EDIT')
    for name, (par, p) in b.bones.items():
        e = arm.edit_bones.new(name); e.head = p; e.tail = V(p) + V((0, 0.12, 0)); e.roll = 0.0
        if par: e.parent = arm.edit_bones[par]
    bpy.ops.object.mode_set(mode='OBJECT'); ob.parent = ao; md = ob.modifiers.new("arm", 'ARMATURE'); md.object = ao
    ob.select_set(True)
    p = os.path.join(MODELS, b.name + ".glb")
    bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_yup=True, export_materials='NONE', export_vertex_color='NONE', export_animations=False, export_normals=True, export_skins=True, export_def_bones=False)
    print("%s.glb %.0f KB, all in %.0f s" % (b.name, os.path.getsize(p) / 1024, time.time() - t0), flush=True)
    return ob

def look(b, ob, path, views, res=(700, 900)):
    """a quick picture with the baked maps, to check without the game (pics=<folder>)"""
    m = bpy.data.materials.new("look"); m.use_nodes = True; k = N(m); c = k.n("TexImage"); c.image = bpy.data.images[b.name + "_color"]; q = k.n("TexImage"); q.image = bpy.data.images[b.name + "_mask"]; n = k.n("TexImage"); n.image = bpy.data.images[b.name + "_normal"]
    nm = k.n("NormalMap"); k.put(nm.inputs[1], n.outputs[0]); s = k.n("SeparateColor"); k.put(s.inputs[0], q.outputs[0]); bs = k.n("BsdfPrincipled"); k.put(bs.inputs["Base Color"], c.outputs[0]); k.put(bs.inputs["Roughness"], s.outputs[1]); k.put(bs.inputs["Normal"], nm.outputs[0]); k.put(bs.inputs["Emission Color"], c.outputs[0]); k.put(bs.inputs["Emission Strength"], k.m('MULTIPLY', s.outputs[0], 2.0))
    k.put(k.n("OutputMaterial").inputs[0], bs.outputs[0]); ob.data.materials.clear(); ob.data.materials.append(m)
    sc = bpy.context.scene; w = bpy.data.worlds.new("w"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.09, 0.11, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
    for rot, e, col in (((0.9, 0.0, 0.6), 3.5, (1, 0.95, 0.88)), ((1.2, 0, 3.6), 3.0, (0.4, 0.9, 0.9))):
        l = bpy.data.lights.new("s", 'SUN'); l.energy = e; l.color = col; o = bpy.data.objects.new("s", l); o.rotation_euler = rot; bpy.context.collection.objects.link(o)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c")); bpy.context.collection.objects.link(cam); sc.camera = cam; cam.data.lens = 50; sc.render.resolution_x, sc.render.resolution_y = res; sc.cycles.samples = 24; sc.cycles.use_denoising = False
    sc.view_settings.view_transform = 'Standard'
    for i, (a, el, d, z) in enumerate(views):
        t = V((0, 0, z)); cam.location = t + V((math.sin(a) * d * math.cos(el), -math.cos(a) * d * math.cos(el), math.sin(el) * d)); cam.rotation_euler = (t - cam.location).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = "%s_%d.jpg" % (path, i); sc.render.image_settings.file_format = 'JPEG'; bpy.ops.render.render(write_still=True)
for _o in list(bpy.data.objects): bpy.data.objects.remove(_o)
