"""Builds models/enemies/matriarch.glb: the Spore Matriarch, queen and mother of the rot (made anew 2026-12-27). A gaunt body
that stands up out of a great glowing brood sac, on two long clawed arms and two hind legs; a pale mask of a face under a
cap in three storeys with a crown of bone, a bridal veil, a skirt of gills. Her young show through their sacs and turn in
them (shader kind 4); sacs burst and veils (kind 5) tear as she is worn down.   Run: blender -b -P tools/blender/boss_matriarch.py"""
import os
_l = os.path.join(os.path.dirname(os.path.abspath(__file__)), "boss_flesh.py"); exec(compile(open(_l, encoding="utf-8").read(), _l, "exec"))
MINT = (0.4, 1.0, 0.82); BONE = (0.93, 0.86, 0.72); VIO = (0.42, 0.14, 0.56); VIO_D = (0.17, 0.06, 0.28); PINK = (0.95, 0.45, 0.85); NIGHT = (0.12, 0.07, 0.17)
bones = [("hips", None, (0, 0.95, 1.95)), ("spine", "hips", (0, 0.6, 2.6)), ("chest", "spine", (0, 0.1, 3.5)), ("neck", "chest", (0, -0.35, 4.3)),
    ("head", "neck", (0, -0.7, 4.72)), ("jaw", "head", (0, -0.85, 4.6))]
for s, n in ((1, "_l"), (-1, "_r")):
    bones += [("arm" + n, "chest", (s * 0.98, -0.05, 3.95)), ("fore" + n, "arm" + n, (s * 2.1, 0.3, 2.62)), ("hand" + n, "fore" + n, (s * 1.8, -1.0, 0.62)),
        ("thigh" + n, "hips", (s * 0.6, 1.0, 1.75)), ("shin" + n, "thigh" + n, (s * 1.02, 0.55, 0.98)), ("foot" + n, "shin" + n, (s * 0.95, 1.05, 0.27))]
# name, bone, where, how big, which way it bulges, how worn down she is when it bursts (0.2: at two thirds, 0.66: at one third, 1: never)
SACS = [("sac_a", "chest", (0.0, 0.72, 4.0), 0.62, (0, 0.8, 0.75), 0.66), ("sac_b", "chest", (0.78, 0.5, 3.95), 0.46, (0.7, 0.5, 0.8), 0.2), ("sac_c", "chest", (-0.8, 0.5, 3.85), 0.5, (-0.7, 0.5, 0.8), 0.66),
    ("sac_d", "spine", (0.0, 0.06, 2.8), 0.47, (0.05, -1, 0.05), 0.66), ("sac_e", "spine", (0.42, 0.08, 2.5), 0.25, (0.5, -1, -0.2), 0.2), ("sac_f", "spine", (-0.4, 0.05, 3.06), 0.24, (-0.5, -1, 0.3), 0.2)]
bones += [(n, p, at) for n, p, at, r, d, t in SACS]
bones += [("tail1", "hips", (0, 1.45, 2.05)), ("tail2", "tail1", (0, 2.5, 1.9)), ("tail3", "tail2", (0, 3.35, 1.5))]
RIM = [(-0.92, "veil_a"), (0.92, "veil_b"), (-1.6, "veil_c"), (1.6, "veil_d"), (-2.3, "veil_e"), (2.3, "veil_f"), (math.pi, "veil_g")]
CR = 1.72; CX = T((0, -0.55, 5.62)) @ RX(-0.24)
def rim(a, down=0.0): return CX @ V((math.sin(a) * CR * 0.88, -math.cos(a) * CR * 0.88, 0.0)) - V((0, 0, down))
for a, n in RIM: bones += [(n + "1", "head", tuple(rim(a))), (n + "2", n + "1", tuple(rim(a, 0.55))), (n + "3", n + "2", tuple(rim(a, 1.1)))]
bones += [("front1", "hips", (0, 0.0, 2.3)), ("front2", "front1", (0, -0.12, 1.75)), ("front3", "front2", (0, -0.2, 1.2))]
for s, n in ((1, "_l"), (-1, "_r")): bones += [("side%s1" % n, "hips", (s * 0.85, 0.75, 2.2)), ("side%s2" % n, "side%s1" % n, (s * 1.15, 0.7, 1.5))]
b = Boss("matriarch", bones)

