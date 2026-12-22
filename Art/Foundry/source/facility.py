"""Original UNM facility kit. Metres, Z up, front -Y. All loads are separate.
Room modules and absent dimensions are illustrative. No compliance or fit claim.
The crane span is the working axis. Lift ratings are not model heights.
"""
from math import pi, cos, sin


def pair(offset):
    return (-offset, offset)


def grid(start, end, count):
    return [start+i*(end-start)/(count-1) for i in range(count)]


def panel(g, x, y, z, w=.24, h=.29, part="Control"):
    b = g.box
    b(x,y,z,w,.075,h,"ink",part=part)
    b(x,y-.04,z+.08*h,w*.82,.012,h*.6,"screen",.002,part)
    for j,c in enumerate(("green","yellow","red")):
        g.cyl(x+(j-1)*w*.25,y-.045,z-h*.32,w*.046,.018,c,"y",10,part)


def rail(g, a, b, z, h=1., c="yellow", part="Railing"):
    for x,y in (a,b):
        g.cyl(x,y,z+h/2,.022,h,c,part=part)
    for rise in (h*.52,h):
        g.rod((*a,z+rise),(*b,z+rise),.021,c,part)


def frame(g,w,d,h,c="teal",brace=True):
    for x in pair(w/2-.05):
        for y in pair(d/2-.05):
            g.box(x,y,h/2,.064,.064,h,c,part="Frame")
            g.box(x,y,.018,.1,.1,.036,"ink",part="Frame")
        if brace:
            for k in range(4):
                sign=(-1)**k
                g.rod((x,(d/2-.05)*sign,.08+k*(h-.16)/4),
                      (x,-(d/2-.05)*sign,.08+(k+1)*(h-.16)/4),.016,"steel","Brace")


def empty_bin(g,x,y,z,w,d,h,c):
    b = g.box
    b(x,y,z+.01,w,d,.02,c)
    b(x,y+d/2-.01,z+h/2,w,.02,h,c)
    b(x,y-d/2+.01,z+h*.29,w,.02,h*.58,c)
    for s in pair(w/2-.01):
        b(x+s,y,z+h/2,.02,d,h,c)
    b(x,y-d/2-.003,z+h*.31,w*.55,.006,h*.23,"paper",.001)


def zone(g, w, d, c, count=1, arrow=False):
    b=g.box
    b(0,0,.001,w,d,.002,"586567",0,"Pad")
    for x in pair(w/2-.053):
        b(x,0,.003,.095,d-.012,.002,c,0,"Paint")
    for y in pair(d/2-.053):
        b(0,y,.003,w-.21,.095,.002,c,0,"Paint")
    for i in range(1,count):
        for s in pair(d/2-.203):
            b(-w/2+w*i/count,s,.003,.065,.2,.002,"ivory",0,"Paint")
    if arrow:
        sign=1 if arrow>0 else -1
        r=min(w,d)/4
        b(0,-r*.27*sign,.003,.16*r,1.4*r,.002,c,0,"Paint")
        for j in range(8):
            for x in pair((j+.5)*.065*r):
                b(x,(.52-.065*j)*r*sign,.003,.063*r,.19*r,.002,c,0,"Paint")


def roller(g,x,y,z,w,d,n=12,part="Rollers"):
    for s in pair(w/2-.035):
        g.box(x+s,y,z-.04,.07,d,.115,"teal",part="Frame")
    rad=min(.054,.43*d/n)
    for i,v in enumerate(grid(-d*.5+rad,d*.5-rad,n)):
        g.cyl(x,y+v,z,rad,w-.13,"silver" if i%3 else "steel","x",16,part)


def cabinet(g,x,y,z,w,d,h,c="teal",n=5):
    b=g.box
    b(x,y,z+h/2,w,d,h,"ink")
    b(x,y,z+h-.025,w+.012,d+.01,.05,"steel")
    for j in range(n):
        pitch=(h-.11)/n
        t=z+.055+(j+.5)*pitch
        p="Drawer_%02d"%j
        b(x,y-d/2,t,w-.06,.035,pitch-.012,c,part=p)
        b(x,y-d/2-.024,t+pitch*.2,w*.77,.035,.025,"silver",part=p)
        b(x-w*.27,y-d/2-.019,t-pitch*.16,w*.19,.005,.032,"paper",.001,p)


