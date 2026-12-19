extends Node3D
## Wyrmcall — main game controller: duel rules, turn flow, player input,
## battle cinematics and the rival AI. The world lives in Arena, the
## interface in Hud.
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
## Dev flags (after `--` on the command line):
##   --autoplay        the AI plays both sides
##   --fast            skip cinematics
##   --shots=/prefix   save a screenshot every few seconds, then quit

const START_VITALITY := 30
const MAX_EMBERS := 10
const HAND_LIMIT := 8
const START_HAND := 4
const PLAYER_ORIGIN := Vector3(0, 5.5, 9.0)
const CAM_HOME_POS := Vector3(0, 9.6, 10.8)
const CAM_HOME_LOOK := Vector3(0, 0, 0.4)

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
var fast := false

var mode := "idle"           # idle | attack_select | spell_target
var selected_slot := -1
var pending_spell := -1
var hovered_slot := Vector2i(-1, -1)

var arena: Arena
var hud: Hud
var camera: Camera3D
var cam_home: Transform3D
var cam_xf: Transform3D
var shake_amount := 0.0


func _ready() -> void:
	randomize()
	var args := OS.get_cmdline_user_args()
	autoplay = args.has("--autoplay")
	fast = args.has("--fast")
	get_viewport().physics_object_picking = true

	arena = Arena.new()
	add_child(arena)
	arena.slot_clicked.connect(_on_slot_clicked)
	arena.slot_hovered.connect(_on_slot_hovered)
	arena.crystal_clicked.connect(_on_crystal_clicked)

	camera = Camera3D.new()
	camera.fov = 48
	add_child(camera)
	cam_home = Transform3D(Basis(), CAM_HOME_POS).looking_at(CAM_HOME_LOOK, Vector3.UP)
	cam_xf = cam_home
	camera.global_transform = cam_home
	camera.current = true

	hud = Hud.new()
	add_child(hud)
	hud.card_clicked.connect(_on_hand_card_pressed)
	hud.end_turn_pressed.connect(_on_end_turn_pressed)
	hud.restart_pressed.connect(new_game)

	hud.show_message("Summoning the dragons...")
	await _render_portraits()
	new_game()
	_maybe_capture_screenshots(args)


func _maybe_capture_screenshots(args: PackedStringArray) -> void:
	var prefix := ""
	var every := 3.0
	var count := 14
	for a in args:
		if a.begins_with("--shots="):
			prefix = a.substr(8)
		elif a.begins_with("--shot-every="):
			every = float(a.substr(13))
		elif a.begins_with("--shot-count="):
			count = int(a.substr(13))
	if prefix == "":
		return
	for i in count:
		await get_tree().create_timer(every, true, false, true).timeout
		get_viewport().get_texture().get_image().save_png("%s_%02d.png" % [prefix, i])
	get_tree().quit()


## Render a portrait of every dragon for the card art.
func _render_portraits() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(304, 256)
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_color = Color(0.6, 0.5, 0.55)
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env_node.environment = env
	vp.add_child(env_node)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35, -50, 0)
	key.light_energy = 1.0
	vp.add_child(key)
	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-15, 160, 0)
	rim.light_energy = 1.0
	rim.light_color = Color(0.6, 0.7, 1.0)
	vp.add_child(rim)
	var cam := Camera3D.new()
	cam.fov = 40
	vp.add_child(cam)
	for id in CardDB.CARDS:
		var c := CardDB.get_card(id)
		if c.type != "dragon":
			continue
		var d := DragonVisual.new()
		vp.add_child(d)
		d.setup(c, true)
		d.rotation_degrees.y = 210
		d.wing_spread = 0.65
		d.neck_pose = 0.25
		d.jaw_open = 0.5
		var serpent: bool = c.look.get("arch", "") == "serpent"
		var focus := d.model_root.to_global(Vector3(0, 1.55 if serpent else 1.75, -1.0))
		cam.position = d.model_root.to_global(Vector3(-2.9, 2.6, -4.4))
		cam.look_at(focus, Vector3.UP)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		hud.portraits[id] = ImageTexture.create_from_image(img)
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--portraits="):
				img.save_png("%s/%s.png" % [a.substr(12), id])
		d.queue_free()
	vp.queue_free()


# ================================================================== CAMERA

func _process(delta: float) -> void:
	var xf := cam_xf
	if shake_amount > 0.0:
		shake_amount = maxf(0.0, shake_amount - delta)
		xf.origin += Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * shake_amount * 0.6
	camera.global_transform = xf


func shake(amount: float) -> void:
	shake_amount = maxf(shake_amount, amount)


