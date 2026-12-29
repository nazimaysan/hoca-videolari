# Catalogue pictures for the shop, rendered from the same models as the game.
import sys
from scene import *
bpy.ops.wm.read_factory_settings(use_empty=True)
build_room(0); D=decor(); G=build_gpu(); bpy.context.view_layer.update()
def under(o,e):
    while o:
        if o==e: return True
        o=o.parent
    return False
items={'decor_'+k:[v] for k,v in D.items() if not k.startswith('robot')}
items['decor_corner']=[D['corner'],D['robot_body'],D['robot_head']]
for k,i in (('a',0),('b',1),('c',2)): items['fan_%d'%i]=[G['fan_'+k]]
items['chip']=[G['chip']]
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
    d=Vector((.55,-1.5,.85)).normalized() if not k.startswith(('fan','chip')) else Vector((.3,-.8,1.3)).normalized()
    cd=bpy.data.cameras.new(k); cd.type='ORTHO'; co=bpy.data.objects.new(k,cd); link(co); co.location=c+d*8; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); bpy.context.view_layer.update()
    inv=co.matrix_world.inverted(); Q=[inv@p for p in P]; cd.ortho_scale=1.08*max(max(q.x for q in Q)-min(q.x for q in Q),max(q.y for q in Q)-min(q.y for q in Q)); cd.shift_x=(max(q.x for q in Q)+min(q.x for q in Q))/2/cd.ortho_scale; cd.shift_y=(max(q.y for q in Q)+min(q.y for q in Q))/2/cd.ortho_scale
    sc.camera=co; sc.render.filepath=os.path.abspath('out/thumb/%s.png'%k); bpy.ops.render.render(write_still=True)
