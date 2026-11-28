extends SceneTree

## One-shot generator for placeholder SFX. Synthesizes simple but mutually
## distinguishable .wav files into assets/audio/ and builds the
## content/audio/sound_library.tres that AudioManager loads.
##
## These are stand-ins, not final audio: the point is that every gameplay
## event is audibly wired up so replacing a file (or repointing an entry in
## the library) is the whole art-swap workflow. Deterministic — regenerating
## produces byte-identical output.
##
##   godot --headless -s tools/generate_placeholder_audio.gd -- generate
##   godot --headless --import
##   godot --headless -s tools/generate_placeholder_audio.gd -- library
##
## (The import pass between the two is required: `library` needs Godot to
## have imported the .wav files before it can load them as AudioStreams.)

const RATE := 22050
const AUDIO_DIR := "res://assets/audio"
const LIBRARY_PATH := "res://content/audio/sound_library.tres"

## family: how the sound is synthesized; the rest are per-sound mix settings.
## pitch spread matters most for sounds that repeat rapidly.
const SOUNDS := {
	# --- weapons -----------------------------------------------------------
	&"lmg_fire": {"family": "impact", "duration": 0.09, "decay": 26.0, "cutoff": 3800.0,
		"body_hz": 190.0, "body_mix": 0.35, "volume_db": -13.0, "pitch": [0.92, 1.09]},
	&"hmg_fire": {"family": "impact", "duration": 0.14, "decay": 18.0, "cutoff": 2400.0,
		"body_hz": 120.0, "body_mix": 0.5, "volume_db": -11.0, "pitch": [0.93, 1.07]},
	&"cannon_fire": {"family": "boom", "duration": 0.42, "decay": 9.0, "rumble_hz": 62.0,
		"cutoff": 1500.0, "volume_db": -8.0, "pitch": [0.96, 1.04]},
	&"laser_fire": {"family": "sweep", "duration": 0.18, "f0": 1250.0, "f1": 340.0,
		"decay": 13.0, "harmonic": 0.3, "volume_db": -14.0, "pitch": [0.96, 1.05]},
	# --- impacts -----------------------------------------------------------
	&"kinetic_impact": {"family": "impact", "duration": 0.06, "decay": 40.0, "cutoff": 5200.0,
		"body_hz": 320.0, "body_mix": 0.2, "volume_db": -17.0, "pitch": [0.85, 1.18]},
	&"laser_impact": {"family": "sweep", "duration": 0.1, "f0": 2100.0, "f1": 900.0,
		"decay": 28.0, "harmonic": 0.5, "volume_db": -18.0, "pitch": [0.9, 1.12]},
	&"armor_hit": {"family": "impact", "duration": 0.13, "decay": 22.0, "cutoff": 3000.0,
		"body_hz": 520.0, "body_mix": 0.55, "volume_db": -15.0, "pitch": [0.88, 1.12]},
	&"explosion": {"family": "boom", "duration": 0.62, "decay": 6.5, "rumble_hz": 48.0,
		"cutoff": 1100.0, "volume_db": -8.0, "pitch": [0.9, 1.1]},
	# --- dry-fire / power --------------------------------------------------
	&"empty_click": {"family": "impact", "duration": 0.045, "decay": 55.0, "cutoff": 4200.0,
		"body_hz": 900.0, "body_mix": 0.4, "volume_db": -19.0, "pitch": [0.95, 1.06]},
	&"power_dry": {"family": "sweep", "duration": 0.26, "f0": 420.0, "f1": 90.0,
		"decay": 9.0, "harmonic": 0.65, "volume_db": -16.0, "pitch": [0.97, 1.03]},
	# --- mech --------------------------------------------------------------
	&"mech_step": {"family": "boom", "duration": 0.17, "decay": 22.0, "rumble_hz": 78.0,
		"cutoff": 900.0, "volume_db": -18.0, "pitch": [0.88, 1.13]},
	&"part_destroyed": {"family": "impact", "duration": 0.3, "decay": 11.0, "cutoff": 2000.0,
		"body_hz": 150.0, "body_mix": 0.45, "volume_db": -11.0, "pitch": [0.9, 1.1]},
	&"mech_destroyed": {"family": "boom", "duration": 0.85, "decay": 5.0, "rumble_hz": 42.0,
		"cutoff": 1000.0, "volume_db": -6.0, "pitch": [0.95, 1.05]},
	&"turret_destroyed": {"family": "boom", "duration": 0.62, "decay": 6.5, "rumble_hz": 55.0,
		"cutoff": 1250.0, "volume_db": -8.0, "pitch": [0.95, 1.05]},
	# --- world -------------------------------------------------------------
	&"tree_hit": {"family": "impact", "duration": 0.11, "decay": 30.0, "cutoff": 1500.0,
		"body_hz": 240.0, "body_mix": 0.6, "volume_db": -17.0, "pitch": [0.85, 1.15]},
	&"tree_destroyed": {"family": "impact", "duration": 0.45, "decay": 8.0, "cutoff": 1800.0,
		"body_hz": 130.0, "body_mix": 0.3, "volume_db": -12.0, "pitch": [0.9, 1.1]},
	&"crate_hit": {"family": "impact", "duration": 0.1, "decay": 32.0, "cutoff": 2600.0,
		"body_hz": 400.0, "body_mix": 0.65, "volume_db": -17.0, "pitch": [0.87, 1.14]},
	&"crate_destroyed": {"family": "impact", "duration": 0.38, "decay": 9.5, "cutoff": 3200.0,
		"body_hz": 260.0, "body_mix": 0.35, "volume_db": -12.0, "pitch": [0.9, 1.1]},
	&"ammo_pickup": {"family": "blip", "duration": 0.16, "f0": 620.0, "f1": 1180.0,
		"decay": 11.0, "harmonic": 0.25, "volume_db": -14.0, "pitch": [1.0, 1.0]},
}


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var mode: String = args[0] if not args.is_empty() else "generate"
	match mode:
		"generate": _generate_wavs()
		"library": _build_library()
		_: print("Unknown mode '%s' (expected 'generate' or 'library')" % mode)
	quit()