func _cam_to(target: Transform3D, dur: float) -> void:
	if fast:
		cam_xf = target
		return
	var from := cam_xf
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_method(func(w: float): cam_xf = from.interpolate_with(target, w), 0.0, 1.0, dur)
	await tw.finished


func _battle_cam(a: Vector3, b: Vector3) -> Transform3D:
	var mid := (a + b) * 0.5
	var d := b - a
	d.y = 0
	var side := d.normalized().cross(Vector3.UP)
	if absf(side.x) < 0.01:
		side = Vector3.RIGHT
	if randf() < 0.5:
		side = -side
	var pos := mid + side * 7.6 + Vector3(0, 3.0, 3.6)
	return Transform3D(Basis(), pos).looking_at(mid + Vector3(0, 1.1, 0), Vector3.UP)


func _focus_cam(p: Vector3) -> Transform3D:
	var pos := p + Vector3(p.x * 0.15, 4.6, 7.6 if p.z > 0 else 8.0)
	return Transform3D(Basis(), pos).looking_at(p + Vector3(0, 1.2, 0), Vector3.UP)


func _slowmo(scale: float, real_seconds: float) -> void:
	if fast:
		return
	Engine.time_scale = scale
	await get_tree().create_timer(real_seconds, true, false, true).timeout
	Engine.time_scale = 1.0


func wait(t: float) -> void:
	if fast:
		t *= 0.3
	await get_tree().create_timer(t).timeout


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
	Engine.time_scale = 1.0
	cam_xf = cam_home
	hud.overlay.visible = false
	hud.log_label.clear()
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


func _s(p: int) -> String:
	return "" if p == 0 else "s"


func start_turn(p: int, skip_draw := false) -> void:
	current = p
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
	hud.show_banner("YOUR TURN" if p == 0 else "RIVAL'S TURN", Color(0.5, 0.8, 1.0) if p == 0 else Color(1, 0.4, 0.3))
	if p == 1 or autoplay:
		hud.show_message("The rival is plotting..." if p == 1 else "Autoplay: your AI is thinking...")
		await run_ai(p)
	else:
		hud.show_message("Your turn — play cards, then attack with your dragons.")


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
		hud.show_end(won)
		log_msg("[color=yellow]%s[/color]" % ("You win the duel!" if won else "The rival wins the duel."))
		hud.show_message("")
		refresh_all()
		return true
	return false


func log_msg(t: String) -> void:
	hud.log_msg(t)
	var re := RegEx.create_from_string("\\[/?[^\\]]+\\]")
	print(re.sub(t, "", true))


func refresh_all() -> void:
	if players.is_empty():
		return
	for side in 2:
		var pl: Dictionary = players[side]
		hud.update_panel(side, pl.vitality, START_VITALITY, pl.embers, pl.max_embers, pl.deck.size(), pl.hand.size())
	arena.crystal_label.text = "RIVAL  %d" % players[1].vitality
	var me: Dictionary = players[0]
	var playable: Array = []
	for c in me.hand:
		playable.append(current == 0 and c.cost <= me.embers and not game_over and not autoplay)
	hud.set_hand(me.hand, playable, pending_spell if mode == "spell_target" else -1)

	var target_side := -1
	if mode == "attack_select":
		target_side = 1
	elif mode == "spell_target":
		target_side = 1 if players[0].hand[pending_spell].target == "enemy" else 0
	for p in 2:
		for i in 4:
			var u: Unit = players[p].field[i]
			var glow := 0.7
			if u:
				u.node.set_stats(u.atk, u.hp, u.max_hp)
				u.node.set_ready(p == 0 and current == 0 and not u.exhausted and not game_over)
				u.node.set_selected(p == 0 and mode == "attack_select" and i == selected_slot)
				if p == target_side:
					glow = 2.2
			if hovered_slot == Vector2i(p, i):
				glow += 0.8
			arena.set_slot_glow(p, i, glow)
	hud.end_turn_btn.disabled = current != 0 or game_over or autoplay or busy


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
	var pos := Arena.slot_pos(p, slot)
	var d := DragonVisual.new()
	arena.add_child(d)
	d.position = pos
	if p == 1:
		d.rotation_degrees.y = 180
	d.setup(c)
	u.node = d
	pl.field[slot] = u
	log_msg("%s summon%s [b]%s[/b]!" % [_who(p), _s(p), c.name])
	refresh_all()
	var big: bool = c.cost >= 4
	if big:
		hud.letterbox(true)
		await _cam_to(_focus_cam(pos), 0.45)
	hud.flash(CardDB.ELEMENT_COLORS[c.element], 0.35 if big else 0.15)
	await d.play_summon()
	shake(0.25 if big else 0.12)
	if big:
		hud.letterbox(false)
		await _cam_to(cam_home, 0.5)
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
	var a_pos := a.node.global_position
	hud.letterbox(true)
	if t_slot == -1:
		var target := Arena.CRYSTAL_POS if p == 0 else PLAYER_ORIGIN - Vector3(0, 4.5, 0)
		log_msg("%s %s strikes %s directly for %d!" % [_whose(p), a.card.name, "the Rival" if p == 0 else "you", a.atk])
		await _cam_to(_battle_cam(a_pos, target), 0.45)
		await a.node.play_attack(target)
		_slowmo(0.3, 0.35)
		hud.flash(Color(1, 0.4, 0.3), 0.3)
		FX.shockwave(arena, target + Vector3(0, 0.1, 0), Color(1, 0.4, 0.3), 4.0)
		damage_player(1 - p, a.atk, target + Vector3(0, 1.5, 0))
		shake(0.45)
		await wait(0.8)
	else:
		var d: Unit = foe.field[t_slot]
		log_msg("%s clashes with %s (%d vs %d)" % [a.card.name, d.card.name, a.atk, d.atk])
		await _cam_to(_battle_cam(a_pos, d.node.global_position), 0.45)
		await a.node.play_attack(d.node.global_position)
		d.node.breathe(a.node.global_position + Vector3(0, 1.2, 0))
		await wait(0.12)
		_slowmo(0.3, 0.35)
		hud.flash(Color(1, 0.85, 0.6), 0.25)
		FX.shockwave(arena, d.node.global_position + Vector3(0, 0.1, 0), a.node.accent, 3.0)
		d.hp -= a.atk
		a.hp -= d.atk
		d.node.play_hit(a.atk)
		if d.atk > 0:
			a.node.play_hit(d.atk)
		shake(0.3)
		await wait(0.8)
		check_deaths()
		await wait(0.5)
	hud.letterbox(false)
	await _cam_to(cam_home, 0.5)
	busy = false
	refresh_all()
	check_game_over()


