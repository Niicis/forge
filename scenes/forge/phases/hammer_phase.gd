class_name HammerPhase
extends ForgePhase
## Martelage : le métal part d'un lingot (`shape_from`) et prend la forme de l'objet
## (`shape_to`) un peu plus à chaque coup. Un point chaud apparaît sur le métal :
## le toucher avant qu'il refroidisse. Score d'un coup = 1 à son apparition, 0 quand il a
## refroidi (`lifetime`). Les formes sont des listes de points de 0 à 1 (data/shapes.json).

const SHAPE_POINTS := 48  ## points de contour, pour passer d'une forme à l'autre en douceur
const MAX_SPOT_TRIES := 40

var spot := Vector2(0.5, 0.5)  ## position du point, de 0 à 1 dans le cadre de la forme
var spot_age := 0.0
var hits_done := 0
var total := 0.0
var _from: PackedVector2Array
var _to: PackedVector2Array


func _init(phase_params: Dictionary = {}) -> void:
	super(phase_params)
	_from = resample(_to_points(params.get("shape_from", [])), SHAPE_POINTS)
	_to = resample(_to_points(params.get("shape_to", [])), SHAPE_POINTS)
	spot = _random_spot()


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
	if not finished and pos.distance_to(spot_position()) <= _radius():
		_score_spot(1.0 - spot_age / params.lifetime)


## Position du point chaud en pixels.
func spot_position() -> Vector2:
	return _frame().position + spot * _frame().size


## Forme actuelle du métal (de 0 à 1) : entre le lingot et l'objet, selon les coups donnés.
func current_shape() -> PackedVector2Array:
	var progress: float = hits_done / float(params.hits)
	var shape := PackedVector2Array()
	for i in _from.size():
		shape.append(_from[i].lerp(_to[i], progress))
	return shape


## Répartit `count` points à égale distance le long du contour fermé `points`.
static func resample(points: PackedVector2Array, count: int) -> PackedVector2Array:
	if points.size() < 3:
		return PackedVector2Array([Vector2(0.3, 0.4), Vector2(0.7, 0.4), Vector2(0.5, 0.6)])
	var closed := points.duplicate()
	closed.append(points[0])
	var lengths: Array[float] = [0.0]
	for i in range(1, closed.size()):
		lengths.append(lengths[-1] + closed[i].distance_to(closed[i - 1]))
	var result := PackedVector2Array()
	var segment := 1
	for k in count:
		var distance := lengths[-1] * k / count
		while lengths[segment] < distance:
			segment += 1
		var length := maxf(lengths[segment] - lengths[segment - 1], 0.0001)
		var t := (distance - lengths[segment - 1]) / length
		result.append(closed[segment - 1].lerp(closed[segment], t))
	return result


func _score_spot(score: float) -> void:
	total += score
	hits_done += 1
	if hits_done >= int(params.hits):
		finish(total / params.hits)
	else:
		spot = _random_spot()
		spot_age = 0.0


## Un point au hasard sur le métal (dans la forme actuelle).
func _random_spot() -> Vector2:
	var shape := current_shape()
	var bounds := Rect2(shape[0], Vector2.ZERO)
	for point in shape:
		bounds = bounds.expand(point)
	for i in MAX_SPOT_TRIES:
		var candidate := bounds.position + bounds.size * Vector2(randf(), randf())
		if Geometry2D.is_point_in_polygon(candidate, shape):
			return candidate
	return bounds.get_center()


## Carré où l'on dessine la forme (en bas, la place pour le texte).
func _frame() -> Rect2:
	var side := minf(size.x, size.y * 0.85)
	return Rect2((size.x - side) / 2.0, 0.0, side, side)


func _radius() -> float:
	return params.radius * _frame().size.x


static func _to_points(list: Array) -> PackedVector2Array:
	var points := PackedVector2Array()
	for pair: Array in list:
		points.append(Vector2(pair[0], pair[1]))
	return points


func _draw() -> void:
	var frame := _frame()
	var pixels := PackedVector2Array()
	for point in current_shape():
		pixels.append(frame.position + point * frame.size)
	# Une forme de transition peut se croiser elle-même : alors on ne dessine que le contour.
	if not Geometry2D.triangulate_polygon(pixels).is_empty():
		draw_colored_polygon(pixels, metal_color(0.62))
	pixels.append(pixels[0])
	draw_polyline(pixels, metal_color(0.9), 3.0)
	if not finished:
		var cooling: float = spot_age / float(params.lifetime)
		draw_circle(spot_position(), _radius(), metal_color(0.95 - 0.7 * cooling))
		draw_arc(spot_position(), _radius(), 0, TAU, 32, Color.WHITE, 3)
	_draw_text("Coups : %d / %d" % [hits_done, params.hits], size.y * 0.95)
