"""AI mode: lab with a desk and four rack spots, the big hall, and all movable gear."""
from depot import *
from mathutils import Euler
HERE=os.path.dirname(os.path.abspath(__file__))
RACK_X=[3.75,5.05,6.35,7.65]; HALL_X=[.95+1.35*i for i in range(6)]
def got(f,loc,rotz,scale,pick,parent=None,drop=()):
    """Downloaded CC0 model, repainted with our own materials. pick(material name, linear colour) -> material"""
    b=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{HERE}/dl/q/{f}.glb'); new=[o for o in bpy.data.objects if o not in b]; bpy.context.view_layer.update()
    ms=[o for o in new if o.type=='MESH']; P=[o.matrix_world@Vector(c) for o in ms for c in o.bound_box]; lo=[min(p[k] for p in P) for k in range(3)]; hi=[max(p[k] for p in P) for k in range(3)]
    T=Matrix.Translation(loc)@Matrix.Rotation(math.radians(rotz),4,'Z')@Matrix.Scale(scale,4)@Matrix.Translation((-(lo[0]+hi[0])/2,-(lo[1]+hi[1])/2,-lo[2])); out=[]
    for o in ms:
        me=o.data.copy(); me.transform(T@o.matrix_world); n=bpy.data.objects.new(f,me); link(n); out.append(n)
        for a in list(me.color_attributes): me.color_attributes.remove(a)
        if 'custom_normal' in me.attributes: me.attributes.remove(me.attributes['custom_normal'])
        me.set_sharp_from_angle(angle=math.radians(35))
        for i,m in enumerate(list(me.materials)):
            bs=next((x for x in m.node_tree.nodes if x.type=='BSDF_PRINCIPLED'),None); c=tuple(bs.inputs['Base Color'].default_value)[:3] if bs else (1,1,1); me.materials[i]=pick(m.name.split('.')[0],c)
        if parent: n.parent=parent
    for o in new: bpy.data.objects.remove(o)
    return out
def plate(x,z,M,y=4.0):
    box('pl',(.24,.03,.44),(x,y-.015,z),M['cream'],.012); box('plb',(.28,.02,.48),(x,y-.008,z),M['Wz'],.01)
    lathe('so',[(0,0),(.052,0),(.062,.012),(.062,.022),(.05,.022),(.045,.006),(0,.006)],(x,y-.03,z+.11),M['orange'],n=22,rot=(90,0,0)); 
    for a in(-.018,.018): cyl('soh',.008,.006,(x+a,y-.037,z+.11),M['dark'],0,rot=(90,0,0),n=10)
    box('ne',(.10,.02,.085),(x,y-.036,z-.10),M['net'],.008); box('neh',(.06,.006,.045),(x,y-.047,z-.10),M['dark'],.002)
def lmats():
    M=mats(); M['net']=mat('lnet','#5b83a6',.5,var=.05,wear=.3); M['leaf']=mat('lleaf','#6f8a55',.8,var=.15); M['screen']=mat('lscr','#2e2a2b',.35,var=.03,bump=0); M['wall']=mat('lwall','#dcc7a4',.92,var=.05,scale=2,bump=.3); M['gray']=mat('lgr','#8d8478',.6,var=.08,wear=.3)
    return M
def shell_room(M,wall,low,floor,W10=10.4):
    W,Wz=M['W'],M['Wz']; x=-.3
    k=0
    while x<W10:
        w=.34; y=-4.4+random.uniform(-.8,0)
        while y<4.1:
            l=random.uniform(1.3,2.1); box('plank',(w-.008,l-.008,.06),(x+w/2,y+l/2,-.03+random.uniform(-.001,.001)),floor[k%len(floor)],.006); y+=l; k+=random.randint(1,3)
        x+=w
    box('under',(12,10,.02),(4.5,-.4,-.09),mat('under','#4a423b',.9),0)
    box('back',(W10+.4,.12,3.5),(W10/2-.2,4.06,1.75),wall,0); box('lowb',(W10+.4,.05,.62),(W10/2-.2,3.985,.31),low,.01); box('rail',(W10+.4,.075,.05),(W10/2-.2,3.972,.64),W,.012); box('skb',(W10+.4,.07,.11),(W10/2-.2,3.965,.055),Wz,.01)
    box('left',(.12,9,3.5),(-.06,-.4,1.75),wall,0); box('lowl',(.05,9,.62),(.012,-.4,.31),low,.01); box('raill',(.075,9,.05),(.028,-.4,.64),W,.012); box('skl',(.07,9,.11),(.035,-.4,.055),Wz,.01)
