extends Control
## Screen-space magic anchored to the painted pot's opening.
const MAGIC_SHADER := preload("res://assets/shaders/origin_cauldron.gdshader")
const MOUTH := Vector2(430, 485)
var charge := 0.0
var rift := 0.0
var time := 0.0
var reduced_motion := false
var glow_material: ShaderMaterial

func _ready() -> void:
	var glow := ColorRect.new()
	glow.position = MOUTH - Vector2(320, 370)
	glow.size = Vector2(640, 500)
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow_material = ShaderMaterial.new()
	glow_material.shader = MAGIC_SHADER
	glow.material = glow_material
	add_child(glow)

func _process(delta: float) -> void:
	if not reduced_motion:
		time += delta
	glow_material.set_shader_parameter("charge", charge)
	glow_material.set_shader_parameter("rift", rift)
	glow_material.set_shader_parameter("clock_time", time)
	queue_redraw()

func _draw() -> void:
	var strength := maxf(charge * 0.8, rift)
	if strength <= 0.001: return
	var cold := smoothstep(0.05, 0.9, rift)
	var color := Color("ffd178").lerp(Color("a6e8ff"), cold)
	var white := Color("fff2c2").lerp(Color("e7faff"), cold)
	# Flecks orbit above the liquid and rise with the vapor; none are emitted from the sky.
	for i in range(64):
		var seed := float(i)
		var travel := fposmod(fposmod(sin(seed * 41.213 + 1.71) * 43758.5453, 1.0) + time * (0.21 + rift * 0.26), 1.0)
		var angle := fposmod(sin(seed * 19.97 + 3.81) * 18327.23, 1.0) * TAU + time * (1.3 + rift * 2.1) + travel * 4.0
		var radius := lerpf(48.0 + fposmod(seed * 28.1, 70.0), 28.0 + rift * 78.0, travel)
		var height := travel * (62.0 + rift * 208.0)
		var point := MOUTH + Vector2(cos(angle) * radius, sin(angle) * radius * 0.17 - height)
		var fade := sin(travel * PI) * strength * (0.48 + 0.42 * sin(seed * 5.17 + time * 2.0) ** 2)
		var spark_radius := 0.8 + fposmod(seed * 0.71, 1.8)
		draw_circle(point, spark_radius * 3.0, Color(color, fade * 0.08), true, -1.0, true)
		draw_circle(point, spark_radius, Color(white, fade * 0.92), true, -1.0, true)
		if i % 9 == 0:
			# Elongated glints are carried upward, like luminous ice crystals.
			var axis := Vector2(-sin(angle) * 0.85, -1.0).normalized()
			draw_line(point - axis * 5.0, point + axis * 2.5, Color(color, fade * 0.66), 1.1, true)
			draw_line(point + axis.orthogonal() * 2.0, point - axis.orthogonal() * 2.0, Color(white, fade * 0.8), 0.9, true)
