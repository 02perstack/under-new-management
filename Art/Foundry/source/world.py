"""Foundry • South Cut district and workshop shell.

All geometry is original, metric and schematic. X along frontage, -Y exterior,
floor or mounting plane at Z=0. Snap facade origins at 4 m on centre. Wall
thickness 240 mm (+ trim). End seams use half ribs. Place roof tiles with base
at Z=6.0. Truss spans 8 m with top at 0.85 m. Hang lighting by upper rings.
Windows are tinted solid proxy panels in their own group, not transmission.
The district shells are observation-scale set pieces, not occupied premises.
"""
from math import sin, cos, tau
import numpy as np

names={
    'clad':'Ribbed insulated wall • 4 × 6 m',
    'clerestory':'High window wall • 4 × 6 m',
    'personnel':'Staff entrance wall • 4 × 6 m',
    'stair':'Exterior maintenance stair • 3 m rise',
    'pier':'Bolted steel stanchion • 6 m',
    'truss':'Workshop lattice truss • 8 m',
    'lamp':'Suspended twin high-bay luminaire',
    'roof':'Standing seam roof • 4 × 4 m',
    'lantern':'Raised rooflight • 4 × 4 m',
    'fan':'Upblast exhaust ventilator',
    'hvac':'Packaged rooftop air handler',
    'duct':'Flanged supply duct • 4 m',
    'utilities':'Overhead services rack • 4 m',
    'air':'Twin filter compressor skid',
    'power':'Finned yard transformer',
    'meter':'Site distribution kiosk',
    'silo':'Bulk storage silos and fill station',
    'mill':'South Cut • brick mill exterior',
    'office':'South Cut • accounts office exterior',
    'works':'South Cut • engine works exterior',
    'service':'Maintenance service truck',
    'tanker':'Bulk delivery tanker',
    'fence':'Yard boundary panel • 4 m',
    'mast':'Twin yard floodlight mast',
    'curb':'Pavement kerb and catch basin • 2 m',
    'planter':'Courtyard maple and seating planter',
    'verge':'Low grasses and shrub planter • 2 m',
    'cycle':'Covered bicycle stands',
}


