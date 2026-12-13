extends Node
## État de la partie en cours : inventaire, équipement, donjon choisi.
## Démarre avec data/starting_inventory.json.
## Emplacements d'équipement : data/slots.json (casque, torse, bras, anneau, armes 1 et 2...).
## L'arme 1 est celle qu'on tient ; l'arme 2 (« spare ») attend, on l'échange en combat.

var inventory := Inventory.new()
## Objets portés : emplacement (id de data/slots.json) -> objet forgé
## (le même Dictionary que dans l'inventaire).
var equipment: Dictionary = {}
var current_dungeon := ""


func _ready() -> void:
	var start := Data.get_table("starting_inventory")
	for material_id: String in start:
		inventory.add_material(material_id, int(start[material_id].count))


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


func hero_stats() -> Dictionary:
	return Combat.total_stats(Data.get_entry("hero", "base"), worn_items())
