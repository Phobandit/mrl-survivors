extends Node
## Sound effects, synthesized in code at startup (no audio files needed).
## Usage: Sfx.play("hit")  -  optional pitch variance and volume multiplier.
## Each sound has a minimum gap between plays so busy moments don't turn into noise.
## To swap in real audio later, replace an entry in `streams` with a loaded AudioStream.

const RATE := 22050
const POOL_SIZE := 24

var streams: Dictionary = {}   # name -> AudioStreamWAV
var settings: Dictionary = {}  # name -> {"vol": linear, "gap": seconds, "pitch": variance}
var last_played: Dictionary = {}
var players: Array = []
var next_player := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # menus and level-up play while the tree is paused
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		add_child(p)
		players.append(p)
	_build_all()
	apply_volume()


## Applies Meta.volume (0..1) to the master bus; 0 mutes it.
func apply_volume() -> void:
	AudioServer.set_bus_mute(0, Meta.volume <= 0.001)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(Meta.volume, 0.001)))


func play(sound: String, pitch_var: float = -1.0, vol_mult: float = 1.0) -> void:
	if not streams.has(sound) or Meta.volume <= 0.001:
		return
	var s: Dictionary = settings[sound]
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(last_played.get(sound, -100.0)) < float(s["gap"]):
		return
	last_played[sound] = now
	var p: AudioStreamPlayer = _free_player()
	p.stream = streams[sound]
	p.volume_db = linear_to_db(float(s["vol"]) * vol_mult)
	var v: float = s["pitch"] if pitch_var < 0.0 else pitch_var
	p.pitch_scale = randf_range(1.0 - v, 1.0 + v)
	p.play()


## Cuts a long sound short (e.g. the boot sound when the boot screen is skipped).
func stop(sound: String) -> void:
	for p in players:
		if p.playing and p.stream == streams.get(sound):
			p.stop()


func _free_player() -> AudioStreamPlayer:
	for p in players:
		if not p.playing:
			return p
	next_player = (next_player + 1) % players.size()  # all busy: steal round-robin
	return players[next_player]


# --- Sound recipes ---------------------------------------------------------------------

func _add(sound: String, samples: PackedFloat32Array, vol: float = 1.0, gap: float = 0.0, pitch: float = 0.0) -> void:
	# Layered notes can sum past full scale; scale down instead of clipping.
	var peak := 0.0
	for s in samples:
		peak = maxf(peak, absf(s))
	if peak > 0.9:
		var k := 0.9 / peak
		for i in samples.size():
			samples[i] *= k
	streams[sound] = _to_stream(samples)
	settings[sound] = {"vol": vol, "gap": gap, "pitch": pitch}


