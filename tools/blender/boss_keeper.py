"""The Lantern Keeper (2026-12-26): a gaunt ferryman of the dead under a sagging mushroom cap with candles melted on
its brim. A crook taller than he is with his lantern swinging from it, and a yoke of old wood on his back where three
more souls hang. He never touches the floor; the robe is eight strips of bones and swings by itself.
Run:  blender -b -P tools/blender/boss_keeper.py -- [size=1024] [bake=0] [pics=<folder>]
Writes models/enemies/lantern_keeper.glb and textures/bosses/lantern_keeper_*.png (then to_webp.gd DIR=bosses)."""
import os, sys
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "boss_carve.py"), encoding="utf-8").read(), "boss_carve.py", "exec"))
B_ = {"root": (None, (0, 0, 0)), "hips": ("root", (0, .08, 2.2)), "spine": ("hips", (0, .14, 2.7)), "chest": ("spine", (0, .16, 3.2)), "neck": ("chest", (0, .02, 3.92)),
    "head": ("neck", (0, -.32, 4.18)), "jaw": ("head", (0, -.36, 4.10)), "hat": ("head", (0, -.30, 4.68)), "tip_a": ("hat", (0, -.16, 5.24)), "tip_b": ("tip_a", (.10, .16, 5.64))}
for s, n in ((1, "_l"), (-1, "_r")):
    B_.update({"clav" + n: ("chest", (s * .22, .14, 3.78)), "arm" + n: ("clav" + n, (s * .60, .12, 3.76)), "fore" + n: ("arm" + n, (s * .96, .10, 2.95)), "slv" + n: ("fore" + n, (s * 1.04, .06, 2.55)),
        "hand" + n: ("fore" + n, (s * 1.12, -.06, 2.10)), "fing" + n: ("hand" + n, (s * 1.14, -.10, 1.84)), "claw" + n: ("fing" + n, (s * 1.12, -.13, 1.56)), "thumb" + n: ("hand" + n, (s * 1.02, -.16, 1.98))})
STX, STY = -1.17, -.20
B_.update({"staff": ("hand_r", (STX, STY, 1.94)), "chain_m": ("staff", (STX, STY - .92, 4.78)), "lamp_m": ("chain_m", (STX, STY - .92, 4.42)), "soul_m": ("lamp_m", (STX, STY - .92, 3.86))})
HANG = {"a": (1.42, .52, 4.42), "b": (.80, .78, 4.30), "c": (-1.22, .62, 4.40)}
for k, p in HANG.items(): B_["chain_" + k] = ("chest", p); B_["lamp_" + k] = ("chain_" + k, (p[0], p[1], p[2] - .30)); B_["soul_" + k] = ("lamp_" + k, (p[0], p[1], p[2] - .66))
STRIPS = 8; LV = (2.08, 1.50, .95); RAD = (.40, .60, .80)
def ang(i): return -math.pi / 2 + TAU * i / STRIPS
for i in range(STRIPS):
    for j in range(3): B_["robe_%d_%d" % (i, j)] = ("hips" if j == 0 else "robe_%d_%d" % (i, j - 1), (math.cos(ang(i)) * RAD[j] * 1.08, .08 + math.sin(ang(i)) * RAD[j] * .92, LV[j]))
b = Boss("lantern_keeper", B_); rr = random.Random(9)

# ---- the robe ----
def robe_w(p):
    a = (math.atan2(p.y - .08, p.x) + math.pi / 2) % TAU / TAU * STRIPS; i = int(a) % STRIPS; f = sstep(0, 1, a - int(a)); w = {}
    z = p.z; lv = [("hips", sstep(1.95, 2.2, z))]
    k0 = sstep(2.2, 1.95, z) * sstep(1.32, 1.58, z); k1 = sstep(1.58, 1.32, z) * sstep(.80, 1.04, z); k2 = sstep(1.04, .80, z)
    if lv[0][1] > 0: w["hips"] = lv[0][1]
    for j, k in enumerate((k0, k1, k2)):
        for q, g in ((i, 1 - f), ((i + 1) % STRIPS, f)):
            if k * g > .02: w["robe_%d_%d" % (q, j)] = k * g
    return w or {"hips": 1.0}
