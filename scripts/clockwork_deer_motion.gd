extends RefCounted
## Rigid mechanical joints, driven by travelled distance rather than input.
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var neck: Node3D
var tail: Node3D
var phase := 0.0
var gait := 0.0
var airborne := 0.0
var clock := 0.0
var bob := 0.0

func bind(model: Node3D) -> void:
	for i in range(4):
		hips.append(model.find_child("Leg%d_Hip" % i, true, false) as Node3D)
		knees.append(model.find_child("Leg%d_Knee" % i, true, false) as Node3D)
	neck = model.find_child("Neck", true, false) as Node3D
	tail = model.find_child("Tail", true, false) as Node3D

func step(speed: float, grounded: bool, vertical_speed: float, delta: float) -> float:
	clock += delta
	var target := clampf(speed / 7.0, 0.0, 1.0) if grounded else 0.0
	var blend := 1.0 - exp(-12.0 * delta)
	gait = lerpf(gait, target, blend)
	airborne = lerpf(airborne, 0.0 if grounded else 1.0, blend)
	if grounded:
		phase = fposmod(phase + speed * delta * TAU / 3.8, TAU)
	var run := smoothstep(3.0, 11.8, speed)
	# Front and rear pairs alternate with a staggered left/right landing.
	var offsets := [0.0, PI, PI, 0.0]
	for i in range(4):
		var front := i % 2 == 0
		var leg_phase: float = phase + float(offsets[i])
		leg_phase += (0.0 if i < 2 else lerpf(0.0, -1.0, run))
		var swing := maxf(0.0, -cos(leg_phase))
		var upper := sin(leg_phase) * lerpf(0.46, 0.85, run) * gait
		var lower := swing * lerpf(0.55, 1.05, run) * gait * (1.0 if front else -1.0)
		var jump_upper := (-0.63 if front else 0.47) if vertical_speed > 0.0 else (-0.18 if front else 0.20)
		var jump_lower := (1.18 if front else -0.82) if vertical_speed > 0.0 else (0.36 if front else -0.30)
		if is_instance_valid(hips[i]):
			hips[i].rotation.x = lerpf(hips[i].rotation.x, lerpf(upper, jump_upper, airborne), blend)
		if is_instance_valid(knees[i]):
			knees[i].rotation.x = lerpf(knees[i].rotation.x, lerpf(lower, jump_lower, airborne), blend)
	if is_instance_valid(neck):
		neck.rotation.x = lerpf(neck.rotation.x, 0.09 * sin(phase * 2.0) * gait + 0.025 * sin(clock * 2.0) * (1.0 - gait) - 0.15 * airborne, blend)
	if is_instance_valid(tail):
		tail.rotation.x = 0.18 * gait * sin(phase) + 0.07 * sin(clock * 3.0)
		tail.rotation.y = 0.12 * sin(clock * 2.6)
	var target_bob := (0.035 + 0.12 * (0.5 + 0.5 * cos(phase * 2.0))) * gait * (1.0 - airborne)
	bob = lerpf(bob, target_bob, blend)
	return bob
