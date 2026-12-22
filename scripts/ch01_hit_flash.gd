extends MeshInstance3D

var elapsed := 1.0
var flash_material: ShaderMaterial

func prepare(shared_mesh: QuadMesh, shader: Shader) -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	mesh = shared_mesh
	flash_material = ShaderMaterial.new()
	flash_material.shader = shader
	material_override = flash_material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	set_process(false)

func burst(at: Vector3) -> void:
	global_position = at
	elapsed = 0.0
	flash_material.set_shader_parameter("progress", 0.0)
	show()
	set_process(true)
	_face_camera()
	reset_physics_interpolation()

func _face_camera() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		global_basis = camera.global_basis.orthonormalized()

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= 0.30:
		hide()
		set_process(false)
		return
	_face_camera()
	flash_material.set_shader_parameter("progress", elapsed / 0.30)
