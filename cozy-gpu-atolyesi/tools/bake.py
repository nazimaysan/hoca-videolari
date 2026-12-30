import sys,time,numpy as np
from scene import *
MODE,RES,SPP,THR=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),int(sys.argv[4])
ALB=int(sys.argv[5]) if len(sys.argv)>5 else 2
OUT=os.path.abspath('out');os.makedirs(OUT,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
random.seed(7); THEME=int(MODE[4]) if MODE[4:].isdigit() else 0
LAB=MODE in('lab','hall','gear'); NEW=LAB or MODE in('depot','furn')
if NEW:
    import depot,lab; D2={'depot':depot.build_depot,'furn':depot.furniture,'lab':lab.build_lab,'hall':lab.build_hall,'gear':lab.gear}[MODE]()
else: build_room(THEME)
room=[o for o in bpy.data.objects if o.type=='MESH']
CATS=set(); 
def anc(o):
    while o.parent: o=o.parent
    return o.name
cat=[o for o in room if anc(o)=='cat' and not o.name.startswith('cu')]
G={}; DC=decor() if MODE=='decor' else {}
if MODE=='gpu':
    G=build_gpu()
bpy.context.view_layer.update()
allm=[o for o in bpy.data.objects if o.type=='MESH' and not o.hide_render]; random.seed(11); freeze(allm)
for o in list(bpy.data.objects):
    if o.hide_render: bpy.data.objects.remove(o)
def join(objs,name,origin=None):
    """Bake transforms into the mesh, then join."""
    for o in objs:
        M=o.matrix_world.copy(); o.parent=None; o.data.transform(M); o.matrix_world=Matrix.Identity(4)
        if M.determinant()<0:o.data.flip_normals()
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    if len(objs)>1: bpy.ops.object.join()
    r=bpy.context.view_layer.objects.active; r.name=name; r.data.name=name
    if origin is not None: r.data.transform(Matrix.Translation(-Vector(origin))); r.location=origin
    return r
def unwrap(objs,margin):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        uv=o.data.uv_layers.new(name='bake'); o.data.uv_layers.active=uv; o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(60),island_margin=margin,area_weight=.3)
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.uv.pack_islands(margin=margin,rotate=True)
    bpy.ops.object.mode_set(mode='OBJECT')
def target(objs,img):
    for o in objs:
        for m in o.data.materials:
            nt=m.node_tree; n=nt.nodes.get('BAKE') or nt.nodes.new('ShaderNodeTexImage'); n.name='BAKE'; n.image=img
            for x in nt.nodes:x.select=False
            n.select=True; nt.nodes.active=n
def img(n,fl): 
    i=bpy.data.images.new(n,RES,RES,float_buffer=fl); i.colorspace_settings.name='Linear Rec.709' if fl else 'Non-Color'; return i
def arr(i): a=np.empty(RES*RES*4,np.float32); i.pixels.foreach_get(a); return a.reshape(RES,RES,4)
def save(a,n,srgb_):
    from PIL import Image
    a=np.clip(a[::-1,:,:3],0,1)
    if srgb_:a=np.where(a<=.0031308,a*12.92,1.055*np.power(np.maximum(a,1e-6),1/2.4)-.055)
    Image.fromarray((a*255+.5).astype(np.uint8)).save(f'{OUT}/{n}.png')
sc.render.engine='CYCLES'; sc.cycles.samples=SPP; sc.render.threads_mode='FIXED'; sc.render.threads=THR; sc.render.bake.margin=6 if MODE!="gear" else 12; sc.cycles.sample_clamp_indirect=4
t=time.time()
def bake(objs,**k):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.context.view_layer.objects.active=objs[0]; bpy.ops.object.bake(**k)
def export(objs,name):
    m=bpy.data.materials.new(name+'_mat')
    for o in objs:
        me=o.data
        for u in [u for u in me.uv_layers if u.name!='bake']: me.uv_layers.remove(u)
        for a in [a.name for a in me.attributes if a.name=='oc']: me.attributes.remove(me.attributes[a])
        me.materials.clear(); me.materials.append(m)
        for p in me.polygons:p.material_index=0
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/{name}.glb',use_selection=True,export_format='GLB',export_yup=True,export_apply=False,export_materials='EXPORT',export_animations=False)
    print('EXPORT',name,sum(len(p.vertices)-2 for o in objs for p in o.data.polygons),'tris',flush=True)
