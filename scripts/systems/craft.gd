class_name Craft
extends RefCounted
## Règles du craft : score d'une frappe, qualité finale, effet du métal, création de l'objet,
## rang et effets (data/ranks.json, data/effects.json), fonte d'un objet brisé.

## La qualité va de QUALITY_MIN (tout raté) à QUALITY_MIN + 1 (tout parfait).
const QUALITY_MIN := 0.5
## Niveau « normal » d'une propriété de métal (de 1 à 5) : il ne change rien.
const NORMAL_LEVEL := 3
## Un métal ne peut pas réduire une stat en dessous de cette part.
const METAL_MULT_MIN := 0.2
## Un craft meilleur que la moyenne (qualité > 1) peut faire monter le rang :
## chance = (qualité - 1) × 1,2 par cran, 60 % au plus, deux crans au plus.
const RANK_UP_START := 1.0
const RANK_UP_PER_QUALITY := 1.2
const RANK_UP_MAX := 0.6
const MAX_RANK_UPS := 2
## Fondre un objet brisé rend cette part de chaque matériau de sa recette (arrondie).
const MELT_SHARE := 1.0 / 3.0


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


## Donne un rang et des effets à un objet qui vient d'être forgé (stats × multiplicateur du rang).
## `rank_bonus` : chance en plus de monter (niveau de forgeron, voir GameState.rank_bonus()).
static func enchant(
	crafted: Dictionary, recipe: Dictionary, quality_mult: float, rng: RandomNumberGenerator,
	rank_bonus: float = 0.0
) -> void:
	var ranks: Dictionary = Gear.db().get_table("ranks")
	var rank_ids: Array = ranks.keys()
	var index := roll_rank(
		base_rank(recipe, rank_ids), quality_mult, rank_ids.size(), rng, rank_bonus
	)
	var rank: Dictionary = ranks[rank_ids[index]]
	crafted.rank = rank_ids[index]
	for stat: String in crafted.stats:
		crafted.stats[stat] = maxi(1, roundi(crafted.stats[stat] * float(rank.stat_mult)))
	if crafted.stats.has("durability"):
		crafted.durability_left = crafted.stats.durability
	crafted.effects = roll_effects(
		crafted.type, int(rank.effects), quality_mult, float(rank.stat_mult), rng
	)


## Rang de départ : celui du matériau le plus rare de la recette (rareté = id de rang).
static func base_rank(recipe: Dictionary, rank_ids: Array) -> int:
	var best := 0
	for material_id: String in recipe.materials:
		var rarity: String = Gear.db().get_entry("materials", material_id).get("rarity", "")
		best = maxi(best, rank_ids.find(rarity))
	return best


static func roll_rank(
	base: int, quality_mult: float, rank_count: int, rng: RandomNumberGenerator,
	bonus: float = 0.0
) -> int:
	var chance := clampf((quality_mult - RANK_UP_START) * RANK_UP_PER_QUALITY, 0.0, RANK_UP_MAX)
	chance += bonus
	var index := base
	for i in MAX_RANK_UPS:
		if chance > 0.0 and rng.randf() < chance:
			index += 1
	return mini(index, rank_count - 1)


## `count` effets différents, permis pour ce type d'objet (weapon, armor, accessory).
## Valeur tirée entre min et max, poussée vers le haut par la qualité, × `power` (le rang).
static func roll_effects(
	item_type: String, count: int, quality_mult: float, power: float,
	rng: RandomNumberGenerator
) -> Array[Dictionary]:
	var possible: Array[String] = []
	var table: Dictionary = Gear.db().get_table("effects")
	for effect_id: String in table:
		if item_type in table[effect_id].types:
			possible.append(effect_id)
	var result: Array[Dictionary] = []
	for i in mini(count, possible.size()):
		var effect_id: String = possible.pop_at(rng.randi_range(0, possible.size() - 1))
		var entry: Dictionary = table[effect_id]
		var t := clampf(rng.randf() * 0.6 + (quality_mult - QUALITY_MIN) * 0.4, 0.0, 1.0)
		var value := lerpf(float(entry.min), float(entry.max), t) * power
		result.append({"id": effect_id, "value": maxi(1, roundi(value))})
	return result


## Matériaux rendus en fondant un objet de cette recette : un tiers de chacun (arrondi),
## et au moins 1 du métal.
static func melt_return(recipe: Dictionary) -> Dictionary:
	var result := {}
	for material_id: String in recipe.materials:
		var amount := roundi(int(recipe.materials[material_id]) * MELT_SHARE)
		if material_id == recipe.metal:
			amount = maxi(amount, 1)
		if amount > 0:
			result[material_id] = amount
	return result
