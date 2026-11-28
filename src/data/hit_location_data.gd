class_name HitLocationData
extends Resource

## One damageable part of an actor (leg, weapon pod, core, tank tread...).
## Both the player chassis and every enemy use the same part system: an
## actor's damage model is just its list of these.

@export var id: StringName
@export var display_name: String
@export var max_health := 25.0
@export var hitbox_shape: Shape2D
## Relative to the actor's origin, actor facing +X.
@export var hitbox_offset := Vector2.ZERO
## Legs/hull parts ride the chassis frame; torso/pod parts ride the turret
## frame so their hitboxes track the aim rotation.
@export var attachment: Types.Attachment = Types.Attachment.CHASSIS
@export var on_destroyed: Types.DestroyEffect = Types.DestroyEffect.NONE
## SLOW only: multiplier applied to move speed while this part is destroyed.
@export var slow_factor := 0.5
## DISABLE_WEAPON_MOUNT only: id of the mount whose weapon dies with this part.
@export var linked_weapon_mount: StringName
