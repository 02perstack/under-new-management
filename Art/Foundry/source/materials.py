"""Industrial surface recipes. Python + numpy only. No external image inputs.
Usage: python -B materials.py path/to/materials
Each field evaluates on a torus. Heights are in mm, OpenGL normals via physical
central differences. Roughness and colours are illustrative art direction.
"""
from pathlib import Path
import hashlib, json, struct, sys, zlib
import numpy as np

N=512
V,U=(np.indices((N,N),dtype=np.float64)+.5)/N
TAU=np.pi*2
# identifier, display name, nominal side length in metres, use
CAT=[
("slab","Trowelled concrete",2.0,"Shop slab. Soft aggregate bands, trowel burn and pinholes."),
("brushed","Brushed stainless",.5,"Guards and benches. Orient U parallel to polishing strokes."),
("enamel","Powder-coated teal",.32,"Machine casing. A baked enamel colour with orange-peel relief."),
("tread","Raised tread plate",.4,"Bare metal footplate. Raised alternating bars. No traction claim."),
("pine","Sawn pine",1.2,"Crate and worktop boards. Orient U along the fibres."),
("epoxy","Worn blue epoxy",2.0,"Existing floor finish with patchy loss to mineral substrate."),
("rubber","Studded rubber",.32,"Standing mat with moulded rounds and recessed gaps."),
("zinc","Galvanised sheet",.28,"Ducts and cabinets. Coarse zinc spangle with finer mottling."),
("polymer","Orange moulded polymer",.3,"Bins and handles. Subtle granular tool texture."),
("block","Painted masonry",3.2,"Service wall. Half-bond block, eight columns and sixteen courses.")
]


def smooth(x,a,b):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3.-2.*t)


def standard(a):
    return (a-a.mean())/max(a.std(),1e-8)


def rgb(col,var):
    return np.array(col,dtype=float)+var[...,None]


def mix(a,b,f):
    return a+(b-a)*f[...,None]


