extends "res://boss_motion.gd"
## The Lantern Keeper (2026-12-26). He never touches the floor: he hangs in the air, leans into where he is going and the
## robe comes after. Eight strips of it, four lanterns on their chains and his hat swing by themselves, pushed by
## how he really moves. The staff stays upright in his hand unless a blow takes it ("#staff" 1: it goes with the hand).
## "#hips" is how far the robe flies out.

var _bob: PackedVector3Array        # the four lanterns (world), and how they fly
var _bob_v: PackedVector3Array
var _chains: PackedInt32Array
var _lamps: PackedInt32Array
var _souls: PackedInt32Array
var _strip: PackedInt32Array        # 8 x 3
var _out: PackedVector3Array        # which way each hangs outwards
var _tilt: PackedVector3Array       # how the robe trails, one for each height, and its speed
var _tilt_v: PackedVector3Array
var _soul := PackedFloat32Array([1, 1, 1, 1])    # each lantern's flame: 1 there, 0 gone
var _soul_to := PackedFloat32Array([1, 1, 1, 1])
var _flare := 0.0
var _hat := Vector3.ZERO
var _hat_v := Vector3.ZERO
var _soul_t := 0.0
var _new := 0.0                      # comes together after stepping through the dark
var _old := false

func _file() -> String: return "res://models/enemies/lantern_keeper.glb"
func _name() -> String: return "lantern_keeper"

