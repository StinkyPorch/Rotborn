# The recipes of skin_paint.py: what each enemy's skin is made of. Space is in metres, y up, z the way it looks.
def lum(c): return c @ np.array([.3, .55, .15])
def sat(c): hi = c.max(1); return (hi - c.min(1)) / np.maximum(hi, .004)
def drift(c, p, amt=.10, seed=40, size=3.0):   # no big patch of one single colour: warmer here, cooler there
    a = fbm(p * size, 2, seed) - .5; b = fbm(p * size * 1.7, 2, seed + 7) - .5
    return np.clip(c * np.stack([1 + 2.4 * amt * a, 1 + 1.6 * amt * b, 1 - 2.4 * amt * a], 1) * (1 + 1.5 * amt * (a + b))[:, None], 0, 1)
def ramp(k, *cols):   # k 0..1 over the colours given (hex)
    k = np.clip(k, 0, 1) * (len(cols) - 1); i = np.minimum(k.astype(int), len(cols) - 2); f = (k - i)[:, None]; c = np.array([hexc(x) for x in cols]); return c[i] * (1 - f) + c[i + 1] * f
def flow(p, back=(0, -.25, -1.0), legs=.55, tail=None):   # the way a beast's hair lies: back along the body, down the legs
    k = ss(legs + .08, legs - .10, p[:, 1])[:, None]; a = np.array(back) * (1 - k) + np.array([0, -1.0, -.12]) * k; return a

def hound():
    def fn(s):
        p = s.p; l = lum(s.old); hair = flow(p); flesh = ss(.72, .88, sat(s.raw)) * (s.raw[:, 0] > s.raw[:, 1] * 2.5); eye = (s.raw[:, 0] > .5) & (s.raw[:, 2] < .1); moss = ss(1.05, 1.25, s.old[:, 1] / np.maximum(s.old[:, 0], .003))
        h1 = strokes(p, hair, 74, 7, 1); h2 = strokes(p, hair, 42, 5, 2); on = 1 - .8 * np.abs(np.sum(s.n * hair, 1)) / np.linalg.norm(hair, axis=1); h1 = .5 + (h1 - .5) * on; h2 = .5 + (h2 - .5) * on; k = np.sqrt(np.clip((l - .018) / .30, 0, 1))
        c = ramp(k * .96 + .18 * (h2 - .5) + .34 * (h1 - .5) + .08 * s.worn, "140c0e", "371a16", "692f22", "985a40", "c8a684")
        c = calm(drift(c, p, .09), .88); c = mix(c, c * np.array([.55, .95, .5]), moss * .6)
        m = ramp(.55 * strokes(p, np.array([0, 1.0, .25]), 60, 7, 5) + .45 * fbm(p * 22, 2, 6), "1c0608", "3c0c0c", "641a14")   # raw meat, torn at the rim
        c = mix(c, m, flesh); c = mix(c, ramp(.5 + .5 * h1, "1a1210", "4a3830"), ss(.075, .035, p[:, 1]) * .9); c = mix(c, hexc("ff9a2a"), eye * 1.0)
        s.height = lambda q: (.0022 * strokes(q, hair, 74, 7, 1) + .0032 * strokes(q, hair, 42, 5, 2)) * (1 - flesh) + .006 * flesh * fbm(q * 30, 2, 6)
        return c
    body("monsters/RotHound.glb", "RotHound", SC["hound"], fn, smooth=0, keep=.8)

