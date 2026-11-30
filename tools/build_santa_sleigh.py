import bpy
import math
from mathutils import Vector

OUT_GLB = "C:/Users/ccnan/CodeBuddy/20261111085040/santa_sleigh.glb"
PREVIEW_PNG = "C:/Users/ccnan/CodeBuddy/20261111085040/santa_sleigh_preview.png"

bpy.ops.object.select_all(action='SELECT')
bpy.ops.object.delete(use_global=False)
for mesh in list(bpy.data.meshes):
    bpy.data.meshes.remove(mesh)
for curve in list(bpy.data.curves):
    bpy.data.curves.remove(curve)
for mat in list(bpy.data.materials):
    bpy.data.materials.remove(mat)

MODEL_OBJS = []


def register(obj):
    MODEL_OBJS.append(obj)
    return obj


def make_mat(name, rgba, rough=0.5, metal=0.0):
    m = bpy.data.materials.new(name)
    m.diffuse_color = rgba
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = rgba
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    return m


RED = make_mat("SleighRed", (0.62, 0.025, 0.045, 1), 0.55)
RED_DARK = make_mat("SleighRedDark", (0.36, 0.015, 0.030, 1), 0.62)
GOLD = make_mat("SleighGold", (0.86, 0.63, 0.22, 1), 0.24, 0.82)
GOLD_DARK = make_mat("SleighGoldDark", (0.48, 0.31, 0.08, 1), 0.35, 0.65)
BLACK = make_mat("LuggageBlack", (0.035, 0.035, 0.042, 1), 0.38)
DEER = make_mat("DeerBrown", (0.42, 0.18, 0.07, 1), 0.72)
DEER_DARK = make_mat("DeerDark", (0.25, 0.10, 0.035, 1), 0.75)
CREAM = make_mat("DeerCream", (0.94, 0.89, 0.77, 1), 0.80)
ANTLER = make_mat("Antler", (0.30, 0.15, 0.055, 1), 0.78)
HOOF = make_mat("Hoof", (0.020, 0.018, 0.016, 1), 0.45)
GREEN = make_mat("CollarGreen", (0.02, 0.34, 0.11, 1), 0.55)
ROPE = make_mat("HarnessRope", (0.28, 0.12, 0.04, 1), 0.72)
EYE = make_mat("Eye", (0.02, 0.02, 0.025, 1), 0.20)
SHINE = make_mat("EyeShine", (1.0, 1.0, 1.0, 1), 0.15)
SNOW = make_mat("Snow", (0.90, 0.94, 0.98, 1), 0.95)


def set_mat(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def empty(name, loc=(0, 0, 0), rot=(0, 0, 0)):
    o = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(o)
    o.location = loc
    o.rotation_euler = rot
    o.empty_display_type = 'PLAIN_AXES'
    return register(o)


def sphere(name, loc, scale, mat, seg=24, rings=14, parent=None, rot=None):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, location=loc)
    o = bpy.context.object
    o.name = name
    o.scale = scale
    if rot is not None:
        o.rotation_euler = rot
    set_mat(o, mat)
    if parent is not None:
        o.parent = parent
    return register(o)


def cube(name, loc, scale, mat, bevel=0.0, rot=None, parent=None):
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
    if parent is not None:
        o.parent = parent
    return register(o)


def cylinder(name, loc, radius, depth, mat, vertices=20, bevel=0.0, parent=None, rot=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices, radius=radius, depth=depth, location=loc)
    o = bpy.context.object
    o.name = name
    if rot is not None:
        o.rotation_euler = rot
    if bevel > 0.0:
        mod = o.modifiers.new("Bevel", 'BEVEL')
        mod.width = bevel
        mod.segments = 2
    set_mat(o, mat)
    if parent is not None:
        o.parent = parent
    return register(o)


def torus(name, loc, major, minor, mat, rot=None, parent=None):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=32, minor_segments=8,
        location=loc, major_radius=major, minor_radius=minor
    )
    o = bpy.context.object
    o.name = name
    if rot is not None:
        o.rotation_euler = rot
    set_mat(o, mat)
    if parent is not None:
        o.parent = parent
    return register(o)


def curve_line(name, points, mat, depth=0.02, parent=None, resolution=12):
    c = bpy.data.curves.new(name, type='CURVE')
    c.dimensions = '3D'
    c.bevel_depth = depth
    c.bevel_resolution = resolution
    sp = c.splines.new('BEZIER')
    sp.bezier_points.add(len(points) - 1)
    for bp, co in zip(sp.bezier_points, points):
        bp.co = co
        bp.handle_left_type = 'AUTO'
        bp.handle_right_type = 'AUTO'
    o = bpy.data.objects.new(name, c)
    bpy.context.collection.objects.link(o)
    set_mat(o, mat)
    if parent is not None:
        o.parent = parent
    return register(o)


