"""Back room (7 x 5 cells of 0.8 m) and the five movable work stations."""
from scene import *
import lib
C=.8
def mats():
    return dict(W=wood('dw','#9a6844','#67422c'),Wz=wood('dwz','#875839','#5a3826','z'),cream=mat('dcr','#ecdfc6',.6,var=.04,wear=.25),sage=mat('dsg','#8b9c7a',.75,var=.08,scale=2,wear=.5,wear_col='#d9d3b4'),
      orange=mat('dor','#d2692e',.45,var=.06,wear=.5,wear_col='#e9c3a0'),steel=mat('dst','#aaa59a',.45,.0,var=.15,wear=.3),dark=mat('ddk','#3f3935',.6,var=.1,wear=.4,wear_col='#8a8072'),paper=mat('dpp','#f2e7cc',.92,var=.05,scale=14),
      card=mat('dcd','#bd9160',.92,var=.07,scale=9,wear=.25),blue=mat('dbl','#6f8797',.7,var=.08,wear=.4),rose=mat('dro','#b9705c',.8,var=.08,wear=.3),must=mat('dmu','#dcae55',.6,var=.05,wear=.3),grn=mat('dgr','#5f8a78',.5,var=.1),ink=mat('dik','#4a3d32',.9,bump=0))
def build_depot():
    M=mats(); W,Wz=M['W'],M['Wz']; wall=mat('dwall','#c9bda6',.92,var=.06,scale=2,bump=.3); conc=mat('dfloor','#a39a8c',.9,col2='#877e72',scale=1.5,bump=.3); low=mat('dlow','#7f8d74',.8,var=.08,scale=2,wear=.5,wear_col='#d9d3b4')
    for i in range(-2,9):
        for j in range(-4,5): box('slab',(C-.008,C-.008,.08),(C*(i+.5),C*(j+.5),-.04+random.uniform(-.002,.002)),conc,.01)
    box('under',(12,10,.02),(3,1,-.075),mat('under','#4a423b',.9),0)
    box('back',(10,.12,3.4),(3.6,4.06,1.7),wall,0); box('backl',(10,.05,1.0),(3.6,3.985,.5),low,.01); box('railb',(10,.08,.06),(3.6,3.97,1.02),W,.012)
    # left wall with the door opening (row 3)
    y0,y1=.8,1.6
    for a,b in((y1,4.06),(-3,y0)): box('left',(.12,b-a,3.4),(-.06,(a+b)/2,1.7),wall,0); box('leftl',(.05,b-a,1.0),(.012,(a+b)/2,.5),low,.01); box('raill',(.08,b-a,.06),(.03,(a+b)/2,1.02),W,.012)
    box('lintel',(.12,.8,1.3),(-.06,1.2,2.75),wall,0)
    for y in(y0,y1): box('jamb',(.18,.09,2.14),(-.02,y,1.07),Wz,.015)
    box('jambt',(.18,.95,.1),(-.02,1.2,2.14),W,.015); box('door',(.05,.74,2.02),(-.42,1.62,1.02),M['rose'],.02,rot=(0,0,62)); box('matd',(.62,.6,.02),(.42,1.2,.012),mat('doormat','#8d6b4a',.95,var=.15,scale=30,bump=.6),.006)
    text('hg','hoş geldin',.105,(.42,1.2,.0235),M['paper'],(0,0,90),HAND)
    # high window, pipes, notice board, hanging lamp
    box('hw',(1.5,.05,.6),(4.4,3.99,2.5),mat('hwin','#6f8fb5',.4,var=.06,emit=1.2,bump=0),0)
    for x in(3.62,4.4,5.18): box('hf',(.07,.1,.74),(x,3.97,2.5),Wz,.012)
    for z in(2.16,2.84): box('hf',(1.63,.1,.07),(4.4,3.97,z),W,.012)
    tube('pipe',[(.25,3.9,3.3),(.25,3.9,.9),(.25,3.9,.35),(.9,3.9,.3),(3.0,3.9,.3)],.045,M['orange']); 
    for z in(2.6,1.5): cyl('clamp',.062,.05,(.25,3.9,z),M['steel'],.008,n=16)
    lathe('valve',[(.0,0),(.10,0),(.115,.015),(.10,.03),(0,.03)],(.25,3.83,1.25),M['must'],n=18,rot=(90,0,0))
    box('nb',(1.2,.04,.8),(1.7,3.97,1.95),wood('cork','#c49a68','#a87d4f'),.012)
    for x,z,r,s,m in((1.35,2.05,4,'raf kapıya yakın',M['paper']),(1.95,2.12,-5,'yol kısa olsun',M['must']),(1.72,1.72,2,'yerleri süpür',M['paper'])): box('nt',(.44,.006,.24),(x,3.945,z),m,0,rot=(0,r,0)); text('ntx',s,.062,(x,3.940,z),M['ink'],(90,r,0),HAND)
    # barrel that cannot be moved: cell (3,2)
    bx,by=C*3.5,C*2.5; lathe('barrel',[(0,0),(.27,0),(.29,.03),(.28,.28),(.295,.30),(.28,.32),(.28,.56),(.295,.58),(.28,.60),(.29,.84),(.27,.87),(.25,.845),(0,.845)],(bx,by,0),M['blue'],n=32); cyl('cap',.04,.03,(bx+.12,by-.08,.86),M['steel'],.006,n=12)
    box('bl',(.20,.004,.14),(bx-.02,by-.287,.44),M['paper'],0); text('blt','ağır!',.085,(bx-.02,by-.291,.44),M['ink'],(90,0,0),HAND)
    cyl('cord',.008,1.2,(3.5,2.3,3.3),M['dark'],0,n=8); lathe('shade2',[(.03,.2),(.06,.19),(.09,.12),(.28,-.02),(.30,-.03),(.27,-.03),(.08,.09),(0,.1)],(3.5,2.3,2.6),M['orange'],n=32)
