"""Builds models/caverns/rotling.glb: what a downed hero plays until a friend gets them up (rotling.gd).
Run:  blender -b -P tools/blender/rotling.py -- rotling
Parts, each with its pivot where it turns: RotBody (a knobbly root bulb), RotCap (pivot at the neck), RotEye, RotArm
(pivot at the shoulder, hangs down), RotFoot, RotSprout (stands on the cap). Front is -y (the game's +Z). 0.95 tall."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "rotling"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
BARKY = (0.44, 0.31, 0.20); LOW = (0.20, 0.14, 0.10); PALE = (0.95, 0.90, 0.78); MOSSY = (0.30, 0.42, 0.16); DARK = (0.05, 0.035, 0.04)
def ball(m, p, r, c, g=0.0, t=0.0, sub=3, rough=0.0, seed=1):
    vs, fs = blob(sub, r if isinstance(r, tuple) else (r, r, r), rough, 6, seed); m.add([v + Vector(p) for v in vs], fs, c, g, t)
def skin(i, p):   # bark, darker in the furrows and at the foot, a little moss on the shoulders
    a = math.atan2(p.y, p.x); f = 0.5 + 0.5 * math.cos(a * 9 + 2.5 * n3(p, 5, 3))
    c = mix(mix(LOW, BARKY, sstep(0.0, 0.3, p.z)), PALE, 0.35 * sstep(0.28, 0.5, p.z) + 0.12 * f)
    return mix(c, MOSSY, 0.75 * sstep(0.05, 0.35, n3(p, 7, 11)) * sstep(0.02, 0.12, p.y + 0.05))

def body():
    m = M(); seg = 48
    prof = [(0.03, 0.045), (0.15, 0.05), (0.225, 0.10), (0.255, 0.18), (0.245, 0.27), (0.205, 0.36), (0.165, 0.44), (0.15, 0.50), (0.12, 0.54)]
    vs, fs = revolve(prof, seg, lambda k, i: 1 + 0.035 * math.cos(TAU * k / seg * 9 + i * 0.35) + 0.03 * math.cos(TAU * k / seg * 2 + 1)); m.add(vs, fs, skin, 0.0, 0.0)
    for k in range(7):   # rootlets curling out at the back and sides
        a = math.radians(20 + k * 23.5 + 9 * (k % 2)); z = 0.12 + 0.05 * (k % 3); L = 0.16 + 0.05 * ((k * 2) % 3)
        d = Vector((math.cos(a), math.sin(a), 0)); pts = [d * 0.19 + Vector((0, 0, z)), d * (0.24 + L * 0.3) + Vector((0, 0, z + 0.01)), d * (0.24 + L * 0.7) + Vector((0.02, 0, z - 0.05)), d * (0.24 + L) + Vector((0.05, 0, z - 0.03))]
        vs, fs = tube(pts, [0.04, 0.028, 0.017, 0.006], 8); m.add(vs, fs, lambda i, p: mix(BARKY, LOW, 0.4), 0.0)
    for x in (-1, 1):
        ball(m, (x * 0.145, -0.195, 0.235), (0.038, 0.016, 0.022), (0.85, 0.38, 0.32), 0.05, 0.0, 2)   # cheeks
    vs, fs = tube([(-0.05, -0.243, 0.225), (-0.025, -0.252, 0.208), (0.0, -0.254, 0.203), (0.025, -0.252, 0.208), (0.05, -0.243, 0.225)], [0.006, 0.010, 0.012, 0.010, 0.006], 8); m.add(vs, fs, DARK)   # a smile
    ball(m, (0.022, -0.258, 0.198), (0.011, 0.008, 0.014), PALE, 0.0, 0.0, 2)   # one tooth
    finish(m, "RotBody", 80, ao=0.7, reach=0.22)

def cap():
    m = M(); seg = 64   # a soft lopsided hat, folded rim, gills under it. pivot: the neck
    prof = [(0.11, 0.02), (0.20, 0.01), (0.30, -0.035), (0.35, -0.045), (0.372, -0.02), (0.368, 0.02), (0.35, 0.07), (0.32, 0.12), (0.28, 0.165), (0.235, 0.205), (0.18, 0.24), (0.12, 0.265), (0.05, 0.28)]   # (many rings: the colours sit on them)
    vs, fs = revolve(prof, seg, lambda k, i: 1 + (0.05 * math.cos(TAU * k / seg * 24) if i in (1, 2) else 0) + 0.045 * math.cos(TAU * k / seg * 3 + 0.8) * (1 if i > 2 else 0.4))
    vs = [Vector((p[0], p[1] + 0.05 * sstep(0.05, 0.3, p[2]), p[2] - 0.035 * sstep(0.2, 0.4, abs(p[0])) * (1 if p[0] > 0 else 0.3))) for p in vs]
    def col(i, p):
        if i // seg < 2: return mix(GILL, LOW, 0.5 * (0.5 + 0.5 * math.cos(TAU * (i % seg) / seg * 24)))
        c = mix((0.36, 0.24, 0.20), (0.92, 0.72, 0.54), sstep(-0.04, 0.24, p.z)); c = mix(c, PALE, 0.55 * sstep(0.015, -0.03, p.z))   # a pale lip, deeper above it, lighter to the top
        c = mix(c, LOW, 0.55 * sstep(0.12, 0.4, n3(p, 9, 5))); return mix(c, MOSSY, 0.8 * sstep(0.0, 0.25, n3(p, 8, 21)) * sstep(0.05, 0.3, p.y))
    m.add(vs, fs, col, lambda i, p: 0.22 if i // seg in (2, 3) else 0.05, lambda i, p: 0.25 if i // seg < 2 else 1.0)
    from mathutils.bvhtree import BVHTree
    bvh = BVHTree.FromPolygons([Vector(v) for v in vs], [tuple(f) for f in fs]); rr = random.Random(4)
    for k in range(15):   # warts that sit on the hat, big ones low
        a = k * 2.39996 + 0.4; el = lerp(0.15, 1.25, (k / 15) ** 0.8); d = Vector((math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el)))
        h = bvh.ray_cast(Vector((0, 0.03, 0.05)) + d * 2, -d)
        if h[0] is None: continue
        r = rr.uniform(0.022, 0.05) * (1.1 - 0.35 * k / 15); vs2, fs2 = blob(2, (r, r, r * 0.5), 0.15, 3, k); q = Vector((0, 0, 1)).rotation_difference(h[1] if h[1].dot(d) > 0 else -h[1]).to_matrix()
        m.add([q @ Vector(v) + h[0] for v in vs2], fs2, PALE, 0.22, 0.25)
    finish(m, "RotCap", 75, ao=0.6, reach=0.2, ground=False)

def sprout():
    m = M(); pts = [(0, 0, -0.03), (0.005, 0.01, 0.06), (0.03, 0.0, 0.13), (0.075, -0.005, 0.165), (0.11, 0.0, 0.14), (0.10, 0.0, 0.11)]
    vs, fs = tube(pts, [0.022, 0.017, 0.013, 0.011, 0.009, 0.007], 8); m.add(vs, fs, lambda i, p: mix(MOSSY, PALE, sstep(0.0, 0.2, p.z) * 0.5), 0.05)
    ball(m, (0.09, 0, 0.10), 0.026, (1.0, 0.92, 0.75), 0.75, 0.7, 2); finish(m, "RotSprout", 80, ao=0, ground=False)

def eye():
    m = M(); ball(m, (0, 0, 0), (0.066, 0.034, 0.082), DARK); ball(m, (0, -0.016, -0.018), (0.046, 0.022, 0.05), (0.85, 0.7, 0.6), 0.16, 1.0)   # dark, its lower half lit in the hero's colour
    ball(m, (0.0, -0.026, 0.0), (0.026, 0.016, 0.034), DARK); ball(m, (0.022, -0.036, 0.034), (0.018, 0.008, 0.021), (1, 1, 1), 0.7, 0, 2); ball(m, (-0.02, -0.036, -0.03), 0.008, (1, 1, 1), 0.5, 0, 1)
    finish(m, "RotEye", 80, ao=0, ground=False)

def arm():
    m = M(); pts = [(0, 0, 0.01), (0.025, -0.01, -0.06), (0.035, -0.03, -0.125), (0.025, -0.06, -0.165)]
    vs, fs = tube(pts, [0.036, 0.030, 0.027, 0.032], 10); m.add(vs, fs, lambda i, p: mix(BARKY, PALE, 0.25 * sstep(-0.2, 0, p.z)))
    for k in range(3): vs, fs = tube([pts[-1], (0.0 + k * 0.025, -0.085, -0.19), (-0.01 + k * 0.035, -0.095, -0.215)], [0.018, 0.013, 0.006], 6); m.add(vs, fs, LOW)
    finish(m, "RotArm", 80, ao=0, ground=False)

def foot():
    m = M(); ball(m, (0, -0.025, 0.045), (0.075, 0.105, 0.05), mix(BARKY, LOW, 0.35), 0, 0, 3, 0.1, 3)
    for k in range(3): ball(m, ((k - 1) * 0.045, -0.115, 0.032), (0.026, 0.035, 0.025), mix(BARKY, LOW, 0.55), 0, 0, 2)
    finish(m, "RotFoot", 80, ao=0.4, reach=0.1)
body(); cap(); sprout(); eye(); arm(); foot()
export("rotling")
