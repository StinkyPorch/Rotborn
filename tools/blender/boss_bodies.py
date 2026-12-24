"""Builds models/enemies/rot_king.glb, lantern_keeper.glb and crystal_warden.glb: the bosses' bodies.
Run:  blender -b -P tools/blender/boss_bodies.py -- [king keeper warden]
One mesh each, about 1.9 units tall round the origin, facing -Y (Godot +Z), arms hanging. meshy_rig.gd gives it
bones and walks it: joint spots in its SPECS. Colour in the vertices (sRGB), UV.x how much a spot glows,
second UV.x (bone number + 1) / 16 for what belongs stiffly to one bone (0: the nearest bones share it)."""
import sys, os, math
HERE_ = os.path.dirname(os.path.abspath(__file__))
WHICH = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
sys.argv = [sys.argv[0], "--", "none"]
_src = open(os.path.join(HERE_, "boss_kit.py"), encoding="utf-8").read().split("for o in list(bpy.data.objects)")[0]
exec(compile(_src, "boss_kit.py", "exec"))
HIPS, CHEST, HEAD, ARM_L, FORE_L, ARM_R, FORE_R, THIGH_L, SHIN_L, THIGH_R, SHIN_R = range(11)
PIN = -1
class B(M):
    def __init__(s): super().__init__(); s.b = []
    def add(s, vs, fs, *a, **k):
        super().add(vs, fs, *a, **k); s.b += [PIN] * len(vs)
def bone(b):
    global PIN; PIN = b
def RX(a): return Matrix.Rotation(a, 4, 'X')
def RY(a): return Matrix.Rotation(a, 4, 'Y')
def RZ(a): return Matrix.Rotation(a, 4, 'Z')
def S_(k): return Matrix.Scale(k, 4)
def ball(m, p, r, col, glow=0.0, rough=0.06, seed=0, sq=(1, 1, 1)):   # (the kit's, but small ones cost less)
    vs, fs = blob(1 if r < 0.05 else (2 if r < 0.15 else 3), (r * sq[0], r * sq[1], r * sq[2]), rough, 6, seed); m.add(vs, fs, col, glow, 0, T(V(p)))
def ridge(p, f, o=0.0): return 1.0 - abs(n3(p, f, o)) * 2.0

def melt(t, voxel, smooth=4, push=None):
    """Runs the pieces of t into one skin. push(position, normal) -> how far out"""
    me = bpy.data.meshes.new("melt"); me.from_pydata(t.v, [], t.f)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("melt", me); bpy.context.collection.objects.link(ob)
    a = ob.modifiers.new("r", 'REMESH'); a.mode = 'VOXEL'; a.voxel_size = voxel
    b = ob.modifiers.new("s", 'SMOOTH'); b.iterations = smooth; b.factor = 0.5
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()); g = ev.to_mesh()
    vs = [v.co.copy() for v in g.vertices]; ns = [v.normal.copy() for v in g.vertices]; fs = [tuple(f.vertices) for f in g.polygons]
    ev.to_mesh_clear(); bpy.data.objects.remove(ob)
    if push: vs = [p + n * push(p, n) for p, n in zip(vs, ns)]
    return vs, fs, ns

def sheet(m, fn, nu, nv, col, glow):
    """A cloth: fn(u, v) for u, v in 0..1"""
    vs = [V(fn(i / nu, j / nv)) for j in range(nv + 1) for i in range(nu + 1)]; w = nu + 1
    m.add(vs, [(j * w + i, j * w + i + 1, (j + 1) * w + i + 1, (j + 1) * w + i) for j in range(nv) for i in range(nu)], col, glow)

def hang_shelf(m, at, turn, tilt, w, d, th, col, seed, glow=0.35):
    t = M(); shelf(t, (0, 0, 0), w, d, th, seed, col, 12, 0.0, glow); m.join(t, T(V(at)) @ RZ(turn) @ RX(tilt))

def done(m, name, angle=50, ao=1.0):
    finish(m, name, angle, ao, 0.4, ground=False)
    me = OBJS[-1].data; uv = me.uv_layers.new(name="Bone")
    for l in me.loops: uv.data[l.index].uv = ((m.b[l.vertex_index] + 1) / 16.0, 0.0)
    me.uv_layers.active_index = 0
    export(name)

