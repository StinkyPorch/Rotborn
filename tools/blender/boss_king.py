"""Builds models/enemies/rot_king_2.glb: the Rot King, the last of the bosses. A hunched colossus of burnt, cracked wood
with a furnace in his chest, in the broken iron and gold of a king; his cap has torn loose and stands behind his head like
a rising sun; one arm has overgrown into a fist as big as a cart, the other swings a sword as long as he is tall.
Pieces on the bones plate_a..d break off as he loses health (boss_motion_king.gd). Run: blender -b -P"""
import os
_l = os.path.join(os.path.dirname(os.path.abspath(__file__)), "boss_flesh.py"); exec(compile(open(_l, encoding="utf-8").read(), _l, "exec"))
HOT = (1.0, 0.72, 0.26); FIRE = (1.0, 0.4, 0.1)
IRON = (0.47, 0.46, 0.54); IRON_D = (0.3, 0.29, 0.36); GOLD = (0.86, 0.58, 0.2); GOLD_D = (0.5, 0.3, 0.1); BONE = (0.9, 0.82, 0.64); RED = (0.66, 0.05, 0.08); RED_D = (0.3, 0.02, 0.06)
HEAD = V((0, -1.3, 6.05))
bones = [("hips", None, (0, 0.1, 3.0)), ("spine", "hips", (0, 0.1, 3.6)), ("chest", "spine", (0, 0.05, 4.25)), ("neck", "chest", (0, -0.6, 5.6)), ("head", "neck", (0, -1.0, 5.8)),
    ("jaw", "head", (0, -1.15, 5.78)), ("crown", "head", (0, -1.15, 6.6))]
for s, n in ((1, "_l"), (-1, "_r")):
    L = s > 0
    bones += [("arm" + n, "chest", (s * 1.85, 0.0, 5.4)), ("fore" + n, "arm" + n, (2.75, 0.2, 3.95) if L else (-2.5, 0.15, 4.0)), ("hand" + n, "fore" + n, (2.85, -0.3, 2.2) if L else (-2.55, -0.25, 2.55)),
        ("thigh" + n, "hips", (s * 0.78, 0.1, 2.9)), ("shin" + n, "thigh" + n, (s * 1.12, -0.25, 1.62)), ("foot" + n, "shin" + n, (s * 1.18, 0.12, 0.42))]
bones += [("weapon", "hand_r", (-2.57, -0.45, 2.24)), ("plate_a", "chest", (0.75, -1.0, 4.7)), ("plate_c", "chest", (-0.75, -1.0, 4.7)), ("plate_b", "arm_r", (-2.05, 0, 5.9)), ("plate_d", "shin_l", (1.15, -0.5, 1.2))]
CA = (-1.2, -0.6, 0.0, 0.6, 1.2)
def cloak(u, v):
    a = lerp(-1.62, 1.62, u); r = lerp(1.55, 2.6, v ** 0.8); fold = 0.2 * math.sin(a * 6.5 + 0.6) * sstep(0.05, 0.6, v) + 0.07 * math.sin(a * 13) * v
    z = lerp(5.75 - 0.25 * a * a, 0.3 + 0.16 * math.sin(a * 5) + 0.7 * max(0.0, math.sin(a * 7 + 1)) ** 3, v)
    return (math.sin(a) * (r + fold) * 1.12, 0.25 + math.cos(a) * (r + fold) * 0.66 + 0.45 * v * v, z)
for i, a in enumerate(CA):
    for k, v in enumerate((0.05, 0.3, 0.54, 0.78)): bones.append(("cloak_%s%d" % ("abcde"[i], k + 1), "chest" if k == 0 else "cloak_%s%d" % ("abcde"[i], k), cloak((a + 1.62) / 3.24, v)))
for n, x, y in (("front", 0.0, -0.78), ("side_l", 1.0, -0.3), ("side_r", -1.0, -0.3)):
    for k in range(3 if n == "front" else 2): bones.append((n + str(k + 1), "hips" if k == 0 else n + str(k), (x, y - 0.05 * k, 2.9 - 0.65 * k)))
for i, x in enumerate((-0.32, 0.0, 0.32)): bones += [("beard%d" % (i * 2 + 1), "jaw", (x, -1.95, 5.4)), ("beard%d" % (i * 2 + 2), "beard%d" % (i * 2 + 1), (x, -1.98, 4.75))]
b = Boss("rot_king_2", bones, 5)

