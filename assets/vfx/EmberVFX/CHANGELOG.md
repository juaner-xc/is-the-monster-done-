# Changelog

## 1.0.1 - 2026-10-10
- Added a small dismissible note about the full pack: it appears in the demo scene and, if you enable the optional editor plugin, once per project in the editor (6 effects here, 36 in the full pack). It never blocks, takes no input focus, and is skipped in headless runs. The once-per-project flag is stored in `.godot/editor/inkharbor_lite_notes.cfg`.
- New file `lite_upsell.gd` in the addon folder; to remove the note delete it and the demo lines that use it.
- Source project now ships the (optional) editor plugin `plugin.cfg` + `plugin.gd`, as the asset-store package already did. No change to effects, shaders or scripts.

## 1.0.0 - 2026-10-10
- First release: 6 effects (Campfire, Fireball, Arcane Burst, Lightning Strike, Heal Aura, Ice Shatter), `EmberFXLite`, `EmberCatalogLite`, 7 shaders, demo scene.