func damage_player(p: int, amount: int, fx_pos: Vector3) -> void:
	players[p].vitality -= amount
	FX.burst(arena, fx_pos, Color(1, 0.3, 0.3), 60, 7.0, 0.14)
	FX.float_text(arena, fx_pos, "-%d" % amount, Color(1, 0.35, 0.3))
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
	var origin := PLAYER_ORIGIN if p == 0 else Arena.CRYSTAL_POS + Vector3(0, 2.5, 0)
	match c.effect:
		"damage":
			var u: Unit = foe.field[t_slot]
			log_msg("%s cast%s Fireball on %s!" % [_who(p), _s(p), u.card.name])
			await projectile(origin, u.node.global_position + Vector3(0, 1, 0), Color(1.0, 0.45, 0.1))
			hud.flash(Color(1, 0.5, 0.2), 0.3)
			u.hp -= c.amount
			u.node.play_hit(c.amount)
			shake(0.25)
		"buff":
			var u: Unit = me.field[t_slot]
			log_msg("%s cast%s Dragon's Roar: %s gains +%d ATK!" % [_who(p), _s(p), u.card.name, c.amount])
			u.atk += c.amount
			u.node.play_buff(c.amount)
		"heal":
			me.vitality = mini(START_VITALITY, me.vitality + c.amount)
			log_msg("%s restore%s %d Vitality." % [_who(p), _s(p), c.amount])
			var pos := PLAYER_ORIGIN - Vector3(0, 3.5, 2.5) if p == 0 else Arena.CRYSTAL_POS + Vector3(0, 1.5, 0)
			FX.burst(arena, pos, Color(0.4, 1.0, 0.5), 70, 4.0, 0.12)
			FX.float_text(arena, pos, "+%d" % c.amount, Color(0.4, 1.0, 0.5))
			hud.flash(Color(0.4, 1.0, 0.5), 0.2)
		"aoe":
			log_msg("%s call%s down a Meteor Storm!" % [_who(p), _s(p)])
			hud.letterbox(true)
			var hit: Array = []
			for i in 4:
				var u: Unit = foe.field[i]
				if u:
					hit.append(u)
					var to := u.node.global_position + Vector3(0, 1, 0)
					projectile(to + Vector3(randf_range(-3, 3), 12, randf_range(-2, 2)), to, Color(1, 0.4, 0.1), 0.7)
			await wait(0.7)
			hud.flash(Color(1, 0.5, 0.2), 0.5)
			for u in hit:
				u.hp -= c.amount
				u.node.play_hit(c.amount)
			shake(0.5)
			hud.letterbox(false)
	await wait(0.6)
	check_deaths()
	busy = false
	refresh_all()
	check_game_over()


