class_name SoundLibraryData
extends Resource

## The sfx-id → stream mapping AudioManager loads at startup. One of these
## exists (content/audio/sound_library.tres); replacing placeholder audio is
## an edit here rather than anywhere in gameplay code.

@export var entries: Array[SoundEntry] = []


## StringName -> SoundEntry, for O(1) lookup at play time.
func build_index() -> Dictionary:
	var index := {}
	for entry in entries:
		if entry != null and not entry.id.is_empty():
			index[entry.id] = entry
	return index
