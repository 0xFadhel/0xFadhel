extends Node3D
## Wyrmcall — main game controller: builds the arena, runs the duel rules,
## handles input and drives the rival AI.
##
## Rules (prototype):
## - Each player starts with 30 Vitality and draws 4 cards (the rival draws 5).
## - Each turn: +1 max Ember (up to 10), Embers refill, draw a card.
## - Spend Embers to summon dragons (4 field slots) or cast spells.
## - Dragons can attack once per turn, starting the turn after they're summoned
##   (unless they have Swift). Combat is simultaneous: both dragons deal their
##   ATK to each other's HP.
## - You can only attack the rival directly when they have no dragons.
## - Reduce the rival to 0 Vitality to win.
##
## Run with the user arg `--autoplay` (godot --path . -- --autoplay) to let the
## AI play both sides.

const SLOT_X := [-5.1, -1.7, 1.7, 5.1]
const SIDE_Z := [2.7, -2.7]
const START_VITALITY := 30
const MAX_EMBERS := 10
const HAND_LIMIT := 8
const START_HAND := 4
const ENEMY_CRYSTAL_POS := Vector3(0, 0, -5.6)
const PLAYER_ORIGIN := Vector3(0, 5.5, 8.0)

class Unit:
	var card: Dictionary
	var atk: int
	var hp: int
	var max_hp: int
	var exhausted := true
	var node: DragonVisual

var players: Array = []
var current := 0
var busy := false
var game_over := false
var autoplay := false
var turn_number := 0

var mode := "idle"           # idle | attack_select | spell_target
var selected_slot := -1
var pending_spell := -1

var camera: Camera3D
var cam_base := Vector3.ZERO
var shake_amount := 0.0
var board: Node3D
var slot_mats := [[], []]
var enemy_crystal: Node3D
var crystal_label: Label3D

var hand_box: HBoxContainer
var player_label: Label
var enemy_label: Label
var message_label: Label
var end_turn_btn: Button
var log_label: RichTextLabel
var overlay: Control
var overlay_label: Label


func _ready() -> void:
	randomize()
	autoplay = OS.get_cmdline_user_args().has("--autoplay")
	get_viewport().physics_object_picking = true
	_build_world()
	_build_ui()
	new_game()
	_maybe_capture_screenshots()


## Dev helper: `-- --autoplay --shots=/path/prefix` saves screenshots during play.
func _maybe_capture_screenshots() -> void:
	var prefix := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			prefix = a.substr(8)
	if prefix == "":
		return
	for i in 8:
		await wait(5.0)
		get_viewport().get_texture().get_image().save_png("%s_%d.png" % [prefix, i])
	get_tree().quit()


# ================================================================== WORLD