# ---- the body: heavy above, planted below
lump = lambda f, o: (lambda k, i: 1 + 0.13 * math.sin(k * TAU / 14 * f + i * o))
b.meat((0, 0.1, 2.95), 0.85, "hips", (1.2, 0.95, 0.8)); b.limb([(0, 0.15, 2.9), (0, 0.1, 3.5), (0, 0.1, 4.2)], [0.8, 0.82, 1.1], ["hips", "spine", "chest"], 12, 16)
b.meat((0, 0.2, 4.75), 1.3, "chest", (1.32, 0.84, 0.86)); b.meat((0, 0.6, 5.35), 1.0, "chest", (1.55, 0.85, 0.72))
for s, n in ((1, "_l"), (-1, "_r")):
    k = 1.32 if s > 0 else 1.0; j = "fore" + n; e, h = b.at["fore" + n], b.at["hand" + n]
    b.meat((s * 0.78, -0.68, 4.95), 0.62, "chest", (1.15, 0.6, 0.85))                                       # chest muscle, a gap between
    for i in range(3): b.limb([(s * 1.15, -0.1, 4.25 - 0.3 * i), (s * 0.95, -0.72, 4.15 - 0.3 * i), (s * 0.3, -0.95 + 0.06 * i, 4.05 - 0.28 * i)], [0.2, 0.18, 0.12], [["chest"] * 3, [{"chest": .7, "spine": .3}] * 3, ["spine"] * 3][i], 8, 10)
    b.meat((s * 1.8, 0.0, 5.35), 0.78 * (1.15 if s > 0 else 1), {"arm" + n: 0.75, "chest": 0.25})
    b.limb([(s * 1.85, 0, 5.35), (s * 2.3, 0.12, 4.75), tuple(e)], [0.62 * k, 0.6 * k, 0.42 * k], ["arm" + n, "arm" + n, {"arm" + n: .5, j: .5}], 14, 14, lump(3, 0.5))
    b.limb([tuple(e), tuple(e.lerp(h, 0.35) + V((s * 0.12, 0.05, 0))), tuple(e.lerp(h, 0.75) + V((s * 0.06, 0, 0))), tuple(h)], [0.42 * k, 0.62 * k * (1.15 if s > 0 else 1), 0.6 * k if s > 0 else 0.46, 0.44 * k if s > 0 else 0.34], [{"arm" + n: .5, j: .5}, j, j, {j: .5, "hand" + n: .5}], 16, 14, lump(3, 0.6))
    if s < 0:
        b.meat(h + V((-0.02, -0.12, -0.2)), 0.36, "hand" + n, (0.8, 1.2, 1.1))
        for q in range(4): y = -0.78 + 0.22 * q; x = -2.57; b.limb([(x - 0.18, y, 2.28), (x - 0.3, y, 2.04), (x - 0.04, y, 1.93), (x + 0.16, y, 2.08)], [0.14, 0.135, 0.12, 0.09], ["hand" + n] * 4, 8, 9)
        b.limb([(-2.34, -0.6, 2.42), (-2.2, -0.84, 2.16), (-2.34, -0.88, 1.92)], [0.15, 0.13, 0.09], ["hand" + n] * 3, 7, 9)
    else:   # the fist that outgrew him
        b.meat(h + V((0.0, -0.2, -0.2)), 0.68, "hand" + n, (0.95, 1.05, 0.9))
        for q in range(4):
            y = -1.05 + 0.4 * q; x = 2.95
            b.limb([(x + 0.12, y, 2.15), (x + 0.36, y * 1.12, 1.62), (x + 0.22, y * 1.15 - 0.05, 1.12), (x - 0.12, y * 1.15 - 0.08, 0.78)], [0.27, 0.25, 0.2, 0.12], ["hand" + n] * 4, 10, 10)
        b.limb([(2.5, -0.7, 2.2), (2.14, -1.0, 1.8), (2.16, -1.12, 1.3)], [0.27, 0.23, 0.14], ["hand" + n] * 3, 8, 10)
    b.limb([(s * 0.62, 0.1, 2.95), (s * 0.95, -0.05, 2.3), tuple(b.at["shin" + n])], [0.72, 0.7, 0.46], [{"hips": .5, "thigh" + n: .5}, "thigh" + n, {"thigh" + n: .5, "shin" + n: .5}], 14, 14, lump(3, 0.7))
    b.limb([tuple(b.at["shin" + n]), (s * 1.2, 0.05, 1.15), (s * 1.18, 0.12, 0.42)], [0.47, 0.56, 0.38], [{"thigh" + n: .5, "shin" + n: .5}, "shin" + n, {"shin" + n: .5, "foot" + n: .5}], 14, 14, lump(3, -0.7))
    for q in range(4):   # toes like roots
        a = -math.pi / 2 + (q - 1.5) * 0.62; r = 1.0 + 0.12 * (q in (1, 2)); c = V((s * 1.18, 0.12, 0))
        b.limb([tuple(c + V((0, 0, 0.42))), tuple(c + V((math.cos(a) * r * 0.55, math.sin(a) * r * 0.55, 0.32))), tuple(c + V((math.cos(a) * r, math.sin(a) * r, 0.12)))], [0.34, 0.27, 0.13], ["foot" + n] * 3, 9, 10)