# ---- the body: gaunt, dark, one skin; light in its cracks that gapes as she is worn down
b.meat((0, 0.95, 1.95), 0.72, "hips", (1.0, 1.0, 0.9)); b.limb([(0, 1.0, 1.95), (0, 0.72, 2.45), (0, 0.42, 2.95), (0, 0.12, 3.5)], [0.7, 0.5, 0.56, 0.8], ["hips", {"hips": .4, "spine": .6}, "spine", "chest"], 16, 16)
b.meat((0, 0.1, 3.62), 0.84, "chest", (1.18, 0.86, 0.9)); b.limb([(-0.95, 0.0, 4.02), (0, 0.15, 4.12), (0.95, 0.0, 4.02)], [0.42, 0.5, 0.42], ["chest"] * 3, 12, 12)
b.limb([(0, 0.0, 3.95), (0, -0.4, 4.4), (0, -0.62, 4.85)], [0.52, 0.36, 0.42], ["chest", "neck", "head"], 12, 14)
for s, n in ((1, "_l"), (-1, "_r")):
    F = b.at["fore" + n]; H = b.at["hand" + n]
    b.meat((s * 1.02, -0.05, 3.95), 0.5, {"arm" + n: 0.7, "chest": 0.3})
    b.limb([(s * 0.9, -0.05, 3.98), (s * 1.42, 0.05, 3.5), tuple(F)], [0.42, 0.37, 0.25], [{"arm" + n: .7, "chest": .3}, "arm" + n, {"arm" + n: .5, "fore" + n: .5}])
    b.limb([tuple(F), (s * 2.12, -0.06, 2.05), (s * 1.98, -0.55, 1.3), tuple(H)], [0.26, 0.38, 0.33, 0.2], [{"arm" + n: .5, "fore" + n: .5}, "fore" + n, "fore" + n, {"fore" + n: .5, "hand" + n: .5}], 16)
    b.meat(H + V((0, -0.12, -0.03)), 0.27, "hand" + n, (1.15, 1.1, 0.8))
    for k in range(4):   # long fingers, spread like a spider's legs
        a = (k - 1.5) * 0.36 * 1.0; dx, dy = math.sin(a) * s, -math.cos(a); L = 1.0 if k in (1, 2) else 0.86
        b.limb([tuple(H + V((dx * 0.15, dy * 0.15, 0.02))), tuple(H + V((dx * 0.48 * L, dy * 0.48 * L, 0.12))), tuple(H + V((dx * 0.85 * L, dy * 0.85 * L, -0.14))), tuple(H + V((dx * 0.98 * L, dy * 0.98 * L, -0.38)))], [0.13, 0.135, 0.11, 0.085], ["hand" + n] * 4, 9, 10)
    b.limb([tuple(H + V((-s * 0.12, -0.02, 0))), tuple(H + V((-s * 0.42, -0.2, 0.02))), tuple(H + V((-s * 0.5, -0.42, -0.36)))], [0.13, 0.13, 0.08], ["hand" + n] * 3, 8, 10)
    b.limb([(s * 0.45, 1.0, 1.85), (s * 0.78, 0.85, 1.5), (s * 1.02, 0.55, 0.98)], [0.5, 0.46, 0.3], [{"hips": .6, "thigh" + n: .4}, "thigh" + n, {"thigh" + n: .5, "shin" + n: .5}])
    b.limb([(s * 1.02, 0.55, 0.98), (s * 1.02, 0.85, 0.65), (s * 0.95, 1.05, 0.27)], [0.3, 0.3, 0.2], [{"thigh" + n: .5, "shin" + n: .5}, "shin" + n, {"shin" + n: .5, "foot" + n: .5}])
    b.limb([(s * 0.95, 1.1, 0.22), (s * 0.97, 0.8, 0.2), (s * 1.0, 0.5, 0.14)], [0.22, 0.25, 0.15], ["foot" + n] * 3, 8, 12)
    for k in range(3): b.limb([(s * (0.97 + 0.17 * (k - 1)), 0.62, 0.2), (s * (1.0 + 0.24 * (k - 1)), 0.38, 0.17), (s * (1.02 + 0.28 * (k - 1)), 0.22, 0.1)], [0.13, 0.12, 0.09], ["foot" + n] * 3, 6, 10)
