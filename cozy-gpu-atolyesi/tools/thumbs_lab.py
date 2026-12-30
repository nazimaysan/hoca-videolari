# Catalogue pictures for the shop, rendered from the same models as the game.
import sys
from lab import *
bpy.ops.wm.read_factory_settings(use_empty=True)
gear(); D={o.name[2:]:o for o in bpy.data.objects if o.name.startswith('D_')}
def put(n,p,e,tint=None,s=1):
    for o in [o for o in bpy.data.objects if o.parent==D[n]]:
        q=o.copy(); q.parent=e; q.data=o.data.copy(); q.location=(o.location-Vector(ORGL[n]))*s+Vector(p); q.scale=(s,)*3; link(q)
        if tint: q.data.materials.clear(); q.data.materials.append(tint)
E={}
def new(k,at): e=bpy.data.objects.new('E_'+k,None); link(e); e.location=at; E[k]=e; return e
for i,(a,b) in enumerate((('#e9dcc3','#d2693a'),('#93a97c','#e9dcc3'),('#e6a3a0','#e9dcc3'),('#d2693a','#e9dcc3'))):
    e=new(f'card{i}',(0,9,0)); put('card_base',(0,0,0),e); put('card_shell',(0,0,0),e,mat(f'ts{i}',a,.6,var=.04)); [put('card_fan',(x,-.004,0),e,mat(f'tf{i}',b,.6,var=.04)) for x in(-.115,.115)]
e=new('rack',(0,9,0)); put('rack',(0,0,0),e)
for k in range(4): put('card_base',(0,-.10,.478+k*.335),e,None,1.25); put('card_shell',(0,-.10,.478+k*.335),e,mat('ts%d'%k,'#fff'),1.25); [put('card_fan',(x,-.105,.478+k*.335),e,mat('tf%d'%k,'#fff'),1.25) for x in(-.144,.144)]
e=new('fan',(0,9,0)); put('fan_base',(0,0,0),e); put('fan_head',(0,-.045,.90),e)
e=new('klima',(0,9,0)); put('klima',(0,0,0),e)
e=new('cap',(0,9,0))
b4=set(bpy.data.objects); plate(0,0,lmats(),0)
for o in set(bpy.data.objects)-b4: o.parent=e
put('plug_power',(.0,-.16,.11),e)
b4=set(bpy.data.objects); build_hall(); hallo=set(bpy.data.objects)-b4
for o in hallo: o.hide_render=True
D=E; bpy.context.view_layer.update()
def under(o,e):
    while o:
        if o==e: return True
        o=o.parent
    return False
items={'ai_'+k:[v] for k,v in D.items()}
ms=[o for o in bpy.data.objects if o.type=='MESH' and not o.hide_render]; own={k:[o for o in ms if any(under(o,e) for e in v)] for k,v in items.items()}
freeze(ms)
sc=bpy.context.scene; w=bpy.data.worlds.new('w'); w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(1,.88,.74,1); w.node_tree.nodes['Background'].inputs[1].default_value=.55; sc.world=w
for o in [o for o in bpy.data.objects if o.type=='LIGHT']: bpy.data.objects.remove(o)
sl=bpy.data.lights.new('s','SUN'); sl.energy=2.6; sl.angle=.5; sl.color=(1,.9,.76); so=bpy.data.objects.new('s',sl); link(so); so.rotation_euler=(.7,-.45,.2)
sc.render.engine='CYCLES'; sc.cycles.samples=24; sc.cycles.use_denoising=True; sc.render.film_transparent=True; sc.view_settings.view_transform='AgX'; sc.view_settings.look='AgX - Medium High Contrast'; sc.render.threads_mode='FIXED'; sc.render.threads=2
sc.render.resolution_x=sc.render.resolution_y=256; sc.render.image_settings.color_mode='RGBA'
for k,obs in own.items():
    for o in ms: o.hide_render=o not in obs
    P=[o.matrix_world@Vector(b) for o in obs for b in o.bound_box]; lo=Vector([min(p[i] for p in P) for i in range(3)]); hi=Vector([max(p[i] for p in P) for i in range(3)]); c=(lo+hi)/2
    d=Vector((.45,-1.6,.55)).normalized() if not k.startswith('zz') else Vector((.3,-.8,1.3)).normalized()
    cd=bpy.data.cameras.new(k); cd.type='ORTHO'; co=bpy.data.objects.new(k,cd); link(co); co.location=c+d*8; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); bpy.context.view_layer.update()
    inv=co.matrix_world.inverted(); Q=[inv@p for p in P]; cd.ortho_scale=1.08*max(max(q.x for q in Q)-min(q.x for q in Q),max(q.y for q in Q)-min(q.y for q in Q)); cd.shift_x=(max(q.x for q in Q)+min(q.x for q in Q))/2/cd.ortho_scale; cd.shift_y=(max(q.y for q in Q)+min(q.y for q in Q))/2/cd.ortho_scale
    sc.camera=co; sc.render.filepath=os.path.abspath('out/thumb/%s.png'%k); bpy.ops.render.render(write_still=True)
