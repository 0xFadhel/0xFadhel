class_name Hud
extends CanvasLayer
## On-screen interface: player panels, fanned hand of cards, turn banners,
## cinematic letterbox, screen flash, battle log and the end screen.

signal card_clicked(index: int)
signal end_turn_pressed
signal restart_pressed

const GOLD := Color(1.0, 0.8, 0.35)

var root: Control
var hand_root: Control
var message_label: Label
var log_label: RichTextLabel
var end_turn_btn: Button
var overlay: ColorRect
var overlay_label: Label
var banner: Label
var flash_rect: ColorRect
var bars: Array[ColorRect] = []
var panels := []          # [player, enemy] dictionaries of widgets
var portraits := {}       # card id -> Texture2D
var _cards: Array[CardView] = []
var chrome: Array[Control] = []   # hidden during cinematics


func _ready() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Cinematic letterbox bars (hidden off-screen until a battle)
	for top in [true, false]:
		var b := ColorRect.new()
		b.color = Color(0, 0, 0, 0.92)
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.anchor_right = 1.0
		if top:
			b.offset_bottom = 0
			b.offset_top = -90
		else:
			b.anchor_top = 1.0
			b.anchor_bottom = 1.0
			b.offset_top = 0
			b.offset_bottom = 90
		root.add_child(b)
		bars.append(b)

	var title := _label("WYRMCALL", 34, Color(1, 0.6, 0.25))
	title.add_theme_constant_override("outline_size", 10)
	title.position = Vector2(22, 10)
	root.add_child(title)

	panels.append(_make_panel("YOU", Color(0.3, 0.65, 1.0), Vector2(20, 455)))
	panels.append(_make_panel("RIVAL WYRMLORD", Color(1.0, 0.32, 0.25), Vector2(20, 62)))
	chrome.append(title)

	message_label = _label("", 24, Color(1, 0.95, 0.85))
	message_label.anchor_right = 1.0
	message_label.offset_top = 62
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(message_label)

	var log_panel := PanelContainer.new()
	log_panel.add_theme_stylebox_override("panel", panel_style(Color(0.7, 0.5, 0.3, 0.6)))
	log_panel.anchor_left = 1.0
	log_panel.anchor_right = 1.0
	log_panel.offset_left = -340
	log_panel.offset_right = -18
	log_panel.offset_top = 18
	log_panel.offset_bottom = 250
	log_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(log_panel)
	chrome.append(log_panel)
	log_label = RichTextLabel.new()
	log_label.bbcode_enabled = true
	log_label.scroll_following = true
	log_label.add_theme_font_size_override("normal_font_size", 13)
	log_label.add_theme_font_size_override("bold_font_size", 13)
	log_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_panel.add_child(log_label)

	end_turn_btn = Button.new()
	end_turn_btn.text = "END TURN"
	end_turn_btn.anchor_left = 1.0
	end_turn_btn.anchor_right = 1.0
	end_turn_btn.anchor_top = 0.5
	end_turn_btn.anchor_bottom = 0.5
	end_turn_btn.offset_left = -215
	end_turn_btn.offset_right = -30
	end_turn_btn.offset_top = -20
	end_turn_btn.offset_bottom = 50
	end_turn_btn.add_theme_font_size_override("font_size", 24)
	end_turn_btn.add_theme_color_override("font_color", Color(1, 0.92, 0.75))
	end_turn_btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.5, 0.45))
	var eb := panel_style(GOLD)
	eb.bg_color = Color(0.45, 0.16, 0.04, 0.95)
	eb.shadow_color = Color(1, 0.45, 0.1, 0.5)
	eb.shadow_size = 10
	var ebh := eb.duplicate() as StyleBoxFlat
	ebh.bg_color = Color(0.7, 0.28, 0.06, 0.95)
	var ebd := eb.duplicate() as StyleBoxFlat
	ebd.bg_color = Color(0.15, 0.1, 0.1, 0.85)
	ebd.border_color = Color(0.4, 0.32, 0.2)
	ebd.shadow_size = 0
	end_turn_btn.add_theme_stylebox_override("normal", eb)
	end_turn_btn.add_theme_stylebox_override("hover", ebh)
	end_turn_btn.add_theme_stylebox_override("pressed", ebh)
	end_turn_btn.add_theme_stylebox_override("disabled", ebd)
	end_turn_btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	end_turn_btn.pressed.connect(func(): end_turn_pressed.emit())
	root.add_child(end_turn_btn)
	chrome.append(end_turn_btn)

	var help := _label("Click a card to play it  •  Click your dragon, then an enemy to attack  •  Right-click to cancel", 14, Color(1, 1, 1, 0.55))
	help.anchor_right = 1.0
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.offset_top = -300
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(help)
	chrome.append(help)
	chrome.append(message_label)

	hand_root = Control.new()
	hand_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hand_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hand_root)
	hand_root.resized.connect(_layout_hand.bind(false))

	banner = _label("", 76, Color(1, 0.85, 0.4))
	banner.add_theme_constant_override("outline_size", 16)
	banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.modulate.a = 0.0
	root.add_child(banner)

	flash_rect = ColorRect.new()
	flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash_rect.color = Color(1, 1, 1, 0)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(flash_rect)

	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.72)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	root.add_child(overlay)
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_CENTER)
	vb.grow_horizontal = Control.GROW_DIRECTION_BOTH
	vb.grow_vertical = Control.GROW_DIRECTION_BOTH
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 24)
	overlay.add_child(vb)
	overlay_label = _label("", 96, GOLD)
	overlay_label.add_theme_constant_override("outline_size", 18)
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(overlay_label)
	var again := Button.new()
	again.text = "  Duel again  "
	again.add_theme_font_size_override("font_size", 30)
	again.add_theme_stylebox_override("normal", eb)
	again.add_theme_stylebox_override("hover", ebh)
	again.add_theme_stylebox_override("pressed", ebh)
	again.pressed.connect(func(): restart_pressed.emit())
	vb.add_child(again)


