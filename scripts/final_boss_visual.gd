extends CharacterBody3D
signal defeated_now
signal defense_hit(amount: float)
signal defense_impact(at: Vector3)
enum DefenseMove { CHASE, WINDUP, LUNGE, RECOVER, STAGGER, PLATE_WINDUP, PLATE_FLIGHT }

const CHASE_SPEED := 7.8
const LUNGE_SPEED := 21.0
const STORY_BODY_RADIUS := 1.25
const COMBAT_BODY_RADIUS := 1.65
const CHASE_STOP_DISTANCE := 2.35
const STRIKE_RANGE := 5.7
const STRIKE_RADIUS := 2.4
const STEP_TIME := 0.34
const PLATE_SPEED := 20.0
const PLATE_WIDTH := 1.65
const LEFT_SHOULDER := Vector3(-0.65, 2.42, 0.0)
const RIGHT_SHOULDER := Vector3(0.65, 2.42, 0.0)
const MagicFX = preload("res://scripts/final_boss_magic_fx.gd")
const PURPLE = Color("d587ff")
var magic_fx: Node3D
var hand_glows: Array[MeshInstance3D] = []
var halo: MeshInstance3D
const CouncilArena = preload("res://scripts/final_hall_arena.gd")


var magic_body: Node3D
var story_hood: Node3D
var magic_core_material: StandardMaterial3D
var magic_core: MeshInstance3D
var spectral_material: ShaderMaterial
var spectral_veil: MeshInstance3D
var magic_sparks: Array[MeshInstance3D] = []
var magic_material: StandardMaterial3D
var defense_target: CharacterBody3D
var defense_move := DefenseMove.CHASE
var move_time := 0.0
var strike_position := Vector3.ZERO
var defense_act := 0
var attack_count := 0
var strike_number := 0
var gambit_armed := false
var hit_flinch := 0.0
var plate_origin := Vector3.ZERO
var plate_end := Vector3.ZERO
var plate_distance := 0.0
var plate_hit := false
var plate_visual: MeshInstance3D
var counter_ring: MeshInstance3D
var warning_zone: MeshInstance3D
var floor_rings: Array[MeshInstance3D] = []
var home_position: Vector3
var model_rest_position: Vector3
var final_bowl_pose := false
var compact_original_visibility: Dictionary = {}
var left_arm_rest: Vector3
var right_arm_rest: Vector3
var left_shoulder_rest: Vector3
var right_shoulder_rest: Vector3
var stride := 0.0
@onready var body_shape: CollisionShape3D = $CollisionShape3D
@onready var model: Node3D = $FinalBossModel
@onready var left_arm: Node3D = $FinalBossModel/LeftArm
@onready var right_arm: Node3D = $FinalBossModel/RightArm

var defending_valves := false
var defense_damage_scale := 1.0
var defense_speed_scale := 1.0
var defense_challenge := false
var place_card_gesture := 0.0
var elapsed:=0.0
var is_boss := true
var defeated := false
var health := 340.0
var combat_target: Node3D
var attack_clock := 2.2
var warning_ring: MeshInstance3D


func start_combat(target: Node3D) -> void:
	if defeated or is_instance_valid(combat_target):
		return
	combat_target = target
	collision_layer = 3
	add_to_group("enemies")


func take_damage(amount: float, _knockback := Vector3.ZERO) -> void:
	if defending_valves:
		if amount > 0.0:
			hit_flinch = 0.14
			MagicFX.hit_spark(self, global_position + Vector3.UP * 1.9, Color("ffe4a3") if defense_act == 2 else Color("e4bcff"), 1.25)
			defense_hit.emit(amount)
		return
	if defeated or not is_instance_valid(combat_target):
		return
	health -= amount
	if amount > 0.0:
		MagicFX.hit_spark(self, global_position + Vector3.UP * 1.9, PURPLE, 1.2)
	if health <= 0.0:
		defeated = true
		remove_from_group("enemies")
		set_deferred("collision_layer", 1)
		if is_instance_valid(warning_ring):
			warning_ring.queue_free()
		defeated_now.emit()


