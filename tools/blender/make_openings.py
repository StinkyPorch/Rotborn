# The sounds of the eight other openings (2027-01-01; openings.gd), one piece each. The times are read from openings.gd, so
# picture and sound can't drift apart. All of them end in the title tune's key (A minor / C).
#   blender -b -P tools/blender/make_openings.py -- <sounds folder> [names...]
import os, sys, re, json, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "make_intro.py")).read().replace("os.path.abspath(__file__)", "os.path.abspath(HERE + '/x')"); exec(src[:src.index("def track(")])
g_ = open(os.path.join(HERE, "..", "..", "openings.gd"), encoding="utf8").read(); g_ = g_[g_.index("const T := ") + 11:]; TT = json.loads(g_[:g_.index("}}") + 2])
TAIL = 3.9
def noise(s): return rng.standard_normal(int(s * SR))
def exp_(s, d, a=.002): t = T_(s); return np.exp(-t / d) * np.minimum(1, t / a)
def swell(s, p=2.0): u = np.linspace(0, 1, int(s * SR)); return u ** p * np.minimum(1, (1 - u) * s / .02)
def hump(s): u = np.linspace(0, 1, int(s * SR)); return np.sin(np.pi * u) ** 1.5
def tone(m, s, kind="saw", fc=1500, a=.05, d=1.4, det=.06):
    t = T_(s); y = sum(osc(kind, np.full(len(t), hz(m + k)), .3 * i) for i, k in enumerate((-det, 0, det))) / 2; return lp(y, fc) * np.minimum(1, t / a) * np.exp(-t / d) * np.minimum(1, (s - t) / .05)
def choir(m, s, a=.25, d=2.0, vow=((520, 1.0), (900, .6), (2600, .18))):   # "ooh" to "aah"
    t = T_(s); y = 0
    for k, ph in ((-.09, 0), (.0, .3), (.08, .6)): y = y + osc("saw", hz(m + k) * 2 ** (.12 / 12 * np.sin(2 * np.pi * (4.7 + k) * t + ph * 6)), ph)
    return sum(g * hp(lp(y, f * 1.18), f * .84) for f, g in vow) * np.minimum(1, t / a) * np.exp(-t / d) * np.minimum(1, (s - t) / .08)
def pizz(m, hard=1.0):   # a plucked string
    f = hz(m); n = int(1.0 * SR); p = max(2, int(SR / f)); b = lp(rng.standard_normal(p), 5200 * hard); y = np.zeros(n); y[:p] = b
    for i in range(p, n, p):   # a whole turn at once
        q = y[i - p:i]; z = .5 * (q + np.roll(q, 1)) * .985; y[i:i + p] = z[:min(p, n - i)]
    return y / max(1e-6, np.abs(y).max()) * np.exp(-T_(1.0)[:n] / .35)
def taiko(k=1.0): t = T_(1.0); f = 62 * k * (1 + 1.3 * np.exp(-t / .025)); return np.tanh(1.6 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / .26)) + .25 * lp(noise(1.0), 900) * np.exp(-t / .02)
def block(f=900): t = T_(.16); return (np.sin(2 * np.pi * f * t) + .5 * np.sin(2 * np.pi * f * 2.71 * t)) * np.exp(-t / .022)
def steel(k=1.0, s=1.3):   # a blade drawn through air, and how it sings after
    t = T_(s); w = hp(noise(s), 2600) * np.exp(-((t - .035) / .03) ** 2) * .7; y = sum(g * np.sin(2 * np.pi * f * k * t * (1 + .002 * np.sin(2 * np.pi * 6 * t))) * np.exp(-t / d) for f, g, d in ((2350, .35, .5), (3710, .30, .35), (5230, .22, .22), (7900, .12, .1)))
    return w + y * np.clip((t - .02) / .02, 0, 1)
def snap(): t = T_(.3); return np.tanh(2.2 * (hp(noise(.3), 1500) * np.exp(-t / .008) + 1.1 * np.sin(2 * np.pi * 310 * t) * np.exp(-t / .03) + .8 * np.sin(2 * np.pi * 131 * t) * np.exp(-t / .07)))
def burp():
    t = T_(.62); f = 92 * (1 - .32 * t / .62) * (1 + .16 * np.sign(np.sin(2 * np.pi * 31 * t)) * .5 + .05 * np.sin(2 * np.pi * 13 * t)); b = osc("saw", f); o = np.sin(np.pi * np.minimum(1, t / .55)) ** .5; y = 0
    for fc, g in ((430, 1.0), (880, .75), (2300, .22)): y = y + g * hp(lp(b, fc * 1.3), fc * .75)
    return y * o * 2.0