def build(g,row):
    key=row['id'].removeprefix('world_')
    S=(-1,1)
    B,C,L=g.box,g.cyl,g.rod
    cladding='B1C2C0'
    cement='9E9C90'
    cast='7D817B'
    copper='B56944'
    brick='A75D45'
    frost='AFD5D8'

    def face(points,col,p='Body'):
        # A convex polygon with flat normal. Same local convention as Model.put.
        q=np.array(points,float)
        n=np.cross(q[1]-q[0],q[2]-q[0])
        n/=np.linalg.norm(n)
        tris=[i for k in range(2,len(q)) for i in (0,k-1,k)]
        g.put(q,np.tile(n,(len(q),1)),np.array(tris),col,p)

    def taper(x,y,z,rx,ry,top,z2,col,n=12,part='Body'):
        # Polygonal reducer or faceted hood. top is a ratio.
        low=[(x+rx*cos(i*tau/n),y+ry*sin(i*tau/n),z) for i in range(n)]
        high=[(x+rx*top*cos(i*tau/n),y+ry*top*sin(i*tau/n),z2) for i in range(n)]
        for i in range(n): face([low[i-1],low[i],high[i],high[i-1]],col,part)
        face(low[::-1],col,part)
        face(high,col,part)

    def flange(x,y,z,r=.154,part='Body'):
        C(x,y,z+.016,r,.032,'dark',part=part)
        for i in range(6):
            C(x+.76*r*cos(tau*i/6),y+.76*r*sin(tau*i/6),z+.041,.012,.019,'silver',n=6,part=part)

    def louver(x,y,z,w,h,n=8):
        B(x,y,z,w,.023,h,'ink')
        for i in range(n):
            B(x,y-.035,z+((i+.5)/n-.5)*h,w-.038,.06,h*.52/n,'steel')

    def window(x,y,z,w,h,cols=3,rows=2,p='Glazing'):
        B(x,y,z,w,.105,h,'glass',part=p)
        for edge in S:
            B(x,y,z+edge*(h/2-.035),w,.194,.07,'ink')
            B(x+edge*(w/2-.035),y,z,.07,.196,h,'dark')
        for k in range(1,cols): B(x+w*(k/cols-.5),y,z,.037,.149,h-.119,'silver')
        for k in range(1,rows): B(x,y,z+h*(k/rows-.5),w-.125,.149,.04,'silver')
        B(x,y-.034,z-h/2-.028,w+.048,.285,.056,cast)

    def leaf(x,y,z,w=1.02,h=2.2,p='Door',col='teal'):
        # z datum at bottom of leaf. Local pivot at left edge.
        g.pivots[p]=(x-w/2,y,z)
        B(x,y,z+h/2,w,.098,h,col,part=p)
        B(x,y-.056,z+h*.679,w*.62,.023,h*.434,'ink',part=p)
        B(x,y-.074,z+h*.679,w*.56,.016,h*.406,'glass',part=p)
        B(x,y-.054,z+.189,w-.024,.016,.335,'steel',part=p)
        for i in range(3):
            C(x-.5*w,y-.061,z+h*(.124+.38*i),.018,.126,'silver')
        for i in S:
            B(x+.359*w,y+.115*i,z+1.032,.042,.161,.041,'silver',part=p)
            B(x+.29*w,y+.185*i,z+1.032,.175,.031,.031,'silver',part=p)
        B(x,y+.067,z+h*.89,.335,.068,.093,'dark',part=p)

    def ribs(cx,z0,z1,w,n):
        B(cx,0,(z0+z1)/2,w,.24,z1-z0,cladding,b=.002)
        for i in range(n):
            x=cx+w*((i+.5)/n-.5)
            B(x,-.136,(z1+z0)/2,.052,.045,z1-z0-.005,'steel',b=.004)
        for s in S: B(cx+s*(w/2-.017),.129,(z1+z0)/2,.034,.026,z1-z0,'silver')

    def blades(x,y,z,r):
        C(x,y,z,r,.045,'ink',n=32)
        C(x,y,z+.035,r*1.046,.065,'silver',n=32,inner=.946*r)
        for i in range(8):
            a=tau*i/8
            L((x+.05*cos(a),y+.05*sin(a),z+.022),
              (x+.87*r*cos(a+.34),y+.87*r*sin(a+.34),z+.022),.057*r,'steel','Impeller')
        C(x,y,z+.046,.15*r,.069,'dark',part='Impeller')
        for i in range(4): C(x,y,z+.081,r*(.3+i*.16),.009,'dark',n=32,inner=r*(.29+i*.16))
        for i in S:
            L((x-r,y+.104*i,z+.077),(x+r,y+.104*i,z+.077),.008,'silver')

    def bends(points,r,col):
        for a,b in zip(points,points[1:]): L(a,b,r,col)
        for x,y,z in points[1:-1]: C(x,y,z,r*1.08,r*2.09,col)

    if key in ('clad','clerestory','personnel'):
        # All three tiles share foundation, girts and eave elevations.
        if key=='clad':
            ribs(0,.356,5.904,4,16)
            B(0,0,.178,4,.297,.356,cement)
        elif key=='clerestory':
            ribs(0,.356,3.644,4,16)
            B(0,0,.178,4,.297,.356,cement)
            for i in S: ribs(i*1.875,3.644,5.25,.25,1)
            ribs(0,5.25,5.904,4,16)
            window(0,-.027,4.447,3.5,1.606,6)
            for i in S: B(i*1.79,-.114,4.447,.094,.172,1.617,'ink')
        else:
            for i in S:
                ribs(i*1.3125,.356,2.36,1.375,5)
                B(i*1.3125,0,.178,1.375,.297,.356,cement)
                B(i*.584,0,1.18,.081,.314,2.36,'dark')
            ribs(0,2.36,5.904,4,16)
            B(0,0,2.32,1.125,.302,.08,'ink')
            leaf(0,-.026,.007,1.084,2.266)
            B(0,-.583,2.669,2.02,1.036,.105,'ink')
            B(0,-1.099,2.667,2.021,.048,.124,'orange')
            for i in S:
                L((i*.836,-.17,3.28),(i*.836,-1.044,2.708),.018,'dark')
            B(.846,-.182,1.238,.186,.087,.296,'ink')
            for i in range(3):
                for j in range(3):
                    B(.804+j*.042,-.235,1.153+i*.039,.031,.019,.024,'silver')
            B(.846,-.236,1.312,.138,.014,.062,'screen')
            B(0,-.495,2.603,.814,.126,.045,'white')
        B(0,0,5.952,4,.335,.096,'ink')
        for z in (3.246,5.559):
            B(0,.167,z,3.994,.092,.119,'steel')
            for x in (-1.82,1.82): C(x,.221,z,.018,.031,'ink','y',6)
        B(0,-.17,3.239,4,.064,.185,'teal')
        B(0,-.17,3.101,4,.063,.042,'orange')
    elif key=='pier':
        B(0,0,.04,.567,.565,.08,'dark')
        B(0,0,3.007,.038,.33,5.864,'blue')
        for i in S:
            B(0,i*.179,3.007,.306,.032,5.864,'blue')
            for j in S: C(i*.217,j*.217,.106,.034,.058,'steel',n=6)
            for z in (3.246,5.559):
                B(0,i*.206,z,.273,.036,.298,'steel')
                for j in S:
                    for k in S: C(j*.096,i*.235,z+.104*k,.016,.038,'ink','y',6)
            L((0,i*.262,5.918),(0,i*.19,5.64),.029,'steel')
        B(0,0,5.969,.429,.641,.062,'dark')
    elif key=='truss':
        for y in (-.104,.104):
            for z in (.051,.799):
                B(0,y,z,8,.052,.102,'dark')
            for k in range(12):
                a=-3.962+k*7.924/12
                z=.08 if k%2==0 else .77
                L((a,y,z),(a+7.924/12,y,.85-z),.027,'steel')
            for i in range(7):
                B(-3.96+1.32*i,y,.424,.051,.045,.703,'dark')
        for i in range(13):
            x=-3.96+.66*i
            B(x,0,.051 if i%2==0 else .799,.064,.262,.062,'steel')
        for i in S:
            B(i*3.963,0,.423,.067,.286,.843,'blue')
            for j in S:
                for k in range(4):
                    C(i*3.963,j*.149,.144+.187*k,.016,.021,'silver','y',6)
    elif key=='stair':
        # Steps ascend in +x. Landing top is at exactly 3 m.
        for j in S:
            L((-2.84,.53*j,.086),(1.721,.53*j,2.91),.075,'dark')
            L((-2.835,.559*j,1.146),(1.713,.559*j,4.013),.034,'yellow')
            L((-2.835,.559*j,.702),(1.713,.559*j,3.569),.023,'yellow')
            for k in range(5):
                x=-2.827+1.132*k
                C(x,j*.559,.615+k*.716,.026,1.068,'yellow')
            for x in (1.712,2.838):
                B(x,j*.51,1.461,.09,.09,2.922,'dark')
                B(x,j*.51,.025,.204,.202,.05,'steel')
            C(2.838,j*.559,3.485,.027,1.105,'yellow')
            for z in (3.565,4.01): L((1.679,j*.559,z),(2.841,j*.559,z),.031,'yellow')
            L((1.72,j*.51,.14),(2.841,j*.51,2.83),.035,'steel')
        for k in range(17):
            x=-2.844+k*.267
            z=(k+1)*3/18
            B(x,0,z-.035,.272,1.108,.07,'steel')
            B(x-.133,0,z-.019,.025,1.111,.044,'yellow')
            for n in S: B(x+.052*n,0,z+.001,.012,1.056,.005,'dark')
        B(2.19,0,2.947,1.477,1.161,.106,'steel')
        for k in range(15): B(1.501+.099*k,0,3.001,.018,1.107,.007,'dark')
    elif key=='lamp':
        B(0,0,.255,1.942,.127,.127,'dark')
        for i in S:
            for z in (.086,.129,.174):
                B(0,i*.156,z,1.862,.205,.029,'steel')
            B(0,i*.157,.061,1.816,.136,.061,'white')
            B(i*.956,0,.133,.066,.552,.266,'ink')
            for j in S:
                L((i*.755,j*.173,.195),(i*.755,0,.509),.009,'silver')
            L((i*.755,0,.509),(i*.755,0,.903),.008,'steel')
            C(i*.755,0,.922,.038,.028,'silver','y',16,inner=.022)
        B(0,0,.004,1.891,.012,.008,'steel')
        for k in range(12): B(-.882+k*.16,0,.018,.013,.511,.016,'silver')
    elif key in ('roof','lantern'):
        if key=='roof': B(0,0,.085,4,4,.17,'steel',b=.002)
        else:
            for i in S:
                B(i*1.5,0,.085,1,4,.17,'steel',b=.002)
                B(0,i*1.75,.085,2,.5,.17,'steel',b=.002)
                B(i*1.014,0,.281,.071,3.121,.236,'ink')
                B(0,i*1.521,.281,2.081,.079,.236,'ink')
                plate=[(0,-1.536,.79),(1.049,-1.536,.382),(1.049,1.536,.382),(0,1.536,.79)]
                plate=[(x*i,y,z) for x,y,z in plate]
                face(plate[::i],frost,'Glazing')
                face(plate[::-i],'glass','Glazing')
                for k in range(6):
                    y=-1.521+k*.6084
                    L((0,y,.789),(1.064*i,y,.381),.032,'silver')
                face([(-1.014,i*1.51,.383),(1.014,i*1.51,.383),(0,i*1.51,.792)][::-i],'glass','Glazing')
            B(0,0,.806,.113,3.118,.065,'dark')
        for i in range(16):
            x=-1.875+.25*i
            if key=='roof' or abs(x)>1:
                B(x,0,.185,.03,4,.047,'silver')
            else:
                for j in S: B(x,j*1.767,.185,.03,.463,.047,'silver')
        for i in S:
            B(i*1.964,0,.041,.072,4,.082,'dark')
            for k in range(8): C(i*1.966,-1.75+k*.5,.175,.017,.019,'ink',n=6)
    elif key=='fan':
        B(0,0,.117,1.353,1.353,.234,'dark')
        C(0,0,.227,.62,.105,'silver',n=32)
        taper(0,0,.276,.57,.57,.667,.48,'steel',32)
        taper(0,0,.478,.379,.379,1.71,.81,'silver',32)
        blades(0,0,.82,.635)
        for k in range(12):
            C(.589*cos(k*tau/12),.589*sin(k*tau/12),.287,.017,.023,'dark',n=6)
    elif key=='hvac':
        for i in S: B(0,.808*i,.08,3.762,.171,.16,'dark')
        B(0,0,.208,3.904,2.092,.113,'steel')
        B(0,0,.878,3.799,1.998,1.273,'ivory')
        for i in range(3):
            x=-1.38+1.151*i
            B(x,-1.009,.876,1.102,.061,1.162,cladding)
            if i<2: louver(x,-1.051,.869,.973,1.017,14)
            else:
                B(x,-1.058,.953,.32,.032,.147,'teal')
                B(x+.407,-1.084,.954,.053,.067,.282,'ink')
        B(0,0,1.552,3.899,2.102,.098,'silver')
        for i in S: blades(.89*i,0,1.613,.709)
        for i in range(12):
            B(-1.919,-.885+.161*i,.884,.065,.046,1.083,'dark')
        for i in range(2):
            z=.513+i*.331
            C(1.948,0,z,.14,.154,'steel','x')
            C(2.031,0,z,.18,.05,'dark','x',inner=.115)
        for x in (-1.817,-.614,.614,1.813):
            for j in S: C(x,1.012*j,1.609,.017,.024,'dark',n=6)
    elif key in ('duct','utilities'):
        if key=='duct':
            for x in (-1.98,1.98): B(x,0,.013,.04,1.112,.026,'dark')
            B(0,0,.412,3.968,1.036,.697,'silver')
            for i in range(5):
                B(-1.98+i*.99,0,.412,.04,1.108,.791,'steel')
            for i in S:
                for j in range(4):
                    x=-1.974+j*.99
                    for k in S:
                        L((x,.52*i,.412+.317*k),(x+.967,.52*i,.412-.317*k),.013,'steel')
                for j in S:
                    for k in range(6):
                        C(i*1.985,j*.537,.068+k*.136,.013,.03,'dark','x',6)
        else:
            for j,col in enumerate(('steel','blue',copper,'teal')):
                C(0,-.508+j*.302,.167,.086,4,col,'x')
                for k in S:
                    C(1.935*k,-.508+j*.302,.167,.125,.057,'ink','x')
                    C(1.977*k,-.508+j*.302,.167,.119,.046,'silver','x',inner=.089)
            for x in (-1.537,0,1.537):
                B(x,0,.034,.091,1.46,.068,'dark')
                for j in S:
                    C(x,j*.682,.47,.018,.913,'steel')
                    C(x,j*.682,.938,.047,.036,'silver')
                B(x,0,.437,.092,1.461,.046,'dark')
            for i in S: B(0,i*.534,.513,4,.031,.116,'steel')
            for k in range(16): B(-1.875+k*.25,0,.473,.036,1.064,.039,'silver')
            for j in range(8): C(0,-.397+j*.102,.525,.027,4,'ink' if j%3 else 'orange','x')
    elif key=='air':
        for i in S: B(0,.448*i,.048,2.589,.15,.096,'dark')
        B(0,0,.13,2.639,1.155,.068,'silver')
        B(-.386,0,.837,1.633,1.098,1.343,'teal')
        B(-.397,-.556,.876,1.552,.043,1.195,'ink')
        louver(-.654,-.588,.881,.92,1.074,13)
        B(.09,-.589,.866,.472,.038,1.116,'ivory')
        B(.083,-.627,1.209,.336,.052,.226,'dark')
        B(.058,-.66,1.229,.207,.017,.115,'screen')
        C(.205,-.67,1.157,.03,.042,'red','y')
        B(-.384,0,1.547,1.684,1.137,.089,'steel')
        for i in S:
            x=.881+i*.201
            C(x,0,.943,.176,1.475,'blue',n=24)
            C(x,0,1.709,.149,.066,'steel')
            for z in (.243,1.536): C(x,0,z,.185,.071,'ink')
            C(x,-.171,1.278,.076,.053,'ink','y')
            C(x,-.201,1.278,.067,.011,'paper','y')
            L((x,-.213,1.268),(x+.021,-.213,1.31),.007,'dark')
            C(x,0,.179,.195,.078,'steel')
        bends([(.39,.233,1.199),(.683,.233,1.199),(.683,.233,1.83),(.683,0,1.83),(1.082,0,1.83),(1.082,0,1.699)],.044,copper)
        C(.682,0,1.752,.046,.143,copper)
    elif key=='power':
        B(0,0,.109,2.621,1.891,.218,cement)
        B(0,0,.938,1.873,1.242,1.448,'748B87')
        B(0,0,1.704,2.014,1.376,.112,'ink')
        for i in S:
            for k in range(19):
                B(-.819+k*.091,i*.746,.919,.031,.324,1.116,'steel')
            for z in (.356,1.475):
                C(0,i*.779,z,.046,1.751,'dark','x')
            for j in range(5):
                B(i*1.044,-.4+j*.212,.883,.252,.044,.937,'steel')
        for j in range(3):
            x=-.579+j*.579
            flange(x,.136,1.76)
            C(x,.136,2.066,.055,.591,'silver')
            for n in range(6): C(x,.136,1.846+.073*n,.101,.034,'7E503C')
            C(x,.136,2.323,.072,.064,'dark')
        B(.053,-.935,1.118,.278,.026,.277,'yellow')
        L((.021,-.959,1.053),(.084,-.959,1.185),.016,'ink')
    elif key=='meter':
        B(0,0,.078,2.183,1.104,.156,cement)
        B(0,0,.251,1.911,.881,.193,'dark')
        B(0,0,1.149,1.93,.886,1.624,'ink')
        for i in S:
            x=i*.48
            p='LeafL' if i<0 else 'LeafR'
            B(x,-.451,1.152,.943,.046,1.588,'ivory',part=p)
            B(x-i*.383,-.519,1.173,.064,.079,.327,'dark',part=p)
            for z in (.496,1.095,1.713): C(.926*i,-.497,z,.024,.137,'steel')
            for j in range(6):
                B(x,-.487,.49+j*.045,.572,.043,.026,'steel',part=p)
            if i<0:
                for j in range(2):
                    C(x-.164+j*.322,-.504,1.515,.113,.08,'dark','y',24)
                    C(x-.164+j*.322,-.553,1.515,.092,.024,'glass','y',24)
            else:
                B(x,-.482,1.521,.317,.031,.242,'yellow',part=p)
                for j in range(3): B(x,-.502,1.483+j*.049,.209,.02,.018,'dark',part=p)
        B(0,0,1.993,2.086,1.058,.103,'steel')
    elif key=='silo':
        for i in S:
            x=1.4*i
            for j in S:
                for k in S:
                    B(x+j*.72,k*.72,.096,.416,.416,.192,cement)
                    B(x+j*.72,k*.72,1.497,.148,.146,2.63,'dark')
                L((x+j*.72,-.72,.28),(x+j*.72,.72,2.582),.046,'steel')
                L((x+j*.72,.72,.28),(x+j*.72,-.72,2.582),.046,'steel')
            taper(x,0,1.112,.164,.164,6.7,2.831,'steel',32)
            C(x,0,5.422,1.105,5.211,'ivory',n=32)
            for k in range(6):
                C(x,0,2.839+k*1.031,1.121,.067,'teal' if k in (0,5) else 'steel',n=32)
            taper(x,0,8.024,1.112,1.112,.24,8.478,'steel',32)
            C(x,0,8.56,.296,.184,'dark')
            C(x,0,1.044,.168,.227,'ink')
            bends([(x,0,.992),(x,-1.318,.992),(x,-1.318,8.652),(x,0,8.652)],.058,'teal')
        for i in S: C(i*.239,-1.162,4.236,.038,8.399,'dark')
        for k in range(25): C(0,-1.162,.31+k*.33,.021,.497,'silver','x')
        B(0,-.979,7.911,2.182,.735,.132,'dark')
        for i in S:
            B(i*1.018,-1.309,8.488,.062,.062,1.072,'yellow')
        B(0,-1.309,9.014,2.092,.062,.062,'yellow')
    elif key in ('mill','office','works'):
        mill,office=key=='mill',key=='office'
        w,d,h=(16,12,8) if mill else (12,8,7) if office else (20,16,6)
        col=brick if mill else 'ivory' if office else 'steel'
        B(0,0,h/2,w,d,h,col,b=.025)
        B(0,0,.29,w+.101,d+.111,.58,cast)
        B(0,0,h+.082,w+.35,d+.337,.164,'dark')
        B(0,0,h+.194,w+.149,d+.145,.097,cement)
        if mill or office: B(0,0,h/2,w+.19,d+.196,.204,'steel' if office else 'C18866')
        for side in S:
            for j in range(int(d/4)):
                y=2+j*4-d/2
                for z in ([h*.253,h*.728] if office or mill else [h*.712]):
                    B(side*(w*.5+.057),y,z,.132,2.88,1.609,'ink')
                    for i in S: B(side*(w*.5+.132),y+.699*i,z,.044,1.298,1.417,'glass')
                    B(side*(w*.5+.128),y,z-.819,.224,2.981,.091,cement)
        for i in range(int(w/4)):
            x=2+4*i-w/2
            for z in ([h*.255,h*.728] if office or mill else [h*.744]):
                if i==0 and z<h/2: continue
                window(x,-d*.5-.068,z,2.626 if mill else 3.226,1.817 if mill else 1.503,3,1 if office else 2)
            if mill:
                B(x+1.851,-6.096,4.128,.232,.281,7.939,'924B37')
                for z in (.717,4.055,7.735): B(x+1.851,-6.128,z,.308,.327,.18,'C69871')
        x=2-w/2
        B(x,-d*.5-.091,1.252,2.375,.227,2.504,'ink')
        for i in S: leaf(x+.548*i,-d*.5-.237,0,1.086,2.359,'Entry'+str(i),'teal')
        B(x,-d*.5-.77,2.598,3.431,1.64,.165,'orange')
        for i in S: L((x+i*1.441,-d*.5,3.214),(x+i*1.441,-d*.5-1.491,2.672),.047,'dark')
        if mill:
            taper(5,3,8.19,.982,.982,.624,13.801,'994E3C',24)
            C(5,3,13.944,.71,.315,brick,n=24,inner=.423)
            C(5,3,13.818,.439,.031,'ink')
            for k in range(4): C(5,3,9.02+k*1.25,.969-k*.081,.116,'dark',n=24)
        elif office:
            B(1.5,1.19,7.607,5.172,2.621,.858,'steel')
            for i in S: blades(1.5+1.161*i,1.19,8.056,.873)
            B(1.423,-4.141,3.51,8.457,.264,.381,'teal')
        else:
            for x in (-6,0,6):
                B(x,0,6.612,3.038,14.187,.751,'glass')
                B(x,0,7.049,3.271,14.314,.151,'silver')
                for j in range(6): B(x,-6.676+j*2.674,6.632,3.126,.091,.693,'dark')
            B(0,-8.143,3.173,20,.257,.341,'teal')
            louver(4,-8.089,1.742,5.461,1.943)
    elif key in ('service','tanker'):
        tanker=key=='tanker'
        # Forward is -Y. Truck geometry uses separate wheel nodes by axle.
        half=4.17 if tanker else 2.988
        front=-half
        rear=half
        f=front
        cab='teal' if tanker else 'ivory'
        B(0,0,.702,1.573,2*half-.29,.294,'ink')
        axles=[f+1.269,rear-1.227] if not tanker else [f+1.269,rear-2.157,rear-.924]
        for k,y in enumerate(axles):
            C(0,y,.458,.104,2.062,'dark','x')
            for side in S:
                p='Wheel_%d_%s'%(k,'L' if side<0 else 'R')
                x=side*1.002
                g.pivots[p]=(x,y,.458)
                C(x,y,.458,.458,.294,'rubber','x',24,p)
                C(side*1.143,y,.458,.34,.039,'black','x',24,p)
                C(side*1.168,y,.458,.285,.024,'steel','x',24,p)
                C(side*1.19,y,.458,.136,.056,'dark','x',16,p)
                for j in range(6): C(side*1.191,y+.193*cos(tau*j/6),.458+.193*sin(tau*j/6),.024,.036,'silver','x',6,p)
        B(0,f+1.136,1.43,2.179,2.174,.917,cab,b=.081)
        B(0,f+1.193,2.271,2.078,1.928,.921,'glass',b=.043)
        B(0,f+1.215,2.774,2.183,2.107,.147,cab,b=.045)
        B(0,f+2.157,2.241,2.148,.109,1.026,cab)
        B(0,f+1.125,.908,2.233,2.13,.138,'dark')
        B(0,f+.11,.668,2.288,.222,.377,'steel',b=.049)
        B(0,f+.109,1.889,2.156,.258,.116,cab)
        louver(0,f+.022,1.326,1.087,.637,7)
        B(0,f-.016,.686,.484,.034,.147,'yellow')
        for side in S:
            L((1.027*side,f+.167,1.902),(1.013*side,f+.254,2.735),.063,cab)
            L((.832*side,f+.199,1.934),(.124*side,f+.202,2.067),.015,'dark')
            B(1.041*side,f+1.791,2.282,.084,.074,.907,cab)
            B(1.094*side,f+1.639,1.73,.061,.222,.061,'ink')
            B(1.113*side,f+1.048,1.518,.036,2.054,.147,'orange')
            B(.84*side,f+.004,1.223,.37,.106,.19,'white')
            B(.853*side,f-.013,1.061,.314,.098,.088,'orange')
            B(1.152*side,f+.455,2.544,.47,.046,.047,'dark')
            B(1.36*side,f+.445,2.324,.123,.172,.482,'ink')
            B(.91*side,rear-.065,.812,.296,.128,.133,'red')
            for i in range(2):
                B(1.04*side,f+2.014,.573+.191*i,.241,.492,.054,'steel')
            B(1.009*side,rear-.21,.673,.309,.061,.645,'rubber')
        B(0,rear-.073,.529,2.253,.143,.155,'steel')
        start=f+2.358
        length=rear-start-.14
        yc=start+length*.5
        B(0,yc,.996,2.309,length,.157,'dark')
        if tanker:
            C(0,yc,2.052,1.029,length-.184,'silver','y',32)
            for i in S: C(0,yc+i*(length/2-.083),2.052,.973,.16,'steel','y',32)
            for k in range(5):
                C(0,start+.319+k*(length-.624)/4,2.052,1.051,.094,'teal','y',32)
            B(0,yc,3.114,.773,length,.054,'dark')
            for i in S:
                C(0,yc+i*1.31,3.179,.31,.114,'steel')
                C(0,yc+i*1.31,3.246,.333,.047,'ink')
                C(i*.241,rear-.013,2.067,.023,2.291,'steel')
            for j in range(8): C(0,rear-.013,1.099+.298*j,.018,.488,'silver','x')
            B(-.811,yc-.651,.646,.437,1.236,.55,'ink')
            for k in range(3): C(-1.057,yc-1.022+.355*k,.642,.102,.116,'orange','x',inner=.057)
        else:
            B(0,yc,1.302,2.182,length-.065,.479,'steel')
            for i in S:
                B(i*.819,yc,1.732,.578,length-.068,1.282,'ivory')
                for j in range(3):
                    y=start+(j+.5)*length/3
                    B(i*1.115,y,1.724,.037,length/3-.042,1.219,'dark')
                    B(i*1.143,y,1.726,.038,length/3-.087,1.174,'ivory')
                    B(i*1.173,y,2.058,.029,.253,.067,'ink')
                    B(i*1.166,y,1.374,.033,length/3-.082,.173,'teal')
                B(i*.962,yc,2.591,.058,length-.189,.429,'ink')
                B(0,yc+i*1.143,2.789,2.202,.074,.087,'dark')
                B(i*.442,yc,2.891,.067,length+.233,.091,'orange')
            for j in range(11): B(0,start+j*length/10,2.895,.829,.037,.041,'silver')
            B(0,f+1.241,2.881,1.407,.219,.083,'ink')
            for i in S: B(i*.548,f+1.242,2.957,.295,.184,.098,'orange')
    elif key=='fence':
        for i in S:
            B(i*1.927,0,1.132,.084,.088,2.264,'dark')
            B(i*1.927,0,.047,.146,.233,.094,'steel')
            B(i*1.927,0,2.284,.098,.102,.045,'teal')
        for k in range(36): C(-1.84+k*3.68/35,-.023,1.188,.009,2.011,'steel')
        for z in (.236,.821,1.473,2.134): B(0,0,z,3.868,.041,.038,'dark')
        B(-.917,-.053,1.553,.529,.033,.319,'ivory')
        B(-.917,-.076,1.653,.529,.017,.086,'orange')
        for j in range(3): B(-.917,-.075,1.441+.044*j,.391,.012,.012,'ink')
    elif key=='mast':
        B(0,0,.262,.833,.838,.524,cement)
        flange(0,0,.524,.336)
        C(0,0,1.037,.194,.946,'dark')
        taper(0,0,1.51,.147,.147,.59,7.827,'steel')
        B(0,0,7.759,2.313,.157,.164,'dark')
        for i in S:
            C(i*.882,0,7.891,.067,.314,'silver')
            B(i*.882,0,8.104,.908,.255,.538,'ink')
            B(i*.882,-.132,8.099,.845,.045,.482,'silver')
            for x in range(4):
                for j in range(2):
                    B(i*.882-.284+.189*x,-.167,7.991+.211*j,.164,.048,.182,'white')
            for k in range(6): B(i*.882-.346+k*.137,.171,8.109,.04,.104,.421,'dark')
        B(0,-.182,1.031,.174,.068,.527,'steel')
    elif key=='curb':
        B(0,.044,.126,2,.242,.252,cement,b=.021)
        B(0,-.334,.044,1.81,.544,.088,cast)
        B(.211,-.334,.105,.916,.466,.065,'dark')
        B(.211,-.334,.141,.821,.397,.021,'ink')
        for j in range(14): B(-.177+j*.0597,-.334,.155,.027,.39,.033,'steel')
        for x in (-.631,.846): B(x,-.089,.19,.022,.037,.098,'steel')
    elif key in ('planter','verge'):
        big=key=='planter'
        w,d,h=(2.992,2.992,.487) if big else (2,.73,.381)
        B(0,0,h*.442,w-.031,d-.031,h*.884,cement,b=.023)
        B(0,0,h*.875,w-.11,d-.11,.057,'573F34')
        for i in S:
            B(i*(w/2-.047),0,h-.048,.094,d,.096,cast)
            B(0,i*(d/2-.047),h-.048,w-.188,.094,.096,cast)
        def crown(x,y,z,r,sy,sz,k):
            # Off-phase rings with flat triangular facets and muted foliage shades.
            batches={}
            def face(points,col):
                q=np.array(points,float)
                n=np.cross(q[1]-q[0],q[2]-q[0])
                n/=np.linalg.norm(n)
                batches.setdefault(col,[]).append((q,np.tile(n,(3,1))))
            cols=('446450','547A53','6E8959','789960','90A663') if k%3 else ('436254','567B59','7A955E','93A567','A6A76A')
            rings=[]
            for a in range(4):
                ring=[]
                for j in range(8):
                    angle=tau*j/8+.247*a+.2*k
                    rr=r*(.54,.96,.99,.57)[a]*(1+.09*sin(k+j*1.91))
                    ring.append((x+rr*cos(angle),y+rr*sy*sin(angle),z+sz*r*(-.79+.525*a+.064*cos(angle*3))))
                rings.append(ring)
            for a in range(3):
                for j in range(8):
                    face([rings[a][j-1],rings[a][j],rings[a+1][j]],cols[a+j%2])
                    face([rings[a][j-1],rings[a+1][j],rings[a+1][j-1]],cols[a+1+j%2])
            for j in range(8):
                face([rings[0][j],rings[0][j-1],(x,y,z-sz*r)],cols[0])
                face([rings[3][j-1],rings[3][j],(x,y,z+sz*r)],cols[4])
            for col,pairs in batches.items():
                verts,norms=(np.concatenate(items) for items in zip(*pairs))
                g.put(verts,norms,np.arange(len(verts)),col,'Body')
        if big:
            for i in S:
                for j in range(4): B(0,i*(1.071+.102*j),.531,2.875,.092,.072,'wood')
            taper(0,0,.409,.166,.166,.56,3.66,'684D3A',9)
            for k in range(7):
                a=k*tau/7
                x,y=1.17*cos(a),1.17*sin(a)
                z=3.272+.289*(k%3)
                L((0,0,1.816+.201*(k%3)),(x,y,z),.063,'684D3A')
                crown(x,y,z+.275,.982,.919,1.116,k)
            crown(0,0,4.619,1.462,1,1.059,2)
        else:
            for k in range(5):
                x=-.719+.361*k
                crown(x,.053,.502,.257,.817,.965+.291*(k%3),k)
                for j in range(6):
                    L((x,-.172,.329),(x+.15*sin(j),-.214+.094*cos(j),.596+.067*(j%3)),.012,'97A461')
    elif key=='cycle':
        for i in S:
            for j in S:
                x,y=1.914*i,.879*j
                B(x,y,1.172,.082,.086,2.344,'teal')
                B(x,y,.03,.197,.195,.06,'steel')
                L((x,y,1.78),(x,.346*j,2.296),.028,'steel')
            B(i*1.914,0,2.333,.093,2.182,.083,'dark')
            B(0,.879*i,2.332,3.83,.088,.086,'dark')
        B(0,0,2.415,4.123,2.307,.096,'steel')
        for j in range(17): B(-1.986+j*.248,0,2.467,.029,2.278,.028,'silver')
        for j in range(6):
            x=-1.539+j*.614
            for i in S:
                C(x,i*.386,.403,.026,.805,'silver')
                C(x,i*.386,.014,.076,.028,'steel')
            C(x,0,.793,.026,.804,'silver','y')
        B(0,.909,1.293,3.789,.039,1.718,'glass',part='Glazing')
        for j in range(3): B(-1.018+j*1.018,.881,1.312,.037,.074,1.691,'dark')
    else:
        raise ValueError('Unknown world module '+key)
