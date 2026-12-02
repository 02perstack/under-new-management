"""Model sheet: every model rendered on its own at large scale with name and real size."""
import sys, re
import engine as E
import models as M
import people as H

E.set_origin(0, 0, a=20.0, v=24.0)
CW, CH, COLS = 360, 300, 8
cells = []


def desk_item():
    b = E.B(0, 0, 'y')
    for u in (0.04, 1.5): b.box(u, 0.05, 0, 0.06, 0.7, 0.72, '#9AA3AA', sw=0.4)
    b.box(0, 0, 0.72, 1.6, 0.8, 0.04, '#EDEBE6')
    for u in (0.25, 0.85):
        m = b.box(u, 0.12, 0.76, 0.5, 0.05, 0.32, '#23272B'); b.fq(m, 0.03, 0.04, 0.47, 0.29, '#6BA9CC', raw=True)
    b.box(0.5, 0.4, 0.76, 0.5, 0.15, 0.02, '#3A3F44', sw=0.3)
    b.box(0.55, 0.95, 0, 0.5, 0.5, 0.06, '#2B2E33', sw=0.3); b.cyl(0.8, 1.2, 0.06, 0.04, 0.38, '#3A3F44', sw=0.3)
    b.box(0.55, 0.95, 0.44, 0.5, 0.5, 0.08, '#2B2E33', sw=0.3); b.box(0.55, 1.4, 0.5, 0.5, 0.06, 0.55, '#2B2E33', sw=0.3)
    return b.item()


def loads_item(kind):
    b = E.B(0, 0, 'y'); M.pallet_load(b, 0, 0, 0, kind); return b.item()


def lockers_item():
    b = E.B(0, 0, 'y')
    for k in range(5):
        lk = b.box(k * 0.5, 0, 0, 0.5, 0.5, 1.85, ['#2E8C80', '#3E6FA8'][k % 2], sw=0.5)
        for j in range(3): b.fq(lk, 0.12, 1.45 + j * 0.08, 0.38, 1.48 + j * 0.08, '#1E2A30', raw=True)
        b.fq(lk, 0.38, 0.9, 0.44, 1.05, '#C3CACF', raw=True)
    return b.item()


def wrap_item():
    b = E.B(0, 0, 'y'); b.cyl(0.8, 0.8, 0, 0.95, 0.12, '#8F989F', sw=0.5); M.pallet_load(b, 0.2, 0.3, 0.12, 'wrapped')
    b.box(1.7, 1.6, 0, 0.25, 0.25, 2.5, '#E07A2E'); b.box(1.55, 1.45, 1.2, 0.3, 0.3, 0.35, '#EEF0EE', sw=0.4); return b.item()