b.limb([(0, 1.1, 2.0), (0, 1.5, 2.1), (0, 1.75, 2.1)], [0.62, 0.5, 0.62], ["hips", "tail1", "tail1"], 10, 16)
b.limb([(0, 3.2, 1.72), (0, 3.55, 1.45), (0, 3.95, 1.32), (0, 4.3, 1.5)], [0.42, 0.3, 0.17, 0.05], ["tail2", "tail3", "tail3", "tail3"], 12, 12)
def push(p, n):
    q = (p.x, p.y, p.z * 0.4); rib = 0.05 * math.sin(p.z * 15 - abs(p.x) * 5) * sstep(-0.1, -0.35, p.y) * sstep(3.2, 3.4, p.z) * sstep(4.0, 3.85, p.z) * sstep(1.0, 0.8, abs(p.x))
    return 0.06 * max(0.0, ridge(q, 1.9, 2)) ** 1.6 - 0.025 + 0.018 * n3(p, 5, 5) + rib
def mask(p, n):
    p = V(p); a = 0.55 * sstep(1.3, 0.3, (p - V((0, -0.4, 3.3))).length); f = 0.5 * sstep(1.9, 2.3, abs(p.x)) + 0.42 * sstep(0.9, 1.4, abs(p.x)) * sstep(3.3, 3.8, p.z)
    return clamp(max(0.26, a, f, 0.5 * sstep(1.3, 1.6, p.y)), 0, 0.8)
def skin(p, n):
    k = clamp(0.35 + 0.45 * n3((p.x, p.y, p.z * 0.45), 1.5, 3) + 0.45 * max(0.0, ridge((p.x, p.y, p.z * 0.4), 1.9, 2)))
    c = mix((0.2, 0.12, 0.28), (0.47, 0.32, 0.52), k)
    c = mix(c, (0.8, 0.66, 0.74), 0.6 * sstep(-0.2, -0.7, n.y) * sstep(1.0, 0.5, abs(p.x)) * sstep(2.4, 3.0, p.z))      # a paler breast
    c = mix(c, (0.13, 0.08, 0.18), 0.75 * sstep(1.5, 0.45, p.z) * sstep(1.9, 1.2, p.y))                                    # hands and feet dipped in black
    return mix(c, (0.3, 0.5, 0.42), 0.4 * sstep(0.55, 0.95, n.z) * sstep(0.0, 0.3, n3(p, 1.7, 9)))
b.kind = 1; b.melt(0.06, skin, mask, 0.95, 2, push); b.kind = 0

# ---- the face: a mask of bone, long and hollow
HD = V((0, -0.98, 4.93)); K = 1.22
def h(x, y, z): return HD + V((x, y, z)) * K
def hl(pts, r, n=9, seg=10): b.limb([tuple(h(*p)) for p in pts], [x * K for x in r], ["head"] * len(pts), n, seg)
b.meat(h(0, 0.12, 0.12), 0.46 * K, "head", (0.95, 0.95, 1.0))
hl([(0, -0.3, 0.3), (0, -0.44, 0.08), (0, -0.52, -0.1), (0, -0.46, -0.24)], [0.13, 0.085, 0.09, 0.13])
for s in (1, -1):
    hl([(s * 0.05, -0.43, 0.13), (s * 0.24, -0.43, 0.25), (s * 0.44, -0.26, 0.38), (s * 0.6, -0.02, 0.56)], [0.085, 0.105, 0.09, 0.03])     # brows that run out into horns
    hl([(s * 0.46, 0.0, 0.05), (s * 0.4, -0.3, -0.08), (s * 0.2, -0.43, -0.2)], [0.12, 0.125, 0.11])                                  # cheekbones
    hl([(s * 0.4, -0.28, -0.1), (s * 0.42, -0.2, -0.3), (s * 0.36, -0.12, -0.42)], [0.1, 0.07, 0.03])
def face(p, n):
    q = (p - HD) / K; c = mix((0.8, 0.68, 0.68), (1.0, 0.97, 0.9), clamp(0.6 + 0.6 * n3(p, 4, 2) - 0.5 * n.z * 0.3)); ax = abs(q.x)
    c = mix(c, (0.3, 0.1, 0.36), 0.9 * sstep(0.17, 0.08, math.hypot((ax - 0.22) * 0.8, (q.z - 0.09 - (ax - 0.22) * 0.4) * 1.3)))       # hollows round the eyes
    c = mix(c, (0.45, 0.16, 0.5), 0.8 * sstep(0.03, 0.012, abs(ax - 0.24 - 0.02 * math.sin(q.z * 20))) * sstep(0.02, -0.08, q.z) * sstep(-0.36, -0.2, q.z))   # tears of ink
    c = mix(c, (0.45, 0.16, 0.5), 0.75 * sstep(0.035, 0.015, ax) * sstep(0.12, 0.2, q.z))
    return mix(c, NIGHT, sstep(0.05, 0.4, q.y) * 0.8)
