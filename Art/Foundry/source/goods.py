"""64 storyboard parts. The catalogue supplies a length and mass, not manufacturing drawings."""
from math import pi,cos,sin
def build(g,row):
    kind,number=row['id'].split('-');i=int(number);L=row['cm']/100
    def box(x,y,z,w,d,h,c):g.box(L*x,L*y,L*z,L*w,L*d,L*h,c,.007*L)
    def cyl(x,y,z,r,l,c,axis='z',hole=0,n=24):
        g.cyl(L*x,L*y,L*z,L*r,L*l,c,axis,n,inner=hole*L)
    def flange(x,z,r,t,coat='steel',bore=.15):
        cyl(x,0,z,r,t,coat,hole=bore)
        for j in range(8):
            a=j*pi/4;u=x+.76*r*cos(a);v=.76*r*sin(a)
            cyl(u,v,z+t/2+.001,.073*r,.004,'ink')
    if kind=='F':
        if i in [5,14,21]:
            r={5:.065,14:.093,21:.155}[i]
            cyl(0,0,r,r,1,'steel','x',r*.8 if i==14 else 0)
            if i==21:
                for x in (-.43,.43):cyl(x,0,r,r,.03,'ink','x')
        elif i in (9,10):
            for j in range(4):
                x=(j-1.5)*.24
                cyl(x,0,.095,.048,.60,'steel','y')
                cyl(x,-.30,.095,.095,.09,'silver','y',n=6 if i==9 else 16)
                if i==9:
                    for k in range(6):cyl(x,.28-.022*k,.095,.053,.009,'dark','y')
                else:cyl(x,-.353,.095,.023,.019,'ink','y')
        elif i==11:
            for j in range(19):cyl((j-9)*.054,0,.005,.005,.62,'steel','y',n=8)
            for j in range(12):cyl(0,(j-5.5)*.055,.014,.005,.99,'silver','x',n=8)
        elif i==15:flange(0,.055,.5,.11,bore=.23)
        elif i==7:
            g.rod((-.47*L,-.3*L,.02*L),(.47*L,.3*L,.02*L),.018*L,'steel')
            for j in range(22):box((j-21)*.0215,(j-10.5)*.028,.018,(22-j)*.043,.028,.036,'steel')
        else:
            d={1:.62,2:.12,3:.14,4:.55,6:.38,8:.53,12:.56,13:.095,16:.66,17:.19,18:.15,19:.14,20:.49,22:.09}[i]
            t=.013 if i not in (6,8,16,17,20) else .051
            coat='rubber' if i==18 else 'silver' if i in (1,13,19) else 'steel'
            box(0,0,t/2,1,d,t,coat)
            if i in (2,3,13,16,17,18,19,20):
                for k in ([1,-1] if i in (3,13,18,19,20) else [1]):
                    box(0,k*(d-t)/2,d*.40+t,1,t,d*.80,coat)
            if i==8:
                for j in (-1,0,1):cyl(j*.36,.27,.076,.076,.23,'silver','x',.039)
            if i in (6,8,16,17,19):
                for x in [-.34,.34]:cyl(x,0,t,.039,.003,'ink')
            if i==12:
                for j in range(8):
                    for k in range(4):
                        x=(j-3.5)*.12;y=(k-1.5)*.12
                        g.rod(((x-.031)*L,(y-.029)*L,t*L),((x+.031)*L,(y+.029)*L,t*L),.01*L,'silver')
    elif kind=='E':
        if i in [4,5,7,21]:
            wires={4:6,5:1,7:5,21:4}[i]
            for j in range(wires):
                y=(j-(wires-1)/2)*.031
                col=['red','blue','yellow','green','dark','orange'][j]
                if i==5:col='rubber'
                for k in range(12):
                    def v(n):return ((n/12-.5)*.82*L,(y+.063*sin(n*pi/6))*L,.057*L)
                    g.rod(v(k),v(k+1),(.029 if i==5 else .012)*L,col)
            for sign in [-1,1]:
                box(.446*sign,0,.057,.108,.06+wires*.03,.114,'dark' if i!=7 else 'ivory')
                for k in range(wires):box(.5*sign,(k-(wires-1)/2)*.031,.057,.005,.018,.04,'orange')
        elif i in (11,12,20):
            for j in ([-.22,0,.22] if i==11 else [0]):
                box(0,j,.021,1,.15,.042,'silver' if i==12 else 'C07943')
                for x in (-.41,.41):cyl(x,j,.043,.038,.003,'ink')
                if i==12:
                    for k in [-1,1]:box(0,k*.07,.061,1,.017,.096,'steel')
        elif i in (6,9,19):
            for x in ([-.25,.25] if i==9 else [0]):
                r=.2 if i==9 else .42
                cyl(x,0,.14,r,.28,'black','z',r*.51,6 if i==9 else 18)
                cyl(x,0,.37,r*.83,.24,'steel','z',r*.52)
                for k in range(5):cyl(x,0,.28+.041*k,r*.86,.016,'rubber','z',r*.52)
                if i==6:
                    for k in range(5):cyl(.14*cos(k*1.256),.14*sin(k*1.256),.21,.026,.41,'orange')
        elif i in (17,18):
            box(0,0,.022,1,.68,.044,'ivory')
            if i==17:
                for k in [-1,1]:
                    box(.48*k,0,.16,.04,.68,.32,'steel')
                    box(0,.32*k,.16,.92,.04,.32,'steel')
            for x in [-.4,.4]:
                for y in [-.24,.24]:cyl(x,y,.045,.027,.003,'dark')
        elif i==13:
            box(0,0,.018,1,.64,.036,'136F58')
            for j in range(12):
                x=(j-5.5)*.074
                box(x,-.276,.039,.042,.073,.008,'D09A44')
                box(x,.19,.057,.037,.095,.042,'rubber')
            for j in range(3):
                x=(j-1)*.28
                box(x,-.024,.08,.187,.22,.09,'ink')
                for k in range(5):
                    for d in (-1,1):box(x+.102*d,(k-2)*.038-.024,.057,.025,.018,.043,'silver')
        else:
            count={1:7,2:3,3:4,8:5,10:3,14:4,15:1,16:1}[i]
            base='dark' if i in (3,15,16) else 'teal' if i==1 else 'ivory'
            box(0,0,.038,1,.49,.076,'ink')
            for j in range(count):
                x=(j+.5)/count-.5;w=.97/count
                box(x,0,.205,w,.46,.30,base)
                if i in (14,10):
                    box(x,0,.386,w*.63,.18,.067,'dark' if i==10 else ['red','yellow','green','screen'][j])
                elif i in (15,16):
                    for k in range(12):box(x+(k-5.5)*.066,.06,.359,.023,.21,.012,'steel')
                    box(x,-.132,.359,.58,.094,.012,'screen' if i==16 else 'paper')
                else:
                    for sign in [-1,1]:
                        cyl(x,sign*.131,.355,.041,.009,'black')
                        cyl(x,sign*.131,.364,.026,.01,'orange' if i==8 else 'steel')
                    box(x,0,.362,w*.76,.09,.02,'screen' if i==3 else 'yellow')
    else:
        if i in (1,3,9,11,12,13,14,19):
            box(0,0,.056,1,.60,.112,'dark')
            for x in [-.416,.416]:
                for y in [-.222,.222]:cyl(x,y,.119,.044,.034,'silver','z',n=6)
            paint={1:'teal',3:'blue',9:'orange',11:'steel',12:'dark',13:'teal',14:'rubber',19:'ivory'}[i]
            if i in [1,13]:
                box(0,0,.26,.57,.42,.32,paint)
                cyl(0,0,.465,.345,.44,paint,'y',.133)
                cyl(0,-.245,.465,.235,.065,'steel','y',.136)
                for j in range(8):cyl(.28*cos(j*pi/4),-.223,.465+.28*sin(j*pi/4),.026,.043,'silver','y',n=6)
                if i==1:cyl(.27,0,.706,.108,.436,'teal','z',.078)
            elif i in (3,11,12):
                box(0,0,.31,.72,.45,.425,paint)
                for j in range(4):
                    if i==11:cyl((j-1.5)*.17,-.227,.321,.065,.06,'ink','y',.033)
                    elif i==3:box((j-1.5)*.163,0,.341,.049,.50,.461,'blue')
                    else:box(0,(j-1.5)*.11,.524,.642,.06,.02,'silver')
            else:
                cyl(0,0,.33,.27,.44,paint)
                flange(0,.569,.293,.075,bore=.096)
                if i==9:
                    cyl(0,0,.703,.049,.381,'silver')
                    cyl(0,0,.89,.344,.054,'red','z',.292)
                    for k in (0,pi/3,2*pi/3):g.rod((-.31*cos(k)*L,-.31*sin(k)*L,.89*L),(.31*cos(k)*L,.31*sin(k)*L,.89*L),.018*L,'red')
                if i==19:
                    for j in range(9):cyl(0,0,.15+j*.04,.275,.01,'steel')
        elif i in (5,6,7,8,18):
            if i==8:
                for x in [-.25,.25]:flange(x,.063,.23,.126,bore=.095)
            elif i==6:
                for x in [-.25,.25]:cyl(x,0,.023,.232,.045,'rubber','z',.19)
            else:
                flange(0,.063,.5,.126,bore=.237)
                cyl(0,0,.157,.366,.115,'steel' if i==18 else 'blue','z',.23)
                if i==5:
                    for j in range(12):cyl(.304*cos(j*pi/6),.304*sin(j*pi/6),.205,.043,.027,'silver')
                if i==7:cyl(0,0,.27,.268,.365,'dark','z',.229)
        elif i==4:
            for x,r,w in [(0,.132,.55),(-.3875,.088,.225),(.3875,.088,.225)]:cyl(x,0,.132,r,w,'steel' if x else 'silver','x')
        elif i==10:
            cyl(0,0,.574,.40,.241,'orange','y',.25)
            cyl(0,0,.137,.151,.274,'steel')
        elif i in (15,21):
            box(0,0,.05,.79,.245,.1,'blue')
            for x in (-.36,.36):cyl(x,0,.094,.139,.183,'steel','z',.071)
            if i==21:box(0,0,.195,.83,.237,.049,'blue')
        else:
            for k in [-1,1]:
                box(0,k*.212,.076,1,.08,.152,'dark')
                if i!=20:box(.459*k,0,.076,.082,.39,.152,'steel')
            if i==17:
                for j in range(12):box((j-5.5)*.074,0,.07,.02,.376,.06,'yellow')
            if i==16:box(0,0,.026,.84,.34,.052,'steel')
            if i==2:
                for j in [-.26,0,.26]:box(j,0,.069,.045,.39,.119,'steel')
