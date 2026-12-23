"""Finished-order visual recipes. Local Z up, front -Y, metre output.

A workpiece supplies one reference length. Other proportions are illustrative.
These are recognisable display models, not fabrication or wiring diagrams.
"""
from math import cos, sin, tau


def build(g, row):
    L = float(row["workpiece"]["cm"])/100
    key = row["id"].upper().split("_")[-1]
    S = (-1,1)
    brass = "D39B50"
    navy = "295568"
    copper = "C07943"

    def pt(a):
        return tuple(y*L for y in a)

    def B(x,y,z,w,d,h,col="steel",part="Body",b=.006):
        g.box(*pt((x,y,z)),*pt((w,d,h)),col,b=b*L,part=part)

    def C(x,y,z,r,t,col="steel",axis="z",hole=0,part="Body",n=24):
        g.cyl(*pt((x,y,z)),r*L,t*L,col,axis=axis,n=n,part=part,inner=hole*L)

    def R(a,b,r,col,part="Body"):
        g.rod(pt(a),pt(b),r*L,col,part=part)

    def seq(length,n):
        return [length*(j/(n-1)-.5) for j in range(n)]

    def loop(x,y,z,r,N=8,axis="z"):
        for i in range(N):
            u,v=cos(tau*i/N)*r,sin(tau*i/N)*r
            yield (x+(0 if axis=="x" else u),y+(v if axis=="z" else u if axis=="x" else 0),
                   z+(0 if axis=="z" else v))

    def head(x,y,z,r=.016,a="z",p="Body"):
        # Fastener location is on the contact plane.
        def off(h):
            return x+(a=="x")*h,y-(a=="y")*h,z+(a=="z")*h
        C(*off(.088*r),r*1.23,.2*r,"dark",a,part=p,n=16)
        C(*off(.48*r),r,.63*r,"silver",a,part=p,n=6)

    def eye(x,y,z,r,p="Body"):
        B(x,y,z+.39*r,r*.86,r*.45,r*.78,"steel",p)
        C(x,y,z+1.48*r,r,.43*r,"silver","y",.61*r,p)

    def rim(z,w,d,t,h,col,p="Body"):
        for s in S:
            B(0,(d-t)*s/2,z,w,t,h,col,p)
            B(s*(w-t)/2,0,z,t,d-2*t,h,col,p)

    def padrails(z=.04):
        for s in S:
            B(0,.237*s,z,1,.083,z*2,"dark")
            B(0,.237*s,.012,1,.126,.024,"steel")
            B(0,.237*s,2*z,.984,.117,.018,"teal")
            for x in [-.331,.331]:
                B(x,.237*s,z*2+.016,.083,.164,.018,"steel")
                head(x,.264*s,z*2+.025)
        for x in [-.398,.398]:
            B(x,0,z,.079,.42,.068,"dark")

    def grille(x,y,z,w,h,n=6):
        for i in seq(h,n):
            B(x,y,z+i,w,.006,.53*h/n,"ink")
            B(x,y-.003,z+i+.22*h/n,w,.013,.12*h/n,"steel")

    def plate(x,y,z,w):
        B(x,y,z,w,.008,w*.415,"paper")
        B(x-w*.31,y-.005,z,w*.206,.004,w*.27,"orange")
        for j in [-1,0,1]:
            B(x+w*.12,y-.005,z+j*w*.088,w*.501,.004,w*.032,"ink")

    def hinge(x,y,z,a="z",p="Hinge"):
        for i in range(3):
            C(x+(i-1)*.057*(a=="x"),y,z+(i-1)*.057*(a=="z"),.019,.054,
              "steel" if i!=1 else "silver",a,.005,p)
        C(x,y,z,.007,.182,"dark",a,part=p)

    if key=="FR-01":  # Mounting bracket with shouldered bosses and side webs
        B(0,0,.028,1,.488,.056,"steel")
        B(0,.218,.236,1,.052,.471,"steel")
        for s in S:
            x=.372*s
            for y in [-.108,.092]:
                C(x,y,.063,.052,.015,"silver","z",.026)
                C(x,y,.057,.025,.003,"dark")
            for z in [.166,.357]:
                head(x,.19,z,.046,"y")
            R((s*.248,-.161,.068),(s*.248,.182,.375),.029,"silver")
            B(s*.248,.02,.071,.082,.346,.034,"dark")
        B(0,.181,.243,.204,.032,.211,navy)
        C(0,.131,.243,.084,.107,"silver","y",.052)
        C(0,.161,.243,.052,.015,"ink","y")

    elif key=="FR-02":
        for s in S:
            B(s*.478,0,.34,.044,.056,.68,"yellow")
            B(0,0,.34+s*.317,.912,.056,.046,"yellow")
            B(.493*s,0,.34,.014,.061,.68,"rubber")
            for z in [.055,.625]:
                head(s*.469,-.029,z,.017,"y")
        for x in seq(.884,27): C(x,0,.34,.0045,.621,"dark",part="Mesh",n=8)
        for z in seq(.558,16): C(0,-.008,.34+z,.0045,.93,"steel","x",part="Mesh",n=8)
        B(0,-.014,.339,.934,.022,.028,"yellow")
        B(-.285,-.022,.343,.174,.016,.096,"dark")
        plate(-.284,-.032,.343,.15)

    elif key=="FR-03":
        B(0,0,.441,1,.572,.882,"ivory",b=.016)
        B(0,-.293,.431,.928,.029,.813,"dark")
        B(0,-.315,.431,.899,.032,.794,navy,"Door")
        B(0,-.337,.51,.698,.015,.412,"ink","Door")
        B(0,-.349,.51,.657,.013,.369,"glass","Door")
        for s in S:
            for z in [.077,.813]:
                B(s*.458,-.284,z,.066,.078,.142,"steel")
                B(s*.41,-.315,z,.145,.011,.051,"steel")
                head(.453*s,-.325,z,.012,"y")
            for z in [.187,.669]:
                hinge(-.459,-.331,z)
                B(.386,-.352,z,.054,.046,.11,"dark","Latch")
                C(.386,-.384,z,.015,.022,"silver","y",part="Latch")
            for i in range(6):
                B(.497*s,.01,.201+i*.024,.006,.318,.009,"ink")
        plate(0,-.334,.774,.167)
        grille(0,-.337,.149,.556,.104)

    elif key=="FR-04":
        B(0,0,.017,1,.266,.034,"silver")
        B(0,.118,.141,1,.03,.282,"steel")
        for x in [-.426,-.147,.147,.426]:
            for i in range(18):
                h=(18-i)*.013
                B(x,-.119+i*.013+.0065,.033+h/2,.027,.013,h,"steel",b=0)
            R((x,-.117,.037),(x,.1,.26),.014,"silver")
            for s in S:
                B(x+s*.016,0,.037,.007,.21,.009,"dark")
        for x in [-.284,0,.284]:
            C(x,-.051,.035,.025,.003,"ink")
            C(x,.102,.163,.023,.003,"ink","y")

    elif key=="FR-05":
        for z in [.041,.509]:
            rim(z,1,.56,.061,.061,"teal")
        for s in S:
            for j in S:
                B(.464*s,.246*j,.274,.063,.063,.472,"teal")
                B(.447*s,.227*j,.008,.106,.106,.016,"steel")
                B(.412*s,.235*j,.431,.063,.024,.091,"silver")
                C(.412*s,.221*j,.424,.012,.005,"ink","y")
            B(s*.149,0,.046,.052,.451,.046,"steel")
            R((.459*s,-.216,.073),(.459*s,.216,.469),.018,"steel")
        R((-.422,.237,.068),(.422,.237,.48),.016,"dark")
        for x in seq(.856,5):
            C(x,0,.498,.024,.435,"silver","y",.016)

    elif key=="FR-06":
        rim(.021,1,.693,.056,.042,"steel")
        B(0,0,.039,.943,.653,.037,"dark")
        B(0,0,.068,.888,.616,.033,"ivory","Lid")
        rim(.09,.815,.552,.024,.012,"steel","Lid")
        for s in S:
            hinge(.257*s,.311,.079,"x")
            for x in seq(.881,10):
                C(x,.323*s,.045,.009,.01,"silver",n=12)
            for y in seq(.512,6):
                C(.474*s,y,.045,.009,.01,"silver",n=12)
            B(.34*s,-.293,.089,.057,.102,.021,"dark","Catch")
            B(.34*s,-.283,.105,.033,.067,.017,"silver","Catch")
            C(.131*s,-.182,.116,.013,.067,"dark",part="Grip")
        C(0,-.182,.15,.016,.287,"silver","x",part="Grip")

    elif key=="FR-07":
        for j in S:
            y=.109*j
            B(0,y,.018,1,.154,.036,"steel")
            for s in S:
                B(0,y+s*.069,.052,1,.016,.072,"silver")
                B(0,y+s*.05,.085,1,.048,.013,"silver")
                for x in seq(.943,10):
                    C(x,y+s*.078,.055,.009,.008,"dark","y",n=12)
            B(-.033*j,y,.049,.853,.074,.024,"dark","InnerRail")
            for x in seq(.76,9):
                C(x-.033*j,y,.064,.015,.008,"silver",n=12)
        for x in S:
            B(.348*x,0,.1,.029,.377,.019,"teal","Band")

    elif key=="FR-08":
        B(0,0,.016,1,.577,.032,"steel")
        for s in S:
            B(0,s*.185,.042,.863,.066,.021,"silver")
            for x in seq(.746,6):
                C(x,.185*s,.054,.014,.003,"ink",n=16)
            for y in seq(.482,4):
                C(.459*s,y,.034,.022,.007,"dark","z",.013)
                C(.459*s,y,.033,.013,.003,"ink")
        C(0,0,.041,.134,.019,"silver","z",.091,n=40)
        C(0,0,.033,.089,.004,"dark",n=40)
        for x,y,z in loop(0,0,.053,.111):
            C(x,y,z,.009,.005,"ink",n=12)

    elif key in ("ER-01","ER-04","ER-05","ER-08"):
        # Cabinet, starter, open bus panel or operator console.
        w,d,h={"ER-01":(.731,.352,1),"ER-04":(.623,.319,1),
               "ER-05":(.844,.215,1),"ER-08":(1,.248,.644)}[key]
        front=-d*.5
        B(0,0,h*.5,w-.006,d,h,"ivory",b=.021)
        B(0,front-.014,h*.5,w-.036,.038,h-.04,"dark")
        B(0,front-.039,h*.5,w-.071,.021,h-.072,"teal" if key=="ER-08" else "ivory","Fascia")
        y=front-.051
        for s in S:
            for j in S:
                head(s*(w/2-.064),y,h*.5+j*(h/2-.064),.011,"y","Fascia")
            for z in seq(h*.168,6):
                B((w*.5-.003)*s,0,.28*h+z,.006,d*.614,.012,"ink")
        if key=="ER-05":
            B(0,y,.517,.654,.02,.782,"dark","Insulator")
            B(0,y-.021,.517,.62,.027,.745,"295D56","Board")
            for x in [-.191,0,.191]:
                B(x,y-.052,.539,.066,.045,.622,copper,"Bar")
                for z in seq(.536,5):
                    head(x,y-.076,z+.539,.018,"y","Bar")
            for z in [.192,.878]:
                B(0,y-.064,z,.591,.077,.062,"ink")
                for j,x in enumerate(seq(.509,9)):
                    B(x,y-.117,z,.048,.04,.059,"silver" if j%3 else "orange")
                    C(x,y-.141,z,.011,.016,"dark","y")
        elif key=="ER-04":
            B(0,y-.044,.573,.458,.095,.584,"dark","Controller")
            B(0,y-.103,.621,.389,.044,.413,"steel","Controller")
            B(0,y-.13,.723,.303,.026,.116,"ink","Controller")
            B(0,y-.15,.721,.227,.016,.057,"screen","Controller")
            for x in [-.094,.094]:
                C(x,y-.141,.544,.062,.046,"dark","y")
                C(x,y-.171,.544,.052,.036,"red" if x<0 else "green","y")
            for x in seq(.36,3):
                C(x,0,.997,.063,.006,"steel","z",.032,n=6)
                C(x,y-.013,.154,.056,.044,"dark","y",.028,n=6)
                C(x,y-.049,.154,.047,.052,"steel","y",.03)
            grille(0,y-.095,.344,.392,.081,4)
        elif key=="ER-01":
            for z in [.238,.787]:
                hinge(-.327,y+.008,z)
            B(-.031,y-.01,.559,.427,.026,.531,"dark","Window")
            B(-.031,y-.032,.559,.389,.024,.481,"glass","Window")
            for x in seq(.313,4):
                B(x-.034,y-.047,.58,.055,.007,.191,"19444E","Board")
                B(x-.034,y-.049,.708,.032,.01,.019,"71B4A2","Board")
            B(.254,y-.034,.487,.037,.073,.226,"ink","Handle")
            plate(-.028,y-.006,.897,.192)
            grille(0,y-.005,.178,.413,.105,5)
        else:
            B(-.098,y-.016,.354,.629,.038,.435,"ink","Display")
            B(-.098,y-.039,.354,.556,.012,.366,"113843","Display")
            for i,q in enumerate([.324,.431,.155,.269,.096]):
                B(-.322+q/2,y-.051,.478-i*.044,q,.008,.018,"screen" if i!=3 else "orange","Display")
            for x in seq(.427,6):
                B(x-.102,y-.048,.225,.053,.009,.029,"steel","Display")
            for j,c in enumerate(["red","yellow","green"]):
                C(.306,y-.021,.487-j*.092,.037,.038,"dark","y")
                C(.306,y-.049,.487-j*.092,.029,.031,c,"y")
            C(.306,y-.043,.161,.076,.082,"dark","y",part="Dial")
            C(.306,y-.091,.161,.056,.024,"silver","y",part="Dial")
            B(.306,y-.107,.193,.008,.007,.036,"ink","Dial")

    elif key=="ER-02":
        R((-.318,0,.083),(.009,0,.083),.049,"rubber","Loom")
        for i in range(5):
            C(-.284+i*.04,0,.083,.053,.013,"steel","x",part="Loom")
        B(.017,0,.083,.155,.168,.143,"dark","Splitter")
        plate(.016,-.084,.092,.115)
        for j in [-1,0,1]:
            p="Socket_"+str(j+2)
            coords=[(.075,j*.042,.081),(.164,j*.091,.081),(.239,j*.145,.081),(.352,j*.17,.081)]
            for a,b in zip(coords,coords[1:]):R(a,b,.018,"blue" if j==0 else "ink",p)
            C(.354,.17*j,.081,.036,.084,"rubber","x",part=p)
            C(.392,.17*j,.081,.044,.025,brass,"x",part=p,n=8)
            C(.442,.17*j,.081,.049,.084,"steel","x",.036,p)
            C(.422,.17*j,.081,.034,.05,"dark","x",part=p)
            for x,y,z in loop(.46,.17*j,.081,.02,4,"x"):
                C(x,y,z,.004,.032,brass,"x",part=p,n=10)
        C(-.363,0,.083,.073,.123,"rubber","x")
        C(-.442,0,.083,.083,.072,"steel","x",.044,n=12)
        C(-.452,0,.083,.042,.071,"ink","x")

    elif key=="ER-03":
        B(0,0,.019,1,.259,.038,"silver")
        for j in S:
            B(0,.113*j,.045,1,.016,.071,"steel")
            C(.46*j,0,.04,.024,.004,"dark")
        for i,x in enumerate(seq(.779,10)):
            color="blue" if i in (0,1) else "yellow" if i==9 else "ivory"
            B(x,0,.149,.081,.377,.181,color,"Block")
            B(x,0,.238,.078,.077,.018,"orange" if i in (2,3,4) else "dark","Link")
            for j in S:
                C(x,.119*j,.241,.029,.014,"dark")
                C(x,.119*j,.249,.023,.012,"silver")
                B(x,.119*j,.256,.036,.006,.005,"ink")
                C(x,.19*j,.146,.026,.008,"ink","y")
        B(0,-.073,.249,.838,.031,.015,"paper")

    elif key=="ER-06":
        B(0,0,.115,1,.232,.23,"dark",b=.018)
        B(0,-.124,.115,.97,.016,.195,"steel","Face")
        for x,c in zip(seq(.82,6),["red","orange","yellow","green","screen","white"]):
            B(x,-.143,.142,.134,.023,.109,"ink","Face")
            B(x,-.163,.144,.112,.027,.086,c,"Lenses",.013)
            B(x,-.14,.059,.107,.013,.033,"paper")
            B(x,-.15,.059,.069,.007,.009,"dark")
            C(x,.135,.089,.04,.05,"rubber","y",.022)
        for s in S:
            B(s*.398,.127,.036,.174,.201,.072,"ink")
            B(s*.398,.211,.061,.174,.102,.117,"ivory")
            for x in seq(.113,3):
                C(s*.398+x,.211,.119,.018,.009,"silver")

    elif key=="ER-07":
        # Two generous coils with moulded breakouts and short patch leads.
        for j in range(3):
            for r,c in [(.349,"rubber"),(.268,"blue")]:
                C(0,0,.028+j*.056,r+.027,.055,c,"z",r-.027,"Coil",48)
        for s in S:
            B(.312*s,0,.085,.146,.049,.17,"orange","Ties")
            B(0,.312*s,.085,.049,.146,.17,"orange","Ties")
            R((s*.221,-.256,.165),(s*.324,-.164,.167),.025,"rubber","Lead")
            R((s*.324,-.164,.167),(s*.434,-.101,.101),.025,"rubber","Lead")
            C(s*.429,-.11,.085,.052,.136,"dark","y",part="Lead")
            C(s*.429,-.181,.085,.061,.057,"silver","y",.042,"Lead",12)
            for x in [-.019,.019]:
                C(s*.429+x,-.214,.085,.008,.053,brass,"y",part="Lead")
        for j,c in enumerate(["red","yellow","green"]):
            R((-.142,-.073+j*.075,.026),(.142,-.073+j*.075,.026),.016,c,"Patch")
            for s in S:
                B(.156*s,-.073+j*.075,.026,.079,.057,.052,"dark","Patch")

    elif key=="HR-01":
        padrails()
        B(-.261,0,.118,.299,.412,.063,"teal")
        B(.214,0,.125,.338,.413,.087,navy)
        C(-.241,0,.286,.177,.226,"teal","x",part="Pump",n=36)
        C(-.378,0,.286,.124,.149,"steel","x",.083,"Pump")
        C(-.451,0,.286,.147,.046,"dark","x",.083,"Pump")
        C(-.251,0,.46,.078,.277,"teal",part="Outlet")
        C(-.251,0,.586,.139,.044,"silver","z",.055,"Outlet")
        C(-.251,0,.585,.055,.048,"ink","z",.047,"Outlet")
        for x,y,z in loop(-.251,0,.61,.106,8):head(x,y,z,.012)
        C(-.052,0,.286,.038,.257,"silver","x",0,"Shaft")
        B(-.035,0,.251,.186,.197,.211,"yellow","Shroud")
        for x in seq(.13,7): B(x-.037,-.1,.277,.009,.006,.118,"dark","Shroud")
        C(.244,0,.286,.145,.37,navy,"x",part="Motor",n=32)
        for x,y,z in loop(.224,0,.286,.144,16,"x"):
            C(x,y,z,.013,.277,"teal","x",part="Motor",n=8)
        C(.426,0,.286,.157,.061,"dark","x",part="Motor")
        C(.463,0,.286,.119,.018,"steel","x",part="Motor")
        for r in [.027,.056,.085,.105]:
            C(.476,0,.286,r,.01,"ink","x",r-.009,"Motor")
        B(.196,0,.444,.128,.132,.069,navy,"Motor")
        eye(-.263,-.118,.393,.042)

    elif key in ("HR-02","HR-07"):
        isolation=key=="HR-07"
        for s in S:
            B(0,.231*s,.026,1,.134,.052,"dark")
            for t in S:
                x,y=.351*t,.231*s
                C(x,y,.093,.091,.096,"rubber")
                for z in (.063,.119):
                    C(x,y,z,.093,.011,"steel")
                C(x,y,.141,.075,.034,"silver")
                for i in S:head(x+i*.105,y,.053,.017)
        if isolation:
            B(0,0,.189,.942,.604,.09,"teal")
            for s in S:
                B(.26*s,0,.369,.115,.462,.289,"dark")
                for t in S:
                    R((.392*s,.205*t,.241),(.329*s,.205*t,.442),.023,"steel")
                    B(.268*s,.221*t,.362,.036,.026,.258,"steel")
            B(0,0,.501,.844,.577,.066,"teal")
            for x in seq(.712,5):
                B(x,0,.541,.132,.534,.018,"silver")
                for s in S:C(x,.201*s,.55,.021,.006,"ink")
        else:
            B(0,0,.191,.908,.566,.076,"steel")
            B(-.086,0,.39,.616,.394,.347,navy,b=.026)
            for x in seq(.489,9):
                B(x-.096,0,.414,.029,.42,.319,"teal")
            C(.228,0,.41,.174,.066,"dark","x")
            C(.274,0,.41,.129,.046,"silver","x")
            C(.366,0,.41,.064,.199,"steel","x",part="Drive")
            B(.39,0,.474,.118,.022,.012,"dark","Drive")
            for x,y,z in loop(.299,0,.41,.1,6,"x"):
                head(x,y,z,.014,"x")
            B(-.052,-.216,.39,.273,.022,.12,"dark")
            plate(-.052,-.232,.39,.224)

    elif key=="HR-03":
        B(0,0,.049,.627,.771,.098,navy)
        B(0,0,.162,.471,.491,.153,"teal")
        C(0,0,.331,.225,.402,"teal","x",part="Housing",n=36)
        B(0,0,.324,.431,.588,.049,navy)
        for s in S:
            for i in S:
                head(s*.222,i*.304,.098,.039)
                head(s*.136,i*.242,.351,.028)
            for x,r,l,c,b in [(.206,.206,.038,"steel",.099),(.236,.168,.033,"dark",.098),
                              (.258,.149,.029,brass,.095),(.281,.121,.026,"rubber",.09)]:
                C(s*x,0,.331,r,l,c,"x",b,"Bearing",32)
        C(0,0,.331,.09,1,"silver","x",part="Shaft",n=32)
        for x,y,z in loop(.23,0,.331,.186,8,"x"):head(x,y,z,.014,"x")
        B(.399,0,.418,.198,.044,.015,"steel","Shaft")
        C(0,0,.556,.032,.071,brass,n=6)
        C(0,0,.599,.013,.023,"silver")

    elif key=="HR-04":
        C(0,0,.224,.106,.85,navy,"x",.078,"Pipe",32)
        for s in S:
            C(s*.412,0,.224,.167,.087,"teal","x",.078,"Pipe",32)
            C(s*.454,0,.224,.152,.017,"rubber","x",.078,"Pipe")
            C(s*.475,0,.224,.167,.05,"silver","x",.078,"Pipe",32)
            for x,y,z in loop(.455*s,0,.224,.134,8,"x"):
                C(x,y,z,.015,.09,"dark","x",n=6)
            B(.26*s,0,.081,.094,.149,.162,"dark")
            B(.26*s,0,.02,.123,.325,.04,"steel")
        C(0,0,.233,.188,.338,"teal",part="Valve",n=32)
        C(0,0,.413,.211,.055,"steel")
        for x,y,z in loop(0,0,.441,.168):head(x,y,z,.014)
        C(0,0,.506,.068,.142,navy)
        C(0,0,.591,.033,.121,brass)
        C(0,0,.687,.261,.035,"orange","z",.228,"Handwheel",40)
        C(0,0,.672,.058,.083,navy,part="Handwheel")
        for v in loop(0,0,.687,.244,5):
            R((0,0,.683),v,.014,"orange","Handwheel")
        head(0,0,.714,.021)

    elif key=="HR-05":
        padrails()
        B(0,0,.151,.748,.432,.111,navy)
        B(0,0,.279,.696,.369,.187,"steel")
        for i,x in enumerate(seq(.552,5)):
            C(x,-.194,.279,.044,.042,brass,"y",n=6)
            C(x,-.233,.279,.03,.064,"ink","y",.018)
            B(x,0,.4,.102,.253,.069,"dark","ValveBank")
            C(x,0,.455,.057,.285,"teal","y",part="ValveBank")
            C(x,-.151,.455,.043,.028,"steel","y",part="ValveBank")
            C(x,-.167,.455,.023,.015,"red" if i%2 else "orange","y",part="ValveBank")
            B(x,.059,.522,.062,.069,.057,"rubber","ValveBank")
            R((x,.059,.544),(x,.225,.557),.013,"ink","Harness")
        R((-.276,.225,.557),(.276,.225,.557),.016,"dark","Harness")
        R((.276,.225,.557),(.368,.191,.197),.018,"dark","Harness")
        for s in S:
            C(.378*s,0,.269,.074,.091,brass,"x",.04,n=6)
            C(.431*s,0,.269,.054,.055,"steel","x",.034)
            for j in S:head(.311*s,.15*j,.374,.014)

    elif key=="HR-06":
        for s in S:
            B(.449*s,0,.029,.102,.504,.058,"steel")
            for t in S:
                B(.45*s,.17*t,.324,.049,.051,.584,"yellow")
                head(.448*s,.218*t,.059,.017)
            eye(.409*s,0,.634,.059)
        rim(.614,.948,.394,.047,.043,"yellow")
        rim(.135,.948,.394,.047,.043,"yellow")
        for s in S:
            for x in seq(.823,22):
                C(x,s*.171,.372,.006,.46,"dark",part="Mesh",n=8)
            for z in seq(.391,11):
                C(0,s*.179,.376+z,.006,.853,"dark","x",part="Mesh",n=8)
            B(0,.188*s,.388,.878,.017,.021,"yellow")
            B(.414*s,0,.614,.069,.321,.039,"yellow")
        for x in seq(.778,11):
            C(x,0,.614,.01,.347,"dark","y",part="Mesh",n=8)
        B(-.264,-.197,.391,.234,.014,.112,"yellow")
        plate(-.264,-.21,.391,.197)

    elif key=="HR-08":
        B(0,0,.038,1,.431,.076,"dark")
        for s in S:
            B(0,.132*s,.096,.948,.072,.054,"silver")
            for x in seq(.874,6):C(x,.132*s,.125,.015,.006,"ink")
            B(.401*s,0,.143,.094,.359,.162,"teal")
            C(.413*s,0,.17,.083,.091,"steel","x",.037)
            C(.452*s,0,.17,.064,.028,brass,"x",.035)
            for j in S:head(.396*s,.128*j,.224,.018)
        C(0,0,.17,.032,.983,"silver","x",part="Guide")
        for x in [-.206,.131]:
            B(x,0,.163,.199,.369,.086,"steel","Shoe")
            B(x,0,.231,.149,.249,.095,navy,"Shoe")
            B(x,0,.293,.167,.113,.042,"steel","Clamp")
            C(x,0,.351,.024,.105,"silver",part="Clamp")
            C(x,0,.41,.046,.044,"dark",part="Clamp",n=6)
            C(x,0,.428,.012,.269,"silver","y",part="Clamp")
            for s in S:C(x,.13*s,.428,.02,.027,"rubber","y",part="Clamp")
    else:
        raise ValueError("Unknown product ID " + key)