func _build_world() -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.05, 0.03, 0.1)
	sky_mat.sky_horizon_color = Color(0.4, 0.13, 0.08)
	sky_mat.ground_horizon_color = Color(0.25, 0.08, 0.05)
	sky_mat.ground_bottom_color = Color(0.02, 0.01, 0.02)
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.9
	env.glow_bloom = 0.08
	env_node.environment = env
	add_child(env_node)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_energy = 1.2
	sun.light_color = Color(1.0, 0.85, 0.7)
	sun.shadow_enabled = true
	add_child(sun)

	camera = Camera3D.new()
	camera.fov = 50
	add_child(camera)
	camera.position = Vector3(0, 10.5, 10.5)
	camera.look_at(Vector3(0, 0, 0.9))
	camera.current = true
	cam_base = camera.position

	board = Node3D.new()
	add_child(board)

	# Stone arena floor and border
	var floor_mesh := BoxMesh.new()
	floor_mesh.size = Vector3(15, 0.4, 11.5)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.16, 0.13, 0.14)
	floor_mat.roughness = 0.9
	_add_mesh(board, floor_mesh, floor_mat, Vector3(0, -0.2, 0))
	var rim_mesh := BoxMesh.new()
	rim_mesh.size = Vector3(16, 0.3, 12.5)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.albedo_color = Color(0.3, 0.2, 0.12)
	rim_mat.metallic = 0.6
	rim_mat.roughness = 0.4
	_add_mesh(board, rim_mesh, rim_mat, Vector3(0, -0.35, 0))

	# Glowing center line
	var line := BoxMesh.new()
	line.size = Vector3(14, 0.02, 0.08)
	_add_mesh(board, line, FX.glow_mat(Color(1.0, 0.45, 0.15), 2.0), Vector3(0, 0.01, 0))

	# Torch pillars in the corners
	for cx in [-7.3, 7.3]:
		for cz in [-5.5, 5.5]:
			var pillar := CylinderMesh.new()
			pillar.top_radius = 0.3
			pillar.bottom_radius = 0.4
			pillar.height = 2.2
			_add_mesh(board, pillar, rim_mat, Vector3(cx, 1.1, cz))
			_add_mesh(board, FX.particle_mesh(Color(1, 0.55, 0.15), 0.25, 6.0), null, Vector3(cx, 2.4, cz))
			var torch := OmniLight3D.new()
			torch.light_color = Color(1, 0.55, 0.2)
			torch.light_energy = 2.0
			torch.omni_range = 7.0
			torch.position = Vector3(cx, 2.8, cz)
			board.add_child(torch)

	# Summoning circles (clickable)
	for side in 2:
		var col := Color(0.3, 0.6, 1.0) if side == 0 else Color(1.0, 0.3, 0.25)
		for i in 4:
			var pos := slot_pos(side, i)
			var disc := CylinderMesh.new()
			disc.top_radius = 1.25
			disc.bottom_radius = 1.25
			disc.height = 0.04
			var m := FX.glow_mat(col, 0.6)
			m.albedo_color = col.darkened(0.5)
			slot_mats[side].append(m)
			_add_mesh(board, disc, m, pos + Vector3(0, 0.02, 0))
			var ring := TorusMesh.new()
			ring.inner_radius = 1.25
			ring.outer_radius = 1.35
			_add_mesh(board, ring, FX.glow_mat(col, 1.5), pos + Vector3(0, 0.03, 0))

			var area := Area3D.new()
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(3.0, 3.5, 3.4)
			shape.shape = box
			shape.position = Vector3(0, 1.6, 0)
			area.add_child(shape)
			area.position = pos
			board.add_child(area)
			area.input_event.connect(_on_slot_input.bind(side, i))
			area.mouse_entered.connect(_on_slot_hover.bind(side, i, true))
			area.mouse_exited.connect(_on_slot_hover.bind(side, i, false))

	# Rival's soul crystal (attack it directly when their field is empty)
	enemy_crystal = Node3D.new()
	enemy_crystal.position = ENEMY_CRYSTAL_POS
	board.add_child(enemy_crystal)
	var gem := SphereMesh.new()
	gem.radius = 0.6
	gem.height = 1.8
	gem.radial_segments = 4
	gem.rings = 2
	var gem_mi := _add_mesh(enemy_crystal, gem, FX.glow_mat(Color(1.0, 0.25, 0.35), 2.5), Vector3(0, 1.4, 0))
	gem_mi.name = "Gem"
	var gem_light := OmniLight3D.new()
	gem_light.light_color = Color(1, 0.3, 0.35)
	gem_light.light_energy = 2.0
	gem_light.omni_range = 4.0
	gem_light.position = Vector3(0, 1.4, 0)
	enemy_crystal.add_child(gem_light)
	crystal_label = Label3D.new()
	crystal_label.font_size = 64
	crystal_label.outline_size = 16
	crystal_label.pixel_size = 0.006
	crystal_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	crystal_label.no_depth_test = true
	crystal_label.position = Vector3(0, -0.2, 1.1)
	enemy_crystal.add_child(crystal_label)
	var c_area := Area3D.new()
	var c_shape := CollisionShape3D.new()
	var c_box := BoxShape3D.new()
	c_box.size = Vector3(2.5, 3.5, 2.0)
	c_shape.shape = c_box
	c_shape.position = Vector3(0, 1.5, 0)
	c_area.add_child(c_shape)
	enemy_crystal.add_child(c_area)
	c_area.input_event.connect(_on_crystal_input)


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	if mat:
		mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


