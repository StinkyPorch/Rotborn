# Skeletons and clips for the enemies that were one stiff piece (2026-12-26):
#   shaman, tunnel grub, moth (with the spit moth's sac), puffball (with the mortar's pot), thorn marksman.
# Takes the stiff models/monsters/Rot*.glb as they were before (from git, commit STIFF) and the marksman's
# parts from models/monsters/Gear.glb, puts bones in, decides by place which bone moves what, keys the clips
# below and writes models/monsters/Rot*.glb (the marksman gets a file of its own, RotMarksman.glb).
#   blender -b -P enemy_rigs.py [-- shaman grub moth puffball marksman]
# Enemies look to -Y, their left hand is +X. Every bone's axes are the world's, so in a pose
#   +rx = lean / nod forward (a hanging arm or leg swings BACK), +ry = tip to its left, +rz = turn to its left.
import bpy, math, os, subprocess, sys, tempfile
from mathutils import Vector, Euler, Quaternion

HERE = os.path.dirname(os.path.abspath(__file__))
MON = os.path.join(HERE, "../../models/monsters/")
ITEMS = os.path.join(HERE, "../../models/monsters/Gear.glb")   # (foe_gear.py; before 2027-01-01 models/items/Items.glb)
STIFF = "fd309b7"
FPS = 30
def stiff(name):
    f = os.path.join(tempfile.gettempdir(), name + "_stiff.glb")
    with open(f, "wb") as out: subprocess.run(["git", "-C", HERE, "show", STIFF + ":models/monsters/" + name + ".glb"], stdout=out, check=True)
    return f
TAU = math.tau

# ---------------- helpers ----------------
def ss(a, b, x):   # 0 below a, 1 above b, smooth between
    if a == b: return float(x >= b)
    t = max(0.0, min(1.0, (x - a) / (b - a))); return t * t * (3 - 2 * t)

EASE = {"l": lambda t: t, "s": lambda t: t * t * (3 - 2 * t), "i": lambda t: t * t * t, "o": lambda t: 1 - (1 - t) ** 3,
        "b": lambda t: 1 + 2.2 * (t - 1) ** 3 + 1.2 * (t - 1) ** 2}   # b: shoots past and settles
def K(t, *keys):   # (time, value[, how it gets there])
    if t <= keys[0][0]: return keys[0][1]
    for a, b in zip(keys, keys[1:]):
        if t <= b[0]:
            k = EASE[b[2] if len(b) > 2 else "s"]((t - a[0]) / (b[0] - a[0]))
            return a[1] + (b[1] - a[1]) * k
    return keys[-1][1]

def S(t, hz, ph=0.0): return math.sin((t * hz + ph) * TAU)

def fresh(path):   # the file's meshes at rest, without an old skeleton
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for blk in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions, bpy.data.materials, bpy.data.images):
        for b in list(blk): blk.remove(b)
    bpy.ops.import_scene.gltf(filepath=path, bone_heuristic="TEMPERANCE")
    for a in [o for o in bpy.data.objects if o.type == "ARMATURE"]:
        a.data.pose_position = "REST"
    bpy.context.view_layer.update()
    out = []
    for o in [o for o in bpy.data.objects if o.type == "MESH"]:
        if o.name.startswith("Icosphere"):   # (the importer's own bone shape)
            continue
        m = o.matrix_world.copy(); o.modifiers.clear(); o.vertex_groups.clear(); o.parent = None
        o.data.transform(m); o.matrix_world.identity(); out.append(o)
    for o in list(bpy.data.objects):
        if o not in out: bpy.data.objects.remove(o)
    return out

def item(name):   # one of the small models, next to what's there
    keep = set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=ITEMS); new = [x for x in bpy.data.objects if x not in keep]; o = next(x for x in new if x.name == name)
    m = o.matrix_world.copy(); o.parent = None; o.data.transform(m); o.matrix_world.identity()
    for x in new:
        if x is not o: bpy.data.objects.remove(x)
    return o

def join(objs, name):
    if len(objs) > 1:
        with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, selected_objects=objs, object=objs[0]):
            bpy.ops.object.join()
    objs[0].name = name; objs[0].data.name = name
    return objs[0]

def parts(me):   # vertex -> which loose piece it's in, and each piece's middle, low and high corner
    key, par = {}, list(range(len(me.vertices)))
    def fd(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    for v in me.vertices:
        k = tuple(round(c, 4) for c in v.co)
        if k in key: par[fd(v.index)] = fd(key[k])
        else: key[k] = v.index
    for e in me.edges: par[fd(e.vertices[0])] = fd(e.vertices[1])
    box = {}
    for v in me.vertices:
        r = fd(v.index); b = box.get(r)
        if b is None: box[r] = [v.co.copy(), v.co.copy(), 1]
        else:
            for i in range(3): b[0][i] = min(b[0][i], v.co[i]); b[1][i] = max(b[1][i], v.co[i])
            b[2] += 1
    return [fd(i) for i in range(len(me.vertices))], {r: ((b[0] + b[1]) / 2, b[0], b[1], b[2]) for r, b in box.items()}

def weigh(o, fn):   # fn(point, piece (mid, low, high, verts)) -> {bone: weight}
    of, box = parts(o.data); gr = {}
    for v in o.data.vertices:
        w = {b: x for b, x in fn(v.co, box[of[v.index]]).items() if x > 0.004}
        t = sum(w.values())
        for b, x in w.items():
            if b not in gr: gr[b] = o.vertex_groups.new(name=b)
            gr[b].add([v.index], x / t, "REPLACE")

def rig(objs, bones, clips, out):
    """bones: [(name, parent, place)], parents first. clips: {name: (seconds, loops, pose(t) -> {bone: (rx, ry, rz[, x, y, z[, size]])})}"""
    ad = bpy.data.armatures.new("rig"); arm = bpy.data.objects.new("rig", ad); bpy.context.scene.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; bpy.ops.object.mode_set(mode="EDIT")
    for n, p, at in bones:   # (a bone along +Y with no roll: its axes are the world's)
        b = ad.edit_bones.new(n); b.head = at; b.tail = Vector(at) + Vector((0, .1, 0)); b.roll = 0
        if p: b.parent = ad.edit_bones[p]
    bpy.ops.object.mode_set(mode="OBJECT")
    for o in objs:
        o.parent = arm; m = o.modifiers.new("rig", "ARMATURE"); m.object = arm
    moves = {b for _, _, fn in clips.values() for i in range(40) for b, v in fn(i / 39 * 1.4).items() if len(v) > 3}
    grows = {b for _, _, fn in clips.values() for i in range(40) for b, v in fn(i / 39 * 1.4).items() if len(v) > 6}
    arm.animation_data_create(); sc = bpy.context.scene; sc.render.fps = FPS
    for pb in arm.pose.bones: pb.rotation_mode = "QUATERNION"
    for name, (secs, loops, fn) in clips.items():
        act = bpy.data.actions.new(name); arm.animation_data.action = act
        n = max(1, round(secs * FPS)); last = {}
        for f in range(n + 1):
            pose = fn(0.0 if loops and f == n else f / FPS)
            for pb in arm.pose.bones:
                v = pose.get(pb.name, (0, 0, 0)); q = Euler(v[:3], "XYZ").to_quaternion()
                if pb.name in last and last[pb.name].dot(q) < 0: q.negate()
                last[pb.name] = q; pb.rotation_quaternion = q; pb.keyframe_insert("rotation_quaternion", frame=f)
                if pb.name in moves:
                    pb.location = Vector(v[3:6]) if len(v) > 3 else Vector(); pb.keyframe_insert("location", frame=f)
                if pb.name in grows:
                    s = v[6] if len(v) > 6 else 1.0; pb.scale = s if isinstance(s, tuple) else (s, s, s); pb.keyframe_insert("scale", frame=f)
        act.use_fake_user = True
        if act.slots: arm.animation_data.action_slot = act.slots[0]
    arm.animation_data.action = None
    for pb in arm.pose.bones: pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0); pb.scale = (1, 1, 1)
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_apply=False, export_skins=True,
        export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_animations=True, export_animation_mode="ACTIONS",
        export_force_sampling=True, export_frame_step=1, export_optimize_animation_size=False, export_morph=False,
        export_def_bones=False, export_rest_position_armature=True, export_image_format="AUTO")
    print("RIG", os.path.basename(out), "verts", sum(len(o.data.vertices) for o in objs), "bones", len(bones), "clips", {k: v[0] for k, v in clips.items()}, os.path.getsize(out))