func _clips() -> Dictionary:
	return {
	# the staff comes down in front of him, lantern and all
	"swing_r": {"keys": [["w", 0.0, {}],
		["w", 0.62, {"hips": [-10, -14, 0], "spine": [-8, -10, 0], "chest": [-14, -18, 4], "arm_r": [-148, 0, -20], "fore_r": [-30, 0, 0], "hand_r": [-10, 0, 0], "staff": [-34, 0, 0], "arm_l": [-40, 0, 40], "fore_l": [-60, 0, 0], "head": [14, 14, 0], "@hips": [0, 0.45, -0.25], "#hips": 0.25}, "out"],
		["w", 0.82, {"hips": [-12, -16, 0], "spine": [-9, -11, 0], "chest": [-16, -20, 4], "arm_r": [-156, 0, -20], "fore_r": [-34, 0, 0], "hand_r": [-12, 0, 0], "staff": [-44, 0, 0], "arm_l": [-44, 0, 44], "fore_l": [-64, 0, 0], "head": [16, 16, 0], "@hips": [0, 0.55, -0.32], "#hips": 0.3}],
		["e", 0.0, {"hips": [18, 10, 0], "spine": [16, 6, 0], "chest": [26, 12, 0], "arm_r": [-58, 14, 0], "fore_r": [-14, 0, 0], "hand_r": [10, 0, 0], "staff": [66, 0, 0], "arm_l": [36, 0, 34], "fore_l": [-30, 0, 0], "head": [-26, -8, 0], "jaw": [24, 0, 0], "@hips": [0, -0.55, 0.45], "#hips": 0.9}, "in"],
		["e", 0.24, {"hips": [16, 10, 0], "spine": [14, 6, 0], "chest": [23, 12, 0], "arm_r": [-54, 14, 0], "fore_r": [-16, 0, 0], "hand_r": [8, 0, 0], "staff": [60, 0, 0], "arm_l": [32, 0, 34], "fore_l": [-30, 0, 0], "head": [-22, -8, 0], "jaw": [16, 0, 0], "@hips": [0, -0.48, 0.42], "#hips": 0.5}],
		["e", 0.75, {}]], "cues": [["w", 0.82, "whoosh"], ["e", 0.0, "slam"]]},
	# claws, right round himself
	"swing_l": {"keys": [["w", 0.0, {}],
		["w", 0.70, {"hips": [4, -46, 0], "spine": [4, -16, 0], "chest": [8, -24, 0], "arm_l": [-70, -50, 0], "fore_l": [-70, 0, 0], "hand_l": [0, 0, 10], "claw_l": [-30, 0, 0], "arm_r": [10, 0, -30], "head": [0, 60, 0], "@hips": [0, -0.35, -0.1], "#hips": -0.2}, "out"],
		["w", 0.84, {"hips": [5, -54, 0], "spine": [5, -18, 0], "chest": [9, -26, 0], "arm_l": [-74, -56, 0], "fore_l": [-76, 0, 0], "hand_l": [0, 0, 12], "claw_l": [-34, 0, 0], "arm_r": [12, 0, -32], "head": [0, 68, 0], "@hips": [0, -0.40, -0.14], "#hips": -0.2}],
		["e", 0.06, {"hips": [4, 190, 0], "spine": [4, 16, 0], "chest": [6, 24, 0], "arm_l": [-24, 0, 78], "fore_l": [-8, 0, 0], "hand_l": [0, 0, 0], "claw_l": [16, 0, 0], "fing_l": [10, 0, 0], "arm_r": [-10, 0, -56], "jaw": [22, 0, 0], "@hips": [0, 0.10, 0.1], "#hips": 1.2}, "in"],
		["e", 0.34, {"hips": [2, 360, 0], "spine": [2, 10, 0], "chest": [4, 16, 0], "arm_l": [-10, 0, 60], "fore_l": [-16, 0, 0], "claw_l": [8, 0, 0], "arm_r": [-6, 0, -36], "jaw": [10, 0, 0], "@hips": [0, 0.05, 0.05], "#hips": 0.7}, "out"],
		["e", 0.8, {"hips": [0, 360, 0]}]], "cues": [["w", 0.84, "whoosh"], ["e", 0.0, "claw"]]},
	# up, and down on you with everything
	"swing_both": {"keys": [["w", 0.0, {}],
		["w", 0.66, {"hips": [-6, 0, 0], "spine": [-10, 0, 0], "chest": [-18, 0, 0], "arm_l": [-140, 0, 34], "arm_r": [-130, 0, -34], "fore_l": [-30, 0, 0], "fore_r": [-20, 0, 0], "claw_l": [-20, 0, 0], "head": [20, 0, 0], "@hips": [0, 1.25, -0.1], "#hips": 0.5}, "out"],
		["w", 0.84, {"hips": [-7, 0, 0], "spine": [-11, 0, 0], "chest": [-20, 0, 0], "arm_l": [-146, 0, 34], "arm_r": [-136, 0, -34], "fore_l": [-34, 0, 0], "fore_r": [-24, 0, 0], "claw_l": [-24, 0, 0], "head": [24, 0, 0], "@hips": [0, 1.4, -0.12], "#hips": 0.55}],
		["e", 0.0, {"hips": [14, 0, 0], "spine": [16, 0, 0], "chest": [28, 0, 0], "arm_l": [-58, 0, 10], "arm_r": [-62, 0, -10], "fore_l": [-8, 0, 0], "fore_r": [-14, 0, 0], "claw_l": [10, 0, 0], "head": [-30, 0, 0], "jaw": [30, 0, 0], "@hips": [0, -0.70, 0.25], "#hips": 1.3}, "in"],
		["e", 0.28, {"hips": [12, 0, 0], "spine": [14, 0, 0], "chest": [24, 0, 0], "arm_l": [-52, 0, 12], "arm_r": [-56, 0, -12], "fore_l": [-12, 0, 0], "fore_r": [-18, 0, 0], "claw_l": [6, 0, 0], "head": [-24, 0, 0], "jaw": [18, 0, 0], "@hips": [0, -0.60, 0.22], "#hips": 0.7}],
		["e", 0.85, {}]], "cues": [["w", 0.84, "whoosh"], ["e", 0.0, "slam"]]},
	# he pulls the grave light up out of the ground
	"hands": {"keys": [["a", 0.0, {}],
		["a", 0.30, {"hips": [10, 0, 0], "spine": [14, -6, 0], "chest": [22, -12, 0], "arm_l": [-34, -10, 6], "fore_l": [-10, 0, 0], "hand_l": [30, 0, 0], "claw_l": [26, 0, 0], "fing_l": [16, 0, 0], "arm_r": [10, 0, -14], "head": [-12, 6, 0], "@hips": [0, -0.35, 0.10]}, "out"],
		["a", 0.62, {"hips": [-4, 0, 0], "spine": [-6, 4, 0], "chest": [-12, 10, 0], "arm_l": [-112, 0, 16], "fore_l": [-46, 0, 0], "hand_l": [-20, 0, 0], "claw_l": [-34, 0, 0], "fing_l": [-20, 0, 0], "arm_r": [14, 0, -20], "head": [6, -6, 0], "jaw": [16, 0, 0], "@hips": [0, 0.25, -0.05], "#hips": 0.4}, "back"],
		["a", 0.9, {"hips": [2, 0, 0], "spine": [4, 0, 0], "chest": [6, 0, 0], "arm_l": [-76, 0, 12], "fore_l": [-38, 0, 0], "hand_l": [6, 0, 0], "claw_l": [4, 0, 0], "arm_r": [12, 0, -18], "@hips": [0, 0.0, 0.0]}],
		["a", 1.12, {"hips": [-4, 0, 0], "spine": [-5, 4, 0], "chest": [-10, 10, 0], "arm_l": [-110, 0, 16], "fore_l": [-46, 0, 0], "hand_l": [-20, 0, 0], "claw_l": [-34, 0, 0], "arm_r": [14, 0, -20], "@hips": [0, 0.2, 0.0], "#hips": 0.3}, "back"],
		["a", 1.40, {"hips": [2, 0, 0], "spine": [4, 0, 0], "chest": [6, 0, 0], "arm_l": [-76, 0, 12], "fore_l": [-38, 0, 0], "hand_l": [6, 0, 0], "claw_l": [4, 0, 0], "arm_r": [12, 0, -18]}],
		["a", 1.62, {"hips": [-4, 0, 0], "spine": [-5, 4, 0], "chest": [-10, 10, 0], "arm_l": [-110, 0, 16], "fore_l": [-46, 0, 0], "hand_l": [-20, 0, 0], "claw_l": [-34, 0, 0], "arm_r": [14, 0, -20], "@hips": [0, 0.2, 0.0], "#hips": 0.3}, "back"],
		["a", 2.2, {}]], "cues": [["a", 0.5, "raise"]]},
	# opens his hand and lets three go
	"wisps": {"keys": [["w", 0.0, {}],
		["w", 0.60, {"hips": [0, -14, 0], "spine": [-4, -10, 0], "chest": [-8, -20, 0], "arm_l": [-62, -46, 0], "fore_l": [-92, 0, 0], "hand_l": [-30, 0, 0], "claw_l": [-40, 0, 0], "fing_l": [-24, 0, 0], "head": [12, 14, 0], "@hips": [0, 0.12, -0.18]}, "out"],
		["w", 0.85, {"hips": [0, -17, 0], "spine": [-5, -11, 0], "chest": [-9, -23, 0], "arm_l": [-64, -52, 0], "fore_l": [-98, 0, 0], "hand_l": [-34, 0, 0], "claw_l": [-46, 0, 0], "fing_l": [-28, 0, 0], "head": [14, 16, 0], "@hips": [0, 0.15, -0.22]}],
		["w", 1.0, {"hips": [4, 14, 0], "spine": [6, 10, 0], "chest": [12, 18, 0], "arm_l": [-84, 18, 10], "fore_l": [-8, 0, 0], "hand_l": [-34, 0, 0], "claw_l": [14, 0, 0], "fing_l": [10, 0, 0], "head": [-8, -10, 0], "jaw": [20, 0, 0], "@hips": [0, -0.05, 0.28], "#hips": 0.4}, "in"],
		["e", 0.3, {"hips": [4, 14, 0], "spine": [5, 10, 0], "chest": [10, 18, 0], "arm_l": [-80, 20, 12], "fore_l": [-12, 0, 0], "hand_l": [-30, 0, 0], "claw_l": [8, 0, 0], "head": [-7, -10, 0], "jaw": [8, 0, 0], "@hips": [0, -0.03, 0.22]}],
		["e", 0.85, {}]], "cues": [["a", 0.03, "gather_l"], ["w", 0.97, "let_go"]]},
	# strikes the floor with the foot of his staff
	"ward": {"keys": [["a", 0.0, {}],
		["a", 0.34, {"spine": [-6, 0, 0], "chest": [-12, 0, 0], "arm_r": [-96, 10, -8], "fore_r": [-52, 0, 0], "arm_l": [-20, 0, 34], "head": [10, 0, 0], "@hips": [0, 0.45, -0.1], "#hips": 0.2}, "out"],
		["a", 0.50, {"hips": [8, 0, 0], "spine": [10, 0, 0], "chest": [18, 0, 0], "arm_r": [-44, 14, 0], "fore_r": [-20, 0, 0], "arm_l": [20, 0, 46], "head": [-14, 0, 0], "jaw": [24, 0, 0], "@hips": [0, -0.42, 0.1], "#hips": 1.2}, "in"],
		["w", 1.0, {"hips": [6, 0, 0], "spine": [8, 0, 0], "chest": [14, 0, 0], "arm_r": [-42, 14, 0], "fore_r": [-22, 0, 0], "arm_l": [-30, 0, 56], "fore_l": [-30, 0, 0], "claw_l": [-24, 0, 0], "head": [-10, 0, 0], "jaw": [10, 0, 0], "@hips": [0, -0.34, 0.1], "#hips": 0.6}],
		["e", 0.5, {}]], "cues": [["a", 0.32, "whoosh"], ["a", 0.50, "knock"]]},
	# holds the lantern out: the light in it goes where he turns
	"beam": {"keys": [["a", 0.0, {}],
		["a", 0.45, {"hips": [-6, 0, 0], "spine": [-8, 0, 0], "chest": [-14, 0, 0], "arm_r": [-110, 0, -12], "fore_r": [-40, 0, 0], "staff": [-14, 0, 0], "arm_l": [-70, 0, 10], "fore_l": [-60, 0, 0], "head": [10, 0, 0], "@hips": [0, 0.40, -0.25]}, "out"],
		["a", 0.95, {"hips": [8, 0, 0], "spine": [10, 0, 0], "chest": [14, 8, 0], "arm_r": [-84, 26, 0], "fore_r": [-14, 0, 0], "staff": [54, 14, 0], "arm_l": [-92, -34, 0], "fore_l": [-30, 0, 0], "hand_l": [-20, 0, 0], "claw_l": [-20, 0, 0], "head": [-16, 0, 0], "@hips": [0, 0.10, 0.10], "#hips": 0.3}],
		["e", -0.1, {"hips": [10, 0, 0], "spine": [11, 0, 0], "chest": [16, 8, 0], "arm_r": [-84, 26, 0], "fore_r": [-12, 0, 0], "staff": [56, 14, 0], "arm_l": [-94, -34, 0], "fore_l": [-28, 0, 0], "hand_l": [-20, 0, 0], "claw_l": [-24, 0, 0], "head": [-18, 0, 0], "jaw": [18, 0, 0], "@hips": [0, 0.14, 0.10], "#hips": 0.6}],
		["e", 0.55, {}]], "cues": [["a", 0.05, "gather"], ["a", 1.0, "shine"]]},
	# rings of grave light: he draws them in the air, then presses them down
	"grave": {"keys": [["a", 0.0, {}],
		["a", 0.55, {"spine": [-10, 0, 0], "chest": [-20, 0, 0], "arm_l": [-126, 0, 44], "arm_r": [-112, 0, -44], "fore_l": [-20, 0, 0], "fore_r": [-14, 0, 0], "claw_l": [-30, 0, 0], "head": [-16, 0, 0], "jaw": [26, 0, 0], "@hips": [0, 0.75, 0], "#hips": 0.5}, "out"],
		["a", 1.15, {"hips": [0, 180, 0], "spine": [-8, 0, 0], "chest": [-16, 0, 0], "arm_l": [-116, 0, 60], "arm_r": [-104, 0, -60], "fore_l": [-20, 0, 0], "fore_r": [-14, 0, 0], "claw_l": [-30, 0, 0], "head": [-12, 0, 0], "jaw": [20, 0, 0], "@hips": [0, 0.85, 0], "#hips": 0.9}, "in"],
		["a", 1.75, {"hips": [0, 360, 0], "spine": [-10, 0, 0], "chest": [-18, 0, 0], "arm_l": [-130, 0, 40], "arm_r": [-116, 0, -40], "fore_l": [-20, 0, 0], "fore_r": [-14, 0, 0], "claw_l": [-30, 0, 0], "head": [4, 0, 0], "jaw": [20, 0, 0], "@hips": [0, 0.85, 0], "#hips": 0.7}, "out"],
		["a", 2.05, {"hips": [10, 360, 0], "spine": [12, 0, 0], "chest": [22, 0, 0], "arm_l": [-46, 0, 30], "arm_r": [-46, 0, -20], "fore_l": [-16, 0, 0], "fore_r": [-14, 0, 0], "hand_l": [-40, 0, 0], "head": [-18, 0, 0], "jaw": [10, 0, 0], "@hips": [0, -0.35, 0.1], "#hips": 0.9}, "in"],
		["w", 1.0, {"hips": [8, 360, 0], "spine": [10, 0, 0], "chest": [18, 0, 0], "arm_l": [-42, 0, 32], "arm_r": [-42, 0, -20], "fore_l": [-18, 0, 0], "fore_r": [-16, 0, 0], "hand_l": [-36, 0, 0], "head": [-14, 0, 0], "@hips": [0, -0.28, 0.1], "#hips": 0.4}],
		["e", 0.6, {"hips": [0, 360, 0]}]], "cues": [["a", 0.5, "raise"], ["a", 2.05, "press"]]},
	# walls of hands: he waves them through, one side and the other
	"wraiths": {"keys": [["a", 0.0, {}],
		["a", 0.40, {"hips": [0, 24, 0], "spine": [0, 14, 0], "chest": [-6, 30, 6], "arm_l": [-70, 40, 40], "fore_l": [-30, 0, 0], "hand_l": [0, 0, 20], "arm_r": [10, 0, -20], "head": [0, -30, 0], "@hips": [0.2, 0.2, 0], "#hips": 0.2}, "out"],
		["a", 0.85, {"hips": [4, -26, 0], "spine": [4, -14, 0], "chest": [8, -34, -6], "arm_l": [-84, -48, 0], "fore_l": [-14, 0, 0], "hand_l": [0, 0, -20], "claw_l": [10, 0, 0], "arm_r": [16, 0, -30], "head": [0, 34, 0], "jaw": [24, 0, 0], "@hips": [-0.2, -0.05, 0.15], "#hips": 0.7}],
		["a", 1.40, {"hips": [0, 0, 0], "chest": [-12, 0, 0], "spine": [-6, 0, 0], "arm_l": [-120, 0, 20], "fore_l": [-40, 0, 0], "arm_r": [-90, 0, -20], "fore_r": [-20, 0, 0], "head": [8, 0, 0], "@hips": [0, 0.4, -0.1], "#hips": 0.3}],
		["a", 1.85, {"hips": [4, 26, 0], "spine": [6, 14, 0], "chest": [12, 34, 0], "arm_l": [-60, 20, 50], "fore_l": [-14, 0, 0], "claw_l": [10, 0, 0], "arm_r": [-76, 40, 0], "fore_r": [-20, 0, 0], "head": [0, -34, 0], "jaw": [24, 0, 0], "@hips": [0.2, -0.1, 0.15], "#hips": 0.8}],
		["e", 0.6, {}]], "cues": [["a", 0.1, "raise"], ["a", 0.8, "whoosh"], ["a", 1.8, "whoosh"]]},
	# swings the lantern round his head, faster and faster: the light runs outwards
	"whirl": {"keys": [["a", 0.0, {}],
		["a", 0.55, {"hips": [0, -40, 0], "spine": [-4, -12, 0], "chest": [-8, -20, 0], "arm_r": [-60, -30, -60], "fore_r": [-20, 0, 0], "staff": [0, 0, 38], "arm_l": [-40, 0, 30], "fore_l": [-60, 0, 0], "head": [0, 30, 0], "@hips": [0, -0.25, 0], "#hips": 0.1}, "out"],
		["a", 1.35, {"hips": [0, 360, 0], "spine": [0, 0, 0], "chest": [0, 10, 0], "arm_r": [-50, 0, -86], "fore_r": [-6, 0, 0], "staff": [0, 0, 62], "arm_l": [-20, 0, 74], "fore_l": [-10, 0, 0], "@hips": [0, 0.35, 0], "#hips": 1.2}, "in"],
		["e", 0.0, {"hips": [0, 1440, 0], "chest": [0, 10, 0], "arm_r": [-50, 0, -86], "fore_r": [-6, 0, 0], "staff": [0, 0, 66], "arm_l": [-20, 0, 74], "fore_l": [-10, 0, 0], "jaw": [20, 0, 0], "@hips": [0, 0.45, 0], "#hips": 1.6}, "line"],
		["e", 0.6, {"hips": [0, 1800, 0], "arm_r": [-20, 0, -20], "arm_l": [-10, 0, 20], "#hips": 0.7}, "out"],
		["e", 1.0, {"hips": [0, 1800, 0]}]], "cues": [["a", 0.05, "gather"], ["a", 0.7, "whoosh"], ["a", 1.2, "whoosh"], ["a", 1.7, "whoosh"], ["a", 2.2, "whoosh"]]},
	# his souls go into the lanterns outside and he with them
	"hide": {"keys": [["a", 0.0, {}],
		["a", 0.30, {"spine": [-10, 0, 0], "chest": [-20, 0, 0], "arm_l": [-30, 0, 80], "arm_r": [-30, 0, -80], "claw_l": [-20, 0, 0], "head": [-24, 0, 0], "jaw": [34, 0, 0], "@hips": [0, 0.7, 0], "#hips": 1.3}, "out"],
		["a", 0.95, {"hips": [10, 0, 0], "spine": [16, 0, 0], "chest": [28, 0, 0], "arm_l": [-60, -50, 0], "arm_r": [-46, 20, 0], "fore_l": [-70, 0, 0], "fore_r": [-40, 0, 0], "head": [26, 0, 0], "@hips": [0, 0.1, 0], "#hips": -0.2}],
		["a", 1.5, {"hips": [6, 0, 0], "spine": [10, 0, 0], "chest": [16, 0, 0], "arm_l": [-40, -30, 0], "fore_l": [-60, 0, 0], "head": [10, 0, 0]}],
		["a", 2.2, {}]], "cues": [["a", 0.25, "scream"]]},
	"spent": {"blend": 0.3, "keys": [["a", 0.0, {}],
		["a", 0.40, {"hips": [10, 0, 0], "spine": [16, 0, 4], "chest": [28, 6, 4], "arm_l": [-46, 0, 2], "fore_l": [-6, 0, 0], "arm_r": [-52, 10, -4], "fore_r": [-20, 0, 0], "head": [26, 0, 10], "jaw": [20, 0, 0], "@hips": [0, -0.45, 0.05], "#hips": -0.2}, "back"],
		["w", 0.8, {"hips": [9, 0, 0], "spine": [13, 0, 3], "chest": [23, -4, 3], "arm_l": [-40, 0, 2], "fore_l": [-6, 0, 0], "arm_r": [-48, 10, -4], "fore_r": [-22, 0, 0], "head": [20, 0, -8], "jaw": [12, 0, 0], "@hips": [0, -0.38, 0.05], "#hips": -0.2}],
		["e", 0.25, {}]], "cues": [["a", 0.0, "dim"], ["e", -0.1, "lit"]]},
	"kneel": {"blend": 0.12, "keys": [["a", 0.0, {}],
		["a", 0.16, {"hips": [-14, 24, 0], "spine": [-16, 10, 8], "chest": [-26, 18, 12], "arm_l": [-30, 0, 90], "arm_r": [-20, 0, -60], "claw_l": [-20, 0, 0], "head": [-30, -20, 0], "jaw": [36, 0, 0], "@hips": [0, 0.3, -0.35], "#hips": 1.0}, "out"],
		["a", 0.62, {"hips": [22, 0, 0], "spine": [20, 0, 0], "chest": [30, 0, 4], "arm_l": [-70, 0, 14], "fore_l": [-4, 0, 0], "hand_l": [-40, 0, 0], "arm_r": [-96, 14, 0], "fore_r": [-30, 0, 0], "head": [26, 0, 10], "jaw": [24, 0, 0], "@hips": [0, -1.28, 0], "#hips": 1.1}, "in"],
		["a", 0.85, {"hips": [19, 0, 0], "spine": [17, 0, 0], "chest": [25, 0, 4], "arm_l": [-64, 0, 14], "fore_l": [-6, 0, 0], "hand_l": [-36, 0, 0], "arm_r": [-94, 14, 0], "fore_r": [-32, 0, 0], "head": [20, 0, 10], "jaw": [14, 0, 0], "@hips": [0, -1.20, 0], "#hips": 0.9}],
		["w", 0.55, {"hips": [21, 0, 0], "spine": [20, 0, 0], "chest": [30, 0, 0], "arm_l": [-70, 0, 14], "fore_l": [-6, 0, 0], "hand_l": [-40, 0, 0], "arm_r": [-96, 14, 0], "fore_r": [-32, 0, 0], "head": [28, 0, -8], "jaw": [8, 0, 0], "@hips": [0, -1.25, 0], "#hips": 0.9}],
		["w", 0.84, {"hips": [17, 0, 0], "spine": [15, 0, 0], "chest": [22, 0, 0], "arm_l": [-60, 0, 14], "fore_l": [-8, 0, 0], "hand_l": [-34, 0, 0], "arm_r": [-94, 14, 0], "fore_r": [-36, 0, 0], "head": [12, 0, 0], "@hips": [0, -1.12, 0], "#hips": 0.8}],
		["e", 0.3, {}]], "cues": [["a", 0.0, "broken"], ["a", 0.58, "drop"], ["e", -0.45, "lit"]]},
	# one lantern after another lights up in the dark, then he straightens out of his robe
	"enter": {"blend": 0.0, "keys": [["a", 0.0, {"hips": [14, 0, 0], "spine": [24, 0, 0], "chest": [38, 0, 0], "arm_l": [-50, -30, 0], "fore_l": [-50, 0, 0], "arm_r": [-70, 14, 0], "fore_r": [-30, 0, 0], "head": [36, 0, 0], "@hips": [0, -1.2, 0], "#hips": 0.5}],
		["a", 1.0, {"hips": [14, 0, 0], "spine": [23, 0, 0], "chest": [36, 0, 0], "arm_l": [-50, -30, 0], "fore_l": [-50, 0, 0], "arm_r": [-70, 14, 0], "fore_r": [-30, 0, 0], "head": [34, 0, 0], "@hips": [0, -1.1, 0], "#hips": 0.4}],
		["a", 1.75, {"hips": [0, 0, 0], "spine": [2, 0, 0], "chest": [6, 0, 0], "arm_l": [-20, 0, 10], "fore_l": [-40, 0, 0], "arm_r": [-30, 0, -10], "fore_r": [-20, 0, 0], "head": [18, 0, 0], "@hips": [0, 0.35, 0], "#hips": 0.5}],
		["a", 2.15, {"spine": [-6, 0, 0], "chest": [-12, 0, 0], "arm_l": [-50, 0, 62], "fore_l": [-30, 0, 0], "hand_l": [-30, 0, 0], "claw_l": [-34, 0, 0], "arm_r": [-70, 0, -30], "fore_r": [-20, 0, 0], "head": [-10, 0, 0], "jaw": [30, 0, 0], "@hips": [0, 0.5, 0], "#hips": 0.9}, "out"],
		["a", 2.8, {"spine": [-4, 0, 0], "chest": [-9, 0, 0], "arm_l": [-44, 0, 54], "fore_l": [-36, 0, 0], "hand_l": [-24, 0, 0], "claw_l": [-24, 0, 0], "arm_r": [-64, 0, -28], "fore_r": [-24, 0, 0], "head": [-7, 0, 0], "jaw": [16, 0, 0], "@hips": [0, 0.4, 0], "#hips": 0.5}],
		["a", 3.4, {}]], "cues": [["a", 0.0, "dark"], ["a", 0.30, "soul0"], ["a", 0.55, "soul1"], ["a", 0.80, "soul2"], ["a", 1.10, "soul3"], ["a", 2.0, "scream"]]},
	# they go out one by one; nothing is left in the robe
	"die": {"blend": 0.1, "keys": [["a", 0.0, {}],
		["a", 0.18, {"hips": [-12, 0, 0], "spine": [-16, 0, 0], "chest": [-30, 0, 0], "arm_l": [-40, 0, 86], "arm_r": [-30, 0, -70], "claw_l": [-30, 0, 0], "head": [-34, 0, 0], "jaw": [44, 0, 0], "@hips": [0, 0.6, -0.2], "#hips": 1.4}, "out"],
		["a", 1.10, {"hips": [-8, 60, 0], "spine": [-12, 0, 0], "chest": [-22, 0, 8], "arm_l": [-60, 0, 60], "arm_r": [-40, 0, -50], "fore_l": [-40, 0, 0], "claw_l": [-40, 0, 0], "head": [-24, 0, 12], "jaw": [36, 0, 0], "@hips": [0, 0.8, -0.1], "#hips": 0.8}],
		["a", 1.60, {"hips": [16, 70, 0], "spine": [20, 0, 0], "chest": [32, 0, 0], "arm_l": [-60, 0, 10], "arm_r": [-70, 0, -10], "head": [30, 0, 0], "jaw": [30, 0, 0], "@hips": [0, -0.9, 0], "#hips": 1.0}, "in"],
		["a", 2.15, {"hips": [30, 74, 0], "spine": [30, 0, 0], "chest": [44, 0, 6], "arm_l": [-100, 0, 30], "arm_r": [-90, 0, -40], "fore_l": [-10, 0, 0], "staff": [70, 0, -30], "head": [30, 0, 20], "jaw": [36, 0, 0], "@hips": [0, -2.0, 0.2], "#hips": 1.9}, "in"],
		["a", 2.4, {"hips": [30, 74, 0], "spine": [32, 0, 0], "chest": [46, 0, 6], "arm_l": [-100, 0, 34], "arm_r": [-90, 0, -44], "fore_l": [-10, 0, 0], "staff": [78, 0, -34], "head": [32, 0, 24], "jaw": [36, 0, 0], "@hips": [0, -2.1, 0.2], "#hips": 2.0}, "out"]],
		"cues": [["a", 0.0, "scream"], ["a", 0.35, "out1"], ["a", 0.65, "out2"], ["a", 0.95, "out3"], ["a", 1.35, "out0"], ["a", 1.95, "drop"], ["a", 2.3, "ash"]]},
	}

