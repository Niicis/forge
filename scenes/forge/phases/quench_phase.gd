class_name QuenchPhase
extends ForgePhase
## Trempe : le métal refroidit tout seul (`cool_time` secondes) ; un toucher le plonge.
## Score = proximité entre sa chaleur et la chaleur visée (`target`, à `zone` près).

var heat := 1.0


func _gui_input(event: InputEvent) -> void:
	if _is_press(event):
		plunge()


func _process(delta: float) -> void:
	if finished:
		return
	if Input.is_action_just_pressed("ui_accept"):
		plunge()
		return
	heat = maxf(0.0, heat - delta / params.cool_time)
	queue_redraw()
	if heat <= 0.0:
		finish(0.0)


func plunge() -> void:
	if not finished:
		finish(Craft.hit_score(heat, params.target, params.zone))


func _draw() -> void:
	var w := size.x
	var h := size.y
	_draw_text("Couleur visée", h * 0.08)
	draw_rect(Rect2(w * 0.4, h * 0.12, w * 0.2, h * 0.1), metal_color(params.target))
	draw_rect(Rect2(w * 0.1, h * 0.32, w * 0.8, h * 0.18), metal_color(heat))
	draw_rect(Rect2(w * 0.05, h * 0.62, w * 0.9, h * 0.25), Color(0.15, 0.35, 0.6))
	_draw_text("Touche pour plonger" if not finished else "Pschhh !", h * 0.78)
