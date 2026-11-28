class_name PartHitbox
extends Area2D

## Collision proxy for one hit location, spawned by DamageReceiver. Lives on
## the owning actor so it moves/rotates with the body. Projectiles and
## hitscan rays resolve hits against these, never against the actor body.

var part_id: StringName
var receiver: DamageReceiver
