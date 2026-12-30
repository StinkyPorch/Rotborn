extends "res://boss_motion.gd"
## The Crystal Warden (2026-12-26). He walks on feet that stay where they are put: each is lifted, carried and set down,
## the legs reach for it, and hips, chest and arms take the weight. Seven loose crystals hang in a fan behind him
## and close to a wheel when he gathers light; two plates over his heart open when he spends it.
## One arm is a lance, the other a fist behind a door of stone.

const FOOT := Vector3(0.74, 0.30, -0.04)   # where the left ankle stands
const LIFT := 0.42

var _feet: Array = []          # each: {at, yaw, from, to, yaw0, u, secs}  (world)
var _drop := 0.0               # the body dips as a foot lands
var _drop_v := 0.0
var _lean := 0.0
var _spin := 0.0
var _wheel := 0.0
var _fan: PackedInt32Array
var _fan_v: PackedVector3Array
var _fell: PackedVector3Array  # where they were when they fell

func _file() -> String: return "res://models/enemies/crystal_warden.glb"
func _name() -> String: return "crystal_warden"

const OPEN := {"door_l": [0, 62, 0], "door_r": [0, -62, 0]}
const REST_UP := {"visor": [-10, 0, 0]}

func _clips() -> Dictionary:
	return {
	# the lance comes round from far behind and goes on past him
	"swing_r": {"keys": [["w", 0.0, {}],
		["w", 0.62, {"hips": [0, -22, 0], "spine": [-4, -18, 4], "chest": [-6, -34, 8], "clav_r": [0, -18, -8], "arm_r": [14, -38, -72], "fore_r": [-38, 0, 0], "hand_r": [-12, 0, 0], "arm_l": [-38, 22, 14], "fore_l": [-52, 0, 0], "head": [0, 30, 0], "@hips": [-0.18, -0.10, -0.12]}, "out"],
		["w", 0.80, {"hips": [0, -26, 0], "spine": [-6, -20, 5], "chest": [-8, -38, 9], "clav_r": [0, -22, -10], "arm_r": [18, -46, -78], "fore_r": [-46, 0, 0], "hand_r": [-16, 0, 0], "arm_l": [-42, 26, 16], "fore_l": [-56, 0, 0], "head": [0, 34, 0], "@hips": [-0.22, -0.14, -0.16]}],
		["e", 0.02, {"hips": [4, 20, 0], "spine": [8, 16, -4], "chest": [12, 34, -8], "clav_r": [0, 14, 0], "arm_r": [-8, 58, -66], "fore_r": [-6, 0, 0], "hand_r": [0, 0, 0], "arm_l": [24, -10, 26], "fore_l": [-30, 0, 0], "head": [4, -24, 0], "@hips": [0.16, -0.24, 0.30]}, "in"],
		["e", 0.16, {"hips": [4, 28, 0], "spine": [8, 22, -5], "chest": [12, 44, -9], "clav_r": [0, 20, 0], "arm_r": [-10, 84, -58], "fore_r": [-22, 0, 0], "hand_r": [6, 0, 0], "arm_l": [30, -12, 30], "fore_l": [-30, 0, 0], "head": [4, -30, 0], "@hips": [0.20, -0.22, 0.30]}, "out"],
		["e", 0.62, {}]], "cues": [["w", 0.80, "whoosh"], ["e", 0.03, "sweep"]]},
	# the fist, up over his shoulder and down
	"swing_l": {"keys": [["w", 0.0, {}],
		["w", 0.60, {"hips": [-4, 16, 0], "spine": [-10, 10, -6], "chest": [-16, 20, -10], "clav_l": [-14, 0, 10], "arm_l": [-138, 0, 22], "fore_l": [-58, 0, 0], "hand_l": [-14, 0, 0], "arm_r": [26, 0, -20], "fore_r": [-30, 0, 0], "head": [10, -14, 0], "@hips": [0.16, 0.05, -0.18]}, "out"],
		["w", 0.80, {"hips": [-5, 18, 0], "spine": [-12, 11, -6], "chest": [-19, 22, -10], "clav_l": [-16, 0, 12], "arm_l": [-148, 0, 24], "fore_l": [-66, 0, 0], "hand_l": [-18, 0, 0], "arm_r": [30, 0, -22], "fore_r": [-34, 0, 0], "head": [12, -16, 0], "@hips": [0.18, 0.08, -0.22]}],
		["e", 0.0, {"hips": [12, -12, 0], "spine": [18, -10, 4], "chest": [26, -20, 8], "clav_l": [8, 0, 0], "arm_l": [-56, 0, -6], "fore_l": [-8, 0, 0], "hand_l": [8, 0, 0], "arm_r": [34, 0, -30], "fore_r": [-20, 0, 0], "head": [-24, 10, 0], "@hips": [-0.10, -0.62, 0.38]}, "in"],
		["e", 0.22, {"hips": [12, -12, 0], "spine": [16, -10, 4], "chest": [24, -20, 8], "clav_l": [8, 0, 0], "arm_l": [-50, 0, -6], "fore_l": [-10, 0, 0], "hand_l": [8, 0, 0], "arm_r": [30, 0, -28], "fore_r": [-22, 0, 0], "head": [-22, 10, 0], "@hips": [-0.10, -0.56, 0.36]}],
		["e", 0.75, {}]], "cues": [["w", 0.80, "whoosh"], ["e", 0.0, "slam_l"]]},
	"swing_both": {"keys": [["w", 0.0, {}],
		["w", 0.25, {"spine": [8, 0, 0], "chest": [14, 0, 0], "arm_l": [10, 0, 16], "arm_r": [10, 0, -16], "@hips": [0, -0.30, 0]}],
		["w", 0.72, {"hips": [-6, 0, 0], "spine": [-12, 0, 0], "chest": [-22, 0, 0], "arm_l": [-150, 0, 18], "arm_r": [-150, 0, -18], "fore_l": [-30, 0, 0], "fore_r": [-30, 0, 0], "head": [18, 0, 0], "@hips": [0, 0.12, -0.24], "door_l": [0, 40, 0], "door_r": [0, -40, 0]}, "out"],
		["e", 0.0, {"hips": [16, 0, 0], "spine": [20, 0, 0], "chest": [30, 0, 0], "arm_l": [-62, 0, 4], "arm_r": [-66, 0, -4], "fore_l": [-4, 0, 0], "fore_r": [-10, 0, 0], "head": [-30, 0, 0], "@hips": [0, -0.80, 0.42]}, "in"],
		["e", 0.24, {"hips": [14, 0, 0], "spine": [18, 0, 0], "chest": [28, 0, 0], "arm_l": [-56, 0, 4], "arm_r": [-60, 0, -4], "fore_l": [-6, 0, 0], "fore_r": [-12, 0, 0], "head": [-28, 0, 0], "@hips": [0, -0.74, 0.40]}],
		["e", 0.8, {}]], "cues": [["w", 0.78, "whoosh"], ["e", 0.0, "slam_both"]]},
	# one beam down the lance: drawn back, the prongs open, then the thrust
	"lance": {"blend": 0.1, "keys": [["w", 0.0, {}],
		["w", 0.42, {"hips": [0, -20, 0], "spine": [-4, -14, 0], "chest": [-6, -26, 4], "clav_r": [0, -12, 0], "arm_r": [-20, 14, -30], "fore_r": [-96, 0, 0], "hand_r": [10, 0, 0], "prong_a": [30, 0, 0], "prong_b": [-14, 0, -26], "prong_c": [-14, 0, 26], "arm_l": [-46, 0, 10], "fore_l": [-40, 0, 0], "head": [0, 30, 0], "@hips": [-0.10, -0.12, -0.30]}, "out"],
		["w", 0.82, {"hips": [0, -24, 0], "spine": [-5, -16, 0], "chest": [-7, -30, 4], "clav_r": [0, -14, 0], "arm_r": [-14, 14, -32], "fore_r": [-102, 0, 0], "hand_r": [12, 0, 0], "prong_a": [40, 0, 0], "prong_b": [-18, 0, -34], "prong_c": [-18, 0, 34], "arm_l": [-50, 0, 10], "fore_l": [-44, 0, 0], "head": [0, 34, 0], "@hips": [-0.12, -0.16, -0.36]}],
		["w", 1.0, {"hips": [4, 16, 0], "spine": [6, 10, 0], "chest": [8, 22, 0], "clav_r": [0, 14, 0], "arm_r": [-84, -60, 0], "fore_r": [-6, 0, 0], "hand_r": [0, 0, 0], "prong_a": [14, 0, 0], "prong_b": [-6, 0, -12], "prong_c": [-6, 0, 12], "arm_l": [26, 0, 24], "fore_l": [-40, 0, 0], "head": [-6, -16, 0], "@hips": [0.10, -0.26, 0.42]}, "in"],
		["e", 0.10, {"hips": [2, 14, 0], "spine": [2, 9, 0], "chest": [2, 20, 0], "clav_r": [0, 10, 0], "arm_r": [-92, -50, 0], "fore_r": [-16, 0, 0], "hand_r": [0, 0, 0], "prong_a": [24, 0, 0], "prong_b": [-10, 0, -20], "prong_c": [-10, 0, 20], "arm_l": [22, 0, 24], "fore_l": [-40, 0, 0], "head": [-4, -14, 0], "@hips": [0.08, -0.22, 0.26]}, "out"],
		["e", 0.22, {"hips": [2, 14, 0], "spine": [2, 9, 0], "chest": [2, 20, 0], "clav_r": [0, 10, 0], "arm_r": [-88, -50, 0], "fore_r": [-12, 0, 0], "hand_r": [0, 0, 0], "prong_a": [18, 0, 0], "prong_b": [-8, 0, -16], "prong_c": [-8, 0, 16], "arm_l": [22, 0, 24], "fore_l": [-40, 0, 0], "head": [-4, -14, 0], "@hips": [0.08, -0.22, 0.26]}],
		["e", 0.75, {}]], "cues": [["a", 0.02, "gather"], ["w", 0.97, "fire"]]},
	# two beams, one to each side: arms crossed, then flung wide
	"fork": {"blend": 0.1, "keys": [["w", 0.0, {}],
		["w", 0.5, {"spine": [8, 0, 0], "chest": [16, 0, 0], "arm_r": [-62, 44, 0], "arm_l": [-62, -44, 0], "fore_r": [-46, 0, 0], "fore_l": [-46, 0, 0], "head": [10, 0, 0], "@hips": [0, -0.34, 0.0], "#halo": 0.5}, "out"],
		["w", 0.84, {"spine": [10, 0, 0], "chest": [19, 0, 0], "arm_r": [-66, 50, 0], "arm_l": [-66, -50, 0], "fore_r": [-52, 0, 0], "fore_l": [-52, 0, 0], "head": [12, 0, 0], "@hips": [0, -0.40, 0.0], "#halo": 0.7}],
		["w", 1.0, {"spine": [-8, 0, 0], "chest": [-16, 0, 0], "arm_r": [-20, 14, -84], "arm_l": [-20, -14, 84], "fore_r": [-4, 0, 0], "fore_l": [-10, 0, 0], "head": [-8, 0, 0], "@hips": [0, 0.02, 0.14], "door_l": [0, 62, 0], "door_r": [0, -62, 0], "#halo": 0.2}, "in"],
		["e", 0.26, {"spine": [-7, 0, 0], "chest": [-14, 0, 0], "arm_r": [-16, 14, -78], "arm_l": [-16, -14, 78], "fore_r": [-6, 0, 0], "fore_l": [-14, 0, 0], "head": [-8, 0, 0], "@hips": [0, 0.0, 0.12], "door_l": [0, 58, 0], "door_r": [0, -58, 0]}],
		["e", 0.8, {}]], "cues": [["a", 0.02, "gather"], ["w", 0.97, "burst"]]},
	# crystals one by one: the lance goes into the floor and he drives light down it
	"root": {"keys": [["a", 0.0, {}],
		["a", 0.18, {"hips": [0, -10, 0], "spine": [-8, -6, 0], "chest": [-14, -10, 0], "arm_r": [-128, 0, -14], "fore_r": [-52, 0, 0], "arm_l": [20, 0, 18], "head": [12, 0, 0], "@hips": [0, 0.08, -0.12]}, "out"],
		["a", 0.34, {"hips": [10, 8, 0], "spine": [14, 6, 0], "chest": [24, 10, 0], "arm_r": [-52, 16, 0], "fore_r": [-6, 0, 0], "hand_r": [30, 0, 0], "arm_l": [16, 0, 30], "fore_l": [-40, 0, 0], "head": [-24, 0, 0], "@hips": [0.08, -0.62, 0.30], "#halo": 0.4}, "in"],
		["e", -0.25, {"hips": [10, 8, 0], "spine": [12, 6, 0], "chest": [20, 12, 0], "arm_r": [-50, 18, 0], "fore_r": [-8, 0, 0], "hand_r": [28, 0, 0], "arm_l": [10, 0, 38], "fore_l": [-56, 0, 0], "head": [-20, 0, 0], "@hips": [0.08, -0.56, 0.28], "#halo": 0.9}],
		["e", 0.45, {}]], "cues": [["a", 0.33, "stab"], ["a", 0.75, "pulse"], ["a", 1.17, "pulse"], ["a", 1.59, "pulse"], ["a", 2.0, "pulse"], ["a", 2.4, "pulse"]]},
	# all of them at once: both arms into the floor
	"quake": {"keys": [["a", 0.0, {}],
		["a", 0.20, {"spine": [-12, 0, 0], "chest": [-20, 0, 0], "arm_l": [-146, 0, 18], "arm_r": [-146, 0, -18], "fore_l": [-34, 0, 0], "fore_r": [-34, 0, 0], "head": [16, 0, 0], "@hips": [0, 0.12, -0.20]}, "out"],
		["a", 0.36, {"hips": [16, 0, 0], "spine": [20, 0, 0], "chest": [30, 0, 0], "arm_l": [-60, 0, 6], "arm_r": [-66, 0, -6], "fore_l": [-4, 0, 0], "fore_r": [-10, 0, 0], "head": [-30, 0, 0], "@hips": [0, -0.86, 0.44], "#halo": 0.6}, "in"],
		["w", 0.92, {"hips": [14, 0, 0], "spine": [18, 0, 0], "chest": [26, 0, 0], "arm_l": [-56, 0, 8], "arm_r": [-60, 0, -8], "fore_l": [-8, 0, 0], "fore_r": [-14, 0, 0], "head": [-26, 0, 0], "@hips": [0, -0.78, 0.42], "#halo": 1.0}],
		["e", 0.12, {"spine": [-8, 0, 0], "chest": [-14, 0, 0], "arm_l": [-24, 0, 50], "arm_r": [-24, 0, -50], "fore_l": [-30, 0, 0], "fore_r": [-20, 0, 0], "@hips": [0, 0.0, 0.0], "door_l": [0, 60, 0], "door_r": [0, -60, 0], "#halo": 0.5}, "back"],
		["e", 0.8, {}]], "cues": [["a", 0.2, "whoosh"], ["a", 0.36, "slam_both"], ["e", 0.0, "burst"]]},
	# rows of beams: he kneels behind the door and the wheel turns over him
	"cage": {"keys": [["a", 0.0, {}],
		["a", 0.22, {"hips": [0, 14, 0], "chest": [-10, 18, 0], "arm_l": [-96, 0, 10], "fore_l": [-50, 0, 0], "arm_r": [14, 0, -24], "@hips": [0, 0.10, -0.10]}, "out"],
		["a", 0.42, {"hips": [6, -18, 0], "spine": [8, -10, 0], "chest": [12, -20, 0], "arm_l": [-58, -34, 0], "fore_l": [-62, 0, 0], "arm_r": [30, 0, -34], "fore_r": [-60, 0, 0], "head": [-8, 26, 0], "@hips": [0, -0.72, 0.06], "#halo": 0.8}, "in"],
		["a", 0.9, {"hips": [6, -18, 0], "spine": [8, -10, 0], "chest": [14, -20, 0], "arm_l": [-60, -34, 0], "fore_l": [-62, 0, 0], "arm_r": [30, 0, -40], "fore_r": [-66, 0, 0], "head": [-10, 26, 0], "@hips": [0, -0.76, 0.06], "#halo": 1.0}],
		["e", -0.2, {"hips": [6, -18, 0], "spine": [8, -10, 0], "chest": [12, -20, 0], "arm_l": [-58, -34, 0], "fore_l": [-62, 0, 0], "arm_r": [30, 0, -34], "fore_r": [-60, 0, 0], "head": [-8, 26, 0], "@hips": [0, -0.70, 0.06], "#halo": 1.0}],
		["e", 0.55, {}]], "cues": [["a", 0.42, "plant"], ["a", 1.2, "pulse"], ["a", 2.4, "pulse"], ["a", 3.6, "pulse"]]},
	# the turning beams: he opens his chest and stands in the middle of it
	"cross": {"keys": [["a", 0.0, {}],
		["a", 0.5, {"spine": [12, 0, 0], "chest": [22, 0, 0], "arm_l": [-50, -34, 6], "arm_r": [-50, 34, -6], "fore_l": [-60, 0, 0], "fore_r": [-60, 0, 0], "head": [18, 0, 0], "@hips": [0, -0.55, 0], "#halo": 0.6}, "out"],
		["a", 1.05, {"spine": [14, 0, 0], "chest": [25, 0, 0], "arm_l": [-54, -38, 6], "arm_r": [-54, 38, -6], "fore_l": [-66, 0, 0], "fore_r": [-66, 0, 0], "head": [20, 0, 0], "@hips": [0, -0.62, 0], "#halo": 1.0}],
		["a", 1.28, {"spine": [-8, 0, 0], "chest": [-18, 0, 0], "arm_l": [-14, 0, 74], "arm_r": [-14, 0, -74], "fore_l": [-34, 0, 0], "fore_r": [-14, 0, 0], "head": [-14, 0, 0], "visor": [-22, 0, 0], "@hips": [0, -0.06, 0], "door_l": [0, 96, 0], "door_r": [0, -96, 0], "#core": 0.7, "#halo": 1.0}, "back"],
		["e", -0.15, {"spine": [-6, 0, 0], "chest": [-14, 0, 0], "arm_l": [-10, 0, 62], "arm_r": [-10, 0, -62], "fore_l": [-40, 0, 0], "fore_r": [-20, 0, 0], "head": [-10, 0, 0], "visor": [-22, 0, 0], "@hips": [0, -0.14, 0], "door_l": [0, 96, 0], "door_r": [0, -96, 0], "#core": 0.7, "#halo": 1.0}],
		["e", 0.6, {}]], "cues": [["a", 0.05, "gather"], ["a", 1.24, "burst"]]},
	# a ring of shots: shut tight, then open
	"ring": {"keys": [["w", 0.0, {}],
		["w", 0.55, {"spine": [10, 0, 0], "chest": [18, 0, 0], "arm_l": [-44, -30, 4], "arm_r": [-44, 30, -4], "fore_l": [-70, 0, 0], "fore_r": [-70, 0, 0], "head": [16, 0, 0], "@hips": [0, -0.42, 0], "#halo": 0.9, "#core": -0.3}, "out"],
		["w", 0.86, {"spine": [12, 0, 0], "chest": [21, 0, 0], "arm_l": [-48, -34, 4], "arm_r": [-48, 34, -4], "fore_l": [-76, 0, 0], "fore_r": [-76, 0, 0], "head": [18, 0, 0], "@hips": [0, -0.48, 0], "#halo": 1.0, "#core": -0.4}],
		["w", 1.0, {"spine": [-8, 0, 0], "chest": [-14, 0, 0], "arm_l": [6, 0, 44], "arm_r": [6, 0, -44], "fore_l": [-24, 0, 0], "fore_r": [-20, 0, 0], "head": [-12, 0, 0], "@hips": [0, 0.04, 0], "door_l": [0, 74, 0], "door_r": [0, -74, 0], "#halo": 0.4, "#core": 0.6}, "in"],
		["e", 0.42, {"spine": [-5, 0, 0], "chest": [-9, 0, 0], "arm_l": [4, 0, 30], "arm_r": [4, 0, -30], "fore_l": [-28, 0, 0], "fore_r": [-24, 0, 0], "head": [-8, 0, 0], "door_l": [0, 66, 0], "door_r": [0, -66, 0], "#halo": 0.3, "#core": 0.3}],
		["e", 0.95, {}]], "cues": [["w", 0.98, "burst"]]},
	# shards at a hero: the fan tips over his shoulders and he throws it with his head and lance
	"volley": {"keys": [["w", 0.0, {}],
		["w", 0.62, {"hips": [0, -10, 0], "spine": [-10, -8, 0], "chest": [-18, -14, 0], "halo": [-26, 0, 0], "arm_r": [-112, 0, -34], "fore_r": [-64, 0, 0], "arm_l": [-20, 0, 20], "fore_l": [-40, 0, 0], "head": [14, 8, 0], "@hips": [0, 0.0, -0.24]}, "out"],
		["w", 0.86, {"hips": [0, -12, 0], "spine": [-12, -10, 0], "chest": [-20, -16, 0], "halo": [-32, 0, 0], "arm_r": [-120, 0, -36], "fore_r": [-70, 0, 0], "arm_l": [-20, 0, 20], "fore_l": [-40, 0, 0], "head": [16, 10, 0], "@hips": [0, 0.0, -0.28]}],
		["w", 1.0, {"hips": [6, 8, 0], "spine": [10, 6, 0], "chest": [20, 12, 0], "halo": [52, 0, 0], "arm_r": [-70, 10, 0], "fore_r": [-4, 0, 0], "arm_l": [24, 0, 22], "fore_l": [-30, 0, 0], "head": [-18, -8, 0], "@hips": [0, -0.28, 0.34]}, "in"],
		["e", 0.25, {"hips": [5, 8, 0], "spine": [8, 6, 0], "chest": [17, 12, 0], "halo": [40, 0, 0], "arm_r": [-64, 10, 0], "fore_r": [-8, 0, 0], "arm_l": [22, 0, 22], "fore_l": [-30, 0, 0], "head": [-15, -8, 0], "@hips": [0, -0.24, 0.30]}],
		["e", 0.85, {}]], "cues": [["w", 0.97, "throw"]]},
	# calls the spitters: lance against door, twice
	"call": {"keys": [["a", 0.0, {}],
		["a", 0.30, {"chest": [-12, 0, 0], "arm_l": [-70, 0, 34], "fore_l": [-40, 0, 0], "arm_r": [-60, 0, -52], "fore_r": [-60, 0, 0], "head": [-10, 0, 0], "visor": [-18, 0, 0]}, "out"],
		["a", 0.42, {"chest": [4, 0, 0], "arm_l": [-66, -26, 10], "fore_l": [-70, 0, 0], "arm_r": [-66, 36, -10], "fore_r": [-70, 0, 0], "head": [4, 0, 0], "visor": [-18, 0, 0]}, "in"],
		["a", 0.64, {"chest": [-12, 0, 0], "arm_l": [-72, 0, 34], "fore_l": [-40, 0, 0], "arm_r": [-62, 0, -52], "fore_r": [-60, 0, 0], "head": [-10, 0, 0], "visor": [-18, 0, 0]}, "out"],
		["a", 0.78, {"chest": [6, 0, 0], "arm_l": [-66, -28, 10], "fore_l": [-70, 0, 0], "arm_r": [-66, 38, -10], "fore_r": [-70, 0, 0], "head": [4, 0, 0], "visor": [-18, 0, 0]}, "in"],
		["a", 1.0, {"chest": [4, 0, 0], "arm_l": [-60, -26, 10], "fore_l": [-66, 0, 0], "arm_r": [-60, 34, -10], "fore_r": [-66, 0, 0]}],
		["a", 1.5, {}]], "cues": [["a", 0.42, "clash"], ["a", 0.78, "clash"]]},
	# half his health is gone: he tears himself open and grows
	"surge": {"keys": [["a", 0.0, {}],
		["a", 0.45, {"spine": [16, 0, 0], "chest": [30, 0, 0], "arm_l": [-30, -30, 0], "arm_r": [-30, 30, 0], "fore_l": [-80, 0, 0], "fore_r": [-80, 0, 0], "head": [22, 0, 0], "@hips": [0, -0.85, 0], "#halo": 0.4, "#core": -0.5}, "out"],
		["w", 0.80, {"spine": [18, 0, 0], "chest": [33, 0, 0], "arm_l": [-34, -34, 0], "arm_r": [-34, 34, 0], "fore_l": [-86, 0, 0], "fore_r": [-86, 0, 0], "head": [24, 0, 0], "@hips": [0, -0.92, 0], "#halo": 1.0, "#core": -0.6}],
		["w", 1.0, {"hips": [-6, 0, 0], "spine": [-14, 0, 0], "chest": [-26, 0, 0], "arm_l": [-36, 0, 92], "arm_r": [-36, 0, -92], "fore_l": [-28, 0, 0], "fore_r": [-10, 0, 0], "head": [-26, 0, 0], "visor": [-32, 0, 0], "@hips": [0, 0.10, 0], "door_l": [0, 110, 0], "door_r": [0, -110, 0], "#core": 1.1, "#halo": 1.0}, "in"],
		["e", 0.9, {"hips": [-5, 0, 0], "spine": [-12, 0, 0], "chest": [-22, 0, 0], "arm_l": [-30, 0, 80], "arm_r": [-30, 0, -80], "fore_l": [-34, 0, 0], "fore_r": [-16, 0, 0], "head": [-22, 0, 0], "visor": [-30, 0, 0], "door_l": [0, 104, 0], "door_r": [0, -104, 0], "#core": 0.8, "#halo": 0.6}],
		["e", 1.6, {}]], "cues": [["a", 0.05, "gather"], ["a", 0.6, "gather"], ["w", 0.98, "surge"]]},
	# spent: the plates hang open and the light is low
	"spent": {"blend": 0.3, "keys": [["a", 0.0, {}],
		["a", 0.35, {"hips": [6, 0, 0], "spine": [12, 0, 0], "chest": [22, 4, 0], "arm_l": [-26, 0, 4], "arm_r": [-30, 0, -4], "fore_l": [-10, 0, 0], "fore_r": [-14, 0, 0], "head": [22, 0, 8], "@hips": [0, -0.40, 0.08], "door_l": [0, 58, 0], "door_r": [0, -58, 0], "halo": [-20, 0, 0]}, "back"],
		["w", 0.80, {"hips": [6, 0, 0], "spine": [10, 0, 0], "chest": [18, -4, 0], "arm_l": [-22, 0, 4], "arm_r": [-26, 0, -4], "fore_l": [-10, 0, 0], "fore_r": [-14, 0, 0], "head": [18, 0, -6], "@hips": [0, -0.34, 0.08], "door_l": [0, 58, 0], "door_r": [0, -58, 0], "halo": [-20, 0, 0]}],
		["e", 0.25, {}]], "cues": [["a", 0.0, "dim"], ["e", -0.1, "lit"]]},
	# his stance broke: down on one knee, propped on the lance
	"kneel": {"blend": 0.12, "keys": [["a", 0.0, {}],
		["a", 0.14, {"hips": [-8, 20, 0], "spine": [-14, 10, 8], "chest": [-24, 18, 12], "arm_l": [-40, 0, 60], "arm_r": [-30, 0, -70], "head": [-26, -20, 0], "@hips": [0.1, 0.0, -0.30], "door_l": [0, 90, 0], "door_r": [0, -90, 0]}, "out"],
		["a", 0.55, {"hips": [10, -8, 0], "spine": [16, -4, 0], "chest": [30, -8, 6], "arm_l": [-34, 0, 8], "arm_r": [-58, 10, -10], "fore_l": [-6, 0, 0], "fore_r": [-16, 0, 0], "hand_r": [36, 0, 0], "head": [26, 8, 6], "@hips": [0, -1.02, 0.10], "@foot_l": [0.05, 0, 0.42], "@foot_r": [0, 0.10, -0.62], "door_l": [0, 84, 0], "door_r": [0, -84, 0], "halo": [-46, 0, 0]}, "in"],
		["a", 0.75, {"hips": [10, -8, 0], "spine": [13, -4, 0], "chest": [25, -8, 6], "arm_l": [-30, 0, 8], "arm_r": [-54, 10, -10], "fore_l": [-6, 0, 0], "fore_r": [-16, 0, 0], "hand_r": [34, 0, 0], "head": [20, 8, 6], "@hips": [0, -0.96, 0.10], "@foot_l": [0.05, 0, 0.42], "@foot_r": [0, 0.10, -0.62], "door_l": [0, 78, 0], "door_r": [0, -78, 0], "halo": [-40, 0, 0]}],
		["w", 0.55, {"hips": [10, -8, 0], "spine": [16, -4, 0], "chest": [30, -8, 4], "arm_l": [-36, 0, 6], "arm_r": [-58, 10, -10], "fore_l": [-8, 0, 0], "fore_r": [-16, 0, 0], "hand_r": [38, 0, 0], "head": [26, 8, -4], "@hips": [0, -1.0, 0.10], "@foot_l": [0.05, 0, 0.42], "@foot_r": [0, 0.10, -0.62], "door_l": [0, 78, 0], "door_r": [0, -78, 0], "halo": [-42, 0, 0]}],
		["w", 0.84, {"hips": [10, -8, 0], "spine": [13, -4, 0], "chest": [25, -8, 4], "arm_l": [-32, 0, 6], "arm_r": [-56, 10, -10], "fore_l": [-8, 0, 0], "fore_r": [-16, 0, 0], "hand_r": [36, 0, 0], "head": [18, 8, 0], "@hips": [0, -0.94, 0.10], "@foot_l": [0.05, 0, 0.42], "@foot_r": [0, 0.10, -0.62], "door_l": [0, 74, 0], "door_r": [0, -74, 0], "halo": [-30, 0, 0]}],
		["e", 0.25, {}]], "cues": [["a", 0.0, "crack"], ["a", 0.5, "drop"], ["e", -0.45, "lit"]]},
	# he was a heap of stones
	"enter": {"blend": 0.0, "keys": [["a", 0.0, {"hips": [20, 0, 0], "spine": [26, 0, 0], "chest": [44, 0, 0], "arm_l": [-70, 0, 4], "arm_r": [-74, 0, -4], "fore_l": [-26, 0, 0], "fore_r": [-20, 0, 0], "head": [34, 0, 0], "visor": [14, 0, 0], "@hips": [0, -1.12, 0.10], "@halo": [0, -2.1, 0.2], "halo": [-60, 0, 0]}],
		["a", 0.75, {"hips": [20, 0, 0], "spine": [26, 0, 0], "chest": [43, 0, 0], "arm_l": [-70, 0, 4], "arm_r": [-74, 0, -4], "fore_l": [-26, 0, 0], "fore_r": [-20, 0, 0], "head": [20, 0, 0], "visor": [-6, 0, 0], "@hips": [0, -1.10, 0.10], "@halo": [0, -2.0, 0.2], "halo": [-60, 0, 0]}],
		["a", 1.55, {"hips": [4, 0, 0], "spine": [8, 0, 0], "chest": [16, 0, 0], "arm_l": [-20, 0, 8], "arm_r": [-24, 0, -8], "fore_l": [-20, 0, 0], "fore_r": [-20, 0, 0], "head": [-6, 0, 0], "@hips": [0, -0.30, 0.0], "@halo": [0, -0.2, 0], "halo": [-10, 0, 0], "#halo": 0.8}],
		["a", 1.85, {"spine": [10, 0, 0], "chest": [18, 0, 0], "arm_l": [-46, -30, 0], "arm_r": [-46, 30, 0], "fore_l": [-70, 0, 0], "fore_r": [-70, 0, 0], "head": [14, 0, 0], "@hips": [0, -0.40, 0.0], "#halo": 1.0}],
		["a", 2.06, {"hips": [-4, 0, 0], "spine": [-10, 0, 0], "chest": [-20, 0, 0], "arm_l": [-20, 0, 72], "arm_r": [-20, 0, -72], "fore_l": [-36, 0, 0], "fore_r": [-14, 0, 0], "head": [-22, 0, 0], "visor": [-28, 0, 0], "@hips": [0, 0.06, 0.0], "door_l": [0, 92, 0], "door_r": [0, -92, 0], "#core": 0.7, "#halo": 0.5}, "in"],
		["a", 2.75, {"hips": [-4, 0, 0], "spine": [-9, 0, 0], "chest": [-17, 0, 0], "arm_l": [-16, 0, 62], "arm_r": [-16, 0, -62], "fore_l": [-40, 0, 0], "fore_r": [-18, 0, 0], "head": [-18, 0, 0], "visor": [-26, 0, 0], "door_l": [0, 86, 0], "door_r": [0, -86, 0], "#core": 0.5, "#halo": 0.3}],
		["a", 3.4, {}]], "cues": [["a", 0.0, "asleep"], ["a", 0.7, "wake"], ["a", 1.0, "gather"], ["a", 2.04, "surge"]]},
	# the light runs out of him, he goes to his knees and comes apart
	"die": {"blend": 0.1, "keys": [["a", 0.0, {}],
		["a", 0.16, {"hips": [-8, 0, 0], "spine": [-14, 0, 0], "chest": [-28, 0, 0], "arm_l": [-30, 0, 84], "arm_r": [-30, 0, -84], "head": [-34, 0, 0], "visor": [-34, 0, 0], "@hips": [0, 0.08, -0.2], "door_l": [0, 118, 0], "door_r": [0, -118, 0], "#core": 1.4, "#halo": 1.0}, "out"],
		["a", 0.75, {"hips": [-8, 0, 0], "spine": [-12, 0, 0], "chest": [-24, 0, 4], "arm_l": [-26, 0, 74], "arm_r": [-26, 0, -74], "head": [-30, 0, 8], "visor": [-34, 0, 0], "@hips": [0, 0.0, -0.2], "door_l": [0, 118, 0], "door_r": [0, -118, 0], "#core": 1.7, "#halo": 1.0}],
		["a", 1.15, {"hips": [8, 0, 0], "spine": [14, 0, 0], "chest": [26, 0, 0], "arm_l": [-20, 0, 6], "arm_r": [-20, 0, -6], "head": [30, 0, 0], "@hips": [0, -1.10, 0.0], "@foot_l": [0.1, 0, -0.3], "@foot_r": [-0.1, 0, -0.3], "door_l": [0, 80, 0], "door_r": [0, -80, 0], "#core": -0.4, "@halo": [0, -1.0, 0], "halo": [-30, 0, 0]}, "in"],
		["a", 1.45, {"hips": [8, 0, 0], "spine": [12, 0, 0], "chest": [22, 0, 6], "arm_l": [-18, 0, 6], "arm_r": [-18, 0, -6], "head": [24, 0, 12], "@hips": [0, -1.05, 0.0], "@foot_l": [0.1, 0, -0.3], "@foot_r": [-0.1, 0, -0.3], "door_l": [0, 80, 0], "door_r": [0, -80, 0], "#core": -0.8, "@halo": [0, -2.6, -0.5], "halo": [-70, 0, 0]}],
		["a", 2.05, {"hips": [40, 0, 0], "spine": [24, 6, 0], "chest": [30, 10, 0], "arm_l": [-96, 0, 34], "arm_r": [-86, 0, -44], "fore_l": [-10, 0, 0], "fore_r": [-20, 0, 0], "head": [18, 0, 24], "@head": [0.2, -0.3, 0.4], "@hips": [0, -1.62, 0.7], "@paul_l": [0.5, -0.5, 0.2], "@paul_r": [-0.4, -0.4, 0.3], "@foot_l": [0.2, 0, -0.5], "@foot_r": [-0.2, 0, -0.5], "@door_l": [0.4, -0.2, 0.5], "@door_r": [-0.4, -0.2, 0.5], "@shield": [0.4, 0, 0], "door_l": [0, 80, 0], "door_r": [0, -80, 0], "#core": -1.0, "@halo": [0, -3.4, -0.9], "halo": [-90, 0, 0]}, "in"],
		["a", 2.20, {"hips": [38, 0, 0], "spine": [23, 6, 0], "chest": [28, 10, 0], "arm_l": [-92, 0, 36], "arm_r": [-82, 0, -46], "fore_l": [-10, 0, 0], "fore_r": [-20, 0, 0], "head": [18, 0, 30], "@head": [0.3, -0.25, 0.5], "@hips": [0, -1.55, 0.7], "@paul_l": [0.6, -0.5, 0.2], "@paul_r": [-0.5, -0.4, 0.3], "@foot_l": [0.2, 0, -0.5], "@foot_r": [-0.2, 0, -0.5], "@door_l": [0.5, -0.3, 0.6], "@door_r": [-0.5, -0.3, 0.6], "@shield": [0.5, 0, 0], "door_l": [0, 80, 0], "door_r": [0, -80, 0], "#core": -1.0, "@halo": [0, -3.4, -0.9], "halo": [-90, 0, 0]}, "out"],
		["a", 2.32, {"hips": [40, 0, 0], "spine": [24, 6, 0], "chest": [30, 10, 0], "arm_l": [-96, 0, 36], "arm_r": [-86, 0, -46], "fore_l": [-10, 0, 0], "fore_r": [-20, 0, 0], "head": [18, 0, 32], "@head": [0.35, -0.35, 0.55], "@hips": [0, -1.66, 0.7], "@paul_l": [0.7, -0.6, 0.2], "@paul_r": [-0.6, -0.5, 0.3], "@foot_l": [0.2, 0, -0.5], "@foot_r": [-0.2, 0, -0.5], "@door_l": [0.6, -0.4, 0.6], "@door_r": [-0.6, -0.4, 0.6], "@shield": [0.5, 0, 0], "door_l": [0, 80, 0], "door_r": [0, -80, 0], "#core": -1.0, "@halo": [0, -3.4, -0.9], "halo": [-90, 0, 0]}, "in"]],
		"cues": [["a", 0.0, "burst"], ["a", 0.4, "gather"], ["a", 0.75, "crack"], ["a", 1.1, "drop"], ["a", 1.4, "out"], ["a", 2.0, "fall"], ["a", 2.35, "crumble"]]},
	}

