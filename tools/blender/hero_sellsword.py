"""Sellsword: an old mercenary built like a barrel. Bare arms, a fighter's girdle, one great steel shoulder, fur."""
import os, sys
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("sellsword", "Superhero_Male", "rot/Sellsword"); B = h.b
RUST = hexc("8c4327"); DARK = hexc("49362c"); BROWN = hexc("75492e"); TAN = hexc("a0764b"); STEEL = hexc("8a919c"); FUR = [hexc("7d6650"), hexc("a08a70"), hexc("5e4a3b"), hexc("8c7660")]; CREAM = hexc("c4b293"); GOLD = hexc("c98a2e")
skin = skin_tone(h)
def move(p, w):
    s = 1 if p.x > 0 else -1; q = p.copy(); L = lambda n: B[side(n, s)]
    up, lo, ha = of(w, "upperarm"), of(w, "lowerarm"), of(w, "hand", "thumb", "index", "middle", "ring", "pinky")
    if up + lo > 0.01 and abs(p.x) > 0.19:
        k = 1 + 0.52 * bump(abs(p.x), 0.33, 0.13) + 0.50 * bump(abs(p.x), 0.535, 0.09) + 0.16 * bump(abs(p.x), 0.66, 0.06); q = p.lerp(radial(p, L("upperarm"), L("hand"), k), min(1, up + lo))
    th, ca = of(w, "thigh"), of(w, "calf")
    if th + ca > 0.01: q = q.lerp(radial(q, L("thigh"), L("foot"), 1 + 0.24 * bump(p.z, 0.75, 0.2) + 0.20 * bump(p.z, 0.36, 0.12)), min(1, th + ca))
    bo = of(w, "spine", "pelvis", "clavicle")
    if bo > 0.01: q = q.lerp(V((q.x * 1.18, 0.02 + (q.y - 0.02) * 1.22, q.z)), bo * sstep(0.9, 1.05, p.z))
    return q
C = "spine_03"; meat = [((0, -0.055, 1.135), (0.255, 0.225, 0.20), None, {"spine_01": .55, "spine_02": .45}), ((0, -0.035, 1.03), (0.225, 0.185, 0.11), None, {"pelvis": .6, "spine_01": .4}), ((0, 0.0, 1.33), (0.255, 0.175, 0.17), None, {"spine_02": .35, C: .65}), ((0, 0.03, 1.575), (0.085, 0.085, 0.10), None, "neck_01")]
for s in (1, -1):
    c, u, l = side("clavicle", s), side("upperarm", s), side("lowerarm", s)
    meat += [((s * .115, -.115, 1.365), (.125, .075, .085), (0, 0, s * .25), {C: .8, c: .2}), ((s * .13, .05, 1.525), (.135, .07, .055), (0, s * .38, 0), {C: .5, c: .5}), ((s * .265, .06, 1.475), (.095, .098, .098), None, {u: .6, c: .4}),
             ((s * .20, .09, 1.29), (.09, .09, .15), None, C), ((s * .36, .035, 1.475), (.085, .06, .055), None, u), ((s * .36, .10, 1.445), (.09, .055, .06), None, u), ((s * .53, .055, 1.465), (.085, .062, .06), None, l),
             ((s * .118, -.035, .05), (.066, .155, .058), None, {side("foot", s): .5, side("ball", s): .5}), ((s * .116, .07, .075), (.06, .08, .08), None, side("foot", s))]
h.grow(move, meat, 0.0115)
up, dn = V((0, 0, 1)), V((0, 0, -1)); X = lambda s: V((s, 0, 0))
nz = lambda p, f, o=0.0: noise.noise(p * f + V((o, o * 2, -o)))
# skin: the arms, the neck
h.flesh_from(lambda c, m: (c.z > 1.535 and abs(c.x) < 0.2 and "outfit" not in m and "fungus" not in m) or (abs(c.x) > 0.695 and "outfit" not in m and "fungus" not in m), lambda m: "eye" if "Eye" in m else "face")
for p in h.parts:
    if p["m"] == "fur": p["c"] = [hexc("b9b4ab")] * len(p["v"])
