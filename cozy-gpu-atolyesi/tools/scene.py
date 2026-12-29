from lib import *
from card import build_gpu, HAND
import lib
_g=lambda n: lib._mats[n]
THEMES={0:dict(wall='#e6d3b3',panel='#8b9c7a',floor=('#a5754d','#7c5236')),
 1:dict(wall='#cbbfae',panel='#7d8f9c',floor=('#9a9187','#7c746b')),
 2:dict(wall='#a9bdb0',panel='#e2d2b2',floor=('#c49a68','#9c7448')),
 3:dict(wall='#b27862',panel='#44576a',floor=('#8a5a3c','#5c3a28'))}
def props(theme,W,Wz,card,paper,rose,blue,orange,dark,steel,cream):
    must=mat('must','#d9ab52',.8,var=.05,wear=.3); grn=mat('grn','#8fa67e',.8,var=.05,wear=.3); cols=[rose,blue,orange,must,grn,cream]
    def pack(x,y,z,k,rz=0,s=1):            # boxed graphics card
        e=bpy.data.objects.new('pack',None);link(e);e.location=(x,y,z);e.rotation_euler=(0,0,math.radians(rz));e.scale=(s,)*3
        box('pk',(.16,.46,.34),(0,0,.17),cols[k%6],.012,parent=e); box('pkl',(.004,.30,.17),(.081,0,.19),paper,.0,parent=e)
        for q in(-.07,.07): cyl('pkf',.055,.004,(.084,q,.20),cols[(k+2)%6],0,rot=(0,90,0),n=16,parent=e); cyl('pkh',.018,.006,(.086,q,.20),paper,0,rot=(0,90,0),n=10,parent=e)
    def carton(x,y,z,w,d,h,rz): box('cart',(w,d,h),(x,y,z+h/2),card,.012,rot=(0,0,rz),wob=.006); box('tapec',(w*.16,d+.006,h+.006),(x,y,z+h/2),paper,.002,rot=(0,0,rz))
    def rack(x,y,w,levels):                # open wooden rack against the left wall
        for q in(-w/2,w/2):
            for p in(-.2,.2): box('rp',(.06,.06,levels[-1]+.3),(x+p,y+q,(levels[-1]+.3)/2),Wz,.01)
        for z in levels: box('rs',(.5,w+.1,.045),(x,y,z),W,.01)
    if theme==1:
        rack(-2.66,.45,1.7,[.25,.95,1.65])
        carton(-2.66,.0,.27,.42,.5,.36,3); carton(-2.64,.75,.27,.44,.62,.44,-4); carton(-2.68,.1,.97,.38,.55,.30,-3); carton(-2.68,.1,1.27,.30,.36,.20,8); carton(-2.66,.95,1.67,.36,.4,.28,5)
        for k in range(3): pack(-2.66,.62+k*.19,.97,k,90)
        tr=mat('tire','#35322f',.85,var=.12,scale=12,bump=.4)
        for k in range(4): lathe('tire',[(.17,0),(.36,0),(.42,.05),(.42,.17),(.36,.22),(.17,.22),(.15,.11),(.17,0)],(-2.25+random.uniform(-.03,.03),-1.25,k*.215),tr,n=28)
        lathe('bucket',[(0,0),(.16,0),(.21,.36),(.225,.37),(.195,.36),(.15,.03),(0,.03)],(-1.8,-2.15,0),blue,n=24)
        kay('rug_rectangle_stripes_A',(.3,-1.05,0),4,1.1,sat=.8,val=.8); kay('chair_stool_wood',(.05,-.75,.05),20,1.15,sat=.95,val=.85)
        for k in range(3): box('board',(.05,.24,2.3-k*.2),(-2.86+k*.03,-.72-k*.1,1.12-k*.1),W,.01,rot=(0,-4,0))
        tube('hose',[(-2.9,-1.7+.28*math.cos(a*.7),1.95+.28*math.sin(a*.7)) for a in range(20)],.03,orange)
    if theme==2:
        rack(-2.66,.45,1.9,[.25,.85,1.45,2.05]); q=0
        for z in(.27,.87,1.47,2.07):
            for k in range(4): pack(-2.62,-.24+k*.46,z,q,random.uniform(-6,6),.98); q+=random.choice((1,2,4))
        kay('rug_oval_B',(.3,-1.05,0),4,1.15,sat=.75,val=.85); kay('chair_A',(.05,-.85,.05),190,1.1,sat=.8,val=.85)
        box('counter',(.7,1.7,.85),(-2.2,-1.75,.425),cream,.02); box('ctop',(.82,1.84,.07),(-2.2,-1.75,.885),W,.02)
        pack(-2.25,-1.35,.92,2,30); box('reg',(.4,.36,.2),(-2.2,-1.95,1.02),orange,.04,rot=(0,0,15)); box('regs',(.03,.26,.17),(-2.27,-1.93,1.2),paper,.01,rot=(0,-20,15)); lathe('bell',[(.09,0),(.085,.03),(.05,.07),(.012,.085),(0,.1)],(-2.05,-1.55,.92),must,n=20)
        box('sign',(.03,1.0,.3),(-2.975,-1.6,2.35),W,.012); text('signt','GPU',.24,(-2.955,-1.6,2.35),cream,(90,0,90),HAND)
    if theme==3:
        brick=mat('brick','#a8604b',.9,var=.12,scale=3,bump=.3)
        for a in range(46):
            zz=1.2+.155*random.randint(0,12); xx=random.uniform(-2.9,3.6); (-2.4<xx<-.3 or .45<xx<2.5 and zz<2.7) or box('br',(.34,.03,.12),(xx,1.995,zz),brick,.01)
            if a%2: box('br',(.03,.34,.12),(-2.995,random.uniform(-2.6,1.8),zz),brick,.01)
        kay('couch_pillows',(-2.25,-1.25,0),78,.95,sat=.85,val=.75); kay('rug_rectangle_A',(.3,-1.05,0),4,1.2,sat=.8,val=.7); kay('chair_stool',(.05,-.75,.05),20,1.15,sat=.8,val=.85)
        rack(-2.66,.75,1.4,[.25,1.0,1.75]); 
        for k in range(4): pack(-2.62,.25+k*.27,1.02,k*2+1,90 if k%2 else 80,.95)
        for k in range(3): pack(-2.62,.30+k*.42,1.77,k+3,random.uniform(-8,8))
        carton(-2.66,.45,.27,.42,.5,.4,4); carton(-2.66,1.05,.27,.4,.46,.3,-5)
        def gear(y,z,rad,m,n):
            bm=bmesh.new(); pts=[]
            for t in range(n*4): a=2*math.pi*t/(n*4); rr=rad*(1 if t%4 in(0,1) else .82); pts.append((rr*math.cos(a),rr*math.sin(a)))
            A=[bm.verts.new((0,u,v)) for u,v in pts]; B=[bm.verts.new((.07,u,v)) for u,v in pts]; bm.faces.new(A); bm.faces.new(B[::-1])
            for t in range(len(A)): bm.faces.new((A[t],A[(t+1)%len(A)],B[(t+1)%len(A)],B[t]))
            finish(bm,'gear',m,(-2.99,y,z),bevel=.008); cyl('gc',rad*.3,.1,(-2.94,y,z),dark,.01,rot=(0,90,0))
        gear(-.55,2.1,.42,must,12); gear(-1.22,2.38,.30,steel,9); gear(-1.18,1.75,.24,orange,8)
