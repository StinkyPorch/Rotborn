"""Spore Witch: a great spotted cap for a hat, a laced bodice, a skirt of torn petals whose edges glow."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("witch", "Superhero_Female", "rot/Witch"); B = h.b; h.hem = (.80, .35, 1.0)
PLUM = hexc("4a2a5c"); VIO = hexc("6d3d94"); LILAC = hexc("a88cc0"); BLACK = hexc("2a2030"); DARK = hexc("33241f"); BROWN = hexc("5d3f33"); WHITE = hexc("d8d0dc"); GOLD = (1, 1, 1); GLOW = (.75, .38, 1.0)
h.grow(lambda p, w: p, shoes(0, .88), .0115)
h.flesh_from(lambda c, m: c.z > 1.42 and abs(c.x) < .2 and any(k in m for k in ("Superhero", "Hair", "Eye", "hair")), lambda m: "eye" if "Eye" in m else "face", hair=WHITE); h.hands(.635, "leather", BLACK)
trousers(h, BLACK, .43, 1.04, folds=.4); boots(h, .47, PLUM, BLACK, straps=(.18, .24, .30, .36), cuff=.018, band=BROWN)
# full sleeves gathered at the elbow, bodice, corset
for s in (1, -1): h.coat([((s * .125, 0, 0), -X(s)), ((s * .47, 0, 0), X(s))], lambda p, s=s: .008 + .034 * bump(p.x * s, .235, .075) + .022 * bump(p.x * s, .41, .035), "cloth", tint=LILAC, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=4, share=.35, fold=lambda p, n: .006 * math.sin(math.atan2(p.y - .055, p.z - 1.418) * 9) * bump(abs(p.x), .27, .10))
h.coat([((.165, 0, 0), X(1)), ((-.165, 0, 0), X(-1)), ((0, 0, .98), DN), ((0, 0, 1.475), UP)], .010, "cloth", tint=VIO, smooth=4, share=.3)
h.coat([((.155, 0, 0), X(1)), ((-.155, 0, 0), X(-1)), ((0, 0, 1.0), DN), ((0, 0, 1.285), V((0, .15, 1)))], .021, "leather", tint=BLACK, keep=lambda c: abs(c.x) < .3, smooth=7, taut=6, share=.4, rim=(.0055, "brass"), hem=.012); t = h._all()
q = [t.ray_cast(V((x, -.6, z)), V((0, 1, 0))) for z in (1.05, 1.095, 1.14, 1.185, 1.23) for x in (-.026, .026)]
for i in range(0, 8, 2): h.tube([q[i][0], q[i + 3][0]], .0034, "cloth", "spine_02", LILAC, seg=5); h.tube([q[i + 1][0], q[i + 2][0]], .0034, "cloth", "spine_02", LILAC, seg=5)
h.rivets([x[0] for x in q], .0055, "brass", "spine_02")
# a stiff petal collar, a gem at the throat
for i in range(9):
    a = lerp(.75, TAU - .75, i / 8); d = V((math.sin(a), -math.cos(a), 0)); b = V((0, .035, 1.462)) + d * V((.098, .088, 0)).length * .72
    h.sheet(lambda u, v, d=d, b=b: b + d.cross(UP) * (u - .5) * .085 * math.sin(math.pi * min(1, .25 + v * .72)) + (UP * .105 + d * (.055 + .06 * v)) * v, 4, 5, "silk", {"spine_03": .8, "neck_01": .2}, .005, VIO, lambda u, v: v ** 3)
r = t.ray_cast(V((0, -.6, 1.435)), V((0, 1, 0))); a, b = ico(.016, 2, (1, .6, 1.2)); h.add([V(r[0]) + V((0, -.006, 0)) + v for v in a], b, "glow", "spine_03", GLOW); h.buckle(r[0], (0, -1, 0), (1, 0, 0), (.022, .026), w="spine_03", kind="ring")
# the skirt: three rows of torn petals, open in front
# petals lie over each other like roof tiles (lean), and at one height all rows swing alike: they cut through each other (2026-12-27)
def row(z, r0, r1, l, skip):
    def fn(a, v, lean): r = r0 + (r1 - r0) * v ** .8 + lean * (.012 + .010 * v); return (math.sin(a) * r * 1.03, -math.cos(a) * r * .95 + .02, z - l * v * (1 - .22 * math.cos(a) ** 2 * (math.cos(a) > 0)) + .010 * math.sin(a * 5))
    return fn
def skirt(fn, n, tint, seed, gap):
    rr = random.Random(seed)
    for i in range(n):
        a = lerp(gap, TAU - gap, (i + .5) / n); ln = rr.uniform(.86, 1.14); wd = (TAU - 2 * gap) / n * .78; tw = rr.uniform(-.10, .10)
        h.sheet(lambda u, v, a=a, ln=ln, wd=wd, tw=tw: (lambda o: fn(a + o, v * ln, o * n / (TAU - 2 * gap)))((u - .5) * 2 * wd * (1 if v < .55 else 1 - .94 * ((v - .55) / .45) ** 1.5) + tw * v * v), 5, 9, "silk", lambda u, v, p: legw(p, .85, calf=.35), .006, tint, lambda u, v: sstep(.62, 1.0, v), swing=lambda p: .223 * (max(0, 1.02 - p.z) / .62) ** 1.7)
skirt(row(1.02, .150, .30, .62, 0), 12, PLUM, 1, .55); skirt(row(1.025, .163, .290, .40, 0), 12, VIO, 2, .48); skirt(row(1.03, .176, .262, .20, 0), 13, hexc("8553a8"), 3, .30)
h.belt(1.025, .046, "leather", .012, BROWN, tree=h.under.tree, lift=.046, roll=.012); r = h._all().ray_cast(V((0, -.6, 1.025)), V((0, 1, 0))); h.buckle(r[0], (0, -1, 0), (1, 0, 0), (.030, .030), w="pelvis", kind="ring"); a, b = ico(.021, 2, (1, .5, 1)); h.add([V(r[0]) + V((0, -.012, 0)) + v for v in a], b, "glow", "pelvis", GLOW)
for x, y, k in ((.226, -.102, 1), (.254, -.034, .8), (-.232, -.096, .9)):   # jars of spores and a pouch
    w = {"pelvis": .7, side("thigh", x): .3}; q = T((x, y, .925)); h.lathe([(.018 * k, 0), (.026 * k, .006), (.027 * k, .045 * k), (.014 * k, .062 * k)], q, "glow", w, 12, GLOW if x > 0 else (.4, 1, .85)); h.lathe([(.015 * k, .058 * k), (.016 * k, .078 * k), (.010 * k, .082 * k)], q, "wood", w, 10, (1.8, 1.6, 1.4)); h.lathe([(.0285 * k, .018), (.030 * k, .020), (.030 * k, .027), (.0285 * k, .029)], q, "brass", w, 12)
bracers(h, .455, .632, PLUM, BLACK, straps=(.1, .5, .9), rim=(.0045, "brass"))
# the cap: bent over a little, pale spots, gills underneath, a ring of dew
C = V((0, .040, 1.758)); M = T(C) @ Euler((-.17, .06, 0)).to_matrix().to_4x4(); R = .335
def top(a, r): k = r / R; e = 1 + .035 * math.sin(a * 5 + 1) * k * k; return M @ V((math.sin(a) * r * e, -math.cos(a) * r * e, .225 * math.sqrt(max(0, 1 - k ** 2.3)) - .035 + .012 * math.sin(a * 5 + 1) * k * k))
n1, n2 = 44, 12; vs = [top(TAU * i / n1, R * math.sin(math.pi / 2 * (j + .0) / n2)) for j in range(1, n2 + 1) for i in range(n1)] + [top(0, 0)]; f = [((j * n1 + i), (j * n1 + (i + 1) % n1), ((j + 1) * n1 + (i + 1) % n1), ((j + 1) * n1 + i)) for j in range(n2 - 1) for i in range(n1)] + [(n1 * n2, (i + 1) % n1, i) for i in range(n1)]
h.add(vs, f, "cap", "Head", lambda i, p: tuple(lerp(a, b, sstep(.02, .20, (M.inverted() @ p).z)) for a, b in zip(hexc("3f1d63"), hexc("7a3fae"))))
h.tube([top(TAU * i / 44, R) + V((0, 0, -.004)) for i in range(44)], .011, "cap", "Head", hexc("8d58b8"), closed=True, seg=6)
gn = 92; vs = [M @ V((math.sin(TAU * i / gn) * r, -math.cos(TAU * i / gn) * r, z + (d if i % 2 else 0))) for r, z, d in ((R * .985, -.036, 0), (R * .80, -.018, -.022), (R * .55, -.004, -.026), (.115, .0, -.004)) for i in range(gn)]; f = [(j * gn + (i + 1) % gn, j * gn + i, (j + 1) * gn + i, (j + 1) * gn + (i + 1) % gn) for j in range(3) for i in range(gn)]; h.add(vs, f, "bone", "Head", hexc("b79ac8"), .5)
rr = random.Random(8)
for a, r, s in ((.35, .20, .046), (-.55, .235, .038), (1.35, .245, .048), (2.3, .19, .050), (3.2, .25, .042), (4.1, .20, .046), (4.95, .27, .034), (5.4, .13, .040), (1.0, .09, .034), (.9, .30, .022), (-.1, .30, .024), (2.75, .295, .022), (3.75, .11, .030), (4.5, .30, .020), (1.85, .30, .022)):
    p = top(a, r); nn = (top(a + .02, r) - p).cross(top(a, r + .01) - p).normalized(); nn = nn if nn.dot(p - C) > 0 else -nn; aa, bb = ico(1, 2, (s * rr.uniform(.9, 1.1), s * rr.uniform(.85, 1.1), .011)); mm = aim(p, nn, a); h.add([mm @ v for v in aa], bb, "cap", "Head", (1, 1, 1), 1.0)
for i in range(9):
    a = TAU * (i + .5) / 9
    if math.cos(a) > .75: continue
    p = top(a, R * .97) + V((0, 0, -.01)); l = .045 + .02 * (i % 2); h.tube([p, p + V((0, 0, -l))], .0016, "cloth", "Head", LILAC, seg=4); a1, b1 = ico(.0095, 1, (1, 1, 1.25)); h.add([p + V((0, 0, -l - .008)) + v for v in a1], b1, "glow", "Head", GLOW)
h.make(2048, 50000)
