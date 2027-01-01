"""What the heroes hold, made like them (hero_forge.py). In metres here, handle up along Z, edge towards +X, a
shield's face towards -Y; in the file as large as the old weapons were, so that length and grip in hero_model.gd stay.
Run:  blender -b -P tools/blender/hero_weapons.py -- only=Claymore   (or all of them one after the other)
"""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "hero_forge.py"), encoding="utf-8").read(), "hero_forge.py", "exec"))
STEEL = hexc("a4abb6"); DSTEEL = hexc("596170"); DARK = hexc("33241c"); BROWN = hexc("6b452c"); BONE = (.95, .92, .86); H = "Head"
def wrap(h, a, b, r, tint, n=9, mat="leather"):
    """a handle bound with a strip"""
    a, b = V(a), V(b); h.tube([a.lerp(b, i / 8) for i in range(9)], r, mat, H, tint, seg=10); L = n * 10; d = (b - a).normalized(); u = d.orthogonal().normalized(); v = d.cross(u)
    h.tube([a.lerp(b, i / L) + (u * math.cos(TAU * i / 10) + v * math.sin(TAU * i / 10)) * r for i in range(L + 1)], .0042, mat, H, tuple(c * 1.35 for c in tint), seg=5)
def ring(h, p, d, r, w, mat="brass", tint=(1, 1, 1), seg=14): h.lathe([(r * .9, -w), (r * 1.12, -w * .6), (r * 1.18, 0), (r * 1.12, w * .6), (r * .9, w)], aim(p, d), mat, H, seg, tint)
def gem(h, p, r, tint, sq=(1, 1, 1)): a, b = ico(r, 2, sq); h.add([V(p) + v for v in a], b, "glow", H, tint)
def runes(h, pts, y, tint, s=.010):
    """little strokes that glow, on both sides"""
    rr = random.Random(4)
    for i, p in enumerate(pts):
        for f in (1, -1):
            q = [(-s, -s * 1.3), (s * .6, -s * .2), (-s * .5, s * .5), (s, s * 1.4)] if i % 2 else [(s, -s * 1.2), (-s * .7, 0), (s * .7, s * 1.2)]; h.tube([V(p) + V((a, f * y, b)) for a, b in q], .0021, "glow", H, tint, seg=4)
def claymore(h):
    h.blade([(0, 0, .335), (0, 0, .8), (0, 0, 1.379)], lambda u: (.052 - .012 * u) * (1 if u < .86 else 1 - ((u - .86) / .14) ** 1.6) + .0006, lambda u: .0105 * (1 - .55 * u), tint=STEEL, back=1, sub=36)
    h.blade([(0, 0, .33), (0, 0, .47)], lambda u: .036 * (1 - .15 * u), lambda u: .0145, "steel", DSTEEL, back=1, sub=6); runes(h, [(0, 0, .55 + .075 * i) for i in range(6)], .0100, (1, .42, .12), .011)
    for s in (1, -1):
        h.tube([(0, 0, .325), (s * .05, 0, .328), (s * .105, 0, .345), (s * .150, 0, .385)], [.021, .017, .014, .010], "brass", H, seg=8); ring(h, (s * .152, 0, .388), (s * .7, 0, .7), .013, .010); h.lock((s * .045, 0, .345), (s * .5, 0, 1), .05, .012, "brass", H, up=(0, 1, 0))
        h.lathe([(.030, 0), (.030, .008), (.020, .013)], aim((0, s * .012, .328), (0, s, 0)), "brass", H, 16); a, b = ico(.015, 2, (1, .6, 1)); h.add([V((0, s * .025, .328)) + v for v in a], b, "glow", H, (1, .45, .15))
    wrap(h, (0, 0, .315), (0, 0, .0), .0165, hexc("6e2418"), 13); [ring(h, (0, 0, z), (0, 0, 1), .019, .008) for z in (.165, .01)]
    h.lathe([(.012, -.071), (.026, -.062), (.036, -.040), (.030, -.016), (.016, -.004)], T((0, 0, 0)), "brass", H, 12, (1, 1, 1), 0, (1, .75))
def dagger(h):
    h.blade([(0, 0, .055), (.006, 0, .14), (.022, 0, .24), (.052, 0, .326)], lambda u: (.021 + .007 * math.sin(u * 3)) * (1 - max(0, u - .55) ** 1.3 * 2.6) + .0008, lambda u: .0055 * (1 - .5 * u), tint=STEEL, back=.5, sub=22); runes(h, [(.006, 0, .12), (.013, 0, .17)], .0058, (.6, 1, .3), .006)
    for s in (1, -1): h.tube([(0, 0, .05), (s * .022, 0, .050), (s * .042, 0, .062 if s > 0 else .040)], [.010, .0085, .005], "brass", H, seg=7)
    wrap(h, (0, 0, .045), (0, 0, -.068), .0105, hexc("3b4a22"), 7); ring(h, (0, 0, -.07), (0, 0, 1), .013, .006); gem(h, (0, 0, -.083), .0105, (.6, 1, .3))