def seg(p, a, b):   # how far along a-b (0..1) p lies, and how far from it
    a, b = Vector(a), Vector(b); d = b - a; t = max(0.0, min(1.0, (p - a).dot(d) / d.length_squared)); return t, (a + d * t - p).length

# ---------------- Moss shaman ----------------
def shaman():
    o = join(fresh(stiff("RotShaman")), "body")
    HL, HR = (.60, -.44, 1.02), (-.52, -.42, 1.0)      # its hands; the left one holds the staff
    bones = [("root", None, (0, 0, 0)), ("hips", "root", (0, 0, .15)), ("torso", "hips", (0, 0, .74)), ("neck", "torso", (0, .02, 1.26)), ("head", "neck", (0, .05, 1.52)),
        ("arm_l", "torso", (.30, -.02, 1.16)), ("staff", "arm_l", HL), ("arm_r", "torso", (-.30, -.02, 1.16)), ("hand_r", "arm_r", (-.46, -.32, 1.03))]
    def robe(p):
        t = ss(.45, .95, p.z); h = ss(1.18, 1.36, p.z); return {"hips": 1 - t, "torso": t * (1 - h), "neck": t * h}
    def w(p, q):
        mid, lo, hi, n = q
        if .40 < mid.x and hi.z - lo.z > .9 and n < 500: return {"staff": 1}
        if seg(mid, (.72, -.42, .05), (.57, -.40, 2.05))[1] < .13 and (mid.z > 1.45 or mid.z < .72) and n < 200 and mid.y < -.3: return {"staff": 1}
        if n < 1000 and lo.z > 1.15 and (Vector((mid.x, mid.y)).length > .42 or mid.z > 1.48 or hi.z > 1.7 or n > 120): return {"head": 1}
        r = robe(p); c = mid if n < 300 else p
        for s, H, b in ((1, HL, "arm_l"), (-1, HR, "hand_r")):   # leaves hanging from the sleeves
            if n < 100 and mid.x * s > .3 and .5 < mid.z < 1.0 and mid.y < -.26 and Vector((mid.x, mid.y)).length > .50 and (Vector((mid.x, mid.y)) - Vector(H[:2])).length < .30: return {b: 1}
        if n < 300: r = robe(c)
        for s, H, b in ((1, HL, "arm_l"), (-1, HR, "arm_r")):
            a = Vector((s * .24, -.02, 1.18)); t, d = seg(c, a, H); far = (c - Vector(H)).length
            if c.x * s > .1 and (d < .24 or far < .34) and c.z > .55:
                k = ss(.12, .5, t) * (1 - ss(.19, .30, d) if far > .34 else 1)
                if far < .34 and Vector((c.x, c.y)).length > .5: k = 1
                if b == "arm_r" and k > 0:
                    e = ss(.62, .82, t); out = {"arm_r": k * (1 - e), "hand_r": k * e}
                else: out = {b: k}
                for n2, x in r.items(): out[n2] = out.get(n2, 0) + x * (1 - k)
                return out
        return r
    weigh(o, w)
    def idle(t):
        a = S(t, .5); b = S(t, .5, -.12)
        return {"hips": (.01 * b, .02 * a, 0), "torso": (.05 + .025 * b, .03 * a, .03 * a), "neck": (.04 * S(t, .5, -.25), -.05 * a, .08 * a), "head": (.05 * S(t, .5, -.35), .04 * S(t, .5, .3), 0),
            "arm_l": (0, 0, 0), "staff": (.02 * a, -.03 * a, 0), "arm_r": (.06 * b, 0, .08 * a), "hand_r": (.16 * S(t, 1), 0, .1 * a), "root": (0, 0, 0, 0, 0, .008 * b)}
    def run(t):      # shuffles along, planting the staff at every other step
        a = S(t, 1); p = S(t, 1, .1); h = abs(S(t, 1))
        return {"root": (0, 0, 0, .05 * a, 0, .09 * h), "hips": (.07, .16 * a, .24 * S(t, 1, .25)), "torso": (.24 + .06 * S(t, 2), -.14 * a, -.18 * S(t, 1, .25)), "neck": (-.14 + .07 * S(t, 2, -.2), -.08 * a, 0),
            "head": (.13 * S(t, 2, -.35), .16 * S(t, 1, -.3), 0), "arm_l": (-.16 - .34 * p, 0, 0), "staff": (-.16 + .46 * p, 0, 0), "arm_r": (.26 * p, 0, .1), "hand_r": (.2 * S(t, 2, .2), 0, 0)}
    def heal(t):     # gathers itself low, then the staff goes up and stays up while the light grows (0.8 s), and comes down with a thump
        c = K(t, (0, 0), (.22, 1, "o"), (.55, .2), (.8, -.35, "o"), (.95, .7, "i"), (1.35, 0))
        up = K(t, (0, 0), (.22, -.25, "o"), (.6, 1, "s"), (.8, 1.08), (.92, -.15, "i"), (1.35, 0)); sh = S(t, 9) * K(t, (.4, 0), (.7, 1), (.8, 1), (.86, 0))
        return {"root": (0, 0, 0, 0, 0, -.05 * max(c, 0) + .06 * max(up, 0)), "hips": (.12 * c, 0, 0), "torso": (.30 * c - .10 * up, .02 * sh, .10 * up), "neck": (.22 * c - .38 * max(up, 0), 0, 0), "head": (-.18 * c + .02 * sh, .03 * sh, 0),
            "arm_l": (-.95 * up, .10 * up, 0), "staff": (.85 * up + .02 * sh, -.08 * up, 0), "arm_r": (-1.15 * up, -.25 * up, 0), "hand_r": (-.5 * up + .08 * sh, 0, 0)}
    def curse(t):    # the free hand winds back and round, then throws (0.65 s)
        b = K(t, (0, 0), (.42, 1, "o"), (.62, 1.1), (.72, -1, "i"), (.9, -.8), (1.2, 0)); sh = S(t, 8) * K(t, (.2, 0), (.6, 1), (.65, 0))
        return {"hips": (-.06 * b, 0, -.14 * b), "torso": (-.16 * b, -.05 * b, -.30 * b), "neck": (.10 * b, 0, .28 * b), "head": (.14 * K(t, (.62, 0), (.76, -1, "o"), (1.1, 0)), 0, 0), "root": (0, 0, 0, 0, .05 * b, 0),
            "arm_r": (-.75 * abs(b) - .35 * max(-b, 0), -.35 * max(b, 0), -.45 * b), "hand_r": (-.9 * max(b, 0) + .7 * max(-b, 0) + .1 * sh, 0, .25 * sh), "arm_l": (.18 * b, 0, 0), "staff": (-.12 * b, .06 * b, 0)}
    def rot(t):      # lifts the staff, and drives its foot into the ground (0.65 s)
        u = K(t, (0, 0), (.45, 1, "o"), (.6, 1.06), (.70, -.5, "i"), (.9, -.42), (1.25, 0))
        return {"root": (0, 0, 0, 0, 0, .05 * max(u, 0) - .10 * max(-u, 0)), "hips": (-.08 * u, 0, 0), "torso": (-.20 * u - .20 * min(u, 0), 0, -.12 * u), "neck": (-.18 * u, 0, 0), "head": (K(t, (.6, 0), (.74, .22, "o"), (1.1, 0)), 0, 0),
            "arm_l": (-.80 * u, 0, -.12 * u), "staff": (.62 * u, 0, 0, 0, 0, .10 * u), "arm_r": (-.55 * u, -.4 * max(u, 0), .3 * u), "hand_r": (-.4 * u, 0, 0)}
    def death(t):    # struck back, clutches its staff, folds over it and goes down on its side; the cap lands last
        k = K(t, (0, 0), (.14, 1, "o"), (.34, 0)); f = K(t, (.18, 0), (.75, 1, "i"), (.86, .95), (.98, 1)); s = K(t, (.1, 0), (.55, 1))
        return {"root": (.25 * s * (1 - f), -1.28 * f, 0, .12 * f, 0, .02 * f + .20 * f), "hips": (-.18 * k + .2 * s, 0, 0), "torso": (-.40 * k + .45 * s, 0, .2 * s), "neck": (-.5 * k + .5 * s, .25 * f, 0),
            "head": (-.3 * k + .25 * s, K(t, (.7, 0), (.84, -.35, "o"), (1.05, .08), (1.2, 0)), 0), "arm_l": (-.6 * k + .15 * s, .3 * f, 0), "staff": (.4 * k - .3 * s, -.55 * f, 0), "arm_r": (-.9 * k + .3 * s, .4 * s, .5 * s), "hand_r": (.8 * s, 0, 0)}
    rig([o], bones, {"idle": (2.0, True, idle), "run": (1.0, True, run), "heal": (1.35, False, heal), "curse": (1.2, False, curse), "rot": (1.25, False, rot), "death": (1.25, False, death)}, MON + "RotShaman.glb")