def step_(k=1.0): t = T_(.05); return (np.sin(2 * np.pi * (380 * k) * (1 - 3 * t) * t) + .6 * lp(noise(.05), 2500)) * np.exp(-t / .009)
def squeak(a, b, s=.13): t = T_(s); f = a * (b / a) ** (t / s); return (osc("tri", f) * .8 + .3 * np.sin(4 * np.pi * np.cumsum(f) / SR)) * hump(s)
def crackle(): t = T_(.03); return hp(noise(.03), 1800) * np.exp(-t / .003) + .5 * np.sin(2 * np.pi * 1400 * t) * np.exp(-t / .004)
def heart(): t = T_(.3); return np.sin(2 * np.pi * np.cumsum(44 + 40 * np.exp(-t / .03)) / SR) * np.exp(-t / .07)
def tuba(m, s=.17): t = T_(s + .05); return lp(osc("saw", np.full(len(t), hz(m))) * .8 + osc("p0.5", np.full(len(t), hz(m))) * .3, 620) * np.minimum(1, t / .012) * np.where(t > s, np.exp(-(t - s) / .015), 1)

class Mix:
    def __init__(self, kind):
        self.c = TT[kind]; self.open = self.c["ready"] + .15; self.n = int((self.open + TAIL) * SR); self.dry = np.zeros((self.n, 2)); self.wet = np.zeros((self.n, 2))
    def __call__(self, t, x, g=1.0, pan=0.0, w=.5):
        i = int(max(0, t) * SR); j = min(self.n, i + len(x)); a = (np.clip(pan, -1, 1) + 1) * np.pi / 4
        st = np.stack([x[:j - i] * np.cos(a), x[:j - i] * np.sin(a)], 1) * 1.414 * g; self.dry[i:j] += st; self.wet[i:j] += st * w
    def land(self, t, chord_, voice=kalimba, hard=1.0, pad="saw"):   # the crown is on: everything the piece was going to
        self(t, KIT["K"], .9 * hard, 0, .15); self(t, sweep(120, 48, .5), .55 * hard, 0, .1); self(t, jingle(), .14, .1, .9); self(t + .17, jingle(1.06), .05, -.1, .9)
        for i, s in enumerate(chord_): self(t + .012 * i, voice(midi(s), .9), .34 - .012 * i, -.5 + .11 * i, .9)
        for s in chord_[:5]:
            for d, p in ((-.06, -.8), (.06, .8)): self(t, tone(midi(s) + d, 3.4, pad, 1500, .04, 1.3, 0), .13, p, .6)
    def opens(self, scale=("A4", "C5", "E5", "A5", "B5", "E6", "A6"), air_=.28):
        self(self.open, air(1.7, 260, 3600), air_, 0, .5)
        for i, s in enumerate(scale): self(self.open + .10 + i * .13, kalimba(midi(s), .3), .16, .7 * np.sin(i * 2.1), 1.2)
    def done(self, room=.55, secs=2.6, echo=.245):
        k = int(secs * SR); ir = rng.standard_normal((k, 2)) * np.exp(-np.arange(k) / SR / (secs * .21))[:, None]; ir[:int(.018 * SR)] = 0; ir = hp(lp(ir, 3600), 220); ir /= np.sqrt((ir ** 2).sum(axis=0)); q = quick(self.n + k)
        y = self.dry + np.fft.irfft(np.fft.rfft(self.wet, q, axis=0) * np.fft.rfft(ir, q, axis=0), q, axis=0)[:self.n] * room
        d = int(echo * SR); z = lp(self.wet, 2600)
        for j in (1, 2, 3): y[d * j:] += z[:-d * j][:, ::(-1 if j % 2 else 1)] * .28 ** j
        y = np.tanh(hp(y, 30) * .9) / .9; return y * np.minimum(1, (self.n - np.arange(self.n)) / (1.2 * SR))[:, None]
