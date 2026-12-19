class_name DragonVisual
extends Node3D
## The 3D dragon that appears on the field when a dragon card is summoned.
##
## The body is sculpted by DragonBuilder from the card's "look". If
## res://assets/models/<card_id>.glb exists it is used instead.
## The dragon faces -Z.

const MODEL_SCALE := 0.9
const SKIN_SHADER := preload("res://shaders/dragon_skin.gdshader")
const HORN_SHADER := preload("res://shaders/horn.gdshader")
const WING_SHADER := preload("res://shaders/wing.gdshader")

## Hide name/stat labels during cinematics.
static var labels_hidden := false

var card: Dictionary
var look: Dictionary
var base_scale := 1.0
var color := Color.WHITE
var accent := Color.WHITE

var model_root: Node3D
var neck_pivot: Node3D
var jaw_pivot: Node3D
var wing_l: Node3D
var wing_r: Node3D
var data: Dictionary
var shader_mats: Array[ShaderMaterial] = []
var stats_label: Label3D
var name_label: Label3D
var select_ring: MeshInstance3D
var ready_ring: MeshInstance3D

## 0 = wings folded, 1 = fully spread and flapping
var wing_spread := 0.0
var neck_pose := 0.0
var jaw_open := 0.0
var hover := 0.0

var _t := 0.0
var _phase := 0.0
var _flap := 0.0
var _dying := false
var _glb := false


func setup(c: Dictionary, portrait := false) -> void:
	card = c
	look = c.get("look", {})
	base_scale = c.get("size", 1.0)
	color = CardDB.ELEMENT_COLORS[c["element"]]
	accent = look.get("accent", color)
	_phase = randf() * TAU
	_flap = _phase

	model_root = Node3D.new()
	add_child(model_root)
	var model_path := "res://assets/models/%s.glb" % c["id"]
	if ResourceLoader.exists(model_path):
		var scene: PackedScene = load(model_path)
		model_root.add_child(scene.instantiate())
		_glb = true
		model_root.scale = Vector3.ONE * base_scale
	else:
		_build_sculpted()
		model_root.scale = Vector3.ONE * base_scale * MODEL_SCALE
	if not portrait:
		_build_overlay()


# ---------------------------------------------------------------- building

