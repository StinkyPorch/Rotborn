# The altar tower -> models/altar/Altar.glb.
# Parts named ruin_* are repainted by the caverns' mossy stone shader (scenery.gd _texture_rock).
import sys, os, math, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from b_lib import *
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "models", "altar")
os.makedirs(OUT, exist_ok=True)
K = Kit()
ST = (.56, .52, .46); SD = (.43, .40, .36); SL = (.66, .62, .54); DK = (.09, .08, .075); BONE = (.82, .77, .64); WAX = (.86, .8, .62)
OB = (.42, .375, .375); OD = (.29, .26, .265); OL = (.55, .49, .47); IR = (.50, .46, .455); ID = (.32, .295, .295); RU = (.56, .34, .22); BRK = (.54, .29, .21); BZ = (.8, .55, .25)

# caverns: the watchtower (plinth + shaft + bands + top, r 3.5 at the foot, 14.4 high). Repainted by ruin.gdshader
m = M(K, "ruin_tower")
G = (.5, .47, .42)
m.cyl(3.5, 3.25, .8, (0, 0, .4), G, n=8, bevel=.1, spin=math.pi / 8); m.cyl(2.95, 2.75, .5, (0, 0, 1.02), G, n=8, bevel=.08, spin=math.pi / 8)
m.cyl(2.62, 2.12, 13.0, (0, 0, 7.3), G, n=8, bevel=0, spin=math.pi / 8)
rad = lambda y: 2.7 + (2.2 - 2.7) * max(0, min(1, (y - .8) / 13.0))
for i in range(8):   # quoins up the corners
    a = i * math.tau / 8 + math.pi / 8; z = 1.25; k = 0
    while z < 13.0:
        w = .62 if k % 2 else .44; m.box((w, .34, .52), (math.cos(a) * (rad(z) - .17), math.sin(a) * (rad(z) - .17), z + .27), G, bevel=.05, chip=.03, rot=(0, 0, a + math.pi / 2)); z += .56; k += 1
for y in (4.0, 8.5, 12.6): m.cyl(rad(y) + .2, rad(y) + .2, .2, (0, 0, y), G, n=8, bevel=.06, spin=math.pi / 8); m.cyl(rad(y) + .1, rad(y) + .1, .4, (0, 0, y - .02), G, n=8, bevel=.05, spin=math.pi / 8)
for i in range(16):   # corbels and broken battlements
    a = i * math.tau / 16; m.box((.26, .5, .4), (math.cos(a) * 2.3, math.sin(a) * 2.3, 13.3), G, bevel=.05, rot=(0, 0, a + math.pi / 2), top=(1, 1.3))
m.cyl(2.35, 2.62, .5, (0, 0, 13.75), G, n=8, bevel=.07, spin=math.pi / 8)
for i in range(8):
    if i in (2, 5): continue
    a = i * math.tau / 8; m.box((1.0, .32, m.r.uniform(.35, .8)), (math.cos(a) * 2.3, math.sin(a) * 2.3, 14.2), G, bevel=.06, chip=.05, rot=(0, 0, a + math.pi / 2))
for k in range(3):   # frames round the glowing slits (Godot angle a -> Blender -a)
    a = -(math.pi / 2 + k * math.tau / 3); y = 5.5 + k * 2.2; r = rad(y) + .02
    for s in (-1, 1): m.box((.16, .3, 1.35), (math.cos(a) * r - math.sin(a) * s * .26, math.sin(a) * r + math.cos(a) * s * .26, y), G, bevel=.04, rot=(0, 0, a + math.pi / 2))
    for z in (-.72, .72): m.box((.74, .36, .18), (math.cos(a) * r, math.sin(a) * r, y + z), G, bevel=.04, rot=(0, 0, a + math.pi / 2))
for s in (-1, 1): m.box((.42, .6, 2.7), (s * .98, -2.68, 2.1), G, bevel=.06, chip=.02)   # door surround
for i in range(7): a = math.pi * (i + .5) / 7; m.box((.44, .62, .36), (math.cos(a) * .98, -2.66, 3.42 + math.sin(a) * .6), G, bevel=.05, rot=(0, math.pi / 2 - a, 0))
m.box((2.6, .9, .24), (0, -3.1, .84), G, bevel=.05); m.box((2.2, .8, .2), (0, -3.6, .3), G, bevel=.05)
m.done(ao=.2)
m = M(K, "great_cap")   # the lantern mushroom's cap, 2 x 2 x 2 (stretched to 8.8 x 4 x 8.8), lit gills under it
m.lathe([(.93, -.13), (1.0, -.1), (.99, .06), (.9, .34), (.72, .62), (.46, .85), (.2, .97), (0, 1.0)], (0, 0, 0), (1, 1, 1), n=28, tone=0)
m.done(ao=0, grime=.5, floor=False)
m = M(K, "gills")   # r 1, flat
for i in range(44):
    a = i * math.tau / 44; m.box((.74, .012, 1.0), (math.cos(a) * .58, math.sin(a) * .58, 0), (1, 1, 1), GLOW, bevel=0, rot=(0, 0, a), tone=.15)
m.cyl(.94, .94, .1, (0, 0, .46), (.75, .75, .75), n=28, mat=GLOW, bevel=0)
m.done(floor=False)

K.export(os.path.join(OUT, "Altar.glb"))
