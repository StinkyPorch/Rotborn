# The sounds of the three root openings (openings.gd "heart", "haul", "line"), one piece each. As in make_openings.py the
# times come from openings.gd; TIMES below stands in for a key that is not there.
#   blender -b -P tools/blender/make_roots.py -- <sounds folder> [names...]
# heart: A minor, F, G, C, a string more with every beat. haul: seven letters are a little tune, then three tugs, the last one held.
# line: one bowed voice from the first stroke to the crown. All three leave quietly, in A minor, for the title tune.
import os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "make_openings.py"), encoding="utf8").read(); exec(src[:src.index("if __name__")])
TIMES = {
    "heart": {"grow": 0.25, "beats": [0.3, 0.58, 1.15, 1.43, 2.0, 2.28], "prongs": [2.6, 2.72, 2.84], "lands": 3.0, "glint": 3.35, "ready": 3.95},
    "haul": {"reach": [0.25, 0.95], "pulls": [1.25, 1.42, 1.59, 1.76, 1.93, 2.10, 2.27], "order": [3, 1, 5, 0, 6, 2, 4], "tugs": [2.75, 3.0, 3.25], "burst": 3.5, "lands": 4.08, "glint": 4.45, "ready": 5.05},
    "line": {"marks": [0.3, 0.68, 0.96, 1.22, 1.47, 1.71, 1.94, 2.16], "drawn": 2.85, "lands": 2.95, "glint": 3.3, "ready": 3.9}}
for k_, v_ in TIMES.items(): TT.setdefault(k_, v_)
beat_ = heart     # the heart's own sound; the piece below takes the name
thumb_ = kalimba
def kalimba(m, hard=1.0): x = thumb_(m, hard); return x * np.clip((len(x) - np.arange(len(x))) / (1.1 * SR), 0, 1) ** 1.5   # low notes ring longer than their sample: let them fade, not stop

# ---- sounds ----
def held(x, s, r=.05):   # a note let go after s seconds
    t = np.arange(len(x)) / SR; y = x * np.where(t > s, np.exp(-np.maximum(0, t - s) / r), 1); return y[:int((s + 7 * r) * SR)]
def bow(m, s, fc=900, a=.12, r=.10, grow=(1, 1)):   # a few strings on one note: no decay, a slow shiver
    t = T_(s + r); v = .05 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - .2) / .3, 0, 1); y = sum(osc("saw", hz(m + k + v), p) for k, p in ((-.07, 0), (0, .37), (.06, .71))) / 2.2
    return lp(lp(y, fc), fc * 2.2) * np.minimum(1, t / a) * np.interp(t, (0, s), grow) * np.clip((s + r - t) / r, 0, 1) ** 1.5
def pad_(m, s, fc=1300, d=1.5): t = T_(s); return tone(m, s, "saw", fc, .03, d, .06) * np.minimum(1, (s - t) / .6)
def gold(names="C7 G7 C7 E8"):   # the crown's metal, tuned so that it sits in the chord
    t = T_(1.3); return sum(g * np.sin(2 * np.pi * hz(midi(s)) * (1 + .0006 * np.sin(2 * np.pi * 5 * t)) * t) * np.exp(-t / d) for s, (g, d) in zip(names.split(), ((1, .34), (.5, .22), (.5, .6), (.16, .10)))) * np.minimum(1, t / .0015)
def spark(s, d=.22): t = T_(.9); f = hz(midi(s)); return (np.sin(2 * np.pi * f * t) + .18 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / .05)) * np.exp(-t / d) * np.minimum(1, t / .002) * np.minimum(1, (.9 - t) / .1)
def creak(a, b, s, rough=.5, seed=1):   # a root under strain: it sticks and slips, each slip a small knock in hollow wood
    r = np.random.default_rng(seed); t = T_(s); f = a * (b / a) ** (t / s) * (1 + rough * .25 * lp(r.standard_normal(len(t)), 9) / .012 * .3); ph = np.cumsum(np.maximum(8, f)) / SR; hit = np.zeros(len(t)); q = np.flatnonzero(np.diff(np.floor(ph)) > 0); hit[q] = r.uniform(.5, 1, len(q))
    y = 0
    for fc, d, g in ((340, .016, 1.0), (760, .010, .8), (1480, .006, .45)): k = T_(.08); y = y + g * np.convolve(hit, np.sin(2 * np.pi * fc * k) * np.exp(-k / d))[:len(t)]
    return y * np.minimum(1, t / .02) * np.minimum(1, (s - t) / .03)
