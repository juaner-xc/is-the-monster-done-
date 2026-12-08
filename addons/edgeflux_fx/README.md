# EDGEFLUX Lite - Melee Combat VFX for Godot 4

![EDGEFLUX Lite - Melee Combat VFX for Godot 4](media/lite_sword_studio.gif)

*Part of the [Free Godot 4 VFX](https://github.com/kai777123/godot-4-free-vfx) collection, MIT licensed.*

<!-- vfxpack:rate -->
If this free pack saved you time, a quick rating on itch helps other Godot devs find it:
https://gennai.itch.io/edgeflux-lite/rate?utm_source=godot_assetlib&utm_medium=description&utm_campaign=sword
<!-- /vfxpack:rate -->

Free version of EDGEFLUX. Includes three 3D effects and three presets (listed under "What's included").

## What the Full version adds

- 8 more 3D effects (11 in total): thrust, claws, flying slash that stops on collision,
  blade clash / parry, energy shield, ground slam, charge-up and dash
- Energy shields in four shapes (sphere, dome, wall, disc) with hex cells, hit ripples,
  forming and shattering
- Ground slam with cracks and debris, charge-up that gathers and releases, dash speed lines
- 5 2D effects (weapon trail, slash, hit, shield, ground slam; side view and top-down)
  with an optional pixel-art mode
- 33 ready-made presets (26 3D + 7 2D) and 8 colour palettes, against 3 presets and 2 palettes here
- One-line spawn helpers (`Edgeflux.hit(preset, parent, point, normal)`) that free themselves
- Demo project with a 3D showcase, a 2D showcase and a click-to-strike playground, plus an
  addon-only zip

Full version: https://gennai.itch.io/edgeflux-melee-combat-vfx?utm_source=godot_assetlib&utm_medium=description&utm_campaign=sword

## What's included

- `EdgefluxWeaponTrail3D` - sword / weapon trail sampled in world space, smoothed for fast swings,
  styles GLOW / ENERGY / SOFT / ARCANE / SOLID
- `EdgefluxSlash3D` - one-shot slash arc: crescent, wide, spin, cross and double shapes
- `EdgefluxHit3D` - hit flash, ring, sparks and light pulse: spark, critical, blunt and magic styles
- Presets: `presets/3d/trail_steel.tscn`, `presets/3d/slash_crescent_azure.tscn`,
  `presets/3d/hit_spark_steel.tscn`, palettes steel and azure

Godot 4.4 or newer. Forward+, Mobile and Compatibility (Web).
MIT licensed (see [LICENSE](LICENSE)).

## Install

Copy `project/addons/edgeflux_fx/` into your project. The nodes appear in the Add Node dialog
(search "Edgeflux"). Open `project/` in Godot to run the demo (Space: pause).

## Quick start

```gdscript
# Trail: add EdgefluxWeaponTrail3D under the blade, then set the blade ends.
trail.base_offset = Vector3(0, 0.2, 0)
trail.tip_offset = Vector3(0, 1.1, 0)
trail.auto_emit_speed = 4.0      # draw only while swinging

$Slash.slash()                   # slash(true) sweeps the other way
$Hit.hit(point, normal)
```

Scale a node to scale everything it draws. Swap `palette` to recolour. Every node previews in the
editor (`preview_in_editor`).

## The full version

EDGEFLUX adds thrusts, claws, flying slashes that stop on collision, blade clashes / parries,
hex-cell energy shields (sphere, dome, wall, disc) with ripples and shattering, ground slams with
cracks and debris, charge-ups, dashes, 2D versions with a pixel-art mode, 33 presets, 8 palettes
and a browser demo.
https://gennai.itch.io/edgeflux-melee-combat-vfx?utm_source=godot_assetlib&utm_medium=description&utm_campaign=sword

## Support

If something breaks or you have a question, leave a comment on its itch page and I will answer.

## Changelog

- 1.0.3 - README only (nothing else changed): a short Rating section with the itch page link.
- 1.0.2 - Added a link to the full version: the section above and a small button in the
  bottom-right corner of the demo. The effects are unchanged.
- 1.0.1 - No changes to the Lite (version number matches the full pack).
- 1.0 - First release.

## More free Godot 4 VFX

The other free samples are listed in the [Free Godot 4 VFX](https://github.com/kai777123/godot-4-free-vfx) collection, and each one has its own repository, like this one.

## Guides

- [How to make a sword trail and slash effect in Godot 4](https://kai777123.github.io/gennai-vfx/sword-trail-godot-4.html): a fading ribbon from the blade's base and tip, smoothing and slashes.
- [Sword trail and slash in Godot 4](https://kai777123.github.io/gennai-vfx/vfx/sword-trail-and-slash-godot-4.html): with a demo that runs in the page.
- [Why effects look different in Godot 4's Compatibility renderer and Web exports](https://kai777123.github.io/gennai-vfx/compatibility-renderer-vfx-godot-4.html): this sample runs on Forward+, Mobile and Compatibility, and this page shows what changes between them and why.
- All guides and the full list of packs: [kai777123.github.io/gennai-vfx](https://kai777123.github.io/gennai-vfx/)
