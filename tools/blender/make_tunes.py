# The soundtrack (2027-01-01): arcade tunes written for the game, played by small synths made here: pulse waves, a
# triangle bass, noise drums, glassy bells and a soft pad, with an echo and a little room.
#   blender -b -P tools/blender/make_tunes.py -- <music folder> <sounds folder> [names...]
# A tune: bpm, swing, chords (one a bar), melodies (note/sixteenths, - is a rest), drums and bass as 16 steps a bar, and
# the order its parts come in with who plays: d drums, k kick only, h hats, b bass, a arp, p pad, l lead, m second lead, e bells
import numpy as np, sys
SR = 44100
rng = np.random.default_rng(7)
N = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
def midi(s):
    k = N[s[0]]; i = 1
    while s[i] in "#b": k += 1 if s[i] == "#" else -1; i += 1
    return k + 12 * (int(s[i:]) + 1)
def hz(m): return 440.0 * 2 ** ((m - 69) / 12)
def chord(c):   # -> root 0..11, steps
    r = N[c[0]]; c = c[1:]
    if c[:1] in ("#", "b"): r += 1 if c[0] == "#" else -1; c = c[1:]
    return r % 12, {"": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "m7": [0, 3, 7, 10], "M7": [0, 4, 7, 11], "s": [0, 5, 7], "d": [0, 3, 6]}[c]
