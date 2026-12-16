class_name DragonVisual
extends Node3D
## The 3D dragon that appears on the field when a dragon card is summoned.
##
## If res://assets/models/<card_id>.glb exists it is used; otherwise a
## placeholder dragon is built from simple shapes. The dragon faces -Z.

var card: Dictionary
var base_scale := 1.0
var color := Color.WHITE

var model_root: Node3D
var head: Node3D
var wing_l: Node3D
var wing_r: Node3D
var parts: Array[MeshInstance3D] = []
var stats_label: Label3D
var name_label: Label3D
var select_ring: MeshInstance3D
var ready_ring: MeshInstance3D

var _t := 0.0
var _phase := 0.0
var _hit_mat: StandardMaterial3D
var _dying := false


func setup(c: Dictionary) -> void:
	card = c
	base_scale = c.get("size", 1.0)
	color = CardDB.ELEMENT_COLORS[c["element"]]
	_phase = randf() * TAU

	model_root = Node3D.new()
	add_child(model_root)

	var model_path := "res://assets/models/%s.glb" % c["id"]
	if ResourceLoader.exists(model_path):
		var scene: PackedScene = load(model_path)
		model_root.add_child(scene.instantiate())
		_collect_meshes(model_root)
	else:
		_build_placeholder()
	model_root.scale = Vector3.ONE * base_scale

	_hit_mat = StandardMaterial3D.new()
	_hit_mat.albedo_color = Color(1, 0.15, 0.1, 0.65)
	_hit_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_hit_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_build_overlay()


# ---------------------------------------------------------------- building

