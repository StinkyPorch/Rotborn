"""Generates every sound the game uses into ../sounds/ (Fungal Caverns flavor:
wet, hollow, crystal and spore sounds, plus a looping cave ambience track).
Needs Python 3 and numpy. Run:  python tools/make_sounds.py   (add "ui" for just the menu sounds)
All sounds are synthesized here, so they are yours to use and change freely.
Replace any .wav with your own file of the same name if you like."""
import os, wave
import numpy as np

SR = 22050
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "sounds")
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(n, a=0.005, r=None, curve=4.0):
    """attack then exponential-ish decay over n samples"""
    x = np.linspace(0, 1, n)
    att = np.clip(x / max(a * SR / n, 1e-6), 0, 1)
    return att * (1 - x) ** curve
def sine(f, d, ph=0): 
    f = np.broadcast_to(np.asarray(f, float), (int(SR * d),))
    return np.sin(2 * np.pi * np.cumsum(f) / SR + ph)
def noise(d): return rng.uniform(-1, 1, int(SR * d))
def lowpass(x, cut):
    a = np.exp(-2 * np.pi * cut / SR); y = np.zeros_like(x); s = 0.0
    for i, v in enumerate(x):
        s = (1 - a) * v + a * s; y[i] = s
    return y
def bandish(x, lo, hi): return lowpass(x, hi) - lowpass(x, lo)
def echo(x, delay=0.11, fb=0.35, taps=4):
    n = int(delay * SR); y = np.concatenate([x, np.zeros(n * taps)])
    for k in range(1, taps + 1):
        y[n * k:n * k + len(x)] += x * fb ** k
    return y
def pluck(f, d, bright=0.6):
    """crystal / kalimba tone: a few inharmonic partials"""
    n = int(SR * d); s = np.zeros(n)
    for m, amp in [(1, 1), (2.76, .35 * bright), (5.4, .18 * bright), (8.9, .08 * bright)]:
        s += amp * sine(f * m, d) * env(n, .002, curve=3 + m)
    return s
def drip(f0=1400, d=0.18):
    n = int(SR * d); f = f0 * (1 + 1.6 * np.exp(-t(d) * 40))
    return sine(f, d) * env(n, .001, curve=6)
