"""The two grounds of the cavern floor (textures/caverns/lawn_*, slab_*), 2026-12-30: moss lawns and big worn stones.
Run:  blender -b -P tools/blender/floor_tiles.py   (then godot --headless -s tools/blender/to_webp.gd)
*_c = colour with height in alpha, *_n = slope x, slope z, occlusion, moss mask. Both wrap round."""
import bpy, os, math
import numpy as np
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "textures", "caverns"); SS = 2048
F = np.fft.fftfreq(SS)[:, None]; G = np.fft.rfftfreq(SS)[None, :]; K = np.hypot(F, G) * SS
def wave(seed, lo, hi, slope=1.0):
    r = np.random.default_rng(seed); a = np.where((K >= lo) & (K <= hi), 1 / np.maximum(K, 1) ** slope, 0)
    a[:, 0] = 0; a[0, :] = 0      # (straight waves show as streaks)
    a = np.fft.irfft2(a * np.exp(1j * r.uniform(0, math.tau, K.shape)), (SS, SS)); return (a - a.mean()) / a.std()      # about -2..2
def blur(a, px): return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (math.pi * px) ** 2 * (F * F + G * G)), (SS, SS))
def step(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * t[..., None]
def hexc(s): return np.array([(int(s[i:i + 2], 16) / 255) for i in (0, 2, 4)])
def save(name, rgb, a):
    im = bpy.data.images.new(name, SS, SS, alpha=True); im.alpha_mode = 'CHANNEL_PACKED'; im.colorspace_settings.name = 'Non-Color'
    px = np.dstack([rgb, a]).clip(0, 1).astype(np.float32)[::-1]      # (row 0 = v 0)
    im.pixels.foreach_set(px.ravel()); im.filepath_raw = os.path.join(OUT, name + ".png"); im.file_format = 'PNG'; im.save()
def tile(name, L, col, z, moss):
    """z in metres"""
    m = SS / L; sx = (np.roll(z, 1, 1) - np.roll(z, -1, 1)) * m / 2; sy = (np.roll(z, 1, 0) - np.roll(z, -1, 0)) * m / 2
    occ = 1 - np.clip((blur(z, .05 * m) - z) * 14, 0, .75); h = (z - z.min()) / (z.max() - z.min())
    save(name + "_c", col * (.55 + .45 * occ[..., None]), h); save(name + "_n", np.dstack([.5 + sx * .5, .5 + sy * .5, occ]), np.maximum(moss, .04))      # (never 0: webp throws the slopes away under an empty alpha)
    print("TILE", name)

# ---- lawn: cushions of moss, soft from far, tufted close by
big = wave(1, 2, 7); mid = wave(2, 8, 26); tuft = wave(3, 60, 200, .4); fine = wave(4, 200, 620, .2)
cush = np.abs(wave(5, 5, 16)); z = .020 * big + .016 * step(0, 1.2, cush) + .006 * mid + .0045 * tuft + .0022 * fine
t = .45 + .16 * big + .10 * mid + .10 * tuft + .07 * fine
lawn = mix(np.ones((SS, SS, 3)) * hexc("2c3d1c"), hexc("76903c"), np.clip(t, 0, 1)); lawn = mix(lawn, hexc("4a3d28"), step(1.1, 2.0, -big + .5 * mid) * .55)     # a little bare earth
tips = step(1.5, 2.6, tuft + .5 * fine + .4 * mid); lawn = mix(lawn, hexc("a9b85a"), tips * .5); tile("lawn", 7.0, lawn, z, np.clip(1 - step(1.1, 2.0, -big + .5 * mid) * .6, 0, 1))

# ---- slabs: stones 2 m across, rounded by feet, moss in the gaps
L = 10.0; N = 5; r = np.random.default_rng(12); pts = [((i + .5 + r.uniform(-.34, .34)) * L / N, (j + .5 + (.5 if i % 2 else 0) + r.uniform(-.34, .34)) * L / N) for i in range(N) for j in range(N)]
Y, X = np.meshgrid((np.arange(SS) + .5) * L / SS, (np.arange(SS) + .5) * L / SS, indexing="ij"); X = (X + .085 * wave(20, 3, 12) + .012 * wave(21, 20, 90)).astype(np.float32); Y = (Y + .085 * wave(22, 3, 12) + .012 * wave(23, 20, 90)).astype(np.float32)
P = [(x + a, y + b, k) for k, (x, y) in enumerate(pts) for a in (-L, 0, L) for b in (-L, 0, L)]; P = [p for p in P if -4 < p[0] < L + 4 and -4 < p[1] < L + 4]
best = np.full((SS, SS), 1e9, np.float32); who = np.zeros((SS, SS), np.int32); PX = np.array([p[0] for p in P], np.float32); PY = np.array([p[1] for p in P], np.float32); PK = np.array([p[2] for p in P])
for i in range(len(P)): d = (X - PX[i]) ** 2 + (Y - PY[i]) ** 2; m = d < best; best[m] = d[m]; who[m] = i
s = np.zeros((SS, SS), np.float32); wx, wy = PX[who], PY[who]
for i in range(len(P)):      # how far to each border, rounded where two meet
    dx, dy = PX[i] - wx, PY[i] - wy; l = np.hypot(dx, dy); e = ((wx + PX[i]) * .5 - X) * dx + ((wy + PY[i]) * .5 - Y) * dy; s += np.where(l > 1e-3, np.exp(-np.clip(e / np.maximum(l, 1e-3), -.1, 4) * 13), 0)
edge = -np.log(np.maximum(s, 1e-9)) / 13; k = PK[who]; one = r.random(len(pts))[k]; two = r.random(len(pts))[k]; tx = r.uniform(-1, 1, len(pts))[k]; ty = r.uniform(-1, 1, len(pts))[k]
grain = wave(30, 90, 700, .35); worn = wave(31, 4, 30); pits = step(1.7, 2.6, wave(32, 40, 160, .5)); chips = wave(33, 12, 50)
stone = step(.045, .085, edge + .012 * chips); dome = step(.04, .34, edge); crack = 0 * edge      # (thin loops all over them: like hairs)
top = .055 * dome + .012 * (tx * (X - wx) + ty * (Y - wy)) + .004 * worn + .0016 * grain - .010 * pits - .013 * crack + .012 * one
gap = .012 * wave(35, 30, 120, .5) * .4 - .012; z = np.where(stone > 0, gap + (top - gap) * stone, gap)
c = mix(np.ones((SS, SS, 3)) * hexc("7d7362"), hexc("a39a86"), np.clip(one * .8 + .1 * worn, 0, 1)); c = mix(c, hexc("8c8f8c"), (two > .75) * .5); c *= (1 + .045 * grain + .05 * worn - .10 * pits - .35 * crack)[..., None]; c *= (.82 + .18 * dome)[..., None]
lich = step(1.35, 1.9, wave(36, 6, 60, .8)) * step(.02, .3, dome); c = mix(c, hexc("93a06a"), lich * .45)
g = mix(np.ones((SS, SS, 3)) * hexc("26351a"), hexc("5f7a34"), np.clip(.5 + .2 * tuft + .15 * mid, 0, 1)); ms = 1 - stone; creep = step(.13, .03, edge + .03 * worn) * .7; ms = np.maximum(ms, creep * stone); c = mix(c, g, ms)
tile("slab", L, c, z, np.clip(ms + lich * .3, 0, 1))
