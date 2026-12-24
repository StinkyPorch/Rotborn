"""Builds models/enemies/buffs.glb: what grows on the head of an enemy with a modifier (buff_growth.gd).
Run:  blender -b -P tools/blender/buff_growths.py -- none
One shape per modifier, so you can tell them apart by outline alone, near or far. Origin at the crown of
the head, up is up, facing -Y (Godot +Z), about half a metre tall. Uses the helpers of cavern_kit.py:
colour in the vertices (sRGB), UV.x how much a spot glows."""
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
def fast(m):          # a pair of wings
    for s in (1, -1):
        for k in range(3):
            a = 0.95 - 0.42 * k; L = 0.62 - 0.13 * k; w = 0.085; d = V((s * math.cos(a), 0, math.sin(a))); n = V((-d.z * s, 0, d.x * s)); o = V((s * 0.05, 0.03 * k, 0.03 + 0.02 * (2 - k)))
            pts = [(0, -.35), (.3, -.95), (.75, -.75), (1, .15), (.7, .8), (.3, .75), (0, .35)]
            q = [o + d * L * u + n * w * v for u, v in pts]
            slab(m, [(p.x, p.z) for p in (q if s > 0 else q[::-1])], 0.035, mix((1.0, 0.8, 0.1), (1, 1, 0.75), 0.3 * k), 0.45, T(V((0, o.y, 0))))
def shielded(m):      # a big blue cap worn as a helmet
    cap(m, (0, 0, 0.02), (0, 0, 1), 0.2, 0.36, (0.12, 0.3, 0.95), "dome", 3, 9, 0.35, 26, 0.3)
    lo = min(v.z for v in m.v if math.hypot(v.x, v.y) > 0.3)
    vs, fs = tube([V((math.cos(TAU_ * i / 24) * 0.355, math.sin(TAU_ * i / 24) * 0.355, lo)) for i in range(25)], [0.032] * 25, 7); m.add(vs, fs, (0.8, 0.88, 1.0), 0.4, 0)
def volatile(m):      # a bomb of a puffball, its fuse lit
    ball(m, (0, 0, 0.2), 0.23, lambda i, p: mix((0.16, 0.07, 0.06), (1.0, 0.36, 0.05), clamp(n3(p, 9) * 2.4 + 0.15)), lambda i, p: clamp(n3(p, 9) * 2.4) * 0.9, 0.08, 4)
    rod(m, [(0, 0, 0.4), (0.02, 0, 0.5), (0.09, 0, 0.56), (0.16, 0, 0.55)], [0.035, 0.028, 0.024, 0.02], (0.75, 0.62, 0.42))
    for k in range(5): a = TAU_ * k / 5; spike(m, (0.17, 0, 0.55), (math.cos(a), 0.3 * (k % 2) - .15, math.sin(a)), 0.12, 0.028, (1.0, 0.9, 0.35), 1.0, 4)
def regen(m):         # a sprout with a green cross for a flower
    rod(m, [(0, 0, 0), (0.01, 0, 0.12), (0, 0, 0.26)], [0.035, 0.028, 0.026], (0.25, 0.55, 0.15), 0.1)
    for s in (1, -1):
        out = [(0, 0), (.1, .1), (.24, .13), (.36, .08), (.25, 0), (.1, -.04)]
        slab(m, out if s > 0 else [(-x, z) for x, z in out[::-1]], 0.03, (0.3, 0.72, 0.15), 0.2, T(V((0, 0, 0.07))))
    a, b = 0.065, 0.19; c = [(-a, -b), (a, -b), (a, -a), (b, -a), (b, a), (a, a), (a, b), (-a, b), (-a, a), (-b, a), (-b, -a), (-a, -a)]
    slab(m, c, 0.09, (0.25, 1.0, 0.3), 0.7, T(V((0, 0, 0.42))))
    slab(m, [(x * .62, z * .62) for x, z in c], 0.11, (0.85, 1.0, 0.8), 0.9, T(V((0, 0, 0.42))))
def vampiric(m):      # two long curved horns
    for s in (1, -1):
        rod(m, [(s * 0.09, 0, -0.04), (s * 0.22, 0, 0.06), (s * 0.31, -0.01, 0.2), (s * 0.31, -0.03, 0.36), (s * 0.22, -0.05, 0.5)], [0.07, 0.066, 0.052, 0.034, 0.006],
            lambda i, p: mix((0.3, 0.02, 0.05), (1.0, 0.08, 0.16), clamp(p.z * 2.4)), lambda i, p: clamp(p.z * 1.5) * 0.7, 9)
    ball(m, (0, -0.05, 0.03), 0.07, (1.0, 0.08, 0.16), 0.7, 0.0, 0, (0.8, 0.6, 1.25))
def splitting(m):     # one stem, two heads
    c = (0.62, 0.2, 0.95)
    rod(m, [(0, 0, -0.02), (0, 0, 0.13)], [0.05, 0.045], (0.8, 0.7, 0.88), 0.1)
    for s in (1, -1):
        rod(m, [(0, 0, 0.11), (s * 0.1, 0, 0.19), (s * 0.19, 0, 0.3)], [0.042, 0.036, 0.032], (0.8, 0.7, 0.88), 0.1)
        cap(m, (s * 0.17, 0, 0.24), (s * 0.35, 0, 1), 0.12, 0.165, c, "dome", 5 + s, 5, 0.4, 16, 0.13)
def frost(m):         # a crown of ice
    for k in range(6):
        a = TAU_ * k / 6; tall = k % 2 == 0
        spike(m, (math.cos(a) * 0.13, math.sin(a) * 0.13, -0.03), (math.cos(a) * 0.55, math.sin(a) * 0.55, 1), 0.4 if tall else 0.26, 0.055, lambda i, p: mix((0.2, 0.65, 0.95), (0.88, 1.0, 1.0), clamp(p.z * 2.6)), 0.4)
    spike(m, (0, 0, -0.02), (0, 0, 1), 0.52, 0.07, lambda i, p: mix((0.2, 0.65, 0.95), (0.92, 1.0, 1.0), clamp(p.z * 2.2)), 0.45)
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for f in (fast, shielded, volatile, regen, vampiric, splitting, frost):
    m = M(); f(m); finish(m, f.__name__, 35, 0.7, 0.12, ground=False)
export("buffs")
