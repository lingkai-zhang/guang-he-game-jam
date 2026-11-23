class_name Sfx
extends Node

# 程序化音效: 直接合成 16-bit PCM 到 AudioStreamWAV, 无需外部音频资源。
# 对标网页版 WebAudio 的 blip/melody。静音切换 master 音量。
var muted := false
var _players: Array[AudioStreamPlayer] = []
var _cache := {}
const SR := 22050

func _ready() -> void:
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_players.append(p)
	_apply_vol()

func set_muted(m: bool) -> void:
	muted = m
	_apply_vol()

func _apply_vol() -> void:
	for p in _players:
		p.volume_db = -80.0 if muted else -6.0

func _wave(shape: String, freq: float, to: float, dur: float, vol: float, delay: float, buf: PackedFloat32Array) -> void:
	var start := int(delay * SR)
	var n := int(dur * SR)
	for i in n:
		var idx := start + i
		if idx >= buf.size():
			break
		var t := float(i) / SR
		var f := freq if to <= 0.0 else freq * pow(to / freq, t / dur)
		var ph := TAU * f * t
		var s := 0.0
		match shape:
			"sine": s = sin(ph)
			"square": s = 1.0 if sin(ph) >= 0.0 else -1.0
			"triangle": s = abs(fmod(f * t, 1.0)) * 4.0 - 1.0
			"noise": s = randf_range(-1.0, 1.0)
		var env := pow(1.0 - float(i) / n, 2.0)
		# attack
		if i < int(0.012 * SR):
			env *= float(i) / float(max(1, int(0.012 * SR)))
		buf[idx] += s * env * vol

func _stream(buf: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(buf.size() * 2)
	for i in buf.size():
		var v := int(clampf(buf[i], -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, v)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SR
	wav.stereo = false
	wav.data = data
	return wav

# notes: Array of [shape, freq, to, dur, vol, delay]
func _render(key: String, notes: Array, total: float) -> AudioStreamWAV:
	if _cache.has(key):
		return _cache[key]
	var buf := PackedFloat32Array()
	buf.resize(int(total * SR) + 8)
	for nt in notes:
		_wave(nt[0], nt[1], nt[2], nt[3], nt[4], nt[5], buf)
	var s := _stream(buf)
	_cache[key] = s
	return s

func _play(s: AudioStreamWAV) -> void:
	for p in _players:
		if not p.playing:
			p.stream = s
			p.play()
			return
	_players[0].stream = s
	_players[0].play()

func move() -> void:    _play(_render("move", [["triangle", 300, 240, 0.07, 0.5, 0.0]], 0.1))
func block() -> void:   _play(_render("block", [["square", 120, 70, 0.14, 0.4, 0.0]], 0.2))
func rotate() -> void:  _play(_render("rot", [["noise", 0, 0, 0.4, 0.18, 0.0], ["sine", 160, 340, 0.45, 0.3, 0.0]], 0.55))
func flip() -> void:    _play(_render("flip", [["sine", 200, 620, 0.4, 0.3, 0.0], ["noise", 0, 0, 0.3, 0.12, 0.1]], 0.6))
func door() -> void:    _play(_render("door", [["sine", 523, 0, 0.16, 0.4, 0.0], ["sine", 784, 0, 0.22, 0.32, 0.07]], 0.35))
func shard() -> void:   _play(_render("shard", [["sine", 659, 0, 0.16, 0.36, 0.0], ["sine", 880, 0, 0.16, 0.36, 0.055], ["sine", 1175, 0, 0.18, 0.34, 0.11]], 0.35))
func win() -> void:     _play(_render("win", [["triangle", 523, 0, 0.4, 0.34, 0.0], ["triangle", 659, 0, 0.4, 0.34, 0.1], ["triangle", 784, 0, 0.4, 0.34, 0.2], ["triangle", 1047, 0, 0.5, 0.34, 0.3], ["triangle", 1319, 0, 0.6, 0.32, 0.4]], 1.1))
func loss() -> void:    _play(_render("loss", [["sine", 440, 0, 0.34, 0.34, 0.0], ["sine", 349, 0, 0.34, 0.34, 0.12], ["sine", 262, 0, 0.34, 0.34, 0.24], ["sine", 196, 0, 0.5, 0.34, 0.36]], 0.95))
