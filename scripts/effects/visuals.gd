class_name FacilityVisuals
extends RefCounted

## Shared drawing helpers for Facility Escape's custom-drawn isometric view.
##
## The projection treats `center` in iso_point() as the world-space camera
## center and places that point at the center of the supplied viewport.


## Convert a world-space point into screen-space using a 2:1 isometric layout.
static func iso_point(
	world: Vector2,
	center: Vector2,
	viewport_size: Vector2,
	scale: float = 0.92
) -> Vector2:
	var local := world - center
	return Vector2(viewport_size.x * 0.5, viewport_size.y * 0.5) + project_local(local, scale)


## Project a local vector onto the isometric screen axes without translating it.
static func project_local(local: Vector2, scale: float = 0.92) -> Vector2:
	return Vector2(
		(local.x - local.y) * scale,
		(local.x + local.y) * 0.5 * scale
	)


## Fill an isometric polygon and optionally close it with an outline.
static func draw_iso_tile(
	canvas: CanvasItem,
	points: PackedVector2Array,
	color: Color,
	outline: Color = Color.TRANSPARENT
) -> void:
	if canvas == null or points.size() < 3:
		return

	canvas.draw_colored_polygon(points, color)
	if outline.a > 0.0:
		var closed_points := PackedVector2Array(points)
		closed_points.append(points[0])
		canvas.draw_polyline(closed_points, outline, 1.0, true)


## Draw a simple horizontal progress or health bar.
static func draw_bar(
	canvas: CanvasItem,
	pos: Vector2,
	size: Vector2,
	ratio: float,
	back: Color,
	fill: Color
) -> void:
	if canvas == null or size.x <= 0.0 or size.y <= 0.0:
		return

	var bar_rect := Rect2(pos, size)
	canvas.draw_rect(bar_rect, back, true)

	var clamped_ratio := clampf(ratio, 0.0, 1.0)
	if clamped_ratio > 0.0:
		canvas.draw_rect(
			Rect2(pos, Vector2(size.x * clamped_ratio, size.y)),
			fill,
			true
		)


## Build a soft radial glow from translucent concentric circles.
static func draw_glow(
	canvas: CanvasItem,
	center: Vector2,
	radius: float,
	color: Color,
	rings: int = 4
) -> void:
	if canvas == null or radius <= 0.0:
		return

	var ring_count := maxi(rings, 1)
	var outer_radius := maxf(radius, 0.0)
	for ring in range(ring_count, 0, -1):
		var t := float(ring) / float(ring_count)
		var ring_color := Color(
			color.r,
			color.g,
			color.b,
			color.a * (0.2 + (1.0 - t)) * 2.0 / float(ring_count)
		)
		canvas.draw_circle(center, outer_radius * t, ring_color)


## Draw a compact beacon whose size and intensity are driven by a 0-to-1 pulse.
static func draw_beacon(
	canvas: CanvasItem,
	center: Vector2,
	color: Color,
	pulse: float
) -> void:
	if canvas == null:
		return

	var pulse_amount := clampf(pulse, 0.0, 1.0)
	var glow_alpha := color.a * (0.55 + pulse_amount * 0.45)
	var glow_color := Color(color.r, color.g, color.b, glow_alpha)
	var glow_radius := lerpf(10.0, 18.0, pulse_amount)
	draw_glow(canvas, center, glow_radius, glow_color, 4)

	canvas.draw_circle(center, lerpf(3.0, 4.5, pulse_amount), color)
	var highlight := Color(1.0, 1.0, 1.0, color.a * (0.5 + pulse_amount * 0.5))
	canvas.draw_circle(center, lerpf(0.9, 1.4, pulse_amount), highlight)


## Draw a flattened, polygon-based ellipse for a character or prop shadow.
static func draw_shadow(
	canvas: CanvasItem,
	center: Vector2,
	rx: float,
	ry: float,
	alpha: float = 0.28
) -> void:
	if canvas == null or rx <= 0.0 or ry <= 0.0:
		return

	var shadow := Color(0.0, 0.0, 0.0, clampf(alpha, 0.0, 1.0))
	canvas.draw_colored_polygon(_ellipse_points(center, rx, ry), shadow)


## Add subtle horizontal scanlines over a rectangular HUD or screen effect.
static func draw_scanlines(
	canvas: CanvasItem,
	rect: Rect2,
	alpha: float = 0.04
) -> void:
	if canvas == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return

	var line_color := Color(0.0, 0.0, 0.0, clampf(alpha, 0.0, 1.0))
	var start_y := int(floor(rect.position.y))
	var end_y := int(ceil(rect.position.y + rect.size.y))
	var right_edge := rect.position.x + rect.size.x
	# Six-pixel spacing preserves the CRT texture at a glance while avoiding
	# hundreds of redundant line submissions on every redraw.
	for y in range(start_y, end_y, 6):
		var line_y := float(y) + 0.5
		canvas.draw_line(
			Vector2(rect.position.x, line_y),
			Vector2(right_edge, line_y),
			line_color,
			1.0,
			false
		)


## Return points for a polygonal ellipse, avoiding any external texture asset.
static func _ellipse_points(center: Vector2, rx: float, ry: float, segments: int = 32) -> PackedVector2Array:
	var points := PackedVector2Array()
	var segment_count := maxi(segments, 8)
	for index in range(segment_count):
		var angle := TAU * float(index) / float(segment_count)
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	return points
