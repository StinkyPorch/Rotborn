"""Ground and rock textures of the Fungal Caverns (textures/caverns/*.webp), 2026-12-22.
Run:  blender -b -P tools/blender/cavern_ground.py -- cobble soil flags rock noises   (then to_webp.gd)
Real stones, leaves and roots are modelled on a square that wraps round at its edges, then looked at
straight from above: *_c = colour with height in alpha, *_n = slope x, slope z, occlusion, moss mask."""
import bpy, bmesh, sys, os, math, random
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "textures", "caverns")
SS = 2048
TAU = math.tau

# ---------------- pictures as arrays (row 0 = v 0) ----------------
def fnoise(seed, lo, hi, slope=1.0):
    """Soft noise that wraps round, 0..1: waves between lo and hi per tile"""
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(SS) * SS; fx, fy = np.meshgrid(f, np.fft.rfftfreq(SS) * SS, indexing="ij")
    k = np.hypot(fx, fy); amp = np.where((k >= lo) & (k <= hi), 1.0 / np.maximum(k, 1) ** slope, 0)
    a = np.fft.irfft2(amp * np.exp(1j * r.uniform(0, TAU, k.shape)), (SS, SS))
    a = (a - a.mean()) / (a.std() + 1e-9)
    return np.clip(0.5 + a * 0.22, 0, 1)
def blur(a, px):
    f = np.fft.fftfreq(SS); fx, fy = np.meshgrid(f, np.fft.rfftfreq(SS), indexing="ij")
    return np.fft.irfft2(np.fft.rfft2(a) * np.exp(-2 * (math.pi * px) ** 2 * (fx * fx + fy * fy)), (SS, SS))
def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, t): return a + (b - a) * (t[..., None] if a.ndim == 3 and t.ndim == 2 else t)
def col(c): return np.ones((SS, SS, 3)) * np.array(c)

class Tile:
    def __init__(s, size): s.L = size; s.v, s.f, s.id, s.cols = [], [], [], []
    def add(s, vs, fs, c):
        """One piece, repeated over the borders it crosses. c: colour"""
        n = len(s.cols); s.cols.append(c); L = s.L
        lo = [min(p[k] for p in vs) for k in (0, 1)]; hi = [max(p[k] for p in vs) for k in (0, 1)]
        for ox in (-L, 0, L):
            for oy in (-L, 0, L):
                if hi[0] + ox < 0 or lo[0] + ox > L or hi[1] + oy < 0 or lo[1] + oy > L: continue
                b = len(s.v); s.v += [Vector((p[0] + ox, p[1] + oy, p[2])) for p in vs]
                s.f += [tuple(b + k for k in f) for f in fs]; s.id += [n] * len(fs)
    def look(s, floor=-0.2):
        tree = BVHTree.FromPolygons(s.v, s.f)
        z = np.full(SS * SS, floor); who = np.full(SS * SS, -1, np.int32)
        d = Vector((0, 0, -1)); px = s.L / SS; cast = tree.ray_cast; i = 0
        for y in range(SS):
            wy = (y + 0.5) * px
            for x in range(SS):
                h = cast(Vector(((x + 0.5) * px, wy, 3.0)), d)
                if h[0] is not None: z[i] = h[0].z; who[i] = s.id[h[2]]
                i += 1
        z = z.reshape(SS, SS); who = who.reshape(SS, SS)
        c = np.array(s.cols + [(0, 0, 0)])[who]
        return z, who, c

