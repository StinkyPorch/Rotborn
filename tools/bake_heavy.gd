extends SceneTree
## Rounds out the bodies of Sellsword and Bulwark (hero_heavy.gd) and saves them in models/heroes/heavy.
## Run after changing models/heroes/rot/Sellsword.glb or Bulwark.glb:
##   godot --headless --path . -s tools/bake_heavy.gd
## Everything is pushed outwards by where it sits on the body, so clothes and armour keep their layers.
## All sizes in metres, in the rest pose (arms out, 1.8 m tall).

const BELLY := {"at": 1.13, "up": 0.32, "down": 0.27, "front": 0.25, "side": 0.16, "back": 0.05, "sag": 0.03}
const CHEST := {"front": 0.15, "side": 0.13, "back": 0.1}
const ARM := 0.095
const FOREARM := 0.07
const CHEEK := 0.01
const CHIN := 0.03
const OVER := 0.022        # armour sits this much further out on the bulge than the cloth under it

const SPINE := [["pelvis", 1.0], ["spine_01", 1.12], ["spine_02", 1.25], ["spine_03", 1.37]]   # bone, height where it rules
var _bind := {}

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://models/heroes/heavy")
	for id in ["sellsword", "bulwark"]:
		var g: Node = (load("res://models/heroes/rot/%s.glb" % id.capitalize()) as PackedScene).instantiate()
		var mi: MeshInstance3D = g.find_children("*", "MeshInstance3D", true, false)[0]
		for i in mi.skin.get_bind_count():
			_bind[String(mi.skin.get_bind_name(i))] = i
		var m := _round(mi.mesh, _kinds(mi.skin), mi.skin.get_bind_count())
		var err := ResourceSaver.save(m, "res://models/heroes/heavy/%s.res" % id, ResourceSaver.FLAG_COMPRESS)
		print("heavy ", id, " ", error_string(err))
		g.free()
	quit()

## Per bind: 0 body, 1 arm, 2 leg, 3 head
func _kinds(skin: Skin) -> PackedByteArray:
	var r := PackedByteArray()
	for i in skin.get_bind_count():
		var n := String(skin.get_bind_name(i))
		var k := 0
		if n.begins_with("upperarm") or n.begins_with("lowerarm") or n.begins_with("hand") or (n.contains("_0") and (n.ends_with("_l") or n.ends_with("_r"))):
			k = 1
		elif n.begins_with("thigh") or n.begins_with("calf") or n.begins_with("foot") or n.begins_with("ball"):
			k = 2
		elif n == "Head":
			k = 3
		r.append(k)
	return r

static func _g(x: float, c: float, a: float) -> float:
	return exp(-pow((x - c) / a, 2.0))

## A round bulge: full at the middle, nothing left above and below
static func _belly(y: float) -> float:
	var s: float = (y - BELLY.at) / (BELLY.up if y > BELLY.at else BELLY.down)
	return pow(maxf(1.0 - s * s, 0.0), 0.7)

## A shoulder plate, or what grows on it: one stiff piece, so it only gets bigger
static func _plate(p: Vector3) -> Vector3:
	var c := Vector3(signf(p.x) * 0.23, 1.45, -0.01)
	return c + (p - c) * Vector3(1.22, 1.24, 1.6) + Vector3(signf(p.x) * 0.03, 0.012, 0.01)

static func move(p: Vector3, arm: float, leg: float, head: float, over: float, plate := false) -> Vector3:
	if plate:
		return _plate(p)
	var body := clampf(1.0 - arm - leg - head, 0.0, 1.0)
	var r := Vector2(p.x, p.z + 0.01)
	var rl := maxf(r.length(), 0.0001)
	var d := r / rl
	var near := smoothstep(0.0, 0.09, rl)
	var front := smoothstep(-0.25, 1.0, d.y)
	var back := smoothstep(-0.1, 1.0, -d.y)
	var side := 1.0 - maxf(front, back)
	var out := Vector3.ZERO
	var y := _drape(p, body)
	var g := _belly(y)
	var k: float = g * (BELLY.front * front + BELLY.side * side + BELLY.back * back)
	var c := _g(p.y, 1.36, 0.11) * (CHEST.front * front + CHEST.side * side + CHEST.back * back)
	k += (c + _g(p.y, 1.53, 0.05) * CHIN * 0.8 * front) * body / maxf(body + leg, 0.001)
	k += (0.0 if _cloth(p) else over * smoothstep(1.08, 1.16, p.y)) * clampf(g + c * 6.0, 0.0, 1.0)
	out += Vector3(d.x, 0, d.y) * k * near * (body + leg)
	out.y -= BELLY.sag * g * front * near * (body + leg)
	if arm > 0.0:
		var s := signf(p.x)
		var x := absf(p.x)
		var q := Vector2(p.y - 1.455, p.z + 0.07)
		var ql := maxf(q.length(), 0.0001)
		var a := (ARM * _g(x, 0.34, 0.12) + FOREARM * _g(x, 0.53, 0.12) + over * 0.6) * smoothstep(0.0, 0.03, ql)
		out += Vector3(0, q.x / ql, q.y / ql) * a * arm
		out.x += s * CHEST.side * 0.5 * arm * (1.0 - smoothstep(0.2, 0.4, x))
	if head > 0.0:
		out += Vector3(d.x, 0, d.y * 0.6) * CHEEK * _g(p.y, 1.645, 0.045) * near * head
		out += Vector3(d.x * 0.8, -0.3, d.y) * CHIN * _g(p.y, 1.585, 0.04) * near * head * smoothstep(-0.6, 0.4, d.y)
	return p + out

