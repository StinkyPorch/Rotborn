"""The Crystal Warden (2026-12-26): a living geode in slabs of old stone. One arm a fist with a door for a shield, the
other a crystal lance; plates over his heart that open, and a fan of loose crystals hanging in the air behind him.
Run:  blender -b -P tools/blender/boss_warden.py -- [size=1024] [bake=0] [pics=<folder>]
Writes models/enemies/crystal_warden.glb and textures/bosses/crystal_warden_*.png (then to_webp.gd DIR=bosses)."""
import os, sys
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "boss_carve.py"), encoding="utf-8").read(), "boss_carve.py", "exec"))
B_ = {"root": (None, (0, 0, 0)), "hips": ("root", (0, .10, 1.95)), "spine": ("hips", (0, .12, 2.45)), "chest": ("spine", (0, .12, 3.0)),
    "neck": ("chest", (0, -.35, 3.98)), "head": ("neck", (0, -.62, 4.12)), "visor": ("head", (0, -.62, 4.34)), "core": ("chest", (0, -.62, 3.22)),
    "door_l": ("chest", (.88, -.62, 3.3)), "door_r": ("chest", (-.88, -.62, 3.3)), "halo": ("chest", (0, .95, 4.25))}
for s, n in ((1, "_l"), (-1, "_r")):
    B_.update({"clav" + n: ("chest", (s * .55, .1, 3.75)), "arm" + n: ("clav" + n, (s * 1.46, .08, 3.78)), "paul" + n: ("clav" + n, (s * 1.05, .1, 4.05)),
        "fore" + n: ("arm" + n, (s * 1.90, .06, 2.74)), "hand" + n: ("fore" + n, (s * 1.92, -.02, 1.72)),
        "thigh" + n: ("hips", (s * .52, .08, 1.80)), "shin" + n: ("thigh" + n, (s * .68, .0, 1.02)), "foot" + n: ("shin" + n, (s * .74, .08, .30))})
B_.update({"fing_l": ("hand_l", (1.92, -.12, 1.36)), "thumb_l": ("hand_l", (1.62, -.28, 1.55)), "shield": ("fore_l", (2.2, .0, 2.25)), "lance": ("hand_r", (-1.92, -.02, 1.72)),
    "prong_a": ("lance", (-1.92, -.26, 1.62)), "prong_b": ("lance", (-2.16, .1, 1.62)), "prong_c": ("lance", (-1.70, .12, 1.62))})
FAN = 7
for i in range(FAN):
    a = (i - 3) * .40; B_["shard_%d" % i] = ("halo", (math.sin(a) * 1.62, .98 + .05 * abs(i - 3), 4.1 + math.cos(a) * 1.28))
b = Boss("crystal_warden", B_)
SEG = {}   # what each bone reaches to: the skin under the stone follows whichever is near
def seg(n, a, c, r): SEG[n] = (V(a), V(c), r)
seg("hips", (-.3, .1, 1.9), (.3, .1, 1.9), .55); seg("spine", (0, .1, 2.35), (0, .1, 2.7), .5); seg("chest", (-.5, .1, 3.25), (.5, .1, 3.35), .9); seg("neck", (0, -.2, 3.9), (0, -.6, 4.1), .3)
for s, n in ((1, "_l"), (-1, "_r")):
    seg("clav" + n, (s * .8, .1, 3.7), (s * 1.15, .1, 3.72), .4); seg("arm" + n, b.at("arm" + n), b.at("fore" + n), .34); seg("fore" + n, b.at("fore" + n), b.at("hand" + n), .32)
    seg("thigh" + n, b.at("thigh" + n), b.at("shin" + n), .4); seg("shin" + n, b.at("shin" + n), b.at("foot" + n), .36)
def near(p):
    r = {}
    for n, (a, c, w) in SEG.items():
        if (n.endswith("_l") and p.x < -.02) or (n.endswith("_r") and p.x > .02): continue
        if n[:4] in ("thig", "shin") and p.z > 1.95 or n[:3] in ("arm", "for") and abs(p.x) < 1.0: continue
        d = c - a; t = clamp((p - a).dot(d) / max(d.length_squared, 1e-6)); r[n] = 1.0 / max((p - (a + d * t)).length / w, .05) ** 5
    top = sorted(r.items(), key=lambda q: -q[1])[:3]; m = top[0][1]; return {k: v for k, v in top if v > m * .03}