func _instead(id: String) -> String:
	return {"cast": "grave", "point": "wisps", "moves": "wisps"}.get(id, "")

func _swing_name(_which: float) -> String:
	return ["swing_r", "swing_l", "swing_both"][_swings % 3]

func _made() -> void:
	death_secs = 3.3
	for k in ["m", "a", "b", "c"]:
		_chains.append(ix["chain_" + k])
		_lamps.append(ix["lamp_" + k])
		_souls.append(ix["soul_" + k])
	_bob.resize(4)
	_bob_v.resize(4)
	_tilt.resize(3)
	_tilt_v.resize(3)
	for i in 8:
		var o := (rest[ix["robe_%d_1" % i]] - rest[ix["hips"]]) * Vector3(1, 0, 1)
		_out.append(o.normalized())
		for j in 3:
			_strip.append(ix["robe_%d_%d" % [i, j]])

func reuse() -> void:
	super()
	_soul.fill(1.0)
	_soul_to.fill(1.0)

func veil(on: bool) -> void:
	super(on)
	_soul_to.fill(0.0 if on else 1.0)
	if on:
		play("hide", 1.0)

func _where() -> Transform3D:
	return get_global_transform_interpolated() if in_world() else Transform3D.IDENTITY

func _landed_here() -> void:
	for i in 4:
		_bob[i] = _where() * (rest[_lamps[i]] + Vector3(0, -0.5, 0))
		_bob_v[i] = Vector3.ZERO
	if _old and alive and in_world():
		_new = 1.0
	_old = in_world()

