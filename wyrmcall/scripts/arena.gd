class_name Arena
extends Node3D
## The battle arena: a stone platform floating over a lava sea, summoning
## circles, the rival's soul crystal, lighting, fog and ambient embers.

signal slot_clicked(side: int, index: int)
signal slot_hovered(side: int, index: int, on: bool)
signal crystal_clicked

const SLOT_X := [-5.7, -1.9, 1.9, 5.7]
const SIDE_Z := [2.9, -2.9]
const CRYSTAL_POS := Vector3(0, 0, -6.4)
const SIDE_COLORS := [Color(0.3, 0.65, 1.0), Color(1.0, 0.3, 0.22)]

const FLOOR_SHADER := preload("res://shaders/arena_floor.gdshader")
const LAVA_SHADER := preload("res://shaders/lava.gdshader")
const ROCK_SHADER := preload("res://shaders/rock.gdshader")
const RUNE_SHADER := preload("res://shaders/rune_circle.gdshader")

var rune_mats := [[], []]
var crystal: Node3D
var crystal_label: Label3D
var _gem: Node3D


func _ready() -> void:
	_build_environment()
	_build_platform()
	_build_slots()
	_build_crystal()
	_build_ambient()


static func slot_pos(side: int, i: int) -> Vector3:
	return Vector3(SLOT_X[i], 0, SIDE_Z[side])


func _mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat:
		mi.material_override = mat
	mi.position = pos
	(parent if parent else self).add_child(mi)
	return mi


func _shader_mat(shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	return m


func _build_environment() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.03, 0.02, 0.06)
	sky_mat.sky_horizon_color = Color(0.45, 0.12, 0.05)
	sky_mat.ground_horizon_color = Color(0.45, 0.12, 0.05)
	sky_mat.ground_bottom_color = Color(0.1, 0.02, 0.01)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.42, 0.4)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.5
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_strength = 1.0
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.008
	env.volumetric_fog_albedo = Color(0.9, 0.6, 0.5)
	env.volumetric_fog_emission = Color(0.12, 0.03, 0.01)
	env.volumetric_fog_emission_energy = 0.6
	env.volumetric_fog_length = 48.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.12
	env_node.environment = env
	add_child(env_node)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-52, -32, 0)
	key.light_energy = 1.35
	key.light_color = Color(1.0, 0.82, 0.65)
	key.shadow_enabled = true
	key.shadow_blur = 1.5
	key.directional_shadow_max_distance = 40.0
	add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-25, 165, 0)
	rim.light_energy = 0.9
	rim.light_color = Color(0.45, 0.55, 1.0)
	add_child(rim)

	# Lava glow from below the platform edges
	for p in [Vector3(-10, -1.5, 0), Vector3(10, -1.5, 0), Vector3(0, -1.5, -8.5), Vector3(0, -1.5, 8.5)]:
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.4, 0.1)
		l.light_energy = 3.0
		l.omni_range = 9.0
		l.position = p
		add_child(l)


func _build_platform() -> void:
	# Stone floor
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(17, 0.5, 13.5)
	var floor_mat := _shader_mat(FLOOR_SHADER)
	_mesh(floor_mesh, floor_mat, Vector3(0, -0.25, 0))

	# Bronze trim around the edge
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.45, 0.28, 0.14)
	trim_mat.metallic = 0.85
	trim_mat.roughness = 0.35
	for z in [-6.85, 6.85]:
		var b := BoxMesh.new()
		b.size = Vector3(17.6, 0.35, 0.3)
		_mesh(b, trim_mat, Vector3(0, -0.05, z))
	for x in [-8.6, 8.6]:
		var b := BoxMesh.new()
		b.size = Vector3(0.3, 0.35, 14.0)
		_mesh(b, trim_mat, Vector3(x, -0.05, 0))

	# Glowing center rift
	var rift := BoxMesh.new()
	rift.size = Vector3(16.5, 0.02, 0.1)
	_mesh(rift, FX.glow_mat(Color(1.0, 0.45, 0.12), 3.0), Vector3(0, 0.005, 0))

	# Floating rock island underneath
	var rock := CylinderMesh.new()
	rock.top_radius = 8.8
	rock.bottom_radius = 2.5
	rock.height = 9.0
	rock.radial_segments = 48
	rock.rings = 12
	_mesh(rock, _shader_mat(ROCK_SHADER), Vector3(0, -5.0, 0))

	# Lava sea far below
	var lava := PlaneMesh.new()
	lava.size = Vector2(260, 260)
	lava.subdivide_width = 60
	lava.subdivide_depth = 60
	_mesh(lava, _shader_mat(LAVA_SHADER), Vector3(0, -12, -20))

	# Corner pillars with braziers
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.22, 0.18, 0.17)
	stone.roughness = 0.9
	for cx in [-8.2, 8.2]:
		for cz in [-6.4, 6.4]:
			var pillar := CylinderMesh.new()
			pillar.top_radius = 0.38
			pillar.bottom_radius = 0.5
			pillar.height = 2.6
			_mesh(pillar, stone, Vector3(cx, 1.3, cz))
			var bowl := CylinderMesh.new()
			bowl.top_radius = 0.65
			bowl.bottom_radius = 0.3
			bowl.height = 0.4
			_mesh(bowl, trim_mat, Vector3(cx, 2.75, cz))
			_brazier_fire(Vector3(cx, 2.95, cz))


