"""The Fungal Miner (2027-01-01, in place of a scan): models/enemies/miner.glb, made like the bosses' bodies
(boss_bodies.py: 1.9 units tall round the origin, facing -Y, joint spots in meshy_rig.gd SPECS "miner").
He is dressed in layers, each over the joint of the one below: skin, trousers, shirt, boots, helmet.
Run:  blender -b -P tools/blender/miner_body.py"""
import sys, os, math
HERE_ = os.path.dirname(os.path.abspath(__file__))
sys.argv = [sys.argv[0], "--", "none"]
exec(compile(open(os.path.join(HERE_, "boss_bodies.py"), encoding="utf-8").read().split("# ---------------- The Rot King")[0], "boss_bodies.py", "exec"))
from mathutils.bvhtree import BVHTree
FOOT_L, FOOT_R = 11, 12
SKIN_D, SKIN, SKIN_L = (0.16, 0.22, 0.17), (0.47, 0.60, 0.41), (0.78, 0.84, 0.60)
SHIRT_D, SHIRT, SHIRT_L = (0.20, 0.085, 0.060), (0.50, 0.235, 0.135), (0.66, 0.40, 0.25)
TROU_D, TROU, TROU_L = (0.085, 0.07, 0.13), (0.215, 0.18, 0.30), (0.36, 0.31, 0.44)
LEATH_D, LEATH = (0.09, 0.055, 0.035), (0.36, 0.22, 0.12)
STEEL_D, STEEL = (0.14, 0.13, 0.14), (0.52, 0.50, 0.47); BRASS = (0.66, 0.47, 0.18)
BONE_L = (0.90, 0.83, 0.66); RED = (0.74, 0.09, 0.06); CYAN = (0.25, 0.95, 1.0); EYE = (0.85, 1.0, 0.55); LAMP = (1.0, 0.78, 0.35)
SH, EL, HA = (0.25, 0.01, 0.36), (0.375, -0.005, 0.08), (0.425, -0.05, -0.20)
HI, KN, AN = (0.115, 0.0, -0.22), (0.15, -0.025, -0.55), (0.165, 0.01, -0.86)
m = B()
def side(p, s): return (p[0] * s, p[1], p[2])
def near(p, q): return (V(p) - V(q)).length
def cloth(D, C, L, f=9, o=0.0):   # dirty in the folds, worn pale on what sticks out
    def c(i, p):
        k = clamp(0.48 + 0.55 * n3((p.x, p.y, p.z * 0.6), f, o) + 0.22 * n3(p, f * 3.2, o + 4)); q = mix(D, C, sstep(0.05, 0.6, k)); return mix(q, L, sstep(0.62, 1.0, k) * 0.75)
    return c
def over(pts, body, out=0.008, mid=(0, 0)):   # laid on a body: each point pulled in from outside
    r = []
    for p in pts:
        p = V(p); c = V((mid[0], mid[1], p.z)); d = (c - p).normalized(); h = body.ray_cast(c - d * 0.9, d, 1.2); r.append((h[0] - d * out) if h[0] else p)
    return r

# ---- trousers: a seat and two baggy legs, bunched over the boots
t = M(); ball(t, (0, 0.015, -0.17), 0.175, 0, sq=(1.10, 0.86, 0.78)); ball(t, (0, 0.05, -0.22), 0.14, 0, sq=(1.15, 0.9, 0.8))
for s in (1, -1):
    rod(t, [side(p, s) for p in ((0.10, 0.015, -0.17), (0.125, 0.0, -0.32), (0.147, -0.022, -0.50), (0.152, -0.03, -0.56), (0.158, -0.005, -0.66), (0.163, 0.005, -0.755))], [0.118, 0.120, 0.100, 0.097, 0.096, 0.108], 0, 0, 12)
def crease(p, n):
    k = sstep(0.11, 0.0, abs(p.z + 0.55)) + 1.1 * sstep(-0.63, -0.73, p.z) + 0.8 * sstep(-0.30, -0.22, p.z)
    return 0.014 * k * math.sin(p.z * 95 + 3 * n3(p, 9)) + 0.010 * n3((p.x, p.y, p.z * 0.45), 13) + 0.004 * n3(p, 30)
