class_name HammerPhase
extends ForgePhase
## Martelage : un point chaud apparaît sur la lame ; le toucher avant qu'il refroidisse.
## Score d'un coup = 1 au moment où le point apparaît, 0 quand il a refroidi (`lifetime`).

const BLADE := Rect2(0.08, 0.25, 0.84, 0.4)  # la lame, en part de la zone de jeu

var spot := _random_spot()  # position du point, en part de la zone de jeu
var spot_age := 0.0
var hits_done := 0
var total := 0.0


func _gui_input(event: InputEvent) -> void:
	if _is_press(event):
		tap(event.position)


func _process(delta: float) -> void:
	if finished:
		return
	spot_age += delta
	if spot_age >= params.lifetime:
		_score_spot(0.0)
	queue_redraw()


## Un toucher en `pos` (pixels) : compte seulement s'il tombe sur le point.
func tap(pos: Vector2) -> void:
	if not finished and pos.distance_to(spot * size) <= _radius():
		_score_spot(1.0 - spot_age / params.lifetime)


func _score_spot(score: float) -> void:
	total += score
	hits_done += 1
	if hits_done >= int(params.hits):
		finish(total / params.hits)
	else:
		spot = _random_spot()
		spot_age = 0.0


func _radius() -> float:
	return params.radius * minf(size.x, size.y)


static func _random_spot() -> Vector2:
	return Vector2(
		randf_range(BLADE.position.x + 0.08, BLADE.end.x - 0.08),
		randf_range(BLADE.position.y + 0.1, BLADE.end.y - 0.1)
	)


func _draw() -> void:
	var blade := Rect2(BLADE.position * size, BLADE.size * size)
	draw_rect(blade, metal_color(0.6))
	if not finished:
		var cooling: float = spot_age / params.lifetime
		draw_circle(spot * size, _radius(), metal_color(0.95 - 0.7 * cooling))
		draw_arc(spot * size, _radius(), 0, TAU, 32, Color.WHITE, 3)
	_draw_text("Coups : %d / %d" % [hits_done, params.hits], size.y * 0.85)