func slot_pos(side: int, i: int) -> Vector3:
	return Vector3(SLOT_X[i], 0, SIDE_Z[side])


func _process(delta: float) -> void:
	if shake_amount > 0.0:
		shake_amount = maxf(0.0, shake_amount - delta)
		camera.position = cam_base + Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake_amount * 0.7
	else:
		camera.position = cam_base
	if enemy_crystal:
		var gem := enemy_crystal.get_node("Gem") as Node3D
		gem.rotate_y(delta * 1.2)
		gem.position.y = 1.4 + sin(Time.get_ticks_msec() / 500.0) * 0.12


func shake(amount: float) -> void:
	shake_amount = maxf(shake_amount, amount)


# ================================================================== UI

func _panel_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.03, 0.05, 0.8)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	return sb


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var title := Label.new()
	title.text = "WYRMCALL"
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(1, 0.6, 0.25))
	title.add_theme_color_override("font_outline_color", Color.BLACK)
	title.add_theme_constant_override("outline_size", 8)
	title.position = Vector2(20, 12)
	root.add_child(title)

	var enemy_panel := PanelContainer.new()
	enemy_panel.add_theme_stylebox_override("panel", _panel_style(Color(1, 0.3, 0.25)))
	enemy_panel.position = Vector2(20, 60)
	root.add_child(enemy_panel)
	enemy_label = Label.new()
	enemy_label.add_theme_font_size_override("font_size", 18)
	enemy_panel.add_child(enemy_label)

	var player_panel := PanelContainer.new()
	player_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.3, 0.6, 1.0)))
	player_panel.position = Vector2(20, 470)
	root.add_child(player_panel)
	player_label = Label.new()
	player_label.add_theme_font_size_override("font_size", 18)
	player_panel.add_child(player_label)

	message_label = Label.new()
	message_label.anchor_left = 0.0
	message_label.anchor_right = 1.0
	message_label.offset_top = 64
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 24)
	message_label.add_theme_color_override("font_outline_color", Color.BLACK)
	message_label.add_theme_constant_override("outline_size", 8)
	root.add_child(message_label)

	var log_panel := PanelContainer.new()
	log_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.6, 0.45, 0.3)))
	log_panel.anchor_left = 1.0
	log_panel.anchor_right = 1.0
	log_panel.offset_left = -360
	log_panel.offset_right = -20
	log_panel.offset_top = 60
	log_panel.offset_bottom = 330
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 14)
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_label)

	end_turn_btn = Button.new()
	end_turn_btn.text = "END TURN"
	end_turn_btn.anchor_left = 1.0
	end_turn_btn.anchor_right = 1.0
	end_turn_btn.anchor_top = 0.5
	end_turn_btn.anchor_bottom = 0.5
	end_turn_btn.offset_left = -200
	end_turn_btn.offset_right = -30
	end_turn_btn.offset_top = -10
	end_turn_btn.offset_bottom = 55
	end_turn_btn.add_theme_font_size_override("font_size", 22)
	var eb := _panel_style(Color(1, 0.6, 0.25))
	eb.bg_color = Color(0.35, 0.15, 0.05, 0.95)
	end_turn_btn.add_theme_stylebox_override("normal", eb)
	var ebh := eb.duplicate() as StyleBoxFlat
	ebh.bg_color = Color(0.55, 0.25, 0.08, 0.95)
	end_turn_btn.add_theme_stylebox_override("hover", ebh)
	end_turn_btn.add_theme_stylebox_override("pressed", ebh)
	end_turn_btn.pressed.connect(_on_end_turn_pressed)
	root.add_child(end_turn_btn)

	var help := Label.new()
	help.text = "Click a card to play it  •  Click your dragon, then an enemy to attack  •  Right-click to cancel"
	help.anchor_left = 0.0
	help.anchor_right = 1.0
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_top = -258
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_color_override("font_color", Color(1, 1, 1, 0.6))
	root.add_child(help)

	hand_box = HBoxContainer.new()
	hand_box.anchor_left = 0.0
	hand_box.anchor_right = 1.0
	hand_box.anchor_top = 1.0
	hand_box.anchor_bottom = 1.0
	hand_box.offset_top = -232
	hand_box.offset_bottom = -12
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_box.add_theme_constant_override("separation", 10)
	hand_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hand_box)

	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0, 0, 0, 0.7)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	root.add_child(overlay)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	overlay.add_child(vb)
	overlay_label = Label.new()
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.add_theme_font_size_override("font_size", 72)
	vb.add_child(overlay_label)
	var again := Button.new()
	again.text = "Duel again"
	again.add_theme_font_size_override("font_size", 28)
	again.pressed.connect(new_game)
	vb.add_child(again)


