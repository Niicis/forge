class_name Combat
extends RefCounted
## Duel en temps réel : le héros face à un monstre. Appeler `update(delta)` à chaque image.
## Le monstre attend, puis ANNONCE son coup (WINDUP) et frappe à la fin de l'annonce.
## Roulade au bon moment = coup esquivé, et le monstre reste OUVERT un instant (dégâts x1,5).
## Après chaque attaque, le héros récupère d'autant moins longtemps qu'il est rapide (Vitesse).
## Trois sorts, liés à l'arme (data/spells.json) : strike (gros coup), stun (étourdit et coupe
## l'annonce), guard (pare les coups), bleed (dégâts dans le temps). Chacun a son temps de recharge.
## Chaque coup porté use l'arme, chaque coup reçu use les armures (Résistance).
## Effets des objets et des panoplies (voir Gear) : Feu, Vol de vie, Critique, Épines, Solide.

enum MonsterState { IDLE, WINDUP, OPEN, STUNNED }

const MIN_SPEED := 1.0
const DEFENSE_FACTOR := 0.5  ## part de la Défense retirée des dégâts
const VARIANCE := 0.15  ## dégâts tirés entre -15 % et +15 %
const ROLL_TIME := 0.45  ## durée de la roulade (on est intouchable)
const ROLL_COOLDOWN := 0.35  ## attente après une roulade avant la suivante
const RECOVERY_PER_SPEED := 10.0  ## récupération après une attaque = 10 / Vitesse secondes
const SPELL_RECOVERY := 0.3
const WINDUP_PER_SPEED := 12.0  ## annonce du monstre = 12 / Vitesse secondes...
const WINDUP_MIN := 0.7  ## ... jamais moins (le temps de réagir sur un téléphone)
const IDLE_PER_SPEED := 12.0  ## attente du monstre entre deux coups (±30 %)
const OPEN_TIME := 0.9
const OPEN_BONUS := 1.5
const SWAP_RECOVERY := 0.6  ## temps pour changer d'arme
const SWAP_SPELL_DELAY := 2.0  ## les sorts de la nouvelle arme ne sont pas prêts tout de suite
const FIRE_TIME := 3.0  ## la brûlure de l'effet Feu se fait sur 3 s

var hero_hp: int
var monster: Dictionary  ## entrée de data/monsters.json
var monster_hp: int
var monster_state := MonsterState.IDLE
var state_time := 0.0  ## temps restant dans l'état du monstre
var state_duration := 1.0  ## durée totale de cet état (pour dessiner l'annonce)
var spells: Array  ## les 3 sorts de l'arme (entrées de data/spells.json)
var cooldowns: Array[float] = []
var recovery := 0.0  ## le héros ne peut pas agir tant que > 0
var roll_time := 0.0
var roll_wait := 0.0
var guard_time := 0.0
var hit_flash := 0.0  ## > 0 juste après un coup porté au monstre (pour l'affichage)
var hurt_flash := 0.0  ## > 0 juste après un coup reçu
var messages: PackedStringArray = []
var _bleed_left := 0.0  ## dégâts de saignement qui restent à faire
var _bleed_time := 0.0
var _base: Dictionary
var _equipment: Array
var _rng: RandomNumberGenerator


## `equipment` : objets forgés portés (ils s'usent directement).
func _init(
	base_stats: Dictionary, equipment: Array, hp: int, monster_data: Dictionary,
	rng: RandomNumberGenerator, weapon_spells: Array = []
) -> void:
	_base = base_stats
	_equipment = equipment
	_rng = rng
	hero_hp = hp
	monster = monster_data
	monster_hp = int(monster.hp)
	spells = weapon_spells
	for spell in spells:
		cooldowns.append(0.0)
	_set_state(MonsterState.IDLE, _idle_duration())
	_say("%s apparaît !" % monster.name)