b.limb([(0, -0.1, 5.4), (0, -0.65, 5.65), (0, -1.05, 5.9)], [0.75, 0.6, 0.5], ["chest", "neck", "head"], 10, 14)
b.meat(HEAD + V((0, 0.05, 0.1)), 0.6, "head", (0.98, 1.0, 1.02))
b.limb([HEAD + V((0, -0.5, 0.18)), HEAD + V((0, -0.76, 0.02)), HEAD + V((0, -0.78, -0.16))], [0.13, 0.12, 0.15], ["head"] * 3, 6, 8)
for s in (1, -1):
    b.limb([HEAD + V((s * 0.05, -0.6, 0.27)), HEAD + V((s * 0.32, -0.62, 0.46)), HEAD + V((s * 0.6, -0.32, 0.6))], [0.13, 0.17, 0.1], ["head"] * 3, 8, 9)
    b.limb([HEAD + V((s * 0.6, -0.1, 0.0)), HEAD + V((s * 0.5, -0.5, -0.12)), HEAD + V((s * 0.22, -0.72, -0.2))], [0.18, 0.19, 0.13], ["head"] * 3, 8, 9)
def push(p, n): q = (p.x, p.y, p.z * 0.35); return 0.08 * max(0.0, ridge(q, 1.7, 2)) ** 1.6 - 0.03 + 0.02 * n3(p, 5, 5)
HRT = V((0, -0.72, 4.5))
def heart(p): return sstep(1.7, 0.35, (V(p) - HRT).length)
def mask(p):   # where the crust may crack open
    p = V(p); a = sstep(1.9, 2.5, p.x) * (0.62 + 0.38 * sstep(5.2, 3.0, p.z)); leg = 0.5 * sstep(2.6, 1.6, p.z)
    return clamp(max(0.36, a, leg, heart(p) * 0.85, 0.5 * sstep(-1.6, -2.4, p.x)) - (0.35 if p.y < -1.2 and p.z > 5.5 else 0), 0.0, 0.88)
def skin(p, n):
    k = clamp(0.35 + 0.45 * n3((p.x, p.y, p.z * 0.4), 1.4, 3) + 0.4 * max(0.0, ridge((p.x, p.y, p.z * 0.35), 1.7, 2)))
    c = mix((0.29, 0.21, 0.24), (0.58, 0.43, 0.39), k); c = mix(c, (0.36, 0.42, 0.24), 0.5 * sstep(0.5, 0.95, n.z) * sstep(0.0, 0.3, n3(p, 1.5, 9)))
    if p.y < -1.25 and p.z > 5.55: c = mix(c, (0.62, 0.48, 0.4), 0.75)      # the face: paler, so it reads
    return c
b.kind = 1; b.melt(0.075, skin, lambda p, n: mask(p), 0.95, 2, push); b.kind = 0
b.ball(HRT + V((0, 0.1, 0)), 0.5, lambda i, p: mix(FIRE, HOT, clamp(0.4 + n3(p, 3, 2) * 1.4)), "chest", 1.0, 0.25, 3, (0.85, 0.75, 1.35), 0.0, 3)
for s in (1, -1):
    for i in range(4): z = 5.1 - 0.36 * i; b.rod([(s * 0.75, -0.95, z + 0.1), (s * 0.5, -1.2, z), (s * 0.16, -1.24, z - 0.12)], [0.12, 0.1, 0.03], BONE, "chest", 0, 7, 0.25, 7)      # ribs, broken open

# ---- the face
b.ball(HEAD + V((0, -0.42, -0.3)), 0.33, (0.35, 0.06, 0.02), "head", 0.5, 0, 0, (1.15, 0.8, 0.6), 0)
b.kind = 1; b.rod([HEAD + V(q) for q in ((-0.6, -0.05, -0.18), (-0.52, -0.5, -0.5), (0, -0.82, -0.6), (0.52, -0.5, -0.5), (0.6, -0.05, -0.18))], [0.2, 0.22, 0.26, 0.22, 0.2], (0.5, 0.38, 0.33), "jaw", 0.25, 12, 0.8, 18); b.kind = 0
for s in (1, -1):
    q = RY(-s * 0.5); e = HEAD + V((s * 0.31, -0.55, 0.16)); b.ball(e, 0.22, (0.05, 0.02, 0.03), "head", 0, 0, 0, (1.2, 0.6, 0.72), 0, 2, q); b.ball(e + V((0, -0.1, 0)), 0.16, HOT, "head", 1.0, 0, 0, (1.25, 0.55, 0.55), 0, 2, q)
    b.rod([HEAD + V((s * x, y, z)) for x, y, z in ((0.4, -0.66, -0.5), (0.66, -0.92, -0.42), (0.76, -0.98, -0.02), (0.66, -0.94, 0.34))], [0.15, 0.135, 0.09, 0.008], lambda i, p: mix((0.55, 0.38, 0.24), (1.0, 0.95, 0.8), sstep(5.6, 5.95, p.z)), "jaw", 0, 10, 0.15, 10)
    b.kind = 2; b.rod([HEAD + V((s * (0.66 + 0.15 * math.cos(t)), -0.92 + 0.15 * math.sin(t), -0.4)) for t in [TAU * i / 10 for i in range(11)]], 0.045, GOLD, "jaw", 0, 6, 0.4); b.kind = 0