PX = lambda i: -.62 + .207 * i     # where a letter stands, left to right
OPEN9 = ["C3", "G3", "C4", "E4", "G4", "B4", "D5", "E5", "G5"]

def hop():
    m = Mix("hop"); c = m.c; two = lambda a, h=1.0: chip(a) * .55 + 0
    m(.10, sweep(260, 120, .2), .4); m(.32, sweep(300, 900, .22, -1), .28, 0, .3)
    for i, s in enumerate(["C4", "E4", "G4", "A4", "C5", "E5", "G5"]):
        t = c["jumps"][i]; m(t, chip(midi(s)), .42, PX(i), .4); m(t, kalimba(midi(s), .9), .42, PX(i), .5); m(t, chip(midi(s) - 12), .18, PX(i), .2); m(t, pop(.9 + .08 * i), .35, PX(i), .2); m(t, boing(1.1 + .1 * i), .30, PX(i), .15)
        m(t, KIT["H"], .35, .3, .2)
        if i % 2 == 0: m(t, bassn(midi(["C3", "", "A2", "", "F2", "", "G2"][i]), .18, .4), .36, 0, .1)
    m(c["jumps"][6] + .02, sweep(330, 1500, .5, -1.0), .26, .3, .5)
    for i in range(6): m(1.25 + .2 * i, bell(midi("E6"), .2), .05 + .01 * i, .35, 1)                     # the crown turning
    for i, s in enumerate(["B5", "E6", "G6", "B6"]): m(c["catch"] + .045 * i, chip(midi(s)), .30, .2, .8); m(c["catch"] + .045 * i, bell(midi(s), .4), .18, .2, .8)
    m(c["catch"] + .10, sweep(1300, 420, .40, .8), .13, .1, .5); m.land(c["lands"], ["F2", "C3", "A3", "C4", "E4", "G4", "B4", "D5", "G5"], kalimba, 1.0, "p0.5")
    for i, s in enumerate(["G5", "C6", "E6"]): m(c["lands"] + .30 + .09 * i, chip(midi(s)), .24, .1 * i, .8)
    m.opens(("C5", "E5", "G5", "C6", "D6", "E6", "G6")); return m.done()
def maw():
    m = Mix("maw"); c = m.c; s = c["snap"] - .1; r = lp(noise(s), 130) * 5 * swell(s, 1.4); r *= 1 + .5 * np.sin(2 * np.pi * 17 * T_(s)); m(.1, r, .55, 0, .2); m(.1, tone(midi("E1"), s, "saw", 260, .3, 9), .7 * 1)
    for i in range(11): m(.35 + .085 * i, crackle(), .10 + .012 * i, rng.uniform(-.8, .8), .5)
    for t, p in ((.45, -.5), (.68, .5), (.90, 0)): m(t, pizz(midi("Bb4") + int(p * 2)), .22, p, .6)
    cr = T_(.38); m(.92, lp(osc("saw", 70 + 190 * (cr / .38) ** 2), 1500) * swell(.38, 1.5), .55, 0, .3); m(.92, hp(noise(.38), 600) * swell(.38, 3), .30, 0, .4)
    m(c["snap"], snap(), .95, 0, .5); m(c["snap"], KIT["K"], .9, 0, .2); m(c["snap"] + .055, snap(), .35, .1, .5); m(c["snap"] + .10, sweep(90, 38, .7), .6, 0, .2)
    for t, f in ((1.98, 700), (c["blinks"][0], 1500), (c["blinks"][1], 1750)): m(t, drop(f), .24, -.1, 1.8)
    m(2.12, drop(480), .13, .6, 2); m(c["burp"] - .22, sweep(70, 190, .22, -1.5), .45, 0, .3)                      # a stomach has second thoughts
    m(c["burp"], burp(), .85, 0, .35); m(c["burp"], lp(noise(.5), 1400) * exp_(.5, .12), .35, 0, .5); m(c["burp"], KIT["K"], .5)
    for i, n in enumerate(["A3", "D4", "C4", "G4", "E4", "A4", "C5"]): t = c["burp"] + .16 + .055 * i; m(t, pop(.7 + .1 * i), .42, PX(i), .3); m(t, toad(midi(n), .7), .15, PX(i), .5); m(t, kalimba(midi(n), .9), .24, PX(i), .5)
    m(c["burp"] + .25, squeak(600, 1500, .3), .11, .2, .8); m(c["lands"] - .25, squeak(1600, 700, .24), .11, .15, .8)
    m.land(c["lands"], ["A2", "E3", "A3", "C4", "E4", "G4", "B4", "E5"], kalimba); m(c["lands"] + .42, toad(midi("A3")), .20, .3, .8)
    op = T_(.5); m(m.open, lp(osc("saw", 210 - 130 * op / .5), 900) * hump(.5), .40, 0, .4); m.opens(); return m.done(.6)
