extends RefCounted

const STARTING_TOKENS := 13
const FIRST_UTILITY := 15
const KNIFE_INDEX := 19
const SEAL_KIT_COST := 3
## Pickup index of a dropped seal kit (not a STOCK item).
const SEAL_KIT_INDEX := -2
## Armour (not STOCK items; the online buy request uses these indices). Points are how much damage
## the piece can still soak up; combat.gd decides the share of a hit it takes.
const VEST_INDEX := -3
const HELMET_INDEX := -4
const VEST_COST := 3
const HELMET_COST := 3
const VEST_POINTS := 50
const HELMET_POINTS := 30
const CATEGORY_NAMES := ["Pistoletlar", "Tezotar va drobovik", "Miltiq va snayper", "Uloqtiriladigan"]
const CATEGORY_SIZE := 5
const SHOP_ACTIONS := ["shop_one", "shop_two", "shop_three", "shop_four", "shop_five"]
const CATEGORY_ACTIONS := ["shop_six", "shop_seven", "shop_eight", "shop_nine"]
const STOCK := [
	{"title": "Oddiy impuls", "speed": 68.0, "pressure": 38.0, "force": 1.0, "drop_size": 0.065,
		"type": "Yengil pistolet", "cost": 0, "damage": 25, "head": 84, "interval": 0.30,
		"range": 42.0, "color": Color("#50e0d1"), "sound": "pulse", "kick": 0.021, "spread": 0.008,
		"capacity": 12, "reserve": 36, "reload": 1.1, "semi": true, "model": preload("res://assets/weapons/oddiy_impuls.glb")},
	{"title": "Yelpin P-9", "speed": 64.0, "pressure": 30.0, "force": 0.8, "drop_size": 0.060,
		"type": "Ixcham pistolet", "cost": 2, "damage": 21, "head": 72, "interval": 0.22,
		"range": 31.0, "color": Color("#a5ebb4"), "sound": "pulse_fast", "kick": 0.015, "spread": 0.009,
		"capacity": 9, "reserve": 36, "reload": 0.85, "semi": true, "model": preload("res://assets/weapons/yelpin_p9.glb")},
	{"title": "Chiziq P-18", "speed": 66.0, "pressure": 34.0, "force": 0.9, "drop_size": 0.062,
		"type": "Katta magazinli pistolet", "cost": 3, "damage": 22, "head": 75, "interval": 0.24,
		"range": 35.0, "color": Color("#86b1f4"), "sound": "pulse", "kick": 0.020, "spread": 0.012,
		"capacity": 18, "reserve": 54, "reload": 1.35, "semi": true, "model": preload("res://assets/weapons/chiziq_p18.glb")},
	{"title": "Tasma P-6", "speed": 82.0, "pressure": 55.0, "force": 1.4, "drop_size": 0.070,
		"type": "Aniq pistolet", "armor_pierce": 0.2, "cost": 3, "damage": 34, "head": 88, "interval": 0.43,
		"range": 44.0, "color": Color("#efaa67"), "sound": "pulse_heavy", "kick": 0.039, "spread": 0.005,
		"capacity": 6, "reserve": 24, "reload": 1.30, "semi": true, "model": preload("res://assets/weapons/tasma_p6.glb")},
	{"title": "Og‘ir impuls", "speed": 74.0, "pressure": 62.0, "force": 1.8, "drop_size": 0.085,
		"type": "Og‘ir pistolet", "armor_pierce": 0.3, "cost": 4, "damage": 42, "head": 90, "interval": 0.61,
		"range": 48.0, "color": Color("#f7889a"), "sound": "pulse_heavy", "kick": 0.056, "spread": 0.009,
		"capacity": 7, "reserve": 21, "reload": 1.4, "semi": true, "model": preload("res://assets/weapons/ogir_impuls.glb")},
	{"title": "Tez impuls", "speed": 58.0, "pressure": 24.0, "force": 0.7, "drop_size": 0.055,
		"type": "Ixcham tezotar", "cost": 3, "damage": 18, "head": 80, "interval": 0.095,
		"range": 25.0, "color": Color("#ffba67"), "sound": "pulse_fast", "kick": 0.019, "spread": 0.019,
		"capacity": 24, "reserve": 72, "reload": 1.3, "model": preload("res://assets/weapons/tez_impuls.glb")},
	{"title": "Qirra M-25", "speed": 62.0, "pressure": 30.0, "force": 0.9, "drop_size": 0.060,
		"type": "Yengil tezotar", "cost": 4, "damage": 23, "head": 88, "interval": 0.108,
		"range": 36.0, "color": Color("#d2adf6"), "sound": "pulse_fast", "kick": 0.025, "spread": 0.014,
		"capacity": 25, "reserve": 75, "reload": 1.45, "model": preload("res://assets/weapons/qirra_m25.glb")},
	{"title": "Yelvizak M-32", "speed": 56.0, "pressure": 22.0, "force": 0.7, "drop_size": 0.055,
		"type": "Shiddatli tezotar", "cost": 5, "damage": 17, "head": 68, "interval": 0.082,
		"range": 29.0, "color": Color("#6fdcdf"), "sound": "pulse_fast", "kick": 0.016, "spread": 0.023,
		"capacity": 32, "reserve": 64, "reload": 1.50, "model": preload("res://assets/weapons/yelvizak_m32.glb")},
	{"title": "Bukik S-12", "speed": 44.0, "pressure": 16.0, "force": 1.6, "drop_size": 0.075,
		"type": "Drobovik", "cost": 4, "damage": 14, "head": 22, "interval": 0.78,
		"range": 15.0, "color": Color("#e88761"), "sound": "pulse_heavy", "kick": 0.073, "spread": 0.081,
		"capacity": 5, "reserve": 15, "reload": 1.85, "semi": true, "drops": 7, "model": preload("res://assets/weapons/bukik_s12.glb")},
	{"title": "Juft S-2", "speed": 48.0, "pressure": 18.0, "force": 1.8, "drop_size": 0.080,
		"type": "Ikki impulsli drobovik", "cost": 5, "damage": 17, "head": 26, "interval": 0.43,
		"range": 18.0, "color": Color("#e1c18b"), "sound": "pulse_heavy", "kick": 0.077, "spread": 0.068,
		"capacity": 2, "reserve": 14, "reload": 1.44, "semi": true, "drops": 6, "model": preload("res://assets/weapons/juft_s2.glb")},
	{"title": "Karton karabin", "speed": 86.0, "pressure": 58.0, "force": 1.2, "drop_size": 0.065,
		"type": "Avtomat miltiq", "cost": 5, "damage": 28, "head": 105, "interval": 0.145,
		"range": 47.0, "color": Color("#97aff7"), "sound": "rifle", "kick": 0.036, "spread": 0.016,
		"capacity": 20, "reserve": 60, "reload": 1.45, "model": preload("res://assets/weapons/karton_karabin.glb")},
	{"title": "Qatlam R-30", "speed": 90.0, "pressure": 72.0, "force": 1.5, "drop_size": 0.072,
		"type": "Og‘ir avtomat miltiq", "cost": 6, "damage": 34, "head": 112, "interval": 0.185,
		"range": 56.0, "color": Color("#f4b077"), "sound": "rifle", "kick": 0.055, "spread": 0.018,
		"capacity": 30, "reserve": 60, "reload": 1.85, "aim_fov": 46.0, "scope": true, "model": preload("res://assets/weapons/qatlam_r30.glb")},
	{"title": "Sarhad R-24", "speed": 100.0, "pressure": 80.0, "force": 1.4, "drop_size": 0.068,
		"type": "Yakka otar miltiq", "cost": 6, "damage": 38, "head": 102, "interval": 0.34,
		"range": 59.0, "color": Color("#adbbec"), "sound": "rifle", "kick": 0.041, "spread": 0.008,
		"capacity": 24, "reserve": 48, "reload": 1.60, "semi": true, "aim_fov": 48.0, "scope": true,
		"model": preload("res://assets/weapons/sarhad_r24.glb")},
	{"title": "Nishon L-10", "speed": 125.0, "pressure": 110.0, "force": 2.2, "drop_size": 0.075,
		"type": "Yengil snayper", "armor_pierce": 0.5, "cost": 7, "damage": 74, "head": 125, "interval": 0.86,
		"range": 64.0, "color": Color("#cee58a"), "sound": "pulse_heavy", "kick": 0.078, "spread": 0.004,
		"capacity": 10, "reserve": 20, "reload": 2.05, "semi": true, "aim_fov": 38.0, "scope": true,
		"model": preload("res://assets/weapons/nishon_l10.glb")},
	{"title": "Ufq L-5", "speed": 140.0, "pressure": 150.0, "force": 3.0, "drop_size": 0.085,
		"type": "Og‘ir snayper", "armor_pierce": 0.6, "cost": 8, "damage": 90, "head": 145, "interval": 1.18,
		"range": 76.0, "color": Color("#e6afc3"), "sound": "pulse_heavy", "kick": 0.095, "spread": 0.003,
		"capacity": 5, "reserve": 15, "reload": 2.35, "semi": true, "aim_fov": 30.0, "scope": true,
		"model": preload("res://assets/weapons/ufq_l5.glb")},
	{"title": "Karton granata", "type": "Granata", "cost": 2, "effect": "grenade", "color": Color("#ed9069"),
		"detail": "Yaqin atrofdagi raqiblarga masofaga qarab zarar yetkazadi.",
		"model": preload("res://assets/weapons/karton_granata.glb")},
	{"title": "Tutun qutisi", "type": "Tutun", "cost": 2, "effect": "smoke", "color": Color("#8eb2aa"),
		"detail": "Tutun ko‘rish yo‘lini vaqtincha to‘sadi.",
		"model": preload("res://assets/weapons/tutun_qutisi.glb")},
	{"title": "Yorug‘ chaqnash", "type": "Chaqnash", "cost": 2, "effect": "flash", "color": Color("#f2d67d"),
		"detail": "Chaqnashga qarab turgan raqiblarning ko‘rishini vaqtincha buzadi.",
		"model": preload("res://assets/weapons/yorug_chiroq.glb")},
	{"title": "Rangli sachratgich", "type": "Aldamchi", "cost": 1, "effect": "decoy", "color": Color("#ff4fd8"),
		"detail": "Qurol ovozi bilan zararsiz rangli tomchilar sochib, raqibni chalg‘itadi.",
		"model": preload("res://assets/weapons/rangli_sachratgich.glb")},
]
const KNIFE := {"title": "Buklama pichoq", "damage": 29, "head": 40, "range": 1.8,
	"interval": 0.58, "sound": "knife", "melee": true, "model": preload("res://assets/weapons/buklama_pichoq.glb")}

