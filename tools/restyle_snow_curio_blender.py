import bpy,math,random,json,struct
from pathlib import Path
from mathutils import Vector
random.seed(55)
OUT=Path(__file__).resolve().parent.parent/'assets'/'town_props'/'curio'
SRC=OUT/'source';TEX=SRC/'textures'
scene=bpy.context.scene
shop=bpy.data.collections['01 Snow Night Curio Pawnshop']
keeper=bpy.data.collections['02 Chestnut shopkeeper'];boots=bpy.data.collections['03 Spring Frog Boots'];deer=bpy.data.collections['04 Caramel Clockwork Reindeer'];pot=bpy.data.collections['05 Windward Flying Pan']
groups=[shop,keeper,boots,deer,pot]
M={}
for c in groups:
    for o in c.objects:
        if o.type in ('MESH','CURVE'):
            for m in o.data.materials:
                if m:M[m.name.split('.')[0]]=m
mapping={'Walnut':'walnut','Oak':'oak','Oak light':'oak_light','Oak dark':'oak_dark','Plank shadow':'shadow','Ivory plaster':'plaster','Stone':'stone','Stone light':'stone_light','Roof red':'roof_red','Roof brown':'roof_brown','Roof russet':'roof_russet','Snow':'snow','Snow blue':'snow_blue','Velvet':'velvet','Velvet fold':'velvet','Pine':'pine','Pine light':'pine','Leather':'leather','Dark leather':'dark_leather','Cream leather':'cream_leather','Iron':'iron','Deer wood':'oak_light','Cherrywood':'oak','Hedgehog fur':'walnut'}
for name,key in mapping.items():
    m=M.get(name)
    if not m:continue
    nodes=m.node_tree.nodes;links=m.node_tree.links
    bs=next(n for n in nodes if n.type=='BSDF_PRINCIPLED')
    tex=nodes.new('ShaderNodeTexImage');tex.name='Native town painted '+name
    tex.image=bpy.data.images.load(str(TEX/(key+'.png')),check_existing=True);tex.image.pack()
    tex.interpolation='Linear';tex.extension='REPEAT'
    links.new(tex.outputs['Color'],bs.inputs['Base Color'])
    bs.inputs['Roughness'].default_value=.9 if key not in ('iron',) else .65
    bs.inputs['Metallic'].default_value=.15 if key=='iron' else 0
    # Use restrained specular to match the hand-painted snow town materials.
    if 'Specular IOR Level' in bs.inputs:bs.inputs['Specular IOR Level'].default_value=.23
