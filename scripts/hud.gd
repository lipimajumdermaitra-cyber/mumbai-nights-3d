extends CanvasLayer

signal enter_exit_pressed
signal rain_toggle_pressed
signal gfx_toggle_pressed
signal sprint_changed(active: bool)

var joy_vec: Vector2 = Vector2.ZERO
var gas_pressed: bool = false
var brake_pressed: bool = false
var left_pressed: bool = false
var right_pressed: bool = false
var driving_mode: bool = false

var joy_base: Control
var joy_knob: Panel
var joy_touch_id: int = -1
var look_touch_id: int = -1
var look_last: Vector2 = Vector2.ZERO

var on_look_delta: Callable

var enter_btn: Button
var rain_btn: Button
var gfx_btn: Button
var sprint_btn: Button
var drive_panel: Control
var mission_lbl: Label
var cash_lbl: Label
var speed_lbl: Label
var fps_lbl: Label
var blur_overlay: ColorRect


func _ready() -> void:
	# Speed-reactive motion blur edge tint overlay (behind controls)
	blur_overlay = ColorRect.new()
	blur_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur_overlay.color = Color(0.05, 0.08, 0.14, 0.0)
	add_child(blur_overlay)

	# Top-left HUD bar: Cash + Mission + Distance
	var top_card := Panel.new()
	top_card.position = Vector2(20, 18)
	top_card.size = Vector2(390, 92)
	var style_top := StyleBoxFlat.new()
	style_top.bg_color = Color(0.04, 0.06, 0.10, 0.72)
	style_top.corner_radius_top_left = 12
	style_top.corner_radius_top_right = 12
	style_top.corner_radius_bottom_left = 12
	style_top.corner_radius_bottom_right = 12
	style_top.border_width_left = 3
	style_top.border_color = Color(0.98, 0.72, 0.14)
	top_card.add_theme_stylebox_override("panel", style_top)
	add_child(top_card)

	var title_lbl := Label.new()
	title_lbl.text = "MUMBAI NIGHTS 3D"
	title_lbl.position = Vector2(14, 8)
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.24))
	top_card.add_child(title_lbl)

	cash_lbl = Label.new()
	cash_lbl.text = "₹0"
	cash_lbl.position = Vector2(280, 6)
	cash_lbl.add_theme_font_size_override("font_size", 20)
	cash_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.62))
	top_card.add_child(cash_lbl)

	mission_lbl = Label.new()
	mission_lbl.text = "Mission: Go to the amber marker"
	mission_lbl.position = Vector2(14, 38)
	mission_lbl.size = Vector2(362, 46)
	mission_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	mission_lbl.add_theme_font_size_override("font_size", 14)
	mission_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	top_card.add_child(mission_lbl)

	# Top-right: Rain toggle + GFX mode + FPS counter + speed readout
	rain_btn = Button.new()
	rain_btn.text = "RAIN: ON"
	rain_btn.anchor_left = 1.0
	rain_btn.anchor_right = 1.0
	rain_btn.offset_left = -150
	rain_btn.offset_right = -20
	rain_btn.offset_top = 18
	rain_btn.offset_bottom = 60
	rain_btn.pressed.connect(func(): emit_signal("rain_toggle_pressed"))
	add_child(rain_btn)

	gfx_btn = Button.new()
	gfx_btn.text = "GFX: MED"
	gfx_btn.anchor_left = 1.0
	gfx_btn.anchor_right = 1.0
	gfx_btn.offset_left = -286
	gfx_btn.offset_right = -160
	gfx_btn.offset_top = 18
	gfx_btn.offset_bottom = 60
	gfx_btn.pressed.connect(func(): emit_signal("gfx_toggle_pressed"))
	add_child(gfx_btn)

	fps_lbl = Label.new()
	fps_lbl.text = "FPS: --"
	fps_lbl.anchor_left = 1.0
	fps_lbl.anchor_right = 1.0
	fps_lbl.offset_left = -150
	fps_lbl.offset_right = -20
	fps_lbl.offset_top = 64
	fps_lbl.offset_bottom = 88
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.add_theme_font_size_override("font_size", 15)
	fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.65))
	add_child(fps_lbl)

	speed_lbl = Label.new()
	speed_lbl.text = ""
	speed_lbl.anchor_left = 1.0
	speed_lbl.anchor_right = 1.0
	speed_lbl.offset_left = -180
	speed_lbl.offset_right = -20
	speed_lbl.offset_top = 90
	speed_lbl.offset_bottom = 122
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_lbl.add_theme_font_size_override("font_size", 20)
	speed_lbl.add_theme_color_override("font_color", Color(0.98, 0.80, 0.28))
	add_child(speed_lbl)

	# Virtual joystick (bottom-left) for on-foot mode
	joy_base = Control.new()
	joy_base.anchor_top = 1.0
	joy_base.anchor_bottom = 1.0
	joy_base.offset_left = 42
	joy_base.offset_top = -196
	joy_base.offset_right = 196
	joy_base.offset_bottom = -42
	add_child(joy_base)

	var ring := Panel.new()
	ring.size = Vector2(154, 154)
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(1, 1, 1, 0.12)
	rs.corner_radius_top_left = 77
	rs.corner_radius_top_right = 77
	rs.corner_radius_bottom_left = 77
	rs.corner_radius_bottom_right = 77
	rs.border_width_left = 2
	rs.border_width_right = 2
	rs.border_width_top = 2
	rs.border_width_bottom = 2
	rs.border_color = Color(1, 1, 1, 0.35)
	ring.add_theme_stylebox_override("panel", rs)
	joy_base.add_child(ring)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(64, 64)
	joy_knob.position = Vector2(45, 45)
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(0.98, 0.76, 0.20, 0.78)
	ks.corner_radius_top_left = 32
	ks.corner_radius_top_right = 32
	ks.corner_radius_bottom_left = 32
	ks.corner_radius_bottom_right = 32
	joy_knob.add_theme_stylebox_override("panel", ks)
	joy_base.add_child(joy_knob)

	# Action buttons (bottom-right)
	enter_btn = Button.new()
	enter_btn.text = "ENTER"
	enter_btn.anchor_left = 1.0
	enter_btn.anchor_right = 1.0
	enter_btn.anchor_top = 1.0
	enter_btn.anchor_bottom = 1.0
	enter_btn.offset_left = -162
	enter_btn.offset_right = -24
	enter_btn.offset_top = -182
	enter_btn.offset_bottom = -126
	enter_btn.visible = false
	enter_btn.pressed.connect(func(): emit_signal("enter_exit_pressed"))
	add_child(enter_btn)

	sprint_btn = Button.new()
	sprint_btn.text = "RUN"
	sprint_btn.anchor_left = 1.0
	sprint_btn.anchor_right = 1.0
	sprint_btn.anchor_top = 1.0
	sprint_btn.anchor_bottom = 1.0
	sprint_btn.offset_left = -162
	sprint_btn.offset_right = -24
	sprint_btn.offset_top = -110
	sprint_btn.offset_bottom = -42
	sprint_btn.button_down.connect(func(): emit_signal("sprint_changed", true))
	sprint_btn.button_up.connect(func(): emit_signal("sprint_changed", false))
	add_child(sprint_btn)

	# Driving controls overlay
	drive_panel = Control.new()
	drive_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	drive_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	drive_panel.visible = false
	add_child(drive_panel)

	var left_b := _make_drive_btn("◀", 38, -126, 94, 82)
	left_b.button_down.connect(func(): left_pressed = true)
	left_b.button_up.connect(func(): left_pressed = false)
	drive_panel.add_child(left_b)

	var right_b := _make_drive_btn("▶", 148, -126, 94, 82)
	right_b.button_down.connect(func(): right_pressed = true)
	right_b.button_up.connect(func(): right_pressed = false)
	drive_panel.add_child(right_b)

	var gas_b := _make_drive_btn("GAS", -132, -126, 108, 86, true)
	gas_b.button_down.connect(func(): gas_pressed = true)
	gas_b.button_up.connect(func(): gas_pressed = false)
	drive_panel.add_child(gas_b)

	var brk_b := _make_drive_btn("BRAKE", -254, -126, 108, 86, true)
	brk_b.button_down.connect(func(): brake_pressed = true)
	brk_b.button_up.connect(func(): brake_pressed = false)
	drive_panel.add_child(brk_b)


