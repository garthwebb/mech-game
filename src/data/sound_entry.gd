class_name SoundEntry
extends Resource

## One named sound. Content resources reference sounds by `id` only
## (sfx_fire, sfx_impact...), so swapping placeholder audio for final audio
## means repointing `stream` here — no gameplay code changes.

@export var id: StringName
@export var stream: AudioStream
@export_range(-40.0, 12.0) var volume_db := 0.0
## Randomized per playback. Repeated sounds (gunfire, footsteps, impacts)
## need a spread or they turn into an obvious machine-gun loop; keep one-off
## sounds near 1.0.
@export_range(0.1, 2.0) var pitch_min := 1.0
@export_range(0.1, 2.0) var pitch_max := 1.0


func random_pitch() -> float:
	if is_equal_approx(pitch_min, pitch_max):
		return pitch_min
	return randf_range(pitch_min, pitch_max)
