"""Render one isometric SVG sprite per catalogue machine for the game.

Game projection: 2:1 iso, one tile = 2 m = 62 px wide at zoom 1 (15.5 px per metre along an axis).
Sprites are rendered at 2x (31 px per metre) for crisp zoom and drawn at half size in game.
Each sprite places the machine centred inside its catalogue footprint; meta records the
screen offset of the footprint's top corner (world origin) inside the SVG.

usage: python render_sprites.py CATALOGUE_JSON OUT_DIR
"""
import json, sys, os, math
import engine as E
import models as M
from engine import B, shade

RA, RV = 31.0, 37.2      # render px per metre (2x game)
STAGE_ACCENT = ['#E07A2E', '#23877D', '#6A4FB0', '#E8B923', '#3F6FA8', '#C9562B', '#4C9A5A', '#73C3B8']

# name -> (model function, native length, native depth) for machines with a hand-built model
FAMILY = {
    'Horizontal band saw': (lambda: M.band_saw(0, 0, conveyor=False), 2.2, 1.1),
    'Cold saw': (lambda: M.band_saw(0, 0, conveyor=False), 2.2, 1.1),
    'Fibre laser cutter': (lambda: M.fibre_laser(0, 0, 'y'), 9.5, 3.4),
    'Tube laser': (lambda: M.fibre_laser(0, 0, 'y'), 9.5, 3.4),
    'Plasma table': (lambda: M.fibre_laser(0, 0, 'y'), 9.5, 3.4),
    'Waterjet cutter': (lambda: M.fibre_laser(0, 0, 'y'), 9.5, 3.4),
    'Press brake': (lambda: M.press_brake(0, 0), 4.6, 2.2),
    'Hydraulic guillotine': (lambda: M.press_brake(0, 0), 4.6, 2.2),
    'Folding machine': (lambda: M.press_brake(0, 0), 4.6, 2.2),
    'Turret punch press': (lambda: M.turret_punch(0, 0), 5.0, 4.0),
    'Vertical CNC mill': (lambda: M.cnc_mill(0, 0), 3.2, 2.4),
    'Horizontal machining centre': (lambda: M.cnc_mill(0, 0, L=5.0, D=3.5, H=3.0), 5.0, 3.5),
    '5-axis machining centre': (lambda: M.cnc_mill(0, 0, L=4.0, D=3.2, H=3.0, accent='#C9562B'), 4.0, 3.2),
    'CNC lathe': (lambda: M.cnc_lathe(0, 0), 3.8, 1.9),
    'Manual lathe': (lambda: M.manual_lathe(0, 0), 2.6, 0.9),
    'Drill and tap station': (lambda: M.pedestal_drill(0, 0), 0.6, 0.5),
    'Radial drill': (lambda: M.pedestal_drill(0, 0), 0.6, 0.5),
    'Robot weld cell': (lambda: M.robot_cell(0, 0), 5.0, 4.4),
    'MIG weld booth': (lambda: M.weld_bay(0, 0), 4.0, 3.4),
    'TIG weld booth': (lambda: M.weld_bay(0, 0, screen='#2E7D5B', stripe='#1E5A40', gas='#9AA3AA'), 4.0, 3.4),
    'Powder-coat booth': (lambda: M.paint_booth(0, 0), 6.0, 4.0),
    'Wet-paint booth': (lambda: M.paint_booth(0, 0, parts=('#2C6FB0', '#F2C21B')), 6.0, 4.0),
    'Cure oven': (lambda: M.cure_oven(0, 0), 6.0, 3.0),
    'Parts washer': (lambda: M.parts_washer(0, 0), 1.2, 0.8),
    'Assembly bench': (lambda: M.assembly_bench(0, 0, work='parts'), 2.0, 0.9),
    'Torque-tool station': (lambda: M.assembly_bench(0, 0, work='gearbox'), 2.0, 0.9),
    'Kitting station': (lambda: M.flow_rack(0, 0), 2.4, 1.2),
    'Final assembly bay': (lambda: M.assembly_bay(0, 0, progress=0.85), 4.5, 3.5),
    'Lift-assist station': (lambda: M.assembly_bay(0, 0, progress=0.5), 4.5, 3.5),
    'ESD bench': (lambda: M.esd_bench(0, 0), 1.8, 0.8),
    'Soldering station': (lambda: M.esd_bench(0, 0), 1.8, 0.8),
    'Connector insertion fixture': (lambda: M.esd_bench(0, 0), 1.8, 0.8),
    'Run-in test stand': (lambda: M.test_stand(0, 0), 4.0, 2.5),
    'Coordinate measuring machine': (lambda: M.cmm(0, 0), 2.6, 1.6),
    'Gauge bench': (lambda: M.surface_plate(0, 0), 1.6, 1.0),
    'Final audit table': (lambda: M.surface_plate(0, 0), 1.6, 1.0),
}