for s in (1, -1): h.coat([((s * .215, 0, 0), -X(s)), ((s * .715, 0, 0), X(s))], 0.0, "flesh", tint=skin, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, hem=0, smooth=1, share=.20)
h.coat([((0, 0, 1.40), dn), ((0, 0, 1.60), up)], 0.0, "flesh", tint=skin, keep=lambda c: abs(c.x) < .24, hem=0, smooth=2, share=.2)
# trousers, with folds over the boots and behind the knee
fold = lambda p, n: 0.010 * max(0, nz(V((p.x * .6, p.y * .6, p.z * 1.0)), 15)) * (bump(p.z, .52, .10) + .5 * bump(p.z, .92, .08)) + .006 * nz(p, 7)
h.coat([((0, 0, .36), dn), ((0, 0, 1.06), up)], lambda p: .012 + .020 * bump(p.z, .50, .06), "cloth", tint=DARK, keep=lambda c: abs(c.x) < .4, smooth=5, share=.22, fold=fold)
# boots
for s in (1, -1):
    k = lambda c, s=s: c.x * s > 0 and c.z < .6
    h.coat([((0, 0, .425), up)], lambda p: .014 + .018 * sstep(.36, .43, p.z), "leather", tint=BROWN, keep=k, smooth=9, share=.34, rim=(.011, "leather", DARK), fold=lambda p, n: .005 * nz(V((p.x, p.y, p.z * 2.2)), 13) * bump(p.z, .15, .09))
    h.coat([((0, 0, .035), up)], .024, "leather", tint=hexc("241a16"), keep=k, smooth=9, share=.3, hem=.02)
    h.coat([((0, -.085, 0), V((0, 1, .35))), ((0, 0, .03), dn)], .021, "steel", tint=STEEL, keep=k, smooth=8, share=.4, w=side("ball", s), rim=(.006, "brass"))
    for z in (.18, .255, .33): h.hoop(side("calf", s), (B["calf_l"].z - z) / (B["calf_l"].z - B["foot_l"].z), .030, "leather", .007, DARK, n=22)
    for z in (.18, .255, .33): h.buckle((s * (.114 + .085), .06, z), (s, -.2, 0), (0, 1, 0), (.02, .02), w=side("calf", s))
    kn = V((s * .116, -.034, .525)); h.dome(kn + V((0, .02, 0)), (0, -1, .25), (s, 0, 0), (.086, .075, .080), "steel", side("calf", s), (1.2, 1.3), 1, .4, .010, STEEL, (.006, "brass"), nu=12, nv=5)
# padded jerkin, open down the front, over a cream shirt
h.coat([((.225, 0, 0), X(1)), ((-.225, 0, 0), X(-1)), ((0, 0, 1.0), dn), ((0, 0, 1.485), up)], .006, "cloth", tint=CREAM, smooth=5, share=.25, fold=lambda p, n: .004 * nz(p, 11))

h.coat([((.245, 0, 0), X(1)), ((-.245, 0, 0), X(-1)), ((0, 0, 1.0), dn), ((0, 0, 1.50), up), ], .020, "quilt", tint=RUST, smooth=5, taut=14, share=.3, rim=(.011, "leather", DARK),
       keep=lambda c: not (c.y < 0 and abs(c.x) < .028 + max(0, c.z - 1.30) * .75), stay=False)
