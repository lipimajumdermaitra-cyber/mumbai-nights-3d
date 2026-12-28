extends CanvasLayer

signal enter_exit_pressed
signal rain_toggle_pressed
signal time_cycle_pressed
signal gfx_toggle_pressed
signal sprint_changed(active: bool)
signal jump_pressed
signal crouch_pressed
signal interact_pressed
signal horn_pressed
signal cine_toggle_pressed
signal audio_toggle_pressed
signal save_pressed
signal load_pressed
signal sensitivity_changed(val: float)
signal cam_dist_changed(val: float)

var joy_vec: Vector2 = Vector2.ZERO
var gas_pressed: bool = false
var brake_pressed: bool = false
var left_pressed: bool = false
var right_pressed: bool = false
var driving_mode: bool = false
var menu_open: bool = false

var joy_base: Control
var joy_knob: Panel
var joy_touch_id: int = -1
var look_touch_id: int = -1
var look_last: Vector2 = Vector2.ZERO

var on_look_delta: Callable

var enter_btn: Button
var rain_btn: Button
var time_btn: Button
var gfx_btn: Button
var menu_btn: Button
var sprint_btn: Button
var jump_btn: Button
var crouch_btn: Button
var interact_btn: Button
var horn_btn: Button
var drive_panel: Control
var menu_panel: Panel
var audio_btn: Button
var cine_btn: Button

