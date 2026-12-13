class_name Combat
extends RefCounted
## Combat tour par tour : le héros contre un monstre.
## L'ordre des tours suit la Vitesse (attack_speed) :
## deux fois plus rapide = deux fois plus de tours.
## Chaque attaque use l'arme, chaque coup reçu use les armures (Résistance) ;
## un objet usé à 0 est brisé et ne compte plus.

const MIN_SPEED := 1.0
const DEFEND_FACTOR := 0.5  ## dégâts reçus en se protégeant
const DEFENSE_FACTOR := 0.5  ## part de la Défense retirée des dégâts
const VARIANCE := 0.15  ## dégâts tirés entre -15 % et +15 %

var hero_hp: int
var monster: Dictionary  ## entrée de data/monsters.json
var monster_hp: int
var messages: PackedStringArray = []
var _base: Dictionary
var _equipment: Array
var _rng: RandomNumberGenerator
var _defending := false
var _hero_clock := 0.0
var _monster_clock := 0.0


## `equipment` : objets forgés portés (ils s'usent directement).
func _init(
	base_stats: Dictionary, equipment: Array, hp: int, monster_data: Dictionary,
	rng: RandomNumberGenerator
) -> void:
	_base = base_stats
	_equipment = equipment
	_rng = rng
	hero_hp = hp
	monster = monster_data
	monster_hp = int(monster.hp)
	_hero_clock = 1.0 / _speed(hero_stats().attack_speed)
	_monster_clock = 1.0 / _speed(monster.attack_speed)
	_say("%s apparaît !" % monster.name)
	_play_monster_turns()


## Stats de base + celles des objets portés pas brisés (la Résistance ne s'additionne pas).
static func total_stats(base: Dictionary, equipment: Array) -> Dictionary:
	var total := base.duplicate()
	for item: Dictionary in equipment:
		if is_broken(item):
			continue
		for stat: String in item.stats:
			if stat != "durability":
				total[stat] = total.get(stat, 0) + item.stats[stat]
	return total


static func is_broken(item: Dictionary) -> bool:
	return item.has("durability_left") and item.durability_left <= 0


func hero_stats() -> Dictionary:
	return total_stats(_base, _equipment)


func is_over() -> bool:
	return hero_hp <= 0 or monster_hp <= 0


func hero_won() -> bool:
	return monster_hp <= 0


func attack() -> void:
	var damage := _damage(hero_stats().attack, monster.defense)
	monster_hp = maxi(0, monster_hp - damage)
	_say("Tu frappes : %d dégâts." % damage)
	_wear("weapon")
	_end_hero_turn()


func defend() -> void:
	_defending = true
	_say("Tu te protèges.")
	_end_hero_turn()


func heal(amount: int, potion_name: String) -> void:
	var before := hero_hp
	hero_hp = mini(int(hero_stats().hp), hero_hp + amount)
	_say("%s : +%d PV." % [potion_name, hero_hp - before])
	_end_hero_turn()


func _end_hero_turn() -> void:
	if monster_hp <= 0:
		_say("%s est vaincu !" % monster.name)
		return
	_hero_clock += 1.0 / _speed(hero_stats().attack_speed)
	_play_monster_turns()
	_defending = false


## Le monstre joue tant que son prochain tour arrive avant celui du héros.
func _play_monster_turns() -> void:
	while not is_over() and _monster_clock < _hero_clock:
		var damage := _damage(monster.attack, hero_stats().defense)
		if _defending:
			damage = maxi(1, roundi(damage * DEFEND_FACTOR))
		hero_hp = maxi(0, hero_hp - damage)
		_say("%s te frappe : %d dégâts." % [monster.name, damage])
		_wear("armor")
		_monster_clock += 1.0 / _speed(monster.attack_speed)
	if hero_hp <= 0:
		_say("Tu es à terre...")


func _damage(attack_stat: float, defense_stat: float) -> int:
	var raw := attack_stat - defense_stat * DEFENSE_FACTOR
	return maxi(1, roundi(raw * _rng.randf_range(1.0 - VARIANCE, 1.0 + VARIANCE)))


func _wear(item_type: String) -> void:
	for item: Dictionary in _equipment:
		if item.get("type") == item_type and item.has("durability_left") and not is_broken(item):
			item.durability_left -= 1
			if is_broken(item):
				_say("%s se brise !" % item.name)


func _speed(value: float) -> float:
	return maxf(value, MIN_SPEED)


func _say(text: String) -> void:
	messages.append(text)
