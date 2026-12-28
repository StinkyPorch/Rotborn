"""Reaper: a pale face in a dark hood, horns, ribs of bone laced over leather, a skirt torn to glowing threads."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
h = Hero("reaper", "Superhero_Female", "rot/Reaper"); B = h.b; h.hem = (1.0, .14, .42); h.eyes = (1.0, .25, .5)
WINE = hexc("46182c"); BLACK = hexc("221a20"); CRIM = hexc("7a2140"); DARK = hexc("191216"); BONE = (.95, .92, .86); PALE = hexc("d9c8a8"); STEEL = hexc("6e6a75"); GLOW = (1.0, .22, .5); BROWN = hexc("4a2c2a")
h.grow(lambda p, w: p, shoes(0, .90), .0115)
h.flesh_from(lambda c, m: c.z > 1.45 and abs(c.x) < .085 and any(k in m for k in ("Superhero", "Hair", "Eye", "eyes")), lambda m: "eye" if "ye" in m else "face", hair=PALE); h.hands(.635, "leather", DARK)
for s in (1, -1):   # long pale hair out of the hood
    for i in range(8): h.lock((s * (.046 + .0055 * i), -.066 + .009 * i, 1.675 - .007 * i), (s * .16, -.16, -1), .17 + .025 * (i % 3), .019, "fur", lambda p: (lambda k: {"Head": k, "spine_03": 1 - k})(sstep(1.44, 1.52, p.z)), (PALE, hexc("b9a688"), hexc("c9b795"))[i % 3], (s * .05, -.05, 0), .55, (s * .5, -1, 0), n=8, seg=6, wave=.03)
trousers(h, BLACK, .45, 1.04, folds=.5, mat="leather"); boots(h, .50, WINE, DARK, straps=(.18, .25, .32, .39), knee=("bone", BONE, "leather"), cuff=.014, buckle="steel")
for s in (1, -1): h.coat([((s * .13, 0, 0), -X(s)), ((s * .50, 0, 0), X(s))], .007, "cloth", tint=BLACK, keep=lambda c, s=s: c.x * s > .1 and c.z > 1.2, smooth=4, share=.25, fold=lambda p, n: .005 * nz(V((p.x * 2.2, p.y, p.z)), 13))
h.coat([((.165, 0, 0), X(1)), ((-.165, 0, 0), X(-1)), ((0, 0, .98), DN), ((0, 0, 1.475), UP)], .012, "leather", tint=WINE, smooth=4, share=.3)
h.coat([((.158, 0, 0), X(1)), ((-.158, 0, 0), X(-1)), ((0, 0, 1.0), DN), ((0, 0, 1.24), V((0, .3, 1)))], .021, "leather", tint=BLACK, keep=lambda c: abs(c.x) < .3, smooth=7, taut=6, share=.4, rim=(.0055, "steel", STEEL), hem=.012); t = h._all()
# ribs, breastbone, spine
def on(a, z, o=.006): d = V((math.sin(a), -math.cos(a), 0)); g = t.ray_cast(V((0, .02, z)) + d * .5, -d); return g[0] + d * o
for i in range(5):
    z = 1.355 - i * .046
    for s in (1, -1): q = [on(s * lerp(.13, 2.75, k / 13), z + .040 * math.sin(k / 13 * math.pi * .9) - .018 * (1 - k / 13)) for k in range(14)]; h.tube(h.even(q, 14), [.0115 * (.70 + .5 * math.sin(math.pi * min(1, k / 13 + .15))) if k else .007 for k in range(14)], "bone", None or h.under, BONE, .6, 7, flat=.75)
for i in range(6): p = on(0, 1.365 - i * .040, .008); h.lathe([(.006, -.017), (.014, -.010), (.011, 0), (.014, .010), (.006, .017)], T(p), "bone", h.under, 9, BONE, .7, (1, .7)); p = on(math.pi, 1.40 - i * .055, .010); h.lathe([(.008, -.020), (.018, -.010), (.013, 0), (.018, .010), (.008, .020)], T(p), "bone", h.under, 9, BONE, .5); h.lock(p, (0, 1, -.35), .045, .009, "bone", h.under.at(p), BONE, (0, 0, -.3), .8)
a, b = ico(.019, 2, (1, .7, 1.25)); g = on(0, 1.395, .010); h.add([g + v for v in a], b, "glow", "spine_03", GLOW); h.buckle(g, (0, -1, 0), (1, 0, 0), (.025, .030), "steel", "spine_03", STEEL, "ring")
# the skirt, torn
# petals lie over each other like roof tiles (lean), and at one height all rows swing alike: they cut through each other (2026-12-27)
def row(z, r0, r1, l):
    return lambda a, v, lean: (math.sin(a) * (r0 + (r1 - r0) * v ** .8 + lean * (.012 + .010 * v)) * 1.03, -math.cos(a) * (r0 + (r1 - r0) * v ** .8 + lean * (.012 + .010 * v)) * .95 + .02, z - l * v * (1 - .10 * math.cos(a)))
def skirt(fn, n, tint, seed, gap, thick=.006):
    rr = random.Random(seed)
    for i in range(n):
        a = lerp(gap, TAU - gap, (i + .5) / n); ln = rr.uniform(.78, 1.14); wd = (TAU - 2 * gap) / n * .74; tw = rr.uniform(-.14, .14); ph = rr.uniform(0, 6)
        h.sheet(lambda u, v, a=a, ln=ln, wd=wd, tw=tw, ph=ph: (lambda o: fn(a + o, v * ln, o * n / (TAU - 2 * gap)))((u - .5) * 2 * wd * ((1 if v < .45 else 1 - .95 * ((v - .45) / .55) ** 1.2) + .10 * math.sin(v * 17 + ph) * v) + tw * v * v), 5, 11, "silk", lambda u, v, p: legw(p, .85, calf=.45), thick, tint, lambda u, v: sstep(.68, 1.0, v), swing=lambda p: .288 * (max(0, 1.02 - p.z) / .80) ** 1.7)
skirt(row(1.02, .150, .315, .80), 13, DARK, 4, .60); skirt(row(1.025, .163, .305, .55), 12, WINE, 5, .50); skirt(row(1.03, .176, .262, .24), 12, CRIM, 6, .34)
h.belt(1.028, .046, "leather", .012, BROWN, tree=h.under.tree, lift=.046); t2 = h._all(); r = t2.ray_cast(V((0, -.6, 1.028)), V((0, 1, 0)))[0]
# a small skull on the belt
a, b = ico(.036, 2, (1, .9, 1)); h.add([r + V((0, -.014, .006)) + v for v in a], b, "bone", "pelvis", BONE, .8); h.lathe([(.017, -.045), (.022, -.036), (.022, -.018)], T(r + V((0, -.018, .0))), "bone", "pelvis", 10, BONE, .8, (1, .8))
for s in (1, -1): a, b = ico(.0105, 1, (1, .6, 1)); h.add([r + V((s * .0135, -.044, .004)) + v for v in a], b, "glow", "pelvis", GLOW)
h.plate([r + V((0, -.050, -.008)), r + V((.004, -.049, -.018)), r + V((-.004, -.049, -.018))], (0, -1, 0), .002, "black", "pelvis", (.01, .005, .008))
for s in (1, -1):
    for i in range(5): h.tube([V((s * (.045 + .030 * i) + math.cos(TAU * k / 8) * .013 * (i % 2), -.200 + .010 * i * i * .55 + math.cos(TAU * k / 8) * .013 * (1 - i % 2), 1.0 - .030 * math.sin(math.pi * (i + .5) / 5) + math.sin(TAU * k / 8) * .013)) for k in range(8)], .0033, "steel", "pelvis", STEEL, closed=True, seg=5)
bracers(h, .44, .628, WINE, DARK, plates=("bone", BONE, "leather"))
mantle(h, BLACK, WINE, .16, 1.385, .16, .022, top=1.485)
for s in (1, -1):   # shoulders: leather, with three rows of spikes of bone
    w = {side("clavicle", s): .45, side("upperarm", s): .55}; o = V((s * .62, -.03, .8)).normalized(); c = V((s * .165, .052, 1.425)); h.dome(c, o, (0, -1, 0), (.105, .098, .125), "leather", w, (1.25, 1.4), 2, .8, .011, WINE, (.0055, "steel", STEEL), .04, 14, 5)
    for i, (dy, l) in enumerate(((-.055, .085), (.0, .125), (.055, .095))): p = c + o * .088 + V((s * .012, dy, 0)); horn(h, [p, p + o * l * .5 + V((s * .012, dy * .2, 0)), p + o * l * .72 + V((s * l * .45, dy * .5, .022))], .0165, "bone", w, BONE); h.lathe([(.021, -.004), (.022, .004), (.015, .010)], aim(p, o), "steel", w, 10, STEEL)
hood(h, BLACK, CRIM, .085, deep=(.012, .005, .008))
for s in (1, -1): b = V((s * .070, .012, 1.715)); horn(h, [b, b + V((s * .075, .02, .055)), b + V((s * .125, .015, .150)), b + V((s * .105, -.02, .255)), b + V((s * .040, -.045, .325))], .027, "bone", "Head", (.80, .74, .66), 6); h.lathe([(.034, -.012), (.036, 0), (.028, .012)], aim(b + V((s * .008, 0, .006)), (s * .8, .1, .6)), "steel", "Head", 12, STEEL)
h.make(2048, 50000)