b.melt(0.034, face, lambda p, n: 0.24 * sstep(0.25, -0.1, (p.y - HD.y) / K) * (1 - 0.8 * sstep(0.17, 0.08, math.hypot((abs(p.x / K) - 0.22) * 0.8, ((p.z - HD.z) / K - 0.09) * 1.3))), lambda p, n: 0.46, 3, lambda p, n: 0.014 * n3(p, 7, 4) - 0.02 * sstep(0.9, 1.0, ridge(p, 2.6, 8)))   # (hairline cracks)
b.ball(h(0, -0.16, -0.22), 0.3 * K, (0.2, 0.05, 0.2), "head", 0.0, 0, 0, (1.05, 0.9, 0.5), 0.0)
for s in (1, -1):
    for x, y, z, r, t in ((0.215, -0.37, 0.095, 0.115, 0.42), (0.4, -0.27, 0.13, 0.05, 0.55), (0.3, -0.36, 0.34, 0.036, 0.4)):
        q = RY(-s * t); b.ball(h(s * x, y + 0.035, z), r * 1.35 * K, (0.05, 0.02, 0.08), "head", 0, 0, 0, (1.2, 0.6, 0.75), 0.1, 2, q); b.ball(h(s * x, y - r * 0.35, z), r * K, (0.55, 1.0, 0.85), "head", 1.0, 0, 0, (1.2, 0.55, 0.5), 0.0, 2, q)
        if r > 0.1: b.ball(h(s * x, y - r * 0.87, z), r * 0.32 * K, (0.03, 0.12, 0.12), "head", 0, 0, 0, (0.5, 0.45, 1.3), 0, 1, q)
jw = lambda i, p: mix((0.5, 0.34, 0.45), (0.95, 0.88, 0.78), sstep(-0.1, -0.5, (p.y - HD.y) / K))
b.rod([h(*p) for p in ((-0.42, 0.02, -0.2), (-0.34, -0.26, -0.42), (0, -0.46, -0.56), (0.34, -0.26, -0.42), (0.42, 0.02, -0.2))], [0.1 * K, 0.095 * K, 0.115 * K, 0.095 * K, 0.1 * K], jw, "jaw", 0, 12, 0.35, 18)
b.spike(h(0, -0.46, -0.6), (0, -0.35, -1), 0.3 * K, 0.085 * K, BONE, "jaw", 0, 8, 0.15)
b.ball(h(0, -0.18, -0.4), 0.25 * K, (0.6, 0.2, 0.75), "jaw", 0.55, 0.08, 4, (0.95, 1.15, 0.36), 0.05)       # her tongue, lit from inside
for i in range(9):
    a = lerp(-1.15, 1.15, i / 8); x, y = math.sin(a) * 0.32, -0.08 - math.cos(a) * 0.36; big = 1.9 if i in (3, 5) else 1.0
    b.spike(h(x, y, -0.25), (x * 0.2, -0.12, -1), 0.15 * big * K, 0.038 * K, BONE, "head", 0.0)
    if i % 2 == 1 or i in (0, 8): b.spike(h(x * 1.02, y + 0.02, -0.42), (x * 0.3, -0.2, 1), 0.17 * K, 0.04 * K, BONE, "jaw", 0.0, bend=0.1)
for s in (1, -1):   # mandibles, folded before her mouth
    b.rod([h(s * 0.42, -0.08, -0.22), h(s * 0.6, -0.36, -0.34), h(s * 0.52, -0.66, -0.54), h(s * 0.2, -0.78, -0.72)], [0.1 * K, 0.095 * K, 0.065 * K, 0.006], lambda i, p: mix(BONE, (0.4, 0.12, 0.46), sstep(-0.62, -0.25, (p.y - HD.y) / K) * 0.85), "jaw", 0, 10, 0.2, 12)

