"""The thief (2027-01-01): models/enemies/thief.glb, a small hunched imp of the caves under a mushroom hat, and
thief_sack.glb, the sack on its back (thief.gd swells it). Made like miner_body.py, joint spots in meshy_rig.gd "thief".
Run:  blender -b -P tools/blender/thief_body.py"""
import sys, os, math
HERE_ = os.path.dirname(os.path.abspath(__file__))
sys.argv = [sys.argv[0], "--", "none"]
exec(compile(open(os.path.join(HERE_, "boss_bodies.py"), encoding="utf-8").read().split("# ---------------- The Rot King")[0], "boss_bodies.py", "exec"))
FOOT_L, FOOT_R = 11, 12
SKIN_D, SKIN, SKIN_L = (0.22, 0.11, 0.20), (0.56, 0.31, 0.46), (0.86, 0.60, 0.62)
CLOTH_D, CLOTH = (0.07, 0.09, 0.10), (0.20, 0.27, 0.27); LEATH_D, LEATH = (0.10, 0.06, 0.035), (0.42, 0.26, 0.13)
GOLDC = (0.95, 0.66, 0.16); ROPE = (0.62, 0.50, 0.30); EYE = (1.0, 0.86, 0.25); BONE_L = (0.92, 0.85, 0.68)
m = B()
def side(p, s): return (p[0] * s, p[1], p[2])
def hide(p, k=0.5): c = mix(SKIN_D, SKIN, clamp(k + 0.6 * n3((p.x, p.y, p.z * 0.7), 10, 2))); return mix(c, SKIN_L, 0.55 * sstep(0.1, 0.55, n3(p, 6, 7)))
# ---- body: a pot belly on thin bent legs, arms to its knees
t = M(); ball(t, (0, -0.02, -0.18), 0.25, 0, sq=(1.05, 0.95, 1.0)); ball(t, (0, 0.03, 0.06), 0.235, 0, sq=(1.1, 0.9, 0.95)); ball(t, (0, 0.05, 0.2), 0.2, 0, sq=(1.15, 0.9, 0.8)); rod(t, [(0, 0.0, 0.25), (0, -0.1, 0.36)], [0.13, 0.11], 0, 0, 12)
for s in (1, -1):
    rod(t, [side(p, s) for p in ((0.12, 0, -0.32), (0.19, -0.03, -0.46), (0.24, -0.06, -0.60), (0.235, 0.0, -0.74), (0.22, 0.02, -0.86))], [0.125, 0.108, 0.082, 0.066, 0.06], 0, 0, 12)
    ball(t, (s * 0.225, -0.05, -0.885), 0.075, 0, sq=(1.0, 1.5, 0.72)); ball(t, (s * 0.235, -0.15, -0.895), 0.075, 0, sq=(1.15, 1.0, 0.62))
    rod(t, [side(p, s) for p in ((0.2, 0.02, 0.22), (0.27, -0.03, 0.24), (0.36, -0.03, 0.08), (0.44, -0.02, -0.08), (0.475, -0.05, -0.25), (0.5, -0.1, -0.42))], [0.1, 0.1, 0.074, 0.068, 0.072, 0.052], 0, 0, 10)
    ball(t, (s * 0.505, -0.115, -0.475), 0.07, 0, sq=(0.7, 1.0, 1.05))
