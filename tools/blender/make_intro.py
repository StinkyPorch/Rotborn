# The sound of the opening (2027-01-01; rot_logo.gd "crowning", the times are the same as there): a thumb piano in a
# wet cave. Every letter sprouts on its own note, the crown bounces a little tune across them, flies off, and lands.
#   blender -b -P tools/blender/make_intro.py -- <sounds folder>
# intro_crown: as always. intro_crown_toad: now and then. intro_crown_chip: a key held down while it starts.
# mush_note: one note (A4) for the title's buttons and mushrooms.
import os, sys, numpy as np
HERE = os.path.dirname(os.path.abspath(__file__))
src = open(os.path.join(HERE, "make_tunes.py")).read(); exec(src[:src.index("if __name__")])
m_ = open(os.path.join(HERE, "make_music.py")).read(); exec(m_[m_.index("def heard"):m_.index("def fade")])
DUCK, LETTER, STEP = 0.15, 0.45, 0.12
BOUNCE = [1.50, 1.73, 1.96, 2.42, 2.65, 2.88]; PAN = [-.62, -.42, -.22, .22, .42, .62]
LANDS, WINK, OPENS, LONG = 3.75, 4.25, 4.75, 8.4
GROW = ["A3", "C4", "E4", "G4", "A4", "C5", "E5"]
TUNE = ["E5", "G5", "A5", "C6", "A5", "G5"]
def T_(s): return np.arange(int(s * SR)) / SR
def sweep(a, b, s, k=3.0):   # a tone that slides, fast at first
    t = T_(s); f = b + (a - b) * np.exp(-t * k / s); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.minimum(1, t / .003) * np.minimum(1, (s - t) / (.25 * s))
def kalimba(m, hard=1.0):
    t = T_(2.2); f = hz(m); x = np.sin(2 * np.pi * f * t) * np.exp(-t / (.55 * (440 / f) ** .4)) + .28 * np.sin(2 * np.pi * f * 2.0 * t + .4) * np.exp(-t / .22)
    x += .22 * hard * np.sin(2 * np.pi * f * 5.43 * t) * np.exp(-t / .045) + .10 * np.sin(2 * np.pi * (f * 1.004) * t) * np.exp(-t / .9)
    th = lp(rng.standard_normal(len(t)), 1400) * np.exp(-t / .006) * .5 * hard; return (x + th) * np.minimum(1, t / .0015)
def toad(m, hard=1.0):   # a small throat: a buzz through two moving formants, twice in quick succession
    t = T_(.5); f = hz(m - 12) * (1 + .10 * np.exp(-t / .03)); b = osc("saw", f); e = np.exp(-((t - .05) / .035) ** 2) * .6 + np.exp(-np.maximum(0, t - .11) / .10) * (t > .09) * np.minimum(1, np.maximum(0, t - .09) / .012)
    o = .5 + .5 * np.minimum(1, t / .16); y = 0
    for fc, g in ((620, 1.0), (1250, .7), (2500, .25)): y = y + g * hp(lp(b, fc * 1.25), fc * .8)
    return y * e * o * 1.6 + .25 * np.sin(2 * np.pi * np.cumsum(f * 2) / SR) * e
def chip(m, hard=1.0):
    t = T_(.45); f = np.full(len(t), hz(m)); return lp(osc("p0.25", f) * np.exp(-t / .13) * .6, 7000)
def drop(f0=900): return sweep(f0 * .55, f0 * 1.6, .07, -1.2) * np.exp(-T_(.07) / .03)
def pop(k=1.0): return sweep(190 * k, 640 * k, .075, 2.0) * np.exp(-T_(.075) / .035)
def boing(k=1.0):
    t = T_(.24); f = 150 * k * (1 + 1.1 * t / .24) * (1 + .09 * np.sin(2 * np.pi * 27 * t)); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / .09) * np.minimum(1, t / .004)
def jingle(k=1.0):   # the crown: thin metal
    t = T_(1.1); y = 0
    for f, g, d in ((2093, 1, .30), (3322, .7, .22), (4699, .5, .15), (6271, .3, .09)): y = y + g * np.sin(2 * np.pi * f * k * t) * np.exp(-t / d)
    return y * np.minimum(1, t / .001)
def air(s, lo, hi):
    n = int(s * SR); x = rng.standard_normal(n); u = np.arange(n) / n; y = np.zeros(n); k = 10
    for i in range(k):   # the band wanders up
        c = lo * (hi / lo) ** (i / (k - 1)); w = np.exp(-((u * (k - 1) - i) / .9) ** 2); y += hp(lp(x, c * 1.3), c * .75) * w
    return y * np.sin(np.pi * u ** .6) ** 1.5