def srgb(c):return tuple(x/12.92 if x<=.04045 else ((x+.055)/1.055)**2.4 for x in c)
for name,col,em,metal,rough in [('Amber',(.85,.48,.17),.6,0,.55),('Lantern glow',(1,.67,.27),1.35,0,.45),('Gold',(.78,.51,.19),0,.36,.48),('Brass',(.55,.29,.095),0,.32,.52),('Crystal',(.5,.26,.75),.22,.05,.45),('Glass blue',(.24,.53,.61),.08,.06,.45)]:
    if name not in M:continue
    m=M[name];bs=next(n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED');c=srgb(col)
    bs.inputs['Base Color'].default_value=(*c,1);bs.inputs['Emission Color'].default_value=(*c,1);bs.inputs['Emission Strength'].default_value=em;bs.inputs['Metallic'].default_value=metal;bs.inputs['Roughness'].default_value=rough
    m.diffuse_color=(*c,1)
# Apply UV maps per object per face, not a stretched single color. Preserve complex primitive UVs.
for coll in groups:
    for o in coll.objects:
        if o.type!='MESH':continue
        mesh=o.data
        if not mesh.uv_layers:
            layer=mesh.uv_layers.new(name='PaintedUV')
            for face in mesh.polygons:
                n=face.normal
                axes=[i for i in range(3) if i != max(range(3),key=lambda i:abs(n[i]))]
                for loop in face.loop_indices:
                    v=mesh.vertices[mesh.loops[loop].vertex_index].co
                    layer.data[loop].uv=(v[axes[0]]*.35+.5,v[axes[1]]*.35+.5)
        # Existing primitive UVs are adequate for curved props, remap rectangular wood beams.
        matnames=[m.name.split('.')[0] for m in mesh.materials if m]
        if len(mesh.vertices)==8 and any(n in ('Oak','Oak light','Oak dark','Walnut','Plank shadow') for n in matnames):
            layer=mesh.uv_layers.active or mesh.uv_layers.new(name='TimberUV')
            mins=[min(v.co[i] for v in mesh.vertices) for i in range(3)]
            maxs=[max(v.co[i] for v in mesh.vertices) for i in range(3)]
            spans=[max(.001,maxs[i]-mins[i]) for i in range(3)]
            for face in mesh.polygons:
                axes=[i for i in range(3) if i != max(range(3),key=lambda i:abs(face.normal[i]))]
                axes.sort(key=lambda i:spans[i]);u,v=axes
                for loop in face.loop_indices:
                    pos=mesh.vertices[mesh.loops[loop].vertex_index].co
                    layer.data[loop].uv=((pos[u]-mins[u])/spans[u],(pos[v]-mins[v])/spans[v]*max(1,spans[v]/2.4))
# Taller steep main gable, matching the concept and existing pitched Christmas houses.
# Keep lower walls, counter and side pavilions entirely intact.
for o in list(shop.objects):
    if o.type!='MESH':continue
    if any(k in o.name for k in ('Pavilion','Exhibit','Product','Display platform')):continue
    if abs(o.location.x)>7.4:continue
    tr=o.matrix_world.copy();inv=tr.inverted()
    for v in o.data.vertices:
        p=tr@v.co
        if p.z>4.15:
            p.z=4.15+(p.z-4.15)*1.36
            v.co=inv@p
# New facade ornamentation. Rich carved arched counter opening, sculpted curved timber, brass details.
def attach(o,name,m):
    o.name=name
    for c in list(o.users_collection):c.objects.unlink(o)
    shop.objects.link(o)
    o.data.materials.append(M[m]);return o
def box(n,p,s,m,b=.035,rot=(0,0,0)):
    bpy.ops.mesh.primitive_cube_add(size=1,location=p);o=bpy.context.object;o.scale=s;bpy.ops.object.transform_apply(location=False,rotation=False,scale=True);o.rotation_euler=rot;attach(o,n,m)
    if b:
        md=o.modifiers.new('Carved rounded edge','BEVEL');md.width=b;md.segments=2
    return o
def rod(n,a,b,r,m,r2=None):
    a,b=Vector(a),Vector(b)
    if r2 is None:bpy.ops.mesh.primitive_cylinder_add(vertices=12,radius=r,depth=(b-a).length,location=(a+b)/2)
    else:bpy.ops.mesh.primitive_cone_add(vertices=12,radius1=r,radius2=r2,depth=(b-a).length,location=(a+b)/2)
    o=bpy.context.object;o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();return attach(o,n,m)
def beam(n,a,b,w,d,m):
    a,b=Vector(a),Vector(b);o=box(n,(a+b)/2,(w,d,(b-a).length),m,.038);o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();return o
def sphere(n,p,s,m,seg=16):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=10,location=p);o=bpy.context.object;o.scale=s;attach(o,n,m);return o
def tube(n,pts,r,m):
    cr=bpy.data.curves.new(n,'CURVE');cr.dimensions='3D';cr.bevel_depth=r;cr.bevel_resolution=2;sp=cr.splines.new('POLY');sp.points.add(len(pts)-1)
    for p,v in zip(sp.points,pts):p.co=(*v,1)
    o=bpy.data.objects.new(n,cr);shop.objects.link(o);cr.materials.append(M[m]);return o
def star(n,x,y,z,r,m):
    vs=[]
    for i in range(10):
        a=math.pi/2+math.pi*i/5;rr=r if i%2==0 else r*.39;vs.append((x+rr*math.cos(a),y,z+rr*math.sin(a)))
    me=bpy.data.meshes.new(n);me.from_pydata(vs,[],[tuple(range(10))]);o=bpy.data.objects.new(n,me);shop.objects.link(o);me.materials.append(M[m])
# Angled braces rise into a round arch instead of the previous rigid rectangular frame.
cx=2.1
pts=[(cx+3.35*math.cos(math.pi*i/18),-3.99,2.90+1.28*math.sin(math.pi*i/18)) for i in range(19)]
for a,b in zip(pts,pts[1:]):beam('Carved counter arch',a,b,.23,.31,'Walnut')
tube('Counter arch brass filigree',[(x,y-.19,z-.06) for x,y,z in pts],.035,'Gold')
for x in (-1.43,5.63):
    box('Ornate pillar foot',(x,-3.99,.53),(.55,.56,.32),'Oak dark',.07)
    box('Carved front pillar',(x,-3.98,2.25),(.27,.37,3.3),'Walnut',.035)
    box('Brass pillar band',(x,-4.19,2.78),(.34,.055,.09),'Gold',.018)
    box('Brass pillar band',(x,-4.19,1.96),(.34,.055,.09),'Gold',.018)
