class_name ForgePhase
extends Control
## Base d'une phase du mini-jeu de forge. Elle lit ses réglages dans `params`
## (une entrée de data/forge_phases.json) et émet `done` une seule fois, avec un score de 0 à 1.

signal done(score: float)

static var _metal_gradient := _make_metal_gradient()

var params: Dictionary = {}
var finished := false


func _init(phase_params: Dictionary = {}) -> void:
	params = phase_params
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func finish(score: float) -> void:
	if finished:
		return
	finished = true
	queue_redraw()
	done.emit(clampf(score, 0.0, 1.0))


## Couleur du métal selon sa chaleur : 0 = froid (gris), 1 = chauffé à blanc.
static func metal_color(heat: float) -> Color:
	return _metal_gradient.sample(clampf(heat, 0.0, 1.0))


static func _make_metal_gradient() -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.25, 0.45, 0.65, 0.82, 1.0])
	gradient.colors = PackedColorArray([
		Color(0.3, 0.28, 0.28), Color(0.45, 0.06, 0.03), Color(0.85, 0.12, 0.05),
		Color(1.0, 0.5, 0.1), Color(1.0, 0.85, 0.3), Color(1.0, 1.0, 0.88),
	])
	return gradient


## Vrai pour un appui (souris ou doigt) dans la zone de la phase.
func _is_press(event: InputEvent) -> bool:
	return event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed


func _draw_text(text: String, y: float, color: Color = Color.WHITE) -> void:
	var font := get_theme_default_font()
	draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, color)
