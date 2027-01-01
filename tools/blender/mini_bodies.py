"""Builds the mini bosses' own bodies: models/enemies/rot_brute.glb, bramble_king.glb and bilemother.glb, and
minis.glb, what the others wear (mini_moves.gd dress: matron_crown, maw_spines, prophet_halo, moth_mantle).
Run:  blender -b -P tools/blender/mini_bodies.py -- [brute bramble bile wear]
The bodies are made like the bosses' (boss_bodies.py: 1.9 units tall round the origin, facing -Y, joint spots in
meshy_rig.gd SPECS). What is worn is in metres on the model it is worn by."""
import sys, os, math
HERE_ = os.path.dirname(os.path.abspath(__file__))
WHAT = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
sys.argv = [sys.argv[0], "--", "none"]
_src = open(os.path.join(HERE_, "boss_bodies.py"), encoding="utf-8").read().split("# ---------------- The Rot King")[0]
exec(compile(_src, "boss_bodies.py", "exec"))
BONE_L = (0.93, 0.86, 0.7); BONE_D = (0.42, 0.31, 0.24)

# ---------------- The Rot Brute: a slab of a back, no neck, one arm turned to a club of stone ----------------
def brute():
    m = B(); t = M(); rr = random.Random(11); HOT = (1.0, 0.4, 0.12)
    ball(t, (0, 0.04, -0.3), 0.27, 0, sq=(1.15, 0.9, 0.8)); ball(t, (0, -0.06, -0.08), 0.35, 0, sq=(1.1, 0.95, 0.9))
    ball(t, (0, 0.06, 0.24), 0.4, 0, sq=(1.25, 0.85, 0.8)); ball(t, (0, 0.2, 0.42), 0.33, 0, sq=(1.3, 0.85, 0.75))   # the hump
    for s in (1, -1):
        ball(t, (s * 0.2, -0.22, 0.24), 0.2, 0, sq=(1.05, 0.65, 0.8)); ball(t, (s * 0.46, 0.05, 0.36), 0.21 + (0.05 if s < 0 else 0), 0)
        rod(t, [(s * 0.2, 0.02, -0.36), (s * 0.27, -0.03, -0.62), (s * 0.29, 0.02, -0.88)], [0.2, 0.16, 0.16], 0, 0, 12)
        ball(t, (s * 0.29, -0.09, -0.88), 0.14, 0, sq=(1.05, 1.4, 0.5))
    rod(t, [(0.46, 0.04, 0.34), (0.6, 0.02, 0.1), (0.64, -0.02, -0.06), (0.67, -0.06, -0.28), (0.66, -0.08, -0.44)], [0.17, 0.14, 0.12, 0.16, 0.1], 0, 0, 12)
    ball(t, (0.66, -0.1, -0.5), 0.115, 0, sq=(0.85, 1.05, 1))
    rod(t, [(-0.46, 0.04, 0.36), (-0.62, 0.02, 0.12), (-0.68, -0.02, -0.06), (-0.72, -0.06, -0.3)], [0.22, 0.19, 0.2, 0.25], 0, 0, 14)
    ball(t, (0, -0.24, 0.5), 0.17, 0, sq=(1.05, 1, 0.95)); ball(t, (0, -0.34, 0.41), 0.12, 0, sq=(1.35, 0.85, 0.7))   # head sunk between the shoulders
    rod(t, [(-0.15, -0.35, 0.575), (0, -0.405, 0.535), (0.15, -0.35, 0.575)], [0.036, 0.05, 0.036], 0, 0, 8)
    def hide(p, n): q = (p.x, p.y, p.z * 0.6); return 0.035 * max(0.0, ridge(q, 5.5, 4)) ** 1.6 + 0.01 * n3(p, 18, 2) - 0.018
    vs, fs, ns = melt(t, 0.03, 2, hide)
    def crack(p): return clamp(1 - abs(n3((p.x, p.y, p.z * 0.7), 4.6, 6.1)) / 0.05) * (sstep(-0.35, -0.55, p.x) + 0.6 * sstep(0.1, 0.4, p.z) * sstep(0.05, 0.25, p.y))
    def skin(i, p):
        k = clamp(0.3 + 0.5 * n3((p.x, p.y, p.z * 0.6), 6, 3) + 0.6 * max(0.0, ridge((p.x, p.y, p.z * 0.6), 5.5, 4)) ** 1.6)
        c = mix((0.17, 0.085, 0.095), (0.56, 0.3, 0.27), k)
        c = mix(c, (0.72, 0.5, 0.42), 0.55 * sstep(0.02, -0.28, p.y) * sstep(-0.45, 0.1, p.z))                # pale belly and face
        c = mix(c, (0.2, 0.2, 0.22), 0.8 * sstep(-0.5, -0.62, p.x) * sstep(0.2, 0.0, p.z))                    # the stone arm
        return mix(c, HOT, clamp(crack(p)))
    m.add(vs, fs, skin, lambda i, p: clamp(crack(p)))
    bone(HEAD)
    for s in (1, -1):
        ball(m, (s * 0.075, -0.372, 0.5), 0.028, (1.0, 0.72, 0.2), 1.0, 0, 0, (1.25, 0.8, 0.7))
        rod(m, [(s * 0.1, -0.41, 0.385), (s * 0.15, -0.47, 0.43), (s * 0.145, -0.47, 0.55)], [0.036, 0.029, 0.003], lambda i, p: mix(BONE_D, BONE_L, sstep(0.38, 0.47, p.z)), 0, 8)
    rod(m, [(-0.12, -0.39, 0.4), (0, -0.438, 0.41), (0.12, -0.39, 0.4)], [0.012, 0.028, 0.012], (0.1, 0.02, 0.03), 0, 8)
    for i in range(6): x = (i - 2.5) * 0.036; rod(m, [(x, -0.445 + abs(x) * 0.4, 0.43), (x, -0.45 + abs(x) * 0.4, 0.395)], [0.015, 0.004], BONE_L, 0, 5)
    bone(CHEST)   # rock and shelves grown over his back
    for i, (x, y, z, h, r, d) in enumerate(((-0.3, 0.3, 0.55, 0.36, 0.13, (-0.5, 0.5, 1)), (0.02, 0.33, 0.6, 0.44, 0.14, (0.05, 0.55, 1)), (0.3, 0.28, 0.52, 0.32, 0.12, (0.55, 0.45, 1)), (-0.14, 0.42, 0.38, 0.3, 0.12, (-0.2, 1, 0.6)), (0.18, 0.42, 0.34, 0.27, 0.11, (0.25, 1, 0.5)), (-0.5, 0.16, 0.5, 0.3, 0.12, (-0.9, 0.2, 1)))):
        spike(m, (x, y, z), d, h, r, lambda i, p: mix((0.16, 0.13, 0.17), (0.5, 0.42, 0.42), sstep(0.05, 0.36, p.z)), lambda i, p: 0.0, 5)
        for k in range(2): spike(m, (x + 0.09 * (1 - 2 * k), y + 0.02, z - 0.06), V(d) + V((0.5 * (1 - 2 * k), 0, -0.1)), h * 0.5, r * 0.55, (0.3, 0.24, 0.27), 0.0, 5)
    for i in range(5): hang_shelf(m, (math.sin((i - 2) * 0.5) * 0.36, 0.37 * math.cos((i - 2) * 0.5), 0.16 - 0.03 * (i % 2)), -(i - 2) * 0.5, -0.5, 0.3, 0.2, 0.055, (0.62, 0.13, 0.07), 60 + i, 0.45)
    bone(FORE_R)   # the club: boulders held together by embers
    ball(m, (-0.74, -0.09, -0.5), 0.2, HOT, 0.9, 0.05, 3)
    for i in range(13):
        a = i * 2.4; z = -0.3 - 0.4 * (i / 12.0); r = 0.2 * math.sin(clamp((i + 2) / 14.0) * math.pi) + 0.04
        vs2, fs2 = chisel(random.Random(i + 5), 0.15, 0.13, 0.15, 12, 0.35, 0.02); g = 0.26 + 0.3 * rr.random()
        m.add(vs2, fs2, lambda i, p, g=g: mix((g * 0.55, g * 0.5, g * 0.58), (g * 1.25, g * 1.1, g * 1.05), clamp(0.5 + p.z * 4)), 0.0, 0, T((-0.74 + math.cos(a) * r, -0.09 + math.sin(a) * r, z)) @ RZ(a) @ RX(a * 1.3))
    for i in range(6): a = i * 1.05; spike(m, (-0.74 + math.cos(a) * 0.17, -0.09 + math.sin(a) * 0.17, -0.55), (math.cos(a), math.sin(a), -0.35), 0.22, 0.06, lambda i, p: mix(BONE_D, BONE_L, sstep(0.0, 0.18, p.z)), 0, 6)
    bone(FORE_L)
    for k in range(4): y = -0.2 + 0.065 * k; rod(m, [(0.68, y, -0.54), (0.72, y * 1.1, -0.64), (0.69, y * 1.15, -0.74)], [0.052, 0.046, 0.006], lambda i, p: mix(BONE_L, (0.3, 0.16, 0.15), sstep(-0.72, -0.6, p.z)), 0, 8)
    rod(m, [(0.6, -0.16, -0.5), (0.55, -0.24, -0.58), (0.565, -0.25, -0.68)], [0.055, 0.045, 0.005], (0.45, 0.28, 0.24), 0, 8)
    for z in (-0.16, -0.24): rod(m, [(0.655 + math.cos(TAU_ * j / 16) * 0.17, -0.045 + math.sin(TAU_ * j / 16) * 0.17, z) for j in range(17)], [0.026] * 17, IRON, 0, 6)   # a broken shackle
    for s, b in ((1, SHIN_L), (-1, SHIN_R)):
        bone(b)
        for k in range(3): rod(m, [(s * 0.29 + (k - 1) * 0.085, -0.25, -0.9), (s * 0.29 + (k - 1) * 0.1, -0.34, -0.935)], [0.045, 0.01], BONE_L, 0, 6)
    bone(-1); done(m, "rot_brute")

