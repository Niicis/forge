class_name DuelView
extends Control
## Dessine le duel : le monstre en haut, le héros en bas.
## Annonce du monstre = il grossit et un anneau rouge se resserre sur lui : quand l'anneau
## le touche, il frappe. Vert = ouvert (frappe !), étoiles jaunes = étourdi.

const DEFAULT_MONSTER_COLOR := Color(0.55, 0.45, 0.4)
const HERO_COLOR := Color(0.55, 0.75, 1.0)
const ROLL_SHIFT := 0.22  ## déplacement de côté pendant la roulade (part de la largeur)

var combat: Combat


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if combat == null:
		return
	var unit := minf(size.x, size.y)
	_draw_monster(Vector2(size.x / 2.0, size.y * 0.36), unit * 0.2)
	_draw_hero(Vector2(size.x / 2.0, size.y * 0.84), unit * 0.08)


func _draw_monster(center: Vector2, radius: float) -> void:
	if combat.hero_won():
		_label("Vaincu !", center, Color(1, 0.8, 0.4))
		return
	var progress := 1.0 - combat.state_time / maxf(combat.state_duration, 0.01)
	var state := combat.monster_state
	var body := radius
	if state == Combat.MonsterState.WINDUP:
		body *= 1.0 + 0.15 * progress
	var color := Color(combat.monster.get("color", DEFAULT_MONSTER_COLOR.to_html()))
	if combat.hit_flash > 0.0:
		color = color.lerp(Color.WHITE, 0.7)
	draw_circle(center, body, color)
	# Les yeux : rouges pendant l'annonce, fermés (traits) s'il est étourdi.
	for side in [-1.0, 1.0]:
		var eye := center + Vector2(side * body * 0.35, -body * 0.2)
		if state == Combat.MonsterState.STUNNED:
			draw_line(eye - Vector2(8, 0), eye + Vector2(8, 0), Color.BLACK, 3)
		else:
			var eye_color := Color(1, 0.2, 0.1) if state == Combat.MonsterState.WINDUP else Color.BLACK
			draw_circle(eye, body * 0.1, eye_color)
	match state:
		Combat.MonsterState.WINDUP:
			draw_arc(center, body * (2.2 - 1.2 * progress), 0, TAU, 48, Color(1, 0.2, 0.1), 5)
			_label("Attention !", center + Vector2(0, -body - 20), Color(1, 0.35, 0.25))
		Combat.MonsterState.OPEN:
			draw_arc(center, body + 6, 0, TAU, 48, Color(0.4, 1, 0.4), 5)
			_label("Ouvert !", center + Vector2(0, -body - 20), Color(0.5, 1, 0.5))
		Combat.MonsterState.STUNNED:
			for i in 3:
				var angle := Time.get_ticks_msec() / 300.0 + i * TAU / 3.0
				var star := center + Vector2(cos(angle), sin(angle) * 0.3) * body * 0.8
				draw_circle(star + Vector2(0, -body), 6, Color(1, 0.9, 0.2))
			_label("Étourdi", center + Vector2(0, -body - 34), Color(1, 0.9, 0.3))


func _draw_hero(center: Vector2, radius: float) -> void:
	var color := HERO_COLOR
	if combat.hurt_flash > 0.0:
		color = Color(1, 0.3, 0.3)
	if combat.is_rolling():
		# En boule, qui file sur le côté.
		var t := 1.0 - combat.roll_time / Combat.ROLL_TIME
		var shifted := center + Vector2(sin(t * PI) * size.x * ROLL_SHIFT, 0)
		draw_circle(shifted, radius * 1.1, color.darkened(0.2))
		draw_arc(shifted, radius * 0.6, t * TAU * 2, t * TAU * 2 + PI, 16, Color.WHITE, 3)
		return
	var body_size := Vector2(radius * 1.4, radius * 1.6)
	draw_rect(Rect2(center + Vector2(-radius * 0.7, -radius * 0.2), body_size), color)
	draw_circle(center + Vector2(0, -radius * 0.8), radius * 0.6, color.lightened(0.3))
	if combat.guard_time > 0.0:
		draw_arc(center, radius * 2.0, PI * 1.1, PI * 1.9, 24, Color(0.5, 0.8, 1), 6)


func _label(text: String, center: Vector2, color: Color) -> void:
	var font := get_theme_default_font()
	var font_size := 22
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var start := center - Vector2(width / 2.0, 0)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
