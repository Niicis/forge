extends Node
## État de la partie en cours : inventaire, équipement, donjon choisi.
## Démarre avec data/starting_inventory.json.

var inventory := Inventory.new()
## Objets portés : emplacement (slot) -> objet forgé (le même Dictionary que dans l'inventaire).
var equipment: Dictionary = {}
var current_dungeon := ""


func _ready() -> void:
	var start := Data.get_table("starting_inventory")
	for material_id: String in start:
		inventory.add_material(material_id, int(start[material_id].count))


func is_equipped(item: Dictionary) -> bool:
	return is_same(equipment.get(item.slot), item)


## Équipe l'objet dans son emplacement, ou l'enlève s'il y était déjà.
func toggle_equip(item: Dictionary) -> void:
	if is_equipped(item):
		equipment.erase(item.slot)
	else:
		equipment[item.slot] = item


func hero_stats() -> Dictionary:
	return Combat.total_stats(Data.get_entry("hero", "base"), equipment.values())
