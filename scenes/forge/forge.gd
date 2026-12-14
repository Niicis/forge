extends Control
## Forge : choisir une recette, puis réussir les phases du mini-jeu
## (data/forge_phases.json, dans l'ordre du fichier). La moyenne des scores donne la qualité,
## puis l'objet reçoit son rang et ses effets (Craft.enchant).

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"
## Mécanique de chaque `type` de phase.
const PHASE_TYPES := {
	"heat": preload("res://scenes/forge/phases/heat_phase.gd"),
	"hammer": preload("res://scenes/forge/phases/hammer_phase.gd"),
	"quench": preload("res://scenes/forge/phases/quench_phase.gd"),
}

var current_phase: ForgePhase
var _recipe_id := ""
var _metal: Dictionary = {}
var _phases: Array = []
var _phase_index := 0
var _scores: Array[float] = []
var _rng := RandomNumberGenerator.new()

@onready var recipe_list: VBoxContainer = %RecipeList
@onready var phase_label: Label = %PhaseLabel
@onready var hint_label: Label = %HintLabel
@onready var phase_area: Control = %PhaseArea
@onready var result_label: Label = %ResultLabel


func _ready() -> void:
	_rng.randomize()
	_phases = Data.get_table("forge_phases").values()
	%BackButton.pressed.connect(get_tree().change_scene_to_file.bind(MENU_SCENE))
	resized.connect(_fit_to_screen)
	_fit_to_screen()
	_fill_recipes()


## Téléphone debout : recettes au-dessus du mini-jeu, au lieu d'à côté,
## et cachées pendant la forge (sinon l'écran déborde).
func _fit_to_screen() -> void:
	%Columns.vertical = size.x < size.y
	%Left.visible = _recipe_id.is_empty() or not %Columns.vertical
	phase_area.visible = not _recipe_id.is_empty()
	%MetalLabel.visible = not _recipe_id.is_empty()
	# Téléphone debout, pas de forge en cours : la liste des recettes prend la hauteur.
	var idle_portrait: bool = %Columns.vertical and _recipe_id.is_empty()
	$Margin/Columns/Right.size_flags_vertical = SIZE_FILL if idle_portrait else SIZE_EXPAND_FILL


func start_recipe(recipe_id: String) -> void:
	_recipe_id = recipe_id
	_metal = Data.get_entry("materials", Data.get_entry("recipes", recipe_id).metal)
	%MetalLabel.text = ItemText.metal_text(_metal)
	_phase_index = 0
	_scores.clear()
	result_label.text = ""
	get_viewport().gui_release_focus()  # sinon Espace (soufflet) appuierait sur un bouton
	for button: Button in recipe_list.get_children():
		button.disabled = true
	_begin_phase()
	_fit_to_screen()


func _begin_phase() -> void:
	var phase: Dictionary = _phases[_phase_index]
	_clear_phase()
	var params := Craft.adjust_phase(phase, _metal)
	# Le martelage passe du lingot à la forme de l'objet (data/shapes.json).
	var item := Data.get_entry("items", Data.get_entry("recipes", _recipe_id).result)
	params.shape_from = Data.get_entry("shapes", "ingot").points
	params.shape_to = Data.get_entry("shapes", item.shape).points
	current_phase = PHASE_TYPES[phase.type].new(params)
	current_phase.done.connect(_on_phase_done)
	phase_area.add_child(current_phase)
	phase_label.text = "%s (%d/%d)" % [phase.name, _phase_index + 1, _phases.size()]
	phase_label.remove_theme_color_override("font_color")
	hint_label.text = phase.hint


func _on_phase_done(score: float) -> void:
	_scores.append(score)
	result_label.text = _scores_text()
	_phase_index += 1
	if _phase_index < _phases.size():
		_begin_phase()
	else:
		_finish()


func _finish() -> void:
	var recipe := Data.get_entry("recipes", _recipe_id)
	var item := Data.get_entry("items", recipe.result)
	var metal_mults := Craft.metal_multipliers(_metal, Data.get_table("metal_properties"))
	var quality := Craft.quality(_scores)
	var crafted := Craft.craft(recipe, item, quality, GameState.inventory, metal_mults)
	Craft.enchant(crafted, recipe, quality, _rng, GameState.rank_bonus())
	var level_before := GameState.forge_level
	var xp := GameState.note_craft(crafted)
	GameState.save()
	_recipe_id = ""
	_clear_phase()
	_fit_to_screen()
	phase_label.text = "Forgé ! Rang %s" % Data.get_entry("ranks", crafted.rank).name
	phase_label.add_theme_color_override("font_color", ItemText.rank_color(crafted))
	hint_label.text = "Choisis une autre recette."
	result_label.text = _scores_text() + "\n" + ItemText.describe(crafted)
	result_label.text += "\n+%d XP de forgeron" % xp
	if GameState.forge_level > level_before:
		result_label.text += " — Forgeron niveau %d !" % GameState.forge_level
	_fill_recipes()


func _clear_phase() -> void:
	if current_phase:
		current_phase.queue_free()
		current_phase = null


## Ex. : "Chauffe 80 %  ·  Martelage 62 %"
func _scores_text() -> String:
	var parts: PackedStringArray = []
	for i in _scores.size():
		parts.append("%s %d\u00a0%%" % [_phases[i].name, roundi(_scores[i] * 100)])  # espace insécable
	return "  ·  ".join(parts)


func _fill_recipes() -> void:
	for child in recipe_list.get_children():
		recipe_list.remove_child(child)
		child.queue_free()
	var recipes := Data.get_table("recipes")
	for recipe_id: String in recipes:
		var recipe: Dictionary = recipes[recipe_id]
		var button := Button.new()
		var item := Data.get_entry("items", recipe.result)
		button.custom_minimum_size.y = 64
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.icon = load(item.icon)
		button.add_theme_constant_override("icon_max_width", 52)
		button.text = "%s\n%s" % [item.name, _cost_text(recipe.materials)]
		button.disabled = not GameState.inventory.has_all(recipe.materials)
		button.pressed.connect(start_recipe.bind(recipe_id))
		recipe_list.add_child(button)
	TouchScroll.pass_through(recipe_list.get_parent())


func _cost_text(cost: Dictionary) -> String:
	var parts: PackedStringArray = []
	for material_id: String in cost:
		parts.append("%d %s" % [cost[material_id], Data.get_entry("materials", material_id).name])
	return ", ".join(parts)