if MODE=='gpu':
    keep=set(); parts={}
    for o in [o for o in bpy.data.objects if o.type=='MESH']:
        a=o
        while a and not a.name.startswith('G_'): a=a.parent
        if a: parts.setdefault(a.name[2:],[]).append(o); keep.add(o.name)
    for o in [o for o in bpy.data.objects if o.type=='MESH' and o.name not in keep]: bpy.data.objects.remove(o)
    org={k:Vector(G[k].matrix_world.translation) for k in parts}; objs=[join(v,k,org[k]) for k,v in parts.items()]; unwrap(objs,.003)
    mats={m for o in objs for m in o.data.materials}
    # AO per part (short range so parts still look right when lying loose)
    w=bpy.data.worlds.new('w');sc.world=w;w.light_settings.distance=.07
    ao=img('ao',True); target(objs,ao); bake(objs,type='AO'); A=arr(ao)
    al=img('al',True); saved={}
    sc.cycles.samples=8
    for m in mats:
        nt=m.node_tree;b=nt.nodes['Principled BSDF'];saved[m]=(b.inputs['Roughness'].default_value,b.inputs['Metallic'].default_value)
        e=nt.nodes.new('ShaderNodeEmission');e.name='E';nt.links.new(b.inputs['Base Color'].links[0].from_socket,e.inputs[0]);o=next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL');nt.links.new(e.outputs[0],o.inputs[0])
    target(objs,al); bake(objs,type='EMIT'); C=arr(al)
    rm=img('rm',True)
    for m in mats:
        e=m.node_tree.nodes['E']; [m.node_tree.links.remove(l) for l in list(e.inputs[0].links)]; e.inputs[0].default_value=(0,saved[m][0],saved[m][1],1)
    target(objs,rm); bake(objs,type='EMIT'); R=arr(rm); R=R.copy(); R[:,:,0]=A[:,:,0]
    mk=img('mk',True)
    for m in mats: m.node_tree.nodes['E'].inputs[0].default_value={'shell':(1,0,0,1),'fan':(0,1,0,1)}.get(m.name,(0,0,0,1))
    target(objs,mk); bake(objs,type='EMIT'); save(arr(mk),'gpu_mask',False)
    save(C*(0.45+0.55*A[:,:,:1]),'gpu_albedo',True); save(R,'gpu_orm',False); export(objs,'gpu')
