class_name AIProfileData
extends Resource

## Tuning knobs for the shared enemy AI state machine. One AI implementation,
## many personalities via data.

@export var detection_range := 600.0
## Distance the enemy tries to hold while engaging.
@export var preferred_range := 350.0
## Flee when total health fraction drops below this. 0 = fights to the death.
@export var flee_health_fraction := 0.0
@export var patrol_style: Types.PatrolStyle = Types.PatrolStyle.LOITER
## Fire only when the turret is within this many degrees of the target.
@export var aim_tolerance_degrees := 8.0
## LOITER: max wander distance from the spawn point.
@export var patrol_radius := 250.0
## LOITER: pause at each wander point, seconds.
@export var patrol_pause := 1.5