def scythe(h):
    pole = spline([(-.03, 0, -.754), (.03, 0, -.45), (-.02, 0, -.05), (-.05, 0, .40), (.0, 0, .75), (-.02, 0, 1.0)], 26); h.tube(pole, [.0165 + .003 * math.sin(i * 1.9) for i in range(27)], "wood", H, (1.2, .95, .9), seg=9)
    for i in range(3): p = pole[8 + i * 7]; ring(h, p, pole[9 + i * 7] - p, .0205, .010, "steel", DSTEEL)
    a, b = pole[6], pole[10]; h.tube(pole[6:11], .0205, "leather", H, hexc("4a1626"), seg=10); h.tube([pole[6].lerp(pole[10], i / 70) + V((math.cos(i * .75), math.sin(i * .75), 0)) * .0205 + (h_off(pole, 6, 10, i / 70)) for i in range(71)], .0042, "leather", H, hexc("7a2a40"), seg=5)
    h.blade([(-.06, 0, .93), (.18, 0, 1.03), (.42, 0, 1.005), (.64, 0, .90), (.82, 0, .74)], lambda u: (.070 - .012 * u) * (1 - u ** 3.2) + .001, lambda u: .0095 * (1 - .6 * u), tint=hexc("8d8794"), back=.6, edge=(0, 0, -1), sub=34)
    q = spline([(.02, 0, .955), (.20, 0, .985), (.42, 0, .955), (.62, 0, .855)], 14); [h.tube([p + V((0, f * .0095, .02)) for p in q], .0026, "glow", H, (1, .2, .5), seg=4) for f in (1, -1)]
    # a horned skull where they meet
    c = V((-.01, 0, .945)); m, f = ico(.050, 2, (1, .80, 1.05)); h.add([c + v for v in m], f, "bone", H, BONE, .8); h.lathe([(.022, -.075), (.030, -.060), (.032, -.030)], T(c), "bone", H, 12, BONE, .7, (1, .8))
    for s in (1, -1): h.lathe([(.0125, 0), (.010, .004)], aim(c + V((.018, s * .036, -.006)), (.25, s, 0)), "black", H, 10, (.02, .01, .012)); gem(h, c + V((.020, s * .040, -.006)), .0075, (1, .2, .5)); horn(h, [c + V((-.015, s * .03, .035)), c + V((-.05, s * .06, .075)), c + V((-.045, s * .055, .130)), c + V((-.01, s * .035, .165))], .013, "bone", H, BONE)
    h.lock((-.05, 0, .92), (-1, 0, -.1), .13, .020, "steel", H, DSTEEL, (0, 0, -.35), .5, (0, 1, 0)); ring(h, (-.03, 0, -.735), (-.1, 0, 1), .020, .014, "steel", DSTEEL)
def h_off(pole, a, b, f):
    x = f * (b - a); i = min(int(x), b - a - 1); return pole[a + i].lerp(pole[a + i + 1], x - i) - pole[a].lerp(pole[b], f)
def hammer(h):
    h.tube([(0, 0, -.38), (0, 0, .0), (0, 0, .46)], .0195, "wood", H, (1.2, 1.1, 1), seg=10); wrap(h, (0, 0, -.34), (0, 0, -.10), .0225, hexc("26365c"), 11); [ring(h, (0, 0, z), (0, 0, 1), .0255, .011) for z in (-.35, -.09, .25, .42)]
    h.lathe([(.004, -.411), (.022, -.398), (.030, -.378), (.024, -.356)], T((0, 0, 0)), "brass", H, 12)
    def slab(x0, x1, hy, hz, mat, tint, ch=.018, c=.585):
        r = [(hy, hz - ch), (hy - ch, hz), (-hy + ch, hz), (-hy, hz - ch), (-hy, -hz + ch), (-hy + ch, -hz), (hy - ch, -hz), (hy, -hz + ch)]; xs = [(x0, .86), (x0 + ch * .6 * (1 if x1 > x0 else -1), 1), (x1 - ch * .6 * (1 if x1 > x0 else -1), 1), (x1, .86)]
        vs = [V((x, a * k, c + b * k)) for x, k in xs for a, b in r]; fs = [(i * 8 + j, i * 8 + (j + 1) % 8, (i + 1) * 8 + (j + 1) % 8, (i + 1) * 8 + j) for i in range(3) for j in range(8)] + [tuple(range(8)), tuple(range(24, 32))]; h.add(vs, fs, mat, H, tint)
    slab(-.13, .13, .070, .092, "steel", DSTEEL); slab(-.052, .052, .080, .108, "steel", hexc("31508f"))
    for s in (1, -1):
        slab(s * .115, s * .165, .082, .112, "steel", STEEL); slab(s * .160, s * .235, .092, .134, "steel", STEEL, .026); slab(s * .110, s * .122, .088, .118, "brass", (1, 1, 1), .02)
        
        h.lathe([(.046, 0), (.046, .010), (.034, .014)], aim((0, s * .078, .585), (0, s, 0)), "brass", H, 20); a, b = ico(.032, 2, (1, .45, 1)); h.add([V((0, s * .090, .585)) + v for v in a], b, "glow", H, (.40, .75, 1))
        for t in (1, -1): h.tube([(t * x, s * .0935, .585 + z_) for x, z_ in ((.178, .085), (.205, .035), (.185, .0), (.212, -.045), (.190, -.085))], .0034, "glow", H, (.40, .75, 1), seg=5)
    h.lathe([(.030, .69), (.034, .70), (.022, .715), (.001, .739)], T((0, 0, 0)), "brass", H, 12)