drv = H.driver_fn(dept='log', face='front', hair=1, skin=2, hat='hardy')
lift_person = lambda pt: f'<g transform="translate({pt[0]:.1f},{pt[1]:.1f})">{H.sprite("mnt", pose="reach", face="front", hair=1, skin=3, hat="hardy", scale=1.0)}</g>'
MODELS = [
    ('Fibre laser cutter', '9.5 × 3.4 × 2.2 m', lambda: M.fibre_laser(0, 0, 'y')),
    ('Sheet storage tower', '4.2 × 3.4 × 4.6 m', lambda: M.sheet_tower(0, 0)),
    ('Band saw + roller infeed', '6.5 × 1.1 × 1.6 m', lambda: M.band_saw(0, 0)),
    ('Cantilever bar rack', '3.6 × 1.3 × 2.9 m', lambda: M.cantilever_rack(0, 0, L=3.6)),
    ('Press brake', '4.6 × 2.2 × 3.1 m', lambda: M.press_brake(0, 0)),
    ('Turret punch press', '5.0 × 4.0 × 2.3 m', lambda: M.turret_punch(0, 0)),
    ('CNC machining centre', '3.2 × 2.4 × 2.8 m', lambda: M.cnc_mill(0, 0)),
    ('CNC lathe', '3.8 × 1.9 × 2.1 m', lambda: M.cnc_lathe(0, 0)),
    ('Robot weld cell', '5.0 × 4.4 × 2.0 m', lambda: M.robot_cell(0, 0)),
    ('Manual weld bay', '4.0 × 3.4 × 2.1 m', lambda: M.weld_bay(0, 0)),
    ('Paint booth', '6.0 × 4.0 × 3.4 m', lambda: M.paint_booth(0, 0)),
    ('Cure oven', '6.0 × 3.0 × 3.1 m', lambda: M.cure_oven(0, 0)),
    ('Overhead crane (5 t)', '12 m span · 7 m hook', lambda: M.crane(0, 12, 0.4, 8.4, bx=6.0, ty=4.4, hook_z=4.0)),
    ('Assembly bench', '2.0 × 0.9 × 2.0 m', lambda: M.assembly_bench(0, 0)),
    ('Kitting flow rack', '2.4 × 1.2 × 2.0 m', lambda: M.flow_rack(0, 0)),
    ('Final assembly bay + jib', '4.5 × 3.5 × 3.6 m', lambda: M.assembly_bay(0, 0, progress=0.9)),
    ('ESD electronics bench', '1.8 × 0.8 × 1.3 m', lambda: M.esd_bench(0, 0)),
    ('Run-in test stand', '4.0 × 2.5 × 1.2 m', lambda: M.test_stand(0, 0)),
    ('Coordinate measuring machine', '2.6 × 1.6 × 2.3 m', lambda: M.cmm(0, 0)),
    ('Surface plate + height gauge', '1.6 × 1.0 × 1.4 m', lambda: M.surface_plate(0, 0)),
    ('Selective pallet rack bay', '2.7 × 1.1 × 6.0 m · 8 pallets', lambda: M.rack_bay(0, 0, 'y')),
    ('Bin shelving', '1.0 × 0.5 × 2.0 m', lambda: M.bin_shelving(0, 0)),
    ('Tool cabinet', '1.2 × 0.6 × 1.3 m', lambda: M.tool_cabinet(0, 0)),
    ('Maintenance workbench', '2.4 × 0.9 × 1.9 m', lambda: M.workbench_vise(0, 0)),
    ('Manual lathe', '2.6 × 0.9 × 1.4 m', lambda: M.manual_lathe(0, 0)),
    ('Pedestal drill', '0.6 × 0.5 × 1.7 m', lambda: M.pedestal_drill(0, 0)),
    ('Parts washer', '1.2 × 0.8 × 1.5 m', lambda: M.parts_washer(0, 0)),
    ('Stretch wrapper', '2.0 × 2.0 × 2.5 m', wrap_item),
    ('Counterbalance forklift 2.5 t', '3.4 × 1.15 × 2.2 m', lambda: M.forklift(0, 0, lift=0.8, load='boxes', driver=drv)),
    ('Reach truck', '2.9 × 1.2 × 6.5 m lifted', lambda: M.reach_truck(0, 0, lift=3.0, driver=drv)),
    ('Pallet jack', '1.6 × 0.95 m', lambda: M.pallet_jack(0, 0)),
    ('Electric pallet truck', '1.8 × 0.95 m', lambda: M.pallet_truck(0, 0)),
    ('Scissor lift', '2.3 × 1.2 · 4.3 m platform', lambda: M.scissor_lift(0, 0, h=3.0, person=lift_person)),
    ('Curtain-side trailer', '13.6 × 2.55 × 4.0 m', lambda: M.trailer(0, 0)),
    ('Tractor unit', '6.0 × 2.5 × 4.0 m', lambda: M.tractor(0, 0)),
    ('Dock shelter + bollards', '3.4 × 0.6 × 4.2 m', lambda: M.dock_shelter(0, 0, 'y')),
    ('Office desk + chair', '1.6 × 0.8 m', desk_item),
    ('Lockers', '0.5 m each', lockers_item),
    ('Pallet loads', 'boxes · wrapped · drums', lambda: [loads_item('boxes')]),
    ('Pallet loads', 'sheet · crate · totes', lambda: [loads_item('crate')]),
]


def bbox(items):
    return (min(i.sx0 for i in items), min(i.sy0 for i in items), max(i.sx1 for i in items), max(i.sy1 for i in items))


