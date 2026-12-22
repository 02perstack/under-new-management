"""Under New Management | joining, finishing, assembly, electrical and QA.
Original schematic industrial forms, dimensions from the workplace catalogue.
Local drawing coordinates are fractions of the envelope. Radii are in the
smaller transverse dimension. The exporter receives metres, Z up, front -Y.
These visual recipes carry no process, capacity or guarding authority.
"""
from math import cos, sin, tau


def build(g, row):
    m = int(row['id'][1:])
    W, D, H = map(float, row['size_m'])
    accent = {3:'orange',4:'teal',5:'blue',6:'teal',7:'blue'}[m // 10]
    S = (-1, 1)
    def B(x, y, z, w, d, h, c='ivory', p='Body'):
        g.box(x*W,y*D,z*H,w*W,d*D,h*H,c,
              b=min(.009, .12*min(w*W,d*D,h*H)),part=p)

    def C(x, y, z, r, length, c='steel', a='z', p='Body', n=16):
        transverse, axial = {'x':(min(D,H),W),'y':(min(W,H),D),'z':(min(W,D),H)}[a]
        g.cyl(x*W,y*D,z*H,r*transverse,length*axial,c,axis=a,n=n,part=p)

    def L(a, b, r=.01, c='steel', p='Body'):
        xyz = lambda v: (v[0]*W,v[1]*D,v[2]*H)
        g.rod(xyz(a),xyz(b),r*min(W,D,H),c,part=p)

    def path(points, r=.009, c='ink', p='Body'):
        for a,b in zip(points,points[1:]):
            L(a,b,r,c,p)

    def strip(x,y,z,w,h,c='ink',n=5):
        for i in range(n):
            B(x,y,z+(i-(n-1)/2)*h/n,w,.012,h/n*.48,c)

    def console(x,y,z,w=.14,h=.135,frame='ink',p='Body'):
        # Datum y = rear face. Recessed display, keypad and mushroom stop.
        B(x,y-.022,z,w,.044,h,frame,p)
        B(x-.09*w,y-.046,z+.13*h,.64*w,.009,.47*h,'screen',p)
        for j in range(3):
            B(x-.29*w+.18*j*w,y-.05,z-.29*h,.115*w,.01,.12*h,
              ('ivory','green','silver')[j],p)
        C(x+.3*w,y-.055,z-.26*h,min(w,h)*.109,.028,'red','y',p)

    def beacon(x,y,top=1):
        C(x,y,top-.072,.019,.056,'dark')
        for k,col in enumerate(('green','yellow','red')):
            C(x,y,top-.038+.015*k,.018,.014,col)

    def drawers(x,y,z,w,d,h,n=3,col='steel'):
        B(x,y,z,w,d,h,'ink')
        for i in range(n):
            zz=z+((i+.5)/n-.5)*h
            B(x,y-d/2-.007,zz,w*.96,.017,.89*h/n,col)
            B(x,y-d/2-.024,zz+.18*h/n,w*.41,.024,.11*h/n,'dark')
            B(x-.34*w,y-d/2-.017,zz+.07*h/n,w*.124,.005,.24*h/n,'paper')

    def cabinet(h=.42, w=.94, d=.8, n=3, x=0, y=0, col='ivory'):
        B(x,y,.042,w*.92,d*.9,.084,'ink')
        B(x,y,(h+.07)/2,w,d,h-.07,'dark')
        for i in range(n):
            a=x+w*((i+.5)/n-.5)
            B(a,y-d/2-.009,(h+.08)/2,w/n-.009,.026,h-.092,col)
            B(a+w/n*.37,y-d/2-.028,h*.75,.014,.018,h*.19,'ink')
            if i%2==0: strip(a,y-d/2-.026,h*.44,w/n*.53,h*.23)
        B(x,y,h-.012,w+.009,d+.014,.024,'steel')

    def table(top=.46,w=.96,d=.83,x=0,y=0,bins=True,col='steel'):
        # Bolted leg flanges, perimeter rails and worktop with laminated edge.
        for side in S:
            yy=y+side*(d*.5-.057)
            B(x,yy,top-.07,w-.1,.048,.055,accent)
            for end in S:
                xx=x+end*(w*.5-.055)
                B(xx,yy,top*.5-.018,.037,.056,top-.04,'dark')
                C(xx,yy,.014,.036,.028,'rubber')
                for dx in S: C(xx+dx*.013,yy-.03,top-.078,.005,.012,'silver','y',n=8)
            B(x+side*(w*.5-.055),y,.127,.034,d-.1,.031,'steel')
        B(x,y+(d*.5-.057),.127,w-.102,.05,.031,'steel')
        B(x,y,top-.027,w,d,.042,'ink')
        B(x,y,top-.015,w+.004,d+.008,.03,col)
        if bins: drawers(x-w*.284,y,top*.585,w*.258,d*.845,top*.58,3,accent)

    def binbox(x,y,z,w=.14,d=.18,h=.067,c='blue'):
        B(x,y,z+h*.4,w,d,h*.8,c)
        B(x,y,z+h*.805,w*.84,d*.83,h*.04,'ink')
        B(x,y+d*.42,z+h*.88,w,d*.16,h*.24,c)
        B(x,y-d*.51,z+h*.43,.5*w,.009,.31*h,'paper')

    def rack(top=.46,back=.36,cap=.977,width=.85):
        for i in S:
            B(i*width/2,back,(top+cap)/2,.023,.043,cap-top,'dark')
        B(0,back-.074,cap-.018,width+.049,.19,.036,'steel')
        B(0,back-.17,cap-.03,width-.025,.012,.02,'white')

    def carrier(x,y,z,w=.24,d=.28):
        B(x,y,z+.014,w,d,.028,'ink')
        B(x,y,z+.032,w*.9,d*.89,.012,'silver')
        for a in S:
            for b in S:
                C(x+a*.38*w,y+b*.32*d,z+.051,.009,.028,'steel',n=8)

    def gauge(x,y,z,r=.045):
        C(x,y,z,r,.043,'dark','y',n=24)
        C(x,y-.023,z,r*.83,.009,'white','y',n=24)
        L((x,y-.031,z),(x+r*.48*min(W,H)/W,y-.031,z+r*.46*min(W,H)/H),.003,'red')

    def robot(x,y,z,reach=1):
        col='orange' if m==32 else 'ivory'
        base=(x,y,z+.14)
        elbow=(x-.097*reach,y-.09,z+.386)
        wrist=(x+.18*reach,y-.21,z+.32)
        C(x,y,z+.046,.086,.092,'ink')
        C(x,y,z+.113,.066,.072,col,p='Turret')
        L(base,elbow,.051,col,'UpperArm')
        L(elbow,wrist,.039,col,'Forearm')
        for j,v in enumerate((base,elbow,wrist)):
            part=('Turret','UpperArm','Forearm')[j]
            C(*v,.063-j*.01,.119,col,'y',part)
            C(v[0],v[1]-.064,v[2],.042-j*.008,.022,'ink','y',part)
            C(v[0],v[1]-.077,v[2],.023-j*.005,.01,'silver','y',part)
        xx,yy,zz=wrist
        C(xx,yy,zz-.077,.024,.14,'dark',p='Tool')
        C(xx,yy,zz-.159,.012,.05,'silver',p='Tool')
        path([(x-.034,y+.04,z+.06),(elbow[0]-.054,elbow[1]+.04,elbow[2]+.054),
              (xx,yy+.04,zz+.057),(xx,yy+.02,zz)],.011,'ink','DressPack')

    def fence(lo=.025,hi=.895):
        for side in S:
            for k in (-.438,0,.438):
                B(side*.46,k,(hi+lo)/2,.016,.018,hi-lo,'yellow')
                if k: B(0,k,hi,.94,.014,.023,'yellow')
            for z in (lo+.06,hi):
                B(side*.46,0,z,.016,.88,.02,'yellow')
            for i in range(12):
                B(side*.46,-.4+i*.072,(hi+lo)/2,.004,.006,hi-lo,'dark')
        for i in range(5):
            B(0,.438,lo+(hi-lo)*(.1+.18*i),.91,.007,.007,'steel')
        for k in (-.45,-.225,0,.225,.45):
            B(k,-.44,(hi+lo)/2,.013,.016,hi-lo,'yellow')
        for x in (-.226,.226):
            for i in range(10):
                B(x-.191+i*.042,-.44,(hi+lo)/2,.003,.004,hi-lo-.03,'dark')
            for i in range(6):
                B(x,-.44,lo+(.22+i*.125)*(hi-lo),.441,.004,.005,'dark')
            B(x,-.449,lo+.075,.438,.012,.1,'ink')
        B(.031,-.459,(hi+lo)*.5,.014,.021,.13,'ink')

    if m in (30,31):
        # Welding curtains on three sides, articulated extraction and power source.
        curtain='8D422B' if m==30 else '25565B'
        B(0,0,.014,.994,.99,.028,'dark')
        for sx in S:
            for sy in S:
                B(sx*.473,sy*.455,.496,.019,.02,.954,'steel')
                B(sx*.473,sy*.455,.05,.048,.048,.049,'ink')
            B(sx*.473,0,.968,.022,.93,.032,'silver')
            B(sx*.473,0,.507,.01,.907,.85,curtain)
            for k in range(8):
                B(sx*.466,-.399+.115*k,.516,.01,.017,.851,'ink')
        B(0,.455,.968,.95,.023,.032,'silver')
        B(0,.45,.512,.926,.012,.865,curtain)
        for k in range(13):
            B(-.425+k*.07,.44,.508,.012,.013,.86,'dark')
        table(.439,.49,.32,-.063,.029,False)
        for i in range(6):
            for j in range(4): C(-.26+i*.08,-.067+j*.064,.439,.007,.005,'ink',n=8)
        for x in (-.395,-.317):
            C(x,.299,.36,.034,.59,'blue' if m==30 else 'steel')
            C(x,.299,.665,.028,.049,'dark')
            C(x,.299,.712,.012,.051,'silver')
            gauge(x,.267,.727,.016)
        cabinet(.449,.183,.21,1,.319,.014,accent)
        console(.32,-.113,.353,.136,.122)
        B(.316,.049,.478,.123,.077,.067,'steel')
        C(.316,.049,.549,.062,.115,'ink','x','WireSpool')
        C(.316,.049,.549,.067,.048,'B8703B','x','WireSpool')
        if m==31:
            B(.32,.048,.611,.162,.217,.031,'steel')
            B(.096,-.194,.047,.046,.097,.038,'rubber')
        path([(.315,-.12,.26),(.284,-.173,.081),(.192,-.165,.082),(.132,-.069,.472),(.053,-.064,.46)],.008)
        L((.132,-.069,.472),(.053,-.064,.46),.017,'orange','Torch')
        path([(.253,.385,.046),(.253,.385,.783),(.08,.271,.906),(-.066,.084,.728)],.04,'steel','Extractor')
        for point in ((.253,.385,.783),(.08,.271,.906)):
            C(*point,.055,.092,'dark','y','Extractor')
        B(-.066,.084,.69,.142,.114,.081,'ink','Extractor')
        B(-.066,.084,.648,.168,.139,.022,'yellow','Extractor')
    elif m in (32,58):
        low=.028 if m==32 else .377
        if m==32:
            B(0,0,.014,.99,.98,.028,'steel')
            for x in (-.18,.18):
                B(x,-.214,.203,.071,.132,.354,'dark')
                C(x,-.214,.347,.052,.095,'orange','x','Chuck')
            C(0,-.214,.347,.033,.34,'silver','x','Chuck')
            B(0,-.214,.386,.275,.112,.039,'steel','Chuck')
            C(-.11,.131,.155,.097,.254,'dark')
            robot(-.11,.131,.282,1.4)
        else:
            cabinet(low,.96,.91)
            robot(-.169,.154,low,1)
            carrier(.008,-.052,low,.32,.3)
            C(.287,.19,.437,.097,.12,'blue')
            C(.287,.19,.51,.105,.034,'silver','z','Bowl')
            C(.287,.19,.53,.085,.009,'dark','z','Bowl')
            for i in range(14):
                C(.287+.055*cos(i*tau/14),.19+.065*sin(i*tau/14),.539,.007,.012,'silver')
        fence(low)
        B(.356,-.424,.551,.181,.041,.276,'ivory')
        console(.333,-.406,.562,.145,.171)
        beacon(.46,.421)
    elif m in (33,34,38,53,74):
        # Throat frame, roller electrodes or guided ram.
        cabinet(.348,.78,.71,2,col=accent)
        B(0,.199,.632,.45,.306,.57,'dark')
        B(0,.005,.845,.487,.731,.176,accent)
        B(0,-.365,.846,.439,.023,.129,'ivory')
        B(0,-.381,.86,.202,.01,.028,'ink')
        B(0,-.004,.39,.568,.744,.085,'steel')
        B(0,-.218,.45,.356,.26,.043,'dark')
        C(0,-.213,.93,.112,.128,'dark')
        C(0,-.213,.709,.079,.104,'ink')
        C(0,-.213,.644,.056,.113,'silver',p='Ram')
        if m==34:
            for i in S:
                C(0,-.213,.545+i*.061,.087,.081,'B9723F','x','Roller')
                C(0,-.213,.545+i*.061,.03,.11,'ink','x','Roller')
                for k in range(4):
                    C(i*(.128+k*.097),-.194,.526,.023,.398,'silver','y','Feed')
                B(i*.326,-.194,.484,.31,.406,.047,'dark')
        elif m==53:
            for i in S:
                C(i*.18,-.212,.599,.025,.346,'silver')
                B(i*.31,-.169,.59,.021,.439,.347,'glass')
            B(0,-.209,.598,.438,.163,.052,'orange','Ram')
            C(0,-.21,.546,.066,.077,'silver',p='Ram')
            C(0,-.21,.49,.102,.044,'ink')
        elif m==74:
            C(0,-.214,.484,.115,.065,'silver')
            C(0,-.214,.551,.022,.077,'dark',p='Indenter')
            gauge(0,-.384,.851,.134)
            C(-.291,-.132,.397,.079,.05,'ink','x','Wheel')
        else:
            for i in S:
                C(0,-.213,.535+i*.046,.034,.082,'BA7542' if m==33 else 'silver',p='Anvil' if i<0 else 'Ram')
            if m==38:
                C(-.309,.119,.759,.145,.124,'steel')
                C(-.309,.119,.828,.133,.021,'dark')
                path([(-.31,.095,.819),(-.32,-.203,.73),(-.054,-.214,.61)],.023,'steel')
        B(.242,.079,.646,.096,.105,.105,'dark')
        B(.327,.079,.646,.19,.238,.255,'steel')
        console(.328,-.043,.651,.168,.213)
        for i in S:
            C(i*.229,-.379,.399,.018,.04,'yellow','y')
            C(i*.18,-.389,.844,.009,.014,'steel','y',n=8)
    elif m in (35,37,39,44,52,69):
        t={35:.54,37:.46,39:.527,44:.521,52:.39,69:.45}[m]
        table(t,col='wood' if m in (44,52) else 'silver')
        rack(t)
        if m==35:
            carrier(0,-.05,t,.509,.419)
            for i in range(5):
                for j in range(3): C(-.153+i*.076,-.126+j*.091,t+.05,.008,.04,'steel')
            B(.314,.04,t+.133,.198,.296,.266,accent)
            console(.314,-.11,t+.182,.145,.115)
            path([(.282,-.111,t+.084),(.22,-.291,t+.039),(.116,-.296,t+.259),(.037,-.194,t+.242)])
            C(.037,-.194,t+.174,.035,.151,'dark',p='Gun')
            B(.098,-.194,t+.204,.116,.047,.042,'blue','Gun')
        elif m==37:
            B(0,.323,.643,.801,.032,.34,'steel')
            for i in range(6):
                B(-.248+i*.097,-.04,t+.023,.093,.515,.046,'B99372')
            for i in S:
                C(i*.342,.088,t+.141,.041,.283,'blue' if i<0 else 'orange')
                gauge(i*.342,.048,t+.301,.036)
                path([(i*.341,.071,t+.297),(i*.28,-.2,t+.09),(.082,-.16,t+.063)],.008,'ink')
            L((.089,-.16,t+.063),(-.062,-.078,t+.079),.016,'B97948','Torch')
            strip(0,.301,.744,.473,.094)
        elif m in (39,69):
            for i in S:
                a=-.264+i*.082
                C(a,.092,t+.143,.065,.268,'steel')
                C(a,.092,t+.284,.071,.028,'blue' if i<0 else 'orange')
                gauge(a,.052,t+.315,.031)
                path([(a,.106,t+.311),(a,.139,.919),(.082,.102,.893),(.08,-.084,.83)],.01,'dark')
            B(.08,.094,.827,.082,.376,.066,'dark')
            for i in S: C(.08+i*.019,-.084,.748,.023,.129,'silver',p='Meter')
            C(.08,-.084,.641,.014,.093,'ink',p='Nozzle')
            carrier(.083,-.085,t)
            if m==69:
                C(.301,.073,t+.101,.103,.2,'glass')
                C(.301,.073,t+.217,.115,.036,'steel')
            else:
                for j in range(3): binbox(.326,-.264+j*.229,t,.137,.181,.054,'teal')
            console(.332,.34,.859,.169,.117)
        elif m==44:
            B(0,0,t+.007,.81,.594,.014,'teal')
            C(0,.228,.744,.018,.749,'steel','x')
            for i,col in enumerate(('paper','yellow','blue','paper','yellow','paper')):
                C(-.263+i*.1,.228,.744,.089,.086,col,'x','Tape')
                B(-.263+i*.1,.13,.679,.075,.015,.123,col)
            for k in range(8): B(-.308+k*.086,-.279,t+.019,.004,.034,.011,'ivory')
        else:
            carrier(-.073,-.019,t,.411,.446)
            B(-.098,.031,.939,.054,.562,.053,'ink')
            C(-.098,-.088,.877,.06,.078,'orange','y','Reel')
            L((-.098,-.091,.845),(-.098,-.091,.696),.007,'ink')
            C(-.098,-.091,.621,.025,.154,'blue',p='Driver')
            C(-.098,-.091,.501,.011,.087,'steel',p='Driver')
            B(-.046,-.091,.646,.094,.042,.037,'ink','Driver')
            B(.294,.194,t+.138,.195,.232,.275,'dark')
            console(.293,.08,.571,.17,.166)
            binbox(.29,-.115,t)
    elif m in (36,45,46,47,67,68,76):
        # Modular enclosed machinery. Interlocking leaf patterns, filter banks,
        # sight panels, service fascias, dedicated process appendages.
        booth=m in (45,47)
        height=.869 if booth else .9
        sill=.05 if booth or m in (46,76) else (.474 if m in (67,68) else .321)
        if sill>.1:
            cabinet(sill,.954,.793,5 if m==68 else 3)
        else:
            B(0,0,.028,.985,.928,.056,'ink')
        for i in S:
            B(.457*i,0,(height+sill)/2,.055,.86,height-sill,'ivory')
            for j in range(5):
                B(.485*i,-.36+j*.18,(height+sill)/2,.011,.008,height-sill,'steel')
        B(0,.395,(height+sill)/2,.964,.068,height-sill,'steel')
        B(0,0,height-.029,.983,.876,.058,'steel')
        B(0,-.438,height-.051,.973,.024,.086,accent)
        block=.321 if not booth else .348
        B(.388,-.018,(height+sill)/2,.148,.825,height-sill,'ivory')
        strip(.394,-.437,sill+.094,.099,.089)
        console(.391,-.422,sill+(height-sill)*.63,.123,min(.162,(height-sill)*.381))
        if booth:
            for x in (-.329,-.143,.043,.229):
                for z in (.238,.592):
                    B(x,.341,z,.177,.051,.337,'paper' if m==45 else '98ADAB')
                    for k in range(8):
                        B(x-.073+.021*k,.311,z,.006,.016,.32,'silver')
            B(-.056,.056,.758,.054,.744,.066,'dark')
            for y in (-.271,0,.264):
                C(-.056,y,.62,.008,.22,'steel',p='Hanger')
                L((-.056,y,.513),(-.018,y,.536),.007,'steel','Hanger')
            for i in range(8):
                B(-.383+i*.091,-.013,.066,.078,.748,.025,'steel')
            for x in (-.371,.248):
                B(x,-.006,.8,.032,.732,.026,'white')
            if m==45:
                for j in range(3):
                    C(.389,-.246+j*.248,.91,.062,.129,'ivory')
                    C(.389,-.246+j*.248,.977,.065,.025,'dark')
            else:
                B(-.061,0,.929,.679,.661,.122,'ivory')
                for j in range(2):
                    for k in range(7):
                        B(-.228+j*.332,-.29+.095*k,.988,.3,.028,.013,'steel')
        elif m in (46,76):
            for i in S:
                x=-.056+i*.185
                p='LeftDoor' if i<0 else 'RightDoor'
                B(x,-.386,.436,.365,.08,.767,'steel' if m==76 else 'dark',p)
                B(x,-.428,.435,.342,.012,.731,'ivory' if m==46 else 'blue',p)
                B(x-i*.143,-.454,.413,.018,.044,.197,'ink',p)
                for k in range(4):
                    B(x+i*.155,-.444,.161+.187*k,.041,.021,.048,'silver')
                if m==76:
                    B(x,-.439,.596,.262,.011,.221,'ink',p)
                    B(x,-.448,.596,.236,.012,.193,'glass',p)
                    for j in range(5):
                        B(x-.103+j*.052,-.459,.596,.006,.009,.194,'steel',p)
                else:
                    B(x,-.439,.652,.071,.009,.056,'yellow',p)
                    B(x,-.445,.652,.035,.005,.014,'ink',p)
            if m==46:
                for x in (-.287,.053,.308):
                    C(x,.058,.94,.076,.086,'steel')
                    C(x,.058,.986,.086,.016,'dark')
                    for k in range(5): B(x,.058+(k-2)*.023,.994,.064,.009,.01,'silver')
            else:
                for k in range(3): gauge(.39,-.438,.306+k*.078,.038)
        elif m==68:
            B(-.062,0,.684,.746,.842,.359,'ink')
            for k in range(6):
                x=-.371+k*.124
                B(x,-.019,.693,.116,.828,.324,'ivory')
                B(x,-.437,.652,.098,.012,.083,'dark')
                B(x,-.448,.651,.085,.011,.052,'glass')
                B(x,-.439,.762,.037,.019,.021,'orange')
            for i in S:
                B(i*.481,-.061,.612,.026,.511,.13,'ink')
                C(i*.321,.164,.949,.051,.101,'steel')
                C(i*.321,.164,.995,.041,.008,'ink')
        else:
            for i in S:
                x=-.054+i*.185
                p='SlideL' if i<0 else 'SlideR'
                B(x,-.385,(height+sill)/2-.036,.363,.076,height-sill-.082,'dark',p)
                B(x,-.426,(height+sill)/2-.038,.323,.017,(height-sill)*.605,
                  'glass' if m!=36 else '245448',p)
                B(x-i*.143,-.45,(height+sill)/2-.046,.015,.038,.124,'silver',p)
            if m==67:
                for k in range(12):
                    x=-.379+k*.057
                    C(x,-.426,.486,.056,.035,'ink','x','Feeder')
                    B(x,-.34,.547,.036,.221,.044,'silver')
                    B(x,-.451,.532,.02,.031,.009,'orange')
            else:
                C(-.064,.17,.941,.126,.086,'steel')
                C(-.064,.17,.986,.119,.014,'dark')
        beacon(.451,-.363)
    elif m in (40,48):
        B(0,0,.032,.716,.712,.064,'ink')
        B(0,.087,.268,.314,.458,.41,'steel')
        B(0,.04,.461,.651,.632,.053,'dark')
        C(0,.049,.593,.13,.358,'teal','x','Spindle')
        for k in range(6):
            C(-.139+k*.055,.049,.593,.143,.016,'dark','x','Spindle')
        C(0,.049,.593,.031,.808,'silver','x','Spindle')
        for i in S:
            x=i*.316
            C(x,.049,.593,.173,.105,'paper' if m==48 else 'dark','x','Wheel',32)
            C(x+i*.06,.049,.593,.074,.032,'silver','x','Wheel')
            C(x+i*.079,.049,.593,.027,.021,'ink','x','Wheel',8)
            B(x,-.176,.512,.206,.193,.031,'silver')
            B(x,.24,.654,.155,.06,.258,accent)
            B(x,.031,.775,.159,.451,.037,accent)
            B(x,-.201,.721,.129,.013,.104,'glass')
        if m==40:
            B(0,.349,.528,.723,.114,.811,'steel')
            strip(0,.282,.864,.582,.123,'dark',7)
            C(0,.323,.953,.094,.093,'dark')
        else:
            path([(0,.297,.4),(0,.401,.827),(0,.141,.942),(0,-.172,.935)],.038,'steel')
            B(0,-.178,.915,.318,.177,.064,'ink')
        console(0,-.144,.316,.215,.121)
    elif m==41:
        B(0,0,.048,.827,.864,.096,'ink')
        C(0,0,.246,.324,.319,'teal',n=32)
        for j in range(10):
            x=.283*cos(j*tau/10)
            y=.319*sin(j*tau/10)
            for k in range(4):
                C(x,y,.417+k*.038,.042,.023,'dark')
        C(0,0,.575,.401,.076,'dark',n=40)
        C(0,0,.715,.422,.262,'teal',p='Drum',n=40)
        C(0,0,.857,.434,.045,'silver',p='Drum',n=40)
        C(0,0,.882,.391,.024,'ink',p='Drum',n=40)
        C(0,0,.932,.128,.113,'teal',p='Drum',n=32)
        C(0,0,.99,.074,.017,'dark',p='Drum')
        for j in range(23):
            C(.354*cos(j*tau/23),.399*sin(j*tau/23),.886,.008,.019,'steel',p='Drum',n=8)
        B(.349,-.338,.383,.158,.178,.566,'ivory')
        console(.349,-.427,.508,.127,.15)
    elif m in (42,43):
        for i in S:
            for j in S:
                B(.376*i,.343*j,.259,.038,.042,.506,'dark')
                B(.376*i,.343*j,.017,.069,.063,.034,'rubber')
        if m==43:
            for k in range(6):
                B(0,0,.188+k*.052,.218+k*.119,.203+k*.109,.055,'steel')
            B(0,0,.655,.918,.821,.406,'teal')
            B(0,-.414,.748,.69,.016,.155,'ink')
            B(0,-.431,.748,.631,.023,.122,'glass')
            for i in S:
                C(i*.159,-.421,.578,.081,.049,'ink','y')
                C(i*.159,-.449,.578,.067,.027,'rubber','y')
                C(i*.159,-.464,.578,.048,.01,'dark','y')
            C(.239,.204,.928,.103,.14,'steel')
            B(0,-.038,.876,.591,.279,.061,'ivory')
            gauge(.397,-.438,.633,.037)
        else:
            B(0,0,.331,.747,.641,.334,'dark')
            B(0,0,.561,.944,.854,.242,'teal')
            B(0,.346,.807,.934,.083,.338,'steel','Lid')
            B(0,.298,.802,.86,.023,.264,'dark','Lid')
            B(0,.275,.961,.34,.042,.036,'ink','Lid')
            B(0,0,.688,.956,.862,.028,'silver')
            B(0,-.017,.704,.849,.706,.019,'ink')
            for j in range(13):
                B(-.363+j*.061,-.013,.721,.013,.594,.012,'silver')
            path([(.324,.26,.698),(.324,.204,.89),(.143,.057,.891),(.143,.057,.809)],.019,'silver')
            console(.253,-.424,.574,.191,.133)
    elif m==49:
        for i in S:
            for j in S:
                x,y=.437*i,.412*j
                C(x,y,.041,.061,.049,'rubber','x','Caster')
                B(x,y,.094,.032,.051,.088,'dark')
                B(x,y,.54,.026,.032,.898,'teal')
            for z in (.141,.961): B(i*.437,0,z,.024,.866,.031,'teal')
            L((-.437*i,.412,.14),(.437*i,.412,.959),.009,'silver')
        for k in range(9):
            z=.146+k*.099
            for i in S:
                B(0,i*.391,z,.891,.037,.022,'dark')
            for j in range(8):
                B(-.397+.113*j,0,z+.009,.014,.812,.016,'silver')
            B(-.376,-.414,z,.095,.011,.024,'paper')
    elif m in (50,51,56):
        t=.394 if m==56 else .434
        table(t,col='wood' if m==50 else 'steel')
        rack(t)
        if m==50:
            B(0,.332,.683,.83,.036,.382,'steel')
            for i in range(16):
                for j in range(5):
                    C(-.385+i*.051,.313,.536+j*.071,.005,.011,'ink','y',n=8)
            for i in range(5):
                x=-.317+i*.059
                z=.712+i*.012
                B(x,.283,z,.012,.021,.164-i*.019,'silver')
                for j in S:
                    C(x,.282,z+j*(.081-i*.0095),.019,.02,'silver','y')
                    C(x,.267,z+j*(.081-i*.0095),.009,.013,'ink','y',n=8)
            for j in range(5):
                x=.096+j*.051
                C(x,.255,.714,.015,.165,'silver')
                C(x,.255,.81,.023,.079,'orange' if j%2 else 'ink')
            B(.203,.252,.736,.302,.098,.019,'dark')
            for j in range(3): binbox(-.298+j*.143,.145,t,.125,.207,.064)
            B(.144,-.038,t+.009,.308,.34,.018,'teal')
            B(.348,-.319,t+.042,.128,.152,.074,'blue')
            C(.35,-.391,t+.045,.021,.074,'silver','y','Vise')
            B(.35,-.441,t+.046,.144,.016,.012,'steel','Vise')
        elif m==51:
            for j in range(3):
                z=t+.029+j*.147
                B(0,.222,z,.878,.338,.025,'steel')
                for i in range(6):
                    binbox(-.351+i*.14,.196,z+.013,.127,.228,.091,('orange','blue','teal')[j])
            for i in range(4):
                binbox(-.321+.212*i,-.201,t,.191,.26,.054,'dark')
        else:
            # Rotary datum and bearing seats are reusable fixtures.
            B(-.055,.341,.656,.731,.033,.384,'blue')
            for i in range(3):
                B(-.19+i*.174,.311,.686,.126,.012,.207,'paper')
                strip(-.19+i*.174,.299,.68,.092,.121,'steel')
            C(.026,-.034,t+.056,.188,.111,'ink')
            C(.026,-.034,t+.129,.206,.042,'silver',p='Turntable',n=32)
            for k in range(12):
                C(.026+.123*cos(k*tau/12),-.034+.164*sin(k*tau/12),t+.16,.008,.025,'dark',p='Turntable',n=8)
            for x in (-.064,.062):
                C(x,-.031,t+.185,.056,.08,'steel',p='Turntable')
                C(x,-.031,t+.226,.031,.005,'ink',p='Turntable')
            for j in range(3): binbox(-.325,-.269+j*.227,t,.131,.201,.094,'teal')
            drawers(.292,0,.207,.235,.676,.324,4)
            console(.319,.333,.691,.183,.249)
    elif m==54:
        cabinet(.39,.911,.754,2,col='teal')
        B(0,.059,.483,.751,.487,.196,'ink')
        for i in S:
            B(i*.241,.066,.718,.108,.196,.412,'silver')
            B(i*.241,.066,.669,.174,.318,.251,'orange')
            for j in range(6):
                B(i*.241,.066,.593+j*.031,.182,.329,.008,'dark')
        B(0,.066,.94,.709,.205,.112,'steel','Yoke')
        B(0,.066,.974,.326,.221,.046,'ink','Yoke')
        console(0,-.191,.488,.274,.137)
    elif m in (55,59):
        B(0,0,.017,.99,.971,.034,'steel')
        for i in S:
            B(i*.413,0,.037,.023,.911,.007,'yellow')
            B(0,.444*i,.037,.829,.017,.007,'yellow')
        if m==55:
            C(-.334,.263,.489,.045,.911,'blue')
            C(-.334,.263,.058,.116,.054,'dark')
            C(-.334,.263,.873,.067,.162,'ink',p='Slew')
            L((-.334,.263,.875),(.335,-.132,.875),.052,'yellow','Slew')
            L((-.334,.263,.708),(-.041,.087,.865),.026,'yellow','Slew')
            carrier(.049,-.104,.036,.448,.426)
            x,y=.189,-.046
        else:
            for i in S:
                for j in S:
                    B(i*.409,j*.39,.488,.036,.049,.916,'blue')
                    B(i*.409,j*.39,.061,.078,.099,.056,'ink')
                    L((i*.409,j*.39,.698),(i*.409,j*.178,.898),.016,'blue')
                B(i*.409,0,.913,.056,.911,.083,'blue')
                B(i*.176,.023,.126,.038,.646,.176,'dark')
                B(i*.176,.023,.211,.078,.67,.017,'silver')
            B(0,-.058,.91,.876,.113,.072,'yellow','Bridge')
            drawers(-.303,.13,.181,.147,.414,.284,4,'blue')
            x,y=.083,-.058
        B(x,y,.815,.142,.148,.097,'yellow','Trolley')
        for i in S: L((x+.019*i,y,.816),(x+.019*i,y,.529),.005,'ink','Cable')
        C(x,y,.521,.044,.056,'orange','y','Hook')
        path([(x,y,.502),(x,y,.441),(x+.028,y,.431),(x+.036,y,.46)],.009,'ink','Hook')
        L((x-.054,y,.802),(x-.054,y,.408),.005,'ink')
        B(x-.054,y,.391,.024,.03,.073,'yellow')
    elif m==57:
        B(0,0,.413,.989,.713,.087,'steel')
        B(0,0,.466,.988,.627,.031,'rubber','Belt')
        for k in range(22):
            B(-.472+k*.045,0,.483,.001,.62,.004,'dark','Belt')
        for i in range(5):
            x=-.391+i*.195
            for j in S:
                B(x,j*.313,.191,.009,.054,.373,'dark')
                B(x,j*.313,.017,.025,.107,.034,'steel')
            B(x,0,.152,.012,.682,.041,'dark')
            B(x,.38,.641,.009,.036,.691,'blue')
            B(x,.205,.953,.157,.337,.039,'steel')
            B(x,.03,.938,.141,.023,.023,'white')
            B(x,.374,.695,.096,.031,.193,'paper')
            strip(x,.351,.686,.07,.111,'steel',4)
            B(x,-.388,.413,.057,.063,.092,'yellow')
            C(x,-.434,.411,.022,.057,'red','y')
            for j in S: binbox(x+j*.04,.284,.483,.063,.122,.078,'teal')
        for i in S: C(i*.474,0,.421,.067,.741,'dark','y','Roller')
    elif m in (60,61,62,63,64,65,66,77):
        t={60:.49,61:.35,62:.613,63:.61,64:.569,65:.63,66:.097,77:.495}[m]
        if m==66:
            B(0,0,.038,.854,.77,.076,'ink')
            B(.082,.162,.535,.667,.423,.924,'steel')
            B(.082,-.058,.539,.609,.022,.837,'ink')
            B(.082,-.075,.539,.566,.015,.798,'paper')
            for i in range(4):
                z=.209+i*.206
                B(.084,-.099,z,.531,.049,.117,'steel')
                B(.084,-.115,z+.073,.526,.062,.044,'dark')
                for j in range(7):
                    x=-.107+j*.062
                    B(x,-.156,z,.053,.092,.102,'ivory' if i%2 else 'teal')
                    B(x,-.208,z+.008,.032,.016,.038,'ink')
                    C(x,-.214,z-.026,.005,.015,'silver','y',n=8)
                for k in S:
                    path([(.083+k*.19,-.122,z-.038),(.083+k*.19,-.141,z-.065),
                          (.083+k*.246,-.141,z-.065),(.083+k*.246,-.143,z+.045)],.005,'blue' if k<0 else 'orange')
            B(-.328,-.102,.528,.186,.073,.876,'ivory')
            console(-.329,-.14,.709,.127,.143)
            strip(-.329,-.145,.251,.124,.109)
        elif m==61:
            for i in S:
                for j in S:
                    B(i*.419,j*.377,.049,.056,.119,.079,'rubber')
                B(i*.419,0,.098,.03,.897,.072,'ink')
                B(i*.419,.098,.509,.018,.123,.923,'teal')
            B(0,.043,.654,.96,.09,.683,'ink')
            B(0,-.015,.654,.946,.038,.654,'paper')
            B(0,-.165,.322,.962,.449,.036,'steel')
            for i in range(6):
                binbox(-.359+i*.143,-.176,.34,.109,.234,.043,'teal')
            for i in range(12):
                x=-.399+i*.072
                for k in S:
                    C(x,-.084,.661+k*.04,.006,.113,'steel','y')
                if i in (1,3,5,6,8,10):
                    s=-1 if i%2 else 1
                    B(x,-.124,.661+s*.183,.039,.071,.055,'dark')
                    path([(x+.034,-.109,.657),(x,-.109,.66+s*.053),(x,-.109,.661+s*.179)],.014,'dark')
            for k in range(5): L((-.419,-.112,.641+k*.009),(.417,-.112,.641+k*.009),.009,('ink','orange','teal','blue','ink')[k])
        else:
            table(t,col='teal' if m in (62,63,77) else 'steel')
            if m==60:
                B(-.349,.009,t+.055,.141,.086,.11,'dark')
                C(-.349,.009,t+.138,.137,.214,'ink','x','WireReel')
                C(-.349,.009,t+.138,.143,.155,'AC6235','x','WireReel')
                B(-.037,.091,t+.125,.323,.376,.249,'ivory')
                for j in range(4):
                    for k in S:
                        C(-.153+j*.071,-.127,t+.129+k*.045,.039,.1,'dark','y','Feed')
                        C(-.153+j*.071,-.185,t+.129+k*.045,.018,.016,'silver','y','Feed')
                B(.24,.039,t+.231,.196,.431,.457,'teal')
                B(.24,-.195,t+.151,.182,.088,.181,'glass')
                console(.243,-.179,.836,.157,.131)
                L((-.349,-.135,t+.126),(.394,-.135,t+.126),.006,'orange','Wire')
                binbox(.387,-.161,t,.103,.344,.066)
            elif m==62:
                B(0,.323,.793,.84,.082,.351,'dark')
                B(0,.285,.826,.688,.023,.251,'steel')
                for i in range(5): binbox(-.299+i*.147,.153,t,.134,.19,.088,'blue')
                B(-.107,-.121,t+.013,.465,.323,.026,'26695E')
                B(.325,-.098,t+.062,.141,.162,.123,'ivory')
                C(.323,-.193,t+.063,.031,.048,'yellow','y')
                path([(.326,-.209,t+.05),(.264,-.277,t+.015),(.117,-.336,t+.015),(.072,-.315,t+.016)],.009,'blue')
                for k in range(3):
                    C(-.201+k*.053,.234,.838,.052,.092,'ink','y','Spool')
                B(.211,.235,.825,.174,.078,.119,'yellow')
                B(.21,.191,.835,.101,.011,.019,'ink')
            elif m==63:
                B(-.261,.085,t+.104,.24,.338,.209,'dark')
                console(-.267,-.089,t+.116,.204,.151)
                B(.17,.271,.804,.282,.092,.289,'steel')
                C(.171,.209,.804,.112,.051,'ink','y')
                for i in range(6): B(.171,.18,.727+i*.031,.126,.009,.008,'steel')
                B(.331,-.098,t+.026,.114,.31,.052,'dark')
                L((.327,-.216,.691),(.312,-.046,.851),.026,'silver','Iron')
                L((.312,-.046,.851),(.291,.02,.924),.04,'blue','Iron')
                path([(.291,.02,.924),(.35,.17,.704),(.016,.152,.667),(-.179,.094,.746)],.009,'rubber')
                B(-.045,.132,.648,.107,.047,.077,'dark')
                C(-.045,.132,.706,.086,.077,'silver','x','Solder')
                B(-.038,-.128,t+.011,.302,.293,.022,'teal')
            elif m==64:
                carrier(0,-.088,t,.44,.393)
                B(0,.176,.778,.202,.15,.414,'blue')
                B(0,.034,.913,.202,.427,.119,'dark')
                C(0,-.097,.809,.048,.176,'silver',p='Ram')
                B(0,-.097,.718,.206,.086,.064,'orange','Ram')
                for i in range(9):
                    C(-.086+i*.021,-.097,.666,.005,.044,'silver',p='Ram')
                L((.073,.094,.934),(.318,-.081,.947),.018,'steel','Lever')
                L((.318,-.081,.947),(.376,-.129,.946),.037,'ink','Lever')
                for k in S: binbox(.322*k,-.023,t,.143,.351,.101,'blue')
            elif m==65:
                B(0,.043,.77,.556,.538,.27,'ivory')
                B(0,.057,.941,.551,.484,.078,'ink','Lid')
                B(0,-.242,.761,.463,.061,.114,'dark')
                B(0,-.312,.753,.31,.114,.011,'paper','Label')
                for k in range(13): B(-.117+k*.02,-.311,.761,.004+.003*(k%3),.066,.006,'ink','Label')
                C(.295,.071,.809,.039,.131,'steel','x')
                C(.351,.071,.809,.127,.108,'paper','x','Reel')
                C(.362,.071,.809,.037,.176,'dark','x','Reel')
                console(0,-.188,.884,.268,.105)
            else:
                rack(t)
                for k in S:
                    x=.194*k
                    B(x,.14,.761,.363,.303,.283,'steel')
                    B(x,-.022,.761,.343,.031,.263,'ivory')
                    console(x-.053,-.041,.779,.197,.149)
                    for j in range(3): C(x+.1,-.062,.697+.061*j,.019,.038,('red','yellow','ink')[j],'y')
                    path([(x+.1,-.081,.697),(x+.1,-.181,.563),(.093*k,-.226,.53)],.007,'red' if k<0 else 'ink')
                carrier(0,-.24,t,.29,.226)
    elif m in (70,71,72,73,75,79):
        t={70:.515,71:.331,72:.411,73:.579,75:.453,79:.815}[m]
        if m in (71,72,75):
            cabinet(t,.916,.818,3)
        else: table(t,col='wood' if m==79 else 'steel')
        if m==70:
            B(-.102,-.024,t+.037,.524,.576,.074,'ink')
            C(-.263,.102,.751,.021,.359,'silver')
            C(-.258,.098,.861,.043,.082,'blue')
            L((-.256,.109,.868),(-.068,-.059,.868),.024)
            gauge(-.06,-.094,.819,.078)
            C(-.06,-.095,.683,.012,.147,'silver',p='Probe')
            for i in range(4):
                C(.282,-.24+i*.135,t+.033,.046,.068,'steel')
                C(.282,-.24+i*.135,t+.071,.023,.009,'ink')
            B(.313,.301,.711,.025,.048,.384,'steel')
            console(.308,.261,.851,.213,.189)
        elif m==71:
            B(0,0,t+.039,.949,.869,.078,'dark')
            for j in range(7):
                for k in range(6):
                    C(-.291+j*.097,-.323+k*.13,t+.079,.007,.005,'ink',n=8)
            for i in S:
                B(i*.394,0,t+.091,.065,.829,.048,'silver')
                B(i*.394,.051,.472,.077,.184,.084,'blue','Bridge')
                B(i*.394,.051,.685,.058,.147,.371,'ivory','Bridge')
            B(0,.051,.874,.852,.15,.104,'ivory','Bridge')
            B(0,-.031,.875,.769,.016,.027,'blue','Bridge')
            B(.071,-.073,.852,.146,.106,.143,'blue','Carriage')
            B(.071,-.103,.786,.058,.064,.428,'silver','Probe')
            C(.071,-.104,.553,.04,.049,'ink',p='Probe')
            C(.071,-.104,.489,.006,.09,'silver',p='Probe')
            C(.071,-.104,.444,.009,.013,'red',p='Probe')
        elif m==72:
            B(0,0,t+.038,.981,.528,.076,'dark','Belt')
            for k in range(10): B(-.441+k*.098,0,t+.077,.008,.501,.005,'steel','Belt')
            for i in S:
                B(0,i*.35,.664,.076,.069,.504,'teal')
                B(0,i*.269,.54,.264,.031,.076,'ivory')
            B(0,0,.921,.121,.803,.067,'steel')
            B(0,0,.832,.124,.14,.133,'blue','Camera')
            C(0,0,.74,.066,.066,'dark',p='Camera')
            C(0,0,.69,.132,.04,'white',p='Camera')
            C(0,0,.668,.071,.013,'ink',p='Camera')
            B(0,-.38,.714,.259,.07,.198,'ivory')
            console(0,-.418,.716,.217,.161)
        elif m==73:
            B(-.072,-.056,t+.031,.619,.545,.063,'dark')
            B(-.263,.081,.811,.103,.136,.355,'steel')
            B(-.246,-.026,.784,.163,.097,.119,'blue','Slide')
            C(-.094,-.047,.754,.03,.311,'silver','x','Stylus')
            C(.066,-.047,.706,.008,.094,'ink',p='Stylus')
            B(.307,.01,.707,.232,.403,.249,'ivory')
            console(.307,-.188,.725,.195,.163)
        elif m==75:
            B(0,.317,.706,.848,.129,.506,'teal')
            for i in range(4):
                x=-.306+i*.202
                gauge(x,.237,.831,.063)
                C(x,.217,.698,.024,.064,'ink','y')
                path([(x,.191,.696),(x,.134,.554),(x*.62,-.012,.54)],.011,'blue' if i%2 else 'orange')
            for i in S:
                B(.312*i,-.054,t+.086,.107,.327,.172,'dark')
                C(.225*i,-.054,t+.096,.06,.134,'silver','x','Clamp')
                C(.148*i,-.054,t+.096,.079,.044,'rubber','x','Clamp')
            B(0,-.314,.593,.78,.02,.251,'glass','Shield')
            B(0,-.319,.724,.784,.039,.029,'yellow','Shield')
        else:
            B(-.047,-.043,t+.012,.518,.491,.024,'teal')
            for i in range(3):
                B(.317,-.265+i*.238,.852,.181,.208,.072,'ink')
                B(.317,-.266+i*.238,.894,.161,.189,.016,'paper')
                strip(.318,-.367+i*.238,.87,.087,.026,'silver',3)
            B(-.337,-.056,.858,.125,.275,.086,'blue')
            B(-.337,-.056,.907,.087,.063,.038,'ink')
            C(-.344,.212,.893,.038,.15,'dark')
            for k in range(4): C(-.366+k*.014,.212,.946,.005,.102,'orange' if k==1 else 'steel')
    elif m==78:
        B(0,0,.068,.982,.852,.136,'ink')
        for k in range(13): B(-.445+k*.074,0,.157,.062,.794,.043,'steel')
        for j in S:
            B(0,j*.207,.215,.862,.039,.08,'silver')
            B(j*.251,0,.328,.241,.477,.194,'blue')
            C(j*.251,0,.61,.243,.284,'teal' if j<0 else 'steel','x','Dynamo' if j<0 else 'Spindle',n=32)
            for k in range(7):
                C(j*(.142+k*.037),0,.61,.265,.014,'dark','x',n=24)
            C(j*.398,0,.61,.212,.043,'ink','x')
            C(j*.421,0,.61,.143,.016,'silver','x')
        C(0,0,.61,.078,.263,'silver','x','Shaft')
        B(0,0,.598,.188,.263,.417,'yellow')
        strip(0,-.137,.632,.119,.253,'dark',6)
        B(.334,-.304,.546,.196,.207,.736,'ivory')
        console(.332,-.412,.708,.155,.241)
        strip(.331,-.414,.374,.118,.162,'dark',5)
        B(-.258,.042,.912,.123,.133,.139,'teal')
    else:
        raise ValueError('Unsupported station '+str(row['id']))
