extends RefCounted
## Tests du duel en temps réel (Combat).

const BASE := {"hp": 60, "attack": 2, "defense": 0, "attack_speed": 5}
const DUMMY := {"name": "Mannequin", "hp": 10000, "attack": 4, "defense": 0, "attack_speed": 10}
const STEP := 0.05


func _rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	return rng


func _sword(durability: int = 100) -> Dictionary:
	return {
		"name": "Épée", "type": "weapon", "slot": "weapon",
		"stats": {"attack": 10, "attack_speed": 10, "durability": durability},
		"durability_left": durability,
	}


## Avance le temps jusqu'à ce que `until` soit vrai (ou `max_time` secondes).
func _run(combat: Combat, until: Callable, max_time := 10.0) -> bool:
	var time := 0.0
	while time < max_time:
		if until.call():
			return true
		combat.update(STEP)
		time += STEP
	return false


func _count(messages: PackedStringArray, start: String) -> int:
	var total := 0
	for line in messages:
		if line.begins_with(start):
			total += 1
	return total


func test_total_stats_ignore_broken_items() -> String:
	var sword := _sword()
	var total := Combat.total_stats(BASE, [sword])
	if total.attack != 12 or total.attack_speed != 15 or total.has("durability"):
		return "stats inattendues : %s" % total
	sword.durability_left = 0
	total = Combat.total_stats(BASE, [sword])
	return "" if total.attack == 2 else "une arme brisée ne doit plus compter"


## Le monstre annonce son coup avant de frapper ; sans réaction, on prend les dégâts.
func test_monster_telegraphs_then_hits() -> String:
	var combat := Combat.new(BASE, [], 60, DUMMY, _rng())
	if not _run(combat, func() -> bool: return combat.monster_state == Combat.MonsterState.WINDUP):
		return "le monstre n'annonce jamais son coup"
	if combat.hero_hp != 60:
		return "frappé avant la fin de l'annonce"
	_run(combat, func() -> bool: return combat.monster_state != Combat.MonsterState.WINDUP)
	return "" if combat.hero_hp < 60 else "le coup annoncé n'a pas touché"


## Rouler pendant l'annonce : coup esquivé, monstre ouvert, et nos coups font x1,5.
func test_roll_dodges_and_opens_the_monster() -> String:
	var combat := Combat.new(BASE, [_sword()], 60, DUMMY, _rng())
	_run(combat, func() -> bool:
		return combat.monster_state == Combat.MonsterState.WINDUP and combat.state_time < 0.2)
	combat.roll()
	_run(combat, func() -> bool: return combat.monster_state != Combat.MonsterState.WINDUP)
	if combat.hero_hp != 60 or not combat.is_open():
		return "esquive ratée (PV %d, état %d)" % [combat.hero_hp, combat.monster_state]
	_run(combat, func() -> bool: return not combat.is_rolling())
	var before := combat.monster_hp
	combat.attack()
	var damage := before - combat.monster_hp
	return "" if damage >= 14 else "coup sur monstre ouvert trop faible : %d" % damage


## Après une attaque, il faut attendre (10 / Vitesse secondes) avant la suivante.
func test_attack_recovery_follows_speed() -> String:
	var combat := Combat.new(BASE, [_sword()], 60, DUMMY, _rng())  # Vitesse 15
	combat.attack()
	combat.attack()  # ignorée : on récupère
	if _count(combat.messages, "Tu frappes") != 1:
		return "deux attaques sans attendre"
	if absf(combat.recovery - 10.0 / 15.0) > 0.01:
		return "récupération %.2f au lieu de 0,67" % combat.recovery
	_run(combat, func() -> bool: return combat.can_act())
	combat.attack()
	var hits := _count(combat.messages, "Tu frappes")
	return "" if hits == 2 else "attaque bloquée après la récupération"


func test_stun_spell_cancels_the_windup() -> String:
	var bash := {
		"name": "Coup de pommeau", "type": "stun", "power": 0.5, "duration": 2, "cooldown": 9
	}
	var combat := Combat.new(BASE, [_sword()], 60, DUMMY, _rng(), [bash])
	_run(combat, func() -> bool: return combat.monster_state == Combat.MonsterState.WINDUP)
	combat.cast(0)
	if combat.monster_state != Combat.MonsterState.STUNNED:
		return "le monstre n'est pas étourdi"
	_run(combat, func() -> bool: return combat.can_act())
	combat.cast(0)  # en recharge : rien ne se passe
	if _count(combat.messages, "Coup de pommeau") != 1:
		return "sort relancé pendant sa recharge"
	_run(combat, func() -> bool: return combat.monster_state == Combat.MonsterState.IDLE)
	return "" if combat.hero_hp == 60 else "l'annonce coupée a quand même frappé"


func test_guard_parries() -> String:
	var guard := {"name": "Garde de fer", "type": "guard", "duration": 3, "cooldown": 12}
	var combat := Combat.new(BASE, [_sword()], 60, DUMMY, _rng(), [guard])
	combat.cast(0)
	_run(combat, func() -> bool: return combat.is_open())
	return "" if combat.hero_hp == 60 and _count(combat.messages, "Paré") == 1 else "pas paré"


func test_bleed_hurts_over_time() -> String:
	var venom := {"name": "Lame venimeuse", "type": "bleed", "power": 3, "duration": 5, "cooldown": 9}
	var monster := DUMMY.merged({"attack": 0}, true)
	var combat := Combat.new(BASE, [_sword()], 60, monster, _rng(), [venom])
	combat.cast(0)
	_run(combat, func() -> bool: return false, 6.0)
	var lost := 10000 - combat.monster_hp
	return "" if lost == 36 else "saignement : %d au lieu de 36 (3 x 12)" % lost


func test_weapon_wears_and_breaks() -> String:
	var sword := _sword(3)
	var combat := Combat.new(BASE, [sword], 1000, DUMMY, _rng())
	for i in 4:
		_run(combat, func() -> bool: return combat.can_act())
		combat.attack()
	if sword.durability_left != 0 or combat.hero_stats().attack != 2:
		return "arme pas brisée (reste %d)" % sword.durability_left
	return "" if _count(combat.messages, "Épée se brise") == 1 else "message de casse absent"


func test_armor_wears_when_hit() -> String:
	var helmet := {
		"name": "Casque", "type": "armor", "slot": "head",
		"stats": {"defense": 5, "durability": 10}, "durability_left": 10,
	}
	var combat := Combat.new(BASE, [helmet], 1000, DUMMY, _rng())
	_run(combat, func() -> bool: return false, 5.0)
	var hits := _count(combat.messages, "Mannequin te frappe")
	if hits == 0 or helmet.durability_left != 10 - hits:
		return "usure %d après %d coups" % [helmet.durability_left, hits]
	return ""


## Changer d'arme en plein combat : nouveaux sorts, pas prêts tout de suite.
func test_set_gear_changes_spells() -> String:
	var slash := {"name": "Taille", "type": "strike", "power": 2, "cooldown": 6}
	var stab := {"name": "Estoc", "type": "strike", "power": 1.5, "cooldown": 3}
	var combat := Combat.new(BASE, [_sword()], 60, DUMMY, _rng(), [slash])
	combat.set_gear([_sword()], [stab])
	if combat.spells[0].name != "Estoc" or combat.can_cast(0):
		return "sort de la nouvelle arme absent ou prêt trop tôt"
	_run(combat, func() -> bool: return combat.can_cast(0))
	return "" if combat.can_cast(0) else "sort jamais prêt"