var mission_lbl: Label
var district_lbl: Label
var cash_lbl: Label
var speed_lbl: Label
var fps_lbl: Label
var stamina_bar: ProgressBar
var toast_lbl: Label
var toast_timer: float = 0.0
var blur_overlay: ColorRect


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	blur_overlay = ColorRect.new()
	blur_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	blur_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blur_overlay.color = Color(0.05, 0.08, 0.14, 0.0)
	add_child(blur_overlay)

	# Top-left HUD card: District + Cash + Mission + Stamina
	var top_card := Panel.new()
	top_card.position = Vector2(18, 16)
	top_card.size = Vector2(378, 108)
	var style_top := StyleBoxFlat.new()
	style_top.bg_color = Color(0.04, 0.06, 0.10, 0.76)
	style_top.set_corner_radius_all(12)
	style_top.border_width_left = 3
	style_top.border_color = Color(0.98, 0.72, 0.14)
	top_card.add_theme_stylebox_override("panel", style_top)
	add_child(top_card)

	district_lbl = Label.new()
	district_lbl.text = "MARINE DRIVE"
	district_lbl.position = Vector2(14, 8)
	district_lbl.add_theme_font_size_override("font_size", 15)
	district_lbl.add_theme_color_override("font_color", Color(0.98, 0.78, 0.24))
	top_card.add_child(district_lbl)

	cash_lbl = Label.new()
	cash_lbl.text = "₹0"
	cash_lbl.position = Vector2(276, 6)
	cash_lbl.add_theme_font_size_override("font_size", 20)
	cash_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 0.62))
	top_card.add_child(cash_lbl)

	mission_lbl = Label.new()
	mission_lbl.text = "Mission: Go to the amber marker"
	mission_lbl.position = Vector2(14, 34)
	mission_lbl.size = Vector2(350, 44)
	mission_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD
	mission_lbl.add_theme_font_size_override("font_size", 14)
	mission_lbl.add_theme_color_override("font_color", Color(0.92, 0.95, 0.98))
	top_card.add_child(mission_lbl)

	stamina_bar = ProgressBar.new()
	stamina_bar.position = Vector2(14, 84)
	stamina_bar.size = Vector2(348, 12)
	stamina_bar.max_value = 100.0
	stamina_bar.value = 100.0
	stamina_bar.show_percentage = false
	top_card.add_child(stamina_bar)

	# Top-right quick controls: MENU + GFX + TIME + WEATHER
	menu_btn = _make_top_btn("MENU", -104, -18, 18, 56)
	menu_btn.pressed.connect(_toggle_menu)
	add_child(menu_btn)

	rain_btn = _make_top_btn("MONSOON", -222, -112, 18, 56)
	rain_btn.pressed.connect(func(): emit_signal("rain_toggle_pressed"))
	add_child(rain_btn)

	time_btn = _make_top_btn("NIGHT", -326, -230, 18, 56)
	time_btn.pressed.connect(func(): emit_signal("time_cycle_pressed"))
	add_child(time_btn)

	gfx_btn = _make_top_btn("GFX: MED", -436, -334, 18, 56)
	gfx_btn.pressed.connect(func(): emit_signal("gfx_toggle_pressed"))
	add_child(gfx_btn)

	fps_lbl = Label.new()
	fps_lbl.text = "FPS: --"
	fps_lbl.anchor_left = 1.0
	fps_lbl.anchor_right = 1.0
	fps_lbl.offset_left = -150
	fps_lbl.offset_right = -20
	fps_lbl.offset_top = 62
	fps_lbl.offset_bottom = 86
	fps_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_lbl.add_theme_font_size_override("font_size", 14)
	fps_lbl.add_theme_color_override("font_color", Color(0.45, 0.98, 0.65))
	add_child(fps_lbl)

	speed_lbl = Label.new()
	speed_lbl.text = ""
	speed_lbl.anchor_left = 1.0
	speed_lbl.anchor_right = 1.0
	speed_lbl.offset_left = -180
	speed_lbl.offset_right = -20
	speed_lbl.offset_top = 86
	speed_lbl.offset_bottom = 118
	speed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	speed_lbl.add_theme_font_size_override("font_size", 20)
	speed_lbl.add_theme_color_override("font_color", Color(0.98, 0.80, 0.28))
	add_child(speed_lbl)

	# Toast message banner
	toast_lbl = Label.new()
	toast_lbl.text = ""
	toast_lbl.anchor_left = 0.5
	toast_lbl.anchor_right = 0.5
	toast_lbl.offset_left = -220
	toast_lbl.offset_right = 220
	toast_lbl.offset_top = 128
	toast_lbl.offset_bottom = 160
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.add_theme_font_size_override("font_size", 18)
	toast_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.36))
	add_child(toast_lbl)

	# Virtual joystick (bottom-left)
	joy_base = Control.new()
	joy_base.anchor_top = 1.0
	joy_base.anchor_bottom = 1.0
	joy_base.offset_left = 40
	joy_base.offset_top = -194
	joy_base.offset_right = 194
	joy_base.offset_bottom = -40
	add_child(joy_base)

	var ring := Panel.new()
	ring.size = Vector2(154, 154)
	var rs := StyleBoxFlat.new()
	rs.bg_color = Color(1, 1, 1, 0.12)
	rs.set_corner_radius_all(77)
	rs.set_border_width_all(2)
	rs.border_color = Color(1, 1, 1, 0.35)
	ring.add_theme_stylebox_override("panel", rs)
	joy_base.add_child(ring)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(64, 64)
	joy_knob.position = Vector2(45, 45)
	var ks := StyleBoxFlat.new()
	ks.bg_color = Color(0.98, 0.76, 0.20, 0.82)
	ks.set_corner_radius_all(32)
	joy_knob.add_theme_stylebox_override("panel", ks)
	joy_base.add_child(joy_knob)

	# On-foot action cluster (bottom-right)
	enter_btn = _make_action_btn("ENTER", -148, -24, -244, -190)
	enter_btn.visible = false
	enter_btn.pressed.connect(func(): emit_signal("enter_exit_pressed"))
	add_child(enter_btn)

	sprint_btn = _make_action_btn("RUN", -148, -24, -104, -38)
	sprint_btn.button_down.connect(func(): emit_signal("sprint_changed", true))
	sprint_btn.button_up.connect(func(): emit_signal("sprint_changed", false))
	add_child(sprint_btn)

	jump_btn = _make_action_btn("JUMP", -148, -24, -176, -114)
	jump_btn.pressed.connect(func(): emit_signal("jump_pressed"))
	add_child(jump_btn)

	crouch_btn = _make_action_btn("CROUCH", -254, -158, -104, -38)
	crouch_btn.pressed.connect(func(): emit_signal("crouch_pressed"))
	add_child(crouch_btn)

	interact_btn = _make_action_btn("ACT", -254, -158, -176, -114)
	interact_btn.pressed.connect(func(): emit_signal("interact_pressed"))
	add_child(interact_btn)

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

	horn_btn = _make_drive_btn("HORN", -132, -192, 108, 56, true)
	horn_btn.pressed.connect(func(): emit_signal("horn_pressed"))
	drive_panel.add_child(horn_btn)

	_build_pause_settings_menu()