func _swing_name(which: float) -> String:
	return "swing_r" if which < 0.0 else ("swing_l" if which > 0.0 else "swing_both")

func _instead(id: String) -> String:
	return {"cast": "ring", "point": "volley", "beam": "cross", "brace": "cage", "crouch": "ring"}.get(id, "")

func _made() -> void:
	for i in 7:
		_fan.append(ix["shard_%d" % i])
		_fan_v.append(Vector3.ZERO)
	_feet = [_new_foot(), _new_foot()]

func _new_foot() -> Dictionary:
	return {"at": Vector3.ZERO, "yaw": 0.0, "from": Vector3.ZERO, "to": Vector3.ZERO, "yaw0": 0.0, "yaw1": 0.0, "u": 1.0, "secs": 0.3}

func _where() -> Transform3D:
	return (get_global_transform_interpolated() if in_world() else Transform3D.IDENTITY).orthonormalized()

func _home(xf: Transform3D, s: float) -> Vector3:
	return xf * Vector3(FOOT.x * s, 0.0, FOOT.z)

func _landed_here() -> void:
	var xf := _where()
	for i in 2:
		var f: Dictionary = _feet[i]
		f["at"] = _home(xf, 1.0 if i == 0 else -1.0)
		f["yaw"] = xf.basis.get_euler().y
		f["u"] = 1.0

