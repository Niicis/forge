extends RefCounted
## Test de bout en bout de la scène Forge :
## recette choisie, chaque phase réussie, objet dans l'inventaire.


func test_full_forge_adds_item_to_inventory() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var forge: Node = load("res://scenes/forge/forge.tscn").instantiate()
	tree.root.add_child(forge)
	var inventory: Inventory = GameState.inventory
	var iron_before := inventory.count("iron_ore")
	var items_before := inventory.items.size()
	forge.start_recipe("iron_sword")
	var phase_types: Array[String] = []
	for i in Data.get_table("forge_phases").size():
		phase_types.append(forge.current_phase.get_script().get_global_name())
		forge.current_phase.finish(1.0)
	var result: String = forge.result_label.text
	forge.free()
	if phase_types != ["HeatPhase", "HammerPhase", "QuenchPhase"]:
		return "phases inattendues : %s" % [phase_types]
	if inventory.items.size() != items_before + 1:
		return "aucun objet ajouté"
	if inventory.items[-1].quality != 1.5:
		return "qualité 1.5 attendue après 3 phases parfaites"
	if inventory.count("iron_ore") != iron_before - 3:
		return "le fer n'a pas été consommé"
	return "" if "Épée en fer" in result else "résultat non affiché : " + result
