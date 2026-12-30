"""Delver, the Packrat (2026-12-30): a sheepskin flying cap and goggles, an orange down jacket, a pack bigger than he is,
and his bow, a pair of horns. Writes delver and w_Bow_Wooden (hero_forge.py)."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
IVORY = hexc("e6dcc2")
def body(h, arm=.12, chest=.06, leg=.0, deep=.04):
    """the ready-made body, a little sturdier"""
    B = h.b
    def move(p, w):
        s = 1 if p.x > 0 else -1; q = p.copy(); a = of(w, "upperarm", "lowerarm"); t = of(w, "thigh", "calf")
        if a > .01 and abs(p.x) > .2: q = q.lerp(radial(p, B[side("upperarm", s)], B[side("hand", s)], 1 + arm * bump(abs(p.x), .34, .12) + (arm + .02) * bump(abs(p.x), .54, .08)), a)
        if leg and t > .01: q = q.lerp(radial(q, B[side("thigh", s)], B[side("foot", s)], 1 + leg * bump(p.z, .72, .2) + leg * bump(p.z, .36, .14)), t)
        b = of(w, "spine", "clavicle")
        if b > .01: q = q.lerp(V((q.x * (1 + chest * sstep(1.05, 1.35, p.z)), q.y * (1 + deep), q.z)), b)
        return q
    h.grow(move, shoes(), .0115)
def face(h, hair, z=1.52, x=.10, hands="leather", glove=hexc("3d2d25"), w=.70, off=.004):
    h.flesh_from(lambda c, m: c.z > z and abs(c.x) < x and any(k in m for k in ("Superhero", "Hair", "Eye")), lambda m: "eye" if "Eye" in m else "face", hair=hair); h.hands(w, hands, glove, off)
def slv(o): return lambda p: o * sstep(.20, .275, abs(p.x)) - .004 * sstep(.26, .20, abs(p.x))   # a sleeve starts under the coat
def fleece(h, pts, r, w, tint, closed=True, seed=1, seg=11):
    """a roll of sheepskin along pts: one soft lumpy shape, not a heap of balls"""
    n = max(10, int(sum((V(a) - V(b)).length for a, b in zip(pts, pts[1:] + pts[:1])) / (r * .42))); q = h.even([V(p) for p in pts], n, closed); o = h.tube(q, r, "cloth", w, tint, closed=closed, seg=seg); c = [q[i // seg] for i in range(len(o["v"]))]
    o["v"] = [m + (p - m) * (1 + .26 * nz(p, 1.05 / r, seed) + .10 * nz(p, 2.3 / r, seed)) for p, m in zip(o["v"], c)]; return o
def ball(h, c, r, mat, w, tint=(1, 1, 1), sq=(1, 1, 1), sub=2, t=0.0, xf=None):
    vs, fs = ico(r, sub, sq); return h.add([(xf @ v if xf else V(c) + v) for v in vs], fs, mat, w, tint, t)
def box(h, xf, half, mat, w, tint=(1, 1, 1), e=.35, nu=28, nv=14, warp=None):
    """a soft box, stuffed full"""
    pw = lambda x: math.copysign(abs(x) ** e, x); vs, fs = [], []
    for j in range(nv + 1):
        b = -math.pi / 2 + math.pi * j / nv
        for i in range(nu): a = TAU * i / nu; p = V((pw(math.cos(b)) * pw(math.cos(a)) * half[0], pw(math.cos(b)) * pw(math.sin(a)) * half[1], pw(math.sin(b)) * half[2])); vs.append(xf @ (warp(p) if warp else p))
    for j in range(nv): fs += [(j * nu + i, j * nu + (i + 1) % nu, (j + 1) * nu + (i + 1) % nu, (j + 1) * nu + i) for i in range(nu)]
    return h.add(vs, fs, mat, w, tint)
def ringp(xf, r, n=28, z=0.0, sq=(1, 1)): return [xf @ V((math.cos(TAU * i / n) * r * sq[0], math.sin(TAU * i / n) * r * sq[1], z)) for i in range(n)]
def arrows(h, q, z, n, tones, w="spine_03", r=.024, l=(.15, .22), size=1.35, seed=2, mat="leaf"):
    """a sheaf of fat-feathered arrows standing out of a quiver (q: its frame, z: where they come out)"""
    rr = random.Random(seed)
    for i in range(n):
        a = i * 2.4; k = r * min(1, .35 + .65 * (i / max(1, n - 1))) * (i > 0); p = q @ V((math.cos(a) * k, math.sin(a) * k, z)); d = (q.to_3x3() @ V((math.cos(a) * .10 * (i > 0) + rr.uniform(-.04, .04), math.sin(a) * .10 * (i > 0) + rr.uniform(-.04, .04), 1))).normalized(); L = rr.uniform(*l)
        h.tube([p, p + d * L], .0055, "wood", w, (1.6, 1.4, 1.2), seg=5); h.lathe([(.006, -.004), (.009, 0), (.009, .008), (.005, .012)], aim(p + d * L, d), "bone", w, 7)
        for m in range(3): b = Matrix.Rotation(TAU * m / 3 + i, 3, d) @ d.orthogonal().normalized(); h.plate([p + d * (L - .095 * size), p + d * (L - .07 * size) + b * .021 * size, p + d * (L - .012) + b * .024 * size, p + d * (L - .004)], b.cross(d), .0022, mat, w, tones[i % len(tones)], t=.7)
def shroom_(h, p, d, r, l, w, cap, stem=hexc("dcccae"), spots=7, glow=None, flat=.84, seed=0, seg=28, gills=None, rib=0):
    """a clean mushroom: stem from p along d, a cap of radius r at its end"""
    d = V(d).normalized(); p = V(p); h.lathe([(r * .30, -l * .1), (r * .24, l * .25), (r * .20, l * .7), (r * .24, l)], aim(p, d), "bone", w, 14, stem); M = aim(p + d * l, d)
    h.lathe([(r * .22, r * .03), (r * .80, -r * .05), (r * .97, -r * .02)], M, "glow" if gills else "cap", w, seg, gills or stem)
    h.lathe([(r * .95, -r * .03), (r * 1.02, r * .03), (r * 1.0, r * .16), (r * .90, r * .40 * flat / .84), (r * .66, r * .64 * flat / .84), (r * .34, r * .79 * flat / .84), (.001, r * flat)], M, "glow" if glow else "cap", w, seg, glow or cap)
    for k in range(spots): b = k * 2.4 + seed; q = .22 + .62 * ((k * 3 + 1) % 7) / 7; zz = flat * r * math.sqrt(max(0, 1 - (q / 1.02) ** 2.2)); ball(h, (0, 0, 0), r * (.13 if k % 2 else .10), "bone", w, IVORY, (1, 1, .5), 2, .8, M @ T((math.cos(b) * r * q, math.sin(b) * r * q, zz)) @ V((0, 0, 1)).rotation_difference(V((math.cos(b) * q * .9, math.sin(b) * q * .9, 1)).normalized()).to_matrix().to_4x4())
# ---- a bow has to pass the hand at x = -.095 and carry its string at x = .249 from z = -.63 to .63 (view_arms.gd)
F = -.095; HH = "Head"
def grip(h, tint, a=-.075, b=.075, r=.019, n=8, mat="leather"):
    a, b = V((F, 0, a)), V((F, 0, b)); h.tube([a.lerp(b, i / 8) for i in range(9)], r, mat, HH, tint, seg=10); L = n * 10
    h.tube([a.lerp(b, i / L) + V((math.cos(TAU * i / 10), math.sin(TAU * i / 10), 0)) * r for i in range(L + 1)], .0042, mat, HH, tuple(c * 1.35 for c in tint), seg=5)
def bowstring(h, tint, mid): h.tube([(.249, 0, z) for z in (-.63, -.3, 0, .3, .63)], .0028, "cloth", HH, tint, seg=5); h.tube([(.249, 0, z) for z in (-.05, 0, .05)], .0045, "cloth", HH, mid, seg=6)
def bowring(h, p, d, r, w, mat="brass", tint=(1, 1, 1), seg=14): h.lathe([(r * .9, -w), (r * 1.12, -w * .6), (r * 1.18, 0), (r * 1.12, w * .6), (r * .9, w)], aim(p, d), mat, HH, seg, tint)
ORA = hexc("c8460e"); ORA_L = hexc("ee7a30"); WOOL = hexc("cbbb99"); WOOL_D = hexc("b3a27d"); CAN = hexc("7a6238"); CAN_L = hexc("a58a55"); BROWN = hexc("734527"); DARK = hexc("3a271b"); BLUE = hexc("4a4038"); BLUE_L = hexc("6a5a49"); BLUE_D = hexc("362d27"); TAN = hexc("b98a55"); GLOW = (.06, .80, .85); SKY = hexc("3fb0b8")
h = Hero("delver", "Superhero_Male"); B = h.b
body(h, .18, .10, .10, .10); hd = B["Head"]; face(h, hexc("a8521f"), glove=hexc("5d3a24"), off=.012); fringe(h, hexc("b4571f"), z=.150, l=.050, n=9)
rr = random.Random(8)
# trousers: thick canvas that bags over the boots, a patch on each knee, a pocket with a flap on each thigh
trousers(h, BLUE, .39, 1.04, .020, folds=1.9, share=.30)
for s in (1, -1):
    th, ca = side("thigh", s), side("calf", s); t = h._all(half=s); r = t.ray_cast(V((s * .114, -.5, .555)), V((0, 1, 0)))
    h.coat([((0, 0, .47), DN), ((0, 0, .645), UP), ((0, .015, 0), V((0, 1, 0)))], .034, "leather", tint=BROWN, keep=lambda c, s=s: c.x * s > 0, smooth=6, taut=4, share=.35, rim=(.006, "leather", TAN))
    o = V((s * .40, .030, .745)); r = t.ray_cast(o, V((-s, 0, 0))); P = T(r[0]) @ Euler((0, s * -.10, 0)).to_matrix().to_4x4(); box(h, P, (.030, .066, .078), "cloth", th, BLUE_L, .40, 20, 10); box(h, P @ T((s * .006, 0, .050)), (.032, .072, .030), "cloth", th, BLUE_D, .42, 20, 8); ball(h, P @ V((s * .036, 0, .034)), .011, "brass", th)
boots(h, .42, BROWN, DARK, straps=(.16, .26), cuff=.010, toe=("leather", hexc("4a2e1d")), band=DARK)
for s in (1, -1): fleece(h, [(s * .116 + math.cos(a) * .096, .052 + math.sin(a) * .104, .440) for a in [TAU * i / 16 for i in range(16)]], .034, side("calf", s), WOOL, seed=s)
# the jacket: rolls of down, sewn across
puff = lambda p, n: .024 * abs(math.sin(p.z / .078 * math.pi)) ** .55 - .010
for s in (1, -1):
    h.coat([((s * .19, 0, 0), -X(s)), ((s * .655, 0, 0), X(s))], slv(.018), "cloth", tint=ORA, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=5, share=.40, fold=lambda p, n: .021 * abs(math.sin(abs(p.x) / .068 * math.pi)) ** .55 - .008); a0 = B[side("hand", s)]
    fleece(h, [(s * .668, .066 + math.cos(a) * .052, 1.456 + math.sin(a) * .048) for a in [TAU * i / 12 for i in range(12)]], .024, side("lowerarm", s), WOOL_D, seed=s)
h.coat([((.225, 0, 0), X(1)), ((-.225, 0, 0), X(-1)), ((0, 0, .945), DN), ((0, 0, 1.53), UP)], .034, "cloth", tint=ORA, smooth=5, taut=18, share=.45, fold=puff)
t = h._all(); zp = [t.ray_cast(V((0, -.6, lerp(.965, 1.44, i / 14))), V((0, 1, 0)))[0] for i in range(15)]; h.band([p + V((0, .004, 0)) for p in zp], [V((0, -1, 0))] * 15, .036, .010, .020, "leather", h.under, BROWN)
for i in (2, 5, 8, 11): h.lathe([(.014, 0), (.015, .006), (.008, .010)], aim(zp[i] + V((0, -.030, 0)), (0, -1, 0)), "brass", h.under.at(zp[i]), 12)
t = h._all(); fleece(h, [(lambda d, r: r[0] + d * .004)(d, t.ray_cast(V((0, .012, .950)) + d * .6, -d)) for d in [V((math.sin(TAU * i / 40), -math.cos(TAU * i / 40), 0)) for i in range(40)]], .036, lambda p: legw(p, .45), WOOL)
# a thick collar of fleece
for r, z, k in ((.134, 1.512, .044), (.118, 1.560, .038)): fleece(h, [(math.sin(a) * r * 1.05, .030 - math.cos(a) * r, z - .022 * max(0, math.cos(a))) for a in [TAU * i / 28 for i in range(28)]], k, {"spine_03": .7, "neck_01": .3}, WOOL, seed=int(z * 99))
# the cap: leather in four pieces, wool at the brow, flaps, goggles pushed up
C = V((0, .026, hd.z + .138)); a_, b_ = .118, .138
def dome(u, v): a = u * TAU; b = lerp(-.12, 1.55, v); return C + V((math.sin(a) * a_ * math.cos(b), -math.cos(a) * b_ * math.cos(b), .148 * math.sin(b)))
h.sheet(dome, 36, 9, "leather", "Head", .012, BROWN, wrap=True, sides="")
for k in range(4): a = TAU * (k + .5) / 4; h.tube([V(dome(a / TAU, v / 12)) + (V(dome(a / TAU, v / 12)) - C).normalized() * .006 for v in range(1, 13)], .0050, "leather", "Head", ORA_L, seg=5)
ball(h, C + V((0, 0, .154)), .015, "brass", "Head")
fleece(h, [C + V((math.sin(a) * (a_ + .012), -math.cos(a) * (b_ + .010), .012 + .034 * math.cos(a))) for a in [TAU * i / 30 for i in range(30)]], .034, "Head", WOOL)
for s in (1, -1):   # flaps that stick out
    def flap(u, v, s=s): y = lerp(-.050, .070, u); return (s * (.118 + .050 * v ** 1.4), y * (1 - .25 * v * v) + .010, hd.z + .104 - .158 * v)
    h.sheet(flap, 6, 7, "leather", "Head", .012, BROWN, sides="", swing=lambda p: 0.0); fleece(h, [V(flap(u, v)) for u, v in ((0, .12), (0, .5), (.04, .85), (.25, 1.02), (.5, 1.06), (.75, 1.02), (.96, .85), (1, .5), (1, .12))], .024, "Head", WOOL, False)
gp = [C + V((math.sin(a) * (a_ + .024), -math.cos(a) * (b_ + .022), .062 + .012 * math.cos(a))) for a in [TAU * i / 32 for i in range(32)]]; h.band(gp, [(p - C - V((0, 0, .06))).normalized() for p in gp], .028, .006, .0, "leather", "Head", DARK, True)
for s in (1, -1):
    n = V((s * .34, -1, .30)).normalized(); GM = aim(C + V((s * .052, -.128, .072)), n); h.lathe([(.046, -.010), (.052, 0), (.052, .030), (.044, .036)], GM, "brass", "Head", 22); h.lathe([(.044, .020), (.043, .038), (.030, .046), (.001, .050)], GM, "glow", "Head", 18, (.03, .40, .46))
h.tube([C + V((s * .014, -.152, .080)) for s in (-1, 0, 1)], .008, "brass", "Head", seg=6)
# belts over the jacket
t = h._all()
for s in (1, -1): h.strap([(s * .125, .06, 1.52), (s * .135, -.10, 1.47), (s * .150, -.19, 1.32), (s * .160, -.15, 1.17), (s * .200, .02, 1.10)], .050, "leather", .010, None, BROWN, 32, tree=h.under.tree, lift=.052); r = h._all().ray_cast(V((s * .150, -.6, 1.33)), V((0, 1, 0))); h.buckle(r[0], r[1], (0, 0, 1), (.032, .030), w="spine_03")
# the pack: a fat bag, its lid, two side pockets, a bedroll, a map tube, arrows and one good mushroom
S3 = "spine_03"; S2 = lambda p: (lambda k: {"spine_03": k, "spine_02": (1 - k) * .55, "spine_01": (1 - k) * .45})(sstep(1.02, 1.42, p.z))   # (its foot rests on the small of the back, or that comes through it in a run)
PK = .335; PM = T((0, PK, 1.215)) @ Euler((.04, 0, 0)).to_matrix().to_4x4()
box(h, PM, (.205, .125, .215), "cloth", S2, CAN, .42, 40, 18, lambda p: V((p.x * (1 - .10 * p.z / .2), p.y, p.z)))
box(h, PM @ T((0, .012, .170)), (.220, .142, .072), "leather", S2, BROWN, .45, 36, 12)
box(h, PM @ T((0, .118, -.075)), (.125, .055, .100), "cloth", S2, CAN_L, .42, 28, 12); box(h, PM @ T((0, .130, -.010)), (.133, .055, .038), "leather", S2, BROWN, .45, 28, 10)
for s in (1, -1):
    box(h, PM @ T((s * .225, .010, -.070)), (.055, .085, .110), "cloth", S2, CAN_L, .45, 24, 12); box(h, PM @ T((s * .228, .010, .010)), (.062, .092, .036), "leather", S2, BROWN, .45, 24, 8)
    q = [PM @ V((s * .098, y, z)) for y, z in ((.02, .246), (.10, .240), (.157, .190), (.160, .10), (.150, .0), (.140, -.10), (.110, -.205), (.02, -.222))]; h.strap([V(p) for p in q], .034, "leather", .007, S2, DARK, 30, fit=True); h.buckle(PM @ V((s * .098, .150, .072)), (0, 1, 0), (0, 0, 1), (.026, .024), w=S2)
RM = PM @ T((-.055, .0, .305)) @ Matrix.Rotation(math.pi / 2, 4, 'Y'); prof = [(.012, -.280), (.045, -.285), (.078, -.275), (.084, -.255), (.082, -.10), (.082, .10), (.084, .255), (.078, .275), (.045, .285), (.012, .280)]
h.lathe(prof, RM, "cloth", S3, 26, SKY)
for s in (1, -1): h.tube([RM @ V((math.cos(a) * r, math.sin(a) * r, s * .286)) for a, r in [(i * .5, .012 + .0022 * i) for i in range(27)]], .006, "cloth", S3, WOOL_D, seg=5); P = ringp(RM, .083, 26, s * .15); h.band(P, [(p - RM @ V((0, 0, s * .15))).normalized() for p in P], .034, .007, .002, "leather", S3, DARK, True)
q = PM @ aim((.282, -.035, .035), (-.02, -.10, 1))   # by the left shoulder: that hand draws (hero_motion.gd); h.lathe([(.040, 0), (.046, .01), (.048, .30), (.055, .325), (.049, .33), (.044, .30)], q, "leather", S3, 18, BROWN); [h.lathe([(.047, z), (.053, z + .004), (.053, z + .022), (.048, z + .026)], q, "brass", S3, 18) for z in (.13, .27)]
print("  nocks", [round(x, 3) for x in q @ V((0, 0, .29 + .155))])
arrows(h, q, .29, 8, [ORA_L, WOOL, SKY], S3, .028, (.13, .18), 1.35)
shroom_(h, PM @ V((-.150, .045, .345)), (-.30, .12, 1), .108, .085, S3, ORA, spots=8, gills=GLOW, flat=.78, seed=2)
h.make(2048, 56000)
h = Hero("w_Bow_Wooden")   # the bow: a pair of horns, bound in orange, wool at the grip
for s in (1, -1):
    q = spline([(F, 0, 0), (F + .004, 0, s * .10), (F - .010, 0, s * .22), (F + .050, 0, s * .41), (F + .190, 0, s * .560), (F + .325, 0, s * .640), (F + .400, 0, s * .720)], 30); h.tube(q, [lerp(.0215, .004, (i / 30) ** .9) for i in range(31)], "bone", HH, hexc("cdbd98"), lambda k: .3 + .7 * k, seg=9, flat=1.1, up=(0, 1, 0))
    for k in range(9, 24, 2): bowring(h, q[k], q[k + 1] - q[k - 1], lerp(.0215, .004, (k / 30) ** .9) * .98, .006, "bone", hexc("a8926a"))
    for k in (6, 7, 25): h.tube(q[k:k + 2], lerp(.0215, .004, (k / 30) ** .9) + .005, "cloth", HH, ORA, seg=10)
    fleece(h, ringp(T((F, 0, s * .100)), .017, 10), .012, HH, WOOL_D, seg=7)
grip(h, BROWN, r=.021); bowstring(h, IVORY, ORA); h.make(1024, 6000, 1 / .2483)
