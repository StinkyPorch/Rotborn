extends Node3D
## The healing pool (2026-12-23), in the Glow Marsh. It took over from the sealed room: no door and no
## price, but enemies come right in after you. Always there and always on the minimap. It mends every hero
## standing in it from one store that the team shares; the water sinks as it's used, and it fills up again
## when the next round starts. Not while the rot is over it.

const Looks := preload("res://ring_looks.gd")
const Regions := preload("res://cavern_regions.gd")
const SIDE := 3               # the west: Glow Marsh
const R := 3.2
const HEAL := 3.0             # health a second, each hero
const HOLDS := 50.0           # health in it at the start of a round, for each hero in the run...
const HOLDS_ROUND := 3.0      # ...and this much more a round
const COL := Color(0.35, 1.0, 0.75)
var left := HOLDS             # health still in it (joined screens get it with the snapshots)
var full := HOLDS
var _round := -1
var _water: Node3D
var _tag: Node3D   # (world_sign.gd)
var _puff := 0.0

func build(sc: Node3D) -> void:
	var at := Ledge.normal(SIDE) * 34.0
	for tries in 400:
		var p := Ledge.normal(SIDE) * randf_range(26.0, 48.0) + Ledge.tangent(SIDE) * randf_range(-26.0, 26.0)
		if Regions.at(p) == SIDE and sc.ground_y(p.x, p.z) < 0.05 and sc._is_free(p, R + (1.5 if tries < 200 else 0.3)):
			at = p
			break
	position = at
	add_to_group("healing_pool")
	sc._reserve(at, R + 1.0, true)
	_water = Looks.healing_pool(self, R, COL)

static func size_for(round_n: int, heroes: int) -> float:
	return (HOLDS + HOLDS_ROUND * round_n) * heroes

func holds(p) -> bool:
	var d: Vector3 = p.global_position - global_position
	return Vector2(d.x, d.z).length() < R and absf(d.y) < 1.5

func open() -> bool:
	var main = get_tree().current_scene
	return left > 0.0 and main.round_ev.level < 0.0 and main.hud.visible   # (hud hidden: a boss is being shown)

func _physics_process(delta: float) -> void:
	var main = get_tree().current_scene
	if main == null or main.get("round_ev") == null or main.player == null or main.proto == null:
		return
	full = size_for(main.round_num, main.players.size())
	if not Net.is_client():
		if main.round_num != _round:
			_round = main.round_num
			left = full
		left = minf(left, full)
		_puff -= delta
		if open() and not main.game_over:
			for p in main.players:
				if p.is_dead or p.hp >= p.max_hp or not holds(p):
					continue
				var h := minf(minf(HEAL * delta, left), p.max_hp - p.hp)
				p.hp += h
				left -= h
				if _puff <= 0.0:
					_puff = 1.0
					Fx.burst(main, p.global_position + Vector3(0, 0.4, 0), COL, 8, 2.5, 0.1)
	_show(main)

func _show(main) -> void:
	if _tag == null:
		_tag = main.proto._tag(self, 3.4, COL, "plus")
		_tag.near = 22.0
		_tag.far = 22.0
	var k := clampf(left / maxf(full, 1.0), 0.0, 1.0)
	_water.scale = Vector3(0.25 + 0.75 * k, 1, 0.25 + 0.75 * k)
	_water.visible = k > 0.0
	_tag.visible = not main._banner_on and main.round_ev.level < 0.0 and main.player.global_position.distance_to(global_position) < 22.0
	_tag.text = "Healing pool\n" + ("%d health left" % ceili(left) if left > 0.0 else "Dry until the next round")
	_tag.k = k