vs, fs, ns = melt(t, 0.03, 2, lambda p, n: 0.008 * max(0.0, ridge((p.x, p.y, p.z * 0.5), 11)) + 0.006 * n3(p, 20))
def skin(i, p): c = hide(p); c = mix(c, SKIN_L, 0.5 * sstep(0.0, -0.22, p.y) * sstep(-0.42, -0.2, p.z) * sstep(0.28, 0.1, abs(p.x))); return mix(c, SKIN_D, 0.7 * max(sstep(-0.42, -0.52, p.z) * sstep(0.4, 0.46, abs(p.x)), sstep(-0.85, -0.94, p.z)))
m.add(vs, fs, skin, 0.0)
# ---- a ragged waistcoat and short breeches over it
t = M(); ball(t, (0, 0.045, 0.04), 0.262, 0, sq=(1.1, 0.92, 0.92)); ball(t, (0, 0.06, 0.2), 0.222, 0, sq=(1.2, 0.92, 0.78))
vs, fs, ns = melt(t, 0.03, 2, lambda p, n: 0.010 * n3((p.x, p.y, p.z * 0.4), 12, 3))
keep = [not (p.y < -0.05 and abs(p.x) < 0.075 + 0.14 * sstep(0.1, -0.2, p.z) + 0.02 * n3(p, 14)) and p.z > -0.13 + 0.05 * n3((p.x, p.y, 0), 13) for p in vs]; fs = [f for f in fs if all(keep[i] for i in f)]
def vest(i, p): return mix(mix(CLOTH_D, CLOTH, clamp(0.5 + 0.7 * n3((p.x, p.y, p.z * 0.5), 12, 1))), LEATH, 0.6 * sstep(0.02, 0.10, n3(p, 5, 11) - 0.28))
m.add(vs, fs, vest, 0.0)
t = M(); ball(t, (0, 0.0, -0.3), 0.235, 0, sq=(1.06, 0.95, 0.62))
for s in (1, -1): rod(t, [side(p, s) for p in ((0.12, 0, -0.32), (0.18, -0.03, -0.46), (0.215, -0.05, -0.545))], [0.145, 0.135, 0.125], 0, 0, 12)
vs, fs, ns = melt(t, 0.03, 2, lambda p, n: 0.010 * math.sin(p.z * 60 + 4 * n3(p, 6)) * sstep(-0.4, -0.52, p.z) + 0.008 * n3(p, 14, 6))
m.add(vs, fs, lambda i, p: mix(LEATH_D, (0.34, 0.23, 0.15), clamp(0.5 + 0.8 * n3((p.x, p.y, p.z * 0.6), 11, 4))), 0.0)
bone(HIPS)
for z in (-0.215, -0.235): rod(m, [(math.cos(TAU_ * i / 20) * 0.262, -0.008 + math.sin(TAU_ * i / 20) * 0.243, z + 0.01 * math.sin(i)) for i in range(21)], [0.017] * 21, lambda i, p: mix(LEATH_D, ROPE, clamp(0.55 + n3(p, 40))), 0, 5)
rod(m, [(0.1, -0.245, -0.23), (0.11, -0.262, -0.3), (0.12, -0.255, -0.37)], [0.014, 0.011, 0.006], ROPE, 0, 5)
for i, (x, y, z) in enumerate(((-0.10, -0.25, -0.275), (-0.155, -0.222, -0.285), (-0.055, -0.262, -0.29))): rod(m, [(x, y - 0.012, z), (x, y + 0.004, z)], [0.032, 0.032], GOLDC, 0.15, 10)   # coins with a hole, strung
bone(-1)
# ---- hands and feet: long fingers made for purses
for s in (1, -1):
    bone(FORE_L if s > 0 else FORE_R)
    for k in range(4): y = -0.165 + 0.038 * k; rod(m, [side(q, s) for q in ((0.51, y, -0.51), (0.525, y - 0.02, -0.58), (0.505, y - 0.045, -0.64), (0.48, y - 0.055, -0.67))], [0.023, 0.021, 0.016, 0.004], lambda i, p: mix((0.11, 0.07, 0.08), SKIN, sstep(-0.65, -0.56, p.z)), 0, 6)
    rod(m, [side(q, s) for q in ((0.475, -0.16, -0.455), (0.44, -0.2, -0.505), (0.435, -0.205, -0.565))], [0.025, 0.02, 0.004], SKIN, 0, 6)
    for z in (-0.36, -0.385): rod(m, [(s * 0.492 + math.cos(TAU_ * i / 12) * 0.063, -0.085 + math.sin(TAU_ * i / 12) * 0.063, z) for i in range(13)], [0.014] * 13, GOLDC if s > 0 else LEATH, 0.1 if s > 0 else 0, 5)   # a bangle, a strap
    bone(FOOT_L if s > 0 else FOOT_R)
    for k in range(3): rod(m, [(s * 0.235 + (k - 1) * 0.055, -0.2, -0.9), (s * 0.235 + (k - 1) * 0.065, -0.275, -0.925)], [0.03, 0.012], lambda i, p: mix(BONE_L, SKIN_D, sstep(-0.26, -0.21, p.y)), 0, 6)
