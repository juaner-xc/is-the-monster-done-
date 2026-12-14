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
def cyl(c,r,h,p=(0,0,0),axis=(0,0,1)):
    m=t.creation.cylinder(radius=r,height=h,sections=24);m.apply_transform(t.geometry.align_vectors([0,0,1],axis));m.apply_translation(p);return colored(m,c)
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
keys.add("lucky_scale")
for k in sorted(set(sys.argv[1:]) if len(sys.argv)>1 else keys):
    try:render(create(k),OUT/(k+'.png'))
    except Exception as e:print(k,e);render(bowl(),OUT/(k+'.png'))
    print(k,flush=True)