# ---------------- Tunnel grub ----------------
def grub():
    o = join(fresh(stiff("RotGrub")), "body")
    sp = [("tail", 1.02, .50), ("back", .58, .62), ("root", .18, .72), ("front", -.16, .90), ("head", -.42, 1.12)]   # along its back, tail first
    LY = (-.46, -.14, .26, .66)
    bones = [("root", None, (0, .18, .72)), ("back", "root", (0, .58, .62)), ("tail", "back", (0, 1.02, .50)), ("front", "root", (0, -.16, .90)), ("head", "front", (0, -.42, 1.12)),
        ("jaw_l", "head", (.22, -.70, .92)), ("jaw_r", "head", (-.22, -.70, .92))]
    own = ("front", "front", "root", "back"); hz = (.80, .56, .46, .40)
    for i in range(4):
        for s, c in ((1, "l"), (-1, "r")): bones.append(("leg_%s%d" % (c, i), own[i], (s * .40, LY[i] - .03, hz[i])))
    def spine(y):
        for (a, ya, _), (b, yb, _) in zip(sp, sp[1:]):
            if y >= yb: k = ss(yb, ya, y); return {a: k, b: 1 - k}
        return {"head": 1}
    def w(p, q):
        mid, lo, hi, n = q
        if lo.y < -1.0: return {"jaw_l" if mid.x > 0 else "jaw_r": 1}
        if abs(mid.x) > .40 and hi.z < .95 and hi.z - lo.z > .12 and n < 200 and lo.z < .5:   # legs, and what grows on them
            i = min(range(4), key=lambda i: abs(LY[i] - mid.y)); return {"leg_%s%d" % ("l" if mid.x > 0 else "r", i): 1}
        return spine(p.y if n > 300 else mid.y)
    weigh(o, w)
    def legs(t, hz2, lift, sw, out=None):   # one after the other, from the tail to the head, left and right in turn
        d = {}
        for i in range(4):
            for s, c in ((1, "l"), (-1, "r")):
                ph = t * hz2 + i * .27 + (.5 if s < 0 else 0); a = math.sin(ph * TAU); up = max(0, math.cos(ph * TAU))
                d["leg_%s%d" % (c, i)] = (sw * a, -s * lift * up, 0)
        if out: d.update(out)
        return d
    def curl(k, jit=0.0): return {"leg_%s%d" % (c, i): (.25 * (i - 1.5) * k + jit * math.sin(i * 2 + s), s * 1.05 * k, 0) for i in range(4) for s, c in ((1, "l"), (-1, "r"))}
    def idle(t):
        a = S(t, .5)
        return legs(t, .5, .05, .04, {"root": (0, 0, 0, 0, 0, .012 * a), "front": (-.05 * a, 0, .05 * S(t, .5, .2)), "head": (-.08 * S(t, .5, -.15), 0, .14 * S(t, .5, .1)), "back": (.03 * a, 0, -.03 * a), "tail": (.08 * S(t, .5, .4), 0, .10 * a),
            "jaw_l": (0, 0, .10 + .12 * S(t, 1)), "jaw_r": (0, 0, -.10 - .12 * S(t, 1))})
    def run(t):      # a wave runs through it
        a = lambda ph: S(t, 1.5, ph); y = lambda ph: S(t, .75 * 2, ph) * .16
        return legs(t, 1.5, .42, .48, {"root": (.10 * a(0), 0, .10 * S(t, 1.5, .1), 0, 0, .05 * a(.25)), "back": (.17 * a(-.2), 0, .15 * S(t, 1.5, -.1)), "tail": (.24 * a(-.4), 0, .22 * S(t, 1.5, -.3)), "front": (.13 * a(.2), 0, -.13 * S(t, 1.5, .1)),
            "head": (.14 * a(.35), 0, -.10 * S(t, 1.5, .0)), "jaw_l": (0, 0, .12 + .14 * a(.1)), "jaw_r": (0, 0, -.12 - .14 * a(.1))})
    def emerge(t):   # shoots up out of the ground head first, hangs there with its legs spread, slams down
        up = K(t, (0, 0), (.16, 1, "o"), (.30, 1.05), (.46, 0, "i"), (.56, .06, "o"), (.66, 0)); z = K(t, (0, -1.5), (.16, .55, "o"), (.30, .60), (.46, -.12, "i"), (.58, .05), (.70, 0)); j = K(t, (0, 0), (.14, 1), (.40, 1), (.48, -.2), (.6, 0))
        d = {"root": (-1.0 * up, 0, 0, 0, .25 * up, z), "front": (-.35 * up + .20 * K(t, (.42, 0), (.5, 1), (.7, 0)), 0, 0), "head": (-.30 * up + .4 * K(t, (.40, 0), (.48, 1), (.72, 0)), 0, 0), "back": (.45 * up, 0, 0), "tail": (.5 * up - .5 * K(t, (.44, 0), (.54, 1), (.75, 0)), 0, 0),
            "jaw_l": (0, 0, .7 * j), "jaw_r": (0, 0, -.7 * j)}
        d.update({"leg_%s%d" % (c, i): (.3 * S(t, 7, i * .2) * up, -s * .75 * up, 0) for i in range(4) for s, c in ((1, "l"), (-1, "r"))}); return d
    def bite(t):     # rears back with its jaws wide, and snaps (0.22 s)
        b = K(t, (0, 0), (.16, 1, "o"), (.24, -1, "i"), (.34, -.8), (.55, 0)); j = K(t, (0, 0), (.14, 1, "o"), (.23, -.35, "i"), (.5, 0))
        return legs(.1, 1, .1, .12 * b, {"root": (-.12 * b, 0, 0, 0, .10 * b, .03 * max(b, 0)), "front": (-.38 * b, 0, 0), "head": (-.34 * b, 0, 0), "back": (.12 * b, 0, 0), "tail": (.2 * b, 0, 0), "jaw_l": (0, 0, .75 * j), "jaw_r": (0, 0, -.75 * j)})
    def dive(t):     # noses over and goes down the hole
        d = K(t, (0, 0), (.10, -.3, "o"), (.42, 1, "i"))
        return legs(t, 4, .3, .4, {"root": (.95 * d, 0, 0, 0, -.35 * max(d, 0), -1.9 * max(d, 0) ** 2), "front": (.35 * d, 0, 0), "head": (.45 * d, 0, 0), "back": (-.35 * d, 0, 0), "tail": (-.4 * d, 0, 0), "jaw_l": (0, 0, .3), "jaw_r": (0, 0, -.3)})
    def death(t):    # rears up shrieking, tips over on its back; the legs kick and fold in
        k = K(t, (0, 0), (.18, 1, "o"), (.40, .3)); f = K(t, (.16, 0), (.62, 1, "i"), (.72, .93), (.82, 1)); c = K(t, (.45, 0), (1.05, 1)); j = K(t, (0, 0), (.12, 1), (.6, .7), (1.1, .15))
        d = curl(c, .35 * S(t, 6) * K(t, (.2, 0), (.5, 1), (1.0, 0)))
        d.update({"root": (-.35 * k, 2.95 * f, 0, .25 * f, 0, .28 * k - .16 * f), "front": (-.45 * k + .30 * c, 0, 0), "head": (-.45 * k + .45 * c, 0, .2 * f), "back": (.30 * k - .30 * c, 0, 0), "tail": (.35 * k - .55 * c, 0, 0), "jaw_l": (0, 0, .7 * j), "jaw_r": (0, 0, -.7 * j)}); return d
    rig([o], bones, {"idle": (2.0, True, idle), "run": (2 / 3, True, run), "emerge": (.75, False, emerge), "bite": (.55, False, bite), "dive": (.45, False, dive), "death": (1.15, False, death)}, MON + "RotGrub.glb")

