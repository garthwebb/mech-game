extends Node

## Autoload: AudioManager. The single SFX hook — content resources reference
## sounds by id (sfx_fire, sfx_impact...) and this resolves them through a
## SoundLibraryData resource. Swapping placeholder audio for final audio is
## an edit to that library, never a change to gameplay code.
##
## Unknown or empty ids are ignored, so content can name a sound before any
## audio exists for it.

const LIBRARY_PATH := "res://content/audio/sound_library.tres"
const BUS_NAME := &"SFX"

## Cap on simultaneous voices of the *same* sound. A held trigger at 10
## shots/second across several shooters otherwise stacks dozens of identical
## players, which both clips and churns nodes.
const MAX_VOICES_PER_SOUND := 5

var library: SoundLibraryData

## StringName -> SoundEntry
var _entries: Dictionary = {}
## StringName -> int, live voice count per sound
var _voices: Dictionary = {}
var _bus_index := 0


func _ready() -> void:
	_ensure_bus()
	load_library(LIBRARY_PATH)


## Swaps the whole sound set at runtime (also how tests install a stub).
func load_library(path: String) -> void:
	library = ResourceLoader.load(path) as SoundLibraryData
	_entries = library.build_index() if library != null else {}


## Play a sound by id. Pass a world position for spatialized 2D playback,
## or omit it for a non-positional (UI) sound.
func play(sfx_id: StringName, at := Vector2.INF) -> void:
	if sfx_id.is_empty():
		return
	var entry: SoundEntry = _entries.get(sfx_id)
	if entry == null or entry.stream == null:
		return
	if int(_voices.get(sfx_id, 0)) >= MAX_VOICES_PER_SOUND:
		return

	var player: Node
	if at == Vector2.INF:
		var flat := AudioStreamPlayer.new()
		flat.volume_db = entry.volume_db
		flat.pitch_scale = entry.random_pitch()
		flat.bus = BUS_NAME
		player = flat
	else:
		var positional := AudioStreamPlayer2D.new()
		positional.position = at
		positional.volume_db = entry.volume_db
		positional.pitch_scale = entry.random_pitch()
		positional.bus = BUS_NAME
		player = positional
	player.stream = entry.stream

	_voices[sfx_id] = int(_voices.get(sfx_id, 0)) + 1
	player.finished.connect(_on_voice_finished.bind(player, sfx_id))
	add_child(player)
	player.play()


## Master volume for all gameplay audio, for a future settings screen.
func set_sfx_volume_db(volume_db: float) -> void:
	AudioServer.set_bus_volume_db(_bus_index, volume_db)


func active_voice_count() -> int:
	var total := 0
	for count in _voices.values():
		total += int(count)
	return total


func _on_voice_finished(player: Node, sfx_id: StringName) -> void:
	_voices[sfx_id] = maxi(int(_voices.get(sfx_id, 1)) - 1, 0)
	player.queue_free()


## Created at runtime rather than shipped as a bus layout resource, so the
## project has one less binary file to keep in sync.
func _ensure_bus() -> void:
	_bus_index = AudioServer.get_bus_index(BUS_NAME)
	if _bus_index == -1:
		_bus_index = AudioServer.bus_count
		AudioServer.add_bus(_bus_index)
		AudioServer.set_bus_name(_bus_index, BUS_NAME)
		AudioServer.set_bus_send(_bus_index, &"Master")