# ------------------------------------------------------------ widgets

static func panel_style(col: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.03, 0.04, 0.82)
	sb.border_color = col
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(12)
	return sb


func _label(text: String, font_size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.95))
	l.add_theme_constant_override("outline_size", 7)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _make_panel(title: String, col: Color, pos: Vector2) -> Dictionary:
	var pc := PanelContainer.new()
	var ps := panel_style(col)
	ps.shadow_color = Color(col.r, col.g, col.b, 0.25)
	ps.shadow_size = 8
	pc.add_theme_stylebox_override("panel", ps)
	pc.position = pos
	pc.custom_minimum_size = Vector2(250, 0)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(pc)
	chrome.append(pc)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	pc.add_child(vb)
	vb.add_child(_label(title, 18, col.lightened(0.3)))

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(226, 24)
	bar.show_percentage = false
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.15, 0.05, 0.05)
	bg.set_corner_radius_all(6)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.85, 0.15, 0.15)
	fill.set_corner_radius_all(6)
	fill.border_color = Color(1, 0.5, 0.4)
	fill.border_width_top = 2
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fill)
	vb.add_child(bar)
	var hp_label := _label("", 15, Color.WHITE)
	hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	bar.add_child(hp_label)

	var pips := HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	vb.add_child(pips)
	for i in 10:
		var pip := Panel.new()
		pip.custom_minimum_size = Vector2(18, 18)
		pip.rotation = PI / 4
		pip.pivot_offset = Vector2(9, 9)
		pips.add_child(pip)
	var info := _label("", 14, Color(0.85, 0.8, 0.75))
	vb.add_child(info)
	return {"bar": bar, "hp": hp_label, "pips": pips, "info": info}


