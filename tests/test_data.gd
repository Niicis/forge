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
