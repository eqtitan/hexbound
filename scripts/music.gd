extends Node
## Background music with crossfades. Usage anywhere: Music.play("ember")
## Tracks are looping OGG files in res://music/, made by tools/musicgen.py.

const FADE := 1.2
var current := ""
var _players: Array[AudioStreamPlayer] = []
var _active := 0
var _cache := {}
var _duck: Tween
var _duck_fx: AudioEffectAmplify


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"Music"
		p.volume_db = -80.0
		add_child(p)
		_players.append(p)


func _stream(track: String) -> AudioStream:
	if not _cache.has(track):
		var s: AudioStream = load("res://music/%s.ogg" % track)
		if s is AudioStreamOggVorbis:
			s.loop = true
		_cache[track] = s
	return _cache[track]


## Crossfade to a track ("" fades to silence). Same track: keep playing.
func play(track: String) -> void:
	if track == current:
		return
	current = track
	var old := _players[_active]
	_active = 1 - _active
	var new := _players[_active]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(old, "volume_db", -80.0, FADE).set_trans(Tween.TRANS_SINE)
	if track != "":
		new.stream = _stream(track)
		new.volume_db = -40.0
		new.play()
		tw.tween_property(new, "volume_db", -6.0, FADE).set_trans(Tween.TRANS_SINE)
	tw.chain().tween_callback(func():
		if old.volume_db <= -79.0:
			old.stop())


## Lowers the music for a moment so that a big sound comes through.
func duck(seconds: float, db := -9.0) -> void:
	if _duck and _duck.is_valid():
		_duck.kill()
	var bus := AudioServer.get_bus_index("Music")
	if bus < 0:
		return
	if _duck_fx == null:
		_duck_fx = AudioEffectAmplify.new()
		AudioServer.add_bus_effect(bus, _duck_fx)
	_duck = create_tween()
	_duck.tween_property(_duck_fx, "volume_db", db, 0.12)
	_duck.tween_interval(seconds)
	_duck.tween_property(_duck_fx, "volume_db", 0.0, 0.9)


func is_playing_track(track: String) -> bool:
	return current == track and _players[_active].playing