func _combat_tick(delta: float) -> void:
	if defeated or not is_instance_valid(combat_target):
		return
	attack_clock -= delta
	if attack_clock <= 0.65 and not is_instance_valid(warning_ring):
		warning_ring = MeshInstance3D.new()
		var ring := TorusMesh.new()
		ring.inner_radius = 5.1
		ring.outer_radius = 5.35
		warning_ring.mesh = ring
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = Color("f49b36")
		warning_ring.material_override = material
		warning_ring.position.y = 0.10
		add_child(warning_ring)
	if attack_clock <= 0.0:
		if combat_target.global_position.distance_to(global_position) < 5.35:
			combat_target.call("take_damage", 18.0)
		warning_ring.queue_free()
		warning_ring = null
		attack_clock = 2.65

var head_rotation:Vector3
func _ready():
	# Each encounter owns its collision shape; narrative and combat radii differ.
	body_shape.shape = body_shape.shape.duplicate()
	home_position = global_position
	model_rest_position = model.position
	left_arm_rest = left_arm.rotation
	right_arm_rest = right_arm.rotation
	left_shoulder_rest = left_arm.transform * LEFT_SHOULDER
	right_shoulder_rest = right_arm.transform * RIGHT_SHOULDER
	head_rotation=$FinalBossModel/Head.rotation
	_build_magic_body()
	spectral_veil = MeshInstance3D.new()
	var veil_mesh := SphereMesh.new()
	veil_mesh.radius = 0.78
	veil_mesh.height = 2.9
	veil_mesh.radial_segments = 20
	veil_mesh.rings = 10
	spectral_veil.mesh = veil_mesh
	model.add_child(spectral_veil)
	spectral_veil.position = Vector3(0,1.75,0)
	MagicFX.spectral(spectral_veil, Color("c59bf8"), 0.22)
	magic_fx = MagicFX.aura(self)
	magic_fx.hide()
	halo = MagicFX.sigil(model,2.6,Color("b27aff"),Vector3(0,2.5,-0.75),0.85)
	halo.rotation.x=0.0
	halo.hide()
	for arm in [left_arm,right_arm]:
		var g := MagicFX.glow(arm,Vector3(0,1.7,0),2.15,Color(0.85,0.35,1.0,0.9))
		g.material_override.albedo_texture=MagicFX.FLARE
		g.hide()
		hand_glows.append(g)
	add_to_group("final_boss_model")
	for r in [2.5,2.9,3.35]:
		var circle=MeshInstance3D.new()
		var mesh=TorusMesh.new()
		mesh.inner_radius=r-0.012
		mesh.outer_radius=r+0.012
		mesh.rings=96
		mesh.ring_segments=6
		circle.mesh=mesh
		circle.position.y=0.025
		var mat=StandardMaterial3D.new()
		mat.albedo_color=Color("e2be73")
		mat.emission_enabled=true
		mat.emission=Color("bd7d29")
		mat.emission_energy_multiplier=0.4
		circle.material_override=mat
		add_child(circle)
		floor_rings.append(circle)
func _process(delta):
	if not get_tree().paused:
		_combat_tick(delta)
	elapsed+=delta
	$FinalBossModel/Head.rotation=head_rotation+Vector3(0,sin(elapsed*0.7)*0.024,0)
	$FinalBossModel/OrbitPlates.rotation.y=elapsed*0.12
	$FinalBossModel/Sauce.scale.y=1.5+sin(elapsed*1.4)*0.012
	if is_instance_valid(magic_body) and magic_body.visible:
		for i in magic_sparks.size():
			var a: float = elapsed * (0.65 + i * 0.025) + i * 2.4
			magic_sparks[i].position = Vector3(cos(a) * (0.25 + i * 0.007),sin(a*1.3)*0.35,sin(a)*0.30)
		if is_instance_valid(magic_core):
			magic_core.scale = Vector3(1.0+sin(elapsed*2.1)*0.12,1.12+sin(elapsed*1.6)*0.15,1.0+cos(elapsed*2.2)*0.10)
	_animate_defense(delta)
	var active_fx := defending_valves or defense_challenge
	magic_fx.visible = active_fx
	if is_instance_valid(spectral_veil):
		spectral_veil.material_override.set_shader_parameter("opacity",0.42 if active_fx else 0.18)
	var casting := defense_move in [DefenseMove.WINDUP,DefenseMove.PLATE_WINDUP]
	halo.visible = active_fx and model.visible
	halo.material_override.set_shader_parameter("strength",0.88 if casting else 0.32)
	magic_fx.get_node("OrbitSigil").rotation.y = elapsed*0.65
	magic_fx.get_node("MagicLight").light_energy = (1.8 if casting else 0.8)+sin(elapsed*4.0)*0.25
	for g in hand_glows:
		g.visible = active_fx and model.visible
		g.scale = Vector3.ONE*(1.5 if casting else 0.7)*(1.0+sin(elapsed*5.0)*0.13)

