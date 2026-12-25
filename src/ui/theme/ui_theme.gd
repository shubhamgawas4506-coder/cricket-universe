class_name UITheme
extends RefCounted

const BG_DARK := Color("#070e1b")
const BG_PANEL := Color("#101c30")
const BG_CARD := Color("#162642")
const ACCENT_EMERALD := Color("#10b981")
const ACCENT_GOLD := Color("#f59e0b")
const ACCENT_SKY := Color("#38bdf8")
const ACCENT_RED := Color("#ef4444")
const TEXT_MAIN := Color("#f8fafc")
const TEXT_MUTED := Color("#94a3b8")

static func build_theme() -> Theme:
	var th := Theme.new()
	th.default_font_size = 16

	var panel_sb := make_box(BG_PANEL, Color("#243b61"), 10, 1)
	th.set_stylebox("panel", "PanelContainer", panel_sb)

	var btn_norm := make_box(Color("#1b3154"), Color("#335385"), 8, 1)
	btn_norm.content_margin_left = 14
	btn_norm.content_margin_right = 14
	btn_norm.content_margin_top = 8
	btn_norm.content_margin_bottom = 8
	var btn_hov := make_box(Color("#244270"), ACCENT_SKY, 8, 1)
	btn_hov.content_margin_left = 14
	btn_hov.content_margin_right = 14
	btn_hov.content_margin_top = 8
	btn_hov.content_margin_bottom = 8
	var btn_press := make_box(ACCENT_EMERALD.darkened(0.25), ACCENT_EMERALD, 8, 2)
	btn_press.content_margin_left = 14
	btn_press.content_margin_right = 14
	btn_press.content_margin_top = 8
	btn_press.content_margin_bottom = 8
	var btn_dis := make_box(Color("#0f172a"), Color("#1e293b"), 8, 1)
	btn_dis.content_margin_left = 14
	btn_dis.content_margin_right = 14
	btn_dis.content_margin_top = 8
	btn_dis.content_margin_bottom = 8

	th.set_stylebox("normal", "Button", btn_norm)
	th.set_stylebox("hover", "Button", btn_hov)
	th.set_stylebox("pressed", "Button", btn_press)
	th.set_stylebox("disabled", "Button", btn_dis)
	th.set_color("font_color", "Button", TEXT_MAIN)
	th.set_color("font_hover_color", "Button", TEXT_MAIN)
	th.set_color("font_pressed_color", "Button", TEXT_MAIN)
	th.set_color("font_disabled_color", "Button", TEXT_MUTED)
	th.set_color("font_color", "Label", TEXT_MAIN)
	return th

static func make_box(bg: Color, border: Color, radius: int = 8, border_w: int = 1) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	return sb

static func style_primary_btn(btn: Button, bg: Color = ACCENT_EMERALD) -> void:
	var n := make_box(bg.darkened(0.12), bg.lightened(0.2), 8, 1)
	n.content_margin_left = 16
	n.content_margin_right = 16
	n.content_margin_top = 10
	n.content_margin_bottom = 10
	var h := make_box(bg, Color.WHITE, 8, 1)
	h.content_margin_left = 16
	h.content_margin_right = 16
	h.content_margin_top = 10
	h.content_margin_bottom = 10
	btn.add_theme_stylebox_override("normal", n)
	btn.add_theme_stylebox_override("hover", h)
	btn.add_theme_stylebox_override("pressed", h)
	btn.add_theme_color_override("font_color", Color.WHITE)

static func make_card(bg: Color = BG_CARD, border: Color = Color("#28416b")) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := make_box(bg, border, 10, 1)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	p.add_theme_stylebox_override("panel", sb)
	return p
