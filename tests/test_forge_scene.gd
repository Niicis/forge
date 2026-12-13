extends RefCounted
## Test de bout en bout de la scène Forge :
## recette choisie, toutes les frappes, objet dans l'inventaire.


func test_full_forge_adds_item_to_inventory() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var forge: Node = load("res://scenes/forge/forge.tscn").instantiate()
	tree.root.add_child(forge)
	var inventory: Inventory = GameState.inventory
	var iron_before := inventory.count("iron_ore")
	var items_before := inventory.items.size()
	forge.start_recipe("iron_sword")
	var total_hits := 0
	for phase: Dictionary in Data.get_table("forge_phases").values():
		total_hits += int(phase.hits)
	for i in total_hits:
		forge.strike()
	var result: String = forge.result_label.text
	forge.free()
	if inventory.items.size() != items_before + 1:
		return "aucun objet ajouté après %d frappes" % total_hits
	if inventory.count("iron_ore") != iron_before - 3:
		return "le fer n'a pas été consommé"
	return "" if "Épée en fer" in result else "résultat non affiché : " + result