def toad():
    def fn(s):
        p = s.p; r = s.raw; l = lum(s.old); violet = ss(.9, 1.3, r[:, 2] / np.maximum(r[:, 1], .003)); orange = ss(2.0, 3.2, r[:, 0] / np.maximum(r[:, 1], .003)) * (r[:, 2] < .03) * ss(.10, .2, r[:, 0])
        tan = ss(.17, .26, r[:, 2] / np.maximum(r[:, 1], .003)) * ss(.10, .2, r[:, 0]) * (1 - violet); d, d2, who = cells(p * 15, 3); wart = ss(.42, .12, d) * (who > .45); dd, _, w2 = cells(p * 38, 8); bead = ss(.5, .1, dd)
        bands = ss(.045, .14, l); blot = ss(.45, .62, fbm(p * 4.2, 3, 12))
        k = .10 + .30 * bands + .20 * (1 - blot) + .22 * (fbm(p * 11, 3, 2) - .5) + .10 * bead + .14 * s.worn
        c = ramp(k, "10190c", "243614", "435a22", "6d7f35", "9aa35c"); c = mix(c, ramp(.3 + .7 * ss(.45, .1, d), "3a3014", "6e5826", "94763c"), wart * .6); c = drift(c, p, .10)
        bel = ramp(.50 + .30 * (fbm(p * 16, 3, 4) - .5) + .30 * (bead - .4) + .25 * (ss(.1, .5, l) - .5), "5a4a26", "9a8448", "cdb87a", "e2d3a0"); c = mix(c, bel, tan)
        c = mix(c, ramp(fbm(p * 20, 2, 5), "3a1450", "8a3ab0"), violet * .9); c = mix(c, ramp(ss(.05, .9, r[:, 0]), "5a2206", "c4560e", "ff9a24"), orange)
        skin = (1 - orange)
        s.height = lambda q: (lambda a, b, e: skin * (.008 * ss(.42, .08, a[0]) * (a[2] > .45) * (1 - tan) + .0014 * ss(.5, .1, b[0]) + .003 * e))(cells(q * 15, 3), cells(q * 38, 8), fbm(q * 26, 2, 2))
        return c
    body("monsters/RotToad.glb", "RotToad", SC["toad"], fn, smooth=0, keep=.7)

