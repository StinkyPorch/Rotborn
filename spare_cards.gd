extends Node
## New cards you open up with feats (feats.gd): every few feats, one more goes into the level-up list. In co-op the
## cards of everyone in the run are in everyone's list, so nobody has more to pick from than the others. Nothing here
## makes you stronger before a run starts. What you took is Player.trades ("c_..." -> times), which snapshots and
## coming back to a run already carry. The host does the work. Loaded by path from main.gd (main.spare).

const CARDS := {   # id -> [name, feats it needs, icon, the card's text, the same one again]
	"c_first": ["First strike", 3, "damage", "+50% damage to enemies\nat full health", "+50% more at full health"],
	"c_trail": ["Cold trail", 7, "frost", "Your two hero moves slow\nall enemies within 5 m", "Cold trail reaches\n2 m further"],
	"c_sky": ["Sky hunter", 11, "jump", "+30% damage\nwhile you are in the air", "+30% more in the air"],
	"c_spite": ["Spite", 15, "crit", "When you are hit:\n+40% damage for 3 s", "+40% more after a hit"],
	"c_star": ["Falling star", 20, "star", "Every 7 s the strongest\nenemy near you takes 4x damage", "Stars fall 1.5 s sooner"],
	"c_luck": ["Lucky cast", 25, "rate", "1 in 4 times your ability\nis ready again at once", "Another 15% chance"],
}
const MOST := {"c_trail": 3, "c_star": 3, "c_luck": 3}
const TRAIL_R := 5.0
const SPITE := 3.0
const STAR_R := 16.0

var main: Node
var on: Array = []            # the ids in this run's list, on every screen
var _hurt := {}               # hero -> health lost so far
var _cd := {}
var _slid := {}
var _star := {}
static var _spite := {}       # hero -> seconds left

func _ready() -> void:
	_spite.clear()
	on = mine() if not Net.is_client() else []

## The ones this player has opened
static func mine() -> Array:
	var n: int = load("res://feats.gd").done_count()
	return CARDS.keys().filter(func(id): return n >= int(CARDS[id][1]))

static func next_at(n: int) -> int:   # how many feats open the next one, 0 = all open
	for id in CARDS:
		if int(CARDS[id][1]) > n:
			return int(CARDS[id][1])
	return 0

## Host: someone came in with these (from their computer: only known names count). Everyone hears the new list
func add(ids) -> void:
	if ids is Array:
		for id in ids.slice(0, CARDS.size()):
			if id is String and CARDS.has(id) and not on.has(id):
				on.append(id)
	tell()

func tell() -> void:
	if Net.is_host():
		Net.event_all("feat", ["cards", on])

func set_on(ids) -> void:
	on = (ids if ids is Array else []).filter(func(id): return id is String and CARDS.has(id))

## Their cards, for hero p's level-up list (main.gd _upgrade_pool)
func pool(p) -> Array:
	var out := []
	for id in CARDS:
		var had := int(p.trades.get(id, 0))
		if not on.has(id) or had >= int(MOST.get(id, 99)):
			continue
		var c: Array = CARDS[id]
		out.append({"name": c[0], "desc": c[3] if had == 0 else c[4], "icon": c[2], "apply": func(): p.trades[id] = int(p.trades.get(id, 0)) + 1})
	return out

static func text_of(name: String) -> String:
	for id in CARDS:
		if CARDS[id][0] == name:
			return CARDS[id][3]
	return ""

static func icon_of(name: String) -> String:
	for id in CARDS:
		if CARDS[id][0] == name:
			return CARDS[id][2]
	return "multi"

## player.gd hit_scale: what they add to a blow on e
static func boost(p, e) -> float:
	var m := 1.0
	var t: Dictionary = p.trades
	if t.has("c_first") and e.hp >= e.max_hp - 0.01:
		m += 0.5 * int(t["c_first"])
	if t.has("c_sky") and absf(p.velocity.y) > 0.8 and not (not p.net_puppet and p.is_on_floor()):
		m += 0.3 * int(t["c_sky"])
	if t.has("c_spite") and float(_spite.get(p.get_instance_id(), 0.0)) > 0.0:
		m += 0.4 * int(t["c_spite"])
	return m

func _physics_process(delta: float) -> void:
	if main == null or Net.is_client() or main.game_over:
		return
	for p in main.players:
		if is_instance_valid(p) and not p.is_dead and not p.trades.is_empty():
			_tick(p, p.get_instance_id(), delta)

func _tick(p, id: int, delta: float) -> void:
	var t: Dictionary = p.trades
	if t.has("c_spite"):
		_spite[id] = maxf(0.0, float(_spite.get(id, 0.0)) - delta)
		if p.hurt_sum > float(_hurt.get(id, p.hurt_sum)) + 0.5:
			_spite[id] = SPITE
		_hurt[id] = p.hurt_sum
	if t.has("c_luck"):
		if p.ability_cd > float(_cd.get(id, p.ability_cd)) + 1.0 and randf() < 0.1 + 0.15 * int(t["c_luck"]):
			p.ability_cd = 0.4
			Fx.popup(main, p.global_position + Vector3(0, 2.4, 0), "Again!", Color(1.0, 0.85, 0.4), 40, 0.4)
		_cd[id] = p.ability_cd
	if t.has("c_trail"):
		var sliding: bool = p.net_anim == "slide" or p.net_anim in p.moves.ANIMS if p.net_puppet else p.sliding or p.moves.busy()
		if sliding and not bool(_slid.get(id, false)):
			var r := TRAIL_R + 2.0 * (int(t["c_trail"]) - 1)
			for e in main.proto._near(p.global_position, r):
				e.chill(2.5)
			Fx.shockwave(main, p.global_position + Vector3(0, 0.1, 0), r, Color(0.55, 0.85, 1.0))
		_slid[id] = sliding
	if t.has("c_star"):
		_star[id] = float(_star.get(id, 0.0)) + delta
		if _star[id] >= 8.5 - 1.5 * int(t["c_star"]):
			var best = null
			for e in main.proto._near(p.global_position, STAR_R):
				if best == null or e.max_hp > best.max_hp:
					best = e
			if best == null:
				return
			_star[id] = 0.0
			var at: Vector3 = best.global_position
			Fx.beam(main, at + Vector3(2.0, 14.0, 1.0), at + Vector3(0, 0.6, 0), Color(1.0, 0.85, 0.4))
			Fx.burst(main, at + Vector3(0, 0.8, 0), Color(1.0, 0.85, 0.4), 20, 7.0, 0.14)
			p._hit(best, p.damage * 4.0)