def generic(L, D, H, stage, name):
    """Detailed stage-specific machine built from its real size (metres)."""
    b = B(0, 0, 'y')
    acc = STAGE_ACCENT[stage]
    H = max(0.9, H)
    lamp = (0.12, 0.12, H)   # where the warning tower stands: on the body, never in the air
    b.box(0, 0, 0, L, D, 0.14, '#3C4248')
    if stage == 0:     # cutting: table with a gantry head
        t = b.box(0.05, 0.05, 0.14, L - 0.1, D - 0.1, 0.7, '#7E878E')
        b.box(0.15, 0.15, 0.84, L - 0.3, D - 0.3, 0.04, '#C9D0D4', sw=0.4)
        gu = L * 0.45
        for v in (0.0, D - 0.18):
            b.box(gu, v, 0.84, 0.18, 0.18, max(0.5, H - 0.84), acc)
        b.box(gu, 0, H - 0.2, 0.18, D, 0.2, acc)
        b.box(gu - 0.1, D * 0.4, H - 0.6, 0.4, 0.35, 0.4, '#3A3F44')
        M.hazard(b, t, 0, 0.05, L - 0.1, 0.2)
        lamp = (0.12, 0.12, 0.84)
    elif stage == 3:   # forming: twin C-frames with ram and bed
        for u in (0, L - 0.35):
            b.box(u, 0, 0.14, 0.35, D, H - 0.14, '#5A646D')
        b.box(0.35, D * 0.45, 0.14, L - 0.7, D * 0.3, 0.8, '#47515A')
        r = b.box(0.35, D * 0.42, H * 0.55, L - 0.7, D * 0.36, H * 0.35, '#5A646D')
        b.fq(r, 0.1, H * 0.12, L - 0.8, H * 0.2, M.YEL)
        b.box(0.5, D * 0.5, 0.94, L - 1.0, D * 0.15, H * 0.55 - 0.94, '#C3CACF', sw=0.4, op=0.6)
    elif stage == 4:   # machining: enclosure with doors and window
        e = b.box(0, 0, 0.14, L, D, H - 0.14, '#E4E8EA')
        b.fq(e, 0, H * 0.7, L, H * 0.78, acc)
        b.fq(e, L * 0.1, H * 0.15, L * 0.75, H * 0.62, '#9AA3AA', stroke=E.INK, sw=0.5)
        b.fq(e, L * 0.14, H * 0.24, L * 0.71, H * 0.58, '#BFE6EF', op=0.95)
        b.fq(e, L * 0.4, H * 0.3, L * 0.48, H * 0.45, '#5C656C')
    elif stage == 5:   # welding: screened station with table and fume arm
        b.floorq(0, 0, L, D, '#BDB6AA', stroke=E.INK, sw=0.5)
        b.raw(E.poly([b.p(0, 0, 0.1), b.p(L, 0, 0.1), b.p(L, 0, 1.9), b.p(0, 0, 1.9)], '#C9422E', E.INK, 0.5, 0.5))
        b.box(L * 0.2, D * 0.3, 0, L * 0.6, D * 0.45, 0.85, '#4A525A')
        b.box(L * 0.25, D * 0.35, 0.85, L * 0.5, D * 0.35, 0.18, '#6E777E', sw=0.4)
        b.box(L * 0.82, 0.1, 0, min(0.5, L * 0.15), min(0.45, D * 0.3), 0.75, acc)
        lamp = (0.12, 0.12, min(H, 1.9))
        b.ln([(0.1, 0.1, H), (L * 0.4, D * 0.3, H * 0.9), (L * 0.5, D * 0.5, 1.2)], M.YEL, 3)
    elif stage == 6:   # finishing: cabinet with filter vents and duct
        c = b.box(0, 0, 0.14, L, D, H - 0.14, '#D7DDDF')
        for k in range(max(1, int(L / 0.5))):
            b.fq(c, 0.15 + k * 0.5, H * 0.55, 0.45 + k * 0.5, H * 0.8, '#AEB6BC')
        b.fq(c, L * 0.2, 0.1, L * 0.7, H * 0.45, '#5C656C', stroke=E.INK, sw=0.5)
        b.fq(c, L * 0.24, 0.15, L * 0.66, H * 0.4, acc, op=0.5)
        b.cyl(L * 0.8, D * 0.4, H, min(0.18, D * 0.2), 0.6, '#9AA3AA')
    elif stage in (1, 7):  # assembly / electrical: workbench with pegboard and tooling
        for u in (0.05, L - 0.12):
            for v in (0.05, D - 0.12):
                b.box(u, v, 0.14, 0.07, 0.07, 0.74, '#5C656C', sw=0.4)
        top = b.box(0, 0, 0.88, L, D, 0.06, '#3E7BB8' if stage == 7 else '#C9A06B')
        peg = b.box(0, 0, 0.94, L, 0.05, min(1.1, max(0.5, H - 0.94)), '#8F989F')
        lamp = (0.12, 0.12, min(H, 2.04))
        for i in range(max(2, int(L / 0.3))):
            b.fq(peg, 0.1 + i * 0.28, 0.25, 0.2 + i * 0.28, 0.45, ['#D9412E', '#2C6FB0', '#F2C21B'][i % 3], raw=True)
        b.box(L * 0.3, D * 0.35, 0.94, L * 0.35, D * 0.4, 0.22, acc)
        if L > 2.5:
            b.box(L * 0.7, D * 0.3, 0.94, L * 0.2, D * 0.45, 0.4, '#D9DEE2')
    else:              # inspection: granite table with gauge column
        b.box(0.1, 0.1, 0.14, L - 0.2, D - 0.2, 0.6, '#4A525A')
        g = b.box(0, 0, 0.74, L, D, 0.18, '#5E666C')
        lamp = (0.12, 0.12, 0.92)
        b.box(L * 0.3, D * 0.4, 0.92, 0.1, 0.1, min(1.0, H - 0.9), '#B8C1C7', sw=0.4)
        b.box(L * 0.55, D * 0.3, 0.92, L * 0.25, D * 0.35, 0.15, acc, sw=0.4)
    pend = b.box(L + 0.05, max(0.0, D - 0.6), 0, 0.3, 0.3, 1.25, '#2E3338')
    M.screen(b, pend, 0.02, 0.85, 0.28, 1.18, side=False)
    M.stacklight(b, *lamp)
    return b.item()