func reach_for_place_card() -> void:
	place_card_gesture = 1.45


func set_defense_challenge(active: bool) -> void:
	defense_challenge = active
	_set_defense_move(DefenseMove.STAGGER if active else DefenseMove.CHASE)


func start_valve_defense(target: CharacterBody3D, spawn_position: Vector3) -> void:
	global_position = spawn_position
	reset_physics_interpolation()
	model.rotation = Vector3.ZERO
	defense_target = target
	defending_valves = true
	defense_challenge = false
	defense_act = 0
	attack_count = 0
	strike_number = 0
	gambit_armed = false
	hit_flinch = 0.0
	for ring in floor_rings:
		ring.hide()
	collision_layer = 3
	# Keep both bodies solid throughout the fight (including dodge and charge).
	collision_mask = 1
	(body_shape.shape as CylinderShape3D).radius = COMBAT_BODY_RADIUS
	add_to_group("enemies")
	_set_defense_move(DefenseMove.CHASE, 0.65)


func end_valve_defense() -> void:
	defense_target = null
	(body_shape.shape as CylinderShape3D).radius = STORY_BODY_RADIUS
	gambit_armed = false
	defending_valves = false
	defense_challenge = false
	for ring in floor_rings:
		ring.show()
	_set_defense_move(DefenseMove.CHASE)
	if is_in_group("enemies"):
		remove_from_group("enemies")
	collision_layer = 1


func resume_valve_defense() -> void:
	if defense_move == DefenseMove.STAGGER:
		_set_defense_move(DefenseMove.CHASE, 0.35)


func hold_defense() -> void:
	_set_defense_move(DefenseMove.STAGGER)


func start_final_duel() -> void:
	defense_act = 2
	# The exposed magic core is narrower than the original costume.
	(body_shape.shape as CylinderShape3D).radius = STORY_BODY_RADIUS
	strike_number = 0
	_set_defense_move(DefenseMove.CHASE, 0.35)


func arm_gambit() -> void:
	gambit_armed = true
	strike_number = 0
	_set_defense_move(DefenseMove.CHASE, 0.25)


func is_final_exposed() -> bool:
	return gambit_armed and strike_number == 2 and defense_move == DefenseMove.RECOVER