func _stand(delta: float) -> void:
	var speed := Vector2(vel.x, vel.z).length()
	var go := clampf(speed / 3.0, 0.0, 1.0)
	var h: int = ix["hips"]
	var float_ := 0.11 * sin(t * 1.25) + 0.035 * sin(t * 2.9)
	m[h] = Vector3(0.07 * sin(t * 0.7), 0.16 + float_ + 0.12 * go, 0)
	r[h] = Vector3(clampf(vel.z * 0.035 + acc.z * 0.008, -0.2, 0.3), look.x * 0.15, clampf(-vel.x * 0.035 - turn * 0.05, -0.25, 0.25))
	r[ix["spine"]] = Vector3(0.05 + 0.02 * sin(t * 1.25 - 0.4) + 0.05 * go, look.x * 0.2, 0.015 * sin(t * 0.7))
	r[ix["chest"]] = Vector3(0.06 + 0.03 * sin(t * 1.25 - 0.8) + 0.05 * go, look.x * 0.25, -0.02 * sin(t * 0.7 - 0.5))
	r[ix["neck"]] = Vector3(0.03, look.x * 0.15, 0)
	r[ix["head"]] = Vector3(clampf(look.y, -0.2, 0.5) * 0.7 - 0.08 * go + 0.025 * sin(t * 1.25 - 1.3), look.x * 0.4, 0.07 * sin(t * 0.43) * sin(t * 0.9))
	r[ix["jaw"]] = Vector3(0.04 + 0.05 * maxf(0.0, sin(t * 1.25 - 1.0)), 0, 0)
	r[ix["clav_l"]] = Vector3(0, 0, 0.03 * sin(t * 1.25))
	r[ix["clav_r"]] = Vector3(0, 0, -0.03 * sin(t * 1.25))
	r[ix["arm_l"]] = Vector3(-0.18 + 0.12 * go - 0.05 * sin(t * 1.25 - 0.9), 0, 0.10 + 0.04 * sin(t * 0.8))
	r[ix["fore_l"]] = Vector3(-0.55 - 0.08 * sin(t * 1.25 - 1.4), 0, 0)
	r[ix["hand_l"]] = Vector3(0.25 + 0.10 * sin(t * 0.9), 0, 0.1 * sin(t * 0.7))
	r[ix["fing_l"]] = Vector3(-0.15 + 0.16 * sin(t * 1.9), 0, 0)
	r[ix["claw_l"]] = Vector3(-0.25 + 0.20 * sin(t * 1.9 - 0.7), 0, 0)
	r[ix["arm_r"]] = Vector3(-0.40 - 0.10 * go - 0.03 * sin(t * 1.25 - 0.9), 0.1, -0.06)
	r[ix["fore_r"]] = Vector3(-0.42 - 0.03 * sin(t * 1.25), 0, 0)
	r[ix["staff"]] = Vector3(0.03 + 0.10 * go + 0.015 * sin(t * 0.8), 0, 0.025 * sin(t * 0.7))
	for n in ["_l", "_r"]:   # sleeves hang after the arm
		r[ix["slv" + n]] = Vector3(0.10 * sin(t * 1.25 - 2.0) + clampf(vel.z * 0.06, -0.3, 0.4), 0, 0)
	# the hat nods after the head, its tip after the hat
	var push := Vector3(clampf(acc.z * 0.02, -0.4, 0.4), 0, clampf(-acc.x * 0.02 - turn * 0.06, -0.4, 0.4))
	var dt := minf(delta, 0.03)
	_hat_v += ((push - _hat) * 90.0 - _hat_v * 8.0) * dt
	_hat = (_hat + _hat_v * dt).limit_length(0.6)
	r[ix["hat"]] = _hat * 0.35
	r[ix["tip_a"]] = _hat + Vector3(0.06 * sin(t * 1.25 - 2.0), 0, 0.05 * sin(t * 0.7))
	r[ix["tip_b"]] = _hat * 1.5 + Vector3(0.09 * sin(t * 1.25 - 2.7), 0, 0.08 * sin(t * 0.7 - 0.8))
	if _new > 0.0:
		_new = maxf(0.0, _new - delta * 4.0)
	_robe(dt, delta, go)