# a strap over the chest, under the girdle; the girdle: broad, ribbed; and the belt
t = h._all()
h.strap([(.17, -.02, 1.55), (.12, -.17, 1.42), (-.02, -.26, 1.29), (-.14, -.26, 1.19), (-.20, -.2, 1.12)], .046, "leather", .008, None, DARK, 34, tree=t)
h.strap([(.17, .08, 1.55), (.10, .20, 1.42), (-.04, .23, 1.27), (-.15, .22, 1.17), (-.21, .15, 1.10)], .046, "leather", .008, None, DARK, 34, tree=t); q = h._all().ray_cast(V((.06, -.7, 1.35)), V((0, 1, 0))); h.buckle(q[0], q[1], (-.8, 0, -.6), (.036, .03), w=C)
h.coat([((0, 0, .985), dn), ((0, 0, 1.205), up)], .030, "leather", tint=BROWN, keep=lambda c: abs(c.x) < .36, smooth=9, taut=6, share=.4, rim=(.012, "brass"), hem=.02)
t = h._all()
for i in range(5):
    a = (i - 2) * .52; h.strap([(math.sin(a) * .36, -math.cos(a) * .36, z) for z in (1.0, 1.06, 1.12, 1.19)], .034, "leather", .010, None, DARK, 10, tree=t)
h.belt(1.055, .072, "leather", .016, DARK, (0, .0), .012, 0, tree=t); bp = h._all().ray_cast(V((0, -.6, 1.045)), V((0, 1, 0)))[0]
h.buckle(bp, (0, -1, 0), (1, 0, 0), (.068, .056), w={"pelvis": .4, "spine_01": .6}, kind="round", mat="steel", tint=STEEL); h.buckle(bp + V((0, -.006, 0)), (0, -1, 0), (1, 0, 0), (.076, .064), w={"pelvis": .4, "spine_01": .6}, kind="ring")
t = h._all()
for i in range(9):
    a = .42 + i * .13
    for s in (1, -1):
        r = t.ray_cast(V((math.sin(a) * s * .7, -math.cos(a) * .7, 1.055 + .012 * math.cos(a) * -1)), V((-math.sin(a) * s, math.cos(a), 0)))[0]
        if r and i % 2 == 0: h.rivets([r], .008, "brass", {"pelvis": .4, "spine_01": .6})
# skirts of leather at the hips, cloth in front and behind
def leg(p, k=.75): s = 1 if p.x > 0 else -1; f = sstep(1.0, .72, p.z) * k; m = sstep(.0, .09, abs(p.x)); return {"pelvis": 1 - f, side("thigh", s): f * (.5 + .5 * m), side("thigh", -s): f * .5 * (1 - m)}
for s in (1, -1):
    for j, a0 in enumerate((.55, 1.15, 1.75, 2.35)):
        def fn(u, v, a0=a0, j=j): a = a0 + (u - .5) * .60; r = .235 + .055 * v - .012 * abs(u - .5) * 2; return (s * math.sin(a) * r * 1.02, -math.cos(a) * r * .95 + .01, 1.035 - v * (.25 - .035 * (1 - (2 * u - 1) ** 2) * -1))
        h.sheet(fn, 7, 6, "leather", lambda u, v, p: leg(p, .9), .014, BROWN if j % 2 else DARK, rim=(.007, "brass"), sides="uUV")
        h.rivets([V(fn(.5, v)) + V((fn(.5, v)[0], fn(.5, v)[1], 0)).normalized() * .009 for v in (.35, .8)], .010, "brass", leg)
for y, l in ((-1, .46), (1, .52)):
    def fn(u, v): x = (u - .5) * 2; w_ = .105 + .02 * v; return (x * w_, y * (.215 + .05 * v + .010 * math.sin(x * 7 + v * 2) * v), 1.03 - v * l - .055 * v * (1 - abs(x)))
    h.sheet(fn, 14, 12, "cloth", lambda u, v, p: leg(p, .6), .008, lambda u, v: RUST if v < .87 else hexc("d9922e"), rim=(.005, "cloth", hexc("d9922e")), sides="uUV")