# Diamond lattice on the amber window, resembling old painted leading.
for x in (-4.0,-2.5):
    for k in range(-3,4):
        a=x+k*.35
        for sign in (-1,1):
            x1=max(x-.64,a-.50);x2=min(x+.64,a+.50)
            if x1<x2:
                rod('Diamond leaded glass',(x1,-4.0,2.15+sign*(x1-a)*1.05),(x2,-4.0,2.15+sign*(x2-a)*1.05),.018,'Brass')
# Fine decoration on counter panels: golden stars and corner rivets.
for i in range(11):
    x=-.95+i*.55
    star('Hand-painted inlaid star',x,-3.79,1.02,.105,'Gold')
    for dx in (-.17,.17):sphere('Brass counter nail',(x+dx,-3.79,.55),(.035,.023,.035),'Brass',10)
# Big burgundy bow above the counter; curved festive accents.
sphere('Velvet bow left',(-.30,-4.17,4.72),(.42,.14,.20),'Velvet');sphere('Velvet bow right',(.30,-4.17,4.72),(.42,.14,.20),'Velvet');sphere('Gold bow knot',(0,-4.27,4.72),(.16,.09,.16),'Gold')
for x in (-.16,.16):beam('Velvet hanging ribbon',(x,-4.20,4.62),(x*2,-4.22,4.10),.25,.045,'Velvet')
# Dense foliage and berries, not a chain of uniform green beads.
for i in range(84):
    f=i/83;x=-5.52+11.04*f;zz=4.19-.26*math.sin(math.pi*f)
    sphere('Individual fir spray',(x,-4.18+random.uniform(-.07,.06),zz+random.uniform(-.09,.12)),(random.uniform(.14,.24),.11,.085),'Pine' if i%3 else 'Pine light',12)
    if i%5==0:sphere('Cluster of crimson berries',(x,-4.30,zz-.03),(.075,.052,.075),'Ruby',10)
# Floating magical emblem and lantern: real geometry above the counter.
rod('Center lantern chain',(2.1,-3.9,4.13),(2.1,-3.9,3.63),.027,'Brass')
sphere('Hanging gold lamp core',(2.1,-3.9,3.35),(.23,.23,.24),'Lantern glow',16)
for i in range(8):
    a=math.tau*i/8;rod('Lantern brass cage',(2.1+.27*math.cos(a),-3.9+.27*math.sin(a),3.18),(2.1+.27*math.cos(a),-3.9+.27*math.sin(a),3.52),.023,'Brass')
# Real wood grain and painted sculpting on shopkeeper accessories and products remain shared.
# Export single-material-batched model, with original asset origins reconstructed from studio layout.
placements=[(shop,'snow_night_curio_shop',(0,0,0),1),(keeper,'chestnut_shopkeeper',(2.1,-2.08,.78),1),(boots,'spring_frog_boots',(-.65,-3.12,1.82),.64),(deer,'caramel_clockwork_deer',(-9.35,1.45,.76),.78),(pot,'windward_flying_pan',(9.35,1.45,.76),1)]
for coll,name,offset,factor in placements:
    bpy.ops.object.select_all(action='DESELECT')
    for o in coll.objects:o.select_set(True)
    bpy.context.view_layer.objects.active=next(iter(coll.objects))
    bpy.ops.object.duplicate()
    for o in bpy.context.selected_objects:
        o.location=(o.location-Vector(offset))/factor;o.scale/=factor
    bpy.ops.object.convert(target='MESH');bpy.ops.object.join()
    merged=bpy.context.object;merged.name=name
    path=OUT/(name+'.glb')
    bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,export_apply=True)
    bpy.data.objects.remove(merged,do_unlink=True)
    raw=path.read_bytes();n,t=struct.unpack_from('<II',raw,12);data=json.loads(raw[20:20+n]);rest=raw[20+n:]
    idx=next(i for i,x in enumerate(data['nodes']) if x.get('name')==name)
    data['scenes']=[{'name':name,'nodes':[idx]}];data['scene']=0
    enc=json.dumps(data,separators=(',',':')).encode();enc+=b' '*((-len(enc))%4)
    path.write_bytes(struct.pack('<4sII',b'glTF',2,20+len(enc)+len(rest))+struct.pack('<II',len(enc),0x4e4f534a)+enc+rest)
# Save actual editable source with packed native game textures.
scene.render.engine='BLENDER_EEVEE';scene.render.filepath=str(OUT/'snow_night_curio_preview.png')
scene.camera.location=(9,-32,12.0);scene.camera.rotation_euler=(Vector((0,0,3.6))-scene.camera.location).to_track_quat('-Z','Y').to_euler()
bpy.ops.wm.save_as_mainfile(filepath=str(SRC/'Snow_Night_Curio_Workshop.blend'))
bpy.ops.render.render(write_still=True)
print('CURIO_RESTYLE_COMPLETE')
