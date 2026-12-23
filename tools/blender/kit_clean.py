"""Last pass over the finished map models: turns inside-out pieces the right way round, closes pinholes,
sets loose boulder slabs and the fossil's teeth down on what they belong to, sinks the skull's eyes.
Works on the .glb files directly, so everything it does not touch stays byte for byte the same.
Run after the other kit scripts:  blender -b --python tools/blender/kit_clean.py -- <project folder>"""
import sys, json, struct, collections
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
root = sys.argv[sys.argv.index('--') + 1]
CT = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}

class Glb:
    def __init__(s, path):
        s.path = path; d = open(path, 'rb').read(); n = struct.unpack('<I', d[12:16])[0]
        s.j = json.loads(d[20:20 + n]); m = struct.unpack('<I', d[20 + n:24 + n])[0]; s.b = bytearray(d[28 + n:28 + n + m]); s.changed = False
    def get(s, i):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]; t = CT[a['componentType']]; c = NC[a['type']]
        assert 'byteStride' not in v or v['byteStride'] == c * t().itemsize
        x = np.frombuffer(bytes(s.b), t, a['count'] * c, v.get('byteOffset', 0) + a.get('byteOffset', 0)); return x.reshape(-1, c).copy()
    def put(s, i, x):
        a = s.j['accessors'][i]; v = s.j['bufferViews'][a['bufferView']]
        if a['type'] == 'SCALAR' and len(x) and x.max() > 65534: a['componentType'] = 5125
        x = x.astype(CT[a['componentType']]); raw = x.tobytes()
        if x.size == a['count'] * NC[a['type']]: o = v.get('byteOffset', 0) + a.get('byteOffset', 0); s.b[o:o + len(raw)] = raw
        else:
            while len(s.b) % 4: s.b.append(0)
            nv = {k: v[k] for k in ('buffer', 'target') if k in v}; nv.update(byteOffset=len(s.b), byteLength=len(raw)); s.b += raw
            s.j['bufferViews'].append(nv); a['bufferView'] = len(s.j['bufferViews']) - 1; a.pop('byteOffset', None); a['count'] = len(x)
        if 'min' in a: a['min'] = x.min(0).tolist(); a['max'] = x.max(0).tolist()
        s.changed = True
    def save(s):
        while len(s.b) % 4: s.b.append(0)
        s.j['buffers'][0]['byteLength'] = len(s.b); t = json.dumps(s.j, separators=(',', ':')).encode(); t += b' ' * (-len(t) % 4)
        open(s.path, 'wb').write(struct.pack('<III', 0x46546C67, 2, 28 + len(t) + len(s.b)) + struct.pack('<II', len(t), 0x4E4F534A) + t + struct.pack('<II', len(s.b), 0x004E4942) + bytes(s.b))

def weld(P): return np.unique(np.round(P / 2e-4).astype(np.int64), axis=0, return_inverse=True)[1].reshape(-1)
def islands(W, F):
    par = list(range(W.max() + 1))
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for t in F:
        a, b, c = (f(int(W[k])) for k in t); par[b] = a; par[f(c)] = a
    r = collections.defaultdict(list)
    for i, t in enumerate(F): r[f(int(W[t[0]]))].append(i)
    return list(r.values())
def fnorm(P, F): return np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]])
def edges(W, F, isl):
    e = collections.Counter()
    for i in isl:
        for k in range(3):
            a, b = int(W[F[i][k]]), int(W[F[i][(k + 1) % 3]])
            if a != b: e[(a, b)] += 1
    return e

