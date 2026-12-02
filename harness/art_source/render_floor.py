"""Render the real-scale floor art (everything except production machines) for the game.

Same projection as render_sprites.py: 2:1 iso at 31 px per metre along an axis and 37.2 px per metre
of height (twice the game's scale; the game draws these at 0.5). Writes Art/Floor/<id>.svg,
Art/Floor/sprites.json and the high-detail copies used when the floor is magnified
(Art/Floor/hd and Art/Machines/hd, imported at svg/scale=2).

usage: python render_floor.py CATALOGUE_JSON ART_DIR
"""
import json, math, os, shutil, sys
import engine as E
import models as M
import floor_models as F
import people as H

RA, RV = 31.0, 37.2
TILE = 2.0

# ------------------------------------------------------------------ static items
# id -> (L, D, H, builder) ; builder(b) draws into an unflipped FB or returns a list of Items
def _items(fn):
    def build(b):
        res = fn()
        return res if isinstance(res, list) else [res]
    return build


STATIC = {
    # storage (sizes from the catalogue)
    's00': (lambda b: F.selective_rack(b)),
    's01': F.drive_in_rack,
    's02': _items(lambda: M.cantilever_rack(0, 0, 'y', L=5.0)),
    's03': F.sheet_rack,
    's04': _items(lambda: M.bin_shelving(0, 0, 'y')),
    's05': _items(lambda: M.flow_rack(0, 0, 'y')),
    's06': F.mezzanine,
    's07': F.floor_stack_lane,
    's08': _items(lambda: M.tool_cabinet(0, 0, 'y')),
    's09': F.quarantine_cage,
    's10': F.hazmat_cabinet,
    's11': F.finished_goods_bay,
    # packing (catalogue has no size; real sizes below)
    'p00': F.packing_bench, 'p01': F.crating_station, 'p02': F.pallet_wrapper, 'p03': F.weigh_label,
    'p04': F.strapping, 'p05': F.staging_lane,
    # handling fixtures
    'h07': _items(F.overhead_crane), 'h08': F.jib_crane, 'h09': F.roller_conveyor,
    # site
    'y03': F.dock_leveller, 'y04': F.waiting_lane, 'y05': F.gatehouse, 'y06': F.wall_section,
    'y07': F.walkway, 'y08': F.crossing,
}
ART_SIZE = {   # real sizes (L, D, H) for catalogue rows that do not carry size_m
    'p00': (2.0, 0.9, 1.8), 'p01': (4.0, 3.0, 1.4), 'p02': (2.4, 2.2, 2.6), 'p03': (1.6, 1.4, 1.3),
    'p04': (2.5, 1.8, 2.2), 'p05': (6.0, 1.2, 2.0),
    'h07': (12.0, 18.0, 8.2), 'h08': (4.0, 1.2, 3.9), 'h09': (2.0, 0.7, 1.0),
    'y00': (4.0, 2.0, 4.6), 'y01': (4.0, 2.0, 4.6), 'y02': (4.0, 2.0, 4.6), 'y03': (3.0, 2.5, 1.5),
    'y04': (18.0, 4.0, 2.5), 'y05': (3.0, 2.5, 2.9), 'y06': (4.0, 0.25, 3.25), 'y07': (2.0, 2.0, 0.0),
    'y08': (2.0, 2.0, 0.0),
}


def footprint(L, D):
    return [max(1, math.ceil(L / TILE - 1e-6)), max(1, math.ceil(D / TILE - 1e-6))]