enum Slot {PISTOL, PRIMARY, KNIFE}
const SLOT_ACTIONS := ["slot_pistol", "slot_primary", "slot_knife"]

var tokens := STARTING_TOKENS
## "Muhr kaliti": defenders in the core mode seal twice as fast with it (game.buy_seal_kit).
var seal_kit := false
## "Karton jilet" (torso and arms) and "Karton dubulg‘a" (head): points left, 0 = none.
var vest := 0
var helmet := 0
var equipped := 0
var slots := [0, -1, KNIFE_INDEX]
var last_firearm := 0
var utilities: Array[int] = []
var purchased_utilities: Array[int] = []


static func has_scope(index: int) -> bool:
	return index >= 0 and index < STOCK.size() and STOCK[index].get("scope", false)


static func is_utility(index: int) -> bool:
	return index >= FIRST_UTILITY and index < KNIFE_INDEX


static func slot_for(index: int) -> int:
	if index == KNIFE_INDEX:
		return Slot.KNIFE
	return Slot.PISTOL if index < CATEGORY_SIZE else Slot.PRIMARY


static func item_at(index: int) -> Dictionary:
	return KNIFE if index == KNIFE_INDEX else STOCK[index]


static func category_count(category: int) -> int:
	return mini(CATEGORY_SIZE, STOCK.size() - category * CATEGORY_SIZE)