# ---- the cap: three storeys, each with lit gills under it
SP = []
def tier(cr, cz, dome, seg, sd, brim=0.1, gg=1.0):
    X = CX @ T((0, 0, cz)); vs, fs, cc, gl, rl = [], [], [], [], []
    def rr(a): return cr * (1 + 0.035 * math.sin(a * 3 + 1.4 + sd) + 0.022 * math.sin(a * 8 + 0.5 + sd)) * (1 - 0.13 * max(0, math.sin(a * 2.5 + 2.2 + sd)) ** 14)
    def cz_(t, a): return dome * max(0.0, 1 - t ** 1.7) ** 0.8 + (0.05 * math.sin(a * 3 + 1 + sd) + 0.03 * math.sin(a * 8 + sd)) * t * t - brim * t ** 4 + 0.028 * cr * max(0, ridge((math.sin(a) * 2, math.cos(a) * 2, t * 0.4), 2.1, sd)) * sstep(0.15, 0.6, t)
    prof = [(0.03, 1), (0.18, 1), (0.34, 1), (0.48, 1), (0.6, 1), (0.71, 1), (0.81, 1), (0.89, 1), (0.955, 1), (1.0, 1), (0.985, 0), (0.9, 2), (0.72, 2), (0.5, 2), (0.3, 2)]
    for t, side in prof:
        for k in range(seg):
            a = TAU * k / seg; r = t * rr(a); x, y = math.sin(a) * r, -math.cos(a) * r; p = (x, y, sd)
            if side == 1:
                z = cz_(min(t, 0.985), a); st = max(0.0, ridge((math.sin(a), math.cos(a), t * 0.35 + sd), 3.4, 1)) ** 2
                c = mix(VIO, (0.78, 0.24, 0.72), 0.55 * clamp(n3(p, 1.6, 2) + 0.35)); c = mix(c, VIO_D, clamp(0.75 * st * sstep(0.15, 0.6, t) + 0.55 * sstep(0.5, 0.85, t)))
                c = mix(c, (0.98, 0.78, 0.86), sstep(0.93, 1.0, t) * 0.95); g = 0.35 * sstep(0.96, 1.0, t); q = 0.5
            elif side == 0: z = cz_(0.985, a) - 0.075; c = (1.0, 0.7, 0.88); g = 0.45; q = 0.2
            else: up = k % 2; f = 1 - t; z = cz_(0.985, a) - 0.08 + 0.3 * cr / 1.7 * sstep(0, 0.5, f) - (0.16 * cr / 1.7 * sstep(0.02, 0.2, f) if up else 0); c = mix((0.36, 0.95, 0.82), (0.75, 0.5, 1.0), sstep(0.35, 0.0, f)) if up else (0.06, 0.03, 0.16); g = (0.72 if up else 0.05) * gg; q = 0.0
            vs.append((x, y, z)); cc.append(c); gl.append(g); rl.append(q)
    for j in range(len(prof) - 1):
        for k in range(seg): k1 = (k + 1) % seg; fs.append((j * seg + k, j * seg + k1, (j + 1) * seg + k1, (j + 1) * seg + k))
    fs.append(tuple(range(seg))); fs.append(tuple((len(prof) - 1) * seg + k for k in range(seg))[::-1])
    b.add(vs, fs, lambda i, p: cc[i], "head", lambda i, p: gl[i], lambda i, p: rl[i], X)
    def on(t, a, up=0.0): r = t * rr(a); return X @ V((math.sin(a) * r, -math.cos(a) * r, cz_(t, a) + up)), (X.to_3x3() @ V((math.sin(a) * t * 0.9, -math.cos(a) * t * 0.9, 1.0))).normalized()
    return on
def stalk(z0, z1, r): b.rod([CX @ V((0, 0, z0)), CX @ V((0, 0, (z0 + z1) / 2)), CX @ V((0, 0, z1))], [r * 1.15, r, r * 1.2], lambda i, p: mix((0.55, 0.4, 0.55), BONE, 0.4 + 0.5 * (i % 2)), "head", 0, 20, 0.6, 6)
on1 = tier(CR, 0.0, 0.62, 112, 0.0, 0.16); stalk(-0.5, 0.5, 0.5); stalk(0.4, 0.95, 0.42); on2 = tier(1.12, 0.66, 0.48, 80, 2.0, 0.12); stalk(1.0, 1.4, 0.26); on3 = tier(0.66, 1.2, 0.5, 56, 4.0, 0.08)
rr_ = random.Random(12)
for on, n_, t0, big in ((on1, 44, 0.66, 0.1), (on2, 24, 0.62, 0.075), (on3, 14, 0.25, 0.06)):   # scales of old veil, and spots that glow
    for i in range(n_):
        a = i * 2.39996 + rr_.uniform(-.2, .2); t = lerp(t0, 0.93, ((i * 7 % n_) / n_)); p, n = on(t, a); r = big * rr_.uniform(0.6, 1.25) * (1.2 - 0.4 * t); lit = i % 3 == 0
        b.add(*blob(1 if r < 0.07 else 2, (r, r, r * 0.4), 0.25, 2.5, i), PINK if lit else (0.94, 0.84, 0.8), "head", 0.75 if lit else 0.0, 0.0 if lit else 0.5, al(p, n))