# ---- the dark crystal flesh between the slabs ----
g = [ball((0, .1, 1.95), .58, 3, (1.1, .85, .8)), ball((0, .12, 2.45), .48, 3, (1.05, .85, .9)), ball((0, .16, 3.2), .95, 3, (1.18, .82, .86)), ball((0, .3, 3.6), .75, 3, (1.3, .8, .7)), rod([(0, .0, 3.6), (0, -.3, 3.9), (0, -.55, 4.12)], [.5, .36, .28], 12)]
for s in (1, -1):
    g += [ball((s * 1.2, .1, 3.72), .46), rod([(s * 1.3, .08, 3.72), (s * 1.56, .07, 3.2), (s * 1.78, .06, 2.72), (s * 1.88, .02, 2.2), (s * 1.92, -.02, 1.66)], [.36, .30, .33, .33, .26], 12),
        rod([(s * .48, .08, 1.9), (s * .6, .05, 1.42), (s * .68, .0, 1.02), (s * .72, .04, .6), (s * .74, .08, .22)], [.46, .38, .36, .34, .36], 12)]
skin = thin(melt(g, .055, 5, lambda p, n: .035 * n3(p, 3.5, 2) + .05 * max(0, 1 - abs(n3(p, 2.3, 5)) * 5)), .16)
b.add(skin, "rock", near, .85, (.55, .62, .85))

# ---- stone ----
TRIM = (2.1, 1.85, 1.5); TRIM2 = (1.45, 1.35, 1.25)
def st(geo, bone, xf=None, t=.35, tint=(1, 1, 1)): b.add(geo, "rock", bone, t, tint, xf)
def gem(at, d, n, h, r, seed, bone, **k): cluster(b, bone, at, d, n, h, r, seed, **k)
# hips and belly: overlapping slabs like a broken belt
st(plate([(-.62, .16), (.62, .2), (.55, -.16), (.2, -.36), (-.22, -.34), (-.56, -.14)], .3, .1, .25, .028, .04, 1), "hips", T((0, -.42, 1.98)) @ RX(.1))
st(plate([(-.24, .3), (.26, .28), (.2, -.34), (.02, -.52), (-.2, -.3)], .22, .06, .3, .025, .03, 2), "hips", T((0, -.62, 1.62)) @ RX(.12), .8)
st(plate([(-.66, .2), (.66, .2), (.5, -.2), (-.5, -.2)], .3, .1, .25, .028, .04, 3), "hips", T((0, .62, 2.0)) @ RZ(math.pi))
for s in (1, -1): st(plate([(-.32, .26), (.3, .3), (.36, -.2), (.05, -.48), (-.28, -.26)], .22, .1, .3, .04, .03, 4 + s), "hips", T((s * .74, .05, 1.92)) @ RZ(s * 1.45) @ RX(-.16))
for i, (z, w) in enumerate(((2.32, .56), (2.62, .66))): st(plate([(-w, .16), (0, .22), (w, .16), (w * .86, -.15), (0, -.22), (-w * .86, -.15)], .26, .12, .22, .03, .03, 8 + i), "spine", T((0, -.36 - .06 * i, z)) @ RX(.14))
# the chest: a collar, a back like a cliff, and two doors over the heart
st(plate([(-.98, .1), (-.55, .3), (0, .22), (.55, .3), (.98, .1), (.62, -.2), (0, -.1), (-.62, -.2)], .5, .12, .25, .035, .03, 11), "chest", T((0, -.36, 3.86)) @ RX(-.25))
st(plate([(-1.0, .55), (-.4, .82), (.45, .78), (1.02, .5), (.86, -.5), (.3, -.82), (-.35, -.8), (-.88, -.45)], .55, .2, .3, .035, .05, 12), "chest", T((0, .82, 3.35)) @ RZ(math.pi) @ RX(-.12))
for s in (1, -1):
    st(rock((s * .95, .05, 3.1), (.26, .55, .42), 14 + s, 20, .8, .05), "chest"); n = "_l" if s > 0 else "_r"
    out = [(-.10, .50), (.40, .52), (.52, .2), (.44, -.34), (.12, -.62), (-.16, -.40), (-.30, .05)]
    if s < 0: out = [(-x, z) for x, z in out][::-1]
    st(plate(out, .30, .15, .28, .028, .035, 16 + s), "door" + n, T((s * .46, -.78, 3.26)) @ RZ(s * .30) @ RX(-.06), .55)
    st(plate([(-.16, .3), (.16, .26), (.14, -.3), (-.12, -.34)], .16, .06, .3, .03, .015, 19 + s), "door" + n, T((s * .66, -.98, 3.28)) @ RZ(s * .5), .1, TRIM)