## Stats de base + celles des objets portés pas brisés (la Résistance ne s'additionne pas),
## + effets « stat » et bonus de panoplie.
static func total_stats(base: Dictionary, equipment: Array) -> Dictionary:
	var total := base.duplicate()
	for item: Dictionary in equipment:
		if is_broken(item):
			continue
		for stat: String in item.stats:
			if stat != "durability":
				total[stat] = total.get(stat, 0) + item.stats[stat]
	var extra := Gear.bonus_stats(equipment)
	for stat: String in extra:
		total[stat] = total.get(stat, 0) + extra[stat]
	return total


static func is_broken(item: Dictionary) -> bool:
	return item.has("durability_left") and item.durability_left <= 0


func hero_stats() -> Dictionary:
	return total_stats(_base, _equipment)


func is_over() -> bool:
	return hero_hp <= 0 or monster_hp <= 0


func hero_won() -> bool:
	return monster_hp <= 0


func is_rolling() -> bool:
	return roll_time > 0.0


## Le monstre encaisse plus (ouvert après une esquive, ou étourdi).
func is_open() -> bool:
	return monster_state in [MonsterState.OPEN, MonsterState.STUNNED]


func can_act() -> bool:
	return not is_over() and recovery <= 0.0 and not is_rolling()


func can_roll() -> bool:
	return not is_over() and roll_wait <= 0.0


func can_cast(slot: int) -> bool:
	return slot < spells.size() and cooldowns[slot] <= 0.0 and can_act()


## Équipement changé en plein combat (arme échangée, sac ouvert).
## Si l'arme a changé (autres sorts), on perd un instant et ses sorts se chargent.
func set_gear(equipment: Array, weapon_spells: Array) -> void:
	_equipment = equipment
	if weapon_spells == spells:
		return
	spells = weapon_spells
	cooldowns.clear()
	for spell in spells:
		cooldowns.append(SWAP_SPELL_DELAY)
	recovery = maxf(recovery, SWAP_RECOVERY)


func update(delta: float) -> void:
	if is_over():
		return
	recovery = maxf(0.0, recovery - delta)
	roll_time = maxf(0.0, roll_time - delta)
	roll_wait = maxf(0.0, roll_wait - delta)
	guard_time = maxf(0.0, guard_time - delta)
	hit_flash = maxf(0.0, hit_flash - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)
	for i in cooldowns.size():
		cooldowns[i] = maxf(0.0, cooldowns[i] - delta)
	_update_bleed(delta)
	state_time -= delta
	if state_time <= 0.0 and not is_over():
		_next_monster_state()


func attack() -> void:
	if not can_act():
		return
	var damage := _hit(1.0)
	_say("Tu frappes : %d dégâts." % damage)
	recovery = RECOVERY_PER_SPEED / _speed(hero_stats().attack_speed)


func roll() -> void:
	if not can_roll():
		return
	roll_time = ROLL_TIME
	roll_wait = ROLL_TIME + ROLL_COOLDOWN


func cast(slot: int) -> void:
	if not can_cast(slot):
		return
	var spell: Dictionary = spells[slot]
	cooldowns[slot] = float(spell.cooldown)
	recovery = SPELL_RECOVERY
	match spell.type:
		"strike":
			_say("%s : %d dégâts." % [spell.name, _hit(float(spell.power))])
		"stun":
			var damage := _hit(float(spell.power))
			if not is_over():
				_set_state(MonsterState.STUNNED, float(spell.duration))
			_say("%s : %d dégâts, %s est étourdi." % [spell.name, damage, monster.name])
		"guard":
			guard_time = float(spell.duration)
			_say("%s : tu pares les coups." % spell.name)
		"bleed":
			_bleed_left += hero_stats().attack * float(spell.power)
			_bleed_time = float(spell.duration)
			_wear("weapon")
			_say("%s : %s saigne." % [spell.name, monster.name])


func _next_monster_state() -> void:
	match monster_state:
		MonsterState.IDLE:
			var windup := maxf(WINDUP_MIN, WINDUP_PER_SPEED / _speed(monster.attack_speed))
			_set_state(MonsterState.WINDUP, windup)
		MonsterState.WINDUP:
			_monster_strikes()
		_:
			_set_state(MonsterState.IDLE, _idle_duration())


