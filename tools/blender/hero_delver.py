"""Delver: a scout of the deep. Hood, scarf, a long split coat, a quiver, a lantern and too much rope."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("delver", "Superhero_Male", "rot/Delver"); B = h.b
TEAL = hexc("2b5a58"); TEAL_L = hexc("5f9c90"); SLATE = hexc("2c343d"); BROWN = hexc("6d4730"); DARK = hexc("3d2d25"); TAN = hexc("a37a4e"); STEEL = hexc("8a919c"); GLOW = (.35, 1.0, .92); CREAM = hexc("b9ab8e")
def move(p, w):
    s = 1 if p.x > 0 else -1; q = p.copy(); a = of(w, "upperarm", "lowerarm"); t = of(w, "thigh", "calf")
    if a > .01 and abs(p.x) > .2: q = q.lerp(radial(p, B[side("upperarm", s)], B[side("hand", s)], 1 + .12 * bump(abs(p.x), .34, .12) + .14 * bump(abs(p.x), .54, .08)), a)
    b = of(w, "spine", "clavicle")
    if b > .01: q = q.lerp(V((q.x * (1 + .06 * sstep(1.15, 1.4, p.z)), q.y * 1.04, q.z)), b)
    return q
h.grow(move, shoes(), .0115)
h.flesh_from(lambda c, m: c.z > 1.52 and abs(c.x) < .10 and any(k in m for k in ("Superhero", "Hair", "Eye")), lambda m: "eye" if "Eye" in m else "face", hair=hexc("5a4030")); h.hands(.70, "leather", DARK)
fringe(h, hexc("3b2a20"), z=.166)
trousers(h, SLATE, .42, 1.04)
boots(h, .46, BROWN, DARK, straps=(.18, .26, .34), knee=("leather", TAN, "brass"), cuff=.016)
# shirt sleeves, then the coat: quilted body, long tails that split over the legs
for s in (1, -1): h.coat([((s * .19, 0, 0), -X(s)), ((s * .60, 0, 0), X(s))], .009, "cloth", tint=SLATE, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=4, share=.25, fold=lambda p, n: .006 * nz(V((p.x * 2.2, p.y, p.z)), 13))
h.coat([((.225, 0, 0), X(1)), ((-.225, 0, 0), X(-1)), ((0, 0, .985), DN), ((0, 0, 1.53), UP)], .020, "quilt", tint=TEAL, smooth=4, taut=10, share=.3, rim=(.008, "leather", DARK))
for y, a0, a1, l in ((-1, .22, 1.42, .40), (1, 1.72, 2.92, .47)):
    for s in (1, -1):
        def fn(u, v, a0=a0, a1=a1): a = lerp(a0, a1, u); r = .168 + .095 * v + .010 * math.sin(u * 13) * v; return (s * math.sin(a) * r * 1.05, -math.cos(a) * r * .98 + .015, 1.045 - v * (l + .05 * math.sin(u * math.pi)))
        h.sheet(fn, 12, 11, "cloth", lambda u, v, p: legw(p, .85), .010, TEAL, rim=(.006, "leather", DARK), sides="uUV")
        h.sheet(lambda u, v: V((fn(u, .86 + v * .10)[0] * 1.03, (fn(u, .86 + v * .10)[1] - .015) * 1.03 + .015, fn(u, .86 + v * .10)[2])), 12, 2, "cloth", lambda u, v, p: legw(p, .85), .006, TEAL_L)
# leather over the chest, belts and buckles
h.coat([((.165, 0, 0), X(1)), ((-.165, 0, 0), X(-1)), ((0, 0, 1.175), DN), ((0, 0, 1.36), V((0, .25, 1)))], .029, "leather", tint=BROWN, keep=lambda c: abs(c.x) < .3, smooth=8, taut=10, share=.4, rim=(.007, "leather", DARK), hem=.016)
t = h._all(); h.belt(1.045, .056, "leather", .012, DARK, tree=t); r = h._all().ray_cast(V((0, -.6, 1.045)), V((0, 1, 0))); h.buckle(r[0], (0, -1, 0), (1, 0, 0), (.034, .030), w={"pelvis": .5, "spine_01": .5}); h.belt(1.118, .034, "leather", .010, DARK, tree=t, roll=.012); r = h._all().ray_cast(V((.03, -.6, 1.118)), V((0, 1, 0))); h.buckle(r[0], (0, -1, 0), (1, 0, 0), (.022, .021), w="spine_01")
t = h._all(); h.strap([(-.15, .02, 1.54), (-.10, -.12, 1.43), (.02, -.19, 1.28), (.13, -.13, 1.12), (.165, -.02, 1.06)], .042, "leather", .008, None, DARK, 32, tree=t); h.strap([(-.15, .06, 1.54), (-.08, .16, 1.42), (.03, .17, 1.26), (.13, .12, 1.12), (.165, .03, 1.06)], .042, "leather", .008, None, DARK, 32, tree=t)
r = h._all().ray_cast(V((-.045, -.6, 1.37)), V((0, 1, 0))); h.buckle(r[0], r[1], (.7, 0, -.7), (.030, .026), w="spine_03")
for i in range(3):   # small pouches on the strap
    p = V((.045 + i * .042, -.6, 1.255 - i * .052)); r = h._all().ray_cast(p, V((0, 1, 0)))
    if r[0]: h.lathe([(.012, 0), (.022, .006), (.023, .036), (.014, .046)], aim(r[0] - V((0, -.012, .022)) * 1 + V((0, -.02, 0)), (.0, -.15, 1)), "leather", "spine_02", 10, TAN, 0, (1, .7))
bracers(h, .505, .69, BROWN, DARK, plates=("leather", TAN, "brass"))
for s, w, k in ((1, {"clavicle_l": .5, "upperarm_l": .5}, 3), (-1, {"clavicle_r": .5, "upperarm_r": .5}, 1)):
    h.dome((s * .222, .062, 1.468), (s * .5, -.03, .87), (0, -1, 0), (.140, .128, .145), "steel" if s > 0 else "leather", w, (1.25, 1.4), k, .7, .010, STEEL if s > 0 else BROWN, (.006, "brass" if s > 0 else "leather", (1, 1, 1) if s > 0 else DARK), .02, 14, 5)
# scarf and hood
h.coat([((0, 0, 1.49), DN), ((0, 0, 1.655), V((0, -.18, 1)))], lambda p: .010 + .012 * sstep(1.60, 1.52, p.z), "cloth", tint=hexc("23303a"), keep=lambda c: abs(c.x) < .16 and c.z < 1.72, src=Skin([p for p in h._keep[0][0]], [f for f, m in zip(h._keep[0][1], h._keep[0][4]) if m and "Superhero" in m.name], h._keep[0][2]), smooth=5, share=.5, w=lambda p: (lambda k: {"Head": k, "neck_01": 1 - k})(sstep(1.53, 1.60, p.z)), rim=(.005, "cloth", hexc("23303a")), fold=lambda p, n: .008 * math.sin(p.z * 130 + p.x * 14))
hood(h, TEAL, TEAL_L, .075)
mantle(h, TEAL, TEAL_L, .165, off=.042)
# the quiver on his back, full of arrows
q = aim((-.10, .205, 1.09), (.30, .06, 1)); h.lathe([(.034, 0), (.046, .012), (.049, .10), (.052, .30), (.060, .335), (.054, .345), (.050, .30)], q, "leather", "spine_03", 16, DARK); [h.lathe([(.053, z), (.058, z + .004), (.058, z + .018), (.054, z + .022)], q, "brass", "spine_03", 16) for z in (.05, .27)]
rr = random.Random(2)
for i in range(7):
    a = i * 2.4; p = q @ V((math.cos(a) * .024 * (i > 0), math.sin(a) * .024 * (i > 0), .30)); d = (q.to_3x3() @ V((rr.uniform(-.06, .06), rr.uniform(-.06, .06), 1))).normalized(); l = rr.uniform(.13, .19); h.tube([p, p + d * l], .0042, "wood", "spine_03", seg=5)
    for k in range(3): b = Matrix.Rotation(TAU * k / 3 + i, 3, d) @ d.orthogonal().normalized(); h.plate([p + d * (l - .085), p + d * (l - .07) + b * .020, p + d * (l - .012) + b * .022, p + d * l], b.cross(d), .0016, "leaf", "spine_03", TEAL_L if i % 3 else CREAM, t=.7)
# rope on one hip, the lantern on the other
for i in range(4): h.tube([V((.205 + .012 * math.sin(i * 2.1), .02, .965 - .006 * i)) + V((.018 * (i % 2) + .006 * i, math.sin(TAU * k / 20) * (.072 + .004 * i), math.cos(TAU * k / 20) * (.078 + .004 * i))) for k in range(20)], .0095, "cloth", {"pelvis": .8, "thigh_l": .2}, TAN, closed=True, seg=6)
LA = {"pelvis": .75, "thigh_r": .25}; q = T((-.225, -.075, .855)); h.lathe([(.034, 0), (.040, .006), (.040, .016), (.030, .020)], q, "brass", LA, 12); h.lathe([(.022, .02), (.027, .04), (.027, .07), (.020, .09)], q, "glow", LA, 12, GLOW); h.lathe([(.032, .09), (.040, .094), (.036, .108), (.014, .126), (.008, .134)], q, "brass", LA, 12)
for k in range(4): a = TAU * (k + .5) / 4; h.tube([q @ V((math.cos(a) * .034, math.sin(a) * .034, .012)), q @ V((math.cos(a) * .034, math.sin(a) * .034, .098))], .0032, "brass", LA, seg=5)
h.tube([q @ V((math.cos(a) * .016, 0, .137 + math.sin(a) * .018)) for a in [TAU * k / 12 for k in range(12)]], .003, "brass", LA, closed=True, seg=5)
h.make(2048, 50000)
