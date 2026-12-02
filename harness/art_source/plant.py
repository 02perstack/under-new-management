import math, sys
import engine as E
from engine import B, P, poly, line, shade, Item
import models as M
import people as H

E.set_origin(1000, 250)
items = []
ground = []
labels = []


def add(it):
    if isinstance(it, list): items.extend(it)
    else: items.append(it)


def gpoly(pts, col, op=None, stroke=None, sw=0.6, z=0.0):
    ground.append(poly([P(x, y, z) for x, y in pts], col, stroke, sw, op))


def grect(x0, y0, x1, y1, col, **kw):
    gpoly([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], col, **kw)


def gline(x0, y0, x1, y1, col, w=0.1, dash=None):
    if dash:
        L = math.hypot(x1 - x0, y1 - y0); n = int(L / dash)
        for k in range(0, n, 2):
            a = k / n; b = min(1, (k + 1) / n)
            gline(x0 + (x1 - x0) * a, y0 + (y1 - y0) * a, x0 + (x1 - x0) * b, y0 + (y1 - y0) * b, col, w)
        return
    dx, dy = x1 - x0, y1 - y0; L = math.hypot(dx, dy) or 1
    nx, ny = -dy / L * w / 2, dx / L * w / 2
    gpoly([(x0 + nx, y0 + ny), (x1 + nx, y1 + ny), (x1 - nx, y1 - ny), (x0 - nx, y0 - ny)], col)


def hatch_area(x0, y0, x1, y1, step=0.6):
    grect(x0, y0, x1, y1, '#F2C21B', op=0.55)
    k = x0 - (y1 - y0)
    while k < x1:
        a0 = (max(k, x0), y0 + max(0, x0 - k)); a1 = (min(k + (y1 - y0), x1), y0 + min(y1 - y0, x1 - k))
        if a1[0] > a0[0]: gline(a0[0], a0[1], a1[0], a1[1], '#2B2622', 0.18)
        k += step
    grect(x0, y0, x1, y1, 'none', stroke='#2B2622', sw=0.8)


def wall(x0, y0, x1, y1, h=1.1, t=0.16, gaps=(), col='#E6DCCB'):
    """Cut-away interior/front wall (stub) along x or y, with door gaps."""
    along_x = abs(y1 - y0) < 1e-6
    a, b_ = (x0, x1) if along_x else (y0, y1)
    segs = []; cur = a
    for g0, g1 in sorted(gaps):
        if g0 > cur: segs.append((cur, g0))
        cur = max(cur, g1)
    if cur < b_: segs.append((cur, b_))
    for s0, s1 in segs:
        if along_x:
            bb = B(s0, y0 - t / 2, 'y'); w_ = bb.box(0, 0, 0, s1 - s0, t, h, col, sw=0.7, topcol='#7D6E5C')
        else:
            bb = B(x0 - t / 2, s0, 'x'); w_ = bb.box(0, 0, 0, s1 - s0, t, h, col, sw=0.7, topcol='#7D6E5C')
        bb.fq(w_, 0, 0, s1 - s0, 0.12, shade(col, 0.8))
        add(bb.item())


def pill(x, y, z, text, col='#FFFBF4', ink='#2B2622', size=15, dx=0, dy=-26, dot=True, w=None):
    sx, sy = P(x, y, z)
    tw = w or (len(text) * size * 0.56 + 22)
    lx, ly = sx + dx, sy + dy
    s = ''
    if dot:
        s += f'<line x1="{sx:.1f}" y1="{sy:.1f}" x2="{lx:.1f}" y2="{ly + 11:.1f}" stroke="#2B2622" stroke-width="1.6"/><circle cx="{sx:.1f}" cy="{sy:.1f}" r="3.4" fill="{col}" stroke="#2B2622" stroke-width="1.6"/>'
    s += (f'<rect x="{lx - tw / 2:.1f}" y="{ly - 13:.1f}" width="{tw:.1f}" height="26" rx="13" fill="{col}" stroke="#2B2622" stroke-width="2"/>'
          f'<text x="{lx:.1f}" y="{ly + 5:.1f}" text-anchor="middle" font-family="Nunito, Segoe UI, Arial, sans-serif" font-weight="800" font-size="{size}" fill="{ink}">{text}</text>')
    labels.append(s)


def person(x, y, dept, pose='work', face='back', **kw):
    add(H.person_at(x, y, dept=dept, pose=pose, face=face, **kw))


# ------------------------------------------------------------------ floors
gpoly([(-6, -6), (100, -6), (100, 54), (-6, 54)], '#C9D9B6')
grect(72, -4, 98, 52, '#8E9399')
for y in (2.0, 7.4, 13.0, 30.5, 35.8, 41.0, 46.4):
    gline(73, y, 96, y, '#E9ECEE', 0.12)
gline(73, 20.5, 96, 20.5, '#F2C21B', 0.15, dash=1.0)
grect(0, 0, 72, 48, '#D2CDC3')
zones = [((0, 0, 14, 11), '#C3CEDA'), ((0, 11, 14, 17), '#CDD6E0'), ((0, 17, 14, 27), '#E6D5BD'), ((0, 27, 10, 34), '#D8D4CC'),
         ((10, 27, 14, 34), '#D6E2E6'), ((0, 34, 14, 41), '#D3CDE0'), ((0, 41, 14, 48), '#E5D9C4'), ((0, 41, 5, 45), '#E5E8E9'),
         ((14, 0, 16, 48), '#D9D3C6'), ((16, 0, 52, 20), '#C9C4BA'), ((16, 22, 26, 32), '#D2D8D9'), ((16, 34, 24, 41), '#DFE8E5'),
         ((16, 41, 24, 48), '#C8C5BF'), ((26, 22, 52, 48), '#D5DCD7'), ((26, 33, 36, 40), '#B5C6D3'),
         ((54, 0, 72, 35), '#CEC9BF'), ((54, 35, 72, 48), '#D8D2C2')]