def shield(h):
    R = .375; n = 40; dome = lambda r: -.018 - .062 * (1 - (r / R) ** 2)
    def face(r0, r1, k, mat, tint, lift=0, a0=0, a1=TAU, nv=4, th=.010): h.sheet(lambda u, v: (math.cos(lerp(a0, a1, u)) * lerp(r0, r1, v), dome(lerp(r0, r1, v)) - lift, math.sin(lerp(a0, a1, u)) * lerp(r0, r1, v)), k, nv, mat, H, th, tint, wrap=a1 - a0 > 6.2)
    face(.02, .352, n, "wood", (1.1, 1, .95), -.012, nv=5)
    for i in range(8): a = TAU * i / 8; face(.150, .318, 6, "cloth", hexc("2b4c92") if i % 2 else hexc("22386a"), .002, a + .035, a + TAU / 8 - .035)
    h.tube([(math.cos(TAU * i / n) * .355, -.022, math.sin(TAU * i / n) * .355) for i in range(n)], .0215, "steel", H, STEEL, closed=True, seg=8); face(.312, .340, n, "brass", (1, 1, 1), .006, nv=2); face(.128, .156, n, "brass", (1, 1, 1), .007, nv=2)
    for i in range(8):
        a = TAU * i / 8; d = V((math.cos(a), 0, math.sin(a))); x = V((-d.z, 0, d.x)); P = [d * lerp(.145, .335, j / 5) + V((0, dome(lerp(.145, .335, j / 5)) - .004, 0)) for j in range(6)]; h.band(P, [V((0, -1, 0))] * 6, .030, .007, .003, "steel", H, STEEL); h.rivets([d * r + V((0, dome(r) - .016, 0)) for r in (.175, .240, .300)], .0062, "brass", H)
        b = a + TAU / 16; h.rivets([V((math.cos(b), 0, math.sin(b))) * .355 + V((0, -.043, 0))], .0085, "brass", H)
    face(.05, .132, 28, "steel", DSTEEL, .006, nv=3); h.lathe([(.082, 0), (.080, .012), (.066, .028), (.044, .042), (.040, .040)], aim((0, dome(.05) - .006, 0), (0, -1, 0)), "steel", H, 26, STEEL); a, b = ico(.036, 2, (1, .7, 1)); h.add([V((0, dome(.05) - .040, 0)) + v for v in a], b, "glow", H, (.45, .78, 1)); ring(h, (0, dome(.05) - .046, 0), (0, 1, 0), .036, .007)
    for i in range(4): a = TAU * i / 4 + TAU / 8; star(h, (math.cos(a) * .102, dome(.1) - .014, math.sin(a) * .102), (0, -1, 0), .018, "brass", H, (1, 1, 1), .004, 4, .4)
    h.tube([(0, .012, -.10), (0, .045, -.06), (0, .045, .06), (0, .012, .10)], .013, "leather", H, BROWN, seg=8)
def wand(h):
    q = spline([(0, 0, 0), (.004, 0, .15), (-.004, 0, .32), (0, 0, .47)], 16); h.tube(q, [.0165 - .006 * i / 16 + .0016 * math.sin(i * 2.2) for i in range(17)], "wood", H, (1.3, 1.1, 1.2), seg=9); wrap(h, (0, 0, .06), (.003, 0, .17), .0155, hexc("2a3470"), 6); [ring(h, (0, 0, z), (0, 0, 1), .0175, .007) for z in (.05, .18, .455)]; h.lathe([(.004, -.012), (.018, -.004), (.014, .010)], T((0, 0, 0)), "brass", H, 10)
    for s in (1, -1): h.tube([(0, 0, .46), (s * .040, 0, .485), (s * .060, 0, .535), (s * .042, 0, .590), (s * .020, 0, .604)], [.007, .0065, .006, .005, .002], "brass", H, seg=7)
    star(h, (0, 0, .555), (0, -1, 0), .044, "glow", H, (1, .72, .92), .009, 5, .48, 0); gem(h, (0, 0, .612), .008, (1, .85, .5))
