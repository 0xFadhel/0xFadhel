class_name CardView
extends Control
## A card in the player's hand: framed art, cost gem, stats, hover-to-enlarge.

signal clicked(view: CardView)

const SIZE := Vector2(176, 254)

var card: Dictionary
var hand_index := -1
var playable := true
var selected := false
var home_pos := Vector2.ZERO
var home_rot := 0.0
var _hovered := false
var _tween: Tween


func setup(c: Dictionary, portrait: Texture2D, idx: int, can_play: bool, is_selected: bool) -> void:
	card = c
	hand_index = idx
	playable = can_play
	selected = is_selected
	size = SIZE
	custom_minimum_size = SIZE
	pivot_offset = Vector2(SIZE.x * 0.5, SIZE.y)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var col: Color = CardDB.ELEMENT_COLORS[c["element"]]
	var is_spell: bool = c["type"] == "spell"
	var gold := Color(1.0, 0.8, 0.35)

	# Outer frame
	var frame := Panel.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb := StyleBoxFlat.new()
	sb.bg_color = col.darkened(0.78)
	sb.border_color = Color(1, 0.95, 0.6) if selected else (gold if playable else gold.darkened(0.55))
	sb.set_border_width_all(5 if selected else 4)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Color(col.r, col.g, col.b, 0.55) if playable else Color(0, 0, 0, 0.5)
	sb.shadow_size = 14 if selected else (8 if playable else 4)
	frame.add_theme_stylebox_override("panel", sb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(frame)

	# Art window background (radial element glow) + portrait
	var art_bg := TextureRect.new()
	var g := Gradient.new()
	g.set_color(0, col.lightened(0.15))
	g.set_color(1, col.darkened(0.85))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.5, 0.45)
	gt.fill_to = Vector2(1.1, 0.45)
	art_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art_bg.texture = gt
	art_bg.position = Vector2(12, 40)
	art_bg.size = Vector2(SIZE.x - 24, 128)
	art_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_bg)
	if is_spell:
		var art := SpellArt.new()
		art.effect = c.get("effect", "")
		art.position = art_bg.position
		art.size = art_bg.size
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(art)
	elif portrait:
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_SCALE
		tr.texture = portrait
		tr.position = art_bg.position
		tr.size = art_bg.size
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(tr)
	var art_frame := Panel.new()
	var afs := StyleBoxFlat.new()
	afs.draw_center = false
	afs.border_color = gold.darkened(0.2)
	afs.set_border_width_all(2)
	afs.set_corner_radius_all(4)
	art_frame.add_theme_stylebox_override("panel", afs)
	art_frame.position = art_bg.position
	art_frame.size = art_bg.size
	art_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(art_frame)

	# Name banner
	var name_l := _label(c["name"], 16, Color(1, 0.95, 0.85))
	name_l.position = Vector2(46, 10)
	name_l.size = Vector2(SIZE.x - 54, 24)
	name_l.clip_text = true
	add_child(name_l)

	# Cost gem
	var gem := Panel.new()
	var gs := StyleBoxFlat.new()
	gs.bg_color = Color(1.0, 0.45, 0.1) if playable else Color(0.4, 0.25, 0.15)
	gs.border_color = Color(1, 0.9, 0.5)
	gs.set_border_width_all(2)
	gs.set_corner_radius_all(18)
	gs.shadow_color = Color(1, 0.5, 0.1, 0.6)
	gs.shadow_size = 6
	gem.add_theme_stylebox_override("panel", gs)
	gem.position = Vector2(6, 4)
	gem.size = Vector2(36, 36)
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gem)
	var cost_l := _label(str(c["cost"]), 22, Color.WHITE)
	cost_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cost_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cost_l.position = gem.position
	cost_l.size = gem.size
	add_child(cost_l)

	# Type line
	var type_text := "SPELL" if is_spell else "%s DRAGON" % String(c["element"]).to_upper()
	if c.get("keywords", []).has("swift"):
		type_text += "  •  SWIFT"
	var type_l := _label(type_text, 11, col.lightened(0.4))
	type_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	type_l.position = Vector2(8, 170)
	type_l.size = Vector2(SIZE.x - 16, 16)
	add_child(type_l)

	# Rules / flavour text
	var body := c["text"] as String
	if c.get("keywords", []).has("swift"):
		body = "Can attack immediately. " + body
	var text_l := _label(body, 12, Color(0.9, 0.86, 0.8))
	text_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text_l.position = Vector2(14, 188)
	text_l.size = Vector2(SIZE.x - 28, 40)
	add_child(text_l)

	if not is_spell:
		_badge(str(c["atk"]), Color(0.85, 0.25, 0.15), Vector2(4, SIZE.y - 38))
		_badge(str(c["hp"]), Color(0.2, 0.65, 0.3), Vector2(SIZE.x - 40, SIZE.y - 38))

	if not playable:
		modulate = Color(0.62, 0.62, 0.66)
	mouse_entered.connect(_on_hover.bind(true))
	mouse_exited.connect(_on_hover.bind(false))


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _badge(text: String, col: Color, pos: Vector2) -> void:
	var p := Panel.new()
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = Color(1, 0.85, 0.5)
	s.set_border_width_all(2)
	s.set_corner_radius_all(18)
	p.add_theme_stylebox_override("panel", s)
	p.position = pos
	p.size = Vector2(36, 36)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(p)
	var l := _label(text, 20, Color.WHITE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = p.size
	add_child(l)


## Move to the resting spot in the fanned hand.
func go_home(animate := true) -> void:
	if _hovered:
		return
	_kill()
	z_index = hand_index
	if animate:
		_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "position", home_pos, 0.35)
		_tween.tween_property(self, "rotation", home_rot, 0.35)
		_tween.tween_property(self, "scale", Vector2.ONE, 0.25)
	else:
		position = home_pos
		rotation = home_rot
		scale = Vector2.ONE