func _make_card_button(c: Dictionary, idx: int, playable: bool) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(160, 215)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.text = CardDB.describe(c)
	b.add_theme_font_size_override("font_size", 15)
	var col: Color = CardDB.ELEMENT_COLORS[c["element"]]
	var sb := StyleBoxFlat.new()
	sb.bg_color = col.darkened(0.72)
	sb.border_color = col if playable else col.darkened(0.5)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sbh := sb.duplicate() as StyleBoxFlat
	sbh.bg_color = col.darkened(0.5)
	sbh.border_color = Color(1, 0.9, 0.5)
	b.add_theme_stylebox_override("hover", sbh)
	b.add_theme_stylebox_override("pressed", sbh)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	if mode == "spell_target" and idx == pending_spell:
		b.add_theme_stylebox_override("normal", sbh)
	if not playable:
		b.modulate = Color(0.6, 0.6, 0.6)
	b.pressed.connect(_on_hand_card_pressed.bind(idx))
	return b


func refresh_all() -> void:
	if players.is_empty():
		return
	var me: Dictionary = players[0]
	var foe: Dictionary = players[1]
	player_label.text = "YOU\nVitality: %d / %d\nEmbers: %d / %d\nDeck: %d   Hand: %d" % [
		me.vitality, START_VITALITY, me.embers, me.max_embers, me.deck.size(), me.hand.size()]
	enemy_label.text = "RIVAL WYRMLORD\nVitality: %d / %d\nEmbers: %d / %d\nDeck: %d   Hand: %d" % [
		foe.vitality, START_VITALITY, foe.embers, foe.max_embers, foe.deck.size(), foe.hand.size()]
	crystal_label.text = "RIVAL  %d" % foe.vitality

	for child in hand_box.get_children():
		hand_box.remove_child(child)
		child.queue_free()
	for i in me.hand.size():
		var c: Dictionary = me.hand[i]
		var playable: bool = current == 0 and c.cost <= me.embers and not game_over
		hand_box.add_child(_make_card_button(c, i, playable))

	for p in 2:
		for i in 4:
			var u: Unit = players[p].field[i]
			if u:
				u.node.set_stats(u.atk, u.hp, u.max_hp)
				u.node.set_ready(p == 0 and current == 0 and not u.exhausted and not game_over)
				u.node.set_selected(p == 0 and mode == "attack_select" and i == selected_slot)
	end_turn_btn.disabled = current != 0 or game_over or autoplay


func show_message(t: String) -> void:
	message_label.text = t


func log_msg(t: String) -> void:
	log_label.append_text(t + "\n")
	var re := RegEx.create_from_string("\\[/?[^\\]]+\\]")
	print(re.sub(t, "", true))