for (x0, y0, x1, y1), c in zones: grect(x0, y0, x1, y1, c)
for x in range(16, 53, 6): gline(x, 0, x, 20, '#B6B0A5', 0.05)
for y in (6, 12, 18): gline(16, y, 52, y, '#B6B0A5', 0.05)
for x in range(26, 53, 6): gline(x, 22, x, 48, '#C4CCC6', 0.05)
grect(16, 20, 54, 22, '#E7D9A2'); grect(52, 0, 54, 48, '#E7D9A2')
for (a, b_) in ((20, 22),):
    gline(16, a, 52, a, '#F2C21B', 0.12); gline(16, b_, 52, b_, '#F2C21B', 0.12)
gline(52, 0, 52, 20, '#F2C21B', 0.12); gline(54, 0, 54, 48, '#F2C21B', 0.12); gline(52, 22, 52, 48, '#F2C21B', 0.12)
for x in range(18, 52, 4):
    gpoly([(x, 20.8), (x + 1.2, 21.0), (x, 21.2)], '#F2C21B')
for y in range(2, 46, 4):
    gpoly([(52.8, y), (53.0, y + 1.2), (53.2, y)], '#F2C21B')
grect(14.3, 0, 15.7, 48, '#CFE5C4'); gline(14.3, 0, 14.3, 48, '#4F9E52', 0.08); gline(15.7, 0, 15.7, 48, '#4F9E52', 0.08)
grect(26, 40.4, 52, 41.4, '#CFE5C4'); gline(26, 40.4, 52, 40.4, '#4F9E52', 0.08); gline(26, 41.4, 52, 41.4, '#4F9E52', 0.08)
for k in range(8):
    grect(24.2 + k * 0.5, 20.05, 24.45 + k * 0.5, 21.95, '#F7F5EF')
    grect(40.2 + k * 0.5, 20.05, 40.45 + k * 0.5, 21.95, '#F7F5EF')
hatch_area(70.4, 2.6, 72, 6.9); hatch_area(70.4, 8.1, 72, 12.4)
for (a, b_) in ((31.5, 35), (36.5, 40), (41.5, 45)): hatch_area(70.4, a - 0.4, 72, b_ + 0.4)
for (x0, y0) in ((66.6, 1.6), (66.6, 7.0), (66.6, 9.4), (68.0, 9.4), (68.4, 31.6), (68.4, 33.2), (68.4, 42.0), (68.4, 43.6)):
    grect(x0, y0, x0 + 1.4, y0 + 1.2, 'none', stroke='#F7F5EF', sw=1.2)
hatch_area(16.6, 0.6, 22.2, 5.4, step=0.7)
for (x0, y0, x1, y1) in ((30.6, 2.6, 36.8, 6.2), (30.6, 8.1, 36.8, 11.7)):
    grect(x0, y0, x1, y1, 'none', stroke='#F2C21B', sw=1.6)
grect(6, 47.3, 9, 48, '#5E5A55')
# soft shadows of the building corners and light pools
lamps = [(22, 6), (28, 14), (34, 6), (40, 14), (46, 6), (30, 27), (38, 27), (46, 27), (30, 36), (42, 37), (58, 8), (62, 18), (58, 28), (62, 40), (68, 44), (6, 5), (6, 22), (20, 37), (20, 44), (21, 27)]
ground.append('<defs><radialGradient id="lamp"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.38"/><stop offset="1" stop-color="#FFFFFF" stop-opacity="0"/></radialGradient></defs>')
for (x, y) in lamps:
    cx, cy = P(x, y)
    ground.append(f'<ellipse cx="{cx:.1f}" cy="{cy:.1f}" rx="150" ry="75" fill="url(#lamp)"/>')

# ------------------------------------------------------------------ back walls
bw = B(0, -0.3, 'y'); wB = bw.box(0, 0, 0, 72, 0.3, 8.0, '#D8C7AA', sw=0.9)
for k in range(1, 72): bw.fq(wB, k, 0.3, k + 0.02, 7.9, '#C9B796')
bw.fq(wB, 0, 0, 72, 0.3, '#B49F7C')
for x0 in range(17, 70, 3):
    if 52 <= x0 <= 53: continue
    bw.fq(wB, x0, 5.7, x0 + 2.6, 6.9, '#5F7480', stroke='#3A332D', sw=0.6, raw=True)
    bw.fq(wB, x0 + 0.08, 5.78, x0 + 2.52, 6.82, '#A9D1DE', raw=True)
    bw.fq(wB, x0 + 1.28, 5.78, x0 + 1.32, 6.82, '#5F7480', raw=True)
for x0 in (1.0, 4.5, 8.0, 11.0):
    bw.fq(wB, x0, 1.0, x0 + 2.4, 2.3, '#5F7480', stroke='#3A332D', sw=0.6, raw=True)
    bw.fq(wB, x0 + 0.08, 1.08, x0 + 2.32, 2.22, '#B6DCE7', raw=True)
bw.fq(wB, 25.6, 7.05, 44.4, 7.85, '#1F6E67', stroke='#3A332D', sw=0.8, raw=True)
for x0 in (19.0, 31.0, 43.0, 58.0, 66.0):
    bw.fq(wB, x0, 1.0, x0 + 0.5, 1.6, '#D9412E', raw=True); bw.fq(wB, x0 + 0.05, 1.65, x0 + 0.45, 1.95, '#FFFFFF', raw=True)
for x0 in (24.0, 37.0, 49.0):
    bw.fq(wB, x0, 0.8, x0 + 0.9, 2.0, '#8F989F', stroke='#3A332D', sw=0.5, raw=True)
sx, sy = P(26.2, 0.0, 7.62)
bw.raw(f'<text transform="matrix(1,0.5,0,1,{sx:.1f},{sy:.1f})" font-family="Nunito, Segoe UI, Arial, sans-serif" font-weight="900" font-size="15" fill="#FFFBF4" letter-spacing="3">NORTHGATE FABRICATION</text>')
add(bw.item(key=-1000))
aw = B(-0.3, 0, 'x'); wA = aw.box(0, 0, 0, 48, 0.3, 8.0, '#E2D2B6', sw=0.9)
for k in range(1, 48): aw.fq(wA, k, 0.3, k + 0.02, 7.9, '#D3C3A5')
aw.fq(wA, 0, 0, 48, 0.3, '#BFAA88')
for y0 in (1.0, 4.0, 7.0, 12.2, 18.6, 21.6, 41.5):
    aw.fq(wA, y0, 1.0, y0 + 2.2, 2.3, '#5F7480', stroke='#3A332D', sw=0.6, raw=True)
    aw.fq(wA, y0 + 0.08, 1.08, y0 + 2.12, 2.22, '#B6DCE7', raw=True)