def miner():
    def fn(s):
        # his colours are those he had (enemy_skins.gd MINER_LOOK): grey-green skin, rust shirt, plum trousers, boots a darker plum
        p = s.p; r = s.raw; strip = s.v > .938; l = lum(s.old); x = np.abs(p[:, 0]); y = p[:, 1]; U = 1.0
        # which part is what: the same blend of his bones as meshy_rig.gd makes (0 trousers, .5 shirt, 1 bare skin)
        o = SC["miner"]; q = (p + np.array([0, s.lo, 0])) / o; B = dict(pel=(0, -.22, 0), che=(0, .2, 0), nec=(0, .6, 0), top=(0, .95, 0), sho=(.29, .36, -.03), elb=(.45, .08, .02), tip=(.53, -.22, .05), hip=(.12, -.25, 0), kne=(.23, -.58, -.04), ank=(.27, -.95, 0)); D = []; Z = []
        for a, b, rad, z, side in (("pel", "che", .22, 0, 0), ("che", "nec", .22, .5, 0), ("nec", "top", .12, 1, 0), ("sho", "elb", .07, .8, 1), ("elb", "tip", .07, 1, 1), ("sho", "elb", .07, .8, -1), ("elb", "tip", .07, 1, -1), ("hip", "kne", .09, 0, 1), ("kne", "ank", .09, 0, 1), ("hip", "kne", .09, 0, -1), ("kne", "ank", .09, 0, -1)):
            f = np.array([side or 1, 1, 1]); A = np.array(B[a]) * f; d = np.array(B[b]) * f - A; t = np.clip((q - A) @ d / (d @ d), 0, 1); e = np.linalg.norm(q - A - t[:, None] * d, axis=1) / rad
            if side: e = np.where(q[:, 0] * side < -.02, 99, e)
            if a in ("hip", "kne"): e = np.where(q[:, 1] > -.21, 99, e)
            D.append(1 / np.maximum(e, .05) ** 4); Z.append(z)
        D = np.stack(D, 1); D = np.where(D >= np.sort(D, 1)[:, -3][:, None], D, 0); zone = D @ np.array(Z) / D.sum(1) + .05 * (fbm(p * 22, 2, 3) - .5)
        skin = ss(.60, .68, zone); shirt = ss(.22, .27, zone) * (1 - skin); boot = ss(-.70, -.73, q[:, 1] + .03 * (fbm(p * 12, 2, 6) - .5)) * (1 - skin) * (1 - shirt)
        l = .5 * l + .5 * lum(s.raw)
        k = np.sqrt(np.clip((l - .012) / .36, 0, 1)) * .72 + .12
        sk = ramp(k + .24 * (fbm(p * 13, 3, 1) - .5) + .12 * (fbm(p * 50, 2, 2) - .5) + .14 * s.worn - .15 * s.fold, "222e2a", "4a5a48", "7d8a66", "a8b088")
        down = np.array([0, 1.0, .1]); ac = np.array([1.0, 0, .15]); th = .5 * strokes(p, down, 130, 16, 11) + .5 * strokes(p, ac, 130, 16, 12)
        sh = ramp(k + .10 + .30 * (fbm(p * 7, 3, 5) - .5) + .26 * (th - .5) + .20 * s.worn - .25 * s.fold, "2e1214", "5e261c", "8e4630", "b0714e")
        tr = ramp(k + .28 * (fbm(p * 6, 3, 7) - .5) + .24 * (th - .5) + .20 * s.worn - .25 * s.fold, "18111e", "332438", "523a54", "765c72")
        d, d2, _ = cells(p * 55, 21); lea = ramp(k + .30 * (fbm(p * 9, 3, 8) - .5) + .16 * ss(.05, .3, d2 - d) - .08 + .42 * s.worn, "170f18", "30202c", "4c3644", "745a62")
        c = mix(mix(tr, lea, boot), sh, shirt); c = mix(c, sk, skin); mud = ss(.35, .05, y / o + .25 * (fbm(p * 8, 2, 30) - .5)); c = mix(c, hexc("2a2018"), mud * .35)
        c = drift(c, p, .07); lamp = ss(.35, .6, r[:, 1]) * ss(.6, .75, sat(r)); c = mix(c, r, lamp); c[strip] = r[strip]
        s.ao = np.where(strip, 1, s.ao); cl = (1 - skin) * (1 - boot); ok = ~strip
        s.height = lambda q: ok * (cl * .0035 * (strokes(q, down, 130, 16, 11) + strokes(q, ac, 130, 16, 12)) + cl * .012 * fbm(q * 9, 2, 5) + skin * (.005 * fbm(q * 24, 3, 1)) + boot * .004 * ss(.05, .3, (lambda a: a[1] - a[0])(cells(q * 55, 21))))
        return c
    return   # (2027-01-01: he is sculpted now, miner_body.py)  body("meshy/fungal_miner_v2.glb", "fungal_miner", SC["miner"], fn, soft=.045, keep=.12, smooth=5)

def calm(c, much=.72, v=1.0): l = lum(c)[:, None]; return np.clip((l + (c - l) * much) * v, 0, 1)   # the game's own picture is rich already

def grub():
    def fn(s):
        p = s.p; r = s.raw; l = lum(r); pale = ss(.10, .30, l); red = ss(3.0, 5.0, r[:, 0] / np.maximum(r[:, 1], .003)); d, d2, _ = cells(p * 30, 4); pore = ss(.42, .1, d); ring = strokes(p, np.array([1.0, .1, 0]), 48, 6, 3)
        c = ramp(.12 + .70 * np.sqrt(np.clip(l / .42, 0, 1)) + .18 * (fbm(p * 9, 3, 2) - .5) + .16 * (ring - .5) - .10 * pore + .10 * s.worn, "2c0f1c", "6a2c3a", "a8605a", "d09a80", "ecd0ac")
        c = mix(c, c * np.array([1.0, .62, .62]), red * .7); c = drift(c, p, .09); moss = ss(1.0, 1.3, r[:, 1] / np.maximum(r[:, 0], .003)) * (l < .15); c = mix(c, hexc("4a4a22"), moss * .6)
        s.height = lambda q: .0035 * strokes(q, np.array([1.0, .1, 0]), 48, 6, 3) - .0025 * ss(.42, .1, cells(q * 30, 4)[0]) + .005 * fbm(q * 14, 2, 2)
        return c
    body("monsters/RotGrub.glb", "RotGrub", 1.0, fn, smooth=0, keep=.9)