def stretch(a, b, s, wob=.03):   # something elastic, pulled
    t = T_(s); f = a * (b / a) ** ((t / s) ** 1.6) * (1 + wob * np.sin(2 * np.pi * 23 * t) * t / s); return lp(osc("tri", f) + .35 * osc("p0.25", f), 2400) * np.minimum(1, t / .01) * np.minimum(1, (s - t) / .02) * (.35 + .65 * t / s)
def grunt(m, s=.12, up=3.0, vow=((430, 1.0), (1150, .55), (2500, .16))):   # a tiny throat that means it
    t = T_(s); f = hz(m + up * t / s) * (1 + .035 * np.sin(2 * np.pi * 38 * t)); b = osc("saw", f); e = np.minimum(1, t / .012) * np.minimum(1, (s - t) / .025) ** .7; return sum(g * hp(lp(b, fc * 1.3), fc * .75) for fc, g in vow) * e * 1.6
def soil(s=.25, d=.06, fc=1500, seed=1):   # crumbs
    r = np.random.default_rng(seed); n = int(s * SR); g = np.zeros(n); q = (r.random(60) ** 1.8 * n * .9).astype(int); g[q] = r.uniform(-1, 1, 60); t = T_(s); return lp(hp(np.convolve(g, np.exp(-np.arange(300) / 45) * r.standard_normal(300))[:n], 350), fc) * np.exp(-t / d) * np.minimum(1, (s - t) / .02)

