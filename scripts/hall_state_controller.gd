extends Node3D

enum HallStage { ARRIVAL, MEMORY_AWAKENED, HISTORY_REVEALED, MAGIC_RESTORED, FINAL_BANQUET }

const TITLES := ["初入大厅", "记忆苏醒", "历史显现", "魔力回流", "最后的宴席"]
const MESSAGES := [
	"",
	"桌边的烛火照出了旧字。去东侧烛台旁查阅王都档案。",
	"失传的研究符文浮现在墙上，东侧实验台已获得魔力。",
	"返程闸正在升起，旧车将手稿匣送往保温灯。革命成功以后，初代一直在寻找末席。",
	"最后一个座位亮了。初代本想留住一份温暖，执念却让末席无法离席。"
]
const GOLD := Color("ffc87d")
const TEAL := Color("91e4db")

var current_stage := HallStage.ARRIVAL
var transition: Tween
var hall
var environment: Environment
var roof_glow: Array[StandardMaterial3D] = []
var wall_glow: StandardMaterial3D
var candle_lights: Array[OmniLight3D] = []
var memory: Node3D
var cloche_marks: Array[Sprite3D] = []
var history: Node3D
var laboratory: Node3D
var transport: Node3D
var finale: Node3D
var dust: ShaderMaterial
var memory_light: OmniLight3D
var lab_light: OmniLight3D
var final_light: OmniLight3D
var gate: Node3D
var flywheel: Node3D
var motes: GPUParticles3D
var chime: AudioStreamPlayer
var mechanism_sound: AudioStreamPlayer3D


func setup(owner, world: Environment) -> void:
	hall = owner
	environment = world
	var roof_materials := {}
	for pattern in ["LuminousFlame*", "RecessedCoveStrip*"]:
		for mesh in hall.get_node("Architecture").find_children(pattern, "MeshInstance3D", true, false):
			var source: StandardMaterial3D = mesh.material_override
			if not roof_materials.has(source):
				var glow := source.duplicate() as StandardMaterial3D
				glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				roof_materials[source] = glow
				roof_glow.append(glow)
			mesh.material_override = roof_materials[source]
	for flame in hall.seat_flames:
		flame.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var wall_fixtures := hall.get_node("Architecture/BlenderArchitecture").find_child("Lighting_Fixtures_Geometry", true, false) as MeshInstance3D
	if wall_fixtures != null:
		for index in wall_fixtures.mesh.get_surface_count():
			var source := wall_fixtures.get_active_material(index) as StandardMaterial3D
			if source != null and source.resource_name == "Warm candle flame":
				wall_glow = source.duplicate() as StandardMaterial3D
				wall_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				wall_fixtures.set_surface_override_material(index, wall_glow)
				break
	_build_dust()
	_build_candles()
	_build_projections()
	_build_magic()
	_build_finale()
	_build_sound()
	var dawn := SpotLight3D.new()
	dawn.position = hall.points.door.position + Vector3(0, 2.8, 0)
	dawn.rotation_degrees = Vector3(-16, 180, 0)
	dawn.light_color = Color("cadbff")
	dawn.light_energy = 1.25
	dawn.spot_range = 14.0
	dawn.spot_angle = 19.0
	add_child(dawn)
	_update_environment(false)
	apply_lighting(0, false, false)


func allows(id: String) -> bool:
	match id:
		"history":
			return current_stage >= HallStage.MEMORY_AWAKENED
		"laboratory":
			return current_stage >= HallStage.HISTORY_REVEALED
		"truth_lamp":
			return current_stage >= HallStage.MAGIC_RESTORED
		"kitchen", "last_seat":
			return current_stage == HallStage.FINAL_BANQUET
	return true


func set_stage(next: HallStage, animate := true) -> void:
	if next == current_stage:
		return
	current_stage = next
	_update_environment(animate)
	hall._dim_lights(hall.rejected_courses if next < HallStage.MAGIC_RESTORED else 0)
	if animate and next != HallStage.ARRIVAL:
		chime.pitch_scale = [1.0, 0.85, 1.0, 0.65, 1.19][next]
		chime.play()
		if next == HallStage.MAGIC_RESTORED:
			mechanism_sound.play()
		hall.show_notice(TITLES[next] + " · " + MESSAGES[next])


