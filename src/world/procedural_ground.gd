class_name ProceduralGround
extends TileMapLayer

## Placeholder terrain fill: scatters dirt/rubble patches over a grass base
## using the shared terrain TileSet (atlas coords 0=grass, 1=dirt, 2=rubble).
## This exists so the TileMap/TileSet pipeline is exercised end-to-end
## without hand-painting yet — open the map in-editor and paint over this
## with the TileMap panel using the same TileSet for a real hand-authored
## layout; nothing else in the game depends on this being procedural.

@export var half_extent_tiles := 17
@export var patch_chance := 0.05
@export var rng_seed := 0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	for x in range(-half_extent_tiles, half_extent_tiles + 1):
		for y in range(-half_extent_tiles, half_extent_tiles + 1):
			var atlas_x := 0
			if rng.randf() < patch_chance:
				atlas_x = 1 if rng.randf() < 0.6 else 2
			set_cell(Vector2i(x, y), 0, Vector2i(atlas_x, 0))
