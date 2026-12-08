"""Build the reference-shaped Milkfish in Blender and export the Godot asset.

Run inside Blender with --python, or through the Blender MCP add-on.
"""
from math import cos, exp, pi, sin, tau
from pathlib import Path

import bpy
from mathutils import Vector

ROOT = Path(__file__).resolve().parents[1]
COLLECTION_NAME = "LuckyMilkfish"
PROFILE = [
    (.25, .025, .035, .85), (.32, .095, .11, .75),
    (.43, .19, .22, .62), (.57, .31, .36, .43),
    (.76, .44, .49, .25), (.97, .55, .59, .10),
    (1.18, .59, .64, .015), (1.40, .56, .60, -.005),
    (1.63, .46, .47, -.015), (1.83, .37, .38, -.045),
    (2.02, .33, .34, -.09), (2.21, .35, .35, -.12),
    (2.39, .31, .33, -.13), (2.53, .22, .24, -.12),
    (2.60, .11, .13, -.10), (2.625, .018, .020, -.09),
]


def sample(profile, position):
    for i in range(len(profile) - 1):
        a, b = profile[i:i + 2]
        if position <= b[0]:
            before = profile[max(0, i - 1)]
            after = profile[min(len(profile) - 1, i + 2)]
            span = b[0] - a[0]
            u = (position - a[0]) / span
            return tuple(
                (2*u**3 - 3*u*u + 1)*left + (-2*u**3 + 3*u*u)*right
                + (u**3 - 2*u*u + u)*(right - prev)*span/(b[0] - before[0])
                + (u**3 - u*u)*(following - left)*span/(after[0] - a[0])
                for left, right, prev, following in zip(a[1:], b[1:], before[1:], after[1:])
            )
    return profile[-1][1:]


def space(point):
    x, height, depth = point
    return x, -depth, height


def linear(srgb):
    srgb /= 255
    return srgb / 12.92 if srgb < .04045 else ((srgb + .055) / 1.055)**2.4


def color(hex_code):
    return (*(linear(i) for i in bytes.fromhex(hex_code)), 1.0)


def material(name, hex_code, roughness, painted=False):
    mat = bpy.data.materials.new("Milkfish " + name)
    mat.diffuse_color = color(hex_code)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    shader = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    if painted:
        vertex_color = nodes.new("ShaderNodeVertexColor")
        vertex_color.layer_name = "FishPaint"
        mat.node_tree.links.new(vertex_color.outputs["Color"], shader.inputs["Base Color"])
    return mat


def mesh(name, vertices, faces, mat, paint=None):
    import bmesh

    data = bpy.data.meshes.new(name)
    data.from_pydata([space(p) for p in vertices], [], faces)
    data.update()
    bm = bmesh.new()
    bm.from_mesh(data)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    bm.to_mesh(data)
    bm.free()
    data.materials.append(mat)
    for polygon in data.polygons:
        polygon.use_smooth = True
    if paint:
        layer = data.color_attributes.new(name="FishPaint", type="FLOAT_COLOR", domain="POINT")
        data.color_attributes.active_color = layer
        for entry, rgba in zip(layer.data, paint):
            entry.color = rgba
    obj = bpy.data.objects.new(name, data)
    collection.objects.link(obj)
    return obj


def surface(y, angle, rise=0):
    width, depth, back = sample(PROFILE, y)
    return Vector(((width + rise)*sin(angle), y, back - (depth + rise)*cos(angle)))


def connect_rings(vertices, count):
    rows = len(vertices) // count
    faces = [
        (row*count + j, row*count + (j + 1) % count,
         (row + 1)*count + (j + 1) % count, (row + 1)*count + j)
        for row in range(rows - 1) for j in range(count)
    ]
    faces.extend([tuple(reversed(range(count))), tuple(range((rows - 1)*count, rows*count))])
    return faces


def make_body():
    vertices, paint = [], []
    gold, cream = color("efbd32"), color("ffe3a0")
    for row in range(77):
        y = .25 + (2.625 - .25)*row/76
        for j in range(72):
            angle = (j/72 - .5)*tau
            vertices.append(surface(y, angle))
            belly = exp(-(((y - 1.20)/.56)**2 + (angle/.83)**2)**2)
            paint.append(tuple(a + (b-a)*belly for a, b in zip(gold, cream)))
    mesh("MilkfishBody", vertices, connect_rings(vertices, 72),
         material("warm gold skin", "efbd32", .56, painted=True), paint)


