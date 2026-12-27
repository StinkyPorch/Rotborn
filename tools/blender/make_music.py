# Trims, levels and loops the music (music/*.ogg) and cuts the three round stingers (sounds/round_*.ogg, game_over.ogg)
# out of it (2026-12-27; where each piece is from: music/CREDITS.txt).
#   blender -b -P tools/blender/make_music.py -- <folder with the downloads> <music folder> <sounds folder>
import aud, numpy as np, sys
SRC, OUT, SND = sys.argv[sys.argv.index("--") + 1:][:3]
SR = 44100
def load(p):
    s = aud.Sound(SRC + "/" + p); x = s.data().astype(np.float64); sr = s.specs[0]
    if x.ndim < 2 or x.shape[1] < 2: x = np.repeat(x.reshape(-1, 1), 2, 1)
    if abs(sr - SR) > 1:
        t = np.arange(0, len(x) - 1, sr / SR)
        x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    return x
def heard(x):   # about as loud as an ear has it: little bass, quiet parts left out
    m = x.mean(axis=1); F = np.fft.rfft(m); f = np.fft.rfftfreq(len(m), 1 / SR)
    m = np.fft.irfft(F * (f / 90) ** 2 / (1 + (f / 90) ** 2) * (1 + 0.6 * (f > 1500)), len(m))
    n = int(0.4 * SR); p = np.array([(m[i:i + n] ** 2).mean() for i in range(0, len(m) - n, n)])
    p = p[p > 1e-7]; p = p[p > p.mean() * 0.1]
    return 10 * np.log10(p.mean())
def level(x, db):
    y = x * 10 ** ((db - heard(x)) / 20)
    pk = np.abs(y).max(axis=1)      # a limiter: peaks are turned down for a moment
    k = int(0.006 * SR); n = len(pk) // k + 1
    b = np.array([pk[i * k:(i + 1) * k].max() if i * k < len(pk) else 0 for i in range(n)])
    g = np.minimum(1.0, 0.89 / np.maximum(b, 1e-6))
    for i in range(n - 2, -1, -1): g[i] = min(g[i], g[i + 1] * 1.12)
    for i in range(1, n): g[i] = min(g[i], g[i - 1] * 1.02)
    gg = np.interp(np.arange(len(pk)), (np.arange(n) + 0.5) * k, np.minimum(g, np.minimum(np.roll(g, 1), np.roll(g, -1))))
    return np.clip(y * gg[:, None], -0.95, 0.95)
def fade(x, a, b):
    x = x.copy(); a = int(a * SR); b = int(b * SR)
    if a: x[:a] *= (np.linspace(0, 1, a) ** 1.5)[:, None]
    if b: x[-b:] *= (np.linspace(1, 0, b) ** 1.5)[:, None]
    return x
def seam(x, s):   # its end runs over into its beginning
    n = int(s * SR); w = np.linspace(0, np.pi / 2, n)[:, None]
    y = x[:-n].copy(); y[:n] = x[:n] * np.sin(w) + x[-n:] * np.cos(w)
    return y
def cut(x, a, b): return x[int(a * SR):int(b * SR)]
def save(path, x, rate, mono=False):
    if mono: x = x.mean(axis=1, keepdims=True)
    aud.Sound.buffer(x.astype(np.float32).copy(order="C"), SR).write(path, SR, aud.CHANNELS_MONO if mono else aud.CHANNELS_STEREO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, rate)
    print("MUS %-34s %.1f s  %.1f dB  peak %.2f  seam %.3f" % (path.replace("\\", "/").split("/")[-1], len(x) / SR, heard(x if x.shape[1] > 1 else np.repeat(x, 2, 1)), np.abs(x).max(), np.abs(x[0] - x[-1]).max()))
T = -17.0
save(OUT + "/title_cathedral_in_the_forest.ogg", level(seam(load("m_cathedral/a.ogg"), 3.0), T - 1), 144000)
save(OUT + "/run_dark_forest.ogg", level(fade(load("m_forest/a.mp3"), 0.05, 2.5), T - 1), 144000)
e = load("m_evil/a.wav"); a = fade(cut(e, 0.1, 12.5), 0.05, 2.0); b = fade(cut(e, 21.5, 67.5), 2.0, 0.5)   # (ten seconds of next to nothing left out)
n = 2 * SR; y = np.zeros((len(a) + len(b) - n, 2)); y[:len(a)] += a; y[len(a) - n:] += b
save(OUT + "/run_evil_approach.ogg", level(y, T), 144000)
save(OUT + "/run_determined_pursuit.ogg", level(load("m_pursuit/a.wav"), T), 144000)
save(OUT + "/run_battlegrounds.ogg", level(fade(load("m_battle/a.mp3"), 0.02, 1.0), T), 144000)
c3 = load("m_choir/x/Fantasy Choir 3.wav")
save(OUT + "/run_choir.ogg", level(fade(cut(c3, 0.3, 89.5), 0.02, 0.5), T), 144000)
save(OUT + "/boss_battle.ogg", level(load("m_boss/a.wav"), T + 1), 144000)
c2 = load("m_choir/x/Fantasy Choir 2.wav")
save(OUT + "/king_choir.ogg", level(seam(cut(c2, 1.9, 118.5), 1.5), T + 1), 144000)
save(OUT + "/over_sinister.ogg", level(fade(load("m_sinister/a.wav"), 0.5, 2.0), T - 2), 128000)
# ---- stingers: the last chord of a piece, or its first bars ----
def chord(x, lo, hi):   # when the last big chord between lo and hi seconds comes in
    m = np.abs(cut(x, lo, hi)).mean(axis=1); k = SR // 50; e = np.array([m[i:i + k].mean() for i in range(0, len(m) - k, k)])
    s = np.convolve(e, np.ones(10) / 10, "full")[:len(e)]
    r = np.array([e[i:i + 8].mean() - s[max(0, i - 1)] for i in range(len(e) - 8)])
    good = np.nonzero(r > r.max() * 0.6)[0]
    return lo + good[-1] / 50 - 0.03
c1 = load("m_choir/x/Fantasy Choir 1.wav")
t1, t2 = chord(c1, 46.8, 50.5), 119.0
print("MUS chords at", round(t1, 2), round(t2, 2))
save(SND + "/round_clear.ogg", level(fade(cut(c1, t1, min(t1 + 3.4, 52.5)), 0.01, 1.6), -13), 128000, True)
save(SND + "/game_over.ogg", level(fade(cut(c2, t2, 125.4), 0.4, 1.4), -13), 128000, True)
save(SND + "/round_start.ogg", level(fade(cut(load("m_battle/a.mp3"), 0.08, 2.9), 0.01, 1.3), -12), 128000, True)