def storage(g,row,i):
    b,l,r=g.box,g.cyl,g.rod
    w,d,h=row["size_m"]
    if i==0:
        frame(g,w,d,h,"blue")
        for z in (.22,1.89,3.56,5.23):
            for y in pair(.5):
                b(0,y,z,2.56,.08,.135,"orange")
            for x in pair(.7):
                b(x,0,z,.06,1,.06,"steel")
                b(x,-.543,z,.22,.006,.075,"paper",.001)
        for x in pair(1.3):
            b(x,-.495,.235,.10,.105,.47,"yellow")
    elif i==1:
        for x in grid(-2.92,2.92,5):
            for y in (-1.32,0,1.32):
                b(x,y,3,.105,.092,6,"blue")
                b(x,y,.12,.16,.16,.24,"yellow")
            for z in (.28,1.97,3.66):
                for sign in (-1,1):
                    if abs(x+.14*sign)>3: continue
                    b(x+.14*sign,0,z,.21,2.78,.085,"orange")
                    b(x+.054*sign,0,z+.09,.045,2.78,.13,"steel")
            b(x,0,5.9,.085,2.78,.12,"blue")
        for y in pair(1.32): b(0,y,5.88,6,.12,.18,"orange")
        for s in (-1,1): r((s*2.9,1.36,.2),(-s*2.9,1.36,5.8),.034,"steel")
    elif i==2:
        for x in (-2.4,-.8,.8,2.4):
            b(x,.51,1.5,.15,.19,3,"blue")
            b(x,0,.07,.2,1.3,.14,"ink")
            for z in (.43,1.12,1.81,2.5):
                b(x,-.08,z,.11,1.10,.082,"orange")
                b(x,-.60,z+.06,.11,.06,.18,"yellow")
                r((x,.46,z-.28),(x,.065,z-.045),.034,"steel")
        for a in (-2.4,.8):
            for s in (0,1): r((a+1.6*s,.53,.25),(a+1.6*(1-s),.53,2.78),.023,"steel")
    elif i==3:
        frame(g,w,d,h)
        for j in range(10):
            z=.14+j*.19
            p="Tray_%02d"%j
            for x in pair(1.47): b(x,0,z,.066,1.54,.08,"steel")
            for x in (-1.1,0,1.1): b(x,0,z,.044,1.46,.04,"silver",part=p)
            for y in pair(.71): b(0,y,z,2.92,.06,.065,"orange",part=p)
            b(0,-.765,z,.37,.05,.032,"ink",part=p)
    elif i==4:
        frame(g,w,d,h,"steel",False)
        for j in range(5):
            z=.095+j*.46
            b(0,0,z,1,.5,.045,"teal")
            if j<4:
                for x in (-.29,0,.29): empty_bin(g,x,-.018,z+.023,.275,.425,.26,("blue","teal","blue","orange")[j])
    elif i==5:
        frame(g,w,d,h,"blue")
        for j in range(4):
            z=.19+j*.45
            for y in pair(.55): b(0,y,z+y*.115,2.36,.09,.108,"orange")
            for y in grid(-.5,.5,11):
                l(0,y,z+.047+y*.115,.035,2.27,"silver","x",12,"Rollers")
            for x in grid(-1.1,1.1,6): r((x,-.51,z+.065),(x,.51,z+.18),.012,"ink")
            for x in grid(-.88,.88,5): b(x,-.599,z-.067,.2,.002,.06,"white",0)
    elif i==6:
        # Landing to the left of the storage deck. Keep a clear stair opening.
        for x in (-1.85,.5,2.89):
            for y in pair(1.9): b(x,y,1.21,.15,.15,2.42,"blue")
        b(.5,0,2.39,5,4,.18,"steel")
        b(-2.5,1.53,2.39,1,.93,.18,"steel")
        for n in range(13):
            y=-1.86+n*.234
            z=(n+1)*2.48/14
            b(-2.5,y,z-.04,.94,.235,.08,"dark")
            b(-2.5,y-.106,z,.935,.022,.01,"yellow")
        for x in (-2.95,-2.05):
            r((x,-1.94,.08),(x,1.13,2.36),.045,"blue")
            r((x,-1.88,1.08),(x,1.14,3.42),.028,"yellow")
            for j in (0,6,12): l(x,-1.86+j*.234,.59+j*.18,.026,.98,"yellow")
        rail(g,(-1.95,-1.96),(2.96,-1.96),2.48)
        rail(g,(-2.96,1.12),(-2.96,1.96),2.48)
        rail(g,(-2.96,1.96),(2.96,1.96),2.48)
        rail(g,(2.96,1.96),(2.96,-1.96),2.48)
        for z in (0,2.48):
            for y in (-.7,1.28):
                for x in (-1,.8,2.62):
                    height=2.52 if z else 2.16
                    for off in pair(.32): b(x,y+off,z+height/2,.064,.064,height,"teal")
                for k in range(5): b(.81,y,z+.12+.49*k,3.66,.7,.06,"silver")
    elif i in (7,11):
        zone(g,w,d,"yellow" if i==7 else "teal",5 if i==7 else 4,0 if i==7 else -1)
    elif i==8:
        cabinet(g,0,.018,0,1.186,.54,1.3,"blue",6)
        l(.49,-.283,1.17,.022,.02,"ink","y")
    elif i==9:
        for x in pair(1.46):
            for y in pair(.96): b(x,y,1.1,.072,.072,2.2,"yellow")
            for y in grid(-.88,.88,10): b(x,y,1.07,.014,.014,2.07,"ink",.003)
            for z in grid(.08,2.14,12): b(x,0,z,.02,1.95,.021,"dark")
        for y in pair(.96):
            for x in grid(-1.34,1.34,17): b(x,y,1.07,.018,.018,2.08,"ink",.003)
            for z in grid(.08,2.14,12): b(0,y,z,2.93,.02,.02,"dark")
            for z in (.08,2.14): b(0,y,z,2.97,.053,.065,"yellow")
        for x in pair(.51): b(x,-.96,1.1,.059,.06,2.2,"yellow")
        b(0,-.975,1.04,1,.048,.11,"yellow")
        b(.44,-.986,1.04,.12,.026,.22,"ink")
        b(-.18,-.98,1.58,.48,.036,.24,"orange")
    else:
        b(0,.018,.9,1.2,.56,1.8,"yellow")
        b(0,-.265,.96,1.125,.03,1.56,"ink")
        for j,x in enumerate(pair(.278)):
            p="Door_%d"%j
            b(x,-.278,.96,.542,.024,1.535,"yellow",part=p)
            for z in (.38,1.57):
                for off in (-.04,0,.04): b(x,-.294,z+off,.25,.009,.018,"dark",.002,p)
            b(x*.22,-.294,.94,.031,.012,.205,"ink",part=p)
            b(x,-.294,1.28,.25,.01,.125,"red",part=p)
        b(0,-.272,.095,1.09,.04,.082,"dark")


