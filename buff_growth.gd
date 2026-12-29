class_name BuffGrowth
## What a modifier (enemy.gd AFFIXES) grows on an enemy's head, 2026-12-24. It was a glow over the whole
## body: loud in a crowd, and seven colours to remember. Now each has a shape of its own that says what it
## does: wings (fast), a blue cap (shielded; it flies off when the shield breaks), a lit bomb (volatile), a
## green cross (regenerating), horns (vampiric), a double head (splitting), an ice crown (frost).
## Models: models/enemies/buffs.glb, made by tools/blender/buff_growths.py.

const FILE := "res://models/enemies/buffs.glb"
const SIZE := 0.62         # of the enemy's height, for a growth half a metre tall...
const SMALLEST := 0.85     # ...within these
const BIGGEST := 1.7
const NAME_FAR := 22.0     # metres from which a name can be read
const LIFT := {"bloater": 0.55, "mortar": 1.1, "sniper": 0.2}   # over what already stands on their heads (metres)

static var _meshes := {}
static var _mat: ShaderMaterial
static var _spots := {}    # enemy kind -> [bone, where on it, how tall it stands]
static var _named := {}    # the first of each kind you meet wears its name (once per start of the game)

static func mesh(id: String) -> Mesh:
	if _meshes.is_empty() and ResourceLoader.exists(FILE):
		var g: Node = (load(FILE) as PackedScene).instantiate()
		for mi: MeshInstance3D in g.find_children("*", "MeshInstance3D", true, false):
			_meshes[String(mi.name)] = mi.mesh
		g.free()
	return _meshes.get(id)

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/hero_grown.gdshader")
		_mat.set_shader_parameter("hero", Color(0.9, 0.95, 1.0))
	return _mat

static func dress(e: Enemy) -> void:
	var m := mesh(e.affix)
	if m == null:
		return
	var n := MeshInstance3D.new()
	n.name = "Buff"
	n.mesh = m
	n.material_override = mat()
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sk := _skeleton(e.skin)
	var spot: Array = _spot(e, sk)
	if sk != null and spot[0] != "":
		var att := BoneAttachment3D.new()   # (beside the body, not in it: bodies go back to their pool)
		e.visual.add_child(att)
		att.set_use_external_skeleton(true)
		att.set_external_skeleton(att.get_path_to(sk))
		att.bone_name = spot[0]
		att.add_child(n)
	else:
		e.visual.add_child(n)
	n.transform = spot[1]
	e.buff_growth = n
	if not _named.has(e.affix) and DisplayServer.get_name() != "headless":
		_named[e.affix] = true
		var l := Label3D.new()
		l.text = Enemy.AFFIXES[e.affix][1]
		l.font = preload("res://mush_ui.gd").font()
		l.font_size = 30
		l.pixel_size = 0.0105
		l.outline_size = 11
		l.modulate = (Enemy.AFFIXES[e.affix][0] as Color).lightened(0.35)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.visibility_range_end = NAME_FAR
		l.visibility_range_begin = 3.2   # (right at the camera it covered half the screen)
		l.position.y = spot[2] + 0.95
		e.visual.add_child(l)

## The shield is gone: its cap flies off
static func pop(e: Enemy) -> void:
	var n: MeshInstance3D = e.buff_growth
	e.buff_growth = null
	if n == null or not is_instance_valid(n) or not n.is_inside_tree():
		return
	var par := e.get_parent()
	var at := n.global_transform
	n.get_parent().remove_child(n)
	par.add_child(n)
	n.global_transform = at
	n.material_overlay = null
	var a := randf() * TAU
	var far := at.origin + Vector3(cos(a), 0, sin(a)) * 1.6
	var tw := n.create_tween().set_parallel(true)
	tw.tween_property(n, "global_position:x", far.x, 0.7)
	tw.tween_property(n, "global_position:z", far.z, 0.7)
	tw.tween_property(n, "global_position:y", at.origin.y + 1.0, 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(n, "global_position:y", at.origin.y - 1.2, 0.42).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD).set_delay(0.28)
	tw.tween_property(n, "rotation:x", n.rotation.x + 5.0, 0.7)
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.2).set_delay(0.5)
	tw.chain().tween_callback(n.queue_free)

static func _skeleton(skin: Node3D) -> Skeleton3D:
	if skin == null:
		return null
	var all := skin.find_children("*", "Skeleton3D", true, false)
	return all[0] if not all.is_empty() else null

## The crown of the head: worked out once per kind from the points that move with the head bone
static func _spot(e: Enemy, sk: Skeleton3D) -> Array:
	var key := e.kind + ":" + str(e.skin != null) + (":" + e.variant if e.rank == 2 else "")
	if not _spots.has(key):
		_spots[key] = _find(e, sk)
	return _spots[key]

static func _to(n: Node, root: Node) -> Transform3D:
	var x := Transform3D.IDENTITY
	while n != null and n != root:
		if n is Node3D:
			x = n.transform * x
		n = n.get_parent()
	return x

static func _find(e: Enemy, sk: Skeleton3D) -> Array:
	var box := HeroModel._local_aabb(e.visual)
	var tall := float(EnemySkins.option(e.kind, EnemySkins.choice(e.kind))[3]) if e.skin != null else box.size.y
	if tall <= 0.0:
		tall = clampf(box.size.y, 0.5, 3.0)
	var k := clampf(tall * SIZE, SMALLEST, BIGGEST)
	var plain := ["", Transform3D(Basis().scaled(Vector3.ONE * k), Vector3(box.get_center().x, box.end.y - 0.04 * tall, box.get_center().z)), box.end.y]
	if sk == null:
		return plain
	var bone := -1
	for i in sk.get_bone_count():
		var nm := sk.get_bone_name(i).to_lower()
		if nm.ends_with("head") and (bone < 0 or nm == "head"):
			bone = i
	if bone < 0:
		return plain
	var up_to := _to(sk, e.visual)
	var top := -INF
	var sum := Vector3.ZERO
	var pts := PackedVector3Array()   # in the head bone's space
	var rest := sk.get_bone_global_rest(bone)
	for mi: MeshInstance3D in e.skin.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null or mi.mesh == null or mi.get_node_or_null(mi.skeleton) != sk:
			continue
		var bind := -1
		for i in mi.skin.get_bind_count():
			if mi.skin.get_bind_bone(i) == bone or String(mi.skin.get_bind_name(i)) == sk.get_bone_name(bone):
				bind = i
		if bind < 0:
			continue
		var pose := mi.skin.get_bind_pose(bind)
		for s in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(s)
			if a.is_empty() or a[Mesh.ARRAY_BONES] == null:
				continue
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
			var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
			var per := bo.size() / maxi(v.size(), 1)
			for j in v.size():
				for q in per:
					if bo[j * per + q] == bind and we[j * per + q] > 0.5:
						pts.append(pose * v[j])
						break
	if pts.is_empty():
		return plain
	var out := up_to * rest     # bone at rest -> the enemy's own space, metres
	var low := INF
	for p in pts:
		var y := (out * p).y
		top = maxf(top, y)
		low = minf(low, y)
	var c := 0
	for p in pts:               # the middle of the head, not of the hat's tip
		sum += out * p
		c += 1
	sum /= c
	var crown := Vector3(sum.x, top - minf((top - low) * 0.1, 0.08) + float(LIFT.get(e.kind, 0.0)), sum.z)
	return [sk.get_bone_name(bone), out.affine_inverse() * Transform3D(Basis().scaled(Vector3.ONE * k), crown), top]
