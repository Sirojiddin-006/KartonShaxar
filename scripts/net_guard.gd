extends RefCounted
## Server-side checks on what clients claim (net.gd calls these; it does not run on clients).
## A client still moves its own actor and aims its own shots, but the server now:
## - accepts a position only if the actor could have walked there (speed budget, no wall between,
##   no long flights) and otherwise puts it back with s_place;
## - keeps ammo and reload itself: a shot needs a round in the server's magazine and no reload;
## - limits fire rate (a bucket per weapon interval), RPC rate and unanswered connections;
## - counts suspicion and disconnects a peer that keeps sending impossible data.
## An honest player behind ~150 ms of lag with jitter is never corrected (tests/net_smoke.gd).

const Workshop := preload("res://scripts/workshop.gd")

## Horizontal speed allowed (sprint 8.35 m/s plus slack) and how much unused distance carries over
## (lag spikes deliver a second of movement at once).
const MOVE_SPEED := 9.6
const MOVE_CARRY := 2.0
const MOVE_SLACK := 2.0
## Height above the last floor and time off the floor before a position counts as flying.
const MAX_RISE := 1.7
const MAX_AIR := 2.2
## Longest step that may cut a corner (a sprint covers ~0.3 m between two samples).
const CORNER_STEP := 1.5
## Centre line of the body for the wall test (on the capsule's axis standing and crouched).
const BODY_LINE := 0.55
## After a correction, positions still in flight from the client are dropped quietly for a moment.
const SETTLE_TIME := 0.8
## Shots: tokens refill at 1 / interval, a few may arrive at once after jitter.
const FIRE_BURST := 3.0
const MELEE_GAP := 0.28
## Server reload is a little shorter than the client's so a lagging honest reload is never refused.
const RELOAD_SHARE := 0.8
## RPC rates per peer: reliable requests and the unreliable state stream (LAN sends 60/s).
const CALL_RATE := 30.0
const CALL_BURST := 60.0
const STATE_RATE := 75.0
const STATE_BURST := 150.0
## Connections that have not said hello yet (the hello timeout drops them after 10 s).
const MAX_PENDING := 16
## Suspicion: each refused claim adds to it, it fades by one point every FADE seconds.
const KICK_AT := 8.0
const FADE := 6.0

var net
## peer id -> per-peer state (see `state_for`).
var peers: Dictionary = {}
var kicked := 0


func _init(owner) -> void:
	net = owner


func state_for(id: int) -> Dictionary:
	if not peers.has(id):
		peers[id] = {"gone": false, "calls": CALL_BURST, "states": STATE_BURST, "suspicion": 0.0, "pos": Vector3.INF,
			"floor_y": 0.0, "air": 0.0, "budget": 0.0, "stamp": 0.0, "placed": -1, "settle_until": 0.0,
			"fire": {}, "melee_at": -10.0, "reload_until": 0.0, "reload_weapon": -1}
	return peers[id]


## A new actor (join, new map): the movement check starts again from where the server put it.
func restart_move(id: int) -> void:
	state_for(id)["pos"] = Vector3.INF
	state_for(id)["fire"].clear()
	state_for(id)["reload_until"] = 0.0
	state_for(id)["reload_weapon"] = -1


func forget(id: int) -> void:
	peers.erase(id)


## A new connection: refuse it when too many are still waiting for their hello.
func admit_connection() -> bool:
	return net.greeting.size() < MAX_PENDING


func step(delta: float) -> void:
	for id in peers:
		var state: Dictionary = peers[id]
		state["calls"] = minf(state["calls"] + CALL_RATE * delta, CALL_BURST)
		state["states"] = minf(state["states"] + STATE_RATE * delta, STATE_BURST)
		state["suspicion"] = maxf(state["suspicion"] - delta / FADE, 0.0)
		if state["reload_until"] > 0.0 and net.server_clock >= state["reload_until"]:
			finish_reload(id, state)


## One reliable request from `id`; false (and the peer is dropped) when it floods.
func allow_call(id: int) -> bool:
	var state := state_for(id)
	if state["gone"]:
		return false
	state["calls"] -= 1.0
	if state["calls"] < 0.0:
		kick(id, "juda ko‘p so‘rov")
		return false
	return true