func _make_top_btn(label: String, left: float, right: float, top: float, bottom: float) -> Button:
	var b := Button.new()
	b.text = label
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.offset_left = left
	b.offset_right = right
	b.offset_top = top
	b.offset_bottom = bottom
	return b


func _make_action_btn(label: String, left: float, right: float, top: float, bottom: float) -> Button:
	var b := Button.new()
	b.text = label
	b.anchor_left = 1.0
	b.anchor_right = 1.0
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = left
	b.offset_right = right
	b.offset_top = top
	b.offset_bottom = bottom
	return b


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


func _build_pause_settings_menu() -> void:
	menu_panel = Panel.new()
	menu_panel.anchor_left = 0.5
	menu_panel.anchor_right = 0.5
	menu_panel.anchor_top = 0.5
	menu_panel.anchor_bottom = 0.5
	menu_panel.offset_left = -210
	menu_panel.offset_right = 210
	menu_panel.offset_top = -180
	menu_panel.offset_bottom = 180
	menu_panel.visible = false
	var ms := StyleBoxFlat.new()
	ms.bg_color = Color(0.05, 0.07, 0.12, 0.92)
	ms.set_corner_radius_all(14)
	ms.set_border_width_all(2)
	ms.border_color = Color(0.98, 0.72, 0.14)
	menu_panel.add_theme_stylebox_override("panel", ms)
	add_child(menu_panel)

	var hdr := Label.new()
	hdr.text = "PAUSE & SETTINGS"
	hdr.position = Vector2(24, 16)
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", Color(0.98, 0.78, 0.24))
	menu_panel.add_child(hdr)

	audio_btn = Button.new()
	audio_btn.text = "AUDIO: ON"
	audio_btn.position = Vector2(24, 58)
	audio_btn.size = Vector2(180, 44)
	audio_btn.pressed.connect(func(): emit_signal("audio_toggle_pressed"))
	menu_panel.add_child(audio_btn)

	cine_btn = Button.new()
	cine_btn.text = "CINEMATIC: OFF"
	cine_btn.position = Vector2(216, 58)
	cine_btn.size = Vector2(180, 44)
	cine_btn.pressed.connect(func(): emit_signal("cine_toggle_pressed"))
	menu_panel.add_child(cine_btn)

	var sens_lbl := Label.new()
	sens_lbl.text = "Camera Sensitivity"
	sens_lbl.position = Vector2(24, 118)
	menu_panel.add_child(sens_lbl)

	var sens_s := HSlider.new()
	sens_s.position = Vector2(24, 144)
	sens_s.size = Vector2(372, 24)
	sens_s.min_value = 0.4
	sens_s.max_value = 2.2
	sens_s.step = 0.1
	sens_s.value = 1.0
	sens_s.value_changed.connect(func(v): emit_signal("sensitivity_changed", v))
	menu_panel.add_child(sens_s)

	var dist_lbl := Label.new()
	dist_lbl.text = "Camera Distance"
	dist_lbl.position = Vector2(24, 178)
	menu_panel.add_child(dist_lbl)

	var dist_s := HSlider.new()
	dist_s.position = Vector2(24, 204)
	dist_s.size = Vector2(372, 24)
	dist_s.min_value = 3.0
	dist_s.max_value = 7.8
	dist_s.step = 0.2
	dist_s.value = 4.6
	dist_s.value_changed.connect(func(v): emit_signal("cam_dist_changed", v))
	menu_panel.add_child(dist_s)

	var save_b := Button.new()
	save_b.text = "SAVE GAME"
	save_b.position = Vector2(24, 246)
	save_b.size = Vector2(180, 44)
	save_b.pressed.connect(func(): emit_signal("save_pressed"))
	menu_panel.add_child(save_b)

	var load_b := Button.new()
	load_b.text = "LOAD GAME"
	load_b.position = Vector2(216, 246)
	load_b.size = Vector2(180, 44)
	load_b.pressed.connect(func(): emit_signal("load_pressed"))
	menu_panel.add_child(load_b)

	var close_b := Button.new()
	close_b.text = "RESUME"
	close_b.position = Vector2(110, 302)
	close_b.size = Vector2(200, 44)
	close_b.pressed.connect(_toggle_menu)
	menu_panel.add_child(close_b)