# ---- head: a long nose, great ears, a grin, a mask tied round its eyes
t = M(); ball(t, (0, -0.19, 0.45), 0.185, 0, sq=(1.1, 1.0, 0.92)); ball(t, (0, -0.25, 0.37), 0.13, 0, sq=(1.25, 0.95, 0.75))
rod(t, [(0, -0.33, 0.475), (0, -0.44, 0.455), (0, -0.535, 0.40), (0, -0.565, 0.345)], [0.058, 0.052, 0.05, 0.036], 0, 0, 10)
for s in (1, -1): ball(t, (s * 0.125, -0.28, 0.415), 0.062, 0); ball(t, (s * 0.085, -0.325, 0.56), 0.05, 0, sq=(1.3, 0.7, 0.6))
def grin(p): return sstep(0.032, 0.014, abs(p.z - 0.338 - 2.2 * p.x * p.x)) * (abs(p.x) < 0.145) * (p.y < -0.2)
vs, fs, ns = melt(t, 0.022, 2, lambda p, n: 0.005 * n3(p, 18) - 0.035 * grin(p) - 0.03 * max(sstep(0.055, 0.02, (p - V((s * 0.088, -0.352, 0.505))).length) for s in (1, -1)))
m.add(vs, fs, lambda i, p: mix(mix(hide(p, 0.6), (0.78, 0.28, 0.30), 0.55 * sstep(-0.44, -0.56, p.y)), (0.08, 0.02, 0.03), grin(p)), 0.0); bone(HEAD)
for s in (1, -1):
    ball(m, (s * 0.088, -0.342, 0.507), 0.046, EYE, 1.0, 0, 0, (1.05, 0.7, 1.0)); ball(m, (s * 0.085, -0.376, 0.503), 0.014, (0.04, 0.02, 0.02), 0, 0, 0, (0.8, 0.6, 1.7))
    def ear(u, v, s=s): w = math.sin(math.pi * min(1.0, 0.16 + v * 0.95)) ** 0.8 * 0.115; a = (u - 0.5) * 2; return (s * (0.17 + 0.36 * v), -0.15 + 0.10 * v + 0.05 * a * a, 0.47 + 0.15 * v + a * w)
    sheet(m, ear, 8, 8, lambda i, p: mix(hide(p), (0.85, 0.42, 0.42), 0.55 * sstep(0.12, 0.02, abs(p.z - 0.47 - 0.42 * (abs(p.x) - 0.17)))), 0.0)
    rod(m, [ear(1.0, v / 8) for v in range(9)], [0.02] * 8 + [0.006], lambda i, p: hide(p, 0.45), 0, 5); rod(m, [ear(0.0, v / 8) for v in range(9)], [0.018] * 8 + [0.006], lambda i, p: hide(p, 0.45), 0, 5)
