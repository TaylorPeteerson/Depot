extends Node
## Milestone 10: placeholder sound (autoloaded as "Sound"). Every effect and
## both tunes are made in code at start-up, so there are no audio files yet.
## Swap in real recordings later by loading streams into _sfx / _music.
##
## Sound.play("coin")    effects: click, coin, letter, unlock, whistle, horn,
##                       bang, chime, howl, deny
## Sound.music("title")  tunes: "title", "game" ("" stops the music)

const RATE := 22050
const MUSIC_RATE := 16000

var _sfx := {}  ## name -> AudioStreamWAV
var _music := {}  ## name -> AudioStreamWAV, made on a worker thread
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer
var _want_music := ""
var _making := {}  ## tune -> WorkerThreadPool task id
var _made := {}  ## Filled by the worker; moved into _music once its task is done.
var _last_play := {}  ## effect -> msec, so a burst of the same sound doesn't stack up


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	add_child(_music_player)
	_make_effects()
	# Every button in the game clicks.
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	if node is BaseButton and not node.has_meta("sound"):
		node.set_meta("sound", true)
		(node as BaseButton).pressed.connect(play.bind("click"))


func play(sfx: String, volume_db := 0.0) -> void:
	if not _sfx.has(sfx):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play.get(sfx, -1000)) < 60:
		return
	_last_play[sfx] = now
	for p in _players:
		if not p.playing:
			p.stream = _sfx[sfx]
			p.volume_db = volume_db
			p.play()
			return


## Starts a tune (made in the background the first time). "" stops the music.
func music(tune: String) -> void:
	_want_music = tune
	if tune == "":
		_music_player.stop()
		return
	if _music.has(tune):
		if _music_player.stream != _music[tune] or not _music_player.playing:
			_music_player.stream = _music[tune]
			_music_player.play()
		return
	if not _making.has(tune):
		_making[tune] = WorkerThreadPool.add_task(_make_tune.bind(tune))


func _process(_delta: float) -> void:
	for tune in _making.keys():
		if WorkerThreadPool.is_task_completed(_making[tune]):
			WorkerThreadPool.wait_for_task_completion(_making[tune])
			_making.erase(tune)
			_music[tune] = _made[tune]
			if _want_music == tune:
				music(tune)


func _exit_tree() -> void:
	for tune in _making:
		WorkerThreadPool.wait_for_task_completion(_making[tune])
	_music_player.stop()
	_music_player.stream = null
	_music.clear()
	_made.clear()


# --- Making the sounds --------------------------------------------------------------

static func _wav(samples: PackedFloat32Array, rate := RATE, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func _buf(seconds: float, rate := RATE) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * rate))
	return b


## Adds a tone: wave "sine", "square", "tri" or "saw", with an attack and an
## exponential decay. Frequency can slide to `to_freq`.
static func _tone(b: PackedFloat32Array, start: float, length: float, freq: float, vol: float,
		wave := "sine", decay := 6.0, to_freq := 0.0, rate := RATE, attack := 0.004) -> void:
	var s0 := int(start * rate)
	var n := mini(int(length * rate), b.size() - s0)
	var phase := 0.0
	for i in n:
		var t := float(i) / rate
		var f := freq if to_freq <= 0.0 else lerpf(freq, to_freq, t / length)
		phase = fmod(phase + f / rate, 1.0)
		var v := 0.0
		match wave:
			"sine": v = sin(phase * TAU)
			"square": v = 1.0 if phase < 0.5 else -1.0
			"tri": v = 4.0 * absf(phase - 0.5) - 1.0
			"saw": v = 2.0 * phase - 1.0
		var env := minf(t / attack, 1.0) * exp(-decay * t)
		b[s0 + i] += v * vol * env


