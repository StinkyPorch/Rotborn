"""Makes textures/boss_detail.png: relief for the big bosses' skin (shaders/boss_skin.gdshader), repeats without a seam.
R, G: slope across and up; B: height of old bark (long ridges); A: height of pores and pebbles. Run: blender -b -P"""
import bpy, os, numpy as np
N = 512; rng = np.random.default_rng(7)
fx = np.fft.fftfreq(N) * N; X, Y = np.meshgrid(fx, fx)
def noise(f, sx=1.0, sy=1.0, wide=0.6):
    k = np.sqrt((X * sx) ** 2 + (Y * sy) ** 2) + 1e-6
    a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * np.exp(-(np.log(k / f) / wide) ** 2)).real
    return a / np.abs(a).max()
def norm(a): return (a - a.min()) / (a.max() - a.min())
warp = noise(5) * 9
def ridged(f, sy): 
    a = noise(f, 1.0, sy); a = 1 - np.abs(a / a.std()).clip(0, 1.6) / 1.6
    iy, ix = np.mgrid[0:N, 0:N]; return a[iy, (ix + warp.astype(int)) % N]
bark = norm(0.62 * ridged(9, 3.2) ** 1.4 + 0.26 * ridged(22, 2.6) + 0.12 * norm(noise(60)))
pts = rng.random((420, 2)) * N; iy, ix = np.mgrid[0:N, 0:N]; d = np.full((N, N), 1e9)
for x, y in pts:
    dx = np.abs(ix - x); dy = np.abs(iy - y); dx = np.minimum(dx, N - dx); dy = np.minimum(dy, N - dy); d = np.minimum(d, dx * dx + dy * dy)
pore = norm(np.sqrt(np.clip(1 - d / (13.0 ** 2), 0, 1)) * 0.8 + 0.2 * norm(noise(40)))
def slope(h): return (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * 0.5, (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * 0.5
gx, gy = slope(bark); k = 4.0
px = np.stack([np.clip(0.5 + gx * k, 0, 1), np.clip(0.5 + gy * k, 0, 1), bark, pore], -1).astype(np.float32)
im = bpy.data.images.new("d", N, N, alpha=True); im.colorspace_settings.name = "Non-Color"; im.alpha_mode = 'CHANNEL_PACKED'
im.pixels.foreach_set(px.ravel())
im.filepath_raw = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "textures", "boss_detail.png"); im.file_format = 'PNG'; im.save()
print("DETAIL", bark.mean(), pore.mean(), np.abs(gx).max())