func tick_valve_defense(delta: float) -> void:
	if not defending_valves or defense_challenge or not is_instance_valid(defense_target):
		return
	move_time -= delta
	if defense_move in [DefenseMove.WINDUP, DefenseMove.PLATE_WINDUP] and is_instance_valid(warning_zone):
		var material := warning_zone.material_override as StandardMaterial3D
		var tint := material.albedo_color
		tint.a = lerpf(0.07, 0.19, 1.0 - clampf(move_time / 0.82, 0.0, 1.0))
		material.albedo_color = tint
	var target_position := defense_target.global_position
	target_position.y = global_position.y
	var offset := target_position - global_position
	match defense_move:
		DefenseMove.CHASE:
			var goal := Vector3(clampf(target_position.x, -CouncilArena.HALF_WIDTH + 2.2, CouncilArena.HALF_WIDTH - 2.2), target_position.y,
					clampf(target_position.z, CouncilArena.NORTH + 2.2, CouncilArena.SOUTH - 2.2))
			if move_time <= 0.0:
				var distance := offset.length()
				var can_lunge := distance <= STRIKE_RANGE and _can_reach(offset, 1.8)
				if defense_act == 0 and distance >= 2.0 and distance <= 14.0 and (not can_lunge or attack_count % 2 == 1):
					var path := _plate_path(goal)
					if not path.is_zero_approx():
						attack_count += 1
						_wind_up_plate(path)
						return
				if can_lunge:
					attack_count += 1
					strike_number = 1
					_wind_up_lunge(goal, 0.82 if defense_act == 0 else 0.72)
					return
			var to_goal := goal - global_position
			var remaining := minf(to_goal.length(), maxf(0.0, offset.length() - CHASE_STOP_DISTANCE))
			velocity = Vector3.ZERO
			if remaining > 0.01:
				var direction := to_goal.normalized()
				_face(direction, minf(1.0, 12.0 * delta))
				var speed := CHASE_SPEED * defense_speed_scale * (1.18 if defense_act == 2 else 1.0)
				velocity = direction * minf(speed, remaining / maxf(delta, 0.001))
				move_and_slide()
		DefenseMove.WINDUP:
			if move_time <= 0.0:
				_set_defense_move(DefenseMove.LUNGE, STEP_TIME)
		DefenseMove.LUNGE:
			var travel := strike_position - global_position
			velocity = travel.normalized() * minf(LUNGE_SPEED, maxf(0.0, travel.length() - 1.05) / maxf(delta, 0.001))
			# Sweep the solid body rather than sliding around the player on impact.
			if move_and_collide(velocity * delta):
				velocity = Vector3.ZERO
			if move_time <= 0.0:
				_finish_lunge(target_position)
		DefenseMove.PLATE_WINDUP:
			if move_time <= 0.0:
				_launch_plate()
		DefenseMove.PLATE_FLIGHT:
			_tick_plate(delta)
		DefenseMove.RECOVER:
			if move_time <= 0.0:
				_set_defense_move(DefenseMove.CHASE, 0.2)


func _wind_up_lunge(goal: Vector3, duration: float) -> void:
	var motion := (goal - global_position).limit_length(7.0)
	strike_position = global_position + motion
	_face(motion, 1.0)
	_set_defense_move(DefenseMove.WINDUP, duration)
	warning_zone.global_position = Vector3(strike_position.x, home_position.y + 0.045, strike_position.z)
	MagicFX.sigil(warning_zone,STRIKE_RADIUS,Color("ff7860"),Vector3.UP*0.04,1.25)
	MagicFX.bolt(self,global_position+Vector3.UP*3.1,strike_position+Vector3.UP*0.2,PURPLE,0.10)


func _finish_lunge(target_position: Vector3) -> void:
	MagicFX.burst(self,strike_position+Vector3.UP*0.11,PURPLE,STRIKE_RADIUS)
	MagicFX.arc_slash(self, strike_position + Vector3.UP * 0.65, global_rotation.y, STRIKE_RADIUS, PURPLE, true)
	defense_impact.emit(strike_position)
	var impact := strike_position - defense_target.global_position
	if Vector2(impact.x, impact.z).length() <= STRIKE_RADIUS and absf(impact.y) < 1.65 and _can_reach(target_position - global_position, 1.25):
		defense_target.take_damage((14.0 if defense_act == 2 else 18.0) * defense_damage_scale)
	if not defending_valves:
		return
	if defense_act == 2 and strike_number == 1:
		strike_number = 2
		_wind_up_lunge(target_position, 0.55)
		return
	_set_defense_move(DefenseMove.RECOVER, 2.45 if gambit_armed else 0.95)
	if is_final_exposed():
		_show_counter_ring()


func _plate_path(goal: Vector3) -> Vector3:
	var origin := global_position + Vector3.UP * 0.84
	var vector := Vector3(goal.x - origin.x, 0.0, goal.z - origin.z)
	if vector.length() < 1.0:
		return Vector3.ZERO
	var endpoint := origin + vector.normalized() * minf(17.0, vector.length() + 1.35)
	var ray := PhysicsRayQueryParameters3D.create(origin, endpoint, 1, [get_rid(), defense_target.get_rid()])
	var obstacle := get_world_3d().direct_space_state.intersect_ray(ray)
	if not obstacle.is_empty():
		var wall: Vector3 = obstacle.position
		if wall.distance_to(origin) < vector.length() - 0.5:
			return Vector3.ZERO
		endpoint = wall - vector.normalized() * 0.15
	return endpoint - origin