def hull(points, bevel=0.0, segs=2):
    bm = bmesh.new()
    for p in points: bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
    bmesh.ops.dissolve_limit(bm, angle_limit=0.08, verts=bm.verts, edges=bm.edges)
    if bevel: bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=segs, affect='EDGES', profile=0.5, clamp_overlap=True)
    bm.verts.index_update()
    r = [v.co.copy() for v in bm.verts], [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free(); return r

def cells(pts, L, gap):
    """The cell of each point (wrapping), shrunk by gap: a list of corners each"""
    out = []
    allp = [(p[0] + ox, p[1] + oy) for ox in (-L, 0, L) for oy in (-L, 0, L) for p in pts]
    for c in pts:
        poly = [(c[0] + x, c[1] + y) for x, y in ((-2, -2), (2, -2), (2, 2), (-2, 2))]
        for o in allp:
            dx, dy = o[0] - c[0], o[1] - c[1]; d = math.hypot(dx, dy)
            if d < 1e-6 or d > 3.5: continue
            nx, ny = dx / d, dy / d; lim = d / 2 - gap; new = []
            for i in range(len(poly)):
                a, b = poly[i], poly[(i + 1) % len(poly)]
                da = (a[0] - c[0]) * nx + (a[1] - c[1]) * ny - lim; db = (b[0] - c[0]) * nx + (b[1] - c[1]) * ny - lim
                if da <= 0: new.append(a)
                if (da < 0) != (db < 0) and da != db:
                    t = da / (da - db); new.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
            poly = new
            if len(poly) < 3: break
        if len(poly) >= 3: out.append((c, poly))
    return out

def relaxed(n, L, seed, rounds=5):
    rr = random.Random(seed); g = int(math.sqrt(n)); pts = [((i + rr.random()) * L / g, (j + rr.random()) * L / g) for i in range(g) for j in range(g)]
    for _ in range(rounds):
        pts = [(sum(q[0] for q in poly) / len(poly) * 0.6 + c[0] * 0.4, sum(q[1] for q in poly) / len(poly) * 0.6 + c[1] * 0.4) for c, poly in cells(pts, L, 0.0)]
    return pts

def stone(t, c, poly, h, rr, colr, round_=0.16, tilt=0.05, bev=0.03, sink=-0.12):
    """A worn stone filling poly: foot, shoulder and a slightly tilted, uneven top"""
    tx, ty = rr.uniform(-tilt, tilt), rr.uniform(-tilt, tilt); pts = []
    r0 = sum(math.hypot(q[0] - c[0], q[1] - c[1]) for q in poly) / len(poly)
    corner = []
    for i in range(len(poly)):   # cut the corners off, so stones come out round
        a, b = poly[i], poly[(i + 1) % len(poly)]
        for k in (0.24, 0.5, 0.76): corner.append((a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k))
    for f, z in ((1.0, sink), (1.0, h * 0.35), (1.0 - round_ * 0.45, h * 0.8), (1.0 - round_ * 1.5, h)):
        for q in corner:
            j = rr.uniform(-0.02, 0.02)
            x, y = c[0] + (q[0] - c[0]) * (f + j), c[1] + (q[1] - c[1]) * (f + j)
            pts.append((x, y, z + (((x - c[0]) * tx + (y - c[1]) * ty) if z > 0 else 0) + (rr.uniform(-0.008, 0.008) if z > 0 else 0)))
    vs, fs = hull(pts, bev); t.add(vs, fs, colr)

def pebble(t, x, y, r, rr, colr, z=0.0):
    a = rr.random() * TAU; pts = []
    for _ in range(16):
        p = Vector((rr.gauss(0, 1), rr.gauss(0, 1), rr.gauss(0, 1))).normalized(); q = (p.x * r * 1.25, p.y * r * 0.9, p.z * r * 0.7)
        pts.append((x + q[0] * math.cos(a) - q[1] * math.sin(a), y + q[0] * math.sin(a) + q[1] * math.cos(a), z + q[2]))
    vs, fs = hull(pts, r * 0.16); t.add(vs, fs, colr)

def leaf(t, x, y, z, L, a, rr, colr):
    vs, fs = [], []
    for i in range(7):
        k = i / 6; w = L * 0.32 * math.sin(math.pi * min(k * 0.92 + 0.06, 1)) ** 0.8; cz = z + 0.02 + L * 0.16 * (k - 0.4) ** 2 * 2
        for s, dz in ((-1, w * 0.45), (0, 0.0), (1, w * 0.45)):
            u, v = (k - 0.5) * L, s * w
            vs.append((x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a), cz + dz))
    for i in range(6):
        for j in (0, 1): fs.append((i * 3 + j, i * 3 + j + 1, i * 3 + j + 4, i * 3 + j + 3))
    t.add(vs, fs, colr)