for i in range(11):   # the crown: antlers of bone out of the lowest storey, the highest behind, light on their tips
    a = math.pi + (i - 5) * 0.47; k = abs(i - 5); H_ = (1.75, 1.15, 1.5, 0.95, 1.2, 0.7)[k]; o, n = on1(0.74, a, -0.08); d = V((math.sin(a), -math.cos(a), 0)); d = CX.to_3x3() @ d; up = V((0, 0, 1))
    pts = [o, o + up * H_ * 0.35 + d * 0.22, o + up * H_ * 0.72 + d * 0.3, o + up * H_ + d * 0.14]; col = lambda i, p, z=o.z, H=H_: mix((0.42, 0.22, 0.46), BONE, sstep(0.05, 0.45, (p.z - z) / H))
    b.rod(pts, [0.12, 0.1, 0.07, 0.02], col, "head", 0, 8, 0.35, 10); tips = [pts[3]]
    if H_ > 1.0:
        t = d.cross(up).normalized()
        for s in (1, -1): q = o + up * H_ * 0.5 + d * 0.27; e = q + up * H_ * 0.3 + t * s * 0.26 + d * 0.05; b.rod([q, q + up * H_ * 0.1 + t * s * 0.17, e], [0.065, 0.055, 0.015], col, "head", 0, 7, 0.35, 6); tips.append(e)
    for j, e in enumerate(tips): b.ball(e, 0.085 if j == 0 else 0.055, MINT, "head", 1.0, 0.05, i, (1, 1, 1.35), 0.0, 1)

# ---- veil and skirts: thin gills, lit along the hem, that tear
b.kind = 5
ANG = sorted([(a % TAU, n) for a, n in RIM])
def vlen(a): return 1.0 + 1.0 * sstep(1.0, 2.6, min(a, TAU - a)) - 0.34 * max(0.0, math.sin(a * 6.0 + 1)) ** 3 - 0.22 * max(0.0, math.sin(a * 13.0)) ** 4
def va(u): return lerp(1.02, TAU - 1.02, u)
def veil(u, v): a = va(u); p = rim(a); fo = (0.1 * math.sin(a * 9 + 0.6) + 0.07 * math.sin(a * 17)) * v; o = V((math.sin(a), -math.cos(a), 0)); return p + o * (0.1 * v + fo) - V((0, 0, vlen(a) * v - 0.12))
def vw(u, v):
    a = va(u); i = max([j for j in range(len(ANG)) if ANG[j][0] <= a] or [0]); j = min(i + 1, len(ANG) - 1); f = clamp((a - ANG[i][0]) / max(ANG[j][0] - ANG[i][0], 1e-6)); z = clamp(vlen(a) * v / 0.55 - 0.3, 0, 2); k = min(int(z), 1); g = z - k; o = {}
    for m, x in ((i, 1 - f), (j, f)):
        for q, y in ((k, 1 - g), (k + 1, g)): o[ANG[m][1] + str(q + 1)] = o.get(ANG[m][1] + str(q + 1), 0) + x * y
    return wmix(o, {"head": 1.0}, sstep(0.14, 0.0, v))
def gill(nu, dark=(0.3, 0.12, 0.46), pale=(0.86, 0.66, 0.95), k=0.8): return lambda u, v: mix(mix(dark, pale, k if int(round(u * nu)) % 2 else 0.1), MINT, 0.85 * sstep(0.62, 1.0, v))
def lit(nu): return lambda u, v: (0.55 if int(round(u * nu)) % 2 else 0.2) * sstep(0.5, 1.0, v) + (0.06 if int(round(u * nu)) % 2 else 0.0)
torn = lambda u, v: 0.25 + 0.6 * sstep(0.45, 1.0, v)
b.cloth(veil, 104, 16, gill(104, (0.6, 0.36, 0.76), (1.0, 0.84, 0.97), 0.85), vw, lit(104), torn, 0.035)
def skirt(x0, x1, ch, nb, L, nu, thigh=None, z0=2.38):
    def fn(u, v): a = lerp(x0, x1, u); w = 1 + 0.42 * v; return (math.sin(a) * 0.76 * w, 0.72 - math.cos(a) * 0.74 * w, z0 - 0.22 * abs(math.sin(a)) - (L - 0.35 * max(0, math.sin(a * 7 + 1)) ** 3) * v + 0.0)
    def wt(u, v): y = clamp(v * nb - 0.15, 0, nb - 1); j = min(int(y), nb - 2); g = y - j; o = wmix(wmix({ch + str(j + 1): 1.0}, {ch + str(j + 2): 1.0}, g), {"hips": 1.0}, sstep(0.12, 0.0, v)); return wmix(o, {thigh: 1.0}, 0.45 * v) if thigh else o
    def fold(u, v): p = V(fn(u, v)); a = lerp(x0, x1, u); q = 0.06 * math.sin(a * 21) * (0.3 + v); return (p.x + math.sin(a) * q, p.y - math.cos(a) * q, p.z)
    b.cloth(fold, nu, 12, gill(nu), wt, lit(nu), torn, 0.04)