func _wind_up_plate(path: Vector3) -> void:
	plate_origin = global_position + Vector3.UP * 0.84
	plate_end = plate_origin + path
	plate_distance = 0.0
	plate_hit = false
	_face(path, 1.0)
	_set_defense_move(DefenseMove.PLATE_WINDUP, 0.77)
	var lane := BoxMesh.new()
	lane.size = Vector3(PLATE_WIDTH, 0.026, path.length())
	warning_zone = _floor_marker(lane, Color(1.0, 0.56, 0.14, 0.46))
	var center := (plate_origin + plate_end) * 0.5
	warning_zone.global_position = Vector3(center.x, home_position.y + 0.047, center.z)
	warning_zone.rotation.y = atan2(path.x, path.z)
	MagicFX.lane(warning_zone,PLATE_WIDTH,path.length(),Color("ffc45c"))
	MagicFX.sigil(warning_zone,0.8,PURPLE,Vector3(0,0.06,-path.length()*0.5))


func _launch_plate() -> void:
	_set_defense_move(DefenseMove.PLATE_FLIGHT)
	var dish := TorusMesh.new()
	dish.inner_radius = 0.22
	dish.outer_radius = 0.72
	plate_visual = _floor_marker(dish, Color(1.0, 0.71, 0.31, 0.94))
	plate_visual.global_position = plate_origin
	plate_visual.rotation.z = 0.23
	MagicFX.glow(plate_visual,Vector3.ZERO,2.8,PURPLE)
	MagicFX.motes(plate_visual,Vector3.ZERO,Color("d8aaff"),0.4,22)
	MagicFX.bolt(self,global_position+Vector3.UP*3.0,plate_origin+Vector3.UP*0.15,PURPLE,0.14)
	var throw_direction := plate_end - plate_origin
	MagicFX.arc_slash(self, plate_origin, atan2(-throw_direction.x, -throw_direction.z), 1.55, PURPLE)


func _tick_plate(delta: float) -> void:
	var path := plate_end - plate_origin
	var direction := path.normalized()
	var previous := plate_visual.global_position
	plate_distance = minf(path.length(), plate_distance + delta * PLATE_SPEED)
	var next := plate_origin + direction * plate_distance
	plate_visual.global_position = next
	defense_impact.emit(next)
	plate_visual.rotation.y += delta * 20.0
	var target := defense_target.global_position
	var target_xz := Vector2(target.x, target.z)
	var closest := Geometry2D.get_closest_point_to_segment(target_xz, Vector2(previous.x, previous.z), Vector2(next.x, next.z))
	if not plate_hit and target_xz.distance_to(closest) <= PLATE_WIDTH * 0.5 and absf(target.y - previous.y) < 1.35:
		plate_hit = true
		MagicFX.burst(self,next,PURPLE,1.25)
		defense_target.take_damage(15.0 * defense_damage_scale)
	if defending_valves and is_instance_valid(plate_visual) and plate_distance >= path.length():
		MagicFX.burst(self,next,PURPLE,1.45)
		_set_defense_move(DefenseMove.RECOVER, 0.87)


func _show_counter_ring() -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 1.58
	ring.outer_radius = 1.75
	counter_ring = _floor_marker(ring, Color(0.67, 1.0, 0.81, 0.94))
	counter_ring.global_position = global_position + Vector3.UP * 0.08


func _can_reach(offset: Vector3, stop_short: float) -> bool:
	var motion := offset.normalized() * maxf(0.0, offset.length() - stop_short)
	if motion.is_zero_approx():
		return true
	# Attack planning checks obstacles, not the opponent we intend to hit.
	# Actual chase and lunge movement still collide with the opponent.
	var query := PhysicsTestMotionParameters3D.new()
	query.from = global_transform
	query.motion = motion
	if is_instance_valid(defense_target):
		query.exclude_bodies = [defense_target.get_rid()]
	return not PhysicsServer3D.body_test_motion(get_rid(), query)