def root(t, x, y, a, n, r, rr, colr, wob=0.5, z=0.0):
    pts = []
    for i in range(n + 1):
        pts.append((x, y, z + math.sin(i * 0.9 + a) * r * 0.5)); a += rr.uniform(-wob, wob); x += math.cos(a) * 0.14; y += math.sin(a) * 0.14
    vs, fs = [], []
    for i, p in enumerate(pts):
        q = pts[min(i + 1, n)]; o = pts[max(i - 1, 0)]; d = math.atan2(q[1] - o[1], q[0] - o[0]); rad = r * (1 - 0.8 * i / n)
        for k in range(7):
            b = TAU * k / 7; vs.append((p[0] - math.sin(d) * math.cos(b) * rad, p[1] + math.cos(d) * math.cos(b) * rad, p[2] + math.sin(b) * rad))
    for i in range(n):
        for k in range(7): fs.append((i * 7 + k, i * 7 + (k + 1) % 7, (i + 1) * 7 + (k + 1) % 7, (i + 1) * 7 + k))
    t.add(vs, fs, colr)

def save(name, L, h, c, moss, small, hrange, extra_ao=1.0):
    """h in metres. Slopes, occlusion and worn edges come from it"""
    px = L / SS
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) / (2 * px); gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) / (2 * px)
    ln = np.sqrt(gx * gx + gy * gy + 1); nx, ny = -gx / ln, -gy / ln
    ao = np.ones_like(h)
    for r, k in ((0.03, 5.0), (0.09, 3.2), (0.25, 1.4)): ao -= np.clip(blur(h, r / px) - h, 0, 1) * k * extra_ao
    ao = np.clip(ao, 0.12, 1)
    worn = np.clip((h - blur(h, 0.02 / px)) * 40, 0, 1) * (1 - moss)
    if c is not None:
        c = np.clip(c * (0.35 + 0.65 * ao[..., None]) * (1 + 0.45 * worn[..., None]), 0, 1)
    ha = np.clip((h - hrange[0]) / (hrange[1] - hrange[0]), 0, 1)
    def out(rgb, a, nm):
        a = np.maximum(a, 0.02)   # (WebP drops the colour where alpha is exactly 0)
        im = np.concatenate([rgb, a[..., None]], 2)
        s = SS
        if small: im = im.reshape(SS // 2, 2, SS // 2, 2, 4).mean((1, 3)); s = SS // 2
        b = bpy.data.images.new(nm, s, s, alpha=True, float_buffer=False); b.colorspace_settings.name = 'Non-Color'; b.alpha_mode = 'CHANNEL_PACKED'
        b.pixels.foreach_set(im[::-1].astype(np.float32).ravel())   # (Blender counts rows from the bottom)
        b.filepath_raw = os.path.join(OUT, nm + ".png"); b.file_format = 'PNG'; b.save(); print("saved", nm, s, os.path.getsize(b.filepath_raw) // 1024, "KB")
    if c is not None: out(c, ha, name + "_c")
    out(np.stack([nx * 0.5 + 0.5, ny * 0.5 + 0.5, ao], 2), moss if c is not None else ha, name + "_n")

STONES = [(0.47, 0.42, 0.36), (0.40, 0.37, 0.34), (0.52, 0.45, 0.35), (0.36, 0.36, 0.37), (0.44, 0.36, 0.29), (0.50, 0.48, 0.44), (0.33, 0.30, 0.28)]
def vary(c, rr, k=0.08): f = 1 + rr.uniform(-k, k) * 1.6; return tuple(min(1, x * f + rr.uniform(-k, k) * 0.12) for x in c)
def ground_col(seed): return mix(mix(col((0.20, 0.145, 0.10)), col((0.30, 0.225, 0.15)), fnoise(seed, 2, 40)), col((0.13, 0.095, 0.07)), step(0.5, 0.75, fnoise(seed + 1, 3, 90, 0.8)))
def moss_col(seed): return mix(col((0.13, 0.20, 0.07)), col((0.34, 0.42, 0.15)), fnoise(seed, 20, 300, 0.7))

def cobble():
    L = 6.0; t = Tile(L); rr = random.Random(3)
    for c, poly in cells(relaxed(100, L, 3), L, 0.035):
        stone(t, c, poly, rr.uniform(0.05, 0.12), rr, vary(rr.choice(STONES), rr), 0.17, 0.07)
    for _ in range(420): pebble(t, rr.random() * L, rr.random() * L, rr.uniform(0.018, 0.045), rr, vary(rr.choice(STONES), rr, 0.12), -0.015)
    z, who, c = t.look(-0.1)
    soil = -0.025 + 0.05 * (fnoise(10, 2, 60) - 0.5) + 0.012 * (fnoise(11, 60, 500, 0.4) - 0.5)
    chips = 0.010 * (fnoise(12, 8, 300, 0.9) - 0.5) - 0.012 * step(0.70, 0.78, fnoise(13, 30, 200, 0.8))
    zs = z + chips; on = step(-0.004, 0.006, zs - soil)
    m = step(0.42, 0.62, fnoise(14, 2, 40) + 0.12); puff = m * (0.018 + 0.03 * fnoise(15, 40, 260, 0.5))
    low = 1 - step(0.0, 0.05, np.maximum(zs, soil) - soil - puff)   # moss sits in the gaps and laps over the edges
    c = c * (0.78 + 0.44 * fnoise(16, 4, 400, 0.6))[..., None]
    c = mix(ground_col(17), c, on); h = np.maximum(zs, soil)
    creep = step(0.66, 0.76, fnoise(18, 2, 60, 0.9)) * 0.85
    mk = np.clip(np.maximum(low * m, creep), 0, 1); h = h + mk * puff * 0.7 + mk * 0.008 * fnoise(19, 200, 700, 0.1)
    save("cobble", L, h, mix(c, moss_col(20), mk), mk, False, (-0.08, 0.14))

def soil():
    L = 5.0; t = Tile(L); rr = random.Random(8)
    for _ in range(16): root(t, rr.random() * L, rr.random() * L, rr.random() * TAU, rr.randint(7, 14), rr.uniform(0.018, 0.04), rr, vary((0.30, 0.21, 0.14), rr), z=0.012)
    for _ in range(260): pebble(t, rr.random() * L, rr.random() * L, rr.choice([0.015, 0.02, 0.03, 0.03, 0.05, 0.08]), rr, vary(rr.choice(STONES), rr, 0.12))
    for _ in range(170):
        leaf(t, rr.random() * L, rr.random() * L, rr.uniform(0.0, 0.012), rr.uniform(0.09, 0.19), rr.random() * TAU, rr, vary(rr.choice([(0.42, 0.25, 0.11), (0.50, 0.33, 0.13), (0.32, 0.18, 0.11), (0.36, 0.33, 0.14)]), rr, 0.12))
    z, who, c = t.look(-0.2)
    soil = 0.06 * (fnoise(30, 2, 14, 1.2) - 0.5) + 0.022 * (fnoise(31, 14, 120, 0.8) - 0.5) + 0.012 * (fnoise(32, 100, 600, 0.3) - 0.5)
    z = np.where(who >= 0, z + soil * 0.7, z); on = step(-0.002, 0.003, z - soil)
    m = step(0.5, 0.62, fnoise(33, 2, 30)); puff = m * (0.03 + 0.03 * fnoise(34, 12, 70, 0.6) + 0.012 * fnoise(35, 100, 600, 0.2))
    h = np.maximum(z, soil); mk = m * (1 - step(0.0, 0.02, h - soil - puff)); h = np.maximum(h, soil + puff * mk)
    c = mix(ground_col(36) * (0.7 + 0.6 * fnoise(37, 60, 600, 0.3))[..., None], c, on)
    save("soil", L, h, mix(c, moss_col(38), mk), mk, True, (-0.08, 0.12))

def flags():
    L = 6.0; t = Tile(L); rr = random.Random(21); rows = [0, 1.05, 2.2, 3.1, 4.25, 5.05, 6.0]; marks = []
    for j in range(6):
        x = rr.random(); end = x + L; y0, y1 = rows[j], rows[j + 1]
        while x < end - 0.05:
            w = min(rr.uniform(0.8, 1.7), end - x); w = end - x if end - x - w < 0.6 else w; g = 0.028
            q = [(x + g, y0 + g), (x + w - g, y0 + g), (x + w - g, y1 - g), (x + g, y1 - g)]; ctr = (x + w / 2, (y0 + y1) / 2); cl = vary(rr.choice(STONES[:3] + STONES[5:6]), rr, 0.07); h = rr.uniform(0.05, 0.085)
            def slab(p, hh):
                cc = (sum(a[0] for a in p) / len(p), sum(a[1] for a in p) / len(p)); tx, ty = rr.uniform(-0.02, 0.02), rr.uniform(-0.02, 0.02); pts = []
                for a in p:
                    n = Vector((cc[0] - a[0], cc[1] - a[1])).normalized(); cut = rr.uniform(0.0, 0.07)
                    e = (a[0] + n.x * cut, a[1] + n.y * cut)
                    pts += [(e[0], e[1], -0.1), (e[0], e[1], hh + (e[0] - cc[0]) * tx + (e[1] - cc[1]) * ty)]
                vs, fs = hull(pts, 0.022, 3); t.add(vs, fs, vary(cl, rr, 0.03))
            if rr.random() < 0.38 and w > 0.9:   # broken in two or three along a crooked line
                a, b = rr.uniform(0.3, 0.7), rr.uniform(0.3, 0.7); lo = (q[0][0] + (q[1][0] - q[0][0]) * a, q[0][1]); hi = (q[3][0] + (q[2][0] - q[3][0]) * b, q[3][1]); g2 = 0.012
                slab([q[0], (lo[0] - g2, lo[1]), (hi[0] - g2, hi[1]), q[3]], h)
                if rr.random() < 0.7: slab([(lo[0] + g2, lo[1]), q[1], q[2], (hi[0] + g2, hi[1])], h - rr.uniform(0.0, 0.03))
            else:
                slab(q, h)
                if rr.random() < 0.3: marks.append((ctr, min(w, y1 - y0) * 0.33))
            x += w
    for _ in range(300): pebble(t, rr.random() * L, rr.random() * L, rr.uniform(0.014, 0.035), rr, vary(rr.choice(STONES), rr, 0.12), -0.02)
    z, who, c = t.look(-0.1)
    ax = (np.arange(SS) + 0.5) * L / SS; X, Y = np.meshgrid(ax, ax); cut = np.zeros((SS, SS))
    for (cx, cy), r in marks:   # carved spirals, worn half away
        dx = (X - cx + L / 2) % L - L / 2; dy = (Y - cy + L / 2) % L - L / 2; d = np.hypot(dx, dy); a = np.arctan2(dy, dx)
        w = np.abs(((d / r * 3.0 - a / TAU) % 1.0) - 0.5) * r / 3.0; cut = np.maximum(cut, (1 - step(0.012, 0.026, w)) * step(1.03, 0.97, d / r))
    soil = -0.02 + 0.045 * (fnoise(50, 2, 50) - 0.5) + 0.012 * (fnoise(51, 60, 500, 0.4) - 0.5)
    crack = np.abs(fnoise(52, 2, 60, 1.1) - 0.5); crack = (1 - step(0.0, 0.006, crack)) * step(0.5, 0.65, fnoise(53, 1, 12))
    z = z + 0.007 * (fnoise(54, 8, 400, 0.8) - 0.5) - 0.016 * step(0.68, 0.76, fnoise(55, 20, 160, 0.8)) - 0.014 * cut * fnoise(56, 3, 40) * 1.6 - 0.012 * crack
    on = step(-0.004, 0.006, z - soil); h = np.maximum(z, soil)
    m = step(0.45, 0.62, fnoise(57, 2, 40)); puff = m * (0.015 + 0.028 * fnoise(58, 40, 260, 0.5)); low = 1 - step(0.0, 0.04, h - soil - puff)
    mk = np.clip(np.maximum(low * m, step(0.70, 0.78, fnoise(59, 2, 60, 0.9)) * 0.8), 0, 1); h = h + mk * puff * 0.7
    c = mix(ground_col(60), c * (0.8 + 0.4 * fnoise(61, 4, 400, 0.6))[..., None] * (1 - 0.45 * cut[..., None]), on)
    save("flags", L, h, mix(c, moss_col(62), mk), mk, True, (-0.08, 0.12))

def rock():
    """Broken cliff face: only slopes, occlusion and height (sediment.gdshader has the colours)"""
    L = 6.0; t = Tile(L); rr = random.Random(33)
    pts = [(x, y) for x, y in relaxed(81, L, 33, 2)]
    for big in (0, 1):   # chunky faces with smaller broken ones showing between them
        for c, poly in cells(pts if big else relaxed(196, L, 34, 1), L, -0.03):
            if big and rr.random() < 0.3: continue
            d = rr.uniform(0.1, 0.3) if big else rr.uniform(-0.05, 0.16); tx, ty = rr.uniform(-0.35, 0.35), rr.uniform(-0.45, 0.25); p = []
            for q in poly:
                x, y = q; k = rr.uniform(0.55, 0.85); ix, iy = c[0] + (x - c[0]) * k, c[1] + (y - c[1]) * k
                p += [(x, y, -0.6), (x, y, d - rr.uniform(0.03, 0.16) + (y - c[1]) * ty + (x - c[0]) * tx * 0.7), (ix, iy, d + (ix - c[0]) * tx + (iy - c[1]) * ty)]
            vs, fs = hull(p, 0.02, 2); t.add(vs, fs, (1, 1, 1))
    z, who, c = t.look(-0.1)
    crack = 1 - step(0.0, 0.007, np.abs(fnoise(70, 2, 50, 1.1) - 0.5)); crack *= step(0.45, 0.6, fnoise(71, 1, 10))
    h = blur(z, 2.5) + 0.05 * (fnoise(72, 4, 200, 1.3) - 0.5) + 0.004 * (fnoise(73, 100, 400, 0.4) - 0.5) - 0.03 * crack
    save("rock", L, h, None, np.zeros((SS, SS)), True, (-0.15, 0.4), 0.22)

def noises():
    """Four soft noises in one small picture, for the shaders to lay out areas with"""
    a = np.stack([fnoise(90, 1, 12, 1.3), fnoise(91, 1, 24, 1.1), fnoise(92, 2, 60, 1.0), fnoise(93, 4, 120, 0.9)], 2)
    im = a.reshape(SS // 4, 4, SS // 4, 4, 4).mean((1, 3)); b = bpy.data.images.new("noises", SS // 4, SS // 4, alpha=True); b.colorspace_settings.name = 'Non-Color'; b.alpha_mode = 'CHANNEL_PACKED'
    b.pixels.foreach_set(im[::-1].astype(np.float32).ravel()); b.filepath_raw = os.path.join(OUT, "noises.png"); b.file_format = 'PNG'; b.save(); print("saved noises")

os.makedirs(OUT, exist_ok=True)
for k in sys.argv[sys.argv.index("--") + 1:]: globals()[k]()