func allow_state(id: int) -> bool:
	var state := state_for(id)
	if state["gone"]:
		return false
	state["states"] -= 1.0
	if state["states"] < 0.0:
		kick(id, "juda ko‘p holat paketi")
		return false
	return true


func suspect(id: int, amount: float, reason: String) -> void:
	var state := state_for(id)
	state["suspicion"] += amount
	var info: Dictionary = net.humans.get(id, {})
	print("Shubhali: %s · %s (%.1f/%.0f)" % [info.get("name", str(id)), reason, state["suspicion"], KICK_AT])
	if state["suspicion"] >= KICK_AT:
		kick(id, reason)


## Drops a peer once (it stays marked until it is gone, so its remaining packets are ignored).
func kick(id: int, reason: String) -> void:
	var state := state_for(id)
	if state["gone"]:
		return
	state["gone"] = true
	var info: Dictionary = net.humans.get(id, {})
	var address := ""
	if net.peer != null and net.peer_open(id):
		address = net.peer.get_peer_address(id)
	print("Chiqarib yuborildi: %s %s · %s" % [info.get("name", str(id)), address, reason])
	kicked += 1
	net.reject(id, "Server sizni chiqarib yubordi: noto‘g‘ri o‘yin ma’lumotlari (%s)." % reason)


# ---- movement ---------------------------------------------------------------------------------

## Should the server take `where` as the actor's new position? On a refusal the client is put
## back where it last was allowed to be.
func check_move(id: int, actor, where: Vector3, crouched: bool) -> bool:
	var state := state_for(id)
	var now: float = net.server_clock
	if state["placed"] != actor.placed or state["pos"] == Vector3.INF:
		# The server itself put the actor somewhere (join, round start, comeback): start from there.
		trust(state, actor, actor.position, now)
		state["placed"] = actor.placed
		state["settle_until"] = now + SETTLE_TIME
	var from: Vector3 = state["pos"]
	var elapsed: float = clampf(now - float(state["stamp"]), 0.0, 1.0)
	state["stamp"] = now
	state["budget"] = minf(float(state["budget"]) + elapsed * MOVE_SPEED, MOVE_SPEED * MOVE_CARRY)
	var flat := Vector2(where.x - from.x, where.z - from.z).length()
	var problem := ""
	if flat > float(state["budget"]) + MOVE_SLACK:
		problem = "juda tez yoki teleport (%.1f m)" % flat
	elif blocked(actor, from, where):
		problem = "devordan o‘tish"
	else:
		var floor_y := floor_height(actor, where)
		if floor_y > -INF:
			state["floor_y"] = floor_y
			state["air"] = 0.0
		else:
			state["air"] = float(state["air"]) + elapsed
		if where.y - float(state["floor_y"]) > MAX_RISE and floor_y == -INF:
			problem = "juda baland sakrash"
		elif float(state["air"]) > MAX_AIR:
			problem = "havoda uchish"
	if problem.is_empty():
		state["budget"] = maxf(float(state["budget"]) - flat, 0.0)
		state["pos"] = where
		return true
	state["air"] = 0.0
	if now < float(state["settle_until"]):
		# Old positions still arriving after a correction: drop them without blame.
		return false
	state["settle_until"] = now + SETTLE_TIME
	net.rpc_id(id, "s_place", from, actor.rotation.y)
	actor.position = from
	actor.velocity = Vector3.ZERO
	suspect(id, 1.0, problem)
	return false


func trust(state: Dictionary, actor, where: Vector3, now: float) -> void:
	state["pos"] = where
	state["stamp"] = now
	state["budget"] = MOVE_SPEED * MOVE_CARRY
	state["air"] = 0.0
	state["floor_y"] = where.y


## A push from a grenade or a hit: the actor may cover more ground for a moment.
func pushed(id: int, push: Vector3) -> void:
	var state := state_for(id)
	state["budget"] = float(state["budget"]) + Vector2(push.x, push.z).length()


## Is there world geometry between two positions along the body's centre line? A short step that
## cuts a corner (samples come 30 times a second) is fine when either L-shaped way round is open.
func blocked(actor, from: Vector3, to: Vector3) -> bool:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	if flat < 0.05:
		return false
	var lift := Vector3.UP * BODY_LINE
	if clear(actor, from + lift, to + lift):
		return false
	if flat > CORNER_STEP:
		return true
	for corner in [Vector3(to.x, to.y, from.z), Vector3(from.x, to.y, to.z)]:
		if clear(actor, from + lift, corner + lift) and clear(actor, corner + lift, to + lift):
			return false
	return true