# straps to the shoulder plate, and the plate: three lames, brass edges, a boss
SH = {"clavicle_l": .55, "upperarm_l": .45}
h.dome((.265, .055, 1.475), (.52, -.05, .85), (0, -1, 0), (.165, .150, .175), "steel", SH, (1.35, 1.45), 3, .75, .014, STEEL, (.009, "brass"), .03, 18, 6, .05)
h.lathe([(.045, 0), (.043, .012), (.026, .026), (.012, .055), (.001, .075)], aim(V((.265, .055, 1.475)) + V((.52, -.05, .85)).normalized() * .150, (.52, -.05, .85)), "brass", SH, 14)
# a leather cap on the other shoulder
h.dome((-.262, .055, 1.472), (-.5, -.05, .85), (0, -1, 0), (.135, .122, .15), "leather", {"clavicle_r": .5, "upperarm_r": .5}, (1.3, 1.4), 2, .7, .013, BROWN, (.007, "leather", DARK), .02, 14, 5)
# fur round the neck, falling over the shoulders
pts = []; tr = h.under.tree; q = random.Random(4)
for ring_, (rx, ry) in enumerate(((.105, .10), (.13, .12), (.155, .14), (.18, .157), (.205, .172))):
    for i in range(24 + ring_ * 6):
        a = TAU * (i + q.random() * .6) / (24 + ring_ * 6)
        if ring_ > 3 and math.cos(a) > .85: continue
        p = V((math.sin(a) * rx, .025 - math.cos(a) * ry, 1.585)); r = tr.ray_cast(p, dn)
        if r[0] and r[0].z > 1.30: pts.append(r[0] + r[1] * .018)
def out(p): d = V((p.x, p.y - .03, 0)).normalized(); return d + V((0, 0, .45))
h.tuft(pts, .085, .024, out, "fur", None, FUR[0], .38, 3, (0, 0, -.95), .3, FUR, flat=.6, n=4, seg=5)
h.tuft([h.under.tree.find_nearest(V((s * x, y, z)))[0] + V((0, 0, .012)) for s in (1, -1) for x, y, z in ((.12, .02, 1.57), (.12, .07, 1.57), (.10, .11, 1.57), (.05, .13, 1.55), (.0, .14, 1.55), (.13, -.03, 1.54))], .08, .028, out, "fur", None, FUR[0], .3, 8, (0, 0, -.6), .3, FUR, flat=.6, n=4, seg=5)
# bracers: leather, a steel splint, straps; wrapped wrists
for s in (1, -1):
    l = side("lowerarm", s); k = lambda c, s=s: c.x * s > .3
    h.coat([((s * .515, 0, 0), -X(s)), ((s * .695, 0, 0), X(s))], lambda p, s=s: .010 + .010 * sstep(.56, .515, p.x * s), "leather", tint=DARK, keep=k, smooth=5, share=.4, rim=(.008, "leather", BROWN), hem=.014)
    for x in (.05, .5, .85): h.hoop(l, lerp(.27, .93, x), .026, "leather", .007, BROWN, n=22)
    for a in (-.75, 0, .75):
        def fn(u, v, a=a): x = lerp(.527, .682, v); r = lerp(.082, .058, v); b = a + (u - .5) * .55; return (s * x, .066 - s * 0 - math.sin(b) * r, 1.458 + math.cos(b) * r + .004)
        h.sheet(fn, 5, 6, "steel", l, .010, STEEL, rim=(.004, "brass"))
    h.coat([((s * .690, 0, 0), -X(s)), ((s * .735, 0, 0), X(s))], .010, "cloth", tint=CREAM, keep=k, smooth=3, share=.5, w={side("hand", s): .7, l: .3}, hem=.006)
# what hangs on the belt: a pouch, a flask
h.lathe([(.03, 0), (.056, .012), (.062, .05), (.05, .085), (.03, .10), (.038, .115)], T((-.235, -.125, .935)), "leather", {"pelvis": .75, "thigh_r": .25}, 14, TAN, 0, (1, .75))
h.lathe([(.02, 0), (.05, .01), (.058, .05), (.046, .085), (.02, .105), (.018, .13), (.024, .134), (.022, .145)], T((-.275, -.02, .92)), "brass", {"pelvis": .75, "thigh_r": .25}, 14, (1, 1, 1), 0, (.6, 1))
h.make(2048)
