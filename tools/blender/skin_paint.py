# Paints the skins of the common enemies afresh (2027-01-01). Close up they were a flat or smeary fill, as if done in
# a paint program. Every spot of a texture is looked up on the body, and what lies there is painted in space, so it has
# no seams: the old colours smoothed out, then fur, skin, bark, cloth, chitin; creases deeper and cooler, edges worn.
# Only the pictures inside the .glb change (colour and normals): mesh, bones, clips and UVs stay as they are.
#   blender -b -P skin_paint.py [-- hound toad miner grub puffball shaman moth fungus]   (the recipes: skin_looks.py)
# Always starts from the pictures of commit BEFORE, so it can be run again and again.
import bpy, io, json, math, os, struct, subprocess, sys
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__)); MODELS = os.path.join(HERE, "../../models/")
BEFORE = "9bb47c9"
SIZE = 1024
TMP = bpy.app.tempdir

# ---------------- the file ----------------
def old(path): return subprocess.run(["git", "-C", HERE, "show", BEFORE + ":models/" + path], capture_output=True, check=True).stdout
def split(b):
    n = struct.unpack("<I", b[12:16])[0]; return json.loads(b[20:20 + n]), bytearray(b[28 + n:])
def acc(j, d, i):
    a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]
    k = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}[a["type"]]; t = {5126: "f4", 5123: "u2", 5121: "u1", 5125: "u4"}[a["componentType"]]
    o = v.get("byteOffset", 0) + a.get("byteOffset", 0); st = v.get("byteStride", 0); w = k * np.dtype(t).itemsize
    if st and st != w: r = np.stack([np.frombuffer(d, t, k, o + st * q) for q in range(a["count"])])
    else: r = np.frombuffer(d, t, a["count"] * k, o).reshape(-1, k)
    r = r.astype("f8")
    if a.get("normalized"): r = r / {"u1": 255.0, "u2": 65535.0}[t]
    return r
def view(j, d, im): v = j["bufferViews"][j["images"][im]["bufferView"]]; o = v.get("byteOffset", 0); return bytes(d[o:o + v["byteLength"]])
def swap(j, d, pics):   # image number -> new file: the whole buffer is put together again
    vs = {j["images"][i]["bufferView"]: p for i, p in pics.items()}; out = bytearray()
    for k, v in enumerate(j["bufferViews"]):
        o = v.get("byteOffset", 0); b = vs.get(k, bytes(d[o:o + v["byteLength"]]))
        while len(out) % 4: out.append(0)
        v["byteOffset"] = len(out); v["byteLength"] = len(b); out += b
    while len(out) % 4: out.append(0)
    j["buffers"][0]["byteLength"] = len(out); js = json.dumps(j, separators=(",", ":")).encode(); js += b" " * (-len(js) % 4)
    return struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(out)) + struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(out), 0x004E4942) + bytes(out)
def read_pic(b):   # -> rows from the top, 0..1 as stored
    f = os.path.join(TMP, "in.jpg"); open(f, "wb").write(b); im = bpy.data.images.load(f, check_existing=False); im.colorspace_settings.name = "Non-Color"
    w, h = im.size; a = np.empty(w * h * 4, "f4"); im.pixels.foreach_get(a); bpy.data.images.remove(im); return a.reshape(h, w, 4)[::-1, :, :3].astype("f8")
def jpg(a, q=90):
    h, w = a.shape[:2]; im = bpy.data.images.new("o", w, h); im.colorspace_settings.name = "Non-Color"
    p = np.ones((h, w, 4), "f4"); p[:, :, :3] = np.clip(a[::-1], 0, 1); im.pixels.foreach_set(p.ravel()); f = os.path.join(TMP, "out.jpg")
    im.file_format = "JPEG"; im.filepath_raw = f; im.save(quality=q); bpy.data.images.remove(im); return open(f, "rb").read()
