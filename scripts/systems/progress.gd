class_name Progress
extends RefCounted
## Niveaux et XP d'une « piste » de data/progression.json (héros ou forgeron).
## XP pour passer du niveau N au suivant = xp_base × xp_growth^(N - 1).


static func xp_needed(track: Dictionary, level: int) -> int:
	return roundi(float(track.xp_base) * pow(float(track.xp_growth), level - 1))


## Ajoute `amount` d'XP. Renvoie [niveau, XP dans ce niveau] (XP à 0 au niveau maximum).
static func add(track: Dictionary, level: int, xp: int, amount: int) -> Array[int]:
	xp += amount
	while level < int(track.max_level) and xp >= xp_needed(track, level):
		xp -= xp_needed(track, level)
		level += 1
	if level >= int(track.max_level):
		xp = 0
	return [level, xp]
