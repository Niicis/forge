class_name TimingBar
extends Control
## Barre du mini-jeu de forge : zone visée en vert, curseur blanc. Positions de 0 à 1.

var target: float = 0.5
var zone: float = 0.1
var cursor: float = 0.0


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.25, 0.2, 0.18))
	draw_rect(Rect2((target - zone) * w, 0, zone * 2 * w, h), Color(0.3, 0.7, 0.3))
	draw_rect(Rect2(target * w - 2, 0, 4, h), Color(0.7, 1, 0.7))
	draw_rect(Rect2(cursor * w - 3, -8, 6, h + 16), Color.WHITE)