func projectile(from: Vector3, to: Vector3, col: Color, dur := 0.5) -> void:
	var m := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.32
	s.height = 0.64
	m.mesh = s
	m.material_override = FX.glow_mat(col.lightened(0.3), 6.0)
	arena.add_child(m)
	m.global_position = from
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 4.0
	light.omni_range = 5.0
	m.add_child(light)
	var trail := CPUParticles3D.new()
	trail.amount = 60
	trail.lifetime = 0.4
	trail.gravity = Vector3(0, 1, 0)
	trail.initial_velocity_max = 0.6
	trail.spread = 180
	trail.mesh = FX.sprite_mesh(0.6, 2.5)
	trail.scale_amount_curve = FX.shrink_curve()
	trail.color_ramp = FX.ramp([Color(1, 0.9, 0.5), col, Color(0.3, 0.05, 0.02, 0.0)])
	m.add_child(trail)
	trail.emitting = true
	var tw := m.create_tween()
	tw.tween_property(m, "global_position", to, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	FX.burst(arena, to, col, 50, 7.0, 0.15)
	FX.shockwave(arena, Vector3(to.x, 0.1, to.z), col, 2.5)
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
			hud.show_message("Cancelled.")
	elif event.is_action_pressed("ui_accept") and _player_can_act():
		end_turn()


func _on_end_turn_pressed() -> void:
	if _player_can_act():
		end_turn()


func _on_slot_hovered(side: int, i: int, on: bool) -> void:
	hovered_slot = Vector2i(side, i) if on else Vector2i(-1, -1)
	if not busy:
		refresh_all()


func _your_turn_msg() -> void:
	if not game_over:
		hud.show_message("Your turn — play cards, then attack with your dragons.")


func _on_hand_card_pressed(idx: int) -> void:
	if not _player_can_act():
		return
	var me: Dictionary = players[0]
	if idx >= me.hand.size():
		return
	var c: Dictionary = me.hand[idx]
	if mode == "spell_target" and pending_spell == idx:
		_cancel_modes()
		return
	_cancel_modes()
	if c.cost > me.embers:
		hud.show_message("Not enough Embers for %s (needs %d)." % [c.name, c.cost])
		return
	if c.type == "dragon":
		var slot: int = me.field.find(null)
		if slot == -1:
			hud.show_message("Your field is full.")
			return
		await summon(0, idx, slot)
		_your_turn_msg()
		return
	match c.target:
		"enemy":
			if not _has_units(1):
				hud.show_message("There are no enemy dragons to target.")
				return
			mode = "spell_target"
			pending_spell = idx
			hud.show_message("Choose an enemy dragon for %s (right-click to cancel)." % c.name)
		"ally":
			if not _has_units(0):
				hud.show_message("You have no dragons to target.")
				return
			mode = "spell_target"
			pending_spell = idx
			hud.show_message("Choose one of your dragons for %s (right-click to cancel)." % c.name)
		_:
			await cast_spell(0, idx)
			_your_turn_msg()
	refresh_all()


func _on_slot_clicked(side: int, idx: int) -> void:
	if not _player_can_act():
		return
	var u: Unit = players[side].field[idx]
	if mode == "spell_target":
		var c: Dictionary = players[0].hand[pending_spell]
		var want := 1 if c.target == "enemy" else 0
		if side == want and u:
			await cast_spell(0, pending_spell, idx)
			_your_turn_msg()
		return
	if side == 0:
		if u == null:
			return
		if u.exhausted:
			hud.show_message("%s is resting and can't attack yet." % u.card.name)
			return
		mode = "attack_select"
		selected_slot = idx
		refresh_all()
		if _has_units(1):
			hud.show_message("Choose an enemy dragon for %s to attack." % u.card.name)
		else:
			hud.show_message("The rival is defenseless — click their crystal to strike!")
		return
	if mode == "attack_select" and u:
		await attack(0, selected_slot, idx)
		_your_turn_msg()


func _on_crystal_clicked() -> void:
	if not _player_can_act() or mode != "attack_select":
		return
	if _has_units(1):
		hud.show_message("You must defeat the rival's dragons before striking them directly.")
		return
	await attack(0, selected_slot, -1)
	_your_turn_msg()


func _has_units(p: int) -> bool:
	for u in players[p].field:
		if u:
			return true
	return false


# ================================================================== AI

func run_ai(p: int) -> void:
	await wait(1.0)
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
	if c.target == "none":
		return -1
	var side := 1 - p if c.target == "enemy" else p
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