# ---------------- 雪橇 ----------------
SLEIGH = empty("Sleigh", (0, 2.35, 0))

# 金色滑木与黑色底轨，车头在 -Y 方向
for sx in (-1, 1):
    runner_pts = [
        (sx * 1.05, 0.42, 0.62),
        (sx * 1.05, 0.72, 0.18),
        (sx * 1.05, 1.30, 0.12),
        (sx * 1.05, 3.70, 0.12),
        (sx * 1.05, 4.12, 0.30),
    ]
    curve_line("RunnerGold_%s" % sx, runner_pts, GOLD, 0.055, SLEIGH)
    curve_line("RunnerCurl_%s" % sx, [
        (sx * 1.05, 0.42, 0.62),
        (sx * 1.05, 0.20, 0.78),
        (sx * 1.05, 0.12, 0.55),
    ], GOLD, 0.045, SLEIGH)
    curve_line("RunnerBlack_%s" % sx, [
        (sx * 1.05, 0.78, 0.07),
        (sx * 1.05, 1.30, 0.05),
        (sx * 1.05, 3.70, 0.05),
        (sx * 1.05, 4.12, 0.22),
    ], BLACK, 0.075, SLEIGH)

# 车身与车头圆罩
cube("SleighTub", (0, 2.55, 1.02), (1.16, 1.42, 0.43), RED, 0.14, parent=SLEIGH)
sphere("SleighNose", (0, 1.18, 1.10), (1.05, 0.56, 0.42), RED, 36, 18, SLEIGH)
sphere("SleighNoseShade", (0, 1.02, 0.82), (0.92, 0.34, 0.20), RED_DARK, 28, 14, SLEIGH)

# 靠背与坐垫
cube("SleighBack", (0, 3.70, 1.55), (1.05, 0.15, 0.58), RED, 0.055, (-0.16, 0, 0), SLEIGH)
cube("SeatCushion", (0, 2.78, 1.42), (0.92, 0.78, 0.15), RED, 0.055, parent=SLEIGH)
for sx in (-1, 1):
    cube("ArmRest_%s" % sx, (sx * 1.03, 2.78, 1.34), (0.10, 1.05, 0.12), RED, 0.05, parent=SLEIGH)
    curve_line("ArmGold_%s" % sx, [
        (sx * 1.10, 1.85, 1.45),
        (sx * 1.12, 2.75, 1.50),
        (sx * 1.08, 3.55, 1.42),
    ], GOLD, 0.035, SLEIGH)

# 软包扣点
for bx in (-0.70, -0.35, 0.0, 0.35, 0.70):
    for bz in (1.38, 1.68):
        sphere("BackTuft_%s_%s" % (bx, bz), (bx, 3.575, bz), (0.036, 0.018, 0.036), GOLD_DARK, 12, 8, SLEIGH)
for sx in (-0.55, 0.0, 0.55):
    for sy in (2.55, 2.90, 3.20):
        sphere("SeatTuft_%s_%s" % (sx, sy), (sx, sy, 1.58), (0.033, 0.033, 0.016), GOLD_DARK, 12, 8, SLEIGH)

# 黑色行李箱与金色绑带
cube("LuggageBox", (0, 1.35, 1.36), (0.90, 0.62, 0.42), BLACK, 0.10, parent=SLEIGH)
for sx in (-0.55, 0.55):
    curve_line("LuggageStrapX_%s" % sx, [
        (sx, 0.78, 1.72),
        (sx, 1.35, 1.80),
        (sx, 1.95, 1.72),
    ], GOLD, 0.030, SLEIGH)
for sy in (1.08, 1.62):
    curve_line("LuggageStrapY_%s" % sy, [
        (-0.92, sy, 1.62),
        (0, sy, 1.78),
        (0.92, sy, 1.62),
    ], GOLD, 0.025, SLEIGH)

# 车身金边与支撑柱
for sx in (-1, 1):
    curve_line("BodyTrim_%s" % sx, [
        (sx * 1.16, 1.25, 1.22),
        (sx * 1.18, 2.50, 1.28),
        (sx * 1.14, 3.72, 1.18),
    ], GOLD, 0.040, SLEIGH)
    for sy in (1.55, 2.65, 3.65):
        cylinder("RunnerSupport_%s_%s" % (sx, sy), (sx * 0.98, sy, 0.57), 0.045, 0.82, GOLD, 12, 0.02, SLEIGH)