def puffball():
    def fn(s):
        p = s.p; r = s.raw; q0 = p - np.array([0, .62, 0]); eye = (p[:, 2] > .40) & (np.linalg.norm(p[:, :2] - np.array([0, .60]), axis=1) < .33) & ((ss(.5, .7, sat(r)) + ss(.30, .42, lum(r)) > .5) | (np.linalg.norm(p[:, :2] - np.array([0, .60]), axis=1) < .15))
        horn = ss(.70, .76, np.linalg.norm(q0, axis=1)) * (r[:, 1] > r[:, 2] * 1.08) * (p[:, 1] > .5); out = q0 / np.maximum(np.linalg.norm(q0, axis=1, keepdims=True), 1e-5); up = np.linalg.norm(q0, axis=1)
        c = calm(r, .78, .92); d, d2, _ = cells(p * 26, 4); net = ss(.0, .16, d2 - d)
        skin = c * (.72 + .30 * net + .42 * (fbm(p * 8, 3, 2) - .5) + .30 * (fbm(p * 42, 2, 6) - .5))[:, None]; rings = .5 + .5 * np.sin(up * 150 + 5 * fbm(p * 10, 2, 7)); fib = strokes(p, np.array([0, 1.0, 0]), 90, 8, 8)
        h = mix(calm(r, .8), ramp(ss(.66, 1.2, up), "4a3c26", "a0885a", "cdb98a", "8a5a3e", "4c2420"), .55) * (.62 + .30 * fib + .22 * rings + .25 * s.worn)[:, None]
        c = mix(mix(skin, h, horn), calm(r, .9), eye); c = drift(c, p, .08); e = eye.astype(float)
        s.height = lambda q: (1 - horn) * (1 - e) * (lambda a: .0045 * ss(0, .16, a[1] - a[0]) + .006 * fbm(q * 20, 2, 6))(cells(q * 26, 4)) + horn * (.0016 * np.sin(np.linalg.norm(q - np.array([0, .62, 0]), axis=1) * 150 + 5 * fbm(q * 10, 2, 7)) + .003 * strokes(q, np.array([0, 1.0, 0]), 90, 8, 8))
        return c
    body("monsters/RotPuffball.glb", "RotPuffball", 1.0, fn, smooth=0, keep=.9)

def shaman():
    def fn(s):
        p = s.p; r = s.raw; l = lum(r); wood = ss(.95, 1.15, r[:, 0] / np.maximum(r[:, 1], .003)); light = ss(1.15, 1.5, r[:, 2] / np.maximum(r[:, 0], .003) * .7) * ss(.2, .4, r[:, 1]); dn = np.array([0, -1.0, .05])
        d, d2, who = cells(p * np.array([17, 11, 17]), 4); tuft = ss(.75, .15, d); hang = strokes(p, dn, 62, 7, 2); k = .10 + .95 * np.sqrt(np.clip(l / .22, 0, 1)) * .6
        c = ramp(k + .24 * (tuft - .5) + .34 * (hang - .5) + .22 * (fbm(p * 4, 3, 9) - .5) + .14 * s.worn + .08 * (who - .5), "10150c", "26331a", "465629", "707c40", "a3a564")
        b = ramp(.35 + .6 * (strokes(p, dn, 50, 4, 5) - .5) + .3 * s.worn + .2 * ss(.02, .1, l), "150e0b", "3a281c", "6a4c34", "94765a"); c = mix(c, b, wood); c = mix(c, ramp(hang, "30402a", "7fae86"), light * .8); c = drift(c, p, .12)
        s.height = lambda q: (lambda a: (1 - wood) * .010 * ss(.75, .15, a[0]))(cells(q * np.array([17, 11, 17]), 4)) + .005 * strokes(q, dn, 62, 7, 2)
        return c
    body("monsters/RotShaman.glb", "RotShaman", 1.0, fn, smooth=0, keep=.7)

