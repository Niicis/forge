extends RefCounted
## Tests des règles du craft (Craft, Inventory).

const RECIPE := {"result": "sword", "materials": {"iron": 3}, "forge_level": 1}
const ITEM := {"name": "Épée", "type": "weapon", "slot": "weapon", "stats": {"attack": 10}}
const PROPERTIES := {
	"hardness": {"name": "Dureté", "stat_bonus": {"durability": 0.2}},
	"flexibility": {"name": "Souplesse", "stat_bonus": {"attack_speed": 0.15, "durability": -0.05}},
}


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



func test_metal_multipliers() -> String:
	var hard := {"properties": {"hardness": 5, "flexibility": 2}}
	var mults := Craft.metal_multipliers(hard, PROPERTIES)
	if not is_equal_approx(mults.durability, 1.45):  # 1 + 0,2×2 + (-0,05)×(-1)
		return "Résistance ×1.45 attendue, obtenu %s" % mults.durability
	if not is_equal_approx(mults.attack_speed, 0.85):
		return "Vitesse ×0.85 attendue, obtenu %s" % mults.attack_speed
	var normal := Craft.metal_multipliers({"properties": {"hardness": 3}}, PROPERTIES)
	return "" if normal.durability == 1.0 else "un métal de niveau 3 ne doit rien changer"


func test_metal_multiplier_has_a_floor() -> String:
	var weird := {"hardness": {"name": "x", "stat_bonus": {"durability": 1.0}}}
	var mults := Craft.metal_multipliers({"properties": {"hardness": 1}}, weird)
	return "" if mults.durability == Craft.METAL_MULT_MIN else "plancher non appliqué"


func test_phase_adjusted_to_metal() -> String:
	var phase := {
		"hits": 6, "target": 0.7,
		"per_level": {"hits": {"hardness": 1}, "target": {"hardness": 0.05}},
	}
	var soft := Craft.adjust_phase(phase, {"properties": {"hardness": 1}})
	var hard := Craft.adjust_phase(phase, {"properties": {"hardness": 5}})
	var unknown := Craft.adjust_phase(phase, {})
	if [int(soft.hits), int(hard.hits), int(unknown.hits)] != [4, 8, 6]:
		return "coups attendus [4, 8, 6], obtenu %s" % [[soft.hits, hard.hits, unknown.hits]]
	if not is_equal_approx(hard.target, 0.8):
		return "chauffe visée 0.8 attendue pour un métal dur, obtenu %s" % hard.target
	return "" if phase.hits == 6 else "la phase d'origine ne doit pas changer"


func test_craft_applies_metal_multipliers() -> String:
	var item := {
		"name": "Épée", "type": "weapon", "slot": "weapon",
		"stats": {"attack": 10, "durability": 20}
	}
	var crafted := Craft.craft(RECIPE, item, 1.0, _inventory(3), {"durability": 1.5})
	if crafted.stats.durability != 30 or crafted.stats.attack != 10:
		return "Résistance 30 et Attaque 10 attendues, obtenu %s" % crafted.stats
	return ""


## Avec les vraies données : à qualité égale, l'acier donne une épée
## plus résistante mais plus lente que le fer.
func test_steel_sword_vs_iron_sword() -> String:
	var properties := Data.get_table("metal_properties")
	var swords := {}
	for recipe_id in ["iron_sword", "steel_sword"]:
		var recipe := Data.get_entry("recipes", recipe_id)
		var inventory := Inventory.new()
		for material_id: String in recipe.materials:
			inventory.add_material(material_id, 10)
		var mults := Craft.metal_multipliers(Data.get_entry("materials", recipe.metal), properties)
		swords[recipe_id] = Craft.craft(
			recipe, Data.get_entry("items", recipe.result), 1.0, inventory, mults
		).stats
	var iron: Dictionary = swords.iron_sword
	var steel: Dictionary = swords.steel_sword
	if steel.durability <= iron.durability:
		return "l'acier devrait être plus résistant : %s contre %s" % [steel, iron]
	return "" if steel.attack_speed < iron.attack_speed else "l'acier devrait être plus lent"