func clear(actor, from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	query.hit_back_faces = false
	return actor.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Height of the floor under `where` (world or cardboard cover), -INF when there is none close below.
func floor_height(actor, where: Vector3) -> float:
	var query := PhysicsRayQueryParameters3D.create(where + Vector3.UP * 0.4, where + Vector3.DOWN * 0.45, 1 | 8)
	var hit: Dictionary = actor.get_world_3d().direct_space_state.intersect_ray(query)
	return float(hit["position"].y) if not hit.is_empty() else -INF


# ---- weapons --------------------------------------------------------------------------------

## The server's magazine for `index` (a fresh one when the actor never had it: bought or carried).
func magazine(actor, index: int) -> Dictionary:
	if not actor.magazines.has(index):
		var item: Dictionary = Workshop.STOCK[index]
		actor.magazines[index] = {"loaded": item["capacity"], "reserve": item["reserve"]}
	return actor.magazines[index]


## The client says it holds `weapon` and is reloading (`client_reload` seconds left): start the
## server's own reload when it makes sense; switching weapons cancels it.
func note_weapon(id: int, actor, weapon: int, client_reload: float) -> void:
	var state := state_for(id)
	if state["reload_weapon"] >= 0 and state["reload_weapon"] != weapon:
		state["reload_until"] = 0.0
		state["reload_weapon"] = -1
	if weapon == Workshop.KNIFE_INDEX or Workshop.is_utility(weapon):
		return
	var mag := magazine(actor, weapon)
	actor.ammo = mag
	var item: Dictionary = Workshop.STOCK[weapon]
	if client_reload > 0.0 and state["reload_weapon"] < 0 and mag["loaded"] < item["capacity"] and mag["reserve"] > 0:
		state["reload_weapon"] = weapon
		state["reload_until"] = net.server_clock + float(item["reload"]) * RELOAD_SHARE


func finish_reload(id: int, state: Dictionary) -> void:
	var actor = net.human_of(id)
	var weapon: int = state["reload_weapon"]
	state["reload_until"] = 0.0
	state["reload_weapon"] = -1
	if actor == null or weapon < 0:
		return
	var mag := magazine(actor, weapon)
	var amount := mini(int(Workshop.STOCK[weapon]["capacity"]) - int(mag["loaded"]), int(mag["reserve"]))
	mag["loaded"] += amount
	mag["reserve"] -= amount


## A shot request: true when the weapon is ready (rate, reload, a round in the magazine); the round
## is taken. A refused shot puts the client's ammo back in step with the server.
func take_shot(id: int, actor, index: int) -> bool:
	var state := state_for(id)
	var item: Dictionary = Workshop.STOCK[index]
	var interval: float = maxf(float(item["interval"]), 0.03)
	var now: float = net.server_clock
	var bucket: Dictionary = state["fire"].get(index, {"tokens": FIRE_BURST, "stamp": now})
	bucket["tokens"] = minf(float(bucket["tokens"]) + (now - float(bucket["stamp"])) / interval, FIRE_BURST)
	bucket["stamp"] = now
	state["fire"][index] = bucket
	if float(bucket["tokens"]) < 1.0:
		suspect(id, 0.5, "otish tezligi")
		return false
	if state["reload_weapon"] == index:
		# Fired during its own reload: the client's reload is shorter than the server's would allow.
		resync(actor, index)
		suspect(id, 0.5, "qayta o‘qlashda otish")
		return false
	var mag := magazine(actor, index)
	if int(mag["loaded"]) <= 0:
		resync(actor, index)
		suspect(id, 1.0, "bo‘sh magazin")
		return false
	bucket["tokens"] = float(bucket["tokens"]) - 1.0
	mag["loaded"] = int(mag["loaded"]) - 1
	return true


func take_melee(id: int) -> bool:
	var state := state_for(id)
	if net.server_clock - float(state["melee_at"]) < MELEE_GAP:
		return false
	state["melee_at"] = net.server_clock
	return true


## Sends the server's magazine for `index` to the client (s_loadout with equip forces it).
func resync(actor, index: int) -> void:
	net.send_loadout(actor, "", index)
