"""Foundry · metric industrial kits. z-up recipes, front -y. glTF +Y up and +Z forward."""
import numpy as np, math, itertools, json, struct, functools, collections
from pathlib import Path
from math import sin,cos,pi
palette=dict(ink='192F37',steel='8C9EA6',dark='364953',teal='147975',orange='E37033',yellow='F5BC35',ivory='D4DCD9',glass='356578',red='CB3B2F',green='3A9D69',rubber='222C32',silver='C6D0D2',blue='315F94',wood='B48856',paper='F0E6CA',black='141F26',screen='51C8C5',white='F3F4EC')
surfaces={'Paint':(.13,.39),'Bright metal':(.76,.29),'Polymer':(.01,.72),'Glazing':(.3,.17),'Textile':(.0,.88)}
def unit(a):
    n=np.linalg.norm(a)
    if n<1.e-10:raise ValueError('Zero vector')
    return a/n
def mat(c):
    s=palette.get(c,c).lstrip('#')
    if len(s)!=6:raise ValueError(c)
    rgb=np.array(list(bytes.fromhex(s)))/255.
    rgb=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
    k='Bright metal' if c in ('steel','silver') else 'Polymer' if c in ('wood','paper','rubber','black') else 'Glazing' if c in ('screen','glass') else 'Paint'
    return k,rgb
def basis(v):
    z=unit(np.asarray(v,dtype=float))
    x=unit(np.cross([0,1,0] if abs(z[1])<.9 else [0,0,1],z))
    return np.stack([x,np.cross(z,x),z])
def xyz(a):
    a=np.array(a,dtype=float)
    return a[..., [0,2,1]]*[1,1,-1]
@functools.lru_cache(None)
def cube(bevel):
    # vertices on the three chamfer planes incident on a corner
    p=[];norm=[];ix=[]
    for key in itertools.product((-1,0,1),repeat=3):
        count=sum(map(abs,key))
        if not count or (not bevel and count>1):continue
        n=unit(np.array(key,dtype=float));u,v,_=basis(n)
        points=[]
        for signs in itertools.product((-1,1),repeat=3):
            if any(a and a!=b for a,b in zip(key,signs)):continue
            for axis in range(3):
                if key[axis]==0:continue
                inset=np.array(signs);inset[axis]=0
                q=np.array(signs)-.2*inset
                points.append((np.arctan2(q@v,q@u),signs,inset))
        start=len(p)
        for _,s,d in sorted(points,key=lambda a:a[0]):
            p.append((s,d));norm.append(n)
        for i in range(1,len(points)-1):ix.extend((start,start+i,start+i+1))
    p=np.array(p)
    return p[:,0],p[:,1],np.array(norm),np.array(ix)
@functools.lru_cache(None)
def lathe(n,hollow):
    # ring indices ordered around a radial section, with a seam-free smooth barrel
    pts=[];ns=[];ids=[]
    for k in range(4 if hollow else 3):
        for i in range(n):
            a=i*pi*2/n;co=cos(a);si=sin(a)
            if k==0:p=[(1,-1),(1,1)];nn=(co,si,0)
            elif k==1:p=[(1,1),(0,1)];nn=(0,0,1)
            elif k==2:p=[(0,-1),(1,-1)];nn=(0,0,-1)
            else:p=[(0,1),(0,-1)];nn=(-co,-si,0)
            for r,z in p:pts.append((co,si,z,r));ns.append(nn)
        for i in range(n):
            j=k*n*2+2*i;l=k*n*2+2*((i+1)%n)
            if hollow or k!=2:ids.extend((j,l,l+1))
            if hollow or k!=1:ids.extend((j,l+1,j+1))
    return np.array(pts),np.array(ns),np.array(ids)