func _stand(delta: float) -> void:
	var xf := _where()
	var speed := Vector2(vel.x, vel.z).length() if in_world() else 0.0
	var v := xf.basis * Vector3(vel.x, 0, vel.z) if in_world() else Vector3.ZERO
	var yaw := xf.basis.get_euler().y
	# the feet
	var step := clampf(2.3 / maxf(speed * 2.0, 0.1), 0.30, 0.46)
	var worst := 0
	var err := [0.0, 0.0]
	for i in 2:
		var f: Dictionary = _feet[i]
		if f["u"] < 1.0:
			f["u"] = minf(1.0, f["u"] + delta / f["secs"])
			var u: float = f["u"]
			var goal: Vector3 = _home(xf, 1.0 if i == 0 else -1.0) + v * (f["secs"] * (1.0 - u) + step * 0.5)
			f["to"] = (f["to"] as Vector3).lerp(goal, minf(1.0, delta * 10.0)) if u < 0.8 else f["to"]
			var k := smoothstep(0.0, 1.0, u)
			f["at"] = (f["from"] as Vector3).lerp(f["to"], k)
			f["yaw"] = lerp_angle(f["yaw0"], yaw, k)
			if u >= 1.0:
				_landed(i, speed)
		else:
			err[i] = (f["at"] as Vector3 - _home(xf, 1.0 if i == 0 else -1.0)).slide(Vector3.UP).length() + 0.6 * absf(angle_difference(f["yaw"], yaw))
	if err[1] > err[0]:
		worst = 1
	var far := lerpf(0.26, 0.62, clampf(speed / 3.0, 0.0, 1.0))
	if _feet[0]["u"] >= 1.0 and _feet[1]["u"] >= 1.0 and err[worst] > far and _dead_t < 0.0:
		var f: Dictionary = _feet[worst]
		f["u"] = 0.0
		f["secs"] = step
		f["from"] = f["at"]
		f["yaw0"] = f["yaw"]
		f["to"] = _home(xf, 1.0 if worst == 0 else -1.0) + v * step * 1.5
	# the weight goes over the foot that stands; the body sinks as the other lands
	_drop_v += (-_drop * 190.0 - _drop_v * 15.0) * minf(delta, 0.03)
	_drop += _drop_v * minf(delta, 0.03)
	var air := 0.0
	var up := 0.0
	for i in 2:
		var h := sin(PI * float(_feet[i]["u"])) if _feet[i]["u"] < 1.0 else 0.0
		air += h * (-1.0 if i == 0 else 1.0)
		up = maxf(up, h)
	_lean = lerpf(_lean, air, 1.0 - exp(-delta * 14.0))
	var inv := xf.affine_inverse()
	var fwd := ((inv * (_feet[0]["at"] as Vector3)).z - (inv * (_feet[1]["at"] as Vector3)).z) if in_world() else 0.0   # left foot ahead of the right
	fwd = clampf(fwd, -1.6, 1.6)
	var go := clampf(speed / 3.0, 0.0, 1.0)
	var free := 1.0 - _busy
	var breath := sin(t * 1.5)
	var idle := (1.0 - go) * free
	var sway := sin(t * 0.55)
	var hx := _lean * 0.17 + 0.09 * sway * idle
	m[ix["hips"]] = Vector3(hx, -0.17 - 0.10 * go + 0.05 * up + _drop + 0.02 * breath * free, 0.05 * go)
	r[ix["hips"]] = Vector3(0.05 * go + clampf(acc.z * 0.006, -0.1, 0.1), -fwd * 0.16, -_lean * 0.055 - 0.02 * sway * idle)
	r[ix["spine"]] = Vector3(0.05 + 0.05 * go + 0.012 * breath, fwd * 0.10 + look.x * 0.22, _lean * 0.05)
	r[ix["chest"]] = Vector3(0.05 + 0.07 * go + 0.022 * breath - _drop * 0.5, fwd * 0.17 + look.x * 0.30, _lean * 0.06 + 0.02 * sway * idle)
	r[ix["head"]] = Vector3(-0.10 * go + clampf(look.y, -0.2, 0.5) * 0.7 - 0.02 * breath, look.x * 0.45, -_lean * 0.05)
	r[ix["clav_l"]] = Vector3(0, 0, 0.03 + 0.022 * breath)
	r[ix["clav_r"]] = Vector3(0, 0, -0.03 - 0.022 * breath)
	# plates and pauldrons ride on the breath and jolt with the steps
	m[ix["paul_l"]] = Vector3(0, 0.015 * breath - _drop * 0.6, 0)
	m[ix["paul_r"]] = Vector3(0, 0.015 * sin(t * 1.5 - 0.4) - _drop * 0.6, 0)
	r[ix["paul_l"]] = Vector3(0, 0, 0.02 * breath - _drop * 0.8)
	r[ix["paul_r"]] = Vector3(0, 0, -0.02 * breath + _drop * 0.8)
	r[ix["door_l"]] = Vector3(0, 0.05 + 0.05 * breath, 0)
	r[ix["door_r"]] = Vector3(0, -0.05 - 0.05 * breath, 0)
	g[ix["core"]].x = 0.06 * sin(t * 3.0)
	# arms hang heavy, swing against the legs; the elbow follows late
	var a := fwd * 0.42 * lerpf(0.4, 1.0, free)
	r[ix["arm_l"]] = Vector3(0.10 + a - 0.03 * breath, 0, 0.13 + 0.03 * _lean)
	r[ix["arm_r"]] = Vector3(0.02 - a - 0.03 * breath, 0, -0.15 + 0.03 * _lean)
	r[ix["fore_l"]] = Vector3(-0.42 - 0.18 * go + minf(0.0, a) * 0.5, 0, 0)
	r[ix["fore_r"]] = Vector3(-0.62 - 0.14 * go - maxf(0.0, a) * 0.5, 0, 0)
	r[ix["fing_l"]] = Vector3(-0.25 - 0.08 * sin(t * 0.9), 0, 0)
	for q in ["prong_a", "prong_b", "prong_c"]:
		var i: int = ix[q]
		r[i] = Vector3(0.10 if q == "prong_a" else -0.05, 0, {"prong_a": 0.0, "prong_b": -0.08, "prong_c": 0.08}[q]) * (0.6 + 0.4 * sin(t * 1.3))

