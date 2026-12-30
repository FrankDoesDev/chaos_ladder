extends RefCounted
## Choices about the machine, not about a climb: shared by all save files.

const Save := preload("res://scripts/save.gd")
const Music := preload("res://scripts/music.gd")

var sensitivity := 1.0
var stick_speed := 1.0
var sound := 1.0     # everything but the music
var music := 0.6
var full_screen := false
var ask_from := 2     # rarity from which salvaging asks first. 5: never

func _init() -> void:
	var saved = Save.read(Save.settings_file())
	if saved is Dictionary:
		sensitivity = clampf(float(saved.get("sensitivity", 1.0)), 0.2, 3.0)
		stick_speed = clampf(float(saved.get("stick_speed", 1.0)), 0.2, 3.0)
		sound = clampf(float(saved.get("sound", 1.0)), 0.0, 1.0)
		music = clampf(float(saved.get("music", 0.6)), 0.0, 1.0)
		full_screen = bool(saved.get("full_screen", false))
		ask_from = clampi(int(saved.get("ask_from", 2)), 0, 5)
	apply()

func change(what: String, to) -> void:
	set(what, to)
	apply()
	write()

func apply() -> void:
	Music.make_buses()
	for row in [["Effects", sound], ["Music", music]]:
		var bus := AudioServer.get_bus_index(row[0])
		AudioServer.set_bus_mute(bus, row[1] < 0.01)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(row[1], 0.01)))
	if DisplayServer.get_name() == "headless": return
	var now := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	if now != full_screen: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full_screen else DisplayServer.WINDOW_MODE_WINDOWED)

func write() -> void:
	Save.put(Save.settings_file(), {sensitivity = sensitivity, stick_speed = stick_speed, sound = sound, music = music, full_screen = full_screen, ask_from = ask_from})