def decor():
    """Things the player can buy, plus the robot corner. One mesh per name."""
    W=_g('walnut'); steel=_g('steel2'); orange=_g('orange'); paper=_g('paper2'); rose=_g('rose'); blue=_g('dusty'); sage=_g('sage'); dark=_g('dark2'); cream=mat('dcream','#ecdfc6',.6,var=.04,wear=.2); must=mat('dmust','#dcae55',.6,var=.05,wear=.3); leaf=_g('leaf'); ink=_g('ink2')
    D={}
    def grp(n): e=bpy.data.objects.new('D_'+n,None);link(e);D[n]=e;return e
    def adopt(e,k): k.parent=e; return k
    # robot corner: cabinet, monitor, tower
    e=grp('corner'); adopt(e,kay('cabinet_small',(2.65,1.42,0),0,1.0,sat=.95,val=.82))
    box('mon',(.50,.16,.40),(2.44,1.55,1.26),cream,.035,seg=3,parent=e); box('monb',(.40,.05,.29),(2.44,1.462,1.275),dark,.02,parent=e); box('mons',(.22,.2,.06),(2.44,1.55,1.03),cream,.015,parent=e)
    box('scr',(.35,.012,.24),(2.44,1.44,1.275),mat('scr','#5f8a78',.5,var=.1,emit=0),.01,parent=e)
    for q,wd in enumerate((.22,.15,.19,.10)): box('ln',(wd,.004,.014),(2.30+wd/2,1.4325,1.35-q*.045),paper,0,parent=e)
    box('case',(.36,.72,.78),(3.42,1.40,.42),sage,.03,seg=3,parent=e)
    for q in(.24,.46,.68): 
        lathe('cfan',[(.075,0),(.095,.004),(.095,.02),(.075,.024),(.075,0)],(3.42,1.025,q-.0),orange,n=24,rot=(90,0,0),parent=e); cyl('cfd',.076,.012,(3.42,1.036,q),dark,0,rot=(90,0,0),n=24,parent=e); cyl('cfh',.022,.02,(3.42,1.03,q),orange,.004,rot=(90,0,0),n=12,parent=e)
    tube('cable',[(3.3,1.78,.5),(3.1,1.85,.25),(3.0,1.8,1.1),(2.7,1.7,1.12)],.014,dark,parent=e)
    # robot (origin between its feet)
    rx,ry,rz=2.94,1.36,1.0
    e=grp('robot_body'); e.location=(0,0,0)
    lathe('rb',[(0,.05),(.10,.05),(.125,.09),(.12,.20),(.09,.255),(0,.265)],(rx,ry,rz),cream,n=24,parent=e); cyl('belly',.045,.012,(rx,ry-.119,rz+.155),orange,.004,rot=(90,0,0),n=20,parent=e)
    for q in(-1,1): ball('foot',.052,(rx+q*.06,ry-.035,rz+.035),orange,(1,1.35,.7),n=14,parent=e); tube('arm',[(rx+q*.115,ry,rz+.205),(rx+q*.165,ry-.01,rz+.17),(rx+q*.17,ry-.05,rz+.115)],.02,steel,parent=e); ball('hand',.033,(rx+q*.17,ry-.055,rz+.105),orange,n=12,parent=e)
    e=grp('robot_head'); box('rh',(.34,.27,.25),(rx,ry,rz+.395),cream,.075,seg=5,parent=e); box('face',(.265,.04,.17),(rx,ry-.127,rz+.395),dark,.018,seg=3,parent=e)
    for q in(-1,1): cyl('ear',.045,.04,(rx+q*.18,ry,rz+.395),orange,.012,rot=(0,90,0),n=18,parent=e)
    tube('antn',[(rx,ry,rz+.51),(rx+.008,ry,rz+.57),(rx,ry,rz+.60)],.008,steel,parent=e); ball('antb',.026,(rx,ry,rz+.615),orange,n=12,parent=e)
    # string lights along the back wall
    e=grp('lights'); warm=mat('warmb','#ffe2a6',.4,emit=5,bump=0); pts=[]
    for q in range(33): t=q/32; pts.append((-.45+t*4.1,1.955,2.86-.16*abs(math.sin(t*math.pi*4))))
    tube('wire',pts,.008,dark,parent=e)
    for q in range(1,32,2): x,y,z=pts[q]; ball('bl',.034,(x,y-.01,z-.055),warm,(1,1,1.3),n=10,parent=e); cyl('bc',.014,.03,(x,y-.01,z-.012),dark,.002,n=8,parent=e)
    # wall clock
    e=grp('clock'); lathe('cl',[(0,0),(.23,0),(.235,.03),(.21,.06),(.195,.045),(0,.045)],(.08,1.995,2.32),W,n=36,rot=(90,0,0),parent=e); cyl('cf',.196,.01,(.08,1.948,2.32),cream,0,rot=(90,0,0),n=36,parent=e)
    for q in range(12): a=q*math.pi/6; box('tk',(.012,.004,.03),(.08+.165*math.sin(a),1.941,2.32+.165*math.cos(a)),ink,0,rot=(0,math.degrees(a),0),parent=e)
    box('h1',(.016,.006,.10),(.08+.035,1.937,2.32+.035),ink,.002,rot=(0,45,0),parent=e); box('h2',(.012,.006,.15),(.08-.02,1.935,2.32+.066),ink,.002,rot=(0,-17,0),parent=e); cyl('hc',.018,.012,(.08,1.934,2.32),orange,.002,rot=(90,0,0),n=12,parent=e)
    # goldfish bowl on the window sill
    e=grp('fishbowl'); wat=mat('water','#8fb6bd',.2,var=.06,bump=0); lathe('bw',[(0,0),(.085,0),(.145,.07),(.15,.13),(.12,.185),(0,.185)],(-1.22,1.80,1.435),wat,n=28,parent=e); lathe('rim',[(.118,.185),(.122,.20),(.108,.225),(.116,.23),(.13,.20),(.126,.183)],(-1.22,1.80,1.435),cream,n=28,parent=e)
    ball('fish',.042,(-1.24,1.655,1.555),orange,(1.4,.4,.8),n=12,parent=e); ball('ft',.026,(-1.175,1.655,1.56),orange,(.9,.3,1.3),n=8,parent=e); ball('fe',.006,(-1.272,1.622,1.562),ink,n=6,parent=e)
    # floor plant between bench and record player
    e=grp('plant'); px,py=2.44,-.50; lathe('pp',[(0,0),(.13,0),(.18,.25),(.192,.258),(.192,.29),(.165,.29),(.155,.26),(0,.26)],(px,py,0),rose,n=24,parent=e)
    for q in range(12):
        a=q*2.4; h=.46+.052*q; rad=.13+.13*((q*5)%4)/3; x,y=px+rad*math.cos(a),py+rad*.8*math.sin(a)
        tube('st',[(px,py,.26),(px+(x-px)*.3,py+(y-py)*.3,.26+(h-.26)*.6),(x,y,h)],.009,leaf,parent=e); ball('lf',.14,(x,y,h),leaf,(1,.72,.10),(random.uniform(20,50),random.uniform(-30,30),math.degrees(a)),n=12,parent=e)
    # record player
    e=grp('record'); adopt(e,kay('table_small',(3.15,.15,0),0,.8,sat=.95,val=.85)); box('rpb',(.56,.46,.12),(3.15,.15,.87),rose,.025,seg=3,parent=e); cyl('vin',.19,.014,(3.10,.15,.94),dark,.003,n=36,parent=e); cyl('vl',.062,.006,(3.10,.15,.95),must,.001,n=24,parent=e); tube('ta',[(3.37,.30,.95),(3.37,.30,1.0),(3.33,.1,.995),(3.22,.05,.965)],.010,steel,parent=e); cyl('tb2',.03,.05,(3.37,.30,.955),steel,.006,n=14,parent=e)
    lathe('horn',[(0,.02),(.03,.02),(.036,.12),(.06,.24),(.13,.34),(.22,.40),(.232,.392),(.205,.37),(.12,.31),(.045,.26),(0,.25)],(3.33,.36,.93),must,n=28,rot=(38,-12,0),parent=e)
    # poster above the robot corner
    e=grp('poster'); box('po',(.72,.012,.94),(2.72,1.985,2.16),paper,0,rot=(0,1.5,0),parent=e); box('poi',(.62,.004,.62),(2.72,1.977,2.24),blue,0,rot=(0,1.5,0),parent=e); cyl('mo',.16,.004,(2.82,1.973,2.36),must,0,rot=(90,0,0),n=28,parent=e)
    for q,(x,h) in enumerate(((2.52,.22),(2.64,.32),(2.78,.18),(2.90,.27))): box('bd',(.10,.004,h),(x,1.971,1.935+h/2),dark,0,parent=e)
    text('pt','yavaş yavaş',.12,(2.725,1.975,1.80),ink,(90,1.5,0),HAND,parent=e)
    # mushroom floor lamp
    e=grp('mushroom'); lathe('ms',[(0,0),(.13,0),(.11,.05),(.07,.2),(.065,.42),(0,.45)],(-1.05,-1.92,0),cream,n=22,parent=e); lathe('mc',[(.0,.40),(.18,.385),(.27,.42),(.27,.46),(.2,.58),(.1,.645),(0,.66)],(-1.05,-1.92,0),mat('mcap','#cf6a4c',.5,var=.06,emit=.35,wear=.2),n=28,parent=e)
    for a,rr,z,k in((.2,.17,.592,.034),(2.2,.12,.628,.03),(3.9,.2,.565,.036),(5.1,.15,.608,.026),(3.0,.24,.50,.028),(4.6,.25,.49,.03)): ball('ms2',k,(-1.05+rr*math.cos(a),-1.92+rr*math.sin(a),z),cream,(1,1,.4),n=10,parent=e)
    # black kitten in a basket
    e=grp('kitten'); bas=mat('basket','#c69a62',.9,var=.12,scale=30,bump=.6); kf=mat('kfur','#4a4342',.95,var=.12,scale=8,bump=.3); kx,ky=1.55,-1.55
    lathe('bk',[(0,0),(.27,0),(.33,.13),(.35,.15),(.33,.17),(.29,.14),(.25,.05),(0,.05)],(kx,ky,0),bas,n=28,parent=e); ball('kc',.26,(kx,ky,.07),rose,(1,1,.3),n=18,parent=e)
    ball('kb',.17,(kx+.03,ky+.03,.18),kf,(1.15,.95,.65),n=18,parent=e); ball('kh',.10,(kx-.13,ky-.08,.20),kf,(1.08,.95,.88),n=16,parent=e); ball('kn',.010,(kx-.155,ky-.178,.195),rose,n=8,parent=e)
    for q in(-1,1): cyl('ke',.036,.06,(kx-.13+q*.058,ky-.07,.285),kf,.006,r2=.006,rot=(0,q*16,0),n=8,parent=e); tube('kz',[(kx-.15+q*.04-.016,ky-.17,.222),(kx-.15+q*.04,ky-.178,.214),(kx-.15+q*.04+.016,ky-.17,.222)],.004,paper,parent=e,res=1)
    tube('kt',[(kx+.2,ky,.13),(kx+.2,ky-.13,.13),(kx+.05,ky-.19,.13),(kx-.06,ky-.18,.135)],.026,kf,parent=e)
    return D
