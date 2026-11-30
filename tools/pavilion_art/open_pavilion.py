"""Open the game-ready stage in Blender with its village atlas packed."""
from pathlib import Path
import bpy
from mathutils import Vector

folder = Path(__file__).resolve().parent
model = folder.parents[1] / "assets/town_props/stage/winds_pavilion.glb"
source = folder / "Winds Pavilion.blend"
if source.exists():
    bpy.ops.wm.open_mainfile(filepath=str(source))
else:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(model))
    bpy.ops.file.pack_all()
    for area in bpy.context.screen.areas:
        if area.type == "VIEW_3D":
            view = area.spaces.active
            view.shading.color_type = "TEXTURE"
            view.region_3d.view_location = (0, 0, 3.9)
            view.region_3d.view_distance = 20
            view.region_3d.view_rotation = Vector((-.42, 1, -.22)).to_track_quat("-Z", "Y")
    bpy.ops.wm.save_as_mainfile(filepath=str(source))