def recipe(i):
    rng=np.random.default_rng(912023+i*73)
    def noise(nx,ny=None,u=U,v=V):
        ny=ny or nx
        f=rng.standard_normal((ny,nx))
        xx=u*nx
        yy=v*ny
        x=np.floor(xx).astype(int)
        y=np.floor(yy).astype(int)
        tx=smooth(xx-x,0,1)
        ty=smooth(yy-y,0,1)
        def line(y):
            return (1-tx)*f[y%ny,x%nx]+tx*f[y%ny,(x+1)%nx]
        return standard(line(y)*(1-ty)+line(y+1)*ty)
    broad=noise(5)
    cloudy=noise(14)
    grain=noise(87)
    fine=noise(215)
    micro=standard(rng.standard_normal((N,N)))
    stone=5*broad+4*cloudy+3*grain+4*fine+2*micro
    pit=smooth(fine+.4*micro,2.04,2.85)
    ao=1-.29*pit
    metal=0.
    if i==0:
        # Broad passes disrupt the regularity of the finish.
        passline=np.sin(TAU*(U*3+V*2)+.67*broad+.37*cloudy)
        aggregate=smooth(grain+.54*fine,.84,1.75)
        albedo=rgb([151,149,140],stone+3*passline-39*pit-9*aggregate)
        rough=.69+.034*grain+.046*fine+.026*broad-.051*passline
        h=.42*broad+.28*cloudy+.135*grain+.072*fine+.062*micro-.55*pit+.07*aggregate
    elif i==1:
        scratch=noise(3,418)
        strokes=noise(6,175)
        nicks=smooth(strokes+.43*scratch,1.74,2.68)
        albedo=rgb([203,206,208],1.3*cloudy+4*strokes+6*scratch-13*nicks)
        rough=.323+.039*strokes+.049*scratch+.022*cloudy+.034*nicks
        h=.019*strokes+.027*scratch+.006*micro-.043*nicks
        metal=1.
        ao=1-.08*nicks
    elif i==2:
        bead=noise(146)
        skin=.71*bead+.27*fine
        albedo=rgb([25,108,111],1.46*cloudy+2.8*skin+.8*micro)
        rough=.408+.023*grain+.031*skin+.024*fine
        h=.033*skin+.007*micro+.013*grain
        ao=1-.04*smooth(-skin,1,2)
    elif i==3:
        # Alternating lozenges at 50 mm pitch with a pressed shoulder.
        dx=(U*8)%1-.5
        dy=(V*8)%1-.5
        turn=np.where((np.floor(U*8)+np.floor(V*8))%2,1,-1)
        a=np.abs((dx+turn*dy)*.707107)
        b=np.abs((dx-turn*dy)*.707107)
        dist=(a/.52)**2+(b/.117)**2
        tread=1-smooth(dist,.24,1.02)
        edge=np.exp(-((dist-1.02)/.42)**2)
        albedo=rgb([167,175,180],3*cloudy+4*fine+3*grain+27*tread-6*edge)
        rough=.524-.239*tread+.038*grain+.022*fine+.024*cloudy
        h=2.32*tread+.027*fine+.012*micro
        metal=1.
        ao=1-.225*edge
    elif i==4:
        warp=V+.016*noise(3,6)+.003*noise(8,14)
        fibre=noise(7,256,U,warp)
        cut=noise(2,35,U,warp)
        ring=(.5+.5*np.cos(TAU*(warp*28)+.83*cut))**4
        knots=np.zeros_like(U)
        for x,y in ((.18,.39),(.74,.85)):
            q=np.hypot(((U-x+.5)%1-.5)*13,((V-y+.5)%1-.5)*27)
            knots+=np.exp(-q*q*1.19)*(.64+.36*np.cos(17*q))
        albedo=rgb([202,163,114],5*broad+6*cut+6*fibre+2*fine-25*ring-59*knots)
        rough=.625+.049*fibre+.03*cut+.02*grain-.064*knots
        h=.128*fibre+.048*fine-.216*ring-.267*knots+.089*cut
        ao=1-.07*ring-.129*knots
    elif i==5:
        exposed=smooth(.65*broad+.51*cloudy+.29*grain+.21*fine+.11*micro,.88,1.14)
        scuff=noise(16,203,U,V+.007*broad)
        scuff=smooth(scuff,1.53,2.48)*smooth(cloudy,-.86,.68)
        albedo=mix(rgb([68,104,119],stone*.48+scuff*21),rgb([162,154,137],stone-28*pit),exposed)
        rough=.337+.393*exposed+.043*fine+.025*cloudy+.176*scuff*(1-exposed)
        h=.17*cloudy+.037*grain+.043*fine-.13*scuff+exposed*(.099*grain+.079*micro-.79-.29*pit)
        ao=1-.21*exposed*pit-.43*exposed*(1-exposed)
    elif i==6:
        d=np.hypot((U*8)%1-.5,(V*8)%1-.5)
        discs=1-smooth(d,.307,.41)
        shoulder=np.exp(-((d-.405)/.047)**2)
        albedo=rgb([42,47,49],1.59*cloudy+2*fine+1.5*micro+6*discs)
        rough=.76-.231*discs+.036*grain+.034*fine
        h=1.81*discs+.01*fine+.008*micro
        ao=1-.205*shoulder
    elif i==7:
        # Periodic nearest crystal with one tint per facet.
        n=24
        x=U*n+.094*grain
        y=V*n+.094*grain
        cx,cy,tints=rng.random((3,n,n))
        best=np.full_like(U,20.)
        value=np.zeros_like(U)
        for a in (-1,0,1):
            for b in (-1,0,1):
                xx=np.floor(x).astype(int)+a
                yy=np.floor(y).astype(int)+b
                at=yy%n,xx%n
                dist=(xx+cx[at]-x)**2+(yy+cy[at]-y)**2
                value=np.where(dist<best,tints[at],value)
                best=np.minimum(best,dist)
        facet=standard(value)
        albedo=rgb([181,188,191],8.5*facet+3*grain+3*fine+2*cloudy)
        rough=.447+.059*facet+.028*grain+.017*fine
        h=.011*facet+.008*fine+.005*micro
        metal=1.
        ao=1.
    elif i==8:
        texture=.53*fine+.29*micro+.18*grain
        albedo=rgb([210,97,39],1.99*texture+1.21*cloudy)
        rough=.392+.044*texture+.018*cloudy
        h=.032*texture+.002*micro
        ao=1-.029*smooth(-texture,.5,1.6)
    else:
        row=np.floor(V*16).astype(int)
        col=np.floor(U*8+(row%2)*.5).astype(int)
        x=(U*8+(row%2)*.5)%1
        y=(V*16)%1
        dst=np.minimum(np.minimum(x,1-x)*400,np.minimum(y,1-y)*200)+1.38*fine
        block=smooth(dst,3,11)
        tint=rng.standard_normal((16,8))[row,col%8]
        albedo=mix(rgb([126,126,115],stone*.65),rgb([190,189,172],4*tint+stone*.63-25*pit),block)
        rough=.776-.167*block+.035*fine+.02*grain
        h=5.22*block+.246*grain+.133*fine+.098*micro-.584*pit
        ao=.73+.27*block-.17*pit
    # Moving right is tangent +X. Moving down the raster is tangent -Y.
    step=CAT[i][2]*1000/N
    def deriv(axis):
        return (np.roll(h,-1,axis)-np.roll(h,1,axis))/(2*step)
    normal=np.stack((-deriv(1),deriv(0),np.ones_like(h)),axis=-1)
    normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
    orm=np.stack([np.broadcast_to(ao,h.shape),np.clip(rough,.12,.94),np.broadcast_to(metal,h.shape)],axis=-1)
    maps=[albedo,(normal+1)*127.5,orm*255.]
    assert all(np.isfinite(a).all() for a in maps)
    return [np.round(np.clip(a,0,255)).astype('u1') for a in maps]