func owns(index: int) -> bool:
	return index in utilities if is_utility(index) else index in slots


func select_item(index: int) -> String:
	if index < 0 or index >= STOCK.size():
		return ""
	var item: Dictionary = STOCK[index]
	if index in purchased_utilities and not owns(index):
		return "Bu jihoz ushbu raundda ishlatilgan."
	if not owns(index):
		if tokens < item["cost"]:
			return "Jeton yetmaydi: %d kerak, %d bor." % [item["cost"], tokens]
		tokens -= item["cost"]
		if is_utility(index):
			utilities.append(index)
			purchased_utilities.append(index)
	if is_utility(index):
		equipped = index
	else:
		var slot := slot_for(index)
		slots[slot] = index
		equip_slot(slot)
	return "%s jihozlandi." % item["title"]


func buy_seal_kit() -> String:
	if seal_kit:
		return "Muhr kaliti allaqachon bor."
	if tokens < SEAL_KIT_COST:
		return "Jeton yetmaydi: %d kerak, %d bor." % [SEAL_KIT_COST, tokens]
	tokens -= SEAL_KIT_COST
	seal_kit = true
	return "Muhr kaliti olindi."


## Price of a new piece, or of repairing a worn one: the missing share of the full price (at least 1).
func armor_cost(is_vest: bool) -> int:
	var cost := VEST_COST if is_vest else HELMET_COST
	var full := VEST_POINTS if is_vest else HELMET_POINTS
	var points := vest if is_vest else helmet
	if points <= 0:
		return cost
	return clampi(ceili(float(cost) * (full - points) / full), 1, cost)


