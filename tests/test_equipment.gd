extends RefCounted
## Tests de l'équipement (GameState) : emplacements, armes 1 et 2.


func _item(slot: String, name: String = "Objet") -> Dictionary:
	return {"id": "x", "name": name, "type": "armor", "slot": slot, "stats": {"defense": 3}}


func _with_empty_equipment(check: Callable) -> String:
	var saved: Dictionary = GameState.equipment
	GameState.equipment = {}
	var result: String = check.call()
	GameState.equipment = saved
	return result


func test_item_goes_only_in_matching_slots() -> String:
	return _with_empty_equipment(func() -> String:
		var helmet := _item("head")
		GameState.equip(helmet, "chest")  # mauvais emplacement : refusé
		if GameState.is_equipped(helmet):
			return "casque porté sur le torse"
		GameState.equip(helmet, "head")
		return "" if GameState.slot_of(helmet) == "head" else "casque pas porté")


func test_weapon_moves_between_slot_1_and_2() -> String:
	return _with_empty_equipment(func() -> String:
		var sword := _item("weapon", "Épée")
		if GameState.slots_for(sword) != PackedStringArray(["weapon_1", "weapon_2"]):
			return "une arme doit aller en Arme 1 ou Arme 2"
		GameState.equip(sword, "weapon_1")
		GameState.equip(sword, "weapon_2")  # elle quitte l'arme 1
		if GameState.equipment.has("weapon_1") or GameState.slot_of(sword) != "weapon_2":
			return "l'arme est restée à deux endroits"
		GameState.swap_weapons()
		return "" if GameState.main_weapon() == sword else "échange raté")


## L'arme de rechange ne compte pas dans les stats.
func test_spare_weapon_does_not_count() -> String:
	return _with_empty_equipment(func() -> String:
		var spare := _item("weapon")
		spare.stats = {"attack": 50}
		GameState.equip(spare, "weapon_2")
		var attack: int = GameState.hero_stats().attack
		return "" if attack == int(Data.get_entry("hero", "base").attack) else "rechange comptée")
