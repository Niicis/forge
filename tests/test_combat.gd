extends RefCounted
## Tests du combat tour par tour (Combat).

const BASE := {"hp": 60, "attack": 2, "defense": 0, "attack_speed": 5}
const DUMMY := {"name": "Mannequin", "hp": 10000, "attack": 4, "defense": 0, "attack_speed": 10}


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	return rng


func _sword(speed: int, durability: int = 100) -> Dictionary:
	return {
		"name": "Épée", "type": "weapon", "slot": "weapon",
		"stats": {"attack": 10, "attack_speed": speed, "durability": durability},
		"durability_left": durability,
	}


func _count(messages: PackedStringArray, start: String) -> int:
	var total := 0
	for line in messages:
		if line.begins_with(start):
			total += 1
	return total


func test_total_stats_ignore_broken_items() -> String:
	var sword := _sword(10)
	var total := Combat.total_stats(BASE, [sword])
	if total.attack != 12 or total.attack_speed != 15 or total.has("durability"):
		return "stats inattendues : %s" % total
	sword.durability_left = 0
	total = Combat.total_stats(BASE, [sword])
	return "" if total.attack == 2 else "une arme brisée ne doit plus compter"


## Deux fois plus rapide que le monstre = environ deux attaques pour une des siennes.
func test_speed_decides_turn_order() -> String:
	var combat := Combat.new(BASE, [_sword(15)], 60, DUMMY, _rng())  # héros 20, monstre 10
	for i in 10:
		combat.attack()
	var hero_hits := _count(combat.messages, "Tu frappes")
	var monster_hits := _count(combat.messages, "Mannequin te frappe")
	return "" if hero_hits == 10 and monster_hits == 5 else "%d contre %d" % [hero_hits, monster_hits]


func test_defend_halves_damage() -> String:
	# Frappe une fois par tour du héros.
	var strong := DUMMY.merged({"attack": 40, "attack_speed": 5}, true)
	var normal := Combat.new(BASE, [], 1000, strong, _rng())
	normal.attack()
	var guarded := Combat.new(BASE, [], 1000, strong, _rng())
	guarded.defend()
	var lost_normal := 1000 - normal.hero_hp
	var lost_guarded := 1000 - guarded.hero_hp
	# Moitié des dégâts, au hasard de ±15 % près.
	return "" if lost_guarded < lost_normal * 0.7 else "%d contre %d" % [lost_guarded, lost_normal]


func test_weapon_wears_and_breaks() -> String:
	var sword := _sword(10, 3)
	var combat := Combat.new(BASE, [sword], 1000, DUMMY, _rng())
	for i in 4:
		combat.attack()
	if sword.durability_left != 0:
		return "Résistance 0 attendue, reste %d" % sword.durability_left
	if combat.hero_stats().attack != 2:
		return "l'arme brisée compte encore"
	return "" if _count(combat.messages, "Épée se brise") == 1 else "message de casse absent"


func test_armor_wears_when_hit() -> String:
	var helmet := {
		"name": "Casque", "type": "armor", "slot": "head",
		"stats": {"defense": 5, "durability": 10}, "durability_left": 10,
	}
	var combat := Combat.new(BASE, [helmet], 1000, DUMMY, _rng())
	combat.defend()
	var hits := _count(combat.messages, "Mannequin te frappe")
	if hits == 0 or helmet.durability_left != 10 - hits:
		return "usure %d après %d coups" % [helmet.durability_left, hits]
	return ""


func test_fight_ends_with_a_winner() -> String:
	var rat := {"name": "Rat", "hp": 18, "attack": 5, "defense": 0, "attack_speed": 14}
	var combat := Combat.new(BASE, [_sword(10)], 60, rat, _rng())
	var turns := 0
	while not combat.is_over() and turns < 100:
		combat.attack()
		turns += 1
	if not combat.hero_won():
		return "le héros armé devrait battre un rat"
	return "" if combat.monster_hp == 0 and combat.hero_hp > 0 else "PV incohérents"


func test_heal_is_capped_at_max_hp() -> String:
	var combat := Combat.new(BASE, [], 50, DUMMY.merged({"attack_speed": 1}, true), _rng())
	combat.heal(25, "Potion")
	return "" if combat.hero_hp == 60 else "PV %d au lieu de 60 (max)" % combat.hero_hp