def wheels(g, half, y, radius, tyre, z=None, tag=""):
    if z is None: z=radius
    for s in (-1,1):
        x=s*(half-tyre*.5-.009)
        p="Wheel_%s_%s"%(tag or str(round(y*100)), "R" if s>0 else "L")
        g.cyl(x,y,z,radius,tyre,"rubber","x",24,p)
        g.cyl(x+s*.5*tyre,y,z,radius*.62,.012,"steel","x",20,p)
        g.cyl(x+s*.5*tyre,y,z,radius*.29,.018,"ink","x",16,p)
        for j in range(5):
            g.cyl(x+s*.5*tyre,y+radius*.435*cos(j*pi*.4),z+radius*.435*sin(j*pi*.4),
                  radius*.054,.017,"silver","x",8,p)


def seat(g,x,y,z,c="rubber"):
    b=g.box
    b(x,y,z-.11,.27,.27,.22,"ink")
    b(x,y,z,.435,.4,.102,c,.035)
    b(x,y+.17,z+.23,.405,.089,.435,c,.034)
    b(x,y+.12,z+.32,.29,.028,.072,"dark")
    for u in pair(.23):
        b(x+u,y+.04,z+.118,.026,.035,.192,"steel")
        b(x+u,y,z+.208,.048,.26,.042,"ink")


def steering(g,x,y,z):
    g.rod((x,y-.09,z-.26),(x,y,z),.034,"ink")
    for j in range(12):
        def rim(t):
            return (x+.151*cos(t),y+.118*sin(t),z-.091*sin(t))
        g.rod(rim(j*pi/6),rim((j+1)*pi/6),.014,"rubber")
        if j%4==1: g.rod((x,y,z),rim(j*pi/6),.012,"ink")


def forks(g, y, z, half, length=1.16):
    for x in pair(half):
        g.box(x,y-length*.5,z,.132,length,.044,"steel",part="Carriage")
        g.box(x,y,z+.25,.132,.048,.53,"steel",part="Carriage")
        g.box(x,y-length+.049,z+.023,.13,.069,.003,"yellow",.001,"Carriage")