func _monster_strikes() -> void:
	if is_rolling():
		_say("Esquivé ! %s est ouvert." % monster.name)
		_set_state(MonsterState.OPEN, OPEN_TIME)
		return
	if guard_time > 0.0:
		_say("Paré ! %s est ouvert." % monster.name)
		_set_state(MonsterState.OPEN, OPEN_TIME)
		return
	var damage := _damage(monster.attack, hero_stats().defense)
	hero_hp = maxi(0, hero_hp - damage)
	hurt_flash = 0.25
	_say("%s te frappe : %d dégâts." % [monster.name, damage])
	var thorns: int = Gear.proc_totals(_equipment).get("thorns", 0)
	if thorns > 0:
		var back := maxi(1, roundi(damage * thorns / 100.0))
		_say("Épines : %d dégâts renvoyés." % back)
		_hurt_monster(back)
	_wear("armor")
	if hero_hp <= 0:
		_say("Tu es à terre...")
	_set_state(MonsterState.IDLE, _idle_duration())


## Coup porté au monstre (x `power`, x1,5 s'il est ouvert) ; use l'arme.
func _hit(power: float) -> int:
	var procs := Gear.proc_totals(_equipment)
	var damage := _damage(hero_stats().attack * power, monster.defense)
	if is_open():
		damage = roundi(damage * OPEN_BONUS)
	if procs.get("crit", 0) > 0 and _rng.randf() * 100.0 < procs.crit:
		damage *= 2
		_say("Coup critique !")
	_hurt_monster(damage)
	if procs.get("lifesteal", 0) > 0:
		var max_hp := int(hero_stats().hp)
		hero_hp = mini(max_hp, hero_hp + maxi(1, roundi(damage * procs.lifesteal / 100.0)))
	if procs.get("fire", 0) > 0 and not is_over():
		_bleed_left += hero_stats().attack * procs.fire / 100.0
		_bleed_time = maxf(_bleed_time, FIRE_TIME)
	hit_flash = 0.15
	_wear("weapon")
	return damage


func _hurt_monster(damage: int) -> void:
	monster_hp = maxi(0, monster_hp - damage)
	if monster_hp == 0:
		_say("%s est vaincu !" % monster.name)


func _update_bleed(delta: float) -> void:
	if _bleed_time <= 0.0:
		return
	var step := minf(delta, _bleed_time)
	var amount := _bleed_left * step / _bleed_time
	_bleed_left -= amount
	_bleed_time -= step
	# Les PV sont entiers : on retire les dégâts accumulés quand ils font au moins 1.
	var whole := int(_bleed_left + amount) - int(_bleed_left)
	if whole > 0:
		_hurt_monster(whole)


func _set_state(state: MonsterState, duration: float) -> void:
	monster_state = state
	state_time = duration
	state_duration = duration


func _idle_duration() -> float:
	return IDLE_PER_SPEED / _speed(monster.attack_speed) * _rng.randf_range(0.7, 1.3)


func _damage(attack_stat: float, defense_stat: float) -> int:
	var raw := attack_stat - defense_stat * DEFENSE_FACTOR
	return maxi(1, roundi(raw * _rng.randf_range(1.0 - VARIANCE, 1.0 + VARIANCE)))


func _wear(item_type: String) -> void:
	var sturdy: int = Gear.proc_totals(_equipment).get("sturdy", 0)
	for item: Dictionary in _equipment:
		if item.get("type") == item_type and item.has("durability_left") and not is_broken(item):
			if sturdy > 0 and _rng.randf() * 100.0 < sturdy:
				continue  # effet Solide : pas d'usure cette fois
			item.durability_left -= 1
			if is_broken(item):
				_say("%s se brise !" % item.name)


func _speed(value: float) -> float:
	return maxf(value, MIN_SPEED)


func _say(text: String) -> void:
	messages.append(text)
