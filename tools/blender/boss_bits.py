"""Builds models/enemies/boss_bits.glb: what the Warden's and the Keeper's attacks leave in the world (crystal_fx.gd).
Run:  blender -b -P tools/blender/boss_bits.py
Colour in the vertices, UV.x how much a spot glows (shaders/hero_grown.gdshader). Metres."""
import os
exec(compile(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "boss_carve.py"), encoding="utf-8").read(), "boss_carve.py", "exec"))
OUT = MODELS
DEEP, MID, PALE = (0.05, 0.12, 0.50), (0.14, 0.46, 0.98), (0.80, 0.96, 1.0)
def gem(m, at, d, h, r, seed, flat=1.0):
    col = lambda i, p: mix(mix(DEEP, MID, sstep(0, .5, p.z / h)), PALE, sstep(.55, 1.05, p.z / h) * .9)
    vs, fs = crystal(h, r, 6, seed, flat=flat); m.add(vs, fs, col, lambda i, p: .15 + .75 * sstep(.1, 1.0, p.z / h), 0, aim(at, d, seed))
def stones(m, r, n, seed, k=.16):
    q = random.Random(seed)
    for i in range(n):
        a = TAU * i / n + q.uniform(-.2, .2); s = k * q.uniform(.6, 1.2); vs, fs = rock((math.cos(a) * r * q.uniform(.8, 1.1), math.sin(a) * r * q.uniform(.8, 1.1), s * .25), (s, s * .8, s * .6), seed + i, 12, .7, .04)
        m.add(vs, fs, lambda i, p: mix((.13, .15, .23), (.36, .40, .52), sstep(0, s * .8, p.z)), 0)
def post(m):       # what a beam comes out of: 2.4 m, one tall crystal in a nest of small ones
    gem(m, (0, 0, -.25), (.03, 0, 1), 2.55, .40, 3); q = random.Random(4)
    for i in range(7): a = TAU * i / 7 + q.uniform(-.2, .2); gem(m, (math.cos(a) * .32, math.sin(a) * .32, -.2), (math.cos(a) * q.uniform(.45, .9), math.sin(a) * q.uniform(.45, .9), 1), q.uniform(.7, 1.35), q.uniform(.13, .21), 10 + i)
    stones(m, .72, 9, 30)
def spikes(m):     # 1 m round: crystals bursting out of the floor all round, leaning out
    q = random.Random(8)
    for ring, (r, n, h, l) in enumerate(((.38, 5, .80, .55), (.78, 9, .55, .95))):
        for i in range(n): a = TAU * (i + .5 * ring) / n + q.uniform(-.15, .15); gem(m, (math.cos(a) * r, math.sin(a) * r, -.08), (math.cos(a) * l, math.sin(a) * l, 1), h * q.uniform(.7, 1.2), .10 * q.uniform(.8, 1.3), 40 + i + 20 * ring)
    stones(m, .98, 11, 60, .12)
def ridge(m):      # one step of a row of blades, 1.6 m high
    q = random.Random(12)
    for i, (x, h, r, l) in enumerate(((0, 1.75, .25, .1), (-.34, 1.1, .18, -.45), (.36, 1.2, .18, .5), (-.12, .8, .14, -.2), (.6, .6, .12, .9), (-.6, .55, .12, -.9))): gem(m, (x, q.uniform(-.15, .15), -.2), (l, q.uniform(-.25, .25), 1), h, r, 70 + i)
    stones(m, .62, 7, 80, .15)
def shard(m):      # a splinter, 0.5 m, pointed at both ends
    gem(m, (0, 0, 0), (0, 0, 1), .30, .075, 90, .7); gem(m, (0, 0, .02), (0, 0, -1), .20, .073, 90, .7)
def hand(m):       # a bone hand reaching out of the ground, 1.5 m: grave light, walls of hands
    bone_ = lambda i, p: mix((.42, .36, .26), (.86, .82, .66), sstep(0, 1.3, p.z)); g = lambda i, p: .45 * sstep(.5, .0, p.z)
    for o in (.06, -.06): m.add(*rod([(o * 1.4, .0, -.3), (o, .02, .3), (o * .9, -.02, .72)], [.075, .055, .07], 7), bone_, g)
    m.add(*ball((0, -.02, .82), .15, 2, (1.15, .6, 1.0)), bone_, 0)
    for k in range(4):
        x = -.13 + .087 * k; s = (x * 3.2); l = (.9, 1.05, 1.0, .8)[k]
        m.add(*rod([(x, -.02, .88), (x + s * .10, -.0, 1.06), (x + s * .20, -.07, 1.06 + .20 * l), (x + s * .22, -.22, 1.06 + .33 * l), (x + s * .2, -.36, 1.06 + .30 * l)], [.045, .05, .04, .034, .004], 6), bone_, 0)
    m.add(*rod([(-.12, -.04, .78), (-.27, -.12, .92), (-.30, -.24, 1.05), (-.24, -.35, 1.10)], [.05, .042, .034, .004], 6), bone_, 0)
    q = random.Random(5)
    for i in range(8): a = TAU * i / 8; s = q.uniform(.08, .15); m.add(*rock((math.cos(a) * .27, math.sin(a) * .27, .02), (s, s, s * .7), i, 10), (.10, .16, .15), .12)
for f in (post, spikes, ridge, shard, hand):
    x = M(); f(x); finish(x, f.__name__, 24, 0.7, 0.3, ground=False)
export("boss_bits")