aw.fq(wA, 13.0, 1.0, 15.6, 2.4, '#1F2A33', stroke='#3A332D', sw=0.6, raw=True)
aw.fq(wA, 13.1, 1.1, 15.5, 2.3, '#5E8FB3', raw=True)
aw.fq(wA, 35.4, 0.9, 39.6, 2.9, '#F4F6F6', stroke='#3A332D', sw=0.7, raw=True)
aw.fq(wA, 35.8, 2.3, 38.0, 2.5, '#2C6FB0', raw=True); aw.fq(wA, 35.8, 1.9, 37.2, 2.05, '#E07A2E', raw=True)
aw.fq(wA, 42.0, 1.6, 42.8, 2.4, '#FFFFFF', stroke='#3A332D', sw=0.5, raw=True)
aw.fq(wA, 42.3, 1.7, 42.5, 2.3, '#2E8C4E', raw=True); aw.fq(wA, 42.1, 1.9, 42.7, 2.1, '#2E8C4E', raw=True)
add(aw.item(key=-1001))

# ------------------------------------------------------------------ interior & front walls (cutaway)
wall(14, 0, 14, 48, gaps=[(8.5, 10), (20, 21.5), (29.5, 31), (36.5, 38), (44, 45.5)])
for y in (11, 17, 27, 34, 41): wall(0, y, 14, y)
wall(10, 27, 10, 34, gaps=[(30, 31)]); wall(5, 41, 5, 45, gaps=[(42.5, 43.5)]); wall(0, 45, 5, 45)
wall(16, 0, 16, 20, gaps=[(9, 10.5)]); wall(16, 20, 52, 20, gaps=[(24, 28), (40, 44)]); wall(52, 0, 52, 20, gaps=[(6, 12)])
wall(16, 22, 26, 22, gaps=[(19, 22)]); wall(26, 22, 26, 32, gaps=[(27, 29)]); wall(16, 32, 26, 32)
wall(16, 34, 24, 34); wall(24, 34, 24, 41, gaps=[(36.2, 37.6)]); wall(16, 41, 24, 41); wall(24, 41, 24, 48, gaps=[(44, 46)])
wall(16, 22, 16, 48, gaps=[(25, 26.5), (37, 38.5), (44.5, 46)])
wall(26, 33, 36, 33, gaps=[(30.5, 32)], col='#DDE6EC'); wall(36, 33, 36, 40, gaps=[(36, 37.5)], col='#DDE6EC'); wall(26, 40, 36, 40, col='#DDE6EC')
wall(0, 48, 72, 48, h=1.0, t=0.3, gaps=[(6, 9)])
wall(72, 0, 72, 48, h=1.0, t=0.3, gaps=[(3, 6.5), (8.5, 12), (31.5, 35), (36.5, 40), (41.5, 45)])

# ------------------------------------------------------------------ office wing furniture
def desk(ox, oy):
    b = B(ox, oy, 'y')
    for u in (0.04, 1.5):
        b.box(u, 0.05, 0, 0.06, 0.7, 0.72, '#9AA3AA', sw=0.4)
    b.box(0.1, 0.05, 0.1, 1.4, 0.03, 0.55, '#C9CED2', sw=0.3)
    b.box(0, 0, 0.72, 1.6, 0.8, 0.04, '#EDEBE6')
    for u in (0.25, 0.85):
        m = b.box(u, 0.12, 0.76, 0.5, 0.05, 0.32, '#23272B'); b.fq(m, 0.03, 0.04, 0.47, 0.29, '#6BA9CC', raw=True)
    b.box(0.5, 0.4, 0.76, 0.5, 0.15, 0.02, '#3A3F44', sw=0.3)
    b.cyl(1.35, 0.3, 0.76, 0.05, 0.1, '#E9ECEE', sw=0.3)
    b.box(0.55, 0.95, 0, 0.5, 0.5, 0.06, '#2B2E33', sw=0.3)
    b.cyl(0.8, 1.2, 0.06, 0.04, 0.38, '#3A3F44', sw=0.3)
    b.box(0.55, 0.95, 0.44, 0.5, 0.5, 0.08, '#2B2E33', sw=0.3)
    b.box(0.55, 1.4, 0.5, 0.5, 0.06, 0.55, '#2B2E33', sw=0.3)
    return b.item()


def chair(ox, oy, col='#2B2E33', front='y'):
    b = B(ox, oy, front)
    b.box(0, 0, 0.42, 0.46, 0.46, 0.06, col, sw=0.3)
    for (u, v) in ((0.02, 0.02), (0.4, 0.02), (0.02, 0.4), (0.4, 0.4)): b.box(u, v, 0, 0.04, 0.04, 0.42, '#9AA3AA', sw=0.2)
    b.box(0, 0, 0.48, 0.46, 0.05, 0.42, col, sw=0.3)
    return b.item()


def table(ox, oy, L, D, col='#E9E4DA'):
    b = B(ox, oy, 'y')
    for (u, v) in ((0.05, 0.05), (L - 0.1, 0.05), (0.05, D - 0.1), (L - 0.1, D - 0.1)):
        b.box(u, v, 0, 0.05, 0.05, 0.72, '#7E878E', sw=0.3)
    t = b.box(0, 0, 0.72, L, D, 0.05, col)
    return b.item()