def track(voice, kind):
    n = int(LONG * SR); dry = np.zeros((n, 2)); wet = np.zeros((n, 2))
    def put(t, x, g, pan=0.0, w=.5):
        i = int(t * SR); j = min(n, i + len(x)); a = (pan + 1) * np.pi / 4; st = np.stack([x[:j - i] * np.cos(a), x[:j - i] * np.sin(a)], 1) * 1.414 * g; dry[i:j] += st; wet[i:j] += st * w
    put(DUCK, sweep(210, 75, .22), .55); put(DUCK + .16, drop(600), .25, 0, 1.0)                       # it ducks
    for i, s in enumerate(GROW): put(LETTER + i * STEP, voice(midi(s), .6), .34 + .02 * i, -.6 + .2 * i); put(LETTER + i * STEP, pop(.9 + .07 * i), .30, -.6 + .2 * i, .25)
    for i, s in enumerate(TUNE):                                                                        # across the letters
        put(BOUNCE[i], voice(midi(s), 1.1), .62, PAN[i], .6); put(BOUNCE[i], boing(1.0 + .13 * i), .42, PAN[i], .2); put(BOUNCE[i], jingle(.94 + .03 * i), .045, PAN[i], .6)
        put(BOUNCE[i], voice(midi(s) - 12, .5), .22, -PAN[i], .5)
    put(BOUNCE[-1] + .02, sweep(420, 2100, .42, -.8), .13, .45, .9)                                     # flung off...
    for t, f, p in ((3.18, 1250, -.5), (3.34, 1700, .35)): put(t, drop(f), .16, p, 1.6)                 # ...two drips in the quiet: it looks up
    put(LANDS - .34, sweep(1900, 620, .33, 1.2) * np.linspace(.2, 1, int(.33 * SR)), .12, 0, .6)       # and down it comes
    put(LANDS, KIT["K"], .95, 0, .15); put(LANDS, sweep(120, 48, .5), .60, 0, .1); put(LANDS, pop(.55), .5); put(LANDS, jingle(), .15, .1, .9); put(LANDS + .17, jingle(1.06), .06, -.1, .9)
    for i, s in enumerate(["C3", "G3", "C4", "E4", "G4", "B4", "D5", "E5", "G5", "C6"]): put(LANDS + .012 * i, voice(midi(s), .9), .36 - .012 * i, -.5 + .11 * i, .9)
    t = T_(3.6); sw = np.minimum(1, t / .05) * np.exp(-t / 1.5)
    for m in ("C3", "G3", "E4", "B4", "D5"):
        for d, p in ((-.06, -.8), (.06, .8)): put(LANDS, lp(osc("saw" if kind != "chip" else "p0.5", np.full(len(t), hz(midi(m) + d))), 1500) * sw, .10, p, .6)
    put(WINK, bell(midi("E6"), .5), .22, .25, 1.0); put(WINK + .07, bell(midi("B6"), .7), .26, .3, 1.0); put(WINK, voice(midi("E6"), .5), .18, .25, .8)   # the wink
    put(OPENS, air(1.7, 260, 3600), .30, 0, .5)                                                         # the ground opens
    for i, s in enumerate(["A4", "C5", "E5", "A5", "B5", "E6", "A6"]): put(OPENS + .10 + i * .13, voice(midi(s), .3), .17, .7 * np.sin(i * 2.1), 1.2)
    k = int(2.6 * SR); ir = rng.standard_normal((k, 2)) * np.exp(-np.arange(k) / SR / .55)[:, None]; ir[:int(.018 * SR)] = 0; ir = hp(lp(ir, 3600), 220); ir /= np.sqrt((ir ** 2).sum(axis=0)); q = quick(n + k)
    y = dry + np.fft.irfft(np.fft.rfft(wet, q, axis=0) * np.fft.rfft(ir, q, axis=0), q, axis=0)[:n] * .55
    d = int(.245 * SR); e = np.zeros_like(y)
    for j in (1, 2, 3): e[d * j:] += lp(wet, 2600)[:-d * j][:, ::(-1 if j % 2 else 1)] * .30 ** j
    y = np.tanh(hp(y + e, 30) * .9) / .9; return y * np.minimum(1, (n - np.arange(n)) / (1.2 * SR))[:, None]
if __name__ == "__main__":
    import aud
    OUT = sys.argv[sys.argv.index("--") + 1]
    def save(name, x, db):
        x = level(x, db); ch = aud.CHANNELS_STEREO if x.shape[1] == 2 else aud.CHANNELS_MONO
        aud.Sound.buffer(x.astype(np.float32).copy(order="C"), SR).write(os.path.join(OUT, name + ".ogg"), SR, ch, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 160000)
        e = [20 * np.log10(np.sqrt((x[int(a * SR):int((a + .1) * SR)] ** 2).mean()) + 1e-6) for a in np.arange(0, len(x) / SR - .1, .1)]
        print("SND %-18s %.1fs %.1f dB peak %.2f | %s" % (name, len(x) / SR, heard(x), np.abs(x).max(), " ".join("%.0f" % v for v in e)))
    save("intro_crown", track(kalimba, ""), -15); save("intro_crown_toad", track(toad, "toad"), -15.5); save("intro_crown_chip", track(chip, "chip"), -16)
    x = kalimba(69); save("mush_note", (x * np.minimum(1, (len(x) - np.arange(len(x))) / (.2 * SR)))[:, None], -15)
