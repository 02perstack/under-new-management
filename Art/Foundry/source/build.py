"""Rebuild catalogue, supplies and supporting kit. Run py -B source/build.py DEST [IDs or family prefixes]."""
from mesh import *
import csv,sys,hashlib,importlib,traceback
src=Path(__file__).resolve().parent
root=Path(sys.argv[1]).resolve()
(root/'models').mkdir(exist_ok=True,parents=True)
def read(n):return json.loads((src/n).read_text(encoding='utf8'))
cat=read('workplace_catalogue.json')
def entries():
    for k in ['machines','storage','handling','packing','rooms','site']:
        for r in cat[k]:
            yield k,('heavy' if int(r['id'][1:])<30 else 'cells') if k=='machines' else 'facility',r
    for r in read('reference-catalogue.json')['items']:yield 'goods','goods',r
    if (src/'products.py').exists():
        for r in read('reference-catalogue.json')['recipes']:yield 'products','products',dict(r,cm=r['workpiece']['cm'])
    for j,r in enumerate(cat['departments']):yield 'crew','kit',dict(r,id='crew_'+r['id'],index=j)
    import kit
    for key,n in kit.names.items():yield 'kit','kit',dict(id='kit_'+key,name=n)
    if (src/'world.py').exists():
        import world
        for key,n in world.names.items():yield 'world','world',dict(id='world_'+key,name=n)
def create(kind,module,row):
    g=Model();id=row['id'];name=row['name']
    importlib.import_module(module).build(g,row)
    import motion
    motion.apply(g,row)
    path=root/'models'/(id+'.glb')
    info=g.export(path,id,name)
    info['clips'].extend(g.shifts.keys())
    status=[]
    if 'size_m' in row:
        for a,b,k in zip(info['metres_WDH'],row['size_m'],'WDH'):
            if a>b+.005:status.append(k+' oversize')
        if 'footprint' in row and any(a>b*cat['tile_m']+.005 for a,b in zip(info['metres_WDH'],row['footprint'])):status.append('grid conflict')
    elif 'width_cm' in row:
        if info['metres_WDH'][0]>row['width_cm']/100+.005:status.append('width review')
    if info['xyz_min'][1]<-.005 and not id.startswith('kit_floor_'):status.append('below ground')
    return dict(id=id,name=name,family=kind,recipe=module,file='models/'+path.name,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),bytes=path.stat().st_size,dimensions_source='size_m' if 'size_m' in row else 'width_only' if 'width_cm' in row else 'cm_reference' if kind in ('goods','products') else 'illustrative',nominal=row.get('size_m',row.get('cm',row.get('width_cm'))),flags=status,**info)
if __name__=='__main__':
    ids=sys.argv[2:]
    index={r['id']:r for r in json.loads((root/'models.json').read_text(encoding='utf8'))} if ids and (root/'models.json').exists() else {}
    failures=[]
    for catname,m,row in entries():
        key=row['id']
        if ids and not any(key==i or i.endswith('*') and key.startswith(i[:-1]) for i in ids):continue
        try:index[key]=create(catname,m,row)
        except Exception:
            traceback.print_exc()
            failures.append(key)
    rows=[index[k] for k in sorted(index)]
    (root/'models.json').write_text(json.dumps(rows,indent=1,ensure_ascii=False),encoding='utf8')
    with (root/'index.csv').open('w',encoding='utf8',newline='') as f:
        w=csv.DictWriter(f,fieldnames=list(rows[0]));w.writeheader();w.writerows(rows)
    print('Built/indexed',len(rows),'failed',failures,'triangles',sum(r['triangles'] for r in rows),'bytes',sum(r['bytes'] for r in rows))
    for r in rows:
        if r['flags']:print(r['id'],r['flags'],r['metres_WDH'])
    sys.exit(bool(failures))

