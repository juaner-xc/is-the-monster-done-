import bpy, math, random, os, json, struct
from mathutils import Vector
from pathlib import Path
random.seed(81)
OUT=Path(__file__).resolve().parent.parent/'assets'/'town_props'/'curio'
OUT.mkdir(parents=True,exist_ok=True)
SOURCE=OUT/'source'
SOURCE.mkdir(exist_ok=True)
(SOURCE/'.gdignore').touch()
# Independent modeling scene, preserving the user's existing scene.
scene=bpy.data.scenes.new('Snow Night Curio Workshop')
bpy.context.window.scene=scene
M={}
def mat(name,hex,metal=0.,rough=.75,emit=0.):
    c=tuple(int(hex[i:i+2],16)/255 for i in (0,2,4))
    def srgb(x):return x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4
    c=tuple(map(srgb,c))
    m=bpy.data.materials.new(name);m.diffuse_color=(*c,1);m.use_nodes=True
    p=next((n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED'),None) or m.node_tree.nodes.new('ShaderNodeBsdfPrincipled');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Metallic'].default_value=metal;p.inputs['Roughness'].default_value=rough
    if emit:p.inputs['Emission Color'].default_value=(*c,1);p.inputs['Emission Strength'].default_value=emit
    M[name]=m;return m
for n,h,me,r,e in [
('Walnut','644029',0,.82,0),('Oak','9d6539',0,.8,0),('Oak light','b17d48',0,.85,0),('Oak dark','754522',0,.85,0),('Plank shadow','432b23',0,.8,0),
('Ivory plaster','e9cda1',0,.9,0),('Stone','81766f',0,.92,0),('Stone light','a89c8e',0,.9,0),('Snow','f4f8ff',0,.95,0),('Snow blue','dce9f4',0,.9,0),
('Roof red','8c3d3e',0,.86,0),('Roof brown','78463b',0,.85,0),('Roof russet','ad574a',0,.85,0),('Velvet','a32d3c',0,.82,0),('Velvet fold','742331',0,.85,0),
('Pine','275943',0,.84,0),('Pine light','487c57',0,.8,0),('Brass','c99a50',.55,.38,0),('Gold','f1c573',.45,.34,0),('Amber','ffcb79',0,.4,1.3),('Lantern glow','ffe2a2',0,.4,2.6),
('Iron','3d4245',.45,.58,0),('Leather','35604c',0,.75,0),('Cream leather','d19b58',0,.8,0),('Glass blue','609baf',.15,.25,0),
('Hedgehog fur','754533',0,.88,0),('Hedgehog face','d0a170',0,.85,0),('Cream','efe3b8',0,.8,0),('Eye','201815',0,.35,0),('Crystal','ad82ed',.18,.32,.45),('Ruby','cc4950',.1,.35,.1),
('Cherrywood','9c5938',0,.7,0),('Deer wood','bd8451',0,.68,0),('Dark leather','593a2e',0,.8,0)]:
    mat(n,h,me,r,e)
col=None
def group(name):
    global col
    col=bpy.data.collections.new(name);scene.collection.children.link(col);return col
def attach(o,name,m):
    o.name=name
    for c in list(o.users_collection):c.objects.unlink(o)
    col.objects.link(o)
    if m:o.data.materials.append(M[m])
    return o
def bevel(o,w=.05,seg=2):
    if w>0:
        mod=o.modifiers.new('Rounded artisan edges','BEVEL');mod.width=w;mod.segments=seg
        mod=o.modifiers.new('Weighted normals','WEIGHTED_NORMAL');mod.keep_sharp=True
def box(n,p,s,m,b=.035,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p);o=bpy.context.object;o.scale=s;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.rotation_euler=rot;attach(o,n,m);bevel(o,b);return o
def uv(n,p,s,m,segments=20,rings=12,rot=(0,0,0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,location=p);o=bpy.context.object;o.scale=s;o.rotation_euler=rot;attach(o,n,m)
    for f in o.data.polygons:f.use_smooth=True
    return o
def ico(n,p,s,m,sub=1,rot=(0,0,0)):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=sub,location=p);o=bpy.context.object;o.scale=s;o.rotation_euler=rot;return attach(o,n,m)
def cylinder(n,p,r,d,m,verts=20,r2=None,rot=(0,0,0)):
    if r2 is None:bpy.ops.mesh.primitive_cylinder_add(vertices=verts,radius=r,depth=d,location=p)
    else:bpy.ops.mesh.primitive_cone_add(vertices=verts,radius1=r,radius2=r2,depth=d,location=p)
    o=bpy.context.object;o.rotation_euler=rot;attach(o,n,m)
    for f in o.data.polygons:f.use_smooth=len(f.vertices)==4
    return o
def beam(n,a,b,w,d,m,round=.035):
    a,b=Vector(a),Vector(b);o=box(n,(a+b)/2,(w,d,(b-a).length),m,round);o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();return o
def rod(n,a,b,r,m,verts=12,r2=None):
    a,b=Vector(a),Vector(b);o=cylinder(n,(a+b)/2,r,(b-a).length,m,verts,r2);o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();return o
def torus(n,p,major,minor,m,rot=(0,0,0),segments=32):
    bpy.ops.mesh.primitive_torus_add(major_segments=segments,minor_segments=8,location=p,major_radius=major,minor_radius=minor,rotation=rot);return attach(bpy.context.object,n,m)
def mesh(n,verts,faces,m):
    me=bpy.data.meshes.new(n);me.from_pydata(verts,[],faces);me.update();o=bpy.data.objects.new(n,me);col.objects.link(o);o.data.materials.append(M[m]);return o
def tube(n,pts,r,m):
    cr=bpy.data.curves.new(n,'CURVE');cr.dimensions='3D';cr.bevel_depth=r;cr.bevel_resolution=2;sp=cr.splines.new('POLY');sp.points.add(len(pts)-1)
    for p,v in zip(sp.points,pts):p.co=(*v,1)
    o=bpy.data.objects.new(n,cr);col.objects.link(o);cr.materials.append(M[m]);return o
def star(n,p,r,m,axis='Y'):
    x,y,z=p;vs=[]
    for i in range(10):
        t=math.pi/2+i*math.pi/5;rr=r if i%2==0 else r*.43
        vs.append((x+rr*math.cos(t),y,z+rr*math.sin(t)) if axis=='Y' else (x+rr*math.cos(t),y+rr*math.sin(t),z))
    return mesh(n,vs,[tuple(range(10))],m)
def snowbank(p,s):
    return uv('Soft drift',p,s,'Snow',16,8)
def lantern(x,y,z,s=1):
    cylinder('Lantern bottom',(x,y,z-.27*s),.26*s,.09*s,'Brass',12);cylinder('Amber glass',(x,y,z),.19*s,.50*s,'Lantern glow',8)
    for i in range(8):
        a=i*math.tau/8;rod('Lantern rib',(x+.22*s*math.cos(a),y+.22*s*math.sin(a),z-.23*s),(x+.22*s*math.cos(a),y+.22*s*math.sin(a),z+.25*s),.022*s,'Iron',8)
    cylinder('Lantern pointed cap',(x,y,z+.35*s),.31*s,.22*s,'Brass',8,.07*s);torus('Hanging loop',(x,y,z+.53*s),.09*s,.024*s,'Brass',(math.pi/2,0,0),16)
def garland(x0,x1,y,z):
    for i in range(24):
        f=i/23;x=x0+(x1-x0)*f;zz=z-.30*math.sin(f*math.pi)
        ico('Fir foliage',(x,y,zz),(.25,.18,.17),'Pine light' if i%3==0 else 'Pine',1)
        if i%3==0:uv('Holly berries',(x,y-.15,zz-.06),(.075,.06,.075),'Ruby',12,8)
        if i%4==0:uv('Golden fairy bulb',(x,y-.11,zz-.11),(.06,.06,.07),'Amber',10,6)
def wreath(x,y,z,r):
    torus('Fir wreath',(x,y,z),r,.12,'Pine',(math.pi/2,0,0),32)
    for i in range(20):
        a=i*math.tau/20;ico('Wreath needles',(x+r*math.cos(a),y-.04,z+r*math.sin(a)),(.16,.11,.15),'Pine light' if i%3==0 else 'Pine')
        if i%4==0:uv('Wreath berry',(x+r*math.cos(a),y-.12,z+r*math.sin(a)),(.08,.06,.08),'Ruby',10,6)
    uv('Red bow left',(x-.18,y-.16,z-r),(.26,.075,.13),'Velvet',14,8,rot=(0,.35,0));uv('Red bow right',(x+.18,y-.16,z-r),(.26,.075,.13),'Velvet',14,8,rot=(0,-.35,0));uv('Bow knot',(x,y-.22,z-r),(.12,.08,.12),'Gold',12,8)
def window(x,y,z,w,h):
    box('Recessed amber window',(x,y,z),(w,.13,h),'Plank shadow',.07)
    box('Golden glowing panes',(x,y-.078,z),(w-.18,.06,h-.18),'Amber',.02)
    for dx in (-w/2,w/2):box('Mullion',(x+dx,y-.14,z),(.11,.15,h+.15),'Walnut',.02)
    for dz in (-h/2,h/2):box('Sill',(x,y-.14,z+dz),(w+.23,.21,.12),'Walnut',.025)
    for dx in (-w/4,0,w/4):box('Window mullion',(x+dx,y-.14,z),(.065,.09,h),'Brass',.012)
    for dz in (-h/4,0,h/4):box('Window crossbar',(x,y-.14,z+dz),(w,.09,.055),'Brass',.012)
    snowbank((x,y-.22,z-h/2+.06),(w*.54,.15,.10))
def chest(x,y,z,s):
    box('Chest body',(x,y,z+.32*s),(1.1*s,.65*s,.64*s),'Walnut',.06*s)
    box('Chest rounded lid',(x,y,z+.67*s),(1.15*s,.69*s,.16*s),'Oak',.07*s)
    for dx in (-.4,.4):
        box('Chest brass strap',(x+dx*s,y-.34*s,z+.37*s),(.12*s,.05,.73*s),'Brass',.018)
        box('Chest lid strap',(x+dx*s,y,z+.77*s),(.12*s,.7*s,.035*s),'Brass',.01)
    box('Chest lock',(x,y-.37*s,z+.42*s),(.18*s,.06,.2*s),'Gold',.02)
def barrel(x,y,z,s):
    cylinder('Barrel staves',(x,y,z+.44*s),.43*s,.86*s,'Oak',16)
    for dz in (.12,.66):
        torus('Barrel hoop',(x,y,z+dz*s),.424*s,.04*s,'Iron',segments=24)
    cylinder('Barrel top',(x,y,z+.89*s),.43*s,.07*s,'Oak dark',16)
def export_collection(c,name):
    bpy.ops.object.select_all(action='DESELECT')
    for o in c.objects:o.select_set(True)
    bpy.context.view_layer.objects.active=next(iter(c.objects))
    # Create an optimized single mesh export while retaining individual objects in the .blend.
    bpy.ops.object.duplicate()
    bpy.ops.object.convert(target='MESH')
    bpy.ops.object.join()
    merged=bpy.context.object
    merged.name=name
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_format='GLB',use_selection=True,export_apply=True)
    bpy.data.objects.remove(merged,do_unlink=True)
    # Blender can export other scenes; expose only this exact asset as the game scene.
    f=OUT/(name+'.glb');raw=f.read_bytes();n,t=struct.unpack_from('<II',raw,12)
    d=json.loads(raw[20:20+n]);rest=raw[20+n:]
    index=next(i for i,x in enumerate(d['nodes']) if x.get('name')==name)
    d['scenes']=[{'name':name,'nodes':[index]}];d['scene']=0
    encoded=json.dumps(d,separators=(',',':')).encode();encoded+=b' '*((-len(encoded))%4)
    f.write_bytes(struct.pack('<4sII',b'glTF',2,20+len(encoded)+len(rest))+struct.pack('<II',len(encoded),0x4e4f534a)+encoded+rest)