func _toggle_menu() -> void:
	menu_open = not menu_open
	menu_panel.visible = menu_open
	get_tree().paused = menu_open


func show_toast(msg: String, duration: float = 2.6) -> void:
	if toast_lbl != null:
		toast_lbl.text = msg
		toast_timer = duration


func _process(delta: float) -> void:
	if toast_timer > 0.0:
		toast_timer -= delta
		if toast_timer <= 0.0 and toast_lbl != null:
			toast_lbl.text = ""


func set_driving_mode(active: bool) -> void:
	driving_mode = active
	joy_base.visible = not active
	sprint_btn.visible = not active
	jump_btn.visible = not active
	crouch_btn.visible = not active
	interact_btn.visible = not active
	drive_panel.visible = active
	enter_btn.text = "EXIT" if active else "ENTER"
	enter_btn.visible = active


func set_enter_prompt(show_it: bool, label: String = "ENTER") -> void:
	if not driving_mode:
		enter_btn.visible = show_it
		enter_btn.text = label


func set_mission_text(text: String) -> void:
	mission_lbl.text = text


func set_district(dname: String) -> void:
	if district_lbl != null:
		district_lbl.text = dname


func set_cash(amount: int) -> void:
	cash_lbl.text = "₹%d" % amount


func set_stamina(val: float) -> void:
	if stamina_bar != null:
		stamina_bar.value = val


func set_speed(kmh: int, show_it: bool) -> void:
	speed_lbl.text = "%d km/h" % kmh if show_it else ""
	if blur_overlay != null:
		var a := clampf((kmh - 35.0) / 85.0, 0.0, 0.18) if show_it else 0.0
		blur_overlay.color = Color(0.04, 0.07, 0.14, a)


func set_weather_label(wname: String) -> void:
	rain_btn.text = wname


func set_time_label(tname: String) -> void:
	time_btn.text = tname


func set_gfx_label(mode_name: String) -> void:
	gfx_btn.text = "GFX: " + mode_name


func set_audio_label(on: bool) -> void:
	audio_btn.text = "AUDIO: ON" if on else "AUDIO: OFF"


func set_cine_label(on: bool) -> void:
	cine_btn.text = "CINEMATIC: ON" if on else "CINEMATIC: OFF"


func set_fps(fps: int) -> void:
	if fps_lbl != null:
		fps_lbl.text = "FPS: %d" % fps
		fps_lbl.add_theme_color_override(
			"font_color",
			Color(0.35, 0.98, 0.58) if fps >= 40 else (Color(0.98, 0.80, 0.25) if fps >= 28 else Color(1.0, 0.35, 0.30))
		)


func _input(event: InputEvent) -> void:
	if menu_open:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var jr := Rect2(joy_base.global_position, joy_base.size)
		if t.pressed:
			if not driving_mode and jr.has_point(t.position) and joy_touch_id == -1:
				joy_touch_id = t.index
				_update_joy(t.position)
			elif t.position.x > get_viewport().get_visible_rect().size.x * 0.42 and look_touch_id == -1:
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