vs, fs, ns = melt(t, 0.030, 2, crease); tc = cloth(TROU_D, TROU, TROU_L, 9, 3)
def trou(i, p):
    c = tc(i, p); patch = sstep(0.072, 0.062, max(abs(p.x - 0.155), abs(p.z + 0.545))) * (p.y < 0)
    c = mix(c, (0.30, 0.23, 0.17), 0.85 * patch); return mix(c, (0.20, 0.15, 0.10), 0.75 * sstep(-0.60, -0.76, p.z + 0.05 * n3(p, 7)))   # a patch on a knee, mud
m.add(vs, fs, trou, 0.0); legs = BVHTree.FromPolygons(vs, fs)

# ---- shirt: narrow waist, big bent shoulders, sleeves rolled up over the elbows, torn open at the ribs
t = M(); ball(t, (0, 0.02, -0.06), 0.165, 0, sq=(1.05, 0.84, 1.0)); ball(t, (0, 0.03, 0.13), 0.205, 0, sq=(1.08, 0.82, 0.95)); ball(t, (0, 0.06, 0.27), 0.20, 0, sq=(1.18, 0.86, 0.78))
rod(t, [(0, 0.06, 0.34), (0, 0.025, 0.44)], [0.15, 0.105], 0, 0, 12)
for s in (1, -1):
    ball(t, (s * 0.20, 0.03, 0.335), 0.118, 0); rod(t, [side(p, s) for p in ((0.19, 0.03, 0.35), SH, (0.315, 0.0, 0.22), EL)], [0.11, 0.108, 0.088, 0.080], 0, 0, 12)
def folds(p, n):
    a = sstep(0.22, 0.30, abs(p.x)); k = a * math.sin(p.z * 70 + abs(p.x) * 45 + 2.5 * n3(p, 8)) * 0.010 + (1 - a) * sstep(0.10, -0.12, p.z) * math.sin(p.z * 62 + 4 * n3(p, 5, 2)) * 0.011
    return k + 0.011 * n3((p.x, p.y, p.z * 0.5), 11, 7) + 0.004 * n3(p, 30, 1)
vs, fs, ns = melt(t, 0.030, 2, folds); sc = cloth(SHIRT_D, SHIRT, SHIRT_L, 8, 1); RIP = (-0.115, -0.15, 0.10)
def rip(p): return sstep(1.08, 0.82, math.hypot((p.x - RIP[0]) / 0.075, (p.z - RIP[2]) / 0.115) + 0.45 * n3(p, 17, 5)) * (p.y < 0)
def shirt(i, p):
    c = mix(sc(i, p), (0.19, 0.20, 0.15), 0.55 * sstep(0.25, 0.48, p.z + 0.08 * n3(p, 6, 9)))   # rot creeping down from the neck
    return mix(c, (0.045, 0.02, 0.025), rip(p))
m.add([p - n * 0.030 * rip(p) for p, n in zip(vs, ns)], fs, shirt, 0.0); body = BVHTree.FromPolygons(vs, fs)
bone(CHEST)
for k in range(4): z = 0.035 + 0.045 * k; rod(m, over([(RIP[0] + x, -0.3, z + 0.10 * abs(x + 0.02)) for x in (-0.07, -0.035, 0, 0.035, 0.07)], body, -0.012), [0.006, 0.012, 0.013, 0.012, 0.006], lambda i, p: mix((0.45, 0.36, 0.24), BONE_L, 0.5 + 0.5 * n3(p, 20)), 0, 6)
bone(-1)
for s in (1, -1):   # braces, over the shoulders and down the back
    b_ = over([(s * (0.085 + 0.02 * k), -0.35, -0.10 + 0.075 * k) for k in range(6)], body); k_ = over([(s * (0.11 - 0.018 * k), 0.4, 0.33 - 0.08 * k) for k in range(6)], body)
    top = [V((s * 0.135, -0.055, 0.425)), V((s * 0.135, 0.06, 0.447))]; pts = b_ + top + k_
    for o in (-0.014, 0.0, 0.014): rod(m, [p + V((s * o, 0, 0)) for p in pts], [0.011] * len(pts), lambda i, p: mix(LEATH_D, LEATH, clamp(0.55 + n3(p, 25))), 0, 5)