for i in range(7): x = (i - 3) * 0.125; y = -0.78 + abs(x) * 0.45; big = 1.5 if i in (1, 5) else 1.0; b.spike(HEAD + V((x, y, -0.4)), (0, -0.05, 1), 0.2, 0.055, BONE, "jaw", 0, 6); b.spike(HEAD + V((x * 0.95, y + 0.03, -0.17)), (0, 0, -1), 0.19 * big, 0.052, BONE, "head", 0, 6)
for i in range(3): fronds(b, (-0.36 + 0.36 * i, -1.98 + 0.12 * abs(i - 1), 5.36), (0, -0.04, -1), (0.36, 0, 0), ["beard%d" % (i * 2 + 1), "beard%d" % (i * 2 + 2)], 1.75 - 0.4 * abs(i - 1), 0.085, (0.78, 0.68, 0.55), (0.4, 0.2, 0.16), 5 + i, 7, 0.05)

# ---- the cap, torn loose: it stands behind his head, gills to the front, gilded and spiked round its rim
CR = 1.72; CX = T((0, -0.72, 6.5)) @ RX(-1.02)
def rimr(a): return CR * (1 + 0.035 * math.sin(a * 3 + 1.4) + 0.02 * math.sin(a * 7)) * (1 - 0.2 * max(0.0, math.sin(a * 2.5 + 2.9)) ** 18)
def capz(t, a): return 1.0 * max(0.0, 1 - t ** 2.3) ** 0.75 - 0.14 * t ** 3 + (0.08 * math.sin(a * 3 + 1) + 0.05 * math.sin(a * 7)) * t * t
SEG = 112; prof = [(0.02, 1), (0.15, 1), (0.3, 1), (0.45, 1), (0.6, 1), (0.74, 1), (0.86, 1), (0.95, 1), (1.0, 1), (0.99, 0), (0.88, 2), (0.66, 2), (0.42, 2), (0.24, 2)]; vs, fs, cc, gg, rr_ = [], [], [], [], []
for t, side in prof:
    for k in range(SEG):
        a = TAU * k / SEG; r = t * rimr(a); x, y = math.sin(a) * r, -math.cos(a) * r; p = (x, y, 0)
        if side == 1: z = capz(min(t, 0.99), a) + 0.05 * n3(p, 2.2, 4); c = mix(RED, (0.86, 0.16, 0.12), clamp(n3(p, 1.7, 2) + 0.2)); c = mix(c, RED_D, clamp(sstep(0.5, 0.92, t) * 0.8 + 0.6 * max(0, ridge((math.sin(a), math.cos(a), t * 0.3), 5, 1)) ** 3 * t)); g = 0.0; q = 0.25
        elif side == 0: z = capz(0.99, a) - 0.1; c = (0.5, 0.12, 0.08); g = 0.0; q = 0.2
        else: up = k % 2; f = 1 - t; z = capz(0.99, a) - 0.1 + 0.34 * sstep(0, 0.5, f) - (0.17 * sstep(0.02, 0.2, f) if up else 0); c = mix((0.72, 0.16, 0.1), (1.0, 0.5, 0.18), f * 1.3) if up else (0.14, 0.02, 0.03); g = 0.55 * f if up else 0.0; q = 0.0
        vs.append((x, y, z)); cc.append(c); gg.append(g); rr_.append(q)
for j in range(len(prof) - 1):
    for k in range(SEG): k1 = (k + 1) % SEG; fs.append((j * SEG + k, j * SEG + k1, (j + 1) * SEG + k1, (j + 1) * SEG + k))