for (x, y) in ((2, 2.4), (4.2, 2.4), (7.6, 2.4), (9.8, 2.4), (2, 6.5), (4.2, 6.5), (7.6, 6.5), (9.8, 6.5)): add(desk(x, y))
b = B(12.0, 0.4, 'y'); pr = b.box(0, 0, 0, 1.1, 0.7, 0.95, '#DCDFE2'); b.box(0.1, 0.1, 0.95, 0.9, 0.5, 0.25, '#C3C8CC'); add(b.item())
for x in (0.4, 1.0):
    b = B(x, 0.2, 'y'); c = b.box(0, 0, 0, 0.5, 0.6, 1.3, '#8F989F')
    for k in range(4): b.fq(c, 0.05, 0.1 + k * 0.3, 0.45, 0.35 + k * 0.3, '#A3ABB1', stroke='#3A332D', sw=0.3)
    add(b.item())
for (x, y) in ((13.2, 9.8), (6.6, 10.2), (0.6, 16.3), (13.3, 26.2), (0.7, 40.3), (13.2, 47.2)):
    b = B(x - 0.25, y - 0.25, 'y'); b.box(0, 0, 0, 0.5, 0.5, 0.4, '#B88A55')
    for (dx, dy, r) in ((0.25, 0.25, 0.3), (0.15, 0.3, 0.22), (0.35, 0.2, 0.22)):
        b.cyl(dx, dy, 0.4 + r, r * 0.9, 0.25, '#5E9E4E', sw=0.4)
    add(b.item())
add(table(3, 13.3, 4.0, 1.4, '#D9C9A8'))
for i in range(4):
    add(chair(3.3 + i * 0.95, 12.6)); add(chair(3.3 + i * 0.95, 14.8))
b = B(0.05, 18.0, 'x'); k1 = b.box(0, 0, 0, 6.0, 0.65, 0.9, '#E5E1D8'); b.box(0, 0, 0.9, 6.0, 0.67, 0.04, '#4A525A', sw=0.4)
for k in range(6): b.fq(k1, 0.1 + k * 1.0, 0.1, 0.9 + k * 1.0, 0.8, '#D6D1C6', stroke='#3A332D', sw=0.3)
b.box(0, 0, 1.55, 6.0, 0.36, 0.7, '#E5E1D8'); b.box(1.2, 0.15, 0.94, 0.7, 0.4, 0.02, '#B8C1C7', sw=0.3)
mw = b.box(3.2, 0.1, 0.94, 0.55, 0.4, 0.32, '#2B2E33'); b.fq(mw, 0.05, 0.05, 0.35, 0.27, '#1F2A33', raw=True)
b.box(4.3, 0.15, 0.94, 0.35, 0.35, 0.42, '#C8402E'); add(b.item())
b = B(0.05, 24.3, 'x'); f = b.box(0, 0, 0, 0.8, 0.75, 1.9, '#E9ECEE'); b.fq(f, 0.05, 1.25, 0.75, 1.27, '#9AA3AA', raw=True); add(b.item())
b = B(0.05, 25.3, 'x'); vm = b.box(0, 0, 0, 0.95, 0.85, 1.9, '#C8402E'); b.fq(vm, 0.08, 0.5, 0.6, 1.75, '#AEE0EE', stroke='#3A332D', sw=0.4)
for k in range(5): b.fq(vm, 0.1, 0.6 + k * 0.23, 0.58, 0.64 + k * 0.23, '#F2C21B', raw=True)
add(b.item())
for (x, y) in ((4, 19.6), (4, 22.8), (8, 19.6), (8, 22.8)):
    add(table(x, y, 1.2, 0.8, '#F4F1EA'))
    for dx in (0.1, 0.65): add(chair(x + dx, y + 0.95, '#E07A2E'))
b = B(10.4, 25.0, 'y'); s1 = b.box(0, 0, 0, 2.3, 0.9, 0.42, '#5E7FA3'); b.box(0, 0, 0.42, 2.3, 0.25, 0.45, '#567699'); b.box(0, 0, 0.42, 0.2, 0.9, 0.25, '#567699'); b.box(2.1, 0, 0.42, 0.2, 0.9, 0.25, '#567699'); add(b.item())
for x0 in (0.05,):
    b = B(x0, 27.6, 'x')
    for k in range(11):
        lk = b.box(k * 0.5, 0, 0, 0.5, 0.5, 1.85, ['#2E8C80', '#3E6FA8'][k % 2], sw=0.5)
        for j in range(3): b.fq(lk, 0.12, 1.45 + j * 0.08, 0.38, 1.48 + j * 0.08, '#1E2A30', raw=True)
        b.fq(lk, 0.38, 0.9, 0.44, 1.05, '#C3CACF', raw=True)
    add(b.item())
b = B(1.6, 28.0, 'x'); b.box(0, 0, 0, 5.0, 0.38, 0.45, '#B88A55'); add(b.item())
b = B(5.0, 27.6, 'x')
for k in range(10):
    lk = b.box(k * 0.5, 0, 0, 0.5, 0.5, 1.85, ['#3E6FA8', '#2E8C80'][k % 2], sw=0.5)
    b.fq(lk, 0.38, 0.9, 0.44, 1.05, '#C3CACF', raw=True)
add(b.item())
b = B(13.3, 27.3, 'x'); cnt = b.box(0, 0, 0, 3.0, 0.6, 0.85, '#E9ECEE')
for k in range(3): b.ell(0.5 + k * 1.0, 0.3, 0.85, 0.18, '#C3CACF', stroke='#3A332D')
add(b.item())
for k in range(3):
    b = B(10.4 + k * 1.15, 31.2, 'y'); cb_ = b.box(0, 0, 0, 1.1, 1.3, 2.0, '#A9C3D2', sw=0.5)
    b.fq(cb_, 0.15, 0.05, 0.95, 1.85, '#8EADC0', stroke='#3A332D', sw=0.4); b.fq(cb_, 0.75, 0.9, 0.85, 1.0, '#3A3F44', raw=True); add(b.item())
for r in range(3):
    for c in range(5):
        add(chair(2.4 + r * 1.6, 35.2 + c * 1.1, '#3E6FA8', front='x'))