else:
    inb=lambda o:(lambda c:c.z>.99 and -1.75<c.x<2.05 and -.3<c.y<1.7)(o.matrix_world@(sum((Vector(b) for b in o.bound_box),Vector())/8)) or o.name.startswith('top')
    dparts={}
    for o in [o for o in bpy.data.objects if o.type=='MESH']:
        a=o
        while a and not a.name.startswith('D_'): a=a.parent
        if a: dparts.setdefault(a.name[2:],[]).append(o)
    if NEW:
        if MODE=='furn': T=[join(v,k,depot.ORG[k]) for k,v in dparts.items()]; depot.furn_lights(); box('ground',(60,60,.02),(7,0,-.011),mat('ground','#8f8577',.9),0); freeze([bpy.data.objects['ground']])
        elif MODE=='gear': T=[join(v,k,lab.ORGL[k]) for k,v in dparts.items()]; lab.gear_lights(); box('ground',(60,60,.02),(7,0,-.011),mat('ground','#8f8577',.9),0); freeze([bpy.data.objects['ground']])
        else: T=[join([o for o in bpy.data.objects if o.type=='MESH'],MODE)]; {'depot':depot.depot_lights,'lab':lab.lab_lights,'hall':lab.hall_lights}[MODE]()
    else:
      catn={o.name for o in cat}; glass=[o for o in room if o.name.startswith('glass')]
      B=[o for o in room if o.name not in catn and inb(o)]; Bn={o.name for o in B}|catn|{o.name for o in glass}; Rm=[o for o in room if o.name not in Bn]
      ca=join(cat,'cat',(-1.17,1.05,1.05)); jb=join(B,'bench'); jr=join(Rm,'room'); gl=join(glass,'glass',(-1.35,1.985,2.15))
      lights()
      if MODE=='decor': T=[join(v,k,(2.94,1.36,1.27) if k=='robot_head' else None) for k,v in dparts.items()]
      else: T=[ca,jb] if MODE=='bench' else [jr]
    bpy.context.view_layer.update()   # moved origins must reach matrix_world before the visibility test
    # drop faces no camera can ever see: more texels for the rest
    eyes=[Vector(c[0]) for c in CAMS.values()]+[Vector((2.2,-5,3.2)),Vector((4.0,-6,5)),Vector((0,-3.5,3.2))]
    if MODE=='furn': eyes=[Vector((7+40*math.cos(a*.785),40*math.sin(a*.785),30)) for a in range(8)]
    if MODE in('lab','hall'): eyes=[Vector((5.9,-5.9,4.5)),Vector((2.4,-.2,1.9)),Vector((8.0,-.6,1.9)),Vector((4,-1,1.8)),Vector((7,-6,6))]
    if MODE=='gear': eyes=[Vector((9+40*math.cos(math.radians(a)),40*math.sin(math.radians(a)),h)) for a in range(195,350,25) for h in(4,20,36)]
    if MODE=='depot': eyes=[Vector((5.6,-5.2,6.2)),Vector((2.8,-7,6)),Vector((8,-4,6))]
    for o in T:
        full=o.copy(); full.data=o.data.copy(); link(full)     # stays as occluder for light and bounce
        bm=bmesh.new(); bm.from_mesh(o.data); M=o.matrix_world
        bad=[f for f in bm.faces if all((e-M@f.calc_center_median()).dot(f.normal)<=0 for e in eyes)]
        bmesh.ops.delete(bm,geom=bad,context='FACES'); 
        me=o.data; bm.to_mesh(me); bm.free()
        # occluder keeps only the hidden faces, visible ones are the bake target itself
        bm=bmesh.new(); bm.from_mesh(full.data); g=[f for f in bm.faces if not all((e-M@f.calc_center_median()).dot(f.normal)<=0 for e in eyes)]
        bmesh.ops.delete(bm,geom=g,context='FACES'); bm.to_mesh(full.data); bm.free()
    unwrap(T,.0022 if MODE!="gear" else .004); print('prep',time.time()-t,flush=True)
    al=img('al',True); target(T,al); mats=[m for m in {m for o in T for m in o.data.materials}]; back={}
    for m in mats:
        nt=m.node_tree; b=next((n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not b: continue
        out=next(n for n in nt.nodes if n.type=='OUTPUT_MATERIAL'); e=nt.nodes.new('ShaderNodeEmission'); l=b.inputs['Base Color'].links
        if l: nt.links.new(l[0].from_socket,e.inputs[0])
        else: e.inputs[0].default_value=b.inputs['Base Color'].default_value
        back[m]=(b,out); nt.links.new(e.outputs[0],out.inputs[0])
    sc.cycles.samples=ALB; bake(T,type='EMIT'); C=arr(al)[:,:,:3].copy(); print('albedo',time.time()-t,flush=True)
    for m,(b,out) in back.items(): m.node_tree.links.new(b.outputs[0],out.inputs[0])
    for m in bpy.data.materials:                         # cheap, purely diffuse versions for the light pass
        if not m.node_tree: continue
        nt=m.node_tree; b=next((n for n in nt.nodes if n.type=='BSDF_PRINCIPLED'),None)
        if not b: continue
        b.inputs['Metallic'].default_value=0
        r=next((n for n in nt.nodes if n.type=='VALTORGB'),None)
        if r: nt.links.new(r.outputs[0],b.inputs['Base Color'])
    LR=RES//2; I=bpy.data.images.new('lit',LR,LR,float_buffer=True); I.colorspace_settings.name='Linear Rec.709'; target(T,I)
    sc.cycles.samples=SPP; bake(T,type='DIFFUSE',pass_filter={'DIRECT','INDIRECT'}); print('light',time.time()-t,flush=True)
    export(T,MODE)
    if MODE=='room0':
        for u in gl.data.uv_layers:u.name='bake'
        export([gl],'glass')
    ng=bpy.data.node_groups.new('c','CompositorNodeTree'); ng.interface.new_socket('Image',in_out='OUTPUT',socket_type='NodeSocketColor'); sc.compositing_node_group=ng
    I.filepath_raw=f'{OUT}/{MODE}.exr'; I.file_format='OPEN_EXR'; I.save()
    n1=ng.nodes.new('CompositorNodeImage'); n1.image=bpy.data.images.load(f'{OUT}/{MODE}.exr'); n2=ng.nodes.new('CompositorNodeDenoise'); n3=ng.nodes.new('NodeGroupOutput'); ng.links.new(n1.outputs[0],n2.inputs[0]); ng.links.new(n2.outputs[0],n3.inputs[0])
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    sc.camera=camera('x',(0,0,5),(0,0,0),50); sc.cycles.samples=1; sc.render.resolution_x=sc.render.resolution_y=LR; sc.render.resolution_percentage=100; sc.render.image_settings.file_format='OPEN_EXR'; sc.render.filepath=f'{OUT}/{MODE}_dn.exr'; bpy.ops.render.render(write_still=True)
    d=bpy.data.images.load(f'{OUT}/{MODE}_dn.exr'); a=np.empty(LR*LR*4,np.float32); d.pixels.foreach_get(a); a=a.reshape(LR,LR,4)[:,:,:3]
    from PIL import Image
    L=np.stack([np.asarray(Image.fromarray(a[:,:,k]).resize((RES,RES),Image.BICUBIC)) for k in range(3)],-1)
    np.save(f'{OUT}/{MODE}_alb.npy',C.astype(np.float16)); np.save(f'{OUT}/{MODE}_light.npy',L.astype(np.float16)); print('means',C.mean(),L.mean())
    save(C*L*.5,MODE,True)
print('DONE',MODE,time.time()-t,flush=True)
