"""Builds models/caverns/ledges.glb: the four high places, one for each area of the map (2026-12-27).
Run:  blender -b -P tools/blender/cavern_ledges.py -- ledges
  PlaceRock_0..3   the cliff they are hollowed out of, sculpted as a solid field and then meshed
  PlaceFloor_0..3  the ground to walk on, out to the ragged rim
  Place_0..3       what stands there: a drowned temple, a mushroom hollow, a crystal grotto, a spring's terraces
x along the wall, -y out over the map, z = 0 the walkable top. RIM (how far the rim juts out) is also in ledge.gd."""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "ledges"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
import numpy as np, openvdb

BASE = 1.5
RIM = [[(-1.0, 6.4, 2.6)], [(-3.4, 4.6, 1.6), (4.2, 3.6, 0.9)], [(1.2, 5.2, 1.8), (-4.0, 3.2, 0.6)], [(0.0, 8.2, 5.0)]]   # circles: along, radius, how far behind the cliff line
G = np.random.default_rng(8).random((64, 64, 64)).astype(np.float32)
def vn(x, y, z, f, o=0):
    """soft noise, -1..1"""
    r = 0
    p = [np.asarray(a, np.float32) * f + o * 7.31 for a in np.broadcast_arrays(x, y, z)]
    i = [np.floor(a).astype(int) for a in p]; t = [a - b for a, b in zip(p, i)]; t = [a * a * (3 - 2 * a) for a in t]
    for c in range(8):
        k = [(c >> j) & 1 for j in range(3)]; w = 1
        for j in range(3): w = w * (t[j] if k[j] else 1 - t[j])
        r = r + w * G[(i[0] + k[0]) % 64, (i[1] + k[1]) % 64, (i[2] + k[2]) % 64]
    return r * 2 - 1
def fbm(x, y, z, f, o=0, n=4): return sum(vn(x, y, z, f * 2 ** k, o + k) * .5 ** k for k in range(n))
def blocks(x, z, f, sq, o=0):
    """broken cliff: flat faces at different depths with cracks between. 0..1, crack 0..1"""
    x = x + .8 * vn(x, z, 0, .35, o + 3); z = z + .6 * vn(x, z, 5, .35, o + 4)
    u, v = x * f, z * f * sq; iu, iv = np.floor(u).astype(int), np.floor(v).astype(int); d1 = np.full(u.shape, 9.0); d2 = d1.copy(); h = np.zeros(u.shape)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            cu, cv = iu + a, iv + b; ju, jv, jh = G[cu % 64, cv % 64, (o * 5) % 64], G[cu % 64, cv % 64, (o * 5 + 1) % 64], G[cu % 64, cv % 64, (o * 5 + 2) % 64]; jt = G[cu % 64, cv % 64, (o * 5 + 3) % 64] - .5
            du, dv = cu + ju - u, cv + jv - v; d = np.hypot(du, dv); n = d < d1; d2 = np.where(n, d1, np.minimum(d2, d)); d1 = np.where(n, d, d1); h = np.where(n, jh + jt * (du - dv) * .7, h)
    return h, np.clip(1 - (d2 - d1) / .13, 0, 1)
S_ = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def rim(i, x):
    x = np.asarray(x, np.float32); r = np.full(x.shape, BASE)
    for c, R_, back in RIM[i]: r = np.maximum(r, np.sqrt(np.maximum(R_ * R_ - (x - c) ** 2, 0)) - back)
    return r
def soft_rim(i, x): return np.mean([rim(i, x + d) for d in (-.9, -.45, 0, .45, .9)], 0)
def under(i, x, z):
    """how far the rock juts out below the floor"""
    j = soft_rim(i, x); t = np.clip(-z / 9.5, 0, 1); a = j * (1 - t) ** (1.5 if i != 3 else 1.15) + 1.7 * S_(0, .10, t) * (1 - t) - 2.4 * t ** 2
    lay = .5 * np.abs(((z + 1.4 * vn(x, 0, 0, .13, i)) / 1.7) % 1 - .5) * 2   # beds of rock, one over the other
    h, cr = blocks(x, z, .42, 1.5, i); a = a + (h - .75) * 2.0 * S_(0, -2.0, z) + (lay - .45) * .9 * S_(0, -1.4, z) - cr * .5 * S_(-.2, -1, z)
    lip = np.clip((z + .75) / .75, 0, 1); return np.minimum(a, 9) - .40 * lip ** 3 + .32
