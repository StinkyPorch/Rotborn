"""Builds models/enemies/pack_leader.glb: the Pack Leader, a wolf as tall as a hero's head and a half, with bones.
Run:  blender -b -P tools/blender/pack_leader.py -- none
In metres, paws on the floor, facing -Y (Godot +Z). beast_rig.gd moves the bones (names below). Colour in the
vertices (sRGB), UV.x how much a spot glows. Helpers: boss_bodies.py."""
import sys, os, math
HERE_ = os.path.dirname(os.path.abspath(__file__))
sys.argv = [sys.argv[0], "--", "none"]
_src = open(os.path.join(HERE_, "boss_bodies.py"), encoding="utf-8").read().split("# ---------------- The Rot King")[0]
exec(compile(_src, "boss_bodies.py", "exec"))

# name, parent, head, tail end (what the skin measures to), how thick, side
BONES = [
    ("pelvis", None, (0, 1.0, 1.42), (0, 0.45, 1.45), 0.42, 0),
    ("spine", "pelvis", (0, 0.45, 1.45), (0, -0.2, 1.52), 0.42, 0),
    ("chest", "spine", (0, -0.2, 1.52), (0, -0.85, 1.6), 0.55, 0),
    ("neck", "chest", (0, -0.85, 1.65), (0, -1.35, 1.92), 0.38, 0),
    ("head", "neck", (0, -1.35, 1.95), (0, -2.2, 1.8), 0.3, 0),
    ("jaw", "head", (0, -1.42, 1.78), (0, -2.05, 1.6), 0.1, 0),
    ("tail1", "pelvis", (0, 1.3, 1.45), (0, 1.75, 1.42), 0.2, 0),
    ("tail2", "tail1", (0, 1.75, 1.42), (0, 2.25, 1.35), 0.15, 0),
    ("tail3", "tail2", (0, 2.25, 1.35), (0, 3.0, 1.5), 0.13, 0),
]
for s, n in ((1, "l"), (-1, "r")):
    BONES += [
        ("f1_" + n, "chest", (s * 0.4, -0.55, 1.42), (s * 0.45, -0.36, 0.86), 0.24, s),
        ("f2_" + n, "f1_" + n, (s * 0.45, -0.36, 0.86), (s * 0.45, -0.56, 0.28), 0.15, s),
        ("f3_" + n, "f2_" + n, (s * 0.45, -0.56, 0.28), (s * 0.45, -0.78, 0.06), 0.14, s),
        ("b1_" + n, "pelvis", (s * 0.3, 1.02, 1.32), (s * 0.38, 0.72, 0.84), 0.26, s),
        ("b2_" + n, "b1_" + n, (s * 0.38, 0.72, 0.84), (s * 0.38, 1.18, 0.46), 0.15, s),
        ("b3_" + n, "b2_" + n, (s * 0.38, 1.18, 0.46), (s * 0.38, 0.96, 0.06), 0.13, s),
    ]
NAMES = [b[0] for b in BONES]
def on(n): bone(NAMES.index(n) if n else -1)

