"""Skirts and robes go with the thighs under them (2027-01-01): at the hips the cloth hung from the pelvis while the
trousers under it already went with the leg, so at every step a black thigh came through in front. Gives every spot of
swinging cloth there at least the share of the thigh that the trousers right under it have. Reaper also: her top ribs
ran out along the sleeves (the ray that laid them hit the arm): back round the chest. The trousers keep inside the
cloth at the hips, and the gills under the witch's cap, which faced up into it, face down (you looked through them).
Changes only those numbers in models/heroes/forged/<hero>.glb, in place. Run it once on a fresh file.
Run after hero_<name>.py and hero_attach.py, with Blender's own python:  python hero_hips.py reaper,witch,emily"""
import json, os, struct, sys
import numpy as np
DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "heroes", "forged")
def step(a, b, x): x = np.clip((x - a) / (b - a), 0, 1); return x * x * (3 - 2 * x)

def run(hero):
    f = os.path.join(DIR, hero + ".glb"); d = bytearray(open(f, "rb").read()); n = struct.unpack("<I", d[12:16])[0]; j = json.loads(d[20:20 + n]); base = 28 + n
    def acc(i):
        a = j["accessors"][i]; v = j["bufferViews"][a["bufferView"]]; t = {5126: "<f4", 5123: "<u2", 5121: "u1", 5125: "<u4"}[a["componentType"]]; c = {"VEC2": 2, "VEC3": 3, "VEC4": 4, "SCALAR": 1}[a["type"]]
        return np.frombuffer(d, t, a["count"] * c, base + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, c)
    p = j["meshes"][0]["primitives"][0]; A = p["attributes"]
    P, NO, U, W, J, I = acc(A["POSITION"]), acc(A["NORMAL"]), acc(A["TEXCOORD_1"]), acc(A["WEIGHTS_0"]), acc(A["JOINTS_0"]), acc(p["indices"]).reshape(-1, 3)
    names = [j["nodes"][i]["name"] for i in j["skins"][0]["joints"]]; B = {b: i for i, b in enumerate(names)}
    _, weld = np.unique(np.round(P / 2e-5).astype(np.int64), axis=0, return_inverse=True); weld = weld.ravel(); up = np.arange(weld.max() + 1)
    def top(x):
        while up[x] != x: up[x] = up[up[x]]; x = up[x]
        return x
    for t in weld[I]:
        a = top(t[0])
        for x in t[1:]: up[top(x)] = a
    comp = np.array([top(x) for x in range(len(up))])[weld]; ids = np.unique(comp)
    def share(m, *bones): return (np.isin(J[m], [B[b] for b in bones]) * W[m]).sum(1)
    legs = ("thigh_l", "thigh_r", "calf_l", "calf_r")
    # the trousers: one piece, both legs, stiff
    tr = [c for c in ids for m in [comp == c] if U[m, 0].max() < .0005 and np.ptp(P[m, 1]) > .5 and P[m, 0].min() < -.15 < .15 < P[m, 0].max() and P[m, 1].max() < 1.15]; assert len(tr) == 1, tr
    m = comp == tr[0]; TP = P[m].copy(); TL = share(m, *legs)
    cloth = [c for c in ids for m in [comp == c] if U[m, 0].max() > .0005 and P[m, 1].max() < 1.10]
    vs = np.nonzero(np.isin(comp, cloth) & (P[:, 1] > .45))[0]; moved = 0.0
    for v in vs:
        q = P[v]; r = np.linalg.norm(TP - q, axis=1); k = np.argpartition(r, 14)[:14]; w = 1 / (r[k] + .01) ** 2; leg = float((TL[k] * w).sum() / w.sum()) * .97 * float(step(.45, .70, q[1]))
        o = {}
        for a, b in zip(J[v], W[v]):
            if b > 0: o[names[a]] = o.get(names[a], 0) + float(b)
        calf = o.get("calf_l", 0) + o.get("calf_r", 0); th = o.get("thigh_l", 0) + o.get("thigh_r", 0); rest = 1 - calf
        if rest < .01 or leg <= th / rest + .002: continue
        s = "l" if q[0] > 0 else "r"; z = "r" if s == "l" else "l"; mine = .5 + .5 * float(step(0, .09, abs(q[0]))); moved = max(moved, leg - th / rest)
        o["pelvis"] = rest * (1 - leg); o["thigh_" + s] = rest * leg * mine; o["thigh_" + z] = rest * leg * (1 - mine)
        o = sorted(((b, x) for b, x in o.items() if x > 1e-4), key=lambda x: -x[1])[:4]; tot = sum(x for _, x in o); o += [("pelvis", 0.0)] * (4 - len(o))
        J[v] = [B[b] for b, _ in o]; W[v] = [x / tot for _, x in o]
    # the trousers stay inside it: how far out the cloth is, every way round and at every height
    ins = 0; C = np.concatenate([P[comp == c] for c in cloth if (comp == c).sum() > 60]); ca = np.arctan2(C[:, 0], C[:, 2] + .02); cr = np.hypot(C[:, 0], C[:, 2] + .02); tv = np.nonzero(comp == tr[0])[0]; tv = tv[P[tv, 1] > .74]
    for q in np.unique(weld[tv]):
        g = tv[weld[tv] == q]; x, y, z = P[g[0]]; a = np.arctan2(x, z + .02); r = np.hypot(x, z + .02); near = (np.abs(C[:, 1] - y) < .03) & (np.abs(np.angle(np.exp(1j * (ca - a)))) < .16)
        if r < .05 or near.sum() < 3: continue
        lim = np.percentile(cr[near], 80) - .022; lim = r + (lim - r) * float(step(.74, .82, y))
        if r > lim: k = max(lim, .10) / r; P[g, 0] = x * k; P[g, 2] = (z + .02) * k - .02; ins += 1
    gills = 0
    if hero == "witch":
        for c in ids:
            t = np.nonzero(comp[I[:, 0]] == c)[0]
            if not (500 < len(t) < 600 and P[comp == c, 1].min() > 1.6): continue
            if (np.cross(P[I[t, 1]] - P[I[t, 0]], P[I[t, 2]] - P[I[t, 0]])[:, 1] > 0).mean() > .9: I[t] = I[t][:, ::-1].copy(); NO[comp == c] *= -1; gills = len(t)
            # (and they left a ring open round her head: closed over it)
            v = np.nonzero(comp == c)[0]; mid = (P[v].min(0) + P[v].max(0)) / 2; r = np.hypot(P[v, 0] - mid[0], P[v, 2] - mid[2]); v = v[(r < .135) & (r > .08)]
            if len(v) == 0: continue
            e = P[v].mean(0); P[v] = e + (P[v] - e) * .2 + np.array((0, .10, 0), "f4")
    if hero == "emily":   # the gold band sank into the hem here and there
        for c in ids:
            v = np.nonzero(comp == c)[0]
            if len(v) < 150 or P[v, 1].min() < .27 or P[v, 1].max() > .36 or np.ptp(P[v, 0]) < .5: continue
            a = np.stack([P[v, 0], P[v, 2] + .02], 1); out = np.hypot(*a.T); k = 1 + (.006 if out.max() < .405 else 0) / out; P[v, 0] = a[:, 0] * k; P[v, 2] = a[:, 1] * k - .02; print("  band", len(v), out.max())
    ribs = 0
    if hero == "reaper":
        for c in ids:
            m = comp == c
            if not (80 < m.sum() < 400 and P[m, 1].min() > 1.2 and np.abs(P[m, 0]).min() < .05 and np.abs(P[m, 0]).max() > .2): continue
            v = np.nonzero(m)[0]; x, y, z = P[v].T; a = np.arctan2(np.abs(x), z + .02); far = np.hypot(x, z + .02) > 1.0 / np.hypot(np.sin(a) / .170, np.cos(a) / .145) + .014
            lo, hi = a[far].min() - .06, a[far].max() + .06; far = (a > lo) & (a < hi); mid = np.polyval(np.polyfit(a, y, 3), a); t = np.clip((y - mid) / .0115, -1, 1); rr = 1.0 / np.hypot(np.sin(a) / .166, np.cos(a) / .142) + .011 * np.sqrt(1 - t * t); s = np.sign(x)
            for i in np.nonzero(far)[0]:
                P[v[i]] = (s[i] * np.sin(a[i]) * rr[i], y[i], -.02 + np.cos(a[i]) * rr[i]); e = np.array((s[i] * np.sin(a[i]) * np.sqrt(1 - t[i] ** 2), t[i], np.cos(a[i]) * np.sqrt(1 - t[i] ** 2))); NO[v[i]] = e / max(np.linalg.norm(e), 1e-6)
            for i in v: J[i] = [B["spine_03"], B["spine_02"], 0, 0]; W[i] = [.85, .15, 0, 0]
            ribs += int(far.sum())
    open(f, "wb").write(d); print("HIPS", hero, "cloth", len(cloth), "pieces", len(vs), "spots, most", round(moved, 2), "ribs", ribs, "trousers in", ins, "gills", gills)
for h in sys.argv[1].split(","): run(h)
