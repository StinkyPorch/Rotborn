extends Node
## Down in the tunnels they swarm you (2027-01-01, in place of the rockfall rounds): while a hero is below, enemies
## come quicker and more at once, out of the tunnels round that hero, and whoever is after them runs faster.
## The host runs it. Loaded by path from main.gd (main.deep).

const TunnelNet := preload("res://tunnels.gd")
const AFTER := 1.5            # seconds below before it starts (crossing a ramp is nothing)
const PACE := 0.45            # gap between spawns...
const CROWD := 1.45           # ...how many at once...
const RUN := 1.28             # ...and how fast they run at whoever is down there
const NEAR := [13.0, 30.0]    # they come in this far from the hero
const DIGGERS := ["bug", "spitfly", "ray", "mortar", "sniper"]   # (no room for these down there)

var main: Node
var _below := {}              # hero -> seconds down there
var _t := 0.0
var _said := 0

func _physics_process(delta: float) -> void:
	if main == null or main.player == null or Net.is_client():
		return
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	var tn = TunnelNet.current
	for p in main.players:
		if not is_instance_valid(p):
			continue
		var id: int = p.get_instance_id()
		var under: bool = tn != null and not p.is_dead and p.global_position.y < -3.0 and tn.underground(p.global_position)
		_below[id] = minf(float(_below.get(id, 0.0)) + 0.25, 9.0) if under else maxf(0.0, float(_below.get(id, 0.0)) - 0.75)
		if under and main.round_active and _said < 1 and is_down(p):
			_said += 1
			main.note_for(p, "They swarm you down here", 2.5)
	for e in get_tree().get_nodes_in_group("enemies"):
		e.haste = RUN if e.rank < 2 and not e.is_boss() and is_instance_valid(e.target) and is_down(e.target) else 1.0

func is_down(p) -> bool:
	return float(_below.get(p.get_instance_id(), 0.0)) >= AFTER

func _share() -> float:   # of the heroes still standing
	var up := Player.living(get_tree())
	return 0.0 if up.is_empty() else up.filter(is_down).size() / float(up.size())

func pace() -> float:
	return lerpf(1.0, PACE, _share())

func crowd() -> float:
	return lerpf(1.0, CROWD, _share())

func takes(p, kind: String) -> bool:
	return main.round_active and is_down(p) and not kind in DIGGERS and randf() < 0.8 and not main.round_ev.cur == "flood"

## A place in the tunnels some way from `at`, out of sight of every hero if there is one
func spot(at: Vector3) -> Vector3:
	var tn = TunnelNet.current
	if tn == null:
		return Vector3.INF
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var any := Vector3.INF
	var cells: Array = tn.cells.keys().filter(func(c): return tn.cells[c]["ramp"] < 0)
	cells.shuffle()
	for c in cells:
		var q: Vector3 = tn._center(c, -tn.DEPTH) + Vector3(randf_range(-1.2, 1.2), 0.3, randf_range(-1.2, 1.2))
		var d := q.distance_to(at)
		if d < NEAR[0] or d > NEAR[1] or not main._clear_of_heroes(q, 10.0):
			continue
		any = q
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 1.2, 0), q + Vector3(0, 1.2, 0), 1)).is_empty():
			return q
	return any
