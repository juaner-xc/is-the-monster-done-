import bpy
import math
import random
from mathutils import Vector

ROOT = "C:/Users/ccnan/Desktop/3up/is-the-monster-done--main (2)/is-the-monster-done--main"
OUT_GLB = ROOT + "/assets/models/gacha_machine.glb"
PREVIEW_PNG = "C:/Users/ccnan/CodeBuddy/20261111085040/gacha_machine_preview.png"

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for mesh in list(bpy.data.meshes):
    bpy.data.meshes.remove(mesh)
for curve in list(bpy.data.curves):
    bpy.data.curves.remove(curve)
for mat in list(bpy.data.materials):
    bpy.data.materials.remove(mat)

MODEL_OBJS = []
rng = random.Random(1108)


def register(obj):
    MODEL_OBJS.append(obj)
    return obj


def make_mat(name, rgba, rough=0.5, metal=0.0, transmission=0.0, emission=None):
    m = bpy.data.materials.new(name)
    m.diffuse_color = rgba
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if rgba[3] < 1.0:
        bsdf.inputs["Alpha"].default_value = rgba[3]
        try:
            m.surface_render_method = 'BLENDED'
        except Exception:
            pass
        try:
            m.blend_method = 'BLEND'
        except Exception:
            pass
        try:
            m.show_transparent_back = True
        except Exception:
            pass
    if transmission > 0.0:
        try:
            bsdf.inputs["Transmission Weight"].default_value = transmission
        except Exception:
            pass
        try:
            bsdf.inputs["IOR"].default_value = 1.45
        except Exception:
            pass
    if emission is not None:
        try:
            bsdf.inputs["Emission Color"].default_value = emission
            bsdf.inputs["Emission Strength"].default_value = 0.5
        except Exception:
            pass
    return m


GLASS = make_mat("GlassDome", (0.65, 0.90, 1.0, 0.13), 0.035, 0.0, 0.88)
GLASS_EDGE = make_mat("GlassEdge", (0.78, 0.94, 1.0, 0.58), 0.12, 0.0, 0.35)
WHITE = make_mat("BaseWhite", (0.93, 0.95, 0.96, 1.0), 0.58)
RIB = make_mat("BaseRib", (0.99, 0.99, 0.98, 1.0), 0.52)
CREAM = make_mat("CapsuleCream", (0.98, 0.94, 0.82, 1.0), 0.60)
BLUE = make_mat("CapBlue", (0.08, 0.43, 0.88, 1.0), 0.32, 0.08)
BLUE_DARK = make_mat("BlueDark", (0.035, 0.18, 0.46, 1.0), 0.38, 0.06)
BLUE_LIGHT = make_mat("BlueLight", (0.24, 0.68, 1.0, 1.0), 0.35)
METAL = make_mat("BrushedMetal", (0.64, 0.70, 0.76, 1.0), 0.25, 0.65)
DARK = make_mat("FaceDark", (0.025, 0.035, 0.055, 1.0), 0.32)
SHINE = make_mat("FaceShine", (1.0, 1.0, 1.0, 1.0), 0.18)
PINK = make_mat("TonguePink", (1.0, 0.36, 0.52, 1.0), 0.45)
CAPSULE_COLORS = [
    make_mat("CapsuleRed", (0.95, 0.20, 0.25, 1.0), 0.42),
    make_mat("CapsuleOrange", (1.0, 0.55, 0.12, 1.0), 0.42),
    make_mat("CapsuleYellow", (1.0, 0.84, 0.18, 1.0), 0.42),
    make_mat("CapsuleGreen", (0.16, 0.78, 0.34, 1.0), 0.42),
    make_mat("CapsuleTeal", (0.10, 0.76, 0.78, 1.0), 0.42),
    make_mat("CapsulePurple", (0.60, 0.30, 0.92, 1.0), 0.42),
    make_mat("CapsulePink", (1.0, 0.42, 0.70, 1.0), 0.42),
]


