extends RefCounted

enum Zone { HEAD, TORSO, ARM, LEG }

const LABELS := ["Bosh", "Tana", "Qo‘l", "Oyoq"]


static func damage(weapon: Dictionary, hit_zone: Zone) -> int:
	match hit_zone:
		Zone.HEAD: return weapon["head"]
		Zone.ARM: return roundi(weapon["damage"] * 0.78)
		Zone.LEG: return roundi(weapon["damage"] * 0.63)
	return weapon["damage"]


## Share of a hit the armour takes: the vest covers torso and arms, the helmet the head, legs are
## never covered. Weapons with "armor_pierce" (snipers, heavy pistols) ignore part of it.
const VEST_SHARE := 0.45
const HELMET_SHARE := 0.40


## Damage the armour soaks up from `damage` (never more than the `points` it has left).
static func absorbed(damage: int, hit_zone: Zone, weapon: Dictionary, points: int) -> int:
	if points <= 0 or damage <= 0 or hit_zone == Zone.LEG:
		return 0
	var share := HELMET_SHARE if hit_zone == Zone.HEAD else VEST_SHARE
	share *= 1.0 - float(weapon.get("armor_pierce", 0.0))
	return mini(points, roundi(damage * share))