n = 30; R_ = over([(math.cos(TAU_ * i / n), math.sin(TAU_ * i / n), -0.115) for i in range(n + 1)], body, 0.012)   # a belt
bone(HIPS)
for z in (-0.014, 0.0, 0.014): rod(m, [p + V((0, 0, z)) for p in R_], [0.016] * (n + 1), lambda i, p: mix(LEATH_D, LEATH, clamp(0.5 + n3(p, 18))), 0, 5)
y = min(p.y for p in R_)
rod(m, [(-0.036, y - .014, -0.145), (0.036, y - .014, -0.145), (0.036, y - .014, -0.083), (-0.036, y - .014, -0.083), (-0.036, y - .014, -0.145)], [0.0085] * 5, BRASS, 0, 5)
ball(m, (0.155, -0.10, -0.19), 0.058, lambda i, p: mix(LEATH_D, LEATH, clamp(0.55 + n3(p, 16))), 0, 0.05, 2, (1, 0.72, 1.1)); rod(m, [(0.11, -0.125, -0.155), (0.155, -0.148, -0.165), (0.20, -0.115, -0.155)], [0.02] * 3, LEATH_D, 0, 6)
rod(m, [(-0.17, -0.07, -0.13), (-0.185, -0.085, -0.20), (-0.18, -0.08, -0.27)], [0.011, 0.012, 0.009], (0.55, 0.45, 0.28), 0, 6)   # a coil of fuse

def vein(p): return sstep(0.055, 0.015, abs(n3((p.x, p.y, p.z * 0.6), 7, 9))) * sstep(-0.25, -0.12, p.z)
# ---- skin: neck, forearms, hands. The left one is half grown over
bone(-1)
for s in (1, -1):
    t = M(); w = 1.0 if s > 0 else 1.16
    rod(t, [side(p, s) for p in ((0.355, 0.0, 0.14), EL, (0.398, -0.012, 0.0), (0.415, -0.032, -0.11), HA)], [0.052 * w, 0.056 * w, 0.062 * w, 0.047 * w, 0.038 * w], 0, 0, 10)
    ball(t, (s * 0.428, -0.062, -0.245), 0.052 * w, 0, sq=(0.66, 1.0, 1.05))
    def sinew(p, n): return 0.007 * max(0.0, ridge((p.x, p.y, p.z * 0.35), 15, s)) + 0.004 * n3(p, 26)
    vs, fs, ns = melt(t, 0.0225, 2, sinew)
    def skin(i, p, s=s): c = mix(SKIN_D, SKIN, clamp(0.45 + 0.6 * n3((p.x, p.y, p.z * 0.5), 12, 2))); c = mix(c, SKIN_L, 0.5 * sstep(0.55, 0.95, ridge((p.x, p.y, p.z * 0.35), 15, s))); return mix(mix(c, CYAN, 0.9 * vein(p) * (s < 0)), (0.15, 0.10, 0.10), 0.75 * sstep(-0.20, -0.30, p.z))
    m.add(vs, fs, skin, (lambda i, p: 0.8 * vein(p)) if s < 0 else 0.0); bone(FORE_L if s > 0 else FORE_R)
    for k in range(4):   # fingers, hooked
        y = -0.105 + 0.030 * k; l = (0.9, 1.05, 1.0, 0.8)[k]; q = [(0.432, y, -0.275), (0.442, y - 0.012, -0.275 - 0.055 * l), (0.418, y - 0.030, -0.275 - 0.098 * l), (0.392, y - 0.040, -0.275 - 0.118 * l)]
        rod(m, [side(x, s) for x in q], [0.0175 * w, 0.0160 * w, 0.0125, 0.003], lambda i, p: mix((0.10, 0.07, 0.07), SKIN, sstep(-0.385, -0.30, p.z)), 0, 6)
    rod(m, [side(x, s) for x in ((0.405, -0.095, -0.225), (0.372, -0.125, -0.265), (0.366, -0.130, -0.315))], [0.020 * w, 0.016, 0.003], lambda i, p: mix((0.10, 0.07, 0.07), SKIN, sstep(-0.32, -0.25, p.z)), 0, 6)
    bone(ARM_L if s > 0 else ARM_R); e = V(side(EL, s)); d = (e - V(side(SH, s))).normalized(); u = d.cross(V((0, 1, 0))).normalized(); v = d.cross(u)
    for j, r in enumerate((0.084, 0.088, 0.083)): rod(m, [e + d * (0.018 * j - 0.032) + (u * math.cos(TAU_ * i / 14) + v * math.sin(TAU_ * i / 14)) * (r + 0.004 * math.sin(i * 2.1 + j)) for i in range(15)], [0.0165] * 15, lambda i, p: mix(SHIRT_D, SHIRT_L, clamp(0.55 + n3(p, 22))), 0, 6)   # the rolled-up sleeve
    bone(-1)
