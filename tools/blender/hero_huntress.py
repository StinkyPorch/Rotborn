"""Huntress: raised by the wood. Antlers, a mantle of leaves, bark on one shoulder, a bandolier of knives."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("huntress", "Superhero_Female", "rot/Huntress"); B = h.b
MOSS = hexc("3c4c26"); LEAF = [hexc("40591c"), hexc("587327"), hexc("32491b"), hexc("6f7f2c")]; BARK = hexc("5b412d"); BROWN = hexc("6b452c"); DARK = hexc("3a291f"); OLIVE = hexc("39402b"); STEEL = hexc("8a919c"); RED = hexc("7a2f18"); TAN = hexc("a07a4c")
h.grow(lambda p, w: p, shoes(0, .92), .0115)
h.flesh_from(lambda c, m: c.z > 1.45 and abs(c.x) < .085 and any(k in m for k in ("Superhero", "Hair", "Eye")), lambda m: "eye" if "Eye" in m else "face", hair=RED); h.hands(.635, "leather", DARK)
fringe(h, RED, 11, .022, .058, .060, .168)
for s in (1, -1):   # two braids over the shoulders
    for k in range(9): h.lathe([(.004, -.016), (.017 - .0008 * k, 0), (.004, .018)], aim((s * (.082 + .006 * math.sin(k)), -.075 - .010 * k + .0009 * k * k, 1.515 - .024 * k), (s * (.4 if k % 2 else -.4), -.1, -1)), "fur", {"Head": max(0, .7 - k * .14), "spine_03": min(1, .3 + k * .14)}, 7, RED if k % 2 else hexc("8d3a20"), .7)
    h.lock((s * .085, -.148, 1.30), (0, -.1, -1), .05, .012, "fur", "spine_03", RED)
trousers(h, OLIVE, .43, 1.04); boots(h, .47, BROWN, DARK, straps=(.18, .26, .34), knee=("wood", (1.6, 1.5, 1.3), "leather"), cuff=.014)
for s in (1, -1): h.coat([((s * .13, 0, 0), -X(s)), ((s * .50, 0, 0), X(s))], .008, "cloth", tint=OLIVE, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=4, share=.25, fold=lambda p, n: .005 * nz(V((p.x * 2.2, p.y, p.z)), 13))
h.coat([((.17, 0, 0), X(1)), ((-.17, 0, 0), X(-1)), ((0, 0, .98), DN), ((0, 0, 1.485), UP)], .012, "cloth", tint=MOSS, smooth=4, share=.3, rim=(.006, "leather", DARK))
h.coat([((.16, 0, 0), X(1)), ((-.16, 0, 0), X(-1)), ((0, 0, 1.03), DN), ((0, 0, 1.30), V((0, .3, 1)))], .022, "leather", tint=BROWN, keep=lambda c: abs(c.x) < .3, smooth=7, taut=5, share=.4, rim=(.006, "leather", DARK), hem=.012)
t = h._all(); q = [t.ray_cast(V((x, -.6, z)), V((0, 1, 0))) for z in (1.08, 1.125, 1.17, 1.215) for x in (-.022, .022)]
for i in range(0, 6, 2): h.tube([q[i][0] + V((0, -.004, 0)), q[i + 3][0] + V((0, -.004, 0))], .0032, "cloth", "spine_02", TAN, seg=5); h.tube([q[i + 1][0] + V((0, -.005, 0)), q[i + 2][0] + V((0, -.005, 0))], .0032, "cloth", "spine_02", TAN, seg=5)
h.belt(1.005, .046, "leather", .011, DARK, tree=t, roll=.01); r = h._all().ray_cast(V((0, -.6, 1.005)), V((0, 1, 0))); h.buckle(r[0], (0, -1, 0), (1, 0, 0), (.028, .025), w="pelvis")
# leaves at the hips and in a mantle, big ones below, small ones above
def leaf(p, d, n, l, wd, w, tint, curl=.25):
    d = V(d).normalized(); n = V(n); n = (n - d * n.dot(d)).normalized(); x = d.cross(n)
    h.sheet(lambda u, v: V(p) + d * l * v + x * (u - .5) * 2 * wd * (math.sin(math.pi * min(1, v * .86 + .12)) ** .8 * (1 - .15 * abs(math.sin(v * 16)))) + n * (l * curl * v * v * (-1) + .30 * wd * abs(u - .5) * 2 + .004), 4, 6, "leaf", w, .003, tint, lambda u, v: v)
rr = random.Random(6)
for lay, (z, l, r_) in enumerate(((1.0, .17, .0), (1.015, .12, .012))):
    for i in range(18):
        a = TAU * (i + .5 * lay + rr.uniform(-.2, .2)) / 18
        if abs(math.sin(a)) < .22 and math.cos(a) > 0: continue
        d = V((math.sin(a), -math.cos(a), 0)); g = t.ray_cast(V((0, 0.02, z)) + d * .5, -d)
        if g[0]: leaf(g[0] + d * (.012 + r_), V((0, 0, -1)) + d * .42, d, l * rr.uniform(.85, 1.2), .036, lambda u, v, p: legw(p), rr.choice(LEAF), .1)
mantle(h, MOSS, DARK, .165, 1.37, .16, .022, top=1.49); t = h._all()
for lay, (rad, zc, l, n) in enumerate(((.215, 1.42, .105, 24), (.165, 1.455, .095, 22), (.118, 1.485, .080, 18))):
    for i in range(n):
        a = TAU * (i + .5 * (lay % 2)) / n; d = V((math.sin(a), -math.cos(a) * .72, 0)); c = V((0, .03, 0)) + d * rad; g = t.ray_cast(V((c.x, c.y, 1.60)), DN)
        if not g[0] or g[0].z < 1.25 or c.x > .115 and abs(d.y) < .62: continue
        p = g[0]; s = 1 if p.x > 0 else -1; k = sstep(.09, .24, abs(p.x)); leaf(p + g[1] * .008, d + V((0, 0, -.55 - .6 * lay * .3)), g[1], l * rr.uniform(.9, 1.2), .029, {"spine_03": 1 - k * .7, side("clavicle", s): k * .4, side("upperarm", s): k * .3}, rr.choice(LEAF), .42)
hood(h, MOSS, LEAF[1], .05)
for s in (1, -1):   # antlers
    b = V((s * .055, .0, 1.725)); m = [b, b + V((s * .035, .02, .09)), b + V((s * .085, .03, .19)), b + V((s * .10, .0, .30)), b + V((s * .075, -.03, .40))]; horn(h, m, .0165, "bone", "Head", (.92, .88, .80)); h.lathe([(.026, -.01), (.028, .0), (.018, .014)], aim(b + V((0, 0, .012)), (s * .3, .1, 1)), "bone", "Head", 10, (.6, .5, .4))
    for at, d in ((.28, (s * .1, -.13, .05)), (.52, (s * .13, .02, .08)), (.75, (s * .02, -.09, .09))): q = spline(m, 20)[int(at * 20)]; e = V(d); horn(h, [q, q + e * .5 + V((0, 0, .004)), q + e + V((0, 0, .035))], .010, "bone", "Head", (.92, .88, .80))
# bark on the left shoulder, a small leather cap on the right
h.dome((.165, .052, 1.425), (.6, -.03, .85), (0, -1, 0), (.105, .098, .125), "wood", {"clavicle_l": .4, "upperarm_l": .6}, (1.2, 1.4), 2, .8, .012, (1.7, 1.6, 1.4), None, .08, 14, 5, .06)
bracers(h, .44, .628, BROWN, DARK, plates=("wood", (1.6, 1.5, 1.3), "leather"))
# the bandolier with its knives
t = h._all(); h.strap([(.115, -.03, 1.46), (.07, -.15, 1.36), (-.03, -.17, 1.22), (-.12, -.10, 1.07), (-.155, -.01, 1.01)], .046, "leather", .009, None, DARK, 32, tree=t); h.strap([(.115, .06, 1.46), (.05, .14, 1.36), (-.04, .12, 1.20), (-.12, .10, 1.07), (-.155, .03, 1.01)], .046, "leather", .009, None, DARK, 32, tree=t); t = h._all()
for i in range(5):
    f = i / 4; g = t.ray_cast(V((lerp(.045, -.085, f), -.6, lerp(1.315, 1.125, f))), V((0, 1, 0))); d = V((-.55, 0, -.85)).normalized(); d = (d - g[1] * d.dot(g[1])).normalized(); p = g[0] + g[1] * .008; x = d.cross(g[1]); w = "spine_03" if f < .4 else "spine_02"
    h.plate([p + x * .010, p + d * .045 + x * .012, p + d * .075, p + d * .045 - x * .012, p - x * .010], g[1], .004, "leather", w, BROWN); h.tube([p, p - d * .042], .0065, "wood", w, seg=6); h.lathe([(.003, -.004), (.009, 0), (.003, .005)], aim(p - d * .045, d), "steel", w, 8, STEEL)
h.make(2048, 50000)