def furniture():
    M=mats(); W,Wz,cream,sage,orange,steel,dark,paper,card,blue,rose,must,grn,ink=[M[k] for k in('W','Wz','cream','sage','orange','steel','dark','paper','card','blue','rose','must','grn','ink')]; D={}
    def grp(n): e=bpy.data.objects.new('D_'+n,None);link(e);D[n]=e;return e
    def table(e,x,w,d,h,m=W):
        box('t',(w,d,.06),(x,0,h-.03),m,.014,parent=e)
        for a in(-1,1):
            for b in(-1,1): box('tl',(.075,.075,h-.06),(x+a*(w/2-.07),b*(d/2-.07),(h-.06)/2),Wz,.012,parent=e)
        box('ta',(w-.16,.03,.09),(x,-(d/2-.07),h-.11),Wz,.008,parent=e)
    # shelf, 2 x 1 cells
    e=grp('raf'); x=0
    for a in(-.72,.72):
        for b in(-.24,.24): box('p',(.055,.055,1.28),(x+a,b,.64),Wz,.01,parent=e)
    for z in(.14,.56,.98): box('s',(1.54,.58,.045),(x,0,z),W,.01,parent=e)
    cs=[card,rose,blue,card,must,sage,card]
    for q,(z,xs) in enumerate(((.163,(-.45,.08,.50)),(.583,(-.52,-.12,.30,.60)),(1.003,(-.40,.18,.52)))):
        for k,a in enumerate(xs): w=.30+.05*((k+q)%3); h=.20+.05*((k*2+q)%3); box('b',(w,.38,h),(x+a,random.uniform(-.03,.03),z+h/2),cs[(k+q*2)%7],.012,rot=(0,0,random.uniform(-6,6)),parent=e); box('bt',(w*.3,.004,.07),(x+a,-.225,z+h*.6),paper,0,parent=e)
    # assembly bench 2 x 1
    x=4; e=grp('tezgah'); table(e,x,1.52,.68,.84); box('m',(.80,.46,.012),(x-.1,0,.846),blue,.004,parent=e); box('pcb',(.44,.18,.02),(x-.1,.02,.864),mat('dpcb','#4f7350',.6,var=.1),.004,parent=e); box('chip',(.10,.10,.02),(x-.14,.02,.882),dark,.004,parent=e)
    for q in range(3): cyl('sd',.018,.12,(x+.48+q*.07,.18,.90),(rose,blue,orange)[q],.005,n=10,parent=e); cyl('sd2',.005,.10,(x+.48+q*.07,.18,1.0),steel,0,n=6,parent=e)
    box('rk',(.26,.07,.05),(x+.55,.18,.865),Wz,.008,parent=e); lathe('lb',[(0,0),(.09,0),(.08,.025),(0,.03)],(x-.60,.18,.84),orange,n=22,parent=e); tube('la',[(x-.60,.18,.86),(x-.66,.2,1.1),(x-.5,.14,1.24)],.011,orange,parent=e); lathe('ls',[(0,.05),(.03,.05),(.09,-.05),(.075,-.05),(0,.03)],(x-.47,.12,1.21),orange,n=20,rot=(12,18,0),parent=e)
    # test desk 1 x 1
    x=8; e=grp('test'); table(e,x,.70,.66,.80); box('mo',(.46,.13,.36),(x-.03,.16,1.06),cream,.03,seg=3,parent=e); box('mb',(.37,.02,.26),(x-.03,.09,1.075),dark,.012,parent=e); box('ms',(.33,.01,.22),(x-.03,.079,1.075),grn,.004,parent=e); box('mf',(.2,.16,.06),(x-.03,.16,.85),cream,.012,parent=e)
    for q,h in enumerate((.05,.09,.07,.13,.16)): box('br',(.034,.004,h),(x-.15+q*.06,.072,.99+h/2),(paper,paper,paper,must,orange)[q],0,parent=e)
    box('kb',(.34,.12,.022),(x-.06,-.17,.813),cream,.008,parent=e); box('kk',(.29,.08,.012),(x-.06,-.17,.826),dark,.003,parent=e); lathe('gauge',[(0,0),(.07,0),(.075,.02),(.06,.04),(0,.04)],(x+.26,-.10,.80),orange,n=20,parent=e); cyl('gf',.055,.004,(x+.26,-.10,.842),paper,0,n=20,parent=e); box('gn',(.008,.05,.004),(x+.27,-.09,.846),dark,0,rot=(0,0,-35),parent=e)
    # paint corner 1 x 1
    x=11; e=grp('boya'); box('cb',(.68,.62,.74),(x,0,.40),sage,.02,parent=e); box('ct',(.74,.68,.05),(x,0,.795),W,.012,parent=e)
    for a in(-1,1): box('cd',(.30,.02,.60),(x+a*.16,-.315,.40),sage,.012,parent=e); ball('ck',.02,(x+a*.04,-.34,.44),steel,n=10,parent=e)
    box('bp',(.70,.03,.52),(x,.31,1.08),paper,.006,parent=e)
    for a,z,r,m in((-.18,1.12,.10,rose),(.05,1.20,.08,blue),(.18,1.02,.11,must),(-.05,.98,.06,sage)): cyl('sp',r,.004,(x+a,.293,z),m,0,rot=(90,0,0),n=22,parent=e)
    for q,(a,b,m) in enumerate(((-.24,.12,rose),(-.10,.17,must),(.05,.13,blue),(-.20,-.06,orange),(.20,.14,cream))): cyl('cn',.062,.13,(x+a,b,.885),steel,.006,n=18,parent=e); cyl('cp',.054,.006,(x+a,b,.951),m,0,n=18,parent=e); cyl('cl',.0635,.07,(x+a,b,.88),m,0,n=18,parent=e)
    tube('gun',[(x+.12,-.12,.90),(x+.2,-.12,.91),(x+.27,-.13,.90)],.026,orange,parent=e); cyl('gh',.02,.10,(x+.24,-.13,.87),dark,.004,n=10,parent=e)
    # packing table 2 x 1
    x=14.5; e=grp('paket'); table(e,x,1.52,.68,.80); box('bx',(.40,.34,.24),(x-.42,.06,.92),card,.01,rot=(0,0,7),parent=e); box('bxt',(.07,.345,.245),(x-.42,.06,.921),orange,.001,rot=(0,0,7),parent=e)
    box('ob',(.42,.36,.20),(x+.10,.02,.90),card,.008,rot=(0,0,-5),parent=e); box('oi',(.37,.31,.01),(x+.10,.02,1.002),dark,0,rot=(0,0,-5),parent=e)
    for a,r in((-1,-38),(1,38)): box('fl',(.02,.34,.16),(x+.10+a*.26,.02-a*.02,1.05),card,.002,rot=(0,a*52,-5),parent=e)
    cyl('roll',.075,.62,(x+.60,.0,.90),paper,.006,rot=(90,0,0),n=22,parent=e); cyl('rc',.025,.70,(x+.60,.0,.90),card,.004,rot=(90,0,0),n=12,parent=e); lathe('tp',[(.03,0),(.055,0),(.055,.035),(.03,.035),(.03,0)],(x-.10,-.24,.80),must,n=22,parent=e)
    box('ub',(.5,.4,.3),(x-.35,.02,.16),card,.012,rot=(0,0,-6),parent=e); box('ub2',(.42,.36,.24),(x+.3,.02,.13),card,.012,rot=(0,0,9),parent=e)
    return D
