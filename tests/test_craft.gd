extends RefCounted
## Tests des règles du craft (Craft, Inventory).

const RECIPE := {"result": "sword", "materials": {"iron": 3}, "forge_level": 1}
const ITEM := {"name": "Épée", "stats": {"attack": 10}}


func _inventory(iron: int) -> Inventory:
	var inventory := Inventory.new()
	inventory.add_material("iron", iron)
	return inventory


func test_hit_score() -> String:
	if Craft.hit_score(0.5, 0.5, 0.1) != 1.0:
		return "centre : 1 attendu"
	if not is_equal_approx(Craft.hit_score(0.55, 0.5, 0.1), 0.5):
		return "mi-zone : 0.5 attendu"
	if Craft.hit_score(0.9, 0.5, 0.1) != 0.0:
		return "hors zone : 0 attendu"
	return ""


func test_quality_range() -> String:
	var perfect: Array[float] = [1.0, 1.0]
	var missed: Array[float] = [0.0, 0.0]
	var half: Array[float] = [1.0, 0.0]
	if Craft.quality(perfect) != 1.5 or Craft.quality(missed) != 0.5:
		return "bornes : 0.5 et 1.5 attendues"
	return "" if Craft.quality(half) == 1.0 else "moyenne : 1.0 attendu"


func test_craft_consumes_materials_and_scales_stats() -> String:
	var inventory := _inventory(5)
	var crafted := Craft.craft(RECIPE, ITEM, 1.25, inventory)
	if inventory.count("iron") != 2:
		return "il devrait rester 2 fers, reste %d" % inventory.count("iron")
	if crafted.stats.attack != 13:
		return "attaque 13 attendue (10 × 1.25 arrondi), obtenu %s" % crafted.stats.attack
	return "" if inventory.items.size() == 1 else "l'objet n'est pas dans l'inventaire"


func test_craft_refused_without_materials() -> String:
	var inventory := _inventory(2)
	if not Craft.craft(RECIPE, ITEM, 1.0, inventory).is_empty():
		return "le craft aurait dû être refusé"
	return "" if inventory.count("iron") == 2 and inventory.items.is_empty() else "inventaire modifié"
