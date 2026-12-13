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


## Réglages d'une phase adaptés au métal. `per_level` = { réglage: { propriété: pas } } :
## le réglage gagne pas × (niveau - 3). Ex. martelage : +1 coup par point de dureté au-dessus de 3.
static func adjust_phase(phase: Dictionary, metal: Dictionary) -> Dictionary:
	var params := phase.duplicate(true)
	var levels: Dictionary = metal.get("properties", {})
	var per_level: Dictionary = phase.get("per_level", {})
	for param: String in per_level:
		for prop: String in per_level[param]:
			var level: float = levels.get(prop, NORMAL_LEVEL)
			params[param] += per_level[param][prop] * (level - NORMAL_LEVEL)
	return params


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
		"id": recipe.result, "name": item.name, "type": item.type, "slot": item.slot,
		"quality": quality_mult, "stats": stats
	}
	if stats.has("durability"):
		crafted.durability_left = stats.durability  # s'use en combat (voir Combat)
	inventory.items.append(crafted)
	return crafted
