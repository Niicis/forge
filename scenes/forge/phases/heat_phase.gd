class_name HeatPhase
extends ForgePhase
## Chauffe : appui maintenu = soufflet, la chaleur monte ; relâché, elle redescend.
## Il faut cumuler `goal` secondes dans la zone avant la fin du temps (`duration`).

var heat := 0.0
var time_in_zone := 0.0
var elapsed := 0.0
var holding := false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		holding = event.pressed


func _process(delta: float) -> void:
	if finished:
		return
	var blowing := holding or Input.is_action_pressed("ui_accept")
	heat = clampf(heat + (params.rise if blowing else -params.fall) * delta, 0.0, 1.0)
	elapsed += delta
	if absf(heat - params.target) <= params.zone:
		time_in_zone += delta
	queue_redraw()
	if time_in_zone >= params.goal or elapsed >= params.duration:
		finish(time_in_zone / params.goal)


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(w * 0.1, h * 0.08, w * 0.8, h * 0.22), metal_color(heat))
	var bar := Rect2(w * 0.05, h * 0.42, w * 0.9, h * 0.12)
	draw_rect(bar, Color(0.2, 0.16, 0.15))
	var zone_start: float = bar.position.x + (params.target - params.zone) * bar.size.x
	draw_rect(Rect2(zone_start, bar.position.y, params.zone * 2 * bar.size.x, bar.size.y),
		Color(1, 0.55, 0.1, 0.6))
	var marker_x := bar.position.x + heat * bar.size.x
	draw_rect(Rect2(marker_x - 3, bar.position.y - 8, 6, bar.size.y + 16), Color.WHITE)
	var progress := minf(time_in_zone / params.goal, 1.0)
	draw_rect(Rect2(w * 0.05, h * 0.62, w * 0.9 * progress, h * 0.05), Color(0.3, 0.75, 0.3))
	_draw_text("Dans la zone : %.1f / %.1f s" % [time_in_zone, params.goal], h * 0.8)
	_draw_text("Temps restant : %.0f s" % maxf(0.0, params.duration - elapsed), h * 0.93,
		Color(1, 1, 1, 0.6))