def clean(g, name, prim):
    A = {k: g.get(i) for k, i in prim['attributes'].items()}; P, N = A['POSITION'], A['NORMAL']; F = g.get(prim['indices']).reshape(-1, 3).astype(np.int64)
    W = weld(P); I = islands(W, F); log = []; dirty = False
    def flip(fs):
        F[fs] = F[fs][:, ::-1]; vs = np.unique(F[fs]); N[vs] = -N[vs]
    # inside out: closed pieces with a negative volume
    n = 0
    for isl in I:
        e = edges(W, F, isl); shut = all(e[(b, a)] == c for (a, b), c in e.items())
        if shut and np.einsum('ij,ij->i', P[F[isl]][:, 0], np.cross(P[F[isl]][:, 1], P[F[isl]][:, 2])).sum() / 6 < -1e-7: flip(isl); n += 1
    if n: log.append(f"{n} inside out")
    if name == "MossPad":   # one sheet: every face the same way round as its neighbours, and up (glTF: y up)
        own = collections.defaultdict(list)
        for i, t in enumerate(F):
            for k in range(3): own[frozenset((int(W[t[k]]), int(W[t[(k + 1) % 3]])))].append(i)
        def way(i, e): t = [int(W[x]) for x in F[i]]; return any((t[k], t[(k + 1) % 3]) == e for k in range(3))
        top = int(np.argmax(P[F][:, :, 1].mean(1))); seen = {top}; todo = [top]
        if fnorm(P, F[top:top + 1])[0][1] < 0: F[top] = F[top][::-1]
        while todo:
            i = todo.pop(); t = [int(W[x]) for x in F[i]]
            for k in range(3):
                e = (t[k], t[(k + 1) % 3])
                for o in own[frozenset(e)]:
                    if o not in seen:
                        if way(o, e): F[o] = F[o][::-1]
                        seen.add(o); todo.append(o)
        fn = fnorm(P, F); acc = np.zeros((W.max() + 1, 3))
        for k in range(3): np.add.at(acc, W[F[:, k]], fn)
        N[:] = (acc / np.maximum(np.linalg.norm(acc, axis=1, keepdims=True), 1e-12))[W]; log.append("turned up")
    # pinholes: small open loops
    if name.startswith(('Log', 'ShaftBroken')):
        e = collections.Counter(); own = {}
        for t in F:
            for k in range(3): a, b = int(W[t[k]]), int(W[t[(k + 1) % 3]]); e[(a, b)] += 1; own[(a, b)] = (t[k], t[(k + 1) % 3])
        nx = {b: a for (a, b) in e if a != b and e[(b, a)] == 0}; seen = set()
        for s0 in list(nx):
            if s0 in seen: continue
            loop = [s0]; seen.add(s0)
            while nx.get(loop[-1]) not in (None, s0) and nx[loop[-1]] not in seen: loop.append(nx[loop[-1]]); seen.add(loop[-1])
            if nx.get(loop[-1]) != s0 or len(loop) < 3: continue
            src = [own[(nx[v], v)][1] for v in loop]; q = P[src]
            if np.linalg.norm(q.max(0) - q.min(0)) > 0.25 * np.linalg.norm(P.max(0) - P.min(0)): continue
            base = len(P); nn = N[src].mean(0); nn /= max(np.linalg.norm(nn), 1e-6)
            for k in A: A[k] = np.concatenate([A[k], A[k][src], A[k][src].mean(0, keepdims=True).astype(A[k].dtype)])
            P, N = A['POSITION'], A['NORMAL']; m = len(src)
            F = np.concatenate([F, [[base + i, base + (i + 1) % m, base + m] for i in range(m)]]); N[base:] = nn; log.append(f"hole of {m}")
    # normals that point into the surface: use the faces' own
    if name.startswith('roots'):
        fn = fnorm(P, F); acc = np.zeros_like(P)
        for k in range(3): np.add.at(acc, F[:, k], fn)
        bad = np.einsum('ij,ij->i', acc, N) < 0.2 * np.linalg.norm(acc, axis=1); N[bad] = acc[bad] / np.maximum(np.linalg.norm(acc[bad], axis=1, keepdims=True), 1e-12); log.append(f"{bad.sum()} normals")
    W = weld(P); I = islands(W, F)
    def tree(ids): return BVHTree.FromPolygons([Vector(map(float, p)) for p in P], [tuple(map(int, F[i])) for i in ids])
    if name.startswith(('Rock_', 'Pebble')) and name.startswith('Rock_'):   # slabs that hang in the air come down until they rest
        I.sort(key=lambda s: P[F[s]][:, :, 1].min()); below = list(I[0])
        for isl in I[1:]:
            vs = np.unique(F[isl]); t = tree(below); d = 0.0
            while not t.overlap(tree(isl)) and d < 1.5: P[vs, 1] -= 0.03; d += 0.03
            if 0 < d < 1.5: P[vs, 1] -= 0.06; log.append(f"slab down {d + 0.06:.2f}")
            elif d >= 1.5: P[vs, 1] += d
            below += list(isl)
    if name == 'Skull':
        I.sort(key=lambda s: P[F[s]][:, :, 2].max())
        for isl in I:
            vs = np.unique(F[isl]); c = P[vs].mean(0)
            if A['COLOR_0'][vs][:, :3].mean() < 0.25 * A['COLOR_0'][:, :3].max(): P[vs] = c + (P[vs] - c) * [1.3, 1.3, 0.7]; ctr = P.mean(0); s = np.sign(ctr[2] - c[2]); P[vs, 2] += s * 0.012; log.append("eye sunk")
    if name == 'Fossil':   # teeth: in to the bone, along y, whichever of skull or jaw is theirs
        big = sorted(I, key=len)[::-1]; teeth = [s for s in I if len(np.unique(W[F[s]])) == 15 and P[F[s]][:, :, 0].max() < -14.5 and np.ptp(P[F[s]][:, :, 1]) > 0.7 and np.ptp(P[F[s]][:, :, 0]) < 0.4]
        face = [s for s in big if P[F[s]][:, :, 0].min() < -19 and np.ptp(P[F[s]][:, :, 0]) > 3]; log.append(f"{len(teeth)} teeth, {len(face)} bones")
        gone = []
        for s in teeth:
            vs = np.unique(F[s]); y = P[vs, 1]; ctr = P[vs].mean(0); wide = P[vs][np.argsort(np.linalg.norm(P[vs][:, [0, 2]] - ctr[[0, 2]], axis=1))[-5:], 1].mean(); up = wide > y.mean(); best = None
            root = Vector((float(ctr[0]), float(wide), float(ctr[2])))
            for f in face:
                hit = tree(f).find_nearest(root)
                if hit[0] is not None and (best is None or hit[3] < best[1]) and ((hit[0].y > ctr[1]) == up): best = (hit[0], hit[3], hit[1])
            if best is None or best[1] > 1.6: gone += list(s); continue
            P[vs] += np.array(best[0] - root - best[2] * 0.06); 
        log.append(f"{len(gone) // max(1, len(teeth[0]))} without a jaw removed")
        F = np.delete(F, gone, axis=0)
    if log:
        A['POSITION'], A['NORMAL'] = P, N
        for k, i in prim['attributes'].items(): g.put(i, A[k])
        g.put(prim['indices'], F.reshape(-1, 1)); print("CLEAN", name, "; ".join(log))

for f in ("caverns/props", "caverns/ruins", "caverns/ring", "caverns/rocks", "caverns/landmarks", "tunnel/Tunnel"):
    g = Glb(f"{root}/models/{f}.glb"); names = {n['mesh']: n['name'] for n in g.j['nodes'] if 'mesh' in n}
    for i, m in enumerate(g.j['meshes']):
        for p in m['primitives']: clean(g, names[i], p)
    if g.changed: g.save()