def lin(c): c = np.clip(c, 0, 1); return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= .0031308, c * 12.92, 1.055 * c ** (1 / 2.4) - .055)
def hexc(s): return lin(np.array([int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)]))

# ---------------- patterns in space ----------------
def _h(i, seed):
    x = (i[:, 0].astype("i8") * 374761393 + i[:, 1].astype("i8") * 668265263 + i[:, 2].astype("i8") * 2147483647 + seed * 974711) & 0xFFFFFFFF
    x = ((x ^ (x >> 13)) * 1274126177) & 0xFFFFFFFF; return ((x ^ (x >> 16)) & 0xFFFF) / 65535.0
def noise(p, seed=0):   # 0..1
    i = np.floor(p).astype("i8"); f = p - i; f = f * f * (3 - 2 * f); r = 0
    for c in range(8):
        o = np.array([c & 1, c >> 1 & 1, c >> 2 & 1]); w = np.prod(np.where(o, f, 1 - f), axis=1); r = r + w * _h(i + o, seed)
    return r
def fbm(p, n=3, seed=0):
    r = 0; a = .5; t = 0
    for k in range(n): r = r + a * noise(p * 2 ** k + k * 7.3, seed + k); t += a; a *= .5
    return r / t
def cells(p, seed=0):   # distance to the nearest dot, the next one, and the nearest one's number 0..1
    i = np.floor(p).astype("i8"); d1 = np.full(len(p), 9.0); d2 = d1.copy(); who = np.zeros(len(p))
    for x in range(-1, 2):
        for y in range(-1, 2):
            for z in range(-1, 2):
                c = i + np.array([x, y, z]); q = c + .15 + .7 * np.stack([_h(c, seed), _h(c, seed + 1), _h(c, seed + 2)], 1); d = np.linalg.norm(p - q, axis=1)
                n = d < d1; d2 = np.where(n, d1, np.minimum(d2, d)); who = np.where(n, _h(c, seed + 3), who); d1 = np.where(n, d, d1)
    return d1, d2, who