# ---------------- The Rot King: a barrel of old bark under a torn red cap, embers in the cracks ----------------
FIRE = (1.0, 0.42, 0.1)
def king():
    global GILL
    m = B(); t = M(); rr = random.Random(4)
    ball(t, (0, 0.03, -0.32), 0.29, 0, sq=(1.05, 0.85, 0.75)); ball(t, (0, -0.1, -0.1), 0.36, 0, sq=(1.05, 0.95, 0.92))
    ball(t, (0, 0.02, 0.2), 0.36, 0, sq=(1.12, 0.8, 0.72)); ball(t, (0, 0.17, 0.27), 0.3, 0, sq=(1.1, 0.75, 0.8))
    rod(t, [(0, 0.02, 0.3), (0, -0.05, 0.45), (0, -0.09, 0.62)], [0.22, 0.17, 0.17], 0, 0, 14)
    ball(t, (0, -0.13, 0.55), 0.2, 0, sq=(1.05, 1, 0.95)); ball(t, (0, -0.25, 0.43), 0.125, 0, sq=(1.25, 0.85, 0.75))
    rod(t, [(-0.17, -0.25, 0.655), (0, -0.325, 0.6), (0.17, -0.25, 0.655)], [0.04, 0.055, 0.04], 0, 0, 8)          # a frown
    rod(t, [(0, -0.31, 0.6), (0, -0.36, 0.52)], [0.035, 0.05], 0, 0, 8)
    for s in (1, -1):
        ball(t, (s * 0.12, -0.29, 0.5), 0.05, 0)
        ball(t, (s * 0.44, 0.03, 0.33), 0.19, 0)
        rod(t, [(s * 0.42, 0.03, 0.32), (s * 0.55, 0.02, 0.12), (s * 0.62, 0.0, -0.05), (s * 0.66, -0.04, -0.25), (s * 0.66, -0.06, -0.42)], [0.15, 0.115, 0.115, 0.15, 0.1], 0, 0, 12)
        ball(t, (s * 0.66, -0.07, -0.49), 0.1, 0, sq=(0.8, 1.05, 1.0))

        rod(t, [(s * 0.19, 0.0, -0.36), (s * 0.25, 0.0, -0.62), (s * 0.28, 0.01, -0.88)], [0.19, 0.155, 0.17], 0, 0, 12)
        for k in range(5):   # roots for toes
            a = -math.pi / 2 + (k - 2) * 0.62; r = 0.27 + 0.03 * (k % 2)
            rod(t, [(s * 0.28, 0.0, -0.85), (s * 0.28 + math.cos(a) * r * 0.65, math.sin(a) * r * 0.65, -0.88), (s * 0.28 + math.cos(a) * r, math.sin(a) * r, -0.935)], [0.085, 0.06, 0.025], 0, 0, 7)
    def bark(p, n):
        q = (p.x, p.y, p.z * 0.33)
        return 0.05 * max(0.0, ridge(q, 7.5, 2)) ** 1.5 + 0.012 * n3(p, 20, 5) - 0.026
    vs, fs, ns = melt(t, 0.023, 3, bark)
    def crack(p):   # embers under the skin: thin veins over the belly and chest, a few down the arms
        q = V((p.x, p.y, p.z * 0.55)); w = 1.0 - abs(n3(q, 5.4, 7.3)) / 0.06
        body = sstep(0.42, 0.1, abs(p.x)) * sstep(-0.42, -0.2, p.z) * sstep(0.42, 0.25, p.z) * sstep(0.05, -0.12, p.y)
        return clamp(w) * clamp(body + 0.45 * sstep(0.5, 0.58, abs(p.x)) * sstep(-0.42, -0.3, p.z))
    def skin(i, p):
        q = (p.x, p.y, p.z * 0.33); k = clamp(0.25 + 0.35 * n3((p.x, p.y, p.z * 0.4), 6.5, 3) + 0.75 * max(0.0, ridge(q, 7.5, 2)) ** 1.5)
        c = mix((0.105, 0.055, 0.075), (0.5, 0.33, 0.27), k)
        c = mix(c, (0.62, 0.47, 0.4), 0.55 * sstep(0.35, 0.55, p.z) * sstep(0.0, -0.15, p.y))   # a paler face
        c = mix(c, (0.23, 0.3, 0.16), 0.75 * sstep(0.25, 0.8, ns[i].z) * sstep(-0.05, 0.3, n3(p, 5, 9) + 0.15))   # moss where it lies flat
        c = mix(c, (0.13, 0.075, 0.09), sstep(-0.62, -0.95, p.z) * 0.6)
        return mix(c, FIRE, crack(p))
    m.add(vs, fs, skin, lambda i, p: crack(p))
    claw = lambda i, p: mix((0.8, 0.7, 0.52), (0.27, 0.16, 0.15), sstep(-0.72, -0.62, p.z))
    for s, b in ((1, FORE_L), (-1, FORE_R)):   # hands like roots, black-nailed
        bone(b); g = 0.0 if s > 0 else 1.0
        for k in range(4):
            y = -0.16 + 0.062 * k; x = s * 0.675
            rod(m, [(x, y, -0.47), (x + s * 0.035, y * 1.2, -0.58), (x + s * (0.02 - 0.07 * g), y * 1.25 - 0.02, -0.67 + 0.03 * g), (x - s * (0.02 + 0.1 * g), y * 1.25 - 0.03, -0.76 + 0.11 * g)], [0.047, 0.043, 0.034, 0.004], claw, 0, 8)
        rod(m, [(s * 0.61, -0.13, -0.44), (s * 0.545, -0.2, -0.52), (s * 0.54, -0.22, -0.6), (s * 0.565, -0.22, -0.68)], [0.05, 0.042, 0.032, 0.004], claw, 0, 8)
    bone(HEAD)
    for s in (1, -1):
        ball(m, (s * 0.088, -0.288, 0.575), 0.052, (0.05, 0.02, 0.03), 0, 0, 0, (1.15, 0.7, 0.85))
        ball(m, (s * 0.086, -0.312, 0.572), 0.029, (1.0, 0.62, 0.16), 1.0, 0, 0, (1.2, 0.8, 0.75))
        rod(m, [(s * 0.115, -0.32, 0.425), (s * 0.15, -0.385, 0.46), (s * 0.148, -0.395, 0.55)], [0.03, 0.024, 0.003], lambda i, p: mix((0.5, 0.36, 0.22), (0.95, 0.88, 0.7), sstep(0.42, 0.5, p.z)), 0, 8)   # tusks
    rod(m, [(-0.115, -0.31, 0.435), (0, -0.362, 0.45), (0.115, -0.31, 0.435)], [0.012, 0.03, 0.012], (0.09, 0.02, 0.03), 0.0, 8)
    for i in range(7):
        x = (i - 3) * 0.031; rod(m, [(x, -0.372 + abs(x) * 0.42, 0.47), (x, -0.382 + abs(x) * 0.42, 0.432)], [0.013, 0.003], (0.9, 0.82, 0.62), 0, 5)
    for i in range(30):   # a beard of pale threads
        a = lerp(-1.25, 1.25, i / 29); k = 1 - abs(a) / 1.7; l = (0.2 + 0.2 * rr.random()) * k + 0.05
        x, y = math.sin(a) * 0.13, -0.24 - math.cos(a) * 0.1
        rod(m, [(x, y, 0.40), (x * 1.15, y - 0.045, 0.40 - l * 0.45), (x * 0.95 + rr.uniform(-0.03, 0.03), y - 0.02, 0.40 - l)], [0.021, 0.017, 0.002], lambda i, p: mix((0.86, 0.76, 0.6), (0.52, 0.36, 0.3), sstep(0.1, 0.42, p.z)), 0.06, 5)
    old = GILL; GILL = (1.0, 0.5, 0.2)
    c = M(); shroom(c, (0, 0, 0), 0.46, 0.53, "dome", 44, 0.12, (0, 0), (0.52, 0.035, 0.05), 30, False, 3, 0.33, 11, 0.0, 0.0); GILL = old
    for i, p in enumerate(c.v):   # it sags, waves and is torn at the rim
        r = math.hypot(p.x, p.y); a = math.atan2(p.y, p.x)
        if r > 0.2: p.z += (r - 0.2) * (0.13 * math.sin(a * 3 + 1) + 0.07 * math.sin(a * 7)) + 0.22 * (r - 0.2) * max(0.0, -math.sin(a)) ** 2
        if r > 0.44: k = 1 - 0.17 * max(0.0, math.sin(a * 5 + 0.6)) ** 6; p.x *= k; p.y *= k
        if c.g[i] < 0.01: c.c[i] = mix(c.c[i], (0.2, 0.01, 0.03), clamp(0.5 * ridge((math.cos(a) * 0.6, math.sin(a) * 0.6, r * 0.3), 6, 1) - 0.1))
        else: c.g[i] *= 0.6
    m.join(c, T((0, -0.03, 0.585)) @ RX(-0.12))
    c = M(); crown(c); m.join(c, T((0, 0.0, 0.94)) @ RX(-0.13) @ RY(0.09) @ S_(0.6))
    bone(CHEST)   # a mantle of shelves down his back
    for row, (z, y, n, w, sp) in enumerate(((0.4, 0.2, 5, 0.3, 0.52), (0.25, 0.29, 6, 0.28, 0.42), (0.09, 0.27, 5, 0.27, 0.42), (-0.06, 0.2, 4, 0.25, 0.44))):
        for i in range(n):
            a = (i - (n - 1) / 2) * sp; hang_shelf(m, (math.sin(a) * 0.32, y * math.cos(a) - 0.02, z + 0.012 * (i % 2)), -a, -0.55, w, 0.21, 0.05, ((0.5, 0.07, 0.06), (0.42, 0.13, 0.08))[(i + row) % 2], row * 9 + i, 0.3)
    for s, b in ((1, ARM_L), (-1, ARM_R)):
        bone(b)
        for i, (z, w) in enumerate(((0.47, 0.3), (0.36, 0.36), (0.24, 0.27))): hang_shelf(m, (s * (0.5 + 0.02 * i), 0.03, z), -s * math.pi / 2, -0.25, w, 0.2, 0.06, (0.53, 0.07, 0.06), 40 + i, 0.4)
        for i in range(4): spike(m, (s * (0.46 + 0.045 * i), 0.1 - 0.05 * i, 0.46 - 0.03 * i), (s * (0.4 + 0.2 * i), 0.3 - 0.2 * i, 1), 0.17 - 0.02 * i, 0.032, lambda i, p: mix((0.3, 0.2, 0.18), (0.82, 0.72, 0.56), sstep(0, 0.13, p.z)), 0)
    bone(FORE_R)   # the sceptre: a root with a mushroom as big as a man
    def wood(i, p): return mix((0.16, 0.095, 0.08), (0.42, 0.28, 0.2), clamp(0.5 + n3((p.x * 3, p.y, p.z), 9, 1)))
    a, b = V((-0.64, 0.3, -0.36)), V((-0.7, -0.62, -0.6))
    pts = [a.lerp(b, i / 9) + V((0.02 * math.sin(i * 1.9), 0, 0.022 * math.cos(i * 2.3))) for i in range(10)]
    rod(m, pts, [0.022, 0.034, 0.036, 0.034, 0.036, 0.04, 0.043, 0.05, 0.058, 0.065], wood, 0, 9)
    for i in range(5): q = pts[1 + i * 2]; rod(m, [q, q + V((0.05 * math.cos(i * 2.2), -0.05, 0.06 * math.sin(i * 2.2)))], [0.02, 0.004], wood, 0, 5)
    old = GILL; GILL = (1.0, 0.5, 0.2)
    cap(m, pts[8], b - a, 0.27, 0.215, (0.56, 0.04, 0.05), "dome", 8, 12, 0.0, 24, 0.19); GILL = old
    for i in range(7):
        g = TAU_ * i / 7; d = (b - a).normalized(); u = d.orthogonal().normalized(); q = Quaternion(d, g) @ u
        spike(m, V(pts[8]) + d * 0.13 + q * 0.17, q + d * 0.7, 0.12, 0.028, lambda i, p: mix(GOLD_D, GOLD, sstep(0, 0.1, p.z)), 0)
    bone(-1); done(m, "rot_king")

