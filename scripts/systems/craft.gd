class_name Craft
extends RefCounted
## Règles du craft : score d'une frappe, qualité finale, effet du métal, création de l'objet.

## La qualité va de QUALITY_MIN (tout raté) à QUALITY_MIN + 1 (tout parfait).
const QUALITY_MIN := 0.5
## Niveau « normal » d'une propriété de métal (de 1 à 5) : il ne change rien.
const NORMAL_LEVEL := 3
## Un métal ne peut pas réduire une stat en dessous de cette part.
const METAL_MULT_MIN := 0.2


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


## Multiplicateur de chaque stat selon les propriétés du métal
## (`properties` = data/metal_properties.json). Chaque niveau au-dessus de 3 ajoute
## le `stat_bonus` de la propriété, chaque niveau en dessous l'enlève.
## Ex. : acier (dureté 5) → Résistance × (1 + 0,2 × 2).
static func metal_multipliers(metal: Dictionary, properties: Dictionary) -> Dictionary:
	var mults := {}
	var levels: Dictionary = metal.get("properties", {})
	for prop: String in levels:
		var bonus: Dictionary = properties[prop].stat_bonus
		for stat: String in bonus:
			mults[stat] = mults.get(stat, 1.0) + bonus[stat] * (levels[prop] - NORMAL_LEVEL)
	for stat: String in mults:
		mults[stat] = maxf(mults[stat], METAL_MULT_MIN)
	return mults


## Nombre de coups d'une phase : `hits` + `hits_per_level` × niveau de la propriété du métal
## (ex. martelage : un coup de plus par point de dureté).
static func phase_hits(phase: Dictionary, metal: Dictionary) -> int:
	var hits := int(phase.hits)
	var per_level: Dictionary = phase.get("hits_per_level", {})
	var levels: Dictionary = metal.get("properties", {})
	for prop: String in per_level:
		hits += int(per_level[prop]) * int(levels.get(prop, NORMAL_LEVEL))
	return hits


## Retire les matériaux de la recette et ajoute l'objet forgé à l'inventaire.
## `metal_mults` vient de metal_multipliers().
## Renvoie l'objet créé, ou {} si les matériaux manquent.
static func craft(
	recipe: Dictionary, item: Dictionary, quality_mult: float, inventory: Inventory,
	metal_mults: Dictionary = {}
) -> Dictionary:
	if not inventory.has_all(recipe.materials):
		return {}
	inventory.remove_all(recipe.materials)
	var stats := {}
	for stat: String in item.stats:
		var mult: float = quality_mult * metal_mults.get(stat, 1.0)
		stats[stat] = maxi(1, roundi(item.stats[stat] * mult))
	var crafted := {
		"id": recipe.result, "name": item.name, "quality": quality_mult, "stats": stats
	}
	inventory.items.append(crafted)
	return crafted
