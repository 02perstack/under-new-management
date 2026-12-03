"""Real-scale models (metres). Each returns an engine Item (or list of Items)."""
import math
import engine as E
from engine import B, P, poly, line, shade, INK, Item

STEEL = '#B9C0C6'; DARK = '#4A525A'; GRAPH = '#3C4248'; YEL = '#E8B923'; ORG = '#E07A2E'; RED = '#C8402E'
BLUE = '#3F6FA8'; WHITE = '#EEF0EE'; WOOD = '#C99A5E'; CARD = '#C79A63'; GLASS = '#9FD3E0'


def stacklight(b, u, v, z):
    b.box(u - 0.03, v - 0.03, z, 0.06, 0.06, 0.45, DARK, sw=0.4)
    for i, c in enumerate(('#4CB050', '#F2C21B', '#D9412E')):
        b.cyl(u, v, z + 0.45 + i * 0.12, 0.06, 0.11, c, sw=0.4)


def screen(b, face_box, u0, z0, u1, z1, side=False):
    if side:
        b.sq(face_box, u0, z0, u1, z1, '#1F2A33', stroke=INK, sw=0.5, raw=True)
        b.sq(face_box, u0 + 0.03, z0 + 0.03, u1 - 0.03, z1 - 0.03, '#69B6D6', raw=True)
    else:
        b.fq(face_box, u0, z0, u1, z1, '#1F2A33', stroke=INK, sw=0.5, raw=True)
        b.fq(face_box, u0 + 0.03, z0 + 0.03, u1 - 0.03, z1 - 0.03, '#69B6D6', raw=True)


def hazard(b, bx, u0, z0, u1, z1, side=False, n=None):
    L = u1 - u0; n = n or max(2, int(L / 0.18))
    f = b.sq if side else b.fq
    f(bx, u0, z0, u1, z1, YEL, raw=False)
    w = L / n
    for i in range(0, n, 2):
        f(bx, u0 + i * w, z0, u0 + i * w + w * 0.5, z1, '#2A2622', raw=False)


# ----------------------------------------------------------------- machines
def fibre_laser(ox, oy, front='x'):
    b = B(ox, oy, front)
    L, D = 9.5, 3.4
    b.box(0, 0, 0, L, D, 0.28, GRAPH)
    enc = b.box(0, 0, 0.28, 6.3, D, 1.95, '#DCE1E4')
    b.fq(enc, 0, 0.12, 6.3, 0.3, BLUE)
    b.fq(enc, 0.6, 0.75, 5.6, 1.75, '#5E9E6A', stroke=INK, sw=0.6)
    b.fq(enc, 0.75, 0.85, 5.45, 1.65, '#7DBF86', op=0.85)
    b.fq(enc, 2.95, 0.75, 3.05, 1.75, '#C7CDD1')
    for k in range(6): b.sq(enc, 0.25 + k * 0.5, 1.4, 0.45 + k * 0.5, 1.75, '#AEB6BC')
    b.tq(enc, 1.0, 0.6, 5.3, 2.8, '#C9D0D4', stroke=INK, sw=0.4)
    duct = b.box(2.8, 1.2, 2.23, 0.7, 0.7, 0.9, '#C6CDD2')
    b.box(2.95, 1.35, 3.13, 0.4, 0.4, 0.35, '#AEB6BC')
    table = b.box(6.4, 0.25, 0.28, 3.0, 2.9, 0.6, '#9AA3AA')
    b.box(6.5, 0.35, 0.88, 2.8, 2.7, 0.03, '#D6DCE0')
    for i in range(5):
        for j in range(4):
            b.tq((6.5, 0.35, 0.88, 2.8, 2.7, 0.03), 0.2 + i * 0.52, 0.2 + j * 0.62, 0.55 + i * 0.52, 0.65 + j * 0.62, '#A9B2B8', stroke='#7E878E', sw=0.3)
    b.box(6.3, 0, 0.28, 0.15, D, 2.1, '#E0E4E7')
    hazard(b, table, 0, 0.0, 3.0, 0.14)
    pend = b.box(5.6, D + 0.15, 0, 0.55, 0.45, 1.25, GRAPH)
    screen(b, pend, 0.05, 0.75, 0.5, 1.2)
    b.fq(pend, 0.2, 0.45, 0.32, 0.55, RED, raw=True)
    stacklight(b, 6.2, 0.3, 2.23)
    chill = b.box(-1.3, 0.3, 0, 1.0, 1.1, 1.5, '#D5DADD')
    for k in range(4): b.fq(chill, 0.12, 0.25 + k * 0.28, 0.88, 0.37 + k * 0.28, '#9EA7AD')
    b.ell(-0.8, 0.85, 1.5, 0.32, '#5C656C', stroke=INK)
    return b.item()