FUR_D = (0.13, 0.075, 0.085); FUR = (0.42, 0.215, 0.17); FUR_L = (0.78, 0.47, 0.32); HOT = (1.0, 0.36, 0.1)
BONE_L = (0.93, 0.86, 0.7); BONE_D = (0.42, 0.31, 0.24)
def body():
    m = B(); t = M(); rr = random.Random(7)
    # trunk: a barrel of a chest, high shoulders, a lean waist
    ball(t, (0, -0.45, 1.42), 0.56, 0, sq=(0.92, 1.1, 1.02)); ball(t, (0, -0.35, 1.72), 0.36, 0, sq=(1.05, 1.25, 0.8))
    for s in (1, -1):
        ball(t, (s * 0.33, -0.5, 1.5), 0.34, 0, sq=(0.72, 1.05, 1.25)); ball(t, (s * 0.24, 1.0, 1.32), 0.33, 0, sq=(0.75, 1.1, 1.15))
    rod(t, [(0, -0.4, 1.45), (0, 0.2, 1.46), (0, 0.7, 1.46), (0, 1.15, 1.42)], [0.46, 0.36, 0.31, 0.33], 0, 0, 14)
    rod(t, [(0, -0.6, 1.62), (0, -1.0, 1.76), (0, -1.4, 1.92)], [0.44, 0.36, 0.27], 0, 0, 14)
    ball(t, (0, -1.5, 1.95), 0.27, 0, sq=(1.0, 1.1, 0.92)); rod(t, [(0, -1.6, 1.92), (0, -2.05, 1.82)], [0.19, 0.12], 0, 0, 10)
    rod(t, [(0, 1.2, 1.45), (0, 1.55, 1.44), (0, 1.9, 1.4)], [0.2, 0.12, 0.08], 0, 0, 10)
    for s in (1, -1):
        rod(t, [(s * 0.38, -0.55, 1.4), (s * 0.46, -0.4, 1.1), (s * 0.45, -0.36, 0.84)], [0.25, 0.2, 0.145], 0, 0, 12)
        rod(t, [(s * 0.45, -0.36, 0.88), (s * 0.45, -0.46, 0.55), (s * 0.45, -0.56, 0.26)], [0.145, 0.115, 0.105], 0, 0, 12)
        rod(t, [(s * 0.45, -0.55, 0.26), (s * 0.45, -0.66, 0.12), (s * 0.45, -0.8, 0.1)], [0.11, 0.14, 0.12], 0, 0, 12)
        rod(t, [(s * 0.28, 1.05, 1.32), (s * 0.37, 0.85, 1.05), (s * 0.38, 0.72, 0.82)], [0.28, 0.24, 0.15], 0, 0, 12)
        rod(t, [(s * 0.38, 0.72, 0.84), (s * 0.38, 0.98, 0.62), (s * 0.38, 1.18, 0.44)], [0.155, 0.11, 0.09], 0, 0, 12)
        rod(t, [(s * 0.38, 1.18, 0.46), (s * 0.38, 1.08, 0.22), (s * 0.38, 0.98, 0.1), (s * 0.38, 0.84, 0.09)], [0.09, 0.09, 0.13, 0.11], 0, 0, 12)
        for k in range(4):   # toes
            x = s * 0.45 + (k - 1.5) * 0.075
            rod(t, [(x, -0.72, 0.1), (x * 1.0 + (k - 1.5) * 0.02, -0.9, 0.07)], [0.065, 0.055], 0, 0, 7)
            x = s * 0.38 + (k - 1.5) * 0.065
            rod(t, [(x, 0.92, 0.09), (x + (k - 1.5) * 0.015, 0.76, 0.06)], [0.058, 0.048], 0, 0, 7)
    def fur(p, n):   # clumps that run backwards
        q = (p.x * 1.3, p.y * 0.42, p.z * 0.9)
        k = 0.05 * max(0.0, ridge(q, 5.5, 3)) ** 1.4 - 0.02
        rib = sstep(0.0, 0.1, p.y) * sstep(0.62, 0.45, p.y) * sstep(1.72, 1.55, p.z) * sstep(1.02, 1.15, p.z) * (abs(n.x) > 0.3)   # starved flanks: ribs
        return k * (0.35 if p.z < 0.3 or p.y < -1.45 else 1.0) * (1 - rib) + rib * 0.035 * math.sin(p.y * 38)
    vs, fs, ns = melt(t, 0.056, 2, fur)
    def wound(p):   # embers between the ribs
        k = sstep(0.0, 0.12, p.y) * sstep(0.62, 0.5, p.y) * sstep(1.66, 1.52, p.z) * sstep(1.1, 1.22, p.z)
        return k * sstep(-0.15, -0.75, math.sin(p.y * 38)) * (abs(p.x) > 0.12)
    def skin(i, p):
        q = (p.x * 1.3, p.y * 0.42, p.z * 0.9)
        k = clamp(0.2 + 0.5 * n3((p.x, p.y * 0.5, p.z), 3.5, 3) + 0.8 * max(0.0, ridge(q, 5.5, 3)) ** 1.4)
        c = mix(FUR_D, FUR, k)
        c = mix(c, FUR_L, 0.55 * sstep(0.5, 0.95, ns[i].z) * sstep(1.3, 1.7, p.z))                # lit along the back
        c = mix(c, (0.12, 0.07, 0.08), 0.7 * sstep(0.62, 0.2, p.z))                               # black legs
        c = mix(c, (0.42, 0.25, 0.2), 0.5 * sstep(-0.2, -0.8, ns[i].z) * sstep(0.9, 1.2, p.z))       # belly
        return mix(c, HOT, wound(p))
    on(None); m.add(vs, fs, skin, lambda i, p: 0.85 * wound(p))
    # the mane: rows of heavy tufts from the brow over the shoulders, longest in the middle
    def tuft(b, p, d, l, r, hot=0.0):
        on(b); p = V(p); d = V(d).normalized(); side = d.cross(V((1, 0, 0))).normalized()
        base = mix(FUR_D, FUR, rr.random()); tip = mix(FUR_L, (0.95, 0.55, 0.3), 0.5 * rr.random())
        rod(m, [p - d * l * 0.12, p + d * l * 0.35 , p + d * l * 0.75 + V((0, 0.05, -0.06)) * l, p + d * l + V((0, 0.12, -0.16)) * l], [r * 0.9, r, r * 0.55, 0.006],
            lambda i, q: mix(base, tip, sstep(0.25, 1.0, (q - p).dot(d) / l)), 0, 6)
    for row in range(9):
        f = row / 8.0; y = lerp(-1.42, 0.22, f); z = lerp(2.08, 1.86, f) - 0.02 * math.sin(f * 3); w = lerp(0.2, 0.4, sstep(0, 0.6, f)) * (1 - 0.35 * sstep(0.75, 1, f))
        b = "neck" if y < -0.95 else "chest"
        n = 5 + (row % 2)
        for k in range(n):
            a = (k - (n - 1) / 2) / ((n - 1) / 2); a += rr.uniform(-0.1, 0.1)
            c = V((0, y, z - 0.33)); r_ = V((math.sin(a * 1.5) * w, 0, math.cos(a * 1.5) * 0.36))
            tuft(b, c + r_, (math.sin(a * 1.5) * 0.75, 0.95, math.cos(a * 1.2) * 0.75 + 0.1), (0.5 - 0.16 * abs(a)) * lerp(0.75, 1.15, math.sin(f * math.pi)) * rr.uniform(0.85, 1.15), 0.085)
    for s in (1, -1):   # a ruff at the throat and cheeks, elbows, hocks
        for k in range(6): tuft("neck", (s * (0.1 + 0.045 * k), -1.02 - 0.03 * k, 1.42 + 0.075 * k), (s * 0.5, -0.1, -1 + 0.13 * k), 0.36 - 0.02 * k, 0.075)
        for k in range(3): tuft("head", (s * 0.2, -1.42 + 0.03 * k, 1.8 + 0.09 * k), (s * 0.8, 0.75, -0.25 + 0.3 * k), 0.3, 0.06)
        for k in range(2): tuft("f1_" + ("l" if s > 0 else "r"), (s * 0.47, -0.27, 0.98 + 0.12 * k), (0, 1, -0.5), 0.26, 0.055)
        for k in range(3): tuft("b1_" + ("l" if s > 0 else "r"), (s * 0.4, 1.25 - 0.03 * k, 0.95 + 0.14 * k), (s * 0.15, 1, -0.7), 0.3, 0.07)
    # bone plates down the spine, the biggest between the shoulders
    for i, (y, z, h) in enumerate(((-0.62, 1.98, 0.42), (-0.3, 2.0, 0.55), (0.02, 1.93, 0.46), (0.32, 1.82, 0.36), (0.6, 1.76, 0.29), (0.86, 1.73, 0.23), (1.1, 1.68, 0.18))):
        on("chest" if y < 0.1 else ("spine" if y < 0.5 else "pelvis"))
        c = lambda i, q, z=z, h=h: mix(BONE_D, BONE_L, sstep(z - 0.05, z + h * 0.8, q.z))
        rod(m, [(0, y, z - 0.14), (0, y + 0.05, z + h * 0.45), (0, y + 0.3 * h + 0.14, z + h)], [0.1 + h * 0.06, 0.075 + h * 0.03, 0.006], c, 0, 7)
    # the tail: bare vertebrae ending in a blade of bone
    for i in range(9):
        y = 1.72 + i * 0.125; z = 1.42 - 0.05 * math.sin(i * 0.4); on("tail1" if y < 1.75 else ("tail2" if y < 2.25 else "tail3"))
        r = 0.095 - 0.0045 * i; ball(m, (0, y, z), r, mix(BONE_D, BONE_L, 0.5 + 0.04 * i), 0, 0.05, i, (1.05, 0.85, 1.0))
        rod(m, [(0, y, z + 0.04), (0, y + 0.07, z + 0.2 - 0.008 * i)], [0.036, 0.005], BONE_L, 0, 5)
        for s in (1, -1): rod(m, [(s * 0.04, y, z), (s * 0.15, y + 0.06, z)], [0.03, 0.005], BONE_L, 0, 5)
    on("tail3"); out = [(-0.05, 0.0), (0.055, 0.05), (0.13, 0.3), (0.11, 0.6), (0.0, 0.98), (-0.1, 0.55), (-0.1, 0.25)]
    slab(m, out, 0.055, lambda i, q: mix(BONE_D, BONE_L, 0.9), 0.0, T((0, 2.72, 1.37)) @ RX(-math.pi / 2 + 0.12) @ RZ(math.pi / 2))
    slab(m, [(x * 0.35, y * 0.8 + 0.08) for x, y in out], 0.075, HOT, 0.9, T((0, 2.72, 1.37)) @ RX(-math.pi / 2 + 0.12) @ RZ(math.pi / 2))
    # claws
    for s, n in ((1, "l"), (-1, "r")):
        for k in range(4):
            on("f3_" + n); x = s * 0.45 + (k - 1.5) * 0.095; rod(m, [(x, -0.9, 0.09), (x, -1.01, 0.09), (x, -1.1, 0.015)], [0.036, 0.03, 0.004], BONE_L, 0, 6)
            on("b3_" + n); x = s * 0.38 + (k - 1.5) * 0.08; rod(m, [(x, 0.76, 0.08), (x, 0.68, 0.07), (x, 0.61, 0.01)], [0.03, 0.024, 0.004], BONE_L, 0, 6)
    head(m, rr); return m