## The robe: how he moves pulls it back, lower parts later; and a slow wave runs down it
func _robe(dt: float, delta: float, go: float) -> void:
	var pull := Vector3(clampf(vel.z * 0.075 + acc.z * 0.012, -0.5, 0.5), 0, clampf(-vel.x * 0.075 - acc.x * 0.012, -0.5, 0.5))
	for j in 3:
		var to := pull * (0.35 if j == 0 else 0.6) if j == 0 else _tilt[j - 1] * 1.15
		_tilt_v[j] += ((to - _tilt[j]) * (80.0 - j * 18.0) - _tilt_v[j] * (9.0 - j)) * dt
		_tilt[j] = (_tilt[j] + _tilt_v[j] * dt).limit_length(0.7)

func _shape() -> void:
	var delta := minf(get_process_delta_time(), 0.05)
	var h: int = ix["hips"]
	_flare = lerpf(_flare, g[h].x + clampf(absf(turn) * 0.10, 0.0, 0.4), 1.0 - exp(-delta * 9.0))
	g[h] = Vector3.ZERO
	for i in 8:
		var o := _out[i]
		var a := i * TAU / 8.0
		for j in 3:
			var c := _strip[i * 3 + j]
			var wave := 0.045 * (j + 1) * sin(t * 1.9 - j * 0.9 + a * 2.0) + 0.02 * (j + 1) * sin(t * 3.7 - j * 1.1 - a * 3.0)
			var f := wave + _flare * (0.20 - 0.02 * j)
			r[c] = Vector3(-o.z * f, 0, o.x * f) + _tilt[j] - r[h] * Vector3(0.45, 0, 0.45) * (1.0 if j == 0 else 0.0)
			r[c].y = 0.0
	_soul_t += delta
	for i in 4:
		_soul[i] = move_toward(_soul[i], _soul_to[i], delta * 3.0)
		var s := _souls[i]
		g[s].x += _soul[i] * (1.0 + 0.10 * sin(t * 11.0 + i * 2.0) * sin(t * 6.3 + i)) - 1.0
		r[s] = Vector3(0, t * 0.6 + i, 0)

