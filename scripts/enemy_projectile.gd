extends Area3D

const EMBER := preload("res://scripts/chapter2/ch02_ember_vfx.gd")
var _ember_lava := false
var _impact_done := false


var direction := Vector3.FORWARD
var speed := 9.0
var damage := 10.0
var lifetime := 4.0


func _ready() -> void:
	add_to_group("death_clear_projectiles")
	process_mode = Node.PROCESS_MODE_PAUSABLE
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	body_entered.connect(_on_body_entered)


func configure(start_position: Vector3, travel_direction: Vector3, new_damage: float, new_speed: float, color: Color) -> void:
	global_position = start_position
	direction = travel_direction.normalized()
	damage = new_damage
	speed = new_speed
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color * 0.7
	$Mesh.material_override = material


func enable_ember_lava() -> void:
	_ember_lava = true
	EMBER.attach_lava(self, direction)


func _lava_impact(body: Node = null) -> void:
	if not _ember_lava or _impact_done:
		return
	_impact_done = true
	# Deferred visual spawn only: damage and Area3D collision stay on the original path.
	var root := get_tree().current_scene as Node3D
	if root == null:
		return
	var from := global_position
	var exclude: Array[RID] = []
	if body is CollisionObject3D:
		exclude.append(body.get_rid())
	var query := PhysicsRayQueryParameters3D.create(from, from - Vector3.UP * 4.0, 1, exclude)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var floor_at: Vector3 = hit.get("position", from - Vector3.UP * 99.0)
	EMBER.lava_hit.call_deferred(root, from, floor_at)


func _physics_process(delta: float) -> void:
	global_position += direction * speed * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player") and body.has_method("take_damage"):
		if _ember_lava:
			_lava_impact(body)
		body.take_damage(damage)
		queue_free()