def set_mat(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def sphere(name, loc, scale, mat, seg=24, rings=14):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    set_mat(o, mat)
    return register(o)


def cube(name, loc, scale, mat, bevel=0.0, rot=None):
    bpy.ops.mesh.primitive_cube_add(location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    if rot is not None:
        o.rotation_euler = rot
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel > 0.0:
        mod = o.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 3
    set_mat(o, mat)
    return register(o)


def cylinder(name, loc, radius, depth, mat, radius2=None, vertices=48, bevel=0.0):
    bpy.ops.mesh.primitive_cone_add(
        vertices=vertices,
        radius1=radius,
        radius2=radius if radius2 is None else radius2,
        depth=depth,
        location=loc,
    )
    o = bpy.context.object
    o.name = name
    if bevel > 0.0:
        mod = o.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 3
    set_mat(o, mat)
    return register(o)


def torus(name, loc, major, minor, mat, rot=None):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=48,
        minor_segments=12,
        location=loc,
        major_radius=major,
        minor_radius=minor,
    )
    o = bpy.context.object
    o.name = name
    if rot is not None:
        o.rotation_euler = rot
    set_mat(o, mat)
    return register(o)


def curve_line(name, points, mat, depth=0.012):
    c = bpy.data.curves.new(name, type='CURVE')
    c.dimensions = '3D'
    c.bevel_depth = depth
    c.bevel_resolution = 3
    sp = c.splines.new('BEZIER')
    sp.bezier_points.add(len(points) - 1)
    for bp, co in zip(sp.bezier_points, points):
        bp.co = co
        bp.handle_left_type = 'AUTO'
        bp.handle_right_type = 'AUTO'
    o = bpy.data.objects.new(name, c)
    bpy.context.collection.objects.link(o)
    set_mat(o, mat)
    return register(o)


def two_tone_capsule(name, loc, radius, top_mat, squash=0.92):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=12, radius=radius, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = (1.0, 1.0, squash)
    o.data.materials.append(CREAM)
    o.data.materials.append(top_mat)
    for poly in o.data.polygons:
        poly.material_index = 1 if poly.center.z > 0.015 else 0
    return register(o)


def add_face(cx, cy, cz, r, style):
    front = cy - r * 0.91
    eye_z = cz + r * 0.13
    eye_dx = r * 0.30
    eye_scale = (r * 0.085, r * 0.035, r * 0.105)
    if style == "dot":
        for sx in (-1, 1):
            sphere("FaceEyeDot", (cx + sx * eye_dx, front, eye_z), eye_scale, DARK, 12, 8)
            sphere("FaceEyeShine", (cx + sx * eye_dx - r * 0.025, front - r * 0.02, eye_z + r * 0.035), (r * 0.025, r * 0.012, r * 0.028), SHINE, 8, 6)
        curve_line("FaceSmile", [(cx - r * 0.12, front - r * 0.015, cz - r * 0.16), (cx, front - r * 0.03, cz - r * 0.23), (cx + r * 0.12, front - r * 0.015, cz - r * 0.16)], DARK, r * 0.026)
    elif style == "squint":
        for sx in (-1, 1):
            cube("FaceSquint", (cx + sx * eye_dx, front, eye_z), (r * 0.13, r * 0.018, r * 0.020), DARK)
        curve_line("FaceSmile", [(cx - r * 0.11, front - r * 0.015, cz - r * 0.16), (cx, front - r * 0.03, cz - r * 0.22), (cx + r * 0.11, front - r * 0.015, cz - r * 0.16)], DARK, r * 0.024)
    elif style == "wink":
        sphere("FaceEyeDot", (cx - eye_dx, front, eye_z), eye_scale, DARK, 12, 8)
        cube("FaceWink", (cx + eye_dx, front, eye_z), (r * 0.16, r * 0.018, r * 0.020), DARK)
        curve_line("FaceSmile", [(cx - r * 0.12, front - r * 0.015, cz - r * 0.14), (cx, front - r * 0.035, cz - r * 0.24), (cx + r * 0.12, front - r * 0.015, cz - r * 0.14)], DARK, r * 0.028)
    elif style == "open":
        for sx in (-1, 1):
            sphere("FaceEyeDot", (cx + sx * eye_dx, front, eye_z), eye_scale, DARK, 12, 8)
        sphere("FaceOpenMouth", (cx, front - r * 0.01, cz - r * 0.20), (r * 0.11, r * 0.030, r * 0.14), DARK, 16, 10)
        sphere("FaceTongue", (cx, front - r * 0.03, cz - r * 0.27), (r * 0.06, r * 0.018, r * 0.045), PINK, 12, 8)
    elif style == "sleepy":
        for sx in (-1, 1):
            cube("FaceSleepy", (cx + sx * eye_dx, front, eye_z), (r * 0.15, r * 0.018, r * 0.020), DARK)
        sphere("FaceSleepMouth", (cx, front - r * 0.01, cz - r * 0.19), (r * 0.045, r * 0.025, r * 0.045), DARK, 12, 8)
    else:
        for sx in (-1, 1):
            sphere("FaceEyeDot", (cx + sx * eye_dx, front, eye_z), (r * 0.09, r * 0.035, r * 0.12), DARK, 12, 8)
        curve_line("FaceFlatMouth", [(cx - r * 0.09, front - r * 0.015, cz - r * 0.18), (cx, front - r * 0.02, cz - r * 0.19), (cx + r * 0.09, front - r * 0.015, cz - r * 0.18)], DARK, r * 0.022)


# ---- 白色棱纹底座 ----
cylinder("BaseFoot", (0, 0, 0.09), 1.24, 0.18, BLUE_DARK, radius2=1.18, bevel=0.035)
cylinder("BaseBody", (0, 0, 0.66), 1.10, 1.12, WHITE, radius2=0.99, bevel=0.045)
torus("BaseTopTrim", (0, 0, 1.22), 1.00, 0.070, BLUE)
torus("BaseBottomTrim", (0, 0, 0.18), 1.16, 0.045, BLUE_LIGHT)
for i in range(24):
    a = i * math.tau / 24.0
    r = 1.075
    cube("BaseFlute_%02d" % i, (math.cos(a) * r, math.sin(a) * r, 0.66), (0.055, 0.105, 0.47), RIB, 0.025, (0, 0, a))

# ---- 透明球罩 ----
sphere("GlassDome", (0, 0, 2.38), (1.18, 1.18, 1.18), GLASS, 56, 32)
torus("GlassRim", (0, 0, 1.24), 1.09, 0.075, BLUE)
torus("GlassTopCollar", (0, 0, 3.40), 0.68, 0.065, GLASS_EDGE)
curve_line("GlassHighlightA", [(-0.78, -0.78, 2.62), (-0.62, -0.98, 2.95), (-0.34, -1.07, 3.16)], SHINE, 0.018)
curve_line("GlassHighlightB", [(-0.88, -0.63, 2.20), (-0.82, -0.82, 2.46), (-0.74, -0.93, 2.68)], SHINE, 0.010)

# ---- 球罩内胶囊：几十颗，程序化多表情 ----
CAP_STYLES = ["dot", "squint", "wink", "open", "sleepy", "flat"]
capsule_count = 40
golden = math.pi * (3.0 - math.sqrt(5.0))
for i in range(capsule_count):
    t = (i + 0.5) / capsule_count
    v = 1.0 - 2.0 * t
    ring = math.sqrt(max(0.0, 1.0 - v * v))
    theta = i * golden + rng.uniform(-0.10, 0.10)
    rad = 0.88 + rng.uniform(-0.05, 0.05)
    x = rad * ring * math.cos(theta)
    y = rad * ring * math.sin(theta)
    z = 2.38 + 0.90 * v + rng.uniform(-0.035, 0.035)
    z = max(1.48, min(3.25, z))
    cr = rng.uniform(0.155, 0.190)
    top_mat = CAPSULE_COLORS[i % len(CAPSULE_COLORS)]
    two_tone_capsule("Capsule_%02d" % i, (x, y, z), cr, top_mat, rng.uniform(0.86, 1.00))
    if y < 0.35 or i % 4 == 0:
        add_face(x, y, z, cr, CAP_STYLES[(i + (i // 7)) % len(CAP_STYLES)])

# ---- 蓝色顶盖与旋钮 ----
cylinder("TopCap", (0, 0, 3.50), 0.72, 0.24, BLUE, radius2=0.61, bevel=0.045)
sphere("TopDome", (0, 0, 3.61), (0.59, 0.59, 0.16), BLUE, 40, 18)
torus("TopSeam", (0, 0, 3.40), 0.66, 0.045, BLUE_LIGHT)
cylinder("KnobBase", (0, 0, 3.76), 0.27, 0.14, BLUE_DARK, bevel=0.025)
cylinder("Knob", (0, 0, 3.88), 0.22, 0.16, BLUE, bevel=0.035)
sphere("KnobCap", (0, 0, 3.97), (0.20, 0.20, 0.075), BLUE_LIGHT, 24, 12)
cube("KnobPointer", (0, -0.13, 4.02), (0.035, 0.075, 0.018), WHITE, 0.008)
cube("CoinPlateTop", (0, -0.700, 3.48), (0.24, 0.028, 0.085), METAL, 0.010)
cube("CoinSlot", (0, -0.723, 3.48), (0.135, 0.018, 0.026), DARK, 0.006)

# ---- 正面面板、投币口与出货托盘 ----
cube("FrontPanel", (0, -1.065, 0.74), (0.48, 0.035, 0.30), BLUE, 0.05)
cube("CoinPlate", (0, -1.092, 0.80), (0.20, 0.018, 0.075), METAL, 0.015)
cube("CoinSlotDark", (0, -1.108, 0.80), (0.125, 0.012, 0.020), DARK, 0.006)
cube("DispenserRecess", (0, -1.055, 0.31), (0.66, 0.075, 0.30), BLUE_DARK, 0.05)
cube("TrayFloor", (0, -1.28, 0.18), (0.67, 0.24, 0.045), WHITE, 0.025)
cube("TrayLip", (0, -1.46, 0.25), (0.67, 0.035, 0.10), BLUE, 0.025)
cube("TraySideL", (-0.35, -1.34, 0.24), (0.035, 0.22, 0.10), WHITE, 0.018)
cube("TraySideR", (0.35, -1.34, 0.24), (0.035, 0.22, 0.10), WHITE, 0.018)

# 托盘上的小玩具，保持多表情
for i, (tx, mat, style) in enumerate([
    (-0.30, CAPSULE_COLORS[4], "dot"),
    (0.00, CAPSULE_COLORS[2], "wink"),
    (0.30, CAPSULE_COLORS[6], "open"),
]):
    sphere("TrayToy_%02d" % i, (tx, -1.29, 0.30), (0.13, 0.12, 0.13), mat, 20, 12)
    add_face(tx, -1.29, 0.30, 0.13, style)

# ---- 预览渲染 ----
floor_mat = make_mat("PreviewFloor", (0.28, 0.34, 0.42, 1.0), 0.8)
bpy.ops.mesh.primitive_plane_add(size=12, location=(0, 0, -0.01))
floor = bpy.context.object
floor.name = "PreviewFloor"
set_mat(floor, floor_mat)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 28
scene.render.resolution_x = 1000
scene.render.resolution_y = 1000
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.filepath = PREVIEW_PNG
scene.view_settings.view_transform = 'AgX'

world = scene.world or bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (0.22, 0.29, 0.38, 1.0)
bg.inputs["Strength"].default_value = 0.70

def area_light(name, loc, energy, size, color=(1, 1, 1)):
    data = bpy.data.lights.new(name, type='AREA')
    data.energy = energy
    data.shape = 'DISK'
    data.size = size
    data.color = color
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (Vector((0, 0, 1.8)) - obj.location).to_track_quat('-Z', 'Y').to_euler()
    return obj

area_light("KeyLight", (-4.2, -5.0, 7.0), 850, 5.0)
area_light("FillLight", (4.5, -3.5, 4.5), 420, 4.0, (0.75, 0.88, 1.0))
area_light("RimLight", (0.0, 4.0, 6.0), 520, 3.5, (0.80, 0.92, 1.0))

cam_data = bpy.data.cameras.new("PreviewCamera")
cam = bpy.data.objects.new("PreviewCamera", cam_data)
bpy.context.collection.objects.link(cam)
cam.location = (4.3, -6.4, 4.5)
cam.rotation_euler = (Vector((0, 0, 2.0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
cam_data.lens = 48
scene.camera = cam

bpy.ops.render.render(write_still=True)

# 只导出模型对象，不导出预览相机、灯光、地面
bpy.ops.object.select_all(action='DESELECT')
for obj in MODEL_OBJS:
    obj.select_set(True)
bpy.context.view_layer.objects.active = MODEL_OBJS[0]
bpy.ops.export_scene.gltf(
    filepath=OUT_GLB,
    export_format='GLB',
    export_yup=True,
    export_apply=True,
    use_selection=True,
    export_cameras=False,
    export_lights=False,
)
print("EXPORTED:", OUT_GLB)
print("PREVIEW:", PREVIEW_PNG)
print("MODEL_OBJECTS:", len(MODEL_OBJS))
