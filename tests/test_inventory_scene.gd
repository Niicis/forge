extends RefCounted
## L'écran d'inventaire : emplacements autour du corps, objets de l'emplacement choisi.

const INVENTORY_SCENE := preload("res://scenes/inventory/inventory.tscn")


func test_slot_lists_its_items_and_equips_them() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_equipment: Dictionary = GameState.equipment
	GameState.equipment = {}
	var helmet := {
		"id": "iron_helmet", "name": "Casque d'essai", "type": "armor", "slot": "head",
		"quality": 1.0, "stats": {"defense": 5},
	}
	GameState.inventory.items.append(helmet)
	var screen: Node = INVENTORY_SCENE.instantiate()
	tree.root.add_child(screen)
	var slot_count: int = screen._slot_buttons.size()
	screen.select_slot("head")
	var button: Button = null
	for child in screen.get_node("%ItemsList").get_children():
		if child is Button and "Casque d'essai" in child.text:
			button = child
	if button != null:
		button.pressed.emit()
	var worn := GameState.slot_of(helmet)
	var slot_icon: Texture2D = screen._slot_buttons["head"].icon
	screen.free()
	GameState.inventory.items.erase(helmet)
	GameState.equipment = saved_equipment
	if slot_count != Data.get_table("slots").size():
		return "%d emplacements affichés" % slot_count
	if button == null:
		return "le casque n'est pas proposé pour l'emplacement Casque"
	if worn != "head" or slot_icon == null:
		return "casque pas porté ou icône absente"
	return ""


## Un objet d'un autre emplacement est quand même listé, et le toucher le porte dans le sien.
func test_other_items_are_listed_and_equip_in_their_slot() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var saved_equipment: Dictionary = GameState.equipment
	GameState.equipment = {}
	var boots := {
		"id": "iron_boots", "name": "Bottes d'essai", "type": "armor", "slot": "boots",
		"quality": 1.0, "stats": {"defense": 2},
	}
	GameState.inventory.items.append(boots)
	var screen: Node = INVENTORY_SCENE.instantiate()
	tree.root.add_child(screen)
	screen.select_slot("weapon_1")
	var button: Button = null
	for child in screen.get_node("%ItemsList").get_children():
		if child is Button and "Bottes d'essai" in child.text:
			button = child
	if button != null:
		button.pressed.emit()
	var worn := GameState.slot_of(boots)
	screen.free()
	GameState.inventory.items.erase(boots)
	GameState.equipment = saved_equipment
	if button == null:
		return "les bottes ne sont pas listées depuis l'emplacement Arme 1"
	return "" if worn == "boots" else "bottes portées en « %s »" % worn
