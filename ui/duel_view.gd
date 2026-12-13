class_name DuelView
extends Control
## Dessine le duel : le monstre en haut, le héros (vu de dos) en bas.
## Images faites dans Blender (tools/blender/build_sprites.py), chemins dans data/.
## Annonce du monstre = il grossit, rougit, et un anneau rouge se resserre sur lui :
## quand l'anneau le touche, il frappe. Anneau vert = ouvert (frappe !), étoiles = étourdi.

const ROLL_SHIFT := 0.25  ## déplacement de côté pendant la roulade (part de la largeur)

var combat: Combat:
	set(value):
		combat = value
		_monster_texture = load(combat.monster.sprite)
		_hero_texture = load(Data.get_entry("sprites", hero_sprite()).path)
var _monster_texture: Texture2D
var _hero_texture: Texture2D


## Le héros tient l'arme qu'il porte (data/items.json : hero_sprite) ; mains nues sinon.
static func hero_sprite() -> String:
	var weapon: Dictionary = GameState.equipment.get("weapon", {})
	if weapon.is_empty() or Combat.is_broken(weapon):
		return "hero"
	return Data.get_entry("items", weapon.id).get("hero_sprite", "hero")


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if combat == null:
		return
	var unit := minf(size.x, size.y)
	_draw_monster(Vector2(size.x / 2.0, size.y * 0.36), unit * 0.62)
	_draw_hero(Vector2(size.x / 2.0, size.y * 0.79), unit * 0.44)


func _draw_monster(center: Vector2, side: float) -> void:
	if combat.hero_won():
		_label("Vaincu !", center, Color(1, 0.8, 0.4))
		return
	var progress := 1.0 - combat.state_time / maxf(combat.state_duration, 0.01)
	var state := combat.monster_state
	var now := Time.get_ticks_msec() / 1000.0
	var grow := Vector2(1.0, 1.0 + 0.03 * sin(now * 3.0))  # il respire
	var angle := 0.0
	var tint := Color.WHITE
	match state:
		Combat.MonsterState.WINDUP:
			grow *= 1.0 + 0.15 * progress
			tint = Color.WHITE.lerp(Color(1, 0.45, 0.4), progress)
		Combat.MonsterState.STUNNED:
			angle = 0.15 * sin(now * 8.0)
	if combat.hit_flash > 0.0:
		tint = Color(2.5, 2.5, 2.5)
	_draw_sprite(_monster_texture, center, side * grow, angle, tint)
	var radius := side * 0.4
	match state:
		Combat.MonsterState.WINDUP:
			draw_arc(center, radius * (2.0 - progress), 0, TAU, 48, Color(1, 0.2, 0.1), 5)
			_label("Attention !", center + Vector2(0, -radius - 20), Color(1, 0.35, 0.25))
		Combat.MonsterState.OPEN:
			draw_arc(center, radius * 1.15, 0, TAU, 48, Color(0.4, 1, 0.4), 5)
			_label("Ouvert !", center + Vector2(0, -radius - 20), Color(0.5, 1, 0.5))
		Combat.MonsterState.STUNNED:
			for i in 3:
				var turn := now * 3.3 + i * TAU / 3.0
				var star := center + Vector2(cos(turn) * radius * 0.6, -radius + sin(turn) * 10)
				draw_circle(star, 7, Color(1, 0.9, 0.2))
			_label("Étourdi", center + Vector2(0, -radius - 34), Color(1, 0.9, 0.3))


func _draw_hero(center: Vector2, side: float) -> void:
	var tint := Color(1, 0.35, 0.35) if combat.hurt_flash > 0.0 else Color.WHITE
	if combat.is_rolling():
		# Il fait une culbute sur le côté.
		var t := 1.0 - combat.roll_time / Combat.ROLL_TIME
		var shifted := center + Vector2(sin(t * PI) * size.x * ROLL_SHIFT, 0)
		_draw_sprite(_hero_texture, shifted, Vector2.ONE * side * 0.85, t * TAU, tint)
		return
	_draw_sprite(_hero_texture, center, Vector2.ONE * side, 0.0, tint)
	if combat.guard_time > 0.0:
		draw_arc(center, side * 0.5, PI * 1.15, PI * 1.85, 24, Color(0.5, 0.8, 1), 7)


## Image centrée sur `center`, de taille `box`, tournée de `angle`, teintée par `tint`.
func _draw_sprite(
	texture: Texture2D, center: Vector2, box: Vector2, angle: float, tint: Color
) -> void:
	draw_set_transform(center, angle)
	draw_texture_rect(texture, Rect2(-box / 2.0, box), false, tint)
	draw_set_transform(Vector2.ZERO)


func _label(text: String, center: Vector2, color: Color) -> void:
	var font := get_theme_default_font()
	var font_size := 22
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var start := center - Vector2(width / 2.0, 0)
	draw_string(font, start, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