def cut():
    m = Mix("cut"); c = m.c; w = air(2.6, 500, 700); m(0, w, .22, -.3, .6); m(.30, block(820), .35, .3, 1.6)
    for i, s in enumerate(["E5", "F5"]): m(.52 + .22 * i, pizz(midi(s)), .30, -.25, 1.2)
    for i, t in enumerate(c["cuts"]): m(t - .02, steel(.9 + .12 * i, .9), .32, (-.5, 0, .5)[i], .8); m(t + .02, pizz(midi(["A4", "B4", "E5"][i])), .48, (-.5, 0, .5)[i], .8); m(t + .02, taiko(1.3 + .12 * i), .26, (-.3, 0, .3)[i], .5)
    m(c["split"] - .03, steel(.72, 2.0), .55, 0, 1.0); m(c["split"], taiko(.9), .50, 0, .7)
    sl = lp(hp(noise(.45), 900), 2600) * hump(.45); m(c["split"] + .18, sl, .12, .1, .4); m(c["split"] + .55, block(1300), .18, -.3, 1); m(c["split"] + .70, block(1100), .14, .3, 1)
    m(c["click"], block(620), .7, 0, .5); m(c["click"], snap(), .30, 0, .4)
    for i in range(6): m(c["click"] + .12 + .062 * i, hp(noise(.05), 3000) * exp_(.05, .014), .08 + .03 * i, -.9 + .17 * i, .4)
    m(c["lands"], steel(1.25, 1.2), .22, 0, 1); m(c["lands"], taiko(.8), .32, 0, .6); m.land(c["lands"], ["A2", "E3", "A3", "B3", "E4", "F4", "B4", "E5"], lambda a, h=1.0: pizz(a), .5)
    m(m.open - .03, steel(.60, 2.2), .55, 0, 1); m(m.open, taiko(.75), .50, 0, .6)
    for i, s in enumerate(["E5", "F5", "A5", "B5", "E6"]): m(m.open + .22 + .12 * i, pizz(midi(s)), .26, -.5 + .25 * i, 1.2)
    m(m.open, air(1.5, 300, 3000), .22); return m.done(.6, 3.0)
def giant():
    m = Mix("giant"); c = m.c; L = c["space"] - c["in"]; m(.06, sweep(200, 90, .25), .45)
    m(c["in"], air(L + .25, 120, 2600) * swell(L + .25, 1.2)[:int((L + .25) * SR)], .55, 0, .5); m(c["in"], sweep(50, 210, L, -2) * swell(L, 1.5), .45)
    long = c["out"] - c["space"] + .5; t0 = c["space"] - .15
    for i, (a, b) in enumerate((("A2", "F2"), ("E3", "C3"), ("B3", "A3"), ("C4", "E4"), ("E4", "G4"))):
        for s, t in ((a, t0), (b, t0 + long * .5)): m(t, choir(midi(s), long * .62, .35, 4), .26, -.6 + .3 * i, .9); m(t, tone(midi(s), long * .62, "saw", 700, .4, 4), .10, .6 - .3 * i, .7)
    m(t0, KIT["K"], .5, 0, .6); m(t0, sweep(70, 33, 1.4), .6)
    for i, s in enumerate(["E6", "B5", "A5", "E5", "G5", "A5", "C6", "E6", "G6", "E6", "B6"]): t = t0 + .12 + i * .165; m(t, bell(midi(s), .7), .15, .9 * np.cos(i * .62 + 2.4), 1.5)        # the crown on its way round
    o = c["home"] - c["out"]; back = air(o + .1, 260, 4200)[::-1]; m(c["out"] - .05, back, .50, 0, .4); m(c["out"] - .05, sweep(700, 70, o, 1.2), .30, 0, .3)
    for i in range(7): m(c["out"] + .42 + abs(i - 3) * .05, kalimba(midi(["A4", "G4", "E4", "C4", "E4", "G4", "A4"][i]), .9), .26, PX(i), .5)
    m(c["home"], taiko(.9), .55, 0, .4); m(c["home"], boing(.8), .3); m(c["lands"] - .34, sweep(1900, 700, .33, 1.2) * np.linspace(.2, 1, int(.33 * SR)), .12, .4, .6)
    m.land(c["lands"], OPEN9, kalimba)
    for s in ("C4", "E4", "G4", "B4"): m(c["lands"], choir(midi(s), 3.0, .03, .9), .20, 0, .9)
    m.opens(); return m.done(.7, 3.4)