func _kill() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()


func _on_hover(on: bool) -> void:
	_hovered = on
	_kill()
	if on:
		z_index = 100
		_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tween.tween_property(self, "position", home_pos + Vector2(0, -150), 0.18)
		_tween.tween_property(self, "rotation", 0.0, 0.18)
		_tween.tween_property(self, "scale", Vector2(1.35, 1.35), 0.18)
	else:
		go_home()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)
		accept_event()


## Simple painted art for spell cards.
class SpellArt:
	extends Control
	var effect := ""
	var _t := 0.0

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		match effect:
			"damage":
				for i in 6:
					var r := 46.0 - i * 7.0
					draw_circle(c + Vector2(sin(_t * 3 + i) * 2, 0), r, Color(1.0, 0.3 + i * 0.12, 0.05, 0.18 + i * 0.12))
				for i in 5:
					var a := _t * 2 + i * 1.2
					draw_line(c + Vector2(cos(a), sin(a)) * 30, c + Vector2(cos(a), sin(a)) * 58, Color(1, 0.7, 0.2, 0.6), 3)
			"buff":
				for i in 14:
					var a := i * TAU / 14 + _t * 0.5
					var l := 40.0 + sin(_t * 4 + i) * 8
					draw_line(c + Vector2(cos(a), sin(a)) * 18, c + Vector2(cos(a), sin(a)) * l, Color(1, 0.85, 0.3, 0.85), 4)
				draw_circle(c, 20, Color(1, 0.95, 0.6))
			"heal":
				var k := 1.0 + sin(_t * 3) * 0.08
				draw_circle(c, 44 * k, Color(0.3, 1.0, 0.5, 0.25))
				draw_rect(Rect2(c - Vector2(10, 32) * k, Vector2(20, 64) * k), Color(0.6, 1, 0.7))
				draw_rect(Rect2(c - Vector2(32, 10) * k, Vector2(64, 20) * k), Color(0.6, 1, 0.7))
			"aoe":
				for i in 4:
					var x := fmod(_t * 60 + i * 37, size.x + 40) - 20
					var y := fmod(_t * 50 + i * 29, size.y + 40) - 20
					var p := Vector2(x, y)
					draw_line(p, p - Vector2(28, 24), Color(1, 0.6, 0.2, 0.5), 6)
					draw_circle(p, 9, Color(1, 0.5, 0.1))
					draw_circle(p, 5, Color(1, 0.9, 0.5))