def handling(g,row,i):
    b,l,r=g.box,g.cyl,g.rod
    w=row.get("width_cm",0)*.01
    if i==0:
        for y in pair(.343): wheels(g,.297,y,.075,.045)
        b(0,0,.161,.6,.94,.064,"teal")
        b(0,0,.203,.566,.91,.02,"dark")
        for x in pair(.247):
            l(x,.416,.573,.019,.79,"steel")
            r((x,.193,.203),(x,.416,.41),.016,"steel")
        for z in (.48,.75,.964): l(0,.416,z,.022,.529,"ink" if z>.9 else "steel","x")
    elif i in (1,2):
        for x in pair(.295):
            b(x,-.287,.098,.175,1.18,.067,"yellow",part="Lift")
            for y in (-.806,-.69):
                l(x,y,.046,.046,.142,"rubber","x",14,"LoadWheel")
        wheels(g,.18,.482,.102,.085)
        b(0,.302,.159,w,.305,.15,"yellow",part="Lift")
        if i==1:
            l(0,.482,.243,.124,.245,"ink")
            l(0,.482,.368,.056,.18,"silver")
            for x in pair(.135): r((x,.225,.23),(x,.45,.4),.032,"yellow")
        else:
            b(0,.458,.472,w,.613,.548,"orange",.042)
            b(0,.475,.737,w-.018,.566,.071,"ink")
            for z in (.34,.393,.446): b(0,.148,z,.39,.015,.022,"ink")
            l(.263,.375,.809,.038,.062,"red")
        y=.48 if i==1 else .58
        top=.878 if i==1 else 1.02
        r((0,y,.407 if i==1 else .762),(0,top,1.01),.03,"ink","Tiller")
        for x in pair(.153):
            r((0,top,1.01),(x,top,1.055),.022,"ink","Tiller")
            l(x,top,1.115,.019,.136,"rubber",part="Tiller")
        l(0,top,1.18,.027,.335,"rubber","x",16,"Tiller")
        b(0,top,1.157,.103,.096,.096,"red",part="Tiller")
    elif i in (3,4,5,6):
        pick=i==5
        reach=i==4
        tug=i==6
        c=("orange","teal","blue","yellow")[i-3]
        y0=-.64 if i==3 else -.48
        wheels(g,w/2,.668,.206 if i!=3 else .238,.15)
        if i==3 or tug:
            wheels(g,w/2,y0+.04,.294 if i==3 else .205,.152)
        else:
            for x in pair(w/2-.083):
                b(x,-.654,.128,.144,1.579,.154,"ink")
                l(x,-1.321,.102,.102,.15,"rubber","x",16,"FrontRoller")
                l(x,-1.321,.102,.049,.157,"silver","x",16,"FrontRoller")
        b(0,.116,.335,w-.347,1.61,.31,"ink",.027)
        b(0,.16,.535,w-.113,1.51,.104,c)
        b(0,.731,.724,w,.548,.488,c,.081)
        b(0,.987,.697,w*.67,.066,.222,"ink")
        for z in (.656,.705,.754): b(0,1.024,z,.4,.012,.012,"steel")
        for sign in (-1,1):
            b(sign*w*.374,.99,.824,.113,.049,.068,"red")
            b(sign*(w/2-.061),.61,.679,.119,.543,.168,"ink")
        if not pick:
            seat(g,-.058,.215,.79)
            b(0,-.341,.792,w*.66,.196,.4,"dark")
            steering(g,-.058,-.192,1.077)
            for j in range(3):
                x=.214+j*.047
                l(x,-.306,1.062,.01,.171,"steel")
                l(x,-.306,1.154,.02,.045,"orange" if j==0 else "ink")
        else:
            b(0,-.047,.605,.87,.75,.042,"rubber",part="Platform")
            for x in pair(.418): rail(g,(x,-.39),(x,.389),.61,.874,"yellow","Platform")
            panel(g,.259,.416,1.266)
        for x in pair(w/2-.094):
            for y in (-.436,.486): b(x,y,1.3,.049,.068,1.51,"ink")
            b(x,.029,2.045,.081,1.056,.077,"ink")
            b(x,-.464,1.99,.116,.081,.077,"ivory")
        for y in grid(-.462,.52,7): b(0,y,2.046,w-.13,.04,.061,"ink")
        l(.293,.45,2.135,.058,.109,"orange")
        if tug:
            r((0,1,.303),(0,1.566,.254),.049,"ink","Hitch")
            b(0,1.515,.258,.265,.129,.12,"steel")
            wheels(g,.5,1.894,.138,.095)
            wheels(g,.5,3.252,.138,.095)
            b(0,2.565,.304,1,2,.123,"blue",part="Trailer")
            b(0,2.565,.381,.975,1.956,.037,"wood",part="Trailer")
            for y in (1.624,3.5): rail(g,(-.446,y),(.446,y),.4,.59,"yellow","Trailer")
        else:
            y=-.82 if i==3 else -.671
            for x in pair(.343):
                b(x,y,1.2,.083,.134,2.22,"ink")
                b(x,y-.068,1.26,.049,.042,2.05,"steel",part="Mast")
                l(.69*x,y,.73,.044,1.15,"steel")
                l(.69*x,y,1.769,.027,.981,"silver",part="Mast")
            b(0,y,2.284,.76,.13,.081,"dark")
            for z in (.228,.55,.984): b(0,y-.116,z,.786,.059,.063,"ink",part="Carriage")
            for x in grid(-.365,.365,7): b(x,y-.116,.614,.023,.032,.74,"dark",part="Carriage")
            forks(g,y-.171,.157,.231)
            if reach:
                for x in pair(.31):
                    for s in (-1,1): r((x,y,.546+.254*s),(x,-.376,.546-.254*s),.033,"teal","Pantograph")
    elif i in (7,8):
        if i==7:
            for x in pair(8.85):
                b(x,0,7.51,.3,2.658,.287,"ink")
                for y in pair(1.008): l(x,y,7.375,.162,.29,"steel","x")
            for y in pair(.566):
                b(0,y,7.894,18,.226,.474,"yellow",part="Bridge")
                b(0,y,8.152,18,.298,.05,"steel",part="Bridge")
                for x in grid(-8.45,8.45,13): b(x,y,7.907,.06,.261,.434,"orange",part="Bridge")
            x,z=1.5,7.67
            b(x,0,8.304,1.75,1.58,.257,"blue",part="Trolley")
            for s in pair(.56): l(x+s,0,8.48,.16,1.19,"ink","y",16,"Trolley")
        else:
            l(-1.77,0,.061,.229,.122,"ink")
            l(-1.77,0,2.14,.144,4.28,"yellow")
            for j in range(8): l(-1.77+.188*cos(j*pi/4),.188*sin(j*pi/4),.128,.022,.056,"silver",n=6)
            b(.23,0,3.62,4,.19,.243,"yellow",part="Boom")
            l(-1.77,0,3.593,.179,.37,"dark")
            r((-1.77,0,4.202),(1.885,0,3.743),.044,"steel","Boom")
            x,z=1.323,3.186
        b(x,0,z,.59,.574,.434,"ink",part="Trolley")
        l(x,0,z,.19,.66,"steel","y",16,"Trolley")
        for s in pair(.129): r((x+s,0,z-.14),(x+s*.47,0,z-1.71),.011,"dark","Cable")
        b(x,0,z-1.744,.241,.18,.204,"yellow",part="Hook")
        for j in range(8):
            def hook(a): return x+.096*cos(a),0,z-1.984+.104*sin(a)
            r(hook(pi*.5+j*pi/5),hook(pi*.5+(j+1)*pi/5),.024,"ink","Hook")
    else:
        roller(g,0,0,.79,.909,2.12,19)
        for y in pair(.84):
            b(0,y,.237,.83,.057,.051,"steel")
            for x in pair(.389):
                b(x,y,.372,.058,.06,.702,"ink")
                l(x,y,.034,.064,.068,"rubber")
        l(.516,.647,.674,.105,.32,"blue","y")
        b(.484,.853,.69,.163,.14,.188,"ink")
        l(-.46,-.86,.837,.034,.088,"red")


def table(g,x,y,w,d,h=.84,c="wood"):
    b=g.box
    b(x,y,h-.036,w,d,.072,c)
    for u in pair(w/2-.068):
        for v in pair(d/2-.069):
            b(x+u,y+v,(h-.072)/2,.061,.061,h-.072,"ink")
            b(x+u,y+v,.026,.079,.079,.052,"rubber")
        b(x+u,y,.205,.045,d-.11,.046,"dark")


def monitor(g,x,y,z):
    b=g.box
    b(x,y,z+.017,.24,.168,.034,"dark")
    b(x,y,z+.129,.052,.046,.246,"steel")
    b(x,y,z+.331,.53,.047,.327,"ink")
    b(x,y-.026,z+.331,.49,.009,.282,"glass")
    for j in range(3): b(x-.096+.021*j,y-.032,z+.399-j*.056,.169+.042*j,.003,.015,"screen",0)
    b(x,y-.239,z+.017,.368,.127,.034,"ink")