out = []
for n, (name, size, fn) in enumerate(MODELS):
    its = fn(); its = its if isinstance(its, list) else [its]
    if name == 'Pallet loads' and 'drums' in size:
        its = []
        for k, kind in enumerate(('boxes', 'wrapped', 'drums')):
            b = E.B(k * 1.8, 0, 'y'); M.pallet_load(b, 0, 0, 0, kind); its.append(b.item())
    if name == 'Pallet loads' and 'crate' in size:
        its = []
        for k, kind in enumerate(('sheet', 'crate', 'totes')):
            b = E.B(k * 1.8, 0, 'y'); M.pallet_load(b, 0, 0, 0, kind); its.append(b.item())
    order = E.sort_items(its)
    x0, y0, x1, y1 = bbox(its)
    s = min((CW - 40) / (x1 - x0), (CH - 90) / (y1 - y0), 3.2)
    col, row = n % COLS, n // COLS
    cx, cy = col * CW, row * CH
    tx = cx + CW / 2 - (x0 + x1) / 2 * s; ty = cy + 18 + (CH - 90) / 2 - (y0 + y1) / 2 * s + 10
    out.append(f'<rect x="{cx + 6}" y="{cy + 6}" width="{CW - 12}" height="{CH - 12}" rx="16" fill="#FFFBF4" stroke="#2B2622" stroke-width="2"/>')
    out.append(f'<ellipse cx="{cx + CW / 2}" cy="{cy + CH - 92}" rx="{CW / 2 - 30}" ry="22" fill="#E9DFCC"/>')
    out.append(f'<g transform="translate({tx:.1f},{ty:.1f}) scale({s:.3f})">{"".join(i.svg for i in order)}</g>')
    out.append(f'<text x="{cx + 20}" y="{cy + CH - 44}" font-family="Nunito, Segoe UI, Arial, sans-serif" font-weight="800" font-size="17" fill="#2B2622">{name}</text>')
    out.append(f'<text x="{cx + 20}" y="{cy + CH - 22}" font-family="Nunito, Segoe UI, Arial, sans-serif" font-weight="700" font-size="14" fill="#6B6058">{size}</text>')

rows = (len(MODELS) + COLS - 1) // COLS
py = rows * CH + 10
PEOPLE = [
    ('Fabricator', dict(dept='fab', pose='work', face='front', hair=0, skin=1, glasses=True, ear=True)),
    ('Welder', dict(dept='weld', pose='weld', face='front', hair=0, skin=3, hat='weld')),
    ('Crane operator', dict(dept='fab', pose='pendant', face='front', hair=1, skin=0, hat='hardy', glasses=True)),
    ('Painter', dict(dept='fab', pose='spray', face='front', hair=0, skin=2, hat='mask')),
    ('Assembler', dict(dept='asm', pose='work', face='front', hair=5, skin=0)),
    ('ESD assembler', dict(dept='esd', pose='work', face='front', hair=3, skin=4)),
    ('Kitter', dict(dept='asm', pose='pick', face='front', hair=2, skin=3)),
    ('Logistics', dict(dept='log', pose='push', face='front', hair=7, skin=3)),
    ('Packer', dict(dept='log', pose='carry', face='front', hair=4, skin=5)),
    ('Maintenance', dict(dept='mnt', pose='work', face='front', hair=6, skin=0, hat='hardy')),
    ('Quality', dict(dept='qc', pose='caliper', face='front', hair=2, skin=0, glasses=True)),
    ('Office lead', dict(dept='off', pose='tablet', face='front', hair=7, skin=4)),
    ('Office (seated)', dict(dept='off', pose='sit', face='front', hair=5, skin=1)),
    ('On break', dict(dept='asm', pose='phone', face='front', hair=1, skin=2)),
    ('Walking', dict(dept='fab', pose='walk', face='back', hair=4, skin=4)),
    ('Back view', dict(dept='log', pose='work', face='back', hair=2, skin=1)),
]
PW = 2880 / 8
out.append(f'<text x="14" y="{py + 30}" font-family="Nunito, Segoe UI, Arial, sans-serif" font-weight="900" font-size="26" fill="#2B2622">People · shirt colour = department · each person has their own hair, skin tone, PPE and pose</text>')
for k, (name, kw) in enumerate(PEOPLE):
    col, row = k % 8, k // 8
    cx, cy = col * PW, py + 50 + row * 230
    out.append(f'<rect x="{cx + 6}" y="{cy}" width="{PW - 12}" height="218" rx="16" fill="#FFFBF4" stroke="#2B2622" stroke-width="2"/>')
    out.append(f'<g transform="translate({cx + PW / 2},{cy + 168})">{H.sprite(scale=2.6, **kw)}</g>')
    out.append(f'<text x="{cx + PW / 2}" y="{cy + 204}" text-anchor="middle" font-family="Nunito, Segoe UI, Arial, sans-serif" font-weight="800" font-size="17" fill="#2B2622">{name}</text>')
H_ = py + 50 + 2 * 230 + 10
svg = f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 2880 {H_}" width="2880" height="{H_}"><rect width="2880" height="{H_}" fill="#F6EFE3"/>{"".join(out)}</svg>'
open(sys.argv[1] if len(sys.argv) > 1 else 'models.svg', 'w', encoding='utf-8').write(svg)
print('height', H_, 'bytes', len(svg))