## The strip of cloth down the front and the back, hem and all
static func _cloth(p: Vector3) -> bool:
	return p.y < 0.98 and p.y > 0.4 and absf(p.x) < 0.09 and absf(p.z) > 0.14

## Cloth hangs from the belly, everything else curves back in under it
static func _drape(p: Vector3, body: float) -> float:
	if p.y >= 0.98 or p.y < 0.4 or body < 0.97 and not _cloth(p):
		return p.y
	return lerpf(p.y, 0.98 + (p.y - 0.98) * 0.1, smoothstep(0.11, 0.145, absf(p.z)))

## How much of this spot hangs on the belly bone: by direction, so every layer goes along alike
static func _hang(p: Vector3, body: float) -> float:
	var r := Vector2(p.x, p.z + 0.01)
	var y := _drape(p, body)
	return smoothstep(0.1, 0.8, r.normalized().y) * smoothstep(0.03, 0.09, r.length()) * body \
		* (_belly(y) if y < BELLY.at else 1.0 - smoothstep(1.2, 1.46, y))

func _round(src: Mesh, kind: PackedByteArray, belly_bind: int) -> ArrayMesh:
	var im := ImporterMesh.new()
	for i in src.get_surface_count():
		var a := src.surface_get_arrays(i)
		var mat := src.surface_get_material(i)
		var over := OVER if mat.resource_name.contains("metal") else 0.0
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
		var we: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
		var ta: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		for j in v.size():
			var s := [0.0, 0.0, 0.0, 0.0]
			var low := 0
			for q in 4:
				s[kind[bo[j * 4 + q]]] += we[j * 4 + q]
				if we[j * 4 + q] < we[j * 4 + low]:
					low = q
			var p := v[j]
			var nn := n[j]
			var plate: bool = mat.resource_name.contains("fungus") and s[1] > 0.95 and absf(p.x) < 0.45 and p.y > 1.3
			var buckle := over > 0.0 and absf(p.x) < 0.06 and p.z > 0.185 and p.y > 1.0 and p.y < 1.11
			var at := move(p, s[1], s[2], s[3], over, plate)
			if buckle:   # stiff
				var mid := Vector3(0, 1.055, 0.195)
				at = p + move(mid, 0.0, 0.0, 0.0, over) - mid + Vector3(0, 0.03, -0.05)
				p.y = mid.y
			# the normal, from two steps along the surface
			var t1 := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized() * 0.002
			var t2 := nn.cross(t1).normalized() * 0.002
			var cr := (move(p + t1, s[1], s[2], s[3], over, plate) - at).cross(move(p + t2, s[1], s[2], s[3], over, plate) - at)
			if cr.length_squared() > 1e-16:
				n[j] = cr.normalized() * signf(cr.dot(t1.cross(t2)) * nn.dot(t1.cross(t2)) + 1e-30)
				if n[j].dot(nn) < 0.0:
					n[j] = -n[j]
			v[j] = at
			# the tangent stays at right angles to it
			var t := Vector3(ta[j * 4], ta[j * 4 + 1], ta[j * 4 + 2])
			t -= n[j] * n[j].dot(t)
			t = t.normalized() if t.length() > 0.05 else n[j].cross(Vector3.UP if absf(n[j].y) < 0.9 else Vector3.RIGHT).normalized()
			for q in 3:
				ta[j * 4 + q] = t[q]
			if (s[0] > 0.95 and p.y > 0.98 or s[0] + s[2] > 0.95 and p.y > 1.0) and p.y < 1.4:   # every layer round the trunk bends alike, by height
				var k := 0
				while k < 2 and p.y > SPINE[k + 1][1]:
					k += 1
				var f := smoothstep(SPINE[k][1], SPINE[k + 1][1], p.y)
				for q in 4:
					bo[j * 4 + q] = _bind[SPINE[mini(k + q, k + 1)][0]]
					we[j * 4 + q] = [1.0 - f, f, 0.0, 0.0][q]
				low = 3
			if over > 0.0 and not plate and s[0] > 0.25 and s[1] > 0.0 and absf(p.x) < 0.26:   # the breastplate doesn't stretch with the arms
				for q in 4:
					if kind[bo[j * 4 + q]] == 1:
						bo[j * 4 + q] = _bind["spine_03"]
			var h := _hang(p, 1.0 if _cloth(p) else s[0])
			if h > 0.02:
				var rest := maxf(1.0 - we[j * 4 + low], 0.001)
				for q in 4:
					we[j * 4 + q] *= (1.0 - h) / rest
				bo[j * 4 + low] = belly_bind
				we[j * 4 + low] = h
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TANGENT] = ta
		a[Mesh.ARRAY_BONES] = bo
		a[Mesh.ARRAY_WEIGHTS] = we
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, mat, mat.resource_name)
	im.generate_lods(25.0, 60.0, [])
	return im.get_mesh()
