extends Node
## Original effects and stereo room tones are synthesized offline. At runtime,
## load each sample only on first use and crossfade between adjacent regions.
const BEDS := {
	"Crypts":"crypt", "Flooded Cistern":"cistern", "Drowned Mire":"mire",
	"Fungal Caverns":"fungal", "Hollow Mines":"mine", "Frozen Halls":"icehall",
	"Sand Labyrinth":"maze", "Clockwork Forge":"forge", "Burning Deep":"deep",
	"Lowtown":"village"
}
const AMBIENT_EVENTS := {
	"crypt":["bone","door"], "cistern":["splash","stone"], "mire":["splash","rat"],
	"fungal":["spider","splash"], "mine":["wood","stone"], "icehall":["ice","wraith"],
	"maze":["bone","secret"], "forge":["metal","ignite"], "deep":["fire","husk"],
	"village":["door","bell"]
}
const EFFECTS := [
	"sidestep","page","tower0","tower1","tower2","tuned","impact",
	"briar","peal","moths","glass","lance","hook","gale","well",
	"watch","starfall","clock","blight","tithe","brand","thread","eclipse",
	"click","harrow","swim","dive","draw","arc","carapace","collapse",
	"hover","select","step","step1","step2","step3","jump","land","splash","drink",
	"level","loot","bell","wood","stone","metal","blood","bone","door","secret","chest",
	"shatter","ice","ignite","parry","spikes","trap","guard","hit","hurt","swing",
	"sword","axe","dagger","mace","staff","bow","cast","bolt","fire","frost","thunder",
	"heal","drain","shadow","roar","flesh","rat","skeleton","goblin","troll","imp",
	"spider","wraith","king","husk"
]

var pref
var song := AudioStreamPlayer.new()
var samples := {}
var sfx: Array[AudioStreamPlayer] = []
var spatial: Array[AudioStreamPlayer3D] = []
var _beds: Array[AudioStreamPlayer] = []
var _mix := [0.0,0.0]
var _active := 0
var _current := ""
var _event := 0.0
var _step := 0
var _rng := RandomNumberGenerator.new()
var _next := 0
var _local := 0

func _ready():
	_rng.randomize()
	add_child(song)
	for i in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		sfx.append(p)
	for i in 12:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 3.8
		p.max_distance = 28.0
		p.max_db = 0
		p.attenuation_filter_cutoff_hz = 4700
		p.attenuation_filter_db = -10
		add_child(p)
		spatial.append(p)
	for i in 2:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_beds.append(p)

func score(dungeon):
	if not dungeon:
		_current = ""
		for bed in _beds:
			bed.stop()
		_mix = [0.0,0.0]
		for player in spatial:
			player.stop()
	song.stream = preload("res://assets/depths.ogg") if dungeon else preload("res://assets/caerholt.ogg")
	song.stream.loop = true
	volume()
	song.play()
	if dungeon:
		# Preload attack samples together during floor setup, never in the hit loop.
		for id in EFFECTS: _clip(id)

func ambient(region: String) -> void:
	var track: String = BEDS.get(region,"crypt")
	if track == _current:
		return
	_current = track
	_active = 1-_active
	var bed := _beds[_active]
	var stream: AudioStreamWAV = load("res://assets/sound/bed_"+track+".wav")
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
	bed.stream = stream
	_mix[_active] = 0.0
	bed.volume_db = -80
	bed.play(_rng.randf_range(0,8))
	_event = _rng.randf_range(6,11)

func volume():
	song.volume_db = _db(pref.o.music*0.008)
	for i in _beds.size():
		_beds[i].volume_db = _db(pref.o.get("ambience",65)*0.0068*_mix[i])

func _db(linear: float) -> float:
	return linear_to_db(maxf(0.00001,linear))

func _process(dt: float):
	if _current.is_empty():
		return
	for i in 2:
		var target := 1.0 if i==_active else 0.0
		if _mix[i]!=target:
			_mix[i] = move_toward(_mix[i],target,dt*0.72)
			_beds[i].volume_db = _db(pref.o.get("ambience",65)*0.0068*_mix[i])
			if _mix[i]==0.0:
				_beds[i].stop()
	_event -= dt
	if _event <= 0:
		_event = _rng.randf_range(10,22)
		var camera := get_viewport().get_camera_3d()
		if camera and pref.o.get("ambience",65)>0:
			var direction := Vector3.RIGHT.rotated(Vector3.UP,_rng.randf()*TAU)
			var origin := camera.global_position + direction*_rng.randf_range(6,13)
			var cue: String = AMBIENT_EVENTS[_current][_rng.randi()%2]
			play_at(cue,origin,0.18,true)

func _clip(id: String) -> AudioStream:
	if id=="step":
		_step = (_step+_rng.randi_range(1,3))%4
		if _step: id += str(_step)
	if id in ["crystalspider","spider","scarab"]: id="carapace"
	if not id in EFFECTS:
		id = "roar"
	if not samples.has(id):
		samples[id] = load("res://assets/sound/"+id+".wav")
	return samples[id]

func play(id,vol=1.0):
	if not id:
		return
	var loudness: float = pref.o.ui if id in ["hover","select"] else pref.o.sounds
	if loudness*vol<=0:
		return
	var p := sfx[_next]
	_next = (_next+1)%sfx.size()
	p.stream = _clip(id)
	p.volume_db = _db(loudness*vol*0.006)
	p.pitch_scale = 1.0 if id in ["level","select","hover","bell"] else _rng.randf_range(0.93,1.07)
	p.play()

func play_at(id: String, origin: Vector3, vol:=1.0, environmental:=false):
	var loudness: float = pref.o.get("ambience",65) if environmental else pref.o.sounds
	if loudness*vol<=0:
		return
	var p := spatial[_local]
	_local = (_local+1)%spatial.size()
	p.global_position = origin
	p.stream = _clip(id)
	p.volume_db = _db(loudness*vol*0.0063)
	p.pitch_scale = _rng.randf_range(0.94,1.06)
	p.play()