def head(m, rr):
    """the skull of the leader before it, worn as a mask; under it a mouth full of embers"""
    on("head"); t = M()
    ball(t, (0, -1.55, 2.07), 0.265, 0, sq=(1.0, 1.05, 0.78)); rod(t, [(0, -1.68, 2.07), (0, -1.95, 1.99), (0, -2.27, 1.9)], [0.2, 0.145, 0.105], 0, 0, 12)
    ball(t, (0, -2.27, 1.915), 0.1, 0, sq=(1.15, 1, 0.9))
    for s in (1, -1):
        rod(t, [(s * 0.1, -1.86, 2.05), (s * 0.23, -1.7, 2.12), (s * 0.27, -1.45, 2.12)], [0.05, 0.075, 0.05], 0, 0, 8)     # brows
        rod(t, [(s * 0.12, -2.0, 1.9), (s * 0.25, -1.72, 1.9), (s * 0.28, -1.42, 1.98)], [0.055, 0.065, 0.045], 0, 0, 8)   # cheekbones
    vs, fs, ns = melt(t, 0.026, 3)
    def pit(p):
        k = 0.0
        for s in (1, -1):
            k = max(k, sstep(1.0, 0.5, math.sqrt(((p.x - s * 0.2) / 0.1) ** 2 + ((p.y + 1.765) / 0.115) ** 2 + ((p.z - 1.995) / 0.075) ** 2)))
            k = max(k, 0.8 * sstep(1.0, 0.4, math.sqrt(((p.x - s * 0.055) / 0.04) ** 2 + ((p.y + 2.35) / 0.06) ** 2 + ((p.z - 1.94) / 0.045) ** 2)))
        return k
    ks = [pit(p) for p in vs]; vs = [p - n * 0.075 * k for p, n, k in zip(vs, ns, ks)]
    crack = lambda p: 0.75 * sstep(0.016, 0.0, abs(n3(p, 3.2, 2))) * (p.z > 1.98)
    m.add(vs, fs, lambda i, p: mix(mix(mix(BONE_D, BONE_L, clamp(0.62 + 0.8 * n3(p, 5, 1) + 0.35 * ns[i].z)), (0.13, 0.05, 0.05), max(ks[i], crack(p))), (0.55, 0.13, 0.08), 0.75 * sstep(0.05, 0.0, abs(abs(p.x) - 0.1 - 0.05 * math.sin(p.y * 9)) - 0.012) * sstep(-1.5, -1.62, p.y) * (ns[i].z > 0.35)), 0)
    for s in (1, -1):
        ball(m, (s * 0.185, -1.79, 1.995), 0.055, (1.0, 0.72, 0.2), 1.0, 0, 0, (0.8, 1.25, 0.7))
        rod(m, [(s * 0.225, -1.76, 2.0), (s * 0.275, -1.64, 2.045), (s * 0.29, -1.5, 2.1)], [0.034, 0.022, 0.002], HOT, 1.0, 6)     # fire trails back from the eyes
        # torn ears, and horns that sweep back: the crown of the pack
        rod(m, [(s * 0.17, -1.42, 2.2), (s * 0.25, -1.32, 2.42), (s * 0.3, -1.2, 2.6)], [0.095, 0.08, 0.008], lambda i, p: mix(FUR_D, FUR, sstep(2.2, 2.6, p.z)), 0, 7)
        rod(m, [(s * 0.21, -1.5, 2.2), (s * 0.36, -1.33, 2.4), (s * 0.5, -1.02, 2.5), (s * 0.52, -0.7, 2.66), (s * 0.44, -0.5, 2.86)], [0.085, 0.08, 0.062, 0.042, 0.004],
            lambda i, p: mix(mix(BONE_D, (0.2, 0.12, 0.11), 0.4), BONE_L, sstep(2.35, 2.8, p.z) * 0.9 + 0.12 * (i // 9 % 2)), 0, 9)
        rod(m, [(s * 0.49, -1.02, 2.5), (s * 0.62, -0.9, 2.62), (s * 0.66, -0.82, 2.76)], [0.045, 0.034, 0.004], BONE_L, 0, 7)
        for i in range(6):   # upper teeth: a long fang near the front, the rest in a row
            y = -2.26 + 0.095 * i; x = s * (0.065 + 0.02 * i); l = (0.1, 0.21, 0.09, 0.11, 0.1, 0.08)[i]
            rod(m, [(x, y, 1.85 + 0.004 * i), (x * 1.04, y + 0.01, 1.85 - l * 0.6), (x, y + 0.035, 1.85 - l)], [0.03, 0.022, 0.003], BONE_L, 0, 6)
    rod(m, [(0, -1.55, 1.8), (0, -1.85, 1.83), (0, -2.15, 1.85)], [0.13, 0.12, 0.06], lambda i, p: mix(HOT, (0.35, 0.02, 0.02), sstep(-1.75, -2.1, p.y)), lambda i, p: 0.9 * sstep(-2.1, -1.7, p.y), 9)   # its throat
    on("jaw"); t = M()
    for s in (1, -1): rod(t, [(s * 0.2, -1.42, 1.8), (s * 0.17, -1.7, 1.68), (s * 0.08, -2.16, 1.66)], [0.06, 0.07, 0.05], 0, 0, 8)
    rod(t, [(0, -1.55, 1.7), (0, -1.85, 1.66), (0, -2.17, 1.66)], [0.09, 0.09, 0.065], 0, 0, 9)
    vs, fs, ns = melt(t, 0.026, 3); m.add(vs, fs, lambda i, p: mix(mix(BONE_D, BONE_L, clamp(0.3 + n3(p, 5, 4) + 0.5 * sstep(1.62, 1.7, p.z))), FUR_D, sstep(-1.75, -1.5, p.y)), 0)
    rod(m, [(0, -1.6, 1.755), (0, -1.9, 1.735), (0, -2.08, 1.74)], [0.075, 0.07, 0.03], (0.85, 0.16, 0.08), 0.55, 8)
    for s in (1, -1):
        for i in range(5):
            y = -2.19 + 0.1 * i; x = s * (0.055 + 0.022 * i); l = (0.17, 0.09, 0.1, 0.09, 0.07)[i]
            rod(m, [(x, y, 1.7), (x * 1.1, y - 0.005, 1.7 + l * 0.6), (x * 1.05, y + 0.02, 1.7 + l)], [0.026, 0.019, 0.003], BONE_L, 0, 6)
        for k in range(3): rod(m, [(s * 0.1, -1.62 - 0.12 * k, 1.64), (s * 0.12, -1.56 - 0.1 * k, 1.5), (s * 0.1, -1.46 - 0.1 * k, 1.38)], [0.055, 0.045, 0.004], mix(FUR_D, FUR, 0.4 * k), 0, 6)

def rig(m, name):
    """Weights from how near each bone is; what was built with on("bone") hangs on that one alone"""
    finish(m, name, 60, 0.75, 0.5, ground=False); ob = OBJS.pop()
    arm = bpy.data.armatures.new("Bones"); ao = bpy.data.objects.new("Bones", arm); bpy.context.collection.objects.link(ao)
    bpy.context.view_layer.objects.active = ao; bpy.ops.object.mode_set(mode='EDIT')
    for n, par, h, e, r, s in BONES:
        b = arm.edit_bones.new(n); b.head = V(h); b.tail = V(h) + V((0, 0, 0.2))
        if par: b.parent = arm.edit_bones[par]
    bpy.ops.object.mode_set(mode='OBJECT')
    gs = [ob.vertex_groups.new(name=n) for n in NAMES]
    seg = [(V(h), V(e) - V(h), r, s, n) for n, _, h, e, r, s in BONES]
    for i, p in enumerate(m.v):
        if m.b[i] >= 0: gs[m.b[i]].add([i], 1.0, 'REPLACE'); continue
        ds = []
        for k, (a, d, r, s, n) in enumerate(seg):
            if n == "jaw" or (s and p.x * s < -0.02) or (n[0] in "fb" and n[1] in "123" and p.z > 1.5): continue
            u = clamp((p - a).dot(d) / d.length_squared); ds.append(((p - a - d * u).length / r, k))
        ds.sort(); ds = ds[:3]; w = [1.0 / max(x, 0.05) ** 4 for x, _ in ds]; tot = sum(w)
        for x, (_, k) in zip(w, ds):
            if x / tot > 0.02: gs[k].add([i], x / tot, 'REPLACE')
    ob.parent = ao; ob.modifiers.new("Armature", 'ARMATURE').object = ao
    bpy.ops.object.select_all(action='DESELECT'); ob.select_set(True); ao.select_set(True)
    p = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_yup=True, export_materials='NONE', export_skins=True, export_def_bones=False,
        export_vertex_color='ACTIVE', export_all_vertex_colors=False, export_active_vertex_color_when_no_material=True, export_animations=False, export_normals=True)
    print("%s: %d tris, %.0f KB" % (name, len(ob.data.polygons), os.path.getsize(p) / 1024))

if __name__ == "__main__":
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    rig(body(), "pack_leader")
