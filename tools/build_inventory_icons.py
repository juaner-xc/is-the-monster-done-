from pathlib import Path
import math
import numpy as np
import trimesh as t
from PIL import Image,ImageDraw,ImageFilter
ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/ui/inventory_icons'
OUT.mkdir(parents=True,exist_ok=True)
def rgb(c): return tuple(bytes.fromhex(c))
def colored(m,c):
    m.visual.face_colors=np.tile([*rgb(c),255],(len(m.faces),1));return m
def box(c,s,p=(0,0,0),ang=0):
    m=t.creation.box(s);m.apply_transform(t.transformations.rotation_matrix(ang,[0,0,1]));m.apply_translation(p);return colored(m,c)
def ball(c,s,p=(0,0,0)):
    m=t.creation.icosphere(subdivisions=2);m.apply_scale(s);m.apply_translation(p);return colored(m,c)
def cyl(c,r,h,p=(0,0,0),axis=(0,0,1),sections=24):
    m=t.creation.cylinder(radius=r,height=h,sections=sections);m.apply_transform(t.geometry.align_vectors([0,0,1],axis));m.apply_translation(p);return colored(m,c)
def rod(c,a,b,r):
    a=np.array(a);b=np.array(b);return cyl(c,r,np.linalg.norm(b-a),(a+b)/2,b-a)
def ring(c,r,w,p=(0,0,0)):
    pts=[np.array(p)+[r*math.cos(i*math.tau/24),r*math.sin(i*math.tau/24),0] for i in range(24)]
    return [rod(c,pts[i],pts[(i+1)%24],w) for i in range(24)]
def asset(name):
    scene=t.load(ROOT/'assets/models'/name,force='scene')
    arr=[]
    for node in scene.graph.nodes_geometry:
        tr,g=scene.graph[node];m=scene.geometry[g].copy()
        try:
            mat=getattr(m.visual,'material',None)
            factor=getattr(mat,'baseColorFactor',None)
            tex=getattr(mat,'baseColorTexture',None)
            if tex is None and factor is not None:
                factor_rgba=np.array(factor,dtype=float)
                if factor_rgba.max()<=1:factor_rgba*=255
                factor_rgba[:3]=np.clip(255*np.power(factor_rgba[:3]/255,1/2.2)*1.04,0,255)
                m.visual.face_colors=np.tile(factor_rgba.astype(np.uint8),(len(m.faces),1))
            else:m.visual=m.visual.to_color()
        except:pass
        m.apply_transform(tr);m.apply_transform(t.transformations.rotation_matrix(math.pi/2,[1,0,0]));arr.append(m)
    return arr
def book(c='654731'):
    a=[box('d9c7a0',(1.12,.83,.19),(0,0,.12)),box(c,(1.19,.91,.075),(0,0,.26)),box(c,(1.19,.91,.07),(0,0,0)),box('936b43',(.12,.91,.29),(-.55,0,.13))]
    for x in [-.46,.48]:
        a.append(box('c6a25c',(.045,.81,.025),(x,0,.31)))
    for y in [-.39,.39]:a.append(box('c6a25c',(.94,.045,.025),(0,y,.31)))
    a+=ring('d0b373',.17,.022,(0,0,.34))
    return a
def paper(kind):
    a=[box('d9bb82',(1.08,.78,.045),(0,0,0),-.12),box('eeddb0',(.98,.68,.028),(0,0,.035),-.12)]
    if kind=='map':
        a+=[rod('477b89',(-.35,-.2,.07),(-.10,.05,.07),.025),rod('477b89',(-.1,.05,.07),(.15,-.04,.07),.025),rod('477b89',(.15,-.04,.07),(.37,.23,.07),.025)]
        for x,y in [(-.35,-.2),(-.1,.05),(.37,.23)]:a.append(ball('90623e',(.05,.05,.03),(x,y,.08)))
        for y in [-.40,.40]:a.append(cyl('92633e',.065,1.09,(0,y,.06),(1,0,0)))
    else:
        for i in range(4):
            a.append(box('9d7f58',(.61-.065*(i%3),.022,.012),(-.05,.21-i*.12,.062),-.12))
        if kind=='manifest':a.append(box('403a35',(.47,.12,.014),(.12,-.10,.075),-.10))
        if kind=='tag':a+=ring('98683e',.095,.018,(.27,-.16,.08))
        if kind=='gold_page':a+=ring('bc9145',.20,.025,(.12,-.04,.08))
        a.append(cyl('a64e3d',.10,.032,(.36,-.23,.075)))
    return a
def key(c='c9a46b',double=False):
    a=ring(c,.20,.044,(-.34,0,.08))+[box(c,(.69,.07,.075),(.08,0,.08)),box(c,(.09,.18,.07),(.37,-.07,.08)),box(c,(.085,.12,.07),(.23,-.04,.08))]
    if double:a += [box('b7d8e0',(.24,.24,.08),(-.34,0,.08),.78)]
    return a
def bowl(c='b46943',fill='dba963',kind='soup'):
    a=[cyl('4e5960',.43,.13,(0,0,.07)),cyl(c,.50,.26,(0,0,.23)),cyl(fill,.45,.055,(0,0,.39))]+ring('d4ad72',.48,.035,(0,0,.40))
    if kind=='ice':
        for i in range(5):
            x=.24*math.cos(i*1.8);y=.24*math.sin(i*1.8)
            a.append(box('b9ebff',(.19,.19,.20),(x,y,.46+i%2*.06),i*.43))
    elif kind=='fire':
        for i in range(8):
            x=.55*math.cos(i*math.tau/8);y=.55*math.sin(i*math.tau/8)
            a.append(ball('f4a14c',(.075,.075,.23),(x,y,.23)))
    else:
        for i in range(5):a.append(ball('f2d8a0' if i%2 else '83a26e',(.055,.05,.025),(.25*math.cos(i*1.7),.25*math.sin(i*1.7),.43)))
    return a