func _on_slot_hover(side: int, i: int, on: bool) -> void:
	var m: StandardMaterial3D = slot_mats[side][i]
	m.emission_energy_multiplier = 1.8 if on else 0.6


# ================================================================== GAME FLOW

func new_game() -> void:
	for p in players:
		for u in p.field:
			if u and is_instance_valid(u.node):
				u.node.queue_free()
	players = []
	for i in 2:
		players.append({
			"vitality": START_VITALITY, "embers": 0, "max_embers": 0,
			"deck": CardDB.build_deck(), "hand": [], "field": [null, null, null, null],
		})
	game_over = false
	busy = false
	mode = "idle"
	selected_slot = -1
	pending_spell = -1
	turn_number = 0
	overlay.visible = false
	log_label.clear()
	for i in START_HAND:
		draw(0, true)
		draw(1, true)
	draw(1, true)
	log_msg("[color=orange]A new duel begins![/color]")
	start_turn(0, true)


func draw(p: int, quiet := false) -> void:
	var pl: Dictionary = players[p]
	if pl.deck.is_empty():
		pl.vitality -= 2
		log_msg("%s deck is empty! 2 fatigue damage." % _whose(p))
		return
	var c: Dictionary = pl.deck.pop_back()
	if pl.hand.size() >= HAND_LIMIT:
		if not quiet:
			log_msg("%s hand is full — %s burns away." % [_whose(p), c.name])
		return
	pl.hand.append(c)


func _who(p: int) -> String:
	return "You" if p == 0 else "Rival"


func _whose(p: int) -> String:
	return "Your" if p == 0 else "Rival's"


func start_turn(p: int, skip_draw := false) -> void:
	current = p
	turn_number += 1
	var pl: Dictionary = players[p]
	pl.max_embers = mini(MAX_EMBERS, pl.max_embers + 1)
	pl.embers = pl.max_embers
	for u in pl.field:
		if u:
			u.exhausted = false
	if not skip_draw:
		draw(p)
	mode = "idle"
	selected_slot = -1
	pending_spell = -1
	refresh_all()
	if check_game_over():
		return
	if p == 1 or autoplay:
		show_message("Rival's turn..." if p == 1 else "Autoplay: your AI is thinking...")
		await run_ai(p)
	else:
		show_message("Your turn — play cards, then attack with your dragons.")


func end_turn() -> void:
	if game_over:
		return
	mode = "idle"
	selected_slot = -1
	start_turn(1 - current)


func check_game_over() -> bool:
	if game_over:
		return true
	if players[0].vitality <= 0 or players[1].vitality <= 0:
		game_over = true
		var won: bool = players[1].vitality <= 0 and players[0].vitality > 0
		overlay_label.text = "VICTORY!" if won else "DEFEAT"
		overlay_label.add_theme_color_override("font_color", Color(1, 0.8, 0.3) if won else Color(1, 0.3, 0.3))
		overlay.visible = true
		log_msg("[color=yellow]%s[/color]" % ("You win the duel!" if won else "The rival wins the duel."))
		show_message("")
		refresh_all()
		return true
	return false


func wait(t: float) -> void:
	await get_tree().create_timer(t).timeout


# ================================================================== ACTIONS

func summon(p: int, hand_idx: int, slot: int) -> void:
	busy = true
	var pl: Dictionary = players[p]
	var c: Dictionary = pl.hand[hand_idx]
	pl.hand.remove_at(hand_idx)
	pl.embers -= c.cost
	var u := Unit.new()
	u.card = c
	u.atk = c.atk
	u.hp = c.hp
	u.max_hp = c.hp
	u.exhausted = not c.get("keywords", []).has("swift")
	var d := DragonVisual.new()
	board.add_child(d)
	d.position = slot_pos(p, slot)
	if p == 1:
		d.rotation_degrees.y = 180
	d.setup(c)
	u.node = d
	pl.field[slot] = u
	log_msg("%s summon%s [b]%s[/b]!" % [_who(p), "" if p == 0 else "s", c.name])
	refresh_all()
	await d.play_summon()
	shake(0.12)
	busy = false
	refresh_all()


