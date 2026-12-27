extends RefCounted
## The spore dervish's body and how it moves (2026-12-24): it floats in its robe with three lights going round it,
## draws itself together to wind up, whirls with its robe flared and arms flung wide while it throws spores,
## and sways dizzily after. Looks only: enemy_ranged.gd does the fighting. Loaded by path (enemy.gd, item_kit.gd).

const WIND := 0.7      # as long as enemy_ranged.gd SPIN_WIND...
const SPIN := 2.4      # ...and SPIN_TIME
const DIZZY := 1.1
const PARTS := ["body", "orbit", "arm_l", "arm_r", "orbs"]

static func build() -> Node3D:
	for n in ["dervish", "dervish_robe", "dervish_arm_l", "dervish_arm_r", "dervish_orb"]:
		if not ItemKit.has(n):
			return null
	var root := Node3D.new()
	var robe := ItemKit.add(root, "dervish_robe", Vector3(0, 0.98, 0), Color.WHITE, 1.0, 0.07, true)
	robe.name = "orbit"   # (enemy_ranged.gd dress: it has its own body)
	var body := ItemKit.add(root, "dervish", Vector3.ZERO, Color.WHITE, 1.0, 0.07, true)
	body.name = "body"
	for s in [-1.0, 1.0]:
		var arm := ItemKit.add(body, "dervish_arm_l" if s < 0.0 else "dervish_arm_r", Vector3(s * 0.2, 1.33, 0), Color.WHITE, 1.0, 0.07, true)
		arm.name = "arm_l" if s < 0.0 else "arm_r"
		arm.rotation.z = -s * 0.5
	var orbs := Node3D.new()
	orbs.name = "orbs"
	orbs.position.y = 1.05
	root.add_child(orbs)
	for k in 3:
		var a := k * TAU / 3.0
		ItemKit.add(orbs, "dervish_orb", Vector3(cos(a), 0, sin(a)) * 0.72, Color.WHITE, 1.1)
	return root

## Killed: one last turn that runs out of strength; it sinks into its robe and its lights fly off
static func fall(skin: Node3D, visual: Node3D) -> void:
	var body := skin.get_node("body") as Node3D
	var robe := skin.get_node("orbit") as Node3D
	var orbs := skin.get_node("orbs") as Node3D
	var tw := visual.create_tween().set_parallel(true)
	tw.tween_property(body, "rotation:y", body.rotation.y + 9.0, 0.9).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(robe, "rotation:y", robe.rotation.y + 7.0, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(robe, "scale", Vector3(1.3, 1.12, 1.3), 0.16).set_ease(Tween.EASE_OUT)   # thrown up by the blow...
	tw.tween_property(robe, "scale", Vector3(1.5, 0.2, 1.5), 0.5).set_delay(0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)   # ...then the air goes out of the robe
	tw.tween_property(robe, "position:y", 0.24, 0.5).set_delay(0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(body, "position:y", 0.14, 0.16).set_ease(Tween.EASE_OUT)
	tw.tween_property(body, "position:y", -0.95, 0.62).set_delay(0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(body, "rotation:x", 0.55, 0.5).set_delay(0.3)
	for s in [-1.0, 1.0]:
		tw.tween_property(body.get_node("arm_l" if s < 0.0 else "arm_r"), "rotation", Vector3(0, 0, s * 1.0), 0.3).set_ease(Tween.EASE_OUT)
	tw.tween_property(orbs, "scale", Vector3.ONE * 2.6, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(orbs, "position:y", 1.7, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	for o: Node3D in orbs.get_children():
		tw.tween_property(o, "scale", Vector3.ONE * 0.01, 0.3).set_delay(0.25)

## since: seconds since it began to wind up (enemy.gd _dance), t: its own clock
static func tick(skin: Node3D, visual: Node3D, since: float, t: float, delta: float, moving: bool, size: float) -> void:
	var body := skin.get_node_or_null("body") as Node3D
	if body == null:   # (the old body, or a stand-in)
		visual.position.y = absf(sin(t * 3.5)) * 0.07 * size
		return
	var robe := skin.get_node("orbit") as Node3D
	var orbs := skin.get_node("orbs") as Node3D
	var wind := since < WIND
	var spin := since >= WIND and since < WIND + SPIN
	var dizzy := clampf(1.0 - (since - WIND - SPIN) / DIZZY, 0.0, 1.0) if since >= WIND + SPIN else 0.0
	var quick := minf(1.0, delta * 9.0)
	# the whirl: robe and body turn together, the robe a little ahead
	var turn := 13.0 if spin else (-1.6 if wind else (1.5 if moving else 0.7) + 5.0 * dizzy * dizzy)
	robe.rotation.y = wrapf(robe.rotation.y + turn * delta, -PI, PI)
	if spin:
		body.rotation.y = wrapf(body.rotation.y + 12.0 * delta, -PI, PI)
	else:
		body.rotation.y = lerp_angle(body.rotation.y, -0.45 if wind else sin(t * 1.7) * 0.1, minf(1.0, delta * 6.0))
	var flare := Vector3(1.36, 0.80, 1.36) if spin else (Vector3(0.80, 1.05, 0.80) if wind else Vector3.ONE + Vector3(0.03, 0.0, 0.03) * sin(t * 2.6))
	robe.scale = robe.scale.lerp(flare, quick)
	# arms: open and drifting; drawn in; flung out
	for s in [-1.0, 1.0]:
		var arm := body.get_node("arm_l" if s < 0.0 else "arm_r") as Node3D
		var goal := Vector3(0.0, -s * 0.3, s * (-0.52 + 0.13 * sin(t * 2.1 + s)))
		if wind:
			goal = Vector3(0.0, -s * 1.15, s * 0.25)
		elif spin:
			goal = Vector3(0.0, s * 0.15, s * (0.22 if s > 0.0 else -0.05))
		arm.rotation = arm.rotation.lerp(goal, quick)
	# its lights
	orbs.rotation.y = wrapf(orbs.rotation.y - (9.0 if spin else 3.2 if wind else 1.3) * delta, -PI, PI)
	orbs.scale = orbs.scale.lerp(Vector3.ONE * (1.5 if spin else 0.5 if wind else 1.0), quick)
	orbs.position.y = lerpf(orbs.position.y, 1.3 if wind else 1.05 + 0.08 * sin(t * 1.9), quick)
	# the whole of it: floats, leans the way it goes, sinks before the whirl and rises in it
	var high := 0.24 if spin else (-0.02 if wind else 0.09 + 0.045 * sin(t * 2.3))
	visual.position.y = lerpf(visual.position.y, high * size, quick)
	var lean := Vector3(0.13 if moving and not spin else 0.0, 0.0, sin(t * 1.5) * 0.03)
	if spin:
		lean = Vector3(sin(since * 5.0), 0.0, cos(since * 5.0)) * 0.06
	elif dizzy > 0.0:
		lean = Vector3(sin(since * 5.0) * 0.12, 0.0, cos(since * 6.5) * 0.17) * dizzy
	visual.rotation.x = lerpf(visual.rotation.x, lean.x, quick)
	visual.rotation.z = lerpf(visual.rotation.z, lean.z, quick)
