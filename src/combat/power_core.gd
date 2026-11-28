class_name PowerCore
extends Node

## Energy plant for a mech. Energy weapons draw from it; it never runs dry
## permanently, but draining it below the brownout floor locks energy
## weapons until it regenerates past the recovery point (2x the floor, so
## it doesn't stutter at the boundary).

var capacity := 100.0
var regen := 10.0
var brownout_fraction := 0.15
var power := 100.0
var browned_out := false


func setup(data: MechData) -> void:
	capacity = data.power_capacity
	regen = data.power_regen
	brownout_fraction = data.brownout_threshold
	power = capacity


func _process(delta: float) -> void:
	power = minf(power + regen * delta, capacity)
	if browned_out and power >= capacity * minf(brownout_fraction * 2.0, 1.0):
		browned_out = false


func try_draw(cost: float) -> bool:
	if browned_out:
		return false
	if power < cost:
		browned_out = true
		return false
	power -= cost
	if power < capacity * brownout_fraction:
		browned_out = true
	return true