prof = [(.34, 3.0), (.35, 2.75), (.345, 2.45), (.36, 2.2), (.42, 1.95), (.52, 1.65), (.64, 1.35), (.76, 1.05), (.86, .78), (.93, .56)]
NU = 66; rag = [.10 + .34 * rr.random() ** 2 + (.22 if k % 9 in (0, 1) else 0) for k in range(NU)]
rag = [(rag[k - 1] + rag[k] * 2 + rag[(k + 1) % NU]) / 4 for k in range(NU)]
def robe(u, v):
    x = v * (len(prof) - 1); i = min(int(x), len(prof) - 2); f = x - i; r = lerp(prof[i][0], prof[i + 1][0], f); z = lerp(prof[i][1], prof[i + 1][1], f); a = TAU * u
    k = int(round(u * NU)) % NU; d = sstep(.25, 1.0, v) + .16; fold = 1 + d * (.10 * math.sin(a * 8 + 1.2 * math.sin(a * 2 + 1) + v) + .05 * math.sin(a * 17 + 2 + 2 * v)); z -= rag[k] * sstep(.80, 1.0, v) - .05
    return (math.cos(a) * r * fold * 1.08, .08 + math.sin(a) * r * fold * .92 + .30 * v ** 3, z)
def hem(i, p): return .95 * sstep(1.05, .30, p.z)
def upper(p):
    if p.z > 2.95: return {"chest": 1.0}
    if p.z > 2.2: k = sstep(2.55, 2.95, p.z); h = sstep(2.55, 2.2, p.z); return {"chest": k, "hips": h, "spine": max(0.0, 1 - k - h) + .01}
    return robe_w(p)
b.add(cloth(robe, NU, 21, .035, True), "cloth", upper, hem)
def under(u, v):   # a second, paler layer inside, shorter: no looking into an empty bell
    a = TAU * u; r = lerp(.33, .70, v); return (math.cos(a) * r * (1 + .06 * v * math.sin(a * 9)) * 1.05, .08 + math.sin(a) * r * (1 + .06 * v * math.sin(a * 9)) * .9, lerp(2.2, .62 + .10 * math.sin(a * 13), v))
b.add(cloth(under, 30, 8, .02, True), "cloth", robe_w, lambda i, p: .75 * sstep(1.1, .55, p.z), (.6, .8, .85))
# a sash of rope with keys and a small skull at the hip
b.add(rod([(math.cos(TAU * i / 26) * .455, .08 + math.sin(TAU * i / 26) * .425, 2.24 + .03 * math.sin(TAU * i / 13)) for i in range(27)], .042, 7, lambda k, i: 1 + .22 * ((k + i) % 2)), "wood", "hips", 0, (2.0, 1.7, 1.3))
for o, l in ((.0, .44), (.07, .32)): b.add(rod([(.20 + o, -.37, 2.22), (.22 + o, -.45, 2.22 - l * .5), (.21 + o, -.50, 2.22 - l)], [.035, .03, .036], 6), "wood", lambda p: {"hips": .4, "robe_0_0": .6}, 0, (2.0, 1.7, 1.3))
for k, (x, w, l, sd) in enumerate(((-.17, .11, 1.05, 1), (.02, .13, 1.45, 2), (.20, .10, .85, 3))):
    q = random.Random(sd); cr = [q.random() * .16 for _ in range(6)]
    def strip(u, v, x=x, w=w, l=l, cr=cr):
        z = 2.36 - (l + .10) * v; r = (.355 if z > 2.2 else .355 + (2.2 - z) * .36); a = (x + (u - .5) * 2 * w * (1 - .1 * v)) / r; return (math.sin(a) * (r * 1.12 + .05), .08 - math.cos(a) * (r * .98 + .05 + .02 * math.sin(u * 9 + v * 5)), z - (cr[int(round(u * 5))] if v > .95 else 0))
    b.add(cloth(strip, 5, 12, .025), "cloth", lambda p: upper(p), lambda i, p: .35 * sstep(1.3, .9, p.z), (2.6, 2.3, 1.7) if k == 1 else (1.7, 1.75, 1.7))
