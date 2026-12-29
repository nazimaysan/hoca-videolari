from lib import *
HAND=os.path.abspath('fonts/patrick-hand-400.ttf')
def build_gpu():
    """Toy GPU. Origin = centre of the PCB underside. Returns {part: root empty}."""
    pcb=mat('pcb','#3f5a48',.55,var=.10,wear=.5,wear_col='#a9b48c',bump=.05)
    trace=mat('trace','#587a5f',.5,var=.05,bump=0)
    gold=mat('gold','#d8a446',.35,.75,var=.15)
    steel=mat('steel','#b9b4a8',.42,.8,var=.2,scale=14,stretch=(.4,6,6),wear=.4)
    dark=mat('darkplastic','#38342f',.55,var=.12,wear=.45,wear_col='#8a8072')
    alu=mat('alu','#cfc8ba',.4,.55,var=.12,wear=.2)
    shell=mat('shell','#e9dcc3',.58,var=.05,wear=.35,wear_col='#fff6e2',bump=.06)
    fan=mat('fan','#d9793a',.5,var=.07,wear=.4,wear_col='#f3b98a',bump=.05)
    paper=mat('paper','#f6edd6',.9,var=.04,scale=20)
    ink=mat('ink','#3c332b',.9,bump=0)
    R={}
    def root(n,loc=(0,0,0)):
        e=bpy.data.objects.new('G_'+n,None);link(e);e.location=loc;R[n]=e;return e
    # --- board
    r=root('pcb')
    box('pcb_board',(1.24,.56,.034),(0,0,.017),pcb,.014,parent=r)
    for i in range(16): box('finger',(.02,.05,.008),(-.36+i*.027+(.03 if i>4 else 0),-.292,.02),gold,.003,parent=r)
    box('tongue',(.50,.07,.03),(-.14,-.30,.015),pcb,.008,parent=r)
    for y0,x0,x1 in((.21,-.5,-.2),(.235,-.45,-.1),(-.22,-.52,-.25),(-.2,.25,.5),(.22,.2,.36),(.0,.32,.5),(.03,.32,.45)):
        box('tr',(x1-x0,.009,.004),((x0+x1)/2,y0,.035),trace,.001,parent=r)
        cyl('via',.012,.005,(x1,y0,.035),gold,.001,n=10,parent=r)
    for x,y in((-.56,.22),(-.56,-.22),(.56,.22),(.56,-.22)): cyl('hole',.026,.006,(x,y,.036),gold,.002,n=14,parent=r)
    for x in(.42,.49,.56): cyl('cap',.03,.07,(x,-.10,.07),alu,.008,n=12,parent=r); cyl('capb',.031,.02,(x,-.10,.045),dark,.004,n=12,parent=r)
    for x in(.40,.48,.56): box('choke',(.062,.062,.045),(x,.10,.056),dark,.01,rot=(0,0,random.uniform(-4,4)),parent=r)
    box('power',(.17,.09,.08),(.47,.225,.07),dark,.012,parent=r)
    for i in range(4): box('pin',(.024,.05,.02),(.41+i*.04,.26,.09),mat('hole','#1d1a18',.8),.003,parent=r)
    box('socket',(.30,.30,.018),(0,0,.043),dark,.008,rot=(0,0,0),parent=r)
    # bracket
    box('bracket',(.022,.62,.36),(-.635,0,.15),steel,.006,parent=r)
    box('bracket2',(.06,.62,.02),(-.655,0,.325),steel,.006,parent=r)
    for y in(-.18,0,.18): box('port',(.03,.12,.06),(-.645,y,.10),mat('hole','#1d1a18',.8),.006,parent=r)
    # --- chip, a little face on it
    r=root('chip',(0,0,.052))
    box('substrate',(.25,.25,.022),(0,0,.011),mat('subs','#4d6b57',.5,var=.08,wear=.4,wear_col='#b7c39b'),.008,parent=r)
    box('lid',(.17,.17,.03),(0,0,.034),steel,.014,seg=3,parent=r)
    for x in(-.035,.035): ball('eye',.012,(x,.012,.05),ink,(1,1.3,.35),n=10,parent=r)
    tube('smile',[(-.026,-.018,.05),(-.012,-.036,.05),(.012,-.036,.05),(.026,-.018,.05)],.0045,ink,parent=r)
    for x in(-.058,.058): ball('cheek',.011,(x,-.012,.0495),fan,(1.2,1,.15),n=10,parent=r)
    for i in range(6):
        for s in(-1,1): box('smd',(.014,.009,.008),(-.085+i*.034,s*.108,.025),paper,.002,parent=r)
    # --- memory
    r=root('memory',(0,0,.034))
    for k,(x,y,a) in enumerate(((-.24,.10,2),(-.24,-.10,-3),(.24,.10,-2),(.24,-.10,2),(-.08,.215,1),(.08,.215,-1))):
        m=root('mem%d'%k,(x,y,0)); m.parent=r
        box('ram',(.11,.11 if k<4 else .085,.034),(0,0,.017),dark,.009,rot=(0,0,a),parent=m)
        box('ramlabel',(.07,.022,.002),(0,.012,.0345),paper,.0008,rot=(0,0,a),parent=m)
        cyl('dot',.007,.003,(-.036,-.034,.034),fan,.0008,n=10,parent=m)
    # --- cooler
    r=root('cooler',(0,0,.10))
    box('base',(1.0,.44,.03),(0,0,.015),alu,.006,parent=r)
    for i in range(25): box('fin',(.012,.46,.11),(-.504+i*.042,0,.083),alu,.0025,rot=(0,random.uniform(-1.2,1.2),0),seg=1,parent=r)
    cop=mat('copper','#c0713f',.35,.8,var=.15)
    for y in(-.12,0,.12): tube('pipe',[(-.52,y,.07),(-.2,y,.07),(.2,y,.07),(.52,y,.07),(.575,y,.075),(.575,y,.12),(.50,y,.13)],.02,cop,parent=r)
    # --- shroud with two round openings
    r=root('shroud',(0,0,.235))
    bm=bmesh.new(); bmesh.ops.create_cube(bm,size=1)
    for v in bm.verts:
        v.co=Vector((v.co.x*1.22,v.co.y*.58,v.co.z*.15))
        if v.co.z>0: v.co.x*=.955; v.co.y*=.93
    s=finish(bm,'shroud_body',shell,(0,0,.035),bevel=.045,seg=4,parent=r)
    for x in(-.29,.29):
        c=cyl('cut',.225,.5,(x,0,.0),shell,0,n=40); c.parent=r; c.hide_render=True; c.display_type='WIRE'
        b=s.modifiers.new('bo','BOOLEAN'); b.object=c; b.operation='DIFFERENCE'; b.solver='EXACT'
    # order: cut first, then round every edge incl. the hole lip
    s.modifiers.move(0,2); s.modifiers['b'].segments=3; s.modifiers['b'].width=.02
    for x in(-.29,.29):
        lathe('ring',[(.222,.0),(.222,.112),(.232,.121),(.243,.112),(.243,.10)],(x,0,.0),fan,n=40,parent=r)
        for a in(45,165,285):
            box('strut',(.23,.018,.014),(x+.11*math.cos(math.radians(a)),.11*math.sin(math.radians(a)),-.01),dark,.003,rot=(0,0,a),parent=r)
    for x,y in((-.55,.22),(-.55,-.22),(.55,.22),(.55,-.22),(0,.235)):
        cyl('screw',.02,.012,(x,y,.111),steel,.004,n=12,parent=r); box('slot',(.028,.006,.004),(x,y,.1175),mat('hole','#1d1a18',.8),.0005,rot=(0,0,random.uniform(0,180)),parent=r)
    # hand written tape label
    box('tape',(.13,.20,.003),(0,-.10,.1115),paper,.001,rot=(0,0,5),parent=r)
    # the name itself is a Label3D in Godot
    # --- three fan styles, origin at the hub; Godot places two copies
    def blade(r,rows,ang,th=.011):
        bm=bmesh.new(); V=[[bm.verts.new(p) for p in row] for row in rows]
        for A,B in zip(V,V[1:]):
            for q in range(len(A)-1): bm.faces.new((A[q],B[q],B[q+1],A[q+1]))
        o=finish(bm,'blade',fan,(0,0,0),(0,0,ang),parent=r); sd=o.modifiers.new('s','SOLIDIFY'); sd.thickness=th; bb=o.modifiers.new('b','BEVEL'); bb.width=.004; bb.segments=2
    for k,st in enumerate('abc'):
        r=root('fan_'+st,(3+k,0,0))
        lathe('hub',[(0,.055),(.035,.054),(.058,.045),(.066,.028),(.066,0),(0,0)],(0,0,0),fan,n=24,parent=r)
        cyl('cap2',.032,.006,(0,0,.056),shell,.002,n=20,parent=r)
        n={'a':7,'b':5,'c':11}[st]
        for i in range(n):
            rows=[]
            for t in range(7):
                f=t/6; row=[]
                if st=='a': rad=.05+f*.155; w=(.62-.12*f)*(1 if t<6 else .72)*(1.2-.35*f); sw=f*.42
                elif st=='b': rad=.045+f*.16; w=(.16+.105*math.sin(math.pi*min(1,.12+f*.80))-.10*max(0,f-.75)*4*.9)*.80/rad; sw=0
                else: rad=.05+f*.150; w=.030/rad; sw=f*.30
                for q in range(5):
                    a=(q/4-.5)*w+sw; z=.034-(q/4)*(.034 if st!='b' else .020)+.006*f
                    row.append((rad*math.cos(a),rad*math.sin(a),z))
                rows.append(row)
            blade(r,rows,i*360/n)
        if st=='c': lathe('rim',[(.196,.004),(.206,.004),(.206,.036),(.196,.036),(.196,.004)],(0,0,0),fan,n=40,parent=r)
    # --- parts tray
    r=root('tray',(0,3,0)); tw=wood('traywood','#a9764b','#7c5133','x',3,.4); felt=mat('felt','#d9c7a2',.95,var=.06,scale=26,bump=.3)
    box('tb',(1.40,.52,.02),(0,0,.01),felt,.004,parent=r)
    for s in(-1,1): box('ts',(1.44,.026,.062),(0,s*.262,.031),tw,.008,parent=r); box('te',(.026,.50,.074),(s*.707,0,.037),tw,.010,parent=r)
    return R