class Model:
    def __init__(self):
        self.groups=collections.defaultdict(lambda:collections.defaultdict(list))
        self.pivots={};self.clips={};self.shifts={};self.parents={};self.prims=0
    def put(self,p,n,i,c,part):
        m,rgb=mat(c)
        if part.startswith(('Leg','Arm','Coat')) and m=='Paint':m='Textile'
        # World-metre planar UVs selectable for individual finishes.
        uv=np.where((abs(n[:,2])>.65)[:,None],p[:,[0,1]],np.where((abs(n[:,0])>.65)[:,None],p[:,[1,2]],p[:,[0,2]]))
        self.groups[part][(m,tuple(rgb))].append((xyz(p),xyz(n),np.broadcast_to(rgb,p.shape),uv,i))
        self.prims+=1
    def box(self,x,y,z,w,d,h,c,b=.006,part='Body'):
        if min(w,d,h)<=0:raise ValueError((w,d,h))
        r=max(0,min(b,.26*min(w,d,h)))
        signs,inset,n,idx=cube(r>.0004)
        self.put(signs*([w/2,d/2,h/2])-inset*r+[x,y,z],n,idx,c,part)
    def cyl(self,x,y,z,r,length,c,axis='z',n=16,part='Body',inner=0.):
        if not (0<=inner<r and length>0):raise ValueError((r,length,inner))
        v={'x':(1,0,0),'y':(0,1,0),'z':(0,0,1)}[axis.lower()] if isinstance(axis,str) else axis
        b=basis(v)
        q,norm,idx=lathe(n,inner>0)
        p=q[:,:3].copy();p[:,:2]*=(inner+(r-inner)*q[:,3:4]);p[:,2]*=length*.5
        self.put(p@b+[x,y,z],norm@b,idx,c,part)
    def rod(self,a,b,r,c,part='Body'):
        v=np.array(b)-a
        self.cyl(*((np.array(a)+b)/2),r,np.linalg.norm(v),c,v,10,part)
    def export(self,path,id,name):
        buf=bytearray()
        data={'asset':{'version':'2.0','generator':'UNM Foundry 0.1'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':'Asset_'+id,'children':[],'extras':{'catalogue':id,'title':name,'use':'visual study'}}],'meshes':[],'materials':[],'accessors':[],'bufferViews':[]}
        def acc(a,typ='f',target=34962):
            a=np.asarray(a,dtype={'f':'<f4','i':'<u4','s':'<u2'}[typ])
            if not np.isfinite(a).all():raise ValueError('nonfinite')
            while len(buf)%4:buf.append(0)
            v={'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes}
            if target:v['target']=target
            buf.extend(a.tobytes());data['bufferViews'].append(v)
            desc={'bufferView':len(data['bufferViews'])-1,'componentType':{'f':5126,'i':5125,'s':5123}[typ],'count':len(a),'type':'SCALAR' if a.ndim==1 else 'VEC'+str(a.shape[1])}
            if typ=='f':
                desc['min']=np.atleast_1d(a.min(axis=0)).tolist();desc['max']=np.atleast_1d(a.max(axis=0)).tolist()
            data['accessors'].append(desc)
            return len(data['accessors'])-1
        # Use explicit PBR base colours. The tested runtime lost colour on its first vertex-painted surface.
        mids={};nodes={};bounds=[];tri=0;draws=0
        for part,ms in self.groups.items():
            allp=np.concatenate([t[0] for lst in ms.values() for t in lst])
            lo,hi=allp.min(0),allp.max(0);bounds.extend((lo,hi))
            pivot=xyz(self.pivots[part]) if part in self.pivots else np.zeros(3) if part=='Body' else .5*(lo+hi)
            nodes[part]=len(data['nodes'])
            data['nodes'][0]['children'].append(nodes[part])
            data['nodes'].append({'name':part,'translation':pivot.tolist(),'mesh':len(data['meshes'])})
            mesh={'name':part,'primitives':[]};data['meshes'].append(mesh)
            for m,items in ms.items():
                if m not in mids:
                    finish,rgb=m
                    metal,rough=surfaces[finish];mids[m]=len(data['materials'])
                    data['materials'].append({'name':finish+'_'+str(mids[m]),'pbrMetallicRoughness':{'baseColorFactor':[*rgb,1.0],'metallicFactor':metal,'roughnessFactor':rough}})
                p,n,c,u=[np.concatenate(parts) for parts in list(zip(*items))[:4]]
                offset=0;ix=[]
                for verts,*_,indices in items:
                    ix.append(indices+offset);offset+=len(verts)
                ix=np.concatenate(ix);tri+=len(ix)//3;draws+=1
                attr={'POSITION':acc(p-pivot),'NORMAL':acc(n),'TEXCOORD_0':acc(u)}
                mesh['primitives'].append({'attributes':attr,'indices':acc(ix,'s' if offset<65536 else 'i',34963),'material':mids[m]})
        for child,parent in self.parents.items():
            j,k=nodes[child],nodes[parent]
            data['nodes'][0]['children'].remove(j)
            data['nodes'][k].setdefault('children',[]).append(j)
            data['nodes'][j]['translation']=xyz(np.subtract(self.pivots[child],self.pivots[parent])).tolist()
        for clip,curves in self.clips.items():
            a={'name':clip,'samplers':[],'channels':[]}
            for part,(times,axis,angles) in curves.items():
                v=xyz(axis);quats=[[*list(v*sin(t*.5)),cos(t*.5)] for t in angles]
                a['channels'].append({'sampler':len(a['samplers']),'target':{'node':nodes[part],'path':'rotation'}})
                a['samplers'].append({'input':acc(times,target=None),'output':acc(quats,target=None),'interpolation':'LINEAR'})
            data.setdefault('animations',[]).append(a)
        for clip,curves in self.shifts.items():
            a={'name':clip,'samplers':[],'channels':[]}
            for part,delta in curves.items():
                org=np.array(data['nodes'][nodes[part]]['translation'])
                pos=[org,org+xyz(delta),org+xyz(delta),org]
                a['channels'].append({'sampler':len(a['samplers']),'target':{'node':nodes[part],'path':'translation'}})
                a['samplers'].append({'input':acc([0,.8,1.2,2.],target=None),'output':acc(pos,target=None),'interpolation':'LINEAR'})
            data.setdefault('animations',[]).append(a)
        while len(buf)%4:buf.append(0)
        data['buffers']=[{'byteLength':len(buf)}]
        j=json.dumps(data,separators=(',',':')).encode();j+=b' '*(-len(j)%4)
        path.write_bytes(struct.pack('<4sIII4s',b'glTF',2,len(j)+len(buf)+28,len(j),b'JSON')+j+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
        low=np.min(bounds,0);high=np.max(bounds,0)
        return dict(triangles=tri,primitives=self.prims,surfaces=draws,parts=list(nodes),clips=list(self.clips),xyz_min=low.round(6).tolist(),xyz_max=high.round(6).tolist(),metres_WDH=(high-low)[[0,2,1]].round(5).tolist())