def make_fin(name, path, broad_axis, mat):
    vertices = []
    axis = Vector(broad_axis)
    for i in range(29):
        u = i/28
        x, y, z, width, thickness = sample(path, u)
        before = Vector(sample(path, max(0, u - .003))[:3])
        after = Vector(sample(path, min(1, u + .003))[:3])
        length = (after - before).normalized()
        across = (axis - length*axis.dot(length)).normalized()
        normal = length.cross(across)
        for j in range(24):
            angle = j/24*tau
            vertices.append(Vector((x, y, z)) + across*width*cos(angle) + normal*thickness*sin(angle))
    mesh(name, vertices, connect_rings(vertices, 24), mat)


def make_fins():
    gold = material("side fins", "e7ae2b", .61)
    rear = material("dorsal fin", "e6ad32", .61)
    tail = material("tail", "c98b25", .58)
    for side in (-1, 1):
        flipper = [
            (0, side*.32, 1.75, -.065, .069, .056),
            (.25, side*.47, 1.55, -.085, .104, .067),
            (.54, side*.58, 1.32, -.022, .101, .057),
            (.79, side*.61, 1.11, .065, .067, .035),
            (1, side*.57, .98, .14, .009, .009),
        ]
        make_fin(f"PectoralFin{side}", flipper, (0, 0, 1), gold)

        lobe = [
            (0, 0, .29, .78, .117, .081),
            (.28, side*.13, .247, .97, .166, .086),
            (.60, side*.29, .217, 1.17, .160, .068),
            (.83, side*.42, .166, 1.34, .111, .046),
            (1, side*.53, .105, 1.43, .009, .008),
        ]
        make_fin(f"TailFluke{side}", lobe, (1, 0, 0), tail)

    make_fin("DorsalFin", [
        (0, 0, 1.66, .35, .055, .08),
        (.50, 0, 1.54, .54, .065, .132),
        (.75, 0, 1.46, .61, .057, .086),
        (1, 0, 1.39, .61, .003, .005),
    ], (1, 0, 0), rear)


def patch(name, angle, y, rx, ry, offset, mat):
    vertices = [surface(y, angle, offset + .009)]
    for row in range(1, 6):
        r = row/5
        for j in range(40):
            a = j/40*tau
            vertices.append(surface(y + ry*r*sin(a), angle + rx*r*cos(a), offset + .009*(1-r*r)))
    faces = [(0, 1 + j, 1 + (j + 1) % 40) for j in range(40)]
    faces += [(1 + row*40 + j, 1 + (row + 1)*40 + j, 1 + (row + 1)*40 + (j+1)%40, 1 + row*40 + (j+1)%40)
              for row in range(4) for j in range(40)]
    # From Godot's Y-up space x grows right, y grows up, and the face looks down -Z.
    mesh(name, vertices, [tuple(reversed(f)) for f in faces], mat)


def make_face():
    iris = material("moss green eyes", "577147", .43)
    pupil = material("dark pupils", "14261d", .31)
    glint = material("eye glint", "faefd3", .35)
    mouth = material("mouth line", "735025", .64)
    for side in (-1, 1):
        angle = side*.88
        patch(f"Iris{side}", angle, 2.357, .265, .079, .012, iris)
        patch(f"Pupil{side}", angle - side*.027, 2.355, .188, .060, .022, pupil)
        patch(f"EyeGlint{side}", angle - .050, 2.380, .033, .011, .033, glint)

    vertices = []
    for i in range(29):
        u = (i/28)*2 - 1
        height = 2.144 - .014*(1-u*u)
        width = .0065 * max(0, 1-u*u)**.5
        vertices.extend(surface(height + f*width, .47*u, .012) for f in (-1, 1))
    line_faces = [(2*i, 2*i+1, 2*i+3, 2*i+2) for i in range(28)]
    mesh("Mouth", vertices, line_faces, mouth)


scene = bpy.context.scene
old = bpy.data.collections.get(COLLECTION_NAME)
if old is not None:
    for obj in list(old.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.collections.remove(old)
collection = bpy.data.collections.new(COLLECTION_NAME)
scene.collection.children.link(collection)

make_body()
make_fins()
make_face()

out = ROOT / "assets/models/lucky_milkfish.glb"
selection = list(bpy.context.selected_objects)
active = bpy.context.view_layer.objects.active
for obj in selection:
    obj.select_set(False)
for obj in collection.objects:
    obj.select_set(True)
bpy.context.view_layer.objects.active = collection.objects["MilkfishBody"]
try:
    bpy.ops.export_scene.gltf(filepath=str(out), export_format="GLB", use_selection=True)
finally:
    for obj in collection.objects:
        obj.select_set(False)
    for obj in selection:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = active
print(f"Milkfish exported with {len(collection.objects)} parts to {out}")
