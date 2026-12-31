"""After hero_delver.py: the pink wear along the quilting of his sleeves looked like loose chips in first person. Lighter orange instead.
Run:  blender -b -P tools/blender/delver_sleeves.py"""
import bpy, os, numpy as np
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
bpy.ops.import_scene.gltf(filepath=os.path.join(R, "models/heroes/forged/delver.glb"))
o = bpy.data.objects["delver"]; f = os.path.abspath(os.path.join(R, "textures/heroes/delver_color.webp"))
im = bpy.data.images.load(f); W, H = im.size; a = np.empty(W * H * 4, dtype=np.float32); im.pixels.foreach_get(a); a = a.reshape(H, W, 4)
uv = o.data.uv_layers.active.data; ours = np.zeros((H, W), bool)
for p in o.data.polygons:
    if abs(p.center.x) < .26: continue
    q = np.array([uv[l].uv[:] for l in p.loop_indices]) * (W, H); lo = np.floor(q.min(0)).astype(int) - 2; hi = np.ceil(q.max(0)).astype(int) + 2
    if (hi - lo).max() > 80: continue
    ours[max(0, lo[1]):hi[1], max(0, lo[0]):hi[0]] = True
r, g, b = a[..., 0], a[..., 1], a[..., 2]
pink = np.clip((b - g * .45) / (g + 1e-4) * 3, 0, 1) * (r > .42) * (r - g > .16) * ours
l = r * .5 + g * .5; new = np.stack([np.clip(l * 1.48, 0, .86), l * .55, l * .12], -1)
a[..., :3] += (new - a[..., :3]) * pink[..., None]
im.pixels.foreach_set(a.ravel()); im.update(); im.file_format = "WEBP"; im.filepath_raw = f; im.save(quality=92)
print("SLEEVES", int((pink > .1).sum()), "of", int(ours.sum()))
