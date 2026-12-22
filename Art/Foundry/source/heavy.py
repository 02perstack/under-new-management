"""Original fabrication-shop recipes for the first thirty Foundry stations.

All layout coordinates below are fractions of the catalogue envelope. Round
features and reliefs use metres. Axes are X along the line, Y toward the back,
Z up. These are visual studies, not certified operating or guarding geometry.
"""
from math import cos, sin, tau


def build(g, row):
    W,D,H = row["size_m"]
    k = int(row["id"][1:])
    if k not in range(30):
        raise ValueError(row["id"])
    sides = (-1,1)
    main = ["teal","237980","477888","256676","207075","teal","2B7080","396E89","257E79","205463",
            "226D7A","447B7B","295A79","2E766C","35698A","356B78","23716A","517777","226881","417A71",
            "206773","2C5B71","2C697B","256674","477C71","397C75","3D786B","347570","2A6684","426F7E"][k]
    trim = "orange" if k in (1,5,7,9,12,14,16,18,20,22,25,28) else "yellow"

    def pt(x,y,z):
        return x*W,y*D,z*H

    def B(x,y,z,w,d,h,c,p="Body",b=.008):
        dims = pt(w,d,h)
        g.box(*pt(x,y,z),*dims,c,b=min(b,min(dims)*.22),part=p)

    def C(x,y,z,r,length,c,a="z",p="Body",n=20):
        g.cyl(*pt(x,y,z),r,length*{"x":W,"y":D,"z":H}[a],c,axis=a,n=n,part=p)

    def R(a,b,r,c,p="Body"):
        g.rod(pt(*a),pt(*b),r,c,part=p)

    def rowx(x,w,N):
        return [x + w*((i+.5)/N-.5) for i in range(N)]

    def pins(x,y,z,w,N=5,p="Body",r=.011):
        for X in rowx(x,w,N):
            g.cyl(X*W,y*D-.002,z*H,r,.009,"silver",axis="y",n=6,part=p)

    def panel(x,y,z,w,h,paint="ivory",vents=0,p="Body"):
        B(x,y,z,w,.012,h,"ink",p)
        B(x,y-.008,z,w*.967,.009,h*.958,paint,p)
        B(x+w*.32,y-.017,z+h*.2,min(.065/W,w*.14),.013,min(.085/H,h*.22),"dark",p)
        for i in range(vents):
            B(x,y-.014,z-h*.33+i*h*.30/vents,w*.65,.006,h*.13/vents,"ink",p,b=.002)

    def feet(x,y,w,d,top,count=2):
        for X in rowx(x,w*1.62,count) if count==2 else rowx(x,w,count):
            for s in sides:
                Y=y+s*d*.395
                B(X,Y,top*.5,min(.21/W,w*.13),min(.20/D,d*.17),top,"rubber")
                B(X,Y,top*.79,min(.25/W,w*.155),min(.24/D,d*.2),top*.4,"steel")

    def chest(x,y,w,d,h,paint=None,doors=2):
        feet(x,y,w,d,.045,4 if w*W>4.5 else 2)
        B(x,y,.065,w*.978,d*.975,.05,"ink")
        B(x,y,(h+.077)/2,w,d,h-.077,paint or main)
        B(x,y,h-.016,w*1.018,d*1.015,.032,"dark")
        if doors:
            for j,X in enumerate(rowx(x,w*.95,doors)):
                panel(X,y-d/2,h*.5+.04,w*.91/doors,(h-.10)*.82,paint or main,4 if j==0 else 0)

    def screen(x,y,z,w=.38,h=.48):
        # x,y,z locate the centre of the rear mounting face. Physical panel sizes.
        X,Y,Z=pt(x,y,z)
        t=min(w,h)
        def item(u,v,a,b,col,layer=1):
            g.box(X+u*w,Y-(.24+layer*.023)*t,Z+v*h,a*w,.026*t,b*h,col,b=.004,part="Console")
        g.box(X,Y-.12*t,Z,w,.24*t,h,"dark",b=.014,part="Console")
        item(0,0,.935,.936,"ivory",0)
        item(0,.14,.83,.53,"ink")
        item(0,.14,.74,.44,"screen",2)
        for i,q in enumerate([.49,.27,.39]):
            item(-.295+q/2,.27-.073*i,q,.023,"77C2BD",3)
        item(.17,-.276,.465,.197,"steel")
        for j in range(2):
            for i in range(4):
                item(.012+.105*i,-.233-j*.088,.073,.055,"dark",2)
        for i,c in enumerate(["red","green"]):
            X1=X+(-.327+.178*i)*w
            g.cyl(X1,Y-.286*t,Z-.26*h,.069*t,.048*t,"yellow" if not i else "ink",axis="y",part="Console")
            g.cyl(X1,Y-.33*t,Z-.26*h,.05*t,.06*t,c,axis="y",part="Console")

    def tower(x,y,base):
        # Unlit lenses. Colour does not assert a live machine state.
        h=min(.36,(1-base)*H)
        r=min(.045,h*.20)
        for p,q,f,col in [(.08,.16,1.25,"ink"),(.305,.29,.38,"steel"),(.54,.18,1,"2B625C"),
                          (.71,.16,1,"A97732"),(.87,.16,1,"853C37"),(.975,.05,1,"ink")]:
            C(x,y,base+p*h/H,r*f,q*h/H,col)

    def rollers(x,y,z,w,d,N,r=.038):
        for s in sides:
            B(x,y+s*d*.47,z-.042,w,.038,.085,main)
        for X in rowx(x,w*.974,N):
            C(X,y,z,r,d*.96,"silver","y","Idlers",12)
            C(X,y-d*.494,z,r*.55,.04,"dark","y","Idlers",8)

    def handwheel(x,y,z,r=.108,p="Adjust"):
        C(x,y+.025,z,r*.26,.105,"dark","y",p)
        for i in range(10):
            def spoke(a,ratio=1):
                return (x+cos(a)*r*ratio/W,y,z+sin(a)*r*ratio/H)
            a=i*tau/10
            R(spoke(a),spoke(a+tau/10),r*.09,"steel",p)
            if i%2==0: R((x,y,z),spoke(a),r*.072,"silver",p)
        C(x+r*.8/W,y-.03,z,r*.13,.064,"rubber","y",p)

    def ring(x,y,z,r,count,rv,length,col,a="z",p="Body"):
        for i in range(count):
            u,v=cos(tau*i/count)*r,sin(tau*i/count)*r
            C(x+(u/W if a!="x" else 0),y+(u/D if a=="x" else v/D if a=="z" else 0),
              z+(v/H if a!="z" else 0),rv,length,col,a,p,8)

    def spindle(x,y,top,span,r,p="Quill"):
        for z,h,f,c in ((.17,.34,1.2,"dark"),(.46,.24,.89,"silver"),(.675,.19,.7,"ink"),
                        (.806,.072,.63,"steel"),(.92,.16,.19,"silver")):
            C(x,y,top-span*z,f*r,span*h,c,"z",p)

    def slots(x,y,z,w,d,num):
        B(x,y,z-.033,w,d,.065,"steel","Table")
        for j in range(num):
            B(x,y+((j+.5)/num-.5)*d,z,w*.99,d*.82/num,.015,"silver","Table",.003)

    def stopper(x,y,z,w):
        B(x,y,z,w,.35,.064,"steel","Vise")
        for s in sides:
            B(x,y+s*.113,z+.065,w,.062,.084,"dark","Vise")
            B(x,y+s*.079,z+.077,w*.98,.011,.056,"silver","Vise")
        C(x,y-.206,z+.037,.029,.126,"silver","y","Vise")
        C(x,y-.28,z+.037,.045,.03,"dark","y","Vise",6)

    # Bar cutting is organised around the feed line at 45 percent of height.
    if k in (0,1):
        chest(.045,.02,.44,.77,.412)
        for s in sides:
            B(.398*s,.04,.213,.032,.4,.414,"dark")
            B(.398*s,.04,.025,.073,.49,.05,"rubber")
            rollers(.351*s,.02,.442,.276,.43,5 if k==0 else 4)
            R((.398*s,-.11,.18),(.22*s,-.11,.383),.022,"steel")
        B(.035,.025,.442,.43,.615,.062,"steel")
        stopper(.085,0,.49,.115)
        if k==0:
            for x in [-.19,.225]:
                C(x,.261,.688,.046,.58,"silver")
                C(x,.261,.673,.073,.277,main,"z","SawFrame")
            B(.019,.112,.853,.577,.35,.221,"ivory","SawFrame",.045)
            for x in [-.194,.232]:
                C(x,.038,.786,.232,.405,main,"y","SawFrame",32)
                C(x,-.17,.786,.169,.023,"dark","y","SawFrame",32)
                C(x,-.184,.786,.152,.022,main,"y","SawFrame",32)
                C(x,-.204,.786,.043,.025,"steel","y","SawFrame")
                ring(x,-.198,.786,.133,6,.012,.016,"silver","y","SawFrame")
            for x in [-.101,.154]:
                B(x,-.045,.739,.041,.22,.23,"dark","SawFrame")
                B(x,-.118,.69,.049,.22,.088,trim,"SawFrame")
            B(.025,-.1,.653,.274,.006,.023,"steel","Band")
            B(.018,-.077,.885,.248,.022,.025,trim,"SawFrame")
            screen(.121,-.368,.302,.31,.24)
        else:
            B(-.056,.283,.658,.113,.199,.433,main)
            C(-.053,.239,.824,.126,.22,"dark","x","Head")
            B(-.053,.09,.783,.113,.449,.129,main,"Head")
            C(-.057,-.08,.712,.233,.037,"silver","x","Blade",40)
            C(-.057,-.08,.753,.218,.095,trim,"x","Head",32)
            C(-.113,-.08,.752,.07,.028,"dark","x","Head")
            R((-.05,.057,.816),(.108,-.319,.942),.021,"steel","Head")
            R((.108,-.319,.942),(.235,-.319,.942),.03,"rubber","Head")
            for i in range(6):
                B(.054-i*.024,.243,.881,.007,.165,.014,"steel","Head")
            handwheel(.084,-.36,.528,.078)
            screen(-.093,-.365,.249,.26,.184)

    elif k==2:  # Sliding table panel saw, fence, outboard support, hood and hose
        chest(.061,.008,.29,.52,.606)
        for x in [-.39,.385]:
            for s in sides:
                B(x,s*.274,.31,.018,.032,.62,"dark")
                B(x,s*.274,.016,.029,.065,.032,"rubber")
        B(.011,.055,.641,.855,.64,.079,"steel")
        for y in [-.32,-.18]:
            B(-.038,y,.631,.904,.034,.08,main)
            B(-.038,y,.67,.89,.018,.019,"silver")
        for j in range(7):
            B(-.078,-.335+.027*j,.689,.79,.023,.049,"silver","Slide")
        for x in [-.352,.347]:
            B(x,-.07,.678,.019,.812,.082,"dark","Fence")
        B(.147,.218,.729,.566,.029,.092,"ivory","Fence")
        B(-.061,-.123,.684,.119,.025,.013,"ink")
        C(-.061,-.123,.629,.212,.006,"silver","y","Blade",32)
        B(.055,.24,.825,.018,.026,.30,main)
        R((.055,.24,.957),(-.057,-.083,.957),.043,"dark")
        B(-.061,-.123,.826,.109,.052,.121,trim,"Hood",.03)
        R((-.061,-.122,.874),(-.057,-.083,.957),.045,"steel")
        for i in range(5):
            B(-.061+(i-2)*.015,-.15,.855,.008,.006,.02,"ink","Hood")
        screen(.217,-.283,.487,.31,.21)

    elif k in (3,4,10,11):
        # Shears, brake and folding beam. Each has a different tool line.
        manual=k==3
        bend=k in (10,11)
        gap=.367 if k==10 else .462 if k==4 else .52
        chest(0,.043,.879,.526,gap-.037,main,0 if manual else 3)
        for s in sides:
            X=.44*s
            B(X,.103,.445,.092,.653,.857,main)
            B(X,.053,.034,.112,.781,.068,"dark")
            B(X,-.237,.489,.061,.04,.713,"ivory")
            for z in [.268,.71]:
                C(X,-.262,z,.019 if manual else .042,.023,"steel","y")
            if not manual:
                B(X,.115,.894,.101,.593,.131,"dark")
                C(X,.054,.941,.128,.118,"steel")
        B(0,-.146,gap-.019,.851,.2,.046,"steel")
        B(0,-.234,gap+.002,.828,.04,.021,"silver")
        if manual:
            B(.006,-.099,.605,.811,.078,.105,"dark","Shear")
            B(.006,-.11,.548,.811,.026,.036,"silver","Shear")
            pins(.006,-.138,.602,.775,7,"Shear",.009)
            C(-.376,-.207,.63,.064,.178,trim,"y","Shear")
            R((-.376,-.206,.626),(.267,-.206,.899),.023,main,"Shear")
            R((.267,-.206,.899),(.454,-.206,.975),.026,"rubber","Shear")
            B(0,-.33,.502,.805,.262,.042,"steel")
            for x in rowx(0,.75,6):
                B(x,-.33,.524,.002,.238,.002,"dark")
        else:
            B(0,.062,.839,.937,.557,.264,"ivory")
            B(0,-.225,.869,.872,.025,.051,main)
            B(-.342,-.244,.87,.125,.024,.077,"dark")
            pins(0,-.223,.743,.803,12)
            height=.178 if k==10 else .127
            B(0,-.078,.763-height*.5,.79,.3,height,main,"Ram")
            B(0,-.232,.763-height+.025,.79,.023,.042,trim,"Ram")
            if k==10:
                B(0,-.181,.536,.80,.077,.113,"steel","Ram")
                for x in rowx(0,.772,14):
                    B(x,-.224,.54,.052,.031,.069,"dark","Ram")
                    pins(x,-.243,.54,.042,2,"Ram")
                    B(x,-.18,.467,.054,.027,.074,"silver","Ram",.003)
                for y in [-.194,-.155]:
                    B(0,y,.389,.78,.022,.043,"dark")
            elif k==4:
                B(0,-.145,.583,.796,.067,.125,"steel","Ram")
                for x in rowx(0,.78,12):
                    C(x,-.23,.564,.044,.113,"dark","z","Clamps")
                    C(x,-.23,.506,.035,.043,"silver","z","Clamps")
                B(0,-.262,.609,.801,.029,.036,trim)
                for x in rowx(0,.796,32):
                    B(x,-.269,.557,.004,.015,.093,trim)
            else:
                for x in rowx(0,.787,13):
                    B(x,-.153,.596,.058,.149,.102,"silver","Ram")
                B(0,-.306,.515,.831,.155,.066,main,"FoldingApron")
                B(0,-.392,.519,.818,.018,.035,trim,"FoldingApron")
                pins(0,-.402,.519,.76,13,"FoldingApron")
                for s in sides:
                    C(.435*s,-.26,.51,.116,.082,"steel","x","FoldingApron")
            if k!=11:
                for x in [-.31,-.055,.225]:
                    B(x,-.343,gap-.028,.052,.286,.057,"dark")
                    B(x,-.343,gap,.042,.285,.014,"silver")
                    R((x,-.21,gap-.117),(x,-.432,gap-.049),.026,main)
            R((.433,-.175,.781),(.434,-.328,.781),.045,"dark")
            R((.434,-.328,.781),(.434,-.328,.605),.036,"steel")
            screen(.427,-.326,.606,.355,.506)
            B(.295,-.415,.026,.063,.111,.052,"dark")
            B(.295,-.418,.058,.057,.102,.022,trim)
            B(.295,-.477,.033,.044,.036,.01,"rubber")

    elif k in (5,6,7,8):
        # Split bed laser, downdraft table, water bath and spoilboard router.
        laser=k==5
        X=-.228 if laser else -.045
        width=.505 if laser else .845
        level=.417 if laser else .454 if k==6 else .407
        chest(X,.012,width,.786,level-.049,main,4)
        B(X,.012,level-.039,width,.799,.046,"dark")
        if k==7:
            B(X,.012,level-.016,width*.98,.77,.019,"416979")
            for y in (-.346,.365):
                B(X,y,level,width,.054,.124,"silver")
        if k==8:
            B(X,0,level-.009,width,.705,.034,"wood")
            for x in rowx(X,width,14):
                B(x,0,level+.009,.005,.7,.004,"ink")
        else:
            for x in rowx(X,width*.96,32):
                B(x,.012,level-.002,.004,.715,.066,"steel",b=.002)
        for s in sides:
            B(X,s*.383,level+.024,width,.058,.13,"ivory")
            B(X,s*.383,level+.096,width,.029,.021,"silver")
        # The enclosed laser's loading pallet is on the right.
        if laser:
            chest(.251,.014,.455,.786,.357,"dark",3)
            B(.251,0,.377,.455,.785,.049,"ink")
            for x in rowx(.251,.44,25):
                B(x,0,.406,.003,.719,.05,"steel","Pallet",.002)
            for s in sides:
                B(.251,.38*s,.409,.463,.041,.072,trim,"Pallet")
            for xx in (-.459,-.008):
                for yy in (-.357,.367):
                    B(xx,yy,.711,.037,.092,.564,"ivory")
            B(X,.358,.712,width,.11,.541,main)
            B(X,.006,.958,width,.811,.072,"ivory")
            B(X,-.381,.899,width,.08,.126,main)
            B(X,-.399,.504,width,.053,.136,"ivory")
            for j in (-1,1):
                xx=X+j*.097
                p="DoorL" if j<0 else "DoorR"
                B(xx,-.391,.702,.192,.029,.282,"ink",p)
                B(xx,-.409,.702,.18,.017,.25,"154341",p)
                B(xx,-.423,.812,.174,.007,.012,"418880",p)
                B(xx-j*.084,-.436,.692,.006,.022,.138,"silver",p)
                B(xx,-.425,.874,.172,.009,.013,trim)
            screen(-.026,-.407,.704,.397,.437)
            tower(-.011,-.28,.895)
        else:
            xx=.094
            for s in sides:
                B(xx,s*.385,level+.214,.124,.091,.21,"dark","Gantry")
                B(xx,s*.421,level+.22,.086,.031,.179,main,"Gantry")
                pins(xx,s*.421-.017,level+.242,.073,4,"Gantry")
            B(xx,0,level+.324,.077,.84,.123,"ivory","Gantry")
            B(xx-.039,0,level+.325,.015,.773,.049,"steel","Gantry")
            B(xx,-.431,level+.303,.089,.036,.045,trim,"Gantry")
            B(xx-.061,-.111,level+.326,.044,.092,.207,main,"Carriage")
            spindle(xx-.066,-.111,level+.238,.206,.09 if k==8 else .058)
            if k==7:
                for s in sides:
                    C(xx+.043,s*.326,.812,.038,.295,"dark","z","Gantry")
                C(xx+.043,0,.955,.027,.658,"silver","y","Gantry")
                R((xx+.043,-.116,.954),(xx-.064,-.116,.852),.026,"silver","Carriage")
                C(.409,.201,.36,.236,.588,"steel")
                C(.409,.201,.648,.253,.038,"dark")
                C(.409,.201,.701,.092,.08,trim)
                R((.408,.201,.735),(.408,.325,.735),.028,"steel")
                R((.408,.325,.735),(.408,.325,.512),.028,"steel")
            elif k==8:
                C(xx-.069,-.111,.524,.178,.083,trim,"z","BrushSkirt")
                C(xx-.069,-.111,.471,.168,.048,"rubber","z","BrushSkirt")
                path=[(.024,-.111,.738),(.034,-.117,.89),(.104,-.065,.95),(.164,.104,.93),(.198,.279,.715),(.19,.352,.514)]
                for a,b in zip(path,path[1:]): R(a,b,.086,"dark","Extraction")
                for p in path[1:-1]: C(*p,.095,.04,"steel","z","Extraction")
            else:
                for i in range(18):
                    B(-.34+i*.024,.357,.59,.021,.039,.056,"ink","CableChain")
                R((xx,.32,.804),(xx,.151,.964),.028,"dark","CableChain")
                R((xx,.151,.964),(xx-.063,-.111,.84),.028,"dark","CableChain")
            B(.402,-.321,.278,.124,.209,.553,main)
            panel(.402,-.431,.296,.109,.357,"ivory",6)
            B(.402,-.359,.615,.035,.063,.166,"dark")
            screen(.402,-.365,.687,.4,.419)

    elif k==9:
        # Rotary chucks, loading fingers, laser housing and outfeed.
        chest(0,.065,.955,.623,.324,main,6)
        for s in sides:
            B(0,.067+s*.228,.354,.942,.043,.064,"steel")
        for xx in [-.421,-.13,.075,.396]:
            B(xx,.066,.483,.041,.516,.239,"ivory","ChuckSlide")
            C(xx,.065,.612,.431,.049,"dark","x","ChuckSlide",32)
            for s in sides:
                C(xx+.025*s,.065,.612,.333,.006,"silver","x","Chuck",32)
                C(xx+.029*s,.065,.612,.221,.003,"ink","x","Chuck")
                for t in range(4):
                    B(xx+.032*s,.065+cos(t*tau/4)*.087,.612+sin(t*tau/4)*.121,.007,.043,.064,"steel","Chuck")
        for xx in rowx(-.228,.46,6):
            B(xx,-.322,.367,.019,.31,.042,"silver","Loader")
            R((xx,-.452,.389),(xx,-.161,.509),.038,trim,"Loader")
            C(xx,-.437,.435,.043,.015,"dark","x","Loader")
        B(.232,.063,.649,.235,.789,.628,"ivory")
        B(.232,-.343,.641,.204,.054,.518,main)
        B(.211,-.377,.651,.14,.044,.332,"dark","Door")
        B(.211,-.406,.651,.126,.019,.277,"154341","Door")
        B(.145,-.425,.626,.004,.023,.223,"silver","Door")
        B(.232,-.385,.865,.215,.027,.022,trim)
        screen(.306,-.379,.61,.422,.536)
        tower(.313,.118,.938)

    elif k==12:
        chest(0,.101,.533,.687,.361,main)
        for s in sides:
            for y in [-.312,.282]:
                B(s*.396,y,.194,.039,.046,.378,"dark")
                B(s*.396,y,.016,.071,.069,.032,"steel")
            B(s*.336,0,.365,.274,.745,.067,"ivory")
            for j in range(11):
                B(s*.336,-.327+j*.063,.409,.263,.048,.026,"dark")
            R((s*.268,.255,.281),(s*.398,.255,.112),.046,main)
        B(-.036,.289,.659,.486,.286,.662,main)
        B(-.035,.099,.843,.458,.618,.223,"ivory")
        B(-.035,-.218,.795,.447,.028,.059,trim)
        pins(-.035,-.235,.844,.42,13)
        for z in (.406,.597):
            C(-.042,-.069,z,.824,.066,"steel","z","Turret",40)
            C(-.042,-.069,z+.026,.757,.032,"dark","z","Turret",40)
            ring(-.042,-.069,z+.051,.659,18,.075,.054,"silver","z","Turret")
            ring(-.042,-.069,z+.081,.659,18,.043,.017,"ink","z","Turret")
        spindle(-.04,-.208,.756,.202,.128,"Punch")
        B(.257,.209,.714,.091,.202,.551,"ivory")
        panel(.257,.105,.715,.078,.423,main,7)
        B(.394,-.345,.486,.033,.033,.166,"steel")
        screen(.394,-.364,.629,.452,.519)
        tower(.107,.14,.91)

    elif k in (13,14,18):
        # Open throat, straight-sided stamp press and shop H-frame press.
        hydraulic=k==18
        crown=.806 if hydraulic else .849
        bed=.351 if k==13 else .304
        if hydraulic:
            for s in sides:
                B(.34*s,0,.029,.149,.879,.058,main)
                for j in sides:
                    R((.34*s,j*.327,.06),(.34*s,j*.098,.264),.028,"dark")
        else:
            chest(0,.024,.855,.724,bed-.051,main)
        if k==13:
            B(0,.242,.552,.559,.336,.811,main)
            for s in sides:
                B(s*.232,.134,.524,.091,.229,.66,"dark")
                C(s*.301,.146,.772,.342,.128,"ink","x","Flywheel",32)
                C(s*.372,.146,.772,.278,.044,trim,"x","Flywheel",32)
                C(s*.398,.146,.772,.087,.041,"dark","x","Flywheel")
                ring(s*.396,.146,.772,.181,6,.047,.012,"dark","x","Flywheel")
        else:
            for s in sides:
                x=s*.34
                B(x,0,.44,.126,.426,.769,main)
                B(x,-.221,.46,.089,.018,.672,"dark")
                if hydraulic:
                    for i in range(12):
                        C(x,-.237,.122+i*.043,.029,.021,"steel","y")
                    C(x,-.277,.261,.046,.143,"silver","y")
                else:
                    for j in sides:
                        C(x,j*.229,.541,.081,.792,"silver")
                        C(x,j*.229,.749,.118,.084,"dark")
                    B(x,-.245,.486,.029,.039,.35,trim)
        B(0,.017,crown,.793 if k!=13 else .508,.611,.127 if hydraulic else .237,"ivory")
        B(0,-.298,crown-.026,.752 if k!=13 else .482,.028,.053,main)
        pins(0,-.317,crown+.018,.718 if k!=13 else .439,9)
        B(0,0,bed-.017,.879,.614,.106,main)
        B(0,-.083,bed+.057,.539,.426,.049,"steel")
        for x in rowx(0,.509,5):
            B(x,-.089,bed+.089,.081,.403,.017,"silver")
        if hydraulic:
            C(0,-.052,.844,.201,.288,"dark")
            C(0,-.052,.968,.219,.034,trim)
            C(0,-.052,.635,.112,.2,"silver","z","Ram")
            C(0,-.052,.543,.129,.037,"dark","z","Ram")
            R((.071,-.053,.92),(.348,-.053,.92),.022,"ink")
            R((.348,-.053,.92),(.348,-.053,.853),.022,"ink")
            C(.233,-.315,.819,.076,.057,"steel","y")
            C(.233,-.348,.819,.064,.014,"paper","y")
            R((.233,-.357,.819),(.218,-.357,.831),.004,"ink")
            B(.422,.02,.39,.099,.241,.312,"dark")
            R((.422,-.103,.507),(.422,-.249,.624),.017,"steel")
            R((.422,-.249,.624),(.422,-.292,.662),.026,"rubber")
        else:
            B(0,-.082,.651,.448,.417,.189,main,"Ram")
            B(0,-.088,.554,.465,.429,.041,"steel","Ram")
            B(0,-.293,.623,.405,.017,.081,trim,"Ram")
            pins(0,-.306,.626,.379,7,"Ram")
            B(0,-.101,.513,.248,.22,.051,"dark","Punch")
            if k==14:
                for s in sides:
                    B(s*.419,.059,.568,.047,.553,.571,"ivory")
                    panel(s*.419,-.22,.559,.041,.378,main,6)
                C(0,.175,.953,.168,.587,"steel","x")
            screen(.31,-.307,.314,.284,.304)
            B(0,-.432,.025,.195,.129,.05,"dark")
            B(0,-.439,.057,.173,.114,.016,trim)

    elif k==15:
        chest(0,0,.941,.754,.414,main,6)
        for j,x in enumerate(rowx(-.051,.749,9)):
            for s in sides:
                B(x,s*.287,.604,.032,.103,.394,"dark")
                B(x,s*.287,.812,.044,.128,.05,main)
                C(x,s*.287,.872,.04,.098,"silver")
            for z in [.524,.695]:
                C(x,0,z,.066,.815,"silver","y","Rolls")
                C(x,-.385,z,.091,.086,main,"y","Rolls")
                C(x,0,z,.111,.439,"steel","y","Rolls")
                for s in sides:
                    C(x,s*(.174-j*.011),z,.127,.053,trim,"y","Rolls")
        B(.401,0,.652,.081,.714,.487,"ivory")
        B(.401,-.371,.664,.071,.043,.092,main)
        C(.401,.037,.912,.146,.155,"dark")
        screen(.398,-.402,.524,.288,.315)

    elif k in (16,17,19):
        chest(0,.045,.857,.702,.506 if k!=17 else .364,main,3)
        if k==16:
            for s in sides:
                B(-.114,.089+.167*s,.534,.618,.048,.056,"silver")
            B(-.256,.083,.618,.139,.463,.134,"ivory","Feeder")
            C(-.214,.077,.714,.145,.165,"steel","x","Feeder")
            C(-.128,.077,.714,.11,.029,"dark","x","Chuck")
            C(-.111,.077,.714,.064,.009,"ink","x","Chuck")
            B(.262,-.085,.558,.164,.553,.103,main,"BendArm")
            B(.202,-.211,.674,.218,.163,.148,"steel","BendArm")
            B(.202,-.124,.694,.194,.041,.109,"dark","BendArm")
            for z,r,h,c in [(.643,.208,.087,"steel"),(.715,.173,.083,"dark"),(.776,.209,.061,"silver"),(.824,.096,.047,main)]:
                C(.286,.087,z,r,h,c,"z","Die")
            ring(.286,.087,.811,.155,8,.015,.014,"dark","z","Die")
            B(.402,.031,.563,.059,.433,.115,trim)
            B(-.379,-.251,.615,.042,.069,.25,"steel")
            screen(-.377,-.278,.761,.338,.29)
        elif k==17:
            B(0,.117,.55,.72,.464,.466,main)
            B(0,.118,.768,.284,.472,.425,"ivory")
            B(0,-.123,.722,.229,.044,.468,"ink")
            for x,z in [(-.211,.509),(.211,.509),(0,.754)]:
                p="TopRoll" if x==0 else "BottomRolls"
                C(x,-.205,z,.11,.422,"steel","y",p)
                for y,r,length,c in [(-.179,.215,.052,"silver"),(-.273,.166,.166,"dark"),
                                     (-.364,.208,.046,"silver"),(-.392,.123,.034,trim),(-.419,.061,.04,"steel")]:
                    C(x,y,z,r,length,c,"y",p,24)
                ring(x,-.415,z,.098,6,.013,.021,"dark","y",p)
            for s in sides:
                C(.406*s,-.233,.514,.086,.224,"silver")
                C(.406*s,-.233,.635,.092,.033,"dark")
            screen(.267,-.329,.218,.328,.247)
        else:
            C(.053,.018,.713,.318,.458,main,"y","DieHousing",32)
            for y,r,l,c in [(-.231,.291,.079,"steel"),(-.286,.226,.06,"ink"),
                            (-.329,.187,.063,"silver"),(-.37,.099,.026,"black")]:
                C(.053,y,.713,r,l,c,"y","DieHousing",32)
            ring(.053,-.275,.713,.262,12,.014,.021,"ink","y")
            for i in range(8):
                a=i*tau/8
                R((.053+.092*cos(a)/W,-.387,.713+.092*sin(a)/H),
                  (.053+.173*cos(a)/W,-.387,.713+.173*sin(a)/H),.009,"dark","Jaws")
            B(-.28,.048,.624,.181,.482,.248,"ivory")
            for x in rowx(-.28,.135,6):
                B(x,-.198,.62,.009,.017,.149,"dark")
            screen(.285,-.317,.39,.215,.18)

    elif k in (20,21,22,23):
        # Sheet-metal enclosures. Different door patterns and roof drives.
        lathe=k==23
        count={20:2,21:2,22:3,23:1}[k]
        middle={20:-.05,21:.028,22:-.047,23:-.071}[k]
        span={20:.502,21:.45,22:.584,23:.471}[k]
        roof=.845 if not lathe else .882
        feet(0,.031,.91,.775,.056,3)
        B(0,.032,.114,.913,.748,.132,"dark")
        B(0,.032,.206,.94,.819,.117,main)
        B(0,.043,.523,.929,.736,.601,"ivory")
        B(0,.023,roof-.044,.944,.797,.113,main)
        B(0,.017,roof+.012,.93,.771,.018,"steel")
        B(0,-.385,.238,.917,.039,.047,"ink")
        B(0,-.389,roof-.057,.901,.034,.02,trim)
        for j in sides:
            for t in range(3):
                B(.466*j,.018+t*.114,.526,.011,.109,.452,"steel")
                B(.472*j,.018+t*.114,.526,.008,.104,.445,"ivory")
            for z in range(7):
                B(.478*j,.012,.422+.026*z,.006,.068,.012,"ink")
        left=middle-span/2
        right=middle+span/2
        for a,b in [(-.469,left),(right,.469)]:
            x,w=(a+b)/2,b-a
            B(x,-.358,.522,w,.094,.54,"ivory")
            panel(x,-.408,.521,w*.9,.433,main if (a<0 and k==21) else "ivory",7)
        B(middle,-.364,.525,span,.065,.538,"dark")
        for j,x in enumerate(rowx(middle,span,count)):
            w=span/count
            p="Access_"+str(j)
            B(x,-.402,.519,w*.975,.038,.514,main if k in (20,23) else "ivory",p,.014)
            size=.274 if lathe else .329 if k==22 else .248
            B(x,-.426,.556,w*.839,.014,size,"rubber",p,.014)
            B(x,-.435,.556,w*.778,.01,size-.023,"glass",p,.012)
            B(x,-.441,.556+size*.362,w*.746,.003,.012,"598891",p,.002)
            B(x,-.441,.556-size*.393,w*.746,.003,.006,"244651",p,.002)
            pins(x,-.427,.303,w*.874,5,p)
            if count==3 and j==1: continue
            X=x+w*.436*(1 if j==0 else -1)
            for z in (.425,.62):
                B(X,-.44,z,.014,.042,.02,"dark",p)
            C(X,-.461,.523,.019,.221,"silver","z",p)
        B(.363,-.418,.581,.072,.044,.214,"dark")
        screen(.364,-.424,.584,.365 if lathe else .456,.59 if lathe else .65)
        B(-.379,-.43,.724,.131,.02,.059,"ink")
        for i in range(3):
            B(-.413+i*.024,-.443,.724,.016,.006,.023,trim if i==0 else "ivory")
        tower(.36,.195,roof+.02)
        if k==20:
            B(-.021,.127,.912,.254,.353,.164,"dark")
            B(-.021,.013,.934,.229,.256,.129,"ivory")
            for x in rowx(-.021,.19,11):
                B(x,-.12,.929,.009,.015,.08,"ink")
            C(-.281,.151,.891,.331,.071,"steel","z","ToolCarousel",32)
            ring(-.281,.151,.94,.251,12,.039,.041,"dark","z","ToolCarousel")
        elif k==21:
            B(-.342,.061,.784,.225,.619,.391,main)
            B(-.342,-.248,.926,.207,.033,.099,"ivory")
            for x in rowx(-.342,.192,7):
                B(x,-.271,.916,.019,.012,.029,"dark")
            C(.11,.096,.887,.653,.061,"dark","z","PalletIndex",40)
            C(.11,.096,.924,.565,.026,"steel","z","PalletIndex",40)
            ring(.11,.096,.943,.453,12,.048,.024,"ink","z","PalletIndex")
        elif k==22:
            B(0,.083,.88,.467,.457,.083,"dark")
            C(0,.021,.921,.443,.085,"steel","z","TiltHead",32)
            C(0,.021,.974,.267,.04,main,"z","TiltHead")
            ring(0,.021,.965,.34,10,.026,.021,"dark","z","TiltHead")
            for s in sides:
                B(s*.365,-.048,.892,.113,.392,.058,"ivory")
                for y in range(6):
                    B(s*.365,-.174+y*.051,.923,.082,.026,.011,"ink")
        else:
            C(0,.209,.934,.119,.474,"steel","x")
            for x in [-.181,.182]:
                B(x,.207,.918,.031,.176,.093,"dark")
            for x in rowx(-.01,.643,12):
                B(x,-.379,.201,.041,.014,.022,"dark")

    elif k==24:
        for x in [-.327,.309]: chest(x,.029,.235,.6,.424,main,1)
        B(0,0,.454,.935,.725,.102,"dark")
        for s in sides:
            B(0,.142*s,.528,.911,.059,.047,"silver")
        B(-.322,.006,.713,.266,.591,.371,main)
        panel(-.322,-.294,.708,.244,.288,"ivory",0)
        for x in [-.382,-.31,-.264]:
            C(x,-.321,.724,.036,.058,"dark","y","Gears")
            R((x,-.35,.724),(x+.017,-.364,.791),.008,"steel","Gears")
            C(x+.017,-.364,.791,.021,.036,"ink","y","Gears")
        C(-.147,0,.727,.185,.087,"steel","x","Chuck",32)
        C(-.103,0,.727,.147,.015,"dark","x","Chuck",32)
        C(-.095,0,.727,.044,.012,"ink","x","Chuck")
        for i in range(3):
            a=i*tau/3
            B(-.087,cos(a)*.104,.727+sin(a)*.068,.029,.066,.051,"silver","Chuck")
        B(.336,.02,.637,.166,.381,.186,main,"Tailstock")
        C(.336,.006,.727,.101,.186,"ivory","x","Tailstock")
        C(.235,.006,.727,.049,.082,"silver","x","Tailstock")
        C(.451,.006,.727,.088,.023,"dark","x","Tailstock")
        for z in [.407,.472]:
            C(.107,-.301,z,.021,.671,"silver","x","Feed")
        B(.081,-.035,.567,.203,.603,.083,"steel","Saddle")
        B(.081,-.306,.484,.18,.094,.167,main,"Saddle")
        B(.08,-.011,.639,.129,.42,.076,"ivory","Slide")
        B(.067,0,.703,.087,.211,.075,"dark","Post")
        C(.067,0,.758,.042,.071,"silver","z","Post")
        R((.067,0,.776),(.111,-.132,.798),.011,"ink","Post")
        handwheel(.068,-.399,.479,.082,"Feed")
        handwheel(.131,-.292,.636,.05,"Slide")
        B(.033,.343,.667,.583,.041,.323,main)
        B(.033,.314,.82,.58,.032,.022,"steel")

    elif k in (25,26):
        radial=k==25
        x=-.333 if radial else 0
        y=.118 if radial else .272
        tx=.142 if radial else 0
        ty=-.031 if radial else -.128
        r=.193 if radial else .063
        if radial:
            chest(0,.038,.906,.842,.144,"dark",0)
            slots(.134,.017,.181,.549,.687,8)
            B(.144,.034,.273,.311,.545,.185,main)
            slots(.144,.02,.38,.327,.566,6)
        else:
            chest(0,.024,.817,.799,.407,main,2)
            slots(0,-.038,.45,.753,.643,5)
            stopper(0,-.069,.479,.26)
        for z,f,h,c in [(.188,1.36,.102,"dark"),(.526,1,.687,"silver"),(.824,1.07,.093,main),
                        (.903,.784,.082,"dark"),(.956,.737,.031,"steel")]:
            if radial or z>.2: C(x,y,z,r*f,h,c)
        if radial:
            C(x,y,.683,r*1.32,.226,main,"z","Swing")
            B(.017,.118,.707,.743,.267,.165,main,"Swing")
            for z in [.651,.75]:
                B(.024,-.024,z,.725,.044,.027,"silver","Swing")
            for X in rowx(.02,.717,11):
                B(X,.116,.798,.014,.219,.023,"dark","Swing")
        else:
            B(0,.081,.812,.433,.681,.152,main)
            B(0,.048,.904,.464,.756,.062,"ivory")
            B(0,.048,.942,.431,.727,.019,"dark")
        B(tx,ty,.719,.242 if radial else .355,.334,.206,"ivory","Head")
        C(tx,ty,.843,.124 if radial else .088,.095,"dark","z","Head")
        spindle(tx,ty,.643,.211 if radial else .09,.083 if radial else .061)
        for i in range(3):
            a=i*tau/3
            q=(tx+.142 if radial else tx+.206,ty,.703)
            tip=(q[0],ty+.226*cos(a),.703+.115*sin(a))
            R(q,tip,.012,"steel","Feed")
            C(*tip,.029,.022,"rubber","x","Feed")
        C(tx+.121 if radial else tx+.179,ty,.703,.061,.091,"dark","x","Feed")
        screen(tx,ty-.181,.739,.319 if radial else .253,.205)
        if radial: handwheel(.076,-.274,.68,.11,"Swing")
        else:
            for j in sides:
                B(.23*j,-.129,.615,.022,.401,.261,"glass","Guard")
            B(0,-.331,.692,.481,.042,.029,trim,"Guard")

    elif k in (27,28):
        edm=k==28
        chest(0,.075,.875,.648,.413,main,3)
        B(-.04,.268,.657,.376,.302,.568,"ivory")
        B(-.04,.108,.661,.299,.055,.52,"dark")
        for x in [-.126,.05]:
            B(x,.076,.704,.037,.022,.429,"silver")
        if edm:
            B(-.053,.029,.829,.269,.377,.154,main,"UpperArm")
            spindle(-.063,-.109,.767,.105,.069,"WireGuide")
            C(-.063,-.109,.54,.003,.252,"silver","z","Wire")
            B(-.055,-.068,.431,.597,.518,.102,"steel","Tank")
            for s in sides:
                B(-.055+s*.287,-.07,.557,.029,.518,.184,"ivory","Tank")
                B(-.055,-.07+s*.245,.557,.565,.031,.184,"ivory","Tank")
            B(-.055,-.328,.557,.561,.023,.142,"dark","TankDoor")
            B(-.055,-.343,.566,.527,.012,.089,"glass","TankDoor")
            B(-.055,-.339,.646,.597,.036,.021,"silver","TankDoor")
            C(-.347,.131,.746,.199,.135,"steel","y","WireSpool",32)
            B(-.259,.204,.718,.221,.039,.236,main)
            for y in [.068,.191]:
                C(-.347,y,.746,.233,.021,"dark","y","WireSpool",32)
            C(-.347,.045,.746,.087,.051,trim,"y","WireSpool")
            ring(-.347,.049,.746,.157,8,.036,.017,"steel","y","WireSpool")
            B(.344,-.11,.611,.201,.214,.538,"ivory")
            screen(.344,-.226,.696,.459,.623)
            tower(.347,-.012,.87)
        else:
            B(-.026,-.071,.452,.781,.405,.093,"dark","Table")
            slots(-.016,-.089,.541,.727,.319,14)
            C(-.041,.012,.738,.226,.271,"dark","y","Head")
            C(-.041,-.142,.708,.231,.071,"steel","y","Wheel",40)
            C(-.041,-.142,.762,.216,.113,main,"y","Head",40)
            C(-.041,-.203,.742,.101,.031,"dark","y","Head")
            C(-.041,-.222,.742,.037,.011,"silver","y","Head")
            ring(-.041,-.218,.742,.076,6,.012,.016,"silver","y","Head")
            R((.108,.028,.802),(.108,-.174,.693),.017,"blue")
            R((.108,-.174,.693),(.044,-.16,.604),.015,trim)
            handwheel(-.225,-.319,.316,.109,"Traverse")
            handwheel(-.065,-.319,.316,.094,"Infeed")
            B(.27,.122,.586,.043,.043,.436,"dark")
            B(.27,-.076,.79,.039,.412,.039,"dark")
            screen(.27,-.287,.776,.382,.294)

    elif k==29:
        # Floor-type horizontal boring mill with a rotary work table and facing head.
        chest(0,.009,.94,.758,.129,"dark",0)
        for y in [-.272,.269]:
            B(0,y,.147,.923,.069,.048,"silver")
        B(.121,0,.182,.479,.656,.075,main,"Slide")
        C(.127,.011,.234,1.232,.049,"dark","z","Rotary",40)
        C(.127,.011,.265,1.141,.04,"steel","z","Rotary",40)
        ring(.127,.011,.285,1.051,24,.034,.012,"ink","z","Rotary")
        slots(.127,.011,.344,.349,.466,11)
        B(-.331,.018,.561,.202,.409,.863,main)
        B(-.331,.018,.963,.22,.436,.062,"ivory")
        for y in [-.138,.177]:
            B(-.227,y,.585,.029,.058,.759,"silver")
        B(-.33,-.201,.546,.143,.039,.713,"dark")
        for i in range(23):
            B(-.331,-.226,.225+i*.029,.131,.026,.014,"steel")
        B(-.225,.016,.609,.19,.445,.293,"ivory","Head")
        B(-.225,-.216,.611,.174,.028,.044,trim,"Head")
        pins(-.225,-.234,.672,.142,8,"Head",.021)
        for x,r,l,c,p in [(-.119,.451,.047,"dark","Head"),(-.088,.39,.028,"steel","FacingHead"),
                          (-.058,.236,.048,"dark","FacingHead"),(-.005,.145,.071,"silver","Quill"),
                          (.044,.085,.031,"ink","Quill")]:
            C(x,.022,.61,r,l,c,"x",p,32)
        ring(-.074,.022,.61,.318,12,.036,.013,"dark","x","FacingHead")
        B(.411,.011,.457,.081,.235,.66,main)
        B(.411,.011,.619,.096,.263,.125,"ivory")
        C(.381,.021,.61,.174,.079,"dark","x","Steady")
        B(-.269,-.316,.192,.19,.229,.079,"steel")
        for x in [-.339,-.246,-.187]:
            B(x,-.411,.354,.008,.011,.277,trim)
        R((-.339,-.411,.492),(-.187,-.411,.492),.026,trim)
        B(-.374,-.294,.433,.022,.033,.434,"dark")
        screen(-.374,-.312,.589,.511,.645)
        tower(-.395,.203,.925)