# ---------------- The Lantern Keeper: a skull in a hood, bones in a robe that never touches the floor ----------------
CLOTH = (0.055, 0.095, 0.115); CLOTH_L = (0.17, 0.26, 0.29)
def cage(m, at, k):
    """his lantern: iron, a soul inside, hanging from `at`"""
    t = M()
    for z, r in ((-0.1, 0.1), (-0.24, 0.3), (-0.92, 0.33), (-1.04, 0.16)): rod(t, ring(r, z), [0.034] * 29, IRON, 0.0, 6)
    for i in range(7):
        a = TAU_ * i / 7; rod(t, [(math.cos(a) * r, math.sin(a) * r, z) for r, z in ((0.06, -0.02), (0.3, -0.24), (0.38, -0.58), (0.33, -0.92), (0.1, -1.06))], [0.026] * 5, IRON, 0.0, 6)
    ball(t, (0, 0, -0.62), 0.24, lambda i, p: mix(SOUL, (0.2, 0.8, 0.5), clamp(n3(p, 8) + 0.5)), 1.0, 0.1, 5, (1, 1, 1.15))
    rod(t, [(0, 0, -0.48), (0.03, 0, -0.34), (-0.02, 0, -0.18)], [0.13, 0.07, 0.004], SOUL, 1.0, 8)
    for i in range(4): rod(t, [(0.05 * math.cos(TAU_ * j / 8) * (i % 2), 0.05 * math.cos(TAU_ * j / 8) * (1 - i % 2), 0.05 + 0.11 * i + 0.07 * math.sin(TAU_ * j / 8)) for j in range(9)], [0.018] * 9, IRON, 0.0, 5)
    m.join(t, T(V(at)) @ S_(k))
