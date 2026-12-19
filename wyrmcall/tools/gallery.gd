extends Node3D
## Dev tool: shows every dragon side by side. Run: godot --path . res://tools/gallery.tscn
## Add `-- --shot=/path/file.png` to save a screenshot and quit.

func _ready() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.08, 0.06, 0.08)
	e.ambient_light_color = Color(0.5, 0.45, 0.5)
	e.ambient_light_energy = 0.6
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.glow_enabled = true
	e.ssao_enabled = true
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -40, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 150, 0)
	rim.light_color = Color(0.5, 0.6, 1.0)
	rim.light_energy = 0.8
	add_child(rim)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 20)
	floor_mi.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.2, 0.17, 0.16)
	floor_mi.material_override = fm
	add_child(floor_mi)
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	var i := 0
	for id in CardDB.CARDS:
		var c := CardDB.get_card(id)
		if c.type != "dragon" or (not only.is_empty() and not only.has(id)):
			continue
		var d := DragonVisual.new()
		add_child(d)
		d.setup(c)
		d.position = Vector3((i % 4) * 4.2 - 6.3, 0, (i / 4) * 5.0 - 2.5) if only.is_empty() else Vector3(i * 3.6 - 1.8, 0, 0)
		d.rotation_degrees.y = 145
		d.wing_spread = 0.5 if i % 2 == 0 else 0.0
		i += 1
	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(-3, 5.5, 10)
	cam.look_at(Vector3(-0.8, 1.0, 0))
	cam.fov = 55
	if not only.is_empty():
		cam.position = Vector3(1.5, 2.6, 5.2)
		cam.look_at(Vector3(0, 0.9, 0))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			await get_tree().create_timer(2.5).timeout
			get_viewport().get_texture().get_image().save_png(a.substr(7))
			get_tree().quit()
