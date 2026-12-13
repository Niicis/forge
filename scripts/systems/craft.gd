class_name Craft
extends RefCounted
## Règles du craft : score d'une frappe, qualité finale, création de l'objet.

## La qualité va de QUALITY_MIN (tout raté) à QUALITY_MIN + 1 (tout parfait).
const QUALITY_MIN := 0.5


## 1 au centre de la cible, 0 au bord de la zone (`zone` = demi-largeur) et au-delà.
static func hit_score(cursor: float, target: float, zone: float) -> float:
	return clampf(1.0 - absf(cursor - target) / zone, 0.0, 1.0)


## Multiplicateur de qualité d'après les scores de toutes les frappes.
static func quality(scores: Array[float]) -> float:
	if scores.is_empty():
		return QUALITY_MIN
	var total := 0.0
	for score in scores:
		total += score
	return QUALITY_MIN + total / scores.size()


## Retire les matériaux de la recette et ajoute l'objet forgé à l'inventaire.
## Renvoie l'objet créé, ou {} si les matériaux manquent.
static func craft(
	recipe: Dictionary, item: Dictionary, quality_mult: float, inventory: Inventory
) -> Dictionary:
	if not inventory.has_all(recipe.materials):
		return {}
	inventory.remove_all(recipe.materials)
	var stats := {}
	for stat: String in item.stats:
		stats[stat] = maxi(1, roundi(item.stats[stat] * quality_mult))
	var crafted := {
		"id": recipe.result, "name": item.name, "quality": quality_mult, "stats": stats
	}
	inventory.items.append(crafted)
	return crafted