func _generate_wavs() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(AUDIO_DIR))
	for id in SOUNDS:
		var samples := _render(id, SOUNDS[id])
		var path := "%s/%s.wav" % [AUDIO_DIR, id]
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file == null:
			print("[audio] FAILED to open %s" % path)
			continue
		file.store_buffer(_to_wav(samples))
		file.close()
	print("[audio] generated %d placeholder wav files in %s" % [SOUNDS.size(), AUDIO_DIR])


func _build_library() -> void:
	DirAccess.make_dir_recursive_absolute(
		ProjectSettings.globalize_path(LIBRARY_PATH.get_base_dir()))
	var library := SoundLibraryData.new()
	var entries: Array[SoundEntry] = []
	var missing := 0
	for id in SOUNDS:
		var stream_path := "%s/%s.wav" % [AUDIO_DIR, id]
		var stream := ResourceLoader.load(stream_path) as AudioStream
		if stream == null:
			print("[audio] MISSING import for %s — run --import first" % stream_path)
			missing += 1
			continue
		var cfg: Dictionary = SOUNDS[id]
		var entry := SoundEntry.new()
		entry.id = id
		entry.stream = stream
		entry.volume_db = cfg.volume_db
		entry.pitch_min = cfg.pitch[0]
		entry.pitch_max = cfg.pitch[1]
		entries.append(entry)
	library.entries = entries
	var err := ResourceSaver.save(library, LIBRARY_PATH)
	print("[audio] library saved with %d entries (%d missing), error %d" % [
		entries.size(), missing, err])


# --- synthesis -------------------------------------------------------------

func _render(id: StringName, cfg: Dictionary) -> PackedFloat32Array:
	# Fixed per-sound seed so regenerating is byte-identical.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	match cfg.family:
		"impact": return _impact(cfg, rng)
		"boom": return _boom(cfg, rng)
		"sweep": return _sweep(cfg)
		"blip": return _sweep(cfg)
	return PackedFloat32Array()