b = B(9.4, 35.6, 'x'); b.box(0, 0, 0, 1.4, 0.7, 0.9, '#D9C9A8'); add(b.item())
b = B(0.6, 42.0, 'y'); bd = b.box(0, 0, 0.4, 1.9, 0.8, 0.18, '#F4F6F6'); b.box(0.1, 0.1, 0, 1.7, 0.6, 0.4, '#9AA3AA'); b.box(0.1, 0.15, 0.58, 0.5, 0.5, 0.1, '#BFE3F0', sw=0.3); add(b.item())
b = B(3.4, 41.3, 'y'); c = b.box(0, 0, 0, 1.2, 0.5, 1.8, '#E9ECEE'); b.fq(c, 0.4, 1.3, 0.8, 1.6, '#2E8C4E', raw=True); add(b.item())
b = B(7.0, 44.2, 'y'); rc = b.box(0, 0, 0, 3.2, 0.7, 1.05, '#E07A2E'); b.box(0, 0, 1.05, 3.2, 0.75, 0.05, '#F4F1EA'); b.fq(rc, 0.2, 0.2, 3.0, 0.9, '#C8692A'); add(b.item())
add(chair(8.2, 43.4))

# ------------------------------------------------------------------ fabrication bay
add(M.fibre_laser(42.0, 1.0, 'x'))
add(M.fibre_laser(47.5, 1.0, 'x'))
add(M.sheet_tower(47.0, 15.6, 'y'))
add(M.band_saw(43.6, 13.0, 'y'))
add(M.cantilever_rack(42.6, 17.4, 'y', L=3.6))
add(M.press_brake(31.0, 3.0, 'y'))
add(M.press_brake(31.0, 8.5, 'y'))
add(M.turret_punch(35.5, 13.5, 'y'))
add(M.cnc_mill(24.5, 2.0, 'y'))
add(M.cnc_lathe(24.0, 7.0, 'y'))
add(M.cnc_mill(24.5, 12.0, 'y'))
add(M.assembly_bench(28.6, 15.8, 'y', work='part'))
add(M.robot_cell(16.6, 0.8, 'y'))
add(M.weld_bay(16.6, 7.0, 'y'))
add(M.weld_bay(16.6, 12.0, 'y'))
for (x, y, k) in ((37.2, 3.4, 'parts'), (37.2, 9.0, 'sheet'), (29.0, 8.6, 'parts'), (22.6, 9.0, 'parts'), (22.6, 15.6, 'crate'), (46.0, 11.5, 'parts')):
    b = B(x, y, 'y'); M.pallet_load(b, 0, 0, 0, k); add(b.item())
b = B(50.4, 18.2, 'y'); sk = b.box(0, 0, 0.1, 1.5, 1.0, 0.9, '#3E6FA8'); b.box(-0.05, -0.05, 0.95, 1.6, 1.1, 0.05, '#2F5D8F'); b.fq(sk, 0.2, 0.3, 1.3, 0.6, '#FFFFFF', raw=True); add(b.item())
add(M.crane(16, 52, 0.4, 19.6, bx=33.0, ty=12.4, hook_z=4.2))
cb = B(33.0, 12.4, 'y'); cb.ln([(0.05, 0, 7.3), (2.55, 0.0, 1.35)], '#2B2622', 0.9); add(cb.item())

# ------------------------------------------------------------------ finishing, QC, maintenance
add(M.paint_booth(17.0, 22.6, 'y'))
add(M.cure_oven(17.0, 28.0, 'y'))
b = B(22.2, 31.3, 'y')
for (u, v) in ((0, 0), (1.3, 0), (0, 0.5), (1.3, 0.5)): b.box(u, v, 0, 0.06, 0.06, 1.8, '#5C656C', sw=0.3)
b.box(0, 0, 1.8, 1.36, 0.56, 0.05, '#5C656C', sw=0.3)
for k in range(4): b.box(0.15 + k * 0.3, 0.2, 1.0, 0.2, 0.15, 0.7, '#C8402E', sw=0.3)
add(b.item())
add(M.cmm(17.2, 35.0, 'y'))
add(desk(21.6, 35.2))
add(M.surface_plate(17.4, 38.8, 'y'))
add(M.tool_cabinet(22.4, 39.4, 'y', '#3E6FA8'))
add(M.workbench_vise(16.8, 42.0, 'y'))
add(M.tool_cabinet(19.8, 41.5, 'y'))
add(M.tool_cabinet(21.2, 41.5, 'y', '#2C6FB0'))
add(M.bin_shelving(22.7, 41.4, 'y'))
add(M.manual_lathe(17.0, 45.6, 'y'))
add(M.pedestal_drill(20.6, 45.4, 'y'))
add(M.parts_washer(22.2, 45.3, 'y'))

# ------------------------------------------------------------------ assembly hall
for i, x in enumerate((27.5, 30.2, 32.9, 35.6, 38.3)):
    add(M.assembly_bench(x, 24.6, 'y', work=['gearbox', 'panel', 'gearbox', 'part', 'gearbox'][i]))
add(M.flow_rack(41.5, 23.0, 'y')); add(M.flow_rack(44.2, 23.0, 'y'))
for i, x in enumerate((34.0, 39.5, 45.0)):
    add(M.assembly_bay(x, 27.5, 'y', progress=[0.9, 0.6, 0.85][i]))
for x in (27.0, 29.4, 31.8):
    add(M.esd_bench(x, 34.4, 'y')); add(M.esd_bench(x, 37.4, 'y'))
add(M.test_stand(38.0, 34.2, 'y'))
for x in (27.0, 29.2, 31.4, 33.6, 35.8, 38.0, 40.2):
    add(M.bin_shelving(x, 42.2, 'y', L=1.9, D=0.6))
    add(M.bin_shelving(x, 45.6, 'y', L=1.9, D=0.6))
for (x, y) in ((43.0, 42.6), (43.0, 46.4), (49.0, 25.0)):
    b = B(x, y, 'y')
    for (u, v) in ((0, 0), (1.0, 0), (0, 0.55), (1.0, 0.55)): b.box(u, v, 0.12, 0.05, 0.05, 0.95, '#5C656C', sw=0.3)
    for z in (0.25, 0.65, 1.05): b.box(0, 0, z, 1.05, 0.6, 0.03, '#9AA3AA', sw=0.3)
    b.box(0.1, 0.1, 0.28, 0.35, 0.3, 0.2, '#C79A63', sw=0.3); b.box(0.5, 0.15, 0.68, 0.4, 0.3, 0.15, '#2C6FB0', sw=0.3)
    add(b.item())

