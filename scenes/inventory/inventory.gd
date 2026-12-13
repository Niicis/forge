extends Control
## Inventaire : stats du héros, objets forgés (toucher = équiper / enlever), matériaux.

const MENU_SCENE := "res://scenes/menu/main_menu.tscn"


func _ready() -> void:
	%BackButton.pressed.connect(get_tree().change_scene_to_file.bind(MENU_SCENE))
	refresh()


func refresh() -> void:
	%HeroLabel.text = ItemText.hero_text(GameState.hero_stats())
	var inventory: Inventory = GameState.inventory
	for child in %ItemsList.get_children():
		%ItemsList.remove_child(child)
		child.queue_free()
	for item in inventory.items:
		var button := Button.new()
		button.custom_minimum_size.y = 56
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var mark := "[Équipé] " if GameState.is_equipped(item) else ""
		button.text = mark + ItemText.describe(item)
		button.pressed.connect(_toggle.bind(item))
		%ItemsList.add_child(button)
	if inventory.items.is_empty():
		var empty := Label.new()
		empty.text = "Rien pour l'instant : va forger !"
		%ItemsList.add_child(empty)
	var lines: PackedStringArray = []
	for id: String in inventory.materials:
		if inventory.count(id) > 0:
			lines.append("%s × %d" % [Data.display_name(id), inventory.count(id)])
	%MaterialsLabel.text = "\n".join(lines)


func _toggle(item: Dictionary) -> void:
	GameState.toggle_equip(item)
	refresh()