# the heart
b.add(ball((0, -.36, 3.2), .44, 2, (1, .8, 1.1), .1, 2, 3), "light", "chest", 1.0, (.45, .6, .8))
gem((0, -.52, 3.24), (0, -1, .05), 9, .52, .19, 3, "core", spread=.75)
# head: a helm sunk between the shoulders, one slit of light
st(hull([(x * w, y, z) for x in (1, -1) for w, y, z in ((.30, -.80, 4.16), (.36, -.30, 4.12), (.34, -.74, 4.52), (.30, -.28, 4.62), (.20, -.86, 4.60), (.16, -.40, 4.72))], .035), "head", None, .0)
st(hull([(x * w, y, z) for x in (1, -1) for w, y, z in ((.42, -.80, 4.42), (.44, -.55, 4.52), (.0, -1.16, 4.40), (.0, -1.08, 4.62), (.24, -.92, 4.70), (.38, -.60, 4.68), (.16, -.72, 4.80))], .03), "visor", None, .0, TRIM)
st(hull([(x * w, y, z) for x in (1, -1) for w, y, z in ((.33, -.84, 4.24), (.30, -.60, 4.10), (.0, -1.12, 4.22), (.0, -1.08, 3.98), (.14, -1.02, 3.86), (.10, -.70, 3.84), (.22, -.98, 4.20))], .03), "head", None, .0, TRIM2)
b.add(hull([(x * w, y, z) for x in (1, -1) for w, y, z in ((.33, -.84, 4.36), (.0, -1.09, 4.37), (.0, -1.09, 4.27), (.30, -.84, 4.28), (.2, -.7, 4.3))], .008), "light", "head", 1.0)
for s in (1, -1): st(hull([(s * x, y, z) for x, y, z in ((.32, -.86, 4.34), (.36, -.86, 4.02), (.40, -.50, 4.62), (.44, -.45, 4.05), (.30, -.62, 3.92), (.34, -.34, 4.5), (.46, -.62, 4.30))], .03), "head", None, .0, TRIM2)
for i in range(5): k = i - 2; b.add(moved(crystal(.86 - .17 * abs(k), .11, 6, 60 + i), aim((k * .15, -.52 + .03 * abs(k), 4.66 - .03 * abs(k)), (k * .36, .75, 1.0))), "crystal", "head", lambda j, p: clamp((p.z - 4.6) / .6))
# spires out of his back, behind the shoulders
for i, (x, y, z, dx, h, r) in enumerate(((.42, .72, 3.95, .35, 1.25, .2), (-.5, .7, 3.9, -.45, 1.0, .18), (.02, .92, 3.7, .0, 1.1, .2), (.75, .6, 3.6, .9, .8, .15), (-.8, .6, 3.55, -.95, .75, .15), (.3, 1.05, 3.1, .3, .7, .15), (-.34, 1.05, 3.05, -.3, .66, .14))):
    gem((x, y, z), (dx, .75, 1.15), 4, h, r, 70 + i, "chest", spread=.5)
