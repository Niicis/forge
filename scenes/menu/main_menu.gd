extends Control
## Menu principal : titre, état du chargement des données, boutons.

const FORGE_SCENE := "res://scenes/forge/forge.tscn"
const INVENTORY_SCENE := "res://scenes/inventory/inventory.tscn"
const MAP_SCENE := "res://scenes/dungeon/map.tscn"
const GUIDE_SCENE := "res://scenes/guide/guide.tscn"

@onready var status_label: Label = %StatusLabel


func _ready() -> void:
	if Data.errors.is_empty():
		status_label.text = "Nouvelle partie"
		if GameState.loaded_from_save:
			var count := GameState.inventory.items.size()
			status_label.text = "Partie reprise : héros niveau %d, %d objet%s" % [
				GameState.hero_level, count, "s" if count > 1 else ""
			]
	else:
		status_label.text = "Erreur dans les données :\n" + "\n".join(Data.errors)
		status_label.modulate = Color.TOMATO
	%ForgeButton.pressed.connect(get_tree().change_scene_to_file.bind(FORGE_SCENE))
	%DungeonButton.pressed.connect(get_tree().change_scene_to_file.bind(MAP_SCENE))
	%InventoryButton.pressed.connect(get_tree().change_scene_to_file.bind(INVENTORY_SCENE))
	%GuideButton.pressed.connect(get_tree().change_scene_to_file.bind(GUIDE_SCENE))
	%QuitButton.pressed.connect(get_tree().quit)
	%QuitButton.visible = not OS.has_feature("web")  # un onglet ne se ferme pas
