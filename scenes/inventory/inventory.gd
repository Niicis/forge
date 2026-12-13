extends Control
## Inventaire : matériaux et objets forgés.

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"


func _ready() -> void:
	%BackButton.pressed.connect(get_tree().change_scene_to_file.bind(MENU_SCENE))
	var inventory: Inventory = GameState.inventory
	var lines: PackedStringArray = []
	for material_id: String in inventory.materials:
		var name: String = Data.get_entry("materials", material_id).get("name", material_id)
		lines.append("%s × %d" % [name, inventory.count(material_id)])
	%MaterialsLabel.text = "\n".join(lines)
	lines.clear()
	for item in inventory.items:
		lines.append(ItemText.describe(item))
	%ItemsLabel.text = "\n".join(lines) if not lines.is_empty() else "Rien pour l'instant."