for s, n in ((1, "_l"), (-1, "_r")):
    big = 1.18 if s > 0 else .92
    # shoulders: shelves of stone, one over the other
    for i, (w, z, x, tl) in enumerate(((.84, 4.34, 1.22, .10), (.78, 4.03, 1.52, .36), (.60, 3.70, 1.74, .66))):
        w *= big; out = [(-w, -.3), (-w * .75, .32), (-.1, .46), (w * .7, .34), (w, -.24), (w * .4, -.46), (-w * .45, -.44)]
        st(moved(plate(out, .30, .06, .22, .03, .05, 90 + i + 7 * s), RX(math.pi / 2)), "paul" + n, T((s * x, .06, z)) @ RY(s * tl) @ RZ(math.pi / 2), .25)
    if s > 0: gem((1.25, .12, 4.36), (.45, .15, 1), 6, 1.25, .24, 101, "paul_l", spread=.6); gem((1.68, .3, 4.0), (1, .4, .8), 3, .7, .15, 102, "paul_l")
    else: gem((-1.2, .1, 4.34), (-.5, .3, 1), 5, .8, .17, 103, "paul_r", spread=.65)
    # upper arm
    st(plate([(-.26, .34), (.26, .3), (.22, -.32), (-.2, -.36)], .2, .1, .25, .025, .03, 110 + s), "arm" + n, T((s * 1.86, .06, 3.2)) @ RZ(s * 1.5) @ RX(-.38))
    st(plate([(-.24, .3), (.24, .3), (.2, -.3), (-.2, -.34)], .18, .08, .25, .025, .03, 112 + s), "arm" + n, T((s * 1.5, -.28, 3.18)) @ RY(-s * .42))
    gem((s * 1.84, .38, 2.74), (s * .25, 1, .35), 3, .55, .13, 114 + s, "fore" + n)
    # legs like pillars
    st(plate([(-.32, .4), (.3, .42), (.34, -.1), (.1, -.42), (-.24, -.36)], .24, .12, .28, .028, .035, 120 + s), "thigh" + n, T((s * .60, -.36, 1.46)) @ RX(-.04), .4)
    st(plate([(-.28, .36), (.3, .36), (.28, -.34), (-.24, -.36)], .22, .1, .28, .028, .035, 122 + s), "thigh" + n, T((s * .98, .06, 1.42)) @ RZ(s * 1.5) @ RX(-.1))
    st(rock((s * .68, -.33, 1.04), (.25, .17, .2), 124 + s, 18, .7, .05), "shin" + n, None, .1, TRIM2); gem((s * .70, -.42, 1.12), (s * .15, -.5, 1), 2, .42, .1, 126 + s, "shin" + n)
    st(plate([(-.32, .34), (.32, .34), (.42, -.36), (-.42, -.36)], .26, .12, .22, .028, .035, 128 + s), "shin" + n, T((s * .74, -.30, .62)) @ RX(.06), .5)
    for k in (-1, 1): st(plate([(-.28, .32), (.28, .32), (.36, -.34), (-.36, -.34)], .22, .1, .24, .028, .035, 130 + s + 3 * k), "shin" + n, T((s * .74 + k * .34, .1, .62)) @ RZ(k * 1.55) @ RX(.04), .2)
    st(plate([(-.28, .34), (.28, .34), (.34, -.34), (-.34, -.34)], .2, .1, .24, .028, .035, 138 + s), "shin" + n, T((s * .74, .44, .62)) @ RZ(math.pi), .1)
    st(rock((s * .76, .0, .19), (.44, .52, .17), 140 + s, 24, .85, .05, .25), "foot" + n, None, .0)
    for k in range(3): st(rock((s * .76 + (k - 1) * .27, -.52 - .07 * (k == 1), .14), (.13, .21, .13), 142 + k + 5 * s, 16, .8, .04, .2), "foot" + n, None, .0, TRIM2)
# ---- left: a fist and a door ----
for i, a in enumerate((-.2, 1.2, 2.7, -1.6)):
    st(plate([(-.32, .5), (.3, .52), (.38, -.42), (-.36, -.46)], .26, .1, .2, .028, .04, 150 + i), "fore_l", T((1.9 + math.sin(a) * .37, -.0 - math.cos(a) * .36, 2.12)) @ RZ(a) @ RX(.05), .35)