def packing(g,i):
    b,l,r=g.box,g.cyl,g.rod
    if i==0:
        table(g,0,0,1.86,.83)
        for x in pair(.853): b(x,.343,1.32,.051,.051,1.07,"teal")
        b(0,.323,1.75,1.857,.36,.062,"teal")
        l(0,.287,1.336,.024,1.76,"steel","x")
        l(-.177,.287,1.336,.159,1.087,"paper","x",24,"Roll")
        b(-.176,.131,1.18,1.08,.009,.311,"paper")
        l(.684,.133,.954,.099,.221,"blue")
        b(-.396,-.267,.864,.74,.272,.044,"dark")
        b(0,.006,.257,1.62,.665,.049,"steel")
    elif i==1:
        for x in (-1.55,-.55,.55,1.55):
            for y in pair(.647): b(x,y,.312,.147,.147,.624,"ink")
            b(x,0,.583,.164,1.577,.13,"blue")
        for y in grid(-.706,.706,9): b(0,y,.687,3.937,.147,.076,"wood")
        for x in pair(1.827):
            for y in pair(.622):
                b(x,y,.834,.061,.099,.246,"ink")
                l(x*.96,y,.871,.026,.293,"steel","x")
                l(x*1.05,y,.871,.018,.164,"orange")
        for x in pair(1.725): b(x,.822,1.302,.085,.083,1.55,"teal")
        b(0,.822,2.045,3.576,.084,.071,"teal")
        for x in pair(.983):
            l(x,.822,1.706,.016,.6,"ink")
            b(x,.806,1.395,.197,.123,.127,"orange")
            b(x,.792,1.28,.064,.079,.127,"ink")
    elif i==2:
        l(0,0,.07,1.021,.139,"dark",n=48)
        l(0,0,.159,.947,.054,"steel",n=48,part="Table")
        for x in pair(.399): b(x,0,.19,.074,1.331,.008,"yellow",.001,"Table")
        b(1.322,0,.075,.719,.852,.15,"ink")
        b(1.467,0,1.46,.302,.494,2.683,"teal")
        b(1.303,0,1.514,.041,.223,2.442,"ink")
        b(1.174,0,1.28,.24,.631,.829,"dark",part="Carriage")
        for z in (.921,1.645): b(1.066,0,z,.486,.616,.051,"yellow",part="Carriage")
        l(.943,.061,1.282,.179,.68,"ivory",part="Film")
        l(.929,-.217,1.282,.049,.68,"silver",part="Film")
        panel(g,1.456,-.272,1.234)
    elif i==3:
        b(0,0,.067,1.819,1.822,.132,"ink")
        b(0,0,.141,1.767,1.765,.052,"steel",part="Scale")
        for x in pair(.82): b(x,0,.171,.062,1.744,.008,"yellow",.001)
        b(.998,.814,.676,.091,.099,1.352,"dark")
        panel(g,.998,.769,1.359,.516)
        b(.998,.649,1.025,.399,.31,.255,"blue")
        b(.998,.493,1.029,.268,.021,.06,"ink")
        b(.998,.479,.961,.211,.019,.121,"paper")
    elif i==4:
        roller(g,0,0,.419,1.56,2.21,18)
        for x in pair(.794):
            b(x,0,1.068,.123,.32,2.136,"orange")
            b(x*.914,0,1.219,.02,.201,1.55,"ink")
            for y in pair(.847): b(x*.904,y,.196,.081,.097,.392,"steel")
        b(0,0,2.114,1.708,.326,.139,"orange")
        b(.961,0,.682,.423,.462,1.329,"blue")
        panel(g,.971,-.247,1.166)
        l(1.28,0,.765,.415,.153,"rubber","x",28,"Spool")
        l(1.28,0,.765,.189,.198,"orange","x",24,"Spool")
    elif i==5:
        zone(g,2.18,5.96,"orange",1,-1)
        for x in pair(.859):
            b(x,2.731,.094,.339,.313,.188,"ink")
            l(x,2.732,.472,.068,.811,"yellow")
            l(x,2.732,.733,.069,.096,"rubber")
    else:
        truck=i==6
        d=6.22 if truck else 13.6
        b(0,0,2.493,2.454,d,2.528,"ivory",.034,"BodyShell")
        b(0,0,1.154,2.482,d+.036,.186,"steel")
        b(0,0,.899,1.54,d,.326,"ink")
        for x in pair(1.232):
            for y in grid(-d*.5+.068,d*.5-.068,9 if truck else 18):
                b(x,y,2.492,.037,.049,2.53,"silver")
                b(x,y,1.137,.049,.112,.059,"orange")
            b(x,0,1.754,.025,d,.248,"teal")
        for x in pair(.613):
            b(x,d*.5+.034,2.49,1.19,.067,2.43,"silver",part="Door")
            for s in pair(.381): l(x+s,d*.5+.077,2.473,.024,2.18,"ink")
            b(x,d*.5+.014,.878,.461,.084,.164,"red")
        b(0,d*.5+.031,.536,2.315,.137,.137,"steel")
        if truck:
            y=-d*.5-1.063
            b(0,y,1.196,2.31,2,.695,"teal",.071)
            b(0,y,2.015,2.284,1.875,1.041,"glass",.06)
            b(0,y,2.654,2.332,2.03,.344,"teal",.074)
            b(0,y-1.011,1.238,1.183,.095,.428,"ink")
            for z in (1.139,1.242,1.345): b(0,y-1.062,z,1.09,.022,.033,"steel")
            b(0,y-.872,.76,2.337,.331,.278,"dark")
            for x in pair(1.086):
                for v in pair(.898): b(x,y+v,2.016,.107,.112,1.081,"teal")
                b(x*.802,y-1.015,1.18,.37,.084,.16,"white")
                b(x*1.166,y-.814,2.035,.277,.139,.374,"ink")
            wheels(g,1.18,y,.469,.271)
            wheels(g,1.206,1.887,.49,.33)
        else:
            for y in (3.527,4.759,5.991): wheels(g,1.207,y,.509,.306)
            for x in pair(.818):
                b(x,-4.63,.469,.13,.146,.938,"dark")
                b(x,-4.63,.045,.308,.317,.09,"ink")
                for z in (.441,.825): b(x*1.427,-1.21,z,.08,6.153,.136,"silver")