def pack(a):
    def chunk(code,data):
        return struct.pack(">I",len(data))+code+data+struct.pack(">I",zlib.crc32(code+data))
    ihdr=struct.pack(">2I5B",N,N,8,2,0,0,0)
    # PNG scanlines with an adaptive choice of Sub and Up filtering.
    sub=a.copy()
    sub[:,1:]-=a[:,:-1]
    up=a.copy()
    up[1:]-=a[:-1]
    def energy(arr):
        return np.abs(arr.astype('int16')-256*(arr>127)).sum((1,2))
    use_sub=energy(sub)<energy(up)
    data=np.empty((N,1+N*3),dtype='u1')
    data[:,0]=np.where(use_sub,1,2)
    data[:,1:]=np.where(use_sub[:,None,None],sub,up).reshape((N,-1))
    return (b"\x89PNG\r\n\x1a\n"+chunk(b'IHDR',ihdr)+
            chunk(b'IDAT',zlib.compress(data.tobytes(),6))+chunk(b'IEND',b''))


def seam(a,axis):
    view=np.moveaxis(a.astype('int16'),axis,0)
    # RMS across each adjacent row or column pair, per channel.
    dif=(view.astype(float)-np.roll(view,1,0))
    rms=np.sqrt((dif*dif).mean(axis=1))
    ref=np.percentile(rms[1:],99,axis=0)
    return dict(border_rms=np.round(rms[0],4).tolist(),p99_inside=np.round(ref,4).tolist(),
                worst_ratio=round(float(np.max(rms[0]/np.maximum(ref,.25))),4))


def tres(id,name,m):
    return f'''[gd_resource type="StandardMaterial3D" load_steps=4 format=3]

[ext_resource type="Texture2D" path="res://materials/{id}/base.png" id="1_base"]
[ext_resource type="Texture2D" path="res://materials/{id}/normal.png" id="2_normal"]
[ext_resource type="Texture2D" path="res://materials/{id}/orm.png" id="3_orm"]

[resource]
resource_name = "{name}"
albedo_texture = ExtResource("1_base")
normal_enabled = true
normal_texture = ExtResource("2_normal")
ao_enabled = true
ao_texture = ExtResource("3_orm")
ao_texture_channel = 0
roughness = 1.0
roughness_texture = ExtResource("3_orm")
roughness_texture_channel = 1
metallic = 1.0
metallic_texture = ExtResource("3_orm")
metallic_texture_channel = 2
uv1_scale = Vector3({1/m:.8g}, {1/m:.8g}, 1)
texture_repeat = true
'''


