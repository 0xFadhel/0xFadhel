class_name FX
extends RefCounted
## Shared visual effects: glow materials, billboard fire, bursts, shockwaves,
## breath streams, lightning, ash and floating text.

static var _soft_tex: Texture2D


static func glow_mat(col: Color, energy := 2.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func soft_texture() -> Texture2D:
	if _soft_tex == null:
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		g.add_point(0.35, Color(1, 1, 1, 0.6))
		var t := GradientTexture2D.new()
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		t.width = 64
		t.height = 64
		_soft_tex = t
	return _soft_tex


## Additive camera-facing glow sprite material for particles.
static func sprite_mat(brightness := 2.5, additive := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_texture()
	m.albedo_color = Color(brightness, brightness, brightness, 1.0)
	m.no_depth_test = false
	m.disable_receive_shadows = true
	return m


static func sprite_mesh(size: float, brightness := 2.5, additive := true) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = sprite_mat(brightness, additive)
	return q


static func ramp(colors: Array) -> Gradient:
	var g := Gradient.new()
	g.set_color(0, colors[0])
	g.set_color(1, colors[colors.size() - 1])
	for i in range(1, colors.size() - 1):
		g.add_point(float(i) / (colors.size() - 1), colors[i])
	return g


static func shrink_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 1))
	c.add_point(Vector2(1, 0))
	return c


static func grow_curve() -> Curve:
	var c := Curve.new()
	c.add_point(Vector2(0, 0.4))
	c.add_point(Vector2(0.3, 1.0))
	c.add_point(Vector2(1, 1.6))
	return c


static func particle_mesh(col: Color, size: float, energy := 3.0) -> SphereMesh:
	var sm := SphereMesh.new()
	sm.radius = size
	sm.height = size * 2.0
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = glow_mat(col, energy)
	return sm


static func _free_later(node: Node, seconds: float) -> void:
	node.get_tree().create_timer(seconds).timeout.connect(node.queue_free)


static func flash_light(parent: Node, pos: Vector3, col: Color, energy := 3.5, rng := 7.0, dur := 0.6) -> void:
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = energy
	light.omni_range = rng
	parent.add_child(light)
	light.global_position = pos
	var tw := light.create_tween()
	tw.tween_property(light, "light_energy", 0.0, dur)
	tw.tween_callback(light.queue_free)


## One-shot explosion: glowing sparks + soft fireball sprites + light flash.
static func burst(parent: Node, pos: Vector3, col: Color, amount := 40, speed := 5.0, size := 0.12) -> void:
	var p := CPUParticles3D.new()
	parent.add_child(p)
	p.global_position = pos
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = amount
	p.lifetime = 0.9
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -7, 0)
	p.mesh = sprite_mesh(size * 2.5, 1.8)
	p.color_ramp = ramp([col.lightened(0.6), col, Color(col.r, col.g, col.b, 0.0)])
	p.scale_amount_curve = shrink_curve()
	p.emitting = true

	var puff := CPUParticles3D.new()
	parent.add_child(puff)
	puff.global_position = pos
	puff.one_shot = true
	puff.explosiveness = 1.0
	puff.amount = 10
	puff.lifetime = 0.5
	puff.spread = 180.0
	puff.initial_velocity_min = 0.5
	puff.initial_velocity_max = 1.5
	puff.gravity = Vector3.ZERO
	puff.mesh = sprite_mesh(size * 8.0, 0.8)
	puff.color_ramp = ramp([col.lightened(0.4), Color(col.r, col.g, col.b, 0.0)])
	puff.scale_amount_curve = grow_curve()
	puff.emitting = true

	flash_light(parent, pos + Vector3(0, 0.5, 0), col)
	_free_later(p, 1.5)
	_free_later(puff, 1.0)