# ---- waves without the hiss a plain square makes: one table for every third of an octave ----
TB = {}
def table(kind, f):
    o = int(np.floor(np.log2(f / 20) * 3)); key = (kind, o)
    if key not in TB:
        top = 20 * 2 ** ((o + 1) / 3); n = np.arange(1, max(2, min(400, int(15000 / top))) + 1); x = np.arange(2049) / 2048 * 2 * np.pi; w = np.zeros(2049)
        for k in n:
            if kind[0] == "p": a = 2 / (k * np.pi) * np.sin(k * np.pi * float(kind[1:])); w += a * np.cos(k * x)
            elif kind == "saw": w += np.sin(k * x) / k * .6
            elif kind == "tri": w += (8 / np.pi ** 2 * (-1) ** ((k - 1) // 2) / k ** 2 * np.sin(k * x)) if k % 2 else 0
        TB[key] = w
    return TB[key]
def osc(kind, f, ph=0.0):   # f: a frequency for every sample
    t = table(kind, float(f.max())); p = (np.cumsum(f) / SR + ph) % 1.0 * 2048; i = p.astype(int); return t[i] + (t[i + 1] - t[i]) * (p - i)
def quick(n):   # a length that goes fast
    b = 2 ** int(np.ceil(np.log2(n))); return min(k for k in (b, b * 3 // 4, b * 5 // 8, b * 9 // 16, b * 15 // 16) if k >= n)
def lp(x, fc):
    m = quick(len(x)); F = np.fft.rfft(x, m, axis=0); f = np.fft.rfftfreq(m, 1 / SR); g = 1 / np.sqrt(1 + (f / fc) ** 4); return np.fft.irfft(F * (g[:, None] if x.ndim > 1 else g), m, axis=0)[:len(x)]
def hp(x, fc):
    m = quick(len(x)); F = np.fft.rfft(x, m, axis=0); f = np.fft.rfftfreq(m, 1 / SR); g = (f / fc) ** 2 / np.sqrt(1 + (f / fc) ** 4); return np.fft.irfft(F * (g[:, None] if x.ndim > 1 else g), m, axis=0)[:len(x)]
def env(n, a, d, s, r, hold):   # hold: how long the key is down, in samples
    t = np.arange(n) / SR; e = np.minimum(1, t / a) * (s + (1 - s) * np.exp(-np.maximum(0, t - a) / d)); h = hold / SR; return e * np.where(t > h, np.exp(-(t - h) / r), 1.0)
def lead(m, secs, was=None, duty="p0.25", bright=True):
    n = int((secs + .12) * SR); t = np.arange(n) / SR; f = np.full(n, hz(m))
    if was is not None: f *= 2 ** ((was - m) / 12 * np.exp(-t / .012))       # slides in from the note before
    f *= 2 ** (.22 / 12 * np.sin(2 * np.pi * 5.6 * t) * np.clip((t - .16) / .2, 0, 1))
    e = env(n, .004, .16, .62, .035, secs * .92 * SR)
    return (osc(duty, f) * .7 + osc(duty, f * 1.0045, .3) * .45) * e
def bell(m, secs):
    n = int(min(1.6, secs + .9) * SR); t = np.arange(n) / SR; f = hz(m)
    return (np.sin(2 * np.pi * f * t + 1.6 * np.exp(-t / .12) * np.sin(2 * np.pi * f * 3.0 * t)) * np.exp(-t / .38) + .25 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t / .18)) * np.minimum(1, t / .003)
def pluck(m, secs, duty="p0.125"):
    n = int((secs + .1) * SR); t = np.arange(n) / SR; return osc(duty, np.full(n, hz(m))) * np.exp(-t / .085) * np.minimum(1, t / .002)
def bassn(m, secs, grit):
    n = int((secs + .04) * SR); t = np.arange(n) / SR; f = np.full(n, hz(m)) * (1 + .6 * np.exp(-t / .008)); e = env(n, .003, .2, .7, .018, secs * .86 * SR)
    return (osc("tri", f) * .9 + osc("p0.5", f) * grit * np.exp(-t / .14) + .35 * np.sin(2 * np.pi * np.cumsum(f) / SR)) * e
def kick():
    n = int(.26 * SR); t = np.arange(n) / SR; f = 46 + 150 * np.exp(-t / .022); return np.tanh(1.7 * np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / .095)) + .25 * rng.standard_normal(n) * np.exp(-t / .003)
def crush(x, k): return np.repeat(x[::k], k)[:len(x)]      # the grain of an old console's noise
def snare():
    n = int(.24 * SR); t = np.arange(n) / SR; return .62 * hp(crush(rng.standard_normal(n), 3), 900) * np.exp(-t / .062) + .6 * np.sin(2 * np.pi * (185 + 90 * np.exp(-t / .012)) * t) * np.exp(-t / .05)
def hat(op=False):
    n = int((.22 if op else .06) * SR); t = np.arange(n) / SR; return .42 * hp(crush(rng.standard_normal(n), 2), 6500) * np.exp(-t / (.075 if op else .016))
def tom(m):
    n = int(.24 * SR); t = np.arange(n) / SR; f = hz(m) * (1 + .7 * np.exp(-t / .03)); return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / .1)
def clap():
    n = int(.2 * SR); t = np.arange(n) / SR; x = hp(rng.standard_normal(n), 1100); e = sum(np.where(t >= d, np.exp(-(t - d) / (.008 if d < .02 else .06)), 0) for d in (0, .009, .018, .027)); return .36 * x * e
KIT = {"K": kick(), "S": snare(), "H": hat(), "O": hat(True), "C": clap(), "1": tom(50), "2": tom(45), "3": tom(40)}
def notes(s):   # "A4/2 -/2 ..." -> [(start, length, midi)]
    at = 0; r = []
    for w in s.replace("|", " ").split():
        a, d = w.split("/"); d = float(d)
        if a != "-": r.append((at, d, midi(a)))
        at += d
    return r, at
def near(m, ch):   # the next note of the chord under m, for the second voice
    r, st = ch; c = [x for x in range(m - 9, m - 2) if (x - r) % 12 in st]; return c[-1] if c else m - 12
def render(T):
    s16 = 60.0 / T["bpm"] / 4; sw = T.get("swing", 0.0) * s16; bars = sum(len(T["chords"][p[0]].split()) for p in T["order"]); L = int(bars * 16 * s16 * SR); tail = int(3.0 * SR)
    B = {k: np.zeros((L + tail, 2)) for k in ("drum", "bass", "arp", "pad", "lead", "bell")}; duck = np.ones(L + tail)
    def at(step): return (step + (0 if step % 2 == 0 else 0)) * s16 + (sw if int(step) % 2 == 1 else 0.0)
    def put(b, t, x, g=1.0, pan=0.0):
        i = int(t * SR); j = min(len(B[b]), i + len(x))
        if i < 0 or i >= len(B[b]): return
        a = (pan + 1) * np.pi / 4; B[b][i:j, 0] += x[:j - i] * g * np.cos(a) * 1.414; B[b][i:j, 1] += x[:j - i] * g * np.sin(a) * 1.414
    bar0 = 0
    for pi, part in enumerate(T["order"]):
        name, who = part[0], part[1]; oct_ = part[2] if len(part) > 2 else 0
        ch = [chord(c) for c in T["chords"][name].split()]; nb = len(ch); drums = T["drums"][part[3] if len(part) > 3 else 0]; base = bar0 * 16
        for b, (r, st) in enumerate(ch):
            for i in range(16):
                s = base + b * 16 + i; t = at(s); last = b == nb - 1 and i >= 8 and "f" in who
                for k, row in drums.items():
                    if row[(b % (len(row) // 16)) * 16 + i] == "." or last and k != "K": continue
                    if "d" in who or "k" in who and k == "K" or "h" in who and k in "HO":
                        put("drum", t, KIT[k], {"K": 1.0, "S": .72, "H": .30 if i % 4 else .42, "O": .36, "C": .62}.get(k, .6), {"H": .25, "O": -.2}.get(k, 0))
                        if k == "K": q = int(t * SR); m = int(.2 * SR); duck[q:q + m] = np.minimum(duck[q:q + m], (.45 + .55 * np.linspace(0, 1, m) ** .7)[:len(duck[q:q + m])])
                if last: put("drum", t, KIT["S" if i in (8, 10, 11) else "1" if i == 12 else "2" if i in (13, 14) else "3"], .5 + .03 * (i - 8), (i - 12) * .08)
                if "b" in who:
                    row = T["bass"][(part[3] if len(part) > 3 else 0) % len(T["bass"])]; c = row[i]
                    if c not in ".-":
                        n = 1
                        while i + n < 16 and row[i + n] == "-": n += 1
                        m = 36 + (r + 3) % 12 - 3 + {"0": 0, "8": 12, "5": 7, "7": 10, "3": st[1], "4": 5, "2": 2, "9": -5}[c]; put("bass", t, bassn(m + T.get("bassup", 0), n * s16, T.get("grit", .3)), .8)
                if "a" in who:
                    row = T.get("arp", "0123210321012321"); c = row[i % len(row)]
                    if c != ".": k = int(c); m = 60 + (r + 5) % 12 - 5 + st[k % len(st)] + 12 * (k // len(st)) + T.get("arpup", 0); put("arp", t, pluck(m, s16 * 1.1, T.get("arpduty", "p0.125")), .5 if i % 4 else .62, .45 if i % 2 else -.45)
            if "p" in who:
                n = int((16 * s16 + .25) * SR); t = np.arange(n) / SR; e = np.minimum(1, t / .09) * np.where(t > 16 * s16, np.exp(-(t - 16 * s16) / .06), 1)
                for j, x in enumerate(st):
                    m = 48 + (r + x + 5) % 12 + 7 - 5 if T.get("padlow") else 55 + (r + x + 5) % 12
                    for det, pan in ((-.07, -.7), (.07, .7)): put("pad", at(base + b * 16), osc("saw", hz(m + det) * np.ones(n), j * .21) * e, .22, pan)
        if T["tunes"].get(name):
            tn = T["tunes"][name][pi % len(T["tunes"][name])]; ns, ln = notes(tn); assert abs(ln - nb * 16) < .01, (T["name"], name, ln, nb * 16); was = None
            for s, d, m in ns:
                t = at(base + s); m += oct_
                if "l" in who: put("lead", t, lead(m, d * s16, was if d <= 3 else None, T.get("lead", "p0.25")), .62, -.08)
                if "m" in who: put("lead", t, lead(near(m, ch[min(nb - 1, int(s // 16))]), d * s16, None, "p0.5"), .30, .4)
                if "e" in who: put("bell", t, bell(m + 12, d * s16), .55, .15)
                was = m
        bar0 += nb
    # ---- the desk ----
    def echo(x, secs, fb, wet, dark):
        d = int(secs * SR); y = np.zeros_like(x); src = lp(x, dark)
        for k in range(1, 5):
            z = np.zeros_like(x); z[d * k:] = src[:-d * k] if d * k < len(x) else 0; y += (z[:, ::-1] if k % 2 else z) * fb ** k
        return x + y * wet
    def room(x, secs=1.1, wet=.16):
        n = int(secs * SR); ir = rng.standard_normal((n, 2)) * np.exp(-np.arange(n) / SR / (secs / 5))[:, None]; ir = hp(lp(ir, 4200), 250); ir /= np.sqrt((ir ** 2).sum(axis=0)); m = quick(len(x) + n)
        y = np.fft.irfft(np.fft.rfft(x, m, axis=0) * np.fft.rfft(ir, m, axis=0), m, axis=0)[:len(x)]; return y * wet
    G = dict(drum=.74, bass=.50, arp=.46, pad=.44, lead=1.0, bell=.80); G.update(T.get("mix", {}))
    B["lead"] = echo(lp(B["lead"], T.get("warm", 5200)), s16 * 3, .42, .42, 2600); B["arp"] = echo(lp(B["arp"], 5200), s16 * 3, .5, .5, 2800); B["bell"] = echo(B["bell"], s16 * 6, .5, .6, 3000); B["pad"] = hp(lp(B["pad"], T.get("padlp", 1500)), 180); B["bass"] = lp(B["bass"], 1800)
    d = duck[:, None]; y = B["drum"] * G["drum"] + B["bass"] * G["bass"] * (.35 + .65 * d) + B["pad"] * G["pad"] * d + (B["arp"] * G["arp"] + B["bell"] * G["bell"] + B["lead"] * G["lead"]) * (.72 + .28 * d)
    y += room(B["drum"] * .35 + B["arp"] * G["arp"] + B["bell"] * G["bell"] + B["lead"] * G["lead"] + B["pad"] * G["pad"] * .6, T.get("hall", 1.1), T.get("wet", .2))
    y = np.tanh(hp(y, 28) * .8) / .8
    if T.get("loop", True): y[:tail] += y[L:]; y = y[:L]
    return y
D4 = {"K": "x...x...x...x...", "S": "....x.......x...", "H": "x.x.x.x.x.x.x.x.", "O": "..............x."}
FUNK = {"K": "x.....x...x.....", "S": "....x.......x..x", "H": "x.xxx.x.x.xxx.x.", "C": "....x.......x..."}
TUNES = [
 dict(name="title_glowcap_lullaby", bpm=92, swing=.18, lead="p0.5", hall=2.2, wet=.34, warm=3200, arp="0.2.1.3.2.1.3.2.", mix=dict(drum=.50, bass=.44, lead=.62, bell=.90, pad=.55, arp=.36),
  chords=dict(I="Am FM7 C G", A="Am FM7 C G Am FM7 G E", B="F G Em Am F G C E"),
  tunes=dict(A=["E5/6 D5/2 C5/4 A4/4 | C5/6 A4/2 E5/8 | G5/6 E5/2 D5/4 C5/4 | D5/12 -/4 | E5/6 D5/2 C5/4 E5/4 | A5/6 G5/2 E5/8 | D5/4 E5/4 G5/4 D5/4 | E5/12 -/4"],
             B=["A5/6 G5/2 F5/4 C5/4 | G5/6 F5/2 D5/8 | G5/6 E5/2 B4/4 E5/4 | C5/4 D5/4 E5/8 | F5/4 A5/4 C6/4 A5/4 | B5/6 A5/2 G5/8 | G5/4 E5/4 C5/4 E5/4 | G#4/4 B4/4 E5/8"]),
  drums=[{"K": "x.........x.....", "S": "........x.......", "H": "x...x...x...x.x."}], bass=["0-----..5---8---"], grit=.1,
  order=[("I", "pa"), ("A", "pae"), ("A", "pabde"), ("B", "pabdl"), ("A", "pabdle"), ("B", "pabdlm"), ("I", "pabh")]),
 dict(name="run_spore_hop", bpm=116, swing=.24, arp="0.1.2.3.2.1.0.2.", grit=.35,
  chords=dict(I="Am D Am D", A="Am D Am D F G Am Em", B="F G Em Am F G C E"),
  tunes=dict(A=["A4/3 C5/3 E5/2 D5/2 C5/2 A4/4 | D5/3 C5/3 A4/2 F#4/4 -/4 | A4/3 C5/3 E5/2 G5/2 E5/2 D5/4 | D5/2 E5/2 D5/2 C5/2 A4/4 -/4 | C5/3 A4/3 C5/2 F5/4 E5/4 | D5/3 B4/3 D5/2 G5/4 F5/4 | E5/6 D5/2 C5/4 A4/4 | B4/4 G4/4 E4/4 -/4"],
             B=["A5/4 G5/2 F5/2 C5/8 | B5/4 A5/2 G5/2 D5/8 | G5/4 E5/2 B4/2 G5/4 E5/4 | A5/6 E5/2 C5/8 | F5/2 A5/2 F5/2 C5/2 F5/4 A5/4 | G5/2 B5/2 G5/2 D5/2 G5/4 B5/4 | C6/8 G5/4 E5/4 | B5/4 G#5/4 E5/4 -/4"]),
  drums=[FUNK, D4], bass=["0..0.8..0.5.7.8.", "0.8.0.8.0.8.5.8."],
  order=[("I", "bh"), ("I", "bdaf"), ("A", "bdl"), ("A", "bdalf"), ("B", "bdapl", 0, 1), ("B", "bdaplmf", 0, 1), ("I", "pae"), ("I", "pabhf"), ("A", "bdalm"), ("B", "bdaplmef", 0, 1)]),
 dict(name="run_glowcap_groove", bpm=124, swing=.08, arp="0213021302130213", lead="p0.125", grit=.4,
  chords=dict(I="Dm Dm Bb C", A="Dm Bb C Am Dm Bb C Dm", B="Gm C F Bb Gm C A A"),
  tunes=dict(A=["D5/2 -/1 D5/1 F5/2 D5/2 A5/4 G5/2 F5/2 | D5/2 -/2 F5/2 D5/2 Bb4/4 -/4 | C5/2 -/1 C5/1 E5/2 C5/2 G5/4 F5/2 E5/2 | C5/2 E5/2 A4/4 C5/4 E5/4 | D5/2 -/1 D5/1 F5/2 D5/2 A5/4 G5/2 F5/2 | F5/2 D5/2 F5/2 Bb5/6 A5/4 | G5/3 E5/3 C5/2 E5/2 F5/2 G5/4 | F5/2 E5/2 D5/8 -/4"],
             B=["Bb5/6 A5/2 G5/4 D5/4 | C5/2 E5/2 G5/2 C6/6 Bb5/4 | A5/6 G5/2 F5/4 C5/4 | D5/2 F5/2 Bb5/4 A5/4 F5/4 | G5/3 A5/3 Bb5/2 D6/4 Bb5/4 | C6/3 Bb5/3 G5/2 E5/4 G5/4 | A5/4 E5/2 C#5/2 E5/4 A5/4 | C#6/4 A5/4 E5/4 -/4"]),
  drums=[D4, {"K": "x..x..x...x..x..", "S": "....x.......x...", "H": "xxxxxxxxxxxxxxxx", "C": "....x.......x..."}], bass=["0.80.80.0.80.5.7", "0-.0-.0-5-.5-.8-"],
  order=[("I", "ba"), ("I", "bkaf"), ("A", "bdal"), ("A", "bdalm", 0, 1), ("B", "bdapl"), ("I", "pae"), ("A", "pbhe"), ("B", "bdaplmf", 0, 1), ("A", "bdaplm"), ("I", "bdaf", 0, 1)]),
 dict(name="run_root_runner", bpm=130, arp="0120312013201321", grit=.45,
  chords=dict(I="Em Em C D", A="Em C G D Em C Am B", B="C D Em G C D B B"),
  tunes=dict(A=["E5/2 G5/2 B5/2 A5/2 G5/2 E5/2 D5/2 E5/2 | C5/4 E5/2 G5/6 E5/4 | D5/2 G5/2 B5/2 D6/2 B5/4 G5/4 | A5/4 F#5/4 D5/4 -/4 | E5/2 G5/2 B5/2 A5/2 G5/2 E5/2 G5/2 B5/2 | C6/4 B5/2 G5/6 E5/4 | A5/2 C6/2 A5/2 E5/2 C5/4 E5/4 | F#5/4 D#5/4 B4/4 -/4"],
             B=["G5/8 E5/4 C5/4 | A5/8 F#5/4 D5/4 | B5/6 G5/2 E5/4 B5/4 | D6/8 B5/8 | C6/3 B5/3 G5/2 E5/4 G5/4 | D6/3 C6/3 A5/2 F#5/4 A5/4 | B5/4 F#5/4 D#5/4 F#5/4 | B5/2 A5/2 F#5/2 D#5/2 B4/4 -/4"]),
  drums=[{"K": "x...x...x...x.x.", "S": "....x.......x...", "H": "..x...x...x...x.", "O": "..x...x...x...x."}, {"K": "x..x....x.x.....", "S": "....x..x.x..x...", "H": "x.x.x.x.x.x.x.x."}], bass=["0.0.8.0.0.8.0.5.", "00.00.0055.55.88"],
  order=[("I", "bh"), ("I", "bdaf"), ("A", "bdal"), ("B", "bdapl"), ("A", "bdalm", 0, 1), ("I", "pea"), ("I", "pabhf"), ("B", "bdaplm", 0, 1), ("A", "bdaplme"), ("I", "bdaf", 0, 1)]),
 dict(name="late_deep_rush", bpm=142, arp="0123123023013012", lead="p0.25", grit=.6,
  chords=dict(I="Cm Cm Ab Bb", A="Cm Ab Bb Gm Cm Ab Fm G", B="Ab Bb Cm Eb Ab Bb G G"),
  tunes=dict(A=["C5/2 Eb5/2 G5/2 C6/4 Bb5/2 G5/2 Eb5/2 | Ab5/3 G5/3 Eb5/2 C5/4 Eb5/4 | F5/2 D5/2 F5/2 Bb5/4 A5/2 Bb5/4 | G5/4 D5/2 Bb4/2 D5/4 G5/4 | C5/2 Eb5/2 G5/2 C6/4 D6/2 Eb6/2 D6/2 | C6/3 Ab5/3 Eb5/2 C5/4 Ab5/4 | Ab5/2 F5/2 C5/2 F5/2 Ab5/4 C6/4 | B5/4 G5/4 D5/4 -/4"],
             B=["C6/6 Ab5/2 Eb5/8 | D6/6 Bb5/2 F5/8 | Eb6/4 D6/4 C6/4 G5/4 | Bb5/6 G5/2 Eb5/8 | C6/2 Ab5/2 Eb5/2 Ab5/2 C6/4 Eb6/4 | D6/2 Bb5/2 F5/2 Bb5/2 D6/4 F6/4 | D6/4 B5/4 G5/4 B5/4 | G5/2 B5/2 D6/2 B5/2 G5/4 -/4"]),
  drums=[{"K": "x...x...x...x...", "S": "....x.......x...", "H": "xxx.xxx.xxx.xxx.", "O": "..............x."}, {"K": "x.x...x.x.x...x.", "S": "....x..x....x..x", "H": "x.x.x.x.x.x.x.x."}], bass=["0.00.00.0.00.08.", "0088008800880055"],
  order=[("I", "bha"), ("I", "bdaf"), ("A", "bdal"), ("A", "bdalm", 0, 1), ("B", "bdapl"), ("I", "pae"), ("I", "pabkf"), ("B", "bdaplm", 0, 1), ("A", "bdaplme"), ("B", "bdaplmf", 0, 1)]),
 dict(name="late_rot_racer", bpm=150, arp="0021003100210032", lead="p0.125", grit=.6,
  chords=dict(I="F#m F#m D E", A="F#m D A E F#m D Bm C#", B="D E F#m A D E C# C#"),
  tunes=dict(A=["F#5/2 -/1 F#5/1 A5/2 F#5/2 C#6/4 B5/2 A5/2 | F#5/2 A5/2 D5/4 F#5/2 A5/2 F#5/4 | E5/2 -/1 E5/1 A5/2 C#6/2 E6/4 C#6/4 | B5/4 G#5/4 E5/4 -/4 | F#5/2 -/1 F#5/1 A5/2 F#5/2 C#6/4 D6/2 C#6/2 | A5/2 F#5/2 D5/2 F#5/2 A5/4 D6/4 | D6/3 C#6/3 B5/2 F#5/4 B5/4 | C#6/4 G#5/4 F5/4 -/4"],
             B=["A5/4 F#5/2 D5/2 A5/4 F#5/4 | B5/4 G#5/2 E5/2 B5/4 G#5/4 | C#6/6 B5/2 A5/4 F#5/4 | E6/8 C#6/8 | D6/3 A5/3 F#5/2 D6/4 C#6/4 | E6/3 B5/3 G#5/2 E6/4 D6/4 | C#6/4 G#5/4 F5/4 G#5/4 | C#6/2 B5/2 G#5/2 F5/2 C#5/4 -/4"]),
  drums=[{"K": "x...x...x...x.x.", "S": "....x.......x...", "H": "..xx..xx..xx..xx", "O": "..x...x...x...x."}, {"K": "x..x..x.x..x..x.", "S": "....x.......x.x.", "H": "xxxxxxxxxxxxxxxx"}], bass=["0.080.080.080.58", "0-0-8-0-0-8-5-7-"],
  order=[("I", "bh"), ("I", "bdaf"), ("A", "bdal"), ("B", "bdapl"), ("A", "bdalm", 0, 1), ("I", "pae"), ("A", "pbhe"), ("B", "bdaplmf", 0, 1), ("A", "bdaplm"), ("I", "bdaf", 0, 1)]),
 dict(name="boss_big_cap", bpm=154, arp="0102010301020132", lead="p0.25", grit=.8, bassup=0,
  chords=dict(I="Dm Dm Eb Dm", A="Dm Dm Bb A Dm Dm Gm A", B="Bb C Dm Dm Bb C A A"),
  tunes=dict(I=["D5/2 D5/2 F5/2 D5/2 G#5/2 A5/2 F5/2 D5/2 | D5/2 D5/2 F5/2 D5/2 G5/2 F5/2 E5/2 C5/2 | Eb5/2 Eb5/2 G5/2 Eb5/2 Bb5/2 G5/2 Eb5/2 G5/2 | F5/2 E5/2 D5/8 -/4"],
             A=["D6/6 A5/2 F5/4 A5/4 | G5/2 A5/2 F5/2 E5/2 D5/8 | Bb5/6 F5/2 D5/4 F5/4 | E5/4 A5/4 C#6/4 E6/4 | D6/6 A5/2 F5/4 A5/4 | F6/4 E6/2 D6/2 A5/8 | G5/2 Bb5/2 D6/2 Bb5/2 G6/4 D6/4 | C#6/4 A5/4 E5/4 -/4"],
             B=["F5/3 D5/3 F5/2 Bb5/4 D6/4 | G5/3 E5/3 G5/2 C6/4 E6/4 | F6/8 D6/4 A5/4 | D6/2 C6/2 A5/2 F5/2 D5/4 F5/4 | D6/4 Bb5/4 F5/4 Bb5/4 | E6/4 C6/4 G5/4 C6/4 | C#6/2 E6/2 C#6/2 A5/2 E5/4 A5/4 | C#6/2 A5/2 E5/2 A5/2 C#6/4 -/4"]),
  drums=[{"K": "x..xx...x..xx...", "S": "....x.......x...", "H": "x.x.x.x.x.x.x.x."}, {"K": "x...x...x...x...", "S": "....x..x....x.xx", "H": "xxxxxxxxxxxxxxxx", "O": "x..............."}], bass=["0.000.000.000.87", "0080008000800058"],
  order=[("I", "bk", -12), ("I", "bdlf", -12), ("A", "bdal"), ("I", "bdal", 0, 1), ("B", "bdaplm", 0, 1), ("I", "pbhe"), ("A", "bdaplmf"), ("B", "bdaplm", 0, 1), ("I", "bdaplmf", 0, 1)]),
 dict(name="king_rot_crown", bpm=162, arp="0213203121302312", lead="p0.5", grit=.9, hall=1.8, wet=.26,
  chords=dict(I="Cm Db Cm Db", A="Cm Cm Ab G Cm Eb Fm G", B="Fm Bb Eb Ab Fm Bb G G"),
  tunes=dict(I=["C5/2 G5/2 C5/2 F#5/2 G5/2 Eb5/2 D5/2 C5/2 | Db5/2 Ab5/2 Db5/2 F5/2 Ab5/2 F5/2 Db5/4 | C5/2 G5/2 C5/2 F#5/2 G5/2 C6/2 G5/2 Eb5/2 | F5/2 Ab5/2 Db6/4 Ab5/4 F5/4"],
             A=["G5/4 C6/4 Eb6/6 D6/2 | C6/2 D6/2 C6/2 G5/2 Eb5/8 | C6/4 Ab5/4 Eb6/6 C6/2 | B5/4 D6/4 G5/8 | G5/4 C6/4 Eb6/6 F6/2 | G6/6 Eb6/2 Bb5/8 | Ab5/2 C6/2 F6/4 Eb6/4 C6/4 | D6/4 B5/4 G5/4 -/4"],
             B=["Ab5/3 C6/3 F6/2 Eb6/4 C6/4 | D6/3 Bb5/3 F5/2 Bb5/4 D6/4 | G6/6 F6/2 Eb6/4 Bb5/4 | C6/4 Eb6/4 Ab5/8 | F6/2 C6/2 Ab5/2 C6/2 F6/4 Ab6/4 | F6/2 D6/2 Bb5/2 D6/2 F6/4 D6/4 | B5/2 D6/2 G6/2 D6/2 B5/4 G5/4 | D6/2 B5/2 G5/2 F5/2 D5/4 -/4"]),
  drums=[{"K": "x...x.x.x...x.x.", "S": "....x.......x...", "H": "x.x.x.x.x.x.x.x.", "O": "..x...x...x...x."}, {"K": "xx..xx..xx..xx..", "S": "....x..x....x..x", "H": "xxxxxxxxxxxxxxxx"}], bass=["0.000.080.000.58", "0008000800080055"],
  order=[("I", "pb", -12), ("I", "bdalf", -12), ("A", "bdapl"), ("I", "bdalm", 0, 1), ("B", "bdaplm"), ("A", "pbhe"), ("I", "bkalf", 0, 1), ("A", "bdaplm", 0, 1), ("B", "bdaplmef", 0, 1)]),
 dict(name="over_last_lantern", bpm=76, swing=.1, lead="p0.5", hall=2.6, wet=.4, warm=2600, arp="0...2...1...3...", mix=dict(drum=.34, bass=.36, lead=.55, bell=.9, pad=.6, arp=.3),
  chords=dict(A="Am F Dm E Am F G E"), tunes=dict(A=["E5/8 C5/8 | A4/6 C5/2 F5/8 | F5/6 E5/2 D5/4 A4/4 | G#4/8 B4/8 | C5/6 D5/2 E5/8 | A5/6 G5/2 F5/4 C5/4 | D5/4 B4/4 G4/8 | E5/12 -/4"]),
  drums=[{"K": "x...............", "H": "........x......."}], bass=["0---------------"], grit=.05, order=[("A", "pae"), ("A", "pabdel")]),
]
def sting(seq, bpm, chordn, last):
    s = 60 / bpm / 4; n = int((seq[-1][0] * s + last) * SR); y = np.zeros(n)
    for st, d, m in seq:
        for x, g in ((lead(midi(m), d * s), .5), (bell(midi(m) + 12, d * s), .35)): i = int(st * s * SR); j = min(n, i + len(x)); y[i:j] += x[:j - i] * g
    i = int(seq[-1][0] * s * SR); t = np.arange(n - i) / SR
    for m in chordn: y[i:] += osc("saw", np.full(n - i, hz(midi(m)))) * np.exp(-t / .5) * .16
    y = lp(y, 5200); d = int(s * 3 * SR); z = y.copy(); z[d:] += y[:-d] * .3; z *= np.minimum(1, (n - np.arange(n)) / (.3 * SR)); return np.stack([z, z], 1)
if __name__ == "__main__":
    import aud, os, importlib.util
    a = sys.argv[sys.argv.index("--") + 1:]; OUT, SND, only = a[0], a[1], a[2:]
    src = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_music.py")).read(); src = src[src.index("def heard"):src.index("def fade")]; exec(src)
    def save(path, x, db, mono=False):
        x = level(x, db); q = x.mean(axis=1, keepdims=True) if mono else x
        aud.Sound.buffer(q.astype(np.float32).copy(order="C"), SR).write(path, SR, aud.CHANNELS_MONO if mono else aud.CHANNELS_STEREO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 144000)
        m = np.abs(np.fft.rfft(x.mean(axis=1))) ** 2; f = np.fft.rfftfreq(len(x), 1 / SR); b = [m[(f >= lo) & (f < hi)].sum() / m.sum() for lo, hi in ((0, 120), (120, 500), (500, 2000), (2000, 6000), (6000, 20000))]
        print("TUNE %-24s %5.1fs %.1f dB peak %.2f  bands %s" % (os.path.basename(path), len(x) / SR, heard(x), np.abs(x).max(), " ".join("%2.0f%%" % (100 * v) for v in b)))
    for T in TUNES:
        if only and not any(o in T["name"] for o in only): continue
        save(OUT + "/" + T["name"] + ".ogg", render(T), {"ti": -18, "ov": -19, "bo": -16, "ki": -16}.get(T["name"][:2], -17))
    if not only or "sting" in only:
        save(SND + "/round_clear.ogg", sting([(0, 2, "E5"), (2, 2, "A5"), (4, 2, "C6"), (6, 2, "B5"), (8, 8, "E6")], 150, ["A3", "E4", "A4", "C5"], 1.5), -13, True)
        save(SND + "/game_over.ogg", sting([(0, 3, "E5"), (3, 3, "D5"), (6, 3, "C5"), (9, 3, "B4"), (12, 12, "A4")], 104, ["A2", "E3", "A3", "C4"], 2.2), -13, True)