# ---------------- Moth, and the spit moth's sac ----------------
def wing_skin(o, k):   # a new sheet in the place of an old wing: round scalloped rim, a soft camber; UV.x back to front, UV.y root to rim (critter_wing.gdshader)
    side = -1 if k > 2 else 1; front = k in (1, 3); me = o.data; old = [v.co.copy() for v in me.vertices]; mat = me.materials[:]
    root, out = ((.10, -.088), ((-43, .68), (-30, .75), (-10, .85), (4, .92), (17, .96), (30, 1.02), (44, 1.07), (57, 1.05))) if front else ((.10, .143), ((-75, .57), (-58, .62), (-36, .70), (-22, .75), (-8, .78), (8, .765), (20, .715), (28, .67)))
    def R(a):
        for (a0, r0), (a1, r1) in zip(out, out[1:]):
            if a <= a1: t = (a - a0) / (a1 - a0); t = t * t * (3 - 2 * t); return r0 + (r1 - r0) * t
        return out[-1][1]
    N = 32; lobes = 8 if front else 7; ts = (.0, .18, .40, .60, .78, .91, 1.0); A0, A1 = out[0][0], out[-1][0]; vs = []; uv = []
    for i in range(N + 1):
        u = i / N; a = A0 + (A1 - A0) * u; end = min(1, min(u, 1 - u) / .09); r = R(a) * (.90 + .10 * math.sqrt(end * (2 - end))) * (1 - .030 * abs(math.cos(u * lobes * math.pi)) ** 3)
        for t in ts:
            s = .035 + (r - .035) * t; x = root[0] + math.cos(math.radians(a)) * s; y = root[1] - math.sin(math.radians(a)) * s; c = Vector((x * side, y, 0))
            near = sorted(((v.x - c.x) ** 2 + (v.y - c.y) ** 2, v.z) for v in old)[:10]; w = [1 / (d + .002) for d, _ in near]; z = sum(q[1] * p for q, p in zip(near, w)) / sum(w)
            vs.append((c.x, c.y, z + .012 * math.sin(u * lobes * math.tau) * t)); uv.append((u, t))
    M = len(ts); fs = [(i * M + j, i * M + j + 1, (i + 1) * M + j + 1, (i + 1) * M + j) for i in range(N) for j in range(M - 1)]
    if side < 0: fs = [f[::-1] for f in fs]
    nm = me.uv_layers[0].name; ca = next((x.data.color_attributes[0] for x in bpy.data.objects if x.type == "MESH" and x.data.color_attributes), None); cn = ca.name if ca else "Color"; ct = (ca.data_type, ca.domain) if ca else ("FLOAT_COLOR", "CORNER"); new = bpy.data.meshes.new(o.name); new.from_pydata(vs, [], fs); u_ = new.uv_layers.new(name=nm); cl = new.color_attributes.new(cn, *ct)
    for l in new.loops: u_.data[l.index].uv = (uv[l.vertex_index][0], 1 - uv[l.vertex_index][1])   # (the file turns v over)
    for i, d in enumerate(cl.data): v = vs[i if ct[1] == "POINT" else new.loops[i].vertex_index]; d.color = (abs(v[0]) / 1.1, .5 - v[1] / 1.8, 1.0 if front else 0.0, 1)
    for p in new.polygons: p.use_smooth = True
    for m in mat: new.materials.append(m)
    w = new.attributes.new("wing", "INT", "POINT"); w.data.foreach_set("value", [k] * len(vs)); o.data = new