def ss(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def mix(a, b, k): k = np.asarray(k); k = k[:, None] if np.ndim(k) == 1 and (np.ndim(a) == 2 or np.ndim(b) == 2 or np.shape(a) == (3,)) else k; return a * (1 - k) + b * k
def strokes(p, along, fine, long, seed=0):   # hairs, fibres, threads: fine across, long the way they run
    a = along / np.maximum(np.linalg.norm(along, axis=-1, keepdims=True), 1e-6); a = np.broadcast_to(a, p.shape)
    t = np.sum(p * a, axis=1); q = (p - a * t[:, None]) * fine + a * (t * long)[:, None]
    return .6 * noise(q + 3 * (noise(p * long * 2, seed + 9) - .5)[:, None], seed) + .4 * noise(q * 2.1, seed + 5)

# ---------------- one skin ----------------
class Spot: pass    # what a recipe gets: p (metres, feet at 0), n, old (linear colour there, smoothed), raw, ao (0 deep .. 1 open), worn (0..1 edges)
def body(path, mat, scale, fn, soft=.02, keep=1.0, quality=90, relief=1.0, smooth=3, shade=True):
    """fn(spot) -> linear colour; spot.height(fn) is called for the relief, in metres"""
    out = os.path.join(MODELS, path); j, d = split(old(path)); J, D = split(open(out, "rb").read())
    mi = next(i for i, m in enumerate(j["materials"]) if m["name"] == mat); m = j["materials"][mi]
    tx = lambda t: j["textures"][t["index"]]["source"]
    ic, inn = tx(m["pbrMetallicRoughness"]["baseColorTexture"]), tx(m["normalTexture"])
    allv, allf, g = [], [], []
    base = 0
    for me in j["meshes"]:
        for q in me["primitives"]:
            a = q["attributes"]; P = acc(j, d, a["POSITION"]) * scale; F = acc(j, d, q["indices"]).astype(int).reshape(-1, 3)
            allv.append(P); allf.append(F + base); base += len(P)
            if q.get("material") == mi: g.append((P, acc(j, d, a["NORMAL"]), acc(j, d, a["TEXCOORD_0"]), acc(j, d, a["COLOR_0"])[:, :3] if "COLOR_0" in a else np.ones((len(P), 3)), F))
    lo = np.vstack(allv).min(0)[1]; tree = BVHTree.FromPolygons([Vector(v) for v in np.vstack(allv)], [tuple(f) for f in np.vstack(allf)])
    P = np.vstack([x[0] for x in g]); N = np.vstack([x[1] for x in g]); UV = np.vstack([x[2] for x in g]) % 1.00001; VC = np.vstack([x[3] for x in g])
    F = []; b = 0
    for x in g: F.append(x[4] + b); b += len(x[0])
    F = np.vstack(F); N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-6)
    # corners that lie together are one: how deep each lies, and how sharp the edge is there
    _, rep = np.unique(np.round(P, 4), axis=0, return_inverse=True); rep = rep.ravel(); n = rep.max() + 1
    first = np.zeros(n, int); first[rep] = np.arange(len(P)); Pu = P[first]; Nu = np.zeros((n, 3)); np.add.at(Nu, rep, N); Nu /= np.maximum(np.linalg.norm(Nu, axis=1, keepdims=True), 1e-6)
    rng = np.random.default_rng(3); dirs = rng.normal(size=(40, 3)); dirs /= np.linalg.norm(dirs, axis=1, keepdims=True); ao = np.zeros(n)
    for i in range(n):
        o = Vector(Pu[i] + Nu[i] * .006); k = t = 0
        for q in dirs:
            c = float(q @ Nu[i])
            if c < 0: q = -q; c = -c
            r = tree.ray_cast(o, Vector(q), .45); t += c
            if r[0] is None: k += c
            else: k += c * min(1, r[3] / .45) ** 1.5
        ao[i] = k / t
    E = np.vstack([rep[F][:, [0, 1]], rep[F][:, [1, 2]], rep[F][:, [2, 0]]]); E = np.vstack([E, E[:, ::-1]]); E = E[E[:, 0] != E[:, 1]]; cnt = np.maximum(np.bincount(E[:, 0], minlength=n), 1)
    def even(x, k):
        for _ in range(k): x = .5 * x + .5 * np.bincount(E[:, 0], x[E[:, 1]], n) / cnt
        return x
    e = Pu[E[:, 1]] - Pu[E[:, 0]]; le = np.maximum(np.linalg.norm(e, axis=1), 1e-5); cu = np.bincount(E[:, 0], -np.sum(e * Nu[E[:, 0]], 1) / le, n) / cnt
    ao = even(ao, 2); cu = even(cu, 1)
    # where each spot of the picture lies
    S = SIZE; pm = np.zeros((S, S, 3)); nm = np.zeros((S, S, 3)); tm = np.zeros((S, S, 3)); bm = np.zeros((S, S, 3)); am = np.zeros((S, S)); cm = np.zeros((S, S)); vm = np.ones((S, S, 3)); hit = np.zeros((S, S), bool)
    for f in F:
        uv = UV[f] * S - .5; l = np.floor(uv.min(0) - .6).astype(int); h = np.ceil(uv.max(0) + .6).astype(int)
        if (h - l).max() > S * .8: continue
        l = np.clip(l, 0, S - 1); h = np.clip(h, 0, S - 1); X, Y = np.meshgrid(np.arange(l[0], h[0] + 1), np.arange(l[1], h[1] + 1))
        a, b_, c = uv; den = (b_[1] - c[1]) * (a[0] - c[0]) + (c[0] - b_[0]) * (a[1] - c[1])
        if abs(den) < 1e-9: continue
        w0 = ((b_[1] - c[1]) * (X - c[0]) + (c[0] - b_[0]) * (Y - c[1])) / den; w1 = ((c[1] - a[1]) * (X - c[0]) + (a[0] - c[0]) * (Y - c[1])) / den; w2 = 1 - w0 - w1
        tol = .7 / max(math.sqrt(abs(den)), .7); inside = np.minimum(np.minimum(w0, w1), w2); on = (inside > -1e-4) | ((inside > -tol) & ~hit[Y, X])
        if not on.any(): continue
        x, y = X[on], Y[on]; w = np.clip(np.stack([w0[on], w1[on], w2[on]], 1), 0, 1); w /= w.sum(1, keepdims=True)
        pm[y, x] = w @ P[f]; nm[y, x] = w @ N[f]; am[y, x] = w @ ao[rep[f]]; cm[y, x] = w @ cu[rep[f]]; vm[y, x] = w @ VC[f]; hit[y, x] = True
        du = uv[1:] - uv[0]; dp = P[f][1:] - P[f][0]; T = (dp[0] * du[1, 1] - dp[1] * du[0, 1]) / den; B = -(dp[1] * du[0, 0] - dp[0] * du[1, 0]) / den   # (B: up in the picture)
        tm[y, x] = T * np.sign(1); bm[y, x] = B
    s = Spot(); s.lo = lo; s.p = pm[hit] - np.array([0, lo, 0]); s.n = nm[hit]; s.n /= np.maximum(np.linalg.norm(s.n, axis=1, keepdims=True), 1e-6); s.ao = am[hit]; s.worn = ss(.06, .30, cm[hit]); s.fold = ss(.03, .25, -cm[hit])
    s.ao = np.clip((s.ao - .25) / .7, 0, 1); ys, xs = np.nonzero(hit); s.v = ys / S; s.u = xs / S
    Tn = lambda t: t / np.maximum(np.linalg.norm(t, axis=1, keepdims=True), 1e-9)
    tt = tm[hit]; tt = Tn(tt - s.n * np.sum(tt * s.n, 1, keepdims=True)); bb = bm[hit]; bb = Tn(bb - s.n * np.sum(bb * s.n, 1, keepdims=True))
    c0 = lin(read_pic(view(j, d, ic)))
    if c0.shape[0] != S: k = c0.shape[0] // S; c0 = c0[::k, ::k] if k > 1 else np.repeat(np.repeat(c0, S // c0.shape[0], 0), S // c0.shape[1], 1)
    s.raw = (c0 * vm)[hit]; s.vc = vm[hit]; s.old = s.raw
    for k in range(smooth):   # the old colours, evened out over the body (not over the picture: its pieces are tiny)
        cell = soft * (1 + .37 * k); i = np.floor((s.p + k * .0131) / cell + (s.n * .6)).astype("i8"); key = (i[:, 0] * 73856093) ^ (i[:, 1] * 19349663) ^ (i[:, 2] * 83492791)
        _, inv = np.unique(key, return_inverse=True); ct = np.bincount(inv); s.old = np.stack([np.bincount(inv, s.old[:, q])[inv] / ct[inv] for q in range(3)], 1)
    col = fn(s); h0 = s.height(s.p); eps = .0025
    gx = (s.height(s.p + tt * eps) - h0) / eps * relief; gy = (s.height(s.p + bb * eps) - h0) / eps * relief
    nn = read_pic(view(j, d, inn)); nn = nn[hit] * 2 - 1 if nn.shape[0] == S else nn[(ys * nn.shape[0] // S), (xs * nn.shape[1] // S)] * 2 - 1
    x = nn[:, 0] * keep - np.clip(gx, -1.4, 1.4); y = nn[:, 1] * keep - np.clip(gy, -1.4, 1.4); z = np.ones(len(x)) * np.maximum(nn[:, 2], .3); l = np.sqrt(x * x + y * y + z * z); nn = np.stack([x / l, y / l, z / l], 1)
    if shade: col = mix(col * np.array([.30, .36, .44]), col, ss(0, .85, s.ao))
    A = np.zeros((S, S, 3)); A[hit] = srgb(col / np.maximum(s.vc, .05)); B = np.full((S, S, 3), .5); B[:, :, 2] = 1; B[hit] = nn * .5 + .5
    fill(A, hit); fill(B, hit)
    pics = {ic: jpg(A, quality), inn: jpg(B, quality)}
    # (the new file may have other meshes by now: only the pictures with these names are swapped)
    nm_ = {im["name"]: i for i, im in enumerate(J["images"])}; pics = {nm_[j["images"][i]["name"]]: b for i, b in pics.items()}
    open(out, "wb").write(swap(J, D, pics))
    for i, b in pics.items():   # (Godot keeps them next to the model as well)
        f = out[:-4] + "_" + J["images"][i]["name"] + ".jpg"
        if os.path.exists(f): open(f, "wb").write(b)
    if os.environ.get("LOOK"): open(os.path.join(os.environ["LOOK"], mat + "_c.jpg"), "wb").write(list(pics.values())[0]); open(os.path.join(os.environ["LOOK"], mat + "_n.jpg"), "wb").write(list(pics.values())[1])
    print("SKIN", path, mat, "box", s.p.min(0).round(2), s.p.max(0).round(2), "texels", len(s.p), [len(b) for b in pics.values()], flush=True)
def fill(a, hit):   # the colour runs on past the pieces' edges, or far off their seams show dark
    have = hit.copy(); mean = a[hit].mean(0)
    for _ in range(12):
        t = np.zeros_like(a); c = np.zeros(have.shape)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            r = np.roll(have, (dy, dx), (0, 1)); t += np.roll(a, (dy, dx), (0, 1)) * r[:, :, None]; c += r
        new = ~have & (c > 0); a[new] = t[new] / c[new][:, None]; have |= new
    a[~have] = mean

def spots(path, glow=False):   # writes into the corners where each of them lay at rest: UV, UV2 (glow: UV.x holds that already, so UV.y and UV2)
    f = os.path.join(MODELS, path); j, d = split(open(f, "rb").read()); d += b"\0" * (-len(d) % 4)
    def put(a):
        o = len(d); d.extend(a.astype("<f4").tobytes()); j["bufferViews"].append({"buffer": 0, "byteOffset": o, "byteLength": a.size * 4, "target": 34962}); j["accessors"].append({"bufferView": len(j["bufferViews"]) - 1, "componentType": 5126, "count": len(a), "type": "VEC2"}); return len(j["accessors"]) - 1
    for m in j["meshes"]:
        for p in m["primitives"]:
            a = p["attributes"]; P = acc(j, d, a["POSITION"])
            if glow: u = acc(j, d, a["TEXCOORD_0"]); one, two = np.stack([u[:, 0], P[:, 0]], 1), P[:, 1:] - [10, 0]   # (below zero, or outlines take it for cloth that swings: hero_sway.gdshaderinc)
            else: one, two = P[:, :2], np.stack([P[:, 2] - 10, P[:, 2] * 0], 1)
            a["TEXCOORD_0"] = put(one); a["TEXCOORD_1"] = put(two)
    open(f, "wb").write(swap(j, d, {})); print("SPOTS", path)
def minis():
    for n in ("brute", "matron", "maw", "prophet", "bile"): spots("enemies/mini_%s.glb" % n)
    spots("enemies/pack_leader.glb", True); spots("enemies/minis.glb", True)

exec(open(os.path.join(HERE, "skin_looks.py")).read())
args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SKINS["matron"] = lambda: spots("enemies/mini_matron.glb")
SKINS["minis"] = minis   # (once after mini_bosses.py, mini_bodies.py or pack_leader.py made them anew)
for k in args or SKINS: SKINS[k]()