def eyes():
    m = Mix("eyes"); c = m.c; r2 = np.random.default_rng(3); m(0, lp(noise(2.1), 220) * hump(2.1), .5, 0, .4)
    for i in range(34):   # lids: small wet ticks, more and more of them
        t = c["first"] + (c["last"] - c["first"]) * (i / 33) ** .55; m(t, drop(r2.uniform(900, 2600)), .07 + .03 * r2.random(), r2.uniform(-.95, .95), .9); m(t, block(r2.uniform(1500, 2600)), .05, r2.uniform(-.9, .9), .6)
    for t, s in ((.50, "A2"), (.72, "C3"), (.95, "Eb3"), (1.25, "D3"), (1.50, "Ab2"), (1.68, "A2"), (1.86, "Bb2")): m(t, pizz(midi(s)), .62, 0, .5); m(t, pizz(midi(s) + 12), .20, .2, .5)
    wh = hp(lp(noise(1.2), 5200), 2600) * hump(1.2); wh *= .5 + .5 * np.sin(2 * np.pi * 7.3 * T_(1.2)) ; m(.95, wh, .07, -.7, .8); m(1.0, wh[::-1], .07, .7, .8)
    m(c["look"], pizz(midi("A5")), .30, 0, 1); m(c["look"], KIT["H"], .3); m(c["look"] + .10, sweep(1700, 420, c["lands"] - c["look"] - .10, .7), .20, 0, .6)      # everybody looks up
    m.land(c["lands"], ["A2", "E3", "A3", "C4", "E4"], kalimba)
    for i, s in enumerate(("A3", "E4", "A4", "C5", "E5")): m(c["lands"] + .06, choir(midi(s), 1.4, .09, .7, ((700, 1.0), (1150, .8), (2700, .25))), .34, -.7 + .35 * i, .8)        # the whole dark: aah
    for i in range(7): t = c["word"] + .05 + abs(i - 3) * .06; m(t, kalimba(midi(["C5", "A4", "E4", "A3", "E4", "A4", "C5"][i]), 1), .34, PX(i), .5); m(t, pop(1.0), .3, PX(i), .2)
    for i in range(14): m(c["word"] + .02 * i, drop(r2.uniform(700, 1300)), .06, r2.uniform(-.9, .9), .8)
    m(c["word"] + .55, bell(midi("E6"), .4), .2, .25, 1); m(c["word"] + .62, bell(midi("A6"), .6), .22, .3, 1); m.opens(); return m.done(.65, 3.0)
