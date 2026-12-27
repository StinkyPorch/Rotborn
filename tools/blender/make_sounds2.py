# Mixes the game's sound effects (sounds/*.ogg) from recordings (2026-12-27; the packs are CC0, see
# sounds/CREDITS.txt). Each sound is a few recordings on top of each other: the crack, the weight, the wet part.
#   blender -b -P tools/blender/make_sounds2.py -- <folder with the unpacked packs> <sounds folder> [name ...]
# A layer: "pack/file g<dB> p<pitch> d<starts at, s> l<low-pass Hz> h<high-pass Hz> n<seconds, then it fades>"
import aud, numpy as np, os, re, sys
args = sys.argv[sys.argv.index("--") + 1:]
SRC, OUT, ONLY = args[0], args[1], args[2:]
SR = 44100
PACK = {"cr": "creature", "mo": "monster", "rp": "rpg", "bf": "breakfall", "fx": "sfx2", "sl": "slime", "mu": "mud",
        "s": "sword", "c": "clash", "p": "punches", "w": "swish", "t": "thwack"}
NAME = {"bf": "bfh1_%s", "fx": "sfx100v2_%s", "s": "sword.%s", "c": "sword_clash.%s", "p": "hit%s", "w": "swish-%s", "t": "thwack-%s", "mo": "monster-%s"}
FILES = {}
for k, d in PACK.items():
    for root, _, fs in os.walk(os.path.join(SRC, d)):
        for f in fs:
            if not f.startswith("._"):
                FILES[(k, re.sub(r"(\.mp3)?\.(ogg|wav|flac|mp3)$", "", f))] = os.path.join(root, f)
_got = {}
def clip(ref):
    if ref not in _got:
        k, n = ref.split("/")
        s = aud.Sound(FILES[(k, NAME.get(k, "%s") % n)])
        x = s.data().astype(np.float64)
        x = x.mean(axis=1) if x.ndim > 1 else x
        on = np.argmax(np.abs(x) > np.abs(x).max() * 0.06)
        x = x[max(0, on - int(s.specs[0] * 0.003)):]
        _got[ref] = (x / np.abs(x).max(), s.specs[0])
    return _got[ref]

def filt(x, lo=None, hi=None):
    n = len(x) + 2048
    F = np.fft.rfft(x, n)
    f = np.fft.rfftfreq(n, 1 / SR)
    if lo: F = F / np.sqrt(1 + (f / lo) ** 4)
    if hi: F = F * (f / hi) ** 2 / np.sqrt(1 + (f / hi) ** 4)
    return np.fft.irfft(F, n)[:len(x)]

def layer(text):
    p = text.split()
    o = {q[0]: float(q[1:]) for q in p[1:]}
    x, sr = clip(p[0])
    step = sr / SR * o.get("p", 1.0)
    if step > 1.0:   # (nothing folds back)
        F = np.fft.rfft(x); F[int(len(F) / step):] = 0; x = np.fft.irfft(F, len(x))
    x = np.interp(np.arange(0, len(x) - 1, step), np.arange(len(x)), x)
    if "n" in o:
        n = int(o["n"] * SR); x = x[:n + int(n * 0.5)].copy()
        if len(x) > n: x[n:] *= np.linspace(1, 0, len(x) - n) ** 2
    x = filt(x, o.get("l"), o.get("h"))
    e = np.convolve(x ** 2, np.ones(1764) / 1764, "same").max() ** 0.5
    return x / e * 10 ** (o.get("g", 0.0) / 20), int(o.get("d", 0.0) * SR)

def cave(x, wet, secs):
    if wet <= 0: return x
    r = np.random.RandomState(3)
    n = int(secs * SR)
    ir = r.randn(n) * np.exp(-np.arange(n) / SR * 6.9 / secs)
    ir[:int(0.012 * SR)] = 0
    ir = filt(ir, 3200, 180)
    ir /= np.sqrt((ir ** 2).sum())
    m = len(x) + n
    return np.concatenate([x, np.zeros(n)]) + wet * np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m)