func _part(mesh: Mesh, mat: Material, pos: Vector3, rot_deg := Vector3.ZERO, scl := Vector3.ONE, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scl
	(parent if parent != null else model_root).add_child(mi)
	parts.append(mi)
	return mi


func _collect_meshes(n: Node) -> void:
	for child in n.get_children():
		if child is MeshInstance3D:
			parts.append(child)
		_collect_meshes(child)


func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s


func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	return c


func _build_placeholder() -> void:
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = color.darkened(0.25)
	body_mat.roughness = 0.45
	body_mat.metallic = 0.25
	body_mat.rim_enabled = true
	body_mat.rim = 0.4

	var belly_mat := StandardMaterial3D.new()
	belly_mat.albedo_color = color.lerp(Color(1, 0.95, 0.8), 0.5)
	belly_mat.roughness = 0.7

	var wing_mat := StandardMaterial3D.new()
	wing_mat.albedo_color = color.darkened(0.5)
	wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wing_mat.roughness = 0.8

	var horn_mat := StandardMaterial3D.new()
	horn_mat.albedo_color = Color(0.92, 0.88, 0.78)
	horn_mat.roughness = 0.3

	var eye_mat := FX.glow_mat(color.lightened(0.5), 6.0)

	# Body and belly
	var body := CapsuleMesh.new()
	body.radius = 0.42
	body.height = 1.7
	_part(body, body_mat, Vector3(0, 1.0, 0), Vector3(90, 0, 0))
	_part(_sphere(0.36), belly_mat, Vector3(0, 0.82, -0.1), Vector3.ZERO, Vector3(1.0, 0.7, 1.8))

	# Neck
	var neck := CylinderMesh.new()
	neck.top_radius = 0.16
	neck.bottom_radius = 0.26
	neck.height = 0.95
	_part(neck, body_mat, Vector3(0, 1.45, -0.78), Vector3(-42, 0, 0))

	# Head (separate pivot so it can rear back)
	head = Node3D.new()
	head.position = Vector3(0, 1.85, -1.12)
	model_root.add_child(head)
	_part(_sphere(0.3), body_mat, Vector3.ZERO, Vector3.ZERO, Vector3(1.0, 0.85, 1.15), head)
	var snout := BoxMesh.new()
	snout.size = Vector3(0.3, 0.22, 0.5)
	_part(snout, body_mat, Vector3(0, -0.06, -0.36), Vector3.ZERO, Vector3.ONE, head)
	var jaw := BoxMesh.new()
	jaw.size = Vector3(0.26, 0.08, 0.42)
	_part(jaw, belly_mat, Vector3(0, -0.2, -0.3), Vector3(8, 0, 0), Vector3.ONE, head)
	for sx in [-1.0, 1.0]:
		_part(_sphere(0.06), eye_mat, Vector3(0.15 * sx, 0.08, -0.2), Vector3.ZERO, Vector3.ONE, head)
		_part(_cone(0.06, 0.45), horn_mat, Vector3(0.15 * sx, 0.28, 0.12), Vector3(35, 0, -12 * sx), Vector3.ONE, head)

	# Legs
	var leg := CylinderMesh.new()
	leg.top_radius = 0.12
	leg.bottom_radius = 0.09
	leg.height = 0.75
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_part(leg, body_mat, Vector3(0.3 * sx, 0.38, 0.45 * sz))
			_part(_sphere(0.11), horn_mat, Vector3(0.3 * sx, 0.04, 0.45 * sz - 0.06), Vector3.ZERO, Vector3(1, 0.5, 1.4))

	# Tail: shrinking spheres curving down, finished with a spike
	var segs := 6
	for i in segs:
		var f := float(i) / segs
		var r := lerpf(0.3, 0.08, f)
		_part(_sphere(r), body_mat, Vector3(sin(f * 2.0) * 0.15, lerpf(0.95, 0.45, f), 0.9 + f * 1.4))
	_part(_cone(0.1, 0.35), horn_mat, Vector3(sin(2.0) * 0.15, 0.42, 2.45), Vector3(90, 0, 0))

	# Back spikes
	for i in 5:
		_part(_cone(0.07, 0.28), horn_mat, Vector3(0, 1.45 - i * 0.04, -0.45 + i * 0.3), Vector3(25, 0, 0))

	# Wings on pivots so they can flap
	wing_l = Node3D.new()
	wing_l.position = Vector3(-0.3, 1.35, -0.15)
	model_root.add_child(wing_l)
	wing_r = Node3D.new()
	wing_r.position = Vector3(0.3, 1.35, -0.15)
	model_root.add_child(wing_r)
	var membrane := PrismMesh.new()
	membrane.size = Vector3(1.0, 1.15, 0.03)
	var bone := CylinderMesh.new()
	bone.top_radius = 0.03
	bone.bottom_radius = 0.06
	bone.height = 1.2
	for pair in [[wing_l, -1.0], [wing_r, 1.0]]:
		var w: Node3D = pair[0]
		var sx: float = pair[1]
		# Membrane lies flat, pointing outward, swept back.
		_part(membrane, wing_mat, Vector3(0.55 * sx, 0, 0.25), Vector3(-90, -90 * sx, 0), Vector3.ONE, w)
		_part(bone, horn_mat, Vector3(0.55 * sx, 0.02, -0.05), Vector3(0, 0, 90), Vector3.ONE, w)


func _build_overlay() -> void:
	var top := 2.7 * base_scale + 0.35
	name_label = Label3D.new()
	name_label.text = card["name"]
	name_label.font_size = 48
	name_label.outline_size = 12
	name_label.pixel_size = 0.0055
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.no_depth_test = true
	name_label.modulate = color.lightened(0.35)
	name_label.position = Vector3(0, top + 0.45, 0)
	add_child(name_label)

	stats_label = Label3D.new()
	stats_label.font_size = 64
	stats_label.outline_size = 16
	stats_label.pixel_size = 0.0055
	stats_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	stats_label.no_depth_test = true
	stats_label.position = Vector3(0, top, 0)
	add_child(stats_label)

	var torus := TorusMesh.new()
	torus.inner_radius = 1.05
	torus.outer_radius = 1.2
	select_ring = MeshInstance3D.new()
	select_ring.mesh = torus
	select_ring.material_override = FX.glow_mat(Color(1, 0.85, 0.2), 4.0)
	select_ring.position.y = 0.05
	select_ring.visible = false
	add_child(select_ring)

	var torus2 := TorusMesh.new()
	torus2.inner_radius = 0.95
	torus2.outer_radius = 1.02
	ready_ring = MeshInstance3D.new()
	ready_ring.mesh = torus2
	ready_ring.material_override = FX.glow_mat(Color(0.3, 1.0, 0.5), 2.5)
	ready_ring.position.y = 0.04
	ready_ring.visible = false
	add_child(ready_ring)


# ---------------------------------------------------------------- state

func set_stats(atk: int, hp: int, max_hp: int) -> void:
	stats_label.text = "ATK %d   HP %d" % [atk, hp]
	if hp < max_hp:
		stats_label.modulate = Color(1, 0.55, 0.45)
	elif atk > int(card.get("atk", atk)):
		stats_label.modulate = Color(1, 0.9, 0.4)
	else:
		stats_label.modulate = Color.WHITE


func set_selected(on: bool) -> void:
	if select_ring:
		select_ring.visible = on


func set_ready(on: bool) -> void:
	if ready_ring:
		ready_ring.visible = on


func head_world_pos() -> Vector3:
	if head:
		return head.global_position + (-global_transform.basis.z) * 0.4 * base_scale
	return global_position + Vector3(0, 1.8 * base_scale, 0) - global_transform.basis.z * 1.2 * base_scale


func _process(delta: float) -> void:
	if _dying or model_root == null:
		return
	_t += delta
	var flap := sin(_t * 3.2 + _phase)
	if wing_l:
		wing_l.rotation.z = -(0.15 + flap * 0.45)
		wing_r.rotation.z = 0.15 + flap * 0.45
	if head:
		head.rotation.x = sin(_t * 1.3 + _phase) * 0.08
	model_root.position.y = (sin(_t * 3.2 + _phase - 0.6) * 0.5 + 0.5) * 0.12
	if select_ring and select_ring.visible:
		select_ring.rotation.y += delta * 2.0


# ---------------------------------------------------------------- animations

func play_summon() -> void:
	var target_pos := position
	FX.light_pillar(get_parent(), global_position, color)
	FX.burst(get_parent(), global_position + Vector3(0, 0.3, 0), color, 70, 7.0, 0.13)
	model_root.scale = Vector3.ONE * 0.01
	position = target_pos + Vector3(0, -1.2, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", target_pos, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(model_root, "scale", Vector3.ONE * base_scale, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	await roar()


## Rear the head back and spread wings wide.
func roar() -> void:
	if head == null:
		return
	var tw := create_tween()
	tw.tween_property(head, "rotation:x", 0.6, 0.15)
	tw.tween_property(head, "rotation:x", -0.2, 0.2)
	tw.tween_property(head, "rotation:x", 0.0, 0.2)
	await tw.finished


## Lunge at the target and breathe element fire. Returns at the moment of impact;
## the dragon then flies back to its slot on its own.
func play_attack(target_pos: Vector3) -> void:
	var start := global_position
	var dir := target_pos - start
	dir.y = 0
	var lunge := start + dir * 0.45 + Vector3(0, 0.8, 0)
	var tw := create_tween()
	tw.tween_property(self, "global_position", start - dir.normalized() * 0.5 + Vector3(0, 0.4, 0), 0.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(self, "global_position", lunge, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	await tw.finished
	breathe(target_pos + Vector3(0, 1.0, 0))
	await get_tree().create_timer(0.3).timeout
	var back := create_tween()
	back.tween_interval(0.25)
	back.tween_property(self, "global_position", start, 0.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


## A stream of element-colored breath toward a point.
func breathe(target_pos: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	var from := head_world_pos()
	var p := CPUParticles3D.new()
	parent.add_child(p)
	p.global_position = from
	if from.distance_to(target_pos) > 0.1:
		p.look_at(target_pos, Vector3.UP)
	p.direction = Vector3(0, 0, -1)
	p.spread = 7.0
	p.gravity = Vector3.ZERO
	var dist := from.distance_to(target_pos)
	p.lifetime = 0.45
	p.initial_velocity_min = dist / 0.45 * 0.85
	p.initial_velocity_max = dist / 0.45 * 1.05
	p.amount = 90
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.6
	p.scale_amount_curve = FX.shrink_curve()
	p.mesh = FX.particle_mesh(color.lightened(0.2), 0.14, 4.0)
	p.emitting = true
	roar()
	await get_tree().create_timer(0.35).timeout
	if is_instance_valid(p):
		p.emitting = false
		get_tree().create_timer(0.8).timeout.connect(p.queue_free)


func play_hit(amount: int) -> void:
	if _dying:
		return
	FX.float_text(get_parent(), global_position + Vector3(0, 2.2 * base_scale, 0), "-%d" % amount, Color(1, 0.3, 0.25))
	FX.burst(get_parent(), global_position + Vector3(0, 1.0 * base_scale, 0), Color(1, 0.5, 0.2), 25, 4.0, 0.08)
	for mi in parts:
		if is_instance_valid(mi):
			mi.material_overlay = _hit_mat
	var tw := create_tween()
	for i in 4:
		tw.tween_property(model_root, "position:x", 0.15 if i % 2 == 0 else -0.15, 0.04)
	tw.tween_property(model_root, "position:x", 0.0, 0.04)
	await tw.finished
	for mi in parts:
		if is_instance_valid(mi):
			mi.material_overlay = null


func play_buff(amount: int) -> void:
	FX.float_text(get_parent(), global_position + Vector3(0, 2.2 * base_scale, 0), "+%d ATK" % amount, Color(1, 0.85, 0.3))
	FX.burst(get_parent(), global_position + Vector3(0, 0.5, 0), Color(1, 0.85, 0.3), 40, 4.0, 0.1)
	var tw := create_tween()
	tw.tween_property(model_root, "scale", Vector3.ONE * base_scale * 1.25, 0.15)
	tw.tween_property(model_root, "scale", Vector3.ONE * base_scale, 0.25)
	roar()


func play_death() -> void:
	_dying = true
	stats_label.visible = false
	name_label.visible = false
	set_ready(false)
	set_selected(false)
	FX.burst(get_parent(), global_position + Vector3(0, 1.0, 0), color.darkened(0.3), 60, 6.0, 0.14)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(model_root, "rotation:z", 1.4, 0.6).set_ease(Tween.EASE_IN)
	tw.tween_property(model_root, "position:y", -1.0, 0.8).set_ease(Tween.EASE_IN)
	tw.tween_property(model_root, "scale", Vector3.ONE * 0.01, 0.8).set_delay(0.2)
	await tw.finished
	queue_free()
