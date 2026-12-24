"""Builds models/heroes/growth/<hero>.glb: what the cavern has grown on each hero (hero_growth.gd).
Run:  blender -b -P tools/blender/hero_growth.py -- none
One clear growth per hero, on the back (the side you see all game), nothing else (2026-12-24).
Each mesh is named after the bone it rides on and modelled in the body's rest pose. Uses the helpers of
cavern_kit.py: colour in the vertices (sRGB), UV.x how much a spot glows."""
import sys, os, math
HERE_ = os.path.dirname(os.path.abspath(__file__))
_kit = os.path.join(HERE_, "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "none"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
MODELS = os.path.join(HERE_, "..", "..", "models", "heroes")
OUT = os.path.join(MODELS, "growth")
HEROES = {"delver": "Delver", "huntress": "Huntress", "sellsword": "Sellsword", "witch": "Witch", "bulwark": "Bulwark", "emily": "Emily", "reaper": "Reaper"}
MOS = (0.3, 0.42, 0.14)
V = Vector
def al(p, d, roll=0.0):
    d = V(d).normalized()
    return Matrix.Translation(V(p)) @ V((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4() @ Matrix.Rotation(roll, 4, 'Z')
TREE = None
_shelf = shelf
def shelf(m, pos, w, d, th, seed=0, col=(1, 1, 1), seg=9, tint=1.0, glow=0.3):
    _shelf(m, pos, w, d, th, seed, col, seg, tint, glow)
    m.c = [mix(c, tuple(clamp(x * 1.5) for x in col), 0.6) for c in m.c]
def surf(a, h, off=0.0):
    """on the hero's surface at height h; a: 0 = front, 90 = left, 180 = back (degrees)"""
    a = math.radians(a - 90); d = V((math.cos(a), math.sin(a), 0)); c = V((0, 0.02, h))
    r = TREE.ray_cast(c + d * 0.34, -d, 0.5)
    p = r[0] if r[0] else c + d * 0.15
    return p + d * off, d
PARTS = {}
def B(bone): return PARTS.setdefault(bone, M())
def rod(m, pts, r, col, metal=0.0, seg=7, glow=0.0):
    vs, fs = tube(pts, [r] * len(pts) if not isinstance(r, (list, tuple)) else r, seg); m.add(vs, fs, col, glow, metal)
def cap(m, p, d, h, r, col, style="dome", seed=0, warts=6, glow=0.35, seg=14, ch=None):
    t = M(); shroom(t, (0, 0, 0), h, r, style, seg, None, (0, 0), col, warts, False, seed, ch, 4, 0.0, glow)
    t.t = [0.0] * len(t.v); m.join(t, al(p, d))
def deep(c, k=0.0): return tuple(clamp(x ** 2.0 * 0.85 + k) for x in c)
def leaf(m, p, d, L, w, col, up=(0, 0, 1), curl=0.4, glow=0.0):
    d = V(d).normalized(); s = d.cross(V(up)).normalized(); n = s.cross(d).normalized(); vs, fs = [], []; q = V(p); N = 5
    for i in range(N + 1):
        k = i / N; ww = w * (math.sin(math.pi * min(0.15 + k * 0.85, 1.0)) ** 0.7 if i < N else 0.02)
        for j in (-1, 0, 1): vs.append(q + s * j * ww - n * abs(j) * ww * 0.35)
        d = (d - n * curl / N).normalized(); n = s.cross(d).normalized(); q = q + d * L / N
    for i in range(N):
        for j in (0, 1): fs.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
    c = lambda i, p_: mix(mix(col, (0.02, 0.04, 0.02), 0.45), mix(col, (1, 1, 0.8), 0.25), (i // 3) / N) if i % 3 != 1 else mix(col, (1, 1, 0.8), 0.35)
    g = lambda i, p_: glow * (i // 3) / N
    m.add(vs, fs, c, g, 0.0); m.add([v - n * 0.004 for v in vs], [f[::-1] for f in fs], c, g, 0.0)

def bracket(m, xf, w, d, th, seed, col, glow=0.35, seg=12):
    t = M(); shelf(t, (0, 0, 0), w, d, th, seed, col, seg, 0, glow); t.t = [0.0] * len(t.v); m.join(t, xf)
def foot_moss(m, spots, r):
    """a little moss where a growth sits, so it doesn't look stuck on"""
    for k, p in enumerate(spots):
        vs, fs = blob(2, (r, r, r * 0.55), 0.2, 12, k * 7); m.add(vs, fs, lambda i, q: mix(MOS, (0.45, 0.56, 0.2), clamp(n3(q, 14) + 0.3)), 0, 0, Matrix.Translation(V(p)))

def grow(h):
    b = B("spine_03"); bp, _ = surf(180, 1.36)
    T, Rz, Rx, Ry = Matrix.Translation, lambda a: Matrix.Rotation(a, 4, 'Z'), lambda a: Matrix.Rotation(a, 4, 'X'), lambda a: Matrix.Rotation(a, 4, 'Y')
    if h == "delver":      # three shelves stepping up beside the quiver
        c = (0.07, 0.55, 0.55)
        for k in range(3): bracket(b, T((0.085 - 0.012 * k, bp.y - 0.03, 1.2 + 0.1 * k)) @ Rz(-0.35) @ Rx(0.12), 0.19 - 0.025 * k, 0.15 - 0.02 * k, 0.026, k, c)
        foot_moss(b, [(0.085, bp.y - 0.012, 1.18), (0.07, bp.y - 0.012, 1.3)], 0.028)
    elif h == "huntress":  # two small fern wings, folded down
        c = (0.34, 0.66, 0.16)
        for s in (1, -1):
            for k in range(3): leaf(b, (s * 0.045, bp.y - 0.004, 1.47 - 0.055 * k), (s * (0.85 - 0.12 * k), 0.5, 0.5 - 0.55 * k), 0.36 - 0.045 * k, 0.048, mix(c, (0.12, 0.42, 0.14), 0.25 * k), up=(0, 0.6, 1), curl=0.95, glow=0.12)
        cap(b, (0.0, bp.y - 0.02, 1.42), (0.1, 1, 0.55), 0.11, 0.045, (0.85, 0.5, 0.14), "dome", 1, 5); cap(b, (-0.035, bp.y - 0.02, 1.35), (-0.4, 1, 0.3), 0.085, 0.032, (0.85, 0.5, 0.14), "dome", 2, 4)
    elif h == "sellsword": # one good red cap on the shoulder and its young behind it
        c = (0.78, 0.15, 0.09); m = B("clavicle_l")
        cap(m, (0.2, 0.085, 1.5), (0.6, 0.4, 0.9), 0.15, 0.1, c, "dome", 5, 9, 0.12, 20); cap(m, (0.145, 0.12, 1.5), (0.1, 0.9, 0.8), 0.11, 0.055, c, "dome", 6, 6, 0.12)
        cap(b, (0.085, bp.y - 0.025, 1.44), (0.15, 1, 0.55), 0.1, 0.042, c, "dome", 7, 5, 0.12); foot_moss(m, [(0.175, 0.1, 1.525)], 0.03)
    elif h == "witch":     # five bells nodding on thin stems
        for k in range(5):
            s = k - 2; top = V((s * 0.115, bp.y + 0.2 - abs(s) * 0.02, 1.6 - abs(s) * 0.095)); foot = V((s * 0.03, bp.y - 0.02, 1.36)); mid = foot.lerp(top, 0.62) + V((0, 0.015, 0.1))
            rod(b, [foot, foot.lerp(mid, 0.55) + V((0, 0.01, 0.015)), mid, top], [0.01, 0.008, 0.007, 0.005], (0.55, 0.45, 0.68), 0, 6, 0.1)
            t = M(); shroom(t, (0, 0, -0.08), 0.08, 0.042, "bell", 12, 0.005, (0, 0), (0.5, 0.24, 0.85), 0, False, k, None, 4, 0, 0.7); t.t = [0.0] * len(t.v); b.join(t, T(top))
        foot_moss(b, [(0, bp.y - 0.012, 1.35)], 0.034)
    elif h == "bulwark":   # a cap for a back plate
        cap(b, (0, bp.y - 0.06, 1.3), (0, 1, 0.12), 0.17, 0.235, (0.13, 0.24, 0.66), "dome", 3, 11, 0.08, 32, 0.12)
        cap(b, (0.16, bp.y - 0.03, 1.52), (0.35, 0.7, 0.8), 0.1, 0.045, (0.78, 0.17, 0.12), "dome", 4, 5, 0.12); cap(b, (0.105, bp.y - 0.03, 1.545), (0.0, 0.6, 1), 0.08, 0.032, (0.78, 0.17, 0.12), "dome", 5, 4, 0.12)
    elif h == "emily":     # two pairs of petals, like a moth's wings, under the hair
        c = (0.72, 0.36, 0.66)
        for s in (1, -1):
            for k in range(2): bracket(b, T((s * 0.028, bp.y - 0.005, 1.33 - 0.075 * k)) @ Rz(-s * 0.85) @ Rx(0.38 - 0.75 * k) @ Ry(s * 0.95), 0.17 - 0.035 * k, 0.33 - 0.09 * k, 0.012, k, mix(c, (0.85, 0.6, 0.85), 0.35 * k), 0.4, 14)
        cap(b, (0, bp.y - 0.02, 1.3), (0, 1, 0.2), 0.06, 0.034, (0.86, 0.6, 0.3), "dome", 1, 4, 0.4)
    else:                  # reaper: five tall ghost caps between the shoulders
        for k in range(5):
            s = k - 2; cap(b, (s * 0.035, bp.y - 0.02, 1.44 - abs(s) * 0.02), (s * 0.34, 0.62, 1.2 - abs(s) * 0.22), 0.33 - abs(s) * 0.055, 0.034, (0.78, 0.2, 0.45), "bell", k, 0, 0.6, 12)
        foot_moss(b, [(0, bp.y - 0.012, 1.42)], 0.03)

for h, f in HEROES.items():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "rot", f + ".glb"))
    ob = [o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith(f)][0]
    TREE = BVHTree.FromPolygons([ob.matrix_world @ v.co for v in ob.data.vertices], [tuple(p.vertices) for p in ob.data.polygons])
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    PARTS = {}; grow(h)
    for bone, m in PARTS.items(): finish(m, bone, 35, 0.7, 0.12, ground=False)
    export(h)
