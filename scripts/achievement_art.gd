extends Control

const EMBROIDERY := Color("f3ddad")

# Motif paths use a 24 by 24 stitch grid.
const MOTIFS := {
	"key": [[4,9,6,5,11,5,13,9,11,13,6,13,4,9], [12,12,20,20,21,16], [17,17,19,14]],
	"recipe": [[5,4,18,4,18,20,5,20,5,4], [8,8,15,8], [8,12,15,12], [8,16,13,16]],
	"lamp": [[7,8,17,8,19,19,5,19,7,8], [9,8,9,5,12,3,15,5,15,8], [12,11,12,16], [3,12,1,11], [21,12,23,11]],
	"ember": [[12,3,17,10,20,16,17,20,12,22,7,20,4,16,7,10,8,15,12,11,12,3], [12,16,14,19,10,19,12,16]],
	"fish": [[3,12,8,7,14,7,18,11,22,7,22,17,18,13,14,17,8,17,3,12], [8,11,8,12]],
	"valve": [[7,5,17,5,20,8,20,16,17,19,7,19,4,16,4,8,7,5], [4,12,20,12], [12,5,12,19], [8,8,16,16], [8,16,16,8]],
	"soup": [[3,13,21,13,18,18,15,20,9,20,6,18,3,13], [7,10,9,7,7,4], [12,10,14,7,12,4], [17,10,19,7,17,4]],
	"furnace": [[4,20,4,9,8,5,16,5,20,9,20,20,4,20], [8,20,8,13,12,10,16,13,16,20], [18,6,18,3,21,3,21,10]],
	"ticket": [[4,7,20,7,20,10,17,12,20,14,20,17,4,17,4,14,7,12,4,10,4,7], [10,9,10,15], [13,10,16,10], [13,14,16,14]],
	"crate": [[4,6,20,6,20,20,4,20,4,6], [4,9,20,9], [4,20,20,9], [4,9,20,20], [9,4,15,4]],
	"plate": [[6,5,18,5,21,9,21,15,18,19,6,19,3,15,3,9,6,5], [9,8,15,8,17,11,17,14,15,16,9,16,7,14,7,11,9,8]],
	"archive": [[6,3,20,3,20,17,17,20,6,20,6,3], [16,20,16,16,20,16], [9,8,17,8], [9,12,16,12], [3,6,3,22,15,22]],
	"shield": [[4,6,12,3,20,6,19,14,16,18,12,21,8,18,5,14,4,6], [8,12,11,15,16,9]],
	"door": [[4,20,7,20,7,7,12,3,17,7,17,20,21,20], [10,20,10,9,14,7,14,20], [12,14,12,15]],
	"heart": [[12,20,4,12,4,7,7,5,10,5,12,8,14,5,17,5,20,7,20,12,12,20], [6,14,11,12,13,15,18,12]],
	"spark": [[14,3,6,13,11,13,9,21,19,10,14,10,14,3], [3,7,6,8], [18,16,21,17]],
	"pan": [[4,9,7,6,14,6,17,9,17,14,14,17,7,17,4,14,4,9], [16,16,21,21,23,19,18,14], [7,11,9,9,13,9]],
	"lock": [[6,10,18,10,18,20,6,20,6,10], [8,10,8,6,10,4,14,4,16,6,16,10], [12,13,12,16]],
}

var motif := ""
var patch_color := Color("6d5649")
var stitch_progress := 1.0:
	set(value):
		stitch_progress = value
		queue_redraw()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func _draw() -> void:
	var origin := size * 0.5
	var radius := minf(size.x, size.y) * 0.46
	var shape := PackedVector2Array()
	for i in 32:
		var angle := TAU * i / 32.0
		shape.append(origin + Vector2.from_angle(angle) * radius * (1.0 + 0.045 * cos(angle * 8)))
	draw_colored_polygon(shape, patch_color)
	for i in 32:
		draw_line(shape[i], shape[(i + 1) % 32], patch_color.darkened(0.40), 1.8, true)
	for i in range(-int(radius) + 4, int(radius) - 3, 3):
		var span := sqrt(maxf(0.0, pow(radius - 4, 2) - i * i))
		draw_line(origin + Vector2(-span, i), origin + Vector2(span, i), Color(1, 0.84, 0.59, 0.09))
	var ink := EMBROIDERY if motif != "lock" else Color("c9bdae")
	for index in int(36 * stitch_progress):
		var angle := -PI * 0.5 + TAU * index / 36.0
		var direction := Vector2.from_angle(angle)
		var end := Vector2.from_angle(angle + 0.10)
		draw_line(origin + direction * (radius - 3), origin + end * (radius - 5), ink, 1.4, true)
	var progress_color := ink
	progress_color.a = clampf((stitch_progress - 0.18) / 0.6, 0.0, 1.0)
	for path in MOTIFS.get(motif, []):
		var points := PackedVector2Array()
		for i in range(0, path.size(), 2):
			points.append(origin + (Vector2(path[i], path[i + 1]) - Vector2(12, 12)) * radius / 17.0)
		draw_polyline(points, progress_color.darkened(0.5), 3.4, true)
		draw_polyline(points, progress_color, 1.9, true)
