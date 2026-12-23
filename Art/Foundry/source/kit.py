"""Foundry stock, transfer, crew and floor dressing. Original stylised work studies."""
from mesh import *
names={'pallet':'Four-way timber pallet','tote':'Returnable parts tote','crate':'Banded transit crate','carton':'Sealed carton','drum':'Bung-top drum','reel':'Spool of cable','cage':'Roll cage','bin':'Open pick bin','tray':'Two-unit process traveller','rackload':'Palletised cartons','coil':'Steel coil and cradle','roller':'Powered roller transfer · 2 m','belt':'Belt module · 2 m','gate':'Stop and sensor gate','pillar':'Bollard','barrier':'Twin rail barrier · 2 m','cabinet':'Emergency cabinet','board':'Shift board','locker':'Tool chest','sign':'Area identification post','pot':'Plant pot','clock':'Wall clock','light':'Stack lamp','fan':'Portable extractor'}
for name in ['concrete','epoxy','cleanroom','office','grate','tile','plywood','asphalt','worn','rubber','tactile','crossing','pedestrian','apron','parking']:
    names['floor_'+name]=name.title()+' · 2 m floor tile'

def oval(g,center,sz,c,part):
    points=[];normals=[];indices=[]
    n=16;m=10
    for z in range(m+1):
        t=(z/m-.5)*pi
        for j in range(n):
            s=j*pi*2/n
            p=np.array([cos(s)*cos(t),sin(s)*cos(t),sin(t)])
            points.append(center+p*sz);normals.append(unit(p/sz))
            if z<m:
                a=z*n+j;b=z*n+(j+1)%n
                if z>0:indices.extend([a,b,a+n])
                if z<m-1:indices.extend([b,b+n,a+n])
    g.put(np.array(points),np.array(normals),np.array(indices),c,part)