def moth():
    ob = fresh(stiff("RotMoth")); W = {"wing_l_0": 1, "wing_l_1": 2, "wing_r_0": 3, "wing_r_1": 4}
    first = {n: next((x for x in ob if x.name == n), None) for n in W}
    for n, k in W.items():
        a = first[n].data.attributes.new("wing", "INT", "POINT"); a.data.foreach_set("value", [k] * len(first[n].data.vertices))
    for n in W: wing_skin(first[n], W[n])
    for x in ob:
        if not x.data.color_attributes:
            a = x.data.color_attributes.new(first["wing_l_0"].data.color_attributes[0].name, "FLOAT_COLOR", "CORNER"); a.data.foreach_set("color", [1.0] * (4 * len(a.data)))
    o = join(sorted(ob, key=lambda x: x.name != "body"), "body")
    a = o.data.attributes.get("wing"); wing = [0] * len(o.data.vertices); a.data.foreach_get("value", wing); o.data.attributes.remove(a)
    sac = item("sac")
    for v in sac.data.vertices: v.co = v.co + Vector((0, .05, -.30))
    bones = [("root", None, (0, 0, 0)), ("tail", "root", (0, .14, .0)), ("tip", "tail", (0, .38, -.02)), ("head", "root", (0, -.30, .03)), ("sac", "root", (0, .05, -.10)),
        ("wing_l0", "root", (.10, -.08, .12)), ("wing_l1", "root", (.10, .14, .12)), ("wing_r0", "root", (-.10, -.08, .12)), ("wing_r1", "root", (-.10, .14, .12))]
    WB = {1: "wing_l0", 2: "wing_l1", 3: "wing_r0", 4: "wing_r1"}
    def w(p, q):
        mid, lo, hi, n = q; y = p.y if n > 300 else mid.y
        t = ss(.06, .26, y); e = ss(.30, .46, y); h = 1 - ss(-.36, -.24, y)
        return {"tail": t * (1 - e), "tip": e, "head": h, "root": (1 - t) * (1 - h)}
    weigh(o, w)
    gr = {b: o.vertex_groups.new(name=b) for b in WB.values()}
    for i, k in enumerate(wing):
        if k:
            for g in list(o.data.vertices[i].groups): o.vertex_groups[g.group].remove([i])
            gr[WB[k]].add([i], 1, "REPLACE")
    print("wing verts", sum(1 for k in wing if k)); weigh(sac, lambda p, q: {"sac": 1})
    def wings(up, lag, back=0.0, twist=0.0):   # up: tips up (radians); back: folded towards the tail
        return {"wing_l0": (twist, -up, back), "wing_r0": (twist, up, -back), "wing_l1": (twist * .6, -lag, back * .7), "wing_r1": (twist * .6, lag, -back * .7)}
    F = 6.0
    def fly(t):      # six beats a second; the hind pair follows, the body rides on them
        a = S(t, F); d = wings(.12 + .85 * a, .10 + .80 * S(t, F, -.11), 0, .22 * S(t, F, .25))
        d.update({"root": (.05 * S(t, F, .3), 0, 0, 0, 0, -.035 * a), "tail": (.10 * S(t, F, -.2), 0, 0), "tip": (.14 * S(t, F, -.35), 0, 0), "head": (-.06 * S(t, F, .3), 0, 0), "sac": (0, 0, 0, 0, 0, .012 * S(t, F, -.2), 1 + .02 * a)}); return d
    def dive(t):     # wings thrown high and back, body like a dart: you see it coming (0.3 s, then holds)
        u = K(t, (0, 0), (.16, 1, "o"), (.34, -.2, "i"), (1.0, -.2)); b = K(t, (.10, 0), (.34, 1, "o")); q = .05 * S(t, 12)
        d = wings(1.15 * max(u, 0) + .25 * b + q, 1.0 * max(u, 0) + .15 * b - q, .95 * b, 0)
        d.update({"root": (-.55 * max(u, 0) + .30 * b, 0, 0, 0, 0, .10 * max(u, 0)), "tail": (.55 * max(u, 0) - .10 * b, 0, 0), "tip": (.7 * max(u, 0) - .15 * b, 0, 0), "head": (-.25 * b, 0, 0), "sac": (0, 0, 0, 0, 0, 0, 1)}); return d
    def bite(t):     # claps its wings forward and butts
        k = K(t, (0, 0), (.08, 1, "o"), (.2, .4), (.4, 0)); d = wings(.9 * S(t, 7) * (1 - .6 * k) - .3 * k, .8 * S(t, 7, -.1), -.35 * k, 0)
        d.update({"root": (.50 * k, 0, 0, 0, -.14 * k, 0), "head": (.35 * k, 0, 0), "tail": (-.45 * k, 0, 0), "tip": (-.55 * k, 0, 0), "sac": (0, 0, 0, 0, 0, 0, 1)}); return d
    def spit(t):     # rears up, the sac swells and shakes (0.5 s), then it is squeezed flat
        b = K(t, (0, 0), (.36, 1, "o"), (.5, 1.06), (.57, -.6, "i"), (.68, -.4), (.9, 0)); g = K(t, (0, 1), (.42, 1.45, "s"), (.5, 1.52), (.56, .62, "i"), (.70, .72), (.95, 1)); q = S(t, 14) * K(t, (.2, 0), (.5, 1), (.52, 0))
        d = wings(.30 + .55 * S(t, 6.6667), .28 + .5 * S(t, 6.6667, -.1), .25 * max(b, 0), 0)
        d.update({"root": (-.42 * b, .03 * q, 0, 0, .06 * b, 0), "tail": (.75 * b, 0, 0), "tip": (.85 * b, 0, 0), "head": (.25 * b, 0, 0), "sac": (-.25 * b, .03 * q, 0, 0, -.05 * b, 0, g)}); return d
    def death(t):    # wings give way; it spins down and lies there with them spread (the game brings it to the ground)
        k = K(t, (0, 0), (.45, 1, "s")); q = S(t, 11) * K(t, (0, .7), (.45, .5), (.8, .12), (1.0, 0)); f = K(t, (.40, 0), (.50, 1, "o"))
        d = wings(.75 * k * (1 - f) - .16 * f + q, .55 * k * (1 - f) - .12 * f - q * .7, .30 * k, .5 * k * (1 - f))
        d["wing_r0"] = (.2 * k, .20 * k - .9 * k * (1 - f) - q * .6, -.55 * k)
        d.update({"root": (.7 * k * (1 - f), K(t, (0, 0), (.42, .5), (.52, .22, "o")), 0, 0, 0, 0), "tail": (-.35 * k + .55 * f, 0, .25 * f), "tip": (-.35 * k + .4 * f, 0, .3 * f), "head": (.35 * k, 0, 0), "sac": (0, 0, 0, 0, 0, 0, K(t, (.35, 1), (.55, .7)))}); return d
    rig([o, sac], bones, {"run": (1 / 3, True, fly), "dive": (1.4, False, dive), "bite": (.4, False, bite), "spit": (.95, False, spit), "death": (1.0, False, death)}, MON + "RotMoth.glb")

# ---------------- Puffball (bloater), and with a pot on its back the mortar ----------------
def puffball():
    ob = fresh(stiff("RotPuffball")); o = join(ob, "body")
    zs = [v.co.z for v in o.data.vertices]; h = max(zs) - min(zs); s = 1.7 / h; z0 = min(zs)
    for v in o.data.vertices: v.co = Vector((v.co.x, v.co.y, v.co.z - z0)) * s
    pot = item("mortar"); pot.name = pot.data.name = "pot"; m = Euler((.3, 0, 0)).to_matrix()
    for v in pot.data.vertices: v.co = (m @ v.co + Vector((0, .08, 1.22))) * 1.0625   # (the mortar is worn a little smaller: 1.6 of 1.7)
    bones = [("root", None, (0, 0, 0)), ("low", "root", (0, 0, .10)), ("head", "low", (0, .06, .62)), ("eye", "low", (0, -.40, .60)), ("pot", "head", (0, .08, 1.22))]
    def w(p, q):
        mid, lo, hi, n = q
        if 300 < n < 1200 and mid.y < -.3 and hi.z < 1.0: return {"eye": 1}
        c = p if n > 1200 else mid; t = ss(.35, .85, c.z); return {"low": 1 - t, "head": t}
    weigh(o, w); weigh(pot, lambda p, q: {"pot": 1})
    sq = lambda k: (1 + .5 * k, 1 + .5 * k, 1 - k)   # k > 0 squashed, < 0 stretched; about the same volume
    def idle(t):
        a = S(t, .5); return {"root": (0, 0, 0, 0, 0, 0, sq(.025 * a)), "low": (0, .02 * S(t, .5, .2), 0), "head": (.03 * S(t, .5, -.2), .04 * a, 0, 0, 0, 0, 1 + .02 * S(t, .5, .3)), "eye": (.06 * S(t, .5, .1), 0, .10 * a, 0, 0, 0, 1), "pot": (.02 * a, 0, 0, 0, 0, 0, 1)}
    def run(t):      # waddles in little bounds: squashes, pushes off, the top swings after
        p = t / .6; q = p % 1.0; air = max(0.0, math.sin((q - .25) / .75 * math.pi)) if q > .25 else 0.0; k = K(q, (0, .17), (.12, .20), (.32, -.10, "o"), (.7, -.04), (1.0, .17, "i")); side = S(t, 1 / 1.2)
        return {"root": (.05, .10 * side, .10 * side, 0, 0, .13 * air, sq(k)), "low": (0, 0, 0), "head": (.10 * S(t, 1 / .6, -.15), -.13 * S(t, 1 / 1.2, -.10), 0, 0, 0, 0, 1), "eye": (.05 * S(t, 1 / .6), 0, 0, 0, 0, 0, 1), "pot": (.07 * S(t, 1 / .6, -.3), -.05 * side, 0, 0, 0, 0, 1)}
    def swell(t):    # about to burst: it blows up in gulps and shakes, the eye bulging out (0.45 s)
        g = K(t, (0, 1), (.10, 1.13, "o"), (.16, 1.08), (.27, 1.26, "o"), (.32, 1.2), (.45, 1.46, "o")); q = S(t, 14) * K(t, (0, .2), (.45, 1))
        return {"root": (0, .05 * q, 0, 0, 0, 0, (g, g, g * .96)), "low": (0, 0, 0), "head": (-.06 * (g - 1), -.05 * q, 0, 0, 0, 0, 1 + .22 * (g - 1)), "eye": (-.1 * (g - 1), 0, 0, 0, -.14 * (g - 1), 0, 1 + .5 * (g - 1)), "pot": (0, 0, 0, 0, 0, 0, 1)}
    def lob(t):      # draws itself down round the pot (0.6 s), heaves, and is thrown back by the shot
        k = K(t, (0, 0), (.40, .30, "s"), (.58, .36), (.66, -.30, "o"), (.80, .16), (.95, -.05), (1.1, 0)); b = K(t, (0, 0), (.45, 1), (.60, 1), (.67, -1, "o"), (1.1, 0)); q = S(t, 13) * K(t, (.2, 0), (.58, 1), (.6, 0)); v = K(t, (.60, 0), (.65, 1, "o"), (.85, -.2), (1.0, 0))
        return {"root": (-.14 * b, .02 * q, 0, 0, .08 * max(-b, 0), 0, sq(k)), "low": (0, 0, 0), "head": (-.16 * b, 0, 0, 0, 0, 0, 1), "eye": (.12 * b, 0, 0, 0, 0, 0, 1 - .12 * max(b, 0)), "pot": (-.10 * b, .03 * q, 0, 0, 0, .05 * max(b, 0) - .16 * v, (1 + .10 * max(b, 0) - .14 * v, 1 + .10 * max(b, 0) - .14 * v, 1 - .12 * max(b, 0) + .32 * v))}
    def death(t):    # knocked up and flat, the air goes out of it: a sagging heap
        f = K(t, (0, 0), (.10, -.18, "o"), (.30, .45, "i"), (.42, .28), (1.1, .62)); r = K(t, (0, 0), (.12, .25, "o"), (.4, .10))
        return {"root": (-r, .10 * K(t, (.1, 0), (.4, 1)), 0, 0, 0, K(t, (0, 0), (.12, .22, "o"), (.28, 0, "i")), sq(f)), "low": (0, 0, 0), "head": (.10 * f, .35 * max(f, 0), 0, 0, 0, -.10 * max(f, 0), 1 - .15 * max(f, 0)), "eye": (.5 * max(f, 0), 0, 0, 0, 0, 0, 1 - .25 * max(f, 0)),
            "pot": (.25 * K(t, (.1, 0), (.5, 1)), .85 * K(t, (.12, 0), (.45, 1, "i"), (.55, .9), (.65, 1)), 0, .45 * K(t, (.12, 0), (.45, 1)), 0, -.22 * K(t, (.12, 0), (.45, 1, "i")), 1)}
    rig([o, pot], bones, {"idle": (2.0, True, idle), "run": (1.2, True, run), "swell": (.45, False, swell), "lob": (1.1, False, lob), "death": (1.1, False, death)}, MON + "RotPuffball.glb")