static func _noise(b: PackedFloat32Array, start: float, length: float, vol: float, decay := 20.0, smooth := 0.0) -> void:
	var s0 := int(start * RATE)
	var n := mini(int(length * RATE), b.size() - s0)
	var last := 0.0
	for i in n:
		var t := float(i) / RATE
		var v := randf_range(-1.0, 1.0)
		last = lerpf(v, last, smooth)  # smooth > 0 makes it duller (lower).
		b[s0 + i] += last * vol * exp(-decay * t)


func _make_effects() -> void:
	var b := _buf(0.06)
	_tone(b, 0.0, 0.06, 1400.0, 0.25, "sine", 60.0)
	_noise(b, 0.0, 0.01, 0.15, 300.0)
	_sfx.click = _wav(b)

	b = _buf(0.35)  # Two bright blips: pay.
	_tone(b, 0.0, 0.09, 988.0, 0.22, "square", 12.0)
	_tone(b, 0.08, 0.27, 1319.0, 0.22, "square", 9.0)
	_sfx.coin = _wav(b)

	b = _buf(0.8)  # A soft bell: a letter arrives.
	_tone(b, 0.0, 0.8, 660.0, 0.3, "sine", 5.0)
	_tone(b, 0.0, 0.8, 1320.0, 0.12, "sine", 7.0)
	_tone(b, 0.12, 0.68, 990.0, 0.22, "sine", 5.0)
	_sfx.letter = _wav(b)

	b = _buf(1.0)  # Fanfare: something new opens up.
	var notes := [523.0, 659.0, 784.0, 1047.0]
	for i in notes.size():
		_tone(b, i * 0.11, 1.0 - i * 0.11, notes[i], 0.2, "tri", 4.0 if i == 3 else 8.0)
	_sfx.unlock = _wav(b)

	b = _buf(0.9)  # Rising chime: an achievement.
	notes = [784.0, 988.0, 1175.0, 1568.0]
	for i in notes.size():
		_tone(b, i * 0.07, 0.9 - i * 0.07, notes[i], 0.16, "sine", 5.0)
		_tone(b, i * 0.07, 0.9 - i * 0.07, notes[i] * 2.0, 0.05, "sine", 8.0)
	_sfx.chime = _wav(b)

	b = _buf(1.3)  # Train whistle: a chord that slides up a touch.
	for f in [440.0, 554.0, 659.0]:
		_tone(b, 0.0, 1.2, f, 0.12, "saw", 1.2, f * 1.03, RATE, 0.08)
	_noise(b, 0.0, 1.2, 0.05, 2.0, 0.5)
	_fade_out(b, 0.25)
	_sfx.whistle = _wav(b)

	b = _buf(1.5)  # Steamboat horn: low and long.
	for f in [98.0, 147.0, 196.0]:
		_tone(b, 0.0, 1.5, f, 0.16, "saw", 0.8, 0.0, RATE, 0.12)
	_fade_out(b, 0.35)
	_sfx.horn = _wav(b)

	b = _buf(0.5)  # Gunshot: a crack and a thump.
	_noise(b, 0.0, 0.5, 0.6, 14.0, 0.3)
	_tone(b, 0.0, 0.25, 140.0, 0.5, "sine", 18.0, 50.0)
	_sfx.bang = _wav(b)

	b = _buf(1.6)  # A wolf's howl.
	_tone(b, 0.0, 1.6, 420.0, 0.2, "sine", 0.6, 640.0, RATE, 0.3)
	_tone(b, 0.0, 1.6, 840.0, 0.05, "sine", 0.9, 1280.0, RATE, 0.3)
	_fade_out(b, 0.5)
	_sfx.howl = _wav(b)

	b = _buf(0.18)  # Can't do that.
	_tone(b, 0.0, 0.18, 150.0, 0.2, "square", 8.0)
	_sfx.deny = _wav(b)


static func _fade_out(b: PackedFloat32Array, seconds: float) -> void:
	var n := int(seconds * RATE)
	for i in n:
		var j := b.size() - n + i
		b[j] *= 1.0 - float(i) / n


# --- The tunes ------------------------------------------------------------------------