bone(FORE_R)
for i, (z, a, h, r) in enumerate(((-0.02, 0.4, 0.075, 0.040), (-0.065, 2.0, 0.055, 0.030), (-0.10, 3.5, 0.07, 0.036), (-0.14, 0.9, 0.05, 0.026), (0.03, 2.9, 0.055, 0.03))):
    cap(m, (-0.405 - math.cos(a) * 0.045, -0.02 + math.sin(a) * 0.045, z), (-math.cos(a), math.sin(a), 0.75), h, r, CYAN, "dome", i, 0, 0.55, 7)

# ---- boots
bone(-1)
for s in (1, -1):
    t = M(); rod(t, [side(p, s) for p in ((0.163, 0.005, -0.70), (0.165, 0.010, -0.80), (0.166, 0.012, -0.88))], [0.084, 0.080, 0.078], 0, 0, 12)
    rod(t, [side(p, s) for p in ((0.166, 0.045, -0.885), (0.168, -0.055, -0.89), (0.172, -0.135, -0.898))], [0.062, 0.066, 0.064], 0, 0, 12); ball(t, (s * 0.172, -0.15, -0.892), 0.070, 0, sq=(1.0, 0.95, 0.78))
    vs, fs, ns = melt(t, 0.027, 2, lambda p, n: 0.006 * n3(p, 16) + 0.008 * sstep(-0.86, -0.78, p.z) * math.sin(p.z * 110 + 2 * n3(p, 8)))
    def boot(i, p): c = mix(LEATH_D, (0.30, 0.19, 0.12), clamp(0.5 + 0.8 * n3(p, 12, 5))); c = mix(c, (0.27, 0.25, 0.24), 0.8 * sstep(-0.135, -0.165, p.y) * sstep(-0.93, -0.90, p.z)); return mix(c, (0.20, 0.15, 0.10), 0.7 * sstep(-0.89, -0.94, p.z + 0.03 * n3(p, 9)))
    m.add([V((p.x, p.y, max(p.z, -0.938))) for p in vs], fs, boot, 0.0); bone(FOOT_L if s > 0 else FOOT_R)
    sole = [(0.0, 0.118), (0.055, 0.095), (0.062, 0.03), (0.055, -0.03), (0.074, -0.10), (0.070, -0.17), (0.035, -0.222), (-0.035, -0.222), (-0.070, -0.17), (-0.072, -0.10), (-0.052, -0.03), (-0.060, 0.03), (-0.055, 0.095)]
    slab(m, [(x, -y) for x, y in sole[::-1]], 0.030, (0.10, 0.075, 0.06), 0.0, T(V((s * 0.168, 0, -0.935))) @ RX(math.pi / 2) @ S_(1))
    for k in range(3): z = -0.845 + 0.032 * k; rod(m, [(s * 0.166 + x, -0.062 - 0.012 * (2 - k) * (1 - abs(x) / 0.05) - 0.012, z + 0.3 * abs(x)) for x in (-0.05, 0, 0.05)], [0.0075] * 3, (0.55, 0.44, 0.28), 0, 4)
    bone(-1)