# ---------------- Thorn marksman ----------------
def marksman():
    ob = {x.name: x for x in fresh(ITEMS)}; body, leg, gun = ob["marksman"], ob["marksman_leg"], ob["rifle"]
    for x in list(bpy.data.objects):
        if x not in (body, leg, gun): bpy.data.objects.remove(x)
    HIP, KNEE = .88, .46
    bones = [("root", None, (0, 0, 0)), ("hips", "root", (0, 0, .92)), ("chest", "hips", (0, .02, 1.12)), ("head", "chest", (0, 0, 1.56)), ("gun", "chest", (.28, -.10, 1.33)), ("cloak", "hips", (0, .10, 1.0))]
    for s, c in ((-1, "r"), (1, "l")): bones += [("thigh_" + c, "hips", (s * .12, 0, HIP)), ("shin_" + c, "thigh_" + c, (s * .12, -.03, KNEE))]
    legs = []
    for s, c in ((-1, "r"), (1, "l")):
        l = leg.copy(); l.data = leg.data.copy(); bpy.context.scene.collection.objects.link(l); m = Euler((0, 0, s * .18)).to_matrix()
        def w(p, q, c=c):
            z = p.z if q[3] > 60 or q[2].z - q[1].z > .3 else q[0].z; k = ss(-.34, -.50, z) if False else 1 - ss(-.50, -.34, z); return {"shin_" + c: k, "thigh_" + c: 1 - k}
        weigh(l, w)
        for v in l.data.vertices: v.co = m @ v.co + Vector((s * .12, .01, HIP))
        legs.append(l)
    bpy.data.objects.remove(leg)
    for v in gun.data.vertices: v.co = v.co + Vector((.28, -.35, 1.35))
    weigh(gun, lambda p, q: {"gun": 1})
    AR = [Vector(v) for v in ((.24, .02, 1.42), (.44, .06, 1.24), (.41, -.12, 1.16), (.30, -.27, 1.27))]; AL = [Vector(v) for v in ((-.24, 0, 1.42), (-.31, -.22, 1.22), (-.06, -.52, 1.18), (.22, -.76, 1.29))]
    def along(p, A):   # 0 shoulder .. 1 hand, and the distance to the arm
        best = (9, 0); L = [(b - a).length for a, b in zip(A, A[1:])]; T = sum(L); s0 = 0
        for a, b, l in zip(A, A[1:], L):
            t, d = seg(p, a, b); best = min(best, (d, (s0 + t * l) / T)); s0 += l
        return best[1], best[0]
    def w2(p, q):
        mid, lo, hi, n = q; z = p.z if n > 200 else mid.z
        if lo.z > 1.72 or (mid.z > 1.58 and abs(mid.x) < .3 and mid.y < .15): return {"head": 1}
        for A in (AR, AL):
            t, d = along(mid, A)
            if d < .1 and n > 200 and t > .9: return {"gun": 1}   # the hands (they hung in the air by the chest)
            if d < .1 and n == 16: k = ss(.12, .75, t); return {"chest": 1 - k, "gun": k}   # thorns on the arms go with the spot they sit on
            tube = d < .16 and (lo.x > .19 and hi.x < .56 or lo.y < -.35) and n < 200 and mid.z < 1.46 and mid.y < .16
            if tube:
                t, d = along(p, A); k = ss(.12, .75, t); return {"chest": 1 - k, "gun": k}
        k = ss(.95, 1.25, z)
        if n < 30 and hi.z - lo.z > .3 and Vector((mid.x, mid.y)).length > .24:   # rags: the lower ones trail
            c = 1 - ss(.75, 1.15, p.z); return {"cloak": c, "chest": (1 - c) * k, "hips": (1 - c) * (1 - k)}
        return {"hips": 1 - k, "chest": k}
    weigh(body, w2)
    o = join([body, gun] + legs, "body")
    def walk(t, hz, sw, lift):   # thighs swing, knees fold as they come forward
        d = {}
        for c, ph in (("l", 0), ("r", .5)):
            a = S(t, hz, ph); d["thigh_" + c] = (sw * a, 0, 0); f = max(0.0, S(t, hz, ph + .22)) ; d["shin_" + c] = (.12 + lift * f, 0, 0)
        return d
    CARRY = (.50, .10, -.70, -.06, .06, -.06)   # rifle held low across the body
    mix = lambda k, a: tuple(x * k for x in a)
    def idle(t):
        a = S(t, .5); d = {"thigh_l": (-.10, .06, 0), "shin_l": (.16, 0, 0), "thigh_r": (.02, -.06, 0), "shin_r": (.10, 0, 0)}
        d.update({"root": (0, 0, 0, 0, 0, -.015 + .008 * a), "hips": (.04, 0, 0), "chest": (.05 + .025 * a, 0, .06 * S(t, .5, .2)), "head": (-.03, .02 * a, .22 * S(t, .5, .1)), "gun": mix(1, CARRY), "cloak": (.05 * S(t, .5, -.2), 0, .04 * a)}); return d
    def run(t):      # stalks: low, knees bent, the hat still
        d = walk(t, 1.0, .62, .95); b = S(t, 2, .05)
        d.update({"root": (0, 0, 0, 0, 0, -.075 + .035 * b), "hips": (.14, .05 * S(t, 1), .12 * S(t, 1, .25)), "chest": (.18, -.04 * S(t, 1), -.16 * S(t, 1, .25)), "head": (-.26, 0, .05 * S(t, 1, .25)), "gun": (CARRY[0] - .20 + .05 * b, CARRY[1], CARRY[2] + .05 * S(t, 1), CARRY[3], CARRY[4], CARRY[5]), "cloak": (.28 + .10 * S(t, 2, -.2), 0, .10 * S(t, 1, -.1))}); return d
    def aim(t):      # drops into its stance, cheek to the rifle, dead still from .35 on; the shot at 1.45 kicks it back
        k = K(t, (0, .75), (.12, 1.1, "o"), (.36, 0, "o"), (1.95, 0), (2.25, .75)); s = K(t, (0, 0), (.36, 1, "o"), (2.0, 1), (2.25, 0)); c = K(t, (1.0, 0), (1.4, 1)) * K(t, (1.44, 1), (1.48, 0)); r = K(t, (1.45, 0), (1.50, 1, "o"), (1.72, .25), (1.95, 0))
        g = [x * k for x in CARRY]; g[0] -= .30 * r; g[4] += .20 * r - .025 * c; g[5] += .05 * r
        return {"root": (0, 0, 0, 0, .10 * r + .02 * c, -.10 * s - .015 * c + .02 * r), "hips": (.06 * s - .05 * r, 0, -.14 * s), "chest": (.06 * s + .02 * c - .26 * r, 0, .14 * s + .10 * r), "head": (.13 * s - .20 * r, .22 * s, -.10 * s), "gun": tuple(g),
            "cloak": (.08 * s + .30 * r, 0, 0), "thigh_l": (-.46 * s, .10 * s, 0), "shin_l": (.58 * s, 0, 0), "thigh_r": (.34 * s + .06 * r, -.10 * s, 0), "shin_r": (.24 * s, 0, 0)}
    def death(t):    # the rifle flies up, knees go, it falls on its back; the hat tips over its face
        k = K(t, (0, 0), (.16, 1, "o"), (.5, .5)); f = K(t, (.14, 0), (.62, 1, "i"), (.70, .95), (.80, 1)); n = K(t, (.05, 0), (.38, 1), (.8, .25))
        return {"root": (-1.45 * f, 0, .15 * f, 0, .30 * f, .16 * f - .22 * n * (1 - f)), "hips": (-.06 * k, 0, 0), "chest": (-.38 * k + .10 * f, 0, .30 * k), "head": (-.40 * k + .55 * f, .2 * f, 0), "gun": (-.85 * k + 1.72 * f, .2 * k, -.35 * k - .25 * f, 0, .05 * k, .10 * k),
            "cloak": (-.15 * f, 0, 0), "thigh_l": (-.75 * n - .15 * f, .15 * f, 0), "shin_l": (1.25 * n + .1, 0, 0), "thigh_r": (-.35 * n, -.22 * f, 0), "shin_r": (1.05 * n + .3 * f, 0, 0)}
    rig([o], bones, {"idle": (2.0, True, idle), "run": (1.0, True, run), "aim": (2.25, False, aim), "death": (1.0, False, death)}, MON + "RotMarksman.glb")