def spores():
    m = Mix("spores"); c = m.c; L = c["poof"] - c["in"] - .07; r2 = np.random.default_rng(5)
    m(c["in"], air(L, 300, 3800) * swell(L, 1.1), .75, 0, .3); m(c["in"], choir(midi("A3"), L, .3, 9) * swell(L, 1.4), .3); g = T_(L); m(c["in"], osc("tri", 130 * 2 ** (1.7 * (g / L) ** 1.6)) * (1 + .3 * np.sin(2 * np.pi * (6 + 20 * g / L) * g)) * swell(L, 1.6), .30)
    m(c["poof"], lp(noise(1.2), 2400) * exp_(1.2, .20), .75, 0, .6); m(c["poof"], lp(noise(.9), 420) * exp_(.9, .16), 1.3, 0, .4); m(c["poof"], KIT["K"], 1.0, 0, .3); m(c["poof"], sweep(150, 40, .7), .7); m(c["poof"], toad(midi("A3")), .2, 0, .7)
    P = ["A4", "C5", "D5", "E5", "G5", "A5", "C6", "D6", "E6", "G6", "A6"]
    for i in range(46):   # every spore a grain of it
        t = c["poof"] + .12 + (c["pull"] - c["poof"]) * r2.random() ** 1.3; m(t, bell(midi(P[r2.integers(len(P))]), .15), .055 * r2.uniform(.5, 1), r2.uniform(-1, 1), 1.6)
    for s in ("F3", "C4", "E4", "A4"): m(c["poof"] + .05, choir(midi(s), 1.5, .35, 2), .13, r2.uniform(-.6, .6), 1)
    for i in range(7):   # and back they come, a letter at a time
        t = c["pull"] + .06 * i + .5
        for j in range(5): m(t - .34 + .07 * j, kalimba(midi(P[min(10, j + i // 2)]), .2), .08, PX(i) + .2 * np.sin(j * 2), .8)
        m(t + .08, kalimba(midi(["A3", "C4", "E4", "G4", "A4", "C5", "E5"][i]), 1), .38, PX(i), .5); m(t + .08, hp(noise(.10), 2500) * hump(.10), .12, PX(i), .4)
    for i, s in enumerate(["A5", "C6", "E6", "A6"]): m(c["lands"] - .26 + .06 * i, bell(midi(s), .2), .13, .1, 1.2)
    m.land(c["lands"], ["F2", "C3", "A3", "C4", "E4", "G4", "B4", "E5"], kalimba); m.opens(); return m.done(.7, 3.0)
def thieves():
    m = Mix("thieves"); c = m.c; d = c["drops"]; b = d[1] - d[0]; r2 = np.random.default_rng(9)
    for i in range(int((c["trip"] - .1) / .058)):   # so many little feet
        t = .05 + i * .058; m(t, step_(r2.uniform(.8, 1.5)), (.16 if t < 2.0 else .10) * r2.uniform(.6, 1), -.9 + 1.5 * min(1, t / 2.0) * r2.random(), .25)
    for i in range(10):   # oom-pah
        t = d[0] - 4 * b + i * b
        if t > 0: m(t, tuba(midi(["A2", "E2"][i // 2 % 2]) if i % 2 == 0 else midi("A2") + 12, .09), .5 if i % 2 == 0 else .16, -.15, .2); m(t, KIT["K"] if i % 2 == 0 else KIT["H"], .30, .1, .1)
    for i, s in enumerate(["E5", "D5", "C5", "A4", "C5", "D5", "G4"]):
        p = PX(6 - i); m(d[i] - .05, squeak(700 * 2 ** (r2.integers(0, 5) / 12), 1150, .09), .15, p, .4); m(d[i] + .10, kalimba(midi(s), 1), .45, p, .5); m(d[i] + .10, lead(midi(s), .12, None, "p0.5"), .12, p, .4); m(d[i] + .10, pop(1.25 - .06 * i), .35, p, .2)
    for i in range(int((c["trip"] - 2.05) / .05)): m(2.05 + i * .05, step_(1.9), .15, -.8 + .9 * (i * .05 / .6), .3)   # the last one, late
    m(2.2, squeak(900, 800, .07), .12, -.4, .5); m(2.38, squeak(950, 850, .07), .12, -.2, .5)
    m(c["trip"], squeak(1500, 380, .22), .26, .1, .6); m(c["trip"] + .05, lp(noise(.2), 900) * exp_(.2, .04), .6, .1, .3); m(c["trip"] + .05, boing(.7), .35, .1, .2)
    f = c["lands"] - c["trip"]; u = T_(f); m(c["trip"] + .02, np.sin(2 * np.pi * np.cumsum(520 + 1500 * np.sin(np.pi * u / f)) / SR) * hump(f) ** .5, .14, 0, .7)                       # up it goes, and nobody breathes
    m.land(c["lands"], ["C3", "G3", "C4", "E4", "G4", "C5", "E5", "G5"], kalimba)
    for i in range(8):
        for k in range(3): m(c["lands"] + .12 + .175 * k + .02 * r2.random(), squeak(620 * 2 ** ((i * 4 % 13) / 12), 1000 * 2 ** ((i * 4 % 13) / 12), .12), .075, -.7 + .2 * i, .5)
    for i, s in enumerate(["G4", "C5", "E5", "G5"]): m(c["lands"] + .22 + b * .5 * i, lead(midi(s), .09, None, "p0.5"), .12, 0, .5); m(c["lands"] + .22 + b * .5 * i, tuba(midi(["C3", "G2", "C3", "C3"][i]), .07), .35, 0, .2)
    for i in range(22): m(m.open + .05 + i * .05, step_(r2.uniform(.9, 1.6)), .13, -.9 + 1.8 * i / 22, .25)
    sw = hp(lp(noise(1.1), 2600), 400) * hump(1.1); m(m.open, sw, .20, 0, .3); m.opens(air_=.14); return m.done(.45, 2.0)
def roots():
    m = Mix("roots"); c = m.c; L = c["filled"] - c["grow"]; r2 = np.random.default_rng(4)
    for i, t in enumerate((.3, .55, 1.1, 1.35, 1.9, 2.15)): m(t, heart(), 1.1 if i % 2 == 0 else .7, 0, .3)
    for i, s in enumerate(("A2", "E3", "A3", "B3", "E4")): a = c["grow"] + .28 * i; m(a, tone(midi(s), c["lands"] - a, "saw", 520 + 260 * i, .5, 20) * np.linspace(.4, 1, int((c["lands"] - a) * SR))[:len(T_(c["lands"] - a))], .17, -.6 + .3 * i, .6)   # strings, one more and one more
    for i in range(70): u = (i / 69) ** .8; m(c["grow"] + (c["drawn"] - c["grow"]) * u, crackle(), r2.uniform(.04, .13), r2.uniform(-1, 1) * (.2 + .8 * u), .5)
    for i in range(14): t = .95 + .078 * i; m(t, pizz(midi(["A4", "E5", "B4", "A5", "C5", "E5", "G5"][i % 7])), .13, .8 * np.sin(i * 1.9), .7)
    F = c["filled"] - c["drawn"]; m(c["drawn"], sweep(170, 620, F, -1) * swell(F, 1), .30, 0, .4); m(c["drawn"], air(F + .1, 300, 2400), .30, 0, .4)
    for i in range(7): m(c["filled"] - .10 + abs(i - 3) * .03, kalimba(midi(["E5", "C5", "A4", "E4", "A4", "C5", "E5"][i]), .8), .24, PX(i), .5)
    for t, s, p in zip(c["prongs"], ("A5", "B5", "E6"), (-.3, 0, .3)): m(t, kalimba(midi(s), 1), .40, p, .8); m(t, jingle(1.0 + .1 * p), .05, p, .8); m(t, pop(1.5), .3, p, .3)
    m.land(c["lands"], ["F2", "C3", "A3", "C4", "E4", "B4", "E5"], kalimba, .8)
    for i in range(36): m(m.open + .9 * (i / 36) ** .7, (crackle(), block(r2.uniform(300, 700)))[i % 2], .16, r2.uniform(-.9, .9), .6)                # the dark comes down in pieces
    m(m.open, taiko(.9), .6, 0, .4); m(m.open, lp(noise(1.1), 300) * exp_(1.1, .35), .8); m.opens(air_=.2); return m.done(.65, 3.0)
if __name__ == "__main__":
    import aud
    a = sys.argv[sys.argv.index("--") + 1:]; OUT = a[0]
    for k in a[1:] or TT:
        x = level({"hop": hop, "maw": maw, "cut": cut, "giant": giant, "eyes": eyes, "spores": spores, "thieves": thieves, "roots": roots}[k](), -15)
        aud.Sound.buffer(x.astype(np.float32).copy(order="C"), SR).write(os.path.join(OUT, "open_" + k + ".ogg"), SR, aud.CHANNELS_STEREO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 160000)
        e = [20 * np.log10(np.sqrt((x[int(v * SR):int((v + .25) * SR)] ** 2).mean()) + 1e-6) for v in np.arange(0, len(x) / SR - .25, .25)]
        f = np.abs(np.fft.rfft(x.mean(1))) ** 2; q = np.fft.rfftfreq(len(x), 1 / SR); bands = [100 * f[(q >= lo) & (q < hi)].sum() / f.sum() for lo, hi in ((0, 120), (120, 500), (500, 2000), (2000, 6000), (6000, 20000))]
        print("SND %-8s %.1fs peak %.2f bands %s | %s" % (k, len(x) / SR, np.abs(x).max(), " ".join("%.0f" % v for v in bands), " ".join("%.0f" % v for v in e)))