func face_speaker(listener: Node3D, weight := 1.0) -> void:
	if not defending_valves:
		_face(listener.global_position - global_position, weight)


func _face(direction: Vector3, weight: float) -> void:
	if direction.length_squared() > 0.01:
		var local_direction := global_basis.inverse() * direction
		model.rotation.y = lerp_angle(model.rotation.y, atan2(local_direction.x, local_direction.z), weight)


func _set_defense_move(next: DefenseMove, seconds := 0.0) -> void:
	defense_move = next
	move_time = seconds
	velocity = Vector3.ZERO
	if next not in [DefenseMove.LUNGE, DefenseMove.PLATE_FLIGHT]:
		if is_instance_valid(warning_zone):
			warning_zone.hide()
			warning_zone.queue_free()
		warning_zone = null
	if is_instance_valid(plate_visual):
		plate_visual.hide()
		plate_visual.queue_free()
		plate_visual = null
	if is_instance_valid(counter_ring):
		counter_ring.hide()
		counter_ring.queue_free()
		counter_ring = null
	if next == DefenseMove.WINDUP:
		var disc := CylinderMesh.new()
		disc.top_radius = STRIKE_RADIUS
		disc.bottom_radius = STRIKE_RADIUS
		disc.height = 0.025
		warning_zone = _floor_marker(disc, Color(1.0, 0.24, 0.15, 0.47) if defense_act == 2 else Color(1.0, 0.37, 0.18, 0.44))


func _floor_marker(mesh: Mesh, tint: Color) -> MeshInstance3D:
	var marker := MeshInstance3D.new()
	marker.mesh = mesh
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = tint
	marker.material_override = material
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.top_level = true
	add_child(marker)
	return marker


func _animate_defense(delta: float) -> void:
	var moving := defending_valves and defense_move == DefenseMove.CHASE and velocity.length_squared() > 0.25
	stride += delta * clampf(velocity.length() * 2.1, 0.0, 20.0) if moving else 0.0
	var bob := sin(stride) * 0.14 if moving else sin(elapsed * 2.1) * 0.035
	var tilt := 0.0
	var arm := sin(stride) * 0.16 if moving else 0.0
	if defending_valves:
		match defense_move:
			DefenseMove.PLATE_WINDUP:
				tilt = -0.10
				arm = -0.77
			DefenseMove.PLATE_FLIGHT:
				tilt = 0.19
				arm = 0.96
			DefenseMove.WINDUP:
				tilt = -0.16
				arm = -0.95
			DefenseMove.LUNGE, DefenseMove.RECOVER:
				tilt = 0.28
				arm = 0.65
			DefenseMove.STAGGER:
				tilt = -0.24
				arm = -0.32
				bob -= 0.25
	if defending_valves and is_final_exposed():
		tilt = 0.35
		bob -= 0.18
	if not defending_valves and place_card_gesture > 0.0:
		place_card_gesture = maxf(0.0, place_card_gesture - delta)
		arm = sin(place_card_gesture / 1.45 * PI) * -0.52
		tilt = -arm * 0.19
	hit_flinch = maxf(0.0, hit_flinch - delta)
	tilt -= hit_flinch * 0.52
	if final_bowl_pose and not defending_valves:
		arm = 0.92
		tilt = 0.12
	var blend := minf(1.0, delta * 14.0)
	model.position.y = lerpf(model.position.y, model_rest_position.y + bob, blend)
	model.rotation.x = lerpf(model.rotation.x, tilt, blend)
	left_arm.rotation.x = lerpf(left_arm.rotation.x, left_arm_rest.x - arm * 0.45, blend)
	right_arm.rotation.x = lerpf(right_arm.rotation.x, right_arm_rest.x + arm, blend)
	left_arm.position = left_shoulder_rest - left_arm.basis * LEFT_SHOULDER
	right_arm.position = right_shoulder_rest - right_arm.basis * RIGHT_SHOULDER

