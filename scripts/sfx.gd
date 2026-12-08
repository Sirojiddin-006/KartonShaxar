extends Node
## Procedural sound library and players. Every sound is synthesised once at startup from a layered
## recipe (tone sweep + filtered noise + crackle + droplet blips), so the project ships no audio files.
## Sounds with a world position play through a pool of AudioStreamPlayer3D voices; the listener's
## own sounds use a flat player.

const RATE := 22050
## Voice pools per category; steps never steal a voice that is still playing.
const POOLS := {"Qurol": 8, "SFX": 10}
const MIN_GAP_MSEC := 45
## Longer per-key gaps: shotgun pellets landing together make one sound, not eight.
const KEY_GAPS := {"hit": 90, "armor": 90, "helmet": 90, "splash": 90, "pierce": 70, "step": 60}
## Audio buses created at startup (all feed Master, which has a soft limiter and the flash muffle).
const BUSES := ["Qurol", "SFX", "UI"]
const MUFFLE_MIN_HZ := 520.0
const MUFFLE_OPEN_HZ := 20000.0

## Recipe keys: dur, tone [f0, f1, amp, decay], noise [cut0, cut1, amp, decay, highpass],
## crackle [density, amp], blips [count, f_low, f_high, amp], pump [count, gap], attack,
## level (peak after the soft clip, 0..1), bus (default SFX).
## Tuned for comfort in Demo 0.9: no bright hiss above ~4 kHz on repeated sounds, no piercing tones.
const RECIPES := {
	# Water shots: a pump thump plus a pressurised hiss. Heavier guns thump lower and longer.
	"pulse": {"dur": 0.15, "tone": [170.0, 70.0, 0.7, 18.0], "noise": [3400.0, 1100.0, 0.55, 20.0, 220.0], "blips": [1, 700.0, 1000.0, 0.08], "level": 0.6, "bus": "Qurol"},
	"pulse_fast": {"dur": 0.09, "tone": [210.0, 110.0, 0.6, 30.0], "noise": [3200.0, 1400.0, 0.45, 32.0, 260.0], "level": 0.46, "bus": "Qurol"},
	"pulse_heavy": {"dur": 0.24, "tone": [120.0, 45.0, 0.9, 12.0], "noise": [2600.0, 600.0, 0.6, 12.0, 120.0], "blips": [2, 500.0, 900.0, 0.1], "level": 0.75, "bus": "Qurol"},
	"rifle": {"dur": 0.16, "tone": [190.0, 75.0, 0.75, 17.0], "noise": [3800.0, 1200.0, 0.55, 18.0, 240.0], "crackle": [0.003, 0.12], "level": 0.6, "bus": "Qurol"},
	"knife": {"dur": 0.14, "noise": [1800.0, 3200.0, 0.5, 18.0, 500.0], "tone": [130.0, 60.0, 0.35, 22.0], "level": 0.45, "bus": "Qurol"},
	"hit": {"dur": 0.1, "tone": [380.0, 240.0, 0.35, 34.0], "noise": [1800.0, 700.0, 0.5, 34.0, 160.0], "level": 0.42},
	# Armour soaking a hit: a dull thud on the cardboard vest, a hollow knock on the helmet box.
	"armor": {"dur": 0.13, "tone": [150.0, 85.0, 0.65, 26.0], "noise": [900.0, 380.0, 0.45, 30.0, 80.0], "crackle": [0.006, 0.22], "level": 0.46},
	"helmet": {"dur": 0.16, "tone": [330.0, 250.0, 0.55, 20.0], "noise": [1500.0, 650.0, 0.4, 26.0, 200.0], "crackle": [0.004, 0.2], "level": 0.46},
	"splash": {"dur": 0.18, "noise": [2200.0, 700.0, 0.5, 20.0, 300.0], "blips": [2, 600.0, 1400.0, 0.12], "level": 0.32},
	"pierce": {"dur": 0.18, "noise": [1500.0, 800.0, 0.5, 16.0, 200.0], "crackle": [0.012, 0.35], "tone": [95.0, 70.0, 0.3, 16.0], "level": 0.45},
	"reload": {"dur": 0.45, "noise": [1300.0, 2400.0, 0.4, 6.0, 250.0], "pump": [2, 0.2], "tone": [150.0, 110.0, 0.4, 10.0], "level": 0.42},
	"step": {"dur": 0.08, "tone": [85.0, 55.0, 0.7, 42.0], "noise": [700.0, 350.0, 0.35, 48.0, 50.0], "level": 0.3},
	"fold": {"dur": 0.4, "noise": [900.0, 1300.0, 0.4, 6.0, 120.0], "crackle": [0.008, 0.35], "tone": [110.0, 180.0, 0.3, 6.0], "level": 0.5},
	"grenade": {"dur": 0.75, "tone": [90.0, 30.0, 1.0, 5.0], "noise": [2000.0, 300.0, 0.8, 6.0, 40.0], "level": 0.85},
	"smoke": {"dur": 0.6, "noise": [1700.0, 700.0, 0.5, 5.0, 150.0], "attack": 0.05, "level": 0.4},
	"flash": {"dur": 0.4, "tone": [150.0, 60.0, 0.7, 9.0], "noise": [2400.0, 500.0, 0.6, 9.0, 80.0], "level": 0.65},
	"decoy": {"dur": 0.15, "tone": [420.0, 300.0, 0.3, 18.0], "noise": [2200.0, 1000.0, 0.4, 20.0, 300.0], "level": 0.35},
	"plant": {"dur": 0.45, "tone": [260.0, 620.0, 0.5, 4.0], "noise": [1200.0, 1800.0, 0.2, 7.0, 250.0], "level": 0.5},
	"beep": {"dur": 0.07, "tone": [760.0, 700.0, 0.5, 34.0], "level": 0.28},
	"seal": {"dur": 0.6, "tone": [620.0, 170.0, 0.55, 5.0], "noise": [1800.0, 400.0, 0.4, 6.0, 150.0], "level": 0.55},
	"win": {"dur": 0.9, "chord": [[523.0, 0.0], [659.0, 0.12], [784.0, 0.24], [1046.0, 0.4]], "level": 0.45, "bus": "UI"},
	"lose": {"dur": 0.9, "chord": [[392.0, 0.0], [330.0, 0.16], [262.0, 0.34]], "level": 0.45, "bus": "UI"},
}