fs.append(tuple(range(SEG))); fs.append(tuple((len(prof) - 1) * SEG + k for k in range(SEG))[::-1])
b.add(vs, fs, lambda i, p: cc[i], "head", lambda i, p: gg[i], lambda i, p: rr_[i], CX)
def on(t, a, up=0.0): r = t * rimr(a); return CX @ V((math.sin(a) * r, -math.cos(a) * r, capz(t, a) + up)), (CX.to_3x3() @ V((math.sin(a) * t * 0.9, -math.cos(a) * t * 0.9, 1))).normalized()
rr = random.Random(4)
for i in range(30): a = i * 2.39996 + rr.uniform(-.2, .2); p, n = on(0.35 + 0.55 * (i / 30) ** 0.7, a); r = rr.uniform(0.08, 0.17); b.add(*blob(2, (r, r, r * 0.55), 0.25, 2.5, i), (0.95, 0.84, 0.66), "head", 0.0, 0.45, al(p, n))
gold = lambda i, p: mix(GOLD_D, GOLD, clamp(0.55 + 0.7 * n3(p, 2.2, 7)))
b.kind = 2
A_ = [i * TAU / 64 - math.pi for i in range(65)]; rim_ = [CX @ V((math.sin(a) * rimr(a) * 1.0, -math.cos(a) * rimr(a) * 1.0, capz(0.99, a) - 0.05)) for a in A_]
b.rod([p for a, p in zip(A_, rim_) if abs(a) < 2.35], 0.1, gold, "head", 0, 8, 0.3)
for i in range(11):   # rays
    a = (i - 5) * 0.4; h = (1.35, 0.6, 1.0, 0.5, 0.8, 0.45)[abs(i - 5)]; o = CX @ V((math.sin(a) * rimr(a) * 0.98, -math.cos(a) * rimr(a) * 0.98, capz(0.99, a) - 0.05)); d = (CX.to_3x3() @ V((math.sin(a), -math.cos(a), 0.12))).normalized()
    if i == 8: h = 0.25     # one is broken off
    b.rod([o - d * 0.1, o + d * h * 0.3, o + d * h * 0.7, o + d * h], [0.15, 0.17, 0.09, 0.01 if i != 8 else 0.07], gold, "head", 0, 6, 0.15)
    if h > 0.7: b.kind = 0; b.ball(o + d * h * 0.3 + V((0, -0.13, 0)), 0.1, HOT, "head", 1.0, 0, i, (1, 1, 1.5), 0); b.kind = 2
# the crown proper, on his brow
C2 = T(HEAD + V((0, 0.06, 0.5))) @ RX(-0.12); n = 36; pr = [(0.58, -0.1), (0.67, -0.08), (0.7, 0.02), (0.65, 0.06), (0.65, 0.16), (0.71, 0.2), (0.69, 0.3), (0.58, 0.3), (0.55, -0.06)]; k_ = len(pr)
b.add([V((math.cos(TAU * i / n) * r, math.sin(TAU * i / n) * r * 1.03, z)) for i in range(n) for r, z in pr], [(i * k_ + j, ((i + 1) % n) * k_ + j, ((i + 1) % n) * k_ + (j + 1) % k_, i * k_ + (j + 1) % k_) for i in range(n) for j in range(k_)], gold, "crown", 0, 0.15, C2)
for i in range(9):
    a = TAU * i / 9 - math.pi / 2; h = (1.15, 0.62, 0.85, 0.5, 0.42, 0.42, 0.5, 0.85, 0.62)[i]; q = lambda r, z: C2 @ V((math.cos(a) * r, math.sin(a) * r, z))
    b.rod([q(0.67, 0.12), q(0.72, 0.12 + h * 0.4), q(0.78, 0.12 + h * 0.75), q(0.86, 0.14 + h)], [0.14, 0.13, 0.075, 0.008], gold, "crown", 0, 6, 0.15)
    b.kind = 0; b.ball(q(0.74, 0.12), 0.09 if i else 0.15, HOT, "crown", 1.0, 0, i, (1, 1, 1.25), 0); b.kind = 2

# ---- iron and gold
iron = lambda u, v: mix(IRON_D, IRON, clamp(0.5 + 0.8 * n3((u * 4, v * 4, 2), 1.3, 5)))
def lame(c, rx, ry, rz, t0, t1, p0, p1, xf, jag=0.0, sd=0):   # part of a dome: t from its top down, p round it
    def fn(u, v):
        p = lerp(p0, p1, u); t = lerp(t0, t1, v) - (jag * max(0.0, math.sin(u * 17 + sd)) ** 2 * v if jag else 0); return V(c) + (xf @ V((math.sin(t) * math.cos(p) * rx, math.sin(t) * math.sin(p) * ry, math.cos(t) * rz)))
    return fn
X = RY(-0.5)      # his right shoulder: four plates like the back of a beetle, the top one breaks off
b.plate(lame((-1.95, 0.0, 5.25), 1.25, 1.2, 1.1, 0.0, 1.05, 0, TAU, X), 28, 9, iron, "plate_b", 0.12, 0.085, GOLD, sides="V")
b.plate(lame((-2.05, 0.02, 5.02), 1.2, 1.16, 1.0, 0.55, 1.45, 1.4, TAU - 1.4, X), 24, 7, iron, "arm_r", 0.1, 0.075, GOLD, sides="uUV")
b.plate(lame((-2.18, 0.04, 4.72), 1.05, 1.05, 0.95, 0.75, 1.55, 1.5, TAU - 1.5, X), 22, 6, iron, "arm_r", 0.1, 0.07, GOLD, sides="uUV")
for (x, y, z), d, h in (((-2.35, -0.1, 6.15), (-0.5, -0.1, 1), 1.25), ((-1.75, -0.35, 6.3), (-0.1, -0.35, 1), 0.85), ((-2.8, 0.1, 5.75), (-1, 0.1, 0.8), 0.95), ((-1.9, 0.5, 6.25), (-0.15, 0.5, 1), 0.8)): b.spike((x, y, z), d, h, 0.2, gold, "plate_b", 0, 7, 0.12, 0.15)
def breast(s):
    def fn(u, v):   # u from the middle out, v down
        a = lerp(0.2 + 0.32 * math.sin(v * math.pi * 0.95), 1.5, u); jag = 0.1 * math.sin(v * 23 + s) * (1 - u); a = max(0.08, a + jag); z = lerp(5.5 - 0.22 * u, 3.95 + 0.25 * u + 0.12 * math.sin(u * 13), v)
        r = 1 + 0.12 * math.sin(v * math.pi) + 0.05; return (s * math.sin(a) * 1.62 * r, 0.1 - math.cos(a) * 1.18 * r - 0.1 * math.sin(v * math.pi) * (1 - u), z)
    return fn