# ===== Main building =====
shop=group('01 Snow Night Curio Pawnshop')
# Elevated stone foundation, walkable stone apron, hand-laid paving.
box('Foundation',(0,0,.16),(12.5,8.2,.32),'Stone',.12)
for j in range(3):
    for i in range(17):
        x=-6.2+i*.75+(j%2)*.17
        box('Stone apron paver',(x,-4.25-j*.57,.12-j*.04),(.70,.52,.18),'Stone light' if (i+j)%4==0 else 'Stone',.055)
for x in (-5.9,5.9):
    for i in range(15):box('Side wall stone footing',(x,-3.7+i*.51,.36),(.40,.48,.36),'Stone light' if i%3==0 else 'Stone',.055)
# Back and side walls: cream plaster interrupted by heavy structural timber.
box('Back plaster',(0,3.6,2.23),(11.6,.34,3.9),'Ivory plaster',.06)
for x in (-5.75,5.75):box('Side plaster',(x,0,2.23),(.34,7.1,3.9),'Ivory plaster',.06)
# Front: left glazed window bay, right counter opening, center shop pillar.
box('Left plaster bay',(-3.75,-3.55,2.23),(4,.34,3.9),'Ivory plaster',.05)
box('Upper front fascia',(2,-3.55,3.93),(7,.39,.49),'Oak dark',.045)
for x in (-5.8,-1.65,5.8):
    box('Massive front oak post',(x,-3.62,2.27),(.34,.43,4.05),'Walnut',.065)
    box('Carved column plinth',(x,-3.64,.45),(.53,.56,.48),'Oak dark',.055)
    box('Column capital',(x,-3.63,3.93),(.55,.6,.30),'Oak',.045)