class Root(Mix):   # a Mix that remembers its notes, and knows the quiet way out
    def __init__(self, kind): super().__init__(kind); self.kind = kind; self.log = []; self.low = []
    def __call__(self, t, x, g=1.0, pan=0.0, w=.5): k = max(1, min(len(x) // 4, int(.02 * SR))); super().__call__(t, x * np.minimum(1, (len(x) - np.arange(len(x))) / k), g, pan, w)   # nothing ends on a click
    def note(self, t, s, x, g=1.0, pan=0.0, w=.5):   # s: its name, for the check at the end
        n = int(.02 * SR); e = np.sqrt(np.convolve(x ** 2, np.ones(n) / n, "same")); on = np.flatnonzero(e > .22 * e.max()); self.log.append((t, t + on[-1] / SR, midi(s), g * e.max())); self(t, x, g, pan, w)
    def hush(self, a, b, g=.1, down=.03, up=.004): self.low.append((a, b, g, down, up))   # everything holds its breath from a to b, room and all
    def crown(self, chord_, voice, hard=1.0, fc=1400, metal="C7 G7 C7 E8"):   # it is on
        t = self.c["lands"]; e = self.open + .35 - t; self(t, KIT["K"], .8 * hard, 0, .12); self(t, sweep(130, 65, .4), .40 * hard, 0, .1); self.note(t, metal[:2], gold(metal), .13, .1, .8); self.note(t + .15, metal[:2], gold(metal), .04, -.15, .9)
        for i, s in enumerate(chord_): self.note(t + .011 * i, s, voice(midi(s)), .36 - .015 * i, (i > 0) * (-.5 + .14 * i), .7); self.note(t, s, pad_(midi(s), e, fc), .17 if i else .13, (-.7, .7)[i % 2] * (i > 0), .5)
    def glint(self, t, names, g=.13, pan=.2):
        for i, s in enumerate(names): self.note(t + .05 * i, s, spark(s), g * (1 - .12 * i), pan + .1 * i, 1.0)
    def signs(self, three, two, voice, g=.06, gv=1.0, at=1.55):   # three signs arrive, the logo comes to rest
        for i, s in enumerate(three): self.note(self.open + at + .1 * i, s, held(voice(midi(s), .3), .35, .12), g * gv, -.35 + .12 * i, .7)
        for i, s in enumerate(two): self.note(self.open + 1.95 + .15 * i, s, held(kalimba(midi(s), .25), .5, .15), g * 1.3, .15 + .1 * i, .7); self.note(self.open + 1.95 + .15 * i, s, held(tone(midi(s), .7, "tri", 900, .03, .3), .5, .05), g * .5, -.1, .6)
        self.glint(self.open + 2.05, ("E7", "A7"), .022, .3)
    def done(self, room=.5, secs=2.2, echo=.25):
        y = super().done(room, secs, echo); t = np.arange(self.n) / SR; g = np.ones(self.n)
        for a, b, v, down, up in self.low: g = np.minimum(g, np.interp(t, (a - down, a, b - up, b), (1, v, v, 1)))
        return y * (g * np.interp(t, (self.open + 2.3, self.open + 2.75, self.open + TAIL), (1, .35, 0)))[:, None]

def heart():
    m = Root("heart"); c = m.c; b = c["beats"]; r2 = np.random.default_rng(4); end = c["prongs"][0] - .10
    for i, t in enumerate(b): m(t, beat_(), (.95, .62)[i % 2] * (.8 + .05 * i) * (.62 + .07 * i), 0, .2); m(t, lp(noise(.06), 420) * exp_(.06, .015), .5, 0, .3); m(t, taiko(1.25), .10 + .02 * i, 0, .3)
    # the strings: when a voice starts, and what it plays in A minor, F and G
    edge = (c["grow"], b[2], b[4], end)
    for i, (on, line_) in enumerate(((edge[0], "A2 F2 G2"), (b[1], "E3 C3 D3"), (b[2], "- A3 B3"), (b[3], "- C4 D4"), (b[4], "- - G4"), (b[5], "- - B4"))):
        for j, s in enumerate(line_.split()):
            if s != "-": t = max(on, edge[j]); L = edge[j + 1] - t; m.note(t, s, bow(midi(s), L - .04, 480 + 170 * i + 130 * j, .22 if t == on else .05, .05, (.5 + .2 * j, .7 + .2 * j)), .22 if i else .17, (0, -.45, .45, -.7, .7, .2)[i], .35)
    # every beat sends its light outwards: one note in the middle, its echo at both sides
    for i, (t, s, far) in enumerate(zip(b, ("E4", "A4", "A4", "C5", "B4", "D5"), ("A4", "E5", "C5", "F5", "D5", "G5"))):
        nx = (b + [end + .1])[i + 1] - t; m.note(t, s, held(kalimba(midi(s), .8), nx - .05), .36 + .02 * i, 0, .5)
        for k, p in ((1, .45), (2, .85)): m.note(t + .07 * k, far, held(kalimba(midi(far), .4), nx - .07 * k - .05, .04), .13 / k, p, .6); m.note(t + .07 * k, far, held(kalimba(midi(far), .4), nx - .07 * k - .05, .04), .13 / k, -p, .6)
    for t, ids, ns in ((b[2], (0, 1), "F4 A4"), (b[4], (2, 3, 4), "G4 B4 D5"), (b[5], (5, 6), "D5 G5")):   # the word fills, a third at a time
        for k, (i, s) in enumerate(zip(ids, ns.split())): m.note(t + .035 * k, s, held(chip(midi(s)), .2, .03), .13, PX(i), .4)
        m(t, air(.5, 300, 1900), .09, PX(ids[1]), .4)
    for i in range(54): u = np.clip((i + r2.uniform(-.9, .9)) / 53, 0, 1) ** .85; m(c["grow"] + (end - .1 - c["grow"]) * u, lp(crackle(), 5000), r2.uniform(.02, .07), r2.uniform(-1, 1) * (.15 + .85 * u), .5)
    for t, s, p in zip(c["prongs"], ("D5", "G5", "B5"), (-.3, 0, .3)): m.note(t, s, held(kalimba(midi(s), .8), c["lands"] - t - .07, .025), .17, p, .4); m(t, pop(1.5), .12, p, .2)
    m.hush(end + .02, c["prongs"][0], .15); m.hush(c["lands"] - .05, c["lands"], .15)
    m.crown(("C3", "G3", "C4", "E4", "G4", "C5", "E5"), kalimba, 1.0, 1300); m.note(c["lands"], "C6", kalimba(midi("C6"), .8), .30, .1, .8); m(c["lands"], beat_(), .7, 0, .2); m(c["lands"] + .28, beat_(), .34, 0, .2)
    m.glint(c["glint"], ("E7", "G7", "C8"))
    m(m.open, air(1.25, 240, 1900), .32, 0, .5); m.note(m.open, "A3", bow(midi("A3"), 1.1, 500, .5, .6, (1, .5)), .05, -.5, .6); m.note(m.open, "E4", bow(midi("E4"), 1.1, 600, .5, .6, (1, .5)), .05, .5, .6)
    for i in range(16): m(m.open + .05 + 1.1 * i / 16, lp(crackle(), 3500), .035 * (1 - i / 18), r2.uniform(-.9, .9), .7)                 # threads letting go, fewer and fewer
    m.signs(("A4", "C5", "E5"), ("E4", "A4"), kalimba); return m.done(.5, 2.4, .28)
def heave(a, top, s, up=.08):   # something elastic pulled up, and sagging back
    t = T_(s); u = np.where(t < up, np.sin(np.pi / 2 * np.minimum(1, t / up)), .5 + .5 * np.cos(np.pi * np.clip((t - up) / (s - up), 0, 1))); return lp(osc("tri", a * (top / a) ** u), 1500) * (.25 + .75 * u) * np.minimum(1, t / .008) * np.minimum(1, (s - t) / .05)
def earth(s, lo=300, seed=1): r = np.random.default_rng(seed); return hp(lp(lp(r.standard_normal(int(s * SR)), lo), lo), 55) * 4   # soil on the move, low and soft
def heave(a, top, s, up=.08):   # something elastic pulled up, and sagging back
    t = T_(s); u = np.where(t < up, np.sin(np.pi / 2 * np.minimum(1, t / up)), .5 + .5 * np.cos(np.pi * np.clip((t - up) / (s - up), 0, 1))); return lp(osc("tri", a * (top / a) ** u), 1500) * (.25 + .75 * u) * np.minimum(1, t / .008) * np.minimum(1, (s - t) / .05)
def earth(s, lo=300, seed=1): r = np.random.default_rng(seed); return hp(lp(lp(r.standard_normal(int(s * SR)), lo), lo), 55) * 4   # soil on the move, low and soft
def haul():
    m = Root("haul"); c = m.c; r2 = np.random.default_rng(6); tg = c["tugs"]; P = c["pulls"]; dig = c["reach"][1]; u = c["burst"]; on = c["lands"]; F = on - u
    m(.02, earth(.62, 260, 2) * hump(.62), .42, 0, .25); m.note(.05, "C3", bow(midi("C3"), .45, 420, .25, .25, (.5, 1)), .12, 0, .3)                          # the hill rises
    L = dig - .08 - c["reach"][0]; m(c["reach"][0], stretch(420, 190, L, .01) * hump(L), .10, -.3, .5); m(c["reach"][0] + .05, air(L, 1400, 400), .10, .3, .4)   # roots come down
    for i in range(3): m.note(dig - .10 + .05 * i, ("G3", "E3", "C3")[i], held(pizz(midi(("G3", "E3", "C3")[i]), .5), .12, .04), .24, (-.5, .5, 0)[i], .3); m(dig - .10 + .05 * i, lp(soil(.2, .05, 1200, i), 1200), .28, (-.5, .5, 0)[i], .2)
    for i, (t, s) in enumerate(zip(P, ("C5", "G4", "A4", "E5", "D5", "E5", "G5"))):   # the tune
        p = PX(c["order"][i]); z = .13 if i < 6 else .26; m(t - .05, stretch(hz(midi(s) - 12) * .75, hz(midi(s) - 12), .05, 0), .07, p, .2)
        m.note(t, s, held(kalimba(midi(s), .9), z, .035), .46, p, .45); m.note(t, s, held(pizz(midi(s), .9), z, .035), .40, p, .4); m.note(t, s, held(chip(midi(s)), .09, .025), .17, p, .3)
        m(t, pop(.95 + .06 * i), .36, p, .15); m(t + .03, soil(.5, .14, 1500, i + 9), .13, p, .2)
        if i % 2 == 0: s = ("C3", "A2", "G2", "G2")[i // 2]; m.note(t, s, tuba(midi(s), .10), .42, 0, .12); m(t, KIT["K"], .22, 0, .05)
    for i, (t, s, top) in enumerate(zip(tg[:2], ("G2", "A2"), (290, 350))):   # two tugs: up, and it sags back
        m.note(t, s, tuba(midi(s), .09), (.44, .54)[i], 0, .1); m(t, heave(150 + 20 * i, top, .21), (.30, .38)[i], 0, .2); m(t, KIT["K"], (.20, .28)[i], 0, .05); m(t, earth(.22, 420, 20 + i) * hump(.22), (.30, .42)[i], 0, .15); m(t + .01, grunt(midi(("G3", "A3")[i]), .09, 2), (.07, .10)[i], -.1, .2)
    t = tg[2]; L = u - .05 - t; w = T_(L); shake = (.72 + .28 * np.sin(2 * np.pi * np.cumsum(15 + 11 * w / L) / SR)) * (.55 + .45 * w / L) * np.minimum(1, (L - w) / .012)     # the third is held, and shakes
    m.note(t, "B2", tuba(midi("B2"), L)[:len(w)] * shake, .84, 0, .1); m(t, stretch(190, 560, L, .035) * shake, .62, 0, .15); m(t, earth(L, 600, 23) * shake, .7, 0, .1); m(t, KIT["K"][:len(w)], .32, 0, .05); m(t + .02, grunt(midi("D4"), L - .02, 6), .44, -.1, .2)
    m.note(tg[1] + .07, "E7", held(spark("E7", .07), .08, .02), .035, .1, .5)
    for i, s in enumerate(("D7", "G7", "B7")): m.note(t + .05 + .045 * i, s, held(spark(s, .07), .06, .015), .05, -.1 + .1 * i, .5)                         # gold, under the soil
    m.hush(P[-1] + .36, tg[0], .10, .08); m.hush(tg[0] + .22, tg[1], .35, .02); m.hush(tg[1] + .22, tg[2], .25, .02); m.hush(u - .04, u, .004, .012, .003); m.hush(on - .07, on, .12, .05)
    m(u, pop(.5), 1.3, 0, .25); m(u, pop(1.0), .6, 0, .25); m(u, KIT["K"], .5, 0, .1); m(u, sweep(180, 72, .28), .42, 0, .1); m(u, lp(noise(.4), 1100) * exp_(.4, .055), .75, 0, .25)
    for k in (-1, 1): m(u + .02, soil(.55, .17, 1900, 41 + k), .34, .5 * k, .3)
    for i, s in enumerate(("G4", "B4", "D5", "G5")): m.note(u + .05 + .04 * i, s, held(kalimba(midi(s), .6), .07, .03), .17, -.45 + .3 * i, .4); m.note(u + .05 + .04 * i, s, held(chip(midi(s)), .05, .02), .08, -.45 + .3 * i, .3)   # the word hops
    w = T_(F); arc = np.sin(np.pi * w / F); m(u, np.sin(2 * np.pi * np.cumsum(587 + 588 * arc) / SR) * hump(F), .07, 0, .5); m(u + .06, air(F - .1, 900, 2600), .10, 0, .3)          # one turn in the air
    for i, s in enumerate(("G6", "B6", "D7", "G7", "D7", "B6")): m.note(u + .16 + .055 * i, s, held(spark(s, .06), .05, .015), .045, .55 * np.cos(i * 1.05), .6)
    m.crown(("C3", "G3", "C4", "E4", "A4", "C5", "E5"), kalimba, 1.0, 1600); m(on, pop(.6), .35, 0, .2)
    for i, s in enumerate(("C4", "E4", "C5", "E5")): m.note(on, s, lead(midi(s), .30, None, "p0.5"), .10, -.45 + .3 * i, .4)
    m.note(on, "C3", tuba(midi("C3"), .24), .30, 0, .15)
    for i in range(9): s = ("C7", "E7", "A7", "E7", "C8")[i % 5]; m.note(on + .03 + .5 * (i / 8) ** 1.4, s, held(spark(s, .08), .12, .03), .05 * (1 - .085 * i), (-1) ** i * (.3 + .06 * i), .7)   # sparks
    m(on + .12, earth(.75, 240, 30) * hump(.75), .20, 0, .2); m(on + .12, sweep(150, 88, .7, 1.2) * hump(.7), .07, 0, .1)                                        # the hill goes back down
    m.glint(c["glint"], ("E7", "A7", "C8"))
    R = m.open; t = R + .03; m(t, heave(170, 250, .14, .05), .09, .1, .3); m.note(t, "A3", held(pizz(midi("A3"), .5), .1, .04), .14, .1, .4)                       # a tug at the sheet, and it falls
    L = 1.13; cl = hp(lp(noise(L), 1400), 260) * np.interp(T_(L), (0, .18, .5, L), (0, .8, 1, 0)) ** 1.3; cl *= .75 + .25 * np.interp(T_(L), np.linspace(0, L, 22), r2.uniform(-1, 1, 22))
    for k in (-1, 1): m(R + .12, cl if k < 0 else np.roll(cl, 900) * np.minimum(1, T_(L) / .1), .25, .5 * k, .35)
    m(R + .1, air(1.15, 1300, 320), .12, 0, .5); m.signs(("C5", "E5", "A5"), ("E4", "A4"), lambda a, h=1.0: pizz(a, .6), gv=2.6, at=1.6); return m.done(.35, 1.7, .17)
def line():
    m = Root("line"); c = m.c; k = c["marks"]; t0 = k[0]; end = c["drawn"]; n = int((end + .05 - t0) * SR); t = np.arange(n) / SR + t0
    two = ("A4 E5", "C5 A4", "F5 C5", "E5 G5", "D5 B4", "E5 A5", "G5 D5"); p = np.full(n, float(midi("A4"))); say = []
    for i, w in enumerate(two): a, b = k[i], k[i + 1]; say += [(a, w.split()[0]), (a + .58 * (b - a), w.split()[1])]
    run = ("G4", "B4", "D5", "G5", "B5", "G5", "D6", "B5", "G6")      # round the cap, then the three points
    for i, s in enumerate(run): say.append((k[7] + (end - k[7]) * i / len(run), s))
    for a, s in say: p[t >= a] = midi(s)
    w = np.hanning(int(.050 * SR)); w /= w.sum(); q = len(w); p = np.convolve(np.pad(p, q, "edge"), w, "same")[q:-q]; speed = np.abs(np.gradient(p)) * SR
    f = hz(p + .16 * np.sin(2 * np.pi * 5.8 * t) * np.clip((t - t0) / .5, 0, 1)); amp = np.interp(t, (t0, t0 + .05, k[3], k[6], k[7] + .1, end - .03, end + .04), (0, .6, .9, 1, .8, .45, 0))
    for a in k[:7]: amp *= 1 + .25 * np.exp(-np.maximum(0, t - a) / .07) * (t >= a) * np.minimum(1, np.maximum(0, t - a) / .01)
    x = lp(.55 * osc("saw", f) + .45 * osc("p0.25", f * 1.003, .2) + .6 * osc("tri", f), 3000) * amp; pan = np.interp(t, (k[0], k[6], k[7], (k[7] + end) / 2, end), (-.62, .62, .6, -.3, .1))
    for side, g in ((-1, np.cos((pan + 1) * np.pi / 4)), (1, np.sin((pan + 1) * np.pi / 4))): m(t0, x * g, .30, side, .5)
    pen = lp(hp(noise(n / SR + .01)[:n], 1500), 4200) * lp(.25 + np.minimum(1, speed / 90), 30) * np.minimum(1, amp * 2); m(t0, pen, .10, 0, .3)
    for i, ch in enumerate(("A3 C4 E4", "A3 E4", "F3 A3 C4", "C3 G3 E4", "G3 B3 D4", "A3 C4 E4", "G3 B3 D4", "G2 D3 G3")):   # a pluck where each letter begins
        nx = (k + [c["lands"]])[i + 1]
        for j, s in enumerate(ch.split()): m.note(k[i] + .012 * j, s, held(pizz(midi(s), .8), min(.45, nx - k[i] - .06), .03), .34 - .05 * j, PX(min(6, i)) * .8, .4)
        m.note(k[i], ch.split()[0], held(kalimba(midi(ch.split()[0]) , .5), min(.4, nx - k[i] - .06), .03), .18, 0, .4); m(k[i], KIT["H"], .12, PX(min(6, i)), .2)
    m.hush(end + .03, c["lands"], .10, .05)
    m.crown(("C3", "G3", "E4", "G4", "B4", "D5", "G5"), lambda a: pizz(a) * .6 + kalimba(a, .8)[:SR] * .7 * np.minimum(1, (1 - T_(1.0)) / .2), .8, 1900, "G6 D7 G6 B7")
    for i, s in enumerate(("E5", "G5", "D6", "G6")): m.note(c["lands"] + .035 * i, s, held(bell(midi(s), .3), .5, .15), .10, -.3 + .2 * i, .8)
    m.glint(c["glint"], ("G7", "B7", "D8"))
    ring = T_(.40); R = m.open; y = lp(osc("tri", hz(midi("E4") + 12 * np.clip(ring / .35, 0, 1) ** 1.2)), 2200) * hump(.40); m(R, y, .10, .2 , .6); m(R, lp(hp(noise(.40), 1400), 3800) * hump(.40), .05, -.2, .4)    # one more stroke, round the logo
    m(R + .22, air(1.1, 300, 2400), .20, 0, .5); m.signs(("A4", "E5", "A5"), ("C5", "E5"), lambda a, h=1.0: pizz(a, .7), gv=2.6); return m.done(.5, 2.2, .245)

def clashes(m):   # notes a semitone apart (or a major seventh, a minor ninth) that ring together
    out = []
    for i, a in enumerate(m):
        for b in m[i + 1:]:
            both = min(a[1], b[1]) - max(a[0], b[0])
            if abs(a[2] - b[2]) in (1, 11, 13) and both > .06 and min(a[3], b[3]) > .03: out.append("%.2f %d/%d %.2fs" % (max(a[0], b[0]), a[2], b[2], both))
    return out
if __name__ == "__main__":
    import aud
    a = sys.argv[sys.argv.index("--") + 1:]; OUT = a[0]; made = []; old = Root.done
    def done_(self, *v): made.append(self); return old(self, *v)
    Root.done = done_
    for k in a[1:] or TIMES:
        x = level({"heart": heart, "haul": haul, "line": line}[k](), -15); m = made[-1]
        aud.Sound.buffer(x.astype(np.float32).copy(order="C"), SR).write(os.path.join(OUT, "open_" + k + ".ogg"), SR, aud.CHANNELS_STEREO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 160000)
        e = [20 * np.log10(np.sqrt((x[int(v * SR):int((v + .1) * SR)] ** 2).mean()) + 1e-6) for v in np.arange(0, len(x) / SR - .1, .1)]
        f = np.abs(np.fft.rfft(x.mean(1))) ** 2; q = np.fft.rfftfreq(len(x), 1 / SR); bands = [100 * f[(q >= lo) & (q < hi)].sum() / f.sum() for lo, hi in ((0, 120), (120, 500), (500, 2000), (2000, 6000), (6000, 20000))]
        print("SND %-6s %.2fs %.1f dB peak %.2f bands %s lands %.2f open %.2f" % (k, len(x) / SR, heard(x), np.abs(x).max(), " ".join("%.0f" % v for v in bands), m.c["lands"], m.open))
        for i in range(0, len(e), 10): print("    %d s: %s" % (i // 10, " ".join("%4.0f" % v for v in e[i:i + 10])))
        print("    clashes:", clashes(m.log) or "none")