func _skin_mat(sway: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SKIN_SHADER
	m.set_shader_parameter("base_color", look.get("base", color))
	m.set_shader_parameter("back_color", look.get("back", color.darkened(0.5)))
	m.set_shader_parameter("belly_color", look.get("belly", color.lightened(0.5)))
	m.set_shader_parameter("accent_color", accent)
	m.set_shader_parameter("glow_veins", look.get("veins", 0.0))
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("time_offset", _phase)
	shader_mats.append(m)
	return m


func _horn_mat(sway: float, glow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HORN_SHADER
	var hc: Color = look.get("horn", Color(0.9, 0.85, 0.75))
	m.set_shader_parameter("root_color", hc.darkened(0.55))
	m.set_shader_parameter("tip_color", hc)
	m.set_shader_parameter("glow_color", accent)
	m.set_shader_parameter("glow", glow)
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("time_offset", _phase)
	shader_mats.append(m)
	return m


func _mesh(mesh: Mesh, mat: Material, parent: Node3D, pos := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func _build_sculpted() -> void:
	data = DragonBuilder.build(card)
	var crystal: bool = look.get("crystal", false)
	var serpent: bool = look.get("arch", "dragon") == "serpent"
	_mesh(data.body, _skin_mat(1.3 if serpent else 1.0), model_root)
	_mesh(data.spikes, _horn_mat(1.3 if serpent else 1.0, 1.2 if crystal else 0.0), model_root)

	neck_pivot = Node3D.new()
	neck_pivot.position = data.neck_base
	model_root.add_child(neck_pivot)
	_mesh(data.neck, _skin_mat(0.0), neck_pivot)
	_mesh(data.head_spikes, _horn_mat(0.0, 1.2 if crystal else 0.0), neck_pivot)
	var eye_mat := FX.glow_mat(accent.lightened(0.4), 8.0)
	var eye := SphereMesh.new()
	eye.radius = 0.05
	eye.height = 0.08
	for e in data.eyes:
		_mesh(eye, eye_mat, neck_pivot, e - data.neck_base)

	jaw_pivot = Node3D.new()
	jaw_pivot.position = data.jaw_pivot - data.neck_base
	neck_pivot.add_child(jaw_pivot)
	_mesh(data.jaw, _skin_mat(0.0), jaw_pivot)
	var tooth_mat := _horn_mat(0.0)
	tooth_mat.set_shader_parameter("root_color", Color(0.8, 0.75, 0.65))
	tooth_mat.set_shader_parameter("tip_color", Color(1, 1, 0.95))
	_mesh(data.teeth, tooth_mat, neck_pivot)
	# glowing throat, visible when the jaw opens
	var throat := SphereMesh.new()
	throat.radius = 0.09
	throat.height = 0.14
	_mesh(throat, FX.glow_mat(accent, 6.0), neck_pivot, data.mouth - data.neck_base + Vector3(0, 0.02, 0.25))

	if data.membrane != null:
		var bulk: float = look.get("bulk", 1.0)
		var wm := ShaderMaterial.new()
		wm.shader = WING_SHADER
		var base: Color = look.get("base", color)
		wm.set_shader_parameter("membrane_color", base.lerp(accent, 0.25).darkened(0.25))
		wm.set_shader_parameter("vein_color", look.get("back", base.darkened(0.5)))
		wm.set_shader_parameter("accent_color", accent)
		wm.set_shader_parameter("glow", look.get("veins", 0.0) * 0.8)
		wm.set_shader_parameter("wrist", data.wrist)
		shader_mats.append(wm)
		var bone_mat := _skin_mat(0.0)
		var wr: Vector3 = data.wing_root
		for sx in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = wr + Vector3(0.28 * bulk * sx, 0, 0)
			if sx < 0:
				pivot.scale = Vector3(-1, 1, 1)
				wing_l = pivot
			else:
				wing_r = pivot
			model_root.add_child(pivot)
			_mesh(data.wing_bones, bone_mat, pivot)
			_mesh(data.membrane, wm, pivot)


func _build_overlay() -> void:
	var top := 2.55 * base_scale + 0.45
	name_label = Label3D.new()
	name_label.text = card["name"]
	name_label.font_size = 44
	name_label.outline_size = 14
	name_label.pixel_size = 0.0055
	name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	name_label.no_depth_test = true
	name_label.modulate = color.lightened(0.45)
	name_label.position = Vector3(0, top + 0.42, 0)
	add_child(name_label)

	stats_label = Label3D.new()
	stats_label.font_size = 60
	stats_label.outline_size = 18
	stats_label.pixel_size = 0.0055
	stats_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	stats_label.no_depth_test = true
	stats_label.position = Vector3(0, top, 0)
	add_child(stats_label)

	var torus := TorusMesh.new()
	torus.inner_radius = 1.32
	torus.outer_radius = 1.45
	select_ring = MeshInstance3D.new()
	select_ring.mesh = torus
	select_ring.material_override = FX.glow_mat(Color(1, 0.85, 0.2), 5.0)
	select_ring.position.y = 0.06
	select_ring.visible = false
	add_child(select_ring)

	var torus2 := TorusMesh.new()
	torus2.inner_radius = 1.2
	torus2.outer_radius = 1.26
	ready_ring = MeshInstance3D.new()
	ready_ring.mesh = torus2
	ready_ring.material_override = FX.glow_mat(Color(0.3, 1.0, 0.5), 3.0)
	ready_ring.position.y = 0.05
	ready_ring.visible = false
	add_child(ready_ring)


# ---------------------------------------------------------------- state

func set_stats(atk: int, hp: int, max_hp: int) -> void:
	if stats_label == null:
		return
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


func mouth_world_pos() -> Vector3:
	if neck_pivot:
		return neck_pivot.to_global(data.mouth - data.neck_base)
	return global_position + Vector3(0, 1.8 * base_scale, 0) - global_transform.basis.z * 1.2 * base_scale


func _set_flash(v: float) -> void:
	for m in shader_mats:
		m.set_shader_parameter("hit_flash", v)


func _process(delta: float) -> void:
	if model_root == null or _glb:
		return
	_t += delta
	var s := wing_spread
	_flap += delta * lerpf(1.4, 7.5, s)
	var flap := sin(_flap)
	if wing_r:
		var sweep := lerpf(1.3, 0.1, s)
		var lift := lerpf(0.45 + flap * 0.04, 0.2 + flap * 0.8, s)
		var roll := lerpf(0.5, 0.0, s)
		var fold := lerpf(0.45, 1.0, s)
		wing_r.rotation = Vector3(roll, -sweep, lift)
		wing_l.rotation = Vector3(roll, sweep, -lift)
		wing_r.scale = Vector3(fold, 1.0, lerpf(0.6, 1.0, s))
		wing_l.scale = Vector3(-fold, 1.0, lerpf(0.6, 1.0, s))
	if not _dying:
		model_root.position.y = hover + sin(_t * 1.8 + _phase) * 0.03 + s * (0.25 + sin(_flap - 0.9) * 0.12)
	if neck_pivot:
		neck_pivot.rotation.x = neck_pose + sin(_t * 1.1 + _phase) * 0.05
		neck_pivot.rotation.y = sin(_t * 0.7 + _phase) * 0.1
		jaw_pivot.rotation.x = -jaw_open * 0.55
	if select_ring and select_ring.visible:
		select_ring.rotation.y += delta * 2.0
	if stats_label and not _dying:
		stats_label.visible = not labels_hidden
		name_label.visible = not labels_hidden


# ---------------------------------------------------------------- animations

func _tw() -> Tween:
	return create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func play_summon() -> void:
	var target_pos := position
	FX.light_pillar(get_parent(), global_position, color)
	FX.burst(get_parent(), global_position + Vector3(0, 0.3, 0), color, 70, 7.0, 0.13)
	FX.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), color, 3.5)
	var full := model_root.scale
	model_root.scale = full * 0.01
	position = target_pos + Vector3(0, -1.5, 0)
	wing_spread = 1.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "position", target_pos + Vector3(0, 0.6, 0), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(model_root, "scale", full, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished
	await roar()
	var land := _tw().set_parallel(true)
	land.tween_property(self, "position", target_pos, 0.45)
	land.tween_property(self, "wing_spread", 0.0, 0.8)
	await land.finished


## Rear up, open the jaw, spread the wings.
func roar() -> void:
	var tw := _tw()
	tw.set_parallel(true)
	tw.tween_property(self, "neck_pose", 0.55, 0.25)
	tw.tween_property(self, "jaw_open", 1.0, 0.25)
	tw.tween_property(self, "wing_spread", maxf(wing_spread, 0.8), 0.25)
	tw.chain().tween_interval(0.35)
	tw.chain().set_parallel(true)
	tw.tween_property(self, "neck_pose", 0.0, 0.3)
	tw.tween_property(self, "jaw_open", 0.0, 0.3)
	await tw.finished


## Take off, lunge and breathe at the target. Returns at the moment of impact;
## the dragon then flies back to its slot on its own.
func play_attack(target_pos: Vector3) -> void:
	var start := global_position
	var dir := target_pos - start
	dir.y = 0
	var lunge := start + dir * 0.4 + Vector3(0, 1.0, 0)
	var tw := _tw().set_parallel(true)
	tw.tween_property(self, "wing_spread", 1.0, 0.3)
	tw.tween_property(self, "global_position", start - dir.normalized() * 0.4 + Vector3(0, 1.2, 0), 0.35)
	tw.tween_property(self, "neck_pose", 0.45, 0.35)
	tw.tween_property(self, "jaw_open", 0.6, 0.35)
	await tw.finished
	var lt := _tw().set_parallel(true)
	lt.tween_property(self, "global_position", lunge, 0.25).set_ease(Tween.EASE_IN)
	lt.tween_property(self, "neck_pose", -0.3, 0.2)
	lt.tween_property(self, "jaw_open", 1.0, 0.2)
	await lt.finished
	breathe(target_pos + Vector3(0, 1.0, 0))
	await get_tree().create_timer(0.32).timeout
	var back := _tw().set_parallel(true)
	back.tween_interval(0.3)
	back.chain().set_parallel(true)
	back.tween_property(self, "global_position", start, 0.55)
	back.tween_property(self, "wing_spread", 0.0, 0.9)
	back.tween_property(self, "neck_pose", 0.0, 0.5)
	back.tween_property(self, "jaw_open", 0.0, 0.4)


## A stream of element breath toward a point.
func breathe(target_pos: Vector3) -> void:
	var parent := get_parent()
	if parent == null:
		return
	jaw_open = 1.0
	var from := mouth_world_pos()
	FX.breath(parent, from, target_pos, card["element"], accent)
	if card["element"] == "storm":
		for i in 3:
			FX.lightning(parent, from, target_pos, accent)
			await get_tree().create_timer(0.1).timeout


func play_hit(amount: int) -> void:
	if _dying:
		return
	FX.float_text(get_parent(), global_position + Vector3(0, 2.0 * base_scale + 0.3, 0), "-%d" % amount, Color(1, 0.3, 0.25))
	FX.burst(get_parent(), global_position + Vector3(0, 1.0 * base_scale, 0), Color(1, 0.55, 0.2), 30, 5.0, 0.1)
	_set_flash(1.0)
	var tw := create_tween()
	for i in 4:
		tw.tween_property(model_root, "position:x", 0.18 if i % 2 == 0 else -0.18, 0.04)
	tw.tween_property(model_root, "position:x", 0.0, 0.04)
	tw.parallel().tween_method(_set_flash, 1.0, 0.0, 0.3)
	await tw.finished


func play_buff(amount: int) -> void:
	FX.float_text(get_parent(), global_position + Vector3(0, 2.0 * base_scale + 0.3, 0), "+%d ATK" % amount, Color(1, 0.85, 0.3))
	FX.burst(get_parent(), global_position + Vector3(0, 0.5, 0), Color(1, 0.85, 0.3), 50, 4.0, 0.1)
	FX.shockwave(get_parent(), global_position + Vector3(0, 0.1, 0), Color(1, 0.85, 0.3), 2.5)
	var full := model_root.scale
	var tw := create_tween()
	tw.tween_property(model_root, "scale", full * 1.2, 0.15)
	tw.tween_property(model_root, "scale", full, 0.3)
	roar()


func play_death() -> void:
	_dying = true
	if stats_label:
		stats_label.visible = false
		name_label.visible = false
	set_ready(false)
	set_selected(false)
	FX.burst(get_parent(), global_position + Vector3(0, 1.0, 0), color.darkened(0.3), 70, 6.0, 0.14)
	FX.ash(get_parent(), global_position + Vector3(0, 0.8, 0))
	_set_flash(0.6)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "wing_spread", 0.0, 0.3)
	tw.tween_property(self, "neck_pose", -0.6, 0.6).set_ease(Tween.EASE_IN)
	tw.tween_property(model_root, "rotation:z", 1.5, 0.7).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(model_root, "position:y", -1.5, 1.1).set_delay(0.4).set_ease(Tween.EASE_IN)
	tw.tween_property(model_root, "scale", model_root.scale * 0.01, 0.6).set_delay(0.8)
	await tw.finished
	queue_free()