for x in (-5.8,5.8):
    for y in (-3.5,0,3.5):box('Side structural post',(x,y,2.3),(.39,.38,4),'Walnut',.04)
    for y in (-2.4,1.1):
        beam('Diagonal timber brace',(x,y-.90,.65),(x,y+.90,3.85),.25,.23,'Walnut')
    box('Long side sill',(x,0,.65),(.4,7.5,.24),'Oak dark')
    box('Long side eave',(x,0,4.05),(.42,7.8,.28),'Walnut')
for x in (-4,-2.5):window(x,-3.78,2.15,1.38,2.32)
box('Window fascia',(-3.25,-3.85,3.56),(3.55,.26,.21),'Oak')
# Roof built as individual tile rows with uneven snow banks.
w=6.4; eave=4.14; peak=7.35; dep=8.6
for side in (-1,1):
    verts=[(0,-dep/2,peak),(side*w,-dep/2,eave),(side*w,dep/2,eave),(0,dep/2,peak)]
    mesh('Roof underlay',verts,[(0,1,2,3)] if side==-1 else [(3,2,1,0)],'Roof brown')
    ang=math.atan2(peak-eave,w)*side
    for row in range(11):
        f=(row+.5)/11;x=side*w*f;z=peak-(peak-eave)*f
        for k in range(15):
            y=-4.12+k*.58+(row%2)*.08
            box('Individual cedar shingle',(x,y,z+.025),(.69,.58,.12),random.choice(['Roof brown','Roof red','Roof russet']),.045,rot=(0,ang,0))
    # Thick uneven snow blanket, preserving visible bands of red tile along the eaves.
    nv=[];nf=[];nx=12;ny=24
    for i in range(nx+1):
        for j in range(ny+1):
            y=-4.30+8.60*j/ny
            end=.83+.07*math.sin(j*.65)+.03*math.sin(j*1.7)
            f=end*i/nx
            nv.append((side*w*f,y,peak-(peak-eave)*f+.19+.06*math.sin(i*1.6+j*.7)))
    for i in range(nx):
        for j in range(ny):
            q=i*(ny+1)+j;face=(q,q+1,q+ny+2,q+ny+1)
            nf.append(face if side==1 else face[::-1])
    sn=mesh('Sculpted snowy roof',nv,nf,'Snow');sol=sn.modifiers.new('Snow thickness','SOLIDIFY');sol.thickness=.18;bevel(sn,.035,2)
    for j in range(15):
        y=-4.15+j*.58;f=.84+.07*math.sin(j*1.05)
        snowbank((side*w*f,y,peak-(peak-eave)*f+.10),(.43,.37,.12))
    for y in (-4.36,4.36):
        beam('Heavy gable bargeboard',(0,y,peak+.03),(side*w,y,eave),.29,.26,'Walnut',.05)
    for j in range(8):
        y=-3.9+j*1.05
        rod('Icicle',(side*(w-.04),y,eave-.04),(side*(w-.04),y,eave-random.uniform(.18,.54)),.07,'Snow blue',8,.008)