def build_room(theme=0):
    TH=THEMES[theme]
    W=wood('walnut','#8a5a3a','#5b3826'); Wd=wood('walnut_d','#6d452e','#472c1f'); Wy=wood('floorw',*TH['floor'],'x',2.4,.25) if theme!=1 else mat('floorw',TH['floor'][0],.9,col2=TH['floor'][1],scale=1.6,bump=.3)
    Wz=wood('walnut_z','#7b4f34','#52321f','z')
    cream=mat('plaster',TH['wall'],.92,var=.05,scale=2.2,bump=.25); sage=mat('sage','#8b9c7a',.75,var=.08,scale=2,wear=.5,wear_col='#d9d3b4',bump=.12); pan=mat('panel',TH['panel'],.75,var=.08,scale=2,wear=.5,wear_col='#e6dcc4',bump=.12); _=(lambda *a,**k:0)('#8b9c7a',.75,var=.08,scale=2,wear=.5,wear_col='#d9d3b4',bump=.12)
    sageD=mat('denim','#5d7285',.88,var=.07,scale=8,wear=.4,wear_col='#a9b8c0'); line=mat('line','#93a5b2',.9,bump=0)
    orange=mat('orange','#d2692e',.45,var=.06,wear=.55,wear_col='#e9c3a0'); steel=mat('steel2','#aaa59a',.4,.8,var=.2,wear=.3)
    dark=mat('dark2','#3a3531',.6,var=.1,wear=.4,wear_col='#8a8072'); paper=mat('paper2','#f2e7cc',.92,var=.05,scale=14)
    mug=mat('mug','#dfe3d6',.35,var=.04,wear=.2); ink=mat('ink2','#4a3d32',.9,bump=0); card=mat('card','#b98d5d',.92,var=.07,scale=9,wear=.25)
    blue=mat('dusty','#6f8797',.7,var=.08,wear=.4); rose=mat('rose','#b9705c',.8,var=.08,scale=12)
    # floor and walls
    for i in range(17):
        y=-5.4+i*.46; off=random.uniform(-1,1)
        for j in(-2,-1,0,1,2): box('plank',(2.6,.45,.06),(j*2.61+off,y,-.03),Wy,.008,rot=(0,0,0))
    box('wall_back',(11,.12,4),(1.5,2.06,1.7),cream,.0); box('wall_left',(.12,8,4),(-3.06,-1.9,1.7),cream,.0)
    for i in range(24): box('panel',(.415,.05,1.02),(-2.8+i*.425,1.98,.55),pan,.012); 
    for i in range(16): box('panel',(.05,.415,1.02),(-2.98,1.75-i*.425,.55),pan,.012)
    box('rail',(11,.11,.08),(1.5,1.95,1.09),pan,.015); box('rail',(.11,6,.08),(-2.95,-.9,1.09),pan,.015)
    box('skirt',(11,.09,.16),(1.5,1.95,.08),pan,.012); box('skirt',(.09,6,.16),(-2.95,-.9,.08),pan,.012)
    # window with a rainy dusk
    wx,wz=-1.35,2.15
    sky=bpy.data.materials.new('sky'); sky.use_nodes=True; nt=sky.node_tree; nt.nodes.clear(); out=nt.nodes.new('ShaderNodeOutputMaterial'); em=nt.nodes.new('ShaderNodeEmission'); im=nt.nodes.new('ShaderNodeTexImage'); im.image=bpy.data.images.load(os.path.abspath('sky.png')); nt.links.new(im.outputs[0],em.inputs[0]); em.inputs[1].default_value=1.0; nt.links.new(em.outputs[0],out.inputs[0])
    bm=bmesh.new(); vs=[bm.verts.new(p) for p in((-.72,0,-.62),(.72,0,-.62),(.72,0,.62),(-.72,0,.62))]; f=bm.faces.new(vs); uv=bm.loops.layers.uv.new('UVMap')
    for l,u in zip(f.loops,((0,0),(1,0),(1,1),(0,1))): l[uv].uv=u
    g=finish(bm,'glass',sky,(wx,1.985,wz),smooth=False); 
    for x in(-.76,.76): box('wf',(.11,.14,1.42),(wx+x,1.95,wz),Wz,.02)
    for z in(-.67,.67): box('wf',(1.63,.14,.11),(wx,1.95,wz+z),W,.02)
    box('mull',(.05,.08,1.3),(wx,1.955,wz),Wz,.012); box('mull',(1.45,.08,.05),(wx,1.955,wz+.12),W,.012)
    box('sill',(1.85,.32,.07),(wx,1.86,wz-.75),W,.02)
    kay('cactus_small_A',(wx-.55,1.84,wz-.715),25,.62,sat=.97,val=.85); 
    lathe('pot',[(0,0),(.09,0),(.12,.16),(.13,.17),(.105,.17),(.1,.14),(0,.14)],(wx+.48,1.83,wz-.715),rose)
    leaf=mat('leaf','#7d9463',.7,var=.15,scale=5)
    for i in range(11):
        a=i*2.4; r=.05+.012*i; ball('leaf',.075,(wx+.48+r*math.cos(a),1.80+r*math.sin(a)*.7,wz-.715+.21+.018*i),leaf,(1,.55,.22),(random.uniform(-40,10),random.uniform(-35,35),math.degrees(a)),n=10)
    # bench: separate, slightly uneven planks
    T=1.0
    for i in range(5): box('top',(3.5+random.uniform(-.03,.03),.292,.09),(.15+random.uniform(-.015,.015),.02+i*.3+.12,T-.045+random.uniform(-.004,.004)),W,.014,rot=(random.uniform(-.25,.25),0,random.uniform(-.12,.12)))
    for x in(-1.45,1.75):
        for y in(.1,1.35): box('leg',(.13,.13,.92),(x,y,.46),Wz,.02)
    box('apron',(3.2,.05,.16),(.15,.06,.84),Wd,.012); box('low',(3.2,1.1,.05),(.15,.72,.24),Wd,.012)
    # drawers
    for k in range(3):
        box('dr',(.78,.06,.24),(1.25,.0,.80-k*.27),sage,.015,rot=(0,0,(0,-1.2,0)[k])); ball('knob',.035,(1.25,-.055,.80-k*.27),steel,n=12)
    box('drbox',(.86,1.1,.86),(1.25,.62,.52),Wd,.012)
    box('crate',(.55,.42,.32),(-.75,.62,.43),card,.012,rot=(0,0,7)); box('crate2',(.42,.36,.24),(-.05,.72,.39),card,.012,rot=(0,0,-9)); box('ctape',(.09,.43,.325),(-.75,.62,.43),paper,.002,rot=(0,0,7))
    # repair mat
    box('mat',(1.75,1.0,.016),(.12,.60,T+.008),sageD,.006,rot=(0,0,-1.2))
    for i in range(1,8): box('ml',(.004,.92,.002),(.12-.875+i*.21875,.60,T+.0165),line,0,rot=(0,0,-1.2))
    for i in range(1,5): box('ml',(1.67,.004,.002),(.12,.60-.5+i*.2,T+.0165),line,0,rot=(0,0,-1.2))
    # lamp
    lx,ly=1.12,1.28
    lathe('lbase',[(0,0),(.2,0),(.205,.02),(.17,.05),(.05,.065),(0,.065)],(lx,ly,T),orange,n=32)
    def bar(a,b,r): 
        a,b=Vector(a),Vector(b); o=cyl('arm',r,(b-a).length,(a+b)/2,orange,.004,n=12); o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler(); return o
    p0=(lx,ly,T+.06);p1=(lx+.28,ly+.08,T+.62);p2=(lx-.30,ly-.12,T+1.06)
    for d in(-.022,.022): bar((p0[0],p0[1]+d,p0[2]),(p1[0],p1[1]+d,p1[2]),.013); bar((p1[0],p1[1]+d,p1[2]),(p2[0],p2[1]+d,p2[2]),.013)
    for p in(p0,p1,p2): cyl('joint',.045,.085,p,steel,.01,rot=(90,0,0),n=16)
    hd=bpy.data.objects.new('head',None);link(hd);hd.location=(p2[0]-.05,p2[1]-.03,p2[2]-.02);hd.rotation_euler=(math.radians(-14),math.radians(24),0)
    lathe('shade',[(.0,.10),(.055,.10),(.07,.06),(.095,.02),(.20,-.15),(.215,-.165),(.205,-.165),(.085,.0),(0,.02)],(0,0,0),orange,n=32,parent=hd)
    ball('bulb',.062,(0,0,-.09),mat('bulb','#ffdca0',.4,emit=14,bump=0),n=14,parent=hd)
    # bench clutter
    lathe('mugb',[(0,.012),(.075,.012),(.08,0),(.1,.01),(.108,.2),(.1,.205),(.094,.2),(.088,.03),(0,.03)],(-.98,.32,T),mug,n=28); cyl('coffee',.092,.004,(-.98,.32,T+.165),mat('coffee','#4a2c1c',.25,bump=0),0,n=28)
    tube('handle',[(-1.08,.29,T+.16),(-1.16,.265,T+.165),(-1.18,.26,T+.10),(-1.15,.27,T+.045),(-1.075,.29,T+.05)],.016,mug)
    for (x,y,r) in((-.86,.62,.085),(1.28,.28,.08)):
        bm=bmesh.new(); vi=[];vo=[]
        for a in range(30):
            t=a*.19; w=.0025+.0035*abs(math.sin(a*.7)); vi.append(bm.verts.new(((r-w)*math.cos(t),(r-w)*math.sin(t),0))); vo.append(bm.verts.new(((r+w)*math.cos(t),(r+w)*math.sin(t),0)))
        for a in range(29): bm.faces.new((vi[a],vo[a],vo[a+1],vi[a+1]))
        finish(bm,'stain',mat('stain','#4a2d1f',.6,bump=0),(x,y,T+.0035))
    # screw tray
    box('tray',(.36,.26,.02),(1.28,.62,T+.01),steel,.008,rot=(0,0,12))
    for a,(sx,sy) in enumerate(((0,.13),(0,-.13),(.18,0),(-.18,0))):
        v=Matrix.Rotation(math.radians(12),3,'Z')@Vector((sx,sy,0)); box('tr',(.36 if sx==0 else .015,.015 if sx==0 else .27,.05),(1.28+v.x,.62+v.y,T+.025),steel,.005,rot=(0,0,12))
    for i in range(16): x,y=random.uniform(-.12,.12),random.uniform(-.08,.08); cyl('sc',.014,.012,(1.28+x,.62+y,T+.027),steel,.003,rot=(random.uniform(-60,60),random.uniform(-60,60),0),n=8)
    for x,y in((1.03,.40),(1.07,.33),(1.55,.30)): cyl('sc',.014,.012,(x,y,T+.008),steel,.003,n=8); cyl('sc2',.006,.03,(x+.018,y,T+.008),steel,.001,rot=(0,90,20),n=6)
    def driver(x,y,z,a,c,tilt=0):
        e=bpy.data.objects.new('drv',None);link(e);e.location=(x,y,z);e.rotation_euler=(math.radians(tilt),0,math.radians(a))
        lathe('hnd',[(0,0),(.022,.002),(.034,.02),(.03,.06),(.034,.10),(.026,.165),(.014,.18),(0,.18)],(0,0,0),c,n=10,rot=(0,90,0),parent=e); cyl('shaft',.008,.2,(.27,0,0),steel,.001,rot=(0,90,0),n=8,parent=e)
    driver(1.12,-.02,T+.034,9,rose); driver(-1.25,.12,T+.034,55,blue)
    # note taped to the bench and one on the wall
    box('note',(.26,.2,.003),(-1.28,.62,T+.003),paper,0,rot=(0,0,13)); text('nt','vida al!',.075,(-1.28,.62,T+.0055),ink,(0,0,13),HAND,ext=.0005)
    # cushion + sleeping cat
    cu=mat('cush','#a65f45',.95,var=.1,scale=30,bump=.5); fur=mat('fur','#e0a45f',.95,var=.14,scale=7,bump=.35); furw=mat('furw','#f4e6cd',.95,var=.05,scale=9,bump=.3); furd=mat('furd','#b9743a',.95,var=.1,scale=7)
    c=bpy.data.objects.new('cat',None);link(c);c.location=(-1.17,1.05,T);c.rotation_euler=(0,0,math.radians(18))
    ball('cu',.40,(0,0,.055),cu,(1,.80,.17),n=24,parent=c); 
    ball('body',.25,(.03,.04,.20),fur,(1.12,.86,.62),n=24,parent=c); ball('haunch',.165,(.17,-.04,.175),fur,(1,.95,.75),n=20,parent=c)
    ball('hd',.135,(-.20,-.10,.19),fur,(1.08,.95,.86),rot=(0,0,20),n=20,parent=c); ball('muz',.055,(-.245,-.205,.165),furw,(1.25,.7,.75),n=14,parent=c); ball('nose',.013,(-.258,-.245,.18),rose,(1.2,.7,.7),n=8,parent=c)
    for s,x in((-1,-.285),(1,-.125)):
        cyl('ear',.052,.085,(x,-.085+.02*s,.30),fur,.008,r2=.008,rot=(0,s*16,15),n=8,parent=c); cyl('eari',.032,.06,(x-.003,-.108+.02*s,.298),rose,.004,r2=.006,rot=(6,s*16,15),n=8,parent=c)
    for x in(-.295,-.19): tube('eye',[(x-.022,-.222+.03*(x>-.25 and -1 or 0),.215),(x,-.232+.03*(x>-.25 and -1 or 0),.205),(x+.022,-.226+.03*(x>-.25 and -1 or 0),.215)],.005,ink,parent=c,res=1)
    tube('tail',[(.30,.05,.12),(.36,-.12,.11),(.24,-.255,.105),(.05,-.285,.105),(-.09,-.27,.105)],.042,fur,parent=c); ball('tip',.046,(-.09,-.27,.105),furw,(1.2,1,1),n=12,parent=c)
    for i,x in enumerate((-.06,.04,.14)): tube('str',[(x,-.155+.0*i,.24),(x+.012,-.06,.325),(x+.02,.06,.352),(x+.02,.16,.31)],.012,furd,parent=c)
    ball('paw',.05,(-.11,-.215,.115),furw,(1.4,.9,.7),n=12,parent=c)
    # pegboard
    px,pz=1.35,1.98
    box('peg',(1.7,.05,1.1),(px,1.97,pz),mat('pegb','#c9a878',.85,var=.06,scale=5,wear=.3),.012)
    for i in range(13):
        for j in range(8): cyl('ph',.013,.004,(px-.78+i*.13,1.944,pz-.46+j*.13),dark,0,rot=(90,0,0),n=8)
    for x,c2,h in((-.65,rose,0),(-.49,blue,.02),(-.34,orange,-.01)):
        lathe('ph2',[(0,0),(.026,.004),(.036,.03),(.031,.08),(.035,.13),(.02,.19),(0,.19)],(px+x,1.89,pz+.18+h),c2,n=10); cyl('psh',.009,.26,(px+x,1.89,pz+.06+h),steel,.001,n=8)
    # pliers, tape roll, ruler
    for s in(-1,1): tube('pl',[(px+.0+s*.07,1.9,pz-.10),(px+s*.055,1.9,pz+.05),(px+s*.015,1.9,pz+.17),(px-s*.02,1.9,pz+.27)],.019,rose if s else rose); box('jaw',(.028,.035,.13),(px-s*.016,1.9,pz+.32),steel,.008,rot=(0,s*4,0))
    lathe('tape',[(.075,-.03),(.13,-.03),(.13,.03),(.075,.03),(.075,-.03)],(px+.33,1.90,pz+.26),mat('tapec','#d8b25c',.6,var=.05),rot=(90,0,0)); 
    box('ruler',(.075,.018,.62),(px+.62,1.925,pz+.08),mat('rul','#e0c07a',.7,var=.05,wear=.3),.004,rot=(0,3,0))
    for i in range(14): box('rt',(.03 if i%2 else .045,.004,.004),(px+.645-(.0 if i%2 else .008),1.914,pz-.19+i*.04),ink,0,rot=(0,3,0))
    for n,(x,z,a,s) in enumerate(((-.42,-.32,-4,'söz: cuma'),(-.12,-.34,5,'2 fan, 1 çip'))): box('nt2',(.26,.006,.2),(px+x,1.94,pz+z),paper if n else mat('yel','#eccb74',.9,var=.04),0,rot=(0,a,0)); text('t2',s,.055,(px+x,1.9345,pz+z),ink,(90,a,0),HAND,ext=.0004)
    if theme==0:
        # left wall shelf (KayKit) + books + robot
        kay('shelf_B_large_decorated',(-2.74,.55,2.0),90,.9,sat=.94,val=.85); kay('pictureframe_medium',(-2.95,-.75,2.2),90,.85,sat=.82,val=.85)
        dr=mat('sun','#e0a24e',.9,bump=0); hill=mat('hill','#7f9a78',.9,bump=0); 
        box('pic',(.004,.40,.56),(-2.805,-.75,2.2),paper,0); ball('sun',.10,(-2.802,-.68,2.32),dr,(.03,1,1)); ball('hl',.20,(-2.802,-.80,1.98),hill,(.03,.85,.55)); ball('hl2',.16,(-2.800,-.66,1.97),blue,(.03,.7,.5))
        # floor props
        kay('cabinet_medium_decorated',(-2.45,.75,0),90,.95,sat=.94,val=.8); kay('rug_oval_A',(.3,-1.05,0),4,1.15,sat=.82,val=.8); kay('chair_stool_wood',(.05,-.75,.05),20,1.15,sat=.97,val=.85); kay('armchair_pillows',(-2.05,-1.55,0),52,.95,sat=.84,val=.72)
    else: props(theme,W,Wz,card,paper,rose,blue,orange,dark,steel,cream)
    kay('book_set',(-.52,1.36,T),-6,.72,sat=.84,val=.8); kay('book_single',(-.02,1.38,T+.03),0,.6,sat=.82,val=.8).rotation_euler=(math.radians(90),0,math.radians(35))
    kay('cactus_small_B',(1.72,1.25,T),0,.55,sat=.97,val=.85)
    # radio
    r=bpy.data.objects.new('radio',None);link(r);r.location=(.42,1.36,T);r.rotation_euler=(0,0,math.radians(-7))
    box('rb',(.50,.2,.29),(0,0,.155),sage,.035,seg=4,parent=r); cyl('rs',.095,.02,(-.12,-.1,.16),mat('mesh','#c9b48c',.95,var=.12,scale=40,bump=.6),.006,rot=(90,0,0),n=24,parent=r); box('rd',(.17,.012,.06),(.125,-.102,.215),paper,.004,parent=r); box('rn',(.004,.004,.05),(.15,-.11,.215),orange,0,parent=r)
    for x in(.075,.175): cyl('kn',.028,.03,(x,-.112,.115),W,.006,rot=(90,0,0),n=14,parent=r)
    tube('ant',[(.2,.05,.29),(.26,.05,.5),(.32,.05,.7)],.006,steel,parent=r)