door = [(-.46, 1.02), (-.1, 1.3), (.34, 1.12), (.54, .5), (.56, -.42), (.3, -1.0), (-.08, -1.22), (-.44, -.86), (-.6, -.2), (-.58, .5)]
st(plate(door, .24, .16, .2, .028, .04, 156), "shield", T((2.46, -.06, 2.28)) @ RZ(1.5), .75)
st(plate([(x * .56, z * .5) for x, z in door], .16, .08, .3, .035, .02, 157), "shield", T((2.68, -.06, 2.34)) @ RZ(1.5), .1, TRIM)
for i, (y, z, d) in enumerate(((.42, 3.1, (.2, .5, 1)), (-.36, 3.35, (.2, -.3, 1)), (.52, 1.5, (.2, .8, -.5)), (-.5, 1.4, (.2, -.7, -.7)))): gem((2.5, y, z), d, 3, .5, .11, 160 + i, "shield")
gem((2.70, -.06, 2.36), (1, 0, .12), 6, .26, .17, 158, "shield", spread=1.1)
st(rock((1.94, -.06, 1.56), (.36, .36, .28), 166, 22, .85, .05), "hand_l", None, .2)
for k in range(4): st(rock((2.02 - .02 * k, -.36 + .2 * k, 1.27), (.17, .12, .17), 167 + k, 16, .8, .04), "fing_l", None, .0, TRIM2); st(rock((1.86 - .02 * k, -.35 + .195 * k, 1.12), (.17, .11, .12), 171 + k, 16, .8, .04), "fing_l", None, .0, (1.05, 1.05, 1.05))
st(rock((1.62, -.34, 1.40), (.12, .14, .22), 176, 16, .75, .04, 0, (0, -.2, 0)), "thumb_l", None, .0, TRIM2)
# ---- right: the lance, held in a cuff of stone, three prongs that open round it ----
for i, a in enumerate((.3, 1.75, 3.2, -1.2)):
    st(plate([(-.28, .46), (.28, .5), (.36, -.36), (.0, -.52), (-.34, -.4)], .24, .1, .2, .028, .04, 180 + i), "fore_r", T((-1.9 + math.sin(a) * .34, .0 - math.cos(a) * .33, 2.12)) @ RZ(a) @ RX(.06), .5)
st(rock((-1.92, -.0, 1.68), (.34, .34, .2), 186, 22, .85, .05), "hand_r", None, .9)
D = V((0, 0, -1)); b.add(moved(crystal(2.35, .27, 6, 190, .5, .8, 1.5), aim((-1.92, -.02, 1.62), D)), "crystal", "lance", lambda i, p: clamp((1.62 - p.z) / 2.0))
for n, h, r, dx, dy in (("prong_a", 1.15, .13, .0, -.30), ("prong_b", 1.0, .12, -.28, .12), ("prong_c", .95, .115, .25, .14)):
    b.add(moved(crystal(h, r, 6, 191 + int(h * 100), .4), aim(b.at(n) + V((0, 0, .1)), (dx * .55, dy * .55, -1))), "crystal", n, lambda i, p, h=h: clamp((1.66 - p.z) / h))
    b.add(moved(crystal(h * .55, r * .8, 6, 291 + int(h * 100), .4), aim(b.at(n) + V((dx * .4, dy * .4, .12)), (dx * 1.4, dy * 1.4, -1))), "crystal", n, lambda i, p, h=h: clamp((1.66 - p.z) / h))
# ---- the fan behind him ----
for i in range(FAN):
    n = "shard_%d" % i; a = (i - 3) * .40; h = 1.42 - .11 * abs(i - 3) + (.12 if i % 2 else 0); d = V((math.sin(a), .0, math.cos(a))); c = b.at(n)
    L = V((math.cos(a), 0, -math.sin(a))); q = random.Random(210 + i); P = [c + d * h * .68 + L * .01, c - d * h * .36]
    for j in range(6): g = TAU * j / 6 + .3; o = L * math.cos(g) * .19 + V((0, math.sin(g) * .11, 0)); P += [c + o * q.uniform(.9, 1.1) + d * h * q.uniform(.12, .26), c + o * .82 - d * h * q.uniform(.04, .1)]
    b.add(hull(P, .014), "crystal", n, lambda j, p, c=c, d=d, h=h: .25 + .75 * clamp((p - c).dot(d) / h * 1.5 + .1))
ob = make(b)
if opt("pics", ""): look(b, ob, os.path.join(opt("pics", ""), "warden"), ((.45, .08, 13.0, 2.75), (0, .02, 13.0, 2.75), (2.5, .15, 13.0, 2.75), (.35, .1, 5.5, 3.6)))
