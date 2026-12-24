"""Builds models/enemies/bosses.glb: what the Lantern Keeper and the Rot King wear (boss_look.gd) and the
Keeper's lanterns (soul_lantern.gd).   Run:  blender -b -P tools/blender/boss_kit.py -- none
Up is up, facing -Y (Godot +Z), metres. Uses the helpers of cavern_kit.py: colour in the vertices (sRGB),
UV.x how much a spot glows."""
import sys, os, math
HERE_ = os.path.dirname(os.path.abspath(__file__))
_kit = os.path.join(HERE_, "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "none"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
OUT = os.path.join(HERE_, "..", "..", "models", "enemies")
os.makedirs(OUT, exist_ok=True)
V = Vector; T = Matrix.Translation
def al(p, d):
    return T(V(p)) @ V((0, 0, 1)).rotation_difference(V(d).normalized()).to_matrix().to_4x4()
def rod(m, pts, r, col, glow=0.0, seg=8):
    vs, fs = tube([V(p) for p in pts], r, seg); m.add(vs, fs, col, glow, 0.0)
def cap(m, p, d, h, r, col, style="dome", seed=0, warts=6, glow=0.3, seg=14, ch=None):
    t = M(); shroom(t, (0, 0, 0), h, r, style, seg, None, (0, 0), col, warts, False, seed, ch, 4, 0.0, glow)
    t.t = [0.0] * len(t.v); m.join(t, al(p, d))
def ball(m, p, r, col, glow=0.0, rough=0.06, seed=0, sq=(1, 1, 1)):
    vs, fs = blob(3, (r * sq[0], r * sq[1], r * sq[2]), rough, 6, seed); m.add(vs, fs, col, glow, 0, T(V(p)))
def slab(m, out, th, col, glow, xf):
    """a flat shape with thickness, outline in x/z"""
    n = len(out); vs = [V((x, -th / 2, z)) for x, z in out] + [V((x, th / 2, z)) for x, z in out]
    fs = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
    m.add(vs, fs, col, glow, 0, xf)
def spike(m, p, d, h, r, col, glow, seg=6):
    vs = [V((math.cos(TAU_ * i / seg) * r * k, math.sin(TAU_ * i / seg) * r * k, z)) for z, k in ((0, .8), (h * .62, 1)) for i in range(seg)] + [V((0, 0, h))]
    fs = [(i, (i + 1) % seg, (i + 1) % seg + seg, i + seg) for i in range(seg)] + [(i + seg, (i + 1) % seg + seg, 2 * seg) for i in range(seg)]
    m.add(vs, fs, col, glow, 0, al(p, d))
TAU_ = math.tau
GOLD = (0.74, 0.47, 0.1); GOLD_D = (0.27, 0.14, 0.04); BONE = (0.8, 0.74, 0.6); IRON = (0.15, 0.13, 0.17)
SOUL = (0.45, 1.0, 0.72); EMBER = (1.0, 0.24, 0.12)
def ring(r, z, n=28, sq=1.0): return [(math.cos(TAU_ * i / n) * r, math.sin(TAU_ * i / n) * r * sq, z) for i in range(n + 1)]
def pol(a, r, z): return (math.cos(a) * r, math.sin(a) * r, z)
def crown(m):         # 1 m across: a band, nine crooked spikes, embers set in it, small red caps between
    n = 36; prof = [(0.47, 0.0), (0.53, 0.02), (0.54, 0.09), (0.505, 0.115), (0.505, 0.17), (0.545, 0.2), (0.53, 0.26), (0.46, 0.26), (0.44, 0.0)]
    k = len(prof); vs = [V(pol(TAU_ * i / n, r, z + 0.012 * math.sin(i * 2.7))) for i in range(n) for r, z in prof]
    fs = [(i * k + j, ((i + 1) % n) * k + j, ((i + 1) % n) * k + (j + 1) % k, i * k + (j + 1) % k) for i in range(n) for j in range(k)]
    m.add(vs, fs, lambda i, p: mix(GOLD_D, GOLD, clamp(0.45 + n3(p, 7) * 0.8 + p.z)), 0.0, 0)
    for i in range(9):
        a = TAU_ * i / 9; tall = (0.62, 0.36, 0.44)[i % 3]; lean = 0.07 * math.sin(i * 5.1)
        rod(m, [pol(a, 0.5, 0.18), pol(a + lean, 0.545, 0.18 + tall * 0.5), pol(a + lean * 2.4, 0.6, 0.2 + tall)], [0.07, 0.05, 0.006], lambda i, p: mix(GOLD_D, GOLD, clamp(p.z * 1.5)), 0.0, 6)
        ball(m, pol(a, 0.535, 0.145), 0.042, EMBER, 1.0, 0.0, i)
        if i % 3 != 1:
            b = a + TAU_ / 18; cap(m, pol(b, 0.5, 0.22), (math.cos(b) * 0.7, math.sin(b) * 0.7, 1), 0.12, 0.1, (0.55, 0.03, 0.04), "dome", i, 5, 0.5, 12, 0.08)
def candles(m):       # 1 m across: a halo of melted candles, their flames lit
    rod(m, ring(0.46, 0.0), [0.035] * 29, IRON, 0.0, 7)
    for i in range(8):
        a = TAU_ * i / 8 + 0.2; h = (0.3, 0.18, 0.24, 0.13)[i % 4]
        rod(m, [pol(a, 0.46, -0.03), pol(a, 0.46, 0.04)], [0.1, 0.085], IRON, 0.0, 8)
        rod(m, [pol(a, 0.46, 0.03), pol(a, 0.465, 0.03 + h * 0.6), pol(a, 0.46, 0.03 + h)], [0.075, 0.056, 0.05], lambda i, p: mix(BONE, (0.95, 0.92, 0.75), clamp(p.z * 3)), lambda i, p: clamp((p.z - h * 0.55) * 1.6) * 0.5, 9)
        for d in range(3): ball(m, pol(a + 0.13 * (d - 1), 0.46 + 0.065 * (1 if d == 1 else 0.3), 0.03 + h * (0.35 + 0.2 * d)), 0.028, BONE, 0.1, 0.0, d, (1, 1, 2.2))
        f = pol(a, 0.46, 0.05 + h)
        rod(m, [f, (f[0], f[1], f[2] + 0.06), (f[0] + 0.012, f[1], f[2] + 0.12), (f[0] + 0.02, f[1], f[2] + 0.2)], [0.02, 0.045, 0.034, 0.003], SOUL, 1.0, 8)
def lantern(m):       # 2.4 m: a crooked stalk growing out of bones, an iron cage hanging from it, a soul inside
    rod(m, [(-0.55, 0.05, -0.15), (-0.62, 0.02, 0.5), (-0.55, 0, 1.2), (-0.42, 0, 1.85), (-0.15, 0, 2.28), (0.15, 0, 2.3), (0.26, 0, 2.12)], [0.2, 0.14, 0.11, 0.095, 0.08, 0.06, 0.03], lambda i, p: mix((0.17, 0.12, 0.2), (0.42, 0.34, 0.44), clamp(p.z * 0.36 + n3(p, 4) * 0.4)), 0.0, 10)
    for i in range(7):
        a = TAU_ * i / 7 + 0.4; r = 0.42 + 0.14 * (i % 2)
        rod(m, [(-0.55 + math.cos(a) * 0.1, math.sin(a) * 0.1, 0.12), (-0.55 + math.cos(a) * r * 0.7, math.sin(a) * r * 0.7, 0.14), (-0.55 + math.cos(a) * r * 1.3, math.sin(a) * r * 1.3, -0.08)], [0.09, 0.07, 0.02], (0.24, 0.17, 0.26), 0.0, 7)
    for i, (x, y, r) in enumerate([(-0.18, -0.34, 0.15), (-0.8, -0.3, 0.12), (-0.25, 0.36, 0.13)]):
        ball(m, (x, y, r * 0.8), r, BONE, 0.0, 0.05, i, (0.9, 1.05, 0.95))
        for s in (1, -1): ball(m, (x + s * r * 0.36, y - r * 0.88, r * 0.85), r * 0.24, (0.03, 0.02, 0.04), 0.0, 0.0, 0)
    for z, h, r, a in ((0.62, 0.16, 0.2, 2.6), (1.15, 0.13, 0.15, -0.6), (1.6, 0.1, 0.12, 2.2)):
        cap(m, (-0.58 + 0.05 * z, 0, z), (math.cos(a), math.sin(a) * 0.6 - 0.4, 0.8), h, r, (0.18, 0.5, 0.42), "dome", int(z * 9), 6, 0.45, 14, 0.1)
    cx = 0.28; rod(m, [(cx - 0.02, 0, 2.16), (cx, 0, 1.86)], [0.02, 0.02], IRON, 0.0, 6)
    for z, r in ((1.8, 0.1), (1.66, 0.3), (0.98, 0.33), (0.86, 0.16)): rod(m, [(cx + p[0], p[1], p[2]) for p in ring(r, z)], [0.032] * 29, IRON, 0.0, 6)
    for i in range(7):
        a = TAU_ * i / 7; rod(m, [(cx + math.cos(a) * r, math.sin(a) * r, z) for r, z in ((0.06, 1.88), (0.3, 1.66), (0.38, 1.32), (0.33, 0.98), (0.1, 0.84))], [0.022] * 5, IRON, 0.0, 6)
    ball(m, (cx, 0, 1.3), 0.23, lambda i, p: mix(SOUL, (0.2, 0.8, 0.5), clamp(n3(p, 8) + 0.5)), 0.6, 0.1, 5, (1, 1, 1.15))
    rod(m, [(cx, 0, 1.45), (cx + 0.03, 0, 1.58), (cx - 0.02, 0, 1.74)], [0.13, 0.07, 0.004], SOUL, 1.0, 8)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for f in (crown, candles, lantern):
    m = M(); f(m); finish(m, f.__name__, 35, 0.7, 0.12, ground=False)
export("bosses")
