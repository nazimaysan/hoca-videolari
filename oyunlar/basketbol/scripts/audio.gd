extends Node
## Autoload "Audio": small pool of one-shot players plus the crowd loop.

const FILES := {
	"bounce_1": "bounce_1.ogg", "bounce_2": "bounce_2.ogg", "bounce_3": "bounce_3.ogg",
	"rim_1": "rim_1.ogg", "rim_2": "rim_2.ogg",
	"swish_1": "swish_1.ogg", "swish_2": "swish_2.ogg",
	"squeak_1": "squeak_1.ogg", "squeak_2": "squeak_2.ogg",
	"whistle": "whistle.ogg", "buzzer": "buzzer.ogg",
	"cheer": "cheer.ogg", "applause": "applause.ogg", "coin": "coin.ogg",
	"huss_huss": "huss_huss.ogg",
	"green": "green.wav", "tick": "tick.wav", "click": "click.wav", "miss": "miss.wav",
}

var muted := false
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _crowd: AudioStreamPlayer

func _ready() -> void:
	for k in FILES:
		_streams[k] = load("res://assets/audio/" + FILES[k])
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)
	_crowd = AudioStreamPlayer.new()
	var loop: AudioStreamOggVorbis = load("res://assets/audio/crowd_loop.ogg")
	loop.loop = true
	_crowd.stream = loop
	_crowd.volume_db = -16.0
	add_child(_crowd)

func start_crowd() -> void:
	if not muted and not _crowd.playing:
		_crowd.play()

func set_muted(m: bool) -> void:
	muted = m
	if m:
		_crowd.stop()
		for p in _pool:
			p.stop()
	else:
		_crowd.play()

func play(key: String, db := 0.0, pitch_jitter := 0.04) -> void:
	if muted or not _streams.has(key):
		return
	var p: AudioStreamPlayer = null
	for c in _pool:
		if not c.playing:
			p = c
			break
	if p == null:
		p = _pool[0]
	p.stream = _streams[key]
	p.volume_db = db
	p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	p.play()