def whiteboard(g,x,y,w,n):
    b=g.box
    b(x,y,1.669,w,.081,1.177,"ink")
    b(x,y-.046,1.669,w-.08,.022,1.077,"white")
    b(x,y-.09,1.086,w,.192,.047,"steel")
    step=(w-.14)/n
    for j in range(n):
        u=x+(j-(n-1)*.5)*step
        b(u,y-.061,2.076,step-.03,.009,.117,("teal","orange","blue","green")[j%4],.001)
        for k in range(1+j%3):
            b(u,y-.061,1.873-.183*k,step*.714,.009,.119,"paper",.001)
            b(u-step*.203,y-.067,1.878-.183*k,.039,.003,.071,"ink",0)


def stool(g,x,y):
    l=g.cyl
    l(x,y,.031,.216,.062,"dark")
    l(x,y,.296,.042,.513,"steel")
    l(x,y,.573,.19,.069,"teal")


def room(g,i):
    b,l,r=g.box,g.cyl,g.rod
    c=("teal","blue","orange","green","blue","teal","orange","yellow","teal","orange","blue","yellow","orange","teal","green","blue")[i]
    b(0,0,.019,5,4,.038,"A4ACA6")
    b(0,1.943,1.357,5,.114,2.714,"ivory")
    b(-2.446,0,.636,.108,3.904,1.272,"ivory")
    b(0,1.876,2.492,4.998,.026,.156,c)
    b(0,1.871,.129,4.964,.036,.173,"ink")
    b(-2.383,0,.129,.028,3.739,.173,"ink")
    for y in pair(1.93): b(0,y,.043,4.924,.054,.01,c,.002)
    b(2.429,0,.043,.068,3.873,.01,c,.002)
    for x in (-2.171,2.171): b(x,1.862,1.348,.061,.056,2.621,"steel")
    if i==0:
        table(g,-.432,.01,1.779,.925,.755)
        for x in (-1.012,.095):
            for y in pair(.748): stool(g,x,y)
        cabinet(g,-1.245,1.512,.038,1.698,.642,.878)
        b(-1.654,1.591,1.156,.397,.391,.499,"ink")
        b(-1.645,1.396,1.15,.285,.016,.22,"steel")
        b(1.841,1.421,.965,.816,.785,1.854,"white",.038)
        b(1.832,1.024,1.277,.787,.035,.041,"dark")
        b(1.55,.989,.91,.041,.05,.533,"steel")
        l(-.017,1.82,1.892,.272,.049,"ink","y",32)
        l(-.017,1.789,1.892,.248,.019,"paper","y",32)
        for x,z in ((.146,1.89),(-.1,2.004)): r((-.017,1.77,1.892),(x,1.77,z),.01,"ink")
    elif i==1:
        for j in range(9):
            x=(j-4)*.454
            b(x,1.566,.998,.45,.609,1.919,"ink")
            b(x,1.254,1.019,.421,.035,1.824,("blue","teal","blue")[j%3])
            for z in (.271,.318,1.7,1.742,1.784): b(x,1.232,z,.247,.014,.022,"dark")
            b(x+.129,1.209,1.053,.038,.077,.154,"silver")
            b(x,1.228,1.531,.138,.021,.061,"paper")
        for y in (.267,-1.047): table(g,.015,y,2.992,.486,.514)
    elif i==2:
        for x in (-1.41,0,1.41):
            b(x,0,.571,.31,1.229,1.068,"steel")
            b(x,0,1.146,.347,1.266,.107,"ink")
            b(x,-.441,1.204,.165,.266,.025,"screen")
            if x<1:
                l(x+.202,0,.715,.135,.167,"blue","x")
                for k in range(3):
                    a=k*2*pi/3
                    r((x+.249,0,.714),(x+1.062,.423*cos(a),.714+.424*sin(a)),.029,"silver")
        for x in pair(.704):
            panel(g,x,1.81,1.461,.37,.538)
            b(x,1.818,2.009,.465,.051,.215,"green")
    elif i==3:
        table(g,-.672,.208,2.037,.868,.733,"steel")
        b(-.666,.203,.813,2.022,.833,.159,"teal",.055)
        b(-1.381,.213,.952,.422,.73,.136,"white",.055)
        b(-.325,1.783,1.53,.762,.189,.825,"green")
        # Illustration of bandage on the supply cabinet.
        b(-.326,1.68,1.531,.483,.025,.149,"ivory")
        for x in pair(.165): l(-.326+x,1.659,1.531,.021,.015,"teal","y")
        cabinet(g,1.468,1.438,.038,1.324,.688,.944,"white")
        l(.687,.502,1.038,.026,2,"steel")
        l(.687,.502,2.028,.02,.49,"steel","x")
        b(.84,.502,1.805,.154,.078,.257,"glass")
        stool(g,.592,-.862)
    elif i in (4,5,6,7):
        whiteboard(g,-.346,1.816,3.011 if i!=5 else 1.913,5 if i in (4,7) else 3)
        if i==7:
            for x in (-1.724,.112,1.736): b(x,-.776,.046,.747,.062,.019,"yellow")
            b(1.608,.741,.59,.512,.469,1.097,"teal")
            b(1.608,.741,1.166,.646,.517,.056,"wood")
            l(1.607,.741,1.237,.071,.091,"orange")
        elif i==6:
            for x in pair(1.076):
                for y in (.65,-.782):
                    table(g,x,y,1.685,.584,.766,"paper")
                    for s in pair(.441):
                        stool(g,x+s,y-.511)
                        b(x+s,y,.775,.328,.218,.017,"blue")
        else:
            for x in ([-1.109,.702] if i==4 else [-.613]):
                table(g,x,.505,1.78,.816,.78)
                monitor(g,x-.194,.721,.78)
                seat(g,x,.034,.476,"blue")
                l(x,.034,.163,.056,.276,"ink")
                l(x,.034,.072,.256,.084,"steel")
                b(x+.467,.42,.793,.354,.282,.026,"paper")
            if i==5:
                for x in (-1.171,.247): stool(g,x,-.995)
                cabinet(g,1.647,1.473,.038,.798,.673,1.404,"dark",4)
                b(1.647,.074,.357,1.129,.721,.625,"teal",.075)
                b(1.647,.399,.817,1.137,.154,.543,"teal",.062)
    elif i in (8,9,10,11,12,13,15):
        table(g,-.475,1.171,3.194,.987,.924,"silver" if i in (8,15) else "wood")
        cabinet(g,1.766,1.312,.038,.959,.787,.886,c)
        if i in (8,15):
            monitor(g,.478,1.311,.924)
            stool(g,-.631,.13)
            if i==8:
                b(-1.066,1.133,1.004,1.367,.791,.16,"dark")
                for x in (-1.639,-.498): b(x,1.274,1.495,.09,.174,.849,"white")
                b(-1.067,1.274,1.897,1.279,.196,.153,"blue")
                b(-.931,1.163,1.79,.214,.194,.323,"teal",part="Probe")
                l(-.931,1.134,1.468,.029,.329,"silver",part="Probe")
                table(g,1.421,-.97,1.548,.674,.87,"steel")
            else:
                b(-.56,1.132,.935,2.717,.785,.022,"teal")
                for x in (-1.904,.978): b(x,1.522,1.51,.093,.101,1.25,"white")
                b(-.464,1.161,2.106,3.071,.978,.24,"white")
                for x in grid(-1.698,.716,13): b(x,1.159,2.23,.094,.779,.022,"steel")
                b(1.716,-.685,.062,1.224,1.966,.047,"blue")
                for x in (1.215,2.201): l(x,-.792,.787,.04,1.49,"silver")
                l(1.705,-.792,1.523,.039,1.117,"steel","x")
                b(1.701,-.792,1.006,.54,.084,.892,"white")
        elif i in (9,10,11):
            b(-.471,1.814,1.657,3.149,.092,1.218,"dark")
            for j,x in enumerate(grid(-1.804,.894,10)):
                l(x,1.74,1.761,.022,.483,"steel")
                l(x,1.74,1.514,.041,.194,"orange" if j%3 else "teal")
                l(x,1.74,2.015,.054,.053,"silver","y")
            if i==9:
                b(-.685,1.211,.943,1.215,.805,.038,"teal")
                for s in pair(.195): b(-.664+s,.981,1.058,.125,.284,.207,"blue")
                r((-1.566,1.41,.922),(-1.286,1.177,1.66),.025,"ink")
                l(-1.287,1.177,1.641,.154,.087,"white")
                stool(g,-.661,.191)
            elif i==10:
                for x in pair(1.155):
                    b(x,-.657,.129,.336,1.624,.186,"ink")
                    b(x,-.657,1.168,.25,.281,2.211,"blue")
                    b(x,-.827,1.126,.113,.061,1.764,"steel")
                    for s in pair(.553):
                        r((x,-.657,.358),(x*.384,-.657+s,.358),.081,"yellow","LiftArms")
                        l(x*.384,-.657+s,.439,.101,.056,"rubber",part="LiftArms")
            else:
                cabinet(g,0,-.774,.038,2.968,.616,1.021,"blue")
                for x in grid(-1.537,1.537,15): l(x,-.778,1.856,.014,1.54,"ink")
                for z in (1.111,1.447,2.557): b(0,-.778,z,3.145,.054,.057,"yellow")
        elif i==12:
            monitor(g,-1.065,1.265,.924)
            b(-.116,1.083,1.001,.629,.672,.152,"steel")
            panel(g,.24,1.284,1.137)
            b(.68,-.799,.138,1.945,1.587,.199,"dark")
            b(.68,-.799,.254,1.875,1.532,.033,"silver")
            for x in (-.191,1.551): b(x,-.798,.274,.076,1.494,.006,"yellow",0)
        else:
            for z in (.933,1.325,1.717):
                b(-.47,1.421,z,2.894,.481,.042,"ink")
                for x in grid(-1.635,.695,6): empty_bin(g,x,1.42,z+.021,.421,.424,.27,"blue" if x<0 else "orange")
            for x in (-1.957,1.024): b(x,1.625,1.447,.068,.071,1.062,"teal")
            table(g,0,-.787,2.247,.97,.821)
    else:
        for x,c in zip((-1.533,-.023,1.491),("blue","teal","orange")):
            empty_bin(g,x,.41,.15,1.17,1.26,.951,c)
            b(x,1.061,1.449,1.166,.079,.837,c)
            for u in pair(.489):
                for v in pair(.48): l(x+u,.411+v,.131,.093,.12,"rubber","x")
            b(x,1.842,2.116,.796,.043,.273,c)