def crossbow(h):
    """points towards -X, the grip at 0. Its string and its bolt are drawn by hero_motion.gd: STRING, COCKED, TIPS there"""
    WOOD = (2.0, 1.6, 1.35); IRON = hexc("4a4d55"); HORN = hexc("cdbd98"); ORA = hexc("c8460e"); n = 18; pw = lambda x: math.copysign(abs(x) ** .62, x)
    def stock(secs, tint, sub=5):   # (x, half as wide, half as high, its middle's height)
        q = []
        for a, b in zip(secs, secs[1:]): q += [[lerp(u, v, sstep(0, 1, i / sub) if k else i / sub) for k, (u, v) in enumerate(zip(a, b))] for i in range(sub)]
        q.append(secs[-1]); vs = [V((x, pw(math.cos(TAU * i / n)) * w, z + pw(math.sin(TAU * i / n)) * g)) for x, w, g, z in q for i in range(n)]
        fs = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(q) - 1) for i in range(n)] + [tuple(range(n)), tuple((len(q) - 1) * n + i for i in range(n))]; h.add(vs, fs, "wood", H, tint)
    stock([(.205, .019, .046, .032), (.14, .019, .037, .037), (.075, .017, .024, .050), (.02, .021, .026, .055), (-.10, .023, .025, .056), (-.34, .022, .022, .058), (-.385, .018, .018, .060)], WOOD)
    stock([(.218, .021, .050, .031), (.200, .021, .050, .031)], (1, .9, .9), 1)   # the butt
    h.tube([(.02, 0, .045), (.008, 0, .0), (.022, 0, -.066)], [.019, .0175, .020], "wood", H, WOOD, seg=10); wrap(h, (.010, 0, .018), (.018, 0, -.054), .0195, BROWN, 6)
    for x in (.0, -.05, -.10, -.15, -.20, -.25, -.30): h.tube([(x, .0, .0805), (x - .05, 0, .0805)], .0052, "black", H, (.03, .018, .012), seg=6)   # the groove
    h.tube([(-.022, 0, .034), (-.030, 0, .004), (-.055, 0, -.006), (-.080, 0, .008), (-.084, 0, .034)], .0042, "brass", H, seg=6); h.tube([(-.040, 0, .034), (-.046, 0, .016), (-.041, 0, .004)], .0042, "steel", H, IRON, seg=6)   # trigger and its guard
    for s in (1, -1): h.lathe([(.015, 0), (.015, .004), (.008, .007)], aim((-.055, s * .022, .060), (0, s, 0)), "brass", H, 14)   # the nut's axle
    # the limbs: a pair of horns bound in orange, in an iron shoe
    for s in (1, -1):
        q = spline([(-.352, 0, .060), (-.356, s * .07, .060), (-.350, s * .19, .062), (-.312, s * .305, .066), (-.238, s * .400, .072)], 24); R = [lerp(.0225, .0095, (i / 24) ** .9) for i in range(25)]; h.tube(q, R, "bone", H, HORN, lambda k: .3 + .7 * k, seg=10, flat=.72, up=(0, 0, 1))
        for k in (5, 6, 19, 20): h.tube(q[k:k + 2], R[k] + .0035, "cloth", H, ORA, seg=10, flat=.78, up=(0, 0, 1))
        ring(h, q[24], q[24] - q[22], .0105, .008)
        h.tube(q[:4], .0262, "steel", H, IRON, seg=10, flat=.85, up=(0, 0, 1))
    for x in (-.325, -.375): h.lathe([(.0265, -.008), (.0285, 0), (.0265, .008)], aim((x, 0, .059), (1, 0, 0)), "steel", H, 18, IRON, 0, (.95, .95))
    h.tube([(-.378, .026, .056), (-.405, .036, .052), (-.438, .030, .047), (-.448, 0, .045), (-.438, -.030, .047), (-.405, -.036, .052), (-.378, -.026, .056)], .0062, "steel", H, IRON, seg=8)   # the stirrup
ALL = {"Claymore": (claymore, 1 / .2199), "Dagger": (dagger, 1 / .161), "Scythe": (scythe, 1 / .3404), "Hammer_Double": (hammer, 1 / .2313), "Shield_Round": (shield, 1 / .374), "Wand": (wand, 1.0), "Crossbow": (crossbow, 1.0)}
for name, (fn, k) in ALL.items():
    if opt("only", name) != name: continue
    h = Hero("w_" + name); fn(h); h.make(1024, 6000 if name != "Shield_Round" else 8000, k)
