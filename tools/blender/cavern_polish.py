"""Newer versions of single cavern models (models/caverns/polish.glb), 2026-12-28.
Run:  blender -b -P tools/blender/cavern_polish.py
Now: PoolBells, the three lit bells over a healing pool (same size and place as in cavern_ring.py)."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "polish"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))

def smooth(pts, sub):   # a soft curve through the points
    pts = [Vector(p) for p in pts]; out = []
    for i in range(len(pts) - 1):
        a, b, c, d = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(sub):
            t = k / sub; out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out + [pts[-1]]

def poolbells():
    m = M(); FOOT = (0.38, 0.31, 0.21); MID = (0.50, 0.51, 0.34); TOP = (0.74, 0.78, 0.60)
    for k in range(3):
        a = k * TAU / 3 + 0.5; x, y = math.cos(a) * 1.45, math.sin(a) * 1.45
        pts = smooth([(x, y, -0.05), (x * 1.08, y * 1.08, 0.7), (x * 0.98, y * 0.98, 1.5), (x * 0.72, y * 0.72, 2.05), (x * 0.46, y * 0.46, 2.1), (x * 0.38, y * 0.38, 1.92)], 4)
        n = len(pts) - 1; seg = 12
        rad = [lerp(0.078, 0.03, (i / n) ** 0.7) + 0.05 * math.exp(-i * 0.9) + 0.010 * (i % 4 == 0 and 0 < i < n) for i in range(n + 1)]
        vs, fs = tube(pts, rad, seg, lambda q, i: (1.08 if q % 2 else 0.86) * (1 + 0.05 * n3((q * 0.7, i * 0.5, k), 1, 3)))
        def col(i, p):   # woody at the foot, pale and tender near the bell; the grooves darker
            t = (i // seg) / n; c = mix(FOOT, MID, clamp(t * 2.2)) if t < 0.45 else mix(MID, TOP, (t - 0.45) / 0.55)
            return mix(c, (0.10, 0.10, 0.06), (0.0 if (i % seg) % 2 else 0.55) * (1 - 0.5 * t) + 0.25 * clamp(0.5 + n3(p, 5, k)) * (1 - t))
        m.add(vs, fs, col, lambda i, p: 0.10 * sstep(0.6, 1.0, (i // seg) / n), lambda i, p: 0.05 + 0.25 * sstep(0.7, 1.0, (i // seg) / n))
        # the bell: seven soft lobes, darker at the crown and between them, brightest at the lip
        prof = [(0.02, 0.06), (0.07, 0.045), (0.12, 0.01), (0.155, -0.06), (0.175, -0.15), (0.185, -0.24), (0.205, -0.33), (0.27, -0.42), (0.235, -0.41), (0.17, -0.32), (0.13, -0.2), (0.05, -0.1)]; bs = 28
        vs, fs = revolve(prof, bs, lambda q, i: 1 + 0.09 * math.cos(q * TAU / bs * 7) * clamp((i - 1) / 6)); fs = [f[::-1] for f in fs]   # (faces outward: it showed its inside)
        def bc(i, p):
            j = i // bs; g = 0.5 - 0.5 * math.cos((i % bs) * TAU / bs * 7)
            return mix(mix((0.42, 0.52, 0.40), PALE_, clamp(j / 6)), (0.35, 0.48, 0.42), 0.55 * g * (j < 7))
        m.add(vs, fs, bc, lambda i, p: [0.05, 0.06, 0.08, 0.12, 0.18, 0.26, 0.38, 0.6, 0.7, 0.8, 0.9, 1.0][i // bs], lambda i, p: [0.4, 0.5, 0.7][min(i // bs, 2)] if i // bs < 3 else 0.9, Matrix.Translation((x * 0.38, y * 0.38, 1.9)))
        for q in range(4): blade(m, (x, y, 0), a + (q - 1.5) * 0.8, 0.5, 0.10, 0.8, 1.3, (0.24, 0.36, 0.19), n=6, tint=0.1)
    finish(m, "PoolBells", 75, ao=0.4, reach=0.4, recalc=False)
PALE_ = (0.93, 0.95, 0.88)
poolbells()
export("polish")