func _make_drive_btn(label: String, x_off: float, y_off: float, w: float, h: float, right_anchor: bool = false) -> Button:
	var b := Button.new()
	b.text = label
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	if right_anchor:
		b.anchor_left = 1.0
		b.anchor_right = 1.0
	b.offset_left = x_off
	b.offset_right = x_off + w
	b.offset_top = y_off
	b.offset_bottom = y_off + h
	return b


func set_driving_mode(active: bool) -> void:
	driving_mode = active
	joy_base.visible = not active
	sprint_btn.visible = not active
	drive_panel.visible = active
	enter_btn.text = "EXIT" if active else "ENTER"
	enter_btn.visible = active


func set_enter_prompt(show_it: bool, label: String = "ENTER") -> void:
	if not driving_mode:
		enter_btn.visible = show_it
		enter_btn.text = label


func set_mission_text(text: String) -> void:
	mission_lbl.text = text


func set_cash(amount: int) -> void:
	cash_lbl.text = "₹%d" % amount


func set_speed(kmh: int, show_it: bool) -> void:
	speed_lbl.text = "%d km/h" % kmh if show_it else ""
	if blur_overlay != null:
		var a := clampf((kmh - 35.0) / 85.0, 0.0, 0.20) if show_it else 0.0
		blur_overlay.color = Color(0.04, 0.07, 0.14, a)


func set_rain_label(on: bool) -> void:
	rain_btn.text = "RAIN: ON" if on else "RAIN: OFF"


func set_gfx_label(mode_name: String) -> void:
	gfx_btn.text = "GFX: " + mode_name


func set_fps(fps: int) -> void:
	if fps_lbl != null:
		fps_lbl.text = "FPS: %d" % fps
		fps_lbl.add_theme_color_override(
			"font_color",
			Color(0.35, 0.98, 0.58) if fps >= 40 else (Color(0.98, 0.80, 0.25) if fps >= 28 else Color(1.0, 0.35, 0.30))
		)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var jr := Rect2(joy_base.global_position, joy_base.size)
		if t.pressed:
			if not driving_mode and jr.has_point(t.position) and joy_touch_id == -1:
				joy_touch_id = t.index
				_update_joy(t.position)
			elif t.position.x > get_viewport().get_visible_rect().size.x * 0.45 and look_touch_id == -1:
				look_touch_id = t.index
				look_last = t.position
		else:
			if t.index == joy_touch_id:
				joy_touch_id = -1
				joy_vec = Vector2.ZERO
				joy_knob.position = Vector2(45, 45)
			elif t.index == look_touch_id:
				look_touch_id = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == joy_touch_id:
			_update_joy(d.position)
		elif d.index == look_touch_id and not driving_mode and on_look_delta.is_valid():
			var delta := d.position - look_last
			look_last = d.position
			on_look_delta.call(delta.x, delta.y)


func _update_joy(pos: Vector2) -> void:
	var center := joy_base.global_position + joy_base.size * 0.5
	var v := (pos - center) / 56.0
	if v.length() > 1.0:
		v = v.normalized()
	joy_vec = v
	joy_knob.position = Vector2(45, 45) + v * 46.0
