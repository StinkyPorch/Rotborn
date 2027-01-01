extends Node3D
## The thief's sack, its sign and its hole in the floor (what it does: prototypes.gd "Thieves"). On every screen by itself:
## the host says what is in the sack and where the hole is, main.proto.thief_news: net id -> [loot, hole, after whom]

const GOLD := Color(1.0, 0.8, 0.3)
const SACK := "res://models/enemies/thief_sack.glb"
var foe
var _sack: MeshInstance3D
var _full := 0.0
var _tag: Node3D
var _hole: Node3D
var _t := randf() * 9.0
static var _mesh: Mesh

func _ready() -> void:
	_dress.call_deferred()

func _dress() -> void:
	if not is_instance_valid(foe) or foe.dead:
		return
	_tag = preload("res://world_sign.gd").put(foe, 2.35, GOLD, "coin")
	var rig = foe._hero_skin
	if rig == null or rig.get("skeleton") == null or not ResourceLoader.exists(SACK):
		return
	if _mesh == null:
		var ps: Node = load(SACK).instantiate()
		_mesh = (ps.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		ps.free()
	var at := BoneAttachment3D.new()
	at.bone_name = "chest"
	rig.skeleton.add_child(at)
	_sack = MeshInstance3D.new()
	_sack.mesh = _mesh
	_sack.material_override = ItemKit.gear_mat(Color(0.62, 0.5, 0.38))
	_sack.position = Vector3(0, 0.12, -0.2)   # (between its shoulders)
	at.add_child(_sack)

func _process(delta: float) -> void:
	if not is_instance_valid(foe) or foe.dead:
		return
	var main = foe.get_parent()
	if main == null or main.get("proto") == null:
		return
	_t += delta
	var news: Array = main.proto.thief_news.get(foe.net_id, [0, Vector3.INF, ""])
	var got: int = news[0]
	_full = move_toward(_full, clampf(sqrt(got / 60.0), 0.35, 1.0) if got > 0 else 0.0, delta * 2.5)
	if _sack != null:
		var wob := sin(_t * 11.0) * 0.05 * _full
		_sack.scale = Vector3(1.0 - wob, 1.0 + wob, 1.0 - wob) * lerpf(0.62, 1.2, _full)
	if _tag != null:
		_tag.visible = not main._banner_on
		_tag.text = "Thief\n" + ("%d coins! Kill it before its hole" % got if got > 0 else "It wants %s coins" % ("your" if news[2] == "" or news[2] == main.player.display_name() else news[2] + "'s"))
		var left := clampf(foe.hp / maxf(foe.max_hp, 0.01), 0.0, 1.0)
		_tag.k = left if left < 0.995 else -1.0
	if _hole == null and news[1] != Vector3.INF:
		_dig(main, news[1])

## Where it came from and where it goes: earth pushed up round a black hole
func _dig(main: Node, at: Vector3) -> void:
	_hole = Node3D.new()
	main.add_child(_hole)
	_hole.global_position = at
	_hole.set_meta("map_mark", GOLD)
	_hole.add_to_group("proto_marks")
	var m := MeshInstance3D.new()
	m.mesh = ItemKit.mesh("mound")
	m.material_override = ItemKit.gear_mat()
	m.scale = Vector3(1.5, 0.8, 1.5)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hole.add_child(m)
	var c := CylinderMesh.new()
	c.top_radius = 0.62
	c.bottom_radius = 0.62
	c.height = 0.03
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.015, 0.01, 0.012)
	c.material = black
	var d := MeshInstance3D.new()
	d.mesh = c
	d.position.y = 0.3
	_hole.add_child(d)

func _exit_tree() -> void:
	if is_instance_valid(_hole):
		_hole.queue_free()
