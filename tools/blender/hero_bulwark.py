"""Bulwark: a walking gate. A globe of a breastplate, hoops of steel under it, shoulders like domes, a crested helm."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("bulwark", "Superhero_Male", "rot/Bulwark"); B = h.b
STEEL = hexc("868e9b"); DSTEEL = hexc("5a626f"); BLUE = hexc("2c4a86"); NAVY = hexc("232b3d"); DARK = hexc("33281f"); BROWN = hexc("664630"); GOLD = hexc("c08a34"); GLOW = (.45, .75, 1.0)
def move(p, w):
    s = 1 if p.x > 0 else -1; q = p.copy(); a = of(w, "upperarm", "lowerarm"); t = of(w, "thigh", "calf"); b = of(w, "spine", "pelvis", "clavicle")
    if a > .01 and abs(p.x) > .19: q = p.lerp(radial(p, B[side("upperarm", s)], B[side("hand", s)], 1 + .45 * bump(abs(p.x), .33, .13) + .42 * bump(abs(p.x), .54, .09)), a)
    if t > .01: q = q.lerp(radial(q, B[side("thigh", s)], B[side("foot", s)], 1 + .20 * bump(p.z, .75, .2) + .18 * bump(p.z, .36, .12)), t)
    if b > .01: q = q.lerp(V((q.x * 1.18, .02 + (q.y - .02) * 1.22, q.z)), b * sstep(.9, 1.05, p.z))
    return q
C = "spine_03"; meat = [((0, -.055, 1.165), (.275, .235, .205), None, {"spine_01": .4, "spine_02": .6}), ((0, -.02, 1.03), (.225, .175, .11), None, {"pelvis": .6, "spine_01": .4}), ((0, 0, 1.35), (.27, .19, .17), None, {"spine_02": .3, C: .7})]
for s in (1, -1): meat += [((s * .265, .06, 1.470), (.095, .095, .095), None, {side("upperarm", s): .6, side("clavicle", s): .4}), ((s * .118, -.035, .055), (.068, .155, .06), None, {side("foot", s): .5, side("ball", s): .5}), ((s * .116, .07, .08), (.062, .08, .085), None, side("foot", s))]
h.grow(move, meat, .0115)
h.flesh_from(lambda c, m: c.z > 1.50 and abs(c.x) < .2 and any(k in m for k in ("Superhero", "Hair", "Eye")), lambda m: "eye" if "Eye" in m else "face", hair=hexc("6b4a30")); h.hands(.69, "leather", DARK, .005)
trousers(h, NAVY, .40, 1.04)
boots(h, .46, STEEL, DARK, toe=None, straps=(.17, .30), cuff=.008, band=BROWN, mat="steel")
for s in (1, -1):
    f = side("foot", s); k = lambda c, s=s: c.x * s > 0 and c.z < .2
    for i, y in enumerate((-.10, -.055, -.01)): h.coat([((0, y - .05, 0), V((0, -1, -.3))), ((0, y + .012, 0), V((0, 1, .35))), ((0, 0, .04), DN)], .026 - .002 * i, "steel", tint=STEEL, keep=k, smooth=5, share=.5, w=side("ball", s) if y < -.05 else f, rim=(.004, "brass"))
    r = h._all(half=s).ray_cast(V((s * .114, -.5, .53)), V((0, 1, 0))); h.dome(r[0] + V((0, .055, 0)), (0, -1, .15), (s, 0, 0), (.086, .076, .092), "steel", side("calf", s), (1.25, 1.35), 1, .4, .012, STEEL, (.006, "brass"), nu=12, nv=5, ridge=.08)
    # cuisses
    h.coat([((0, 0, .60), DN), ((0, 0, .86), UP), ((s * .02, 0, 0), -X(s)), ((0, .085, 0), V((0, 1, 0)))], .024, "steel", tint=STEEL, keep=lambda c, s=s: c.x * s > .0 and abs(c.x) < .3, smooth=8, taut=4, share=.35, w=side("thigh", s), rim=(.006, "brass"))
    # arms: padding, plates above and below the elbow, an elbow cup
    h.coat([((s * .20, 0, 0), -X(s)), ((s * .60, 0, 0), X(s))], .008, "quilt", tint=NAVY, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=3, share=.25)
    h.coat([((s * .30, 0, 0), -X(s)), ((s * .425, 0, 0), X(s))], .022, "steel", tint=STEEL, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=6, taut=4, share=.4, w=side("upperarm", s), rim=(.006, "brass"))
    h.dome((s * .463, .085, 1.456), (0, 1, .25), (s, 0, 0), (.075, .072, .085), "steel", side("lowerarm", s), (1.25, 1.35), 0, 1, .011, STEEL, (.006, "brass"), nu=12, nv=5, ridge=.1)
bracers(h, .515, .69, STEEL, DARK, mat="steel", straps=(.5,), flare=.022, off=.012, rim=(.007, "brass"))
# the breastplate, a globe with a ridge down its front; blue enamel with a gem in the middle
ridge = lambda p, n: .010 * bump(p.x, 0, .022) * (n.y < 0) + .004 * bump(abs(p.x), .13, .008) * (n.y < 0)
h.coat([((.235, 0, 1.36), V((1, 0, .2))), ((-.235, 0, 1.36), V((-1, 0, .2))), ((0, 0, 1.135), V((0, .12, -1))), ((0, 0, 1.475), UP)], .036, "steel", tint=STEEL, smooth=8, taut=22, share=.55, rim=(.011, "brass"), hem=.02, fold=ridge)
# hoops under it, each lapping over the next, and a belt
t = h._all()
for i in range(4): h.belt(1.125 - i * .042, .058, "steel", .009, STEEL if i % 2 == 0 else DSTEEL, tilt=.012, tree=h.under.tree, lift=.017, n=48, w=h.under)
t = h._all(); h.belt(.985, .052, "leather", .014, BROWN, tree=t, tilt=.012); r = h._all().ray_cast(V((0, -.7, .975)), V((0, 1, 0)))[0]; h.buckle(r, (0, -1, 0), (1, 0, 0), (.055, .046), w="pelvis", kind="round", mat="steel", tint=STEEL); h.buckle(r + V((0, -.006, 0)), (0, -1, 0), (1, 0, 0), (.062, .053), w="pelvis", kind="ring")
g = t.ray_cast(V((0, -.8, 1.30)), V((0, 1, 0))); p, n = g[0], g[1]
h.lathe([(.075, -.004), (.078, .006), (.066, .013), (.060, .010)], aim(p, n), "brass", C, 28); h.lathe([(.062, 0), (.060, .010), (.030, .016), (.001, .018)], aim(p, n), "cap", C, 24, BLUE); a, b = ico(.027, 2, (1, 1, .7)); m = aim(p + n * .016, n); h.add([m @ v for v in a], b, "glow", C, GLOW)
for i in range(8): a = TAU * i / 8; q = m @ V((math.cos(a) * .069, math.sin(a) * .069, -.004)); h.rivets([q], .0065, "steel", C, STEEL)
# tassets on the hips, a tabard before and behind
for s in (1, -1):
    for j, a0 in enumerate((.72, 1.36, 2.0)):
        for i in range(3):
            def fn(u, v, a0=a0, i=i): a = a0 + (u - .5) * .60; r = .232 + .020 * i + .030 * v - .010 * abs(u - .5) * 2; return (s * math.sin(a) * r * 1.03, -math.cos(a) * r * .97 + .01, .985 - i * .066 - v * .085 - .012 * (1 - abs(u - .5) * 2))
            h.sheet(fn, 6, 3, "steel", lambda u, v, p: legw(p, .9), .010, STEEL if i != 1 else DSTEEL, rim=(.005, "brass"), sides="uUV")
for y, l in ((-1, .47), (1, .52)):
    def fn(u, v): x = (u - .5) * 2; return (x * (.100 + .025 * v), y * (.225 + .05 * v + .008 * math.sin(x * 7 + v * 2) * v), .97 - v * l - .045 * v * (1 - abs(x)))
    h.sheet(fn, 14, 12, "cloth", lambda u, v, p: legw(p, .6), .009, lambda u, v: BLUE if v < .86 else GOLD, rim=(.006, "cloth", GOLD), sides="uUV"); q = V(fn(.5, .5)); star(h, q + V((0, y * .010, 0)), (0, y, .1), .052, "brass", lambda p: legw(p, .6), (1, 1, 1), .004, 4, .35)
# gorget, domed shoulders with a raised guard
h.lathe([(.155, -.075), (.140, -.045), (.118, -.012), (.112, .030), (.120, .040), (.114, .044), (.104, .030)], T((0, .035, 1.535)), "steel", {C: .75, "neck_01": .25}, 26, STEEL, 0, (1.0, .98)); h.tube([V((math.cos(TAU * i / 26) * .118, .035 + math.sin(TAU * i / 26) * .116, 1.577)) for i in range(26)], .0065, "brass", {C: .75, "neck_01": .25}, closed=True, seg=6)
for s in (1, -1):
    w = {side("clavicle", s): .55, side("upperarm", s): .45}; o = V((s * .55, -.04, .83)).normalized(); c = V((s * .272, .055, 1.468)); h.dome(c, o, (0, -1, 0), (.175, .165, .185), "steel", w, (1.35, 1.45), 3, .8, .014, STEEL, (.0085, "brass"), .03, 18, 6, .05)
    h.lathe([(.050, 0), (.050, .010), (.036, .016), (.012, .030), (.001, .032)], aim(c + o * .172, o), "brass", w, 16); a, b = ico(.018, 2, (1, 1, .8)); m = aim(c + o * .196, o); h.add([m @ v for v in a], b, "glow", w, GLOW)
# the helm: cheeks, brow, a crest of blue horsehair
z = B["Head"].z + .075; L = h.lump([((0, .022, z + .022), (.112, .134, .142), None), ((0, .035, z - .07), (.105, .118, .10), None)], .009, 8)
h.coat([((0, 0, z - .125), DN)], .008, "steel", w="Head", tint=STEEL, src=L, keep=lambda c: not (c.y < .03 and (abs(c.x) < .066 and c.z < z + .050 or abs(c.x) < .018 and c.z < z + .02)), smooth=4, share=.5, rim=(.0075, "brass"), stay=False, inside=(.02, .02, .025), hem=.012)
h.tube([L.tree.ray_cast(V((math.sin(a) * .4, .022 - math.cos(a) * .4, z + .072)), V((-math.sin(a), math.cos(a), 0)))[0] + V((math.sin(a), -math.cos(a), 0)) * .012 for a in [TAU * i / 30 for i in range(30)]], .011, "brass", "Head", closed=True, seg=6)
cr = []
for i in range(17):
    a = lerp(-.95, 1.75, i / 16); d = V((0, math.sin(a), math.cos(a))); g = L.tree.ray_cast(V((0, .022, z + .02)) + d * .5, -d)
    if g[0]: cr.append((g[0], d))
h.tube([p + d * .016 for p, d in cr], .014, "brass", "Head", seg=7); rr = random.Random(3)
for p, d in cr:
    for x in (-.012, 0, .012): h.lock(p + d * .02 + V((x, 0, 0)), d + V((x * 6, .25, rr.uniform(-.05, .1))), .115 * rr.uniform(.85, 1.1), .016, "fur", "Head", rr.choice([BLUE, hexc("3a62a8"), hexc("223a6c")]), (x * 3, .45, -.12), .7, (1, 0, 0), n=5, seg=5)
h.make(2048, 54000)