func _update_environment(animate: bool) -> void:
	if transition != null:
		transition.kill()
	transition = create_tween().set_parallel().set_trans(Tween.TRANS_SINE) if animate else null
	var seconds := 1.7 if animate else 0.0
	_fade_projection(memory, current_stage >= HallStage.MEMORY_AWAKENED, seconds)
	for mark in cloche_marks:
		_fade_item(mark, current_stage >= HallStage.MEMORY_AWAKENED, seconds)
	_fade_projection(history, current_stage >= HallStage.HISTORY_REVEALED, seconds)
	_fade_projection(laboratory, current_stage >= HallStage.HISTORY_REVEALED, seconds)
	_fade_projection(transport, current_stage >= HallStage.MAGIC_RESTORED, seconds)
	_fade_projection(finale, current_stage >= HallStage.FINAL_BANQUET, seconds)
	var gate_height := 2.7 if current_stage >= HallStage.MAGIC_RESTORED else 0.0
	var grit := [0.46, 0.25, 0.16, 0.07, 0.02][current_stage] as float
	if animate:
		transition.tween_property(gate, "position:y", gate_height, 0.95)
		transition.tween_property(dust, "shader_parameter/dust_amount", grit, seconds)
	else:
		gate.position.y = gate_height
		dust.set_shader_parameter("dust_amount", grit)
	motes.emitting = current_stage >= HallStage.MEMORY_AWAKENED


func _fade_projection(layer: Node3D, enabled: bool, seconds: float) -> void:
	for item in layer.get_children():
		if item.has_meta("lit_alpha"):
			_fade_item(item, enabled, seconds)


func _fade_item(item: Node3D, enabled: bool, seconds: float) -> void:
	var alpha: float = item.get_meta("lit_alpha") if enabled else 0.0
	if seconds > 0:
		transition.tween_property(item, "modulate:a", alpha, seconds).set_delay(item.get_meta("reveal_delay", 0.0))
	else:
		item.set_indexed("modulate:a", alpha)


# The fourteen memories use their own continuous lighting curve. Combat and the
# restored hall keep the original discrete lighting states.
func apply_reveal_lighting(opened: int, total: int) -> Tween:
	var progress := clampf(float(opened) / maxf(1.0, float(total)), 0.0, 1.0)
	var motion := create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var ambient := lerpf(0.29, 0.105, progress)
	var factor := lerpf(0.42, 0.15, progress)
	motion.tween_property(environment, "ambient_light_color", Color("c6a789").lerp(Color("8b91a7"), progress), 0.75)
	_value(motion, environment, "ambient_light_energy", ambient, 0.75)
	for i in hall.hall_lights.size():
		var lamp: Light3D = hall.hall_lights[i]
		var local_factor := factor * (0.66 if lamp is DirectionalLight3D else 1.0)
		_value(motion, lamp, "light_energy", hall.light_levels[i] * local_factor, 0.75)
	# Each third of the story extinguishes another candelabrum. The final one
	# stays faintly lit so the table and host remain legible.
	for i in candle_lights.size():
		var remaining := clampf(1.0 - (progress * 4.0 - float(i)), 0.0, 1.0)
		if i == candle_lights.size() - 1:
			remaining = maxf(remaining, 0.22)
		_value(motion, candle_lights[i], "light_energy", 0.65 * remaining, 0.72)
	for i in hall.seat_flames.size():
		var group := floori(float(i) / 3.0)
		var remaining := clampf(1.0 - (progress * 4.0 - float(group)), 0.0, 1.0)
		if group == candle_lights.size() - 1:
			remaining = maxf(remaining, 0.22)
		var flame: MeshInstance3D = hall.seat_flames[i]
		flame.show()
		_value(motion, flame.material_override, "albedo_color:a", remaining, 0.7)
	for material in roof_glow:
		_value(motion, material, "albedo_color:a", 0.0, 0.65)
	if wall_glow != null:
		_value(motion, wall_glow, "albedo_color:a", 0.0, 0.65)
	# Do not let the older archive stage brighten the room mid-reveal.
	_value(motion, memory_light, "light_energy", 0.0, 0.7)
	_value(motion, lab_light, "light_energy", 0.0, 0.7)
	_value(motion, final_light, "light_energy", 0.0, 0.7)
	return motion