def site(g,i):
    b,l,r=g.box,g.cyl,g.rod
    if i in (0,1,2):
        c=("teal","orange","blue")[i]
        for x in pair(1.698):
            b(x,.053,2.121,.497,.356,4.241,"ivory")
            b(x*.907,-.214,1.833,.19,.298,3.666,"rubber")
            b(x,-.216,.241,.394,.268,.429,"ink")
            l(x*1.014,-.611,.538,.094,1.075,"yellow")
            for z in (.333,.743): l(x*1.014,-.611,z,.097,.122,"ink")
            b(x,-.208,2.178,.176,.173,.545,"dark")
            for z,light in ((2.061,"green"),(2.284,"red")): l(x,-.298,z,.066,.033,light,"y")
        b(0,0,3.961,3.746,.411,.56,c)
        b(0,-.237,3.63,3.266,.242,.303,"rubber")
        for j in range(10):
            z=.172+j*.346
            b(0,.048,z,2.914,.125,.335,"silver",part="Shutter")
            if j==4:
                for x in (-.882,0,.882):
                    b(x,-.022,z,.697,.034,.247,"ink",part="Shutter")
                    b(x,-.043,z,.614,.022,.182,"glass",part="Shutter")
        b(0,-.073,.067,2.927,.059,.119,"dark",part="Shutter")
        for k in range(i+1):
            x=(k-i/2)*.587
            sign=1 if i==0 or i==2 and k%2==0 else -1
            for s in pair(.167):
                r((x+s,-.236,3.988-sign*.076),(x,-.236,3.988+sign*.076),.034,"white")
    elif i==3:
        b(0,0,.115,2.196,2.78,.23,"ink")
        b(0,.19,.281,2.141,2.35,.111,"steel",part="Deck")
        b(0,-1.206,.282,2.123,.409,.083,"dark",part="Lip")
        for x in grid(-.913,.913,9): l(x,-.997,.313,.044,.162,"silver","x",14,"Hinge")
        for x in pair(.969):
            for y in grid(-.81,1.197,10): b(x,y,.341,.135,.11,.009,"yellow",.002,"Deck")
        for x in grid(-.805,.805,7): b(x,.199,.339,.017,2.197,.006,"dark",.001,"Deck")
    elif i==4:
        zone(g,3.63,16.8,"yellow",1,1)
        for x in pair(1.435):
            for y in (-7.7,7.7):
                l(x,y,.359,.061,.711,"orange")
                l(x,y,.585,.063,.064,"white")
                l(x,y,.06,.145,.109,"ink")
    elif i==5:
        b(-1.414,0,.11,2.802,2.787,.22,"steel")
        b(-1.414,0,.688,2.53,2.531,.952,"ivory")
        b(-1.414,0,1.665,2.483,2.479,1.034,"glass")
        for x in (-2.646,-1.412,-.177):
            for y in pair(1.238): b(x,y,1.666,.072,.079,1.107,"white")
        for y in pair(1.266): b(-1.413,y,1.127,2.514,.136,.089,"teal")
        b(-1.413,0,2.329,2.726,2.705,.36,"ivory")
        b(-1.413,0,2.548,2.93,2.928,.149,"teal")
        b(.397,-.087,.57,.404,.479,1.138,"orange")
        l(.397,-.321,1.03,.15,.136,"ink","y")
        b(2.47,-.317,1.031,4.282,.104,.164,"white",part="Barrier")
        for x in grid(.891,4.338,7): b(x,-.317,1.031,.298,.112,.166,"red",part="Barrier")
        l(.397,-.063,1.21,.072,.148,"yellow")
    elif i==6:
        b(0,0,3.027,6,.247,.658,"ivory")
        b(0,-.141,3.086,6,.052,.167,"teal")
        b(-2.607,0,1.353,.785,.242,2.706,"ivory")
        b(-1.617,0,2.479,1.211,.241,.453,"ivory")
        b(-1.617,0,1.133,1.185,.106,2.261,"blue",part="Door")
        b(-1.617,-.067,1.537,.691,.036,.802,"glass",part="Door")
        l(-1.229,-.128,.983,.022,.204,"silver","x",part="Door")
        b(-1.139,-.091,.982,.039,.074,.049,"ink",part="Door")
        b(.999,0,.532,4.002,.241,1.064,"ivory")
        b(.999,0,1.881,3.987,.107,1.641,"glass")
        for x in grid(-.948,2.947,5): b(x,0,1.882,.094,.24,1.65,"steel")
        for z in (1.073,2.189,2.654): b(.995,0,z,3.998,.248,.079,"steel")
    elif i==7:
        zone(g,1.78,4,"yellow",1,1)
        for y in pair(.99): rail(g,(-.809,y-.937),(-.809,y+.937),.004)
    else:
        zone(g,3.78,6.54,"ivory")
        for y in grid(-.866,.866,5): b(0,y,.003,3.446,.204,.002,"white",0)
        for y in pair(1.317):
            b(0,y,.003,3.402,.074,.002,"yellow",0)
            for j in range(3): b(0,y*(1.363+.418*j),.003,.093,.344,.002,"ivory",0)


