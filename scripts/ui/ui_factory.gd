extends RefCounted

const COLOR_BACKGROUND := Color(0.025, 0.040, 0.048, 1.0)
const COLOR_PANEL := Color(0.055, 0.080, 0.090, 0.98)
const COLOR_PANEL_RAISED := Color(0.075, 0.105, 0.115, 0.99)
const COLOR_PANEL_SOFT := Color(0.040, 0.060, 0.068, 0.96)
const COLOR_BUTTON := Color(0.085, 0.120, 0.130, 1.0)
const COLOR_BUTTON_HOVER := Color(0.115, 0.160, 0.170, 1.0)
const COLOR_BORDER := Color(0.145, 0.205, 0.215, 1.0)
const COLOR_BORDER_SOFT := Color(0.100, 0.150, 0.160, 1.0)
const COLOR_ACCENT := Color(0.925, 0.580, 0.205, 1.0)
const COLOR_ACCENT_BRIGHT := Color(1.0, 0.690, 0.285, 1.0)
const COLOR_TEAL := Color(0.300, 0.700, 0.665, 1.0)
const COLOR_HEALTH := Color(0.360, 0.760, 0.570, 1.0)
const COLOR_DANGER := Color(0.900, 0.290, 0.250, 1.0)
const COLOR_WARNING := Color(0.955, 0.670, 0.230, 1.0)
const COLOR_TEXT := Color(0.875, 0.925, 0.920, 1.0)
const COLOR_TEXT_MUTED := Color(0.510, 0.620, 0.635, 1.0)
const COLOR_TEXT_DIM := Color(0.440, 0.540, 0.555, 1.0)
const COLOR_TRACK := Color(0.095, 0.135, 0.145, 1.0)


static func make_slider(initial_value: float) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 100.0
	slider.step = 1.0
	slider.value = initial_value
	slider.custom_minimum_size = Vector2(250.0, 32.0)
	slider.focus_mode = Control.FOCUS_ALL
	slider.tooltip_text = "Use Left/Right to adjust"
	slider.add_theme_stylebox_override("slider", make_style(COLOR_TRACK, COLOR_BORDER_SOFT, 4, 1))
	slider.add_theme_stylebox_override("grabber_area", make_style(COLOR_ACCENT, COLOR_ACCENT, 4, 0))
	slider.add_theme_stylebox_override("grabber_area_highlight", make_style(COLOR_ACCENT_BRIGHT, COLOR_ACCENT_BRIGHT, 4, 0))
	return slider


static func make_option_button() -> OptionButton:
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(250.0, 40.0)
	option.focus_mode = Control.FOCUS_ALL
	option.add_theme_font_size_override("font_size", 13)
	option.add_theme_color_override("font_color", COLOR_TEXT)
	option.add_theme_color_override("font_hover_color", COLOR_TEXT)
	option.add_theme_color_override("font_pressed_color", COLOR_TEXT)
	option.add_theme_color_override("font_focus_color", COLOR_TEXT)
	option.add_theme_stylebox_override("normal", make_style(COLOR_BUTTON, COLOR_BORDER_SOFT, 4, 1))
	option.add_theme_stylebox_override("hover", make_style(COLOR_BUTTON_HOVER, COLOR_ACCENT, 4, 1))
	option.add_theme_stylebox_override("pressed", make_style(COLOR_BUTTON_HOVER, COLOR_ACCENT_BRIGHT, 4, 1))
	option.add_theme_stylebox_override("focus", make_style(COLOR_BUTTON, COLOR_ACCENT, 4, 2))
	return option


static func make_button(caption: String, accent: bool = false) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0.0, 46.0)
	button.focus_mode = Control.FOCUS_ALL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", COLOR_BACKGROUND if accent else COLOR_TEXT)
	button.add_theme_color_override("font_hover_color", COLOR_BACKGROUND if accent else COLOR_TEXT)
	button.add_theme_color_override("font_pressed_color", COLOR_BACKGROUND if accent else COLOR_TEXT)
	button.add_theme_color_override("font_focus_color", COLOR_BACKGROUND if accent else COLOR_TEXT)
	button.add_theme_color_override("font_disabled_color", COLOR_TEXT_DIM)

	if accent:
		button.add_theme_stylebox_override("normal", make_style(COLOR_ACCENT, COLOR_ACCENT_BRIGHT, 4, 1))
		button.add_theme_stylebox_override("hover", make_style(COLOR_ACCENT_BRIGHT, COLOR_ACCENT_BRIGHT, 4, 1))
		button.add_theme_stylebox_override("pressed", make_style(COLOR_ACCENT, COLOR_TEXT, 4, 2))
		button.add_theme_stylebox_override("focus", make_style(COLOR_ACCENT, COLOR_TEXT, 4, 2))
	else:
		button.add_theme_stylebox_override("normal", make_style(COLOR_BUTTON, COLOR_BORDER_SOFT, 4, 1))
		button.add_theme_stylebox_override("hover", make_style(COLOR_BUTTON_HOVER, COLOR_ACCENT, 4, 1))
		button.add_theme_stylebox_override("pressed", make_style(COLOR_BUTTON_HOVER, COLOR_ACCENT_BRIGHT, 4, 1))
		button.add_theme_stylebox_override("focus", make_style(COLOR_BUTTON, COLOR_ACCENT, 4, 2))

	button.add_theme_stylebox_override("disabled", make_style(COLOR_PANEL_SOFT, COLOR_BORDER_SOFT, 4, 1))
	return button