func apply_lighting(rows: int, shutdown: bool, animate := true) -> Tween:
	var motion := create_tween().set_parallel().set_trans(Tween.TRANS_SINE) if animate else null
	var restored := current_stage >= HallStage.MAGIC_RESTORED
	var memory_awake := current_stage >= HallStage.MEMORY_AWAKENED
	var defending: bool = hall.phase == hall.Phase.DEFENSE
	var light_factor := [0.42, 0.48, 0.54, 0.75, 0.84][current_stage] as float
	var ambient_color := Color("9ba7c4").lerp(Color("d1b89c"), light_factor)
	if current_stage == HallStage.ARRIVAL and not defending: ambient_color = Color("c6a789")
	if motion != null:
		motion.tween_property(environment, "ambient_light_color", ambient_color, 1.1)
	else:
		environment.ambient_light_color = ambient_color
	_value(motion, environment, "ambient_light_energy", maxf(0.29 if current_stage == HallStage.ARRIVAL else 0.16, 0.36 * light_factor), 1.0)
	for i in hall.hall_lights.size():
		var lamp: Light3D = hall.hall_lights[i]
		var group: int = i % 3
		var area_factor := light_factor
		if lamp.position.z >= 17 and not lamp is DirectionalLight3D:
			area_factor = maxf(area_factor, 0.28)
		if lamp is DirectionalLight3D:
			area_factor *= 0.66
		if defending and (lamp.position.z < -27.5 or lamp is DirectionalLight3D):
			area_factor = 1.0
		var dim := (0.0 if shutdown else 0.18) if group < rows else 1.0
		if shutdown and group >= rows and group < hall.rejected_courses:
			dim = 0.18
		_value(motion, lamp, "light_energy", hall.light_levels[i] * area_factor * dim, 0.75)
	for i in hall.seat_flames.size():
		var flame: MeshInstance3D = hall.seat_flames[i]
		var lit: bool = (restored or (memory_awake and i in [1, 4, 7]) or (current_stage == HallStage.ARRIVAL and not defending and i in [2, 5, 8])) and (i % 3) >= rows
		flame.show()
		_value(motion, flame.material_override, "albedo_color:a", 1.0 if lit else 0.0, 0.6 + i * 0.03)
	for i in candle_lights.size():
		var lit: bool = (restored or (memory_awake and i < 3)) and 1 >= rows
		_value(motion, candle_lights[i], "light_energy", 0.85 if lit else 0.0, 0.85 + i * 0.14)
	for material in roof_glow:
		_value(motion, material, "albedo_color:a", 1.0 if restored and rows == 0 else 0.0, 0.85)
	if wall_glow != null:
		_value(motion, wall_glow, "albedo_color:a", 1.0 if restored and rows == 0 else 0.0, 0.85)
	_value(motion, memory_light, "light_energy", 0.92 if memory_awake and rows == 0 else 0.0, 1.3)
	_value(motion, lab_light, "light_energy", 1.05 if current_stage >= HallStage.HISTORY_REVEALED and rows == 0 else 0.0, 1.3)
	_value(motion, hall.new_story.station_orbs.history.material_override, "emission_energy_multiplier", 0.75 if memory_awake and rows == 0 else 0.12, 1.3)
	_value(motion, hall.new_story.station_orbs.laboratory.material_override, "emission_energy_multiplier", 0.75 if current_stage >= HallStage.HISTORY_REVEALED and rows == 0 else 0.12, 1.3)
	_value(motion, final_light, "light_energy", 2.4 if current_stage == HallStage.FINAL_BANQUET else 0.0, 2.2)
	return motion


func _value(motion: Tween, target: Object, property: NodePath, value: float, seconds: float) -> void:
	if motion != null:
		motion.tween_property(target, property, value, seconds)
	else:
		target.set_indexed(property, value)


func _process(delta: float) -> void:
	if current_stage >= HallStage.MAGIC_RESTORED and not get_tree().paused:
		flywheel.rotation.z -= delta * 0.72


func _build_dust() -> void:
	var mesh := MeshInstance3D.new()
	var surface := PlaneMesh.new()
	surface.size = Vector2(3.65, 21.96)
	mesh.mesh = surface
	mesh.position = Vector3(0, hall.TABLE_TOP + 0.03, 1)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform float dust_amount = 0.46;
