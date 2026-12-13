class_name Inventory
extends RefCounted
## Matériaux (id -> nombre) et objets forgés du joueur.

var materials: Dictionary = {}
var items: Array[Dictionary] = []


func count(material_id: String) -> int:
	return materials.get(material_id, 0)


func add_material(material_id: String, amount: int) -> void:
	materials[material_id] = count(material_id) + amount


## `cost` : { id du matériau: nombre }.
func has_all(cost: Dictionary) -> bool:
	for material_id: String in cost:
		if count(material_id) < int(cost[material_id]):
			return false
	return true


func remove_all(cost: Dictionary) -> void:
	for material_id: String in cost:
		add_material(material_id, -int(cost[material_id]))