def render(machine, out_dir):
    L, D, H = machine['size_m']
    fw, fd = machine['footprint']          # tiles along x, y (2 m per tile)
    name = machine['name']
    if name in FAMILY:
        fn, nl, nd = FAMILY[name]
        s = min(L / nl, D / nd)
        s = max(0.35, min(s, 2.5))
    else:
        fn, nl, nd, s = None, L, D, 1.0
    E.set_origin(0, 0, a=RA * s, v=RV * s)
    items = fn() if fn else generic(L, D, H, int(machine['stage']), name)
    items = items if isinstance(items, list) else [items]
    # centre the model inside its footprint (all in native units, so divide world offsets by s)
    offx = (fw * 2.0 - nl * s) / 2.0 / s
    offy = (fd * 2.0 - nd * s) / 2.0 / s
    order = E.sort_items(items)
    body = ''.join(i.svg for i in order)
    # footprint outline as soft shadow in the same projection
    fx, fy = fw * 2.0 / s, fd * 2.0 / s
    shadow = E.poly([E.P(-offx, -offy), E.P(fx - offx, -offy), E.P(fx - offx, fy - offy), E.P(-offx, fy - offy)], '#000000', None, 0, 0.10)
    xs = [i.sx0 for i in items] + [i.sx1 for i in items] + [E.P(-offx, fy - offy)[0], E.P(fx - offx, -offy)[0]]
    ys = [i.sy0 for i in items] + [i.sy1 for i in items] + [E.P(fx - offx, fy - offy)[1]]
    x0, x1, y0, y1 = min(xs) - 6, max(xs) + 6, min(ys) - 6, max(ys) + 6
    w, h = x1 - x0, y1 - y0
    ax, ay = E.P(-offx, -offy)
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{x0:.1f} {y0:.1f} {w:.1f} {h:.1f}" width="{w:.0f}" height="{h:.0f}">'
           f'{shadow}{body}</svg>')
    open(os.path.join(out_dir, machine['id'] + '.svg'), 'w', encoding='utf-8').write(svg)
    return {'w': round(w), 'h': round(h), 'ax': round(ax - x0, 1), 'ay': round(ay - y0, 1), 'footprint': [fw, fd]}


if __name__ == '__main__':
    cat = json.load(open(sys.argv[1], encoding='utf-8'))
    out = sys.argv[2]; os.makedirs(out, exist_ok=True)
    meta = {m['id']: render(m, out) for m in cat['machines']}
    json.dump({'scale': 0.5, 'machines': meta}, open(os.path.join(out, 'sprites.json'), 'w'), indent=1)
    print(len(meta), 'sprites', sum(os.path.getsize(os.path.join(out, f)) for f in os.listdir(out)), 'bytes')