## Staff and lanterns find their own way
func _place(i: int) -> bool:
	if i == ix["staff"]:
		var p := par[i]
		var k := clampf(g[i].x, 0.0, 1.0)
		g[i] = Vector3.ZERO
		var body := Quaternion(Vector3.UP, r[ix["hips"]].y + r[ix["chest"]].y + r[ix["spine"]].y)
		W[i] = (body * Quaternion.from_euler(r[i])).slerp(W[p], k)
		P[i] = P[p] + W[p] * off[i]
		return true
	var c := _chains.find(i)
	if c >= 0:
		var p := par[i]
		P[i] = P[p] + W[p] * off[i]
		var xf := _where()
		var top := xf * P[i]
		var size := xf.basis.get_scale().y
		var len_ := (off[_lamps[c]].length() + 0.45) * size
		var dt := minf(_dt, 0.034)
		var v := _bob_v[c]
		v.y -= 24.0 * size * dt
		v += Vector3(sin(t * 1.1 + c * 1.9), 0, cos(t * 0.83 + c * 2.7)) * 0.9 * dt
		v *= exp(-2.6 * dt)
		var was := _bob[c]
		var at := was + v * dt
		var d := at - top
		if d.length() > len_ * 6.0:
			d = Vector3.DOWN
		d = d.normalized()
		if d.y > -0.35:   # (swings wide, but never up into the wood)
			d = Vector3(d.x, -0.35, d.z).normalized()
		_bob[c] = top + d * len_
		_bob_v[c] = ((_bob[c] - was) / maxf(dt, 0.001)).limit_length(9.0 * size)
		var dir := (xf.basis.orthonormalized().inverse() * d).normalized()
		W[i] = Quaternion(Vector3.DOWN, dir) * Quaternion(Vector3.UP, r[ix["hips"]].y)
		return true
	if i == ix["slv_l"] or i == ix["slv_r"]:   # the cloth falls back off a raised arm
		var p := par[i]
		P[i] = P[p] + W[p] * off[i]
		var hang := Quaternion(Vector3.UP, W[p].get_euler().y) * Quaternion.from_euler(r[i])
		W[i] = (W[p] * Quaternion.from_euler(r[i])).slerp(hang, 0.6)
		return true
	c = _lamps.find(i)
	if c >= 0:   # the lamp swings a little further than its chain
		var p := par[i]
		P[i] = P[p] + W[p] * off[i]
		W[i] = W[p]
		return true
	return false