def build_lab():
    M=lmats(); W,Wz=M['W'],M['Wz']; cream,orange,dark,paper,ink=[M[k] for k in('cream','orange','dark','paper','ink')]
    fl=[wood(f'lf{i}',a,b,'y') for i,(a,b) in enumerate((('#a5754d','#7c5236'),('#ad7d54','#835839'),('#9b6c46','#744c32')))]
    shell_room(M,M['wall'],mat('llow','#7d9288',.8,var=.07,scale=2,wear=.45,wear_col='#cfd3b9'),fl)
    # long desk
    box('dt',(2.75,.90,.06),(1.55,3.50,.75),W,.015); box('dtb',(2.6,.03,.12),(1.55,3.12,.66),Wz,.01)
    for x in(.28,2.82):
        for y in(3.13,3.88): box('dl',(.08,.08,.72),(x,y,.36),Wz,.012)
    box('dr',(.55,.72,.50),(.62,3.52,.46),M['sage'],.015)
    for z in(.33,.58): box('drf',(.49,.02,.20),(.62,3.15,z),M['sage'],.01); ball('drk',.02,(.62,3.125,z),orange,n=10)
    # monitor, keyboard, mouse, speaker, radio-like tv: Kenney
    dk=lambda n,c: M['screen'] if sum(c)>1.9 else (cream if 'wood' not in n else W)
    got('furniture-kit__computerScreen',(.98,3.66,.78),4,2.15,dk)
    kb=lambda n,c: cream if sum(c)<1.6 else M['gray']
    got('furniture-kit__computerKeyboard',(.95,3.27,.78),4,1.75,kb); ball('mouse',.075,(1.36,3.27,.785),orange,scale=(.62,1,.55),n=20); box('mwh',(.012,.03,.012),(1.36,3.225,.825),cream,.004)
    got('furniture-kit__speakerSmall',(.33,3.66,.78),8,1.25,lambda n,c: W if 'wood' in n else dark)
    got('furniture-kit__chairDesk',(.62,2.28,0),205,1.75,lambda n,c: M['rose'] if 'carpet' in n or c[0]>c[2]*1.4 else M['gray'])
    lathe('mug',[(0,0),(.045,0),(.05,.09),(.043,.09),(.04,.012),(0,.012)],(1.50,3.48,.78),M['must'],n=20); lathe('tea',[(0,.075),(.043,.075)],(1.50,3.48,.78),mat('teal','#7a3b1c',.3),n=20)
    # rug
    kay('rug_oval_B',(4.7,1.0,0),2,1.25,sat=.75,val=.85)
    # window over the desk
    box('sky',(1.5,.03,.95),(1.0,3.99,2.15),mat('lsky','#7d97b8',.4,var=.10,scale=1.2,emit=1.15,bump=0),0)
    for x in(.24,1.0,1.76): box('wf',(.07,.12,1.05),(x,3.96,2.15),W,.012)
    for z in(1.65,2.15,2.65): box('wf',(1.62,.10 if z!=2.15 else .06,.07),(1.0,3.96,z),W,.012)
    box('sill',(1.8,.22,.05),(1.0,3.90,1.61),W,.012); got('furniture-kit__plantSmall1',(.45,3.88,1.635),20,1.7,lambda n,c: M['leaf'] if c[1]>c[0] else M['rose']); 
    for a,m in((1.35,M['blue']),(1.42,M['must']),(1.50,M['rose'])): box('bk',(.055,.14,.20),(a,3.90,1.735),m,.006,rot=(0,0,random.uniform(-3,3)))
    # board for the ten power lamps
    box('lb',(2.9,.05,.34),(5.7,3.975,2.32),Wz,.015); box('lbi',(2.8,.02,.25),(5.7,3.945,2.32),M['sage'],.008)
    for i in range(10): lathe('so2',[(0,0),(.055,0),(.06,.02),(.04,.03),(0,.03)],(5.7+(i-4.5)*.27,3.935,2.32),dark,n=18,rot=(90,0,0))
    text('lbt','ışıklar',.16,(4.62,3.955,2.60),ink,(90,2,0),HAND)
    for a in RACK_X: plate(a+.64,1.22,M); box('mark',(.80,.70,.006),(a,3.60,.004),mat('mk','#c9a56c',.9,var=.06),.0); box('mark2',(.72,.62,.008),(a,3.60,.005),fl[1],.0)
    plate(2.66,1.24,M)
    # shelf with cartons on the left wall, plants, wall clock
    for y in(.55,2.0): box('sb',(.30,.05,.05),(.16,y,1.52),Wz,.01)
    box('sh',(.36,1.9,.05),(.19,1.27,1.57),W,.012)
    for y,w,h,m in((.62,.42,.28,M['card']),(1.12,.34,.22,M['rose']),(1.62,.44,.32,M['card'])): box('ct',(.28,w,h),(.20,y,1.595+h/2),m,.012,rot=(0,0,random.uniform(-4,4))); box('ctl',(.004,w*.45,h*.4),(.345,y,1.6+h/2),paper,0)
    got('furniture-kit__pottedPlant' if os.path.exists(f'{HERE}/dl/q/furniture-kit__pottedPlant.glb') else 'furniture-kit__plantSmall1',(.45,.25,0),30,5.6,lambda n,c: M['leaf'] if c[1]>c[0] else orange)
    box('po',(.02,.62,.80),(.012,2.95,2.15),paper,0); text('pot','bip',.30,(.026,2.95,2.32),orange,(90,0,90),HAND); text('pot2','öğreniyorum',.115,(.026,2.95,1.98),ink,(90,0,90),HAND)
    # open crate of cables on the floor
    box('cr',(.62,.46,.05),(1.75,3.55,.03),W,.008)
    for a in(-.22,.22): box('crs',(.62,.03,.26),(1.75,3.55+a,.16),W,.008); 
    for a in(-.30,.30): box('crs',(.03,.46,.26),(1.75+a,3.55,.16),W,.008)
    for q,(m,r) in enumerate(((orange,.17),(M['net'],.13),(M['must'],.15))): tube('coil',[(1.75-.14+q*.14+r*math.cos(t*.7),3.55+r*math.sin(t*.7),.12+q*.05+.004*t) for t in range(24)],.018,m)
