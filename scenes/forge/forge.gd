extends Control
## Forge : choisir une recette, puis réussir les phases du mini-jeu
## (data/forge_phases.json, dans l'ordre du fichier). Le score donne la qualité.

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"

var _recipe_id := ""
var _phases: Array = []
var _phase_index := 0
var _hits_left := 0
var _scores: Array[float] = []
var _time := 0.0

@onready var recipe_list: VBoxContainer = %RecipeList
@onready var phase_label: Label = %PhaseLabel
@onready var hint_label: Label = %HintLabel
@onready var timing_bar: TimingBar = %TimingBar
@onready var strike_button: Button = %StrikeButton
@onready var result_label: Label = %ResultLabel


func _ready() -> void:
	_phases = Data.get_table("forge_phases").values()
	%BackButton.pressed.connect(get_tree().change_scene_to_file.bind(MENU_SCENE))
	strike_button.pressed.connect(strike)
	strike_button.disabled = true
	resized.connect(_fit_to_screen)
	_fit_to_screen()
	_fill_recipes()


func _process(delta: float) -> void:
	if _recipe_id.is_empty():
		return
	_time += delta * float(_phases[_phase_index].speed)
	timing_bar.cursor = pingpong(_time, 1.0)
	timing_bar.queue_redraw()


## Téléphone debout : recettes au-dessus du mini-jeu, au lieu d'à côté.
func _fit_to_screen() -> void:
	%Columns.vertical = size.x < size.y


func start_recipe(recipe_id: String) -> void:
	_recipe_id = recipe_id
	_phase_index = 0
	_scores.clear()
	result_label.text = ""
	for button: Button in recipe_list.get_children():
		button.disabled = true
	_begin_phase()


## Une frappe : note la position du curseur, puis passe à la frappe ou phase suivante.
func strike() -> void:
	if _recipe_id.is_empty():
		return
	var phase: Dictionary = _phases[_phase_index]
	var score := Craft.hit_score(timing_bar.cursor, phase.target, phase.zone)
	_scores.append(score)
	result_label.text = "Frappe : %d %%" % roundi(score * 100)
	_hits_left -= 1
	if _hits_left > 0:
		return
	_phase_index += 1
	if _phase_index < _phases.size():
		_begin_phase()
	else:
		_finish()


func _begin_phase() -> void:
	var phase: Dictionary = _phases[_phase_index]
	_hits_left = int(phase.hits)
	_time = 0.0
	timing_bar.target = phase.target
	timing_bar.zone = phase.zone
	phase_label.text = "%s (%d/%d)" % [phase.name, _phase_index + 1, _phases.size()]
	hint_label.text = phase.hint
	strike_button.disabled = false
	strike_button.grab_focus()


func _finish() -> void:
	var recipe := Data.get_entry("recipes", _recipe_id)
	var item := Data.get_entry("items", recipe.result)
	var crafted := Craft.craft(recipe, item, Craft.quality(_scores), GameState.inventory)
	_recipe_id = ""
	strike_button.disabled = true
	phase_label.text = "Forgé !"
	hint_label.text = "Choisis une autre recette."
	result_label.text = ItemText.describe(crafted)
	_fill_recipes()


func _fill_recipes() -> void:
	for child in recipe_list.get_children():
		recipe_list.remove_child(child)
		child.queue_free()
	var recipes := Data.get_table("recipes")
	for recipe_id: String in recipes:
		var recipe: Dictionary = recipes[recipe_id]
		var button := Button.new()
		button.custom_minimum_size.y = 64
		button.text = "%s\n%s" % [
			Data.get_entry("items", recipe.result).name, _cost_text(recipe.materials)
		]
		button.disabled = not GameState.inventory.has_all(recipe.materials)
		button.pressed.connect(start_recipe.bind(recipe_id))
		recipe_list.add_child(button)


func _cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for material_id: String in cost:
		parts.append("%d %s" % [cost[material_id], Data.get_entry("materials", material_id).name])
	return ", ".join(parts)
