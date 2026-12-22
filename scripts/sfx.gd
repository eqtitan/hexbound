extends Node
## Sound effects and the background sounds of each place. Files live in res://sfx/ and are
## mixed by tools/make_sfx.py.
## Usage anywhere:  Sfx.play("cast")            on the witch or in a menu
##                  Sfx.play_at("slam", pos)    out in the world, fades with distance
##                  Sfx.ambience("frost")       wind, water and fire of a place

## Sounds with several takes; a different one plays each time.
const TAKES := {"cast": 3, "burst": 3, "hit": 3, "arc": 3, "dodge": 3, "hurt": 3, "imp_attack": 3, "imp_die": 3,
	"coin": 3, "step_stone": 5, "step_grass": 5, "step_snow": 5}
const VOICES := 14
const VOICES_3D := 14
## The same sound never starts twice within this many seconds (a nova that hits eight imps).
const GAP := 0.045
const AMBIENCE_DB := -4.0

var _streams := {}
var _flat: Array[AudioStreamPlayer] = []
var _world: Array[AudioStreamPlayer3D] = []
var _next := 0
var _next_3d := 0
var _last := {}   # sound -> [time it last started, take]
var _beds: Array[AudioStreamPlayer] = []
var _bed := 0
var place := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_flat.append(p)
	for i in VOICES_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"SFX"
		p.unit_size = 9.0
		p.max_distance = 55.0
		p.max_db = 2.0
		p.panning_strength = 0.8
		p.attenuation_filter_cutoff_hz = 9000.0
		add_child(p)
		_world.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		p.volume_db = -80.0
		add_child(p)
		_beds.append(p)


func has(sound: String) -> bool:
	return ResourceLoader.exists("res://sfx/%s.ogg" % (sound + "_1" if TAKES.has(sound) else sound))


func _stream(file: String) -> AudioStream:
	if not _streams.has(file):
		var path := "res://sfx/%s.ogg" % file
		_streams[file] = load(path) if ResourceLoader.exists(path) else null
	return _streams[file]


## Loads the sounds of a fight up front, so the first spell does not stutter.
func prepare(sounds: Array) -> void:
	for s in sounds:
		for i in int(TAKES.get(s, 1)):
			_stream("%s_%d" % [s, i + 1] if TAKES.has(s) else s)


## Picks the take to play, or null when this sound has only just started.
func _pick(sound: String) -> AudioStream:
	var now := Time.get_ticks_msec() / 1000.0
	var last: Array = _last.get(sound, [-1.0, 0])
	if now - float(last[0]) < GAP:
		return null
	var take := 0
	var file := sound
	if TAKES.has(sound):
		var n: int = TAKES[sound]
		take = (int(last[1]) + 1 + randi() % (n - 1)) % n # never the same take twice in a row
		file = "%s_%d" % [sound, take + 1]
	_last[sound] = [now, take]
	return _stream(file)


func play(sound: String, pitch_jitter := 0.05, volume_db := 0.0) -> void:
	var s := _pick(sound)
	if s == null:
		return
	var p := _flat[_next]
	_next = (_next + 1) % _flat.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()


func play_at(sound: String, at: Vector3, pitch_jitter := 0.07, volume_db := 0.0) -> void:
	var s := _pick(sound)
	if s == null:
		return
	var p := _world[_next_3d]
	_next_3d = (_next_3d + 1) % _world.size()
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.global_position = at
	p.play()


## Crossfades to the background sounds of a place ("" for silence).
func ambience(where: String) -> void:
	if where == place:
		return
	place = where
	var old := _beds[_bed]
	_bed = 1 - _bed
	var new := _beds[_bed]
	var tw := create_tween().set_parallel(true)
	tw.tween_property(old, "volume_db", -80.0, 1.5)
	var s := _stream("amb_" + where) if where != "" else null
	if s:
		if s is AudioStreamOggVorbis:
			s.loop = true
		new.stream = s
		new.volume_db = -40.0
		new.play()
		tw.tween_property(new, "volume_db", AMBIENCE_DB, 1.5)
	tw.chain().tween_callback(func():
		if old.volume_db <= -79.0:
			old.stop())