def chest(p): return sstep(0.19, 0.02, math.hypot(p.x, (p.z - 0.17) * 0.8))
def keeper():
    m = B(); rr = random.Random(9)
    def cloth(i, p):
        c = mix(CLOTH, CLOTH_L, clamp(0.35 + 0.9 * n3((p.x * 2, p.y * 2, p.z * 0.6), 5, 2)))
        if p.y < -0.1: c = mix(c, mix((0.0, 0.02, 0.03), SOUL, chest(p)), sstep(0.235, 0.2, abs(p.x)) * sstep(-0.12, -0.04, p.z) * sstep(0.42, 0.36, p.z))
        return mix(c, SOUL, 0.55 * sstep(-0.62, -0.95, p.z))
    def hem(i, p): return 0.75 * sstep(-0.6, -0.95, p.z) + (chest(p) if p.y < -0.1 else 0.0)
    prof = [(0.17, 0.5), (0.25, 0.42), (0.27, 0.3), (0.235, 0.1), (0.21, -0.08), (0.24, -0.25), (0.30, -0.42), (0.355, -0.58), (0.4, -0.72), (0.43, -0.84)]
    rag = [0.13 * rr.random() + (0.16 if k % 4 == 0 else 0.0) for k in range(60)]
    def robe(u, v):
        x = v * (len(prof) - 1); i = min(int(x), len(prof) - 2); f = x - i; r = lerp(prof[i][0], prof[i + 1][0], f); z = lerp(prof[i][1], prof[i + 1][1], f)
        a = TAU_ * u; k = int(round(u * 60)) % 60; fold = 1 + (0.05 + 0.1 * v) * v * math.sin(a * 11 + 1.5 * math.sin(a * 3) + v * 1.5)
        if v > 0.995: z -= rag[k]
        elif v > 0.93: z -= rag[k] * 0.35
        return (math.cos(a) * r * fold * 1.08, math.sin(a) * r * fold * 0.88 + 0.05 * v * v, z)
    sheet(m, robe, 60, 27, cloth, hem)
    bone(CHEST)
    for i, z in enumerate((0.31, 0.225, 0.14, 0.055, -0.02)):   # ribs over the light in his chest
        w = 0.27 - 0.022 * abs(i - 1); rod(m, [(math.sin(a) * w, -math.cos(a) * (w * 0.93), z - 0.05 * math.cos(a)) for a in [(-1.35 + 2.7 * j / 12) for j in range(13)]], [0.012 + 0.011 * math.cos(-1.35 + 2.7 * j / 12) for j in range(13)], BONE_, 0.05, 6)
    rod(m, [(0, -0.262, 0.31), (0, -0.262, 0.12), (0, -0.23, -0.08)], [0.024, 0.026, 0.012], BONE_, 0.05, 6)
    crag = [0.12 * rr.random() + (0.1 if k % 3 == 0 else 0.0) for k in range(48)]
    def cape(u, v):   # a ragged collar over the shoulders, open in front
        a = -math.pi / 2 + 0.42 + (TAU_ - 0.84) * u; k = int(round(u * 48)) % 48; r = lerp(0.15, 0.4, v ** 0.8) * (1 + 0.06 * v * math.sin(a * 9)); sd = abs(math.cos(a))
        return (math.cos(a) * r * (1 + 0.16 * sd), math.sin(a) * r * 0.9 + 0.02, 0.52 - 0.17 * v ** 1.6 - (0.16 - 0.1 * sd) * v * v - (crag[k] if v > 0.99 else 0))
    sheet(m, cape, 48, 9, lambda i, p: mix(cloth(i, p), (0.24, 0.17, 0.1), 0.25), 0.0)
    # the skull
    bone(HEAD); t = M(); c = V((0, -0.1, 0.66))
    ball(t, c + V((0, 0.02, 0.045)), 0.215, 0, sq=(1, 1.05, 0.95)); ball(t, c + V((0, -0.1, -0.07)), 0.14, 0, sq=(1.05, 0.8, 0.9)); ball(t, c + V((0, -0.115, -0.17)), 0.092, 0, sq=(1.15, 0.85, 0.75))
    for s in (1, -1): rod(t, [c + V((s * 0.06, -0.19, -0.05)), c + V((s * 0.15, -0.13, -0.055)), c + V((s * 0.19, -0.02, -0.02))], [0.045, 0.045, 0.03], 0, 0, 8)
    rod(t, [c + V((-0.15, -0.145, 0.06)), c + V((0, -0.2, 0.045)), c + V((0.15, -0.145, 0.06))], [0.036, 0.042, 0.036], 0, 0, 8)
    vs, fs, ns = melt(t, 0.013, 3)
    def pit(p):
        q = p - c; k = 0.0
        for s in (1, -1): k = max(k, sstep(1.0, 0.55, math.hypot((q.x - s * 0.083) / 0.074, (q.z + 0.012 - s * q.x * 0.25 + 0.02) / 0.066)))
        nz = (q.z + 0.075) / 0.05; k = max(k, 0.8 * sstep(1.0, 0.5, math.hypot(q.x / (0.03 - 0.013 * nz), nz)))
        return k if q.y < -0.05 else 0.0
    ks = [pit(p) for p in vs]; vs = [p + V((0, 0.085 * k, 0)) for p, k in zip(vs, ks)]
    m.add(vs, fs, lambda i, p: mix(mix((0.62, 0.55, 0.42), (0.88, 0.83, 0.69), clamp(0.55 + n3(p, 9, 1))), (0.05, 0.05, 0.06), max(ks[i], 0.6 * sstep(0.018, 0.0, abs(n3(p, 5.5, 4))) * (p.z > c.z + 0.08))), 0.03)
    for s in (1, -1):
        ball(m, c + V((s * 0.083, -0.165, -0.012)), 0.031, SOUL, 1.0, 0, 0)
        rod(m, [c + V((s * 0.083, -0.18, 0.0)), c + V((s * 0.1, -0.185, 0.05)), c + V((s * 0.115, -0.16, 0.11))], [0.022, 0.014, 0.001], SOUL, 1.0, 6)
    for row, z in ((1, -0.135), (-1, -0.178)):
        for i in range(9):
            a = (i - 4) * 0.21; rod(m, [c + V((math.sin(a) * 0.115, -0.098 - math.cos(a) * 0.098, z)), c + V((math.sin(a) * 0.112, -0.1 - math.cos(a) * 0.098, z - row * 0.036))], [0.0145, 0.0095], (0.9, 0.84, 0.66), 0, 5)
    def hood(u, v):   # round the skull, a crooked peak behind
        a = -math.pi / 2 + 0.62 + (TAU_ - 1.24) * u; e = v * 1.02; r = 0.285 * math.sin(clamp(e, 0, 1) * math.pi * 0.62 + 0.14) ** 0.75
        z = 0.945 - 0.5 * v ** 1.35; b = (1 - v) ** 2.2
        return (math.cos(a) * r * 1.02 + 0.03 * b, -0.055 + math.sin(a) * r * 1.02 + 0.17 * b, z + 0.03 * b)
    sheet(m, hood, 34, 16, cloth, 0.0)
    rod(m, [hood(0, 1 - j / 16) for j in range(17)], [0.022] * 17, CLOTH_L, 0, 6); rod(m, [hood(1, 1 - j / 16) for j in range(17)], [0.022] * 17, CLOTH_L, 0, 6)
    t = M(); candles(t); m.join(t, T((0, -0.02, 0.9)) @ RX(0.1) @ RY(0.06) @ S_(0.74))
    for s, up, lo in ((1, ARM_L, FORE_L), (-1, ARM_R, FORE_R)):
        bone(-1)
        def sleeve(u, v):
            P = [V((s * 0.26, 0.02, 0.36)), V((s * 0.41, 0.02, 0.17)), V((s * 0.5, -0.0, 0.0)), V((s * 0.54, -0.06, -0.17)), V((s * 0.56, -0.09, -0.3))]; R_ = [0.13, 0.12, 0.115, 0.135, 0.18]
            x = v * 4; i = min(int(x), 3); f = x - i; q = P[i].lerp(P[i + 1], f); r = lerp(R_[i], R_[i + 1], f); a = TAU_ * u
            return q + V((math.cos(a) * r, math.sin(a) * r, -0.1 * v ** 4 * (0.5 + 0.5 * math.sin(a * 5)) - 0.09 * v ** 3 * (math.sin(a) > 0)))
        sheet(m, sleeve, 22, 16, cloth, lambda i, p: 0.0)
        bone(lo); h = V((s * 0.56, -0.1, -0.37))
        for o in (0.022, -0.022): rod(m, [(s * 0.51 + o, -0.01, -0.02), h + V((o, 0, 0.02))], [0.02, 0.022], BONE_, 0, 7)
        ball(m, h + V((0, 0, -0.02)), 0.055, BONE_, 0, 0.1, 2, (1, 0.75, 1))
        for k in range(4):
            y = -0.05 + 0.033 * k; cv = 0.06 if s > 0 else 0.02
            P = [h + V((s * 0.0, y, -0.04)), h + V((s * 0.03, y * 1.7, -0.13)), h + V((s * (0.03 - cv * 0.6), y * 2.0 - 0.02, -0.21)), h + V((s * (0.02 - cv * 1.4), y * 2.1 - 0.05, -0.29))]
            rod(m, P, [0.021, 0.018, 0.015, 0.003], lambda i, p: mix(BONE_, (0.2, 0.16, 0.14), 0.7 if i >= 18 else 0), 0, 6)
            for q in P[1:3]: ball(m, q, 0.022, BONE_, 0)
        rod(m, [h + V((-s * 0.03, -0.03, -0.02)), h + V((-s * 0.07, -0.09, -0.08)), h + V((-s * 0.06, -0.13, -0.16))], [0.021, 0.017, 0.003], BONE_, 0, 6)
        if s > 0: cage(m, h + V((0.03, -0.04, -0.3)), 0.31)
    bone(-1); done(m, "lantern_keeper", 60)