## Buying a piece you already wear repairs it to full for the missing share of its price.
func buy_vest() -> String:
	return buy_armor(true)


func buy_helmet() -> String:
	return buy_armor(false)


func buy_armor(is_vest: bool) -> String:
	var title := "Karton jilet" if is_vest else "Karton dubulg‘a"
	var cost := armor_cost(is_vest)
	var full := VEST_POINTS if is_vest else HELMET_POINTS
	var points := vest if is_vest else helmet
	if points >= full:
		return "%s butun, almashtirish shart emas." % title
	if tokens < cost:
		return "Jeton yetmaydi: %d kerak, %d bor." % [cost, tokens]
	tokens -= cost
	if is_vest:
		vest = full
	else:
		helmet = full
	return "%s %s." % [title, "tuzatildi" if points > 0 else "olindi"]


## What a survivor takes into the next round: its guns, unused utilities, armour as it is now and
## the seal kit, with `budget` tokens. Ammunition is refilled by the caller (fresh magazines).
func carried(budget: int):
	var next = get_script().new()
	next.tokens = budget
	next.slots = slots.duplicate()
	if next.slots[Slot.PISTOL] < 0:
		next.slots[Slot.PISTOL] = 0
	next.slots[Slot.KNIFE] = KNIFE_INDEX
	next.utilities = utilities.duplicate()
	next.vest = vest
	next.helmet = helmet
	next.seal_kit = seal_kit
	next.equipped = -1
	next.equip_slot(Slot.PRIMARY if next.slots[Slot.PRIMARY] >= 0 else Slot.PISTOL)
	return next


func equip_slot(slot: int) -> bool:
	var item: int = slots[slot]
	if item < 0 or item == equipped:
		return false
	equipped = item
	if slot != Slot.KNIFE:
		last_firearm = item
	return true


func switch_weapon() -> bool:
	if equipped == KNIFE_INDEX or is_utility(equipped):
		return equip_slot(slot_for(last_firearm))
	return equip_slot(Slot.PRIMARY if slot_for(equipped) == Slot.PISTOL else Slot.PISTOL)


func cycle_utility() -> bool:
	if utilities.is_empty():
		return false
	var next := utilities[(utilities.find(equipped) + 1) % utilities.size()]
	if next == equipped:
		return false
	equipped = next
	return true


func consume_utility() -> bool:
	if not is_utility(equipped) or equipped not in utilities:
		return false
	utilities.erase(equipped)
	equip_slot(slot_for(last_firearm))
	return true


func active_item() -> Dictionary:
	return item_at(equipped)
