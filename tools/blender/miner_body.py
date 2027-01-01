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
SKIN_D, SKIN, SKIN_L = (0.17, 0.21, 0.17), (0.45, 0.52, 0.38), (0.72, 0.74, 0.55)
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

# ---- skin: neck, forearms, hands. The left one is half grown over
bone(-1)
for s in (1, -1):
    t = M(); w = 1.0 if s > 0 else 1.16
    rod(t, [side(p, s) for p in ((0.355, 0.0, 0.14), EL, (0.398, -0.012, 0.0), (0.415, -0.032, -0.11), HA)], [0.052 * w, 0.056 * w, 0.062 * w, 0.047 * w, 0.038 * w], 0, 0, 10)
    ball(t, (s * 0.428, -0.062, -0.245), 0.052 * w, 0, sq=(0.66, 1.0, 1.05))
    def sinew(p, n): return 0.007 * max(0.0, ridge((p.x, p.y, p.z * 0.35), 15, s)) + 0.004 * n3(p, 26)
    vs, fs, ns = melt(t, 0.0225, 2, sinew)
    def skin(i, p, s=s): c = mix(SKIN_D, SKIN, clamp(0.45 + 0.6 * n3((p.x, p.y, p.z * 0.5), 12, 2))); c = mix(c, SKIN_L, 0.5 * sstep(0.55, 0.95, ridge((p.x, p.y, p.z * 0.35), 15, s))); return mix(c, (0.15, 0.10, 0.10), 0.75 * sstep(-0.20, -0.30, p.z))
    m.add(vs, fs, skin, 0.0); bone(FORE_L if s > 0 else FORE_R)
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
t = M(); ball(t, (0, -0.045, 0.655), 0.132, 0, sq=(0.96, 1.05, 1.0)); ball(t, (0, -0.125, 0.585), 0.082, 0, sq=(1.05, 0.8, 0.8)); ball(t, (0, -0.105, 0.495), 0.070, 0, sq=(1.10, 1.0, 0.62))
rod(t, [(0, 0.045, 0.37), (0, 0.01, 0.47), (0, -0.03, 0.58)], [0.088, 0.074, 0.080], 0, 0, 12); rod(t, [(-0.085, -0.135, 0.672), (0, -0.172, 0.662), (0.085, -0.135, 0.672)], [0.024, 0.030, 0.024], 0, 0, 8)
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

# ---- on his back: his pick, and shelves grown over the shoulder
bone(CHEST)
A, Z = V((-0.17, 0.215, -0.16)), V((0.15, 0.255, 0.56)); rod(m, [A.lerp(Z, k / 6) for k in range(7)], [0.019, 0.016, 0.016, 0.016, 0.016, 0.018, 0.021], lambda i, p: mix((0.16, 0.09, 0.05), (0.46, 0.30, 0.17), clamp(0.5 + n3((p.x, p.y, p.z * 0.2), 30))), 0, 7)
d = (Z - A).normalized(); u = V((1, 0, -d.x / d.z)).normalized(); c = Z - d * 0.05
rod(m, [c + u * x + d * (0.055 - 2.1 * x * x) for x in (-0.25, -0.18, -0.10, -0.03, 0.03, 0.10, 0.17, 0.23)], [0.003, 0.014, 0.022, 0.030, 0.030, 0.023, 0.018, 0.014], lambda i, p: mix(STEEL_D, STEEL, clamp(0.45 + 0.8 * n3(p, 14, 3))), 0, 6)
rod(m, [(-0.21, 0.10, -0.03), (-0.13, 0.225, -0.05), (0.0, 0.235, 0.05)], [0.011] * 3, LEATH, 0, 5)
for i, (x, y, z, a, w) in enumerate(((-0.245, 0.065, 0.42, 0.9, 0.17), (-0.20, 0.135, 0.35, 0.5, 0.15), (-0.27, 0.075, 0.30, 1.1, 0.12))): hang_shelf(m, (x, y, z), -math.pi + a + math.pi, -0.35, w, w * 0.75, 0.034, (0.80, 0.34, 0.10), 30 + i, 0.15)
for i, (x, y, z, h_, r) in enumerate(((0.235, 0.075, 0.43, 0.085, 0.040), (0.275, 0.045, 0.415, 0.06, 0.028), (0.205, 0.10, 0.415, 0.055, 0.026))): cap(m, (x, y, z), (0.35, 0.3, 1), h_, r, CYAN, "dome", 20 + i, 0, 0.5, 7)
bone(-1); print("tris", sum(len(f) - 2 for f in m.f)); done(m, "miner", 48)