# Front gable panel and carvings.
mesh('Front cream gable',[(-5.75,-3.56,4.05),(5.75,-3.56,4.05),(0,-3.56,7.15)],[(0,1,2)],'Ivory plaster')
mesh('Back cream gable',[(-5.75,3.6,4.05),(0,3.6,7.15),(5.75,3.6,4.05)],[(0,1,2)],'Ivory plaster')
beam('Gable central kingpost',(0,-3.78,4.18),(0,-3.78,7.08),.27,.23,'Walnut')
for side in (-1,1):
    beam('Gable diagonal',(0,-3.78,4.42),(side*3.35,-3.78,5.33),.22,.22,'Walnut')
box('Gable lower beam',(0,-3.78,4.18),(11.8,.4,.31),'Walnut')
# Central circular upper window with brass spokes.
uv('Round amber attic window',(0,-3.95,5.80),(.57,.065,.57),'Amber',24,12)
torus('Round carved wood frame',(0,-4.01,5.8),.59,.12,'Walnut',(math.pi/2,0,0))
for i in range(6):
    a=i*math.pi/3;rod('Attic lead spoke',(0,-4.025,5.8),(.52*math.cos(a),-4.025,5.8+.52*math.sin(a)),.026,'Brass',8)
# Chimney with staggered stone courses.
box('Chimney shaft',(-4,1.8,6.55),(1.05,1.03,2.75),'Stone',.08)
for j in range(6):
    z=5.55+j*.42
    for i in range(2):
        box('Chimney block',(-4.24+i*.46,1.23,z),(.43,.13,.32),random.choice(['Stone','Stone light']),.035)
box('Chimney cap',(-4,1.8,8.02),(1.35,1.33,.27),'Stone',.08);snowbank((-4,1.8,8.18),(.71,.69,.15))
# Open trading counter and shelving, with sculpted wood trim.
box('Counter base',(2.05,-3.10,.95),(6.7,1.03,1.38),'Oak dark',.09)
for i in range(12):
    x=-1.02+i*.55;box('Counter carved panel',(x,-3.67,.95),(.48,.09,.96),'Oak' if i%2 else 'Oak light',.045)
    beam('Panel inset chevron',(x-.16,-3.74,.71),(x,-3.74,1.20),.045,.045,'Walnut',.009)
    beam('Panel inset chevron',(x,-3.74,1.20),(x+.16,-3.74,.71),.045,.045,'Walnut',.009)