def crew(g,row):
    i=row['index'];coat=row['colour'];skin=['B8794E','774C36','DEA67D','975E42','DB9A72','925637'][i]
    hair=['382A25','271F1B','724832','272E32','6F7170','38251A'][i]
    hat=['yellow','teal',None,'orange','ivory',None][i]
    B,C,R=g.box,g.cyl,g.rod
    g.pivots['Body']=(0,0,.97)
    def head(x,y,z,r,d,h,c):oval(g,(x,y,z),(r,d,h),c,'Head')
    g.pivots['Head']=(0,0,1.47)
    C(0,0,1.45,.074,.17,skin)
    head(0,0,1.625,.143,.135,.177,skin)
    head(0,.022,1.698,.15,.133,.128,hair)
    if i in [1,5]:head(0,.13,1.65,.087,.10,.095,hair)
    for j in [-1,1]:
        head(j*.138,0,1.609,.023,.034,.038,skin)
        head(j*.056,-.124,1.618,.012,.009,.016,'ink')
        B(j*.056,-.122,1.647,.042,.008,.009,hair,.003,'Head')
        if i in [0,2,4]:
            B(j*.064,-.141,1.619,.097,.008,.051,'glass',.004,'Head')
            B(j*.097,-.147,1.628,.017,.005,.006,'silver',.002,'Head')
            B(j*.123,-.066,1.62,.012,.145,.012,'ink',.003,'Head')
    if i in [0,2,4]:B(0,-.14,1.632,.057,.012,.012,'ink',.003,'Head')
    head(0,-.136,1.593,.017,.017,.021,skin)
    B(0,-.13,1.556,.049,.006,.008,'693827',.002,'Head')
    if hat:
        head(0,0,1.747,.164,.154,.11,hat)
        C(0,-.029,1.725,.175,.018,hat,'z',24,'Head')
        B(0,0,1.843,.044,.159,.023,hat,.01,'Head')
        B(0,-.151,1.759,.053,.01,.02,'paper',.003,'Head')
    B(0,0,1.198,.388,.244,.488,coat,.079)
    B(0,0,.945,.345,.22,.13,'dark',.032)
    B(0,0,.996,.376,.245,.041,'black')
    B(0,-.127,1,.066,.014,.037,'silver')
    C(0,0,1.42,.115,.048,'553968' if i==2 else 'dark')
    B(0,-.125,1.205,.011,.009,.37,'ink')
    B(-.093,-.131,1.302,.095,.015,.068,'ivory')
    B(-.093,-.141,1.32,.086,.006,.013,'teal')
    B(-.114,-.141,1.29,.025,.006,.022,'steel')
    if i==5:
        for j in [-1,1]:R((j*.098,-.10,1.411),(0,-.16,1.207),.007,'teal')
        B(0,-.158,1.17,.08,.012,.09,'paper')
    if i==4:
        for j in [-1,1]:
            B(j*.209,0,.955,.092,.14,.126,'wood',.014)
            C(j*.221,-.012,1.033,.018,.145,'silver')
    if i in [0,3,4]:
        for z in [1.079,1.149]:
            for side in [-1,1]:
                B(0,side*.123,z,.269,.006,.031,'paper',.002)
                B(side*.194,0,z,.006,.121,.031,'paper',.002)
                for other in [-1,1]:
                    R((side*.134,other*.123,z),(side*.194,other*.060,z),.014,'paper')
    for j,s in [(-1,'L'),(1,'R')]:
        arm='Arm'+s;fore='Forearm'+s;leg='Leg'+s;shin='Shin'+s
        g.pivots.update({arm:(j*.238,0,1.35),fore:(j*.263,0,1.07),leg:(j*.096,0,.92),shin:(j*.096,0,.531)})
        g.parents[fore]=arm;g.parents[shin]=leg
        oval(g,(j*.223,0,1.346),(.093,.105,.087),coat,arm)
        R((j*.233,0,1.35),(j*.263,0,1.07),.074,coat,arm)
        C(j*.263,0,1.104,.075,.026,'dark','z',16,arm)
        oval(g,(j*.263,0,1.07),(.067,.067,.065),skin,fore)
        R((j*.263,0,1.07),(j*.263,-.052,.83),.058,coat if i in [2,4] else skin,fore)
        C(j*.263,-.047,.855,.059,.029,'rubber','z',16,fore)
        oval(g,(j*.263,-.068,.779),(.056,.066,.086),'dark' if i in [0,3,4] else skin,fore)
        B(j*.096,0,.737,.159,.191,.419,'dark',.038,leg)
        B(j*.096,-.085,.666,.118,.034,.128,'ink',.011,leg)
        B(j*.096,0,.342,.143,.164,.425,'dark',.029,shin)
        if i in [0,3,4]:B(j*.096,0,.246,.147,.17,.034,'steel',.012,shin)
        B(j*.096,-.04,.101,.162,.269,.144,'rubber',.034,shin)
        B(j*.096,-.041,.023,.172,.277,.046,'black',.009,shin)
        B(j*.096,-.132,.091,.165,.094,.091,'ink',.021,shin)
    # Rigid joint studies. X-axis rotations use right-handed author coordinates.
    for clip in ['Walk','Carry','Reach','Look']:
        curves={};t=[0,.25,.5,.75,1] if clip in ['Walk','Carry'] else [0,.50,1,1.5,2]
        for j,s in [(-1,'L'),(1,'R')]:
            stride=[-.38*j,0,.38*j,0,-.38*j] if clip in ['Walk','Carry'] else [0]*5
            curves['Leg'+s]=(t,[1,0,0],stride)
            curves['Shin'+s]=(t,[1,0,0],[.04,.42 if j>0 else .07,.04,.42 if j<0 else .07,.04] if clip in ['Walk','Carry'] else [0]*5)
            curves['Arm'+s]=(t,[1,0,0],[-.74*x for x in stride] if clip=='Walk' else [-.45]*5 if clip=='Carry' else [0,-.45,-1.12,-.45,0] if clip=='Reach' else [0]*5)
            curves['Forearm'+s]=(t,[1,0,0],[-.97]*5 if clip=='Carry' else [-.08,-.72,-.27,-.72,-.08] if clip=='Reach' else [-.08]*5)
        curves['Head']=(t,[0,0,1],[0,.48,0,-.48,0] if clip=='Look' else [0]*5)
        g.clips[clip]=curves