## The fan behind him: "#halo" 0 a fan, 1 a turning wheel; each crystal follows on its own spring
func _shape() -> void:
	var delta := minf(get_process_delta_time(), 0.05)
	var h: int = ix["halo"]
	_wheel = lerpf(_wheel, clampf(g[h].x, 0.0, 1.0), 1.0 - exp(-delta * 9.0))
	g[h] = Vector3.ZERO
	_spin += delta * lerpf(0.0, 4.6, _wheel)
	if _wheel < 0.02:
		_spin = lerpf(_spin, roundf(_spin / TAU) * TAU, 1.0 - exp(-delta * 3.0))
	r[h] += Vector3(-0.05 * clampf(acc.z * 0.1, -1.0, 1.0), 0, -0.05 * clampf(vel.x * 0.3 + turn * 0.4, -1.0, 1.0))
	for i in 7:
		var c := _fan[i]
		var fan := (i - 3) * (0.40 + 0.02 * sin(t * 0.8)) + clampf(-turn * 0.10, -0.25, 0.25)
		var a := lerpf(fan, i * TAU / 7.0 - PI * 6.0 / 7.0 + _spin, _wheel)
		var rad := lerpf(1.28 + 0.34 * absf(sin(fan)), 1.55, _wheel) + 0.06 * sin(t * 1.7 + i * 1.3)
		var to := Vector3(sin(a) * rad, cos(a) * rad - 0.15 * (1.0 - _wheel) + 0.35 * _wheel, -0.03 - 0.05 * absf(i - 3)) - off[c]
		if m[c] == Vector3.ZERO and _fan_v[i] == Vector3.ZERO:
			_fan_v[i] = to
		_fan_v[i] = _fan_v[i].lerp(to, 1.0 - exp(-delta * (16.0 - absf(i - 3) * 2.0)))
		m[c] += _fan_v[i]
		r[c] += Vector3(0.05 * sin(t * 1.1 + i), 0.12 * sin(t * 0.9 + i * 2.0), (i - 3) * 0.40 - a)