b.plate(breast(1), 16, 14, iron, "plate_a", 0.11, 0.07, GOLD); b.plate(breast(-1), 16, 14, iron, "plate_c", 0.11, 0.07, GOLD)
def gorget(u, v): a = lerp(-2.45, 2.45, u) + math.pi / 2; r = lerp(1.0, 1.32, (1 - v)) ; return (math.cos(a) * r * 1.22, 0.15 + math.sin(a) * r * 0.95, 5.55 + 0.85 * (1 - v) - 0.35 * abs(math.cos(a)) ** 2 + 0.25 * max(0, math.sin(a)) * (1 - v))
b.plate(gorget, 30, 5, iron, "chest", 0.1, 0.08, GOLD, sides="uUv")
b.rod([(math.cos(TAU * i / 32) * 1.12, 0.12 + math.sin(TAU * i / 32) * 0.95, 3.05 + 0.04 * math.sin(i * 2.1)) for i in range(33)], 0.17, gold, "hips", 0, 8, 0.2)
for i in range(16): a = TAU * i / 16; b.ball((math.cos(a) * 1.28, 0.12 + math.sin(a) * 1.1, 3.05), 0.075, gold, "hips", 0, 0, i, (1, 1, 1), 0.5)
b.ball((0, -0.95, 3.05), 0.36, gold, "hips", 0, 0.04, 1, (1.05, 0.55, 1.15), 0.2); b.kind = 0; b.ball((0, -1.12, 3.05), 0.2, HOT, "hips", 1.0, 0, 1, (1, 0.6, 1.25), 0); b.kind = 2
for s, n in ((1, "_l"), (-1, "_r")):   # hip plates, knees, greaves
    for i in range(2):
        def tas(u, v, i=i): a = lerp(0.45, 1.75, u) + 0.0; r = 1.1 + 0.1 * i + 0.34 * v; return (s * math.sin(a) * r * 1.08, 0.12 - math.cos(a) * r * 0.92, 2.98 - 0.42 * i - (0.62 + 0.14 * math.sin(u * math.pi)) * v)
        b.plate(tas, 14, 5, iron, {"hips": 0.45, "thigh" + n: 0.55}, 0.09, 0.06, GOLD, sides="uUV")
    def gre(u, v, s=s): a = lerp(-1.5, 1.5, u); r = lerp(0.68, 0.56, v) + 0.06 * math.sin(v * 3); return (s * (1.17 + 0.03 * v) + math.sin(a) * r, lerp(-0.12, 0.08, v) - math.cos(a) * r, lerp(1.72, 0.5, v) + 0.18 * (1 - v) * math.cos(a) - 0.1 * v * math.cos(a * 2))
    pb = "plate_d" if s > 0 else "shin" + n; b.plate(gre, 16, 10, iron, pb, 0.09, 0.06, GOLD); b.spike((s * 1.14, -0.78, 1.72), (0, -1, 0.75), 0.6, 0.17, gold, pb, 0, 7, 0.25, 0.2)