def build(g,row):
    if row['id'].startswith('crew_'):return crew(g,row)
    k=row['id'][4:];B,C,R=g.box,g.cyl,g.rod
    if k.startswith('floor_'):
        kind=k[6:]
        colors=dict(concrete='979C98',epoxy='698881',cleanroom='C4DAD8',office='6F7D85',grate='343D43',tile='B1AAA0',plywood='BE925B',asphalt='535960',worn='938F85',rubber='38474B',tactile='E7AE40',crossing='676F70',pedestrian='438781',apron='999F9C',parking='54595E')
        B(0,0,-.041,2,2,.08,colors[kind],.005)
        if kind in ['crossing','pedestrian','parking','apron']:
            for j in [-1,1]:B(j*.85,0,.001,.062,2,.004,'yellow' if kind=='apron' else 'paper')
            if kind=='crossing':
                for j in range(5):B(0,(j-2)*.4,.001,1.5,.217,.004,'ivory')
            if kind=='pedestrian':B(0,0,.001,.032,.58,.004,'paper')
            if kind=='apron':
                for i in range(9):R((-.75+i*.17,-.88,.004),(-.62+i*.17,-.74,.004),.025,'yellow')
        if kind in ['cleanroom','tile','office','plywood','grate','rubber']:
            count={'grate':42,'plywood':10,'rubber':30}.get(kind,4)
            for j in range(count):
                B((j+.5)*2/count-1,0,.002,.016 if kind=='grate' else .006,2,.006,'steel' if kind=='grate' else 'ink')
                if kind in ['tile','cleanroom','office','grate']:B(0,(j+.5)*2/count-1,.002,2,.007,.005,'steel')
        if kind=='tactile':
            for i in range(12):
                for j in range(12):C((i-5.5)*.16,(j-5.5)*.16,.005,.034,.012,'yellow',n=10)
        if kind=='worn':
            for j in range(19):B(.64*sin(j*4.2),.89*cos(j*2.6),0,.012,.08+.11*(j%4),.002,'747771')
        return
    if k in ('pallet','rackload','coil'):
        for j in [-1,0,1]:
            B(j*.51,0,.012,.14,1,.024,'AA7446')
            for h in [-1,0,1]:B(j*.51,h*.414,.062,.134,.135,.077,'BD8654')
            B(0,j*.417,.11,1.2,.142,.023,'wood')
        for i in range(8):
            B((i-3.5)*.15,0,.132,.135,1,.023,'D3A66D')
            if k=='pallet':
                for j in [-1,0,1]:C((i-3.5)*.15,.417*j,.144,.005,.003,'steel',n=8)
        if k=='rackload':
            for j in range(3):
                for x in [-.39,0,.39]:
                    for y in [-.24,.24]:
                        z=.311+j*.34
                        B(x,y,z,.38,.47,.333,'C4935D')
                        B(x,y,z+.166,.046,.469,.006,'D9BB85')
                        B(x,y-.236,z,.129,.005,.085,'paper')
            for x in [-.39,.39]:B(x,0,.661,.026,.962,1.04,'teal')
        if k=='coil':
            for j in [-1,1]:B(0,.34*j,.22,.97,.112,.15,'wood')
            C(0,0,.576,.418,.9,'steel','x',48,inner=.196)
            for x in [-.31,.31]:C(x,0,.576,.425,.031,'ink','x',48,inner=.414)
        return
    if k in ('crate','carton','tray','tote','bin'):
        if k in ['crate','carton']:
            w,d,h=(1.1,.9,.8) if k=='crate' else (.54,.36,.32)
            B(0,0,h/2,w,d,h,'B7834C')
            for j in [-1,1]:
                if k=='crate':
                    for x in [-.51,.51]:B(x,j*.454,.4,.088,.051,.8,'D7A574')
                    for z in [.056,.744]:B(0,j*.463,z,1.1,.047,.093,'D7A574')
                    for z in [.2,.3,.4,.5,.6]:B(0,.451*j,z,1.04,.006,.006,'wood')
                B(j*w*.32,0,h*.5+.005,.023,d+.016,h+.010,'teal' if k=='crate' else 'D3AE77')
            B(0,-d/2-.004,h*.55,w*.32,.007,h*.27,'paper')
            for j in range(13):B((j-6)*w*.012,-d/2-.009,h*.55,w*.005,.004,h*.129,'ink',0)
        else:
            h={'bin':.14,'tray':.065,'tote':.288}[k];c={'tray':'teal','bin':'yellow','tote':'blue'}[k]
            B(0,0,.012,.6,.4,.024,c)
            for j in [-1,1]:
                B(.288*j,0,h/2,.024,.4,h,c)
                if j==1 or k!='bin':B(0,j*.19,h/2,.56,.02,h,c)
                B(.29*j,0,h,.036,.412,.016,c)
                if k!='bin':B(0,.195*j,h,.60,.024,.016,c)
            if k=='tray':
                for x in [-.147,.147]:
                    C(x,0,.073,.113,.097,'steel',inner=.047)
                    C(x,0,.131,.079,.018,'silver',inner=.047)
            if k=='tote':
                for i in range(9):B((i-4)*.064,-.20,h*.47,.012,.019,h*.81,c)
                B(0,-.216,h*.52,.165,.009,.085,'paper')
        return
    if k in ['belt','roller','gate']:
        for j in [-1,1]:
            B(0,.364*j,.67,2,.056,.153,'teal')
            for x in [-.76,.76]:
                B(x,.33*j,.342,.069,.069,.657,'steel')
                B(x,.33*j,.025,.14,.13,.05,'rubber')
            for m in range(12):C((m-5.5)*.165,.396*j,.685,.017,.012,'silver','y',8)
        if k=='belt':B(0,0,.709,1.97,.654,.097,'rubber')
        else:
            for j in range(12):C((j-5.5)*.165,0,.692,.072,.691,'silver','y',16,'Rollers')
        if k=='gate':
            for j in [-1,1]:
                B(0,j*.358,1.013,.062,.061,.60,'yellow')
                B(0,j*.312,.91,.098,.051,.056,'ink')
            B(0,0,1.328,.089,.771,.069,'yellow')
            B(0,0,.825,.035,.634,.098,'orange',part='Stop')
        return
    if k=='drum':
        C(0,0,.443,.286,.886,'teal',n=36)
        for z in [.018,.276,.594,.877]:C(0,0,z,.298,.026,'dark',n=36)
        C(0,0,.89,.278,.01,'teal',n=36);C(.183,0,.903,.036,.027,'steel',n=8)
        B(0,-.283,.448,.17,.013,.134,'paper')
    elif k=='reel':
        for x in [-.25,.25]:C(x,0,.4,.40,.045,'wood','x',32,inner=.067)
        for j in range(15):C((j-7)*.03,0,.4,.32,.028,'rubber','x',28,inner=.068)
    elif k=='cage':
        B(0,0,.155,.85,.674,.07,'steel')
        for x in [-.37,.37]:
            for y in [-.29,.29]:C(x,y,.071,.07,.06,'rubber','x')
            for j in range(9):B(x,(j-4)*.076,.81,.018,.018,1.28,'steel')
            for z in [.195,.65,1.1,1.44]:B(x,0,z,.027,.632,.026,'steel')
        for j in range(12):B((j-5.5)*.067,.30,.81,.018,.018,1.28,'steel')
        for z in [.21,.65,1.1,1.44]:B(0,.30,z,.764,.027,.025,'steel')
    elif k in ['barrier','pillar','sign','light','board']:
        for x in ([-.89,.89] if k in ['barrier','board'] else [0]):
            h={'barrier':1,'pillar':.97,'sign':1.82,'board':1.91,'light':.36}[k]
            C(x,0,h*.5,.054,h,'yellow' if k in ['barrier','pillar'] else 'steel')
            C(x,0,.025,.121,.05,'dark')
            if k=='pillar':
                for z in [.59,.79]:C(x,0,z,.056,.071,'ink')
        if k=='sign':
            B(0,0,1.73,.614,.056,.32,'teal');B(0,-.03,1.73,.48,.006,.036,'paper')
        if k=='board':
            B(0,0,1.44,1.92,.067,.98,'ink')
            B(0,-.039,1.44,1.82,.015,.887,'ivory')
            for i in range(6):
                B((i-2.5)*.30,-.052,1.8,.266,.02,.09,'teal')
                for j in range((i*5)%4+1):B((i-2.5)*.30,-.057,1.65-j*.166,.19,.02,.138,'paper' if j%2 else 'yellow')
        if k=='light':
            for j,c in enumerate(['green','yellow','red']):C(0,0,.42+.093*j,.075,.087,c,part='Lens'+str(j))
        if k=='barrier':
            for z in [.51,.942]:C(0,0,z,.037,1.8,'yellow','x')
    elif k in ['cabinet','locker']:
        B(0,0,.45,.78,.4,.9,'red' if k=='cabinet' else 'blue')
        if k=='cabinet':
            B(0,-.211,.53,.408,.024,.114,'white');B(0,-.212,.53,.114,.026,.408,'white')
        else:
            for j in range(6):
                B(0,-.2,.109+j*.134,.705,.035,.123,'dark')
                B(0,-.228,.134+j*.134,.55,.028,.026,'silver')
    elif k=='pot':
        C(0,0,.14,.16,.28,'wood');C(0,0,.28,.148,.01,'dark')
        for i in range(13):
            a=i*2.4
            R((0,0,.25),(.25*cos(a),.25*sin(a),.72+.16*cos(i)),.026,'3D7655')
    elif k=='fan':
        B(0,0,.03,.6,.38,.06,'dark')
        C(0,0,.296,.041,.54,'steel')
        C(0,0,.64,.34,.13,'teal','y',36,inner=.315)
        C(0,0,.64,.08,.16,'dark','y',24,'Rotor')
        for j in range(6):
            a=j*pi/3
            R((0,0,.64),(.266*cos(a),0,.64+.266*sin(a)),.048,'steel','Rotor')
        for j in range(6):C(0,-.071,.64,.075+.05*j,.012,'dark','y',32,inner=.067+.05*j)
        g.pivots['Rotor']=(0,0,.64)
        g.clips['Spin']={'Rotor':([0,.125,.25,.375,.5],[0,1,0],[0,pi/2,pi,pi*1.5,pi*2])}
    else:
        C(0,0,.245,.245,.065,'dark','y',48);C(0,-.034,.245,.218,.008,'paper','y',48)
        for j in range(12):C(.18*cos(j*pi/6),-.04,.245+.18*sin(j*pi/6),.009,.004,'ink','y')
        R((0,-.043,.245),(.097,-.043,.324),.009,'ink');R((0,-.044,.245),(-.145,-.044,.303),.009,'orange')