curve_line("BackTrim", [
    (-1.02, 3.55, 2.02),
    (0, 3.70, 2.14),
    (1.02, 3.55, 2.02),
], GOLD, 0.045, SLEIGH)
curve_line("FrontTrim", [
    (-1.08, 1.18, 1.34),
    (0, 0.95, 1.52),
    (1.08, 1.18, 1.34),
], GOLD, 0.040, SLEIGH)

# ---------------- 驯鹿 ----------------
def make_reindeer(name, pos, yaw=0.0, scale=1.0):
    root = empty(name, pos, (0, 0, yaw))
    root.scale = (scale, scale, scale)

    # 身体、胸腹、脖子、头：脖子改成斜向连接，胸口不再是一块竖着的白板
    sphere(name + "_Body", (0, 0, 1.14), (0.39, 0.62, 0.42), DEER, 28, 16, root)
    sphere(name + "_Belly", (0, -0.05, 0.90), (0.30, 0.50, 0.22), CREAM, 24, 14, root)
    sphere(name + "_Shoulder", (0, -0.30, 1.28), (0.30, 0.28, 0.32), DEER, 24, 14, root)
    sphere(name + "_Neck", (0, -0.60, 1.53), (0.22, 0.22, 0.50), DEER, 28, 16, root, rot=(math.pi / 4, 0, 0))
    sphere(name + "_Chest", (0, -0.76, 1.25), (0.20, 0.15, 0.30), CREAM, 24, 14, root, rot=(math.pi / 6, 0, 0))
    sphere(name + "_Head", (0, -0.93, 1.86), (0.25, 0.29, 0.27), DEER, 28, 16, root)
    sphere(name + "_Muzzle", (0, -1.17, 1.72), (0.17, 0.19, 0.15), CREAM, 24, 14, root)
    sphere(name + "_Nose", (0, -1.34, 1.74), (0.060, 0.045, 0.050), HOOF, 16, 10, root)
    sphere(name + "_Tail", (0, 0.61, 1.34), (0.12, 0.10, 0.14), CREAM, 16, 10, root)

    # 耳朵、眼睛、高光
    for sx in (-1, 1):
        sphere(name + "_Ear_%s" % sx, (sx * 0.27, -0.86, 1.99), (0.10, 0.15, 0.055), DEER, 16, 10, root)
        sphere(name + "_Eye_%s" % sx, (sx * 0.18, -1.10, 1.93), (0.038, 0.022, 0.046), EYE, 14, 10, root)
        sphere(name + "_EyeShine_%s" % sx, (sx * 0.19, -1.12, 1.95), (0.012, 0.008, 0.014), SHINE, 8, 6, root)

    # 鹿角：主干 + 分叉
    for sx in (-1, 1):
        curve_line(name + "_AntlerMain_%s" % sx, [
            (sx * 0.10, -0.86, 2.07),
            (sx * 0.20, -0.86, 2.34),
            (sx * 0.30, -0.90, 2.66),
        ], ANTLER, 0.034, root)
        curve_line(name + "_AntlerB1_%s" % sx, [
            (sx * 0.17, -0.86, 2.27),
            (sx * 0.40, -0.90, 2.44),
            (sx * 0.50, -0.95, 2.58),
        ], ANTLER, 0.027, root)
        curve_line(name + "_AntlerB2_%s" % sx, [
            (sx * 0.23, -0.87, 2.44),
            (sx * 0.10, -0.98, 2.62),
            (sx * 0.08, -1.06, 2.76),
        ], ANTLER, 0.023, root)
        curve_line(name + "_AntlerB3_%s" % sx, [
            (sx * 0.29, -0.90, 2.60),
            (sx * 0.42, -1.00, 2.75),
        ], ANTLER, 0.021, root)
        curve_line(name + "_AntlerB4_%s" % sx, [
            (sx * 0.37, -0.95, 2.52),
            (sx * 0.56, -1.02, 2.68),
        ], ANTLER, 0.018, root)

    # 四条腿：深棕上段、奶白下段、黑蹄
    for sx in (-1, 1):
        for fy in (-0.38, 0.40):
            leg_tag = "%s_%s_%s" % (name, sx, fy)
            cylinder(leg_tag + "_Upper", (sx * 0.25, fy, 0.82), 0.078, 0.56, DEER, 14, 0.01, root)
            cylinder(leg_tag + "_Lower", (sx * 0.25, fy - 0.02, 0.31), 0.055, 0.50, CREAM, 14, 0.01, root)
            cube(leg_tag + "_Hoof", (sx * 0.25, fy - 0.06, 0.07), (0.10, 0.13, 0.07), HOOF, 0.02, parent=root)

    # 红色挽具、绿色颈圈与铜铃
    for sy in (-0.28, 0.18):
        torus(name + "_Harness_%s" % sy, (0, sy, 1.14), 0.43, 0.035, RED_DARK, (math.pi / 2, 0, 0), root)
    curve_line(name + "_HarnessTop", [
        (-0.42, -0.28, 1.14),
        (0, -0.72, 1.66),
        (0.42, -0.28, 1.14),
    ], RED_DARK, 0.030, root)
    torus(name + "_Collar", (0, -0.78, 1.55), 0.25, 0.038, GREEN, (math.pi / 4, 0, 0), root)
    sphere(name + "_Bell", (0, -0.92, 1.38), (0.070, 0.070, 0.085), GOLD, 16, 10, root)
    return root


