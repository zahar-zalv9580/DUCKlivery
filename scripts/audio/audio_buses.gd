class_name AudioBuses
extends RefCounted

## Архітектура шин: Master ← Music, SFX ← (Player, Duck, Environment), UI.
## UI іде напряму в Master, щоб клацання меню лишались чутними, навіть коли SFX вимкнено.
## Шини створюються кодом на старті (окремий Audio Bus Layout .tres не потрібен).

const BUSES := [
	["Music", "Master"],
	["SFX", "Master"],
	["Player", "SFX"],
	["Duck", "SFX"],
	["Environment", "SFX"],
	["UI", "Master"],
]

## ключ налаштувань → шина
const KEY_TO_BUS := {
	"master_volume": "Master",
	"music_volume": "Music",
	"sfx_volume": "SFX",
	"duck_volume": "Duck",
	"player_volume": "Player",
	"environment_volume": "Environment",
	"ui_volume": "UI",
}

const MUFFLE_FREE_HZ := 20500.0
const MUFFLE_MIN_HZ := 1500.0


static func ensure() -> void:
	for entry in BUSES:
		var bus_name := str(entry[0])
		var index := AudioServer.get_bus_index(bus_name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, str(entry[1]))
	# лімітер на Master: різкі збіги звуків не дають кліпінгу
	var master := AudioServer.get_bus_index("Master")
	if AudioServer.get_bus_effect_count(master) == 0:
		var limiter := AudioEffectLimiter.new()
		limiter.ceiling_db = -1.0
		limiter.threshold_db = -4.0
		AudioServer.add_bus_effect(master, limiter)
	# «приглушене місто»: low-pass на Environment, вимкнений за замовчуванням
	var environment := AudioServer.get_bus_index("Environment")
	if AudioServer.get_bus_effect_count(environment) == 0:
		var low_pass := AudioEffectLowPassFilter.new()
		low_pass.cutoff_hz = MUFFLE_FREE_HZ
		AudioServer.add_bus_effect(environment, low_pass)
		AudioServer.set_bus_effect_enabled(environment, 0, false)


static func apply_all() -> void:
	for key in KEY_TO_BUS:
		apply_key(key)
	apply_mute()


static func apply_key(key: String) -> void:
	if not KEY_TO_BUS.has(key):
		return
	var index := AudioServer.get_bus_index(str(KEY_TO_BUS[key]))
	if index < 0:
		return
	var linear := clampf(float(GameSettings.get_value(key)), 0.0, 1.0)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
	if key == "master_volume":
		apply_mute()
	else:
		AudioServer.set_bus_mute(index, linear <= 0.001)


## Mute / Unmute всього звуку (окремо від гучності)
static func apply_mute() -> void:
	var master := AudioServer.get_bus_index("Master")
	var volume := float(GameSettings.get_value("master_volume"))
	AudioServer.set_bus_mute(master, bool(GameSettings.get_value("mute_all")) or volume <= 0.001)


## 0 = звичайно, 1 = сильно приглушене (дощ, закриті вікна)
static func set_muffle(amount: float) -> void:
	var index := AudioServer.get_bus_index("Environment")
	if index < 0 or AudioServer.get_bus_effect_count(index) == 0:
		return
	var effect := AudioServer.get_bus_effect(index, 0) as AudioEffectLowPassFilter
	amount = clampf(amount, 0.0, 1.0)
	AudioServer.set_bus_effect_enabled(index, 0, amount > 0.01)
	effect.cutoff_hz = lerpf(MUFFLE_FREE_HZ, MUFFLE_MIN_HZ, amount)