def vam(u, v): a = lerp(0, TAU * 0.86, u) + 0.4; r = lerp(0.72, 0.5, v) + 0.1 * (1 - v) ** 3; p = b.at["fore_r"].lerp(b.at["hand_r"], 0.12 + 0.76 * v); return (p.x - 0.06 + math.cos(a) * r, p.y + 0.04 + math.sin(a) * r, p.z)
b.plate(vam, 22, 8, iron, "fore_r", 0.09, 0.07, GOLD)
for i in range(3): b.spike((-3.1 + 0.06 * i, 0.15, 3.72 - 0.32 * i), (-1, 0.3, 0.5), 0.55 - 0.08 * i, 0.12, gold, "fore_r", 0, 6, 0.1, 0.2)
for i in range(4): y = -0.78 + 0.22 * i; b.ball((-2.83, y, 2.16), 0.15, iron(i * .2, .3), "hand_r", 0, 0, i, (0.8, 0.72, 1.35), 0.2)
b.kind = 0
# ---- the overgrown arm: shelves like scales, horns of bone, claws
for i, (x, y, z, w, d, t) in enumerate(((1.75, -0.1, 6.05, 2.1, 1.35, 0.1), (2.15, -0.05, 5.68, 2.0, 1.2, -0.05), (2.42, 0.0, 5.22, 1.7, 0.98, -0.2), (2.62, 0.05, 4.75, 1.35, 0.75, -0.3))): b.shelf((x - 0.12, y, z), -math.pi / 2, t, w, d, 0.24, ((0.74, 0.36, 0.17), (0.56, 0.1, 0.1))[i % 2], "arm_l", 40 + i, 0.06, 20, 0.3)
for (x, y, z), d, h, r in (((1.6, -0.15, 6.05), (0.15, -0.2, 1), 1.1, 0.2), ((2.1, 0.2, 5.98), (0.55, 0.25, 1), 1.35, 0.23), ((2.65, 0.1, 5.4), (1, 0.15, 0.75), 1.0, 0.19), ((1.75, 0.6, 5.9), (0.2, 0.7, 1), 0.9, 0.19)): b.spike((x, y, z), d, h, r, lambda i, p: mix((0.42, 0.28, 0.22), BONE, sstep(6.0, 6.7, p.z + 0.25 * p.x - 0.4)), "arm_l", 0, 8, 0.2)
for k in range(4): e = b.at["fore_l"].lerp(b.at["hand_l"], 0.08 + 0.24 * k); b.spike(e + V((0.62, 0.3, 0)), (1, 0.55, 0.45), 0.85 - 0.12 * k, 0.17, lambda i, p: mix((0.42, 0.28, 0.22), BONE, sstep(3.2, 3.8, p.x)), "fore_l", 0, 7, 0.15)
for q in range(4): y = -1.05 + 0.4 * q; b.spike((2.9, y * 1.15 - 0.08, 0.82), (-0.35, -0.15, -1), 0.55, 0.13, lambda i, p: mix(BONE, (0.3, 0.2, 0.18), sstep(0.45, 0.9, p.z)), "hand_l", 0, 8, -0.15)
b.spike((2.16, -1.14, 1.32), (0.1, -0.3, -1), 0.5, 0.13, BONE, "hand_l", 0, 8, 0.1)
for s, n in ((1, "_l"), (-1, "_r")):
    for q in range(4): a = -math.pi / 2 + (q - 1.5) * 0.62; r = 0.98 + 0.12 * (q in (1, 2)); b.spike((s * 1.18 + math.cos(a) * r, 0.12 + math.sin(a) * r, 0.17), (math.cos(a), math.sin(a), -0.2), 0.36, 0.11, BONE, "foot" + n, 0, 7)

# ---- cloth
def cw(u, v):
    x = clamp((lerp(-1.62, 1.62, u) + 1.2) / 0.6, 0, 4); i = min(int(x), 3); f = x - i; y = clamp((v - 0.05) / 0.245, 0, 3); j = min(int(y), 2); g = y - j; o = {}
    for a, wa in ((i, 1 - f), (i + 1, f)):
        for c, wc in ((j, 1 - g), (j + 1, g)): o["cloak_%s%d" % ("abcde"[a], c + 1)] = o.get("cloak_%s%d" % ("abcde"[a], c + 1), 0) + wa * wc
    return wmix(o, {"chest": 1.0}, sstep(0.16, 0.02, v))
def band(v, a, w): return sstep(w, w * 0.6, abs(v - a))
def cc_(u, v):
    c = mix((0.62, 0.05, 0.08), (0.3, 0.02, 0.06), clamp(v * 0.8 + 0.45 * n3((u * 5, v * 5, 1), 1.2, 3))); c = mix(c, (0.12, 0.03, 0.04), 0.8 * sstep(0.86, 1.0, v))
    return mix(c, (0.72, 0.46, 0.16), max(band(min(u, 1 - u), 0.03, 0.02), band(v, 0.8, 0.014) * (0.4 + 0.6 * (n3((u * 8, 1, 2), 1, 2) > -0.1))))
b.kind = 3
b.cloth(cloak, 64, 34, cc_, cw, 0.0, lambda u, v: 0.9 * sstep(0.55, 1.0, v), 0.08)
def skirt(x0, x1, ch, n, L):
    def fn(u, v): a = lerp(x0, x1, u); w = 1 + 0.22 * v; return (math.sin(a) * 1.12 * w, 0.1 - math.cos(a) * 1.02 * w - 0.08 * math.sin(a * 11) * v, 3.0 - (L - 0.35 * max(0, math.sin(a * 9 + 1)) ** 3) * v)
    def wt(u, v): y = clamp(v * n - 0.15, 0, n - 1); j = min(int(y), n - 2); g = y - j; return wmix(wmix({ch + str(j + 1): 1.0}, {ch + str(j + 2): 1.0}, g), {"hips": 1.0}, sstep(0.12, 0.0, v))
    b.cloth(fn, 14, 18, lambda u, v: mix(mix((0.66, 0.06, 0.09), (0.32, 0.02, 0.06), v), (0.72, 0.46, 0.16), max(band(min(u, 1 - u), 0.07, 0.045), band(v, 0.78, 0.03))), wt, 0.0, lambda u, v: 0.9 * sstep(0.6, 1, v), 0.07)