def pillar(i, x, z):
    """the cliff beside and over the hollow"""
    ax = np.abs(x); h, cr = blocks(x + 31, z, .30, .8, i + 5)
    bulge = 2.3 * np.exp(-((ax - 14.6) / 2.1) ** 2) * (1 - .35 * S_(5, 16, z)) + .8 * vn(x, z, i, .16, 9 + i)
    return bulge + (h - .55) * 1.5 - cr * .55 - 3.4 * S_(16.5, 20.5, ax) - .3
CROWN = [None, None, 14.5, None]
def wide(i, x, z):
    s = np.sign(x); zz = np.maximum(z, 0)
    w = 12.2 + .9 * vn(s * 3, z, i, .22, 20 + i) - .9 * np.exp(-zz / .55) - [1.6, 3.6, 0, 2.6][i] * S_(4, 17, zz)
    if CROWN[i]: w = w * np.sqrt(np.maximum(1 - (zz / (CROWN[i] + .8 * vn(x, 0, 0, .3, 5))) ** 2.6, 0)) + 1e-3
    return w
def back(i, x, z):
    h, cr = blocks(x, z, .34, .9, i + 9); zz = np.maximum(z, 0)
    return 12.6 - (h - .3) * 1.3 + .35 * cr - .9 * np.exp(-zz / .5) + .5 * vn(x, z, i, .3, 30 + i) - [0, 0, 1.0, 0][i] * S_(5, 13, zz)
def rock(i):
    vx = .30; x = np.arange(-21.5, 21.5, vx); y = np.arange(-6, 15.4, vx); z = np.arange(-11.5, 25.5, vx)
    X2, Z2 = np.meshgrid(x, z, indexing="ij"); F = np.where(Z2 < 0, under(i, X2, Z2), pillar(i, X2, Z2))
    side_ = S_(12.2, 14.0, np.abs(X2)); low = S_(-3.0, 0, Z2); F = np.where(Z2 < 0, F * (1 - side_ * low) + pillar(i, X2, Z2 * 0) * side_ * low - 3.4 * S_(15.5, 20, np.abs(X2)) * (1 - low), F)
    F = F - 3.5 * S_(-8.0, -11.0, Z2) - 1.2 * S_(21, 25, Z2)
    W, Bk = wide(i, X2, Z2), back(i, X2, Z2); X, Y, Z = np.meshgrid(x, y, z, indexing="ij", sparse=True)
    f3 = .30 * fbm(X, Y, Z, .55, 40 + i, 3); big = .9 * np.abs(vn(X, Y, Z * .45, .42, 50 + i)) + .5 * np.abs(vn(X, Y, Z, .9, 52 + i)) - .45   # (ribs and hollows down the walls)
    f3 = f3 + big * S_(.2, 2.5, np.abs(Z))
    wall = -F[:, None, :] - Y - f3   # (<0 = rock)
    p = 3.6; q = ((np.abs(X) / W[:, None, :]) ** p + (np.maximum(Y + 5, 0) / (Bk[:, None, :] + 5)) ** p) ** (1 / p) - 1
    cav = q * 9 + f3 * S_(0, 1.2, Z)
    cav = np.maximum(cav, -(Z + .02) )
    s = np.maximum(wall, -cav); s = np.maximum(s, Y - 14.6)
    g = openvdb.FloatGrid(); g.copyFromArray(s.astype(np.float32)); g.background = 3.0
    v, tr, qu = g.convertToPolygons(0.0, 0.0); v = v * vx + np.array([x[0], y[0], z[0]])
    me = bpy.data.meshes.new("r"); me.from_pydata(v.tolist(), [], [tuple(int(a) for a in f) for f in qu.tolist()] + [tuple(int(a) for a in f) for f in tr.tolist()]); me.validate()
    bm = bmesh.new(); bm.from_mesh(me)
    dead = [f for f in bm.faces if (lambda c: abs(c.x) > 20.9 or c.y > 14.1 or c.z < -11.0 or c.z > 24.9 or (c.z > -.2 and c.z < .1 and abs(c.x) < 10.6 and -1.0 < c.y < 11.0))(f.calc_center_median())]
    bmesh.ops.delete(bm, geom=dead, context='FACES'); bmesh.ops.triangulate(bm, faces=bm.faces); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    ob = bpy.data.objects.new("PlaceRock_%d" % i, me); bpy.context.collection.objects.link(ob); bpy.context.view_layer.objects.active = ob
    d = ob.modifiers.new("d", "DECIMATE"); d.ratio = min(1, 15000 / max(1, len(me.polygons)))
    me2 = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get())); ob.modifiers.clear(); ob.data = me2; me = me2; me.materials.clear()
    # normals: which way is out
    n = sum((1 if p_.normal.y < 0 else -1) * p_.area for p_ in me.polygons)
    if n < 0: me.flip_normals()
    ca = me.color_attributes.new("Col", 'FLOAT_COLOR', 'POINT'); [setattr(c, "color", (1, 1, 1, 1)) for c in ca.data]; me.color_attributes.active_color = ca
    me.shade_smooth(); me.set_sharp_from_angle(angle=math.radians(48)); me.name = ob.name; OBJS.append(ob); print("  %-14s %6d tris" % (ob.name, len(me.polygons)))
    return BVHTree.FromPolygons([x_.co.copy() for x_ in me.vertices], [tuple(p_.vertices) for p_ in me.polygons])