def build_hall():
    M=lmats(); W,Wz=M['W'],M['Wz']; cream,orange,dark,paper,ink=[M[k] for k in('cream','orange','dark','paper','ink')]
    fl=[wood(f'hf{i}',a,b,'y') for i,(a,b) in enumerate((('#8a6044','#66442f'),('#93684a','#6d4a34')))]
    shell_room(M,mat('hwall','#b88a6c',.92,var=.07,scale=2,bump=.35),mat('hlow','#4f6470',.8,var=.07,scale=2,wear=.45,wear_col='#9fb0b2'),fl)
    brick=mat('hbr','#a8674e',.9,var=.12,scale=3,bump=.3)
    for i in range(70):
        z=.78+.13*random.randint(0,18); x=random.uniform(.2,9.6)
        if all(abs(x-(a+.64))>.45 or z>1.7 for a in HALL_X): box('br',(.30,.03,.10),(x,3.995-.0002*i,z),brick,.01)
    for a in HALL_X: plate(a+.64,1.22,M); box('mark',(.80,.70,.006),(a,3.60,.004),mat('mk','#c9a56c',.9,var=.06),0); box('mark2',(.72,.62,.008),(a,3.60,.005),fl[1],0)
    for x in(1.6,4.3,7.0): cyl('hc',.008,.9,(x,2.0,3.2),dark,0,n=8); lathe('hs',[(.03,.2),(.06,.19),(.09,.12),(.28,-.02),(.30,-.03),(.27,-.03),(.08,.09),(0,.1)],(x,2.0,2.62),orange,n=28)
    # cable ladder under the ceiling
    for y in(3.55,3.85): box('la',(10,.03,.05),(4.8,y,2.75),M['steel'],.006)
    for i in range(24): box('ls',(.03,.30,.03),(.2+i*.42,3.70,2.75),M['steel'],.004)
    for q,m in enumerate((orange,M['net'],M['must'],M['net'])): tube('lc',[(-.1+i*.7,3.62+q*.05+random.uniform(-.015,.015),2.80+random.uniform(0,.02)) for i in range(15)],.022,m)
    kay('rug_rectangle_stripes_A',(4.4,1.0,0),1,1.35,sat=.8,val=.8); kay('couch_pillows',(.65,.55,0),90,1.0,sat=.85,val=.75)
    got('furniture-kit__televisionVintage',(.32,2.45,.62),62,1.6,lambda n,c: W if 'wood' in n else (M['screen'] if sum(c)>1.9 else M['gray'])); box('tvs',(.55,.8,.62),(.30,2.45,.31),M['sage'],.02)
    got('furniture-kit__speaker',(.40,3.45,0),40,2.2,lambda n,c: W if 'wood' in n else dark)
    got('furniture-kit__plantSmall1',(.4,1.75,0),30,5.0,lambda n,c: M['leaf'] if c[1]>c[0] else orange)
    text('ht','büyük salon',.30,(1.9,3.97,2.35),cream,(90,0,0),HAND)