def moth():
    def fn(s):
        p = s.p; r = s.raw; l = lum(r); violet = ss(.9, 1.2, r[:, 2] / np.maximum(r[:, 1], .003)); lie = np.array([0, -.25, -1.0]); h1 = strokes(p, lie, 120, 14, 1); h2 = strokes(p, lie, 55, 8, 2)
        k = np.sqrt(np.clip(l / .55, 0, 1)); c = ramp(k * .92 + .34 * (h1 - .5) + .20 * (h2 - .5) + .1 * s.worn, "1e1214", "54382a", "947050", "c8a878", "efdfbc")
        v = ramp(.30 + .5 * (h1 - .5) + .5 * (h2 - .5) + .3 * k, "1c0f22", "3f2448", "6c4474"); c = drift(mix(c, v, violet), p, .10)
        s.height = lambda q: .0022 * strokes(q, lie, 120, 14, 1) + .0034 * strokes(q, lie, 55, 8, 2)
        return c
    body("monsters/RotMoth.glb", "RotMoth", 1.0, fn, smooth=0, keep=.8)

def fungus():   # the one sheet all small growths use (caps in the top row, strips of stems, leaves and bark below)
    j, d = split(old("monsters/RotGrub.glb")); i = next(i for i, im in enumerate(j["images"]) if im["name"] == "fungus_color"); a = lin(read_pic(view(j, d, i))); H, W = a.shape[:2]
    Y, X = np.mgrid[0:H, 0:W]; q = np.stack([X.ravel() / 24.0, Y.ravel() / 24.0, np.zeros(H * W)], 1); c = a.reshape(-1, 3); top = Y.ravel() < H // 2
    cx = (X.ravel() % 256 - 128) / 128.0; cy = (Y.ravel() - 128) / 128.0; R = np.hypot(cx, cy); base = calm(c, .62, .80); hue = base.copy()
    spot = ss(.30, .45, c.min(1)) * (R < .88); line = ss(.84, .90, R) * ss(1.02, .95, R) * top     # the drawn ring round every cap: a dark worn rim instead
    k = 1 + .55 * (fbm(q, 3, 2) - .5) + .30 * (fbm(q * 4, 2, 3) - .5); k = k * np.where(top, 1.08 - .42 * ss(.35, 1.0, R), 1.0)
    b = base * k[:, None]; cap = np.array([np.median(base[top & (np.arange(H * W) % W // 256 == n) & (R < .8) & (spot < .1)], 0) for n in range(W // 256)])[np.arange(H * W) % W // 256]
    b = mix(b, cap * .42, line * .9); wart = ramp(.55 + .6 * (fbm(q * 3, 2, 5) - .5), "8a7a5c", "cfc2a0", "e8dfc4"); b = mix(b, wart * (1 - .25 * ss(.4, 1, R))[:, None], spot * top)
    u = (X.ravel() % 64 - 32) / 32.0; strip = ~top; rib = 1 + .30 * ss(.16, .04, np.abs(u)) - .35 * ss(.55, 1.0, np.abs(u)); fib = .78 + .44 * noise(np.stack([X.ravel() / 3.2, Y.ravel() / 40.0, q[:, 2]], 1), 4)   # leaves with a rib, stems and bark with a grain
    b = np.where(strip[:, None], b * (rib * fib)[:, None], b); pic = srgb(b.reshape(H, W, 3)); data = jpg(pic, 90)
    for name in ("RotGrub", "RotHound", "RotMoth", "RotPuffball", "RotShaman", "RotToad"):
        f = os.path.join(MODELS, "monsters", name + ".glb"); J, D = split(open(f, "rb").read()); n = next(i for i, im in enumerate(J["images"]) if im["name"] == "fungus_color"); open(f, "wb").write(swap(J, D, {n: data})); open(f[:-4] + "_fungus_color.jpg", "wb").write(data)
    print("SKIN fungus", a.shape, len(data))

SC = {"hound": .44, "toad": .55, "miner": 1.85 / 1.9}
SKINS = {"hound": hound, "toad": toad, "miner": miner, "grub": grub, "puffball": puffball, "shaman": shaman, "moth": moth, "fungus": fungus}
