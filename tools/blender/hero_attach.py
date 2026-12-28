"""What is sewn onto swinging cloth (hems, stars, clasps) has to swing exactly like the cloth under it, or the cloth
comes through it in dark patches (2026-12-27). Finds those pieces in models/heroes/forged/<hero>.glb and gives every
spot of them the swing and the bones of the cloth right under it. Changes only those numbers, in place.
Run after hero_<name>.py:  blender -b -P tools/blender/hero_attach.py -- <hero|all> [dry]"""
import bpy, sys, os, json, struct
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
HERE = os.path.dirname(os.path.abspath(__file__)); DIR = os.path.join(HERE, "..", "..", "models", "heroes", "forged")
ARGS = sys.argv[sys.argv.index("--") + 1:]
ALL = ["delver", "huntress", "sellsword", "witch", "bulwark", "emily", "reaper"]
NEAR = 0.016    # sewn on: most of it this close (m) to the cloth

def run(hero, dry):
    f = os.path.join(DIR, hero + ".glb"); d = bytearray(open(f, "rb").read()); n = struct.unpack("<I", d[12:16])[0]; j = json.loads(d[20:20 + n]); base = 20 + n + 8
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}[a["componentType"]]; c = {"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}[a["type"]]
        assert "byteStride" not in v
        return np.frombuffer(d, t, a["count"] * c, base + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
    p = j["meshes"][0]["primitives"][0]; A = p["attributes"]
    P, U, W, J, I = acc(A["POSITION"]), acc(A["TEXCOORD_1"]), acc(A["WEIGHTS_0"]), acc(A["JOINTS_0"]), acc(p["indices"]).reshape(-1, 3)
    k = U[:, 0].copy()
    # the pieces: spots at the same place are one
    _, weld = np.unique(np.round(P / 2e-5).astype(np.int64), axis=0, return_inverse=True); weld = weld.ravel(); up = np.arange(weld.max() + 1)
    def top(x):
        while up[x] != x: up[x] = up[up[x]]; x = up[x]
        return x
    for t in weld[I]:
        a = top(t[0])
        for x in t[1:]: up[top(x)] = a
    comp = np.array([top(x) for x in range(len(up))])[weld]; ids, size = np.unique(comp, return_counts=True)
    tri = comp[I[:, 0]]
    cloths = [c for c in ids if (k[comp == c] > 0.004).mean() > 0.2 and (comp == c).sum() > 150]
    out = []; todo = 0
    trees = {c: (BVHTree.FromPolygons([tuple(x) for x in P.tolist()], I[tri == c].tolist()), I[tri == c]) for c in cloths}
    ext = {c: np.ptp(P[comp == c], axis=0).max() for c in ids}
    for c in ids:
        vs = np.nonzero(comp == c)[0]; best = None
        for q in cloths:
            if q == c or ext[q] < ext[c] * 0.9 or len(vs) > 0.8 * (comp == q).sum(): continue
            hit = [trees[q][0].find_nearest(Vector(P[v].tolist()), 0.08) for v in vs]; near = np.array([h[3] if h[0] is not None else 9.0 for h in hit]); share = (near < NEAR).mean()
            if share > 0.7 and (best is None or near.mean() < best[1]): best = (q, near.mean(), hit, share)
        if best is None: continue
        nk = k[vs].copy(); nw = W[vs].copy(); nj = J[vs].copy(); T = trees[best[0]][1]
        for i, (v, h) in enumerate(zip(vs, best[2])):
            if h[0] is None: continue
            a, b, e = [P[x] for x in T[h[2]]]; m = np.stack([a, b, e], 1).astype(float); bc = np.linalg.lstsq(np.vstack([m, [1, 1, 1]]), np.append(np.array(h[0]), 1.0), rcond=None)[0]; bc = np.clip(bc, 0, 1); bc /= bc.sum()
            nk[i] = (k[T[h[2]]] * bc).sum(); w = {}
            for x, s in zip(T[h[2]], bc):
                for q, y in zip(J[x], W[x]): w[int(q)] = w.get(int(q), 0) + float(y) * s
            w = sorted(w.items(), key=lambda o: -o[1])[:4]; w += [(0, 0.0)] * (4 - len(w)); tot = sum(y for _, y in w); nj[i] = [q for q, _ in w]; full = 1.0 if W.dtype.kind == "f" else np.iinfo(W.dtype).max; nw[i] = [y / tot * full for _, y in w]
        # (worn on the body and only touching the cloth: its bones are not the cloth's at all, leave it)
        off = np.abs(nk - k[vs]).max(); mid = P[vs].mean(0); out.append((round(float(off), 3), len(vs), [round(float(x), 2) for x in mid], round(float(ext[c]), 2), round(float(best[3]), 2)))
        if off < 0.0015: continue
        todo += len(vs)
        if not dry: U[vs, 0] = nk; W[vs] = nw; J[vs] = nj
    print("ATTACH", hero, "pieces", len(ids), "cloths", [(int((comp == c).sum()), round(float(ext[c]), 2)) for c in cloths], "sewn on", len(out), "spots changed", todo)
    for o in sorted(out, reverse=True)[:14]: print("   ", o)
    if not dry: open(f, "wb").write(d)

for h in (ALL if ARGS[0] == "all" else ARGS[0].split(",")): run(h, "dry" in ARGS)