def save(name, x, gain=0.8):
    x = np.asarray(x, float); peak = np.max(np.abs(x)) or 1.0
    x = np.clip(x / peak * gain, -1, 1)
    with wave.open(os.path.join(OUT, name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype(np.int16).tobytes())
def cat(*xs): return np.concatenate(xs)
def mix(*xs):
    n = max(len(x) for x in xs); y = np.zeros(n)
    for x in xs: y[:len(x)] += x
    return y

def ui():
    """Menu sounds and small cues (2026-12-26). Quiet and short: you hear them all the time."""
    n = lambda d: int(SR * d)
    # a pick moves: one soft wooden tick
    d = .05; save("ui_move", sine(620 * np.exp(-t(d) * 14) + 240, d) * env(n(d), .001, curve=5), .22)
    # pressed: a round little cap pop
    d = .12; save("ui_press", mix(sine(300 + 420 * np.exp(-t(d) * 45), d) * env(n(d), .001, curve=5), pluck(1320, .12, .3) * .25), .42)
    # back: the same, going down
    d = .13; save("ui_back", sine(520 * np.exp(-t(d) * 12) + 130, d) * env(n(d), .001, curve=4), .38)
    # a screen opens: a breath of spores and a low pop
    d = .24; save("ui_open", bandish(noise(d), 500, 2600) * env(n(d), .05, curve=3) * .8 + sine(180 + 260 * t(d) / d, d) * env(n(d), .01, curve=4) * .5, .34)
    # can not: two dull knocks
    k = sine(150 * np.exp(-t(.09) * 9) + 70, .09) * env(n(.09), .001, curve=4)
    save("ui_no", cat(k, np.zeros(n(.03)), k * .8), .5)
    # the last three seconds before a round
    d = .16; save("tick", mix(pluck(880, d, .4), sine(110, d) * env(n(d), .001, curve=5) * .7), .5)
    # low on health: lub-dub
    b = lambda f, a: sine(f * np.exp(-t(.16) * 9) + 34, .16) * env(n(.16), .003, curve=3) * a
    save("heart", cat(b(95, 1.0), np.zeros(n(.06)), b(80, .75)), .75)

def main():
    os.makedirs(OUT, exist_ok=True)
    import sys
    if "ui" in sys.argv:   # (python tools/make_sounds.py ui: only these, the rest stay as they are)
        return ui()
    ui()
    # shot: soft crystal "pew" with a breathy spore puff
    d = .16; save("shoot", sine(2200 * np.exp(-t(d) * 18) + 500, d) * env(int(SR*d), .001, curve=3) * .6
                  + lowpass(noise(d), 3000) * env(int(SR*d), .001, curve=6) * .5, .55)
    # hit: wet squelch
    d = .12; save("hit", lowpass(noise(d), 1800) * env(int(SR*d), .001, curve=3) + sine(180 * np.exp(-t(d)*10) + 60, d) * env(int(SR*d), curve=4) * .7, .6)
    # grunt (shroomkin) dies: spore burst + falling squish
    d = .5; save("enemy_die", echo(lowpass(noise(d), 2500) * env(int(SR*d), .002, curve=5)
                  + sine(320 * np.exp(-t(d) * 6) + 50, d) * env(int(SR*d), curve=3) * .8, .07, .25, 2))
    # hound (crawler) dies: chitter + crack
    d = .35; chit = np.sign(sine(40, d)) * .5 + .5
    save("hound_die", bandish(noise(d), 1500, 6000) * chit * env(int(SR*d), curve=2) + sine(900*np.exp(-t(d)*12)+120, d) * env(int(SR*d), curve=4) * .6)
    # boss shoot: deep spore cannon
    d = .6; save("boss_shoot", echo(sine(120 * np.exp(-t(d) * 3) + 40, d) * env(int(SR*d), .005, curve=2)
                  + lowpass(noise(d), 900) * env(int(SR*d), .01, curve=3) * .7, .12, .3, 3))
    # boss roar: growling low drone with rumble
    d = 1.8; tt = t(d); f = 70 + 25 * np.sin(2*np.pi*6*tt) * np.exp(-tt) 
    roar = np.tanh(3 * sine(f, d)) * env(int(SR*d), .15, curve=1.5) + lowpass(noise(d), 500) * env(int(SR*d), .2, curve=1.2) * 1.5
    save("boss_roar", echo(roar, .17, .35, 4), .9)
    # boss dies: long collapse
    d = 2.5; save("boss_die", echo(mix(sine(200 * np.exp(-t(d) * 1.5) + 30, d) * env(int(SR*d), .01, curve=1.5),
                  lowpass(noise(d), 1200) * env(int(SR*d), .01, curve=2.5) * 1.2,
                  cat(np.zeros(int(SR*.4)), pluck(660, 2.0)) * .6), .2, .4, 4), .9)
    # howl -> cave crawlers skittering in, echoing
    d = 1.4; tt = t(d); sk = (np.sin(2*np.pi*28*tt) > .3).astype(float)
    save("howl", echo(bandish(noise(d), 1200, 5000) * sk * env(int(SR*d), .3, curve=1.5) + sine(400 + 300*np.sin(2*np.pi*1.2*tt), d) * env(int(SR*d), .2, curve=2) * .3, .19, .45, 4))
    # coin: two crystal tings
    save("coin", mix(pluck(1760, .35), cat(np.zeros(int(SR*.06)), pluck(2637, .35))), .6)
    # xp (spore essence): tiny bubbly blip
    d = .09; save("xp", sine(900 + 900 * t(d) / d, d) * env(int(SR*d), .002, curve=2), .45)
    # hurt: thud + low dissonance
    d = .3; save("hurt", lowpass(noise(d), 700) * env(int(SR*d), .001, curve=4) + (sine(140, d) + sine(149, d)) * env(int(SR*d), curve=3) * .5)
    # jump: soft upward whoosh
    d = .2; save("jump", bandish(noise(d), 400, 2500) * env(int(SR*d), .03, curve=2) + sine(300 + 500 * t(d)/d, d) * env(int(SR*d), curve=3) * .3, .5)
    # slide: gravel scrape (also used for the gate)
    d = .45; save("slide", bandish(noise(d), 600, 4000) * env(int(SR*d), .02, curve=1.5) * (0.7 + .3*np.sin(2*np.pi*30*t(d))), .55)
    # pick (menu choice): single crystal
    save("pick", pluck(1320, .3), .5)
    # powerup: rising crystal arpeggio
    notes = [523, 659, 784, 1047]
    save("powerup", echo(mix(*[cat(np.zeros(int(SR * .07 * i)), pluck(f, .5)) for i, f in enumerate(notes)]), .09, .3, 2), .7)
    # levelup: brighter, longer arpeggio
    notes = [440, 554, 659, 880, 1109, 1319]
    save("levelup", echo(mix(*[cat(np.zeros(int(SR * .06 * i)), pluck(f, .7)) for i, f in enumerate(notes)]), .1, .35, 3), .75)
    # gift (treasure chest): sparkle cascade
    notes = rng.choice([1319, 1568, 1760, 2093, 2637], 10)
    save("gift", echo(mix(*[cat(np.zeros(int(SR * .045 * i)), pluck(f, .4)) for i, f in enumerate(notes)]), .1, .3, 3), .7)
    # mega (relic, unseal, blessing): big chord swell
    d = 2.0; ch = sum(sine(f, d) for f in [220, 277, 330, 440, 554]) * env(int(SR*d), .4, curve=1.5)
    save("mega", echo(mix(ch, *[cat(np.zeros(int(SR*.08*i)), pluck(f, 1.0)) for i, f in enumerate([880, 1109, 1319, 1760])]), .15, .35, 3), .8)
    # round start: hollow drum + drip
    d = .7; save("round_start", echo(mix(sine(90 * np.exp(-t(d) * 4) + 40, d) * env(int(SR*d), .002, curve=3), cat(np.zeros(int(SR*.25)), drip(1500))), .18, .4, 3))
    # round clear: resolving crystal phrase
    save("round_clear", echo(mix(*[cat(np.zeros(int(SR * .12 * i)), pluck(f, .8)) for i, f in enumerate([659, 784, 988, 1319])]), .14, .35, 3), .75)
    # game over: low descending tones
    save("game_over", echo(mix(*[cat(np.zeros(int(SR * .45 * i)), pluck(f, 1.4, .3)) for i, f in enumerate([330, 294, 247, 196])]), .25, .4, 4), .8)

    # ---- music: 48 s seamless cave ambience (drone + slow crystal melody + drips) ----
    d = 48.0; n = int(SR * d); tt = t(d)
    drone = (sine(55, d) * .5 + sine(82.4, d) * .3 + sine(110 * (1 + .002*np.sin(2*np.pi*.1*tt)), d) * .2)
    drone *= .6 + .4 * np.sin(2 * np.pi * tt / d * 4) ** 2      # 4 slow swells per loop
    air = lowpass(noise(d), 400) * .25
    mel = np.zeros(n)
    scale = [220, 261.6, 293.7, 329.6, 392, 440, 523.3]  # A minor pentatonic-ish
    beat = 0.75
    pattern = [0, 2, 4, 3, None, 5, 4, 2, 1, None, 3, 0, None, 4, 6, 5]
    for i in range(int(d / beat)):
        k = pattern[i % len(pattern)]
        if k is None: continue
        s = pluck(scale[k] * (2 if (i // 16) % 2 else 1), 2.0, .5) * .35
        a = int(i * beat * SR); b = min(n, a + len(s)); mel[a:b] += s[:b - a]
    drips = np.zeros(n)
    for _ in range(26):
        a = int(rng.uniform(0, d - .3) * SR); s = drip(rng.uniform(900, 2200)) * .25
        drips[a:a + len(s)] += s
    music = echo(mel + drips, .33, .45, 5)[:n] + drone + air
    # wrap the echo tail to the start so the loop is seamless
    tail = echo(mel + drips, .33, .45, 5)[n:]
    music[:len(tail)] += tail
    save("music", music, .7)
    print("wrote", len(os.listdir(OUT)), "files to", os.path.abspath(OUT))

if __name__ == "__main__":
    main()