# ---- head: long jaw hanging open, sunk eyes that burn, a beard of roots
t = M(); ball(t, (0, -0.045, 0.655), 0.132, 0, sq=(0.96, 1.05, 1.0)); ball(t, (0, -0.125, 0.585), 0.082, 0, sq=(1.05, 0.8, 0.8)); ball(t, (0, -0.110, 0.490), 0.080, 0, sq=(1.25, 1.0, 0.66))
rod(t, [(0, 0.045, 0.37), (0, 0.01, 0.47), (0, -0.03, 0.58)], [0.088, 0.074, 0.080], 0, 0, 12); rod(t, [(-0.098, -0.135, 0.684), (0, -0.182, 0.655), (0.098, -0.135, 0.684)], [0.030, 0.038, 0.030], 0, 0, 8)
ball(t, (0, -0.187, 0.612), 0.030, 0, sq=(0.9, 1.1, 1.2))
for s in (1, -1): ball(t, (s * 0.072, -0.145, 0.598), 0.034, 0); ball(t, (s * 0.128, -0.03, 0.625), 0.032, 0, sq=(0.5, 0.9, 1.3)); rod(t, [(s * 0.09, -0.04, 0.60), (s * 0.082, -0.09, 0.50)], [0.032, 0.030], 0, 0, 8)
def socket(p): return max(sstep(0.042, 0.018, near(p, (s * 0.052, -0.172, 0.632))) for s in (1, -1))
def maw(p): return sstep(1.15, 0.75, math.hypot(p.x / 0.052, (p.z - 0.535) / 0.030)) * (p.y < -0.09)
vs, fs, ns = melt(t, 0.0195, 1, lambda p, n: 0.004 * n3(p, 24) + 0.005 * max(0.0, ridge((p.x, p.y, p.z * 0.5), 16)) - 0.024 * socket(p) - 0.055 * maw(p))
def face(i, p):
    c = mix(SKIN_D, SKIN, clamp(0.52 + 0.7 * n3(p, 12, 6))); c = mix(c, SKIN_L, 0.45 * sstep(0.1, 0.6, n3(p, 7, 3)))
    return mix(mix(c, (0.05, 0.03, 0.035), 0.85 * socket(p)), (0.10, 0.015, 0.02), maw(p))
bone(-1); m.add(vs, fs, face, 0.0); head = BVHTree.FromPolygons(vs, fs); bone(HEAD)
for s in (1, -1): ball(m, (s * 0.052, -0.167, 0.632), 0.0265, EYE, 1.0, 0, 0, (1.15, 0.9, 0.85))
for i in range(6): x = (i - 2.5) * 0.0155; rod(m, [(x, -0.172 + abs(x) * .5, 0.562), (x, -0.176 + abs(x) * .5, 0.540 - 0.005 * (i % 2))], [0.0075, 0.003], BONE_L, 0, 4)
for i in range(5): x = (i - 2) * 0.017; rod(m, [(x, -0.152 + abs(x) * .5, 0.508), (x, -0.160 + abs(x) * .5, 0.527 + 0.005 * (i % 2))], [0.0075, 0.003], BONE_L, 0, 4)
rr = random.Random(5)
for i in range(13):
    a = (i - 6) / 6.0; x = 0.078 * math.sin(a * 1.35); y = -0.168 + 0.085 * a * a; l = (0.15 - 0.07 * abs(a)) * rr.uniform(0.8, 1.2)
    rod(m, [(x, y, 0.487 + 0.03 * abs(a)), (x * 1.12, y - 0.018, 0.487 - l * 0.45), (x * 1.0 + rr.uniform(-.02, .02), y - 0.002, 0.487 - l)], [0.0135, 0.0095, 0.002], lambda i, p: mix((0.30, 0.27, 0.17), (0.78, 0.76, 0.58), sstep(0.36, 0.49, p.z + 0.04 * n3(p, 20))), 0, 5)