ORGL={'case':(0,0,0),'rack':(2,0,0),'card_base':(4,0,1),'card_shell':(5,0,1),'card_fan':(6,0,1),'brain':(7,0,1),'psu':(8,0,1),'fan_base':(9.5,0,0),'fan_head':(11,0,1),'klima':(12.5,0,1),'plug_power':(14,0,1),'plug_net':(14.6,0,1),'plug_link':(15.2,0,1),'cart':(17,0,0),'port':(18.4,0,1)}
def gear():
    M=lmats(); W,Wz=M['W'],M['Wz']; cream,sage,orange,steel,dark,paper,blue,rose,must,ink,gray=[M[k] for k in('cream','sage','orange','steel','dark','paper','blue','rose','must','ink','gray')]; board=mat('lbd','#55705c',.7,var=.08); plain=mat('lpl','#e9e6df',.6,var=.03,wear=0,bump=.05)
    def grp(n): e=bpy.data.objects.new('D_'+n,None);link(e);return e
    def B(e,n,s,l,m,b=.008,**k): o=ORGL[e.name[2:]]; return box(n,s,(l[0]+o[0],l[1]+o[1],l[2]+o[2]),m,b,parent=e,**k)
    at=lambda e,l:(l[0]+ORGL[e.name[2:]][0],l[1]+ORGL[e.name[2:]][1],l[2]+ORGL[e.name[2:]][2])
    # computer case, open towards the player
    e=grp('case')
    B(e,'c1',(.72,.32,.035),(0,0,.045),cream,.012); B(e,'c2',(.72,.32,.035),(0,0,.665),cream,.012)
    for a in(-1,1): B(e,'c3',(.035,.32,.64),(a*.345,0,.355),cream,.012)
    B(e,'c4',(.68,.02,.62),(0,.145,.355),cream,.004); B(e,'cb',(.62,.012,.56),(0,.130,.355),board,.004)
    for a in(-.27,.27):
        for b in(-.09,.09): cyl('ft',.03,.03,at(e,(a,b,.015)),dark,.005,n=14,parent=e)
    B(e,'s1',(.20,.012,.20),(-.18,.120,.545),dark,.004); B(e,'s1b',(.15,.012,.15),(-.18,.115,.545),must,.002)
    B(e,'s2',(.50,.014,.035),(0,.118,.345),dark,.004); B(e,'s3',(.30,.18,.012),(-.15,.03,.070),dark,.003)
    for i in range(3): B(e,'cap',(.022,.03,.05),(.05+i*.05,.115,.55),(orange,blue,rose)[i],.006)
    for i in range(2): B(e,'ram',(.024,.03,.15),(.21+i*.045,.115,.55),(sage,must)[i],.004)
    for i in range(5): tube('tr',[at(e,(-.28+i*.03,.122,.43)),at(e,(-.28+i*.03,.122,.39-i*.02)),at(e,(.28,.122,.27-i*.018))],.003,must,parent=e)
    B(e,'hd',(.30,.03,.02),(0,0,.693),W,.008); cyl('pb',.018,.01,at(e,(.345,-.163,.60)),orange,.003,rot=(90,0,0),n=14,parent=e)
    # rack
    e=grp('rack')
    for a in(-1,1): B(e,'rs',(.035,.58,1.72),(a*.345,0,.92),sage,.012)
    B(e,'rt',(.76,.64,.05),(0,0,1.80),W,.015); B(e,'rb',(.72,.60,.05),(0,0,.09),Wz,.012); B(e,'rk',(.66,.02,1.66),(0,.28,.92),dark,.004)
    for a in(-.28,.28):
        for b in(-.22,.22): cyl('wh',.045,.04,at(e,(a,b,.045)),dark,.008,rot=(0,90,0),n=16,parent=e)
    B(e,'bu',(.65,.50,.17),(0,0,.205),cream,.012); 
    for i in range(7): B(e,'gr',(.018,.006,.10),(-.25+i*.035,-.252,.205),dark,.002)
    cyl('kn',.028,.02,at(e,(.24,-.26,.205)),orange,.005,rot=(90,0,0),n=16,parent=e); B(e,'lcd',(.16,.006,.07),(.08,-.252,.205),dark,.004)
    for i in range(5): B(e,'sh',(.65,.50,.018),(0,0,.31+i*.335),W,.006)
    for i in range(4): B(e,'sl',(.60,.012,.03),(0,.10,.36+i*.335),steel,.004); B(e,'bk',(.62,.01,.28),(0,.11,.478+i*.335),board,.004)
    B(e,'hp',(.65,.03,.10),(0,-.28,1.715),cream,.008)
    # card: board, shell and one rotor. Faces -y
    e=grp('card_base'); B(e,'pcb',(.46,.018,.17),(0,.03,0),board,.004); B(e,'br',(.018,.07,.20),(-.235,0,.0),steel,.004); B(e,'gd',(.24,.014,.022),(-.02,.03,-.094),must,.002)
    for a in(-.115,.115): cyl('hole',.072,.02,at(e,(a,.012,0)),dark,.002,rot=(90,0,0),n=26,parent=e)
    e=grp('card_shell'); o=ORGL['card_shell']
    bm=bmesh.new(); n=26; ho=[]
    for k,a in enumerate((-.115,.115)):   # front plate with two round holes: ring of quads per half
        c=[]; out=[]
        for i in range(n):
            t=2*math.pi*(i+.5)/n; x,z=math.cos(t),math.sin(t); s=min(.115/max(abs(x),1e-6),.09/max(abs(z),1e-6)); c.append((a+.074*x,.074*z)); out.append((a+s*x,s*z))
        for y in(-.03,):
            I=[bm.verts.new((x,y,z)) for x,z in c]; J=[bm.verts.new((x,y+.0,z)) for x,z in out]; D=[bm.verts.new((x,y+.04,z)) for x,z in c]
            for i in range(n): j=(i+1)%n; bm.faces.new((I[i],J[i],J[j],I[j])); bm.faces.new((D[i],I[i],I[j],D[j]))
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=.0005); finish(bm,'sp',plain,o,parent=e)
    for s,l in(((.47,.055,.012),(0,-.003,.088)),((.47,.055,.012),(0,-.003,-.088)),((.012,.055,.176),(-.231,-.003,0)),((.012,.055,.176),(.231,-.003,0))): B(e,'sr',s,l,plain,.004)
    e=grp('card_fan'); o=ORGL['card_fan']; cyl('hub',.022,.026,o,plain,.005,rot=(90,0,0),n=18,parent=e)
    for i in range(7):
        t=math.radians(i*360/7); b=box('bl',(.045,.005,.026),(o[0]+.043*math.cos(t),0,o[2]+.043*math.sin(t)),plain,.002,parent=e); b.rotation_euler=(Matrix.Rotation(-t,3,'Y')@Matrix.Rotation(math.radians(32),3,'X')).to_euler()
    # brain: a chip with a folded pattern
    e=grp('brain'); B(e,'b1',(.17,.03,.17),(0,.01,0),board,.006); B(e,'b2',(.125,.03,.125),(0,-.012,0),rose,.022,seg=3)
    for a in(-1,1): tube('fo',[at(e,(a*.012,-.028,.045)),at(e,(a*.05,-.028,.035)),at(e,(a*.02,-.028,.012)),at(e,(a*.052,-.028,-.008)),at(e,(a*.02,-.028,-.026)),at(e,(a*.045,-.028,-.045)),at(e,(a*.012,-.028,-.05))],.0045,cream,parent=e)
    for i in range(6):
        for a in(-1,1): B(e,'pi',(.012,.022,.012),(-.0625+i*.025,.008,a*.088),must,.002); B(e,'pi',(.012,.022,.012),(a*.088,.008,-.0625+i*.025),must,.002)
    e=grp('psu'); B(e,'p1',(.29,.17,.16),(0,0,0),orange,.014,seg=3); cyl('pg',.058,.008,at(e,(-.06,-.086,0)),dark,.002,rot=(90,0,0),n=26,parent=e)
    for r in(.022,.040,.057): lathe('pr',[(r,0),(r+.005,0),(r+.005,.006),(r,.006),(r,0)],at(e,(-.06,-.089,0)),steel,n=26,rot=(90,0,0),parent=e)
    B(e,'pl',(.09,.004,.09),(.075,-.086,0),paper,0); bm=bmesh.new(); vs=[bm.verts.new((x*.9,0,z*.9)) for x,z in((.008,.04),(-.024,-.006),(-.003,-.004),(-.010,-.04),(.024,.008),(.004,.006))]; bm.faces.new(vs); finish(bm,'zap',ink,at(e,(.075,-.0895,0)),parent=e)
    # floor fan, repainted hub and ring
    e=grp('fan_base'); lathe('fb',[(0,0),(.17,0),(.18,.02),(.15,.04),(.03,.055),(0,.055)],at(e,(0,0,0)),cream,n=30,parent=e); cyl('fp',.018,.80,at(e,(0,0,.45)),steel,.004,n=14,parent=e); cyl('fm',.055,.12,at(e,(0,.03,.90)),orange,.012,rot=(90,0,0),n=20,parent=e)
    tube('ring',[at(e,(.235*math.cos(t*math.pi/12),-.07,.90+.235*math.sin(t*math.pi/12))) for t in range(24)],.011,cream,parent=e,cyclic=True); tube('ring2',[at(e,(.235*math.cos(t*math.pi/12),.0,.90+.235*math.sin(t*math.pi/12))) for t in range(24)],.009,cream,parent=e,cyclic=True)
    for i in range(12): t=i*math.pi/6; tube('sp',[at(e,(.03*math.cos(t),-.085,.90+.03*math.sin(t))),at(e,(.15*math.cos(t),-.095,.90+.15*math.sin(t))),at(e,(.235*math.cos(t),-.07,.90+.235*math.sin(t)))],.003,steel,parent=e,res=1)
    e=grp('fan_head'); o=ORGL['fan_head']; cyl('hh',.045,.05,o,orange,.01,rot=(90,0,0),n=20,parent=e)
    for i in range(4):
        t=math.radians(i*90); b=ball('bd',1,(o[0]+.12*math.cos(t),0,o[2]+.12*math.sin(t)),rose,scale=(.095,.006,.06),n=16,parent=e); b.rotation_euler=(Matrix.Rotation(-t,3,'Y')@Matrix.Rotation(math.radians(24),3,'X')).to_euler()
    # wall cooler (Quaternius AC without its pipes would be too industrial; keep it cream)
    e=grp('klima'); o=ORGL['klima']; got('cyberpunkgamekit__AC',(o[0],o[1]+.10,o[2]-.30),0,.95,lambda n,c: orange if c[0]>c[2]*2.2 else (dark if sum(c)<.12 else (cream if sum(c)>.55 else gray)),parent=e)
    # plugs point to +y, origin at the tip that touches the socket
    for n,m in(('plug_power',orange),('plug_net',M['net']),('plug_link',must)):
        e=grp(n)
        if n=='plug_power':
            lathe('pp',[(0,0),(.050,0),(.054,.012),(.050,.07),(.026,.10),(.018,.13),(0,.13)],at(e,(0,-.0,0)),m,n=22,rot=(90,0,0),parent=e)
            for a in(-.018,.018): cyl('pn',.007,.04,at(e,(a,.018,0)),steel,.002,rot=(90,0,0),n=10,parent=e)
        else: B(e,'pb',(.085,.09,.07),(0,-.045,0),m,.014,seg=3); B(e,'pt',(.05,.03,.034),(0,.01,0),steel if n=='plug_net' else cream,.003); B(e,'pk',(.034,.05,.016),(0,-.04,.040),cream,.006); cyl('pc',.02,.05,at(e,(0,-.11,0)),m,.006,rot=(90,0,0),n=14,parent=e)
    e=grp('port'); B(e,'po',(.075,.03,.06),(0,.012,0),must,.008); B(e,'poh',(.045,.006,.03),(0,-.004,0),dark,.002)
    e=grp('cart')
    for z in(.18,.60): B(e,'ct',(1.10,.44,.035),(0,0,z),W,.012)
    for s,l in(((1.10,.03,.09),(0,-.21,.645)),((1.10,.03,.09),(0,.21,.645)),((.03,.44,.09),(-.54,0,.645)),((.03,.44,.09),(.54,0,.645))): B(e,'cr',s,l,sage,.008)
    for a in(-.49,.49):
        for b in(-.17,.17): B(e,'cl',(.04,.04,.50),(a,b,.38),Wz,.008); cyl('cw',.05,.035,at(e,(a,b,.065)),dark,.008,rot=(90,0,0),n=16,parent=e)
    B(e,'cx',(.40,.30,.20),(-.2,0,.30),M['card'],.01,rot=(0,0,5)); B(e,'cy',(.28,.26,.15),(.25,0,.275),rose,.01,rot=(0,0,-6))
def lab_lights(): world((1,.86,.72),.42); light('l','POINT',95,(5.0,1.2,3.0),.25,(1,.80,.56)); light('d','AREA',26,(1.4,2.5,2.7),.7,(1,.78,.52),(1.4,3.5,.8)); light('w','AREA',26,(1.0,3.8,2.2),1.1,(.62,.76,1),(1.6,1.0,.2)); light('f','AREA',70,(6.8,-4.2,4.6),3.0,(1,.9,.78),(4.2,3,.6))
def hall_lights():
    world((1,.84,.72),.34); light('f','AREA',70,(6.8,-4.2,4.6),3.0,(1,.88,.76),(4.2,3,.6))
    for x in(1.6,4.3,7.0): light('l','POINT',52,(x,2.0,2.45),.12,(1,.76,.48))
def gear_lights():
    world((1,.93,.85),.62)
    for x in range(-1,20,3): light('k','AREA',60,(x+.8,-3.0,3.6),1.6,(1,.86,.68),(x,0,.6))