var _dt := 0.016

func _process(delta: float) -> void:
	_dt = delta + _acc
	super(delta)

func _cue(what: String) -> void:
	var here := _where().origin if in_world() else Vector3.ZERO
	var ahead := here + _where().basis.orthonormalized().z * 2.6
	match what:
		"gather":
			flare(0.7)
			CrystalFx.motes(spot("lamp_m"), 22, 1.1, 2.0)
		"gather_l":
			CrystalFx.motes(spot("hand_l"), 14, 0.6, 1.2)
			flare(0.6)
		"let_go":
			flare(1.4)
			CrystalFx.light(spot("claw_l"), CrystalFx.SOUL, 4.0, 9.0, 0.4)
			CrystalFx.motes(spot("claw_l"), 14, 0.4, 4.0)
		"whoosh":
			CrystalFx.sound("slide", -8.0, 0.6, here)
			CrystalFx.sound("howl", -16.0, 1.5, here)
		"slam":
			flare(1.6)
			for i in 5:
				var a := i * TAU / 5.0 + randf() * 0.5
				CrystalFx.grow("hand", ahead + Vector3(cos(a), 0, sin(a)) * 1.5, randf_range(0.8, 1.15), a, 0.12, 0.35)
			CrystalFx.light(ahead + Vector3(0, 1.2, 0), CrystalFx.SOUL, 5.0, 12.0, 0.4)
			CrystalFx.motes(ahead + Vector3(0, 0.3, 0), 22, 1.6, 5.0)
			CrystalFx.dust(ahead + Vector3(0, 0.3, 0), 18, 6.0)
			shake(0.4)
		"claw":
			CrystalFx._quiet(func(main): Fx.slash(main, here + Vector3(0, 1.5, 0), _where().basis.get_euler().y, 4.6, TAU * 0.95, CrystalFx.SOUL))
			CrystalFx.motes(here + Vector3(0, 1.0, 0), 22, 3.0, 3.0)
			CrystalFx.sound("hit", -3.0, 0.6, here)
			shake(0.25)
		"raise":
			flare(1.1)
			CrystalFx.motes(here + Vector3(0, 0.2, 0), 32, 2.4, 5.0)
			CrystalFx.sound("howl", -9.0, 0.8, here)
		"press", "knock":
			flare(1.6)
			CrystalFx.ring(here + Vector3(0, 0.1, 0), 5.0, CrystalFx.SOUL)
			CrystalFx.dust(here + Vector3(0, 0.3, 0), 18, 5.0)
			CrystalFx.sound("mega", -9.0, 0.8, here)
			CrystalFx.light(spot("lamp_m"), CrystalFx.SOUL, 4.0, 11.0, 0.4)
			shake(0.3)
		"shine":
			flare(2.0)
			shake(0.2)
		"scream":
			flare(2.0)
			CrystalFx.sound("voice_boss3", -3.0, 1.1, here)
			CrystalFx.motes(here + Vector3(0, 2.0, 0), 40, 1.8, 6.0)
			shake(0.35, 30.0)
		"broken":
			heat_to = 0.45
			CrystalFx.motes(spot("chest"), 32, 0.8, 6.0)
			CrystalFx.sound("hit", 0.0, 0.5, here)
			shake(0.3)
		"drop":
			CrystalFx.dust(here + Vector3(0, 0.3, 0), 18, 5.0)
			CrystalFx.sound("mega", -10.0, 0.7, here)
			shake(0.3)
		"dim":
			heat_to = 0.45
		"lit":
			heat_to = 1.0
			flare(0.7)
		"dark":
			_soul.fill(0.0)
			_soul_to.fill(0.0)
			heat = 0.12
			heat_to = 0.12
		"soul0", "soul1", "soul2", "soul3":
			var i := int(what[4])
			_soul_to[i] = 1.0
			heat_to = 0.3 + 0.25 * i
			CrystalFx.light(spot("lamp_" + "mabc"[i]), CrystalFx.SOUL, 2.5, 8.0, 0.6)
			CrystalFx.motes(spot("lamp_" + "mabc"[i]), 14, 0.3, 1.6)
			CrystalFx.sound("pick", -8.0, 0.4 + 0.08 * i, here)
		"out0", "out1", "out2", "out3":
			var i := int(what[3])
			_soul_to[i] = 0.0
			heat_to -= 0.24
			CrystalFx.motes(spot("lamp_" + "mabc"[i]), 22, 0.3, 5.0)
			CrystalFx.light(spot("lamp_" + "mabc"[i]), CrystalFx.SOUL, 4.0, 9.0, 0.35)
			CrystalFx.sound("hit", -4.0, 0.7 - 0.09 * i, here)
		"ash":
			CrystalFx.motes(here + Vector3(0, 0.6, 0), 40, 1.6, 4.0)
			CrystalFx.sound("enemy_die", -4.0, 0.6, here)

func _settle(delta: float) -> void:
	if not alive and _dead_t > 2.1:
		_gone = move_toward(_gone, 1.0, delta / 0.95)
	elif alive:
		_gone = _new * 0.95

func beam_from(_middle: bool) -> Vector3:
	return spot("lamp_m", Vector3(0, -0.45, 0))
