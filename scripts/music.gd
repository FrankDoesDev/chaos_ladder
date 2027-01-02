extends Node
## Plays the soundtrack. It asks the game every moment what should be heard, and fades there.
## A song is two layers in step: "calm" always sounds, "fight" joins when there is a reason to.
## The songs are written in music/compose.py.

const Mix := preload("res://scripts/mix.gd")
const SONGS := {
	title = ["title_calm", "title_fight"], climb_1 = ["climb_1_calm", "climb_1_fight"], climb_2 = ["climb_2_calm", "climb_2_fight"],
	boss = ["boss"], fallen = ["fallen"],
}
const OFF := -60.0
const PAUSED := 900.0     # behind a menu during a climb the highs are cut
const OPEN := 20000.0

var game
var song := ""            # what should be heard
var fierce := false       # with the fight layer?
var loud := 0.0           # the fight layer now, 0 to 1
var muffle: AudioEffectLowPassFilter
var players := {}         # song: AudioStreamPlayer, only those that sound
var silent := DisplayServer.get_name() == "headless"

static func make_buses() -> void:
	for bus in ["Music", "Effects"]:
		if AudioServer.get_bus_index(bus) >= 0: continue
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	var at := AudioServer.get_bus_index("Music")
	if AudioServer.get_bus_effect_count(at) == 0:
		var f := AudioEffectLowPassFilter.new()
		f.cutoff_hz = OPEN
		AudioServer.add_bus_effect(at, f)

func _ready() -> void:
	muffle = AudioServer.get_bus_effect(AudioServer.get_bus_index("Music"), 0)

func choose() -> void:
	## Which song belongs to this moment.
	fierce = false
	if game.mode in game.MENUS:
		song = "title"
		fierce = game.mode != "hub"
	elif game.mode == "dead": song = "fallen"
	else:
		var fight: bool = game.room != null
		song = "climb_1" if game.floor_number % 2 else "climb_2"
		if fight and game.room.kind == "boss": song = "boss"
		fierce = fight

func start(id: String) -> void:
	var p := AudioStreamPlayer.new()
	p.bus = "Music"
	var both := AudioStreamSynchronized.new()
	both.stream_count = SONGS[id].size()
	for i in SONGS[id].size():
		var s: AudioStreamOggVorbis = load("res://assets/music/%s.ogg" % SONGS[id][i])
		s.loop = id != "fallen"
		both.set_sync_stream(i, s)
		both.set_sync_stream_volume(i, 0.0 if i == 0 or fierce else OFF)
	loud = 1.0 if fierce else 0.0
	p.stream = both
	p.volume_db = OFF if players else linear_to_db(maxf(Mix.MUSIC.get(id, 1.0), 0.001))  # the first song starts at once
	add_child(p)
	p.play()
	players[id] = p

func _process(dt: float) -> void:
	choose()
	if silent: return
	dt /= maxf(Engine.time_scale, 0.01)  # slow motion must not slow the fades
	if not players.has(song): start(song)
	for id in players.keys():
		var p: AudioStreamPlayer = players[id]
		var own: float = maxf(Mix.MUSIC.get(id, 1.0), 0.001)
		var level := db_to_linear(p.volume_db) / own
		level = move_toward(level, 1.0 if id == song else 0.0, dt / (0.35 if song in ["boss", "fallen"] else 1.2))
		p.volume_db = linear_to_db(maxf(level, 0.001) * own)
		if level <= 0.001 and id != song:
			p.queue_free()
			players.erase(id)
	loud = move_toward(loud, 1.0 if fierce else 0.0, dt / (0.25 if fierce else 2.5))
	var now: AudioStreamPlayer = players[song]
	if SONGS[song].size() > 1: now.stream.set_sync_stream_volume(1, linear_to_db(maxf(loud, 0.001)))
	var goal := PAUSED if game.mode in ["sheet", "forge", "boon"] else OPEN
	muffle.cutoff_hz = lerpf(muffle.cutoff_hz, goal, minf(1.0, dt * 7.0))