def write_svg(out_dir, sid, items, extra_pts, anchor, pad=6):
    xs = [i.sx0 for i in items] + [i.sx1 for i in items] + [p[0] for p in extra_pts]
    ys = [i.sy0 for i in items] + [i.sy1 for i in items] + [p[1] for p in extra_pts]
    x0, x1, y0, y1 = min(xs) - pad, max(xs) + pad, min(ys) - pad, max(ys) + pad
    w, h = x1 - x0, y1 - y0
    body = ''.join(i.svg for i in items)
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0:.1f} {y0:.1f} {w:.1f} {h:.1f}" '
           f'width="{w:.0f}" height="{h:.0f}">{body}</svg>')
    with open(os.path.join(out_dir, sid + '.svg'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(svg)
    return {'w': round(w), 'h': round(h), 'ax': round(anchor[0] - x0, 1), 'ay': round(anchor[1] - y0, 1)}


def render_static(out_dir, sid, L, D, Hh, fn, section, name):
    E.set_origin(0, 0, a=RA, v=RV)
    fw, fd = footprint(L, D)
    offx, offy = (fw * TILE - L) / 2.0, (fd * TILE - D) / 2.0
    b = F.FB(0, 0)
    res = fn(b)
    items = res if isinstance(res, list) else b.items()
    shadow_pts = [E.P(-offx, -offy), E.P(fw * TILE - offx, -offy), E.P(fw * TILE - offx, fd * TILE - offy), E.P(-offx, fd * TILE - offy)]
    shadow = E.Item(-offx, fw * TILE - offx, -offy, fd * TILE - offy, 0, 0, E.poly(shadow_pts, '#000000', None, 0, 0.08))
    order = [shadow] + (items if not isinstance(res, list) else E.sort_items(items))
    meta = write_svg(out_dir, sid, order, shadow_pts, E.P(-offx, -offy))
    meta.update({'footprint': [fw, fd], 'size_m': [L, D, Hh], 'section': section, 'name': name, 'kind': 'static'})
    return meta


def render_tile(out_dir, sid, fn, section, name, size=(2.0, 2.0, 2.0)):
    """A 2 x 2 m kit or finish drawn on one tile (origin at the tile's top corner)."""
    E.set_origin(0, 0, a=RA, v=RV)
    b = F.FB(0, 0)
    fn(b)
    items = b.items()
    corners = [E.P(0, 0), E.P(2, 0), E.P(2, 2), E.P(0, 2)]
    meta = write_svg(out_dir, sid, items, corners, E.P(0, 0), pad=2)
    meta.update({'footprint': [1, 1], 'size_m': list(size), 'section': section, 'name': name, 'kind': 'tile'})
    return meta


def render_dock(out_dir, sid, direction, outside, name):
    E.set_origin(0, 0, a=RA, v=RV)
    b = F.FB(0, 0)
    F.dock(b, direction, outside)
    items = b.items()
    meta = write_svg(out_dir, sid, items, [], E.P(2.0, 0.0))
    meta.update({'footprint': [2, 1], 'size_m': [4.0, 2.0, 4.6], 'section': 'site', 'name': name, 'kind': 'dock',
                 'view': 'outside' if outside else 'inside'})
    return meta


def render_vehicle_part(out_dir, sid, L, W, fn, loaded, flip):
    E.set_origin(0, 0, a=RA, v=RV)
    b = F.FB(-L / 2.0, -W / 2.0, R=L, flip=flip)
    fn(b, loaded)
    items = b.items()
    return write_svg(out_dir, sid, items, [E.P(0, 0)], E.P(0, 0))


def operator_offset(L, W, u, v, z, flip):
    E.set_origin(0, 0, a=RA, v=RV)
    uu = L - u if flip else u
    x, y = E.P(-L / 2.0 + uu, -W / 2.0 + v, z)
    ox, oy = E.P(0, 0)
    return [round(x - ox, 1), round(y - oy, 1)]


def render_person(out_dir, sid, pose, face):
    s = H.sprite('log', pose=pose, face=face, hair=1, skin=2, hat='hardy', scale=RV / 24.0)
    x0, y0, w, h = -30, -90, 60, 100
    svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0} {y0} {w} {h}" width="{w}" height="{h}">{s}</svg>'
    with open(os.path.join(out_dir, sid + '.svg'), 'w', encoding='utf-8', newline='\n') as f:
        f.write(svg)
    return {'w': w, 'h': h, 'ax': -x0, 'ay': -y0, 'kind': 'crew'}


HD_IMPORT = """[remap]

importer="texture"
type="CompressedTexture2D"

[params]

compress/mode=0
compress/high_quality=false
compress/lossy_quality=0.7
compress/uastc_level=0
compress/rdo_quality_loss=0.0
compress/hdr_compression=1
compress/normal_map=0
compress/channel_pack=0
mipmaps/generate=false
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/channel_remap/red=0
process/channel_remap/green=1
process/channel_remap/blue=2
process/channel_remap/alpha=3
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
svg/scale=2.0
editor/scale_with_editor_scale=false
editor/convert_colors_with_editor_theme=false
"""


def write_hd(src_dir):
    """Mirror every SVG into src_dir/hd with an import preset of svg/scale=2 (kept if already imported)."""
    hd = os.path.join(src_dir, 'hd')
    os.makedirs(hd, exist_ok=True)
    names = sorted(f for f in os.listdir(src_dir) if f.endswith('.svg'))
    for f in names:
        shutil.copyfile(os.path.join(src_dir, f), os.path.join(hd, f))
        imp = os.path.join(hd, f + '.import')
        if not os.path.exists(imp) or 'svg/scale=2.0' not in open(imp, encoding='utf-8').read():
            with open(imp, 'w', encoding='utf-8', newline='\n') as fh:
                fh.write(HD_IMPORT)
    for f in os.listdir(hd):
        if f.endswith('.svg') and f not in names:
            os.remove(os.path.join(hd, f))
            if os.path.exists(os.path.join(hd, f + '.import')): os.remove(os.path.join(hd, f + '.import'))
    return len(names)


def main(cat_path, art_dir):
    cat = json.load(open(cat_path, encoding='utf-8'))
    out = os.path.join(art_dir, 'Floor')
    os.makedirs(out, exist_ok=True)
    for f in os.listdir(out):
        if f.endswith('.svg'): os.remove(os.path.join(out, f))
    sprites, vehicles, rooms = {}, {}, {}
    rows = {r['id']: (sec, r) for sec in ('storage', 'handling', 'packing', 'site') for r in cat[sec]}
    for sid, fn in STATIC.items():
        sec, row = rows[sid]
        L, D, Hh = row['size_m'] if 'size_m' in row else ART_SIZE[sid]
        if sid in ('s07', 's11'): Hh = 1.2
        sprites[sid] = render_static(out, sid, L, D, Hh, fn, sec, row['name'])
    for sid, direction in (('y00', 'in'), ('y01', 'out'), ('y02', 'both')):
        name = rows[sid][1]['name']
        sprites[sid] = render_dock(out, sid, direction, False, name)
        sprites[sid + '_outside'] = render_dock(out, sid + '_outside', direction, True, name)
    for n in range(1, 5):
        sprites['stack%d' % n] = render_tile(out, 'stack%d' % n, lambda b, n=n: F.pallet_stack(b, n), 'storage',
                                             'Pallet stack (%d)' % n, (2.0, 2.0, 2.3))
    for vid, (name, L, W, Hh, body, car) in F.VEHICLES.items():
        rec = {'name': name, 'size_m': [L, W, Hh], 'footprint': footprint(L, W), 'lift': car is not None}
        for flip, view in ((False, 'toward'), (True, 'away')):
            if car is None:
                for loaded in (False, True):
                    sid = '%s_%s_%s' % (vid, view, 'loaded' if loaded else 'empty')
                    sprites[sid] = dict(render_vehicle_part(out, sid, L, W, body, loaded, flip), kind='vehicle', vehicle=vid)
            else:
                sid = '%s_%s_body' % (vid, view)
                sprites[sid] = dict(render_vehicle_part(out, sid, L, W, body, False, flip), kind='vehicle', vehicle=vid)
                for loaded in (False, True):
                    sid = '%s_%s_carriage_%s' % (vid, view, 'loaded' if loaded else 'empty')
                    sprites[sid] = dict(render_vehicle_part(out, sid, L, W, car, loaded, flip), kind='carriage', vehicle=vid)
        if vid in F.OPERATOR:
            pose, u, v, z = F.OPERATOR[vid]
            rec['operator'] = {'pose': pose, 'toward': operator_offset(L, W, u, v, z, False), 'away': operator_offset(L, W, u, v, z, True)}
        vehicles[vid] = rec
    for pose, sprite_pose in (('seat', 'drive'), ('walk', 'push'), ('stand', 'stand')):
        for view, face in (('toward', 'front'), ('away', 'back')):
            sid = 'crew_%s_%s' % (pose, view)
            sprites[sid] = render_person(out, sid, sprite_pose, face)
    for rid, (ka, kb) in F.ROOM_KITS.items():
        name = next(r['name'] for r in cat['rooms'] if r['id'] == rid)
        sprites[rid + '_a'] = render_tile(out, rid + '_a', ka, 'rooms', name)
        sprites[rid + '_b'] = render_tile(out, rid + '_b', kb, 'rooms', name)
        rooms[rid] = {'kits': [rid + '_a', rid + '_b'], 'finish': 'floor_' + F.ROOM_FINISH[rid]}
    for fin in F.FINISHES:
        sprites['floor_' + fin] = render_tile(out, 'floor_' + fin, lambda b, fin=fin: F.finish_tile(b, fin), 'rooms',
                                              fin.replace('_', ' ').capitalize() + ' floor', (2.0, 2.0, 0.0))
    meta = {'scale': 0.5, 'px_per_m': RA, 'height_px_per_m': RV, 'hd_scale': 2.0,
            'sprites': sprites, 'vehicles': vehicles, 'rooms': rooms}
    with open(os.path.join(out, 'sprites.json'), 'w', encoding='utf-8', newline='\n') as f:
        json.dump(meta, f, indent=1, sort_keys=True)
    n_floor = write_hd(out)
    n_mach = write_hd(os.path.join(art_dir, 'Machines'))
    size = sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out) if f.endswith('.svg'))
    print(len(sprites), 'floor sprites,', size, 'bytes of SVG;', n_floor + n_mach, 'high-detail copies')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