# ---- helmet: a dented pot with a brim and a lamp, and a cap that broke through it
def steel(i, p): k = clamp(0.5 + 0.6 * n3(p, 9, 2) + 0.25 * n3(p, 26)); c = mix(STEEL_D, STEEL, k); return mix(c, (0.42, 0.20, 0.08), 0.75 * sstep(0.15, 0.55, n3(p, 11, 8)))   # rust
xf = T(V((0, -0.035, 0.705))) @ RX(0.13) @ RY(-0.07); h = M()
N_ = 22; prof = [(0.200, -0.004), (0.196, 0.010), (0.160, 0.018), (0.156, 0.050), (0.143, 0.094), (0.114, 0.130), (0.066, 0.152), (0.0, 0.158)]
vs = [V((math.cos(TAU_ * i / N_) * r, math.sin(TAU_ * i / N_) * r * 1.12 - (0.035 if r > 0.18 and math.sin(TAU_ * i / N_) < -0.3 else 0), z - (0.022 * sstep(0.10, 0.0, math.hypot(math.cos(TAU_ * i / N_) * r - 0.09, math.sin(TAU_ * i / N_) * r - 0.05))))) for r, z in prof[:-1] for i in range(N_)] + [V((0, 0, prof[-1][1]))]
K = len(prof) - 1; fs = [(j * N_ + i, j * N_ + (i + 1) % N_, (j + 1) * N_ + (i + 1) % N_, (j + 1) * N_ + i) for j in range(K - 1) for i in range(N_)] + [((K - 1) * N_ + i, (K - 1) * N_ + (i + 1) % N_, K * N_) for i in range(N_)] + [tuple(range(N_ - 1, -1, -1))]
h.add(vs, fs, steel, 0.0); rod(h, [(0, -0.172 + 0.0 * k, 0.03) if k == 0 else (0, 0.172 * 1.05 * -math.cos(k / 10 * math.pi), 0.035 + 0.128 * math.sin(k / 10 * math.pi)) for k in range(11)], [0.014] * 11, steel, 0, 6)   # a rib over the top
for i in range(8): a = TAU_ * (i + .5) / 8; ball(h, (math.cos(a) * 0.160, math.sin(a) * 0.180, 0.030), 0.010, BRASS, 0, 0)
rod(h, [(0, -0.165, 0.072), (0, -0.215, 0.074)], [0.046, 0.050], BRASS, 0, 12); rod(h, [(0, -0.214, 0.074), (0, -0.222, 0.074)], [0.041, 0.036], LAMP, 0.9, 12)
cap(h, (-0.065, 0.03, 0.125), (-0.35, 0.12, 1), 0.135, 0.085, RED, "dome", 3, 5, 0.0, 12); cap(h, (-0.118, -0.03, 0.095), (-0.9, -0.15, 0.8), 0.075, 0.044, RED, "dome", 5, 3, 0.0, 9); cap(h, (0.02, 0.10, 0.118), (0.1, 0.6, 1), 0.07, 0.036, RED, "dome", 7, 2, 0.0, 8)
m.join(h, xf) if hasattr(m, "join") else None
while len(m.b) < len(m.v): m.b.append(HEAD)

# ---- the build (2027-01-01, he looked weak): all of the above made broad and heavy, clothes and body alike
def axis(p, pts):   # the nearest spot on a line of points
    best = None
    for a, b in zip(pts, pts[1:]):
        d = b - a; q = a + d * clamp((p - a).dot(d) / d.length_squared)
        if best is None or (p - q).length < (p - best).length: best = q
    return best
def bulk(p, b):
    s = 1 if p.x >= 0 else -1; x = abs(p.x); z = p.z
    if b == HEAD: h = 1.0
    else: h = sstep(0.42, 0.52, z) * sstep(0.20, 0.16, x)
    arm = 0.0 if h > 0.5 else (1.0 if b in (ARM_L, ARM_R, FORE_L, FORE_R) else sstep(0.20, 0.29, x) * sstep(-0.50, -0.42, z))
    leg = sstep(-0.12, -0.26, z) * (1 - arm)
    chest = sstep(-0.12, 0.16, z) * (1 - sstep(0.43, 0.53, z)) * (1 - h)
    body = V((p.x * (1 + 0.30 * chest + 0.10 * leg), 0.02 + (p.y - 0.02) * (1 + 0.16 * chest + 0.08 * leg), z))
    if leg > 0:   # thicker legs, boots like buckets
        ln = [V(side(q, s)) for q in (HI, KN, AN, (0.168, -0.05, -0.94))]; c = axis(p, ln); k = (0.10 + 0.14 * sstep(-0.64, -0.78, z)) * leg * sstep(-0.24, -0.36, z); body += V(((p.x - c.x) * k, (p.y - c.y) * k, 0))
    if arm > 0:
        ln = [V(side(q, s)) for q in (SH, EL, HA, (0.428, -0.08, -0.34))]; c = axis(p, ln); d = sstep(0.1, -0.15, z)
        q = c + (p - c) * (1.34 + 0.16 * d) + V((s * (0.085 + 0.02 * d), 0, -0.02 * d)); body = body.lerp(q, arm)
    if h > 0:   # the head sunk between the shoulders and pushed forward
        q = V((p.x * 1.10, -0.045 + (p.y + 0.045) * 1.10 - 0.075, 0.56 + (z - 0.56) * 1.04 - 0.065)); body = body.lerp(q, h)
    return body