skirt(-0.42, 0.42, "front", 3, 2.2); skirt(0.7, 1.6, "side_l", 2, 1.6); skirt(-1.6, -0.7, "side_r", 2, 1.6)

# ---- the sword: haft forward (-Y) out of the fist, its edge down. A slab of black iron, split and burning inside
H = b.at["weapon"]; W_ = "weapon"; b.kind = 0
b.rod([H + V((0, 1.25 - i * 0.27, 0)) for i in range(9)], [0.12 + 0.02 * (i % 2) for i in range(9)], (0.2, 0.1, 0.09), W_, 0, 10, 0.8)
b.kind = 2
b.ball(H + V((0, 1.35, 0)), 0.27, gold, W_, 0, 0.05, 3, (1, 1.1, 1), 0.25, 2)
for a in range(4): g = a * math.pi / 2 + 0.78; b.spike(H + V((math.cos(g) * 0.15, 1.45, math.sin(g) * 0.15)), (math.cos(g) * 0.6, 1, math.sin(g) * 0.6), 0.35, 0.09, gold, W_, 0, 6, 0.1, 0.2)
for s in (1, -1):   # the guard: a broken crown
    b.rod([H + V((0, -0.95, 0)), H + V((0, -1.0, s * 0.45)), H + V((0, -1.2, s * 0.85)), H + V((0, -1.6, s * 1.15))], [0.24, 0.2, 0.15, 0.01], gold, W_, 0, 8, 0.2, 9)
    b.rod([H + V((s * 0.1, -0.95, 0)), H + V((s * 0.3, -1.1, 0.0)), H + V((s * 0.33, -1.5, 0))], [0.18, 0.13, 0.01], gold, W_, 0, 7, 0.2, 6)
nu, nv = 40, 10
def blade(u, v):   # u along it, v from its back to its edge
    y = lerp(-1.0, -5.15, u); w0 = 0.42 + 0.1 * math.sin(u * 5) + 0.5 * u ** 1.6; back = w0 * (1 - sstep(0.86, 1.0, u) * 1.5) - 0.16 * max(0.0, math.sin(u * 19 + 0.5)) ** 10
    e = 0.45 + 0.32 * math.sin(u * 3.0) + 0.42 * u - 0.17 * max(0.0, math.sin(u * 13 + 1.2)) ** 14 - 0.12 * max(0.0, math.sin(u * 31)) ** 12; e *= 1 - 0.25 * sstep(0.93, 1.0, u)
    th = 0.15 * (1 - abs(2 * v - 0.9) ** 3.0 * 0.95) * (1 - 0.35 * u); return y - 0.5 * sstep(0.85, 1, u) * v, lerp(back, -e, v), max(th, 0.012)
vs = []; vv = []; fs = []; a = nu + 1; k = a * (nv + 1)
for side in (1, -1):
    for j in range(nv + 1):
        for i in range(nu + 1): y, z, th = blade(i / nu, j / nv); vs.append(H + V((side * th, y, z))); vv.append((i / nu, j / nv))
for j in range(nv):
    for i in range(nu): x = j * a + i; fs.append((x, x + 1, x + a + 1, x + a)); fs.append((x + k, x + a + k, x + a + 1 + k, x + 1 + k))
for i in range(nu): fs.append((i, i + k, i + 1 + k, i + 1)); x = nv * a + i; fs.append((x, x + 1, x + 1 + k, x + k))
for j in range(nv):
    for x in (j * a, j * a + nu): fs.append((x, x + a, x + a + k, x + k))
b.kind = 1
b.add(vs, fs, lambda i, p: mix(mix((0.26, 0.23, 0.29), (0.42, 0.38, 0.45), clamp(0.5 + n3((p.y * 2, p.z, 0), 1.5, 3))), (0.95, 0.5, 0.2), sstep(0.88, 1.0, vv[i][1])), W_, lambda i, p: clamp(0.45 + 0.4 * sstep(0.3, 0.7, vv[i][1]) + 0.6 * sstep(0.86, 1.0, vv[i][1])), 0.5)
b.kind = 2
for side in (1, -1):   # gilded fuller, runes along it
    b.rod([H + V((side * (blade(i / 14, 0.32)[2] + 0.015), blade(i / 14, 0.32)[0], blade(i / 14, 0.32)[1])) for i in range(1, 12)], [0.06] * 10 + [0.01], gold, W_, 0, 6, 0.3)
b.kind = 0
b.done(0.9, 1.1)
