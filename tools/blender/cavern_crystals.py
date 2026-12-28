"""Builds models/caverns/crystals.glb: the map's crystals (2026-12-28), four of them, 1 tall and 0.18 round.
Each is cut like a real quartz: six flat sides with their corners shaved off, six faces to an off-centre point, a twin
grown against it and small ones round the foot. cavern_kit.gd loads it last, so it replaces the older Crystal_a..d.
Colours for shaders/crystal.gdshader: red = height (0 foot, 1 tip), green = how far from the edge of its face
(0 on the edge, 1 = 0.1 or more in), blue = a number of its own for each face.
    blender -b -P tools/blender/cavern_crystals.py"""
import bpy, math, os, random, itertools
from mathutils import Vector, Matrix
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "caverns")
TAU = math.tau

def cut(planes):
    """The faces of the solid inside all planes (normal, distance): each a loop of points, seen from outside"""
    pts = []
    for (a, da), (b, db), (c, dc) in itertools.combinations(planes, 3):
        det = a.dot(b.cross(c))
        if abs(det) < 1e-5: continue
        p = (b.cross(c) * da + c.cross(a) * db + a.cross(b) * dc) / det
        if all(n.dot(p) <= d + 1e-5 for n, d in planes): pts.append(p)
    faces = []
    for n, d in planes:
        on = []
        for p in pts:
            if abs(n.dot(p) - d) < 2e-5 and all((p - q).length > 1e-4 for q in on): on.append(p)
        if len(on) < 3: continue
        mid = sum(on, Vector()) / len(on); u = (on[0] - mid).normalized(); v = n.cross(u)
        on.sort(key=lambda p: math.atan2((p - mid).dot(v), (p - mid).dot(u)))
        faces.append((n, on))
    return faces

def stone(rr, h, r, corners=True):
    """One crystal, h tall, r round"""
    P = [(Vector((0, 0, -1)), 0.06 * h)]
    turn = rr.random() * TAU; side = []
    for k in range(6):
        a = turn + (k + rr.uniform(-0.09, 0.09)) * TAU / 6; lean = rr.uniform(0.015, 0.05) * min(1.0, h / r / 4)
        n = Vector((math.cos(a), math.sin(a), lean)).normalized(); d = r * (0.70 if rr.random() < 0.35 else rr.uniform(0.80, 0.92)); side.append((a, d)); P.append((n, d))
    if corners:
        for k in range(6):
            (a, d), (b, e) = side[k], side[(k + 1) % 6]
            if b < a: b += TAU
            c = (a + b) / 2; far = (d + e) / 2 / math.cos((b - a) / 2)
            P.append((Vector((math.cos(c), math.sin(c), 0.03)).normalized(), far * rr.uniform(0.945, 0.975)))
    tip = Vector((rr.uniform(-0.28, 0.28) * r, rr.uniform(-0.28, 0.28) * r, h))
    for k in range(6):   # the point: steep faces, three big and three small
        a = turn + (k + rr.uniform(-0.08, 0.08)) * TAU / 6; up = rr.uniform(0.40, 0.62)
        n = Vector((math.cos(a) * math.cos(up), math.sin(a) * math.cos(up), math.sin(up)))
        P.append((n, n.dot(tip) + (0.0 if k % 2 else rr.uniform(0.02, 0.10) * r)))
    return cut(P)

def build(name, seed):
    rr = random.Random(seed); V, F, C = [], [], []
    def put(faces, xf):
        rot = xf.to_3x3()
        for n, loop in faces:
            if n.z < -0.99: continue   # (its underside is in the ground)
            pts = [xf @ p for p in loop]; mid = sum(pts, Vector()) / len(pts); own = rr.random(); k = len(pts)
            for i in range(k):
                a, b = pts[i], pts[(i + 1) % k]; e = b - a
                if e.length < 1e-5: continue
                d = ((mid - a) - e * ((mid - a).dot(e) / e.length_squared)).length
                s = len(V); V.extend([a, b, mid]); F.append((s, s + 1, s + 2))
                for p, g in ((a, 0.0), (b, 0.0), (mid, min(1.0, d / 0.1))): C.append((min(1, max(0, p.z)), g, own, 1.0))
    put(stone(rr, 1.0, 0.18), Matrix.Identity(4))
    a0 = rr.random() * TAU
    for k, (h, r, off, lean) in enumerate([(rr.uniform(0.52, 0.66), 0.105, 0.115, rr.uniform(0.10, 0.2)), (rr.uniform(0.28, 0.38), 0.075, 0.15, rr.uniform(0.35, 0.55)), (rr.uniform(0.16, 0.24), 0.055, 0.165, rr.uniform(0.5, 0.8))]):
        a = a0 + k * 2.2 + rr.uniform(-0.3, 0.3)
        put(stone(rr, h, r, k == 0), Matrix.Translation((math.cos(a) * off, math.sin(a) * off, 0)) @ Matrix.Rotation(lean, 4, Vector((-math.sin(a), math.cos(a), 0))))
    me = bpy.data.meshes.new(name); me.from_pydata(V, [], F)
    ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT')
    for i, c in enumerate(C): ca.data[i].color = c
    me.color_attributes.active_color = ca
    uv = me.uv_layers.new(name="UVMap")
    for l in me.loops: uv.data[l.index].uv = (0, 1)
    me.shade_flat(); o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o); print(name, len(F), "triangles")

bpy.ops.wm.read_factory_settings(use_empty=True)
for v in range(4): build("Crystal_" + "abcd"[v], 4100 + v * 13)
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "crystals.glb"), export_format='GLB', use_selection=True, export_yup=True, export_materials='NONE', export_vertex_color='ACTIVE',
    export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False, export_normals=True)
