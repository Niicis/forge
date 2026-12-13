extends RefCounted
## Test de bout en bout de la scène Forge :
## recette choisie, chaque phase réussie, objet dans l'inventaire.

const FORGE_SCENE := preload("res://scenes/forge/forge.tscn")


func test_full_forge_adds_item_to_inventory() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var forge: Node = FORGE_SCENE.instantiate()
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


## Le martelage demande plus de coups pour l'acier (dur) que pour le cuivre (mou).
func test_hammer_hits_follow_metal_hardness() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var hits := {}
	for recipe_id in ["copper_dagger", "steel_sword"]:
		var forge: Node = FORGE_SCENE.instantiate()
		tree.root.add_child(forge)
		forge.start_recipe(recipe_id)
		forge.current_phase.finish(1.0)  # fin de la chauffe : on arrive au martelage
		hits[recipe_id] = forge.current_phase.params.hits
		forge.free()
	if hits.steel_sword <= hits.copper_dagger:
		return "acier %d coups, cuivre %d : l'acier devrait en demander plus" % [
			hits.steel_sword, hits.copper_dagger
		]
	return ""
