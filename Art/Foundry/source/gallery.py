"""Rebuild the portable offline asset catalogue. Run python -B source/gallery.py."""
import json
from pathlib import Path
from urllib.parse import quote

root = Path(__file__).resolve().parents[1]
rows = json.loads((root / 'models.json').read_text(encoding='utf-8'))
records = []
for item in rows:
    model = item['id']
    if not model or not all(c.isalnum() or c in '-_.' for c in model):
        raise ValueError('Unexpected asset ID ' + repr(model))
    slug = quote(model, safe='-_')
    records.append(dict(item, file=f'models/{slug}.glb', photo=f'previews/{slug}.png'))
if len(set(r['id'] for r in records)) != len(records):
    raise ValueError('Repeated catalogue ID')

page = r"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light">
<title>Foundry · Under New Management</title>
<style>
:root{--paper:#f4f2ec;--ink:#152d32;--deep:#11373b;--faint:#536463;--teal:#006760;--line:#c9cec7;--burn:#ff884d;--mint:#dcece6;--warn:#864008;--mono:'Cascadia Mono',Consolas,monospace}
*{box-sizing:border-box}
body{background:var(--paper);margin:0;color:var(--ink);font:16px/1.45 'Segoe UI',system-ui,sans-serif}
h1,h2,h3,p{margin:0}
a{color:var(--teal);text-underline-offset:.18em}
button,select,input,.btn{font:inherit;color:inherit;background:white;border:1px solid var(--line);padding:.55rem .82rem;border-radius:4px;min-height:42px}
select,button,.btn{cursor:pointer;font-size:.92rem;font-weight:600}
button:hover,select:hover,.btn:hover{border-color:var(--teal);background:#eef6f1}
:focus-visible{outline:3px solid #1570cd;outline-offset:3px}
a:focus-visible{border-radius:2px}
button:disabled{cursor:default;opacity:.45}
[hidden]{display:none!important}
.wrap{max-width:1600px;width:94%;margin:auto}
header{background:var(--deep);color:white;border-top:5px solid var(--burn)}
.brand,.links,.mast,.counts,.filters,.nav,.row,.status,.actions,.bar,.pdata{display:flex;align-items:center;gap:.75rem;flex-wrap:wrap}
.mast,.bar,.status,.row{justify-content:space-between}
.mast{padding:1.15rem 0;border-bottom:1px solid #ffffff42}
.brand,.mono,.counts,.tag,.num,dt,figcaption,.note{font:600 .79rem/1.4 var(--mono);letter-spacing:.05em}
.brand,dt,.note{text-transform:uppercase}
.brand svg{width:32px;height:26px}
.links{gap:1.3rem}
.links a{color:inherit;font-size:.88rem}
.title{display:flex;justify-content:space-between;align-items:flex-end;padding:1.65rem 0 2rem;gap:1.25rem;flex-wrap:wrap}
h1{font-size:clamp(3.1rem,5.7vw,5.7rem);line-height:1;letter-spacing:-.055em;font-weight:690}
h1 span{color:var(--burn)}
.title p{font-size:1rem;color:#d7e7e1;margin-top:.8rem}
.counts{gap:2rem;margin-bottom:.14rem}
.counts span{display:grid;gap:.1rem;color:#d6e7e1;letter-spacing:0}
.counts b{font:600 clamp(1.6rem,2.7vw,2.45rem)/1.1 'Segoe UI',system-ui,sans-serif;color:white;letter-spacing:-.04em}
.counts span:last-child b{color:#ffab78}
.nav{padding:1.25rem 0 .45rem;gap:.35rem}
.nav button{background:transparent;border-color:transparent;min-height:39px}
.nav button:hover{background:#dfe6df}
.nav button[aria-pressed=true]{background:var(--ink);color:white}
.nav small{font:normal .8rem var(--mono);margin-left:.36rem;opacity:.84}
.filters{padding:.65rem 0 1.15rem;border-bottom:1px solid var(--line);gap:.65rem}
.search{position:relative;flex:1 1 290px}
.search svg{position:absolute;top:13px;left:14px;color:var(--teal)}
.search input{padding-left:43px;width:100%;height:45px}
.filters select{height:45px;max-width:100%}
.filters button{background:transparent;color:var(--teal);border:none}
.status{margin:1rem 0;font-size:.91rem;color:var(--faint)}
.status b{color:var(--ink)}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(min(100%,264px),1fr));gap:1.15rem}
.card{position:relative;background:white;border:1px solid #c8d1ca;border-radius:6px;overflow:hidden;display:flex;flex-direction:column;min-width:0}
.card:hover,.card:focus-within{border-color:var(--teal);box-shadow:0 4px 16px #14353417}
.card:has(.open:focus-visible){outline:3px solid #1570cd;outline-offset:3px}
.pic{aspect-ratio:5/4;display:grid;place-items:center;position:relative;background:#ced8d5;color:var(--faint);overflow:hidden}
.pic img{position:absolute;inset:0;width:100%;height:100%;object-fit:contain;display:block}
.pic .missing{font:normal .9rem var(--mono);text-align:center}
.body{display:flex;flex-direction:column;flex:1;padding:.89rem 1rem 1rem;gap:.56rem}
.bar{gap:.36rem}
.tag{color:var(--teal);font-size:.82rem;overflow-wrap:anywhere}
.family{color:var(--faint);font-size:.8rem}
.open{display:block;border:none;background:none;text-align:left;line-height:1.23;font-weight:670;font-size:1.12rem;letter-spacing:-.017em;padding:0;min-height:0}
.open::after{position:absolute;inset:0;content:'';z-index:1}
.open:hover{background:none;color:var(--teal)}
.card h3{flex:1}
.card .row{margin-top:.22rem;border-top:1px solid #e4e7e2;padding-top:.63rem;gap:.48rem}
.num{font-weight:400;font-size:.82rem;letter-spacing:0}
.dl{position:relative;z-index:2;font:bold .81rem var(--mono);text-decoration:none;padding:.4rem .55rem;border-radius:3px;background:#e6f1ec}
.dl:hover{background:var(--deep);color:white}
.chip{color:var(--warn);background:#ffead1;display:inline-block;padding:.23rem .5rem;border-radius:3px;font-size:.78rem;font-weight:650}
.card .chip{position:absolute;left:.65rem;top:.65rem}
#empty{padding:4.2rem 1rem;text-align:center}
#empty button{margin:1rem 0}
footer{margin:2.25rem 0;padding-top:1.3rem;border-top:1px solid var(--line);color:var(--faint);font-size:.9rem}
footer .links{margin:1rem 0}
dialog{width:min(1110px,96vw);max-width:96vw;max-height:94dvh;color:inherit;background:var(--paper);border:0;padding:0;border-radius:8px;box-shadow:0 9px 55px #0518194d}
body:has(dialog[open]){overflow:hidden}
dialog::backdrop{background:#081a1fc4}
dialog .bar{position:sticky;top:0;z-index:2;background:var(--deep);color:white;padding:.8rem 1.18rem}
dialog .bar button{background:transparent;border-color:#ffffff52;min-height:37px;padding:.3rem .75rem}
dialog .bar button:hover{background:#ffffff17}
dialog .bar button:focus-visible,header a:focus-visible{outline-color:var(--burn)}
.split{display:grid;grid-template-columns:minmax(0,1.14fr) minmax(0,1fr)}
figure{margin:0}
.left{padding:1.25rem;min-width:0}
.left .pic{border:1px solid var(--line);border-radius:5px;background:#dde3df}
figcaption{margin:.75rem 0 1rem;color:var(--faint);font-weight:400;letter-spacing:0}
.right{padding:1.5rem;background:white;min-width:0;overflow-wrap:anywhere}
h2{font-size:clamp(1.6rem,3vw,2.25rem);line-height:1.15;letter-spacing:-.035em;margin:.42rem 0 1.15rem}
.actions{gap:.52rem}
.btn{display:inline-flex;align-items:center;text-decoration:none}
.primary,.primary:hover{color:white;background:var(--teal);border-color:transparent}
.primary:hover{background:var(--deep)}
dl{display:grid;grid-template-columns:1fr 1fr;gap:1rem .8rem;padding-top:1rem;border-top:1px solid var(--line);margin-top:1.2rem}
dt,.note{color:var(--faint);font-size:.75rem}
dd{margin:.22rem 0 0;font-size:.96rem}
.wide{grid-column:span 2}
.pdata{gap:.3rem;margin:.48rem 0 .9rem}
.pdata span{background:#e9efeb;display:inline-block;padding:.21rem .46rem;border-radius:3px;font:normal .82rem var(--mono);overflow-wrap:anywhere}
.qa{color:#374c4c;font-size:.9rem;border-top:1px solid var(--line);padding-top:.85rem;line-height:1.5}
.qa p{margin-top:.4rem}
.review{background:#ffeed9;color:#69350e;font-size:.91rem;padding:.75rem;border-left:3px solid #d47023;margin:1rem 0}
details{margin-top:1rem;font-size:.87rem;color:var(--faint)}
summary{cursor:pointer}
code{overflow-wrap:anywhere}
@media(max-width:760px){
 .split{display:block}.left,.right{padding:1rem}.left .pic{max-width:430px;margin:auto}
 .wrap{width:92%}.counts{gap:1.55rem}.title{padding:1.3rem 0 1.55rem}.nav{gap:.14rem}
 .nav button{padding:.3rem .5rem}.filters select{flex:auto;min-width:0}.grid{gap:.75rem;grid-template-columns:repeat(2,minmax(0,1fr))}
 .body{padding:.72rem;gap:.44rem}.open{font-size:1rem}.num{font-size:.74rem}
 .family{font-size:.74rem}.bar{gap:.28rem}.status{gap:.26rem}.actions{gap:.32rem}
 dialog .bar{padding:.6rem}.mast{gap:.85rem}.brand{font-size:.71rem}
}
@media(max-width:430px){.grid{grid-template-columns:1fr}.nav{padding-top:.75rem}.body{padding:1rem}.open{font-size:1.17rem}.filters select{padding:.41rem}.counts{gap:1.18rem}.filters{gap:.35rem}.status{font-size:.85rem}dialog .bar button{padding:.33rem .5rem}.brand svg{width:25px}}
</style>
</head>
<body id="top">
<header><div class="wrap">
<div class="mast">
<div class="brand"><svg viewBox="0 0 40 32" fill="none" aria-hidden="true"><path fill="#ff884d" d="M1 30V13l11-8v9l11-8v9L34 7v23H1Z"/><path fill="#11373b" d="M7 21h5v5H7zm8 0h5v5h-5zm8 0h5v5h-5z"/></svg>Under New Management</div>
<nav class="links" aria-label="Library files"><a href="index.csv" download>CSV index ↓</a><a href="models.json">Manifest</a><a href="LICENSE.txt">Licence</a></nav></div>
<div class="title"><div><h1>Foundry<span>.</span></h1><p>Industrial model library for <i>A Matter of Process</i></p></div>
<div class="counts" id="counts"></div></div>
</div></header>
<main class="wrap">
<nav id="nav" class="nav" aria-label="Filter by family"></nav>
<div class="filters">
<div class="search"><svg width="20" height="20" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><circle cx="10" cy="10" r="7"/><path d="m15 15 6 6"/></svg>
<input id="query" type="search" placeholder="Search names, IDs, parts or flags" aria-label="Search names, IDs, parts or flags" autocomplete="off"></div>
<select id="filter" aria-label="Filter models"><option value="all">All models</option><option value="flags">Needs review</option><option value="grid">Grid conflicts</option><option value="clips">Has animation</option><option value="parts">Multiple parts</option><option value="nominal">Nominal W × D × H</option><option value="unknown">Illustrative size</option></select>
<select id="sort" aria-label="Sort models"><option value="family">By family</option><option value="name">Name A–Z</option><option value="wide">Widest first</option><option value="tall">Tallest first</option><option value="light">Fewest triangles</option><option value="heavy">Most triangles</option><option value="small">Smallest file</option></select>
<button type="button" id="reset">Reset</button>
</div>
<div class="status"><span role="status" id="result"></span><span>Width × depth × height in metres · Each image is scaled to fit.</span></div>
<noscript>This offline catalogue requires JavaScript. See the <a href="index.csv">CSV listing</a> or <a href="models/">model folder</a>.</noscript>
<div class="grid" id="grid"></div>
<div id="empty" hidden><h2>No matching models</h2><p>Try another search or select a different family.</p><button id="clear">Show all models</button></div>
<footer><strong>Visual studies for game development.</strong> Dimensions describe the exported mesh in its default pose. Check placement, travel, guarding and clearances separately. The thumbnail scale varies. Assets face +Z with +Y up in glTF.
<nav class="links" aria-label="More resources"><a href="#top">Back to top ↑</a><a href="models/">GLB files</a><a href="previews/">Camera stills</a><a href="source/">Source recipes</a><a href="LICENSE.txt">MIT licence</a></nav></footer>
</main>
<dialog id="sheet" aria-labelledby="name">
<div class="bar"><span id="position" class="mono"></span><div class="actions"><button id="prev" aria-label="Previous model">← Prev</button><button id="next" aria-label="Next model">Next →</button><button id="close" autofocus>Close ×</button></div></div>
<div class="split" id="detail"></div>
</dialog>
<script id="records" type="application/json">__RECORDS__</script>
<script>
'use strict';
const el=id=>document.getElementById(id);
const rows=JSON.parse(el('records').textContent);
const labels={machines:'Machines',handling:'Handling',storage:'Storage',packing:'Packing',rooms:'Rooms',site:'Site',goods:'Parts',products:'Products',crew:'Crew',kit:'Kit',world:'World'};
const esc=v=>String(v).replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const num=n=>Number(n).toLocaleString('en-US');
const dec=n=>Number(n).toLocaleString('en-US',{maximumFractionDigits:5});
const size=(a,unit='m')=>a.map(dec).join(' × ')+' '+unit;
const count=n=>n<1048576?Math.ceil(n/1024)+' KiB':(n/1048576).toFixed(1)+' MiB';
const family=m=>labels[m.family]||m.family;
const cmp=new Intl.Collator('en',{numeric:true,sensitivity:'base'}).compare;
const families=[...new Set([...Object.keys(labels),...rows.map(m=>m.family)])].filter(f=>rows.some(m=>m.family===f));
const sorters={family:(a,b)=>families.indexOf(a.family)-families.indexOf(b.family)||cmp(a.id,b.id),
 name:(a,b)=>cmp(a.name,b.name),wide:(a,b)=>b.metres_WDH[0]-a.metres_WDH[0],tall:(a,b)=>b.metres_WDH[2]-a.metres_WDH[2],
 light:(a,b)=>a.triangles-b.triangles,heavy:(a,b)=>b.triangles-a.triangles,small:(a,b)=>a.bytes-b.bytes};
const checks={all:()=>true,flags:m=>m.flags.length,grid:m=>m.flags.includes('grid conflict'),clips:m=>m.clips.length,
 parts:m=>m.parts.length>1,nominal:m=>m.dimensions_source==='size_m',unknown:m=>m.dimensions_source==='illustrative'};
const sheet=el('sheet'),query=el('query'),filter=el('filter'),sort=el('sort');
let scope='all',matches=[],current=-1;
for(const m of rows) {
 m.flags??=[];m.parts??=[];m.clips??=[];
 m.search=[m.id,m.name,family(m),m.recipe,...m.parts,...m.flags,...m.clips].join(' ').toLowerCase();
}
el('counts').innerHTML=[[rows.length,'Models'],[families.length,'Families'],[rows.filter(checks.flags).length,'To review']].map(([v,n])=>'<span><b>'+num(v)+'</b>'+n+'</span>').join('');
for(const f of ['all',...families]){
 const btn=document.createElement('button');
 btn.dataset.family=f;
 btn.innerHTML=esc(f==='all'?'All':labels[f]||f)+'<small>'+(f==='all'?rows.length:rows.filter(m=>m.family===f).length)+'</small>';
 btn.onclick=()=>{scope=f;refresh()};
 el('nav').appendChild(btn);
}
function picture(m,lazy=true){
 return '<div class="pic"><img width="500" height="400" '+(lazy?'loading="lazy"':'loading="eager"')+' decoding="async" src="'+esc(m.photo)+'" alt="'+esc(m.name)+' in three-quarter view"><span class="missing" hidden>Camera still unavailable</span></div>';
}
document.addEventListener('error',e=>{
 const img=e.target;
 if(img.tagName==='IMG'){
  img.hidden=true;img.nextElementSibling.hidden=false;
  if(img.closest('#sheet'))el('full')?.setAttribute('hidden','');
 }
},true);
function download(m){return '<a class="dl" download href="'+esc(m.file)+'" aria-label="Download '+esc(m.name)+' as GLB">GLB ↓</a>'}
function card(m,i){
 return '<article class="card">'+picture(m)+(m.flags.length?'<span class="chip">Review</span>':'')+
 '<div class="body"><div class="bar"><span class="tag">'+esc(m.id)+'</span><span class="family">'+esc(family(m))+(m.clips.length?' · Animated':'')+'</span></div>'+
 '<h3><button class="open" aria-haspopup="dialog" data-open="'+i+'">'+esc(m.name)+'</button></h3>'+
 '<div class="row"><span class="num">'+size(m.metres_WDH)+'</span>'+download(m)+'</div></div></article>';
}
function refresh(){
 const terms=query.value.trim().toLowerCase().split(/\s+/);
 matches=rows.filter(m=>(scope==='all'||scope===m.family)&&checks[filter.value](m)&&terms.every(t=>m.search.includes(t))).sort(sorters[sort.value]);
 for(const b of el('nav').children)b.setAttribute('aria-pressed',String(scope===b.dataset.family));
 el('result').innerHTML='<b>'+num(matches.length)+' of '+num(rows.length)+'</b> models · '+count(matches.reduce((s,m)=>s+m.bytes,0))+' of GLB files';
 el('empty').hidden=!!matches.length;
 el('grid').innerHTML=matches.map(card).join('');
}
function reset(){
 scope='all';query.value='';filter.value='all';sort.value='family';refresh();query.focus();
}
function dimensions(m){
 if(m.nominal==null)return 'Illustrative size only';
 if(Array.isArray(m.nominal))return size(m.nominal)+' · nominal';
 if(m.dimensions_source==='width_only')return dec(m.nominal)+' cm · width only';
 if(m.dimensions_source==='cm_reference')return dec(m.nominal)+' cm · reference size';
 return 'Illustrative size only';
}
const flagInfo={
 'grid conflict':'The exported width or depth exceeds the assigned tile footprint. Check the intended pitch and layout before placement.',
 'width review':'The model is wider than the source width.',
 'below ground':'Part of the mesh falls below floor level.',
 'W oversize':'The mesh exceeds nominal width.',
 'D oversize':'The mesh exceeds nominal depth.',
 'H oversize':'The mesh exceeds nominal height.'
};
function tags(title,items){
 return '<h3 class="note">'+esc(title)+' · '+items.length+'</h3><div class="pdata">'+items.map(x=>'<span>'+esc(x)+'</span>').join('')+'</div>';
}
function inspect(i){
 if(i<0||i>=matches.length)return;
 const m=matches[i];current=i;
 el('position').textContent=(i+1)+' / '+matches.length;
 el('prev').disabled=i===0;el('next').disabled=i===matches.length-1;
 const facts=[['Mesh bounds · W × D × H',size(m.metres_WDH)],['Catalogue basis',dimensions(m)],['Triangles',num(m.triangles)],['Mesh surfaces',num(m.surfaces)],['Recipe primitives',num(m.primitives)],['GLB size',count(m.bytes)]];
 const findings=m.flags.map(f=>'<div class="review"><strong>'+esc(f)+'</strong> '+esc(flagInfo[f]||'Check this flag against the source manifest.')+'</div>').join('');
 el('detail').innerHTML='<div class="left"><figure>'+picture(m,false)+'<figcaption>Godot · Orthographic camera · Fitted to the model</figcaption></figure>'+
 '<div class="actions"><a class="btn primary" href="'+esc(m.file)+'" download>Download GLB ↓</a><a id="full" class="btn" href="'+esc(m.photo)+'" target="_blank" rel="noopener">Open PNG ↗</a></div>'+
 '<details><summary>File details and integrity</summary><p><code>'+esc(m.file)+'</code></p><p>'+num(m.bytes)+' bytes · SHA-256</p><code>'+esc(m.sha256)+'</code><p>Recipe module · '+esc(m.recipe)+'</p></details></div>'+
 '<div class="right"><div class="tag">'+esc(family(m))+' / '+esc(m.id)+'</div><h2 id="name" aria-live="polite">'+esc(m.name)+'</h2>'+
 findings+'<dl>'+facts.map(([label,value],j)=>'<div'+(j<2?' class="wide"':'')+'><dt>'+esc(label)+'</dt><dd>'+esc(value)+'</dd></div>').join('')+'</dl>'+
 tags('Named parts',m.parts)+(m.clips.length?tags('Animation clips',m.clips):'<p style="margin-bottom:.8rem">Static model · No embedded clips</p>')+
 '<div class="qa"><h3 class="note">Before use</h3><p>glTF uses metres, +Y up and +Z facing the viewer. Mesh bounds describe the resting pose.</p><p>'+
 (m.flags.length?'Review the highlighted dimensions. ':'No dimensional flags were recorded. ')+
 'Check real scale, moving clearances, collisions and attachment points in context. Part names alone do not establish working motion or safety.</p></div></div>';
 if(!sheet.open)sheet.showModal();
 sheet.scrollTop=0;
}
el('grid').addEventListener('click',e=>{const b=e.target.closest('[data-open]');if(b)inspect(Number(b.dataset.open))});
el('prev').onclick=()=>inspect(current-1);
el('next').onclick=()=>inspect(current+1);
el('close').onclick=()=>sheet.close();
sheet.onkeydown=e=>{
 if(e.key==='ArrowRight'||e.key==='ArrowLeft'){e.preventDefault();inspect(current+(e.key==='ArrowRight'?1:-1))}
};
sheet.onclick=e=>{if(e.target===sheet){
 const b=sheet.getBoundingClientRect();
 if(e.clientX<b.left||e.clientX>b.right||e.clientY<b.top||e.clientY>b.bottom)sheet.close();
}};
sheet.onclose=()=>{document.querySelector('[data-open="'+current+'"]')?.focus()};
el('reset').onclick=el('clear').onclick=reset;
query.oninput=sort.onchange=filter.onchange=refresh;
refresh();
</script>
</body>
</html>
"""
metadata = json.dumps(records, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c').replace('&', r'\u0026')
dest = root / 'catalogue.html'
dest.write_text(page.replace('__RECORDS__', metadata), encoding='utf-8')
print('Wrote', dest.name, 'with', len(records), 'records and',
      sum((root / r['photo']).is_file() for r in records), 'available stills.')