static func make_panel(parent: Control, size: Vector2, fill: Color = COLOR_PANEL, border: Color = COLOR_BORDER) -> PanelContainer:
	var panel := PanelContainer.new()
	set_center_rect(panel, size)
	panel.add_theme_stylebox_override("panel", make_style(fill, border, 6, 1))
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(panel)
	return panel


static func make_center_panel(parent: Control, size: Vector2) -> PanelContainer:
	return make_panel(parent, size, COLOR_PANEL, COLOR_BORDER)


static func make_margin_container(left: float, right: float, top: float, bottom: float) -> MarginContainer:
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", left)
	margin.add_theme_constant_override("margin_right", right)
	margin.add_theme_constant_override("margin_top", top)
	margin.add_theme_constant_override("margin_bottom", bottom)
	return margin


static func make_label(label_text: String, font_size: int = 14, color: Color = COLOR_TEXT) -> Label:
	var label := Label.new()
	label.text = label_text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func make_divider() -> ColorRect:
	var divider := ColorRect.new()
	divider.color = COLOR_BORDER_SOFT
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return divider


static func make_spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height)
	return spacer


static func make_style(fill: Color, border: Color, radius: int = 4, border_width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style


static func set_full_rect(control: Control) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 1.0
	control.anchor_bottom = 1.0
	control.offset_left = 0.0
	control.offset_top = 0.0
	control.offset_right = 0.0
	control.offset_bottom = 0.0


static func set_center_rect(control: Control, size: Vector2) -> void:
	control.anchor_left = 0.5
	control.anchor_top = 0.5
	control.anchor_right = 0.5
	control.anchor_bottom = 0.5
	control.offset_left = -size.x * 0.5
	control.offset_top = -size.y * 0.5
	control.offset_right = size.x * 0.5
	control.offset_bottom = size.y * 0.5


static func set_top_left(control: Control, x: float, y: float, width: float, height: float) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 0.0
	control.anchor_right = 0.0
	control.anchor_bottom = 0.0
	control.offset_left = x
	control.offset_top = y
	control.offset_right = x + width
	control.offset_bottom = y + height


static func set_top_center(control: Control, _x: float, y: float, width: float, height: float) -> void:
	control.anchor_left = 0.5
	control.anchor_top = 0.0
	control.anchor_right = 0.5
	control.anchor_bottom = 0.0
	control.offset_left = -width * 0.5
	control.offset_top = y
	control.offset_right = width * 0.5
	control.offset_bottom = y + height


static func set_top_right(control: Control, right: float, y: float, width: float, height: float) -> void:
	control.anchor_left = 1.0
	control.anchor_top = 0.0
	control.anchor_right = 1.0
	control.anchor_bottom = 0.0
	control.offset_left = -right - width
	control.offset_top = y
	control.offset_right = -right
	control.offset_bottom = y + height


static func set_bottom_center(control: Control, _bottom: float, bottom_gap: float, width: float, height: float) -> void:
	control.anchor_left = 0.5
	control.anchor_top = 1.0
	control.anchor_right = 0.5
	control.anchor_bottom = 1.0
	control.offset_left = -width * 0.5
	control.offset_top = -bottom_gap - height
	control.offset_right = width * 0.5
	control.offset_bottom = -bottom_gap


static func set_bottom_left(control: Control, left: float, bottom: float, width: float, height: float) -> void:
	control.anchor_left = 0.0
	control.anchor_top = 1.0
	control.anchor_right = 0.0
	control.anchor_bottom = 1.0
	control.offset_left = left
	control.offset_top = -bottom - height
	control.offset_right = left + width
	control.offset_bottom = -bottom


static func place_control(control: Control, anchor_left: float, anchor_top: float, anchor_right: float, anchor_bottom: float, left: float, top: float, right: float, bottom: float) -> void:
	control.anchor_left = anchor_left
	control.anchor_top = anchor_top
	control.anchor_right = anchor_right
	control.anchor_bottom = anchor_bottom
	control.offset_left = left
	control.offset_top = top
	control.offset_right = right
	control.offset_bottom = bottom


static func format_time(seconds: float) -> String:
	var safe_seconds := maxf(seconds, 0.0)
	var minutes := int(safe_seconds) / 60
	var remainder := fmod(safe_seconds, 60.0)
	return "%02d:%05.2f" % [minutes, remainder]