m.v = [bulk(V(p), b) for p, b in zip(m.v, m.b)]
GRIP = V((-0.535, -0.095, -0.325))
# ---- his pick, in his fist: the shaft stands across the forearm, so it goes up as he lifts it and comes down point first
bone(FORE_R); wood = lambda i, p: mix((0.15, 0.085, 0.045), (0.50, 0.33, 0.18), clamp(0.5 + n3((p.x, p.y * 0.2, p.z), 34)))
A = GRIP + V((0.0, 0.20, 0.02)); Z = GRIP + V((-0.02, -0.60, 0.0)); rod(m, [A.lerp(Z, k / 7) for k in range(8)], [0.033, 0.026, 0.025, 0.025, 0.026, 0.027, 0.029, 0.033], wood, 0, 7)
c = Z + V((0, 0.05, 0)); iron = lambda i, p: mix(mix(STEEL_D, STEEL, clamp(0.45 + 0.8 * n3(p, 14, 3))), (0.44, 0.21, 0.09), 0.6 * sstep(0.2, 0.5, n3(p, 10, 8)))
rod(m, [c + V((0, 0.95 * z * z, z)) for z in (-0.40, -0.30, -0.19, -0.08, 0.0, 0.08, 0.18, 0.28, 0.345)], [0.004, 0.024, 0.036, 0.046, 0.050, 0.046, 0.036, 0.030, 0.026], iron, 0, 7)
rod(m, [c + V((0, 0, -0.045)), c + V((0, 0, 0.045))], [0.058, 0.058], iron, 0, 8)
for k in range(3): y = 0.08 - 0.05 * k; rod(m, [GRIP + V((math.cos(TAU_ * i / 8) * 0.034, y + 0.008 * i / 8, math.sin(TAU_ * i / 8) * 0.034)) for i in range(9)], [0.012] * 9, LEATH, 0, 4)
# ---- an iron plate over that shoulder, riveted and strapped on
bone(ARM_R); sc_ = V((-0.345, 0.01, 0.37))
for k, (a0, a1, r) in enumerate(((-0.15, 0.75, 0.196), (0.62, 1.25, 0.188), (1.12, 1.68, 0.180))):   # three plates, one under the other
    def plate(u, v, a0=a0, a1=a1, r=r): a = lerp(a0, a1, v); b_ = (u - 0.5) * 2.5; return (sc_.x - math.sin(a) * math.cos(b_) * r * 1.02, sc_.y + math.sin(b_) * r * 1.02 * (0.55 + 0.45 * math.sin(a + 0.25)), sc_.z + math.cos(a) * r - 0.012 * v)
    sheet(m, plate, 10, 4, lambda i, p: mix(mix(STEEL_D, (0.46, 0.45, 0.45), clamp(0.5 + 0.7 * n3(p, 12, 5))), (0.42, 0.20, 0.08), 0.8 * sstep(0.1, 0.5, n3(p, 9, 2))), 0.0)
    rod(m, [plate(u / 10, 1.0) for u in range(11)], [0.012] * 11, STEEL_D, 0, 5)
    for u in (0.12, 0.88): ball(m, plate(u, 0.72), 0.014, BRASS, 0, 0)