for (x, y, crated) in ((45.0, 42.4, False), (48.2, 42.4, True), (45.0, 45.4, True), (48.2, 45.4, False)):
    b = B(x, y, 'y')
    b.box(0, 0, 0, 2.8, 2.0, 0.18, '#3E6FA8')
    if crated:
        c = b.box(0.05, 0.05, 0.18, 2.7, 1.9, 1.6, '#C99A5E')
        for k in range(4): b.fq(c, 0.1, 0.15 + k * 0.38, 2.6, 0.24 + k * 0.38, '#A87A44', raw=True)
        b.fq(c, 1.0, 0.7, 1.7, 1.0, '#FFFFFF', raw=True)
    else:
        b.cyl(0.8, 1.0, 0.18, 0.32, 0.75, '#2E7A6B'); b.cyl(2.0, 0.95, 0.18, 0.42, 0.6, '#C8402E')
        b.box(1.2, 0.2, 0.18, 1.2, 0.35, 0.8, '#D9DEE2'); b.ln([(0.9, 1.0, 0.8), (1.8, 0.95, 0.8)], '#5C656C', 3)
        b.fq((1.2, 0.2, 0.18, 1.2, 0.35, 0.8), 0.15, 0.4, 0.5, 0.7, '#4CB050', raw=True)
    add(b.item())
grect(44.6, 42.0, 51.4, 48.0, 'none', stroke='#F2C21B', sw=1.6)
pill(48, 44, 1.6, 'Finished units awaiting pack', dot=False, dy=-30)
# ------------------------------------------------------------------ stores, pick & pack
rawloads = [('boxes', 'sheet', 'wrapped', 'drums'), ('sheet', 'crate', 'boxes', 'wrapped'), ('drums', 'boxes', 'sheet', 'crate')]
fgloads = [('wrapped', 'crate', 'boxes', 'wrapped'), ('crate', 'wrapped', 'wrapped', 'boxes')]
for i, y in enumerate((1.6, 4.3, 7.0, 9.7, 12.4, 15.1)):
    add(M.rack_bay(54.3, y, 'x', rawloads[i % 3]))
    add(M.rack_bay(58.9, y, 'x', rawloads[(i + 1) % 3]))
    add(M.rack_bay(60.0, y, 'x', rawloads[(i + 2) % 3]))
    add(M.rack_bay(64.6, y, 'x', rawloads[i % 3]))
for i, y in enumerate((22.0, 24.7, 27.4, 30.1)):
    add(M.rack_bay(54.3, y, 'x', fgloads[i % 2]))
    add(M.rack_bay(58.9, y, 'x', fgloads[(i + 1) % 2]))
    add(M.rack_bay(60.0, y, 'x', fgloads[i % 2]))
    add(M.rack_bay(64.6, y, 'x', fgloads[(i + 1) % 2]))
for (x, y) in ((55.4, 17.85), (61.1, 17.85), (65.7, 17.85), (55.4, 32.85), (61.1, 32.85), (65.7, 32.85)):
    b = B(x, y, 'y'); g = b.box(0, 0, 0, 0.5, 0.2, 0.4, '#F2C21B'); M.hazard(b, g, 0, 0.05, 0.5, 0.35); add(b.item())
for (x, y, k) in ((66.6, 1.6, 'boxes'), (66.6, 7.0, 'sheet'), (66.6, 9.4, 'crate'), (68.0, 9.4, 'drums'), (68.4, 31.6, 'wrapped'), (68.4, 33.2, 'wrapped'), (68.4, 42.0, 'crate'), (68.4, 43.6, 'wrapped')):
    b = B(x + 0.1, y + 0.1, 'y'); M.pallet_load(b, 0, 0, 0, k); add(b.item())
add(M.flow_rack(54.3, 36.0, 'x')); add(M.flow_rack(54.3, 38.6, 'x'))
for y in (37.4, 40.4):
    b = B(57.5, y, 'y')
    for (u, v) in ((0.05, 0.05), (1.9, 0.05), (0.05, 0.9), (1.9, 0.9)): b.box(u, v, 0, 0.05, 0.05, 0.88, '#5C656C', sw=0.3)
    b.box(0, 0, 0.88, 2.0, 1.0, 0.05, '#E9E4DA')
    b.box(0.2, 0.25, 0.93, 0.6, 0.45, 0.35, '#C79A63', sw=0.4)
    b.box(1.0, 0.3, 0.93, 0.35, 0.3, 0.06, '#9AA3AA', sw=0.3)
    b.box(1.5, 0.1, 0.93, 0.3, 0.25, 0.22, '#EEF0EE', sw=0.3)
    b.box(0, 0, 0.93, 2.0, 0.05, 0.9, '#9AA3AA', sw=0.3)
    for k in range(4): b.box(0.1 + k * 0.48, 0.0, 1.45, 0.4, 0.3, 0.3, '#C79A63', sw=0.3)
    add(b.item())
b = B(59.6, 39.2, 'y')
for u in (0.2, 2.0, 3.8, 5.6): b.box(u, 0.05, 0, 0.06, 0.6, 0.8, '#5C656C', sw=0.3)
b.box(0, 0, 0.8, 6.0, 0.7, 0.08, '#5C656C')
for k in range(24): b.box(0.05 + k * 0.25, 0.05, 0.88, 0.06, 0.6, 0.03, '#C3CACF', sw=0.2)
for u in (0.6, 2.4, 4.4): b.box(u, 0.1, 0.91, 0.55, 0.5, 0.4, '#C79A63', sw=0.4)
add(b.item())
for (x, y) in ((66.0, 36.0), (66.0, 44.6)):
    b = B(x, y, 'y')
    b.cyl(0.8, 0.8, 0, 0.95, 0.12, '#8F989F', sw=0.5)
    M.pallet_load(b, 0.2, 0.3, 0.12, 'wrapped')
    b.box(1.7, 1.6, 0, 0.25, 0.25, 2.5, '#E07A2E'); b.box(1.55, 1.45, 1.2, 0.3, 0.3, 0.35, '#EEF0EE', sw=0.4)
    add(b.item())