def main(out):
    entries=[]
    for i,(id,title,m,usage) in enumerate(CAT):
        d=out/id
        d.mkdir(parents=True,exist_ok=True)
        maps=recipe(i)
        item=dict(id=id,name=title,metres_per_repeat=m,application=usage,
                  preset=f"{id}/{id}.tres",textures={})
        (d/(id+".tres")).write_text(tres(id,title,m),encoding="utf8")
        for k,a in zip(("base","normal","orm"),maps):
            path=d/(k+".png")
            data=pack(a)
            path.write_bytes(data)
            s=[seam(a,j) for j in (1,0)]
            item["textures"][k]=dict(path=f"{id}/{k}.png",bytes=len(data),sha256=hashlib.sha256(data).hexdigest(),
                                 columns=s[0],rows=s[1])
        unit=maps[1].astype(float)/127.5-1.
        item["max_normal_length_error"]=round(float(abs(np.linalg.norm(unit,axis=-1)-1.).max()),6)
        item["min_normal_z"]=round(float(unit[:,:,2].min()),5)
        item["roughness_min_mean_max"]=[round(float(f(maps[2][:,:,1]))/255,4) for f in (np.min,np.mean,np.max)]
        item["metal_fraction"]=float(np.mean(maps[2][:,:,2]==255))
        item["seam_max"]=max(check[axis]["worst_ratio"] for check in item["textures"].values() for axis in ("columns","rows"))
        item["pass"]=bool(item["seam_max"]<=1.25 and item["max_normal_length_error"]<.007 and
                          item["min_normal_z"]>0 and item["roughness_min_mean_max"][0]>=.11 and
                          item["roughness_min_mean_max"][2]<=.95 and item["metal_fraction"] in (0.,1.))
        entries.append(item)
        print(id,item["seam_max"],item["roughness_min_mean_max"],item["pass"])
    report=dict(size=[N,N],space="sRGB base, linear normal +Y, linear ORM",materials=entries)
    (out/"materials.json").write_text(json.dumps(report,indent=2),encoding="utf8")
    docs(out,entries)
    if not all(item["pass"] for item in entries):
        raise ValueError("Inspect seam and channel checks in materials.json")


