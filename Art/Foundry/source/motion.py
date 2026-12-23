"""Optional rigid transform studies. Never an authority for condition, speed or permissions."""
from math import pi
def apply(g,row):
    key=row['id']
    w,d,h=row.get('size_m',[1,1,1])
    def shift(clip,parts,dx=0,dy=0,dz=0):
        for part in parts.split():
            assert part in g.groups,(key,part)
            g.shifts.setdefault(clip,{})[part]=(dx,dy,dz)
    def rotate(clip,parts,axis=(1,0,0)):
        for part in parts.split():
            assert part in g.groups
            g.clips.setdefault(clip,{})[part]=([0,.25,.5,.75,1],axis,[0,.5*pi,pi,1.5*pi,2*pi])
    if key.startswith('h') and key[1:].isdigit():
        for part in g.groups:
            if part.startswith('Wheel_'):rotate('WheelRoll',part)
        if key in ['h03','h04']:shift('CarriageLift','Carriage',dz=.54)
        if key in ['h07','h08']:shift('TravellingHoist','Trolley Cable Hook',dx=.28)
    if key in ['m03','m04','m10','m13','m14','m18','m33','m38','m53','m74']:
        shift('Stroke',{'m03':'Shear','m13':'Ram Punch','m14':'Ram Punch','m74':'Ram Indenter'}.get(key,'Ram'),dz=-min(h*.033,.074))
    if key in ['m06','m07','m08']:shift('Traverse','Carriage Quill'+(' BrushSkirt' if key=='m08' else ''),dy=.071*d)
    if key in ['m05','m36','m67','m46','m76','m20','m21']:
        a,b={'m05':('DoorL','DoorR'),'m36':('SlideL','SlideR'),'m67':('SlideL','SlideR'),'m20':('Access_0','Access_1'),'m21':('Access_0','Access_1')}.get(key,('LeftDoor','RightDoor'))
        shift('PanelTravel',a,dx=-.064*w);shift('PanelTravel',b,dx=.064*w)
    if key=='m24':
        g.pivots['Chuck']=(-.147*w,0,.727*h)
        rotate('SpindleTurn','Chuck')
        shift('FeedTravel','Saddle Slide Post',dx=-.068*w)
    if key in ['m25','m26']:shift('DrillFeed','Quill',dz=-.036*h)
    if key=='m27':shift('TableTravel','Table',dx=.062*w)
    if key=='m29':shift('BoringFeed','Quill',dx=.027*w)
    if key in ['m30','m31']:rotate('ReelTurn','WireSpool')
    if key in ['m40','m48']:rotate('WheelTurn','Wheel Spindle')
    if key in ['m45','m47']:shift('HangerTravel','Hanger',dx=.10*w)
    if key=='m56':rotate('IndexTable','Turntable',(0,0,1))
    if key in ['m55','m59']:shift('TrolleyTravel','Trolley Cable Hook',dx=.04*w)
    if key=='m71':
        shift('Measure','Probe Carriage',dx=.09*w)
        shift('BridgeTravel','Bridge Probe Carriage',dy=.055*d)
    if key=='m72':shift('FocusTravel','Camera',dz=-.024*h)
    if key=='m73':shift('Trace','Slide Stylus',dx=.06*w)
    if key=='m78':rotate('ShaftTurn','Shaft')
    if key=='kit_gate':shift('Retract','Stop',dz=-.133)
    if key in ['y00','y01','y02']:shift('ShutterTest','Shutter',dz=.30)
