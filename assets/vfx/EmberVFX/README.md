# Ember VFX 3D Lite for Godot 4

**This Lite has 6 effects. The full pack has 36 (portal, shield bubble, teleport beam): https://inkharbor.itch.io/ember-vfx-3d**

Six free 3D particle effects for Godot 4: campfire, fireball, arcane burst, lightning strike, heal aura and ice shatter. Each is a normal scene (`GPUParticles3D` + spatial shaders) with a small `EmberFXLite` script on the root: `play()`, `stop()`, `intensity`, `tint`, auto-free.

There are no textures, models or audio in the effects. Flames, rings, bolts, glows and puffs are drawn in the fragment shader. Free for personal and commercial games (see `LICENSE.txt`).

Made for and checked on **Godot 4.7 stable** (see "Tested" below).

## What is included

```
addons/ember_vfx_3d_lite/
  ember_fx_lite.gd         EmberFXLite: root script of every effect (class_name EmberFXLite)
  ember_catalog_lite.gd    EmberCatalogLite: list of the 6 effects, spawn by id
  lite_upsell.gd           the small "full pack" note (demo and optional plugin)
  plugin.cfg, plugin.gd    optional editor plugin (shows the note once per project)
  effects/*.tscn           campfire, fireball, arcane_burst, lightning_strike, heal_aura, ice_shatter
  shaders/                 7 shaders + 2 shared .gdshaderinc files
demo/                      showcase scene (not needed in your game)
```

## Install

1. Copy `addons/ember_vfx_3d_lite/` into your project's `addons/` folder. Nothing to enable (the plugin is optional).
2. Open the editor once so Godot registers the `class_name` scripts.
3. Drag a scene from `addons/ember_vfx_3d_lite/effects/` into your level, or spawn from code.

Open this folder as a project and press F5 for the demo: pick an effect, click the floor to spawn it, change tint, intensity and speed, right-drag to orbit, wheel to zoom.

## Use

```gdscript
# One-shot spawn: plays, then frees itself.
EmberFXLite.spawn(preload("res://addons/ember_vfx_3d_lite/effects/explosion_fireball.tscn"), self, hit_point)

# By id, with options (any EmberFXLite property).
EmberCatalogLite.spawn("elemental_ice_shatter", self, pos, {"intensity": 1.5, "tint": Color.CYAN})

# A scene placed in the editor: set Autoplay, then control it from code.
$Campfire.stop()      # particles already alive finish, then `finished` fires
$Campfire.play()
```

Main properties: `autoplay`, `one_shot`, `duration`, `repeat`, `repeat_delay`, `intensity`, `tint`, `speed`, `use_lights`, `world_space`, `ground_clip`.

## The full-pack note

The demo scene shows a small dismissible note about the full pack. If you enable the optional **Ember VFX 3D Lite** plugin (Project Settings > Plugins) it shows the same note once per project in the editor (never in a headless run); the once-only flag is stored in `.godot/editor/inkharbor_lite_notes.cfg`. It never blocks anything. To remove it, delete `lite_upsell.gd` and the demo lines that use it.

## Coexists with the full pack

Everything is renamed (`EmberFXLite`, `EmberCatalogLite`, `ember_vfx_3d_lite/`), so Lite and the full Ember VFX 3D can sit in the same project.

## What the full pack adds

- 36 effects instead of 6: blaze, torch, flamethrower, blast shockwave, small pop, smoke, sparks, embers, charge-up, orbs, portal, shield bubble, teleport beam, frost nova, lightning arc, poison cloud, steam, water splash, hit impacts (bullet, sword, ground slam, muzzle flash), pickup, ambient (ash, fireflies, leaves, sparkles, snow).
- 9 shaders (adds leaf, portal and shield).
- Full `EmberCatalog` with categories, and a larger demo.

## Caveats

- Lights (flash, flicker) are real `OmniLight3D` nodes. Turn off `use_lights` on low-end targets.
- The effects are designed for a dark or mid-tone scene with glow enabled in your `WorldEnvironment`; the demo uses filmic tonemapping and glow.
- Particles are in local space by default (scaling the node scales the effect). Turn on `world_space` for trails behind a moving emitter.

## Tested

Godot 4.7 stable (official, Windows, NVIDIA GeForce RTX 2060, 2026-10-10): the project imports headless with no errors or warnings, and the demo ran windowed through all 6 effects in **Forward+, Mobile and Compatibility** with no errors or warnings in the console.

Not tested: other Godot versions, other GPUs, Linux/macOS, web, Android/iOS, performance on low-end hardware, use inside your own scenes and lighting. Provided as is.

## How it was made

The effect scenes were built from particle settings and shader code. The code and text were written with AI assistance (AI disclosure: Code, Text, Graphics). The cover and GIFs are captures of the demo scene in this package, not mockups. No third-party assets.