## A little folk tune on banjo, guitar and bass: plucked strings (Karplus-Strong),
## G major pentatonic over I-IV-I-V, an AABA tune from a fixed seed.
## Runs on a worker thread; stores the result in _music.
func _make_tune(tune: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1876 if tune == "title" else 1877
	var bpm := 92.0 if tune == "title" else 112.0
	var beat := 60.0 / bpm
	var bars := 16
	var b := _buf(bars * 4 * beat + 0.01, MUSIC_RATE)
	var root_g := 196.0
	# Chords by bar (semitones from G): G, C, G, D.
	var prog := [0, 5, 0, 7, 0, 5, 7, 0]
	var scale := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21]
	# Melody phrases: A and B, two bars each... four phrases make AABA.
	var phrases := [_phrase(rng, scale), _phrase(rng, scale)]
	var form := [0, 0, 1, 0]
	for bar in bars:
		var chord: int = prog[bar % prog.size()]
		var t0 := bar * 4 * beat
		var croot := root_g * pow(2.0, chord / 12.0)
		# Bass: root and fifth, beats 1 and 3.
		_pluck(rng, b, t0, beat * 1.8, croot / 2.0, 0.32, 0.996)
		_pluck(rng, b, t0 + 2 * beat, beat * 1.8, croot / 2.0 * 1.5, 0.26, 0.996)
		# Guitar strums on 2 and 4.
		for k in [1, 3]:
			for n in [0, 4, 7]:
				var ff := croot * pow(2.0, n / 12.0)
				_pluck(rng, b, t0 + k * beat + n * 0.004, beat * 0.9, ff, 0.09, 0.99)
		# Melody: the phrase for this pair of bars (the tune is quieter on the title).
		if tune == "game" or bar % 8 < 6:
			var phrase: Array = phrases[form[(bar / 2) % 4]]
			var half: int = bar % 2
			for note in phrase:
				if int(note.bar) != half:
					continue
				var f := root_g * 2.0 * pow(2.0, int(note.step) / 12.0)
				_pluck(rng, b, t0 + float(note.at) * beat, float(note.len) * beat + 0.3, f, 0.2, 0.994)
	# Soften and keep it under the effects.
	var peak := 0.0
	for i in b.size():
		peak = maxf(peak, absf(b[i]))
	var gain := 0.55 / maxf(peak, 0.001)
	for i in b.size():
		b[i] *= gain
	_made[tune] = _wav(b, MUSIC_RATE, true)


## Two bars of melody: [{bar, at (beats), len, step}].
static func _phrase(rng: RandomNumberGenerator, scale: Array) -> Array:
	var notes := []
	var idx := 4
	var rhythms := [[1.0, 1.0, 2.0], [0.5, 0.5, 1.0, 2.0], [1.5, 0.5, 1.0, 1.0], [1.0, 0.5, 0.5, 2.0]]
	for bar in 2:
		var at := 0.0
		for d in rhythms[rng.randi() % rhythms.size()]:
			idx = clampi(idx + rng.randi_range(-2, 2), 0, scale.size() - 1)
			notes.append({"bar": bar, "at": at, "len": d, "step": scale[idx]})
			at += d
	# End on the root.
	notes[-1].step = 0 if rng.randf() < 0.5 else 12
	return notes


## A plucked string (Karplus-Strong) mixed into the buffer.
static func _pluck(rng: RandomNumberGenerator, b: PackedFloat32Array, start: float, length: float, freq: float, vol: float, damp: float) -> void:
	var period := maxi(2, int(MUSIC_RATE / freq))
	var ring := PackedFloat32Array()
	ring.resize(period)
	for i in period:
		ring[i] = rng.randf_range(-1.0, 1.0)
	var s0 := int(start * MUSIC_RATE)
	var n := mini(int(length * MUSIC_RATE), b.size() - s0)
	var j := 0
	for i in n:
		var nxt := (j + 1) % period
		var v := ring[j]
		ring[j] = (v + ring[nxt]) * 0.5 * damp
		j = nxt
		b[s0 + i] += v * vol