func _build_magic_body() -> void:
	var head := model.get_node("Head") as Node3D
	# Imported head meshes have an offset from their group origin.
	# Match the actual mesh center instead of spawning the new head at the feet.
	var head_center := (head.get_node("Head_brown_liquid") as MeshInstance3D).position
	magic_body = Node3D.new()
	magic_body.name = "AmorphousMagic"
	head.add_child(magic_body)
	magic_body.position = head_center
	magic_material = StandardMaterial3D.new()
	magic_material.albedo_color = Color("ffe4a6")
	magic_material.emission_enabled = true
	magic_material.emission = Color("ffc25c")
	magic_material.emission_energy_multiplier = 3.2
	for i in 12:
		var spark := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		mesh.radius = 0.026 + (i % 4) * 0.018
		mesh.height = mesh.radius * 2
		mesh.radial_segments = 10
		mesh.rings = 5
		spark.mesh = mesh
		spark.material_override = magic_material
		magic_body.add_child(spark)
		magic_sparks.append(spark)
	# A softly luminous cloud remains visible between the orbiting sparks.
	magic_core = MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.33
	core_mesh.height = 0.66
	core_mesh.radial_segments = 24
	core_mesh.rings = 12
	magic_core.mesh = core_mesh
	magic_core_material = StandardMaterial3D.new()
	magic_core_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	magic_core_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	magic_core_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	magic_core_material.albedo_color = Color(1.0,0.60,0.20,0.28)
	magic_core_material.emission_enabled = true
	magic_core_material.emission = Color("ffb958")
	magic_core_material.emission_energy_multiplier = 0.85
	magic_core.material_override = magic_core_material
	magic_body.add_child(magic_core)
	spectral_material = MagicFX.spectral(magic_core, Color("f5ae62"), 0.86)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ffc05a")
	glow.light_energy = 1.6
	glow.omni_range = 2.6
	magic_body.add_child(glow)
	magic_body.hide()
	# User-approved original character appearance. Do not substitute the face or cloche.
	head.show()
	for part in head.find_children("*", "MeshInstance3D", true, false):
		if not magic_body.is_ancestor_of(part):
			part.show()
	model.get_node("Cloche").show()

func _make_story_hood(center: Vector3) -> Node3D:
	var hood := Node3D.new()
	hood.name = "FittedEmbroideredHood"
	hood.position = center
	# Prefer the sculpted Blender hood; keep the original runtime mesh as the fallback.
	var asset_path := "res://assets/chapter3/artisan_blender/moxi_hood.glb"
	if ResourceLoader.exists(asset_path, "PackedScene"):
		var hood_scene := ResourceLoader.load(asset_path) as PackedScene
		if hood_scene != null:
			var visual := hood_scene.instantiate() as Node3D
			if visual != null:
				visual.name = "BlenderSculptedHood"
				hood.add_child(visual)
				return hood
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color("684052")
	cloth.roughness = 0.88
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("c5a16a")
	gold.metallic = 0.45
	gold.roughness = 0.43
	gold.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rings := [Vector4(.43,.39,.50,.13),Vector4(.28,.50,.58,.19),Vector4(.04,.55,.61,.20),Vector4(-.25,.46,.55,.13),Vector4(-.47,.30,.43,.08),Vector4(-.59,.04,.11,.0),Vector4(-.63,.001,.001,.0)]
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(rings.size()-1):
		for i in 64:
			var a := TAU*i/64.0
			var b := TAU*(i+1)/64.0
			var v0 := _hood_point(a,rings[j])
			var v1 := _hood_point(b,rings[j])
			var v2 := _hood_point(a,rings[j+1])
			var v3 := _hood_point(b,rings[j+1])
			for v in [v0,v2,v1,v1,v2,v3]: shell.add_vertex(v)
	shell.generate_normals()
	shell.index()
	var cover := MeshInstance3D.new()
	cover.mesh = shell.commit()
	cover.material_override = cloth
	hood.add_child(cover)
	# Recessed, dark interior. There is no new physical face or pudding shape.
	var recess := MeshInstance3D.new()
	var recess_mesh := SphereMesh.new()
	recess_mesh.radius = .38
	recess_mesh.height = .76
	recess.mesh = recess_mesh
	recess.position = Vector3(0,-.01,.05)
	recess.scale = Vector3(.91,1.15,.36)
	var interior := StandardMaterial3D.new()
	interior.albedo_color = Color("1e121b")
	interior.roughness = 1.0
	recess.material_override = interior
	hood.add_child(recess)
	var trim := SurfaceTool.new()
	trim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 64:
		var a := TAU*i/64.0
		var b := TAU*(i+1)/64.0
		var outer := Vector4(.435,.395,.505,.13)
		var inner := Vector4(.438,.366,.478,.125)
		for v in [_hood_point(a,outer),_hood_point(a,inner),_hood_point(b,outer),_hood_point(b,outer),_hood_point(a,inner),_hood_point(b,inner)]: trim.add_vertex(v)
	trim.generate_normals()
	var embroidered := MeshInstance3D.new()
	embroidered.mesh = trim.commit()
	embroidered.material_override = gold
	hood.add_child(embroidered)
	return hood