var sounds: Dictionary = {}
var flats: Dictionary = {}
var pools: Dictionary = {}
var next_voice: Dictionary = {}
var last_played: Dictionary = {}
var enabled := true
var muffle: AudioEffectLowPassFilter


func _ready() -> void:
	enabled = DisplayServer.get_name() != "headless"
	setup_buses()
	for bus in BUSES:
		var flat := AudioStreamPlayer.new()
		flat.max_polyphony = 6
		flat.volume_db = -8.0
		flat.bus = bus
		add_child(flat)
		flats[bus] = flat
	for bus in POOLS:
		var pool: Array[AudioStreamPlayer3D] = []
		for index in range(POOLS[bus]):
			var voice := AudioStreamPlayer3D.new()
			voice.unit_size = 7.0
			voice.max_distance = 70.0
			voice.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
			voice.volume_db = -4.0
			voice.panning_strength = 1.0
			voice.bus = bus
			add_child(voice)
			pool.append(voice)
		pools[bus] = pool
		next_voice[bus] = 0
	if not enabled:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 4111
	for key in RECIPES:
		sounds[key] = render(RECIPES[key], rng)


## Creates the category buses once, a soft limiter and a (normally open) low-pass on Master.
static func setup_buses() -> void:
	for bus in BUSES:
		if AudioServer.get_bus_index(bus) >= 0:
			continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, "Master")
	if AudioServer.get_bus_effect_count(0) == 0:
		var limiter := AudioEffectHardLimiter.new()
		limiter.ceiling_db = -1.0
		limiter.pre_gain_db = 0.0
		AudioServer.add_bus_effect(0, limiter)
		var low := AudioEffectLowPassFilter.new()
		low.cutoff_hz = MUFFLE_OPEN_HZ
		AudioServer.add_bus_effect(0, low)


## Volume 0..100 for a bus ("Master" or one of BUSES).
static func set_volume(bus: String, percent: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index < 0:
		return
	AudioServer.set_bus_mute(index, percent <= 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(percent, 1) / 100.0))


## Flashed players hear the world through a low-pass for a moment (amount 0..1), never a ring.
func set_muffle(amount: float) -> void:
	if AudioServer.get_bus_effect_count(0) < 2:
		return
	var low := AudioServer.get_bus_effect(0, 1) as AudioEffectLowPassFilter
	var target := lerpf(MUFFLE_OPEN_HZ, MUFFLE_MIN_HZ, clampf(amount, 0.0, 1.0))
	if absf(low.cutoff_hz - target) > 20.0:
		low.cutoff_hz = target