# ---------------- The Crystal Warden: boulders held together by the light between them ----------------

ICE = (0.22, 0.52, 1.0); ICE_L = (0.8, 0.96, 1.0)
def warden():
    m = B(); rr = random.Random(12)
    def stone(at, size, n=16, seed=0, turn=(0, 0, 0), glow=0.5, flat=0.7):
        size = [k * 1.13 for k in size]; r2 = random.Random(seed); vs, fs = chisel(r2, *size, n, flat, 0.045)
        bm = bmesh.new(); vv = [bm.verts.new(p) for p in vs]
        for f in fs: bm.faces.new([vv[i] for i in f])
        bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > 0.07], cuts=2, use_grid_fill=True)
        bmesh.ops.triangulate(bm, faces=bm.faces); bm.normal_update(); bm.verts.index_update()
        vs = [v.co + v.normal * 0.004 * n3(v.co, 14, seed) for v in bm.verts]; ns = [v.normal.copy() for v in bm.verts]; fs = [tuple(v.index for v in f.verts) for f in bm.faces]; bm.free()
        xf = T(V(at)) @ RZ(turn[2]) @ RY(turn[1]) @ RX(turn[0])
        def vein(p): return clamp(1 - abs(n3(p, 5.0, seed + 0.7)) / 0.07) * glow
        def col(i, p):
            c = mix((0.12, 0.135, 0.21), (0.5, 0.52, 0.6), clamp(0.42 + n3(p, 6, seed) + 0.35 * ns[i].z + 0.12 * math.sin(p.z * 60 + 4 * n3(p, 5, 1))))
            c = mix(c, (0.2, 0.33, 0.24), 0.6 * sstep(0.55, 0.9, (xf.to_3x3() @ ns[i]).z) * (n3(p, 6, seed + 3) > -0.05))
            return mix(c, (0.35, 0.75, 1.0), vein(p))
        m.add(vs, fs, col, lambda i, p: vein(p), 0, xf)
    def gem(at, d, h, r, glow=0.55, seg=6):
        spike(m, at, d, h, r, lambda i, p: mix(mix((0.05, 0.14, 0.5), ICE, sstep(0, h * 0.45, p.z)), ICE_L, sstep(h * 0.5, h, p.z) * 0.9 + 0.12 * (i % 2)), lambda i, p: glow * (0.35 + 0.65 * sstep(0, h, p.z)), seg)
    def cluster(at, d, n, h, r, seed, spread=0.55):
        q = random.Random(seed); d = V(d).normalized(); u = d.orthogonal().normalized()
        gem(at, d, h, r)
        for i in range(n):
            s = Quaternion(d, TAU_ * i / n + q.random()) @ u; k = q.uniform(0.45, 0.8); gem(V(at) + s * r * 1.1, d + s * spread * q.uniform(0.6, 1.3), h * k, r * q.uniform(0.55, 0.8))
    def light(at, r): vs, fs = chisel(random.Random(3), r * 0.8, r * 0.8, r, 14, 0.4, 0.03); m.add(vs, fs, lambda i, p: mix((0.08, 0.3, 0.95), (0.4, 0.8, 1.0), i % 3 / 2), 0.8, 0, T(V(at)))
    bone(HIPS); stone((0, 0.02, -0.33), (0.29, 0.22, 0.13), 16, 1); light((0, 0, -0.2), 0.14)
    bone(CHEST); stone((0, 0.0, -0.09), (0.25, 0.2, 0.11), 14, 2); light((0, 0, 0.03), 0.16)
    stone((0, 0.05, 0.25), (0.42, 0.27, 0.235), 22, 3, (0.12, 0, 0)); stone((0.2, -0.15, 0.3), (0.19, 0.12, 0.15), 14, 4, (0.1, 0, -0.35)); stone((-0.2, -0.15, 0.3), (0.19, 0.12, 0.15), 14, 5, (0.1, 0, 0.35))
    stone((0, 0.2, 0.42), (0.27, 0.17, 0.14), 14, 6, (0.4, 0, 0))
    cluster((0, -0.2, 0.17), (0, -1, 0.12), 6, 0.2, 0.085, 3, 0.45)   # the heart
    for x, z, h, k in ((0, 0.5, 0.52, 0.075), (0.17, 0.45, 0.4, 0.06), (-0.18, 0.46, 0.44, 0.065), (0.08, 0.3, 0.32, 0.055), (-0.1, 0.24, 0.3, 0.05), (0.27, 0.3, 0.27, 0.05), (-0.28, 0.28, 0.25, 0.045)): cluster((x, 0.25, z), (x * 1.3, 0.75, 0.9), 3, h, k, int(h * 100), 0.4)
    bone(HEAD); light((0, -0.08, 0.47), 0.1); stone((0, -0.16, 0.57), (0.155, 0.15, 0.125), 18, 8, glow=0); stone((0, -0.255, 0.635), (0.17, 0.07, 0.045), 12, 9, (0.35, 0, 0), glow=0); stone((0, -0.235, 0.465), (0.125, 0.09, 0.05), 12, 10, glow=0)
    for s in (1, -1): ball(m, (s * 0.07, -0.3, 0.573), 0.032, ICE_L, 1.0, 0, 0, (1.35, 0.7, 0.6))
    for i in range(5): gem((0.055 * (i - 2), -0.16 + 0.02 * abs(i - 2), 0.66), (0.35 * (i - 2), 0.2, 1.1), 0.27 - 0.055 * abs(i - 2), 0.036, 0.6)
    for s, up, lo, th, sh in ((1, ARM_L, FORE_L, THIGH_L, SHIN_L), (-1, ARM_R, FORE_R, THIGH_R, SHIN_R)):
        o = 0 if s > 0 else 50
        bone(up); stone((s * 0.52, 0.03, 0.36), (0.19, 0.19, 0.165), 18, 20 + o, (0, s * 0.35, 0)); cluster((s * 0.56, 0.05, 0.48), (s * 0.5, 0.15, 1), 5, 0.36 if s > 0 else 0.27, 0.062, 30 + o)
        light((s * 0.56, 0.01, 0.17), 0.085); stone((s * 0.59, 0.0, 0.08), (0.105, 0.11, 0.1), 14, 21 + o, (0, s * 0.3, 0)); light((s * 0.635, 0.0, -0.05), 0.085)
        bone(lo); stone((s * 0.665, -0.03, -0.24), (0.155, 0.16, 0.19), 18, 22 + o, (0, 0, s * 0.2)); stone((s * 0.68, -0.07, -0.5), (0.14, 0.15, 0.115), 16, 23 + o)
        for k in range(4): stone((s * 0.69, -0.17 + 0.075 * k, -0.62), (0.055, 0.036, 0.06), 10, 24 + k + o, glow=0)
        stone((s * 0.57, -0.17, -0.54), (0.04, 0.05, 0.07), 10, 29 + o, glow=0)
        for k in range(3): gem((s * 0.79, -0.1 + 0.075 * k, -0.2 - 0.05 * k), (s, -0.1 + 0.1 * k, 0.75), 0.2 - 0.025 * k, 0.04)
        bone(th); light((s * 0.18, 0, -0.44), 0.1); stone((s * 0.215, 0.0, -0.53), (0.14, 0.145, 0.105), 14, 40 + o)
        bone(sh); light((s * 0.245, 0, -0.64), 0.085); stone((s * 0.26, 0.0, -0.75), (0.145, 0.155, 0.115), 16, 41 + o); stone((s * 0.275, -0.05, -0.885), (0.175, 0.22, 0.062), 16, 42 + o, glow=0)
        gem((s * 0.27, -0.14, -0.72), (s * 0.15, -0.5, 1), 0.17, 0.038)
    bone(CHEST)
    for i, (x, y, z, a) in enumerate(((0.38, -0.02, 0.42, -1.3), (-0.4, 0.06, 0.4, 1.5), (0.2, 0.18, -0.02, -0.5))): hang_shelf(m, (x, y, z), a, 0.0, 0.17, 0.13, 0.03, (0.16, 0.42, 0.44), i, 0.5)
    bone(-1); done(m, "crystal_warden", 14)

BONE_ = BONE
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for f in (king, keeper, warden):
    if not WHICH or f.__name__ in WHICH: f()
