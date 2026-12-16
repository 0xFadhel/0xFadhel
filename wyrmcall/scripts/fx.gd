class_name FX
extends RefCounted
## Small shared visual-effect helpers (glowing materials, particle bursts, floating text).


static func glow_mat(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func shrink_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c


static func particle_mesh(col: Color, size: float, energy := 3.0) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = glow_mat(col, energy)
	return sm


## One-shot explosion of glowing particles plus a short light flash.
static func burst(parent: Node, pos: Vector3, col: Color, amount := 40, speed := 5.0, size := 0.12) -> void:
	var p := CPUParticles3D.new()
	parent.add_child(p)
	p.global_position = pos
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.8
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -6, 0)
	p.mesh = particle_mesh(col, size)
	p.scale_amount_curve = shrink_curve()
	p.emitting = true

	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 5.0
	light.omni_range = 6.0
	parent.add_child(light)
	light.global_position = pos + Vector3(0, 0.5, 0)
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, 0.6)
	tw.tween_callback(light.queue_free)
	parent.get_tree().create_timer(1.5).timeout.connect(p.queue_free)


## A number (or word) that floats upward and fades out.
static func float_text(parent: Node, pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.font_size = 96
	l.outline_size = 18
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = pos
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "global_position", pos + Vector3(0, 1.6, 0), 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 1.0).set_delay(0.3)
	tw.chain().tween_callback(l.queue_free)


## A tall column of light that fades, used when a dragon is summoned.
static func light_pillar(parent: Node, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 1.1
	cyl.height = 8.0
	mi.mesh = cyl
	var m := glow_mat(col, 2.5)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.55
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0, 4, 0)
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1, 1, 1), 0.2)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.parallel().tween_property(mi, "scale", Vector3(0.05, 1, 0.05), 0.6)
	tw.tween_callback(mi.queue_free)