class _Origin:
    """Offset local drawings into the plan-centred placement frame."""
    def __init__(self, model, x, y):
        self.model,self.dx,self.dy=model,x,y

    def box(self,x,y,z,*args,**kw):
        self.model.box(x+self.dx,y+self.dy,z,*args,**kw)

    def cyl(self,x,y,z,*args,**kw):
        self.model.cyl(x+self.dx,y+self.dy,z,*args,**kw)

    def rod(self,a,b,*args,**kw):
        self.model.rod((a[0]+self.dx,a[1]+self.dy,a[2]),
                       (b[0]+self.dx,b[1]+self.dy,b[2]),*args,**kw)


_offsets={
    "s08":(0,.00025),"s09":(0,.0015),"s10":(0,.001),
    "h01":(0,-.0245),"h02":(0,-.0955),"h03":(0,.5605),"h04":(0,.486),
    "h05":(0,.486),"h06":(0,-1.438),"h08":(-.1155,0),"h09":(-.0635,0),
    "p00":(0,-.044),"p01":(0,-.0395),"p02":(-.33025,0),"p03":(-.17325,0),
    "p04":(-.26175,0),"p06":(0,1.0175),"p07":(0,-.0425),
    "y00":(0,.2385),"y01":(0,.2385),"y02":(0,.2385),"y03":(0,.01025),
    "y05":(-.8665,0),"y06":(0,.0215)
}


def build(g,row):
    key=row["id"]
    i=int(key[1:])
    if key in _offsets: g=_Origin(g,*_offsets[key])
    if key[0]=="s": storage(g,row,i)
    elif key[0]=="h": handling(g,row,i)
    elif key[0]=="p": packing(g,i)
    elif key[0]=="r": room(g,i)
    elif key[0]=="y": site(g,i)
    else: raise ValueError("Facility id expected: "+key)