box('Counter top',(2.05,-3.10,1.69),(6.92,1.29,.22),'Walnut',.08)
box('Velvet table runner',(2.25,-3.1,1.82),(1.55,1.30,.055),'Velvet',.025)
box('Velvet hanging',(2.25,-3.79,1.38),(1.55,.04,.92),'Velvet',.012)
for i in range(11):rod('Gold runner fringe',(1.54+i*.142,-3.83,.94),(1.54+i*.142,-3.83,.80),.026,'Gold',8)
star('Runner embroidery',(2.25,-3.835,1.34),.24,'Gold')
# Draped red curtains with real folds and gold ropes.
for sign,x in [(-1,-1.40),(1,5.60)]:
    vs=[];fs=[]
    for i in range(10):
        f=i/9
        for j in range(13):
            t=j/12;zz=1.77+2.20*t;wide=.94-.55*math.sin(math.pi*t)
            vs.append((x-sign*wide*f,-3.93+.045*math.sin(i*2.6),zz))
    for i in range(9):
        for j in range(12):
            a=i*13+j;fs.append((a,a+1,a+14,a+13))
    o=mesh('Heavy burgundy curtain',vs,fs,'Velvet');sol=o.modifiers.new('Fabric thickness','SOLIDIFY');sol.thickness=.035
    tube('Gold curtain tie',[(x-sign*.12,-4.04,2.65),(x-sign*.40,-4.07,2.61),(x-sign*.56,-4.01,2.66)],.045,'Gold')
    rod('Curtain tassel',(x-sign*.38,-4.07,2.63),(x-sign*.38,-4.07,2.35),.06,'Gold',12,.03)
# Rich display cabinet behind shopkeeper.
for x in (-3.9,0,3.85):
    box('Display cabinet backing',(x,3.23,2.20),(3.55,.15,3.55),'Walnut',.04)
    for dx in (-1.73,1.73):box('Cabinet stile',(x+dx,2.90,2.19),(.15,.62,3.65),'Oak',.03)
    for z in (.55,1.53,2.51,3.42):
        box('Cabinet shelf',(x,2.85,z),(3.55,.78,.14),'Oak light',.03)
        box('Shelf gold lip',(x,2.43,z+.06),(3.54,.035,.055),'Brass',.012)
    for k in range(3):
        xx=x-1.19+k*1.16;z=1.6
        if k==0:chest(xx,2.75,z,.72)
        elif k==1:
            cylinder('Antique bottle',(xx,2.75,z+.25),.18,.45,'Glass blue',14,.11);cylinder('Bottle stopper',(xx,2.75,z+.55),.12,.14,'Brass',12)
        else:
            cylinder('Crystal pedestal',(xx,2.75,z+.08),.24,.14,'Brass',12);ico('Arcane crystal',(xx,2.75,z+.41),(.21,.2,.35),'Crystal',1)
    for i in range(5):
        box('Old magical book',(x-1.35+i*.28,2.72,2.78),(.24,.35,.45+random.random()*.10),random.choice(['Velvet','Leather','Oak dark']),.02)
        box('Gilt spine',(x-1.35+i*.28,2.52,2.84),(.15,.035,.045),'Gold',.01)
    uv('Glass globe',(x+.97,2.75,2.98),(.32,.32,.35),'Glass blue',16,10);cylinder('Globe stand',(x+.97,2.75,2.57),.29,.12,'Brass',16)
# Illuminated brass sign, gazebo garlands, warm lanterns.
garland(-5.6,5.6,-4.08,4.19);wreath(0,-4.07,4.70,.47)
for x in (-5.5,-.83,5.40):lantern(x,-4.13,3.42,.78)
beam('Iron sign arm',(-5.75,-3.7,3.68),(-6.9,-4.5,3.68),.11,.1,'Brass')
for x in (-6.7,-7.18):rod('Sign chain',(x,-4.47,3.65),(x,-4.47,3.24),.032,'Brass',8)
uv('Round carved shop sign',(-6.94,-4.49,2.79),(.71,.14,.71),'Walnut',24,12)
torus('Sign brass rim',(-6.94,-4.64,2.79),.68,.066,'Gold',(math.pi/2,0,0))
uv('Pan emblem',(-7.04,-4.67,2.67),(.35,.035,.23),'Gold',20,10,rot=(0,.3,0));rod('Pan emblem handle',(-6.80,-4.68,2.79),(-6.48,-4.68,3.08),.052,'Gold',10)
star('Sign star',(-7.2,-4.66,3.18),.14,'Gold')
for x in (-6.4,6.4):
    barrel(x,-3.1,.18,.95);snowbank((x,-3.1,1.08),(.40,.39,.075))
for x,y in [(-5.7,-4.65),(5.7,-4.65),(-6.4,2.4),(6.2,2.5)]:snowbank((x,y,.16),(.72,.50,.19))
# Two small matching roofed open display pavilions on each flank.
def display_pavilion(x, y):
    box('Display platform',(x,y,.18),(5.2,4.7,.36),'Stone',.08)
    for side in (-1,1):
        for yy in (y-1.95,y+1.95):
            box('Exhibit post',(x+side*2.33,yy,1.70),(.29,.29,2.95),'Walnut',.05)
        beam('Exhibit gable trim',(x,y-2.15,4.38),(x+side*2.65,y-2.15,3.15),.22,.22,'Walnut')
        for row in range(5):
            f=(row+.5)/5
            for j in range(8):
                box('Pavilion roof tiles',(x+side*2.65*f,y-2.04+j*.58,4.38-1.23*f),(.64,.57,.12),'Roof red' if j%3 else 'Roof brown',.035,rot=(0,side*math.atan2(1.23,2.65),0))
        for j in range(11):
            yy=y-2.04+j*.41
            uv('Pavilion snow drift',(x+side*.83,yy,4.12),(1.05,.30,.15),'Snow',12,6,rot=(0,side*.40,0))
        lantern(x+side*2.22,y-2.11,2.70,.60)
    garland(x-2.2,x+2.2,y-2.18,3.14)
    box('Product velvet dais',(x,y+.20,.51),(3.5,2.45,.28),'Walnut',.09)
    box('Gold dais rim',(x,y+.2,.68),(3.45,2.40,.06),'Brass',.035)
    box('Product crimson felt',(x,y+.2,.73),(3.3,2.25,.06),'Velvet',.025)