func _build_all() -> void:
	# Menus
	_add("hover", tone(1800, 1800, 0.03, "sine", 0.5, 0.002, 3.0), 0.25, 0.04, 0.03)
	_add("click", mix([tone(900, 500, 0.06, "square", 0.5, 0.001, 3.0), noise(0.025, 0.3, 4.0, 0.5)]), 0.35, 0.03, 0.03)
	_add("summon", mix([tone(260, 1300, 0.7, "tri", 0.6, 0.05, 0.6), _arp([1047, 1319, 1568, 2093], 0.08, 0.25, "sine", 0.3), noise(0.7, 0.12, 1.0, 0.08, 0.3)]), 0.5)
	_add("message", _arp([988, 1319], 0.08, 0.3, "sine", 0.5), 0.35, 0.3)  # PC chat notification
	# PC boot (pc_boot.gd into pc_boot_log.gd, about 2.4 s): power-on thump, a POST beep, fan spin-up, drive clicks, a startup chime
	_add("boot", mix([
		tone(80, 45, 0.3, "sine", 0.7, 0.003, 1.5),
		_delay(tone(1000, 1000, 0.12, "square", 0.22, 0.002, 0.5), 0.3),
		_delay(noise(1.9, 0.16, 0.6, 0.12, 0.6), 0.2),
		_delay(tone(70, 130, 1.6, "tri", 0.12, 0.5, 0.8), 0.25),
		_delay(noise(0.012, 0.45, 2.0, 0.6), 0.75), _delay(noise(0.012, 0.4, 2.0, 0.6), 0.86),
		_delay(noise(0.012, 0.45, 2.0, 0.6), 1.0), _delay(noise(0.012, 0.35, 2.0, 0.6), 1.07),
		_delay(noise(0.012, 0.45, 2.0, 0.6), 1.3), _delay(noise(0.012, 0.4, 2.0, 0.6), 1.38),
		_delay(_arp([392, 523, 659, 784], 0.1, 0.45, "tri", 0.35), 1.55)]), 0.5)
	_add("reveal_r", tone(700, 700, 0.12, "sine", 0.6, 0.002, 2.0), 0.3, 0.05, 0.04)
	_add("reveal_sr", _arp([880, 1320], 0.07, 0.2, "sine", 0.6), 0.4, 0.05)
	_add("reveal_ssr", mix([_arp([523, 659, 784, 1047, 1319], 0.07, 0.6, "tri", 0.55), noise(0.8, 0.15, 2.0, 0.9, 0.0)]), 0.6)
	# Run flow
	_add("level_up", _arp([523, 659, 784, 1047], 0.08, 0.35, "tri", 0.6), 0.5)
	_add("trait", mix([tone(440, 440, 0.6, "sine", 0.35, 0.01, 1.5), tone(660, 660, 0.6, "sine", 0.3, 0.01, 1.5), tone(880, 880, 0.6, "sine", 0.25, 0.01, 1.5)]), 0.55)
	_add("warning", mix([tone(330, 330, 0.14, "square", 0.4, 0.005, 0.8), _delay(tone(330, 330, 0.14, "square", 0.4, 0.005, 0.8), 0.2)]), 0.3)
	_add("victory", mix([_arp([523, 659, 784, 1047], 0.16, 0.5, "tri", 0.55), _delay(tone(1047, 1047, 1.0, "sine", 0.3, 0.02, 1.2), 0.64), _delay(tone(784, 784, 1.0, "sine", 0.25, 0.02, 1.2), 0.64)]), 0.6)
	_add("defeat", _arp([392, 330, 262, 196], 0.22, 0.45, "tri", 0.55), 0.55)
	# Weapons
	_add("zap", tone(1400, 500, 0.08, "square", 0.4, 0.001, 2.0), 0.18, 0.06, 0.08)
	_add("whoosh", noise(0.14, 0.5, 1.5, 0.25, 0.03), 0.3, 0.08, 0.1)
	_add("thunder", mix([noise(0.32, 0.6, 2.5, 0.6), tone(130, 50, 0.28, "sine", 0.6, 0.002, 1.5)]), 0.3, 0.09, 0.1)
	_add("nova", mix([tone(180, 60, 0.35, "sine", 0.7, 0.005, 1.5), noise(0.25, 0.25, 2.0, 0.15)]), 0.35, 0.1, 0.05)
	_add("gunshot", mix([noise(0.07, 0.6, 3.0, 0.75), tone(950, 220, 0.05, "square", 0.35, 0.001, 2.5)]), 0.16, 0.045, 0.1)
	_add("shotgun", mix([noise(0.2, 0.7, 2.2, 0.5), tone(160, 55, 0.16, "sine", 0.7, 0.001, 1.8), tone(700, 180, 0.04, "square", 0.3, 0.001, 2.5)]), 0.3, 0.08, 0.08)
	_add("smg", mix([noise(0.045, 0.55, 3.0, 0.8), tone(1300, 400, 0.03, "square", 0.3, 0.001, 2.5)]), 0.12, 0.035, 0.12)
	_add("rifle", mix([noise(0.09, 0.6, 2.6, 0.6), tone(600, 140, 0.07, "saw", 0.4, 0.001, 2.2)]), 0.18, 0.05, 0.08)
	_add("sniper", mix([noise(0.3, 0.6, 2.0, 0.45), tone(900, 90, 0.25, "saw", 0.45, 0.001, 1.6)]), 0.4, 0.2, 0.04)
	_add("launcher", mix([tone(120, 70, 0.14, "sine", 0.8, 0.001, 1.5), noise(0.1, 0.35, 2.5, 0.3)]), 0.3, 0.08, 0.08)
	_add("bash", mix([tone(140, 60, 0.15, "sine", 0.8, 0.001, 1.6), noise(0.1, 0.45, 2.5, 0.35), tone(1100, 900, 0.06, "square", 0.15, 0.001, 2.5)]), 0.35, 0.1, 0.08)
	_add("quake", mix([tone(70, 35, 0.6, "sine", 0.8, 0.002, 1.4), noise(0.55, 0.55, 1.8, 0.2)]), 0.5, 0.2, 0.05)
	_add("block", mix([tone(2200, 1700, 0.07, "square", 0.3, 0.001, 2.5), tone(1500, 1500, 0.12, "sine", 0.3, 0.001, 2.0)]), 0.25, 0.05, 0.08)
	_add("lance", mix([tone(260, 1300, 0.16, "saw", 0.45, 0.002, 1.2), noise(0.12, 0.2, 2.0, 0.7)]), 0.22, 0.08, 0.06)
	_add("spirit", tone(900, 1500, 0.08, "tri", 0.5, 0.002, 2.0), 0.16, 0.07, 0.15)
	_add("mine_drop", tone(420, 300, 0.05, "square", 0.35, 0.001, 2.5), 0.15, 0.1, 0.1)
	_add("explode_small", mix([noise(0.28, 0.6, 2.0, 0.35), tone(130, 50, 0.25, "sine", 0.6, 0.002, 1.5)]), 0.3, 0.06, 0.12)
	_add("swing", noise(0.13, 0.5, 1.4, 0.55, 0.025), 0.3, 0.06, 0.12)
	_add("throw", tone(500, 850, 0.07, "sine", 0.4, 0.003, 2.0), 0.15, 0.06, 0.1)
	_add("splash", mix([noise(0.22, 0.4, 2.0, 0.6), tone(320, 140, 0.18, "tri", 0.35, 0.002, 1.8)]), 0.22, 0.07, 0.15)
	# Combat
	_add("hit", mix([tone(220, 90, 0.06, "sine", 0.6, 0.001, 2.0), noise(0.03, 0.3, 3.0, 0.4)]), 0.22, 0.045, 0.15)
	_add("crit", mix([tone(1700, 2300, 0.06, "square", 0.4, 0.001, 2.0), tone(220, 90, 0.06, "sine", 0.5, 0.001, 2.0)]), 0.22, 0.06, 0.1)
	_add("pop", mix([tone(500, 150, 0.08, "tri", 0.5, 0.001, 2.5), noise(0.04, 0.25, 3.0, 0.5)]), 0.22, 0.035, 0.15)
	_add("hurt", mix([tone(300, 120, 0.16, "saw", 0.5, 0.002, 1.5), noise(0.08, 0.3, 2.0, 0.4)]), 0.4, 0.1, 0.05)
	# Pickups
	_add("dodge", mix([noise(0.18, 0.5, 1.6, 0.35, 0.02), tone(380, 900, 0.12, "sine", 0.3, 0.005, 1.8)]), 0.3, 0.1, 0.06)
	_add("blip",tone(1200, 1600, 0.045, "sine", 0.5, 0.002, 2.0), 0.16, 0.04, 0.12)
	_add("sparkle", _arp([1568, 2093], 0.05, 0.12, "sine", 0.5), 0.35, 0.05)
	_add("heal", mix([tone(400, 800, 0.28, "sine", 0.5, 0.01, 1.0), tone(600, 1200, 0.28, "tri", 0.2, 0.01, 1.0)]), 0.4, 0.1)
	_add("chest", _arp([659, 784, 988, 1319], 0.06, 0.3, "tri", 0.55), 0.5, 0.1)
	_add("break", mix([noise(0.22, 0.6, 2.0, 0.45), tone(320, 110, 0.12, "square", 0.3, 0.001, 2.0)]), 0.3, 0.06, 0.12)
	_add("powerup", _arp([784, 988, 1319, 1568], 0.05, 0.25, "sine", 0.55), 0.5, 0.1)
	_add("shield", mix([tone(300, 900, 0.35, "sine", 0.5, 0.01, 1.0), tone(450, 1350, 0.35, "tri", 0.25, 0.01, 1.0)]), 0.45, 0.1)
	_add("shield_hit", tone(1300, 650, 0.09, "square", 0.35, 0.001, 2.0), 0.25, 0.08, 0.08)
	_add("magnet", mix([tone(200, 1600, 0.55, "saw", 0.3, 0.02, 0.6), _delay(_arp([1319, 1568], 0.06, 0.2, "sine", 0.4), 0.45)]), 0.45, 0.2)
	# Enemy abilities (quiet and throttled: many enemies use them at once)
	_add("enemy_windup", tone(300, 520, 0.18, "tri", 0.4, 0.04, 1.2), 0.12, 0.12, 0.1)
	_add("enemy_charge", mix([tone(90, 160, 0.5, "saw", 0.45, 0.2, 0.6), noise(0.5, 0.2, 1.2, 0.15, 0.2)]), 0.22, 0.25, 0.08)
	_add("enemy_dash", mix([noise(0.25, 0.5, 1.5, 0.3, 0.01), tone(160, 70, 0.2, "sine", 0.5, 0.002, 1.5)]), 0.22, 0.15, 0.1)
	_add("swoop", tone(1300, 600, 0.16, "saw", 0.25, 0.005, 1.6), 0.1, 0.12, 0.15)
	_add("enemy_throw", mix([noise(0.1, 0.35, 2.0, 0.5, 0.01), tone(420, 260, 0.08, "tri", 0.3, 0.002, 2.0)]), 0.12, 0.08, 0.15)
	_add("blink", mix([tone(1800, 600, 0.3, "sine", 0.3, 0.01, 1.2), tone(2400, 900, 0.3, "sine", 0.15, 0.01, 1.2)]), 0.15, 0.2, 0.1)
	# Boss
	_add("boss",mix([tone(110, 98, 1.3, "saw", 0.45, 0.08, 1.0), tone(55, 49, 1.3, "sine", 0.6, 0.08, 1.0), noise(1.3, 0.25, 1.2, 0.05, 0.1)]), 0.55)
	_add("boss_burst", tone(700, 200, 0.25, "square", 0.4, 0.002, 1.5), 0.3, 0.1)
	_add("boss_charge", tone(150, 420, 0.7, "saw", 0.45, 0.45, 0.2), 0.35, 0.2)
	_add("boss_roar", mix([tone(95, 60, 0.9, "saw", 0.5, 0.05, 1.0), noise(0.9, 0.35, 1.5, 0.12, 0.05)]), 0.55)
	_add("explosion", mix([noise(1.1, 0.7, 2.0, 0.3), tone(80, 30, 0.9, "sine", 0.7, 0.002, 1.5)]), 0.6)


