extends "res://scripts/player.gd"


func _guard_foot_dust_enabled() -> bool:
	return true


# 试炼场只在身后留一小撮淡蓝灰滑尘，不做脚边大团扬尘。
func _configure_guard_foot_dust(dust: TerraluxFootfall3D) -> void:
	dust.life = 0.9
	dust.opacity = 0.45
	dust.dust_amount = 1.1
	dust.step_puffs = 6
	dust.step_radius = 0.28
	dust.step_rise = 0.16
	dust.skid_puffs = 8
	dust.skid_length = 0.9
	dust.skid_width = 0.22
	dust.grit_count = 0
	dust.grit_life = 0.5
	var surf: TerraluxSurfaces = dust.surfaces
	surf.overrides[GUARD_FOOT_SURFACE] = {
		"ground": Color(0.56, 0.63, 0.70),
		"dust": Color(0.70, 0.79, 0.88),
		"chips": 0.05,
		"grain": 0.3,
		"dust_amount": 1.2,
		"dust_rise": 0.4,
		"dust_drift": 1.0,
		"dust_life": 1.2,
		"bounce": 0.1,
		"gravity": 1.0,
		"duration": 1.8,
	}