display_pavilion(-9.35,1.25)
display_pavilion(9.35,1.25)
# Shopkeeper: charming chestnut hedgehog, with sculpted quills, glasses, vest and apron.
keeper=group('02 Chestnut shopkeeper')
uv('Body',(0,0,.83),(.57,.45,.68),'Hedgehog fur',24,16)
uv('Wool vest',(0,-.30,.79),(.50,.22,.56),'Cream',24,14)
uv('Leather apron',(0,-.45,.70),(.43,.09,.49),'Dark leather',20,12)
for x in (-.21,.21):beam('Apron strap',(x,-.37,1.18),(x,-.47,.85),.10,.05,'Oak dark',.015)
uv('Hedgehog head',(0,-.04,1.53),(.57,.49,.55),'Hedgehog fur',24,16)
uv('Soft face',(0,-.43,1.50),(.44,.24,.39),'Hedgehog face',24,16)
uv('Muzzle',(0,-.64,1.36),(.28,.23,.20),'Cream',20,12)
uv('Nose',(0,-.83,1.43),(.11,.075,.075),'Eye',16,10)
for side in (-1,1):
    uv('Ear',(side*.47,-.10,1.72),(.17,.13,.20),'Hedgehog face',16,10)
    uv('Inner ear',(side*.48,-.20,1.73),(.095,.045,.12),'Cherrywood',12,8)
    uv('Black eye',(side*.19,-.63,1.59),(.072,.048,.09),'Eye',16,10)
    uv('Eye catchlight',(side*.19-.023,-.675,1.625),(.021,.012,.021),'Snow',10,6)
    torus('Round brass spectacles',(side*.19,-.685,1.59),.133,.022,'Brass',(math.pi/2,0,0),24)
    rod('Spectacle arm',(side*.30,-.665,1.61),(side*.45,-.29,1.62),.017,'Brass',8)
    uv('Sleeve',(side*.54,-.18,.91),(.18,.2,.36),'Cream',16,12,rot=(0,side*.35,0))
    uv('Hand',(side*.66,-.27,.63),(.16,.14,.16),'Hedgehog face',16,10)
    uv('Boot',(side*.22,-.04,.12),(.21,.31,.14),'Dark leather',16,10)
rod('Spectacles bridge',(-.06,-.69,1.60),(.06,-.69,1.60),.018,'Brass',8)
for j in range(8):
    theta=math.pi*.17+j*math.pi*.085
    for i in range(15):
        a=math.pi*.05+i*math.pi*.90/14
        # Quills fan around the back and sides, not the face.
        p=Vector((.50*math.sin(theta)*math.cos(a),.47*math.sin(theta)*math.sin(a),1.52+.50*math.cos(theta)))
        v=(p-Vector((0,0,1.50))).normalized();rod('Individually shaped quill',p,p+v*.22,.052,'Hedgehog fur' if (i+j)%3 else 'Cherrywood',7,.006)
for i in range(3):uv('Apron brass button',(.29,-.53,.91-i*.12),(.045,.028,.045),'Brass',10,6)
# ===== Spring boots =====
boots=group('03 Spring Frog Boots')
def spring_boot(x):
    uv('Rounded green leather foot',(x,-.17,.62),(.33,.53,.24),'Leather',24,12)
    uv('Upturned curled toe',(x,-.57,.68),(.25,.23,.22),'Leather',20,12)
    uv('Leather ankle',(x,.09,.91),(.26,.27,.43),'Leather',24,14)
    torus('Padded caramel collar',(x,.09,1.21),.265,.105,'Cream leather',segments=28)
    box('Brass ankle buckle',(x+.28,.03,.92),(.10,.22,.18),'Brass',.025)
    box('Dark buckle hole',(x+.34,.03,.92),(.025,.13,.10),'Dark leather',.012)
    box('Sole',(x,-.12,.44),(.62,.88,.14),'Dark leather',.09)
    cylinder('Spring gold base',(x,-.12,.09),.30,.13,'Brass',24)
    cylinder('Spring upper plate',(x,-.12,.38),.28,.09,'Brass',24)
    pts=[(x+.22*math.cos(t),-.12+.22*math.sin(t),.16+.20*i/108) for i in range(109) for t in [i/108*math.tau*3]]
    tube('Coiled magical suspension spring',pts,.043,'Gold')
    star('Gold boot engraving',(x,-.65,.70),.13,'Gold')