func attack(p: int, a_slot: int, t_slot: int) -> void:
	busy = true
	var me: Dictionary = players[p]
	var foe: Dictionary = players[1 - p]
	var a: Unit = me.field[a_slot]
	a.exhausted = true
	mode = "idle"
	selected_slot = -1
	refresh_all()
	if t_slot == -1:
		var target := ENEMY_CRYSTAL_POS if p == 0 else PLAYER_ORIGIN - Vector3(0, 4.5, 0)
		log_msg("%s %s strikes %s directly for %d!" % [_whose(p), a.card.name, "the Rival" if p == 0 else "you", a.atk])
		await a.node.play_attack(target)
		damage_player(1 - p, a.atk, target + Vector3(0, 1.5, 0))
		shake(0.35)
		await wait(0.6)
	else:
		var d: Unit = foe.field[t_slot]
		log_msg("%s attacks %s (%d vs %d)" % [a.card.name, d.card.name, a.atk, d.atk])
		await a.node.play_attack(d.node.global_position)
		d.node.breathe(a.node.global_position + Vector3(0, 1.2, 0))
		await wait(0.15)
		d.hp -= a.atk
		a.hp -= d.atk
		d.node.play_hit(a.atk)
		if d.atk > 0:
			a.node.play_hit(d.atk)
		shake(0.2)
		await wait(0.7)
		check_deaths()
	await wait(0.3)
	busy = false
	refresh_all()
	check_game_over()


func damage_player(p: int, amount: int, fx_pos: Vector3) -> void:
	players[p].vitality -= amount
	FX.burst(board, fx_pos, Color(1, 0.3, 0.3), 50, 6.0, 0.12)
	FX.float_text(board, fx_pos, "-%d" % amount, Color(1, 0.35, 0.3))
	refresh_all()


func check_deaths() -> void:
	for p in 2:
		for i in 4:
			var u: Unit = players[p].field[i]
			if u and u.hp <= 0:
				players[p].field[i] = null
				log_msg("%s is destroyed!" % u.card.name)
				u.node.play_death()
	refresh_all()


func cast_spell(p: int, hand_idx: int, t_slot := -1) -> void:
	busy = true
	var me: Dictionary = players[p]
	var foe: Dictionary = players[1 - p]
	var c: Dictionary = me.hand[hand_idx]
	me.hand.remove_at(hand_idx)
	me.embers -= c.cost
	mode = "idle"
	pending_spell = -1
	refresh_all()
	var origin := PLAYER_ORIGIN if p == 0 else ENEMY_CRYSTAL_POS + Vector3(0, 2.5, 0)
	var col: Color = CardDB.ELEMENT_COLORS["fire"]
	match c.effect:
		"damage":
			var u: Unit = foe.field[t_slot]
			log_msg("%s cast%s Fireball on %s!" % [_who(p), "" if p == 0 else "s", u.card.name])
			await projectile(origin, u.node.global_position + Vector3(0, 1, 0), col)
			u.hp -= c.amount
			u.node.play_hit(c.amount)
			shake(0.2)
		"buff":
			var u: Unit = me.field[t_slot]
			log_msg("%s cast%s Dragon's Roar: %s gains +%d ATK!" % [_who(p), "" if p == 0 else "s", u.card.name, c.amount])
			u.atk += c.amount
			u.node.play_buff(c.amount)
		"heal":
			me.vitality = mini(START_VITALITY, me.vitality + c.amount)
			log_msg("%s restore%s %d Vitality." % [_who(p), "" if p == 0 else "s", c.amount])
			var pos := PLAYER_ORIGIN - Vector3(0, 3.5, 1.5) if p == 0 else ENEMY_CRYSTAL_POS + Vector3(0, 1.5, 0)
			FX.burst(board, pos, Color(0.4, 1.0, 0.5), 60, 4.0, 0.12)
			FX.float_text(board, pos, "+%d" % c.amount, Color(0.4, 1.0, 0.5))
		"aoe":
			log_msg("%s call%s down a Meteor Storm!" % [_who(p), "" if p == 0 else "s"])
			var hit: Array = []
			for i in 4:
				var u: Unit = foe.field[i]
				if u:
					hit.append(u)
					var to := u.node.global_position + Vector3(0, 1, 0)
					projectile(to + Vector3(randf_range(-2, 2), 9, randf_range(-1, 1)), to, Color(1, 0.4, 0.1))
			await wait(0.5)
			for u in hit:
				u.hp -= c.amount
				u.node.play_hit(c.amount)
			shake(0.35)
	await wait(0.6)
	check_deaths()
	busy = false
	refresh_all()
	check_game_over()