def floor_(i):
    m = M(); xs = [-13.4 + .4 * k for k in range(68)]; vs = []; ys = [0, .03, .08, .3, .65, 1]
    for x in xs:
        a = -float(soft_rim(i, x)) + .10 * n3((x, 3, i), .9)
        for t in ys: vs.append(Vector((x, lerp(a, 13.0, t), (-.16 if t == 0 else -.03 if t < .05 else .04))))
    n = len(ys); m.add(vs, [(k * n + j, (k + 1) * n + j, (k + 1) * n + j + 1, k * n + j + 1) for k in range(len(xs) - 1) for j in range(n - 1)], (1, 1, 1))
    finish(m, "PlaceFloor_%d" % i, 60, ao=0, ground=False, recalc=False)
MOSS = (.26, .36, .12); MOSSD = (.12, .19, .07); STONE = (.60, .56, .47); STONED = (.32, .30, .26); BARK = (.36, .27, .19)
def drape(m, i, tr, rr, keep=lambda x: True):
    """moss over the rim, hanging in tongues"""
    x = -12.6
    while x < 12.4:
        w = rr.uniform(.7, 1.7); L = rr.uniform(.5, 1.3) * (2.1 if rr.random() < .22 else 1)
        if keep(x + w / 2):
            vs = []; nx, nz = 9, 6
            for a in range(nx):
                u = a / (nx - 1); px = x + w * u; e = math.sin(u * math.pi) ** .9 * (1 + .25 * math.sin(u * 17 + x)); r0 = -float(soft_rim(i, px)) - .06
                for b in range(nz):
                    t = b / (nz - 1); z = .075 - L * e * max(0, t - .3) / .7; y = r0 + .55 - .62 * min(1, t / .3) ** 1.0
                    if t > .3:
                        h = tr.ray_cast(Vector((px, -9, z)), Vector((0, 1, 0))); y = min(r0 - .02, (h[0].y - .07) if h[0] else r0) if h[0] and h[0].y < r0 + 1.4 else r0 - .05
                    vs.append(Vector((px, y, z + (.03 if b == 0 else 0))))
            fs = [(a * nz + b, a * nz + b + 1, (a + 1) * nz + b + 1, (a + 1) * nz + b) for a in range(nx - 1) for b in range(nz - 1)]; k0 = rr.uniform(.8, 1.2)
            m.add(vs, fs, lambda q, p: tuple(c * k0 for c in mix(MOSS, MOSSD, (q % nz) / (nz - 1) * .8))); m.add([v + Vector((0, .05, -.01)) for v in vs], [f[::-1] for f in fs], MOSSD)
        x += w * rr.uniform(.72, 1.05)