spring_boot(-.42);spring_boot(.42)
# ===== Deer mount =====
deer=group('04 Caramel Clockwork Reindeer')
# Forward = Blender -Y; animal legs move along body length.
uv('Carved wood torso',(0,0,1.53),(.53,1.03,.52),'Deer wood',28,16)
uv('Chest plate',(0,-.66,1.58),(.48,.43,.58),'Cherrywood',24,14)
uv('Rump',(0,.67,1.50),(.49,.44,.51),'Cherrywood',24,14)
uv('Neck',(0,-.90,2.01),(.32,.34,.72),'Deer wood',24,14,rot=(.42,0,0))
uv('Head',(0,-1.28,2.60),(.33,.48,.37),'Deer wood',24,14)
uv('Muzzle',(0,-1.63,2.47),(.25,.29,.22),'Cream',22,12)
uv('Nose',(0,-1.85,2.53),(.18,.11,.12),'Dark leather',16,10)
for side in (-1,1):
    uv('Wooden ear',(side*.26,-1.13,2.87),(.14,.29,.10),'Cherrywood',18,10,rot=(0,side*.65,side*.5))
    uv('Eyes',(side*.28,-1.48,2.67),(.065,.085,.075),'Eye',16,10)
    uv('Eye glint',(side*.33,-1.51,2.70),(.018,.022,.024),'Snow',10,6)
    points=[(side*.21,-1.13,2.89),(side*.38,-1.14,3.23),(side*.53,-1.01,3.52),(side*.72,-.91,3.65)]
    for a,b in zip(points,points[1:]):rod('Antler main branch',a,b,.075,'Amber',12,.048)
    for a,b in [(points[1],(side*.19,-1.34,3.55)),(points[2],(side*.51,-1.37,3.80)),(points[2],(side*.84,-1.14,3.82))]:rod('Antler tine',a,b,.055,'Amber',12,.015)
    for yy in (-.66,.66):
        hip=(side*.42,yy,1.39);knee=(side*.40,yy+(.18 if yy<0 else -.20),.78);ank=(side*.38,yy-.05,.25)
        uv('Round shoulder gear',hip,(.25,.24,.25),'Brass',18,12)
        rod('Carved upper leg',hip,knee,.14,'Deer wood',12,.115)
        uv('Hinged knee gear',knee,(.14,.15,.14),'Brass',16,10)
        rod('Bronze lower leg',knee,ank,.085,'Brass',12,.06)
        uv('Hoof',(ank[0],ank[1]-.045,.13),(.13,.19,.14),'Iron',16,10)
        # exterior concentric gear teeth and rivets
        torus('Gear ring',(side*.65,yy,1.39),.16,.035,'Gold',(0,math.pi/2,0),20)
        for j in range(8):
            a=j*math.tau/8;uv('Gear rivet',(side*.67,yy+.18*math.cos(a),1.39+.18*math.sin(a)),(.027,.027,.027),'Gold',8,6)
    box('Saddle hanging blanket',(side*.46,.10,1.58),(.055,.77,.52),'Velvet',.058)
    for yy in (-.25,.45):rod('Blanket gold trim',(side*.50,yy,1.37),(side*.50,yy,1.82),.023,'Gold',8)
uv('Soft padded saddle',(0,.06,2.01),(.50,.61,.16),'Velvet',24,12)
uv('Saddle raised cantle',(0,.52,2.15),(.47,.16,.22),'Dark leather',20,12)
uv('Saddle front pommel',(0,-.42,2.10),(.48,.18,.15),'Cream leather',20,12)
torus('Neck harness',(0,-.80,1.97),.36,.065,'Dark leather',(math.pi/2.45,0,0),24)
cylinder('Festive bell',(0,-1.19,1.73),.17,.24,'Gold',16,.09);uv('Bell clapper',(0,-1.19,1.59),(.06,.06,.06),'Iron',12,8)
uv('Tail',(0,1.04,1.72),(.22,.40,.18),'Cherrywood',16,10,rot=(.48,0,0))
# ===== Flying pan =====
pot=group('05 Windward Flying Pan')
def lathe(name,profile,m,seg=48):
    vs=[];fs=[]
    for r,z in profile:
        for i in range(seg):
            a=i*math.tau/seg;vs.append((r*math.cos(a),r*math.sin(a),z))
    for j in range(len(profile)-1):
        for i in range(seg):
            a=j*seg+i;b=j*seg+(i+1)%seg;fs.append((a,b,b+seg,a+seg))
    o=mesh(name,vs,fs,m)
    for f in o.data.polygons:f.use_smooth=True
    return o
lathe('Hollow forged iron cauldron',[(.06,.42),(.64,.47),(1.02,.65),(1.23,.95),(1.34,1.28),(1.34,1.39),(1.24,1.39),(1.18,1.10),(.95,.75),(.62,.60),(.06,.60)],'Iron')
torus('Polished brass rim',(0,0,1.39),1.33,.075,'Brass',segments=48)
torus('Lower decorative copper belt',(0,0,.79),1.09,.045,'Gold',segments=48)
for i in range(18):
    a=i*math.tau/18;uv('Rim rivet',(1.31*math.cos(a),1.31*math.sin(a),1.22),(.045,.045,.045),'Gold',10,6)