def sheet_tower(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D, H = 4.2, 3.4, 4.3
    for u in (0, L - 0.2):
        for v in (0, D - 0.2):
            b.box(u, v, 0, 0.2, 0.2, H, '#3E68A0')
    for k in range(9):
        z = 0.3 + k * 0.44
        b.box(0.25, 0.2, z, L - 0.5, D - 0.4, 0.07, '#9AA3AA' if k % 2 else '#B8C1C7', sw=0.4)
        b.box(0.35, 0.3, z + 0.07, L - 0.7, D - 0.6, 0.05 + (k % 3) * 0.03, '#D7DDE1', sw=0.3)
    top = b.box(0, 0, H, L, D, 0.25, '#3E68A0')
    hazard(b, top, 0, 0, L, 0.25)
    return b.item()


def band_saw(ox, oy, front='y', conveyor=True):
    b = B(ox, oy, front)
    base = b.box(0, 0, 0, 2.2, 1.1, 0.75, '#D7782F')
    b.fq(base, 0.15, 0.15, 0.9, 0.6, '#B8621F')
    b.fq(base, 1.2, 0.2, 1.4, 0.35, '#2B2622', raw=True)
    b.box(0.2, 0.25, 0.75, 1.6, 0.6, 0.1, GRAPH)
    head = b.box(0.4, 0.15, 0.85, 1.4, 0.55, 0.65, '#E58B44')
    b.fq(head, 0.1, 0.15, 1.3, 0.5, '#C96F2B')
    b.box(0.95, 0.35, 0.85, 0.06, 0.25, 0.95, '#9AA3AA', sw=0.4)
    b.box(1.4, 0.75, 0.85, 0.2, 0.2, 0.55, '#3A6EA5')
    pend = b.box(2.25, 0.6, 0, 0.35, 0.35, 1.3, GRAPH)
    screen(b, pend, 0.04, 0.85, 0.31, 1.2)
    if not conveyor:
        b.box(-0.7, 0.2, 0, 0.6, 0.6, 0.45, '#5C7A99')
        return b.item()
    # roller infeed
    conv = b.box(2.7, 0.3, 0.7, 3.6, 0.5, 0.1, '#5C656C')
    for k in range(9):
        b.box(2.8 + k * 0.4, 0.3, 0.8, 0.08, 0.5, 0.04, '#C3CACF', sw=0.3)
    for u in (2.8, 4.5, 6.1):
        b.box(u, 0.38, 0, 0.08, 0.08, 0.7, '#5C656C', sw=0.4)
    for i in range(4):
        b.cyl(2.9 + i * 0.0, 0.45 + i * 0.09, 0.84 + (i % 2) * 0.05, 0.035, 0.0, '#8F989F')
    b.box(2.7, 0.42, 0.84, 3.8, 0.08, 0.08, '#8C959C', sw=0.4)
    b.box(2.7, 0.55, 0.84, 3.6, 0.08, 0.08, '#A1A9AF', sw=0.4)
    b.box(-0.7, 0.2, 0, 0.6, 0.6, 0.45, '#5C7A99')
    return b.item()


def cantilever_rack(ox, oy, front='y', L=5.0):
    b = B(ox, oy, front)
    cols = [0, L / 2 - 0.1, L - 0.2]
    for u in cols:
        b.box(u, 0, 0, 0.2, 1.3, 0.12, '#2F5D8F')
        b.box(u, 0.0, 0.12, 0.2, 0.25, 2.8, '#3E6FA8')
    for k, z in enumerate((0.6, 1.4, 2.2)):
        for u in cols:
            b.box(u, 0.25, z, 0.2, 1.05, 0.1, '#3E6FA8', sw=0.5)
        for j in range(3 - (k == 2)):
            col = ['#9AA3AA', '#C2A27A', '#7F8A93'][(j + k) % 3]
            b.box(-0.3, 0.35 + j * 0.28, z + 0.1, L + 0.6, 0.12, 0.12, col, sw=0.4)
    return b.item()


def press_brake(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D = 4.6, 2.2
    b.box(0.15, 0.15, 0, L - 0.3, D - 0.3, 0.12, '#2E3338')
    for u in (0, L - 0.42):
        sf = b.box(u, 0, 0, 0.42, D, 3.1, '#5A646D')
        b.fq(sf, 0.06, 2.2, 0.36, 2.95, '#4D565E')
    bed = b.box(0.42, 1.0, 0, L - 0.84, 0.55, 0.95, '#47515A')
    hazard(b, bed, 0, 0.75, L - 0.84, 0.9)
    b.box(0.6, 1.1, 0.95, L - 1.2, 0.3, 0.12, '#C3CACF', sw=0.5)
    ram = b.box(0.42, 0.95, 1.55, L - 0.84, 0.6, 1.25, '#5A646D')
    b.fq(ram, 0.2, 0.9, L - 1.04, 1.1, YEL)
    b.box(0.6, 1.05, 1.32, L - 1.2, 0.35, 0.23, '#C3CACF', sw=0.5)
    for u in (1.0, L - 1.3):
        b.cyl(u, 1.25, 2.8, 0.18, 0.55, '#6B757E')
    tank = b.box(1.4, 0.15, 2.8, 1.8, 0.6, 0.45, '#4D565E')
    for u in (0.3, L - 0.42):
        b.box(u, D, 0.9, 0.12, 0.1, 1.2, YEL, sw=0.5)
    b.box(0.6, 0.25, 0.95, 0.12, 0.6, 0.35, '#2B2622', sw=0.4)
    b.box(L - 0.75, 0.25, 0.95, 0.12, 0.6, 0.35, '#2B2622', sw=0.4)
    b.ln([(L, D * 0.8, 2.6), (L + 0.6, D * 0.8, 2.6), (L + 0.6, D + 0.3, 2.2)], GRAPH, 2.4)
    pend = b.box(L + 0.35, D + 0.1, 1.15, 0.5, 0.18, 0.75, GRAPH)
    screen(b, pend, 0.05, 0.12, 0.45, 0.6)
    ped = b.box(1.9, D + 0.35, 0, 0.6, 0.4, 0.14, YEL)
    stacklight(b, L - 0.2, 0.2, 3.1)
    return b.item()


def turret_punch(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D = 5.0, 4.0
    frame = b.box(1.5, 0, 0, 2.0, 1.6, 2.3, '#3F6EA6')
    b.fq(frame, 0.2, 1.2, 1.8, 2.1, '#355E8F')
    b.cyl(2.5, 1.1, 2.3, 0.55, 0.25, '#B8C1C7')
    tbl = b.box(0, 1.6, 0, L, 2.2, 0.85, '#6B757E')
    b.box(0.1, 1.7, 0.85, L - 0.2, 2.0, 0.04, '#D7DDE1', sw=0.4)
    b.box(0.6, 1.9, 0.89, 3.2, 1.5, 0.02, '#AEB6BC', sw=0.4)
    for i in range(6): b.tq((0.6, 1.9, 0.89, 3.2, 1.5, 0.02), 0.2 + i * 0.5, 0.3, 0.45 + i * 0.5, 0.55, '#8B949B')
    hazard(b, tbl, 0, 0.6, L, 0.75)
    cab = b.box(L + 0.3, 0.4, 0, 0.9, 0.6, 1.9, '#D9DEE2')
    b.fq(cab, 0.1, 1.0, 0.8, 1.7, '#C3CACF')
    screen(b, cab, 0.15, 1.15, 0.75, 1.6)
    stacklight(b, 3.3, 0.2, 2.3)
    return b.item()


def cnc_mill(ox, oy, front='y', L=3.2, D=2.4, H=2.8, accent=BLUE):
    b = B(ox, oy, front)
    b.box(0, 0, 0, L, D, 0.25, '#4A525A')
    enc = b.box(0, 0, 0.25, L, D, H - 0.25, '#E4E8EA')
    b.fq(enc, 0, H - 0.75, L, H - 0.45, accent)
    b.fq(enc, 0.25, 0.4, L - 0.85, 1.85, '#9AA3AA', stroke=INK, sw=0.5)
    b.fq(enc, 0.4, 0.75, (L - 0.85) / 2 - 0.05, 1.7, '#BFE6EF', op=0.95)
    b.fq(enc, (L - 0.85) / 2 + 0.25, 0.75, L - 1.0, 1.7, '#BFE6EF', op=0.95)
    b.fq(enc, 0.9, 0.85, 1.25, 1.05, '#5C656C')
    b.fq(enc, 1.0, 1.05, 1.15, 1.45, '#8F989F')
    for k in range(5): b.sq(enc, 0.3 + k * 0.35, 0.5, 0.5 + k * 0.35, 1.9, '#D0D6D9')
    pan = b.box(L - 0.6, D, 1.0, 0.55, 0.12, 0.85, '#2E3338')
    screen(b, pan, 0.05, 0.38, 0.5, 0.8)
    for i in range(3): b.fq(pan, 0.08 + i * 0.15, 0.12, 0.18 + i * 0.15, 0.3, '#9AA3AA', raw=True)
    conv = b.box(L, 0.4, 0.2, 1.1, 0.6, 0.35, '#6B757E')
    b.box(L + 0.8, 0.35, 0.55, 0.5, 0.7, 0.45, '#6B757E')
    b.box(L + 0.75, 1.15, 0, 0.6, 0.6, 0.55, '#3E6FA8')
    stacklight(b, 0.25, 0.25, H)
    return b.item()


def cnc_lathe(ox, oy, front='y'):
    return cnc_mill(ox, oy, front, L=3.8, D=1.9, H=2.1, accent='#2E8C80')


def manual_lathe(ox, oy, front='y'):
    b = B(ox, oy, front)
    for u in (0.1, 1.9):
        b.box(u, 0.15, 0, 0.45, 0.6, 0.85, '#5F7F6A')
    bed = b.box(0, 0.2, 0.85, 2.6, 0.5, 0.25, '#6E8F78')
    head = b.box(0, 0.1, 1.1, 0.7, 0.7, 0.55, '#6E8F78')
    b.cyl(0.85, 0.45, 1.25, 0.16, 0.0, '#9AA3AA')
    b.box(1.2, 0.25, 1.1, 0.4, 0.45, 0.3, '#5F7F6A')
    b.box(2.1, 0.3, 1.1, 0.4, 0.4, 0.35, '#5F7F6A')
    b.box(0.7, 0.38, 1.33, 1.4, 0.08, 0.08, '#B8C1C7', sw=0.4)
    b.box(0, 0.75, 0.85, 2.6, 0.08, 0.05, '#C3CACF', sw=0.3)
    return b.item()


def robot_cell(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D = 5.0, 4.4
    b.floorq(0, 0, L, D, '#A9B0B5', stroke=INK, sw=0.6)
    for u in [i * 1.25 for i in range(5)]:
        b.box(u, 0, 0, 0.08, 0.08, 2.0, YEL, sw=0.5)
    for v in [i * 1.1 for i in range(5)]:
        b.box(0, v, 0, 0.08, 0.08, 2.0, YEL, sw=0.5)
    # back mesh panels (transparent)
    b.raw(poly([b.p(0, 0, 0.1), b.p(L, 0, 0.1), b.p(L, 0, 2.0), b.p(0, 0, 2.0)], '#E9EDF0', INK, 0.5, 0.25))
    b.raw(poly([b.p(0, 0, 0.1), b.p(0, D, 0.1), b.p(0, D, 2.0), b.p(0, 0, 2.0)], '#E9EDF0', INK, 0.5, 0.25))
    for k in range(1, 12):
        b.ln([(k * L / 12, 0, 0.1), (k * L / 12, 0, 2.0)], '#9AA3AA', 0.4, 0.8)
    for k in range(1, 10):
        b.ln([(0, k * D / 10, 0.1), (0, k * D / 10, 2.0)], '#9AA3AA', 0.4, 0.8)
    # positioner
    pos = b.box(0.6, 1.6, 0, 2.2, 1.2, 0.7, '#596370')
    b.box(0.5, 1.75, 0.7, 2.4, 0.9, 0.08, '#8F989F')
    b.box(0.9, 1.85, 0.78, 1.6, 0.7, 0.45, '#7A6A55', sw=0.5)
    b.box(1.0, 1.95, 1.23, 1.4, 0.5, 0.12, '#8A7A63', sw=0.4)
    # power source + fume hood
    b.box(3.9, 0.3, 0, 0.7, 0.9, 1.1, '#3E6FA8')
    b.box(3.2, 0.2, 2.6, 1.4, 1.4, 0.35, '#9AA3AA')
    b.box(3.75, 0.75, 2.95, 0.3, 0.3, 1.6, '#9AA3AA')
    # robot
    b.cyl(3.6, 2.2, 0, 0.32, 0.5, '#3A3F44')
    b.cyl(3.6, 2.2, 0.5, 0.26, 0.35, '#E58B1F')
    j1 = b.p(3.6, 2.2, 0.85); j2 = b.p(3.3, 2.0, 1.75); j3 = b.p(2.3, 2.15, 1.85); tip = b.p(2.05, 2.25, 1.3)
    for w, c in ((11, INK), (8, '#F2A12B')):
        b.raw(line([j1, j2], c, w)); b.raw(line([j2, j3], c, w * 0.8))
    b.raw(line([j3, tip], INK, 4)); b.raw(line([j3, tip], '#C3CACF', 2.4))
    b.raw(f'<circle cx="{tip[0]:.1f}" cy="{tip[1]:.1f}" r="9" fill="#FFF6B0" opacity="0.45"/><circle cx="{tip[0]:.1f}" cy="{tip[1]:.1f}" r="3.2" fill="#FFFFFF"/>')
    for a in range(0, 360, 45):
        r = math.radians(a)
        b.raw(line([tip, (tip[0] + 7 * math.cos(r), tip[1] + 7 * math.sin(r))], '#FFD34D', 1.0))
    # front fence: low rail only so the cell stays readable + light curtain posts at load station
    b.box(0, D - 0.06, 0, L, 0.06, 0.1, YEL, sw=0.4)
    b.raw(poly([b.p(0, D, 0.1), b.p(L, D, 0.1), b.p(L, D, 2.0), b.p(0, D, 2.0)], '#E9EDF0', INK, 0.4, 0.12))
    b.raw(poly([b.p(L, 0, 0.1), b.p(L, D, 0.1), b.p(L, D, 2.0), b.p(L, 0, 2.0)], '#E9EDF0', INK, 0.4, 0.12))
    for u in [i * 1.25 for i in range(5)] + [L - 0.08]:
        b.box(u, D - 0.08, 0, 0.08, 0.08, 2.0, YEL, sw=0.5)
    for v in [i * 1.1 for i in range(5)]:
        b.box(L - 0.08, v, 0, 0.08, 0.08, 2.0, YEL, sw=0.5)
    b.box(L - 0.08, 0, 1.95, 0.08, D, 0.06, YEL, sw=0.4)
    b.box(0, D - 0.08, 1.95, L, 0.08, 0.06, YEL, sw=0.4)
    cab = b.box(L + 0.2, D - 1.2, 0, 0.6, 0.5, 1.7, '#D9DEE2')
    screen(b, cab, 0.08, 1.05, 0.52, 1.45)
    stacklight(b, L + 0.5, D - 1.0, 1.7)
    return b.item()


def weld_bay(ox, oy, front='y', L=4.0, D=3.4, screen='#C9422E', stripe='#8F2A1E', gas='#2F7A4E'):
    b = B(ox, oy, front)
    b.floorq(0, 0, L, D, '#BDB6AA', stroke=INK, sw=0.5)
    for u in (0, L - 0.06):
        b.box(u, 0, 0, 0.06, 0.06, 2.1, '#5C656C', sw=0.4)
    b.box(0, 0, 2.05, L, 0.06, 0.06, '#5C656C', sw=0.4)
    b.box(0, 0, 2.05, 0.06, D, 0.06, '#5C656C', sw=0.4)
    b.raw(poly([b.p(0, 0, 0.15), b.p(L, 0, 0.15), b.p(L, 0, 2.05), b.p(0, 0, 2.05)], screen, INK, 0.5, 0.55))
    b.raw(poly([b.p(0, 0, 0.15), b.p(0, D, 0.15), b.p(0, D, 2.05), b.p(0, 0, 2.05)], screen, INK, 0.5, 0.45))
    for k in range(1, 8):
        b.ln([(k * L / 8, 0, 0.15), (k * L / 8, 0, 2.05)], stripe, 0.5, 0.6)
    tbl = b.box(0.8, 0.9, 0, 2.0, 1.2, 0.85, '#4A525A')
    b.box(0.75, 0.85, 0.85, 2.1, 1.3, 0.06, '#7E878E')
    for k in range(5): b.tq((0.75, 0.85, 0.85, 2.1, 1.3, 0.06), 0.1 + k * 0.42, 0.1, 0.16 + k * 0.42, 1.2, '#5C656C')
    # workpiece frame
    b.box(1.0, 1.05, 0.91, 1.6, 0.1, 0.1, '#6E777E', sw=0.4)
    b.box(1.0, 1.85, 0.91, 1.6, 0.1, 0.1, '#6E777E', sw=0.4)
    b.box(1.0, 1.05, 0.91, 0.1, 0.9, 0.1, '#6E777E', sw=0.4)
    b.box(2.5, 1.05, 0.91, 0.1, 0.9, 0.1, '#6E777E', sw=0.4)
    m = b.box(3.0, 0.3, 0, 0.6, 0.45, 0.75, '#3E6FA8')
    b.fq(m, 0.08, 0.45, 0.52, 0.65, '#2E3338', raw=True)
    b.cyl(3.4, 0.25, 0, 0.12, 1.45, gas)
    b.ln([(0.2, 0.1, 2.3), (1.2, 0.6, 2.2), (1.7, 1.2, 1.4)], '#E8B923', 4)
    b.ln([(1.7, 1.2, 1.4), (1.7, 1.25, 1.2)], '#E8B923', 6)
    return b.item()


def paint_booth(ox, oy, front='y', parts=('#C8402E', '#9AA3AA')):
    b = B(ox, oy, front)
    L, D, H = 6.0, 4.0, 3.4
    b.floorq(0, 0, L, D, '#BFC8CC', stroke=INK, sw=0.5)
    for k in range(1, 12): b.ln([(k * L / 12, 0.4, 0.01), (k * L / 12, D, 0.01)], '#9AA6AC', 0.6)
    b.floorq(0.3, 0.6, L - 0.3, D - 0.2, '#FFFBE6', op=0.25)
    back = b.box(0, 0, 0, L, 0.35, H, '#E9ECEC')
    for i in range(6):
        for j in range(3):
            b.fq(back, 0.3 + i * 0.95, 0.4 + j * 0.95, 1.1 + i * 0.95, 1.2 + j * 0.95, '#C3CACF', stroke='#8F989F', sw=0.4)
            b.fq(back, 0.38 + i * 0.95, 0.48 + j * 0.95, 1.02 + i * 0.95, 1.12 + j * 0.95, '#D6DBDD', op=0.7)
    b.fq(back, 5.45, 2.95, 5.75, 3.25, '#FFFFFF', stroke=INK, sw=0.4, raw=True)
    sidew = b.box(0, 0.35, 0, 0.15, D - 0.35, H, '#E2E6E6')
    for z in (2.2, 3.0): b.box(0.15, 0.4, z, 0.04, D - 0.6, 0.18, '#FFF7C9', sw=0.3)
    # open cutaway roof: only the frame and lighting troffers
    for (u, v, l, d) in ((0, 0, L, 0.12), (0, D - 0.12, L, 0.12), (0, 0, 0.12, D), (L - 0.12, 0, 0.12, D)):
        b.box(u, v, H, l, d, 0.15, '#C9CFD1', sw=0.5)
    for u in (1.2, 3.0, 4.8): b.box(u, 0.12, H + 0.02, 0.5, D - 0.24, 0.06, '#FFF7C9', sw=0.4)
    b.box(L - 1.4, -0.9, H - 0.3, 1.0, 0.9, 1.2, '#C3CACF')
    b.cyl(L - 0.9, -0.45, H + 0.9, 0.25, 0.9, '#AEB6BC')
    # overhead conveyor rail with parts on hooks, running out towards the oven
    b.box(-0.4, D * 0.55, 2.75, L + 1.6, 0.08, 0.1, '#5C656C', sw=0.4)
    for k, u in enumerate((0.6, 1.8, 3.0, 4.2, 5.4, 6.6)):
        b.ln([(u, D * 0.55 + 0.04, 2.75), (u, D * 0.55 + 0.04, 2.3)], '#2B2622', 0.8)
        col = parts[0] if u < 3.5 else parts[1]
        p = b.box(u - 0.3, D * 0.55 - 0.05, 1.5, 0.6, 0.12, 0.8, col, sw=0.4)
        b.fq(p, 0.1, 0.15, 0.5, 0.25, shade(col, 0.8), raw=True)
    b.box(L, 0, 0, 0.15, D, H, '#E2E6E6', front=True, side=True)
    hdr = b.box(0.15, D - 0.12, 2.9, L - 0.15, 0.12, H - 2.9, '#F6F8F8')
    b.fq(hdr, 0.3, 0.1, 2.2, 0.4, '#2E8C80', raw=True)
    b.ln([(0.3, D, 2.86), (L - 0.2, D, 2.86)], '#FFF7C9', 2.0)
    b.box(0.15, D - 0.12, 0, 0.12, 0.12, 2.9, '#C9CFD1', sw=0.4)
    rec = b.box(L + 0.3, 0.3, 0, 1.2, 1.4, 2.4, '#9AA3AA')
    b.fq(rec, 0.15, 1.2, 1.05, 2.1, '#87929A')
    b.cyl(L + 0.9, 1.0, 2.4, 0.22, 0.6, '#8F989F')
    gauge = b.box(L + 0.3, 1.7, 0.9, 0.5, 0.12, 0.6, '#D9DEE2')
    b.fq(gauge, 0.08, 0.1, 0.42, 0.5, '#2E3338', raw=True)
    b.fq(gauge, 0.12, 0.25, 0.38, 0.4, '#4CB050', raw=True)
    return b.item()


def cure_oven(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D, H = 6.0, 3.0, 3.1
    o = b.box(0, 0, 0, L, D, H, '#C3C9CD')
    for k in range(1, 6): b.fq(o, k * 1.0, 0.05, k * 1.0 + 0.03, H - 0.05, '#A3ABB1')
    b.fq(o, 0.4, 0.2, 2.9, 2.7, '#AEB6BC', stroke=INK, sw=0.6)
    b.fq(o, 3.1, 0.2, 5.6, 2.7, '#AEB6BC', stroke=INK, sw=0.6)
    for u in (2.6, 3.4): b.fq(o, u, 1.2, u + 0.1, 1.6, '#5C656C', raw=True)
    b.fq(o, 1.1, 2.0, 2.1, 2.35, '#E07A2E', raw=True)
    burn = b.box(1.0, 0.4, H, 1.4, 1.2, 0.8, '#9AA3AA')
    b.cyl(4.6, 1.0, H, 0.22, 1.6, '#8F989F')
    ctl = b.box(L + 0.1, D - 0.9, 0.6, 0.15, 0.6, 0.9, '#D9DEE2')
    screen(b, ctl, 0.06, 0.4, 0.54, 0.75, side=True)
    return b.item()


def assembly_bench(ox, oy, front='y', work='gearbox'):
    b = B(ox, oy, front)
    L, D = 2.0, 0.9
    for u in (0.05, L - 0.12):
        for v in (0.05, D - 0.12):
            b.box(u, v, 0, 0.07, 0.07, 0.88, '#5C656C', sw=0.4)
    b.box(0.08, 0.08, 0.15, L - 0.16, D - 0.16, 0.04, '#7E878E', sw=0.4)
    for i in range(4):
        b.box(0.2 + i * 0.45, 0.2, 0.19, 0.35, 0.4, 0.18, ['#2C6FB0', '#D9412E', '#F2C21B', '#2C6FB0'][i], sw=0.3)
    top = b.box(0, 0, 0.88, L, D, 0.06, '#C9A06B')
    peg = b.box(0, 0, 0.94, L, 0.05, 1.05, '#8F989F')
    for i in range(7):
        for j in range(3):
            if (i + j) % 2 == 0:
                b.fq(peg, 0.15 + i * 0.26, 0.2 + j * 0.3, 0.27 + i * 0.26, 0.32 + j * 0.3, ['#D9412E', '#2C6FB0', '#F2C21B', '#3A3F44'][(i + j) % 4], raw=True)
    b.box(0, 0, 2.0, L, 0.35, 0.05, '#7E878E', sw=0.4)
    b.box(0.3, 0.0, 1.9, 0.05, 0.5, 0.05, '#5C656C', sw=0.3)
    b.ln([(0.9, 0.2, 2.0), (1.1, 0.3, 1.55)], '#5C656C', 1.2)
    if work == 'gearbox':
        g = b.box(0.6, 0.35, 0.94, 0.7, 0.45, 0.35, '#6E8F78')
        b.cyl(1.45, 0.55, 0.94, 0.13, 0.3, '#9AA3AA')
    elif work == 'panel':
        b.box(0.5, 0.3, 0.94, 1.0, 0.5, 0.08, '#D9DEE2')
    else:
        b.box(0.6, 0.35, 0.94, 0.5, 0.4, 0.25, '#C79A63')
    return b.item()


def flow_rack(ox, oy, front='y', L=2.4, D=1.2):
    b = B(ox, oy, front)
    for u in (0, L - 0.08):
        for v in (0, D - 0.08):
            b.box(u, v, 0, 0.08, 0.08, 2.0, '#3E6FA8', sw=0.4)
    cols = ['#2C6FB0', '#D9412E', '#F2C21B', '#4CB050', '#3A3F44']
    for lvl, z in enumerate((0.25, 0.75, 1.25, 1.7)):
        b.box(0, 0, z, L, D, 0.04, '#9AA3AA', sw=0.3)
        for i in range(5):
            b.box(0.08 + i * 0.46, 0.15 + (lvl % 2) * 0.05, z + 0.04, 0.4, D - 0.3, 0.22, cols[(i + lvl) % 5], sw=0.3)
    return b.item()


def assembly_bay(ox, oy, front='y', progress=0.7):
    b = B(ox, oy, front)
    L, D = 4.5, 3.5
    b.floorq(0, 0, L, D, '#E2DDCF', stroke=YEL, sw=1.6)
    skid = b.box(0.6, 0.7, 0, 3.2, 2.0, 0.18, '#3E6FA8')
    b.box(0.7, 0.8, 0.18, 0.2, 1.8, 0.12, '#355E8F', sw=0.4)
    b.box(3.5, 0.8, 0.18, 0.2, 1.8, 0.12, '#355E8F', sw=0.4)
    b.cyl(1.4, 1.7, 0.3, 0.32, 0.75, '#2E7A6B')
    b.box(1.1, 1.4, 0.3, 0.65, 0.6, 0.35, '#2E3338', sw=0.4)
    b.cyl(2.7, 1.6, 0.3, 0.42, 0.6, '#C8402E')
    if progress > 0.5:
        b.box(2.2, 0.95, 0.3, 1.2, 0.35, 0.75, '#D9DEE2')
        b.ln([(1.6, 1.7, 0.9), (2.4, 1.6, 0.9), (2.4, 1.2, 0.7)], '#5C656C', 3)
    if progress > 0.8:
        fr = b.box(0.65, 0.75, 1.05, 3.1, 0.08, 0.08, '#5C656C', sw=0.4)
        b.box(0.65, 0.75, 0.3, 0.08, 0.08, 0.75, '#5C656C', sw=0.4)
    # jib crane
    b.cyl(0.25, 0.25, 0, 0.12, 3.6, '#E8B923')
    b.box(0.2, 0.2, 3.45, 3.0, 0.12, 0.18, '#E8B923')
    b.box(2.3, 0.15, 3.25, 0.3, 0.25, 0.2, '#5C656C')
    b.ln([(2.45, 0.27, 3.25), (2.45, 0.27, 1.4)], '#2B2622', 1)
    b.ln([(2.45, 0.27, 1.4), (2.45, 0.27, 1.25)], '#E8B923', 4)
    cart = b.box(L - 0.9, D - 0.7, 0, 0.8, 0.55, 0.85, '#7E878E')
    b.box(L - 0.85, D - 0.65, 0.85, 0.3, 0.3, 0.2, '#C79A63', sw=0.4)
    b.box(L - 1.3, 0.2, 0, 1.0, 0.6, 0.22, YEL)
    return b.item()


def esd_bench(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D = 1.8, 0.8
    for u in (0.05, L - 0.11):
        b.box(u, 0.05, 0, 0.06, D - 0.1, 0.75, '#9AA3AA', sw=0.4)
    b.box(0, 0, 0.75, L, D, 0.05, '#3E7BB8')
    b.box(0.05, 0.05, 0.8, L - 0.1, D - 0.1, 0.01, '#4E8FCF', sw=0.3)
    sh = b.box(0, 0, 1.1, L, 0.3, 0.04, '#9AA3AA', sw=0.4)
    for i in range(6): b.box(0.08 + i * 0.28, 0.02, 1.14, 0.22, 0.25, 0.12, ['#2C6FB0', '#D9412E', '#F2C21B'][i % 3], sw=0.3)
    mon = b.box(1.05, 0.08, 0.8, 0.55, 0.06, 0.38, '#2A2E33')
    b.fq(mon, 0.04, 0.05, 0.51, 0.34, '#69B6D6', raw=True)
    b.box(0.35, 0.3, 0.81, 0.45, 0.3, 0.02, '#2E7A4E', sw=0.3)
    b.ln([(0.2, 0.15, 0.81), (0.25, 0.25, 1.3), (0.55, 0.45, 1.25)], '#5C656C', 1.4)
    b.ell(0.55, 0.45, 1.22, 0.07, '#E9EDF0', stroke=INK)
    return b.item()


def test_stand(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D = 4.0, 2.5
    b.floorq(0, 0, L, D, '#D5D9D6', stroke=YEL, sw=1.4)
    b.box(0.3, 0.4, 0, 2.6, 1.4, 0.35, '#5C656C')
    b.cyl(1.0, 1.1, 0.35, 0.35, 0.55, '#2E7A6B')
    b.box(1.5, 0.8, 0.35, 1.2, 0.6, 0.5, '#3E6FA8')
    b.ln([(2.1, 1.1, 0.85), (2.4, 1.1, 1.3), (3.4, 0.6, 1.3)], '#2B2622', 2)
    con = b.box(3.1, 0.2, 0, 0.8, 0.7, 1.15, '#D9DEE2')
    screen(b, con, 0.08, 0.7, 0.72, 1.08)
    for u in (0.0, 1.0, 2.0, 3.0):
        b.box(u, D - 0.06, 0, 0.05, 0.05, 1.0, YEL, sw=0.3)
    b.box(0, D - 0.06, 0.95, 3.05, 0.05, 0.05, YEL, sw=0.3)
    b.box(0, D - 0.06, 0.5, 3.05, 0.04, 0.04, YEL, sw=0.3)
    return b.item()


def cmm(ox, oy, front='y'):
    b = B(ox, oy, front)
    L, D = 2.6, 1.6
    b.box(0.1, 0.1, 0, L - 0.2, D - 0.2, 0.55, '#4A525A')
    g = b.box(0, 0, 0.55, L, D, 0.3, '#5E666C')
    for i in range(10):
        b.tq(g, 0.1 + (i * 0.37) % 2.3, 0.15 + (i * 0.53) % 1.3, 0.16 + (i * 0.37) % 2.3, 0.2 + (i * 0.53) % 1.3, '#7B848A')
    b.box(0.6, 0.0, 0.85, 0.14, 0.14, 1.3, '#D9DEE2')
    b.box(0.6, D - 0.14, 0.85, 0.14, 0.14, 1.3, '#D9DEE2')
    b.box(0.55, 0, 2.15, 0.24, D, 0.18, '#D9DEE2')
    b.box(0.58, 0.65, 1.2, 0.2, 0.2, 1.0, '#B8C1C7')
    b.ln([(0.68, 0.75, 1.2), (0.68, 0.75, 1.0)], '#2B2622', 1.5)
    b.raw(f'<circle cx="{b.p(0.68, 0.75, 0.98)[0]:.1f}" cy="{b.p(0.68, 0.75, 0.98)[1]:.1f}" r="2.2" fill="#D9412E"/>')
    b.box(1.4, 0.4, 0.85, 0.7, 0.6, 0.25, '#9AA3AA')
    return b.item()


def surface_plate(ox, oy, front='y'):
    b = B(ox, oy, front)
    b.box(0.1, 0.1, 0, 1.4, 0.8, 0.75, '#5C656C')
    b.box(0, 0, 0.75, 1.6, 1.0, 0.18, '#4E565C')
    b.box(0.4, 0.4, 0.93, 0.1, 0.1, 0.5, '#B8C1C7', sw=0.4)
    b.box(0.35, 0.35, 0.93, 0.2, 0.2, 0.05, '#7E878E', sw=0.3)
    b.box(0.9, 0.3, 0.93, 0.35, 0.3, 0.12, '#9AA3AA', sw=0.3)
    return b.item()


# ----------------------------------------------------------------- storage
def pallet_load(b, u, v, z, kind, L=1.2, D=1.0):
    pal = b.box(u, v, z, L, D, 0.14, WOOD, sw=0.4)
    for k in range(3): b.fq(pal, 0.05 + k * 0.5, 0.0, 0.17 + k * 0.5, 0.14, '#8C6A3F', raw=True)
    z += 0.14
    if kind == 'boxes':
        for i in range(2):
            for j in range(2):
                b.box(u + 0.04 + i * 0.58, v + 0.04 + j * 0.47, z, 0.54, 0.43, 0.4, CARD, sw=0.4)
        for i in range(2):
            b.box(u + 0.04 + i * 0.58, v + 0.04, z + 0.4, 0.54, 0.9, 0.38, '#BE8F57', sw=0.4)
    elif kind == 'wrapped':
        bx = b.box(u + 0.03, v + 0.03, z, L - 0.06, D - 0.06, 1.0, '#D9C3A0', sw=0.4)
        b.fq(bx, 0.1, 0.1, L - 0.16, 0.9, '#FFFFFF', op=0.35)
        b.sq(bx, 0.1, 0.1, D - 0.16, 0.9, '#FFFFFF', op=0.25)
    elif kind == 'drums':
        for i in range(2):
            for j in range(2):
                b.cyl(u + 0.3 + i * 0.6, v + 0.27 + j * 0.47, z, 0.22, 0.85, '#2C6FB0' if (i + j) % 2 else '#3E7BB8', sw=0.4)
    elif kind == 'sheet':
        b.box(u - 0.05, v + 0.0, z, L + 0.1, D, 0.25, '#C9D0D4', sw=0.4)
        for k in range(4): b.fq((u - 0.05, v, z, L + 0.1, D, 0.25), 0, 0.05 + k * 0.05, L + 0.1, 0.07 + k * 0.05, '#AEB6BC', raw=True)
    elif kind == 'crate':
        c = b.box(u + 0.02, v + 0.02, z, L - 0.04, D - 0.04, 0.85, '#B88A55', sw=0.4)
        for k in range(3): b.fq(c, 0.05, 0.1 + k * 0.28, L - 0.09, 0.16 + k * 0.28, '#9C7140', raw=True)
        b.sq(c, 0.05, 0.1, D - 0.09, 0.16, '#9C7140', raw=True)
    elif kind == 'parts':
        b.box(u + 0.05, v + 0.05, z, L - 0.1, D - 0.1, 0.55, '#596370', sw=0.4)
        for i in range(3): b.box(u + 0.15 + i * 0.32, v + 0.2, z + 0.55, 0.25, 0.6, 0.12, '#9AA3AA', sw=0.3)
    elif kind == 'totes':
        for i in range(2):
            for j in range(2):
                for k in range(2):
                    b.box(u + 0.04 + i * 0.58, v + 0.04 + j * 0.47, z + k * 0.32, 0.54, 0.43, 0.3, ['#2C6FB0', '#D9412E'][(i + j + k) % 2], sw=0.3)


def rack_bay(ox, oy, front='x', loads=('boxes', 'wrapped', 'crate', 'boxes'), bay=2.7, depth=1.1, label='A'):
    """One bay of selective pallet racking, 4 levels, 2 pallets per level. u along run, v depth."""
    b = B(ox, oy, front)
    H = 6.0
    for u in (0, bay - 0.09):
        b.box(u, 0, 0, 0.09, 0.09, H, '#2F5D8F', sw=0.5)
    for k, z in enumerate((0.0, 1.55, 3.1, 4.65)):
        if k:
            b.box(0, 0, z - 0.14, bay, 0.07, 0.14, ORG, sw=0.4)
        kinds = loads[k % len(loads)]
        if kinds:
            for i in range(2):
                pallet_load(b, 0.15 + i * 1.25, 0.05, z, kinds if i == 0 else loads[(k + 1) % len(loads)], L=1.15, D=depth - 0.1)
        if k:
            bm = b.box(0, depth - 0.07, z - 0.14, bay, 0.07, 0.14, ORG, sw=0.4)
            for i in range(2):
                b.fq(bm, 0.45 + i * 1.25, 0.03, 0.7 + i * 1.25, 0.11, '#FFFFFF', raw=True)
    for u in (0, bay - 0.09):
        b.box(u, depth - 0.09, 0, 0.09, 0.09, H, '#2F5D8F', sw=0.5)
        for k in range(6):
            b.ln([(u + 0.045, 0.09, k * 1.0), (u + 0.045, depth - 0.09, k * 1.0 + 0.5)], '#2F5D8F', 1.0)
    return b.item()


def rack_end_guard(ox, oy, front='x', depth=1.1):
    b = B(ox, oy, front)
    g = b.box(-0.25, 0, 0, 0.15, depth, 0.4, YEL)
    hazard(b, g, 0, 0.05, depth, 0.35, side=True)
    return b.item()


def bin_shelving(ox, oy, front='y', L=1.0, D=0.5):
    b = B(ox, oy, front)
    for u in (0, L - 0.05):
        for v in (0, D - 0.05):
            b.box(u, v, 0, 0.05, 0.05, 2.0, '#8F989F', sw=0.3)
    for k in range(5):
        z = 0.1 + k * 0.45
        b.box(0, 0, z, L, D, 0.03, '#AEB6BC', sw=0.3)
        for i in range(3):
            b.box(0.05 + i * 0.32, 0.05, z + 0.03, 0.28, D - 0.1, 0.2, ['#2C6FB0', '#F2C21B', '#D9412E'][(i + k) % 3], sw=0.3)
    return b.item()


def tool_cabinet(ox, oy, front='y', col='#C8402E'):
    b = B(ox, oy, front)
    c = b.box(0, 0, 0.1, 1.2, 0.6, 1.0, col)
    for k in range(6): b.fq(c, 0.06, 0.08 + k * 0.15, 1.14, 0.2 + k * 0.15, shade(col, 0.88), stroke=INK, sw=0.3)
    b.box(0, 0, 1.1, 1.2, 0.6, 0.04, '#5C656C', sw=0.4)
    b.box(0.15, 0.1, 1.14, 0.4, 0.3, 0.15, '#3A3F44', sw=0.3)
    for u in (0.1, 1.0): b.wheel(u, 0.6, 0, 0.05)
    return b.item()


def workbench_vise(ox, oy, front='y', job='motor'):
    b = B(ox, oy, front)
    L, D = 2.4, 0.9
    for u in (0.05, L - 0.12):
        for v in (0.05, D - 0.12):
            b.box(u, v, 0, 0.07, 0.07, 0.86, '#5C656C', sw=0.4)
    b.box(0, 0, 0.86, L, D, 0.08, '#B88A55')
    b.box(0.1, 0.3, 0.94, 0.3, 0.3, 0.2, '#3E6FA8', sw=0.4)
    if job == 'motor':
        b.cyl(1.2, 0.45, 0.94, 0.2, 0.35, '#2E7A6B')
        b.box(1.45, 0.3, 0.94, 0.4, 0.3, 0.25, '#596370', sw=0.4)
    peg = b.box(0, 0, 0.94, L, 0.04, 1.0, '#9AA3AA')
    for i in range(8):
        b.fq(peg, 0.15 + i * 0.28, 0.4, 0.25 + i * 0.28, 0.75, ['#D9412E', '#3A3F44', '#2C6FB0'][i % 3], raw=True)
    return b.item()


def pedestal_drill(ox, oy, front='y'):
    b = B(ox, oy, front)
    b.box(0, 0, 0, 0.6, 0.5, 0.06, '#5F7F6A')
    b.cyl(0.3, 0.12, 0.06, 0.05, 1.6, '#9AA3AA')
    b.box(0.1, 0.15, 0.8, 0.4, 0.3, 0.04, '#6E8F78', sw=0.4)
    b.box(0.1, 0.0, 1.35, 0.45, 0.45, 0.35, '#6E8F78')
    b.ln([(0.3, 0.35, 1.35), (0.3, 0.35, 1.15)], '#5C656C', 1.6)
    return b.item()


def parts_washer(ox, oy, front='y'):
    b = B(ox, oy, front)
    w = b.box(0, 0, 0, 1.2, 0.8, 0.9, '#D04A35')
    b.box(0, 0, 0.9, 1.2, 0.15, 0.6, '#B8402E')
    b.fq(w, 0.1, 0.1, 1.1, 0.6, '#B8402E')
    return b.item()


# ----------------------------------------------------------------- vehicles
def forklift(ox, oy, front='y', lift=0.15, load='boxes', driver=None):
    """Counterbalance forklift. Facing +x (front='y') or +y (front='x'). u travel axis, forks at u>2.05."""
    b = B(ox, oy, front)
    W = 1.15
    b.ell(1.5, W / 2, 0, 1.3, '#000000', op=0.12)
    b.ell(4.4, W / 2, 0, 0.35, '#4A90E2', op=0.35)
    cw = b.box(0, 0.02, 0.15, 0.55, W - 0.04, 0.95, '#3A3F44')
    b.fq(cw, 0.05, 0.6, 0.5, 0.75, YEL)
    ch = b.box(0.5, 0, 0.15, 1.55, W, 0.65, '#F2B51B')
    b.fq(ch, 0.1, 0.1, 1.45, 0.25, '#2B2622', raw=True)
    b.box(0.55, 0.1, 0.8, 0.9, W - 0.2, 0.08, '#2B2622', sw=0.4)
    for u, r in ((0.4, 0.26), (1.75, 0.3)):
        b.wheel(u, W, 0.0, r)
    b.box(0.65, 0.3, 0.88, 0.5, 0.55, 0.12, '#2B2622', sw=0.4)
    b.box(0.6, 0.3, 1.0, 0.12, 0.55, 0.55, '#2B2622', sw=0.4)
    for (u, v) in ((0.55, 0.05), (0.55, W - 0.1), (1.65, 0.05), (1.65, W - 0.1)):
        b.box(u, v, 0.8, 0.06, 0.06, 1.35, '#3A3F44', sw=0.4)
    roof = b.box(0.5, 0.0, 2.15, 1.25, W, 0.05, '#3A3F44', sw=0.5)
    for k in range(4): b.tq(roof, 0.15 + k * 0.28, 0.05, 0.2 + k * 0.28, W - 0.05, '#5C656C')
    b.cyl(0.55, 0.15, 2.2, 0.07, 0.08, '#F28C28')
    b.ln([(1.55, 0.35, 1.0), (1.4, 0.55, 1.35)], '#2B2622', 2)
    b.ell(1.4, 0.55, 1.35, 0.12, '#2B2622', stroke=INK)
    if driver: b.raw(driver(b.p(0.85, W * 0.55, 0.95)))
    mh = 2.2 + max(0.0, lift - 1.5)
    for v in (0.12, W - 0.22):
        b.box(2.05, v, 0.1, 0.1, 0.1, mh, '#3A3F44', sw=0.5)
    b.box(2.05, 0.12, mh, 0.1, W - 0.24, 0.08, '#3A3F44', sw=0.4)
    for k in range(3): b.ln([(2.1, 0.17, 0.3 + k * 0.7), (2.1, W - 0.17, 0.3 + k * 0.7)], '#5C656C', 0.8)
    car = b.box(2.15, 0.1, lift, 0.06, W - 0.2, 0.75, '#3A3F44', sw=0.4)
    for v in (0.25, W - 0.37):
        b.box(2.21, v, lift, 1.15, 0.12, 0.05, '#4A525A', sw=0.4)
    if load:
        pallet_load(b, 2.25, 0.08, lift + 0.05, load, L=1.15, D=W - 0.16)
    return b.item()


def reach_truck(ox, oy, front='y', lift=4.5, load='wrapped', driver=None):
    b = B(ox, oy, front)
    W = 1.2
    b.ell(1.2, W / 2, 0, 1.1, '#000000', op=0.12)
    body = b.box(0, 0, 0.1, 1.3, W, 1.25, '#2C6FB0')
    b.fq(body, 0.1, 0.8, 1.2, 1.15, '#E9EDF0')
    b.box(0.05, 0.05, 1.35, 0.9, W - 0.1, 0.06, '#3A3F44', sw=0.4)
    for (u, v) in ((0.1, 0.05), (0.85, 0.05), (0.1, W - 0.1), (0.85, W - 0.1)):
        b.box(u, v, 1.35, 0.05, 0.05, 0.85, '#3A3F44', sw=0.3)
    b.box(0.05, 0.0, 2.2, 1.0, W, 0.05, '#3A3F44', sw=0.4)
    if driver: b.raw(driver(b.p(0.55, W * 0.55, 0.3)))
    for v in (0.0, W - 0.15):
        b.box(1.3, v, 0.0, 1.3, 0.15, 0.15, '#2C6FB0', sw=0.4)
        b.wheel(2.4, v + 0.15, 0, 0.1)
    mh = 2.4 + max(0.0, lift - 1.8)
    for v in (0.15, W - 0.25):
        b.box(1.45, v, 0.15, 0.1, 0.1, mh, '#3A3F44', sw=0.5)
        b.box(1.6, v + 0.02, 0.15, 0.06, 0.06, mh - 0.2, '#5C656C', sw=0.3)
    b.box(1.45, 0.15, mh + 0.15, 0.1, W - 0.3, 0.08, '#3A3F44', sw=0.4)
    b.box(1.75, 0.1, lift, 0.06, W - 0.2, 0.75, '#3A3F44', sw=0.4)
    for v in (0.25, W - 0.37):
        b.box(1.81, v, lift, 1.1, 0.12, 0.05, '#4A525A', sw=0.4)
    if load: pallet_load(b, 1.85, 0.08, lift + 0.05, load, L=1.1, D=W - 0.16)
    b.cyl(0.15, 0.15, 2.25, 0.06, 0.07, '#F28C28')
    return b.item()


def pallet_jack(ox, oy, front='y', load='boxes'):
    b = B(ox, oy, front)
    for v in (0.15, 0.6):
        b.box(0.25, v, 0.02, 1.15, 0.16, 0.07, '#C8402E', sw=0.4)
    b.box(0, 0.12, 0.02, 0.3, 0.7, 0.3, '#C8402E')
    b.wheel(0.1, 0.82, 0, 0.09)
    if load: pallet_load(b, 0.3, 0.0, 0.09, load, L=1.15, D=0.95)
    b.ln([(0.12, 0.47, 0.3), (-0.45, 0.47, 1.05)], '#2B2622', 3)
    b.ln([(-0.55, 0.32, 1.1), (-0.45, 0.62, 1.05)], '#2B2622', 4)
    return b.item()


def pallet_truck(ox, oy, front='y', load='wrapped'):
    b = B(ox, oy, front)
    head = b.box(0, 0.05, 0, 0.55, 0.75, 0.95, '#F2B51B')
    b.fq(head, 0.05, 0.6, 0.5, 0.85, '#2B2622', raw=True)
    for v in (0.15, 0.6):
        b.box(0.55, v, 0.02, 1.15, 0.16, 0.08, '#3A3F44', sw=0.4)
    if load: pallet_load(b, 0.6, 0.0, 0.1, load, L=1.15, D=0.95)
    b.ln([(0.1, 0.42, 0.95), (-0.45, 0.42, 1.15)], '#2B2622', 3.5)
    b.ln([(-0.5, 0.25, 1.18), (-0.5, 0.6, 1.18)], '#2B2622', 4)
    return b.item()


def scissor_lift(ox, oy, front='y', h=4.2, person=None):
    b = B(ox, oy, front)
    L, D = 2.3, 1.2
    base = b.box(0, 0, 0.12, L, D, 0.35, '#2C6FB0')
    hazard(b, base, 0, 0.05, L, 0.3)
    for u in (0.35, 1.95): b.wheel(u, D, 0, 0.12)
    n = 4
    for k in range(n):
        z0 = 0.47 + k * (h - 0.47) / n; z1 = 0.47 + (k + 1) * (h - 0.47) / n
        for v in (0.05, D - 0.05):
            b.ln([(0.2, v, z0), (L - 0.2, v, z1)], '#3A3F44', 2.4)
            b.ln([(L - 0.2, v, z0), (0.2, v, z1)], '#3A3F44', 2.4)
    if person: b.raw(person(b.p(1.2, 0.6, h + 0.1)))
    plat = b.box(0, 0, h, L, D, 0.12, '#2C6FB0')
    for (u, v) in ((0, 0), (L - 0.05, 0), (0, D - 0.05), (L - 0.05, D - 0.05)):
        b.box(u, v, h + 0.12, 0.05, 0.05, 1.0, YEL, sw=0.3)
    b.box(0, D - 0.05, h + 1.07, L, 0.05, 0.05, YEL, sw=0.3)
    b.box(L - 0.05, 0, h + 1.07, 0.05, D, 0.05, YEL, sw=0.3)
    b.box(0, D - 0.05, h + 0.6, L, 0.04, 0.04, YEL, sw=0.3)
    return b.item()


def trailer(ox, oy, front='y', stripe='#2E8C80', name=None):
    """Curtain-side trailer 13.6 x 2.55 x 4.0, rear doors at u=0 (towards the dock)."""
    b = B(ox, oy, front)
    L, D = 13.6, 2.55
    b.box(0.3, 0.2, 0.95, L - 0.5, D - 0.4, 0.3, '#3A3F44')
    for u in (1.4, 2.75, 4.1):
        b.wheel(u, D - 0.15, 0, 0.5)
    b.box(1.5, D - 0.1, 0.55, 6.0, 0.05, 0.08, '#9AA3AA', sw=0.4)
    t = b.box(0, 0, 1.25, L, D, 2.75, '#E7EAEC')
    for k in range(1, 14): b.fq(t, k * 0.97, 0.05, k * 0.97 + 0.02, 2.7, '#C3CACF')
    b.fq(t, 0, 2.15, L, 2.55, stripe)
    b.fq(t, 0.4, 0.3, 4.0, 1.6, shade(stripe, 1.4))
    b.box(L - 1.0, 0.6, 0.85, 0.7, 1.3, 0.12, '#5C656C', sw=0.4)
    for v in (0.4, D - 0.5): b.box(L - 2.2, v, 0, 0.12, 0.12, 0.95, '#5C656C', sw=0.4)
    return b.item()


def tractor(ox, oy, front='y', col='#2E8C80'):
    b = B(ox, oy, front)
    L, D = 6.0, 2.5
    b.box(0, 0.25, 0.6, L - 0.2, D - 0.5, 0.45, '#2E3338')
    for u in (0.6, 1.9, 4.9): b.wheel(u, D - 0.1, 0, 0.5)
    b.box(0.1, 0.35, 1.05, 1.6, D - 0.7, 0.12, '#5C656C')
    b.cyl(0.9, 1.25, 1.17, 0.45, 0.06, '#3A3F44')
    cab = b.box(3.5, 0, 0.75, 2.4, D, 2.9, col)
    b.sq(cab, 0.15, 1.7, D - 0.15, 2.7, '#2A3A44', stroke=INK, raw=True)
    b.sq(cab, 0.25, 1.8, D - 0.25, 2.6, '#7FB5C9', op=0.9, raw=True)
    b.sq(cab, 0.3, 0.2, D - 0.3, 1.2, '#2E3338', raw=True)
    for k in range(5): b.sq(cab, 0.4, 0.3 + k * 0.17, D - 0.4, 0.36 + k * 0.17, '#5C656C', raw=True)
    b.fq(cab, 0.4, 1.7, 1.6, 2.6, '#7FB5C9', stroke=INK, raw=True)
    b.box(3.6, 0.25, 3.65, 2.0, D - 0.5, 0.45, shade(col, 0.85))
    b.box(3.1, 1.6, 0.9, 0.5, 0.6, 0.55, '#B8C1C7')
    return b.item()


def dock_leveller(ox, oy, front='x', W=3.0):
    b = B(ox, oy, front)
    p = b.floorq(0, 0, W, 2.0, '#6B757E', stroke=INK, sw=0.6)
    b.floorq(0, 1.8, W, 2.0, YEL)
    for k in range(6): b.floorq(k * W / 6, 1.8, k * W / 6 + W / 12, 2.0, '#2B2622')
    return b.item()


def dock_shelter(ox, oy, front='x', W=3.4):
    b = B(ox, oy, front)
    for u in (0, W - 0.35):
        b.box(u, 0, 0, 0.35, 0.6, 4.2, '#2B2E33')
    b.box(0, 0, 3.8, W, 0.6, 0.45, '#2B2E33')
    for u in (-0.3, W + 0.1):
        b.cyl(u, 0.4, 0, 0.1, 1.0, YEL, sw=0.4)
    return b.item()


# ----------------------------------------------------------------- crane
def crane(x0, x1, y0, y1, bx, ty, hook_z, load=True):
    """Overhead travelling crane in a bay: runways along x at y0,y1; bridge at x=bx; trolley at y=ty."""
    items = []
    zr = 7.0
    for y in (y0, y1):
        ghost = y == y1
        for x in range(int(x0), int(x1) + 1, 6):
            b = B(x - 0.18, y - 0.18, 'y')
            c = b.box(0, 0, 0, 0.36, 0.36, zr, '#5C6670', sw=0.6)
            b.box(-0.1, -0.1, 0, 0.56, 0.56, 0.12, '#4A525A', sw=0.4)
            b.box(0.0, 0.0, zr - 0.6, 0.36, 0.36, 0.08, '#4A525A', sw=0.4)
            it = b.item()
            if ghost: it.svg = f'<g opacity="0.42">{it.svg}</g>'
            items.append(it)
        b = B(x0, y - 0.2, 'y')
        r = b.box(0, 0, zr, x1 - x0, 0.4, 0.55, '#5C6670', sw=0.6)
        b.box(0, 0.1, zr + 0.55, x1 - x0, 0.2, 0.06, '#8F989F', sw=0.3)
        it = b.item(key=(x0 + x1) / 2 + y - 50)
        if ghost: it.svg = f'<g opacity="0.55">{it.svg}</g>'
        items.append(it)
    b = B(bx - 0.45, y0 - 0.1, 'y', z0=zr + 0.55)
    span = (y1 - y0) + 0.2
    g = b.box(0.15, 0, 0, 0.6, span, 0.75, '#E8B923')
    hazard(b, g, 0.5, 0.05, span - 0.5, 0.2, side=True, n=40)
    for y in (0, span - 0.6):
        b.box(0, y, -0.1, 0.9, 0.6, 0.45, '#D9A520')
    b.box(0.15, 0.4, 0.75, 0.6, span - 0.8, 0.04, '#9AA3AA', sw=0.3)
    tv = ty - y0 + 0.1
    tr = b.box(-0.05, tv - 0.6, 0.75, 1.0, 1.2, 0.55, '#D9A520')
    b.box(0.1, tv - 0.4, 0.2, 0.7, 0.8, 0.55, '#5C656C')
    b.cyl(0.45, tv, 0.05, 0.25, 0.15, '#3A3F44')
    hz = hook_z - (zr + 0.55)
    b.ln([(0.45, tv, 0.2), (0.45, tv, hz + 0.45)], '#2B2622', 1.2)
    b.ln([(0.52, tv, 0.2), (0.52, tv, hz + 0.45)], '#2B2622', 1.2)
    hk = b.box(0.3, tv - 0.15, hz + 0.1, 0.3, 0.3, 0.4, '#E8B923')
    b.ln([(0.45, tv, hz + 0.1), (0.45, tv, hz - 0.05), (0.38, tv, hz - 0.1)], '#2B2622', 2.2)
    items.append(b.item(key=bx + (y0 + y1) / 2 + 100))
    if load:
        lb = B(bx - 1.5, ty - 0.8, 'y', z0=hook_z - 1.9)
        for (u, v) in ((0, 0), (0, 1.5), (2.9, 0), (2.9, 1.5)):
            lb.box(u, v, 0, 0.12, 0.12, 0.9, '#6E777E', sw=0.4)
        lb.box(0, 0, 0.9, 3.0, 0.12, 0.12, '#6E777E', sw=0.4)
        lb.box(0, 1.5, 0.9, 3.0, 0.12, 0.12, '#6E777E', sw=0.4)
        lb.box(0, 0, 0.9, 0.12, 1.6, 0.12, '#6E777E', sw=0.4)
        lb.box(2.9, 0, 0.9, 0.12, 1.6, 0.12, '#6E777E', sw=0.4)
        lb.box(0, 0, 0.0, 3.0, 0.12, 0.12, '#6E777E', sw=0.4)
        lb.box(0, 1.5, 0.0, 3.0, 0.12, 0.12, '#6E777E', sw=0.4)
        hook = (1.5, 0.8, 1.85)
        for (u, v) in ((0.06, 0.06), (0.06, 1.56), (2.96, 0.06), (2.96, 1.56)):
            lb.ln([hook, (u, v, 1.02)], '#C8402E', 1.4)
        items.append(lb.item(key=bx + ty + 99))
    return items