b = B(69.6, 46.2, 'y'); s2 = b.box(0, 0, 0.1, 1.8, 1.1, 1.0, '#4C8C4A'); b.fq(s2, 0.3, 0.4, 1.5, 0.7, '#FFFFFF', raw=True); add(b.item())
for (x, y) in ((23.6, 20.2), (52.3, 21.0), (53.6, 34.0), (16.4, 33.2)):
    b = B(x, y, 'y'); b.box(0, 0, 0, 0.4, 0.3, 0.06, '#C8402E'); b.cyl(0.2, 0.15, 0.06, 0.09, 0.55, '#D9412E', sw=0.4); b.box(0.12, 0.1, 0.62, 0.16, 0.1, 0.08, '#2B2622', sw=0.3); add(b.item())
for (x, y) in ((54.1, 0.6), (54.1, 19.6), (54.1, 21.6), (54.1, 34.6)):
    b = B(x, y, 'y'); b.cyl(0, 0, 0, 0.12, 1.1, '#F2C21B', sw=0.4); add(b.item())
for (x0, y0, x1) in ((26, 40.4, 33.5), (35.5, 40.4, 52)):
    b = B(x0, y0 - 0.05, 'y'); b.box(0, 0, 0.95, x1 - x0, 0.06, 0.06, '#F2C21B', sw=0.3)
    for u in [i * 1.5 for i in range(int((x1 - x0) / 1.5) + 1)]: b.box(min(u, x1 - x0 - 0.06), 0, 0, 0.06, 0.06, 1.0, '#2B2622', sw=0.3)
    add(b.item())
for (y0, y1) in ((3, 6.5), (8.5, 12), (31.5, 35), (36.5, 40), (41.5, 45)):
    add(M.dock_shelter(72.15, y0 - 0.3, 'x', W=y1 - y0 + 0.6))

# ------------------------------------------------------------------ trucks
for (y, col) in ((3.4, '#2E8C80'), (8.9, '#3E6FA8'), (32.0, '#C8402E'), (37.0, '#E07A2E')):
    add(M.trailer(72.4, y, 'y', stripe=col)); add(M.tractor(86.2, y + 0.02, 'y', col=col))
add(M.tractor(88.5, 42.0, 'y', col='#5E7FA3'))

# ------------------------------------------------------------------ vehicles with drivers
add(M.forklift(65.6, 4.3, 'y', lift=0.15, load='boxes', driver=H.driver_fn(dept='log', face='front', hair=1, skin=2, hat='hardy')))
add(M.forklift(55.5, 9.8, 'y', lift=3.1, load='wrapped', driver=H.driver_fn(dept='log', face='front', hair=4, skin=4)))
add(M.forklift(52.4, 13.0, 'x', lift=0.4, load='sheet', driver=H.driver_fn(dept='log', face='front', hair=6, skin=1, hat='cap')))
add(M.reach_truck(61.3, 26.5, 'y', lift=4.65, load='boxes', driver=H.driver_fn(dept='log', face='front', hair=3, skin=0)))
add(M.pallet_truck(68.4, 37.6, 'y'))
add(M.pallet_jack(63.6, 45.0, 'y', load='wrapped'))
add(M.scissor_lift(47.0, 34.2, 'y', h=4.3, person=lambda pt: f'<g transform="translate({pt[0]:.1f},{pt[1]:.1f})">{H.sprite("mnt", pose="reach", face="back", hair=1, skin=3, hat="hardy", scale=E.V / 24)}</g>'))
# light fitting being serviced
lf = B(47.6, 34.5, 'y', z0=6.6); lf.box(0, 0, 0, 1.2, 0.3, 0.12, '#E9ECEE'); lf.ln([(0.6, 0.15, 0.12), (0.6, 0.15, 1.2)], '#5C656C', 0.8); add(lf.item())

# ------------------------------------------------------------------ people (50)
# Fabrication 16
person(46.0, 8.6, 'fab', 'work', 'back', hair=0, skin=1, glasses=True)
person(51.8, 7.6, 'fab', 'work', 'back', hair=2, skin=5, glasses=True)
person(48.6, 19.5, 'fab', 'tablet', 'back', hair=1, skin=3)
person(44.6, 14.9, 'fab', 'work', 'back', hair=4, skin=4, glasses=True, ear=True)
person(33.0, 5.9, 'fab', 'work', 'back', hair=0, skin=0, glasses=True)
person(33.4, 11.4, 'fab', 'work', 'back', hair=5, skin=2, glasses=True)
person(39.0, 18.2, 'fab', 'work', 'back', hair=6, skin=1, ear=True)
person(27.3, 5.0, 'fab', 'work', 'back', hair=7, skin=5, glasses=True)
person(25.6, 9.6, 'fab', 'work', 'back', hair=3, skin=3, glasses=True)
person(29.6, 17.3, 'fab', 'work', 'back', hair=1, skin=4, glasses=True, ear=True)
person(22.9, 5.2, 'fab', 'tablet', 'back', hair=0, skin=2)
person(18.4, 9.9, 'weld', 'weld', 'back', hair=0, skin=1, hat='weld')
person(18.6, 14.9, 'weld', 'weld', 'back', hair=0, skin=3, hat='weld')
person(35.6, 12.4, 'fab', 'pendant', 'front', hair=1, skin=0, hat='hardy', glasses=True)
person(20.2, 25.6, 'fab', 'spray', 'back', hair=0, skin=2, hat='mask')
person(21.7, 32.4, 'fab', 'push', 'front', hair=4, skin=4, glasses=True, flip=True)
# Assembly 14
for i, x in enumerate((28.5, 31.2, 33.9, 36.6, 39.3)):
    person(x, 26.1, 'asm', 'work', 'back', hair=[0, 5, 1, 3, 4][i], skin=[1, 0, 4, 2, 5][i])
