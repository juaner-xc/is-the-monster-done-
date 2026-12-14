extends "res://scripts/town_resident.gd"

const HISS_SHADER := preload("res://assets/shaders/maodie_hiss_face.gdshader")
const HISS_TEXTURE := preload("res://assets/models/maodie_hiss_face.png")
const HISS_SOUND := preload("res://assets/Audio/maodie_hiss.wav")

var _face: MeshInstance3D
var _neutral_override: Material
var _hiss_material: ShaderMaterial
var _hiss_audio: AudioStreamPlayer3D


func _ready() -> void:
	super._ready()
	if _body != null:
		_match_coat_to_face()
		_face = _body.find_child("Face plate*", true, false) as MeshInstance3D
		if _face != null:
			var neutral := _face.get_active_material(0) as StandardMaterial3D
			if neutral != null and neutral.albedo_texture != null:
				_neutral_override = _face.get_surface_override_material(0)
				_hiss_material = ShaderMaterial.new()
				_hiss_material.shader = HISS_SHADER
				_hiss_material.set_shader_parameter("face_mask", neutral.albedo_texture)
				_hiss_material.set_shader_parameter("face_tint", neutral.albedo_color)
				_hiss_material.set_shader_parameter("hiss_face", HISS_TEXTURE)

	var hiss_stream := HISS_SOUND.duplicate() as AudioStreamWAV
	hiss_stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	_hiss_audio = AudioStreamPlayer3D.new()
	_hiss_audio.name = "HissAudio"
	_hiss_audio.stream = hiss_stream
	_hiss_audio.position.y = target_height * 0.78
	_hiss_audio.unit_size = 2.0
	_hiss_audio.max_distance = 8.0
	_hiss_audio.volume_db = -9.0
	_hiss_audio.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_hiss_audio)


func _match_coat_to_face() -> void:
	var coat := _body.find_child("White Fold*sculpted*", true, false) as MeshInstance3D
	if coat == null:
		return
	var source := coat.get_active_material(0) as StandardMaterial3D
	if source == null:
		return
	var material := source.duplicate() as StandardMaterial3D
	material.albedo_color = Color("#ded9d0")
	material.metallic_specular = 0.22
	coat.set_surface_override_material(0, material)


func _open_dialogue() -> void:
	if _open:
		return
	super._open_dialogue()
	if not _open:
		return
	if _hiss_material != null:
		_face.set_surface_override_material(0, _hiss_material)
	_hiss_audio.play()


func _close() -> void:
	if _hiss_material != null:
		_face.set_surface_override_material(0, _neutral_override)
	_hiss_audio.stop()
	super._close()