func projectile(from: Vector3, to: Vector3, col: Color) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.3
	s.height = 0.6
	m.mesh = s
	m.material_override = FX.glow_mat(col.lightened(0.2), 5.0)
	board.add_child(m)
	m.global_position = from
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 3.0
	light.omni_range = 4.0
	m.add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 40
	trail.lifetime = 0.3
	trail.gravity = Vector3.ZERO
	trail.initial_velocity_max = 0.5
	trail.spread = 180
	trail.mesh = FX.particle_mesh(col, 0.15, 3.0)
	trail.scale_amount_curve = FX.shrink_curve()
	m.add_child(trail)
	trail.emitting = true
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", to, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	FX.burst(board, to, col, 45, 6.0, 0.14)
	m.queue_free()


# ================================================================== PLAYER INPUT

func _player_can_act() -> bool:
	return current == 0 and not busy and not game_over and not autoplay


func _cancel_modes() -> void:
	mode = "idle"
	selected_slot = -1
	pending_spell = -1
	refresh_all()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if mode != "idle":
			_cancel_modes()
			show_message("Cancelled.")
	elif event.is_action_pressed("ui_accept") and _player_can_act():
		end_turn()


func _on_end_turn_pressed() -> void:
	if _player_can_act():
		end_turn()


func _on_hand_card_pressed(idx: int) -> void:
	if not _player_can_act():
		return
	var me: Dictionary = players[0]
	if idx >= me.hand.size():
		return
	var c: Dictionary = me.hand[idx]
	_cancel_modes()
	if c.cost > me.embers:
		show_message("Not enough Embers for %s (needs %d)." % [c.name, c.cost])
		return
	if c.type == "dragon":
		var slot: int = me.field.find(null)
		if slot == -1:
			show_message("Your field is full.")
			return
		await summon(0, idx, slot)
		show_message("Your turn — play cards, then attack with your dragons.")
		return
	match c.target:
		"enemy":
			if not _has_units(1):
				show_message("There are no enemy dragons to target.")
				return
			mode = "spell_target"
			pending_spell = idx
			show_message("Choose an enemy dragon for %s (right-click to cancel)." % c.name)
		"ally":
			if not _has_units(0):
				show_message("You have no dragons to target.")
				return
			mode = "spell_target"
			pending_spell = idx
			show_message("Choose one of your dragons for %s (right-click to cancel)." % c.name)
		_:
			await cast_spell(0, idx)
	refresh_all()