ORG={'raf':(0,0,0),'tezgah':(4,0,0),'test':(8,0,0),'boya':(11,0,0),'paket':(14.5,0,0)}
def light(n,t,e,loc,size,col,tgt=None):
    l=bpy.data.lights.new(n,t); l.energy=e; l.color=col
    if t=='AREA': l.size=size
    elif t=='POINT': l.shadow_soft_size=size
    o=bpy.data.objects.new(n,l); link(o); o.location=loc
    if tgt: o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler()
def world(c,s):
    w=bpy.data.worlds.new('w'); w.use_nodes=True; b=w.node_tree.nodes['Background']; b.inputs[0].default_value=(*c,1); b.inputs[1].default_value=s; bpy.context.scene.world=w
def depot_lights(): world((.75,.8,1),.22); light('l','POINT',125,(3.5,2.3,2.42),.12,(1,.78,.52)); light('w','AREA',45,(4.4,3.8,2.5),1.0,(.6,.75,1),(3.4,1.5,0)); light('f','AREA',40,(6.5,-3.5,4),2.5,(1,.9,.78),(2.8,2,0))
def furn_lights():
    world((1,.93,.85),.55)
    for x in(0,4,8,11,14.5): light('k','AREA',48,(x+.5,-.7,2.9),.8,(1,.84,.64),(x,0,.4))