lathe('Magic hearth casing',[(.18,.16),(.57,.17),(.75,.36),(.73,.52),(.45,.55)],'Brass',36)
uv('Glowing hearth core',(0,0,.24),(.48,.48,.22),'Amber',24,12)
for i in range(10):
    a=i*math.tau/10;rod('Hearth cage',(0.70*math.cos(a),.70*math.sin(a),.45),(.51*math.cos(a+.18),.51*math.sin(a+.18),.17),.055,'Gold',10)
for side in (-1,1):
    torus('Wing axle',(side*1.24,0,1.05),.18,.055,'Gold',(0,math.pi/2,0),20)
    for i in range(4):
        x=side*(1.36+.23*i);y=.08+.14*i
        uv('Individually forged wing feather',(x,y,1.14+.10*i),(.40,.18,.075),'Gold',18,10,rot=(0,side*-.22,-side*.38))
        rod('Wing engraved spine',(side*1.32,.02,1.10),(x+side*.25,y,1.16+.10*i),.022,'Brass',8)
box('Leather seat cushion',(0,.32,.89),(.80,.78,.19),'Dark leather',.10)
box('Tufted backrest',(0,.70,1.34),(.82,.19,.80),'Dark leather',.12,rot=(.16,0,0))
for x in (-.25,0,.25):uv('Backrest button',(x,.57,1.40),(.04,.025,.04),'Brass',10,6)
rod('Wooden control lever',(0,-.49,.77),(0,-.69,1.60),.065,'Oak',16);rod('Brass handlebar',(-.30,-.69,1.61),(.30,-.69,1.61),.055,'Brass',16)
rod('Propeller strut',(0,1.02,1.20),(0,1.72,1.66),.12,'Brass',16)
cylinder('Propeller hub',(0,1.75,1.66),.19,.22,'Brass',20,rot=(math.pi/2,0,0))
for i in range(3):
    a=i*math.tau/3;uv('Wood-and-brass propeller blade',(.42*math.cos(a),1.84,1.66+.42*math.sin(a)),(.48,.075,.12),'Gold',22,12,rot=(0,-a,0))
star('Pan front insignia',(0,-1.30,1.00),.25,'Gold')
# Export individual models before arranging preview.
for c,n in [(shop,'snow_night_curio_shop'),(keeper,'chestnut_shopkeeper'),(boots,'spring_frog_boots'),(deer,'caramel_clockwork_deer'),(pot,'windward_flying_pan')]:
    export_collection(c,n)
# Arrange independent objects in the blend for presentation; exports use original local origins.
def shift(c,offset):
    for o in c.objects:o.location+=Vector(offset)
shift(keeper,(2.1,-2.08,.78))
for o in boots.objects:
    o.location=Vector((-.65,-3.12,1.82))+o.location*.64
    o.scale*=.64
for o in deer.objects:
    o.location=Vector((-9.35,1.45,.76))+o.location*.78
    o.scale*=.78
shift(pot,(9.35,1.45,.76))
# Studio camera and warm lighting, save native editable project.
preview=group('06 Preview lighting')
box('Snow ground',(0,0,-.17),(31,21,.25),'Snow',.08)
world=bpy.data.worlds.new('Winter dusk');scene.world=world;world.use_nodes=True;next(n for n in world.node_tree.nodes if n.type=='BACKGROUND').inputs[0].default_value=(.18,.26,.42,1);next(n for n in world.node_tree.nodes if n.type=='BACKGROUND').inputs[1].default_value=.6
def area(name,loc,power,color,size,target):
    data=bpy.data.lights.new(name,'AREA');data.energy=power;data.color=color;data.shape='DISK';data.size=size;o=bpy.data.objects.new(name,data);preview.objects.link(o);o.location=loc;o.rotation_euler=(Vector(target)-o.location).to_track_quat('-Z','Y').to_euler()
area('Warm key',(0,-10,12),2400,(1,.80,.56),9,(0,0,2))
area('Cool snowy fill',(-12,-5,8),1700,(.58,.75,1),8,(0,0,2))
area('Rim',(8,6,12),2500,(1,.70,.4),7,(0,0,3))
data=bpy.data.cameras.new('Shop preview');cam=bpy.data.objects.new('Shop preview',data);preview.objects.link(cam);cam.location=(18,-30,15);cam.rotation_euler=(Vector((0,0,3.0))-cam.location).to_track_quat('-Z','Y').to_euler();data.type='ORTHO';data.ortho_scale=30;scene.camera=cam
scene.render.engine='CYCLES';scene.cycles.samples=20;scene.render.resolution_x=1400;scene.render.resolution_y=850;scene.render.resolution_percentage=100
scene.render.filepath=str(OUT/'snow_night_curio_preview.png')
bpy.ops.wm.save_as_mainfile(filepath=str(SOURCE/'Snow_Night_Curio_Workshop.blend'))
print('CURIO_EXPORT_COMPLETE',str(OUT))