# ---- ribs, and the light he keeps behind them ----
def chest_w(p): k = sstep(2.55, 3.0, p.z); return {"chest": k, "spine": 1 - k + .001}
b.add(ball((0, .10, 3.18), .30, 3, (.95, .75, 1.35), .12, 3, 4), "flame", chest_w, lambda i, p: clamp((p - V((0, -.1, 3.2))).length * 2.2))
for i in range(6):
    z = 3.60 - .155 * i; w = (.33, .40, .42, .41, .37, .30)[i]; P = [(math.sin(a) * w, .12 - math.cos(a) * w * .90, z - .10 * math.cos(a) + .04 * abs(math.sin(a))) for a in [(-1.9 + 3.8 * j / 14) for j in range(15)]]
    if i > 3: P = P[:6 - (i - 4)], P[9 + (i - 4):]
    else: P = (P,)
    for q in P: b.add(rod(q, [.028 + .016 * math.sin(math.pi * j / (len(q) - 1)) for j in range(len(q))], 7), "bone", chest_w, .0)
b.add(rod([(0, -.27, 3.62), (0, -.31, 3.35), (0, -.29, 3.06)], [.052, .045, .022], 8), "bone", chest_w)
for k in range(9): b.add(rock((0, .36 - .02 * k + .0 * k, 2.42 + .165 * k), (.075, .075, .06), 40 + k, 12), "bone", lambda p: chest_w(p) if p.z > 2.5 else {"hips": .5, "spine": .5})
# ---- a mantle of rotten cloth in two ragged layers, open over the ribs ----
for lay, (r0, r1, z0, z1, op, sd) in enumerate(((.24, .74, 3.98, 3.06, .62, 3), (.20, .60, 4.06, 3.42, .82, 5))):
    q = random.Random(sd); n = 42; crag = [.05 + .26 * q.random() ** 1.5 for _ in range(n + 1)]
    def cape(u, v):
        a = -math.pi / 2 + op + (TAU - 2 * op) * u; k = int(round(u * n)); sd_ = abs(math.cos(a)); r = lerp(r0, r1, sstep(0, .75, v) * .8 + .2 * v) * (1 + .07 * v * math.sin(a * 9 + lay))
        return (math.cos(a) * r * (1 + .22 * sd_), .14 + math.sin(a) * r * .86, lerp(z0, z1, v ** 1.5) - (crag[k] if v > .99 else crag[k] * .5 if v > .9 else 0) - .05 * v * math.sin(a * 5))
    def cape_w(p):
        s = sstep(.30, .70, abs(p.x)) * .62; n_ = "_l" if p.x > 0 else "_r"; return {"chest": 1 - s, "clav" + n_: s * .55, "arm" + n_: s * .45}
    b.add(cloth(cape, n, 9, .03), "cloth", cape_w, 0.0, ((1.5, 1.5, 1.45), (2.3, 2.0, 1.55))[lay])
b.add(rod([(0, .10, 3.88), (0, -.06, 4.02), (0, -.24, 4.16)], [.085, .075, .08], 8, lambda k, i: 1 + .15 * (i % 2)), "bone", lambda p: {"neck": 1.0})
# ---- the skull ----
c = V((0, -.46, 4.35)); SK0 = len(b.v)
g = [ball(c + V((0, .05, .07)), .285, 3, (.96, 1.1, .98)), ball(c + V((0, -.16, -.06)), .185, 3, (1.0, .8, .95)), rod([c + V((0, -.24, .0)), c + V((0, -.31, -.10)), c + V((0, -.29, -.19))], [.07, .075, .07], 10)]
for s in (1, -1): g += [rod([c + V((s * .07, -.27, -.09)), c + V((s * .20, -.19, -.085)), c + V((s * .265, .0, -.04))], [.055, .062, .045], 8), rod([c + V((s * .03, -.285, .075)), c + V((s * .13, -.27, .115)), c + V((s * .24, -.14, .09))], [.042, .058, .045], 8)]
vs, fs = melt(g, .02, 3)
def pit(p):
    q = p - c; k = 0.0
    if q.y > -.05: return 0.0
    for s in (1, -1): k = max(k, sstep(1.0, .55, math.hypot((q.x - s * .115) / .088, (q.z + .005 - s * q.x * .22 + .02) / .078)))
    nz = (q.z + .105) / .062; return max(k, .85 * sstep(1.0, .5, math.hypot(q.x / (.045 - .02 * nz), nz)))
