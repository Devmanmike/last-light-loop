extends Node
## Procedural sound bank, synthesized at startup so the project ships no audio files.

const RATE := 22050
var bank := {}
var players: Array = []
var next := 0
var main

func setup(m) -> void:
    main = m
    for i in 10:
        var p := AudioStreamPlayer.new()
        p.process_mode = Node.PROCESS_MODE_ALWAYS
        add_child(p)
        players.append(p)
    bank["blip"] = _blip([880.0, 1175.0], 0.07)
    bank["chime"] = _blip([784.0, 988.0, 1319.0], 0.08)
    bank["clue"] = _blip([523.0, 659.0, 784.0, 1047.0], 0.1)
    bank["shard"] = _blip([1319.0, 1568.0, 2093.0], 0.06)
    bank["talk"] = _blip([440.0, 554.0], 0.05)
    bank["deny"] = _synth(0.25, 160.0, 110.0, 0.1, 0.8, 0.005, 0.5, 0.6)
    bank["door"] = _synth(0.35, 200.0, 90.0, 0.5, 0.5, 0.01, 0.4, 0.6)
    bank["jump"] = _synth(0.12, 220.0, 330.0, 0.2, 0.4, 0.005, 0.5, 0.25)
    bank["rewind"] = _synth(0.7, 900.0, 200.0, 0.2, 0.7, 0.05, 0.4, 0.5)
    bank["slow"] = _synth(0.6, 300.0, 90.0, 0.2, 0.7, 0.05, 0.3, 0.5)
    bank["skip"] = _synth(0.5, 200.0, 1200.0, 0.6, 0.3, 0.1, 0.3, 0.5)
    bank["fix"] = _blip([392.0, 523.0, 659.0, 784.0], 0.08)
    bank["boom"] = _synth(3.2, 70.0, 25.0, 0.9, 0.6, 0.005, 0.12, 1.0)
    bank["siren"] = _siren(3.0)
    bank["ending"] = _blip([392.0, 494.0, 587.0, 784.0, 988.0], 0.18)
    bank["buy"] = _blip([659.0, 880.0, 1319.0], 0.07)

func play(name: String, vol: float = 0.0) -> void:
    if not bank.has(name):
        return
    var p: AudioStreamPlayer = players[next]
    next = (next + 1) % players.size()
    p.stream = bank[name]
    p.volume_db = vol - 5.0
    p.pitch_scale = 1.0
    p.play()

func _wav(samples: PackedFloat32Array) -> AudioStreamWAV:
    var bytes := PackedByteArray()
    bytes.resize(samples.size() * 2)
    for i in samples.size():
        bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 30000.0))
    var w := AudioStreamWAV.new()
    w.format = AudioStreamWAV.FORMAT_16_BITS
    w.mix_rate = RATE
    w.stereo = false
    w.data = bytes
    return w

func _synth(dur: float, f0: float, f1: float, noise: float, tone: float, attack: float, lp: float, gain: float) -> AudioStreamWAV:
    var n := int(dur * RATE)
    var out := PackedFloat32Array()
    out.resize(n)
    var ph := 0.0
    var y := 0.0
    for i in n:
        var t := float(i) / float(n)
        ph += lerpf(f0, f1, t) / RATE
        var s := tone * (sin(ph * TAU) + 0.35 * sin(ph * TAU * 2.0)) + noise * randf_range(-1.0, 1.0)
        y += lp * (s - y)
        var env := minf(t * dur / maxf(attack, 0.001), 1.0) * pow(1.0 - t, 2.0)
        out[i] = y * env * gain
    return _wav(out)

func _siren(dur: float) -> AudioStreamWAV:
    var n := int(dur * RATE)
    var out := PackedFloat32Array()
    out.resize(n)
    var ph := 0.0
    for i in n:
        var t := float(i) / RATE
        var f := 620.0 + 260.0 * sin(t * TAU * 0.5 - PI / 2)
        ph += f / RATE
        var env := minf(t * 3.0, 1.0) * minf((dur - t) * 2.0, 1.0)
        out[i] = (sin(ph * TAU) * 0.6 + 0.2 * sin(ph * TAU * 2.0)) * env * 0.35
    return _wav(out)

func _blip(notes: Array, step: float) -> AudioStreamWAV:
    var dur := step * notes.size() + 0.25
    var n := int(dur * RATE)
    var out := PackedFloat32Array()
    out.resize(n)
    for i in n:
        var t := float(i) / RATE
        var k := mini(int(t / step), notes.size() - 1)
        var lt := t - float(k) * step
        var env := exp(-lt * 7.0) * minf(lt * 200.0, 1.0)
        var f: float = notes[k]
        out[i] = (sin(t * TAU * f) + 0.3 * sin(t * TAU * f * 2.0)) * env * 0.35
    return _wav(out)
