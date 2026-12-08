extends RefCounted
## What one team knows: enemy sightings shared after a short callout delay, heard noises and
## where teammates went down. Bots read it to decide where to look, trade or rotate.

const CALLOUT_DELAY := 0.6
const SIGHTING_LIFE := 9.0
const NOISE_LIFE := 5.0
const DEATH_LIFE := 6.0
const HEARING := 34.0

var team := 0
var clock := 0.0
var sightings: Dictionary = {}
var noises: Array[Dictionary] = []
var deaths: Array[Dictionary] = []
var site_heat := {"A": 0.0, "B": 0.0}


func _init(team_index: int) -> void:
	team = team_index


func reset() -> void:
	sightings.clear()
	noises.clear()
	deaths.clear()


func tick(delta: float) -> void:
	clock += delta
	for key in sightings.keys():
		if clock - sightings[key]["time"] > SIGHTING_LIFE:
			sightings.erase(key)
	noises = noises.filter(func(noise: Dictionary) -> bool: return clock - noise["time"] < NOISE_LIFE)
	deaths = deaths.filter(func(death: Dictionary) -> bool: return clock - death["time"] < DEATH_LIFE)


## A knocked-out enemy is no longer a threat: drop its sighting at once.
func forget(enemy) -> void:
	sightings.erase(enemy.get_instance_id())


func report(enemy, site_name: String = "") -> void:
	var key: int = enemy.get_instance_id()
	var known: Dictionary = sightings.get(key, {})
	sightings[key] = {"position": enemy.position, "time": clock,
		"shared": known.get("shared", clock + CALLOUT_DELAY), "velocity": enemy.velocity}
	if not site_name.is_empty():
		site_heat[site_name] = site_heat.get(site_name, 0.0) + 1.0


func hear(point: Vector3, kind: String, loudness: float) -> void:
	for noise in noises:
		if noise["kind"] == kind and Vector3(noise["position"]).distance_to(point) < 2.5:
			noise["time"] = clock
			noise["loudness"] = maxf(noise["loudness"], loudness)
			return
	noises.append({"position": point, "kind": kind, "loudness": loudness, "time": clock})


func teammate_down(point: Vector3, killer_position: Vector3) -> void:
	deaths.append({"position": point, "killer": killer_position, "time": clock})


## Enemy positions this team has been told about (callouts arrive after CALLOUT_DELAY).
func known_enemies() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for key in sightings:
		var sighting: Dictionary = sightings[key]
		if clock >= sighting["shared"]:
			result.append(sighting["position"])
	return result


func enemies_near(point: Vector3, radius: float) -> int:
	var count := 0
	for position in known_enemies():
		if position.distance_to(point) < radius:
			count += 1
	return count


## Loudest recent noise this listener could hear, or an empty dictionary.
func noise_for(listener: Vector3) -> Dictionary:
	var best := {}
	var best_score := 0.0
	for noise in noises:
		var distance := listener.distance_to(noise["position"])
		var reach: float = HEARING * noise["loudness"]
		if distance > reach:
			continue
		var score: float = (1.0 - distance / reach) * (1.0 - (clock - noise["time"]) / NOISE_LIFE)
		if score > best_score:
			best = noise
			best_score = score
	return best


func recent_death_near(point: Vector3, radius: float) -> Dictionary:
	for death in deaths:
		if clock - death["time"] < 3.5 and Vector3(death["position"]).distance_to(point) < radius:
			return death
	return {}