func _on_slot_input(_cam: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape: int, side: int, idx: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_slot_clicked(side, idx)


func _on_slot_clicked(side: int, idx: int) -> void:
	if not _player_can_act():
		return
	var u: Unit = players[side].field[idx]
	if mode == "spell_target":
		var c: Dictionary = players[0].hand[pending_spell]
		var want := 1 if c.target == "enemy" else 0
		if side == want and u:
			var hi := pending_spell
			await cast_spell(0, hi, idx)
			show_message("Your turn — play cards, then attack with your dragons.")
		return
	if side == 0:
		if u == null:
			return
		if u.exhausted:
			show_message("%s can't attack right now." % u.card.name)
			return
		mode = "attack_select"
		selected_slot = idx
		refresh_all()
		if _has_units(1):
			show_message("Choose an enemy dragon for %s to attack." % u.card.name)
		else:
			show_message("The rival is defenseless — click their crystal to strike!")
		return
	if mode == "attack_select" and u:
		await attack(0, selected_slot, idx)
		if not game_over:
			show_message("Your turn — play cards, then attack with your dragons.")


func _on_crystal_input(_cam: Node, event: InputEvent, _pos: Vector3, _normal: Vector3, _shape: int) -> void:
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	if not _player_can_act() or mode != "attack_select":
		return
	if _has_units(1):
		show_message("You must defeat the rival's dragons before striking them directly.")
		return
	await attack(0, selected_slot, -1)
	if not game_over:
		show_message("Your turn — play cards, then attack with your dragons.")


func _has_units(p: int) -> bool:
	for u in players[p].field:
		if u:
			return true
	return false


# ================================================================== AI

func run_ai(p: int) -> void:
	await wait(0.8)
	var me: Dictionary = players[p]
	# Play phase: keep playing the most expensive useful card we can afford.
	var acted := true
	while acted and not game_over:
		acted = false
		var best := -1
		var best_cost := -1
		for i in me.hand.size():
			var c: Dictionary = me.hand[i]
			if c.cost <= me.embers and _ai_can_use(p, c) and c.cost > best_cost:
				best = i
				best_cost = c.cost
		if best >= 0:
			var c: Dictionary = me.hand[best]
			if c.type == "dragon":
				await summon(p, best, me.field.find(null))
			else:
				await cast_spell(p, best, _ai_spell_target(p, c))
			acted = true
			await wait(0.4)
	# Attack phase
	for i in 4:
		if game_over:
			return
		var u: Unit = me.field[i]
		if u == null or u.exhausted:
			continue
		var t := _ai_pick_target(p, u)
		if t == -2:
			continue
		await attack(p, i, t)
		await wait(0.3)
	if not game_over:
		await wait(0.4)
		end_turn()


func _ai_can_use(p: int, c: Dictionary) -> bool:
	var me: Dictionary = players[p]
	if c.type == "dragon":
		return me.field.has(null)
	match c.effect:
		"damage":
			return _has_units(1 - p)
		"buff":
			return _has_units(p)
		"heal":
			return me.vitality <= START_VITALITY - c.amount
		"aoe":
			var n := 0
			for u in players[1 - p].field:
				if u:
					n += 1
			return n >= 2
	return false


func _ai_spell_target(p: int, c: Dictionary) -> int:
	var side := 1 - p if c.target == "enemy" else p
	if c.target == "none":
		return -1
	var best := -1
	var best_score := -INF
	for i in 4:
		var u: Unit = players[side].field[i]
		if u == null:
			continue
		var score := float(u.atk)
		if c.effect == "damage" and u.hp <= c.amount:
			score += 10.0
		if c.effect == "buff" and not u.exhausted:
			score += 5.0
		if score > best_score:
			best_score = score
			best = i
	return best


## Returns a target slot, -1 for a direct attack, or -2 to hold back.
func _ai_pick_target(p: int, u: Unit) -> int:
	var foe: Dictionary = players[1 - p]
	if not _has_units(1 - p):
		return -1
	var best := -2
	var best_score := 0.0
	for i in 4:
		var d: Unit = foe.field[i]
		if d == null:
			continue
		var kills := u.atk >= d.hp
		var survives := d.atk < u.hp
		var score := 0.0
		if kills and survives:
			score = 20.0 + d.atk + d.card.cost
		elif kills and d.card.cost >= u.card.cost:
			score = 10.0 + d.card.cost - u.card.cost
		elif survives and u.atk > 0:
			score = 2.0 + u.atk * 0.1
		if score > best_score:
			best_score = score
			best = i
	return best
