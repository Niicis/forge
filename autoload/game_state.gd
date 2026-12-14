extends Node
## État de la partie en cours : inventaire, équipement, donjon choisi.
## Démarre avec data/starting_inventory.json.
## Emplacements d'équipement : data/slots.json (casque, torse, bras, anneau, armes 1 et 2...).
## L'arme 1 est celle qu'on tient ; l'arme 2 (« spare ») attend, on l'échange en combat.
## Sauvegarde dans user:// (JSON, avec un numéro de version), sauf quand le jeu est lancé
## par un script (-s : tests, captures, simulation) pour ne pas toucher à la vraie partie.

const SAVE_PATH := "user://sauvegarde.json"
## Sur le web, une 2e copie va dans le localStorage du navigateur : écrite tout de suite,
## alors que user:// (IndexedDB) s'écrit un peu plus tard et a pu se perdre sur iPhone.
## Au lancement, on reprend la plus récente des deux (champ `saved_at`).
const WEB_KEY := "forge_sauvegarde"
const SAVE_VERSION := 1

## "" = pas de sauvegarde.
var save_path := SAVE_PATH
var inventory := Inventory.new()
## Objets portés : emplacement (id de data/slots.json) -> objet forgé
## (le même Dictionary que dans l'inventaire).
var equipment: Dictionary = {}
var current_dungeon := ""
var loaded_from_save := false  ## la partie a été reprise d'une sauvegarde (affiché au menu)
## Niveaux (data/progression.json) : héros (XP des monstres) et forgeron (XP des crafts).
var hero_level := 1
var hero_xp := 0
var forge_level := 1
var forge_xp := 0
var crafted_count := 0
var monsters_defeated := 0


func _ready() -> void:
	var args := OS.get_cmdline_args()
	if "-s" in args or "--script" in args:
		save_path = ""
	if save_path != "":
		var saved := _read_saved()
		if not saved.is_empty() and from_dict(saved):
			loaded_from_save = true
			return
		if not saved.is_empty():
			push_warning("Sauvegarde illisible, nouvelle partie.")
	var start := Data.get_table("starting_inventory")
	for material_id: String in start:
		inventory.add_material(material_id, int(start[material_id].count))


func save() -> void:
	if save_path == "":
		return
	var saved := to_dict()
	saved.saved_at = Time.get_unix_time_from_system()
	var text := JSON.stringify(saved)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("try { localStorage.setItem(%s, %s) } catch (e) {}" % [
			JSON.stringify(WEB_KEY), JSON.stringify(text)
		], true)
	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Sauvegarde impossible : %s" % error_string(FileAccess.get_open_error()))
		return
	file.store_string(text)


## La plus récente des sauvegardes trouvées (fichier, localStorage), {} s'il n'y en a pas.
func _read_saved() -> Dictionary:
	var texts: PackedStringArray = []
	if FileAccess.file_exists(save_path):
		texts.append(FileAccess.get_file_as_string(save_path))
	if OS.has_feature("web"):
		var stored: Variant = JavaScriptBridge.eval(
			"(function () { try { return localStorage.getItem(%s) || '' } catch (e) { return '' } })()"
			% JSON.stringify(WEB_KEY), true
		)
		if stored is String:
			texts.append(stored)
	var best := {}
	for text in texts:
		var parsed: Variant = JSON.parse_string(text) if text != "" else null
		if parsed is Dictionary and float(parsed.get("saved_at", 0)) >= float(best.get("saved_at", -1)):
			best = parsed
	return best


## Équipement noté par la place de l'objet dans la liste (c'est le même Dictionary).
func to_dict() -> Dictionary:
	var worn := {}
	for slot_id: String in equipment:
		worn[slot_id] = inventory.items.find(equipment[slot_id])
	return {
		"version": SAVE_VERSION, "materials": inventory.materials,
		"items": inventory.items, "equipment": worn,
		"hero_level": hero_level, "hero_xp": hero_xp,
		"forge_level": forge_level, "forge_xp": forge_xp,
		"crafted_count": crafted_count, "monsters_defeated": monsters_defeated,
	}


## Renvoie false si les données ne ressemblent pas à une sauvegarde.
func from_dict(saved: Dictionary) -> bool:
	if int(saved.get("version", 0)) != SAVE_VERSION:
		return false
	inventory = Inventory.new()
	equipment = {}
	for id: String in saved.get("materials", {}):
		inventory.add_material(id, int(saved.materials[id]))
	for item: Dictionary in saved.get("items", []):
		# JSON ne garde que des flottants : les stats et l'usure redeviennent entières.
		for stat: String in item.get("stats", {}):
			item.stats[stat] = int(item.stats[stat])
		if item.has("durability_left"):
			item.durability_left = int(item.durability_left)
		inventory.items.append(item)
	var worn: Dictionary = saved.get("equipment", {})
	for slot_id: String in worn:
		var index := int(worn[slot_id])
		if index >= 0 and index < inventory.items.size():
			equip(inventory.items[index], slot_id)
	hero_level = int(saved.get("hero_level", 1))
	hero_xp = int(saved.get("hero_xp", 0))
	forge_level = int(saved.get("forge_level", 1))
	forge_xp = int(saved.get("forge_xp", 0))
	crafted_count = int(saved.get("crafted_count", 0))
	monsters_defeated = int(saved.get("monsters_defeated", 0))
	return true