# ---- rot that grew through him: shelves and caps over the other shoulder and the back, and cracks that glow
bone(CHEST)
for i, (x, y, z, a, w) in enumerate(((0.315, 0.055, 0.475, -0.9, 0.27), (0.35, 0.075, 0.40, -1.1, 0.22), (0.21, 0.19, 0.40, -0.4, 0.24), (0.12, 0.235, 0.28, -0.25, 0.19), (-0.07, 0.24, 0.20, 0.2, 0.16))): hang_shelf(m, (x, y, z), a, -0.38, w, w * 0.78, 0.045, ((0.80, 0.34, 0.10), (0.72, 0.24, 0.08))[i % 2], 30 + i, 0.15)
for i, (x, y, z, d, h_, r) in enumerate(((0.05, 0.20, 0.42, (0.1, 0.75, 1), 0.20, 0.125), (-0.10, 0.215, 0.37, (-0.3, 1, 0.9), 0.14, 0.085), (0.17, 0.15, 0.46, (0.5, 0.5, 1), 0.15, 0.08))): cap(m, (x, y, z), d, h_, r, RED, "dome", 11 + i, 5, 0.0, 11)
for i, (x, y, z, h_, r) in enumerate(((0.275, -0.02, 0.50, 0.11, 0.055), (0.235, 0.05, 0.50, 0.14, 0.05), (0.33, -0.055, 0.455, 0.07, 0.036))): cap(m, (x, y, z), (0.35, -0.15, 1), h_, r, CYAN, "dome", 20 + i, 0, 0.55, 8)
# ---- what a miner carries: sticks of dynamite across his chest on a strap, a rope, a knee plate
body2 = BVHTree.FromPolygons([V(p) for p in m.v], [f for f in m.f if all(m.b[i] == -1 for i in f)])
def on(x, z, out=0.012, back=False):
    o = V((x, 0.9 if back else -0.9, z)); h = body2.ray_cast(o, V((0, -1 if back else 1, 0)), 1.6); return (h[0] + V((0, out if back else -out, 0))) if h[0] else V((x, 0, z))
st = [on(0.235 - 0.44 * k / 8, 0.40 - 0.47 * k / 8) for k in range(9)]
for o in (-0.02, 0.0, 0.02): rod(m, [p + V((o * 0.73, 0, o * 0.68)) for p in st], [0.015] * 9, lambda i, p: mix(LEATH_D, LEATH, clamp(0.6 + n3(p, 22))), 0, 5)
for k in range(4):
    p = on(0.155 - 0.088 * k, 0.315 - 0.094 * k, 0.036); d = V((0.73, 0, 0.68)).cross(V((0, 1, 0))).normalized()
    rod(m, [p - V((0.045, 0, 0.050)), p + V((0.045, 0, 0.050))], [0.031, 0.031], lambda i, q: mix((0.38, 0.05, 0.04), (0.80, 0.14, 0.09), clamp(0.6 + n3(q, 20))), 0, 8); rod(m, [p + V((0.045, 0, 0.050)), p + V((0.062, -0.012, 0.085)), p + V((0.05, -0.02, 0.11))], [0.007, 0.006, 0.005], (0.72, 0.62, 0.42), 0, 4)
    rod(m, [p - V((0.006, 0, 0.007)), p + V((0.006, 0, 0.007))], [0.034, 0.034], BRASS, 0, 8)
bone(HIPS)
for k in range(4): r = 0.07 - 0.006 * k; rod(m, [(-0.235 - 0.012 * k, -0.03 + math.cos(TAU_ * i / 12) * r, -0.20 + math.sin(TAU_ * i / 12) * r * 1.2) for i in range(13)], [0.015] * 13, lambda i, p: mix((0.30, 0.22, 0.12), (0.66, 0.54, 0.34), clamp(0.5 + n3(p, 50))), 0, 5)
bone(SHIN_L); kn = V((0.170, -0.155, -0.545))
def cup(u, v): a = (u - 0.5) * 2.1; b_ = (v - 0.5) * 1.9; return (kn.x + math.sin(a) * 0.105, kn.y + 0.10 - math.cos(a) * math.cos(b_) * 0.125, kn.z + math.sin(b_) * 0.10)
sheet(m, cup, 8, 6, lambda i, p: mix(mix(STEEL_D, (0.46, 0.45, 0.45), clamp(0.5 + 0.7 * n3(p, 12, 1))), (0.42, 0.20, 0.08), 0.8 * sstep(0.1, 0.5, n3(p, 9, 4))), 0.0)
rod(m, [cup(u / 8, 1.0) for u in range(9)], [0.011] * 9, STEEL_D, 0, 5); rod(m, [cup(u / 8, 0.0) for u in range(9)], [0.011] * 9, STEEL_D, 0, 5)
bone(-1); print("tris", sum(len(f) - 2 for f in m.f)); done(m, "miner", 48)
