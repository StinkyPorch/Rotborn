"""Sellsword: an old warlord for hire. One eye, a braided beard, a wolf's fur, a riveted brigandine over mail, black iron."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("sellsword", "Superhero_Male", "rot/Sellsword"); B = h.b
IRON = hexc("70757e"); BLACK = hexc("4d5159"); OX = hexc("4a3226"); RUST = hexc("5e2413"); OXD = hexc("33140b"); DARK = hexc("2a1e17"); BROWN = hexc("5a3823"); TAN = hexc("8d6540"); NAVY = hexc("2c2a2e"); CREAM = hexc("b09f83")
WOLF = [hexc("3a322c"), hexc("4d433a"), hexc("665a4e"), hexc("2a2522"), hexc("7d7064")]; HAIR = [hexc("55504c"), hexc("6b6661"), hexc("3f3b38"), hexc("8a857e")]
skin = skin_tone(h)
def move(p, w):
    s = 1 if p.x > 0 else -1; q = p.copy(); a = of(w, "upperarm", "lowerarm"); t = of(w, "thigh", "calf"); b = of(w, "spine", "pelvis", "clavicle")
    if a > .01 and abs(p.x) > .19: q = p.lerp(radial(p, B[side("upperarm", s)], B[side("hand", s)], 1 + .55 * bump(abs(p.x), .33, .13) + .52 * bump(abs(p.x), .54, .10) + .2 * bump(abs(p.x), .66, .06)), a)
    if t > .01: q = q.lerp(radial(q, B[side("thigh", s)], B[side("foot", s)], 1 + .34 * bump(p.z, .75, .2) + .32 * bump(p.z, .36, .13)), t)
    if b > .01: q = q.lerp(V((q.x * 1.20, .02 + (q.y - .02) * 1.20, q.z)), b * sstep(.9, 1.05, p.z))
    return q
C = "spine_03"; meat = [((0, -.030, 1.12), (.262, .215, .22), None, {"spine_01": .55, "spine_02": .45}), ((0, -.02, 1.02), (.225, .180, .11), None, {"pelvis": .6, "spine_01": .4}), ((0, .005, 1.35), (.285, .195, .16), None, {"spine_02": .3, C: .7}), ((0, .03, 1.575), (.092, .092, .10), None, "neck_01")]
for s in (1, -1):
    c, u, l = side("clavicle", s), side("upperarm", s), side("lowerarm", s)
    meat += [((s * .110, -.075, 1.375), (.150, .095, .100), (0, 0, s * .25), {C: .8, c: .2}), ((s * .13, .05, 1.53), (.14, .08, .062), (0, s * .38, 0), {C: .5, c: .5}), ((s * .268, .06, 1.475), (.105, .105, .105), None, {u: .6, c: .4}), ((s * .20, .09, 1.31), (.10, .095, .15), None, C),
             ((s * .118, -.035, .055), (.070, .158, .062), None, {side("foot", s): .5, side("ball", s): .5}), ((s * .116, .07, .08), (.064, .082, .085), None, side("foot", s))]
h.grow(move, meat, .0115)
# the face, one eye under a patch; gloves
h.flesh_from(lambda c, m: c.z > 1.535 and abs(c.x) < .2 and "outfit" not in m and "fungus" not in m, lambda m: "eye" if "Eye" in m else "face")
rr = random.Random(7); BEARD = [hexc("77716b"), hexc("948d86"), hexc("57524d"), hexc("b0a9a1")]
for p in h.parts:
    if "MI_Ha" in p["m"]: p["c"] = [(.22, .20, .19)] * len(p["v"])
    if p["m"] == "fur": p["c"] = [HAIR[0]] * len(p["v"])
h.coat([((0, 0, 1.46), DN), ((0, 0, 1.60), UP)], 0.0, "flesh", tint=skin, keep=lambda c: abs(c.x) < .24, hem=0, smooth=2, share=.2)
face = BVHTree.FromPolygons(*(lambda ps: ([v for p in ps for v in p["v"]], [tuple(i + o for i in f) for p, o in zip(ps, [sum(len(q["v"]) for q in ps[:k]) for k in range(len(ps))]) for f in p["f"]]))([p for p in h.parts if p["m"].startswith("tex:")]))
hd = B["Head"]; ez = hd.z + .085
def on_face(x, z, o=.004): r = face.ray_cast(V((x, -.6, z)), V((0, 1, 0))); return (r[0] + V((0, -o, 0)), r[1]) if r[0] else (V((x, hd.y - .09, z)), V((0, -1, 0)))
h.hands(.69, "leather", DARK, .007)
trousers(h, NAVY, .40, 1.04)
boots(h, .46, BROWN, DARK, toe=("steel", BLACK), straps=(.13,), cuff=.016, band=DARK)
for s in (1, -1):   # greaves over the boots, a knee, a plate on the thigh
    ca = side("calf", s); th = side("thigh", s); k = lambda c, s=s: c.x * s > 0 and c.z < .7
    h.coat([((0, 0, .165), DN), ((0, 0, .435), UP), ((0, .055, 0), V((0, 1, 0)))], .032, "steel", tint=BLACK, keep=k, smooth=6, taut=3, share=.45, w=ca, rim=(.006, "brass"), fold=lambda p, n, s=s: .010 * bump(p.x * s, .116, .016) * (n.y < 0))
    tr = h._all(half=s)
    for z in (.225, .375): h.hoop(ca, (B[ca].z - z) / (B[ca].z - B[side("foot", s)].z), .026, "leather", .006, DARK, tree=tr, n=22)
    r = tr.ray_cast(V((s * .115, -.5, .525)), V((0, 1, 0))); h.dome(r[0] + V((0, .058, 0)), (0, -1, .15), (s, 0, 0), (.096, .084, .098), "steel", ca, (1.25, 1.35), 1, .4, .012, IRON, (.006, "brass"), nu=12, nv=5, ridge=.12)
    h.coat([((0, 0, .60), DN), ((0, 0, .80), UP), ((0, .045, 0), V((0, 1, 0))), ((s * .03, 0, 0), -X(s))], .024, "leather", tint=BROWN, keep=lambda c, s=s: c.x * s > 0 and abs(c.x) < .3, smooth=7, taut=4, share=.35, w=th, rim=(.006, "leather", DARK))
# mail: a shirt with sleeves to the elbow and a skirt to the thighs
for s in (1, -1): h.coat([((s * .19, 0, 0), -X(s)), ((s * .455, 0, 0), X(s))], .012, "mail", tint=IRON, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=4, taut=2, share=.35, rim=(.006, "leather", DARK), fold=lambda p, n: .004 * nz(p, 13))
def mfn(u, v):
    a = TAU * u; wv = math.sin(a * 9) * .008 * v; r = .238 + .050 * v + wv; return (math.sin(a) * r * 1.05, -math.cos(a) * r * .95 + .012, 1.03 - v * .285 - .020 * abs(math.sin(a * 4.5)) * v)
h.sheet(mfn, 72, 9, "mail", lambda u, v, p: legw(p, .85), .009, IRON, sides="V", wrap=True, rim=(.005, "mail", IRON))
# the brigandine: ox-blood leather over plates, sewn in rows, riveted, buckled down the front
bw = {"front": 0}
rowz = [1.10, 1.17, 1.24, 1.31, 1.38, 1.45]
def seam(p, n): return .0085 * abs(math.sin((p.z - 1.10) / .07 * math.pi)) ** .5 - .002 + .010 * bump(p.x, 0, .03) * (n.y < 0)
h.coat([((.235, 0, 1.36), V((1, 0, .1))), ((-.235, 0, 1.36), V((-1, 0, .1))), ((0, 0, 1.055), DN), ((0, 0, 1.50), UP)], .030, "leather", tint=OX, smooth=8, taut=26, share=.5, rim=(.010, "leather", DARK), hem=.02, fold=seam)
t = h._all()
for i, z in enumerate(rowz):
    for j in range(26):
        a = TAU * (j + .5 * (i % 2)) / 26; d = V((math.sin(a), -math.cos(a), 0)); o = V((0, .01, z)); r = t.ray_cast(o + d * .7, -d)
        if r[0] and abs(r[0].x) < .245 and abs(r[0].x) > .035 and r[0].z < 1.47: h.rivets([r[0] + r[1] * .001], .0072, "brass", h.under.at(r[0]))
for z in (1.14, 1.24, 1.34):   # the three straps in front
    q = [t.ray_cast(V((x, -.7, z)), V((0, 1, 0))) for x in (-.075, -.03, .03, .075)]; h.strap([r[0] for r in q], .030, "leather", .008, None, DARK, 10, tree=t); r = q[1]; h.buckle(r[0], r[1], (1, 0, 0), (.022, .021), w=h.under.at(r[0]))
# a baldric over the shoulder to the hip
t = h._all(); h.strap([(.15, .02, 1.60), (.125, -.17, 1.45), (.02, -.27, 1.32), (-.12, -.27, 1.19), (-.24, -.16, 1.07), (-.27, .02, 1.02)], .058, "leather", .009, None, BROWN, 40, tree=t); h.strap([(.15, .06, 1.60), (.11, .20, 1.45), (0, .25, 1.30), (-.14, .22, 1.16), (-.24, .13, 1.06), (-.27, .02, 1.02)], .058, "leather", .009, None, BROWN, 36, tree=t)
r = h._all().ray_cast(V((.075, -.7, 1.385)), V((0, 1, 0))); h.buckle(r[0], r[1], (-.75, 0, -.65), (.042, .036), w=C)
# three hoops of black iron under it, two belts, a round buckle
for i in range(3): h.belt(1.075 - i * .040, .056, "steel", .009, BLACK if i % 2 == 0 else IRON, tilt=.010, tree=h.under.tree, lift=.026, n=48, w=h.under)
t = h._all(); h.belt(1.045, .050, "leather", .013, BROWN, tree=t, tilt=.010); h.belt(.985, .040, "leather", .012, DARK, tree=t, tilt=.03, roll=.030)
r = h._all().ray_cast(V((0, -.7, 1.035)), V((0, 1, 0)))[0]; h.buckle(r, (0, -1, 0), (1, 0, 0), (.058, .048), w={"pelvis": .5, "spine_01": .5}, kind="round", mat="steel", tint=IRON); h.buckle(r + V((0, -.006, 0)), (0, -1, 0), (1, 0, 0), (.066, .056), w={"pelvis": .5, "spine_01": .5}, kind="ring"); star(h, r + V((0, -.034, 0)), (0, -1, 0), .034, "brass", {"pelvis": .5, "spine_01": .5}, (1, 1, 1), .004, 4, .3)
# plates on the hips, and torn ox-blood cloth before and behind
for s in (1, -1):
    for j, a0 in enumerate((.80, 1.40, 2.0)):
        for i in range(2):
            def fn(u, v, a0=a0, i=i): a = a0 + (u - .5) * .56; r = .262 + .018 * i + .040 * v - .012 * abs(u - .5) * 2; return (s * math.sin(a) * r * 1.03, -math.cos(a) * r * .97 + .01, .985 - i * .085 - v * .115 - .018 * (1 - abs(u - .5) * 2))
            h.sheet(fn, 6, 4, "steel" if i == 0 else "leather", lambda u, v, p: legw(p, .9), .011, BLACK if i == 0 else BROWN, rim=(.0055, "brass"), sides="uUV"); q = V(fn(.5, .55)); h.rivets([q + V((q.x, q.y, 0)).normalized() * .010], .010, "brass", lambda p: legw(p, .9))
rt = random.Random(11)
for y, l in ((-1, .50), (1, .58)):
    for k in range(3):
        cx = (k - 1) * .070; ln = l * rt.uniform(.86, 1.05)
        def fn(u, v, cx=cx, ln=ln, k=k): x = (u - .5) * 2; nar = 1 if v < .72 else 1 - .55 * ((v - .72) / .28); return (cx * (1 + .35 * v) + x * .046 * nar, y * (.262 + .080 * v + .006 * (k == 1) + .008 * math.sin(x * 3 + v * 5 + k) * v), .985 - v * ln - .03 * v * (1 - abs(x)))
        h.sheet(fn, 7, 12, "rag", lambda u, v, p: legw(p, .85), .008, lambda u, v, k=k: tuple(c * (1.15 if k == 1 else .9) * (1 - .45 * sstep(.75, 1, v)) for c in RUST), rim=(.0045, "rag", OXD), sides="uUV")
# the great shoulder: four lames of black iron with brass edges and two short spikes; mail and a leather cap on the other
SH = {"clavicle_l": .55, "upperarm_l": .45}; o = V((.55, -.05, .83)).normalized(); c = V((.275, .055, 1.475)); h.dome(c, o, (0, -1, 0), (.190, .175, .205), "steel", SH, (1.35, 1.45), 4, .85, .015, BLACK, (.0095, "brass"), .04, 20, 6, .07)
for a in (-.55, 0, .55): d = (o + V((0, a, -.10))).normalized(); h.lathe([(.032, -.01), (.030, .010), (.018, .020), (.012, .050), (.001, .082)], aim(c + V((d.x * .172, d.y * .182, d.z * .172)), d), "steel", SH, 12, IRON)
def guard(u, v): a = lerp(-1.0, 1.15, u); return (.150 + .030 * v - .018 * math.cos(a), .045 - math.sin(a) * (.125 + .01 * v), 1.560 + .075 * v - .040 * a * a)
h.sheet(guard, 14, 4, "steel", {C: .3, "clavicle_l": .7}, .012, BLACK, rim=(.008, "brass"), sides="uUV")
h.dome((-.272, .055, 1.472), (-.5, -.05, .85), (0, -1, 0), (.150, .135, .165), "leather", {"clavicle_r": .5, "upperarm_r": .5}, (1.3, 1.4), 3, .7, .013, OX, (.007, "leather", DARK), .03, 16, 5)
for i in range(5): a = lerp(-.9, .9, i / 4); d = V((-.5, -a * .8, .75)).normalized(); r = h._all().ray_cast(V((-.272, .055, 1.472)) + d * .4, -d); h.rivets([r[0]] if r[0] else [], .010, "brass", {"clavicle_r": .5, "upperarm_r": .5})
# forearms: long steel vambraces, an elbow cup; plates on the backs of the hands
bracers(h, .505, .70, BLACK, DARK, mat="steel", straps=(.22, .72), flare=.026, off=.014, rim=(.007, "brass"), inside=(.01, .009, .009))
for s in (1, -1):
    l, ha = side("lowerarm", s), side("hand", s); h.dome((s * .463, .088, 1.456), (0, 1, .25), (s, 0, 0), (.085, .080, .092), "steel", l, (1.25, 1.35), 0, 1, .012, IRON, (.006, "brass"), nu=12, nv=5, ridge=.12); t = h._all()
    for i in range(3):
        def fn(u, v, i=i): x = .715 + i * .026 + v * .034; y = .066 + (u - .5) * (.092 - .006 * i); r = t.ray_cast(V((s * x, y, 1.62)), DN); return (s * x, y, (r[0].z if r[0] and r[0].z > 1.42 else 1.466) + .007 + .004 * (1 - abs(u - .5) * 2) + .003 * (2 - i))
        h.sheet(fn, 6, 3, "steel", ha, .006, IRON if i % 2 else BLACK, rim=(.003, "brass"), sides="V")
# the wolf: thick, close fur round the neck and over the shoulders, dark at the root
pts = []; tr = h._all(); q = random.Random(4)
for ring_, (rx, ry) in enumerate(((.100, .098), (.118, .112), (.136, .128), (.155, .143), (.175, .158), (.196, .172), (.216, .184))):
    m = 38 + ring_ * 8
    for i in range(m):
        a = TAU * (i + q.random() * .7) / m
        if math.cos(a) > (.90 if ring_ < 2 else .80 if ring_ < 5 else .66): continue   # (open in front: the beard lies there)
        r = tr.ray_cast(V((math.sin(a) * rx, .030 - math.cos(a) * ry, 1.66)), DN)
        if r[0] and r[0].z > 1.33: pts.append(r[0] + r[1] * .010)
def out(p): d = V((p.x, (p.y - .03) * 1.1, 0)).normalized(); return d + V((0, 0, .30))
fw = lambda p: (lambda s, k: {C: 1 - k * .7, side("clavicle", s): k * .7})(1 if p.x > 0 else -1, sstep(.08, .22, abs(p.x)))
for p in pts:
    d = out(p) + V((q.uniform(-1, 1), q.uniform(-1, 1), q.uniform(-1, 1))) * .30; n_ = out(p); h.lock(p, d, .088 * q.uniform(.7, 1.35), .0125 * q.uniform(.8, 1.25), "fur", fw(p), q.choice(WOLF), (0, 0, -.90), .5, n_, n=4, seg=5)
# hair swept back over the skull into a tail; brows; a beard in two layers and a braid with brass rings
def skull(x, z): r = face.ray_cast(V((x, -.5, z)), V((0, 1, 0))); return r[0]
hairp = [p for p in h.parts if p["m"] == "fur"]; scalp = BVHTree.FromPolygons([v for p in hairp for v in p["v"]], [tuple(i + sum(len(q_["v"]) for q_ in hairp[:k]) for i in f) for k, p in enumerate(hairp) for f in p["f"]]) if hairp else face
for i in range(17):   # combed close over the skull, from the brow back to the tail
    x = lerp(-.070, .070, i / 16); path = []
    for k in range(9):
        a = lerp(-.95, 1.75, k / 8); d = V((x / .10 * (1 - .55 * max(0, k - 4) / 4), math.sin(a), math.cos(a))).normalized(); c_ = V((0, hd.y + .020, hd.z + .085)); r = scalp.ray_cast(c_ + d * .4, -d)
        if r[0] and (r[0] - c_).length > .07: path.append(r[0] + d * .003)
    if len(path) > 4: h.tube(spline(path, 12), [.0115 * (1 - .5 * (j / 12) ** 2) for j in range(13)], "fur", "Head", rr.choice(HAIR), lambda k: .25 + .5 * k, 6, flat=.55, up=lambda p: p - V((0, hd.y + .02, hd.z + .085)))
for i in range(9): h.lock((lerp(-.03, .03, rr.random()), hd.y + .105, hd.z + .13 - .012 * i), (rr.uniform(-.3, .3), .55, -.55), .17 * rr.uniform(.8, 1.1), .020, "fur", "Head", rr.choice(HAIR), (0, -.1, -.6), .6, (0, 1, 0), n=6, seg=6)
h.lathe([(.020, 0), (.026, .004), (.026, .018), (.020, .022)], aim((0, hd.y + .135, hd.z + .075), (0, .45, -.8)), "brass", "Head", 14)
for lay, (z0, l, wd) in enumerate(((-.005, .105, .062), (-.022, .120, .050), (.012, .075, .072))):
    for i in range(13):
        x = lerp(-wd, wd, i / 12); p, n_ = on_face(x, hd.z + z0 + .55 * abs(x) ** 1.1 * (1 if lay != 2 else 1.3), -.006); h.lock(p, V((x * 2.5, -.45, -.85)), l * (1.15 - 3.2 * abs(x)) * rr.uniform(.9, 1.12), .0165, "fur", "Head", rr.choice(BEARD), (-x * 3.0, .12, -.35), .55, (0, -1, 0), n=6, seg=6)
for s in (1, -1):   # moustache, brow
    for i in range(4): p, n_ = on_face(s * (.006 + .008 * i), hd.z + .040 - .002 * i, -.003); h.lock(p, (s * .85, -.35, -.40), .068 - .006 * i, .0105, "fur", "Head", BEARD[(i + 1) % 4], (s * -.05, .25, -.55), .6, (0, -1, 0), n=6, seg=6)
bp = V((0, hd.y - .112, hd.z - .075)); br = [bp + V((math.sin(k * 1.3) * .004, -.016 - .016 * math.sin(k * .35), -k * .0170)) for k in range(9)]
for a in range(3): h.tube([p + V((math.sin(i * 1.05 + a * TAU / 3) * .014, math.cos(i * 1.05 + a * TAU / 3) * .010, 0)) for i, p in enumerate(spline(br, 18))], [.0145 * (1 - .35 * i / 18) for i in range(19)], "fur", "Head", BEARD[a], .5, 6)
for k in (1, 7): h.lathe([(.022, -.008), (.028, -.004), (.028, .010), (.022, .014)], T(br[k]), "brass", "Head", 14)
h.lock(br[-1], (0, -.05, -1), .045, .012, "fur", "Head", BEARD[1], (0, 0, -.2), .8, n=4, seg=6)
# the patch over his left eye, its strap round the head
ex = .032; pp = [on_face(ex + .021 * math.cos(TAU * i / 14) * (1.1 if math.sin(TAU * i / 14) > 0 else 1), ez + .021 * math.sin(TAU * i / 14) + .009, .009)[0] for i in range(14)]; h.plate(pp, (0.25, -1, 0), .003, "leather", "Head", hexc("1c1410"), bulge=.004)
sp = []
for i in range(30):
    a = TAU * i / 30; d = V((math.sin(a), -math.cos(a), 0)); x_ = math.sin(a) * .088; z = ez + .012 + (ex - x_) * (1.0 if x_ < ex else .35); c_ = V((0, hd.y + .012, z)); r = h._all(["leather"] + [p["m"] for p in h.parts if p["m"].startswith("tex:")]).ray_cast(c_ + d * .3, -d) if i == 0 else fr.ray_cast(c_ + d * .3, -d)
    if i == 0: fr = BVHTree.FromPolygons(*(lambda ps: ([v for p in ps for v in p["v"]], [tuple(j + o for j in f) for p, o in zip(ps, [sum(len(q["v"]) for q in ps[:k]) for k in range(len(ps))]) for f in p["f"]]))([p for p in h.parts if p["m"].startswith("tex:")])); r = fr.ray_cast(c_ + d * .3, -d)
    sp.append((r[0] if r[0] else c_ + d * .1) + d * .004)
hair = h._all(["fur"])
for i, p in enumerate(sp):   # (over the hair, not through it)
    c_ = V((0, hd.y + .012, p.z)); d = (p - c_).normalized(); r = hair.ray_cast(c_ + d * .16, -d, .16)
    if r[0] and (r[0] - c_).length > (p - c_).length - .004: sp[i] = r[0] + d * .003
sp = [(sp[i - 1] + sp[i] * 2 + sp[(i + 1) % 30]) * .25 for i in range(30)]
h.tube(sp, .0045, "leather", "Head", DARK, closed=True, seg=6, flat=.5, up=lambda p: V((p.x, p.y - hd.y, 0)))
# what the cavern gave him: three red caps on the back of the iron shoulder
for (x, y, z), r, tl in (((.190, .165, 1.590), .062, (.10, .42, 1)), ((.262, .200, 1.560), .044, (.35, .55, 1)), ((.140, .205, 1.545), .036, (-.2, .7, 1))):
    a = V(tl).normalized(); p = V((x, y, z)); W = {C: .5, "clavicle_l": .5}; h.lathe([(r * .30, -r * 1.3), (r * .24, -r * .3), (r * .26, r * .25)], aim(p, a), "bone", W, 12, hexc("cdbfa4"))
    h.lathe([(r * .24, r * .02), (r * .80, -r * .02), (r * 1.0, r * .02), (r * 1.02, r * .13), (r * .90, r * .40), (r * .62, r * .66), (r * .30, r * .80), (.001, r * .84)], aim(p, a), "cap", W, 24, hexc("8e2417"))
    for k in range(7): b = k * 2.4 + x * 40; q_ = .34 + .5 * (k % 3) / 3; M_ = aim(p, a); h.rivets([M_ @ V((math.cos(b) * r * q_ * 1.05, math.sin(b) * r * q_ * 1.05, r * (.84 - .62 * q_ * q_)))], r * .10, "bone", W)
# at the belt: a coin purse, a flask, a sheathed knife
h.lathe([(.03, 0), (.056, .012), (.062, .05), (.05, .085), (.03, .10), (.038, .115)], T((-.262, -.135, .875)), "leather", {"pelvis": .7, "thigh_r": .3}, 14, TAN, 0, (1, .75))
h.tube([(.300, .02, 1.0), (.312, .05, .90), (.318, .075, .80), (.316, .09, .74)], [.022, .022, .018, .008], "leather", {"pelvis": .6, "thigh_l": .4}, DARK, seg=8, flat=.55, up=(1, 0, 0)); h.tube([(.298, .015, 1.005), (.290, -.01, 1.09)], .012, "wood", {"pelvis": .8, "thigh_l": .2}, (1, 1, 1), seg=8); h.lathe([(.018, -.004), (.022, .004), (.012, .014)], aim((.290, -.012, 1.092), (-.1, -.3, 1)), "brass", {"pelvis": .8, "thigh_l": .2}, 10)
h.make(2048, 56000)