## The legs reach for their feet
func _place(i: int) -> bool:
	if _dead_t > 1.35 and i in _fan:   # nothing holds them up any more: each falls by itself
		var k := _fan.find(i)
		if _fell.size() <= k:
			_fell.append(P[i])
		var u := maxf(0.0, _dead_t - 1.35 - 0.05 * absf(k - 3))
		var down := _fell[k].y - 7.0 * u * u
		var lies := clampf(1.0 - (down - 0.3) / maxf(_fell[k].y - 0.3, 0.1), 0.0, 1.0)
		P[i] = Vector3(_fell[k].x + (k - 3) * 0.35 * lies, maxf(down, 0.2), _fell[k].z - 0.5 * lies)
		W[i] = Quaternion.from_euler(Vector3(-1.45 * lies, (k - 3) * 0.5 * lies, (k - 3) * -0.4 * (1.0 - lies)))
		return true
	var s := 0 if i == ix["thigh_l"] else (1 if i == ix["thigh_r"] else -1)
	if s < 0:
		return i in [ix["shin_l"], ix["foot_l"], ix["shin_r"], ix["foot_r"]]
	var n := "_l" if s == 0 else "_r"
	var b: int = ix["foot" + n]
	var f: Dictionary = _feet[s]
	var inv := _where().affine_inverse()
	var u: float = f["u"]
	var at := inv * (f["at"] as Vector3)
	var lift := sin(PI * u) if u < 1.0 else 0.0
	var behind := clampf((-0.25 - at.z) * 0.9, 0.0, 0.7) if u >= 1.0 else 0.55 * (1.0 - u) * (1.0 - u)   # rolls onto its toes
	at.y = FOOT.y + LIFT * lift * (0.75 + 0.25 * lift) + behind * 0.30
	at += m[b]
	var yaw := angle_difference(_where().basis.get_euler().y, float(f["yaw"])) + (0.12 if s == 0 else -0.12)
	var tip := behind - (0.28 * sin(PI * u) * u if u < 1.0 else 0.0)
	_leg(i, ix["shin" + n], b, at, Vector3(0.12 if s == 0 else -0.12, 0.0, 1.0), Quaternion(Vector3.UP, yaw) * Quaternion(Vector3.RIGHT, tip) * Quaternion.from_euler(r[b]))
	return true