func is_equipped(item: Dictionary) -> bool:
	return slot_of(item) != ""


## Emplacement où l'objet est porté, "" s'il ne l'est pas.
func slot_of(item: Dictionary) -> String:
	for slot_id: String in equipment:
		if is_same(equipment[slot_id], item):
			return slot_id
	return ""


## Emplacements qui acceptent cet objet (une arme va dans « Arme 1 » ou « Arme 2 »).
func slots_for(item: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	var slots := Data.get_table("slots")
	for slot_id: String in slots:
		if slots[slot_id].accepts == item.slot:
			result.append(slot_id)
	return result


## Porte l'objet dans `slot_id` (il quitte son ancien emplacement s'il en avait un).
func equip(item: Dictionary, slot_id: String) -> void:
	if not slot_id in slots_for(item):
		return
	unequip(slot_of(item))
	equipment[slot_id] = item


func unequip(slot_id: String) -> void:
	equipment.erase(slot_id)


## L'arme tenue en main ({} si aucune).
func main_weapon() -> Dictionary:
	return equipment.get("weapon_1", {})


func swap_weapons() -> void:
	var held: Dictionary = equipment.get("weapon_1", {})
	var spare: Dictionary = equipment.get("weapon_2", {})
	equipment.erase("weapon_1")
	equipment.erase("weapon_2")
	if not spare.is_empty():
		equipment["weapon_1"] = spare
	if not held.is_empty():
		equipment["weapon_2"] = held


## Objets qui comptent pour les stats et s'usent (pas l'arme de rechange).
func worn_items() -> Array:
	var worn: Array = []
	for slot_id: String in equipment:
		if not Data.get_entry("slots", slot_id).get("spare", false):
			worn.append(equipment[slot_id])
	return worn


## Fond un objet brisé : il disparaît et rend une partie des matériaux de sa recette.
## Renvoie les matériaux rendus ({} si l'objet n'est pas brisé ou sans recette).
func melt(item: Dictionary) -> Dictionary:
	if not Combat.is_broken(item):
		return {}
	var recipe := {}
	var recipes := Data.get_table("recipes")
	for recipe_id: String in recipes:
		if recipes[recipe_id].result == item.id:
			recipe = recipes[recipe_id]
	if recipe.is_empty():
		return {}
	var returned := Craft.melt_return(recipe)
	for material_id: String in returned:
		inventory.add_material(material_id, returned[material_id])
	unequip(slot_of(item))
	inventory.items.erase(item)
	save()
	return returned


func hero_stats() -> Dictionary:
	return Combat.total_stats(base_stats(), worn_items())


## Stats du héros sans équipement : base + gains de chaque niveau au-dessus du 1er.
func base_stats() -> Dictionary:
	var stats := Data.get_entry("hero", "base").duplicate()
	var per_level: Dictionary = Data.get_entry("progression", "hero").get("per_level", {})
	for stat: String in per_level:
		stats[stat] = stats.get(stat, 0) + int(per_level[stat]) * (hero_level - 1)
	return stats


## Un monstre vaincu : son XP va au héros. Renvoie l'XP gagnée.
func note_victory(monster: Dictionary) -> int:
	monsters_defeated += 1
	var amount := int(monster.get("xp", 0))
	var result := Progress.add(Data.get_entry("progression", "hero"), hero_level, hero_xp, amount)
	hero_level = result[0]
	hero_xp = result[1]
	return amount


## Un objet forgé : XP de forgeron = xp_per_craft × qualité + xp_per_rank × rang.
## Renvoie l'XP gagnée.
func note_craft(item: Dictionary) -> int:
	crafted_count += 1
	var track := Data.get_entry("progression", "forge")
	var rank_index: int = Data.get_table("ranks").keys().find(item.get("rank", "normal"))
	var amount := roundi(float(track.xp_per_craft) * float(item.quality))
	amount += int(track.xp_per_rank) * maxi(rank_index, 0)
	var result := Progress.add(track, forge_level, forge_xp, amount)
	forge_level = result[0]
	forge_xp = result[1]
	return amount


## Chance en plus (0 à 1) de faire monter le rang d'un objet, selon le niveau de forgeron.
func rank_bonus() -> float:
	var per_level := float(Data.get_entry("progression", "forge").rank_chance_per_level)
	return per_level * (forge_level - 1) / 100.0
