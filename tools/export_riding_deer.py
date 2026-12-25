"""Export articulated riding variant from the unchanged curio workshop source."""
import bpy
from pathlib import Path
from mathutils import Vector, Matrix

OUT = Path(__file__).resolve().parent.parent / "assets/town_props/curio"
source = bpy.data.collections["04 Caramel Clockwork Reindeer"]
offset = Vector((-9.35, 1.45, .76))
factor = .78
scene = bpy.context.scene
coll = bpy.data.collections.new("Riding deer export")
scene.collection.children.link(coll)

def pivot(name, position, parent=None):
    ob = bpy.data.objects.new(name, None)
    coll.objects.link(ob)
    ob.parent = parent
    ob.location = Vector(position) - (parent.matrix_world.translation if parent else Vector())
    bpy.context.view_layer.update()
    return ob

root = pivot("DeerRig", (0,0,0))
groups = {}
def part(name, pos, parent):
    node = pivot(name, pos, parent)
    groups[name] = (node, [])
    return node
part("Body", (0,0,0), root)
part("Neck", (0,-.66,1.60), root)
part("Tail", (0,.88,1.72), root)
for i, (side, yy) in enumerate([(-1,-.66),(-1,.66),(1,-.66),(1,.66)]):
    hip = (side*.42,yy,1.39)
    knee = (side*.40,yy+(.18 if yy<0 else -.20),.78)
    upper = part(f"Leg{i}_Hip",hip,root)
    part(f"Leg{i}_Knee",knee,upper)

for obj in source.objects:
    n = obj.name.split(".")[0]
    pos = (obj.location - offset) / factor
    side = 0 if pos.x < 0 else 2
    i = side + (0 if pos.y < 0 else 1)
    if n in ("Round shoulder gear","Carved upper leg","Gear ring","Gear rivet"):
        key = f"Leg{i}_Hip"
    elif n in ("Hinged knee gear","Bronze lower leg","Hoof"):
        key = f"Leg{i}_Knee"
    elif n in ("Neck","Head","Muzzle","Nose","Wooden ear","Eyes","Eye glint","Antler main branch","Antler tine","Neck harness","Festive bell","Bell clapper"):
        key = "Neck"
    elif n == "Tail":
        key = "Tail"
    else:
        key = "Body"
    duplicate = obj.copy()
    duplicate.data = obj.data.copy()
    coll.objects.link(duplicate)
    duplicate.location = pos
    duplicate.scale /= factor
    groups[key][1].append(duplicate)

for name,(node,objects) in groups.items():
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objects: ob.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.object.convert(target="MESH")
    bpy.ops.object.join()
    mesh = bpy.context.object
    mesh.name = name + "_Mesh"
    world = mesh.matrix_world.copy()
    mesh.parent = node
    mesh.matrix_world = world

bpy.ops.object.select_all(action="DESELECT")
for ob in coll.objects: ob.select_set(True)
bpy.context.view_layer.objects.active = root
bpy.ops.export_scene.gltf(filepath=str(OUT/"caramel_clockwork_deer_riding.glb"), export_format="GLB", use_selection=True, export_apply=True)
print("Riding deer export complete")

# Blender can include inactive source scenes; expose only the actual articulated deer.
import json, struct
path = OUT / "caramel_clockwork_deer_riding.glb"
raw = path.read_bytes()
size = struct.unpack_from("<I", raw, 12)[0]
data = json.loads(raw[20:20+size])
idx = next(i for i,n in enumerate(data["nodes"]) if n.get("name") == "DeerRig")
data["scenes"] = [{"name":"RidingDeer","nodes":[idx]}]
data["scene"] = 0
for n in data["nodes"]:
    if n.get("name") in ("Neck.001","Tail.001","Body.001"):
        n["name"] = n["name"].split(".")[0]
encoded = json.dumps(data,separators=(",",":")).encode()
encoded += b" " * (-len(encoded)%4)
rest = raw[20+size:]
path.write_bytes(struct.pack("<4sII",b"glTF",2,20+len(encoded)+len(rest))+struct.pack("<II",len(encoded),0x4e4f534a)+encoded+rest)