func _brazier_fire(pos: Vector3) -> void:
	var p := CPUParticles3D.new()
	add_child(p)
	p.position = pos
	p.amount = 40
	p.lifetime = 0.8
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3.UP
	p.spread = 12.0
	p.initial_velocity_min = 1.0
	p.initial_velocity_max = 2.2
	p.gravity = Vector3(0, 1.0, 0)
	p.mesh = FX.sprite_mesh(0.5, 1.2)
	p.scale_amount_curve = FX.shrink_curve()
	p.color_ramp = FX.ramp([Color(1, 0.9, 0.5), Color(1, 0.45, 0.1), Color(0.6, 0.1, 0.02, 0.0)])
	p.emitting = true
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.55, 0.2)
	light.light_energy = 2.5
	light.omni_range = 8.0
	light.shadow_enabled = false
	light.position = pos + Vector3(0, 0.4, 0)
	add_child(light)


func _build_slots() -> void:
	for side in 2:
		var col: Color = SIDE_COLORS[side]
		for i in 4:
			var pos := slot_pos(side, i)
			var plane := PlaneMesh.new()
			plane.size = Vector2(3.4, 3.4)
			var m := _shader_mat(RUNE_SHADER)
			m.set_shader_parameter("color", col)
			m.set_shader_parameter("intensity", 0.7)
			m.set_shader_parameter("spin", 0.2 if side == 0 else -0.2)
			rune_mats[side].append(m)
			_mesh(plane, m, pos + Vector3(0, 0.02, 0))

			var area := Area3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(3.4, 3.5, 3.6)
			shape.shape = box
			shape.position = Vector3(0, 1.6, 0)
			area.add_child(shape)
			area.position = pos
			add_child(area)
			area.input_event.connect(_on_area_input.bind(side, i))
			area.mouse_entered.connect(func(): slot_hovered.emit(side, i, true))
			area.mouse_exited.connect(func(): slot_hovered.emit(side, i, false))


func set_slot_glow(side: int, i: int, intensity: float) -> void:
	(rune_mats[side][i] as ShaderMaterial).set_shader_parameter("intensity", intensity)


func _on_area_input(_cam: Node, event: InputEvent, _pos: Vector3, _n: Vector3, _shape: int, side: int, i: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		slot_clicked.emit(side, i)


func _build_crystal() -> void:
	crystal = Node3D.new()
	crystal.position = CRYSTAL_POS
	add_child(crystal)
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.6, 2.6)
	var rm := _shader_mat(RUNE_SHADER)
	rm.set_shader_parameter("color", Color(1.0, 0.25, 0.35))
	rm.set_shader_parameter("spin", 0.5)
	_mesh(plane, rm, Vector3(0, 0.03, 0), crystal)
	_gem = Node3D.new()
	_gem.position = Vector3(0, 1.5, 0)
	crystal.add_child(_gem)
	var gem := SphereMesh.new()
	gem.radius = 0.55
	gem.height = 1.7
	gem.radial_segments = 6
	gem.rings = 2
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.9, 0.1, 0.25)
	gm.metallic = 0.3
	gm.roughness = 0.1
	gm.emission_enabled = true
	gm.emission = Color(1.0, 0.15, 0.3)
	gm.emission_energy_multiplier = 2.5
	gm.rim_enabled = true
	_mesh(gem, gm, Vector3.ZERO, _gem)
	var light := OmniLight3D.new()
	light.light_color = Color(1, 0.25, 0.35)
	light.light_energy = 2.5
	light.omni_range = 5.0
	_gem.add_child(light)
	crystal_label = Label3D.new()
	crystal_label.font_size = 64
	crystal_label.outline_size = 18
	crystal_label.pixel_size = 0.006
	crystal_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	crystal_label.no_depth_test = true
	crystal_label.position = Vector3(0, -0.1, 1.4)
	crystal.add_child(crystal_label)
	var area := Area3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 3.5, 2.4)
	shape.shape = box
	shape.position = Vector3(0, 1.5, 0)
	area.add_child(shape)
	crystal.add_child(area)
	area.input_event.connect(func(_c, event, _p, _n, _s):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			crystal_clicked.emit())


func _build_ambient() -> void:
	var p := CPUParticles3D.new()
	add_child(p)
	p.position = Vector3(0, 0.5, 0)
	p.amount = 160
	p.lifetime = 7.0
	p.preprocess = 7.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(14, 2, 11)
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.9
	p.gravity = Vector3(0.1, 0.25, 0)
	p.mesh = FX.sprite_mesh(0.12, 3.0)
	p.color_ramp = FX.ramp([Color(1, 0.6, 0.2, 0.0), Color(1, 0.55, 0.15), Color(1, 0.3, 0.05, 0.0)])
	p.emitting = true


func _process(_delta: float) -> void:
	if _gem:
		_gem.rotation.y += _delta * 1.1
		_gem.position.y = 1.5 + sin(Time.get_ticks_msec() / 500.0) * 0.12