def lights():
    def area(n,loc,target,size,e,col):
        d=bpy.data.lights.new(n,'AREA');d.energy=e;d.color=col;d.shape='RECTANGLE';d.size,d.size_y=size;o=bpy.data.objects.new(n,d);link(o);o.location=loc;o.rotation_euler=(Vector(target)-Vector(loc)).to_track_quat('-Z','Y').to_euler();o.visible_camera=False;return o
    area('L_win',(-1.35,1.86,2.2),(-.6,-1.2,.2),(1.4,1.2),62,(.50,.68,1)); area('L_fill',(3.6,-3.6,3.8),(0,.4,.9),(3,3),120,(1,.80,.60))
    s=bpy.data.lights.new('L_lamp','SPOT');s.energy=150;s.color=(1,.70,.40);s.spot_size=math.radians(125);s.spot_blend=.75;s.shadow_soft_size=.07;o=bpy.data.objects.new('L_lamp',s);link(o);o.location=(.77,1.10,1.90);o.rotation_euler=(Vector((.15,.55,1))-o.location).to_track_quat('-Z','Y').to_euler()
    w=bpy.data.worlds.new('w');w.use_nodes=True;bpy.context.scene.world=w;w.node_tree.nodes['Background'].inputs[0].default_value=(.30,.27,.34,1);w.node_tree.nodes['Background'].inputs[1].default_value=.55
def camera(n,loc,tgt,lens):
    c=bpy.data.cameras.new(n);c.lens=lens;o=bpy.data.objects.new(n,c);link(o);o.location=loc;o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler();return o
CAMS={'robot':((2.95,-1.55,2.25),(2.85,1.42,1.28),42),'room':((3.3,-6.6,4.9),(-.1,.45,1.12),42),'bench':((.75,-1.75,2.95),(.13,.60,1.08),40)}