func _pip_style(on: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(1.0, 0.55, 0.12) if on else Color(0.18, 0.12, 0.1)
	s.border_color = Color(1, 0.85, 0.5) if on else Color(0.4, 0.3, 0.2)
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	if on:
		s.shadow_color = Color(1, 0.5, 0.1, 0.7)
		s.shadow_size = 4
	return s


# ------------------------------------------------------------ updates

func update_panel(side: int, vitality: int, max_v: int, embers: int, max_embers: int, deck: int, hand: int) -> void:
	var p: Dictionary = panels[side]
	var bar: ProgressBar = p.bar
	bar.max_value = max_v
	create_tween().tween_property(bar, "value", float(maxi(vitality, 0)), 0.4)
	p.hp.text = "%d / %d" % [vitality, max_v]
	var pips: HBoxContainer = p.pips
	for i in 10:
		var pip: Panel = pips.get_child(i)
		pip.visible = i < max_embers
		pip.add_theme_stylebox_override("panel", _pip_style(i < embers))
	p.info.text = "Embers %d/%d    Deck %d    Hand %d" % [embers, max_embers, deck, hand]


func set_hand(hand: Array, playable: Array, selected_index: int) -> void:
	var prev: Array[CardView] = _cards.duplicate()
	_cards.clear()
	var reused := {}
	for i in hand.size():
		var c: Dictionary = hand[i]
		var view := CardView.new()
		hand_root.add_child(view)
		view.setup(c, portraits.get(c.id), i, playable[i], i == selected_index)
		view.clicked.connect(func(v: CardView): card_clicked.emit(v.hand_index))
		# Reuse the old card's position so the hand reflows smoothly
		var start_found := false
		for pv in prev:
			if is_same(pv.card, c) and not reused.has(pv):
				view.position = pv.position
				view.rotation = pv.rotation
				reused[pv] = true
				start_found = true
				break
		if not start_found:
			view.position = Vector2(hand_root.size.x + 60, hand_root.size.y - 200)
			view.rotation = 0.3
		_cards.append(view)
	for pv in prev:
		pv.queue_free()
	_layout_hand(true)


func _layout_hand(animate := true) -> void:
	var n := _cards.size()
	if n == 0:
		return
	var w := hand_root.size.x
	var spacing := minf(150.0, 820.0 / maxf(n, 1))
	for i in n:
		var off := i - (n - 1) * 0.5
		var v := _cards[i]
		v.home_pos = Vector2(w * 0.5 + off * spacing - CardView.SIZE.x * 0.5, hand_root.size.y - 246 + off * off * 5.0)
		v.home_rot = off * 0.045
		v.go_home(animate)


func show_message(t: String) -> void:
	message_label.text = t


func log_msg(t: String) -> void:
	log_label.append_text(t + "\n")


func show_banner(text: String, col: Color) -> void:
	banner.text = text
	banner.add_theme_color_override("font_color", col)
	banner.pivot_offset = banner.size * 0.5
	banner.scale = Vector2(1.6, 1.6)
	banner.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(banner, "modulate:a", 1.0, 0.2)
	tw.tween_property(banner, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(0.7)
	tw.chain().tween_property(banner, "modulate:a", 0.0, 0.3)


func flash(col: Color, strength := 0.6, dur := 0.35) -> void:
	flash_rect.color = Color(col.r, col.g, col.b, strength)
	create_tween().tween_property(flash_rect, "color:a", 0.0, dur)


## Slide cinematic letterbox bars in or out.
func letterbox(on: bool) -> void:
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(bars[0], "offset_bottom", 90.0 if on else 0.0, 0.35)
	tw.tween_property(bars[0], "offset_top", 0.0 if on else -90.0, 0.35)
	tw.tween_property(bars[1], "offset_top", -90.0 if on else 0.0, 0.35)
	tw.tween_property(bars[1], "offset_bottom", 0.0 if on else 90.0, 0.35)
	tw.tween_property(hand_root, "modulate:a", 0.0 if on else 1.0, 0.25)
	for c in chrome:
		tw.tween_property(c, "modulate:a", 0.0 if on else 1.0, 0.25)
	DragonVisual.labels_hidden = on


func show_end(won: bool) -> void:
	overlay_label.text = "VICTORY" if won else "DEFEAT"
	overlay_label.add_theme_color_override("font_color", GOLD if won else Color(1, 0.3, 0.3))
	overlay.visible = true
	overlay.modulate.a = 0.0
	create_tween().tween_property(overlay, "modulate:a", 1.0, 0.6)