def docs(out,entries):
    table=""
    cards=""
    for item in entries:
        id,title=item["id"],item["name"]
        s=item["metres_per_repeat"]
        rough=" / ".join(format(x,'.2f') for x in item["roughness_min_mean_max"])
        table+=f"| [{title}]({id}/{id}.tres) | {id} | {s:g} | {rough} | {item['seam_max']:.3f} | {item['application']} |\n"
        cards+=f"""<article><div class="swatch" style="--base:url('{id}/base.png');--normal:url('{id}/normal.png');--orm:url('{id}/orm.png')"></div>
        <h2>{title}</h2><b>{s:g} m repeat</b> &nbsp; · &nbsp; {int(512/s)} px/m
        <p>{item['application']}</p>
        <a href="{id}/base.png">Base</a> · <a href="{id}/normal.png">Normal</a> · <a href="{id}/orm.png">ORM</a> · <a href="{id}/{id}.tres">Preset</a></article>"""
    guide="""# Foundry · industrial finishes

Open the [repeat viewer](index.html) to inspect the maps without running Godot. These are original procedural studies. Colours, dimensions, relief and physical response are artistic assumptions. The wear pattern describes a pre-existing finish. It conveys no gameplay diagnosis.

## Applying one finish

1. Copy this materials directory to the root of a **disposable** Godot project as `res://materials/`. Keep the preset paths intact. Use a surface override on a duplicate of the target. A whole-mesh override would cover windows, grips and markings. The Foundry models can group multiple painted parts into one surface. Split a surface or bind a mask before applying a finish to one of those parts alone.
2. Use the supplied StandardMaterial3D preset. Its UV scale assumes one UV unit per metre, so a 2 m repeat uses 0.5. With normalized UVs scale by the physical surface dimensions divided by the listed repeat. Check the seam at the intended distance with mipmaps and repeat enabled. Use valid mesh tangents for normals. Preserve local orientation on moving equipment.
3. In each folder, `base.png` is sRGB, `normal.png` is tangent-space OpenGL +Y, and `orm.png` stores linear occlusion, roughness and metalness in RGB respectively. All are 512 × 512 RGB8, no alpha. Import the latter two as data, using normal map mode for the normal. Verify green orientation under a moving light. See [Godot normal maps](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html#normal-map) and [texture channels](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html#enum-basematerial3d-texturechannel).
4. In Blender use a UV Mapping node with the same scale. Feed base colour to Principled Base Color, normal via a Normal Map node, and separate ORM green and blue into Roughness and Metallic. Preserve red separately for the runtime occlusion channel. Apply only one finish at a time for the first cost test. Compare the original colours and the new finish under the same lighting.

## Measurements of authored pixels

Roughness is min / mean / max. Seam is the largest wrap RMS divided by the interior 99th percentile across both directions and all nine channels. Each pair of adjacent rows or columns produces one RMS per channel. The denominator has a 0.25 code-value floor. Values below 1.25 pass the proposed outlier check. Numeric validation cannot detect obvious motif repetition or guarantee an engine import.

| Finish | Folder | Metres | Roughness | Seam | Use |
|---|---|---:|---|---:|---|
"""+table+"""
[Machine-readable measurements](materials.json) include paths, file hashes, border and interior values, normal lengths and roughness. Rebuild in a fresh location with `python -B source/materials.py test/materials` from the Foundry directory using Python with NumPy. The generator uses periodic lattice fields, wrapped finite differences and analytic patterns. Its only inputs are the authored recipes. No supplied images or external materials were sampled.

Use trim or geometry at a silhouette. Surface normals do not change clearance. Brushed grain is directional texture variation, with no true anisotropic BRDF. The checker and stud patterns require viewing-distance checks for shimmer. Use a replaceable mask for cleaning or equipment state. These presets deliberately leave inventory, active tyre tracks, leaks and safety flags to the simulation.
"""
    (out/"README.md").write_text(guide,encoding="utf8")
    viewer="""<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
    <title>Foundry · Material studies</title>
    <style>
    *{box-sizing:border-box} body{margin:0 auto;padding:3vw;background:#14292d;color:#f0eee3;font:16px/1.45 system-ui;max-width:1560px}
    h1{font-size:clamp(32px,4vw,68px);margin:.18em 0;letter-spacing:-.04em}
    h2{font-size:21px;margin:.6em 0 .15em} p{color:#cbd6d3;margin:.35em 0 .8em}
    small,b,a{color:#ffbb71}small{letter-spacing:.14em;font-weight:700} main{display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,300px),1fr));gap:24px}
    article{background:#1e373b;padding:16px} .swatch{aspect-ratio:1;background-image:var(--base);background-size:var(--tile,50%)}
    body[data-map=normal] .swatch{background-image:var(--normal)}body[data-map=orm] .swatch{background-image:var(--orm)}
    nav{position:sticky;top:0;background:#14292df7;display:flex;gap:18px;flex-wrap:wrap;padding:14px 0 21px}
    select{font:inherit;color:#14292d;border:0;padding:8px;background:#f0eee3}label{font-weight:600}
    </style><body><small>UNDER NEW MANAGEMENT &nbsp; / &nbsp; FOUNDRY</small><h1>Industrial finishes</h1>
    <p>Original 512 px maps displayed without lighting. Each square shows the same number of repeats at a different physical scale.</p>
    <nav><label>Map &nbsp;<select onchange="document.body.dataset.map=this.value"><option value="base">Base colour</option><option value="normal">Normal +Y</option><option value="orm">Packed ORM</option></select></label>
    <label>Repeat &nbsp;<select onchange="document.body.style.setProperty('--tile',this.value)"><option value="50%">2 × 2</option><option value="100%">1 × 1</option><option value="25%">4 × 4</option><option value="512px">1 px per texel</option></select></label></nav><main>"""+cards+"</main></body></html>"
    (out/"index.html").write_text(viewer,encoding="utf8")


if __name__=="__main__":
    main(Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/"materials")