func _hood_point(a: float, r: Vector4) -> Vector3:
	return Vector3(cos(a)*r.y,sin(a)*r.z+pow(maxf(sin(a),0.0),5.0)*r.w,r.x)


func reveal_magic_body() -> void:
	if compact_original_visibility.is_empty():
		for part in model.find_children("*", "Node3D", true, false):
			compact_original_visibility[part] = part.visible
	if is_instance_valid(story_hood):
		story_hood.hide()
	for parent in ["Head","Sauce","LeftArm","RightArm"]:
		for mesh in model.get_node(parent).find_children("*","MeshInstance3D",true,false):
			if magic_body.is_ancestor_of(mesh):
				continue
			if parent == "Head" or parent == "Sauce" or "liquid" in mesh.name or "sauce" in mesh.name:
				mesh.hide()
	model.get_node("Cloche").hide()
	magic_body.show()

func restore_human_body() -> void:
	if compact_original_visibility.is_empty():
		# No reveal was snapshotted (e.g. resumed save): make sure the original
		# head, cloche and arm parts are shown while the magic core stays hidden.
		for parent in ["Head","Sauce","LeftArm","RightArm"]:
			for mesh in model.get_node(parent).find_children("*","MeshInstance3D",true,false):
				if not magic_body.is_ancestor_of(mesh):
					mesh.show()
		model.get_node("Cloche").show()
		if is_instance_valid(magic_body):
			magic_body.hide()
	else:
		for part in compact_original_visibility:
			if is_instance_valid(part): part.visible = compact_original_visibility[part]
		compact_original_visibility.clear()
	final_bowl_pose = false

func release_magic_body(seat: Vector3) -> void:
	var costume: Node3D = model.get_node("Costume")
	# Only the robe travels to the reserved seat; hide the remaining body parts so
	# the restored head/cloche/arms do not linger in mid-air during the tween.
	for child in model.get_children():
		if child is Node3D and child != costume:
			child.hide()
	costume.reparent(get_parent(),true)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(costume,"global_position",seat,1.6)
	tween.tween_property(costume,"scale",Vector3(0.46,0.32,0.46),1.6)
	tween.tween_property(costume,"rotation_degrees",Vector3(12,18,-10),1.6)
	tween.tween_property(magic_material,"emission_energy_multiplier",0.0,1.6)
	tween.tween_property(magic_core_material,"albedo_color:a",0.0,1.6)
	tween.tween_method(func(value: float): spectral_material.set_shader_parameter("dissolve",value),0.0,1.0,1.6)
	tween.tween_property(spectral_material,"shader_parameter/opacity",0.0,1.6)
	tween.tween_method(func(value: float): spectral_veil.material_override.set_shader_parameter("dissolve",value),0.0,1.0,1.6)
	tween.tween_property(magic_core_material,"emission_energy_multiplier",0.0,1.6)
	tween.chain().tween_callback(func():
		magic_body.hide()
		hide()
		collision_layer = 0)