func _landed(i: int, speed: float) -> void:
	_drop_v -= 1.0 + 0.45 * minf(speed, 3.5)
	if not in_world() or speed < 0.8 or _veil > 0.0:
		return
	var at: Vector3 = _feet[i]["at"]
	CrystalFx.dust(at + Vector3(0, 0.15, 0), 7, 2.6)
	CrystalFx.sound("thud", -15.0, 0.85, at)
	shake(0.10, 13.0)

func _cue(what: String) -> void:
	var here := _where().origin if in_world() else Vector3.ZERO
	match what:
		"gather":
			flare(0.6)
			CrystalFx.motes(spot("core"), 22, 1.4, 2.4, CrystalFx.BLUE)
		"fire":
			flare(2.2)
			var tip := spot("lance", Vector3(0, -2.2, 0))
			CrystalFx.light(tip, CrystalFx.BLUE, 5.0, 11.0, 0.35)
			CrystalFx.shards(tip, 12, 7.0, 0.6)
			shake(0.18)
		"burst":
			flare(2.4)
			CrystalFx.light(spot("core") + Vector3(0, 0, 0), CrystalFx.BLUE, 6.0, 14.0, 0.5)
			CrystalFx.shards(spot("core"), 18, 9.0, 0.8)
			shake(0.2)
		"throw":
			flare(1.6)
			CrystalFx.shards(spot("halo", Vector3(0, 1.4, 0.4)), 18, 8.0, 0.8)
		"pulse":
			flare(1.4)
			var tip := _tip()
			CrystalFx.light(tip + Vector3(0, 0.6, 0), CrystalFx.BLUE, 3.5, 9.0, 0.3)
			CrystalFx.shards(tip, 12, 5.0, 0.6)
		"stab":
			flare(1.5)
			CrystalFx.grow("spikes", _tip(), 1.1, randf() * TAU, 0.1, 1.6)
			_quake(_tip(), 0.35)
		"plant":
			_quake(spot("shield", Vector3(0, -1.4, 0.2)), 0.35)
		"slam_l":
			var at := here + _where().basis.z * 2.4
			CrystalFx.grow("spikes", Vector3(at.x, here.y, at.z), 1.35, randf() * TAU, 0.09, 0.5)
			_quake(at, 0.4)
		"slam_both":
			var at := here + _where().basis.z * 2.6
			CrystalFx.grow("spikes", Vector3(at.x, here.y, at.z), 2.1, randf() * TAU, 0.1, 0.7)
			CrystalFx.light(at + Vector3(0, 1, 0), CrystalFx.BLUE, 5.0, 12.0, 0.4)
			_quake(at, 0.55)
		"sweep":
			CrystalFx._quiet(func(main): Fx.slash(main, here + Vector3(0, 1.5, 0), _where().basis.get_euler().y, 4.4, 2.6, CrystalFx.BLUE))
			CrystalFx.sound("slide", -5.0, 0.55, here)
			shake(0.15, 12.0)
		"whoosh":
			CrystalFx.sound("slide", -9.0, 0.45, here)
		"clash":
			var at := (spot("shield") + spot("lance", Vector3(0, -1.0, 0))) * 0.5
			CrystalFx.sparks(at, Color(0.8, 0.95, 1.0), 22, 6.0)
			CrystalFx.sound("hit", -1.0, 0.45, here)
			flare(1.0)
		"surge":
			flare(3.0)
			CrystalFx.shards(spot("core"), 40, 13.0, 1.1)
			CrystalFx.light(spot("core"), CrystalFx.BLUE, 8.0, 18.0, 0.9)
			CrystalFx.grow("spikes", here, 3.0, randf() * TAU, 0.12, 0.9)
			CrystalFx.sound("voice_boss2", 0.0, 0.9, here)
			shake(0.5, 34.0)
		"dim":
			heat_to = 0.45
		"lit":
			heat_to = 1.0
			flare(0.8)
		"asleep":
			heat = 0.1
			heat_to = 0.1
		"wake":
			heat_to = 1.0
			flare(1.2)
			CrystalFx.sound("mega", -9.0, 0.5, here)
			CrystalFx.shards(here + Vector3(0, 1.0, 0), 18, 5.0, 0.7)
		"crack":
			heat_to = 0.4
			flare(1.8)
			CrystalFx.shards(spot("chest", Vector3(0, 0.2, 0.9)), 40, 10.0, 1.0)
			CrystalFx.sound("hit", 1.0, 0.4, here)
			shake(0.3)
		"drop":
			_quake(here + _where().basis * Vector3(-0.7, 0.2, 0.3), 0.45)
		"out":
			heat_to = 0.0
			CrystalFx.sound("hound_die", -6.0, 0.45, here)
		"fall":
			CrystalFx.shards(here + Vector3(0, 1.4, 0) + _where().basis.z * 1.2, 40, 9.0, 1.1)
			_quake(here + _where().basis.z * 1.4, 0.7)
		"crumble":
			CrystalFx.motes(here + Vector3(0, 0.8, 0), 40, 2.2, 3.0, CrystalFx.BLUE)
			CrystalFx.sound("enemy_die", -4.0, 0.5, here)

func _tip() -> Vector3:
	var at := spot("lance", Vector3(0, -2.0, 0))
	return Vector3(at.x, _where().origin.y, at.z)

func _quake(at: Vector3, k: float) -> void:
	CrystalFx.dust(Vector3(at.x, _where().origin.y + 0.3, at.z), 18, 6.0)
	CrystalFx.sound("slam_big", -6.0, 0.9, at)
	shake(k)

func _settle(delta: float) -> void:
	if not alive and _dead_t > 2.3:   # what is left goes to dust and light
		_gone = move_toward(_gone, 1.0, delta / 0.9)

func beam_from(middle: bool) -> Vector3:
	return spot("core") if middle else spot("lance", Vector3(0, -2.2, 0))
