"""Makes textures/boss_crust.png: cracked crust for the Rot King (shaders/boss_skin.gdshader), repeats without a seam.
R, G: slope across and up; B: how far from a crack (0 in it); A: height. Run: blender -b -P"""
import bpy, os, numpy as np
N = 512; rng = np.random.default_rng(11)
fx = np.fft.fftfreq(N) * N; X, Y = np.meshgrid(fx, fx); k_ = np.sqrt(X * X + Y * Y) + 1e-6
def noise(f, wide=0.6):
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-(np.log(k_ / f) / wide) ** 2)).real
    return a / np.abs(a).max()
def norm(a): return (a - a.min()) / (a.max() - a.min())
iy, ix = np.mgrid[0:N, 0:N].astype(float); wx = noise(7) * 26 + noise(26) * 7; wy = noise(7) * 26 + noise(26) * 7
def cells(n, seed):
    r = np.random.default_rng(seed); best = np.full((N, N), 1e9); second = best.copy(); who = np.zeros((N, N))
    g = int(n ** 0.5); pts = [((i + r.uniform(0.1, 0.9)) * N / g, (j + r.uniform(0.1, 0.9)) * N / g) for i in range(g) for j in range(g)]
    for q, (x, y) in enumerate(pts):
        dx = (ix + wx - x + N / 2) % N - N / 2; dy = (iy + wy - y + N / 2) % N - N / 2; d = np.sqrt(dx * dx + dy * dy)
        m = d < best; second = np.where(m, best, np.minimum(second, d)); who = np.where(m, r.random(), who); best = np.where(m, d, best)
    return second - best, who
e1, w1 = cells(36, 1); e2, w2 = cells(196, 2)
far = np.clip(e1 / 34, 0, 1); fine = np.clip(e2 / 11, 0, 1)
h = norm(np.clip(e1 / 9, 0, 1) ** 0.6 * 0.6 + 0.16 * fine ** 0.7 + 0.2 * w1 + 0.12 * norm(noise(40)) + 0.1 * norm(noise(14)))
gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5; k = 3.4
px = np.stack([np.clip(0.5 + gx * k, 0, 1), np.clip(0.5 + gy * k, 0, 1), far, h], -1).astype(np.float32)
im = bpy.data.images.new("d", N, N, alpha=True); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = 'CHANNEL_PACKED'; im.pixels.foreach_set(px.ravel())
im.filepath_raw = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "textures", "boss_crust.png"); im.file_format = 'PNG'; im.save(); print("CRUST", far.mean(), h.mean())