## Play near `point` (3D), or flat when no point is given or it is the listener's own position.
func play(key: String, point: Variant = null, listener := Vector3.INF, volume_db := 0.0) -> void:
	if not enabled or not sounds.has(key):
		return
	var now := Time.get_ticks_msec()
	var spot_key := key if point == null else "%s:%d:%d" % [key, int(point.x / 3.0), int(point.z / 3.0)]
	if now - int(last_played.get(spot_key, -1000)) < int(KEY_GAPS.get(key, MIN_GAP_MSEC)):
		return
	last_played[spot_key] = now
	var bus: String = RECIPES[key].get("bus", "SFX")
	var pitch := randf_range(0.95, 1.05)
	if point == null or bus == "UI" or (listener != Vector3.INF and listener.distance_to(point) < 1.6):
		var flat: AudioStreamPlayer = flats[bus]
		flat.stream = sounds[key]
		flat.pitch_scale = pitch
		flat.volume_db = -8.0 + volume_db
		flat.play()
		return
	var voice := pick_voice(bus if pools.has(bus) else "SFX", key == "step")
	if voice == null:
		return
	voice.stream = sounds[key]
	voice.global_position = point
	voice.pitch_scale = pitch
	voice.volume_db = -4.0 + volume_db
	voice.play()


## Next voice of the pool; low-priority sounds only take a free one.
func pick_voice(bus: String, low_priority: bool) -> AudioStreamPlayer3D:
	var pool: Array[AudioStreamPlayer3D] = pools[bus]
	if low_priority:
		for voice in pool:
			if not voice.playing:
				return voice
		return null
	var voice := pool[next_voice[bus]]
	next_voice[bus] = (next_voice[bus] + 1) % pool.size()
	return voice


static func render(recipe: Dictionary, rng: RandomNumberGenerator) -> AudioStreamWAV:
	var duration: float = recipe["dur"]
	var count := int(RATE * duration)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var attack: float = recipe.get("attack", 0.004)
	if recipe.has("tone"):
		var tone: Array = recipe["tone"]
		var phase := 0.0
		for index in range(count):
			var t := float(index) / RATE
			var progress := float(index) / count
			phase += TAU * lerpf(tone[0], tone[1], sqrt(progress)) / RATE
			samples[index] += sin(phase) * tone[2] * exp(-t * tone[3])
	if recipe.has("noise"):
		var noise: Array = recipe["noise"]
		var low := 0.0
		var high_state := 0.0
		var high_alpha := 1.0 - exp(-TAU * float(noise[4]) / RATE)
		for index in range(count):
			var t := float(index) / RATE
			var progress := float(index) / count
			var cutoff := lerpf(noise[0], noise[1], progress)
			low += (1.0 - exp(-TAU * cutoff / RATE)) * (rng.randf_range(-1.0, 1.0) - low)
			high_state += high_alpha * (low - high_state)
			samples[index] += (low - high_state) * 2.2 * noise[2] * exp(-t * noise[3])
	if recipe.has("crackle"):
		var crackle: Array = recipe["crackle"]
		var ring := 0.0
		for index in range(count):
			if rng.randf() < crackle[0]:
				ring = rng.randf_range(-1.0, 1.0)
			ring *= 0.86
			samples[index] += ring * crackle[1] * (1.0 - float(index) / count)
	if recipe.has("blips"):
		var blips: Array = recipe["blips"]
		for blip in range(int(blips[0])):
			var start := int(rng.randf_range(0.0, 0.6) * count)
			var frequency := rng.randf_range(blips[1], blips[2])
			var length := int(RATE * 0.05)
			for index in range(length):
				if start + index >= count:
					break
				var t := float(index) / RATE
				var bend := frequency * (1.0 + t * 8.0)
				samples[start + index] += sin(TAU * bend * t) * blips[3] * exp(-t * 70.0)
	if recipe.has("pump"):
		var pump: Array = recipe["pump"]
		for stroke in range(int(pump[0])):
			var start := int((0.05 + stroke * pump[1]) * RATE)
			for index in range(int(RATE * 0.03)):
				if start + index < count:
					samples[start + index] += rng.randf_range(-1.0, 1.0) * 0.6 * exp(-index / 120.0)
	if recipe.has("chord"):
		for note: Array in recipe["chord"]:
			var start := int(float(note[1]) * RATE)
			for index in range(start, count):
				var t := float(index - start) / RATE
				samples[index] += (sin(TAU * note[0] * t) + 0.3 * sin(TAU * note[0] * 2.0 * t)) * 0.25 * exp(-t * 3.5)
	# Normalise, then a tanh soft clip that lands peaks on the recipe's level without harsh clipping.
	var peak := 0.0001
	for value in samples:
		peak = maxf(peak, absf(value))
	var level: float = recipe.get("level", 0.6)
	var drive := 1.4
	var data := PackedByteArray()
	data.resize(count * 2)
	for index in range(count):
		var t := float(index) / RATE
		var fade := minf(t / attack, 1.0) * minf(float(count - index) / (RATE * 0.012), 1.0)
		var shaped := tanh(samples[index] / peak * drive) / tanh(drive) * level
		data.encode_s16(index * 2, int(clampf(shaped * fade, -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	return stream