skirt(-0.8, 0.8, "front", 3, 1.75, 34); skirt(0.72, 2.15, "side_l", 2, 1.45, 30, "thigh_l"); skirt(-2.15, -0.72, "side_r", 2, 1.45, 30, "thigh_r")
skirt(-1.5, 1.5, "front", 3, 0.75, 52, None, 2.5)
b.kind = 0
b.rod([(math.sin(TAU * i / 28) * 0.72, 0.74 - math.cos(TAU * i / 28) * 0.7, 2.5 - 0.22 * abs(math.sin(TAU * i / 28))) for i in range(29)], 0.085, (0.5, 0.3, 0.55), "hips", 0, 8, 0.6)
for i in range(15): a = (i - 7) * 0.27; b.ball((math.sin(a) * 0.8, 0.74 - math.cos(a) * 0.78, 2.5 - 0.22 * abs(math.sin(a))), 0.085 if i % 2 else 0.055, BONE, "hips", 0, 0.1, i, (0.85, 0.8, 1.5 if i % 2 else 1.1), 0.3)   # a girdle of bones

# ---- her young
def sac(c, r, d, w, t0, sq=(1, 1, 1), sd=0, sub=3, xf=None, edge=0.32, tear=None):
    c = V(c); d = V(d).normalized(); vs, fs = blob(sub, (r * sq[0], r * sq[1], r * sq[2]), 0.05, 3, sd); q = lambda p: (V(p) - c).dot(d) / r
    def rel(i, p):
        if t0 >= 1: return 1.0
        if tear: return tear(p)
        x = q(p); return 1.0 if x < -0.12 else t0 + edge * (1 - clamp((x + 0.12) / 1.1))
    b.kind = 4; b.add([c + v for v in vs], fs, lambda i, p: mix((0.42, 0.16, 0.6), (0.36, 0.95, 0.8), clamp(0.55 + q(p) * 0.5)), w, lambda i, p: 0.45 + 0.4 * clamp(q(p) * 0.6 + 0.4), rel); b.kind = 0
for i, (n, par, at, r, d, t) in enumerate(SACS):
    d = V(d).normalized(); c = V(at) + d * r * 0.35; sac(c, r, d, n, t, (1, 1, 1.12), i); b.ball(c - d * r * 0.25, r * 0.62, lambda i, p: mix((0.1, 0.75, 0.6), (0.75, 1.0, 0.9), clamp(0.5 + n3(p, 7, 2))), n, 0.8, 0.22, i + 3, (1, 1, 1), 0.0, 2)   # (and what is left when it bursts: a pit of light)
    for k in range(5):   # the skin that holds it
        g = TAU * k / 5 + i; u = d.orthogonal().normalized(); q = Quaternion(d, g) @ u
        b.rod([c + (q * 0.95 - d * 0.55) * r, c + q * r * 1.07, c + (q * 0.8 + d * 0.66) * r], [0.085, 0.055, 0.008], (0.36, 0.22, 0.44), n, 0, 7, 0.7, 7)
for s in (1, -1):   # ribs of bone that close over the one in her lap
    for i in range(4): z = 3.22 - 0.27 * i; g = 0.05 * i; b.rod([(s * 0.62, 0.35, z + 0.16), (s * 0.68, -0.12, z + 0.05), (s * 0.5, -0.5, z - 0.03), (s * (0.17 + g), -0.62, z - 0.1)], [0.1, 0.1, 0.075, 0.012], lambda i, p: mix((0.42, 0.26, 0.46), BONE, sstep(0.1, -0.4, p.y)), "spine", 0, 8, 0.3, 9)
b.ball((0, 2.42, 1.95), 0.98, lambda i, p: mix((0.12, 0.6, 0.6), (0.6, 1.0, 0.85), clamp(0.5 + n3(p, 4, 2))), "tail1", 0.6, 0.12, 5, (1, 1.1, 0.95), 0.0, 3)
def gash(p):   # the great one splits along its flanks and top
    x = min(abs(p.x - 0.55 * sstep(1.4, 2.4, p.y) - 0.1 * math.sin(p.y * 6)), abs(p.x + 0.7 + 0.12 * math.sin(p.y * 5))); return 1.0 if p.z < 2.0 else 0.55 + 0.45 * clamp(x / 0.3 + 0.5 * sstep(2.5, 3.1, p.y) + 0.4 * sstep(1.9, 1.6, p.y))