def jar(c):
    return [cyl('6c5438',.30,.10,(0,0,.05)),cyl(c,.28,.60,(0,0,.39)),cyl('b69b6a',.23,.14,(0,0,.79)),box('e4d7a9',(.32,.04,.25),(0,-.27,.40))]
def create(k):
    if k in EXTRA:
        return EXTRA[k]()
    if k=="lucky_scale":
        a=[ball("c98d28",(.43,.58,.085)),ball("f9c85c",(.36,.49,.078),(0,0,.06)),ball("ffeba5",(.20,.29,.04),(0,.1,.13))]
        for i in range(5):a+=ring("f7dda0",.15+.035*i,.009,(0,-.12+i*.05,.145))
        return a
    if k in models:
        a=asset(models[k])
        if k=='frost_spore':
            for m in a:colored(m,'9ed6f3')
            bounds=np.array([m.bounds for m in a]);lo=bounds[:,0].min(0);hi=bounds[:,1].max(0);c=(lo+hi)/2;r=(hi-lo).max()
            for i in range(5):
                x=c[0]+.23*r*math.cos(i*1.7);y=c[1]+.23*r*math.sin(i*1.7)
                a.append(ball('d6f4ff',(.07*r,.07*r,.14*r),(x,y,hi[2]-.045*r)))
        return a
    if k in ['old_recipe_book']:return book('4a6550')
    if k in ['old_transport_map']:return paper('map')
    if k=='snow_hall_half_tag':
        a=[box('e2c38c',(.56,.79,.045),(0,0,0),-.16)]
        for i in range(3):a.append(box('997958',(.36,.025,.012),(-.03,.23-i*.14,.035),-.16))
        a+=ring('a26841',.10,.017,(.09,-.22,.045))
        for i in range(4):a.append(box('e2c38c',(.12,.12,.045),(.26,.30-i*.18,0),.7))
        return a
    if k in ['snow_freight_tag','snow_transport_manifest','ch02_warehouse_gold_page','ch02_warehouse_w_c073','ferris_ticket','document','ticket']:
        return paper({'snow_transport_manifest':'manifest','ch02_warehouse_gold_page':'gold_page','snow_hall_half_tag':'tag','snow_freight_tag':'tag'}.get(k,'document'))
    if k in ['ice_castle_keys','snow_old_crate_key']:return key('b9d9e4' if k=='ice_castle_keys' else 'bf9259',k=='ice_castle_keys')
    if k=='matches':
        a=[box('936542',(.84,.55,.20),(0,0,.1)),box('d6b783',(.75,.47,.07),(0,0,.24))]
        for i in range(5):
            x=-.30+i*.14;a+=[rod('e1c18b',(x,-.19,.31),(x,.33,.31),.025),ball('a84d38',(.045,.06,.045),(x,.34,.31))]
        return a
    if k=='reins':return ring('9b633f',.41,.06)+[rod('be9362',(-.38,0,0),(-.65,-.47,0),.065),rod('be9362',(.38,0,0),(.65,-.47,0),.065)]
    if k=='fuel':return jar('9a7041')+[rod('ad9368',(-.22,0,.81),(.22,0,.81),.06)]
    if k=='protective_gear':return [box('847762',(.37,.65,.20),(x,0,.1),a) for x,a in [(-.27,-.18),(.27,.18)]]+[ball('9caeb5',(.22,.29,.13),(x,0,.23)) for x in [-.27,.27]]
    if k=='staff':
        a=[rod('93613b',(-.50,0,-.40),(.39,0,.72),.055)]
        for i in range(7):
            a.append(ball('a74337' if i%2 else 'ca5947',(.09,.09,.09),(.39+.07*math.sin(i*2),.05*math.cos(i*2),.72+i*.031)))
        return a
    if k=='pan':return [cyl('41494b',.47,.08,(0,0,.09)),cyl('343b3f',.44,.04,(0,0,.15)),rod('8b5e3c',(.46,0,.13),(1.0,0,.16),.055)]+ring('7d8a8e',.46,.043,(0,0,.17))
    if k=='mantle':
        a=[]
        for i in range(7):
            a.append(ball('678c66' if i%2 else '83a47b',(.13,.38,.11),((i-3)*.11,0,.05+abs(i-3)*.04)))
        a.append(cyl('dbb56e',.12,.075,(0,-.27,.18)));return a
    if k=='helmet':
        a=[ball('8ebcc4',(.43,.37,.43),(0,0,.30)),box('32464c',(.58,.30,.13),(0,-.22,.19))]
        return a+ring('b9d5ce',.42,.045,(0,0,.19))
    if k=='lantern':
        a=[cyl('ac8656',.28,.10,(0,0,.08)),cyl('e9b75f',.21,.65,(0,0,.43)),cyl('967147',.30,.13,(0,0,.82))]
        for x in [-.20,.20]:
            for y in [-.20,.20]:a.append(rod('947447',(x,y,.10),(x,y,.78),.035))
        return a
    if k=='medal':return [box('597f6e',(.42,.55,.06),(0,.17,0)),cyl('d9af65',.30,.09,(0,-.24,.06))]+ring('f5d69a',.23,.025,(0,-.24,.13))
    if k in ['oil','caramel','black_salt','winter_honey','snow_cream','cream','dish_caramel_oil','dish_smooth_sauce','dish_cocoa_butter','sauce']:
        return jar({'oil':'e2b95c','caramel':'b57a37','black_salt':'5f506a','winter_honey':'d7a344','dish_cocoa_butter':'946243'}.get(k,'f0dfae'))
    if k in ['chocolate','butter','sugar','burnt_scraps','ingredient','candy','dish_lava_candy']:
        c={'chocolate':'815338','butter':'e9c68a','sugar':'e9e4d9','burnt_scraps':'60514b','candy':'df7352','dish_lava_candy':'e46448'}.get(k,'9da47d')
        return [box(c,(.29,.32,.16),((i%3-1)*.30,(i//3-.5)*.34,.09),.11*(i%2)) for i in range(6)]
    if k in ['ice_shot','cold']:return bowl('608da5','bbecfa','ice')
    if k in ['fire_ring','spicy']:return bowl('44464a','e3b35a','fire')
    if k=='pastry_shield' or k=='crust':return [cyl('bc8345',.47,.20,(0,0,.1)),cyl('e6b96e',.37,.045,(0,0,.23))]+[box('b8844d',(.07,.5,.018),(i*.14,0,.26)) for i in [-1,0,1]]
    if k=='baked_sweet_potato' or k=='sweet_potato':return [ball('a85439',(.57,.27,.25)),ball('e7ae5e',(.31,.24,.10),(.12,0,.19))]
    if k=='cream_guard':return bowl('8a8173','f1dfbd')+[ball('b394b0',(.23,.22,.13),(0,0,.52)),cyl('eee0ba',.08,.14,(0,0,.47))]
    if k=='dark_dish':return bowl('655668','816080')
    if k=='dish_sweet_cream':return bowl('b5a189','f4e8d7')+[ball('fff3e5',(.28,.28,.21),(0,0,.49))]
    if k in ['pudding','dish_lava_pudding','bitter']:return bowl('997052','d29758')
    return bowl('846854','d8b17b')
# ================================================================ 火山篇 / 温泉篇 图标建模
# 以前火山篇 7 样食材、4 道菜和温泉浆果/料理没有图标，UI 一律退回 ingredient.png（绿方块）。
# 这里用同一套正交渲染管线补上低模：与蘑菇、面粉等旧图标同机位、同光照、同软阴影。
import random as _random

def rot_mat(rz=0.0, rx=0.0, ry=0.0):
    R = np.eye(3)
    for axis, ang in (((0, 0, 1), rz), ((1, 0, 0), rx), ((0, 1, 0), ry)):
        if ang:
            R = t.transformations.rotation_matrix(ang, axis)[:3, :3] @ R
    return R

def blob(c, s, p=(0, 0, 0), rz=0.0, rx=0.0, ry=0.0, sub=2):
    """椭球/球：icosphere 缩放后按 rz→rx→ry 旋转。"""
    m = t.creation.icosphere(subdivisions=sub)
    m.apply_scale(s)
    R = rot_mat(rz, rx, ry)
    T = np.eye(4); T[:3, :3] = R
    m.apply_transform(T)
    m.apply_translation(p)
    return colored(m, c)

def surf(center, radii, theta, phi, rz=0.0, rx=0.0, ry=0.0):
    """椭球表面上的一点（theta 为与 +z 的夹角，phi 为绕 z 方位角）。"""
    d = np.array([math.sin(theta) * math.cos(phi), math.sin(theta) * math.sin(phi), math.cos(theta)])
    return np.array(center, float) + rot_mat(rz, rx, ry) @ (d * np.array(radii, float))

def speckle(parts, center, radii, rz=0.0, rx=0.0, ry=0.0, n=8, seed=1, size=(0.02, 0.032), colors=None, sub=1):
    """在椭球表面撒一层小颗粒（斑点/米粒/玉米粒/粉粒）。"""
    rng = _random.Random(seed)
    cols = colors or ['ffffff']
    for _ in range(n):
        th = rng.uniform(0.10, 1.30); ph = rng.uniform(-3.14, 3.14)
        pos = surf(center, radii, th, ph, rz, rx, ry)
        r = rng.uniform(*size)
        parts.append(blob(rng.choice(cols), (r, r, r * 0.62), pos, rz=rng.uniform(0, 3.14), sub=sub))

def tube(c, a, b, r, sections=12):
    a = np.array(a, float); b = np.array(b, float)
    d = b - a; h = float(np.linalg.norm(d))
    m = t.creation.cylinder(radius=r, height=h, sections=sections)
    m.apply_transform(t.geometry.align_vectors([0, 0, 1], d / h))
    m.apply_translation((a + b) / 2)
    return colored(m, c)

def open_cyl(c, r, h, p=(0, 0, 0), sections=24):
    """无顶无底的圆筒壁（杯身用：避免顶盖三角扇与内部液面叠放时画家算法出错）。"""
    n = sections
    v = [(r * math.cos(math.tau * i / n), r * math.sin(math.tau * i / n), z) for z in (-h / 2, h / 2) for i in range(n)]
    f = []
    for i in range(n):
        j = (i + 1) % n
        f.append([i, j, n + j]); f.append([i, n + j, n + i])
    m = t.Trimesh(vertices=np.array(v, float), faces=np.array(f), process=False)
    m.apply_translation(p)
    return colored(m, c)

def disc(c, p, normal, r, thick, sections=16):
    n = np.array(normal, float); n = n / np.linalg.norm(n)
    m = t.creation.cylinder(radius=r, height=thick, sections=sections)
    m.apply_transform(t.geometry.align_vectors([0, 0, 1], n))
    m.apply_translation(p)
    return colored(m, c)

def torus(c, R, r, p=(0, 0, 0), normal=(0, 0, 1), major=20, minor=8):
    m = t.creation.torus(major_radius=R, minor_radius=r, major_sections=major, minor_sections=minor)
    n = np.array(normal, float); n = n / np.linalg.norm(n)
    m.apply_transform(t.geometry.align_vectors([0, 0, 1], n))
    m.apply_translation(p)
    return colored(m, c)

def prism(c, pts, z0, z1, rz=0.0, pos=(0, 0, 0)):
    """由二维多边形 (x,y) 沿 z 拉伸的柱体。"""
    n = len(pts)
    v = [(x, y, z) for z in (z0, z1) for x, y in pts]
    f = []
    for i in range(1, n - 1):
        f.append([0, i + 1, i]); f.append([n, n + i, n + i + 1])
    for i in range(n):
        j = (i + 1) % n
        f.append([i, j, n + j]); f.append([i, n + j, n + i])
    m = t.Trimesh(vertices=np.array(v, float), faces=np.array(f), process=False)
    T = np.eye(4); T[:3, :3] = rot_mat(rz)
    m.apply_transform(T); m.apply_translation(pos)
    return colored(m, c)

def plate(r=0.47, c='4e5960', rim='6d7a82'):
    """单层深色瓷盘 + 一圈浅色盘沿（避免两层大圆盘叠放时画家算法出错）。"""
    return [cyl(c, r, 0.10, (0, 0, 0.05), sections=28),
            torus(rim, r - 0.025, 0.022, (0, 0, 0.098), major=28, minor=6)]

def _egg_one(center, radii, rz, rx, shell, seed, n=8):
    parts = [blob(shell, radii, center, rz=rz, rx=rx)]
    speckle(parts, center, radii, rz=rz, rx=rx, n=n, seed=seed, size=(0.016, 0.03),
            colors=['c9b48e', 'b8a078', 'dfd0b6'])
    return parts

def build_egg():
    # 岩鸡蛋：三枚厚壳蛋，壳面带岩粒斑点
    a = []
    a += _egg_one((-0.20, 0.06, 0.18), (0.25, 0.185, 0.175), 0.45, 0.22, 'f1e2c2', 3, 9)
    a += _egg_one((0.08, -0.13, 0.17), (0.245, 0.185, 0.17), -0.55, 0.05, 'f6ecd4', 5, 9)
    a += _egg_one((0.25, 0.13, 0.17), (0.225, 0.17, 0.16), 0.15, 0.28, 'ead8b6', 7, 8)
    return a

def build_curry():
    # 咖喱粉：敞口铁皮罐，冒出尖的姜黄粉堆 + 撒出来的一小撮
    a = [cyl('c98a3a', 0.30, 0.58, (0, 0, 0.29), sections=24),
         cyl('d9d2c2', 0.315, 0.05, (0, 0, 0.575), sections=24),
         cyl('cfc7b6', 0.315, 0.045, (0, 0, 0.025), sections=24),
         cyl('f2e6c8', 0.307, 0.22, (0, 0, 0.30), sections=24),
         cyl('a8502a', 0.309, 0.045, (0, 0, 0.395), sections=24),
         cyl('a8502a', 0.309, 0.045, (0, 0, 0.205), sections=24),
         cyl('e8ad35', 0.285, 0.03, (0, 0, 0.605), sections=24),
         blob('ecb43c', (0.26, 0.26, 0.10), (0, 0, 0.61))]
    speckle(a, (0, 0, 0.61), (0.26, 0.26, 0.10), n=16, seed=11, size=(0.018, 0.03),
            colors=['d99a2b', 'f4c552', 'c88a22'])
    a.append(blob('e8ad35', (0.19, 0.14, 0.055), (0.40, -0.16, 0.045), rz=0.4))
    speckle(a, (0.40, -0.16, 0.045), (0.19, 0.14, 0.055), n=6, seed=13, size=(0.014, 0.022),
            colors=['d99a2b', 'f4c552'])
    return a

def build_rice():
    # 大米：木桶盛满白米，堆尖撒几粒在桶边
    a = [cyl('a9743f', 0.37, 0.36, (0, 0, 0.18), sections=24),
         cyl('c08a52', 0.395, 0.055, (0, 0, 0.35), sections=24),
         cyl('8f5f34', 0.372, 0.035, (0, 0, 0.12), sections=24),
         cyl('8f5f34', 0.372, 0.035, (0, 0, 0.25), sections=24),
         blob('f7f1e3', (0.32, 0.32, 0.17), (0, 0, 0.37))]
    speckle(a, (0, 0, 0.37), (0.32, 0.32, 0.17), n=72, seed=21, size=(0.014, 0.024),
            colors=['fffaf0', 'eee5d0', 'f4ecd9'])
    for x, y, ang in [(0.44, -0.20, 0.5), (0.50, -0.08, -0.3), (0.37, -0.31, 1.1), (0.52, -0.24, 0.2)]:
        a.append(blob('f7f1e3', (0.055, 0.026, 0.022), (x, y, 0.025), rz=ang, sub=1))
    return a

def build_bread():
    # 面包：圆壳硬面包 + 三刀浅色割纹，前面斜靠一片切开的
    cc, rr = (-0.04, 0.10, 0.23), (0.40, 0.36, 0.27)
    a = [blob('b0763a', (0.44, 0.40, 0.12), (-0.04, 0.10, 0.11)),
         blob('cf9150', rr, cc)]
    for x, y in [(-0.12, 0.19), (-0.04, 0.09), (0.04, -0.01)]:
        z = cc[2] + rr[2] * math.sqrt(max(0.0, 1 - ((x - cc[0]) / rr[0]) ** 2 - ((y - cc[1]) / rr[1]) ** 2))
        a.append(blob('8a5528', (0.036, 0.18, 0.026), (x, y, z - 0.012), rz=-0.95, sub=2))
        a.append(blob('f4e0b4', (0.02, 0.155, 0.024), (x, y, z - 0.006), rz=-0.95, sub=2))
    n = np.array([0.16, -0.80, 0.58]); n /= np.linalg.norm(n)
    sc = np.array([0.34, -0.27, 0.21])
    a.append(blob('b0763a', (0.215, 0.22, 0.042), sc, rx=0.96, ry=0.18))
    a.append(blob('f4e2b6', (0.182, 0.187, 0.034), sc + n * 0.028, rx=0.96, ry=0.18))
    for dx, dy, r in [(-0.07, 0.05, 0.018), (0.05, 0.07, 0.014), (0.07, -0.05, 0.016), (-0.04, -0.07, 0.013)]:
        a.append(blob('dcc593', (r, r, r * 0.5), sc + n * 0.058 + np.array([dx, 0, dy * 0.9]), rx=0.96, ry=0.18, sub=1))
    return a

def build_cheese():
    # 奶酪：三角楔 + 一小块切下来的方块，切面有气孔
    a = [prism('f2c453', [(-0.30, -0.24), (0.36, -0.24), (-0.30, 0.22)], 0.0, 0.36, rz=-0.22)]
    for x, z, r in [(-0.16, 0.11, 0.05), (0.02, 0.22, 0.038), (0.11, 0.10, 0.045), (-0.07, 0.27, 0.03)]:
        a.append(disc('d19a2f', (x, -0.252, z), (0, -1, 0), r, 0.012, 14))
    cx, cy, cz, ang = 0.33, 0.12, 0.085, 0.4
    a.append(box('eec050', (0.22, 0.19, 0.17), (cx, cy, cz), ang=ang))
    nx, ny = math.sin(ang), -math.cos(ang)
    tx, ty = math.cos(ang), math.sin(ang)
    for off, dz, r in [(-0.04, 0.015, 0.03), (0.045, -0.015, 0.024)]:
        a.append(disc('d19a2f', (cx + nx * 0.101 + tx * off, cy + ny * 0.101 + ty * off, cz + dz), (nx, ny, 0), r, 0.012, 12))
    a.append(disc('d19a2f', (cx + 0.02, cy + 0.01, cz + 0.091), (0, 0, 1), 0.03, 0.012, 12))
    return a

def build_mutton():
    # 岩羊肉：带骨生羊排，红肉白脂，搭一枝岩草
    a = [blob('f0dfc2', (0.38, 0.27, 0.10), (-0.05, 0.02, 0.11), rz=-0.30),
         blob('b54a3f', (0.34, 0.235, 0.11), (-0.05, 0.02, 0.16), rz=-0.30),
         blob('c0564a', (0.26, 0.17, 0.07), (-0.08, 0.02, 0.22), rz=-0.30)]
    for x, y, ang in [(-0.22, 0.04, 0.9), (-0.10, -0.02, 1.0), (0.02, 0.06, 1.05), (0.10, -0.04, 1.15)]:
        a.append(blob('e8a898', (0.022, 0.12, 0.018), (x, y, 0.268), rz=ang))
    a.append(tube('f3ead6', (0.24, 0.02, 0.14), (0.52, 0.06, 0.21), 0.052))
    a.append(blob('f3ead6', (0.075, 0.07, 0.07), (0.54, 0.06, 0.21)))
    a.append(blob('f3ead6', (0.06, 0.055, 0.06), (0.585, -0.01, 0.235)))
    a.append(tube('4f7a3e', (-0.26, 0.10, 0.24), (-0.40, 0.20, 0.34), 0.018))
    for p, ang in [((-0.30, 0.10, 0.29), 0.3), ((-0.35, 0.17, 0.33), 0.9), ((-0.23, 0.15, 0.27), -0.4)]:
        a.append(blob('6a9a50', (0.10, 0.035, 0.018), p, rz=ang, ry=-0.3))
    return a

def build_corn():
    # 火山玉米：一根斜放的玉米棒，满粒 + 两片剥开的苞叶
    v = np.array([0.62, 0.18, 0.34]); v = v / np.linalg.norm(v)
    c = np.array([0.0, 0.0, 0.30])
    n1 = np.cross(v, [0, 0, 1]); n1 /= np.linalg.norm(n1)
    n2 = np.cross(v, n1)
    half = 0.40
    a = [tube('e8b53c', c - v * half, c + v * half, 0.115, 16),
         blob('e8b53c', (0.105, 0.105, 0.105), c - v * half),
         blob('e8b53c', (0.105, 0.105, 0.105), c + v * half)]
    rows, cols = 11, 10
    for i in range(rows):
        tp = -half + (i + 0.5) * (2 * half / rows)
        rad = 0.132 * (0.72 + 0.28 * math.cos(tp / half * math.pi / 2))
        for j in range(cols):
            ang = math.tau * (j + 0.5 * (i % 2)) / cols
            pos = c + v * tp + (n1 * math.cos(ang) + n2 * math.sin(ang)) * rad
            col = ['f5c94a', 'eebb36', 'f8d05c', 'e9b02e'][(i * 3 + j) % 4]
            a.append(blob(col, (0.044, 0.044, 0.044), pos, sub=1))
    a.append(blob('7fa653', (0.34, 0.12, 0.035), (-0.34, -0.12, 0.19), rz=0.85, ry=-0.55, rx=0.25))
    a.append(blob('6a9147', (0.32, 0.11, 0.035), (-0.32, 0.12, 0.16), rz=-0.75, ry=0.45, rx=0.15))
    a.append(blob('8ab25c', (0.26, 0.09, 0.03), (-0.44, 0.00, 0.28), rz=1.4, ry=-0.2))
    return a

def build_potato():
    # 土豆：黄褐椭圆薯块，表皮带芽眼
    a = [blob('c99e63', (0.34, 0.26, 0.21), (0, 0, 0.21), rz=0.15),
         blob('c2955a', (0.24, 0.20, 0.17), (-0.16, 0.04, 0.17), rz=0.5),
         blob('d2a86d', (0.22, 0.19, 0.16), (0.16, -0.04, 0.22), rz=-0.3)]
    speckle(a, (0, 0, 0.21), (0.34, 0.26, 0.21), rz=0.15, n=10, seed=31, size=(0.02, 0.034),
            colors=['9a7445', '8a663c', 'b08a55'])
    return a

def build_tomato():
    # 番茄：红果带绿蒂
    a = [blob('d64836', (0.33, 0.31, 0.26), (0, 0, 0.27)),
         blob('cf4030', (0.24, 0.26, 0.22), (-0.10, 0.06, 0.25)),
         blob('de5442', (0.24, 0.25, 0.22), (0.10, -0.04, 0.26))]
    a.append(tube('4f7a3e', (0, 0, 0.515), (0.02, 0.01, 0.63), 0.024))
    for i in range(5):
        ang = math.tau * i / 5 + 0.3
        a.append(blob('5f8f4a' if i % 2 else '6d9c55', (0.115, 0.045, 0.022),
                      (math.cos(ang) * 0.085, math.sin(ang) * 0.085, 0.525), rz=ang, ry=0.2))
    return a

def _sausage_link(a0, b0, r=0.085, body='a8463c', cap='d9a07e', ringc='7a2f28'):
    a0 = np.array(a0, float); b0 = np.array(b0, float)
    d = b0 - a0; L = float(np.linalg.norm(d)); u = d / L; mid = (a0 + b0) / 2
    parts = []
    m = t.creation.capsule(height=max(L - 2 * r, 0.05), radius=r, count=[12, 8])
    m.apply_transform(t.geometry.align_vectors([0, 0, 1], u)); m.apply_translation(mid)
    parts.append(colored(m, body))
    for s in (-1, 1):
        p = mid + u * s * (L / 2)
        parts.append(tube(cap, p, p + u * s * 0.07, 0.036, 10))
    for f in (-0.28, 0.0, 0.28):
        parts.append(torus(ringc, r * 0.98, 0.014, mid + u * f * L, normal=u, major=14, minor=6))
    return parts

def build_sausage():
    # 香肠：两根烟熏肠，带烤痕和扎口
    a = _sausage_link((-0.34, 0.00, 0.11), (0.26, 0.02, 0.11))
    a += _sausage_link((-0.24, 0.18, 0.15), (0.32, 0.14, 0.15))
    return a

def _berry_cluster(cols, hi, leaf1, leaf2, seed=0, frost=False):
    a = []
    pos = [(-0.02, 0.00, 0.14, 0.115), (0.16, 0.02, 0.13, 0.11), (-0.15, 0.06, 0.12, 0.105),
           (0.04, -0.14, 0.12, 0.105), (-0.04, 0.13, 0.21, 0.10), (0.12, 0.10, 0.23, 0.095)]
    for (x, y, z, r), col in zip(pos, cols):
        a.append(blob(col, (r, r, r * 0.94), (x, y, z)))
        if frost:
            for dx, dy, dz in [(-0.3, -0.3, 0.6), (0.25, -0.2, 0.55), (0.0, 0.3, 0.55)]:
                a.append(blob(hi, (r * 0.3, r * 0.3, r * 0.28), (x + r * dx, y + r * dy, z + r * dz), sub=1))
        else:
            a.append(blob(hi, (r * 0.28, r * 0.28, r * 0.2), (x - r * 0.35, y - r * 0.3, z + r * 0.62), sub=1))
    a.append(blob(leaf1, (0.13, 0.055, 0.025), (0.04, 0.02, 0.345), rz=0.5, ry=0.25))
    a.append(blob(leaf2, (0.11, 0.05, 0.022), (-0.04, 0.04, 0.34), rz=-0.7, ry=0.3))
    a.append(tube('4f7a3e', (0.0, 0.02, 0.33), (0.02, 0.02, 0.40), 0.016))
    return a

def build_berry():
    # 火山莓：深紫浆果串
    return _berry_cluster(['7a3a5c', '8a4168', '6d3353', '84406a', '743554', '93476f'], 'a25c86', '5f8f4a', '6d9c55')

def build_frozen_spring_berries():
    # 霜冻浆果：紫果结满白霜
    return _berry_cluster(['8d7ab5', '9a88c2', '7f6ca8', '9482bd', '8774b0', 'a391c9'], 'd9ecff', '9db8cf', 'b5cde0', frost=True)

def build_thawed_spring_berries():
    # 解冻浆果：粉紫发亮
    return _berry_cluster(['c26b9d', 'd17eb0', 'b55f90', 'cc77a8', 'bb6698', 'da8abc'], 'f0b8d4', '5f8f4a', '6d9c55')

def build_noodle():
    # 面条：一把晾干的手擀面，中间扎纸腰封
    a = []
    rng = _random.Random(41)
    for i in range(11):
        ang = math.tau * i / 11
        oy, oz = math.cos(ang) * 0.085, math.sin(ang) * 0.085
        col = ['ecdcae', 'e3d09b', 'f2e4bc', 'e8d5a4'][i % 4]
        bend = (rng.random() - 0.5) * 0.03
        a.append(tube(col, (-0.36, oy, 0.14 + oz), (-0.05, oy * 0.9, 0.14 + oz * 0.9 + bend), 0.026, 8))
        a.append(tube(col, (0.05, oy * 0.9, 0.14 + oz * 0.9 + bend), (0.36, oy, 0.14 + oz), 0.026, 8))
    a.append(tube('c9a46b', (-0.075, 0, 0.14), (0.075, 0, 0.14), 0.128, 18))
    a.append(torus('b5543c', 0.126, 0.014, (-0.05, 0, 0.14), normal=(1, 0, 0), major=16, minor=6))
    a.append(torus('b5543c', 0.126, 0.014, (0.05, 0, 0.14), normal=(1, 0, 0), major=16, minor=6))
    return a

def _skewer(x0, y, z, seed, order):
    a = []
    rng = _random.Random(seed)
    a.append(tube('c9a06b', (x0 - 0.44, y, z), (x0 + 0.44, y, z), 0.022, 10))
    x = x0 - 0.30
    for kind in order:
        ang = rng.uniform(-0.5, 0.5)
        if kind == 'meat':
            a.append(box('a8463c', (0.105, 0.115, 0.105), (x, y, z + 0.01), ang))
            a.append(box('7a2f28', (0.112, 0.035, 0.112), (x + 0.01, y, z + 0.01), ang))
            a.append(box('c0564a', (0.10, 0.10, 0.03), (x, y, z + 0.06), ang))
        elif kind == 'pepper':
            a.append(box('e8b23c', (0.10, 0.105, 0.10), (x, y, z + 0.01), ang))
        elif kind == 'green':
            a.append(box('7fa653', (0.095, 0.10, 0.095), (x, y, z + 0.01), ang))
        elif kind == 'onion':
            a.append(box('eee2c8', (0.095, 0.10, 0.095), (x, y, z + 0.01), ang))
        x += 0.118
    return a

def build_dish_kebab():
    # 烤肉串：瓷盘上两串滋滋冒油的肉串，肉块夹彩椒洋葱
    a = plate(0.47)
    a += _skewer(0.0, -0.12, 0.17, 51, ['meat', 'pepper', 'meat', 'green', 'meat'])
    a += _skewer(0.04, 0.10, 0.20, 57, ['meat', 'onion', 'meat', 'pepper', 'meat'])
    return a

def build_dish_curry_rice():
    # 咖喱饭：浅碗里一半白饭、一半浓稠咖喱，配土豆/肉/胡萝卜丁
    a = [cyl('4e5960', 0.46, 0.11, (0, 0, 0.055), sections=28),
         cyl('e8dcc4', 0.50, 0.22, (0, 0, 0.20), sections=28),
         torus('c9b48e', 0.47, 0.045, (0, 0, 0.32), major=24, minor=8),
         cyl('c9862b', 0.38, 0.03, (-0.06, 0, 0.33), sections=24),
         blob('c07a22', (0.30, 0.28, 0.05), (-0.08, -0.02, 0.35)),
         blob('f7f1e3', (0.25, 0.27, 0.15), (0.20, -0.03, 0.37))]
    speckle(a, (0.20, -0.03, 0.37), (0.25, 0.27, 0.15), n=22, seed=61, size=(0.018, 0.03),
            colors=['fffaf0', 'eee5d0'])
    for x, y, z, s, c, ang in [(-0.20, -0.08, 0.37, (0.10, 0.09, 0.07), 'e6c26a', 0.3),
                               (-0.04, 0.10, 0.37, (0.10, 0.09, 0.07), '8f3f30', -0.4),
                               (-0.26, 0.12, 0.36, (0.075, 0.07, 0.055), 'd9753a', 0.6),
                               (0.02, -0.16, 0.36, (0.09, 0.08, 0.06), '8f3f30', 0.2),
                               (-0.30, -0.02, 0.36, (0.07, 0.07, 0.05), 'e6c26a', -0.2)]:
        a.append(box(c, s, (x, y, z), ang))
    for x, y in [(-0.12, 0.0), (-0.22, -0.16), (0.0, 0.02), (-0.28, 0.06)]:
        a.append(blob('7fa653', (0.03, 0.03, 0.025), (x, y, 0.385), sub=1))
    return a

def build_dish_pizza():
    # 披萨：焦边饼底、融化奶酪、红色酱圈、腊肠片和罗勒叶
    a = plate(0.48) + [
         cyl('cf9550', 0.41, 0.09, (0, 0, 0.155), sections=28),
         torus('c4553a', 0.36, 0.026, (0, 0, 0.20), major=26, minor=8),
         cyl('f2cf6b', 0.355, 0.04, (0, 0, 0.195), sections=28)]
    for i in range(6):
        ang = math.tau * i / 6 + 0.35
        x, y = math.cos(ang) * 0.21, math.sin(ang) * 0.21
        a.append(disc('b5443a', (x, y, 0.222), (0, 0, 1), 0.062, 0.022, 14))
        a.append(disc('8f332c', (x, y, 0.236), (0, 0, 1), 0.022, 0.012, 10))
    for x, y, ang in [(-0.05, -0.22, 0.5), (0.16, 0.12, -0.6), (-0.20, 0.06, 1.2), (0.02, 0.02, 0.2)]:
        a.append(blob('5f8f4a', (0.07, 0.035, 0.016), (x, y, 0.228), rz=ang))
    for x, y in [(0.10, -0.10), (-0.14, -0.12), (0.22, 0.0), (-0.02, 0.18)]:
        a.append(blob('f7dc8e', (0.022, 0.022, 0.014), (x, y, 0.222), sub=1))
    return a

def build_dish_corn_tortilla():
    # 玉米饼：三张叠放的黄金玉米饼，焦斑 + 玉米粒 + 盘边撒的馅料
    a = plate(0.47) + [
         blob('e0ae45', (0.38, 0.36, 0.05), (-0.02, 0.02, 0.15), rz=0.2),
         blob('e8b850', (0.365, 0.345, 0.05), (-0.05, 0.00, 0.19), rz=-0.25, rx=0.04),
         blob('f2c860', (0.35, 0.335, 0.052), (-0.03, 0.02, 0.232), rz=0.35, rx=-0.04)]
    rng = _random.Random(71)
    for _ in range(11):
        th = rng.uniform(0.05, 0.62); ph = rng.uniform(0, 6.28)
        p = surf((-0.03, 0.02, 0.232), (0.35, 0.335, 0.052), th, ph, rz=0.35, rx=-0.04)
        a.append(blob('b07a28', (rng.uniform(0.04, 0.075), rng.uniform(0.03, 0.055), 0.012),
                      p + np.array([0, 0, 0.004]), rz=rng.uniform(0, 3), sub=1))
    for x, y in [(-0.18, 0.14), (0.12, 0.10), (0.20, -0.08), (-0.02, -0.20), (-0.26, -0.02), (0.05, 0.24)]:
        a.append(blob('f5c94a', (0.032, 0.028, 0.024), (x, y, 0.298), rz=rng.uniform(0, 3), sub=1))
    for x, y, z, s, c, ang in [(0.29, -0.23, 0.145, (0.085, 0.08, 0.06), '8f3f30', 0.3),
                               (0.37, -0.15, 0.135, (0.075, 0.07, 0.055), 'd9753a', -0.5),
                               (0.23, -0.32, 0.135, (0.07, 0.065, 0.05), '7fa653', 0.8),
                               (0.35, -0.28, 0.175, (0.065, 0.06, 0.045), 'e6c26a', 0.1),
                               (0.42, -0.24, 0.12, (0.06, 0.055, 0.045), '7fa653', -0.3)]:
        a.append(box(c, s, (x, y, z), ang))
    a.append(blob('6d9c55', (0.09, 0.045, 0.02), (0.10, 0.06, 0.30), rz=0.5, ry=0.2))
    return a

def build_dish_hot_spring_tea():
    # 地热浆果茶：白瓷杯碟，粉红茶汤上漂一颗浆果
    a = plate(0.46) + [
         cyl('e8dcc4', 0.26, 0.05, (0, 0, 0.14), sections=24),
         cyl('f2e9d8', 0.22, 0.10, (0, 0, 0.21), sections=24),
         open_cyl('f2e9d8', 0.36, 0.34, (0, 0, 0.40), sections=28),
         torus('d9cdb6', 0.35, 0.032, (0, 0, 0.565), major=26, minor=8),
         cyl('d8779c', 0.348, 0.03, (0, 0, 0.566), sections=28),
         blob('c26b9d', (0.075, 0.075, 0.07), (0.10, -0.08, 0.595)),
         blob('5f8f4a', (0.08, 0.04, 0.018), (-0.10, 0.06, 0.592), rz=0.5),
         torus('e8dcc4', 0.11, 0.032, (0.36, 0, 0.43), normal=(0, 1, 0), major=16, minor=8)]
    return a

def build_dish_hot_spring_cream():
    # 暖泉莓乳羹：粉奶油羹，顶上奶油花和浆果
    a = bowl('e6d8c0', 'efc0b5')
    a.append(blob('f7e6de', (0.20, 0.20, 0.12), (0, 0, 0.46)))
    a.append(blob('fbf1ea', (0.11, 0.11, 0.08), (0.02, 0.02, 0.55)))
    a.append(blob('c26b9d', (0.07, 0.07, 0.065), (0.16, -0.08, 0.50)))
    a.append(blob('d17eb0', (0.06, 0.06, 0.055), (-0.14, -0.10, 0.47)))
    a.append(blob('5f8f4a', (0.075, 0.038, 0.016), (-0.05, 0.10, 0.52), rz=0.4))
    return a

EXTRA = {
    'corn': build_corn, 'mutton': build_mutton, 'egg': build_egg, 'potato': build_potato,
    'tomato': build_tomato, 'rice': build_rice, 'cheese': build_cheese, 'sausage': build_sausage,
    'curry': build_curry, 'bread': build_bread, 'berry': build_berry, 'noodle': build_noodle,
    'dish_kebab': build_dish_kebab, 'dish_curry_rice': build_dish_curry_rice,
    'dish_pizza': build_dish_pizza, 'dish_corn_tortilla': build_dish_corn_tortilla,
    'frozen_spring_berries': build_frozen_spring_berries, 'thawed_spring_berries': build_thawed_spring_berries,
    'dish_hot_spring_tea': build_dish_hot_spring_tea, 'dish_hot_spring_cream': build_dish_hot_spring_cream,
}

models={'chili':'chili_pepper.glb','fruit':'watermelon_slices.glb','ice':'ice_cubes.glb','mushroom':'mushroom.glb','frost_spore':'mushroom.glb','flour':'flour.glb','cream':'cream.glb','snow_cream':'cream.glb','black_salt':'black_salt.glb','oil':'hot_oil.glb','coins':'gold_clover_coin.glb','gacha_coin':'gold_clover_coin.glb'}
keys=set(models)|set('pan staff mantle helmet lantern medal old_recipe_book old_transport_map snow_freight_tag snow_hall_half_tag snow_transport_manifest ch02_warehouse_gold_page ch02_warehouse_w_c073 ferris_ticket document ticket ice_castle_keys snow_old_crate_key matches reins fuel protective_gear caramel winter_honey chocolate butter sugar burnt_scraps ingredient candy sauce soup stew pudding fire_ring ice_shot cream_guard pastry_shield dark_dish baked_sweet_potato sweet_potato cold crust spicy bitter dish_lava_pudding dish_snow_night_honey_milk dish_caramel_oil dish_lava_candy dish_smooth_sauce dish_cocoa_butter dish_sweet_cream dish_tent_soup'.split())
def render(meshes,out):
    size=256
    # Orthographic camera, consistent warm upper-left key and cool fill.
    f=np.array([.75,-1.1,.95]);f/=np.linalg.norm(f)
    right=np.cross([0,0,1],f);right/=np.linalg.norm(right)
    up=np.cross(f,right)
    faces=[];colors=[];normals=[]
    for m in meshes:
        if not len(m.faces):continue
        faces.append(m.triangles)
        try: colors.append(np.array(m.visual.face_colors)[:,:3])
        except:colors.append(np.tile([180,155,120],(len(m.faces),1)))
        normals.append(m.face_normals)
    tr=np.concatenate(faces);col=np.concatenate(colors).astype(float);n=np.concatenate(normals)
    px=tr@right;py=tr@up;depth=(tr@f).mean(1)
    sc=198/max(px.max()-px.min(),py.max()-py.min(),.001)
    px=(px-(px.max()+px.min())/2)*sc+size/2;py=-(py-(py.max()+py.min())/2)*sc+size/2-5
    light=np.array([-.5,-.8,1.6]);light/=np.linalg.norm(light)
    shade=.56+.52*np.maximum(n@light,0)+.13*np.maximum(n@f,0)
    col=np.clip(col*shade[:,None]+np.array([8,5,1]),0,255).astype(int)
    image=Image.new('RGBA',(size,size));shadow=Image.new('RGBA',(size,size));sd=ImageDraw.Draw(shadow)
    sd.ellipse((48,210,208,236),fill=(0,0,0,110));image.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(9)))
    draw=ImageDraw.Draw(image)
    for i in np.argsort(depth):
        if n[i]@f<-.001:continue
        draw.polygon(list(zip(px[i],py[i])),fill=tuple(col[i])+(255,))
    image.save(out)
import sys
keys|=set(EXTRA)
keys.add("lucky_scale")
for k in sorted(set(sys.argv[1:]) if len(sys.argv)>1 else keys):
    try:render(create(k),OUT/(k+'.png'))
    except Exception as e:print(k,e);render(bowl(),OUT/(k+'.png'))
    print(k,flush=True)
