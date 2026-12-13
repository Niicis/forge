extends RefCounted
## Tests du chargement des données (autoload Data).

const DataScript := preload("res://autoload/data.gd")


func test_real_data_loads_without_error() -> String:
	var data: Node = DataScript.new()
	var ok: bool = data.load_all()
	var errors := "\n".join(data.errors)
	data.free()
	return "" if ok else "erreurs : " + errors


func test_material_entry_is_readable() -> String:
	var data: Node = DataScript.new()
	data.load_all()
	var entry: Dictionary = data.get_entry("materials", "iron_ore")
	data.free()
	return "" if entry.get("name") == "Minerai de fer" else "iron_ore introuvable"


func test_missing_field_is_reported() -> String:
	var data: Node = DataScript.new()
	var ok: bool = data.load_all("res://tests/fixtures/missing_field/")
	var errors := "\n".join(data.errors)
	data.free()
	if ok:
		return "le champ manquant n'a pas été signalé"
	return "" if "'rarity'" in errors and "iron_ore" in errors else "message pas clair : " + errors


## Chaque id cité par une recette, un objet ou l'inventaire de départ doit exister.
func test_references_exist() -> String:
	var data: Node = DataScript.new()
	data.load_all()
	var missing: PackedStringArray = []
	var recipes: Dictionary = data.get_table("recipes")
	for recipe_id: String in recipes:
		if data.get_entry("items", recipes[recipe_id].result).is_empty():
			missing.append("objet " + recipes[recipe_id].result)
		for material_id: String in recipes[recipe_id].materials:
			if data.get_entry("materials", material_id).is_empty():
				missing.append("matériau " + material_id)
	var properties: Dictionary = data.get_table("metal_properties")
	for recipe_id: String in recipes:
		var metal: Dictionary = data.get_entry("materials", recipes[recipe_id].metal)
		if metal.get("properties", {}).is_empty():
			missing.append("propriétés du métal de " + recipe_id)
	for material_id: String in data.get_table("materials"):
		for prop: String in data.get_entry("materials", material_id).get("properties", {}):
			if not properties.has(prop):
				missing.append("propriété " + prop)
	for prop: String in properties:
		for stat: String in properties[prop].stat_bonus:
			if data.get_entry("stats", stat).is_empty():
				missing.append("stat " + stat)
	for phase: Dictionary in data.get_table("forge_phases").values():
		for prop: String in phase.get("hits_per_level", {}):
			if not properties.has(prop):
				missing.append("propriété " + prop)
	for material_id: String in data.get_table("starting_inventory"):
		if data.get_entry("materials", material_id).is_empty():
			missing.append("matériau " + material_id)
	var items: Dictionary = data.get_table("items")
	for item_id: String in items:
		for stat: String in items[item_id].stats:
			if data.get_entry("stats", stat).is_empty():
				missing.append("stat " + stat)
	data.free()
	return "" if missing.is_empty() else "introuvables : " + ", ".join(missing)