belly = lambda i, p: {"tail1": 1 - sstep(1.9, 3.0, p.y), "tail2": sstep(1.9, 3.0, p.y) + 1e-6}
sac((0, 2.42, 1.95), 1.2, (0, 0.25, 0.6), belly, 0.7, (1.0, 1.12, 0.94), 3, 4, None, 0.3, gash)
for i in range(5):   # hoops of dark hide round it, thorns along the top
    y = 1.62 + 0.42 * i; r = 1.2 * math.sqrt(max(0.05, 1 - ((y - 2.42) / 1.4) ** 2)) + 0.02; w = belly(0, V((0, y, 0)))
    b.rod([(math.sin(a) * r, y + 0.1 * math.cos(a * 2), 1.95 - math.cos(a) * r * 0.95) for a in [TAU * j / 30 for j in range(31)]], [0.07 + 0.035 * math.cos(TAU * j / 30) ** 2 for j in range(31)], (0.3, 0.17, 0.38), w, 0, 7, 0.85)
    b.spike((0, y, 1.95 + r * 0.95), (0, 0.55, 1), 0.5 - 0.05 * abs(i - 1), 0.11, lambda i, p: mix((0.36, 0.2, 0.42), BONE, sstep(3.05, 3.4, p.z + 0.35 * abs(p.y - 2.2))), w, 0, 7, -0.2)
for i in range(9): a = i * 0.7; b.ball((math.sin(a) * 0.5 * (1 - i * 0.03), 3.3 + 0.05 * i, 1.6 + math.cos(a) * 0.4), 0.13, MINT, "tail2" if i < 5 else "tail3", 0.7, 0, i, (1, 1, 1.2), 0)     # eggs about to drop

# ---- shoulders, elbows, claws
for s, n in ((1, "_l"), (-1, "_r")):
    for i, (x, y, z, w, d, t) in enumerate(((1.05, -0.05, 4.3, 1.35, 0.85, 0.12), (1.3, -0.02, 3.98, 1.15, 0.72, -0.08), (1.5, 0.03, 3.62, 0.9, 0.52, -0.22))): b.shelf((s * (x - 0.12), y, z), -s * math.pi / 2, t, w, d, 0.15, ((0.62, 0.2, 0.66), (0.36, 0.12, 0.5))[i % 2], "arm" + n, 40 + i, 0.4, 20, 0.45)
    F = b.at["fore" + n]; H = b.at["hand" + n]; thorn = lambda i, p, s=s: mix((0.26, 0.14, 0.32), BONE, sstep(2.2, 2.75, abs(p.x) + 0.3 * p.y))
    b.spike(F + V((s * 0.02, 0.1, 0.1)), (s * 0.5, 0.7, 0.9), 0.95, 0.17, thorn, "fore" + n, 0, 8, 0.2, 0.3)
    for k in range(4): e = F.lerp(H, 0.16 + 0.15 * k); b.spike(e + V((s * 0.26, 0.12, 0)), (s * 0.9, 0.7, 0.55), 0.62 - 0.09 * k, 0.11, thorn, "fore" + n, 0, 7, 0.2, 0.3)
    claw = lambda i, p: mix(BONE, (0.36, 0.16, 0.42), sstep(0.12, 0.36, p.z))
    for k in range(4): a = (k - 1.5) * 0.36; dx, dy = math.sin(a) * s, -math.cos(a); L = 1.0 if k in (1, 2) else 0.86; b.spike(H + V((dx * 0.97 * L, dy * 0.97 * L, -0.32)), (dx * 0.75, dy * 0.75, -0.5), 0.52, 0.095, claw, "hand" + n, 0, 8, -0.3)
    b.spike(H + V((-s * 0.5, -0.4, -0.3)), (-s * 0.3, -0.6, -0.6), 0.36, 0.08, claw, "hand" + n, 0, 8, -0.2)
    for k in range(3): b.spike((s * (1.02 + 0.28 * (k - 1)), 0.2, 0.14), (0.1 * (k - 1) * s, -1, -0.2), 0.3, 0.075, claw, "foot" + n, 0, 8, -0.2)
b.done(0.8, 0.8)