# ---------------- The Bramble King: a man-shape wound out of briars, a green heart, a crown of thorns ----------------
def bramble():
    m = B(); rr = random.Random(5); G = (0.45, 1.0, 0.3)
    bark = lambda i, p: mix((0.075, 0.06, 0.035), (0.34, 0.25, 0.13), clamp(0.45 + 0.9 * n3((p.x * 2, p.y * 2, p.z), 6, 2)))
    thorn = lambda p, d, h, r: spike(m, p, d, h, r, lambda i, q: mix((0.13, 0.12, 0.05), (0.92, 0.80, 0.52), sstep(0.35, 0.95, q.z / h)), 0.0, 5)
    def wind(b, pts, rad, n, turns, thick, every=3, big=0.1):
        """n briars wound round a limb"""
        bone(b); P = [V(p) for p in pts]; K = 22
        for s in range(n):
            line = []; outw = []
            for j in range(K + 1):
                x = j / K * (len(P) - 1); i = min(int(x), len(P) - 2); f = x - i; c = P[i].lerp(P[i + 1], f); r = lerp(rad[i], rad[i + 1], f)
                d = (P[i + 1] - P[i]).normalized(); u = d.orthogonal().normalized(); a = TAU_ * (s / n + turns * j / K) + 0.3 * math.sin(j * 0.7 + s)
                o = Quaternion(d, a) @ u; line.append(c + o * r); outw.append(o)
            rod(m, line, [thick * (0.75 + 0.4 * math.sin(j * 0.9 + s * 2) ** 2) for j in range(K + 1)], bark, 0.0, 7)
            for j in range(2 + s % 2, K, every): thorn(line[j] + outw[j] * thick * 0.6, outw[j] + V((0, 0, 0.35)), big * rr.uniform(0.7, 1.25), thick * 0.55)
    core = lambda b, pts, r: (bone(b), rod(m, pts, r, lambda i, p: mix((0.05, 0.07, 0.03), (0.13, 0.17, 0.07), clamp(0.5 + n3(p, 9))), 0.0, 10))
    core(-1, [(0, 0, -0.32), (0, -0.02, -0.12), (0, 0.0, 0.12), (0, 0.02, 0.34), (0, 0.0, 0.5)], [0.12, 0.1, 0.17, 0.2, 0.07])
    wind(-1, [(0, 0, -0.36), (0, -0.02, -0.14), (0, 0, 0.12), (0, 0.02, 0.32), (0, 0, 0.48)], [0.15, 0.115, 0.2, 0.24, 0.07], 9, 0.7, 0.042, 4, 0.09)
    bone(CHEST); ball(m, (0, -0.21, 0.2), 0.125, lambda i, p: mix(G, (0.95, 1.0, 0.6), sstep(0.03, 0.09, -p.y)), 1.0, 0.08, 2)   # the heart
    for s in (1, -1):
        bone(CHEST)   # (the second side stuck to the first arm)
        for k in range(4): z = 0.33 - 0.09 * k; rod(m, [(s * 0.23, -0.05, z + 0.03), (s * 0.17, -0.21, z), (s * 0.045, -0.275, z - 0.05)], [0.034, 0.03, 0.004], bark, 0, 7)   # ribs of briar round it
        up, lo, th, sh = (ARM_L, FORE_L, THIGH_L, SHIN_L) if s > 0 else (ARM_R, FORE_R, THIGH_R, SHIN_R)
        core(-1, [(s * 0.24, 0.02, 0.36), (s * 0.42, 0.02, 0.06), (s * 0.5, -0.06, -0.32)], [0.07, 0.05, 0.05])
        wind(-1, [(s * 0.2, 0.02, 0.39), (s * 0.33, 0.02, 0.22), (s * 0.42, 0.02, 0.05), (s * 0.47, -0.03, -0.14), (s * 0.5, -0.06, -0.34)], [0.1, 0.085, 0.06, 0.085, 0.05], 4, 1.3, 0.036, 4, 0.12)
        core(-1, [(s * 0.1, 0, -0.32), (s * 0.17, -0.03, -0.62), (s * 0.2, 0.0, -0.9)], [0.08, 0.055, 0.05])
        wind(-1, [(s * 0.09, 0, -0.3), (s * 0.15, -0.02, -0.5), (s * 0.18, -0.03, -0.64), (s * 0.2, 0.0, -0.9)], [0.1, 0.09, 0.06, 0.07], 5, 1.0, 0.036, 6, 0.08)
        bone(sh)
        for k in range(5): a = -math.pi / 2 + (k - 2) * 0.75; rod(m, [(s * 0.2, 0, -0.87), (s * 0.2 + math.cos(a) * 0.14, math.sin(a) * 0.14, -0.895), (s * 0.2 + math.cos(a) * 0.27, math.sin(a) * 0.27, -0.94)], [0.05, 0.036, 0.004], bark, 0, 6)
        bone(lo)      # hands: five long thorns
        for k in range(5): y = -0.14 + 0.045 * k; rod(m, [(s * 0.5, y * 0.6 - 0.03, -0.33), (s * (0.54 + 0.01 * k), y - 0.05, -0.47), (s * 0.52, y * 1.3 - 0.08, -0.62 - 0.03 * (k % 2))], [0.034, 0.029, 0.002], lambda i, p: mix((0.88, 0.8, 0.48), (0.22, 0.2, 0.09), sstep(-0.62, -0.42, p.z)), 0, 6)
        bone(up)      # shoulders: a fan of thorns as long as an arm
        for k in range(5): a = -0.9 + 0.45 * k; rod(m, [(s * 0.26, 0.05 * k - 0.08, 0.38), (s * 0.42, 0.1 * k - 0.18, 0.54), (s * (0.5 + 0.03 * k), 0.17 * k - 0.3, 0.8 - 0.05 * abs(k - 2))], [0.05, 0.04, 0.003], lambda i, p: mix((0.17, 0.19, 0.07), (0.8, 0.75, 0.4), sstep(0.5, 0.82, p.z)), 0, 7)
    # a cloak of dead leaves and briar down his back
    bone(CHEST)
    for row in range(5):
        for k in range(7):
            a = (k - 3) * 0.3; w = 0.2 + 0.05 * row; z = 0.42 - 0.17 * row; p = V((math.sin(a) * w * 1.15, 0.12 + math.cos(a) * w * 0.75, z)); l = 0.27 + 0.05 * rr.random()
            out = [(0, 0.03), (0.07, -0.06), (0.085, -l * 0.5), (0.03, -l * 0.85), (0, -l), (-0.05, -l * 0.8), (-0.08, -l * 0.45), (-0.065, -0.05)]
            c0 = rr.choice(((0.10, 0.24, 0.07), (0.17, 0.30, 0.08), (0.40, 0.13, 0.06))); slab(m, out, 0.014, lambda i, q, c0=c0: mix(mix(c0, (0.05, 0.08, 0.03), 0.4), c0, clamp(-q.z * 3)), 0.0, T(p) @ RZ(-a) @ RX(0.32 + 0.05 * rr.random()))
    # the head: a mask of bark, eyes of green fire
    bone(HEAD); t = M(); ball(t, (0, -0.05, 0.6), 0.135, 0, sq=(0.95, 1.05, 1.2)); rod(t, [(0, -0.12, 0.55), (0, -0.16, 0.43)], [0.085, 0.03], 0, 0, 9)
    for s in (1, -1): rod(t, [(s * 0.02, -0.185, 0.635), (s * 0.13, -0.13, 0.7)], [0.034, 0.03], 0, 0, 7); rod(t, [(s * 0.1, -0.13, 0.57), (s * 0.03, -0.17, 0.5)], [0.03, 0.03], 0, 0, 7)
    vs, fs, ns = melt(t, 0.015, 2, lambda p, n: 0.012 * max(0, ridge((p.x * 1.6, p.y, p.z * 0.4), 11, 1)) - 0.004)
    m.add(vs, fs, lambda i, p: mix((0.18, 0.14, 0.08), (0.66, 0.55, 0.32), clamp(0.35 + 0.5 * ns[i].z + 0.8 * n3((p.x * 2, p.y, p.z * 0.5), 9, 1) + 0.25 * (p.y < -0.12))), 0.0)
    for s in (1, -1):
        ball(m, (s * 0.056, -0.176, 0.607), 0.027, (0.75, 1.0, 0.35), 1.0, 0, 0, (1.35, 0.7, 0.65))
        rod(m, [(s * 0.075, -0.18, 0.62), (s * 0.12, -0.17, 0.66), (s * 0.14, -0.14, 0.73)], [0.016, 0.01, 0.001], G, 1.0, 5)
    for k in range(5): x = (k - 2) * 0.028; rod(m, [(x, -0.17, 0.485), (x * 1.1, -0.185, 0.44)], [0.011, 0.002], BONE_L, 0, 5)
    for i in range(11):   # the crown: a wreath, and long thorns that lean out and curl in
        a = TAU_ * i / 11; tall = (0.36, 0.2, 0.27)[i % 3]; q = lambda r, z: (math.cos(a) * r, -0.04 + math.sin(a) * r, z)
        rod(m, [q(0.115, 0.68), q(0.2, 0.68 + tall * 0.5), q(0.2 - 0.02 * (i % 2), 0.7 + tall)], [0.035, 0.026, 0.002], lambda i, p: mix((0.2, 0.2, 0.07), (0.95, 0.85, 0.45), sstep(0.7, 0.98, p.z)), 0.0, 6)
        if i % 3 == 0: ball(m, q(0.165, 0.71), 0.034, G, 0.95, 0.05, i)
    for s in range(3): rod(m, [(math.cos(TAU_ * j / 24) * (0.15 + 0.015 * math.sin(j * 1.5 + s * 2)), -0.04 + math.sin(TAU_ * j / 24) * (0.15 + 0.015 * math.sin(j * 1.5 + s * 2)), 0.69 + 0.022 * math.cos(j * 1.5 + s * 2)) for j in range(25)], [0.02] * 25, bark, 0, 5)
    bone(-1); done(m, "bramble_king")