## Expanding glowing ring on the ground.
static func shockwave(parent: Node, pos: Vector3, col: Color, radius := 3.0) -> void:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = 0.9
	t.outer_radius = 1.0
	t.rings = 48
	mi.mesh = t
	var m := glow_mat(col, 4.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = pos
	mi.scale = Vector3(0.2, 0.3, 0.2)
	var tw := mi.create_tween().set_parallel(true)
	tw.tween_property(mi, "scale", Vector3(radius, 0.3, radius), 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.6)
	tw.chain().tween_callback(mi.queue_free)


## Element breath: a cone of billboard flame (or frost/void/spores) toward a target.
static func breath(parent: Node, from: Vector3, to: Vector3, element: String, accent: Color) -> void:
	var cols: Array
	match element:
		"fire":
			cols = [Color(1.0, 0.95, 0.6), Color(1.0, 0.55, 0.1), Color(0.8, 0.15, 0.02, 0.7), Color(0.1, 0.05, 0.05, 0.0)]
		"ice":
			cols = [Color(1, 1, 1), Color(0.6, 0.9, 1.0), Color(0.3, 0.6, 1.0, 0.6), Color(0.2, 0.4, 0.8, 0.0)]
		"storm":
			cols = [Color(1, 1, 1), Color(0.8, 0.75, 1.0), Color(0.5, 0.4, 1.0, 0.6), Color(0.3, 0.2, 0.8, 0.0)]
		"earth":
			cols = [Color(0.9, 1.0, 0.6), Color(0.5, 0.9, 0.3), Color(0.3, 0.5, 0.15, 0.6), Color(0.2, 0.3, 0.1, 0.0)]
		_:
			cols = [Color(1.0, 0.8, 1.0), accent, Color(0.4, 0.05, 0.6, 0.6), Color(0.1, 0.0, 0.15, 0.0)]
	var dist := from.distance_to(to)
	var p := CPUParticles3D.new()
	parent.add_child(p)
	p.global_position = from
	if dist > 0.1:
		p.look_at(to, Vector3.UP)
	p.direction = Vector3(0, 0, -1)
	p.spread = 9.0
	p.gravity = Vector3(0, 0.5, 0)
	p.lifetime = 0.5
	p.initial_velocity_min = dist / 0.5 * 0.85
	p.initial_velocity_max = dist / 0.5 * 1.1
	p.amount = 120
	p.mesh = sprite_mesh(0.4, 1.1)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.scale_amount_curve = grow_curve()
	p.color_ramp = ramp(cols)
	p.angle_min = 0.0
	p.angle_max = 360.0
	p.emitting = true
	flash_light(parent, from, cols[1], 2.5, 6.0, 0.8)
	parent.get_tree().create_timer(0.45).timeout.connect(func():
		if is_instance_valid(p):
			p.emitting = false)
	_free_later(p, 1.4)


## A jagged lightning bolt between two points that flickers out.
static func lightning(parent: Node, from: Vector3, to: Vector3, col: Color) -> void:
	var root := Node3D.new()
	parent.add_child(root)
	var mat := glow_mat(col.lightened(0.5), 8.0)
	var pts: Array[Vector3] = [from]
	var segs := 8
	for i in range(1, segs):
		var f := float(i) / segs
		pts.append(from.lerp(to, f) + Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)))
	pts.append(to)
	for i in segs:
		var a := pts[i]
		var b := pts[i + 1]
		var mi := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.06, 0.06, a.distance_to(b))
		mi.mesh = box
		mi.material_override = mat
		root.add_child(mi)
		mi.global_position = (a + b) * 0.5
		if a.distance_to(b) > 0.01:
			mi.look_at(b, Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT)
	flash_light(parent, to, col, 8.0, 8.0, 0.2)
	_free_later(root, 0.12)


## Dark ash and embers drifting up when a dragon dies.
static func ash(parent: Node, pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	parent.add_child(p)
	p.global_position = pos
	p.one_shot = true
	p.explosiveness = 0.6
	p.amount = 80
	p.lifetime = 2.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.9
	p.direction = Vector3.UP
	p.spread = 30.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, 0.8, 0)
	p.mesh = sprite_mesh(0.25, 2.0)
	p.color_ramp = ramp([Color(1, 0.6, 0.2), Color(0.6, 0.2, 0.05, 0.8), Color(0.1, 0.05, 0.05, 0.0)])
	p.scale_amount_curve = shrink_curve()
	p.emitting = true
	_free_later(p, 2.5)


## A number (or word) that floats upward and fades out.
static func float_text(parent: Node, pos: Vector3, text: String, col: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.font_size = 110
	l.outline_size = 22
	l.pixel_size = 0.006
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	parent.add_child(l)
	l.global_position = pos
	l.scale = Vector3.ONE * 0.3
	var tw := l.create_tween().set_parallel(true)
	tw.tween_property(l, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "global_position", pos + Vector3(0, 1.6, 0), 1.1).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.6)
	tw.chain().tween_callback(l.queue_free)


## A tall column of light that fades, used when a dragon is summoned.
static func light_pillar(parent: Node, pos: Vector3, col: Color) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.9
	cyl.bottom_radius = 1.2
	cyl.height = 10.0
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	var m := glow_mat(col, 3.0)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color.a = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	parent.add_child(mi)
	mi.global_position = pos + Vector3(0, 5, 0)
	mi.scale = Vector3(0.2, 1, 0.2)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3(1, 1, 1), 0.2)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.7)
	tw.parallel().tween_property(mi, "scale", Vector3(0.05, 1, 0.05), 0.7)
	tw.tween_callback(mi.queue_free)
	# rising spiral of sparks
	var p := CPUParticles3D.new()
	parent.add_child(p)
	p.global_position = pos
	p.one_shot = true
	p.explosiveness = 0.3
	p.amount = 60
	p.lifetime = 1.2
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 1.2
	p.emission_ring_inner_radius = 1.0
	p.emission_ring_height = 0.1
	p.direction = Vector3.UP
	p.spread = 5.0
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 6.0
	p.gravity = Vector3.ZERO
	p.orbit_velocity_min = 0.6
	p.orbit_velocity_max = 0.9
	p.mesh = sprite_mesh(0.25, 3.0)
	p.color_ramp = ramp([col.lightened(0.5), col, Color(col.r, col.g, col.b, 0.0)])
	p.emitting = true
	_free_later(p, 2.0)
