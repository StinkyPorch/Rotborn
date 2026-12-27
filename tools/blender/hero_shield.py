# Bulwark's shield (2026-12-26): the old one was dark wood that read as a black disc. Blue iron with a steel
# rim, a gold boss and the same cracks of quake light as the hammer. Same size and grip as Shield_Round.
#   blender -b -P tools/blender/hero_shield.py   ->  models/items/Shield.glb   (item_kit.gd)
import os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from c_lib import *
K = Kit(); R90 = math.pi / 2; F = (R90, 0, 0)   # built lying down, then its face turned to -Y (the front)
STEEL, DARK, C = (.66, .71, .80), (.30, .32, .38), (.40, .78, 1.0)
BLUE, BLUE2 = (.10, .24, .62), (.07, .16, .44)
def at(x, z, y): return (x, -y, z)   # y: how far in front
m = I(K, "w_shield")
m.lathe([(0, -.02), (.80, -.06), (.93, -.08), (.93, -.02), (.70, .07), (.38, .125), (0, .15)], (0, 0, 0), BLUE, n=24, rot=F, mat=MATTE)
m.ring(.935, .068, (0, -.0, 0), STEEL, n=24, k=6, rot=F, mat=SHINY); m.ring(.50, .030, (0, -.125, 0), STEEL, n=20, k=5, rot=F, mat=SHINY)
for k in range(4):   # four broad bands of darker blue, edged in steel
    a = k * R90 + R90 / 2; d = Vector((math.cos(a), math.sin(a))); q = Vector((-d.y, d.x))
    for s in (-1, 1): m.tube([at(*(d * .50 + q * s * .085), .115), at(*(d * .72 + q * s * .11), .082), at(*(d * .90 + q * s * .13), .02)], .022, STEEL, n=5, mat=SHINY)
    m.tube([at(*(d * .50), .10), at(*(d * .70), .072), at(*(d * .90), .01)], .075, BLUE2, n=6, mat=MATTE, taper=1.35)
for k in range(12):
    a = k * math.tau / 12; m.blob(.046, at(math.cos(a) * .935, math.sin(a) * .935, .062), GOLD, sub=1, mat=SHINY)
m.lathe([(.27, .09), (.27, .15), (.21, .20), (.12, .245), (0, .26)], (0, 0, 0), GOLD, n=12, rot=F, mat=SHINY); m.ring(.27, .035, (0, -.12, 0), DARK, n=14, k=5, rot=F, mat=SHINY)
m.gem(.10, .05, .09, (0, -.245, 0), C, n=6, rot=F)
for a, L in ((.5, 3), (1.95, 3), (3.5, 3), (5.2, 3)):   # light in the cracks round the boss
    p = [(r, a + b) for r, b in ((.29, 0), (.40, .16), (.47, -.02), (.60, .14), (.74, .05))]
    m.tube([at(math.cos(b) * r, math.sin(b) * r, .165 - r * .115) for r, b in p], .021, C, n=4, mat=GLOW, taper=.35)
for s in (-1, 1): m.box((.12, .10, .62), (s * .30, .09, 0), (.36, .22, .14), mat=MATTE, bevel=.03)   # the straps behind
m.fin(ao=.35, ao_dist=.3)
K.export(os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../models/items/Shield.glb"))