# ---------------- Spore ray (2027-01-01): a toadstool cap that learned to glide ----------------
# Made here from nothing. UV = place from above in metres (x / 4 + .5, y / 4 + .5), UV2.x = how far out on the wing (0..1);
# colour: r 1 on the underside, g how much it glows (the sting), b 1 on the eyes, a soft shadow. Painted by shaders/ray.gdshader.
RAY_X = 1.30
def ray():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    vs, fs, col, uv2, wt = [], [], [], [], []
    def add(p, c, s, w): vs.append(Vector(p)); col.append(c); uv2.append(s); wt.append(w); return len(vs) - 1
    lead = lambda s: -.60 + .92 * s ** 1.75 + .05 * math.exp(-(s / .09) ** 2)
    trail = lambda s: .56 - .98 * s + .80 * s * s
    def wing_w(x):   # along the wing: body, inner, middle, tip
        s = abs(x) / RAY_X; a = ss(.10, .30, s); b = ss(.36, .62, s); c = ss(.68, .90, s); d = "l" if x > 0 else "r"
        return {"root": 1 - a, "wing_" + d + "1": a * (1 - b), "wing_" + d + "2": a * b * (1 - c), "wing_" + d + "3": a * b * c}
    NS, NC = 56, 20; grid = {}
    for side in (1, -1):        # top, bottom
        for i in range(NS + 1):
            q = i / NS * 2 - 1; s = abs(q) ** .9; x = math.copysign(s, q) * RAY_X
            l, t = lead(s), trail(s); thick = .185 * math.exp(-(s / .20) ** 2) + .05 * (1 - s) ** 1.3 + .007; mid = .13 * s * s
            for j in range(NC + 1):
                u = .5 - .5 * math.cos(math.pi * j / NC); h = 2.6 * math.sqrt(u) * (1 - u) * .96; y = l + (t - l) * u
                if (j in (0, NC) or i in (0, NS)) and side < 0: grid[side, i, j] = grid[1, i, j]; continue
                z = mid + side * thick * h * (1.0 if side > 0 else .55)
                if side > 0: z += .030 * math.exp(-(x / .05) ** 2) * ss(.1, .3, u) * (1 - ss(.7, 1, u))      # a keel down its back
                # the rim ripples a little, like a cap's
                z += .016 * s * math.sin(s * 17 + u * 2) * ss(.55, 1, u)
                grid[side, i, j] = add((x, y, z), (1.0 if side < 0 else 0.0, 0, 0, 1), s, wing_w(x))
        for i in range(NS):
            for j in range(NC):
                f = [grid[side, i, j], grid[side, i + 1, j], grid[side, i + 1, j + 1], grid[side, i, j + 1]]
                f = [k for n, k in enumerate(f) if k not in f[:n]]
                if len(f) > 2: fs.append(f if side > 0 else f[::-1])
    def tube(path, rad, weight, glow=lambda t: 0.0, flat=1.0, n=10, under=0.0):
        rows = []; P = [Vector(p) for p in path]
        for k, p in enumerate(P):
            d = (P[min(k + 1, len(P) - 1)] - P[max(k - 1, 0)]).normalized(); a = d.cross(Vector((0, 0, 1))).normalized(); b = a.cross(d); tt = k / (len(P) - 1); r = rad(tt)
            rows.append([add(p + (a * math.cos(TAU * m / n) + b * flat * math.sin(TAU * m / n)) * r, (under, glow(tt), 0, 1), 0.0, weight(p, tt)) for m in range(n)])
        for A, B in zip(rows, rows[1:]):
            for m in range(n): fs.append([A[m], A[(m + 1) % n], B[(m + 1) % n], B[m]][::-1])
        for R, turn in ((rows[0], 1), (rows[-1], -1)): fs.append(R[::turn])
    # the tail: a whip in five pieces, swelling at every joint, and the sting on the end
    T0, T1 = .46, 1.86
    def tail_w(p, t):
        k = t * 5 - .5; i = int(max(0, min(4, math.floor(k)))); f = ss(.25, .75, k - i) if 0 <= k < 4 else float(k >= 4)
        return {"tail%d" % (i + 1): 1 - f, "tail%d" % min(5, i + 2): f} if i < 4 and f > 0 else {"tail%d" % (i + 1): 1}
    tube([(0, T0 + (T1 - T0) * i / 60, .035 - .02 * (i / 60)) for i in range(61)], lambda t: (.050 * (1 - t) ** .8 + .015) * (1 + .22 * max(0, math.cos(t * TAU * 9)) ** 3), tail_w, n=12)
    tube([(0, T1 - .05 + .34 * i / 18, .015) for i in range(19)], lambda t: .004 + .078 * math.sin(math.pi * min(1, t * 1.15) ** .8) ** .9 * (1 - t) ** .35 if t < .86 else .013 * (1 - t) / .14 + .001, lambda p, t: {"sting": 1}, glow=lambda t: 1.0 - .75 * ss(.6, .95, t), n=14)
    for k in range(3):          # three hooks round it
        a = TAU * k / 3 + .5; d = Vector((math.cos(a), 0, math.sin(a)))
        tube([Vector((0, T1 + .02, .015)) + d * (.045 + .075 * u) + Vector((0, .17 * u * u + .01, 0)) for u in [i / 7 for i in range(8)]], lambda t: .020 * (1 - t) + .002, lambda p, t: {"sting": 1}, glow=lambda t: .12, n=7)
    for sx in (1, -1):          # the two lobes before its mouth, curled in a little, and its eyes
        b = "horn_" + ("l" if sx > 0 else "r")
        tube([(sx * (.235 + .055 * math.sin(u * 2.6)), -.44 - .44 * u, .015 - .05 * u + .05 * u * u) for u in [i / 16 for i in range(17)]], lambda t: .078 * (1 - t ** 2.2) ** .6 * (.75 + .25 * math.sin(math.pi * t)) + .006, lambda p, t: {b: ss(.05, .35, t), "root": 1 - ss(.05, .35, t)}, flat=.42, n=12)
        c = Vector((sx * .262, -.455, .075)); R = .052; first = len(vs)
        for i in range(9):
            th = math.pi * i / 8
            for m in range(14): add(c + Vector((math.cos(TAU * m / 14) * math.sin(th), math.sin(TAU * m / 14) * math.sin(th), math.cos(th))) * R, (0, 0, 1, 1), 0, {"root": 1})
        for i in range(8):
            for m in range(14): fs.append([first + i * 14 + m, first + i * 14 + (m + 1) % 14, first + (i + 1) * 14 + (m + 1) % 14, first + (i + 1) * 14 + m][::-1])
    me = bpy.data.meshes.new("body"); me.from_pydata(vs, [], fs); me.materials.append(bpy.data.materials.new("RotRay")); o = bpy.data.objects.new("body", me); bpy.context.scene.collection.objects.link(o)
    u1 = me.uv_layers.new(name="UVMap"); u2 = me.uv_layers.new(name="UV2"); ca = me.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
    for l in me.loops:
        v = vs[l.vertex_index]; u1.data[l.index].uv = (v.x / 4 + .5, .5 - v.y / 4); u2.data[l.index].uv = (uv2[l.vertex_index], 0); ca.data[l.index].color = col[l.vertex_index]
    for p in me.polygons: p.use_smooth = True
    me.update()
    gr = {}
    for i, w in enumerate(wt):
        t = sum(w.values())
        for b, x in w.items():
            if x / t > .004: gr[b] = gr.get(b) or o.vertex_groups.new(name=b); gr[b].add([i], x / t, "REPLACE")
    L = (T1 - T0) / 5
    bones = [("root", None, (0, 0, 0))] + [("wing_%s%d" % (d, k + 1), "wing_%s%d" % (d, k) if k else "root", (sg * x, .05, z)) for d, sg in (("l", 1), ("r", -1)) for k, (x, z) in enumerate(((.20, .0), (.62, .03), (1.0, .08)))] \
        + [("tail%d" % (i + 1), "tail%d" % i if i else "root", (0, T0 + L * i, .03)) for i in range(5)] + [("sting", "tail5", (0, T1 - .04, .015)), ("horn_l", "root", (.235, -.46, .01)), ("horn_r", "root", (-.235, -.46, .01))]
    def flap(a, b, c, tw=0.0, sweep=0.0):   # each part up by so much (radians) on both sides
        return {"wing_l1": (tw, -a, sweep), "wing_r1": (tw, a, -sweep), "wing_l2": (tw, -b, sweep), "wing_r2": (tw, b, -sweep), "wing_l3": (tw, -c, sweep), "wing_r3": (tw, c, -sweep)}
    def tail(f, side=lambda i: 0.0): return {"tail%d" % (i + 1): (f(i), 0, side(i)) for i in range(5)}
    def run(t):      # one slow beat: it runs out from the body to the tips, and the tail trails it like a ribbon
        F = 1 / 1.6; a = S(t, F); d = flap(.10 + .34 * a, .05 + .38 * S(t, F, -.13), .06 + .46 * S(t, F, -.27), .07 * S(t, F, .25))
        d.update(tail(lambda i: .10 * S(t, F, -.15 - .13 * i) + .03, lambda i: .07 * S(t, F, .1 - .15 * i)))
        d.update({"root": (.05 * S(t, F, .25), 0, 0, 0, 0, -.06 * a), "horn_l": (.08 * S(t, F, .1), 0, .05 * a), "horn_r": (.08 * S(t, F, .1), 0, -.05 * a), "sting": (0, 0, 0, 0, 0, 0, 1)}); return d
    SHOTS = (1.05, 1.21, 1.37)
    def volley(t):   # brakes on spread wings, the tail comes up over its back like a scorpion's and aims; three jabs
        k = K(t, (0, 0), (.55, 1, "b"), (1.45, 1), (1.95, 0)); j = sum(K(t, (s - .07, 0), (s, 1, "i"), (s + .10, 0, "o")) for s in SHOTS); g = K(t, (.15, 0), (1.0, 1), (1.05, 1), (1.45, .2), (1.8, 0)); q = S(t, 11) * .02 * K(t, (.5, 0), (1.0, 1), (1.1, 0))
        d = flap(.30 * k + .05 * S(t, 1.2) + .10 * j, .22 * k + .06 * S(t, 1.2, -.12) - .06 * j, -.30 * k + .07 * S(t, 1.2, -.25) - .10 * j, -.14 * k, -.10 * k)
        arch = (.62, .66, .62, .56, .42)
        d.update(tail(lambda i: arch[i] * k * (1 - .10 * g * (1 - j)) + (.05 + .03 * i) * j + q * (i + 1) * .5))
        d.update({"root": (-.16 * k + .13 * j, 0, 0, 0, -.05 * j, .05 * k - .05 * j), "horn_l": (-.25 * k, 0, -.22 * k), "horn_r": (-.25 * k, 0, .22 * k), "sting": (-.10 * k, 0, 0, 0, 0, 0, 1 + .55 * g - .35 * j)}); return d
    def death(t):    # the wings give up and fold over it, it rolls and comes down flat, one tip twitching
        k = K(t, (0, 0), (.40, 1, "s")); f = K(t, (.40, 0), (.56, 1, "o")); q = S(t, 9) * K(t, (0, .25), (.5, .12), (.95, 0))
        d = flap(.75 * k * (1 - f) - .05 * f + q, .55 * k * (1 - f) - .03 * f, .60 * k * (1 - f) - .12 * f - q, .2 * k * (1 - f), .12 * k)
        d.update(tail(lambda i: -.20 * k * (1 - f) + .02 * f, lambda i: (.16 * k + .14 * f) * (1 if i % 2 else 1.3)))
        d.update({"root": (.5 * k * (1 - f), K(t, (0, 0), (.38, .75), (.54, .10, "o")), .5 * k, 0, 0, 0), "horn_l": (.3 * k, 0, 0), "horn_r": (.3 * k, 0, 0), "sting": (0, 0, 0, 0, 0, 0, 1 - .45 * k)}); return d
    rig([o], bones, {"run": (1.6, True, run), "volley": (2.0, False, volley), "death": (1.0, False, death)}, MON + "RotRay.glb")

ALL = {"shaman": shaman, "grub": grub, "moth": moth, "ray": ray, "puffball": puffball, "marksman": marksman}
for n in (sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else ALL): ALL[n]()