## Filtered noise burst plus a tonal "body" — guns, hits, knocks, debris.
func _impact(cfg: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var count := int(cfg.duration * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var alpha := _lowpass_alpha(cfg.cutoff)
	var filtered := 0.0
	var body_mix: float = cfg.body_mix
	for i in count:
		var t := float(i) / RATE
		var env: float = exp(-cfg.decay * t)
		filtered += (rng.randf_range(-1.0, 1.0) - filtered) * alpha
		var body: float = sin(TAU * cfg.body_hz * t)
		out[i] = (filtered * (1.0 - body_mix) + body * body_mix) * env
	return out


## Low rumble under heavily muffled noise — explosions and footfalls.
func _boom(cfg: Dictionary, rng: RandomNumberGenerator) -> PackedFloat32Array:
	var count := int(cfg.duration * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var alpha := _lowpass_alpha(cfg.cutoff)
	var filtered := 0.0
	for i in count:
		var t := float(i) / RATE
		var env: float = exp(-cfg.decay * t)
		filtered += (rng.randf_range(-1.0, 1.0) - filtered) * alpha
		# Rumble drops slightly in pitch as it decays, which reads as "heavy".
		var rumble: float = sin(TAU * cfg.rumble_hz * t * (1.0 - 0.25 * t / float(cfg.duration)))
		out[i] = (rumble * 0.65 + filtered * 0.35) * env
	return out


## Pitch-swept tone — energy weapons, power warnings, pickup blips.
func _sweep(cfg: Dictionary) -> PackedFloat32Array:
	var count := int(cfg.duration * RATE)
	var out := PackedFloat32Array()
	out.resize(count)
	var phase := 0.0
	var harmonic: float = cfg.harmonic
	for i in count:
		var t := float(i) / RATE
		var progress: float = t / float(cfg.duration)
		var freq: float = lerp(cfg.f0, cfg.f1, progress)
		phase += TAU * freq / RATE
		var env: float = exp(-cfg.decay * t)
		var value: float = sin(phase) + sin(phase * 2.0) * harmonic
		out[i] = value / (1.0 + harmonic) * env
	return out


func _lowpass_alpha(cutoff: float) -> float:
	return 1.0 - exp(-TAU * cutoff / RATE)


# --- WAV encoding ----------------------------------------------------------

func _to_wav(samples: PackedFloat32Array) -> PackedByteArray:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		# Soft-clip guards against the noise+body sum exceeding full scale.
		var value: float = clampf(samples[i], -1.0, 1.0)
		pcm.encode_s16(i * 2, int(value * 32767.0))

	var out := PackedByteArray()
	_push_ascii(out, "RIFF")
	_push_u32(out, 36 + pcm.size())
	_push_ascii(out, "WAVE")
	_push_ascii(out, "fmt ")
	_push_u32(out, 16)          # PCM header size
	_push_u16(out, 1)           # format: PCM
	_push_u16(out, 1)           # channels: mono
	_push_u32(out, RATE)
	_push_u32(out, RATE * 2)    # byte rate (mono, 16-bit)
	_push_u16(out, 2)           # block align
	_push_u16(out, 16)          # bits per sample
	_push_ascii(out, "data")
	_push_u32(out, pcm.size())
	out.append_array(pcm)
	return out


func _push_ascii(out: PackedByteArray, text: String) -> void:
	out.append_array(text.to_ascii_buffer())


func _push_u32(out: PackedByteArray, value: int) -> void:
	var buffer := PackedByteArray()
	buffer.resize(4)
	buffer.encode_u32(0, value)
	out.append_array(buffer)


func _push_u16(out: PackedByteArray, value: int) -> void:
	var buffer := PackedByteArray()
	buffer.resize(2)
	buffer.encode_u16(0, value)
	out.append_array(buffer)
