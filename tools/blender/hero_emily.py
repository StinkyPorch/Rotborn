"""Starcap: a star mage in a night-blue robe, gold at the hems, under a hat with a mind of its own."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("emily", "Superhero_Female", "rot/Witch"); B = h.b; h.hem = (1.0, .75, .95)
NIGHT = hexc("1b2148"); PLUM = hexc("323a7c"); ROSE = hexc("b487b8"); LILAC = hexc("c3a0b4"); GOLD = (1, 1, 1); GOLDC = hexc("c99a45"); DARK = hexc("2a1f2e"); WHITE = hexc("d9d2dc"); GLOW = (1.0, .84, .55); PINK = (1.0, .62, .92)
h.grow(lambda p, w: p, shoes(0, .86), .0115)
h.flesh_from(lambda c, m: c.z > 1.42 and abs(c.x) < .2 and any(k in m for k in ("Superhero", "Hair", "Eye", "hair")), lambda m: "eye" if "Eye" in m else "face", hair=WHITE); h.hands(.635, "cloth", PLUM)
trousers(h, NIGHT, .36, 1.04, folds=.4); boots(h, .40, PLUM, DARK, cuff=.022, straps=(.18,), band=DARK)
# the under-dress and its sleeves, wide at the wrist
h.coat([((.165, 0, 0), X(1)), ((-.165, 0, 0), X(-1)), ((0, 0, .98), DN), ((0, 0, 1.49), UP)], .010, "cloth", tint=LILAC, smooth=4, share=.3, rim=(.005, "brass"))
for s in (1, -1):
    h.coat([((s * .125, 0, 0), -X(s)), ((s * .60, 0, 0), X(s))], .009, "cloth", tint=LILAC, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=4, share=.3, fold=lambda p, n: .005 * nz(V((p.x * 2, p.y, p.z)), 13))
    def fn(u, v): a = u * TAU; r = .052 + .062 * v ** 1.6; return (s * (.40 + .235 * v + .03 * v * v * max(0, -math.cos(a))), .056 + math.sin(a) * r * .9, 1.418 + math.cos(a) * r - .035 * v ** 2 * (1 - math.cos(a)))
    h.sheet(fn, 20, 8, "cloth", lambda u, v, p: (lambda k: {side("lowerarm", s): 1 - k, side("upperarm", s): k})(sstep(.44, .38, abs(p.x))), .008, NIGHT, rim=(.0065, "brass"), sides="V", wrap=True)
    for a, v in ((.10, .55), (.32, .75), (.62, .6), (.86, .8), (.0, .85)): p = V(fn(a, v)); star(h, p + (p - V((p.x, .056, 1.418))).normalized() * .006, p - V((p.x, .056, 1.418)), .012 + .006 * (v > .7), "glow", side("lowerarm", s), GLOW, .0015, 4, .22)
    star(h, (s * .150, -.085, 1.415), (s * .5, -1, .3), .03, "brass", {side("clavicle", s): .6, "spine_03": .4}, GOLD, .004, 5, .45, .3)
# bodice and the long robe, open in front
h.coat([((.158, 0, 0), X(1)), ((-.158, 0, 0), X(-1)), ((0, 0, 1.0), DN), ((0, 0, 1.33), V((0, .35, 1)))], .021, "cloth", tint=NIGHT, keep=lambda c: abs(c.x) < .3, smooth=7, taut=6, share=.4, rim=(.006, "brass"), hem=.012)
def robe(u, v):
    a = lerp(.20 + .16 * v, TAU - .20 - .16 * v, u); f = 1 + .055 * v * math.sin(a * 11); r = (.176 + .185 * v ** 1.1) * f; return (math.sin(a) * r * 1.03, -math.cos(a) * r * .95 + .02, 1.045 - .80 * v)
W = lambda u, v, p: legw(p, .85, calf=.55)
h.sheet(robe, 80, 14, "cloth", W, .008, lambda u, v: tuple(lerp(a, b, v) for a, b in zip(PLUM, NIGHT)), rim=(.007, "brass"), sides="uUV")
h.sheet(lambda u, v: (lambda p, q: p + V((p.x, p.y - .02, 0)).normalized() * .006)(V(robe(u, .885 + v * .055)), 0), 80, 1, "brass", W, .003)
rr = random.Random(12)
for i in range(46):
    u, v = rr.uniform(.03, .97), .10 + .74 * rr.random() ** .8; p = V(robe(u, v)); o = V((p.x, p.y - .02, .0)).normalized(); star(h, p + o * .006, o + V((0, 0, .2)), rr.choice((.008, .011, .011, .017)), "glow", W(u, v, p), GLOW, .0015, 4, .2)
h.belt(1.045, .050, "cloth", .012, GOLDC, tree=h.under.tree, lift=.042); t = h._all(); r = t.ray_cast(V((0, -.6, 1.045)), V((0, 1, 0)))[0]; star(h, r + V((0, -.012, 0)), (0, -1, 0), .046, "brass", "pelvis", GOLD, .006, 5, .48); a, b = ico(.014, 2); h.add([r + V((0, -.024, 0)) + v for v in a], b, "glow", "pelvis", PINK)
for x, l in ((.018, .30), (-.022, .24)): h.sheet(lambda u, v, x=x, l=l: (x * (1 + v * 2) + (u - .5) * (.034 + .012 * v), -.186 - .055 * v, 1.03 - l * v), 4, 8, "cloth", W, .006, GOLDC, rim=(.003, "brass"), sides="V")
r = t.ray_cast(V((0, -.6, 1.30)), V((0, 1, 0)))[0]; a, b = ico(.017, 2, (1, .7, 1.2)); h.add([r + V((0, -.008, 0)) + v for v in a], b, "glow", "spine_03", PINK); h.buckle(r, (0, -1, 0), (1, 0, 0), (.023, .027), w="spine_03", kind="ring")
# a short capelet with a scalloped hem, a tall collar
mantle(h, PLUM, GOLDC, .165, 1.375, .14, .033, top=1.485, inside=ROSE, fold=.004)
def col(u, v): a = lerp(.42, TAU - .42, u); r = .078 + .035 * v; return (math.sin(a) * r, .032 - math.cos(a) * r, 1.468 + v * (.055 + .030 * (1 - math.cos(a)) / 2))
h.sheet(col, 22, 4, "cloth", {"spine_03": .7, "neck_01": .3}, .007, PLUM, rim=(.0055, "brass"), sides="uUV")
# the hat: a waved brim, a cone that leans back and folds, a band, a star on the tip
C = V((0, .028, 1.745)); M = T(C) @ Euler((-.19, .05, 0)).to_matrix().to_4x4()
def brim(u, v): a = u * TAU; r = lerp(.108, .285, v); return M @ V((math.sin(a) * r, -math.cos(a) * r * 1.03, -.012 * v + .030 * v * v * math.sin(a * 2 + .7) - .028 * v * v))
h.sheet(brim, 48, 6, "cloth", "Head", .012, PLUM, rim=(.0095, "brass"), sides="V", wrap=True)
ax = spline([(0, 0, -.01), (0, .012, .10), (.006, .045, .22), (.03, .10, .33), (.075, .185, .395), (.115, .255, .375)], 26); rad = [lerp(.124, .012, (i / 26) ** .85) * (1 + .06 * math.sin(i * 1.55) * sstep(4, 10, i)) for i in range(27)]
h.tube([M @ p for p in ax], rad, "cloth", "Head", lambda i, p: tuple(lerp(a, b, clamp(i / (27 * 24))) for a, b in zip(PLUM, NIGHT)), 0, 24, up=(1, 0, 0))
h.band([M @ V((math.sin(TAU * i / 36) * .121, -math.cos(TAU * i / 36) * .121, .034)) for i in range(36)], [(M.to_3x3() @ V((math.sin(TAU * i / 36), -math.cos(TAU * i / 36), 0))) for i in range(36)], .042, .008, .003, "cloth", "Head", GOLDC, True)
star(h, M @ V((.0, -.135, .036)), M.to_3x3() @ V((0, -1, .1)), .040, "brass", "Head", GOLD, .006, 5, .48); a, b = ico(.013, 2); h.add([M @ V((0, -.148, .036)) + v for v in a], b, "glow", "Head", PINK)
e = M @ ax[-1]; h.tube([e, e + V((.004, .006, -.045))], .002, "brass", "Head", seg=5); star(h, e + V((.004, .006, -.085)), (.45, -1, 0), .043, "glow", "Head", GLOW, .008, 5, .48)
for i in range(22):
    k = rr.uniform(.14, .80); j = int(k * 26); a = rr.uniform(0, TAU); q = ax[j]; d = (ax[j + 1] - ax[j - 1]).normalized(); x = V((1, 0, 0)); x = (x - d * x.dot(d)).normalized(); o = x * math.cos(a) + d.cross(x) * math.sin(a); star(h, M @ (q + o * (rad[j] + .003)), M.to_3x3() @ o, rr.choice((.008, .011, .016)), "glow", "Head", GLOW, .0015, 4, .2)
h.make(2048, 50000)