def mix(layers, wet, secs, db):
    ls = [layer(t) for t in layers]
    y = np.zeros(max(len(x) + d for x, d in ls))
    for x, d in ls: y[d:d + len(x)] += x
    y = cave(y, wet, secs)
    w = filt(y, None, 150)   # (as loud as small speakers make it)
    e = np.convolve(w ** 2, np.ones(2646) / 2646, "same").max() ** 0.5   # loudest 60 ms
    y *= 10 ** (db / 20) / e
    y = np.tanh(y * 0.9) / 0.9 if np.abs(y).max() > 0.9 else y          # (peaks rounded off, not cut)
    y *= min(1.0, 0.97 / np.abs(y).max())
    k = np.nonzero(np.abs(y) > 0.0015)[0][-1] + 1
    y = y[:k]; f = min(len(y) // 4, int(0.03 * SR)); y[-f:] *= np.linspace(1, 0, f)
    y[:32] *= np.linspace(0, 1, 32)
    return y

def deaths(voice, wet, body, g=0, l=5000, pitch=1.0):
    return [["%s g%g p%g l%d" % (v, g, pitch * q, l), "%s g-4 d%g" % (w, 0.02), "%s g-5 d%g p%g l900" % (b, 0.0, 1.0), "%s g-9 d0.3 l1500" % b] for v, w, b, q in zip(voice, wet, body, [1, .94, 1.05, .9, 1.1, .97])]

# name: [loudness dB, how much cave, how long it rings, [takes]]
R = {
 # ---- your weapons ----
 "bow": [-17, .12, .5, [["t/02 g0 p1.3 h120 n0.12", "w/%d g-2 p0.9 d0.01" % a, "rp/wood_02 g-7 p%g h300" % b] for a, b in [(1, 1.5), (4, 1.35), (8, 1.65)]]],
 "throw": [-18, .1, .4, [["w/%d g0 p1.25" % a, "rp/blade_0%d g-10 p1.2 n0.15" % b] for a, b in [(10, 1), (11, 2), (12, 3), (4, 1)]]],
 "swing_sword": [-17, .15, .5, [["fx/air_03 g0 p%g l2600 h250" % q, "w/%d g-1 p0.7 h140" % a, "w/%d g-5 p0.95 d0.03 h140" % b, "s/%d g-14 p0.8 h1500 n0.3" % c] for a, b, c, q in [(3, 9, 5, .75), (7, 3, 7, .7), (9, 8, 4, .8)]]],
 "swing_scythe": [-17, .2, .6, [["fx/air_03 g0 p%g l1900 h200" % q, "fx/air_03 g-5 p0.7 l2600 h250 d0.12", "w/%d g-1 p0.6 h120" % a, "w/%d g-4 p0.65 d0.08 h120" % b, "s/%d g-15 p0.6 h1200 n0.4" % c] for a, b, c, q in [(9, 3, 2, .5), (7, 9, 8, .45), (3, 6, 6, .55)]]],
 "swing_hammer": [-13, .3, .8, [["p/%d g0 p0.8 l2500" % a, "bf/%s g-5 p0.75" % b, "fx/stones_0%d g-9 p0.7 d0.02" % c, "bf/metal_hit_05 g-6 p0.7"] for a, b, c in [(21, "hit_07", 1), (35, "hit_02", 2), (33, "rock_falling_01", 1)]]],
 "cast_star": [-19, .35, .8, [["fx/glass_0%d g0 p%g n0.25" % (a, q), "w/10 g-3 p1.2", "rp/item_gem_01 g-6 p%g" % (q * 1.5)] for a, q in [(1, 1.0), (6, .9), (4, .8)]]],
 "cast_orb": [-19, .3, .7, [["rp/spell_01 g0 p%g l2500" % q, "sl/bubble_0%d g-4 p1.2" % b] for q, b in [(1.3, 1), (1.45, 2)]]],
 # ---- what they do to a body ----
 "hit": [-17, .06, .35, [["p/%s g0 p1.15 h70" % a, "mu/mud_%s g-3 p1.1" % b, "t/%s g-6" % c] for a, b, c in [("30", "08", "05"), ("32", "11", "07"), ("29", "13", "06"), ("36", "10", "10"), ("23", "12", "05")]]],
 "hit_arrow": [-17, .06, .35, [["t/%s g0 p1.2 n0.14" % a, "mu/mud_%s g-3 p1.4 n0.18" % b, "bf/wood_hit_0%d g-6 p1.5 n0.1" % c] for a, b, c in [("02", "24", 1), ("06", "11", 2), ("07", "10", 3), ("02", "22", 2)]]],
 "hit_blade": [-17, .06, .35, [["rp/blade_0%d g-3 p%g n0.2 l9000" % (a, q), "mu/mud_%s g0 p1.2 n0.2" % b, "t/06 g-3 p1.2 n0.12"] for a, q, b in [(1, .9, "08"), (2, .85, "12"), (3, .95, "10"), (1, .75, "16")]]],
 "hit_cleave": [-15, .1, .45, [["s/%d g-7 p0.75 l7000 n0.28" % a, "p/%d g0 l3000" % b, "mu/mud_%s g-1 p0.85" % c, "bf/wood_breaking_0%d g-9 p0.8" % d] for a, b, c, d in [(7, 37, "02", 1), (4, 36, "18", 4), (5, 35, "19", 1), (8, 24, "12", 4)]]],
 "hit_hammer": [-15, .15, .5, [["p/%d g0 p0.85 l2500" % a, "bf/%s g-4 p0.8" % b, "mu/mud_%s g-4 p0.75" % c] for a, b, c in [(21, "wood_hit_02", "18"), (22, "wood_hit_03", "20"), (19, "hit_08", "03")]]],
 "hit_scythe": [-16, .1, .45, [["rp/blade_0%d g-4 p0.65 n0.3" % a, "mu/mud_%s g0 p0.95" % b, "p/%d g-3 l2000" % c] for a, b, c in [(1, "09", 31), (2, "16", 25), (3, "02", 32)]]],
 "hit_magic": [-18, .2, .6, [["fx/glass_0%d g-5 p%g n0.15" % (a, q), "sl/slime_%s g0 p1.2" % b, "t/05 g-2 p1.2", "rp/spell_01 g-6 p1.7 n0.2"] for a, q, b in [(4, .7, "04"), (1, .8, "16"), (6, .65, "15")]]],
 "hit_stone": [-15, .15, .5, [["bf/rock_hit_01 g-2 p0.8", "fx/stones_0%d g-3 p%g" % (a, q), "p/%d g0 l1500" % b, "fx/glass_04 g-12 p0.6"] for a, q, b in [(1, .8, 21), (2, .75, 22), (1, .65, 19)]]],
 "crit": [-14, .15, .5, [["s/%d g-6 p1.1 n0.2" % a, "p/%d g0 p1.1" % b, "bf/wood_breaking_0%d g-4 p1.1" % c, "mu/mud_%s g-3" % d] for a, b, c, d in [(5, 37, 1, "08"), (7, 35, 2, "11"), (4, 21, 4, "18")]]],
 "thud": [-13, .3, .7, [["p/%d g0 p0.7 l1500" % a, "bf/%s g-3 p0.7" % b, "fx/stones_0%d g-10 p0.6 d0.03" % c] for a, b, c in [(19, "hit_02", 1), (34, "hit_07", 2), (22, "wood_hit_02", 1)]]],
 "slab": [-14, .25, .6, [["fx/wood_hit_0%d g0 p0.8" % a, "p/%d g-2 p0.9 l2500" % b, "bf/rock_falling_0%d g-8 p0.8" % c] for a, b, c in [(1, 23, 4), (2, 30, 1), (3, 17, 8)]]],
 # ---- how they die ----
 "die_grunt": [-14, .2, .6, deaths(["cr/monster_06", "cr/troll_02", "cr/grunt_01", "mo/8", "cr/monster_03", "mo/10"], ["mu/mud_02", "mu/mud_18", "mu/mud_19", "mu/mud_12", "mu/mud_20", "mu/mud_08"], ["p/19", "p/33", "p/25", "p/37", "p/22", "p/36"], 0, 3500, .9)],
 "die_hound": [-15, .2, .6, deaths(["cr/hurt_01", "cr/hurt_03", "cr/barking_02", "cr/hurt_02"], ["mu/mud_08", "mu/mud_12", "mu/mud_11", "mu/mud_13"], ["p/30", "p/32", "p/26", "p/23"], 0, 5000, .8)],
 "die_toad": [-15, .2, .6, deaths(["cr/burp_01", "cr/burp_02", "cr/misc_05", "cr/cough_03"], ["sl/slime_04", "sl/slime_09", "sl/slime_15", "sl/slime_16"], ["p/25", "p/31", "p/32", "p/23"], 0, 4000, .85)],
 "die_puff": [-13, .3, .8, [["fx/air_0%d g-4 p0.8 l5000 n0.5" % a, "sl/%s g0 p0.7" % b, "p/%d g-1 p0.8 l1800" % c, "mu/mud_%s g-2 p0.7" % d] for a, b, c, d in [(2, "splash_04", 21, "19"), (1, "slime_10", 35, "02"), (2, "splash_10", 33, "18")]]],
 "die_bug": [-17, .15, .5, [["cr/%s g-1 p0.8" % a, "mu/mud_%s g0 p1.3" % b, "bf/wood_breaking_0%d g-6 p1.4" % c, "t/06 g-6"] for a, b, c in [("bug_04", "08", 1), ("bug_03", "10", 2), ("alien_01", "11", 4)]]],
 "die_grub": [-14, .25, .6, deaths(["rp/creature_monster_03", "cr/misc_09", "rp/creature_die_01"], ["sl/slime_09", "mu/mud_17", "sl/slime_15"], ["p/22", "p/33", "p/19"], 0, 3500, .9)],
 "die_man": [-15, .2, .7, deaths(["cr/grunt_04", "cr/grunt_05", "cr/hurt_05", "cr/ooh"], ["mu/mud_12", "mu/mud_18", "mu/mud_08", "mu/mud_13"], ["p/25", "p/36", "p/31", "p/32"], 0, 3500, .8)],
 "die_big": [-11, .45, 1.4, [["cr/monster_0%d g0 p0.7 l3000" % a, "mo/8 g-3 p0.6 d0.12 l2500", "p/%d g-1 p0.7 d0.75" % b, "bf/hit_02 g-3 p0.6 d0.76", "mu/mud_19 g-5 p0.7 d0.02", "fx/stones_02 g-10 p0.6 d0.8"] for a, b in [(7, 21), (4, 35)]]],
 "boss_die": [-9, .6, 2.6, [["cr/monster_04 g0 p0.55 l2500", "rp/creature_roar_03 g-1 p0.5 d0.1 l3000", "cr/scream_02 g-9 p0.45 d0.25 l2500", "fx/thunder_01 g-3 p0.7 d1.1 n2", "p/21 g1 p0.55 d1.25", "p/35 g0 p0.6 d1.55", "bf/rock_breaking_01 g-7 p0.6 d1.3", "bf/falling_04 g-8 p0.6 d1.5"]]],
 # ---- voices ----
 "growl": [-14, .3, .9, [["%s g0 p%g l3000" % (a, q), "rp/creature_monster_04 g-6 p0.8 l2000", "cr/breath g-12 p0.6"] for a, q in [("mo/8", .8), ("cr/monster_07", .95), ("mo/6", .62), ("cr/roar_02", .85)]]],
 "howl_long": [-13, .7, 2.0, [["cr/howl g0 p%g l3500" % q, "cr/howl g-7 p%g d0.12 l2500" % (q * .75), "cr/ooh g-8 p%g d0.05" % (q * .9)] for q in (.55, .62, .5)]],
 "screech": [-15, .4, 1.1, [["%s g0 p%g l6500" % (a, q), "cr/alien_03 g-7 p0.7"] for a, q in [("cr/scream_01", .85), ("cr/scream_02", .95), ("cr/alien_02", .7)]]],
 "roar": [-11, .5, 1.6, [["%s g0 p%g l4000" % (a, q), "%s g-3 p0.6 d0.04 l2500" % b, "cr/monster_04 g-4 p0.8"] for a, b, q in [("rp/creature_roar_03", "mo/6", .75), ("rp/creature_roar_02", "cr/roar_02", .7), ("cr/monster_06", "mo/8", .65)]]],
 "roar_deep": [-10, .6, 2.4, [["rp/creature_roar_0%d g0 p%g l2500" % (a, q), "cr/monster_04 g-1 p0.5 d0.05", "fx/thunder_01 g-6 p0.6 n1.6", "mo/6 g-7 p0.42 l1500"] for a, q in [(3, .48), (2, .45)]]],
 "roar_beast": [-12, .45, 1.4, [["mo/%d g0 p%g l5000" % (a, q), "rp/creature_roar_02 g-3 p0.9", "cr/barking_02 g-9 p0.5"] for a, q in [(9, .6), (7, .55), (4, .6)]]],
 "hurt": [-14, .1, .4, [["cr/%s g-2 p%g l4500" % (a, q), "p/%s g0 p1.0" % b, "rp/chain_02 g-12 p0.8 n0.12"] for a, q, b in [("hurt_04", .9, "25"), ("hurt_05", .85, "32"), ("grunt_02", .95, "31"), ("cough_02", .8, "36")]]],
 # ---- blows and magic of theirs ----
 "spit": [-15, .2, .6, [["cr/spit_0%d g0 p%g" % (a, q), "sl/slime_%s g-2 p0.9" % b, "w/3 g-5 p0.8"] for a, q, b in [(1, .8, "04"), (2, .85, "09"), (3, .7, "16")]]],
 "spit_small": [-17, .15, .5, [["cr/spit_03 g0 p%g" % q, "sl/bubble_02 g-4 p%g" % (q * 1.2), "w/10 g-5"] for q in (1.1, 1.25)]],
 "cast": [-14, .4, 1.1, [["rp/spell_01 g0 p%g l3000" % q, "rp/spell_fire_0%d g-3 p0.7 l3500" % a, "w/9 g-4 p0.5", "p/28 g-4 p0.8 l900"] for q, a in [(.7, 7), (.62, 5)]]],
 "boom": [-11, .5, 1.6, [["p/%d g0 p0.6 l1800" % a, "fx/thunder_01 g-5 p0.8 n0.9", "rp/spell_fire_05 g-5 p0.6", "bf/%s g-6 p0.6" % b] for a, b in [(21, "hit_07"), (34, "hit_02")]]],
 "quake": [-10, .5, 1.8, [["p/%d g0 p0.5 l1200" % a, "fx/thunder_01 g-2 p%g n1.4" % q, "bf/rock_breaking_0%d g-6 p0.55 d0.05" % b, "bf/rock_falling_03 g-9 p0.6 d0.25", "fx/stones_03 g-11 p0.6 d0.4"] for a, b, q in [(21, 1, .6), (35, 2, .7)]]],
 "slam_big": [-11, .45, 1.3, [["p/%d g0 p0.65 l2000" % a, "bf/%s g-3 p0.65" % b, "bf/rock_breaking_0%d g-6 p0.7" % c, "fx/metal_hit_01 g-10 p0.6"] for a, b, c in [(35, "hit_02", 2), (33, "hit_07", 1)]]],
 # ---- moving ----
 "whoosh": [-17, .15, .5, [["fx/air_03 g0 p%g l2200 h200" % q, "w/%d g-1 p0.6 h120" % a, "w/%d g-4 p0.7 d0.05 h120" % b] for a, b, q in [(9, 3, .55), (7, 8, .5), (3, 6, .6)]]],
 "swish": [-18, .1, .4, [["fx/air_03 g0 p%g l3500 h300" % q, "w/%d g-1 p0.9 h150" % a, "w/%d g-5 p1.0 d0.02 h150" % b] for a, b, q in [(7, 9, .95), (3, 8, .85), (6, 4, 1.05)]]],
 "drag": [-13, .35, .9, [["rp/stones_02 g-3 p0.6 l3000", "w/9 g0 p0.35", "rp/item_stone_01 g-2 p%g" % q] for q in (.6, .7)]],
 "jump": [-18, .08, .4, [["w/%d g0 p0.7" % a, "fx/footstep_0%d g-4 p0.9" % b, "rp/book_04 g-8 p1.3 n0.15"] for a, b in [(1, 1), (6, 2), (8, 1)]]],
 "land": [-16, .15, .5, [["fx/footstep_wood_0%d g0 p0.7" % a, "p/28 g-3 p0.9 l900", "fx/stones_0%d g-9 p0.8" % b] for a, b in [(1, 1), (3, 2)]]],
 "blink": [-17, .45, 1.0, [["fx/glass_02 g-4 p1.2 n0.3", "w/9 g0 p0.6", "rp/spell_02 g-4 p1.1", "fx/air_03 g-6 p1.4"]]],
 # ---- good things ----
 "coin": [-18, .06, .35, [["rp/item_coins_0%d g0 p%g n0.3" % (a, q), "rp/metal_03 g-9 p1.6 n0.08"] for a, q in [(1, 1.05), (3, 1.0), (1, 1.2), (3, 1.12)]]],
 "xp": [-21, .3, .7, [["rp/item_gem_01 g0 p%g" % q, "fx/glass_04 g-6 p%g n0.12" % q] for q in (1.0, 1.06, 1.12)]],
 "powerup": [-15, .4, 1.0, [["sl/bubble_03 g-3 p0.9", "fx/glass_05 g-5 p0.75 d0.1", "rp/spell_02 g-4 p0.8", "rp/item_gem_01 g-4 p0.75 d0.12", "rp/item_gem_01 g-4 p1.0 d0.2", "rp/item_gem_01 g-4 p1.125 d0.28"]]],
 "levelup": [-14, .55, 1.6, [["rp/item_gem_01 g-3 p%g d%g" % (q, d) for q, d in [(.75, 0), (1.0, .09), (1.125, .18), (1.5, .27)]] + ["fx/glass_05 g-6 p0.7 d0.27", "p/28 g-1 p0.9 l1200", "w/9 g-5 p0.4", "fx/items_02 g-12 p0.8 d0.2"]]],
 "gift": [-14, .4, 1.1, [["fx/door_03 g-1 p0.9", "rp/chain_01 g-12 p0.8", "rp/item_coins_02 g-4 d0.22", "rp/item_gem_01 g-5 p1.0 d0.3", "rp/item_gem_01 g-5 p1.25 d0.4", "fx/glass_05 g-9 p0.8 d0.35"]]],
 "pick": [-16, .25, .7, [["fx/wood_hit_02 g0 p1.1 n0.12", "rp/item_gem_01 g-4 p0.75 d0.03", "rp/item_gem_01 g-6 p1.125 d0.1", "rp/book_01 g-12 p1.2 n0.2"]]],
 "mega": [-11, .6, 1.9, [["p/35 g0 p0.75 l2500", "rp/spell_01 g-3 p0.55", "fx/glass_05 g-8 p0.55 d0.05", "w/9 g-3 p0.35", "rp/item_gem_01 g-6 p0.5 d0.06", "rp/item_gem_01 g-7 p0.75 d0.14", "bf/metal_hit_02 g-10 p0.6"]]],
 "tick": [-18, .1, .4, [["fx/wood_hit_03 g0 p1.4 n0.08", "rp/wood_02 g-4 p1.2"]]],
 "heart": [-15, .05, .4, [["p/30 g0 p0.8 l420 n0.14", "p/30 g-3 p0.72 l380 n0.16 d0.2"]]],
 # ---- menus: wood, leather and a little stone ----
 "ui_move": [-27, 0, .1, [["fx/switch_02 g0 p%g l5000" % q] for q in (1.0, 1.08)]],
 "ui_press": [-20, .08, .3, [["fx/wood_hit_02 g0 p1.35 n0.08", "rp/wood_01 g-5 l6000"]]],
 "ui_back": [-22, .08, .3, [["fx/wood_hit_01 g0 p1.1 n0.08", "rp/wood_02 g-5 p0.8"]]],
 "ui_open": [-20, .1, .4, [["rp/book_01 g0 p0.95 n0.3 l6000", "fx/wood_hit_02 g-3 p0.9 n0.1"]]],
 "ui_no": [-19, .05, .3, [["bf/wood_hit_01 g0 p0.75", "rp/lock_01 g-8 p0.8"]]],
}
for name, (db, wet, secs, takes) in R.items():
    if ONLY and name not in ONLY: continue
    for i, t in enumerate(takes):
        y = mix(t, wet, secs, db).astype(np.float32)
        path = os.path.join(OUT, name + ("_%d" % (i + 1) if len(takes) > 1 else "") + ".ogg")
        aud.Sound.buffer(y.reshape(-1, 1), SR).write(path, SR, aud.CHANNELS_MONO, aud.FORMAT_FLOAT32, aud.CONTAINER_OGG, aud.CODEC_VORBIS, 112000)
        F = np.abs(np.fft.rfft(y)) ** 2; c = np.cumsum(F)
        print("SND %-16s %.2f s  peak %.2f  middle %d Hz" % (os.path.basename(path), len(y) / SR, np.abs(y).max(), np.fft.rfftfreq(len(y), 1 / SR)[np.searchsorted(c, c[-1] / 2)]))
