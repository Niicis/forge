extends RefCounted
## Rangs, effets, panoplies et fonte.


func _crafted(item_id: String, effects: Array = []) -> Dictionary:
	var item := Data.get_entry("items", item_id)
	var crafted := {
		"id": item_id, "name": item.name, "type": item.type, "slot": item.slot,
		"quality": 1.0, "stats": item.stats.duplicate(), "effects": effects,
	}
	if crafted.stats.has("durability"):
		crafted.durability_left = crafted.stats.durability
	return crafted


func test_enchant_gives_rank_and_effects() -> String:
	var rng := RandomNumberGenerator.new()
	var ranks: Array = Data.get_table("ranks").keys()
	for seed_value in 30:
		rng.seed = seed_value
		var recipe := Data.get_entry("recipes", "drake_scale_mail")
		var crafted := _crafted("drake_scale_mail")
		Craft.enchant(crafted, recipe, 1.5, rng)
		var rank := ranks.find(crafted.rank)
		if rank < ranks.find("epic"):
			return "une écaille épique devrait donner au moins Épique, pas %s" % crafted.rank
		var wanted := int(Data.get_entry("ranks", crafted.rank).effects)
		if crafted.effects.size() != mini(wanted, 7):
			return "%d effets pour le rang %s" % [crafted.effects.size(), crafted.rank]
		var seen := {}
		for effect: Dictionary in crafted.effects:
			if seen.has(effect.id) or not "armor" in Data.get_entry("effects", effect.id).types:
				return "effet en double ou interdit sur une armure : %s" % effect.id
			seen[effect.id] = true
	return ""


func test_bad_craft_keeps_base_rank() -> String:
	var rng := RandomNumberGenerator.new()
	var crafted := _crafted("iron_sword")
	Craft.enchant(crafted, Data.get_entry("recipes", "iron_sword"), 0.8, rng)
	if crafted.rank != "normal" or not crafted.effects.is_empty():
		return "craft moyen en fer : %s avec %d effets" % [crafted.rank, crafted.effects.size()]
	return ""


func test_set_bonus_needs_enough_unbroken_pieces() -> String:
	var spear := _crafted("hunting_spear")
	var boots := _crafted("boar_hide_boots")
	var base := {"hp": 60, "attack": 2, "defense": 0, "attack_speed": 5}
	var alone: int = Combat.total_stats(base, [spear]).attack_speed
	var both: int = Combat.total_stats(base, [spear, boots]).attack_speed
	var expected := alone + int(boots.stats.attack_speed) + 3
	if both != expected:
		return "2 pièces du chasseur : Vitesse %d au lieu de %d" % [both, expected]
	boots.durability_left = 0
	if Gear.set_counts([spear, boots]).get("hunter", 0) != 1:
		return "une pièce brisée compte encore dans la panoplie"
	return ""


func test_lifesteal_and_thorns_in_combat() -> String:
	var sword := _crafted("iron_sword", [{"id": "lifesteal", "value": 50}])
	var mail := _crafted("iron_greaves", [{"id": "thorns", "value": 100}])
	var rng := RandomNumberGenerator.new()
	var monster := {"name": "Cible", "hp": 500, "attack": 20, "defense": 0, "attack_speed": 10}
	var base := {"hp": 100, "attack": 2, "defense": 0, "attack_speed": 5}
	var combat := Combat.new(base, [sword, mail], 50, monster, rng)
	combat.attack()
	if combat.hero_hp <= 50:
		return "le vol de vie n'a pas soigné"
	var before := combat.monster_hp
	combat._monster_strikes()
	return "" if combat.monster_hp < before else "les épines n'ont rien renvoyé"


func test_melt_broken_item_returns_a_third() -> String:
	var saved_equipment: Dictionary = GameState.equipment
	var axe := _crafted("fang_axe")
	axe.durability_left = 0
	GameState.inventory.items.append(axe)
	GameState.equipment = {"weapon_1": axe}
	var iron_before := GameState.inventory.count("iron_ore")
	var returned := GameState.melt(axe)
	var still_there := axe in GameState.inventory.items
	var worn := GameState.is_equipped(axe)
	var iron_after := GameState.inventory.count("iron_ore")
	GameState.inventory.add_material("iron_ore", iron_before - iron_after)
	GameState.inventory.add_material("wolf_fang", -int(returned.get("wolf_fang", 0)))
	GameState.equipment = saved_equipment
	if still_there or worn:
		return "l'objet fondu est encore là"
	if returned != {"iron_ore": 1, "wolf_fang": 1}:
		return "fonte de la hache : %s" % returned
	var sword := _crafted("iron_sword")
	return "" if GameState.melt(sword).is_empty() else "un objet pas brisé a été fondu"
