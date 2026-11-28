class_name CombatFX
extends Object

## Placeholder combat visuals, all generated from primitives so they can be
## replaced by real VFX scenes later without touching combat logic.

const COLORS_BY_TYPE := {
	Types.DamageType.KINETIC: Color(1.0, 0.9, 0.5),
	Types.DamageType.EXPLOSIVE: Color(1.0, 0.6, 0.3),
	Types.DamageType.LASER: Color(1.0, 0.3, 0.3),
	Types.DamageType.PARTICLE: Color(0.5, 0.9, 1.0),
	Types.DamageType.EMP: Color(0.6, 0.6, 1.0),
}

## Used for hits against plain terrain/obstacles, which have no damage type.
const NEUTRAL_HIT_COLOR := Color(0.85, 0.85, 0.82)


static func color_for(damage_type: Types.DamageType) -> Color:
	return COLORS_BY_TYPE.get(damage_type, Color.WHITE)


static func beam(parent: Node, from: Vector2, to: Vector2, color: Color) -> void:
	var line := Line2D.new()
	line.points = PackedVector2Array([from, to])
	line.width = 2.5
	line.default_color = color
	parent.add_child(line)
	var tween := line.create_tween()
	tween.tween_property(line, "modulate:a", 0.0, 0.15)
	tween.tween_callback(line.queue_free)


static func explosion(parent: Node, at: Vector2, radius: float) -> void:
	var circle := _circle_poly(at, radius, Color(1.0, 0.6, 0.2, 0.7))
	parent.add_child(circle)
	circle.scale = Vector2(0.3, 0.3)
	var tween := circle.create_tween()
	tween.set_parallel(true)
	tween.tween_property(circle, "scale", Vector2.ONE, 0.12)
	tween.tween_property(circle, "modulate:a", 0.0, 0.3)
	tween.chain().tween_callback(circle.queue_free)


static func hit_spark(parent: Node, at: Vector2, color: Color) -> void:
	var spark := _circle_poly(at, 5.0, color)
	parent.add_child(spark)
	var tween := spark.create_tween()
	tween.tween_property(spark, "modulate:a", 0.0, 0.12)
	tween.tween_callback(spark.queue_free)


## Neutral (non-fiery) burst for destroyed obstacles — distinct from
## explosion() so a shattered crate doesn't look like a weapon detonation.
static func debris_burst(parent: Node, at: Vector2, radius: float) -> void:
	var burst := _circle_poly(at, radius, Color(0.55, 0.5, 0.45, 0.6))
	parent.add_child(burst)
	burst.scale = Vector2(0.3, 0.3)
	var tween := burst.create_tween()
	tween.set_parallel(true)
	tween.tween_property(burst, "scale", Vector2.ONE, 0.15)
	tween.tween_property(burst, "modulate:a", 0.0, 0.35)
	tween.chain().tween_callback(burst.queue_free)


static func _circle_poly(at: Vector2, radius: float, color: Color) -> Polygon2D:
	var points := PackedVector2Array()
	for i in 20:
		points.append(Vector2.from_angle(TAU * i / 20.0) * radius)
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.position = at
	poly.color = color
	return poly
