@tool
@icon("res://addons/atmolux_fx/icons/palette.svg")
class_name AtmoluxPalette
extends Resource
## Colours shared by shafts, god rays, dust, fireflies, pollen, leaves, haze, steam,
## bubbles and sparkles.
##
## The rule this resource enforces: **the light is brighter than the air it goes through.**
## A shaft is only a shaft because it is lighter than the haze around it, so apply_to()
## pushes `light` up to at least LIGHT_RISE above `haze` in value before the shaders see
## it. A palette whose light is as dim as its haze draws a grey stripe, not a light.
##
## Set the mood with `light`, `haze` and `shade`: warm light in cool shade is the attic,
## blue light in near-black shade is the moonlit forest.

## How much brighter in value `light` is forced to be than `haze`.
const LIGHT_RISE: float = 0.25

## The light itself: the beam of a shaft, the arms of god rays, a moon pillar.
@export var light: Color = Color(1.0, 0.86, 0.58)
## The soft light at the opening and the pool on the floor, a little paler than `light`.
@export var glow: Color = Color(1.0, 0.92, 0.75)
## Dust lit inside the beam. Nearly white: a mote is a tiny mirror of the light.
@export var mote: Color = Color(1.0, 0.95, 0.82)
## Haze, steam and mist (alpha = density). Cool, so the warm light reads against it.
@export var haze: Color = Color(0.62, 0.66, 0.74, 0.35)
## Fireflies, pollen, sparkles, bubbles, leaves: the things that are not the light.
@export var particle: Color = Color(1.0, 0.9, 0.6)
## The tint of the dark side: the ambient colour the unlit parts lean towards.
@export var shade: Color = Color(0.25, 0.3, 0.42)
## Multiplier for everything that emits. 1 is the measured default; the moon palettes
## sit a little under it.
@export_range(0.0, 4.0, 0.01) var brightness: float = 1.0


## `light` pushed up to at least LIGHT_RISE above `haze` in value, which is what the
## shaders get.
func light_bright() -> Color:
	var c: Color = light
	var want: float = minf(haze.v + LIGHT_RISE, 1.0)
	if c.v >= want:
		return c
	return Color.from_hsv(c.h, c.s, want, c.a)


func apply_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("ax_col_light", light_bright())
	mat.set_shader_parameter("ax_col_glow", glow)
	mat.set_shader_parameter("ax_col_mote", mote)
	mat.set_shader_parameter("ax_col_haze", haze)
	mat.set_shader_parameter("ax_col_particle", particle)
	mat.set_shader_parameter("ax_col_shade", shade)
	mat.set_shader_parameter("ax_brightness", brightness)