rod(m, [(0.35, -0.085, 0.475), (0.375, -0.1, 0.44), (0.35, -0.11, 0.41), (0.325, -0.1, 0.44), (0.35, -0.085, 0.475)], [0.011] * 5, GOLDC, 0.15, 5)   # an ear ring
n = 28; pts = [(math.cos(TAU_ * i / n) * 0.208, -0.185 + math.sin(TAU_ * i / n) * (0.172 if math.sin(TAU_ * i / n) < 0 else 0.19), 0) for i in range(n + 1)]
for z, r in ((0.555, 0.019), (0.535, 0.022), (0.468, 0.022), (0.45, 0.018)): rod(m, [(x, y, z) for x, y, _ in pts], [r] * (n + 1), lambda i, p: mix((0.05, 0.06, 0.07), (0.17, 0.20, 0.22), clamp(0.5 + n3(p, 22))), 0, 5)   # the mask's folds
for s in (1, -1): rod(m, [(s * 0.02, 0.01, 0.5), (s * 0.06, 0.07, 0.44), (s * 0.05, 0.11, 0.34)], [0.022, 0.03, 0.008], (0.13, 0.155, 0.17), 0, 5)
for i in range(7): x = (i - 3) * 0.038; rod(m, [(x, -0.372 + 1.6 * x * x, 0.36 + 2.2 * x * x), (x, -0.378 + 1.6 * x * x, 0.322 + 2.2 * x * x - 0.006 * (i % 2))], [0.014, 0.004], BONE_L if i != 4 else GOLDC, 0, 5)
cap(m, (0, -0.14, 0.52), (0.10, 0.22, 1), 0.33, 0.315, (0.80, 0.50, 0.10), "dome", 4, 9, 0.12, 22); cap(m, (0.13, 0.0, 0.72), (0.5, 0.35, 1), 0.13, 0.075, (0.80, 0.50, 0.10), "dome", 8, 3, 0.12, 10)
bone(-1); print("tris", sum(len(f) - 2 for f in m.f)); done(m, "thief", 50)
# ---- the sack: patched, tied with rope, coins looking out of the top
for o in list(bpy.data.objects): bpy.data.objects.remove(o)
OBJS.clear(); m = M(); t = M(); ball(t, (0, 0.2, -0.04), 0.3, 0, sq=(1.06, 0.95, 1.0)); ball(t, (0, 0.17, 0.16), 0.2, 0); rod(t, [(0, 0.14, 0.28), (0, 0.12, 0.38), (0, 0.13, 0.47)], [0.115, 0.082, 0.14], 0, 0, 14)
vs, fs, ns = melt(t, 0.032, 2, lambda p, n: 0.016 * math.sin(math.atan2(p.y - 0.15, p.x) * 9 + 3 * n3(p, 4)) * sstep(0.05, 0.3, p.z) + 0.014 * n3(p, 9))
def sack(i, p): c = mix((0.20, 0.13, 0.075), (0.62, 0.46, 0.27), clamp(0.5 + 0.55 * n3(p, 9) + 0.3 * n3(p, 30))); a = V((0.14, 0.45, 0.0)); return mix(c, (0.30, 0.33, 0.30), 0.85 * sstep(0.1, 0.085, max(abs(p.x - a.x), abs(p.z - a.z))) * (p.y > 0.2))
m.add(vs, fs, sack, 0.0)
for z in (0.365, 0.385): rod(m, [(math.cos(TAU_ * i / 16) * 0.094, 0.12 + math.sin(TAU_ * i / 16) * 0.094, z) for i in range(17)], [0.018] * 17, ROPE, 0, 5)
rr = random.Random(2)
for i in range(9): a = i * 2.4; r = 0.022 * i ** 0.75; q = V((math.cos(a) * r, 0.13 + math.sin(a) * r, 0.475 + 0.02 * rr.random())); d = V((rr.uniform(-.7, .7), rr.uniform(-.7, .7), 1)).normalized(); rod(m, [q - d * 0.008, q + d * 0.008], [0.042, 0.042], GOLDC, 0.25, 10)
for s in (1, -1): rod(m, [(s * 0.09, 0.12, 0.3), (s * 0.19, -0.06, 0.2), (s * 0.2, -0.16, 0.0), (s * 0.17, 0.02, -0.18)], [0.02] * 4, ROPE, 0, 5)
finish(m, "thief_sack", 50, 0.9, 0.3, ground=False); export("thief_sack")
