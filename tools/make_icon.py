# The icon: the mushroom of the logo (rot_logo.gd) with its golden crown, bolder than in the logo, and bolder still where it is
# tiny (the taskbar). Writes icon.png (256) and icon.ico (every size Windows asks for). Needs numpy only:
#   python tools/make_icon.py [folder]
import os, struct, sys, zlib
import numpy as np
RED, CREAM, GOLD = (0.767, 0.171, 0.143), (0.916, 0.876, 0.773), (0.945, 0.700, 0.235)   # as in rot_logo.gd
TILE, RIM = (0.055, 0.083, 0.079), (0.150, 0.200, 0.185)
SIZES = (16, 20, 24, 32, 40, 48, 64, 96, 128, 256)

def inside(pts, x, y):
    hit = np.zeros(x.shape, bool); j = len(pts) - 1
    for i in range(len(pts)):
        (ax, ay), (bx, by) = pts[i], pts[j]
        if ay != by: hit ^= ((ay > y) != (by > y)) & (x < (bx - ax) * (y - ay) / (by - ay) + ax)
        j = i
    return hit

def tile(x, y, half, r):
    qx, qy = np.maximum(np.abs(x) - half + r, 0), np.maximum(np.abs(y) - half + r, 0)
    return (qx * qx + qy * qy <= r * r) & (np.abs(x) <= half) & (np.abs(y) <= half)

def draw(n):
    tiny, small = n <= 24, n <= 48
    ss = max(8, 1024 // n); m = n * ss                       # supersampled, then averaged
    g = (np.arange(m) + .5) / m * 2 - 1; x, y = np.meshgrid(g, -g)
    out = np.zeros((m, m, 4))
    def put(mask, col): out[mask] = (*col, 1)
    put(tile(x, y, 1.0 if small else .97, .42), RIM if not small else TILE)
    if not small: put(tile(x, y, .97 - .035, .385), TILE)
    k = .90 if small else .83                                # one unit of the logo
    u, v = x / k, y / k + (2.085 if small else 2.10)
    cap = [(.95 * np.cos(a), 1.75 + .72 * np.sin(a)) for a in np.linspace(0, np.pi, 97)] + [(-.72, 1.60), (.72, 1.60)]
    w = 1.55 if small else 1.3
    stem = [(a * w, b) for a, b in ((-.20, 1.60 if small else 1.55), (.20, 1.60 if small else 1.55), (.15, 1.36), (.22, 1.13), (-.22, 1.13), (-.15, 1.36))]
    c = 1.42 if tiny else 1.3 if small else 1.16
    lift = 2.50 if small else 2.555
    crown = [(a * c, lift + b * c) for a, b in ((-.42, -.08), (-.50, .28), (-.24, .10), (0, .40), (.24, .10), (.50, .28), (.42, -.08), (.20, -.015), (0, 0), (-.20, -.015))]
    put(inside(stem, u, v), CREAM); put(inside(cap, u, v), RED)
    spots = ((0, 2.07, .21, .17), (-.52, 1.90, .16, .15), (.52, 1.90, .16, .15)) if small else ((0, 2.11, .17, .14), (-.46, 2.01, .12, .12), (.46, 2.01, .12, .12), (-.24, 1.83, .06, .05), (.24, 1.83, .06, .05), (-.70, 1.84, .06, .06), (.70, 1.84, .06, .06))
    for a, b, p, q in spots: put(((u - a) / p) ** 2 + ((v - b) / q) ** 2 <= 1, CREAM)
    if small: put(inside([(a * 1.10, lift + (b - lift) * 1.0 - .075) for a, b in crown], u, v), TILE)   # (a dark line between crown and cap)
    put(inside(crown, u, v), GOLD)
    a = out[..., 3:]; s = out.copy(); s[..., :3] *= a
    s = s.reshape(n, ss, n, ss, 4).mean((1, 3)); s[..., :3] /= np.maximum(s[..., 3:], 1e-6)
    return np.clip(np.round(s * 255), 0, 255).astype(np.uint8)

def png(a):
    h, w = a.shape[:2]; raw = b"".join(b"\0" + r.tobytes() for r in a)
    def chunk(t, d): return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b"")

def bmp(a):   # what an .ico holds below 256: upside down, blue first, and an old black and white mask
    n = len(a); mask = np.packbits(a[::-1, :, 3] < 128, axis=1); pad = (-mask.shape[1]) % 4
    return struct.pack("<IiiHHIIiiII", 40, n, n * 2, 1, 32, 0, 0, 0, 0, 0, 0) + a[::-1][..., [2, 1, 0, 3]].tobytes() + np.pad(mask, ((0, 0), (0, pad))).tobytes()

if __name__ == "__main__":
    to = sys.argv[1] if len(sys.argv) > 1 else os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    pics = [draw(n) for n in SIZES]; open(os.path.join(to, "icon.png"), "wb").write(png(pics[-1]))
    data = [png(p) if n == 256 else bmp(p) for n, p in zip(SIZES, pics)]; at = 6 + 16 * len(SIZES); head = struct.pack("<HHH", 0, 1, len(SIZES))
    for n, d in zip(SIZES, data): head += struct.pack("<BBBBHHII", n % 256, n % 256, 0, 0, 1, 32, len(d), at); at += len(d)
    open(os.path.join(to, "icon.ico"), "wb").write(head + b"".join(data)); print("icon ok", at)