# ---------------- The Bilemother: a belly with a mouth on top, full to bursting ----------------
def bile():
    m = B(); rr = random.Random(8); Y = (0.95, 0.9, 0.12); t = M()
    ball(t, (0, -0.06, -0.18), 0.52, 0, 0, 0.04, 1, (1.12, 1.05, 0.92)); ball(t, (0, 0.06, 0.24), 0.36, 0, sq=(1.15, 0.95, 0.8))
    ball(t, (0, -0.06, 0.52), 0.25, 0, sq=(1.3, 1.05, 0.75)); ball(t, (0, -0.2, 0.43), 0.2, 0, sq=(1.5, 0.9, 0.55))   # a head like a toad's
    for s in (1, -1):
        ball(t, (s * 0.17, -0.12, 0.68), 0.09, 0)
        rod(t, [(s * 0.32, 0.02, 0.28), (s * 0.55, -0.02, 0.12), (s * 0.66, -0.1, -0.08), (s * 0.68, -0.22, -0.24)], [0.15, 0.12, 0.1, 0.11], 0, 0, 12)
        rod(t, [(s * 0.3, 0.05, -0.5), (s * 0.38, 0.0, -0.7), (s * 0.4, 0.0, -0.88)], [0.22, 0.17, 0.15], 0, 0, 12); ball(t, (s * 0.4, -0.12, -0.89), 0.14, 0, sq=(1.2, 1.4, 0.45))
    vs, fs, ns = melt(t, 0.032, 2, lambda p, n: 0.02 * max(0, n3(p, 9, 3)) + 0.008 * n3(p, 22, 1))
    def lit(p): return sstep(0.5, 0.2, math.hypot(p.x, p.z + 0.2)) * sstep(-0.2, -0.45, p.y)
    vein = lambda p: clamp(1 - abs(n3(p, 4.2, 5.5)) / 0.06)
    def skin(i, p):
        c = mix((0.2, 0.23, 0.07), (0.55, 0.55, 0.2), clamp(0.4 + 0.8 * n3(p, 5, 2) + 0.3 * ns[i].z))
        c = mix(c, (0.36, 0.17, 0.25), 0.7 * sstep(0.1, 0.45, n3(p, 3, 9) + 0.25 * (p.y > 0.1)))      # bruises
        return mix(c, mix(Y, (0.4, 0.42, 0.04), 0.85 * vein(p)), lit(p))
    m.add(vs, fs, skin, lambda i, p: 0.75 * lit(p) * (1 - 0.8 * vein(p)))
    bone(HEAD)
    rod(m, [(-0.27, -0.29, 0.47), (-0.14, -0.385, 0.425), (0, -0.405, 0.415), (0.14, -0.385, 0.425), (0.27, -0.29, 0.47)], [0.012, 0.036, 0.046, 0.036, 0.012], lambda i, p: mix(Y, (0.25, 0.05, 0.05), 0.35), 0.75, 8)
    for i in range(11): x = (i - 5) * 0.045; y = -0.425 + abs(x) ** 1.6 * 0.75; rod(m, [(x, y, 0.47 + x * x * 0.5), (x, y - 0.012, 0.40 + x * x * 0.6)], [0.018, 0.003], BONE_L, 0, 5)
    for k, x in enumerate((-0.15, 0.04, 0.19)): rod(m, [(x, -0.42, 0.41), (x, -0.445, 0.33), (x, -0.44, 0.24 - 0.05 * k)], [0.018, 0.014, 0.022], Y, 0.85, 6)   # it runs down her chin
    for s in (1, -1):
        ball(m, (s * 0.18, -0.17, 0.7), 0.07, (1.0, 0.85, 0.25), 0.75, 0, 0); ball(m, (s * 0.187, -0.232, 0.703), 0.03, (0.04, 0.03, 0.02), 0, 0, 0, (0.5, 0.6, 1.4))
    bone(CHEST)   # sacs on her back, ready to throw, with skin grown round their feet
    for i, (x, y, z, r) in enumerate(((0.0, 0.36, 0.42, 0.2), (0.26, 0.3, 0.34, 0.15), (-0.27, 0.3, 0.32, 0.17), (0.14, 0.46, 0.14, 0.17), (-0.16, 0.47, 0.12, 0.14), (0.42, 0.16, 0.36, 0.11), (-0.43, 0.14, 0.38, 0.12), (0.02, 0.24, 0.62, 0.12))):
        n = V((x, y, z * 0.6)).normalized(); ball(m, (x, y, z), r, lambda i, p, r=r: mix((0.4, 0.4, 0.05), mix(Y, (1, 1, 0.55), sstep(0.3, 1, p.z / r)), sstep(-0.5, 0.5, p.dot(n) / r)), lambda i, p, r=r: 0.8 * sstep(-0.3, 0.6, p.dot(n) / r), 0.06, i, (1, 1, 1.1))
        for k in range(6): a = k * TAU_ / 6; u = n.orthogonal().normalized(); o = Quaternion(n, a) @ u; rod(m, [V((x, y, z)) + o * r * 0.95 - n * r * 0.55, V((x, y, z)) + o * r * 1.02, V((x, y, z)) + o * r * 0.62 + n * r * 0.72], [0.034, 0.02, 0.003], (0.33, 0.22, 0.14), 0, 5)
    for i in range(9): a = rr.uniform(-2.6, -0.5); z = rr.uniform(-0.5, 0.1); ball(m, (math.cos(a) * 0.55 * math.cos(z), -0.06 + math.sin(a) * 0.52 * math.cos(z + 0.2), -0.18 + z * 0.8), 0.045, Y, 0.7, 0, i)
    for s, b in ((1, FORE_L), (-1, FORE_R)):
        bone(b)
        for k in range(4): x = s * 0.68 + (k - 1.5) * 0.06; rod(m, [(x, -0.27, -0.27), (x + (k - 1.5) * 0.02, -0.36, -0.36), (x + (k - 1.5) * 0.02, -0.37, -0.46)], [0.046, 0.036, 0.005], lambda i, p: mix(BONE_L, (0.4, 0.38, 0.14), sstep(-0.44, -0.34, p.z)), 0, 7)
    for s, b in ((1, SHIN_L), (-1, SHIN_R)):
        bone(b)
        for k in range(3): rod(m, [(s * 0.4 + (k - 1) * 0.1, -0.28, -0.9), (s * 0.4 + (k - 1) * 0.12, -0.38, -0.935)], [0.045, 0.01], BONE_L, 0, 6)
    bone(-1); done(m, "bilemother")