reindeer_specs = [
    ("Reindeer_RearL", (-1.10, -1.05, 0), 0.06, 1.00),
    ("Reindeer_RearR", (1.10, -1.05, 0), -0.06, 1.00),
    ("Reindeer_FrontL", (-0.72, -2.85, 0), 0.07, 0.94),
    ("Reindeer_FrontR", (0.72, -2.85, 0), -0.07, 0.94),
]
for spec in reindeer_specs:
    make_reindeer(*spec)

# 缰绳与车辕：雪橇根节点在 y=2.35，车头实际世界 y≈3.5，连接线必须从这里起步。
for sx in (-1, 1):
    curve_line("Shaft_%s" % sx, [
        (sx * 0.52, 3.30, 1.18),
        (sx * 0.62, 1.20, 1.28),
        (sx * 0.86, -1.33, 1.35),
    ], ROPE, 0.045, None)
    curve_line("Rein_Front_%s" % sx, [
        (sx * 0.95, 3.45, 1.55),
        (sx * 0.90, 0.20, 1.75),
        (sx * 0.66, -3.45, 1.62),
    ], ROPE, 0.028, None)
    curve_line("Rein_Rear_%s" % sx, [
        (sx * 0.88, 3.35, 1.45),
        (sx * 1.00, 0.70, 1.60),
        (sx * 1.10, -1.65, 1.52),
    ], ROPE, 0.024, None)

# ---------------- 雪地与渲染预览 ----------------
bpy.ops.mesh.primitive_plane_add(size=24, location=(0, -0.4, -0.015))
floor = bpy.context.object
floor.name = "PreviewSnowGround"
set_mat(floor, SNOW)
for i, (x, y, s) in enumerate([(-4, -4, 0.9), (4, -2, 0.7), (-5, 3, 0.6), (5, 4, 1.0)]):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=20, ring_count=10, location=(x, y, -0.10))
    mound = bpy.context.object
    mound.name = "PreviewSnowMound_%d" % i
    mound.scale = (s, s * 0.7, 0.18)
    set_mat(mound, SNOW)

scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 32
try:
    scene.cycles.use_denoising = True
except Exception:
    pass
scene.render.resolution_x = 1280
scene.render.resolution_y = 960
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = 'PNG'
scene.render.filepath = PREVIEW_PNG
scene.view_settings.view_transform = 'Standard'
try:
    scene.view_settings.look = 'Medium High Contrast'
except Exception:
    pass

world = scene.world or bpy.data.worlds.new("World")
scene.world = world
world.use_nodes = True
bg = world.node_tree.nodes.get("Background")
bg.inputs["Color"].default_value = (0.64, 0.76, 0.90, 1)
bg.inputs["Strength"].default_value = 0.75


def area_light(name, loc, energy, size, color=(1, 1, 1), target=(0, -0.4, 1.2)):
    data = bpy.data.lights.new(name, type='AREA')
    data.energy = energy
    data.shape = 'DISK'
    data.size = size
    data.color = color
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = (Vector(target) - obj.location).to_track_quat('-Z', 'Y').to_euler()
    return obj


area_light("KeyLight", (-5.5, -7.5, 9.0), 980, 7.0)
area_light("FillLight", (6.5, -4.0, 6.0), 520, 5.0, (0.82, 0.91, 1.0))
area_light("RimLight", (0.0, 6.0, 8.0), 620, 5.0, (1.0, 0.88, 0.72))

cam_data = bpy.data.cameras.new("PreviewCamera")
cam = bpy.data.objects.new("PreviewCamera", cam_data)
bpy.context.collection.objects.link(cam)
cam.location = (7.6, -10.5, 6.4)
cam.rotation_euler = (Vector((0, -0.45, 1.35)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
cam_data.lens = 47
scene.camera = cam

bpy.ops.render.render(write_still=True)

# 只导出模型对象，不导出预览地面、灯光、相机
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