ks = [pit(p) for p in vs]; vs = [p + V((0, .11 * k, .0)) for p, k in zip(vs, ks)]
b.add(thin((vs, fs), .5), "bone", "head", 0, lambda i, p: (lambda k: (1.35 - 1.32 * k,) * 3)(max(sstep(1.05, .7, math.hypot((p.x - s * .115) / .085, (p.z - c.z + .02 - s * p.x * .22 + .005) / .076)) if p.y < c.y - .03 else 0 for s in (1, -1))))
for s in (1, -1):
    b.add(ball(c + V((s * .112, -.20, -.012)), .052, 2), "flame", "head", 0.0)
    b.add(rod([c + V((s * .112, -.235, .0)), c + V((s * .150, -.255, .06)), c + V((s * .19, -.24, .15))], [.032, .02, .002], 6), "flame", "head", lambda i, p: clamp((p.z - c.z) / .15))
def teeth(z, l, up, bone, w):
    for i in range(10):
        a = (i - 4.5) * .20; k = 1.25 if i in (2, 7) else 1.0; x, y = math.sin(a) * w, -.19 - math.cos(a) * .13
        b.add(rod([c + V((x, y, z)), c + V((x * .98, y - .005, z + up * l * k * .6)), c + V((x * .96, y + .008, z + up * l * k))], [.022, .02, .007], 6), "bone", bone, 0, (1.05, 1.0, .85))
teeth(-.175, .085, -1, "head", .118)
j = c + V((0, .0, -.30)); g = [rod([j + V((-.215, .02, .13)), j + V((-.20, -.05, .0)), j + V((-.13, -.23, -.04)), j + V((0, -.30, -.045)), j + V((.13, -.23, -.04)), j + V((.20, -.05, .0)), j + V((.215, .02, .13))], [.04, .055, .06, .072, .06, .055, .04], 10)]
b.add(thin(melt(g, .022, 2), .6), "bone", "jaw"); teeth(-.32, .07, 1, "jaw", .112)
SK = 1.16
for i in range(SK0, len(b.v)):
    b.v[i] = c + (b.v[i] - c) * SK
# a cowl round the skull
def cowl(u, v):
    a = -math.pi / 2 + .82 + (TAU - 1.64) * u; r = lerp(.44, .35, v) + .03 * math.sin(a * 7) * (1 - v); y = lerp(-.30, .06, v); z = lerp(4.74, 3.90, v) - .05 * math.cos(a * 3) * v
    return (math.cos(a) * r, y + math.sin(a) * r * .95, z)
b.add(cloth(cowl, 22, 7, .03), "cloth", lambda p: {"head": sstep(4.0, 4.35, p.z) + .001, "neck": sstep(4.35, 4.0, p.z), "chest": .6 * sstep(4.05, 3.9, p.z)}, 0, (1.3, 1.3, 1.3))
# ---- the cap ----
HC = V((0, -.30, 4.70)); HS = 38
hp = [(.02, 1.10), (.07, 1.00), (.12, .82), (.20, .62), (.32, .43), (.50, .28), (.70, .16), (.88, .04), (.99, -.09), (1.02, -.17), (.985, -.215), (.93, -.18)]
gp = [(.80, -.085), (.60, .02), (.36, .06), (.27, .02)]
def hatmod(k, i):
    a = TAU * k / HS; t = clamp(i / 9); r = 1 + t * (.045 * math.sin(a * 2 + 1) + .05 * math.sin(a * 5 + 2)); return r * (1 - (.10 * max(0, math.sin(a * 3 + .5)) ** 8 if 7 < i < 13 else 0))