person(43.9, 24.8, 'asm', 'pick', 'back', hair=2, skin=3)
person(38.3, 29.2, 'asm', 'work', 'front', hair=6, skin=2, flip=True)
person(41.0, 31.6, 'asm', 'work', 'back', hair=7, skin=0)
person(49.9, 29.6, 'asm', 'pendant', 'front', hair=1, skin=4, flip=True)
person(28.0, 35.8, 'esd', 'work', 'back', hair=5, skin=5)
person(30.4, 35.8, 'esd', 'work', 'back', hair=0, skin=1)
person(41.6, 35.7, 'asm', 'tablet', 'back', hair=4, skin=0)
person(4.6, 19.3, 'asm', 'sit', 'front', hair=3, skin=4)
person(8.6, 22.4, 'asm', 'sit', 'front', hair=1, skin=0)
# Logistics 8 (4 drive vehicles above)
person(67.7, 38.1, 'log', 'push', 'back', hair=0, skin=1)
person(62.9, 45.5, 'log', 'push', 'back', hair=7, skin=3)
person(58.5, 37.0, 'log', 'work', 'front', hair=5, skin=2)
person(58.5, 40.0, 'log', 'work', 'front', hair=1, skin=5)
# Maintenance 5 (1 on scissor lift above)
person(18.0, 43.5, 'mnt', 'work', 'back', hair=6, skin=0)
person(18.4, 47.0, 'mnt', 'work', 'back', hair=1, skin=4, glasses=True)
person(20.9, 4.4, 'mnt', 'work', 'front', hair=0, skin=3, hat='hardy')
person(36.7, 9.4, 'mnt', 'work', 'back', hair=4, skin=1)
# Quality 2
person(19.0, 37.3, 'qc', 'work', 'back', hair=7, skin=5, glasses=True)
person(36.7, 6.7, 'qc', 'caliper', 'front', hair=2, skin=0, glasses=True)
# Office & leads 5
person(2.8, 3.7, 'off', 'sit', 'back', hair=5, skin=1)
person(8.4, 3.7, 'off', 'sit', 'back', hair=0, skin=3)
person(5.0, 7.8, 'off', 'sit', 'back', hair=2, skin=5)
person(39.0, 11.4, 'off', 'tablet', 'front', hair=1, skin=2, glasses=True)
person(44.4, 26.6, 'off', 'point', 'front', hair=7, skin=4, flip=True)

# lockout tag on robot cell gate
lt = B(21.0, 5.18, 'y'); t_ = lt.box(0, 0, 0.9, 0.18, 0.04, 0.24, '#D9412E', sw=0.4); add(lt.item())

# ------------------------------------------------------------------ labels
Z = '#FFFBF4'
pill(7, 5.5, 0, 'Offices', dy=-34)
pill(7, 14, 0, 'Meeting room', dy=-30)
pill(7, 22, 0, 'Break room', dy=-30)
pill(5, 30.5, 0, 'Lockers', dy=-40)
pill(7, 37.5, 0, 'Training', dy=-30)
pill(10, 46, 0, 'Reception', dy=-34)
pill(49, 1.0, 8.6, 'Fabrication bay · 5 t overhead crane', col='#E07A2E', ink='#FFFBF4', size=17, dot=False, dy=-16)
pill(24.5, 21.0, 0, 'Finishing: paint + cure', col='#2E8C80', ink='#FFFBF4', dot=False, dy=4)
pill(39, 32, 0, 'Assembly hall', col='#23877D', ink='#FFFBF4', size=17, dot=False, dy=10)
pill(31, 36.5, 1.2, 'ESD electrical room', dot=False, dy=-30)
pill(20, 37.5, 1.2, 'QC lab', col='#6A4FB0', ink='#FFFBF4', dot=False, dy=-40)
pill(20, 44.5, 1.2, 'Maintenance', col='#2C4770', ink='#FFFBF4', dot=False, dy=-46)
pill(39, 44, 2.2, 'Line-side supermarket', dot=False, dy=-20)
pill(62, 8, 6.4, 'Raw material store · 96 pallets', col='#E8B923', size=16, dot=False, dy=-16)
pill(62, 27, 6.4, 'Finished goods · 64 pallets', col='#E8B923', size=16, dot=False, dy=-16)
pill(63, 42, 2.0, 'Pick &amp; pack', col='#E8B923', size=16, dot=False, dy=-12)
pill(85, 7.6, 4.4, 'Receiving · docks 1–2', col='#2E8C80', ink='#FFFBF4', size=16, dot=False, dy=-20)
pill(85, 38.5, 4.4, 'Shipping · docks 3–5', col='#C8402E', ink='#FFFBF4', size=16, dot=False, dy=-20)
pill(33, 12.4, 2.4, 'Crane moving a welded frame to weld bay 2', dx=-200, dy=-150)
pill(45.6, 8.6, 1.2, 'Laser 2 · unloading nest #482', dx=150, dy=-170)
pill(36.7, 6.7, 1.5, 'QC first-off check', dx=40, dy=-90)
pill(19.5, 3.0, 1.8, 'Robot cell locked out for service', dx=40, dy=-190)
pill(57.0, 10.3, 3.6, 'FL-2 put-away to level 3', dx=110, dy=-150)
pill(62.8, 27.0, 5.2, 'Reach truck picking A-27-4', dx=170, dy=30)
pill(68.0, 4.9, 1.2, 'FL-1 unloading truck R-14', dx=-60, dy=-110)
pill(48.1, 34.8, 5.0, 'Replacing a high-bay light', dx=150, dy=-30)
pill(46.5, 29.0, 1.6, 'Torque sequence 6 of 12', dx=40, dy=90)

# ------------------------------------------------------------------ render
order = E.sort_items(items)
body = ''.join(ground) + ''.join(i.svg for i in order) + ''.join(labels)
W_, H_ = 2960, 1760
svg = (f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W_} {H_}" width="{W_}" height="{H_}">'
       f'<rect width="{W_}" height="{H_}" fill="#C9D9B6"/>{body}</svg>')
open(sys.argv[1] if len(sys.argv) > 1 else 'plant.svg', 'w', encoding='utf-8').write(svg)
print('items', len(items), 'bytes', len(svg))
