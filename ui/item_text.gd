class_name ItemText
extends RefCounted
## Textes affichés pour un objet forgé.


## Icône d'un objet forgé (lue dans data/items.json d'après son id), null si inconnue.
static func icon(item: Dictionary) -> Texture2D:
	var path: String = Data.get_entry("items", item.get("id", "")).get("icon", "")
	return load(path) if path != "" else null


## Ex. : "Épée en fer · Rare  (qualité ×1.23)  Attaque 12  Vitesse 10  Résistance 18/24
## Feu 20 % · Force +3 — Panoplie de fer"
static func describe(item: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat: String in item.stats:
		var stat_name: String = Data.get_entry("stats", stat).get("name", stat)
		if stat == "durability" and item.has("durability_left"):
			parts.append("%s %d/%d" % [stat_name, item.durability_left, item.stats[stat]])
		else:
			parts.append("%s %d" % [stat_name, item.stats[stat]])
	var rank_name: String = Data.get_entry("ranks", item.get("rank", "normal")).get("name", "")
	var text := "%s · %s  (qualité ×%.2f)  %s" % [
		item.name, rank_name, item.quality, "  ".join(parts)
	]
	var extras := effects_text(item.get("effects", []))
	var set_id: String = Data.get_entry("items", item.get("id", "")).get("set", "")
	if set_id != "":
		extras.append(Data.get_entry("sets", set_id).name)
	if not extras.is_empty():
		text += "\n" + " · ".join(extras)
	return text + ("  — BRISÉ" if Combat.is_broken(item) else "")


## Couleur du rang de l'objet (Normal si l'objet n'en a pas).
static func rank_color(item: Dictionary) -> Color:
	return Color(Data.get_entry("ranks", item.get("rank", "normal")).get("color", "#ffffff"))


## Ex. : ["Feu 20 %", "Force +3"] (liste de { id, value }).
static func effects_text(effects: Array) -> PackedStringArray:
	var parts: PackedStringArray = []
	for effect: Dictionary in effects:
		parts.append(effect_text(effect.id, int(effect.value)))
	return parts


static func effect_text(effect_id: String, value: int) -> String:
	var entry := Data.get_entry("effects", effect_id)
	if entry.get("percent", false):
		return "%s %d %%" % [entry.get("name", effect_id), value]
	return "%s +%d" % [entry.get("name", effect_id), value]


## Panoplies portées, une par ligne. Ex. : "Panoplie de fer 4/6 : Défense +8, PV +15".
## Les paliers pas encore atteints sont entre parenthèses.
static func sets_text(items: Array) -> String:
	var lines: PackedStringArray = []
	var counts := Gear.set_counts(items)
	for set_id: String in counts:
		var entry := Data.get_entry("sets", set_id)
		var total := 0
		for item_id: String in Data.get_table("items"):
			if Data.get_entry("items", item_id).get("set", "") == set_id:
				total += 1
		var tiers: PackedStringArray = []
		for pieces: String in entry.bonuses:
			var bonus: Dictionary = entry.bonuses[pieces]
			var gains: PackedStringArray = []
			for stat: String in bonus.get("stats", {}):
				gains.append("%s +%d" % [
					Data.get_entry("stats", stat).get("name", stat), int(bonus.stats[stat])
				])
			for effect_id: String in bonus.get("effects", {}):
				gains.append(effect_text(effect_id, int(bonus.effects[effect_id])))
			var tier := "%s p. : %s" % [pieces, ", ".join(gains)]
			tiers.append(tier if counts[set_id] >= int(pieces) else "(%s)" % tier)
		lines.append("%s %d/%d — %s" % [entry.name, counts[set_id], total, " · ".join(tiers)])
	return "\n".join(lines)


## Ex. : "PV 60 · Attaque 12 · Défense 5 · Vitesse 15"
static func hero_text(stats: Dictionary) -> String:
	var parts: PackedStringArray = []
	for stat: String in stats:
		var stat_name: String = "PV" if stat == "hp" else Data.get_entry("stats", stat).get("name", stat)
		parts.append("%s %d" % [stat_name, stats[stat]])
	return " · ".join(parts)


## Ex. : "Lingot d'acier : Dureté 5 · Souplesse 2 · Densité 3"
static func metal_text(metal: Dictionary) -> String:
	var parts: PackedStringArray = []
	var levels: Dictionary = metal.get("properties", {})
	for prop: String in levels:
		parts.append("%s %d" % [Data.get_entry("metal_properties", prop).name, levels[prop]])
	return "%s : %s" % [metal.name, " · ".join(parts)]