def stone(m, c, size, rr, col=STONE, yaw=0.0, bev=.07, mossy=.5, xf=None):
    q = Matrix.Translation(Vector(c)) @ Matrix.Rotation(yaw, 4, 'Z'); s = Vector(size) / 2
    vs, fs = hull([Vector((a * s.x * rr.uniform(.93, 1), b * s.y * rr.uniform(.93, 1), d * s.z)) for a in (-1, 1) for b in (-1, 1) for d in (-1, 1)], bev); k = rr.uniform(.82, 1.12)
    top = max(v.z for v in map(Vector, vs)); m.add(vs, fs, lambda i, p: mix(tuple(c_ * k for c_ in col), MOSS, mossy * sstep(top - .12, top, p.z) * sstep(-.2, .3, n3((p.x + c[0], p.y + c[1], 0), .9))), xf=(xf @ q) if xf else q)
def column(m, x, y, h, r, rr, broken=False):
    stone(m, (x, y, .16), (r * 3, r * 3, .34), rr); vs, fs = revolve([(r * 1.32, .32), (r * 1.34, .48), (r * 1.08, .60)], 20); m.add(vs, fs, STONE, xf=T3(x, y, 0))
    prof = []; nd = max(2, int(h / 1.6))
    for d in range(nd): a, b = .58 + (h - .58) * d / nd, .58 + (h - .58) * (d + 1) / nd; prof += [(r * .95, a), (r, a + .05), (r, b - .05), (r * .95, b)]
    vs, fs = revolve(prof, 24, lambda k, i: (1 if k % 2 else .90) * (1 - .05 * (i // 4) / nd)); jig = [rr.uniform(-.05, .05) for _ in range(nd)]
    m.add([Vector((p[0] + jig[(q // 24) // 4], p[1], p[2] + (.32 * p[0] + .25 * n3((p[0] * 3, p[1] * 3, 1), 1) if broken and q // 24 >= len(prof) - 2 else 0))) for q, p in enumerate(vs)], fs, lambda q, p: mix(STONE if q % 2 else STONED, MOSS, .55 * sstep(.1, .5, n3(p, .8, x)) + .4 * sstep(1.2, .3, p.z)), xf=T3(x, y, 0))
    if not broken: vs, fs = revolve([(r * .98, h), (r * 1.25, h + .22), (r * 1.3, h + .34)], 20); m.add(vs, fs, STONE, xf=T3(x, y, 0)); stone(m, (x, y, h + .50), (r * 3.0, r * 3.0, .34), rr)
def T3(x, y, z): return Matrix.Translation((x, y, z))
def root(m, pts, r0, r1, col=BARK, seg=7, sm=5):
    q = []; P = [Vector(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]
    for i in range(1, len(P) - 2):
        for k in range(sm): t = k / sm; a, b, c, d = P[i - 1:i + 3]; q.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    q.append(P[-2]); n = len(q); vs, fs = tube(q, [lerp(r0, r1, (i / (n - 1)) ** .8) for i in range(n)], seg, lambda k, i: 1 + .16 * math.sin(k * 2.4 + i * .35)); m.add(vs, fs, lambda i, p: mix(col, tuple(c * .5 for c in col), clamp(.5 + n3(p, 2.2, 1))))
def spike(m, base, d, L, r, seed, glow=.9):
    q = Matrix.Translation(Vector(base)) @ Vector(d).normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4(); rr = random.Random(seed); sq = rr.uniform(.75, 1.0)
    r *= 1.45; vs, fs = revolve([(r * .80, -.3), (r, L * .15), (r * .90, L * .70), (.01, L)], 6, lambda k, i: 1 + .12 * math.sin(k * 2.1 + seed)); vs = [Vector((p[0], p[1] * sq, p[2])) for p in vs]
    m.add(vs, fs, lambda i, p: mix((.20, .14, .30), (.74, .66, .92), sstep(-.1 * L, L, p.z) * (.75 if (i % 6) % 2 else 1.0)), lambda i, p: glow * (.05 + .75 * sstep(L * .25, L, p.z) ** 2), 1.0, xf=q)
def cluster(m, c, up, n, L, rr, spread=.7, r=.30):
    up = Vector(up).normalized(); a = up.orthogonal().normalized(); b = up.cross(a)
    for k in range(n):
        t = rr.random() * TAU; q = math.sqrt(k / n) * spread; d = up + (a * math.cos(t) + b * math.sin(t)) * q * 1.1; l = L * (1.15 - .75 * q) * rr.uniform(.75, 1.15); spike(m, Vector(c) + (a * math.cos(t) + b * math.sin(t)) * q * L * .34, d, l, r * l / L * rr.uniform(.8, 1.3), k + int(L * 10))
def wall_at(tr, x, z, o=.0):
    h = tr.ray_cast(Vector((x, -2.0 if abs(x) < 11.5 else -9, z)), Vector((0, 1, 0))); return Vector((x, (h[0].y if h[0] else 12.5) + o, z))
def front_at(tr, x, z): h = tr.ray_cast(Vector((x, -12, z)), Vector((0, 1, 0))); return h[0] if h[0] else Vector((x, 0, z))
def shelves(m, i, tr, rr, spots, col, glow=.7):
    for x, z, w in spots:
        p = front_at(tr, x, z)
        for k in range(rr.randint(2, 3)): q = w * (1 - .24 * k); oshelf(m, p + Vector((rr.uniform(-.4, .4), .15, -.55 * k * w ** .5)), q, q * .62, .14 + .07 * q, k + int(x * 7), col, 14, 1.0, glow)
def lay(m, i, tr):
    rr = random.Random(60 + i); drape(m, i, tr, rr, (lambda x: not -2.2 < x < 1.6) if i == 3 else (lambda x: True))
    if i == 0:   # a drowned temple: a half ring of columns, a great door with a lit seal, two broken pillars on the balcony's edge
        for k, (x, y, h, br) in enumerate(((-9.6, 8.0, 5.6, False), (-7.0, 10.3, 6.4, False), (-3.6, 11.2, 6.4, False), (3.6, 11.2, 6.4, False), (7.0, 10.3, 6.4, False), (9.8, 7.6, 2.6, True))): column(m, x, y, h, .52, rr, br)
        for a, b in (((-9.6, 8.0, 6.45), (-7.0, 10.3, 7.05)), ((-7.0, 10.3, 7.25), (-3.6, 11.2, 7.25)), ((3.6, 11.2, 7.25), (7.0, 10.3, 7.25))):
            a, b = Vector(a), Vector(b); d = b - a; L = d.length + 1.1; Q = Matrix.Translation((a + b) / 2) @ Matrix.Rotation(math.atan2(d.y, d.x), 4, 'Z') @ Matrix.Rotation(-math.asin(d.z / d.length), 4, 'Y')
            stone(m, (0, 0, 0), (L, 1.1, .62), rr, xf=Q); stone(m, (0, -.08, .46), (L + .3, 1.35, .28), rr, xf=Q)
        for s in (-1, 1):   # the door
            for k in range(6): stone(m, (s * 2.15, 11.9, .45 + k * .86), (.95 + .1 * (k % 2), 1.3, .84), rr)
        for k in range(9): a = math.pi * (k + .5) / 9; stone(m, (0, 0, 0), (.98, 1.35, .95), rr, xf=T3(math.cos(a) * 2.15, 11.9, 5.25 + math.sin(a) * 2.0) @ Matrix.Rotation(-(a - math.pi / 2), 4, 'Y'))
        vs, fs = revolve([(1.95, 0), (.01, 0)], 28, None, None, False, False); seal = T3(0, 12.0, 5.2) @ Matrix.Rotation(math.pi / 2, 4, 'X'); m.add(vs, fs, (.10, .13, .10), xf=seal); stone(m, (0, 12.35, 2.7), (3.6, .6, 5.4), rr, (.16, .18, .15), mossy=.1)
        for R_, w in ((1.55, .07), (1.05, .06), (.42, .08)):
            vs, fs = tube([Vector((math.cos(TAU * k / 36) * R_, 11.93, 5.2 + math.sin(TAU * k / 36) * R_)) for k in range(37)], [w] * 37, 5); m.add(vs, fs, (.8, 1, .6), 1.0, 1.0)
        for k in range(12):
            a = TAU * k / 12; vs, fs = tube([Vector((math.cos(a) * q, 11.92, 5.2 + math.sin(a) * q)) for q in ((.5, 1.0) if k % 2 else (1.12, 1.48))], [.045] * 2, 4); m.add(vs, fs, (.8, 1, .6), 1.0, 1.0)
        for k in range(5): x = (k - 2) * .55; vs, fs = tube([Vector((x, 12.02, z)) for z in (1.0, 1.5 + .7 * (2 - abs(k - 2)), 3.0)], [.05] * 3, 4); m.add(vs, fs, (.8, 1, .6), .9, 1.0)
        for k in range(3): stone(m, (0, 11.0 - k * .55 + .5, .11 - k * .03), (5.4 + k * .8, 1.2, .18), rr)
        column(m, -5.7, -1.0, 2.3, .46, rr, True); column(m, 4.4, -.2, 1.5, .46, rr, True)
        q = T3(9.2, 10.2, .5) @ Matrix.Rotation(.5, 4, 'Z') @ Matrix.Rotation(math.pi / 2, 4, 'Y')   # a drum that rolled away
        vs, fs = revolve([(.44, -.8), (.5, -.74), (.5, .74), (.44, .8)], 20, lambda k, i: 1 if k % 2 else .9); m.add(vs, fs, STONE, xf=q)
        for x0, x1, h in ((-11.2, -8.6, 13), (10.6, 8.6, 14), (-6, -5.2, 12), (6.2, 5.0, 12.5)): b = wall_at(tr, x0, h, -.1); root(m, [b, b + Vector((.2, -.5, -2.5)), Vector(((x0 + x1) / 2, b.y - .5, h * .45)), wall_at(tr, x1, 2.5, -.25), wall_at(tr, x1 + .4, .1, -1.0)], .34, .12)
        for x, y, h, r in ((-10.4, 6.0, 1.5, .8), (-10.9, 7.2, .9, .5), (10.6, 5.6, 1.3, .7), (2.0, 11.4, .8, .4)): shroom(m, (x, y, 0), h, r, "dome", 16, None, (.1, 0), (.55, .72, .28), 6, False, int(h * 9), None, 5, 1.0, .5)
        shelves(m, i, tr, rr, ((-4.4, -4.0, 2.4), (3.0, -5.0, 2.0), (9.5, -3.2, 2.2), (-10.5, -6.2, 2.0), (14.6, 5, 2.4), (-14.8, 7.5, 2.8)), (.52, .66, .26))
    if i == 1:   # a mushroom hollow: giants grown out of the corners, their roots over the rim
        for x, y, h, r, sd in ((-9.3, 9.2, 9.2, 4.0, 1), (9.4, 9.6, 7.0, 3.3, 2), (-5.4, 11.2, 5.2, 2.1, 3), (5.8, 11.4, 4.4, 1.8, 4), (-10.8, 5.4, 3.2, 1.4, 5), (10.9, 5.8, 2.6, 1.2, 6)): shroom(m, (x, y, -.1), h, r, "dome", 30, r * .19, (-.06 * x * .3, -.5), (.80, .32, .13), int(6 + r * 5), True, sd, None, 7, 1.0, .55)
        for x, y in ((-9.3, 9.2), (9.4, 9.6)):
            for k in range(7):
                a = -math.pi / 2 + (k - 3) * .52 + (.35 if x < 0 else -.35); d = Vector((math.cos(a), math.sin(a), 0)); L = rr.uniform(2.6, 4.6); b = Vector((x, y, 0)); root(m, [b + Vector((0, 0, 1.0)), b + d * .95 + Vector((0, 0, .32)), b + d * L * .6 + Vector((.3, 0, .10)), b + d * L + Vector((0, 0, -.12))], .36, .10, (.62, .45, .30))
        for k in range(9):   # roots down over the drop
            x = -11 + k * 2.7 + rr.uniform(-.7, .7); r0 = -float(soft_rim(1, x)); L = rr.uniform(3.5, 8.5); p = [Vector((x, r0 + 2.2, -.08)), Vector((x + .2, r0 + .3, .10)), Vector((x + .1, r0 - .55, -.5))]
            for z in (.35, .7, 1.0): f = front_at(tr, x + rr.uniform(-.6, .6), -L * z); p.append(f + Vector((0, -.16, 0)))
            root(m, p, .24, .05, (.50, .36, .24))
        oshelf(m, wall_at(tr, 0, 5.6, .4), 7.5, 3.4, .55, 3, (.86, .42, .16), 26, 1.0, .8); oshelf(m, wall_at(tr, 1.6, 7.6, .4), 5.2, 2.6, .45, 5, (.86, .42, .16), 22, 1.0, .8)
        for k in range(12):   # lantern drops under them
            a = rr.uniform(-1.1, 1.1); w = wall_at(tr, 0, 5.4); q = Vector((math.sin(a) * 3.0, w.y - math.cos(a) * 2.4, 5.55)); L = rr.uniform(.5, 1.6); vs, fs = tube([q, q - Vector((0, 0, L))], [.03, .02], 4); m.add(vs, fs, BARK); vs, fs = blob(1, (.15, .15, .23), 0, 1, 0); m.add([q - Vector((0, 0, L)) + p for p in vs], fs, (1, .8, .5), 1.0, 1.0)
        shelves(m, i, tr, rr, ((-6.2, -3.6, 3.2), (.6, -4.6, 2.6), (6.4, -3.4, 3.0), (11.5, -5.2, 2.2), (-11.8, -5.6, 2.4), (14.6, 4, 3.0), (-14.6, 6, 3.4), (14.2, 10.5, 2.4)), (.88, .44, .17), .85)
    if i == 2:   # a crystal grotto: the mouth of a geode you can stand in
        for x, y, n, L in ((-9.6, 8.4, 13, 4.2), (9.8, 8.8, 13, 4.6), (-5.2, 11.2, 9, 2.8), (5.4, 11.3, 9, 3.0), (-11.0, 4.4, 7, 1.7), (11.0, 5.0, 7, 1.9), (0, 12.0, 9, 2.2)): cluster(m, (x, y, -.1), (-x * .035, -.45, 1), n, L, rr)
        for k in range(26):   # a thick band of them round the mouth, big ones between small
            a = math.pi * (k + .5) / 26; x = math.cos(a) * 11.3; z = 2.6 + math.sin(a) * 10.4; p = wall_at(tr, x, z, .25)
            if p.y < 11: cluster(m, p, (-math.cos(a) * .8, -.75, -math.sin(a) * .7), 5, rr.uniform(1.3, 3.0), rr, .8, .30)
        for k in range(46):   # the lining: over the back and the roof, pointing in
            a = math.pi * rr.uniform(.04, .96); R_ = rr.uniform(.72, .98); x = math.cos(a) * 11.0 * R_; z = 3.0 + math.sin(a) * 10.0 * R_; p = wall_at(tr, x, z, .15); L = rr.uniform(.8, 2.6); d = Vector((-x * .07 + rr.uniform(-.25, .25), -1, (4 - z) * .08 + rr.uniform(-.25, .25))); spike(m, p, d, L, L * .17 + .08, k)
            if rr.random() < .5: spike(m, p + Vector((.3, .1, .2)), d + Vector((.5, 0, .3)), L * .6, L * .11 + .06, k + 90)
        for x, z, n, L in ((-7.5, -1.6, 7, 1.8), (-1.0, -2.6, 9, 2.4), (6.5, -2.0, 8, 2.0), (3.0, -5.6, 6, 1.7), (-10.8, -5.0, 6, 1.8), (13.6, 3.0, 8, 2.2), (-13.9, 5.5, 9, 2.6), (12.6, 11.0, 7, 2.0), (-11.0, 13.2, 7, 2.0)): cluster(m, front_at(tr, x, z) + Vector((0, .2, 0)), (x * .02, -1, -.35 if z < 0 else .1), n, L, rr)
        for k in range(16): x = rr.uniform(-11, 11); y = rr.uniform(9.6, 11.6); vs, fs = blob(1, (.35, .3, .22), .25, 2, k); m.add([Vector((x, y, .05)) + p * rr.uniform(.7, 1.5) for p in vs], fs, (.40, .34, .44))
    if i == 3:   # a spring's terraces: basins one under the other, the water runs over the rim
        for (x, y, r, h) in BASINS:
            n = 30; ph = x + y
            for k in range(n):
                a = TAU * k / n; rr2 = r * (1 + .05 * math.sin(a * 3 + ph)); s = rr.uniform(.5, .8); c = Vector((x + math.cos(a) * rr2, y + math.sin(a) * rr2, h - .16)); 
                if h < .3 and math.cos(a - math.atan2(-1, -.12)) > .90: continue
                vs, fs = hull([c + Vector((rr.uniform(-s, s) * .8, rr.uniform(-s, s) * .6, rr.uniform(-h - .1, .24))) for _ in range(12)], .06); m.add(vs, fs, lambda q, p: mix((.50, .55, .54), (.24, .36, .28), clamp(.45 + 1.2 * n3(p, 1.1, 3))))
        for k in range(26):   # stones along the stream
            t = k // 2 / 12; s = 1 if k % 2 else -1; q = stream(t); c = Vector((q[0] + s * rr.uniform(1.15, 1.45), q[1], .02)); z = rr.uniform(.22, .42); vs, fs = hull([c + Vector((rr.uniform(-z, z) * 1.3, rr.uniform(-z, z) * 1.3, rr.uniform(-.1, z * .32))) for _ in range(10)], .05); m.add(vs, fs, (.42, .48, .47))
        for x, y, h, r in ((-9.6, 8.6, 5.6, 2.2), (-11.0, 6.0, 3.2, 1.3), (9.8, 9.2, 6.4, 2.4), (11.0, 6.4, 3.0, 1.2), (-7.4, 11.0, 2.4, 1.0), (7.2, 11.2, 2.8, 1.1)): shroom(m, (x, y, -.1), h, r, "bell", 24, r * .16, (-.05 * x * .4, -.45), (.26, .58, .72), 5, False, int(h * 7), None, 6, 1.0, .75)
        for k in range(60):   # reeds
            s = rr.choice((-1, 1)); a = rr.random() * TAU; q = rr.random() ** .5 * 1.3; p = Vector((s * rr.uniform(4.6, 10.8), 10.4, 0)) + Vector((math.cos(a), math.sin(a) * .7, 0)) * q; h = rr.uniform(1.0, 2.6); vs, fs = tube([p, p + Vector((.05, -.05, h * .6)), p + Vector((rr.uniform(-.3, .3), -.25, h))], [.045, .035, .012], 4); m.add(vs, fs, (.28, .48, .30))
            if k % 3 == 0: vs, fs = blob(1, (.07, .07, .24), 0, 1, 0); m.add([p + Vector((.1, -.18, h * .86)) + v for v in vs], fs, (.7, .95, 1), 1.0, 1.0)
        shelves(m, i, tr, rr, ((-6.6, -3.2, 2.8), (6.4, -3.6, 2.6), (-11.2, -5.4, 2.2), (11.2, -4.6, 2.4), (14.5, 4.5, 2.8), (-14.6, 8, 3.0), (4.6, -6.4, 1.8)), (.40, .68, .78), .8)
BASINS = [(0.0, 11.2, 2.5, 1.5), (-3.2, 9.4, 1.7, .75), (2.9, 9.3, 1.5, .55)]   # also in ring_models.gd
def stream(t): return (-1.9 + 1.7 * math.sin(t * 2.6) - .1 * t, lerp(8.6, -3.4, t))
for i in range(4):
    tr = rock(i); floor_(i); m = M(); lay(m, i, tr); finish(m, "Place_%d" % i, 38, ao=.85, reach=1.8, ground=False)
export("ledges")