float grit(vec2 uv) { return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453); }
void fragment() {
	vec2 p = UV * vec2(95.0, 580.0);
	float fleck = smoothstep(0.57, 0.9, grit(floor(p)));
	float grain = 1.0 - smoothstep(0.17, 0.51, length(fract(p) - 0.5));
	float edge = smoothstep(0.18, 0.49, abs(UV.x - 0.5));
	ALBEDO = vec3(0.60, 0.51, 0.43);
	ALPHA = dust_amount * (0.23 + edge * 0.3 + fleck * grain * 0.47);
}
"""
	dust = ShaderMaterial.new()
	dust.shader = shader
	mesh.material_override = dust
	add_child(mesh)


func _build_candles() -> void:
	for z in [-7.5, -1.5, 4.5, 10.5]:
		candle_lights.append(_lamp(Vector3(0, hall.TABLE_TOP + 0.68, z), GOLD, 3.7))
	motes = GPUParticles3D.new()
	motes.position = Vector3(0, 1.5, 1)
	motes.amount = 28
	motes.lifetime = 5.0
	motes.visibility_aabb = AABB(Vector3(-4, -2, -13), Vector3(8, 8, 26))
	var drift := ParticleProcessMaterial.new()
	drift.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(1.6, 0.2, 10.5)
	drift.gravity = Vector3(0.02, 0.085, 0.0)
	drift.scale_min = 0.35
	drift.scale_max = 1.0
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.21, 0.72, 1.0])
	ramp.colors = PackedColorArray([Color(GOLD, 0.0), Color(GOLD, 0.72), Color(GOLD, 0.29), Color(GOLD, 0.0)])
	var fade := GradientTexture1D.new()
	fade.gradient = ramp
	drift.color_ramp = fade
	motes.process_material = drift
	var grain := QuadMesh.new()
	grain.size = Vector2(0.038, 0.038)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	glow.vertex_color_use_as_albedo = true
	grain.material = glow
	motes.draw_pass_1 = grain
	add_child(motes)


func _build_projections() -> void:
	memory = _layer("AwakenedMemories")
	history = _layer("RoyalCapital")
	laboratory = _layer("ResearchSigils")
	var seal := _graphic("""<circle cx="128" cy="128" r="113" stroke-dasharray="4 7"/>
	<circle cx="128" cy="128" r="101"/><path d="M128 34l81 141H47zM128 222L47 81h162z"/>
	<circle cx="128" cy="128" r="39"/><path d="M128 97l19 31-19 31-19-31z"/>
	<path d="M128 8v25m0 190v25M8 128h25m190 0h25" stroke-width="4"/>""")
	for i in [0, 2, 9, 13]:
		var cover: MeshInstance3D = hall.dish_covers[i]
		var mark := _projection(memory, seal, Vector3(0, 0.45, 0), 0.64, GOLD, 0.85)
		mark.reparent(cover, false)
		cloche_marks.append(mark)
		mark.rotation.x = -PI * 0.5
	var archive: Node3D = hall.points.history
	_projection(memory, seal, archive.position + Vector3(0, 0.083, 0), 2.65, GOLD, 0.60).rotation.x = -PI * 0.5
	memory_light = _lamp(archive.position + Vector3(0.9, 1.6, 0.75), GOLD, 4.0)
	var writing := Label3D.new()
	writing.text = "旧王都档案"
	writing.font = hall.BANQUET_SERIF
	writing.font_size = 42
	writing.pixel_size = 0.008
	writing.modulate = Color(GOLD, 0.0)
	writing.position = archive.position + Vector3(0.9, 1.92, 0)
	writing.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	memory.add_child(writing)
	writing.set_meta("lit_alpha", 0.92)
	var capital := _graphic("""<path d="M5 183h246M9 173h29v-28h14v-27h11v55h24v-42h17v-19h13V78l11-29 11 29v34h13v19h17v42h24v-55h11v27h14v28h29M34 146l11-11 11 11m145 0 11-11 11 11M117 113h22m-32 22h42m-34 39v-18a13 13 0 0 1 26 0v18"/>
	<path d="M15 196h226m-207 7h181M128 16v19m-9-9h18m50 17v21m-10-10h20M67 52v14m-7-7h14"/>
	<path d="M60 107V89l18 5-18 6m136 7V89l-18 5 18 6" stroke-dasharray="2 4"/>""")
	var revolution := _graphic("""<path d="M12 178q29-32 62-12t60-5t55-3t55-5M30 171v-36l9-12 9 12v31m16-2v-52l11-17 11 17v56m10 0v-43l10-14 10 14v45m22-10v-47l10-13 10 13v41m17 4v-31l11-12 10 12v34m13-4v-31l9-12 9 12v22M128 152V65q32 9 56-7v26q-24 15-56 7"/>
	<path d="M12 188h232m-209 8h197M128 24l9 22 23 3-18 15 4 22-18-12-18 12 4-22-18-15 23-3z" stroke-dasharray="3 4"/>""")
	for side in [-1.0, 1.0]:
		var mural := _projection(history, capital, Vector3(side * 14.0, 5.15, 5.0), 9.4, GOLD, 0.85)
		mural.rotation.y = -side * PI * 0.5
		var overlay := _projection(history, revolution, Vector3(side * 13.92, 4.6, 3.5), 8.9, TEAL, 0.73)
		overlay.rotation.y = mural.rotation.y
		overlay.set_meta("reveal_delay", 0.48)
		var glyphs := _projection(history, seal, Vector3(side * 13.90, 4.35, -4.0), 3.3, TEAL, 0.7)
		glyphs.rotation.y = mural.rotation.y
	var lab: Vector3 = hall.points.laboratory.position
	_projection(laboratory, seal, lab + Vector3(0, 0.083, 0), 3.7, TEAL, 0.58).rotation.x = -PI * 0.5
	lab_light = _lamp(lab + Vector3(0.6, 1.8, 0), TEAL, 4.1)


func _build_magic() -> void:
	transport = _layer("ReturnTrack")
	var circle := _graphic("""<circle cx="128" cy="128" r="122"/><circle cx="128" cy="128" r="113" stroke-dasharray="2 7"/>
	<circle cx="128" cy="128" r="102"/><circle cx="128" cy="128" r="84"/>
	<circle cx="128" cy="128" r="65" stroke-dasharray="7 3"/><path d="M128 26l102 102-102 102L26 128zM128 58l70 70-70 70-70-70zM128 89v78m-39-39h78"/>
	<path d="M128 108l20 20-20 20-20-20zM128 1v22m0 210v22M1 128h22m210 0h22" stroke-width="3"/>""")
	_projection(transport, circle, Vector3(-6.05, 0.094, -4.0), 6.6, TEAL, 0.85).rotation.x = -PI * 0.5
	var mark := _graphic("""<path d="M91 160l37-37 37 37m-57 18 20-20 20 20" stroke-width="8"/>""")
	var start: Vector3 = hall.points.rail.position
	for i in range(1, 9):
		var pos := start.lerp(Vector3(-5.2, 0, -13.0), float(i) / 9.0)
		_projection(transport, mark, pos + Vector3.UP * 0.093, 0.84, TEAL, 0.82).rotation.x = -PI * 0.5
	var machinery := _layer("ReturnGate")
	machinery.position = Vector3(-5.68, 0, -7.4)
	var bronze := Color("806246")
	var iron := Color("343140")
	for side in [-1.0, 1.0]:
		hall._box(machinery, Vector3(0.16, 4.85, 0.23), Vector3(side * 1.03, 2.425, 0), bronze)
		hall._box(machinery, Vector3(0.30, 0.22, 0.43), Vector3(side * 1.03, 0.15, 0), iron)
	hall._box(machinery, Vector3(2.26, 0.25, 0.37), Vector3(0, 4.85, 0), bronze)
	hall._box(machinery, Vector3(2.25, 0.17, 0.32), Vector3(0, 2.28, 0), iron)
	gate = Node3D.new()
	machinery.add_child(gate)
	for i in range(-3, 4):
		hall._box(gate, Vector3(0.085, 1.93, 0.10), Vector3(i * 0.27, 1.08, 0), iron)
	for height in [0.27, 1.85]:
		hall._box(gate, Vector3(1.83, 0.10, 0.16), Vector3(0, height, 0), bronze)
	flywheel = Node3D.new()
	flywheel.position = Vector3(-1.25, 1.59, 0.04)
	machinery.add_child(flywheel)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.36
	rim.outer_radius = 0.48
	rim.rings = 30
	rim.ring_segments = 8
	var wheel := MeshInstance3D.new()
	wheel.mesh = rim
	wheel.rotation.x = PI * 0.5
	wheel.material_override = preload("res://scripts/banquet_detail_models.gd").mat("91704c", 0.64, 0.44)
	flywheel.add_child(wheel)
	for i in 6:
		var spoke: MeshInstance3D = hall._box(flywheel, Vector3(0.08, 0.85, 0.09), Vector3.ZERO, bronze)
		spoke.rotation.z = i * PI / 6


func _build_finale() -> void:
	finale = _layer("EmptyPlaceSetting")
	var coat := _graphic("""<path d="M104 52l-26 14-27 21-22 83 30 13 23-61-3 81q49 16 98 0l-3-81 23 61 30-13-22-83-27-21-26-14-24 18z" fill="#c28a59" fill-opacity=".28" stroke-width="3"/>
	<path d="M104 52l-13 27 34 29 3 95m24-151 13 27-34 29M78 89l-16 76-27-11m143-65 16 76 27-11M88 185q40 13 80 0m-51-103 11 16 11-16" stroke-dasharray="4 3"/>
	<circle cx="138" cy="128" r="2"/><circle cx="138" cy="146" r="2"/><circle cx="138" cy="164" r="2"/>
	<path d="M128 12v25m-12-12h24M15 115h15m-8-8v16m209-13h12m-6-6v12" stroke-width="3"/>""")
	var seat: Vector3 = hall.GUEST_SEAT
	_projection(finale, coat, seat + Vector3(-0.95, 2.35, -0.66), 2.05, GOLD, 0.82).billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	final_light = _lamp(seat + Vector3(-1.46, 1.83, -0.72), Color("ffb467"), 5.8)
	var plate: Vector3 = seat + Vector3(-1.43, hall.TABLE_TOP + 0.048, -0.69)
	hall._round_detail(self, plate, Vector3(0.60, 0.055, 0.60), Color("aa8159"), true)
	hall._round_detail(self, plate + Vector3.UP * 0.025, Vector3(0.51, 0.035, 0.51), Color("ded1b1"), true)
	hall._box(self, Vector3(0.03, 0.025, 0.30), plate + Vector3(0.39, 0.006, 0), Color("b79967"))


func _build_sound() -> void:
	var pcm := PackedByteArray()
	var rate := 16000
	pcm.resize(rate * 2)
	for i in rate:
		var t := float(i) / rate
		var note := sin(TAU * 196.0 * t) + 0.6 * sin(TAU * 294.0 * t) + 0.23 * sin(TAU * 587.0 * t)
		var envelope := minf(t * 26.0, 1.0) * exp(-5.5 * t)
		pcm.encode_s16(i * 2, int(note * envelope * 4800.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.data = pcm
	chime = AudioStreamPlayer.new()
	chime.stream = stream
	chime.volume_db = -12.0
	add_child(chime)
	var motor := PackedByteArray()
	motor.resize(rate * 4)
	for i in rate * 2:
		var t := float(i) / rate
		var cycle := fmod(t * 7.0, 1.0)
		var rumble := sin(TAU * 47.0 * t) + 0.55 * sin(TAU * 93.0 * t)
		var clank := (sin(TAU * 326.0 * t) + sin(TAU * 639.0 * t)) * exp(-19.0 * cycle)
		var envelope := smoothstep(0.0, 0.23, t) * (1.0 - smoothstep(1.1, 2.0, t))
		motor.encode_s16(i * 2, int((rumble * 0.72 + clank * 0.28) * envelope * 6200.0))
	var motor_stream := AudioStreamWAV.new()
	motor_stream.format = AudioStreamWAV.FORMAT_16_BITS
	motor_stream.mix_rate = rate
	motor_stream.data = motor
	mechanism_sound = AudioStreamPlayer3D.new()
	mechanism_sound.position = Vector3(-5.68, 1.55, -7.4)
	mechanism_sound.stream = motor_stream
	mechanism_sound.max_distance = 21.0
	mechanism_sound.unit_size = 5.6
	mechanism_sound.volume_db = -9.0
	add_child(mechanism_sound)


func _layer(label: String) -> Node3D:
	var layer := Node3D.new()
	layer.name = label
	add_child(layer)
	return layer


func _lamp(at: Vector3, tint: Color, reach: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.position = at
	lamp.light_color = tint
	lamp.light_energy = 0.0
	lamp.omni_range = reach
	add_child(lamp)
	return lamp


func _graphic(paths: String) -> Texture2D:
	var image := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 256 256"><g fill="none" stroke="#ffffff" stroke-width="1.6" stroke-linecap="round" stroke-linejoin="round">%s</g></svg>' % paths
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)


func _projection(parent: Node3D, art: Texture2D, at: Vector3, width: float, tint: Color, alpha: float) -> Sprite3D:
	var sprite := Sprite3D.new()
	sprite.texture = art
	sprite.pixel_size = width / art.get_width()
	sprite.position = at
	sprite.modulate = Color(tint, 0.0)
	sprite.set_meta("lit_alpha", alpha)
	sprite.shaded = false
	sprite.double_sided = true
	parent.add_child(sprite)
	return sprite
