"""Contact sheet of the floor art: an HTML page (SVGs inlined at game scale x2 with names and sizes)
that a headless browser turns into a PNG.

usage: python contact_floor.py ART_DIR OUT_HTML [section ...]
"""
import json, os, sys, html

GROUPS = [
    ('Vehicles — toward / away, empty / loaded (mirror gives the other two headings)', lambda k, m: m.get('kind') in ('vehicle', 'carriage', 'crew')),
    ('Storage', lambda k, m: m.get('section') == 'storage'),
    ('Packing & shipping', lambda k, m: m.get('section') == 'packing'),
    ('Handling fixtures (overhead crane, jib crane, conveyor)', lambda k, m: m.get('section') == 'handling'),
    ('Docks, yard & site', lambda k, m: m.get('section') == 'site'),
    ('Rooms — furniture kits (2 × 2 m) and floor finishes', lambda k, m: m.get('section') == 'rooms'),
]


def main(art, out_html, only=None):
    meta = json.load(open(os.path.join(art, 'Floor', 'sprites.json'), encoding='utf-8'))
    sprites = meta['sprites']
    parts = ['<!doctype html><meta charset="utf-8"><style>body{background:#EFE7D8;font:13px "Segoe UI",sans-serif;color:#2B2622;margin:18px}'
             'h2{font-size:18px;margin:22px 0 8px}div.g{display:flex;flex-wrap:wrap;gap:10px;align-items:flex-end}'
             'figure{margin:0;background:#E2D8C5;border-radius:8px;padding:8px;text-align:center}'
             'figcaption{font-size:11px;margin-top:4px;max-width:260px}figcaption b{display:block;font-size:12px}</style>'
             '<h1 style="font-size:22px">Under New Management — build 8 floor art (real scale, 31 px/m render, shown at render size)</h1>']
    used = set()
    for title, test in GROUPS:
        if only and not any(o in title.lower() for o in only): continue
        keys = [k for k in sorted(sprites) if k not in used and test(k, sprites[k])]
        if not keys: continue
        parts.append(f'<h2>{html.escape(title)} · {len(keys)}</h2><div class="g">')
        for k in keys:
            used.add(k)
            m = sprites[k]
            svg = open(os.path.join(art, 'Floor', k + '.svg'), encoding='utf-8').read()
            size = ''
            if 'size_m' in m: size = ' × '.join('%g' % v for v in m['size_m']) + ' m · ' + '×'.join(map(str, m['footprint'])) + ' tiles'
            elif m.get('vehicle'):
                v = meta['vehicles'][m['vehicle']]
                size = ' × '.join('%g' % x for x in v['size_m']) + ' m'
            name = m.get('name') or (meta['vehicles'].get(m.get('vehicle', ''), {}).get('name', ''))
            parts.append(f'<figure>{svg}<figcaption><b>{html.escape(k)}</b>{html.escape(name)}<br>{html.escape(size)}</figcaption></figure>')
        parts.append('</div>')
    open(out_html, 'w', encoding='utf-8', newline='\n').write(''.join(parts))
    print(len(used), 'sprites on the sheet')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2], [a.lower() for a in sys.argv[3:]] or None)
