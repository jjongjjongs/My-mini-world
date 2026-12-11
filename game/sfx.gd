class_name Sfx
extends Node
## Little 8-bit sounds made from square waves and noise, so there are no
## sound files to ship.

const RATE := 22050

var sounds := {}
var players: Array[AudioStreamPlayer] = []
var next := 0
var on := true


func _ready() -> void:
	sounds["hit"] = make([[0.05, 0, 0.0, "noise"]], 0.25)
	sounds["crit"] = make([[0.04, 0, 0.0, "noise"], [0.06, 880, 440.0, "square"]], 0.25)
	sounds["coin"] = make([[0.05, 988, 0.0, "square"], [0.12, 1319, 0.0, "square"]], 0.14)
	sounds["buy"] = make([[0.05, 523, 0.0, "square"], [0.05, 659, 0.0, "square"], [0.08, 784, 0.0, "square"]], 0.14)
	sounds["boss"] = make([[0.1, 523, 0.0, "square"], [0.1, 659, 0.0, "square"], [0.1, 784, 0.0, "square"], [0.25, 1047, 0.0, "square"]], 0.16)
	sounds["fail"] = make([[0.15, 392, 0.0, "square"], [0.15, 330, 0.0, "square"], [0.3, 262, -100.0, "square"]], 0.16)
	sounds["skill"] = make([[0.15, 200, 900.0, "square"]], 0.14)
	for k in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)


## Notes: [seconds, start Hz, Hz change over the note, "square" or "noise"].
static func make(notes: Array, volume: float) -> AudioStreamWAV:
	var data := PackedByteArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var phase := 0.0
	for n in notes:
		var count := int(float(n[0]) * RATE)
		for i in count:
			var t := float(i) / count
			var f := float(n[1]) + float(n[2]) * t
			phase += f / RATE
			var v := 0.0
			if n[3] == "noise":
				v = rng.randf_range(-1.0, 1.0)
			else:
				v = 1.0 if fmod(phase, 1.0) < 0.5 else -1.0
			# Short fade in and out so notes do not click.
			var env := minf(1.0, minf(t * 20.0, (1.0 - t) * 6.0))
			var s := int(clampf(v * env * volume, -1.0, 1.0) * 32767.0)
			data.append(s & 0xff)
			data.append((s >> 8) & 0xff)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	return w


func play(name: String) -> void:
	if not on or not sounds.has(name) or players.is_empty():
		return
	var p := players[next]
	next = (next + 1) % players.size()
	p.stream = sounds[name]
	p.play()