# ---------------- Worn by the others ----------------
def wear():
    """each round its own middle, about as wide as 1 = hit_r of its wearer (mini_moves.gd puts them on)"""
    # the Spore Matron: a crown of caps with a veil of gills, a broad one in the middle
    m = M()
    for i in range(9):
        a = TAU_ * i / 9; h = (0.42, 0.26, 0.34)[i % 3]; cap(m, (math.cos(a) * 0.34, math.sin(a) * 0.34, -0.04), (math.cos(a) * 0.55, math.sin(a) * 0.55, 1), h, 0.15 + 0.03 * (i % 2), ((0.75, 0.2, 0.42), (0.55, 0.75, 0.15))[i % 2], "dome", i, 6, 0.7, 14, 0.1)
    cap(m, (0, 0.02, 0.0), (0, 0.12, 1), 0.62, 0.42, (0.62, 0.8, 0.12), "dome", 20, 14, 0.75, 26, 0.2)
    for i in range(18): a = TAU_ * i / 18; rod(m, [(math.cos(a) * 0.4, math.sin(a) * 0.4, 0.06), (math.cos(a) * 0.43, math.sin(a) * 0.43, -0.06), (math.cos(a) * 0.4, math.sin(a) * 0.4, -0.16 - 0.05 * (i % 3))], [0.026, 0.022, 0.006], (0.85, 0.95, 0.4), 0.5, 5)
    finish(m, "matron_crown", 55, 0.8, 0.3, ground=False)
    # the Deep Maw: plates like a trilobite's along its back, hot at the seams, hooks at the sides
    m = M()
    for i in range(7):
        y = -0.95 + 0.33 * i; k = math.sin((i + 1.4) / 8.4 * math.pi); w = 0.62 * k
        def plate(u, v, y=y, w=w, k=k): a = (u - 0.5) * 2.5; return (math.sin(a) * w * 1.1, y + 0.4 * v - 0.12 * math.cos(a), math.cos(a) * w * 0.75 - 0.35 * 0.62 + 0.09 * v)
        sheet(m, plate, 14, 4, lambda i, p: mix((0.2, 0.12, 0.09), (0.62, 0.42, 0.24), clamp(0.4 + n3(p, 7) + p.z)), 0.0)
        rod(m, [plate(u / 14, 1.0) for u in range(15)], [0.03] * 15, (1.0, 0.5, 0.12), 0.8, 6)
        for x, h in ((0, 0.62), (0.3, 0.42), (-0.3, 0.42)): rod(m, [(x * k, y + 0.12, w * 0.7 - 0.24 - abs(x) * 0.15), (x * 1.4 * k, y + 0.26, w * 0.7 - 0.2 + h * 0.5 * k), (x * 1.6 * k, y + 0.55, w * 0.7 - 0.2 + h * k)], [0.085 * k + 0.02, 0.055, 0.004], lambda i, p: mix(BONE_D, BONE_L, sstep(0.1, 0.65, p.z)), 0, 7)
        for s in (1, -1): rod(m, [(s * w, y + 0.1, -0.05), (s * (w + 0.22), y + 0.16, 0.0), (s * (w + 0.36), y + 0.02, -0.16)], [0.06, 0.045, 0.004], BONE_L, 0, 6)
    finish(m, "maw_spines", 55, 0.8, 0.3, ground=False)
    # the Pale Prophet: a broken halo of bone behind the head, runes of light set in it, spokes like a sun
    m = M(); n = 40
    for part, (a0, a1) in enumerate(((-0.35, 1.25), (1.5, 2.55), (2.75, 3.5))):
        pts = [(math.cos(lerp(a0, a1, j / 14)) * 0.8, 0.02 * math.sin(j), math.sin(lerp(a0, a1, j / 14)) * 0.8) for j in range(15)]; rod(m, pts, [0.03 + 0.045 * math.sin(math.pi * j / 14) ** 0.5 for j in range(15)], lambda i, p: mix(BONE_D, BONE_L, clamp(0.6 + n3(p, 8))), 0, 8)
    for i in range(9):
        a = -0.3 + 3.75 * i / 8; l = (0.55, 0.3, 0.4)[i % 3]; d = V((math.cos(a), 0, math.sin(a)))
        rod(m, [d * 0.78, d * (0.8 + l * 0.6) + V((0, 0.05, 0)), d * (0.8 + l)], [0.05, 0.036, 0.003], lambda i, p: mix(BONE_D, BONE_L, 0.8), 0, 6)
        ball(m, d * 0.8 + V((0, -0.06, 0)), 0.055, (0.72, 0.4, 1.0), 1.0, 0, i, (1, 0.6, 1.5))
        if i % 2: rod(m, [d * 0.55, d * 0.72], [0.004, 0.03], (0.8, 0.55, 1.0), 1.0, 5)
    finish(m, "prophet_halo", 55, 0.8, 0.0, ground=False)
    # the Dusk Moth: a ruff of fur, feathered feelers and eye-spots of light
    m = M(); rr = random.Random(3)
    for ringi in range(3):
        for i in range(16): a = TAU_ * i / 16 + 0.2 * ringi; r = 0.34 - 0.03 * ringi; d = V((math.cos(a), 0.7 + 0.3 * ringi, math.sin(a))).normalized(); p = V((math.cos(a) * r, -0.12 + 0.13 * ringi, math.sin(a) * r)); l = 0.3 * rr.uniform(0.8, 1.2); rod(m, [p, p + d * l * 0.5, p + d * l + V((0, 0.05, 0))], [0.06, 0.05, 0.004], lambda i, q, p=p, l=l: mix((0.16, 0.2, 0.42), (0.75, 0.88, 1.0), sstep(0.1, 1.0, (q - p).length / l)), 0.08, 5)
    for s in (1, -1):
        L = [V((s * 0.1, -0.35, 0.18)), V((s * 0.26, -0.58, 0.46)), V((s * 0.5, -0.68, 0.62)), V((s * 0.74, -0.6, 0.6))]; rod(m, L, [0.03, 0.024, 0.018, 0.006], (0.6, 0.75, 1.0), 0.3, 6)
        for j in range(11):
            x = j / 10 * 2.99; i = int(x); q = L[i].lerp(L[i + 1], x - i); h = 0.17 * math.sin(math.pi * (j + 1) / 12)
            for w in (1, -1): rod(m, [q, q + V((s * 0.05, 0.06 * w, h * 0.5 * w + 0.02)), q + V((s * 0.1, 0.09 * w, h * w))], [0.013, 0.01, 0.002], (0.7, 0.88, 1.0), 0.65, 4)
        ball(m, (s * 0.17, 0.35, 0.26), 0.075, (0.5, 0.85, 1.0), 1.0, 0, 1); rod(m, [(s * 0.17 + math.cos(TAU_ * j / 14) * 0.12, 0.35 + math.sin(TAU_ * j / 14) * 0.12, 0.25) for j in range(15)], [0.018] * 15, (0.2, 0.3, 0.7), 0.2, 5)
    finish(m, "moth_mantle", 55, 0.8, 0.0, ground=False)
    export("minis")

for o in list(bpy.data.objects): bpy.data.objects.remove(o)
for n, f in (("brute", brute), ("bramble", bramble), ("bile", bile), ("wear", wear)):
    if n in WHAT or not WHAT:
        OBJS.clear(); f()
        for o in list(bpy.data.objects): bpy.data.objects.remove(o)