vs, fs = revolve(hp + gp, HS, hatmod, lambda z: (.16 * sstep(.45, 1.1, z) ** 1.4, .10 * sstep(.2, .7, z) + .42 * sstep(.55, 1.12, z) ** 1.5), True, False)
def sag(p): a = math.atan2(p[1], p[0]); r = math.hypot(p[0], p[1]); return V((p[0], p[1], p[2] - (.16 * sstep(.45, 1.0, r) * (.55 + .45 * math.sin(a * 3 + .8)) if p[2] < .5 else 0) + .20 * sstep(.3, 1.0, r) * max(0, -math.sin(a)) ** 1.5))
vs = [HC + sag(p) for p in vs]; nh = len(hp) * HS
def hat_w(p): z = p.z - HC.z; k = sstep(.45, .62, z); q = sstep(.80, .98, z); return {"hat": 1 - k + .001, "tip_a": k * (1 - q), "tip_b": k * q}
b.add((vs[:nh], [f for f in fs if max(f) < nh]), "cap", hat_w, lambda i, p: clamp((i // HS) / 9.5) if i // HS < 10 else .9)
o = nh - HS; b.add((vs[o:], [tuple(k - o for k in f) for f in fs if min(f) >= o]), "gill", "hat", lambda i, p: (.95 if i % HS % 2 else .25) * (1.0 if i // HS else .5))
for w in range(15):   # warts, bigger near the rim
    a = w * 2.4 + rr.random() * .5; t = 3.6 + 4.3 * ((w + .5) / 15) ** .8; i = int(t); f = t - i; r = lerp(hp[i][0], hp[i + 1][0], f); z = lerp(hp[i][1], hp[i + 1][1], f)
    s = .035 + .05 * rr.random(); p = HC + sag((math.cos(a) * r, math.sin(a) * r + .10 * sstep(.2, .7, z), z)); b.add(ball(p, s, 1, (1.1, 1.1, .6)), "cap", hat_w, 1.0, (1.3, 1.25, 1.1))
def candle(p, h, r, bone, seed, tilt=(0, 0)):
    q = random.Random(seed); P = V(p); up = V((tilt[0], tilt[1], 1)).normalized()
    b.add(rod([P - up * .06, P, P + up * h * .5, P + up * h, P + up * (h + .004)], [r * 1.5, r * 1.3, r, r * .95, r * .55], 10, lambda k, i: 1 + .14 * math.sin(k * 2.1 + seed + i)), "wax", bone, lambda i, x: .85 * clamp((x - P).dot(up) / h - .55))
    for d in range(4): a = q.random() * TAU; b.add(rod([P + up * h * .97 + V((math.cos(a) * r * .9, math.sin(a) * r * .9, 0)), P + up * h * q.uniform(.25, .6) + V((math.cos(a) * r * 1.12, math.sin(a) * r * 1.12, 0))], [r * .20, r * .34], 6), "wax", bone, .15)
    f = P + up * (h + .015); b.add(rod([f, f + up * .06, f + up * .13, f + up * .26], [r * .32, r * .62, r * .48, .003], 8), "flame", bone, lambda i, x: clamp((x - f).dot(up) / .22))
for i, (a, r, h) in enumerate(((-1.95, .80, .30), (-1.25, .84, .20), (-.55, .78, .36), (.35, .82, .24), (1.2, .80, .32), (2.0, .78, .22), (2.85, .82, .34), (-2.6, .80, .22))):
    z = .10 if r < .8 else .08; p = HC + sag((math.cos(a) * r, math.sin(a) * r, z)); candle(p, h, .062, "hat", i, (math.cos(a) * .12, math.sin(a) * .12))
# ---- arms: bell sleeves, bones, long fingers ----
for s, n in ((1, "_l"), (-1, "_r")):
    A = [b.at("arm" + n) + V((-s * .10, .0, .02)), V((s * .80, .11, 3.36)), b.at("fore" + n), V((s * 1.03, .05, 2.60)), V((s * 1.08, .02, 2.28))]; R_ = [.20, .185, .18, .25, .36]; qn = random.Random(20 + s); m = 24; tr = [.10 * qn.random() for _ in range(m)]
    def sleeve(u, v):
        x = v * 4; i = min(int(x), 3); f = x - i; q = A[i].lerp(A[i + 1], f); r = lerp(R_[i], R_[i + 1], f); a = TAU * u; back = max(0, math.sin(a)); d = sstep(.45, 1, v)
        return q + V((math.cos(a) * r * .9, math.sin(a) * r * (1 + .2 * d) + .08 * d, -d * (.55 * back ** 1.5 + .05 * math.sin(a * 6)) - (tr[int(round(u * m)) % m] if v > .97 else 0)))
    def slv_w(p, n=n):
        if p.z > 3.0: k = sstep(3.45, 3.80, p.z) * .4; return {"arm" + n: 1 - k, "clav" + n: k}
        k = sstep(2.95, 2.45, p.z) * sstep(.02, .30, p.y); e = sstep(3.1, 2.85, p.z); return {"arm" + n: 1 - e + .001, "fore" + n: e * (1 - .8 * k), "slv" + n: e * k * .8}
    b.add(cloth(sleeve, m, 14, .03, True), "cloth", slv_w, lambda i, p: .55 * sstep(2.15, 1.7, p.z), (1.15, 1.15, 1.15))
    for o in (.045, -.045): b.add(rod([(s * .97 + o, .10, 2.92), (s * 1.05 + o * 1.2, .02, 2.5), (s * 1.11 + o * .9, -.05, 2.12)], [.045, .036, .045], 8), "bone", "fore" + n)
    H = b.at("hand" + n); b.add(thin(melt([ball(H + V((0, -.02, -.06)), .10, 3, (.62, 1.25, 1.2)), ball(H, .075)], .02, 2), .5), "bone", "hand" + n)
    F, C = b.at("fing" + n), b.at("claw" + n)
    if s > 0:   # open, reaching
        for k in range(4):
            y = -.115 + .075 * k; l = (1.0, 1.12, 1.05, .82)[k]; K = [H + V((0, y * .8 - .02, -.14)), F + V((.02, y * 1.15, -.02)), (F + V((.03, y * 1.4, -.02))).lerp(C + V((.03, y * 1.4, 0)), .5), C + V((0, y * 1.5, 0)), C + V((-.05, y * 1.6 - .02, -.20 * l)), C + V((-.13, y * 1.6 - .04, -.36 * l))]
            b.add(rod(K[:2], [.034, .038], 7), "bone", "hand" + n); b.add(rod(K[1:4], [.040, .026, .036], 7), "bone", "fing" + n); b.add(rod(K[3:], [.034, .025, .003], 7), "bone", "claw" + n, 0, lambda i, p: (.35, .3, .28) if i > 13 else (1, 1, 1))
        b.add(rod([H + V((-.05, -.10, -.04)), H + V((-.13, -.20, -.16)), H + V((-.15, -.25, -.30)), H + V((-.12, -.28, -.42))], [.036, .032, .026, .003], 7), "bone", "thumb" + n)
    else:   # closed round the crook
        P = V((STX, STY, 1.94))
        for k in range(4):
            z = .15 - .085 * k; q = [P + V((math.cos(a) * .115, math.sin(a) * .115, z - .02 * i)) for i, a in enumerate((1.5, .6, -.5, -1.6, -2.6))]; b.add(rod([H + V((.02, -.02, z - .02))] + q, [.036, .037, .032, .034, .029, .012], 7), "bone", "fing" + n)
        b.add(rod([H + V((.03, -.08, .08)), P + V((.10, -.08, .20)), P + V((-.02, -.13, .22)), P + V((-.10, -.10, .20))], [.036, .034, .03, .01], 7), "bone", "thumb" + n)
# ---- lanterns ----
def lantern(k, top, chain, sc, rich):
    """top: where the chain hangs from"""
    X = V(top); cb, lb, sb = "chain_" + k, "lamp_" + k, "soul_" + k; L = b.at(lb)
    n = max(2, int(chain / (.085 * sc + .02)))
    for i in range(n):
        z = X.z - chain * (i + .5) / n; r = chain / n * .72
        b.add(rod([(X.x + (math.cos(TAU * q / 8) * r * .5 if i % 2 else 0), X.y + (0 if i % 2 else math.cos(TAU * q / 8) * r * .5), z + math.sin(TAU * q / 8) * r) for q in range(9)], .017 * sc + .004, 5), "iron", cb)
    O = V((X.x, X.y, X.z - chain)); W = .30 * sc; Hh = .64 * sc
    def P(x, y, z): return O + V((x, y, z))
    six = [(math.cos(TAU * i / 6 + .5), math.sin(TAU * i / 6 + .5)) for i in range(6)]
    b.add(moved(revolve([(.03 * sc, .06 * sc), (.07 * sc, .0), (.10 * sc, -.05 * sc), (W * .75, -.12 * sc), (W * 1.32, -.22 * sc), (W * 1.32, -.26 * sc), (W * .95, -.25 * sc)], 6), T(O) @ RZ(.5)), "iron", lb, 0, (1, 1, 1), None, True)
    b.add(moved(revolve([(W * .95, -.25 * sc - Hh), (W * 1.15, -.27 * sc - Hh), (W * 1.12, -.34 * sc - Hh), (W * .6, -.40 * sc - Hh), (.05 * sc, -.50 * sc - Hh)], 6), T(O) @ RZ(.5)), "iron", lb, lambda i, p: .5 if i < 6 else 0)
    for x, y in six:
        b.add(rod([P(x * W * .95, y * W * .95, -.24 * sc), P(x * W * 1.12, y * W * 1.12, -.25 * sc - Hh * .5), P(x * W * .95, y * W * .95, -.26 * sc - Hh)], .024 * sc + .003, 5), "iron", lb, .15)
        if rich: b.add(rod([P(x * W * 1.28, y * W * 1.28, -.22 * sc), P(x * W * 1.5, y * W * 1.5, -.13 * sc), P(x * W * 1.45, y * W * 1.45, -.03 * sc)], [.03 * sc, .024 * sc, .004], 5), "iron", lb)
    b.add(rod([P(x * W * 1.10, y * W * 1.10, -.25 * sc - Hh * .5) for x, y in six + six[:1]], .016 * sc + .003, 5), "iron", lb, .15)
    m = -.27 * sc - Hh * .60; b.add(rod([P(0, 0, m - .20 * sc), P(0, 0, m - .12 * sc), P(.01 * sc, 0, m), P(-.02 * sc, 0, m + .14 * sc), P(.03 * sc, .01, m + .28 * sc), P(0, 0, m + .38 * sc)], [.04 * sc, .15 * sc, .185 * sc, .125 * sc, .05 * sc, .003], 10, lambda q, i: 1 + .1 * math.sin(q * 2.5 + i)), "flame", sb, lambda i, p: clamp((p.z - (O.z + m)) / (.40 * sc) + .15 + .35 * (p - O - V((0, 0, m))).length / sc))
def wood_mod(k, i): return 1 + .13 * math.sin(k * 2.2 + i * 1.1) + .08 * math.sin(i * 2.7)
pts = [(STX, STY + .02, .42), (STX + .02, STY, .9), (STX - .02, STY, 1.5), (STX, STY, 1.94), (STX + .01, STY, 2.5), (STX - .02, STY + .02, 3.2), (STX + .01, STY + .05, 3.9), (STX, STY + .07, 4.5), (STX, STY + .02, 4.95), (STX, STY - .20, 5.28), (STX, STY - .55, 5.38), (STX, STY - .86, 5.20), (STX, STY - .96, 4.92), (STX, STY - .84, 4.74), (STX, STY - .68, 4.80)]
b.add(rod(pts, [.035, .055, .058, .055, .06, .064, .07, .082, .095, .098, .088, .072, .058, .042, .012], 9, wood_mod), "wood", "staff", 0, (1.6, 1.5, 1.35))
for i, (q, d) in enumerate(((8, (.1, .7, .5)), (9, (-.1, .5, 1)), (6, (-.6, .4, .5)), (10, (.05, .0, 1)))): p = V(pts[q]); d = V(d).normalized(); b.add(rod([p, p + d * .16, p + d * .30 + V((0, 0, .06))], [.05, .035, .004], 6), "wood", "staff", 0, (1.6, 1.5, 1.35))
b.add(rod([(STX + math.cos(a * 1.05) * .078, STY + .07 + math.sin(a * 1.05) * .078, 4.22 + .012 * a) for a in range(24)], .018, 5), "wood", "staff", 0, (2.6, 2.1, 1.6))
lantern("m", b.at("chain_m"), .36, 1.18, True)
# the yoke
for s in (1, -1):
    Y = [(0, .50, 3.72), (s * .35, .60, 4.02), (s * .80, .74, 4.34), (s * 1.25, .60, 4.50), (s * 1.58, .40, 4.72), (s * 1.70, .28, 5.02)]; b.add(rod(Y, [.10, .10, .085, .07, .05, .006], 9, wood_mod), "wood", "chest", 0, (1.5, 1.4, 1.25))
    for q, d in ((2, (s * .2, .5, .9)), (3, (s * .3, .1, 1)), (1, (0, .4, 1))): p = V(Y[q]); d = V(d).normalized(); b.add(rod([p, p + d * .18, p + d * .36 + V((s * .06, 0, 0))], [.055, .036, .004], 6), "wood", "chest", 0, (1.5, 1.4, 1.25))
b.add(rod([(-.28, .44, 3.66), (0, .52, 3.72), (.28, .44, 3.66)], .10, 8, wood_mod), "wood", "chest", 0, (1.5, 1.4, 1.25))
for k, p in HANG.items(): lantern(k, p, .30, .78, False)
ob = make(b)
if opt("pics", ""): look(b, ob, os.path.join(opt("pics", ""), "keeper"), ((.45, .08, 13.0, 2.75), (0, .02, 13.0, 2.75), (2.5, .15, 13.0, 2.75), (.35, .02, 5.5, 4.0)))
