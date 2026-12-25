"""Builds models/caverns/extra.glb: newer versions of a few kit pieces (2026-12-24). cavern_kit.gd loads it last, so
what has the same name here replaces the older one.   blender -b -P tools/blender/cavern_extra.py -- extra"""
import os, sys
_kit = os.path.join(os.path.dirname(os.path.abspath(__file__)), "cavern_kit.py")
if "--" not in sys.argv: sys.argv += ["--", "extra"]
exec(compile(open(_kit, encoding="utf-8").read(), _kit, "exec"))
BONE = (0.86, 0.81, 0.68); PIT = (0.05, 0.035, 0.03)

def skull():   # rests on its teeth, looking to -y; same size and place as the old one
    m = M()
    def head(i, p): return mix(mix(BONE, (0.55, 0.46, 0.33), sstep(0.10, 0.02, p.z)), (0.40, 0.44, 0.22), 0.55 * sstep(0.26, 0.31, p.z + 0.02 * n3(p, 14, 2)))
    vs, fs = blob(3, (0.125, 0.150, 0.118), 0.03, 5, 1); out = []
    for p in vs:
        q = p + Vector((0, 0.035, 0.185))
        if q.y < -0.02: q.x *= 1 - 0.55 * sstep(-0.02, -0.14, q.y) * sstep(0.20, 0.10, q.z)      # narrows to the cheeks
        for sx in (-1, 1):   # sockets
            d = (Vector((q.x, q.y, q.z)) - Vector((sx * 0.050, -0.115, 0.172))); k = max(0.0, 1 - (d.x / 0.042) ** 2 - (d.z / 0.038) ** 2)
            if q.y < -0.03: q.y += 0.055 * k ** 0.6
        out.append(q)
    m.add(out, fs, head)
    for sx in (-1, 1):
        vs, fs = blob(2, (0.036, 0.012, 0.032), 0, 1, 0); m.add([p + Vector((sx * 0.048, -0.082, 0.170)) for p in vs], fs, PIT)
        vs, fs = tube([(sx * 0.020, -0.100, 0.205), (sx * 0.050, -0.099, 0.214), (sx * 0.084, -0.074, 0.200)], [0.008, 0.014, 0.008], 7); m.add(vs, fs, BONE)   # brow
        vs, fs = tube([(sx * 0.050, -0.098, 0.124), (sx * 0.078, -0.070, 0.126), (sx * 0.092, -0.01, 0.140)], [0.018, 0.017, 0.008], 7); m.add(vs, fs, BONE)       # cheek
    vs, fs = hull([(x * w, y, z) for x in (-1, 1) for w, y, z in ((0.052, -0.128, 0.068), (0.060, -0.120, 0.128), (0.056, -0.02, 0.070), (0.062, -0.03, 0.140), (0.022, -0.136, 0.140))], 0.012); m.add(vs, fs, mix(BONE, (0.6, 0.5, 0.36), 0.2))
    vs, fs = hull([(-0.018, -0.140, 0.112), (0.018, -0.140, 0.112), (0, -0.142, 0.150), (0, -0.120, 0.13)], 0.003); m.add(vs, fs, PIT)
    for k in range(7):
        x = (k - 3) * 0.0155; y = -0.134 + 1.6 * x * x
        if k == 5: continue   # one is missing
        vs, fs = hull([(x + a * 0.0068, y + b * 0.006, z) for a in (-1, 1) for b in (-1, 1) for z in (0.036, 0.074)], 0.002); m.add(vs, fs, (0.93, 0.88, 0.74))
    vs, fs = hull([(x * w, y, z) for x in (-1, 1) for w, y, z in ((0.042, -0.128, 0.0), (0.048, -0.128, 0.036), (0.062, 0.0, 0.004), (0.070, 0.0, 0.075))], 0.010); m.add(vs, fs, mix(BONE, (0.5, 0.42, 0.3), 0.35))
    finish(m, "Skull", 55, reach=0.1)

def coral():   # forked fingers, 1 tall, rounded tips that glow
    for v in range(3):
        rr = random.Random(70 + v * 9); m = M()
        def arm(p, d, L, r, dep):
            q = [Vector(p)]; dd = Vector(d).normalized(); n = 4
            for i in range(n): dd = (dd + Vector((rr.uniform(-0.16, 0.16), rr.uniform(-0.16, 0.16), 0.14))).normalized(); q.append(q[-1] + dd * L / n)
            tip = r * (0.72 if dep else 0.85); q.append(q[-1] + dd * tip * 0.7)
            vs, fs = tube(q, [r * 1.15 if dep == 2 else r, r * 0.88, r * 0.8, r * 0.76, tip, tip * 0.45], 6, lambda k, i: 1 + 0.07 * (k % 2)); m.add(vs, fs, lambda i, p: mix((0.42, 0.32, 0.30), (1.0, 0.93, 0.86), sstep(0.05, 0.9, p.z)), lambda i, p: sstep(0.45, 1.0, p.z), 1.0)
            if dep:
                a0 = rr.random() * TAU
                for s in range(3 if dep == 2 else 2): a = a0 + s * TAU / (3 if dep == 2 else 2) + rr.uniform(-0.4, 0.4); arm(q[2 + s % 2], dd * 0.7 + Vector((math.cos(a), math.sin(a), 0.1)) * 0.75, L * rr.uniform(0.5, 0.68), r * 0.62, dep - 1)
        arm((0, 0, -0.03), (0, 0, 1), 0.62, 0.085, 2); finish(m, "Coral_" + "abc"[v], 70, ao=0.5, fit=((0.5, 0.5, 1.0), 0.0))
skull(); coral()
export("extra")