# --- Synthesis helpers -------------------------------------------------------------------

func _osc(wave: String, phase: float) -> float:
	var p := phase - floorf(phase)
	match wave:
		"square":
			return 1.0 if p < 0.5 else -1.0
		"saw":
			return 2.0 * p - 1.0
		"tri":
			return 4.0 * absf(p - 0.5) - 1.0
	return sin(p * TAU)


## A pitch sweep from f0 to f1 (exponential) with a fast attack and a decay of the given curve.
func tone(f0: float, f1: float, dur: float, wave: String = "sine", vol: float = 0.5, attack: float = 0.005, curve: float = 2.0) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	var att := maxf(1.0, attack * RATE)
	for i in n:
		var t := float(i) / n
		phase += f0 * pow(f1 / f0, t) / RATE
		var env := minf(1.0, i / att) * pow(1.0 - t, curve)
		out[i] = _osc(wave, phase) * env * vol
	return out


## Filtered white noise. lowpass in (0, 1]: smaller = darker/rumblier.
func noise(dur: float, vol: float = 0.5, curve: float = 2.0, lowpass: float = 1.0, attack: float = 0.001) -> PackedFloat32Array:
	var n := int(dur * RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var y := 0.0
	var att := maxf(1.0, attack * RATE)
	for i in n:
		var t := float(i) / n
		y += lowpass * (randf_range(-1.0, 1.0) - y)
		out[i] = y * minf(1.0, i / att) * pow(1.0 - t, curve) * vol
	return out


func _delay(samples: PackedFloat32Array, seconds: float) -> PackedFloat32Array:
	var pad := PackedFloat32Array()
	pad.resize(int(seconds * RATE))
	pad.append_array(samples)
	return pad


func mix(parts: Array) -> PackedFloat32Array:
	var n := 0
	for p in parts:
		n = maxi(n, p.size())
	var out := PackedFloat32Array()
	out.resize(n)
	for p in parts:
		for i in p.size():
			out[i] += p[i]
	return out


## Notes played one after another (step apart), each ringing for `ring` seconds.
func _arp(freqs: Array, step: float, ring: float, wave: String, vol: float) -> PackedFloat32Array:
	var parts: Array = []
	for i in freqs.size():
		parts.append(_delay(tone(freqs[i], freqs[i], ring, wave, vol, 0.003, 1.5), step * i))
	return mix(parts)


func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32767.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.stereo = false
	s.data = data
	return s
