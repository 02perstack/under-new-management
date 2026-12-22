"""Real-scale models (metres) for everything on the floor that is not a production machine:
handling vehicles in two headings, trucks, docks, storage, packing, site items, the overhead and
jib cranes, room furniture kits and room floor finishes.

Vehicles use local u along the direction of travel (0 = rear, L = nose/forks) and v across.
FB(flip=True) reverses u so the same model is seen heading away from the viewer; together with a
horizontal mirror in game that covers all four headings.
"""
import engine as E
from engine import B, shade, INK
import models as M
import people as H

YEL, ORG, RED, BLUE, DARK, GRAPH, STEEL = M.YEL, M.ORG, M.RED, M.BLUE, M.DARK, M.GRAPH, M.STEEL
WOOD, CARD = M.WOOD, M.CARD


class FB(B):
    """Builder whose primitives are kept as separate items so a reversed (flipped) model can be
    depth-sorted. Unflipped models draw in call order, exactly like B."""

    def __init__(self, ox, oy, R=0.0, flip=False, front='y', z0=0.0):
        super().__init__(ox, oy, front, z0)
        self.R, self.flip = R, flip
        self.parts = []          # [bbox(6), svg list, owner tuple]

    def _u(self, u):
        return self.R - u if self.flip else u

    def pp(self, u, v, z):
        return B.p(self, self._u(u), v, z)

    def _open(self, owner=None):
        self.out = []
        self.bb = [1e9, -1e9, 1e9, -1e9, 1e9, -1e9]
        self.parts.append([self.bb, self.out, owner])

    def _attach(self, owner):
        for part in reversed(self.parts):
            if part[2] is owner:
                self.out = part[1]; return
        self._open()

    def box(self, u, v, z, L, D, H, col, **kw):
        t = (u, v, z, L, D, H)
        self._open(t)
        B.box(self, self.R - u - L if self.flip else u, v, z, L, D, H, col, **kw)
        return t

    def _real(self, b):
        u, v, z, L, D, H = b
        return (self.R - u - L, v, z, L, D, H) if self.flip else b

    def fq(self, b, u0, z0, u1, z1, col, **kw):
        self._attach(b)
        if self.flip: u0, u1 = b[3] - u1, b[3] - u0
        B.fq(self, self._real(b), u0, z0, u1, z1, col, **kw)

    def sq(self, b, v0, z0, v1, z1, col, **kw):
        if self.flip: return            # nose face is hidden when heading away
        self._attach(b)
        B.sq(self, b, v0, z0, v1, z1, col, **kw)

    def rq(self, b, v0, z0, v1, z1, col, **kw):
        """Rear face (u = u0): only visible when the model is flipped."""
        if not self.flip: return
        self._attach(b)
        B.sq(self, self._real(b), v0, z0, v1, z1, col, **kw)

    def tq(self, b, u0, v0, u1, v1, col, **kw):
        self._attach(b)
        if self.flip: u0, u1 = b[3] - u1, b[3] - u0
        B.tq(self, self._real(b), u0, v0, u1, v1, col, **kw)

    def ln(self, pts, *a, **kw):
        self._open()
        pts = [(self._u(u), v, z) for (u, v, z) in pts]
        for (u, v, z) in pts:
            B.ext(self, u, v, z, u, v, z)
        B.ln(self, pts, *a, **kw)

    def floorq(self, u0, v0, u1, v1, col, **kw):
        self._open()
        if self.flip: u0, u1 = self.R - u1, self.R - u0
        B.floorq(self, u0, v0, u1, v1, col, **kw)

    def cyl(self, u, v, z, r, H, col, **kw):
        self._open(); B.cyl(self, self._u(u), v, z, r, H, col, **kw)

    def ell(self, u, v, z, r, col, **kw):
        self._open(); B.ell(self, self._u(u), v, z, r, col, **kw)

    def wheel(self, u, v, z, r, onside=False):
        self._open(); B.ext(self, self._u(u) - r, v, z, self._u(u) + r, v, z + 2 * r); B.wheel(self, self._u(u), v, z, r, onside)

    def person(self, u, v, z, **kw):
        """Crew figure standing (or seated) at a model point."""
        self._open()
        uu = self._u(u)
        B.ext(self, uu - 0.25, v - 0.25, z, uu + 0.25, v + 0.25, z + 2.3)  # drawn large, helmet included
        x, y = B.p(self, uu, v, z)
        face = 'back' if self.flip else 'front'
        self.out.append(f'<g transform="translate({x:.1f},{y:.1f})">{H.sprite(scale=E.V / 24.0, face=face, **kw)}</g>')

    def raw(self, s):
        self._open(); self.out.append(s)

    def items(self):
        its = []
        for bb, out, _ in self.parts:
            if not out or bb[0] > bb[1]: continue
            its.append(E.Item(bb[0], bb[1], bb[2], bb[3], bb[4], bb[5], ''.join(out)))
        if self.flip:
            return E.sort_items(its)
        return its


def pallet(b, u, v, z, kind, L=1.2, D=1.0):
    """Pallet load in a flip-aware builder (pallet_load only uses box/fq/sq/cyl)."""
    M.pallet_load(b, u, v, z, kind, L, D)


# ===================================================================== vehicles
# Each vehicle function: fn(b, loaded) for the body; lifting vehicles also have a carriage fn(b, loaded).
# Sizes (L along travel incl. forks/handle, W across, H height) are listed in VEHICLES below.

def hand_cart(b, loaded):
    L, W = 1.15, 0.62
    b.ell(L / 2, W / 2, 0, 0.55, '#000000', op=0.12)
    deck = b.box(0.2, 0.02, 0.16, 0.92, W - 0.04, 0.05, '#5C656C', sw=0.5)
    for u in (0.3, 1.0):
        b.wheel(u, W - 0.02, 0, 0.08)
    b.box(0.15, 0.02, 0.16, 0.05, W - 0.04, 0.95, '#3A3F44', sw=0.4)
    b.box(0.15, 0.02, 1.05, 0.05, W - 0.04, 0.05, '#C8402E', sw=0.4)
    if loaded:
        for i, c in enumerate((CARD, '#BE8F57')):
            bx = b.box(0.26 + i * 0.44, 0.08, 0.21, 0.4, W - 0.16, 0.32, c, sw=0.4)
            b.fq(bx, 0.15, 0.0, 0.25, 0.32, '#E9DCC0', raw=True)
        b.box(0.32, 0.12, 0.53, 0.6, W - 0.24, 0.24, CARD, sw=0.4)


def pallet_jack(b, loaded):
    # model from models.pallet_jack, origin moved so the handle starts at u=0
    o = 0.6
    b.ell(1.0, 0.47, 0, 0.8, '#000000', op=0.12)
    b.box(o + 0.0, 0.12, 0.02, 0.3, 0.7, 0.3, '#C8402E')
    b.wheel(o + 0.1, 0.82, 0, 0.09)
    for v in (0.15, 0.6):
        b.box(o + 0.25, v, 0.02, 1.15, 0.16, 0.07, '#C8402E', sw=0.4)
    for v in (0.15, 0.6):
        b.wheel(o + 1.3, v + 0.16, 0, 0.04)
    if loaded: pallet(b, o + 0.3, 0.0, 0.09, 'boxes', L=1.15, D=0.95)
    b.ln([(o + 0.12, 0.47, 0.3), (o - 0.45, 0.47, 1.05)], '#2B2622', 3)
    b.ln([(o - 0.55, 0.32, 1.1), (o - 0.45, 0.62, 1.05)], '#2B2622', 4)


def pallet_truck(b, loaded):
    o = 0.55
    b.ell(1.2, 0.47, 0, 0.9, '#000000', op=0.12)
    head = b.box(o, 0.05, 0, 0.55, 0.85, 0.95, '#F2B51B')
    b.fq(head, 0.05, 0.6, 0.5, 0.85, '#2B2622', raw=True)
    b.fq(head, 0.1, 0.15, 0.45, 0.3, '#3A3F44', raw=True)
    b.rq(head, 0.15, 0.55, 0.7, 0.85, '#2B2622', raw=True)
    b.tq(head, 0.08, 0.15, 0.3, 0.4, '#1F2A33')
    for v in (0.15, 0.6):
        b.box(o + 0.55, v, 0.02, 1.15, 0.16, 0.08, '#3A3F44', sw=0.4)
    if loaded: pallet(b, o + 0.6, 0.0, 0.1, 'wrapped', L=1.15, D=0.95)
    b.ln([(o + 0.1, 0.47, 0.95), (o - 0.45, 0.47, 1.15)], '#2B2622', 3.5)
    b.ln([(o - 0.5, 0.25, 1.18), (o - 0.5, 0.68, 1.18)], '#2B2622', 4)


def forklift_body(b, loaded):
    W = 1.15
    b.ell(1.6, W / 2, 0, 1.3, '#000000', op=0.12)
    cw = b.box(0, 0.02, 0.15, 0.55, W - 0.04, 0.95, '#3A3F44')
    b.fq(cw, 0.05, 0.6, 0.5, 0.75, YEL)
    b.rq(cw, 0.1, 0.55, W - 0.14, 0.75, YEL)
    b.rq(cw, 0.25, 0.25, 0.45, 0.4, '#D9412E', raw=True)
    b.rq(cw, W - 0.49, 0.25, W - 0.29, 0.4, '#D9412E', raw=True)
    ch = b.box(0.5, 0, 0.15, 1.55, W, 0.65, '#F2B51B')
    b.fq(ch, 0.1, 0.1, 1.45, 0.25, '#2B2622', raw=True)
    b.fq(ch, 0.5, 0.35, 0.9, 0.55, '#2B2622', raw=True)
    b.box(0.55, 0.1, 0.8, 0.9, W - 0.2, 0.08, '#2B2622', sw=0.4)
    for u, r in ((0.4, 0.26), (1.75, 0.3)):
        b.wheel(u, W, 0.0, r)
    b.box(0.65, 0.3, 0.88, 0.5, 0.55, 0.12, '#2B2622', sw=0.4)
    b.box(0.6, 0.3, 1.0, 0.12, 0.55, 0.55, '#2B2622', sw=0.4)
    for (u, v) in ((0.55, 0.05), (0.55, W - 0.1), (1.65, 0.05), (1.65, W - 0.1)):
        b.box(u, v, 0.8, 0.06, 0.06, 1.35, '#3A3F44', sw=0.4)
    b.ln([(1.55, 0.35, 1.0), (1.4, 0.55, 1.35)], '#2B2622', 2)
    roof = b.box(0.5, 0.0, 2.15, 1.25, W, 0.05, '#3A3F44', sw=0.5)
    for k in range(4): b.tq(roof, 0.15 + k * 0.28, 0.05, 0.2 + k * 0.28, W - 0.05, '#5C656C')
    b.cyl(0.55, 0.15, 2.2, 0.07, 0.08, '#F28C28')
    for v in (0.12, W - 0.22):
        b.box(2.05, v, 0.1, 0.1, 0.1, 2.2, '#3A3F44', sw=0.5)
    b.box(2.05, 0.12, 2.2, 0.1, W - 0.24, 0.08, '#3A3F44', sw=0.4)
    for k in range(3): b.ln([(2.1, 0.17, 0.3 + k * 0.7), (2.1, W - 0.17, 0.3 + k * 0.7)], '#5C656C', 0.8)
    b.ell(3.4 + 1.0, W / 2, 0, 0.3, '#4A90E2', op=0.3)


def forklift_carriage(b, loaded):
    W = 1.15
    for v in (0.2, W - 0.28):
        b.box(2.1, v, 0.6, 0.06, 0.08, 1.2, '#5C656C', sw=0.3)       # inner mast stage rides with the carriage
    b.box(2.15, 0.1, 0.1, 0.06, W - 0.2, 0.75, '#3A3F44', sw=0.4)
    for k in range(4): b.ln([(2.2, 0.15 + k * 0.28, 0.15), (2.2, 0.15 + k * 0.28, 0.8)], '#5C656C', 0.8)
    for v in (0.25, W - 0.37):
        b.box(2.21, v, 0.1, 1.15, 0.12, 0.05, '#4A525A', sw=0.4)
    if loaded: pallet(b, 2.25, 0.08, 0.15, 'boxes', L=1.15, D=W - 0.16)


def reach_body(b, loaded):
    W = 1.2
    b.ell(1.3, W / 2, 0, 1.1, '#000000', op=0.12)
    for v in (0.0, W - 0.15):
        o = b.box(1.3, v, 0.0, 1.3, 0.15, 0.15, '#2C6FB0', sw=0.4)
        b.wheel(2.4, v + 0.15, 0, 0.1)
    body = b.box(0, 0, 0.1, 1.3, W, 1.25, '#2C6FB0')
    b.fq(body, 0.1, 0.8, 1.2, 1.15, '#E9EDF0')
    b.fq(body, 0.15, 0.2, 0.5, 0.35, '#2B2622', raw=True)
    b.rq(body, 0.15, 0.7, W - 0.15, 1.1, '#E9EDF0')
    b.box(0.05, 0.05, 1.35, 0.9, W - 0.1, 0.06, '#3A3F44', sw=0.4)
    for (u, v) in ((0.1, 0.05), (0.85, 0.05), (0.1, W - 0.1), (0.85, W - 0.1)):
        b.box(u, v, 1.35, 0.05, 0.05, 0.85, '#3A3F44', sw=0.3)
    b.box(0.05, 0.0, 2.2, 1.0, W, 0.05, '#3A3F44', sw=0.4)
    for v in (0.15, W - 0.25):
        b.box(1.45, v, 0.15, 0.1, 0.1, 2.4, '#3A3F44', sw=0.5)
        b.box(1.6, v + 0.02, 0.15, 0.06, 0.06, 2.2, '#5C656C', sw=0.3)
    b.box(1.45, 0.15, 2.55, 0.1, W - 0.3, 0.08, '#3A3F44', sw=0.4)
    b.cyl(0.15, 0.15, 2.25, 0.06, 0.07, '#F28C28')


def reach_carriage(b, loaded):
    W = 1.2
    for v in (0.22, W - 0.3):
        b.box(1.66, v, 0.6, 0.06, 0.08, 1.3, '#5C656C', sw=0.3)
    b.box(1.75, 0.1, 0.1, 0.06, W - 0.2, 0.75, '#3A3F44', sw=0.4)
    for v in (0.25, W - 0.37):
        b.box(1.81, v, 0.1, 1.1, 0.12, 0.05, '#4A525A', sw=0.4)
    if loaded: pallet(b, 1.85, 0.08, 0.15, 'wrapped', L=1.1, D=W - 0.16)


def picker_body(b, loaded):
    W = 1.0
    b.ell(1.2, W / 2, 0, 1.0, '#000000', op=0.12)
    base = b.box(0, 0, 0.08, 1.05, W, 1.0, '#E07B2A')
    b.fq(base, 0.1, 0.55, 0.95, 0.85, '#2B2622', raw=True)
    b.rq(base, 0.1, 0.6, W - 0.1, 0.9, '#2B2622', raw=True)
    M.hazard(b, base, 0.0, 0.05, 1.05, 0.2)
    for v in (0.0, W - 0.14):
        b.box(1.05, v, 0.0, 1.5, 0.14, 0.14, '#E07B2A', sw=0.4)
        b.wheel(2.35, v + 0.14, 0, 0.09)
    for v in (0.1, W - 0.2):
        b.box(1.05, v, 0.08, 0.1, 0.1, 3.4, '#3A3F44', sw=0.5)
    b.box(1.05, 0.1, 3.48, 0.1, W - 0.2, 0.08, '#3A3F44', sw=0.4)
    b.cyl(0.2, 0.2, 1.08, 0.06, 0.07, '#F28C28')


def picker_carriage(b, loaded):
    W = 1.0
    plat = b.box(1.15, 0.05, 0.12, 0.75, W - 0.1, 0.08, '#5C656C', sw=0.4)
    b.box(1.15, 0.05, 0.2, 0.06, W - 0.1, 0.9, '#3A3F44', sw=0.3)
    b.box(1.2, 0.3, 0.75, 0.25, 0.4, 0.3, '#2B2622', sw=0.3)
    b.person(1.5, W / 2, 0.2, dept='log', pose='stand', hair=2, skin=1, hat='hardy')
    for (u, v) in ((1.85, 0.05), (1.85, W - 0.1)):
        b.box(u, v, 0.2, 0.05, 0.05, 1.0, YEL, sw=0.3)
    b.box(1.85, 0.05, 1.15, 0.05, W - 0.1, 0.05, YEL, sw=0.3)
    b.box(1.15, W - 0.1, 1.15, 0.75, 0.05, 0.05, YEL, sw=0.3)
    for v in (0.2, W - 0.32):
        b.box(1.9, v, 0.12, 1.1, 0.12, 0.05, '#4A525A', sw=0.4)
    if loaded: pallet(b, 1.92, 0.0, 0.17, 'totes', L=1.1, D=W)


def tugger(b, loaded):
    W = 1.0
    b.ell(3.0, W / 2, 0, 2.6, '#000000', op=0.10)
    for k in range(2):
        u0 = 0.15 + k * 2.0
        frame = b.box(u0, 0.0, 0.25, 1.6, W, 0.06, '#5C656C', sw=0.5)
        for u in (u0 + 0.2, u0 + 1.4): b.wheel(u, W, 0, 0.1)
        for (u, v) in ((u0, 0.0), (u0 + 1.55, 0.0), (u0, W - 0.05), (u0 + 1.55, W - 0.05)):
            b.box(u, v, 0.31, 0.05, 0.05, 0.9, '#3A3F44', sw=0.3)
        b.box(u0, 0.0, 0.75, 1.6, W, 0.04, '#5C656C', sw=0.3)
        b.box(u0, 0.0, 1.17, 1.6, W, 0.04, '#3A3F44', sw=0.3)
        b.ln([(u0 + 1.6, W / 2, 0.3), (u0 + 2.0, W / 2, 0.3)], '#2B2622', 2)
        if loaded:
            for lvl, z in enumerate((0.31, 0.79)):
                for i in range(3):
                    for j in range(2):
                        b.box(u0 + 0.05 + i * 0.52, 0.05 + j * 0.46, z, 0.48, 0.42, 0.3,
                              ['#2C6FB0', '#D9412E', '#F2C21B'][(i + j + lvl + k) % 3], sw=0.3)
    tug = b.box(4.3, 0.0, 0.1, 1.5, W, 0.75, '#2E8C80')
    b.fq(tug, 0.1, 0.1, 1.4, 0.25, '#2B2622', raw=True)
    b.sq(tug, 0.15, 0.3, W - 0.15, 0.6, '#2B2622', raw=True)
    for u in (4.5, 5.55): b.wheel(u, W, 0, 0.2)
    b.box(4.35, 0.2, 0.85, 0.5, 0.6, 0.12, '#2B2622', sw=0.4)
    b.box(4.3, 0.2, 0.97, 0.1, 0.6, 0.55, '#2B2622', sw=0.4)
    b.box(5.3, 0.15, 0.85, 0.3, 0.7, 0.4, '#3A3F44', sw=0.4)
    b.cyl(5.6, 0.2, 1.25, 0.06, 0.08, '#F28C28')


def box_truck(b, loaded):
    """7.5 t rigid box truck, 7.5 x 2.45 x 3.5 m, curtain side partly open."""
    L, W = 7.5, 2.45
    b.ell(L / 2, W / 2, 0, 3.6, '#000000', op=0.10)
    b.box(0.3, 0.35, 0.55, L - 0.6, W - 0.7, 0.3, '#2E3338')
    for u in (1.2, 5.9): b.wheel(u, W - 0.12, 0, 0.45)
    deck = b.box(0, 0, 0.85, 5.4, W, 0.2, '#3A3F44')
    if loaded:
        for i in range(4):
            pallet(b, 0.15 + i * 1.3, 0.25, 1.05, ['wrapped', 'boxes', 'crate', 'boxes'][i], L=1.2, D=1.0)
            pallet(b, 0.15 + i * 1.3, 1.3, 1.05, ['boxes', 'wrapped', 'boxes', 'crate'][i], L=1.2, D=1.0)
    for u in (0.0, 5.3):
        b.box(u, 0, 1.05, 0.1, W, 2.35, '#DADFE2', sw=0.5)
    roof = b.box(0, 0, 3.4, 5.4, W, 0.08, '#E7EAEC')
    for u in (1.8, 3.6): b.box(u, W - 0.06, 1.05, 0.06, 0.06, 2.35, '#9AA3AA', sw=0.3)
    # rear curtain bunched at the back, far side curtain closed
    c = b.box(0.1, W - 0.12, 1.05, 0.5, 0.1, 2.35, '#2E8C80', sw=0.4)
    for k in range(3): b.fq(c, 0.05 + k * 0.15, 0.1, 0.1 + k * 0.15, 2.25, shade('#2E8C80', 0.8), raw=True)
    b.rq(deck, 0.1, 0.05, W - 0.1, 0.18, YEL)
    cab = b.box(5.5, 0.05, 0.75, 2.0, W - 0.1, 2.5, '#E7EAEC')
    b.fq(cab, 0.9, 1.4, 1.85, 2.3, '#2A3A44', stroke=INK, raw=True)
    b.fq(cab, 0.95, 1.45, 1.8, 2.25, '#7FB5C9', raw=True)
    b.fq(cab, 0.1, 0.2, 1.9, 0.35, '#2E8C80')
    b.sq(cab, 0.15, 1.45, W - 0.25, 2.35, '#2A3A44', stroke=INK, raw=True)
    b.sq(cab, 0.25, 1.55, W - 0.35, 2.25, '#7FB5C9', op=0.9, raw=True)
    b.sq(cab, 0.3, 0.35, W - 0.4, 0.9, '#2E3338', raw=True)
    b.box(5.5, 0.15, 3.25, 1.2, W - 0.3, 0.3, '#C3CACF', sw=0.4)


def articulated(b, loaded):
    """Curtain-side trailer 13.6 x 2.55 x 4.0 m on a 6 m tractor unit, 17.6 m overall."""
    L, W = 13.6, 2.55
    b.ell(8.8, W / 2, 0, 7.5, '#000000', op=0.08)
    b.box(0.3, 0.2, 0.95, L - 0.5, W - 0.4, 0.3, '#3A3F44')
    for u in (1.4, 2.75, 4.1): b.wheel(u, W - 0.15, 0, 0.5)
    for v in (0.4, W - 0.5): b.box(L - 3.6, v, 0, 0.12, 0.12, 0.95, '#5C656C', sw=0.4)
    deck = b.box(0, 0, 1.15, L, W, 0.12, '#3A3F44')
    b.rq(deck, 0.1, 0.02, W - 0.1, 0.1, YEL)
    if loaded:
        for i in range(10):
            for j in range(2):
                pallet(b, 0.25 + i * 1.32, 0.15 + j * 1.15, 1.27, ['wrapped', 'boxes', 'crate'][(i + j) % 3], L=1.2, D=1.0)
    for u in (0.0, L - 0.1):
        b.box(u, 0, 1.27, 0.1, W, 2.73, '#DADFE2', sw=0.5)
    b.rq((0.0, 0, 1.27, 0.1, W, 2.73), 0.1, 0.1, W / 2 - 0.03, 2.6, '#E7EAEC', stroke=INK)
    b.rq((0.0, 0, 1.27, 0.1, W, 2.73), W / 2 + 0.03, 0.1, W - 0.1, 2.6, '#E7EAEC', stroke=INK)
    for u in (3.4, 6.8, 10.2): b.box(u, W - 0.06, 1.27, 0.06, 0.06, 2.73, '#9AA3AA', sw=0.3)
    roof = b.box(0, 0, 4.0, L, W, 0.06, '#E7EAEC')
    cur = b.box(6.8, W - 0.1, 1.27, L - 6.9, 0.08, 2.73, '#E7EAEC', sw=0.5)
    for k in range(1, 7): b.fq(cur, k * 0.97, 0.05, k * 0.97 + 0.02, 2.7, '#C3CACF', raw=True)
    b.fq(cur, 0, 2.15, L - 6.9, 2.55, '#2E8C80')
    bunch = b.box(0.1, W - 0.14, 1.27, 0.6, 0.12, 2.73, '#2E8C80', sw=0.4)
    for k in range(3): b.fq(bunch, 0.05 + k * 0.18, 0.1, 0.1 + k * 0.18, 2.6, shade('#2E8C80', 0.8), raw=True)
    # tractor unit
    T = 11.6
    b.box(T, 0.25, 0.6, 5.8, W - 0.5, 0.45, '#2E3338')
    for u in (T + 0.6, T + 1.9, T + 4.9): b.wheel(u, W - 0.1, 0, 0.5)
    cab = b.box(T + 3.6, 0, 0.75, 2.4, W, 2.9, '#2E8C80')
    b.sq(cab, 0.15, 1.7, W - 0.15, 2.7, '#2A3A44', stroke=INK, raw=True)
    b.sq(cab, 0.25, 1.8, W - 0.25, 2.6, '#7FB5C9', op=0.9, raw=True)
    b.sq(cab, 0.3, 0.2, W - 0.3, 1.2, '#2E3338', raw=True)
    for k in range(5): b.sq(cab, 0.4, 0.3 + k * 0.17, W - 0.4, 0.36 + k * 0.17, '#5C656C', raw=True)
    b.fq(cab, 0.4, 1.7, 1.6, 2.6, '#7FB5C9', stroke=INK, raw=True)
    b.rq(cab, 0.3, 0.5, W - 0.3, 2.6, shade('#2E8C80', 0.8))
    b.box(T + 3.7, 0.25, 3.65, 2.0, W - 0.5, 0.45, shade('#2E8C80', 0.85))
    b.box(T + 3.2, 1.6, 0.9, 0.5, 0.6, 0.55, '#B8C1C7')


# id: (name, L, W, H, body fn, carriage fn or None, lift_m)
VEHICLES = {
    'h00': ('Hand cart', 1.15, 0.62, 1.1, hand_cart, None),
    'h01': ('Pallet jack', 2.05, 0.95, 1.2, pallet_jack, None),
    'h02': ('Electric pallet truck', 2.3, 0.95, 1.25, pallet_truck, None),
    'h03': ('Counterbalance forklift', 3.4, 1.15, 2.3, forklift_body, forklift_carriage),
    'h04': ('Reach truck', 2.95, 1.2, 2.7, reach_body, reach_carriage),
    'h05': ('Order picker', 3.05, 1.0, 3.6, picker_body, picker_carriage),
    'h06': ('Tugger train', 5.8, 1.0, 1.4, tugger, None),
    'p06': ('Box truck', 7.5, 2.45, 3.5, box_truck, None),
    'p07': ('Articulated trailer', 17.6, 2.55, 4.0, articulated, None),
}
# where a seated driver (or the walking operator for pedestrian trucks) is, in local metres (u, v, z)
OPERATOR = {
    'h00': ('walk', -0.35, 0.31, 0.0), 'h01': ('walk', -0.1, 0.47, 0.0), 'h02': ('walk', -0.05, 0.47, 0.0),
    'h03': ('seat', 0.95, 0.6, 0.55), 'h04': ('stand', 0.55, 0.6, 0.15), 'h06': ('seat', 4.65, 0.5, 0.45),
}


# ===================================================================== storage
def selective_rack(b):
    M_rack = M.rack_bay  # reuse the approved bay; rebuilt here in a flip-free builder
    it = M_rack(0, 0, 'y', loads=('wrapped', 'boxes', 'crate', 'boxes'))
    g = M.rack_end_guard(0, 0, 'y')
    return [g, it]


def drive_in_rack(b):
    L, D, Hh = 6.0, 2.8, 6.0
    cols = [0.0, 1.5, 3.0, 4.5, L - 0.09]
    for u in cols:
        b.box(u, 0, 0, 0.09, 0.09, Hh, '#2F5D8F', sw=0.5)
    for k, z in enumerate((0.0, 1.5, 3.0, 4.5)):
        for i in range(4):
            u0 = 0.15 + i * 1.5
            if (i + k) % 5 != 3:
                pallet(b, u0, 0.4, z + (0.05 if k else 0), 'wrapped' if (i + k) % 2 else 'boxes', L=1.2, D=1.0)
                pallet(b, u0, 1.6, z + (0.05 if k else 0), 'wrapped', L=1.2, D=1.0)
        if k:
            for u in cols[:-1]:
                b.box(u + 0.09, 0.09, z - 0.08, 0.08, D - 0.18, 0.08, ORG, sw=0.3)
                b.box(u + 1.33, 0.09, z - 0.08, 0.08, D - 0.18, 0.08, ORG, sw=0.3)
    b.box(0, 0, Hh - 0.12, L, 0.1, 0.12, '#2F5D8F', sw=0.4)
    for u in cols:
        b.box(u, D - 0.09, 0, 0.09, 0.09, Hh, '#2F5D8F', sw=0.5)
    b.box(0, D - 0.1, Hh - 0.12, L, 0.1, 0.12, '#2F5D8F', sw=0.4)
    for u in cols[:-1]:
        g = b.box(u + 0.1, D - 0.02, 0, 0.12, 0.12, 0.35, YEL, sw=0.3)
    sign = b.box(2.5, D - 0.02, 5.4, 1.0, 0.02, 0.35, '#FFFFFF', sw=0.4)
    b.fq(sign, 0.1, 0.08, 0.9, 0.27, '#2F5D8F', raw=True)


def sheet_rack(b):
    L, D, Hh = 3.2, 1.6, 2.0
    for u in (0, L - 0.12):
        for v in (0, D - 0.12):
            b.box(u, v, 0, 0.12, 0.12, Hh, '#3E6FA8', sw=0.5)
    for k in range(6):
        z = 0.12 + k * 0.3
        cas = b.box(0.12, 0.05, z, L - 0.24, D - 0.1, 0.06, '#5C656C', sw=0.4)
        if k != 2:
            sh = b.box(0.18 + (0.12 if k == 4 else 0), 0.1, z + 0.06, L - 0.36, D - 0.2, 0.05 + 0.02 * (k % 3), ['#C9D0D4', '#B9C0C6', '#D7C9A8'][k % 3], sw=0.3)
        b.fq(cas, 0.0, 0.0, 0.25, 0.06, YEL, raw=True)
    b.box(0, 0, Hh, L, D, 0.08, '#3E6FA8', sw=0.4)
    tag = b.box(L * 0.4, D - 0.02, Hh - 0.25, 0.5, 0.02, 0.18, '#FFFFFF', sw=0.3)


def mezzanine(b):
    L, D, Z = 6.0, 4.0, 2.6
    for i in range(3):
        b.box(0.2, 0.3 + i * 1.2, 0, 3.6, 0.5, 0.02, '#8F989F', sw=0.2)
        for k in range(4):
            z = 0.1 + k * 0.6
            b.box(0.2, 0.3 + i * 1.2, z, 3.6, 0.5, 0.03, '#AEB6BC', sw=0.3)
            for j in range(6):
                b.box(0.25 + j * 0.6, 0.33 + i * 1.2, z + 0.03, 0.5, 0.44, 0.25, ['#2C6FB0', '#F2C21B', '#D9412E', CARD][(j + k + i) % 4], sw=0.25)
        for u in (0.2, 3.75):
            b.box(u, 0.3 + i * 1.2, 0, 0.05, 0.5, 2.5, '#8F989F', sw=0.3)
    for u in (0.0, 2.95, L - 0.15):
        for v in (0.0, D - 0.15):
            b.box(u, v, 0, 0.15, 0.15, Z, '#3A3F44', sw=0.5)
    deck = b.box(0, 0, Z, L, D, 0.18, '#7E878E')
    b.tq(deck, 0.1, 0.1, L - 0.1, D - 0.1, '#9AA3AA')
    for i in range(2):
        for j in range(5):
            b.box(0.3 + j * 0.65, 0.3 + i * 1.8, Z + 0.18, 0.55, 0.5, 1.6, '#AEB6BC', sw=0.3)
            for k in range(3):
                b.box(0.32 + j * 0.65, 0.32 + i * 1.8, Z + 0.3 + k * 0.5, 0.51, 0.46, 0.3, ['#2C6FB0', CARD, '#4C9A5A'][(j + k) % 3], sw=0.2)
    for (u, v) in ((0, D - 0.04), ):
        pass
    for u in [x * 0.75 for x in range(9)]:
        b.box(min(u, L - 0.05), D - 0.05, Z + 0.18, 0.05, 0.05, 1.1, YEL, sw=0.3)
    b.box(0, D - 0.05, Z + 1.25, L, 0.05, 0.05, YEL, sw=0.3)
    b.box(0, D - 0.05, Z + 0.7, L, 0.04, 0.04, YEL, sw=0.3)
    for k in range(10):     # stair down the right end
        b.box(L - 1.0, D - 1.0 + 0.0, Z - (k + 1) * 0.26, 0.9, 0.26, 0.04, '#5C656C', sw=0.3)
    b.box(L - 1.0, D - 0.02, 0, 0.9, 0.02, 0.02, YEL)
    b.ln([(L - 1.0, D - 0.75, Z + 1.0), (L - 1.0, D - 0.75, 1.0)], YEL, 1.6)
    sign = b.box(1.0, D - 0.06, Z - 0.5, 1.4, 0.02, 0.35, '#FFFFFF', sw=0.4)
    b.fq(sign, 0.1, 0.07, 1.3, 0.28, '#C8402E', raw=True)


def floor_stack_lane(b):
    L, D = 6.0, 1.2
    b.floorq(0, 0, L, D, '#FFFFFF', op=0.0)
    for v in (0.0, D - 0.08):
        b.floorq(0, v, L, v + 0.08, YEL)
    for k in range(6):
        b.floorq(k * 1.0 - 0.04 if k else 0, 0, k * 1.0 + 0.04, D, YEL, op=0.6)
    for i in range(5):
        kinds = ['wrapped', 'boxes', 'crate', 'boxes', 'wrapped']
        pallet(b, 0.1 + i * 1.18, 0.1, 0.0, kinds[i], L=1.1, D=1.0)
        if i in (0, 1, 3):
            pallet(b, 0.1 + i * 1.18, 0.1, 1.14 if kinds[i] == 'wrapped' else 0.92 if kinds[i] == 'boxes' else 0.99, 'boxes', L=1.1, D=1.0)


def quarantine_cage(b):
    L, D, Hh = 3.0, 2.0, 2.2
    b.floorq(0, 0, L, D, '#C8402E', op=0.18)
    pallet(b, 0.25, 0.3, 0, 'crate', L=1.2, D=1.0)
    pallet(b, 1.6, 0.3, 0, 'boxes', L=1.2, D=1.0)
    for u in (0, L - 0.05):
        for v in (0, D - 0.05):
            b.box(u, v, 0, 0.05, 0.05, Hh, '#3A3F44', sw=0.4)
    back = b.box(0, 0, 0.1, L, 0.02, Hh - 0.15, '#AEB6BC', op=0.25, sw=0.3)
    for k in range(1, 15):
        b.ln([(k * 0.2, 0.01, 0.1), (k * 0.2, 0.01, Hh - 0.05)], '#5C656C', 0.5, op=0.6)
    side = b.box(L - 0.02, 0, 0.1, 0.02, D, Hh - 0.15, '#AEB6BC', op=0.25, sw=0.3)
    front = b.box(0, D - 0.02, 0.1, L, 0.02, Hh - 0.15, '#AEB6BC', op=0.2, sw=0.4)
    for k in range(1, 15):
        b.ln([(k * 0.2, D, 0.1), (k * 0.2, D, Hh - 0.05)], '#5C656C', 0.5, op=0.7)
    for k in range(1, 10):
        b.ln([(L, k * 0.2, 0.1), (L, k * 0.2, Hh - 0.05)], '#5C656C', 0.5, op=0.7)
    for z in (0.1, 1.1, Hh - 0.05):
        b.ln([(0, D, z), (L, D, z), (L, 0, z)], '#3A3F44', 1.0)
    sign = b.box(0.9, D, 1.45, 1.2, 0.02, 0.4, '#C8402E', sw=0.4)
    b.fq(sign, 0.15, 0.1, 1.05, 0.3, '#FFFFFF', raw=True)
    b.fq(sign, 0.25, 0.17, 0.95, 0.23, '#C8402E', raw=True)
    b.box(2.1, D, 0.9, 0.08, 0.04, 0.2, YEL, sw=0.3)


def hazmat_cabinet(b):
    sump = b.box(0, 0, 0, 1.2, 0.6, 0.12, '#3A3F44', sw=0.4)
    c = b.box(0, 0, 0.12, 1.2, 0.6, 1.68, '#F2C21B')
    b.fq(c, 0.6, 0.05, 0.61, 1.6, INK, raw=True)
    for u in (0.5, 0.65): b.fq(c, u, 0.85, u + 0.05, 1.05, '#3A3F44', raw=True)
    b.raw(E.poly([b.p(0.18, 0.6, 1.25), b.p(0.3, 0.6, 1.4), b.p(0.42, 0.6, 1.25), b.p(0.3, 0.6, 1.1)], '#C8402E', INK, 0.5))
    b.raw(E.poly([b.p(0.78, 0.6, 1.25), b.p(0.9, 0.6, 1.4), b.p(1.02, 0.6, 1.25), b.p(0.9, 0.6, 1.1)], '#FFFFFF', INK, 0.5))
    b.fq(c, 0.15, 0.3, 1.05, 0.5, '#2B2622', raw=True)
    b.cyl(1.35, 0.3, 0, 0.12, 0.35, '#2C6FB0', sw=0.4)


def finished_goods_bay(b):
    L, D = 4.0, 3.0
    b.floorq(0, 0, L, D, '#4C9A5A', op=0.22)
    for (u0, v0, u1, v1) in ((0, 0, L, 0.08), (0, D - 0.08, L, D), (0, 0, 0.08, D), (L - 0.08, 0, L, D)):
        b.floorq(u0, v0, u1, v1, '#2E8C5A')
    for i in range(3):
        for j in range(2):
            u, v = 0.25 + i * 1.25, 0.3 + j * 1.35
            pallet(b, u, v, 0, 'wrapped' if (i + j) % 2 == 0 else 'boxes', L=1.1, D=1.0)
            lab = (u + 0.4, v + 1.0 - 0.01, 0.6)
            b.raw(E.poly([b.p(lab[0], lab[1] + 0.02, 0.5), b.p(lab[0] + 0.3, lab[1] + 0.02, 0.5),
                           b.p(lab[0] + 0.3, lab[1] + 0.02, 0.72), b.p(lab[0], lab[1] + 0.02, 0.72)], '#FFFFFF', INK, 0.3))
    post = b.box(L - 0.15, D - 0.15, 0, 0.08, 0.08, 1.8, '#3A3F44', sw=0.3)
    sign = b.box(L - 0.75, D - 0.13, 1.5, 0.7, 0.03, 0.4, '#2E8C5A', sw=0.4)
    b.fq(sign, 0.08, 0.12, 0.62, 0.28, '#FFFFFF', raw=True)


def pallet_stack(b, n):
    """One 2 x 2 m floor location with up to four pallets (two positions, two high)."""
    b.floorq(0.05, 0.05, 1.95, 1.95, YEL, op=0.0, stroke=YEL, sw=1.0)
    for c in ((0.05, 0.05), (1.95, 0.05), (0.05, 1.95), (1.95, 1.95)):
        pass
    kinds = ['wrapped', 'boxes', 'boxes', 'crate']
    spots = [(0.4, 0.2, 0.0), (0.4, 1.0 + 0.0, 0.0)]
    hts = {'wrapped': 1.14, 'boxes': 0.92, 'crate': 0.99}
    placed = 0
    for pos in range(2):
        u, v = 0.4, 0.15 + pos * 0.9
        z = 0.0
        for lvl in range(2):
            if placed >= n: break
            k = kinds[(pos * 2 + lvl) % 4]
            if placed % 2 == 0 and lvl == 0 and pos == 1 and n == 2: pass
            pallet(b, u, v, z, k, L=1.2, D=0.85)
            z += hts[k]; placed += 1
    return b


# ===================================================================== packing
def packing_bench(b):
    L, D = 2.0, 0.9
    for u in (0.05, L - 0.12):
        for v in (0.05, D - 0.12):
            b.box(u, v, 0, 0.07, 0.07, 0.86, '#5C656C', sw=0.4)
    b.box(0.1, 0.1, 0.15, L - 0.2, D - 0.2, 0.03, '#8F989F', sw=0.3)
    for i in range(3): b.box(0.15 + i * 0.32, 0.15, 0.18, 0.3, 0.6, 0.06, CARD, sw=0.3)
    top = b.box(0, 0, 0.86, L, D, 0.06, '#D9C09A')
    b.box(0, 0, 0.92, L, 0.04, 1.0, '#9AA3AA', sw=0.4)
    b.cyl(0.35, 0.25, 1.7, 0.15, 0.04, '#E9E1CC', sw=0.3)
    b.box(0.05, 0.05, 1.62, L - 0.1, 0.1, 0.03, '#5C656C', sw=0.3)
    roll = b.cyl(1.55, 0.35, 0.92, 0.18, 0.35, '#E9DCC0', sw=0.4)
    bx = b.box(0.55, 0.2, 0.92, 0.6, 0.45, 0.4, CARD, sw=0.4)
    b.tq(bx, 0.27, 0.0, 0.33, 0.45, '#9C7140')
    b.box(0.2, 0.5, 0.92, 0.25, 0.15, 0.12, '#C8402E', sw=0.3)
    sc = b.box(1.2, 0.5, 0.92, 0.3, 0.3, 0.05, '#3A3F44', sw=0.3)
    m = b.box(1.3, 0.08, 0.92, 0.4, 0.05, 0.3, '#23272B', sw=0.4)
    b.fq(m, 0.03, 0.04, 0.37, 0.27, '#6BA9CC', raw=True)


def crating_station(b):
    L, D = 4.0, 3.0
    for k in range(5):
        b.box(0.2, 0.2 + k * 0.0, 0.0 + k * 0.1, 3.6, 0.6, 0.1, ['#D3A86B', '#C99A5E'][k % 2], sw=0.3)
    for k in range(4): b.box(0.3 + k * 0.9, 0.2, 0.5, 0.1, 0.6, 0.05, '#8C6A3F', sw=0.2)
    base = b.box(0.6, 1.2, 0, 2.4, 1.4, 0.15, '#B88A55')
    for u in (0.65, 2.9): b.box(u, 1.25, 0.15, 0.1, 1.3, 0.1, '#9C7140', sw=0.3)
    back = b.box(0.6, 1.2, 0.25, 2.4, 0.06, 1.2, '#C99A5E', sw=0.4)
    for k in range(3): b.fq(back, 0.05, 0.2 + k * 0.35, 2.35, 0.3 + k * 0.35, '#B88A55', raw=True)
    side = b.box(0.6, 1.26, 0.25, 0.06, 1.34, 1.2, '#C99A5E', sw=0.4)
    m = b.box(1.1, 1.5, 0.25, 1.3, 0.8, 0.7, '#596370', sw=0.4)
    b.box(1.3, 1.65, 0.95, 0.9, 0.5, 0.2, '#9AA3AA', sw=0.3)
    t = b.box(3.2, 1.2, 0, 0.6, 1.0, 0.85, '#5C656C', sw=0.4)
    b.box(3.15, 1.15, 0.85, 0.7, 1.1, 0.05, '#C99A5E', sw=0.3)
    b.box(3.3, 1.5, 0.9, 0.35, 0.12, 0.15, '#E8B923', sw=0.3)
    b.box(3.4, 1.85, 0.9, 0.2, 0.2, 0.25, '#3A3F44', sw=0.3)


def pallet_wrapper(b):
    b.cyl(1.0, 1.0, 0, 1.0, 0.12, '#8F989F', sw=0.5)
    b.ell(1.0, 1.0, 0.12, 0.7, '#5C656C', op=0.6)
    pallet(b, 0.4, 0.5, 0.12, 'wrapped', L=1.2, D=1.0)
    mast = b.box(2.05, 1.85, 0, 0.25, 0.25, 2.6, '#E07A2E')
    b.box(1.9, 1.7, 1.2, 0.3, 0.3, 0.35, '#EEF0EE', sw=0.4)
    b.cyl(1.95, 1.75, 1.2, 0.07, 0.35, '#FFFFFF', sw=0.3)
    ctl = b.box(2.3, 1.4, 0.7, 0.15, 0.4, 0.5, '#3A3F44', sw=0.4)
    b.sq(ctl, 0.05, 0.1, 0.35, 0.4, '#69B6D6', raw=True)


def weigh_label(b):
    p = b.box(0.1, 0.1, 0, 1.2, 1.2, 0.08, '#5C656C')
    b.tq(p, 0.05, 0.05, 1.15, 1.15, '#7E878E')
    for k in range(4): b.tq(p, 0.05, 0.1 + k * 0.28, 1.15, 0.12 + k * 0.28, '#5C656C')
    post = b.box(1.35, 0.2, 0, 0.08, 0.08, 1.1, '#3A3F44', sw=0.3)
    d = b.box(1.25, 0.1, 1.1, 0.3, 0.3, 0.22, '#23272B', sw=0.4)
    b.fq(d, 0.03, 0.04, 0.27, 0.18, '#7ED37E', raw=True)
    pr = b.box(1.2, 0.8, 0, 0.35, 0.4, 0.95, '#DCDFE2', sw=0.4)
    b.box(1.22, 0.85, 0.95, 0.3, 0.3, 0.22, '#3A3F44', sw=0.4)
    b.fq((1.22, 0.85, 0.95, 0.3, 0.3, 0.22), 0.05, 0.05, 0.25, 0.08, '#FFFFFF', raw=True)
    pallet(b, 0.15, 0.2, 0.08, 'crate', L=1.1, D=1.0)


def strapping(b):
    L, D = 2.5, 1.8
    for k in range(9):
        b.cyl(0.2 + k * 0.26, 0.9, 0.55, 0.05, 0.02, '#B9C0C6', sw=0.2)
    fr = b.box(0.05, 0.3, 0.0, L - 0.1, 1.2, 0.55, '#5C656C', sw=0.4)
    b.tq(fr, 0.05, 0.05, L - 0.15, 1.15, '#8F989F')
    for k in range(9): b.tq(fr, 0.1 + k * 0.26, 0.05, 0.14 + k * 0.26, 1.15, '#3A3F44')
    pallet(b, 0.2, 0.4, 0.55, 'boxes', L=1.2, D=1.0)
    for u in (1.4, 2.25):
        b.box(u, 0.1, 0, 0.25, 0.2, 2.2, '#2C6FB0')
        b.box(u, 1.5, 0, 0.25, 0.2, 2.2, '#2C6FB0')
    b.box(1.4, 0.1, 2.0, 1.1, 1.6, 0.2, '#2C6FB0')
    c = b.box(2.1, 1.6, 0.5, 0.35, 0.2, 0.6, '#3A3F44', sw=0.4)
    b.fq(c, 0.05, 0.3, 0.3, 0.5, '#69B6D6', raw=True)
    b.cyl(0.2, 1.55, 0, 0.18, 0.4, '#2B2622', sw=0.3)


def staging_lane(b):
    L, D = 6.0, 1.2
    for v in (0.0, D - 0.08): b.floorq(0, v, L, v + 0.08, '#2E8C80')
    b.floorq(0, 0, L, D, '#2E8C80', op=0.12)
    for k in range(1, 5): b.floorq(k * 1.2 - 0.03, 0, k * 1.2 + 0.03, D, '#2E8C80', op=0.7)
    for i in (0, 1, 2, 4):
        pallet(b, 0.05 + i * 1.2, 0.1, 0, ['wrapped', 'boxes', 'crate', 'boxes', 'wrapped'][i], L=1.1, D=1.0)
    post = b.box(L - 0.1, -0.1, 0, 0.08, 0.08, 2.0, '#3A3F44', sw=0.3)
    s = b.box(L - 0.6, -0.08, 1.6, 0.6, 0.03, 0.4, '#2E8C80', sw=0.4)
    b.fq(s, 0.08, 0.12, 0.52, 0.28, '#FFFFFF', raw=True)


# ===================================================================== handling fixtures
def jib_crane(b):
    p = b.box(0.3, 0.3, 0, 0.6, 0.6, 0.06, '#5C656C', sw=0.4)
    b.cyl(0.6, 0.6, 0.06, 0.18, 3.5, YEL)
    arm = b.box(0.45, 0.48, 3.55, 3.5, 0.24, 0.3, YEL)
    M.hazard(b, arm, 0.3, 0.05, 3.4, 0.25, n=14)
    b.box(0.4, 0.45, 3.4, 0.4, 0.3, 0.5, '#D9A520', sw=0.4)
    b.ln([(0.6, 0.6, 2.4), (2.2, 0.6, 3.55)], '#3A3F44', 1.6)
    hz = b.box(2.6, 0.45, 3.2, 0.4, 0.3, 0.35, '#3A3F44', sw=0.4)
    b.ln([(2.8, 0.6, 3.2), (2.8, 0.6, 1.7)], '#2B2622', 1.2)
    b.box(2.7, 0.52, 1.5, 0.2, 0.16, 0.25, YEL, sw=0.3)
    b.ln([(2.8, 0.6, 1.5), (2.8, 0.6, 1.4), (2.74, 0.6, 1.36)], '#2B2622', 2)
    b.ln([(2.8, 0.6, 3.0), (2.85, 0.75, 1.9)], '#2B2622', 0.8)
    pend = b.box(2.78, 0.72, 1.6, 0.12, 0.08, 0.25, YEL, sw=0.3)
    b.floorq(0.0, 0.0, 4.0, 1.2, YEL, op=0.0, stroke=YEL, sw=0.8)


def roller_conveyor(b):
    L, D = 2.0, 0.7
    for u in (0.1, L - 0.2):
        for v in (0.05, D - 0.1):
            b.box(u, v, 0, 0.06, 0.06, 0.75, '#5C656C', sw=0.3)
    b.box(0, 0, 0.75, L, 0.06, 0.12, '#5C656C', sw=0.4)
    for k in range(13):
        b.cyl(0.08 + k * 0.155, D / 2, 0.85, 0.03, 0.01, '#B9C0C6', sw=0.2)
    for k in range(13):
        b.ln([(0.08 + k * 0.155, 0.08, 0.85), (0.08 + k * 0.155, D - 0.08, 0.85)], '#B9C0C6', 2.6)
        b.ln([(0.08 + k * 0.155, 0.08, 0.84), (0.08 + k * 0.155, D - 0.08, 0.84)], '#7E878E', 0.6)
    b.box(0, D - 0.06, 0.75, L, 0.06, 0.12, '#5C656C', sw=0.4)
    tote = b.box(0.6, 0.12, 0.88, 0.6, 0.46, 0.3, '#2C6FB0', sw=0.4)
    b.fq(tote, 0.2, 0.18, 0.4, 0.24, '#FFFFFF', raw=True)


# ===================================================================== site
def dock(b, direction, outside):
    """Dock door in a wall along u (4.0 m wide). Inside view: wall at v<0, leveller inside v 0..2.
    Outside view: wall at v 0..0.3, shelter and bumpers outside (v>0.3)."""
    W = 4.0
    stripe = {'in': '#D1AA76', 'out': '#7FA88E', 'both': '#C9C3A3'}[direction]
    dark = {'in': '#89664A', 'out': '#2E8C80', 'both': '#7E7A5E'}[direction]
    if not outside:
        lev = b.floorq(0.3, 0.0, W - 0.3, 2.0, '#6B757E', stroke=INK, sw=0.6)
        for k in range(10): b.floorq(0.4 + k * 0.33, 0.1, 0.5 + k * 0.33, 1.7, '#7E878E')
        for k in range(8): b.floorq(0.3 + k * (W - 0.6) / 8, 1.8, 0.3 + k * (W - 0.6) / 8 + (W - 0.6) / 16, 2.0, YEL)
        b.floorq(0.3, 1.8, W - 0.3, 2.0, '#2B2622', op=0.0, stroke=INK, sw=0.4)
        wl = b.box(-0.6, -0.3, 0, 0.9, 0.3, 4.6, '#DCD3C2')
        wr = b.box(W - 0.3, -0.3, 0, 0.9, 0.3, 4.6, '#DCD3C2')
        top = b.box(0.3, -0.3, 4.1, W - 0.6, 0.3, 0.5, '#DCD3C2')
        door = b.box(0.3, -0.3, 0.0, W - 0.6, 0.06, 4.1, '#9AA3AA', sw=0.5)
        for k in range(1, 9): b.fq(door, 0.0, k * 0.45, W - 0.6, k * 0.45 + 0.03, '#7E878E', raw=True)
        b.fq(door, 0.2, 2.6, W - 0.8, 3.0, '#BFE6EF', raw=True)
        b.fq(door, 0.0, 0.0, W - 0.6, 0.18, YEL, raw=True)
        b.fq(wl, 0.0, 0.0, 0.9, 0.9, YEL)
        b.fq(wr, 0.0, 0.0, 0.9, 0.9, YEL)
        lamp = b.box(W - 0.2, -0.05, 2.2, 0.35, 0.05, 0.6, '#3A3F44', sw=0.4)
        b.fq(lamp, 0.07, 0.35, 0.28, 0.52, '#D9412E', raw=True)
        b.fq(lamp, 0.07, 0.08, 0.28, 0.25, '#4CB050', raw=True)
        sign = b.box(1.2, -0.02, 4.15, 1.6, 0.02, 0.4, dark, sw=0.4)
        b.fq(sign, 0.1, 0.1, 1.5, 0.3, '#FFFFFF', raw=True)
        b.fq(sign, 0.2, 0.15, 1.4, 0.25, stripe, raw=True)
        ctl = b.box(-0.45, -0.02, 1.0, 0.3, 0.12, 0.45, '#E8B923', sw=0.4)
        b.fq(ctl, 0.06, 0.1, 0.24, 0.3, '#2B2622', raw=True)
        b.cyl(-0.3, 1.0, 0, 0.1, 1.1, YEL, sw=0.4)
        b.cyl(W + 0.3, 1.0, 0, 0.1, 1.1, YEL, sw=0.4)
    else:
        b.floorq(-0.2, 0.3, W + 0.2, 4.5, '#5E6268', op=0.35)
        for v0 in (0.3,):
            for k in range(2): b.floorq(0.3 + k * (W - 1.0), 1.0, 0.7 + k * (W - 1.0), 4.5, '#FFFFFF', op=0.8)
        wl = b.box(-0.6, 0, 0, 0.9, 0.3, 4.6, '#A8B0B5')
        wr = b.box(W - 0.3, 0, 0, 0.9, 0.3, 4.6, '#A8B0B5')
        top = b.box(0.3, 0, 4.1, W - 0.6, 0.3, 0.5, '#A8B0B5')
        door = b.box(0.3, 0.0, 1.2, W - 0.6, 0.12, 2.9, '#3A3F44', sw=0.5)
        for k in range(1, 6): b.fq(door, 0.0, k * 0.48, W - 0.6, k * 0.48 + 0.03, '#2B2622', raw=True)
        b.fq(door, 0.0, 0.0, W - 0.6, 0.12, stripe, raw=True)
        lip = b.box(0.5, 0.0, 1.05, W - 1.0, 0.45, 0.15, '#6B757E', sw=0.4)
        b.fq(lip, 0.0, 0.0, W - 1.0, 0.15, YEL)
        for u in (0.55, W - 0.85):
            bm = b.box(u, 0.3, 0.65, 0.3, 0.18, 0.4, '#2B2622', sw=0.4)
        for u in (-0.1, W - 0.25):
            b.box(u, 0.3, 0.9, 0.35, 0.6, 3.3, '#2B2E33')
        b.box(0.25, 0.3, 3.9, W - 0.5, 0.6, 0.45, '#2B2E33')
        b.fq((0.25, 0.3, 3.9, W - 0.5, 0.6, 0.45), 0.2, 0.1, W - 0.7, 0.3, stripe, raw=True)
        b.cyl(-0.9, 1.5, 0, 0.12, 1.1, YEL, sw=0.4)
        b.cyl(W + 0.9, 1.5, 0, 0.12, 1.1, YEL, sw=0.4)


def dock_leveller(b):
    W = 3.0
    pit = b.floorq(0, 0, W, 2.5, '#3A3F44', stroke=INK, sw=0.6)
    plate = b.box(0.08, 0.08, 0.0, W - 0.16, 2.3, 0.06, '#6B757E', sw=0.5)
    for k in range(12): b.tq(plate, 0.15 + k * 0.23, 0.1, 0.22 + k * 0.23, 2.2, '#7E878E')
    lip = b.box(0.08, -0.35, 0.0, W - 0.16, 0.43, 0.06, '#8F989F', sw=0.4)
    for k in range(10): b.floorq(k * W / 10, 2.3, k * W / 10 + W / 20, 2.5, YEL)
    for k in range(10): b.floorq(k * W / 10 + W / 20, 2.3, (k + 1) * W / 10, 2.5, '#2B2622')
    for u in (-0.4, W + 0.1):
        b.box(u, -0.35, 0.0, 0.3, 0.18, 0.45, '#2B2622', sw=0.4)
    ctl = b.box(W + 0.15, 1.6, 0, 0.12, 0.12, 1.1, '#3A3F44', sw=0.3)
    c = b.box(W + 0.05, 1.55, 1.1, 0.3, 0.2, 0.35, '#E8B923', sw=0.4)
    b.fq(c, 0.05, 0.08, 0.25, 0.28, '#2B2622', raw=True)


def waiting_lane(b):
    L, D = 18.0, 4.0
    b.floorq(0, 0, L, D, '#5E6268', op=0.55)
    for v in (0.15, D - 0.3):
        for k in range(18):
            b.floorq(k * 1.0 + 0.1, v, k * 1.0 + 0.6, v + 0.15, '#FFFFFF', op=0.9)
    for k in range(3):
        b.floorq(1.0 + k * 0.0, 1.2, 1.2, D - 1.2, '#FFFFFF', op=0.8)
    for (u, t) in ((2.0, 'arrow'), (10.0, 'arrow')):
        b.floorq(u, 1.7, u + 2.0, 2.3, '#FFFFFF', op=0.8)
        b.raw(E.poly([b.p(u + 2.0, 1.4, 0), b.p(u + 2.8, 2.0, 0), b.p(u + 2.0, 2.6, 0)], '#FFFFFF', None, 0, 0.8))
    for u in (L - 1.2,):
        b.box(u, 0.6, 0, 0.5, 0.25, 0.25, YEL)
        b.box(u, D - 0.85, 0, 0.5, 0.25, 0.25, YEL)
    post = b.box(L - 0.4, -0.3, 0, 0.1, 0.1, 2.4, '#3A3F44', sw=0.3)
    s = b.box(L - 1.2, -0.28, 1.9, 0.9, 0.04, 0.6, '#2C6FB0', sw=0.4)
    b.fq(s, 0.1, 0.12, 0.8, 0.48, '#FFFFFF', raw=True)
    b.fq(s, 0.2, 0.2, 0.7, 0.4, '#2C6FB0', raw=True)


def gatehouse(b):
    L, D = 3.0, 2.5
    b.box(-0.1, -0.1, 0, L + 0.2, D + 0.2, 0.15, '#9AA3AA', sw=0.4)
    h = b.box(0, 0, 0.15, L, D, 2.5, '#E7EAEC')
    b.fq(h, 0.2, 0.9, L - 0.9, 2.1, '#2A3A44', stroke=INK, raw=True)
    b.fq(h, 0.25, 0.95, L - 0.95, 2.05, '#9FD3E0', raw=True)
    b.fq(h, L - 0.75, 0.0, L - 0.15, 2.1, '#3E6FA8', stroke=INK)
    b.sq(h, 0.2, 0.9, D - 0.2, 2.1, '#2A3A44', stroke=INK, raw=True)
    b.sq(h, 0.25, 0.95, D - 0.25, 2.05, '#9FD3E0', raw=True)
    b.fq(h, 0, 2.2, L, 2.5, '#2E8C80')
    roof = b.box(-0.25, -0.25, 2.65, L + 0.5, D + 0.5, 0.2, '#3A3F44')
    b.box(L + 0.2, 0.9, 0, 0.35, 0.35, 1.05, '#E8B923')
    arm = b.box(L + 0.3, 1.0, 0.95, 0.12, 4.0, 0.1, '#FFFFFF', sw=0.4)
    for k in range(5): b.sq(arm, 0.2 + k * 0.8, 0.0, 0.6 + k * 0.8, 0.1, '#C8402E', raw=True)
    for k in range(5): b.tq(arm, 0.0, 0.2 + k * 0.8, 0.12, 0.6 + k * 0.8, '#C8402E')
    b.person(1.0, 1.2, 0.15, dept='log', pose='stand', hair=3, skin=2, hat='cap')


def wall_section(b):
    L, D, Hh = 4.0, 0.25, 3.2
    w = b.box(0, 0, 0, L, D, Hh, '#E6DCCB')
    b.fq(w, 0, 0, L, 0.25, '#B9AE98')
    b.fq(w, 0.3, 1.0, 2.1, 2.3, '#2A3A44', stroke=INK, raw=True)
    b.fq(w, 0.36, 1.06, 2.04, 2.24, '#9FD3E0', raw=True)
    b.fq(w, 1.18, 1.06, 1.22, 2.24, '#E6DCCB', raw=True)
    b.fq(w, 2.6, 0.0, 3.6, 2.15, '#3E6FA8', stroke=INK, raw=True)
    b.fq(w, 3.42, 0.95, 3.5, 1.1, '#C3CACF', raw=True)
    b.fq(w, 2.85, 1.3, 3.35, 1.9, '#9FD3E0', raw=True)
    sign = b.fq(w, 2.75, 2.35, 3.45, 2.65, '#4CB050', raw=True)
    b.box(0, 0, Hh, L, D, 0.05, '#C9BFAE', sw=0.4)


def walkway(b):
    b.floorq(0, 0, 2.0, 2.0, '#4C9A5A', op=0.55)
    for v in (0.05, 1.8): b.floorq(0, v, 2.0, v + 0.15, '#FFFFFF', op=0.95)
    for (u, v) in ((0.4, 0.65), (0.75, 1.0), (1.2, 0.65), (1.55, 1.0)):
        b.ell(u, v, 0, 0.09, '#FFFFFF', op=0.9)
        b.ell(u + 0.12, v, 0, 0.05, '#FFFFFF', op=0.9)


def crossing(b):
    b.floorq(0, 0, 2.0, 2.0, '#5E6268', op=0.35)
    for v in (0.0, 1.88): b.floorq(0, v, 2.0, v + 0.12, YEL)
    for k in range(5):
        b.floorq(0.1 + k * 0.4, 0.25, 0.3 + k * 0.4, 1.75, '#FFFFFF', op=0.95)


# ===================================================================== overhead crane
def overhead_crane():
    """18 m span bridge crane over a 12 m runway: runways along x, bridge spans y."""
    return M.crane(0.2, 11.8, 0.3, 17.7, bx=5.0, ty=8.0, hook_z=3.4, load=True)


# ===================================================================== rooms (2 x 2 m kits)
def k_table_chairs(b, top='#E9E4DA'):
    for (u, v) in ((0.55, 0.1), (1.05, 0.1)):
        b.box(u, v, 0, 0.42, 0.42, 0.45, '#2E8C80', sw=0.3); b.box(u, v, 0.45, 0.42, 0.06, 0.4, '#2E8C80', sw=0.3)
    for (u, v) in ((0.15, 0.3), (0.15, 0.95)):
        pass
    for (u, v) in ((0.45, 0.6), (1.45, 0.6), (0.45, 1.2), (1.45, 1.2)):
        b.box(u - 0.02, v - 0.02, 0, 0.04, 0.04, 0.72, '#7E878E', sw=0.2)
    t = b.box(0.4, 0.55, 0.72, 1.2, 0.8, 0.05, top)
    b.cyl(0.75, 0.85, 0.77, 0.05, 0.1, '#FFFFFF', sw=0.3)
    b.cyl(1.25, 0.95, 0.77, 0.05, 0.1, '#D9412E', sw=0.3)
    for (u, v) in ((0.55, 1.45), (1.05, 1.45)):
        b.box(u, v, 0, 0.42, 0.42, 0.45, '#2E8C80', sw=0.3); b.box(u, v + 0.36, 0.45, 0.42, 0.06, 0.4, '#2E8C80', sw=0.3)


def k_kitchen(b):
    c = b.box(0.1, 0.1, 0, 1.2, 0.6, 0.9, '#E7EAEC')
    for k in range(2): b.fq(c, 0.05 + k * 0.6, 0.1, 0.55 + k * 0.6, 0.8, '#D3D8DB', stroke=INK, sw=0.3)
    b.box(0.05, 0.05, 0.9, 1.3, 0.7, 0.04, '#5C656C', sw=0.3)
    b.box(0.6, 0.2, 0.94, 0.4, 0.35, 0.02, '#B9C0C6', sw=0.3)
    b.box(0.2, 0.2, 0.94, 0.3, 0.25, 0.3, '#2B2622', sw=0.3)
    f = b.box(1.4, 0.1, 0, 0.55, 0.6, 1.8, '#3A3F44')
    b.fq(f, 0.08, 0.15, 0.47, 1.65, '#1F2A33', stroke=INK, sw=0.3)
    for k in range(4):
        for j in range(3):
            b.fq(f, 0.1 + j * 0.12, 0.9 + k * 0.18, 0.2 + j * 0.12, 1.02 + k * 0.18, ['#D9412E', '#F2C21B', '#2C6FB0', '#4C9A5A'][(k + j) % 4], raw=True)
    b.fq(f, 0.1, 0.25, 0.45, 0.45, '#5C656C', raw=True)
    bin_ = b.box(0.2, 1.4, 0, 0.4, 0.4, 0.7, '#4C9A5A', sw=0.4)


def k_lockers(b):
    for k in range(4):
        lk = b.box(0.05 + k * 0.48, 0.05, 0, 0.48, 0.5, 1.85, ['#2E8C80', '#3E6FA8'][k % 2], sw=0.5)
        for j in range(3): b.fq(lk, 0.12, 1.45 + j * 0.08, 0.36, 1.48 + j * 0.08, '#1E2A30', raw=True)
        b.fq(lk, 0.36, 0.9, 0.42, 1.05, '#C3CACF', raw=True)
    for u in (0.3, 1.6): b.box(u, 1.0, 0, 0.06, 0.35, 0.42, '#7E878E', sw=0.2)
    b.box(0.2, 1.0, 0.42, 1.6, 0.35, 0.05, WOOD, sw=0.4)


def k_ppe(b):
    rack = b.box(0.1, 0.1, 0, 1.6, 0.3, 1.7, '#8F989F', sw=0.4)
    for k in range(5):
        b.fq(rack, 0.1 + k * 0.3, 0.9, 0.3 + k * 0.3, 1.5, ['#F2C21B', '#E07B2A', '#F2C21B', '#B5E61D', '#F2C21B'][k], raw=True)
        b.fq(rack, 0.12 + k * 0.3, 1.52, 0.28 + k * 0.3, 1.62, '#FFFFFF', raw=True)
    b.box(0.1, 0.1, 0.0, 1.6, 0.35, 0.08, '#5C656C', sw=0.3)
    for k in range(5): b.box(0.15 + k * 0.3, 0.15, 0.08, 0.2, 0.25, 0.18, '#2B2622', sw=0.2)
    disp = b.box(0.2, 1.3, 0, 0.5, 0.4, 1.1, '#E7EAEC', sw=0.4)
    b.fq(disp, 0.08, 0.6, 0.42, 0.95, '#4CB050', raw=True)


def k_clock(b):
    post = b.box(0.9, 0.9, 0, 0.2, 0.2, 1.1, '#3A3F44', sw=0.4)
    t = b.box(0.85, 0.85, 1.1, 0.3, 0.3, 0.35, '#E7EAEC', sw=0.4)
    b.fq(t, 0.05, 0.12, 0.25, 0.3, '#1F2A33', raw=True)
    b.fq(t, 0.08, 0.15, 0.22, 0.27, '#7ED37E', raw=True)
    nb = b.box(0.1, 0.1, 0.9, 1.6, 0.06, 1.0, '#C99A5E')
    for (u, z, c) in ((0.15, 0.1, '#FFFFFF'), (0.6, 0.2, '#F2C21B'), (1.1, 0.12, '#FFFFFF'), (0.35, 0.55, '#9FD3E0'), (0.95, 0.55, '#FFFFFF')):
        b.fq(nb, u, z, u + 0.35, z + 0.35, c, raw=True)
    mat = b.floorq(0.3, 1.2, 1.7, 1.9, '#3A3F44', op=0.7)


def k_bench_coats(b):
    for u in (0.2, 1.6): b.box(u, 0.15, 0, 0.06, 0.35, 0.42, '#7E878E', sw=0.2)
    b.box(0.1, 0.15, 0.42, 1.7, 0.35, 0.05, WOOD, sw=0.4)
    b.cyl(1.5, 1.5, 0, 0.2, 0.04, '#3A3F44', sw=0.3)
    b.cyl(1.5, 1.5, 0.04, 0.03, 1.75, '#3A3F44', sw=0.3)
    for (du, dv, c) in ((-0.12, 0.05, '#2E8C80'), (0.1, -0.05, '#F2C21B'), (0.0, 0.12, '#3E6FA8')):
        b.box(1.5 + du - 0.12, 1.5 + dv - 0.08, 0.9, 0.24, 0.16, 0.75, c, sw=0.3)


def k_firstaid(b):
    for (u, v) in ((0.15, 0.2), (1.85, 0.2), (0.15, 0.85), (1.85, 0.85)):
        b.box(u, v, 0, 0.05, 0.05, 0.65, '#9AA3AA', sw=0.2)
    c = b.box(0.1, 0.15, 0.65, 1.85, 0.8, 0.12, '#4C9A8A')
    b.box(0.1, 0.15, 0.77, 0.5, 0.8, 0.08, '#E9F2EE', sw=0.3)
    b.box(0.6, 0.15, 0.77, 1.35, 0.8, 0.01, '#FFFFFF', sw=0.2)
    cab = b.box(0.2, 1.4, 0.9, 0.7, 0.25, 0.7, '#FFFFFF')
    b.fq(cab, 0.25, 0.2, 0.45, 0.5, '#2E9E4E', raw=True)
    b.fq(cab, 0.2, 0.3, 0.5, 0.4, '#2E9E4E', raw=True)
    b.box(1.2, 1.3, 0, 0.55, 0.4, 0.75, '#E7EAEC', sw=0.4)


def k_eyewash(b):
    sink = b.box(0.1, 0.1, 0, 0.7, 0.5, 0.85, '#E7EAEC')
    b.box(0.15, 0.15, 0.85, 0.6, 0.4, 0.05, '#B9C0C6', sw=0.3)
    b.cyl(0.45, 0.3, 0.9, 0.04, 0.3, '#B9C0C6', sw=0.3)
    b.box(0.43, 0.08, 0.9, 0.05, 0.03, 0.5, '#9AA3AA', sw=0.3)
    sign = b.box(0.1, 0.1, 1.4, 0.7, 0.03, 0.5, '#2E9E4E', sw=0.4)
    b.fq(sign, 0.25, 0.1, 0.45, 0.4, '#FFFFFF', raw=True)
    b.fq(sign, 0.15, 0.2, 0.55, 0.3, '#FFFFFF', raw=True)
    b.cyl(1.4, 0.4, 0, 0.12, 1.0, '#2E9E4E', sw=0.4)
    b.box(1.25, 0.25, 1.0, 0.3, 0.3, 0.08, YEL, sw=0.3)
    b.box(0.6, 1.2, 0, 0.46, 0.46, 0.45, '#3E6FA8', sw=0.3); b.box(0.6, 1.6, 0.45, 0.46, 0.06, 0.4, '#3E6FA8', sw=0.3)


def k_desk(b, chairs=1):
    for u in (0.04, 1.5):
        b.box(u + 0.1, 0.15, 0, 0.06, 0.7, 0.72, '#9AA3AA', sw=0.4)
    b.box(0.2, 0.15, 0.1, 1.4, 0.03, 0.55, '#C9CED2', sw=0.3)
    b.box(0.1, 0.1, 0.72, 1.6, 0.8, 0.04, '#EDEBE6')
    for u in (0.35, 0.95):
        m = b.box(u, 0.22, 0.76, 0.5, 0.05, 0.32, '#23272B'); b.fq(m, 0.03, 0.04, 0.47, 0.29, '#6BA9CC', raw=True)
    b.box(0.6, 0.5, 0.76, 0.5, 0.15, 0.02, '#3A3F44', sw=0.3)
    b.cyl(1.45, 0.4, 0.76, 0.05, 0.1, '#E9ECEE', sw=0.3)
    b.box(0.65, 1.05, 0, 0.5, 0.5, 0.06, '#2B2E33', sw=0.3)
    b.cyl(0.9, 1.3, 0.06, 0.04, 0.38, '#3A3F44', sw=0.3)
    b.box(0.65, 1.05, 0.44, 0.5, 0.5, 0.08, '#2B2E33', sw=0.3)
    b.box(0.65, 1.5, 0.5, 0.5, 0.06, 0.55, '#2B2E33', sw=0.3)


def k_manager_desk(b):
    """A wooden desk with drawers, a lamp and two visitor chairs, so the manager's office never looks like a planner's."""
    b.box(0.15, 0.95, 0, 1.6, 0.1, 0.72, '#7A5230', sw=0.4)
    for u in (0.15, 1.3):
        d = b.box(u, 0.35, 0, 0.45, 0.6, 0.72, '#9C7140', sw=0.4)
        for k in range(3): b.fq(d, 0.05, 0.06 + k * 0.22, 0.4, 0.24 + k * 0.22, '#B88A55', stroke=INK, sw=0.3)
    b.box(0.05, 0.25, 0.72, 1.8, 0.85, 0.07, '#7A5230')
    b.box(0.55, 0.45, 0.79, 0.75, 0.45, 0.01, '#2E6B57', sw=0.3)
    m = b.box(0.7, 0.5, 0.8, 0.45, 0.04, 0.28, '#23272B'); b.fq(m, 0.03, 0.03, 0.42, 0.25, '#6BA9CC', raw=True)
    b.box(0.2, 0.5, 0.79, 0.25, 0.32, 0.1, '#FFFFFF', sw=0.3)
    b.cyl(1.6, 0.5, 0.79, 0.09, 0.03, '#C99A2E', sw=0.3)
    b.cyl(1.6, 0.5, 0.82, 0.02, 0.3, '#C99A2E', sw=0.2)
    b.cyl(1.6, 0.5, 1.1, 0.15, 0.12, '#2E8C80', sw=0.3)
    for u in (0.25, 1.2):
        b.box(u, 1.35, 0, 0.45, 0.45, 0.42, '#5C4A6E', sw=0.3)
        b.box(u, 1.74, 0.42, 0.45, 0.07, 0.42, '#5C4A6E', sw=0.3)


def k_whiteboard(b):
    for u in (0.2, 1.7):
        b.box(u, 0.3, 0, 0.06, 0.3, 0.06, '#5C656C', sw=0.3)
        b.box(u, 0.42, 0.06, 0.04, 0.04, 1.8, '#5C656C', sw=0.3)
    wb = b.box(0.15, 0.4, 0.8, 1.65, 0.05, 1.0, '#FFFFFF')
    for k in range(4):
        b.fq(wb, 0.15, 0.15 + k * 0.2, 1.5, 0.2 + k * 0.2, '#C3CACF', raw=True)
    for (u, z, c) in ((0.2, 0.7, '#F2C21B'), (0.55, 0.5, '#9FD3E0'), (0.95, 0.72, '#F2C21B'), (1.2, 0.3, '#FFB0A0')):
        b.fq(wb, u, z, u + 0.22, z + 0.18, c, raw=True)
    k_mini_table(b, 0.6, 1.2)


def k_mini_table(b, u, v):
    b.cyl(u + 0.4, v + 0.3, 0, 0.04, 0.72, '#7E878E', sw=0.2)
    b.cyl(u + 0.4, v + 0.3, 0.72, 0.4, 0.04, '#E9E4DA', sw=0.4)


def k_bookcase(b):
    bc = b.box(0.1, 0.1, 0, 1.2, 0.35, 1.9, '#9C7140')
    for k in range(4):
        z = 0.1 + k * 0.45
        b.fq(bc, 0.05, z, 1.15, z + 0.35, '#5C4A33', raw=True)
        for j in range(7):
            b.fq(bc, 0.08 + j * 0.15, z, 0.2 + j * 0.15, z + 0.28 - (j % 3) * 0.03, ['#C8402E', '#3E6FA8', '#E9E1CC', '#2E8C80'][(j + k) % 4], raw=True)
    f = b.box(1.45, 0.1, 0, 0.45, 0.6, 1.3, '#8F989F')
    for k in range(3): b.fq(f, 0.05, 0.1 + k * 0.4, 0.4, 0.4 + k * 0.4, '#A3ABB1', stroke=INK, sw=0.3)
    for (u, v) in ((0.4, 1.2), (1.1, 1.2)):
        b.box(u, v, 0, 0.5, 0.5, 0.45, '#5C4A6E', sw=0.3); b.box(u, v, 0.45, 0.5, 0.08, 0.45, '#5C4A6E', sw=0.3)
    pot = b.box(1.45, 1.45, 0, 0.4, 0.4, 0.4, '#B88A55', sw=0.4)
    for (dx, dy, r) in ((0.2, 0.2, 0.3), (0.12, 0.28, 0.22), (0.3, 0.15, 0.22)):
        b.cyl(1.45 + dx, 1.45 + dy, 0.4 + r, r * 0.9, 0.25, '#5E9E4E', sw=0.4)


def k_training(b):
    for row in range(2):
        v = 0.2 + row * 0.95
        for (u, w) in ((0.1, 1.8),):
            for uu in (u + 0.05, u + w - 0.1):
                b.box(uu, v, 0, 0.05, 0.45, 0.72, '#7E878E', sw=0.2)
            t = b.box(u, v, 0.72, w, 0.45, 0.04, '#E9E4DA')
            for k in range(2):
                lp = b.box(u + 0.3 + k * 0.85, v + 0.05, 0.76, 0.35, 0.25, 0.02, '#3A3F44', sw=0.3)
                sc = b.box(u + 0.3 + k * 0.85, v + 0.05, 0.78, 0.35, 0.02, 0.22, '#23272B', sw=0.3)
            for k in range(2):
                b.box(u + 0.3 + k * 0.85, v + 0.55, 0, 0.4, 0.4, 0.45, '#E07A2E', sw=0.3)
                b.box(u + 0.3 + k * 0.85, v + 0.89, 0.45, 0.4, 0.06, 0.4, '#E07A2E', sw=0.3)


def k_screen(b):
    for u in (0.3, 1.6):
        b.box(u, 0.25, 0, 0.3, 0.3, 0.04, '#3A3F44', sw=0.3)
        b.box(u + 0.12, 0.37, 0.04, 0.05, 0.05, 1.8, '#3A3F44', sw=0.3)
    scr = b.box(0.2, 0.38, 0.9, 1.7, 0.04, 1.0, '#23272B')
    b.fq(scr, 0.05, 0.05, 1.65, 0.95, '#3E7BB8', raw=True)
    b.fq(scr, 0.2, 0.6, 0.9, 0.8, '#FFFFFF', raw=True)
    for k in range(3): b.fq(scr, 0.2, 0.15 + k * 0.13, 1.4 - k * 0.2, 0.2 + k * 0.13, '#BFE6EF', raw=True)
    lec = b.box(1.2, 1.3, 0, 0.5, 0.45, 1.1, '#9C7140')
    b.box(1.15, 1.25, 1.1, 0.6, 0.55, 0.05, '#7A5A36', sw=0.3)


def k_board(b):
    for u in (0.15, 1.75):
        b.box(u, 0.2, 0, 0.08, 0.08, 2.0, '#3A3F44', sw=0.3)
    bd = b.box(0.1, 0.25, 0.9, 1.8, 0.05, 1.05, '#FFFFFF')
    for r in range(4):
        for c in range(5):
            col = ['#4CB050', '#4CB050', '#F2C21B', '#D9412E'][(r * 5 + c) % 7 % 4]
            b.fq(bd, 0.1 + c * 0.34, 0.1 + r * 0.24, 0.38 + c * 0.34, 0.28 + r * 0.24, col, raw=True)
    hdr = b.box(0.1, 0.25, 1.95, 1.8, 0.05, 0.15, '#2E8C80', sw=0.3)
    b.floorq(0.3, 0.9, 1.7, 1.9, YEL, op=0.0, stroke=YEL, sw=1.2)
    b.cyl(1.0, 1.4, 0, 0.04, 1.05, '#7E878E', sw=0.2)
    b.cyl(1.0, 1.4, 1.05, 0.35, 0.04, '#E9E4DA', sw=0.4)


def k_qc_plate(b):
    b.box(0.2, 0.2, 0.0, 1.4, 0.8, 0.7, '#4A525A')
    g = b.box(0.1, 0.1, 0.7, 1.6, 1.0, 0.18, '#5E666C')
    b.tq(g, 0.05, 0.05, 1.55, 0.95, '#6E777E')
    b.box(0.5, 0.5, 0.88, 0.1, 0.1, 0.6, '#B8C1C7', sw=0.3)
    b.box(0.45, 0.45, 1.3, 0.2, 0.25, 0.12, '#3A3F44', sw=0.3)
    b.box(1.0, 0.4, 0.88, 0.4, 0.3, 0.12, '#3E6FA8', sw=0.3)
    cab = b.box(0.1, 1.4, 0, 1.0, 0.5, 1.0, '#8F989F')
    for k in range(4): b.fq(cab, 0.05, 0.08 + k * 0.22, 0.95, 0.26 + k * 0.22, '#A3ABB1', stroke=INK, sw=0.3)


def k_microscope(b):
    for u in (0.15, 1.75):
        for v in (0.15, 0.85):
            b.box(u, v, 0, 0.06, 0.06, 0.86, '#9AA3AA', sw=0.3)
    b.box(0.1, 0.1, 0.86, 1.8, 0.85, 0.05, '#E9EDF0')
    b.box(0.3, 0.3, 0.91, 0.3, 0.25, 0.05, '#3A3F44', sw=0.3)
    b.box(0.4, 0.35, 0.96, 0.08, 0.08, 0.35, '#3A3F44', sw=0.3)
    b.cyl(0.44, 0.48, 1.25, 0.05, 0.12, '#2B2622', sw=0.3)
    ht = b.box(1.2, 0.25, 0.91, 0.45, 0.4, 0.55, '#3E6FA8', sw=0.4)
    b.fq(ht, 0.08, 0.3, 0.37, 0.48, '#1F2A33', raw=True)
    b.box(0.8, 1.2, 0, 0.45, 0.45, 0.5, '#2B2E33', sw=0.3)


def k_rework(b):
    for u in (0.12, 1.75):
        for v in (0.12, 0.75):
            b.box(u, v, 0, 0.07, 0.07, 0.86, '#5C656C', sw=0.4)
    b.box(0.05, 0.05, 0.86, 1.85, 0.85, 0.08, '#B88A55')
    b.box(0.15, 0.3, 0.94, 0.3, 0.3, 0.2, '#3E6FA8', sw=0.4)
    b.cyl(1.0, 0.45, 0.94, 0.18, 0.3, '#2E7A6B')
    b.box(1.3, 0.3, 0.94, 0.35, 0.3, 0.2, '#596370', sw=0.4)
    peg = b.box(0.05, 0.05, 0.94, 1.85, 0.04, 0.9, '#9AA3AA')
    for i in range(6):
        b.fq(peg, 0.15 + i * 0.28, 0.4, 0.25 + i * 0.28, 0.7, ['#D9412E', '#3A3F44', '#2C6FB0'][i % 3], raw=True)
    for k in range(3):
        t = b.box(0.2 + k * 0.55, 1.25, 0, 0.5, 0.4, 0.3, '#C8402E', sw=0.4)
        b.fq(t, 0.1, 0.12, 0.4, 0.2, '#FFFFFF', raw=True)


def k_tote_rack(b):
    r = b.box(0.1, 0.2, 0, 1.6, 0.6, 0.04, '#8F989F', sw=0.3)
    for u in (0.1, 1.66):
        b.box(u, 0.2, 0, 0.04, 0.6, 1.6, '#8F989F', sw=0.3)
    for k in range(3):
        z = 0.1 + k * 0.5
        b.box(0.1, 0.2, z, 1.6, 0.6, 0.03, '#AEB6BC', sw=0.3)
        for j in range(3):
            b.box(0.15 + j * 0.52, 0.25, z + 0.03, 0.48, 0.5, 0.25, '#C8402E' if k == 0 else '#F2C21B', sw=0.3)
    s = b.box(0.5, 0.82, 1.62, 0.8, 0.02, 0.25, '#C8402E', sw=0.3)
    b.fq(s, 0.08, 0.06, 0.72, 0.19, '#FFFFFF', raw=True)


def k_maint_bench(b):
    for u in (0.1, 1.8):
        b.box(u, 0.15, 0, 0.08, 0.7, 0.86, '#3A3F44', sw=0.4)
    b.box(0.05, 0.1, 0.86, 1.9, 0.8, 0.08, '#596370')
    b.box(0.2, 0.15, 0.94, 0.3, 0.25, 0.25, '#2C6FB0', sw=0.4)
    b.box(0.25, 0.22, 1.19, 0.2, 0.1, 0.05, '#3A3F44', sw=0.3)
    b.box(0.8, 0.3, 0.94, 0.6, 0.35, 0.3, '#5C656C', sw=0.4)
    b.cyl(1.6, 0.5, 0.94, 0.12, 0.2, '#C8402E', sw=0.4)
    peg = b.box(0.05, 0.1, 0.94, 1.9, 0.04, 1.0, '#9AA3AA')
    for i in range(7):
        b.fq(peg, 0.12 + i * 0.26, 0.45, 0.2 + i * 0.26, 0.8, ['#D9412E', '#3A3F44', '#2C6FB0', '#F2C21B'][i % 4], raw=True)
    b.box(0.6, 1.2, 0, 0.6, 0.5, 0.06, '#5F7F6A')
    b.cyl(0.9, 1.3, 0.06, 0.05, 1.5, '#9AA3AA')
    b.box(0.7, 1.15, 1.25, 0.4, 0.4, 0.35, '#6E8F78')


def k_spares(b):
    M.tool_cabinet  # noqa
    c = b.box(0.1, 0.1, 0.1, 1.2, 0.6, 1.0, '#C8402E')
    for k in range(6): b.fq(c, 0.06, 0.08 + k * 0.15, 1.14, 0.2 + k * 0.15, shade('#C8402E', 0.88), stroke=INK, sw=0.3)
    b.box(0.1, 0.1, 1.1, 1.2, 0.6, 0.04, '#5C656C', sw=0.4)
    for u in (0.2, 1.1): b.wheel(u, 0.7, 0, 0.05)
    for (u, c2) in ((1.55, '#2E7A6B'), (1.8, '#5C656C')):
        b.cyl(u, 1.3, 0, 0.11, 1.4, c2, sw=0.4)
        b.cyl(u, 1.3, 1.4, 0.04, 0.12, '#3A3F44', sw=0.3)
    b.box(1.35, 1.05, 0, 0.65, 0.5, 0.12, '#3A3F44', sw=0.3)
    for k in range(2):
        b.box(0.2 + k * 0.5, 1.2, 0, 0.45, 0.45, 0.35, '#596370', sw=0.3)


def k_bins(b, n=2):
    for i in range(n):
        for k in range(5):
            z = 0.1 + k * 0.38
            b.box(0.1 + i * 0.95, 0.15, z, 0.9, 0.45, 0.03, '#AEB6BC', sw=0.3)
            for j in range(3):
                b.box(0.13 + i * 0.95 + j * 0.29, 0.18, z + 0.03, 0.26, 0.39, 0.18, ['#2C6FB0', '#F2C21B', '#D9412E'][(j + k + i) % 3], sw=0.25)
        for u in (0.1, 0.95):
            b.box(u + i * 0.95, 0.15, 0, 0.04, 0.45, 2.0, '#8F989F', sw=0.3)
    c = b.box(0.5, 1.2, 0.1, 1.2, 0.6, 1.0, '#3E6FA8')
    for k in range(6): b.fq(c, 0.06, 0.08 + k * 0.15, 1.14, 0.2 + k * 0.15, shade('#3E6FA8', 0.88), stroke=INK, sw=0.3)


def k_counter(b):
    w = b.box(0.05, 0.6, 0, 1.9, 0.12, 2.2, '#DCD3C2')
    b.fq(w, 0.4, 1.0, 1.5, 1.9, '#2A3A44', stroke=INK, raw=True)
    b.fq(w, 0.45, 1.05, 1.45, 1.85, '#9FD3E0', op=0.6, raw=True)
    b.box(0.3, 0.72, 0.95, 1.4, 0.4, 0.05, WOOD, sw=0.4)
    b.box(1.2, 0.85, 1.0, 0.3, 0.25, 0.2, '#23272B', sw=0.3)
    for k in range(2):
        b.box(0.2 + k * 0.9, 0.05, 0, 0.8, 0.45, 1.2, '#8F989F', sw=0.4)
        for j in range(5): b.fq((0.2 + k * 0.9, 0.05, 0, 0.8, 0.45, 1.2), 0.05, 0.1 + j * 0.22, 0.75, 0.26 + j * 0.22, '#A3ABB1', stroke=INK, sw=0.25)


def k_inspect(b):
    for u in (0.15, 1.75):
        for v in (0.15, 0.85):
            b.box(u, v, 0, 0.06, 0.06, 0.86, '#9AA3AA', sw=0.3)
    t = b.box(0.1, 0.1, 0.86, 1.8, 0.85, 0.05, '#E9EDF0')
    bx = b.box(0.3, 0.25, 0.91, 0.55, 0.45, 0.35, CARD, sw=0.4)
    b.tq(bx, 0.0, 0.0, 0.55, 0.45, '#BE8F57')
    b.box(1.1, 0.3, 0.91, 0.5, 0.4, 0.04, '#3A3F44', sw=0.3)
    b.box(1.15, 0.6, 0.91, 0.3, 0.05, 0.25, '#23272B', sw=0.3)
    cb = b.box(0.95, 0.75, 0.91, 0.25, 0.18, 0.02, '#E9E1CC', sw=0.2)
    sc = b.box(0.3, 1.25, 0, 0.6, 0.6, 0.08, '#5C656C', sw=0.3)
    b.box(0.95, 1.4, 0, 0.08, 0.08, 1.0, '#3A3F44', sw=0.3)
    b.box(0.9, 1.35, 1.0, 0.25, 0.2, 0.15, '#23272B', sw=0.3)


def k_awaiting(b):
    b.floorq(0.05, 0.05, 1.95, 1.95, YEL, op=0.35)
    for k in range(8):
        b.floorq(0.05 + k * 0.24, 0.05, 0.15 + k * 0.24, 1.95, '#2B2622', op=0.25)
    pallet(b, 0.4, 0.2, 0.0, 'boxes', L=1.2, D=1.0)
    tag = b.box(0.8, 1.19, 0.5, 0.4, 0.02, 0.3, '#F2C21B', sw=0.3)
    b.fq(tag, 0.05, 0.05, 0.35, 0.25, '#2B2622', raw=True)
    b.box(1.6, 1.4, 0, 0.3, 0.3, 0.7, '#F2C21B', sw=0.4)


def k_kitting(b):
    for k in range(2):
        u0 = 0.15 + k * 0.95
        for (u, v) in ((u0, 0.2), (u0 + 0.75, 0.2), (u0, 1.0), (u0 + 0.75, 1.0)):
            b.wheel(u + 0.03, v + 0.05, 0, 0.06)
        for lvl in range(3):
            z = 0.15 + lvl * 0.5
            b.box(u0, 0.2, z, 0.8, 0.85, 0.03, '#AEB6BC', sw=0.3)
            for j in range(2):
                b.box(u0 + 0.03 + j * 0.39, 0.25, z + 0.03, 0.36, 0.75, 0.22, ['#2C6FB0', '#4C9A5A', '#F2C21B'][(lvl + j + k) % 3], sw=0.25)
        for (u, v) in ((u0, 0.2), (u0 + 0.77, 0.2), (u0, 1.02), (u0 + 0.77, 1.02)):
            b.box(u, v, 0.1, 0.03, 0.03, 1.45, '#5C656C', sw=0.2)
        b.box(u0 + 0.2, 1.02, 1.55, 0.4, 0.02, 0.15, '#FFFFFF', sw=0.2)


def k_kit_table(b):
    for u in (0.15, 1.75):
        for v in (0.15, 0.85):
            b.box(u, v, 0, 0.06, 0.06, 0.86, '#5C656C', sw=0.3)
    b.box(0.1, 0.1, 0.86, 1.8, 0.85, 0.05, '#C9A06B')
    for j in range(4):
        tray = b.box(0.18 + j * 0.42, 0.2, 0.91, 0.38, 0.6, 0.06, ['#2C6FB0', '#4C9A5A', '#2C6FB0', '#E07A2E'][j], sw=0.3)
        for i in range(2): b.box(0.22 + j * 0.42, 0.3 + i * 0.25, 0.97, 0.12, 0.12, 0.06, '#9AA3AA', sw=0.2)
    b.box(0.1, 0.1, 0.91, 1.8, 0.04, 0.9, '#9AA3AA')
    for k in range(6): b.box(0.15 + k * 0.29, 0.06, 1.3, 0.25, 0.12, 0.18, ['#2C6FB0', '#F2C21B', '#D9412E'][k % 3], sw=0.2)
    b.box(0.6, 1.2, 0, 0.45, 0.45, 0.62, '#2B2E33', sw=0.3)


def k_skips(b):
    for k, (c, lab) in enumerate((('#3E6FA8', 'metal'), ('#4C9A5A', 'mixed'))):
        u0 = 0.1 + k * 0.95
        sk = b.box(u0, 0.15, 0.05, 0.85, 1.0, 0.8, c)
        b.tq(sk, 0.06, 0.06, 0.79, 0.94, shade(c, 0.6))
        for i in range(3): b.box(u0 + 0.12 + i * 0.22, 0.3 + i * 0.15, 0.6, 0.18, 0.25, 0.22, ['#9AA3AA', '#B9C0C6', '#7E878E'][i], sw=0.2)
        b.fq(sk, 0.2, 0.3, 0.65, 0.55, '#FFFFFF', raw=True)
    b.floorq(0.05, 1.4, 1.95, 1.95, YEL, op=0.4)
    for k in range(8): b.floorq(0.05 + k * 0.24, 1.4, 0.15 + k * 0.24, 1.95, '#2B2622', op=0.35)


def k_bins_cage(b):
    for k, c in enumerate(('#2E8C80', '#3A3F44', '#E07A2E')):
        bn = b.box(0.1 + k * 0.6, 0.15, 0, 0.55, 0.6, 1.05, c)
        b.box(0.08 + k * 0.6, 0.13, 1.05, 0.59, 0.64, 0.06, shade(c, 0.8), sw=0.4)
        b.wheel(0.2 + k * 0.6, 0.75, 0, 0.06)
    for (u, v) in ((0.1, 1.0), (1.85, 1.0), (0.1, 1.9), (1.85, 1.9)):
        b.box(u, v, 0, 0.05, 0.05, 1.6, '#5C656C', sw=0.3)
    for k in range(5):
        b.box(0.2 + k * 0.32, 1.1, 0, 0.3, 0.7, 0.18 + (k % 2) * 0.1, CARD, sw=0.3)
    b.box(0.1, 1.9, 0.05, 1.8, 0.03, 1.5, '#AEB6BC', op=0.3, sw=0.3)
    for k in range(10): b.ln([(0.1 + k * 0.18, 1.93, 0.05), (0.1 + k * 0.18, 1.93, 1.55)], '#5C656C', 0.5, op=0.7)


def k_esd(b):
    for u in (0.12, 1.75):
        for v in (0.12, 0.72):
            b.box(u, v, 0, 0.06, 0.06, 0.86, '#5C656C', sw=0.4)
    b.box(0.05, 0.05, 0.86, 1.85, 0.8, 0.06, '#3E7BB8')
    sh = b.box(0.05, 0.05, 1.3, 1.85, 0.25, 0.04, '#9AA3AA', sw=0.3)
    for u in (0.08, 1.85): b.box(u, 0.05, 0.92, 0.04, 0.04, 0.42, '#9AA3AA', sw=0.3)
    b.box(0.25, 0.3, 0.92, 0.35, 0.25, 0.12, '#3A3F44', sw=0.3)
    b.cyl(0.8, 0.4, 0.92, 0.08, 0.15, '#2B2622', sw=0.3)
    m = b.box(1.2, 0.12, 0.92, 0.5, 0.05, 0.32, '#23272B'); b.fq(m, 0.03, 0.04, 0.47, 0.29, '#6BA9CC', raw=True)
    b.box(0.6, 1.1, 0, 0.45, 0.45, 0.5, '#2B5E9E', sw=0.3); b.box(0.6, 1.5, 0.5, 0.45, 0.06, 0.45, '#2B5E9E', sw=0.3)
    for u in (0.55, 1.01): b.box(u, 0.05, 1.34, 0.04, 0.02, 0.16, '#9AA3AA', sw=0.3)
    sign = b.box(0.5, 0.05, 1.5, 0.6, 0.02, 0.3, '#F2C21B', sw=0.3)
    b.fq(sign, 0.2, 0.05, 0.4, 0.25, '#2B2622', raw=True)


def k_esd_rack(b):
    for u in (0.1, 1.66):
        b.box(u, 0.2, 0, 0.04, 0.6, 1.8, '#8F989F', sw=0.3)
    for k in range(4):
        z = 0.1 + k * 0.45
        b.box(0.1, 0.2, z, 1.6, 0.6, 0.03, '#AEB6BC', sw=0.3)
        for j in range(3):
            t = b.box(0.15 + j * 0.52, 0.25, z + 0.03, 0.48, 0.5, 0.22, '#2B2622', sw=0.3)
            b.fq(t, 0.18, 0.08, 0.3, 0.16, '#F2C21B', raw=True)
    io = b.box(0.6, 1.3, 0, 0.5, 0.3, 1.4, '#E7EAEC', sw=0.4)
    b.fq(io, 0.1, 1.0, 0.4, 1.25, '#3E7BB8', raw=True)
    b.floorq(0.1, 1.0, 1.9, 1.95, '#3E7BB8', op=0.0, stroke=YEL, sw=1.0)


ROOM_KITS = {
    'r00': (lambda b: k_table_chairs(b), k_kitchen),
    'r01': (k_lockers, k_ppe),
    'r02': (k_clock, k_bench_coats),
    'r03': (k_firstaid, k_eyewash),
    'r04': (k_desk, k_whiteboard),
    'r05': (k_manager_desk, k_bookcase),
    'r06': (k_training, k_screen),
    'r07': (k_board, lambda b: k_mini_table(b, 0.6, 0.6)),
    'r08': (k_qc_plate, k_microscope),
    'r09': (k_rework, k_tote_rack),
    'r10': (k_maint_bench, k_spares),
    'r11': (lambda b: k_bins(b, 2), k_counter),
    'r12': (k_inspect, k_awaiting),
    'r13': (k_kitting, k_kit_table),
    'r14': (k_skips, k_bins_cage),
    'r15': (k_esd, k_esd_rack),
}

# floor finish per room: (base colour, pattern, accent)
FINISHES = {
    'vinyl_warm': ('#E9D9BC', 'planks', '#D9C6A3'),
    'tile_blue': ('#C9D9E3', 'tiles', '#AFC3CF'),
    'entrance_mat': ('#BFB6A6', 'mat', '#3A3F44'),
    'clinic': ('#DCEDE6', 'tiles', '#C3DDD2'),
    'carpet_grey': ('#9AA0A6', 'carpet', '#8D9399'),
    'carpet_blue': ('#7F93AD', 'carpet', '#71859F'),
    'carpet_teal': ('#6FA39A', 'carpet', '#62958C'),
    'epoxy_marked': ('#B7BDB8', 'circle', '#E8B923'),
    'lab_white': ('#EEF0EE', 'tiles', '#DADFDC'),
    'epoxy_red_edge': ('#BFC3C0', 'edge', '#C8402E'),
    'epoxy_grey': ('#A9B0B2', 'speck', '#9AA1A3'),
    'epoxy_hatched': ('#C6C2B2', 'hatch', '#E8B923'),
    'epoxy_green': ('#A8C4AE', 'speck', '#97B39D'),
    'concrete_bund': ('#A7A49C', 'edge', '#E8B923'),
    'esd_speckle': ('#5F7FA3', 'speck', '#2B2622'),
}
ROOM_FINISH = {
    'r00': 'vinyl_warm', 'r01': 'tile_blue', 'r02': 'entrance_mat', 'r03': 'clinic', 'r04': 'carpet_grey',
    'r05': 'carpet_blue', 'r06': 'carpet_teal', 'r07': 'epoxy_marked', 'r08': 'lab_white', 'r09': 'epoxy_red_edge',
    'r10': 'epoxy_grey', 'r11': 'epoxy_grey', 'r12': 'epoxy_hatched', 'r13': 'epoxy_green', 'r14': 'concrete_bund',
    'r15': 'esd_speckle',
}


def finish_tile(b, name):
    base, pat, acc = FINISHES[name]
    b.floorq(0, 0, 2.0, 2.0, base)
    if pat == 'planks':
        for k in range(1, 8): b.floorq(0, k * 0.25 - 0.01, 2.0, k * 0.25 + 0.01, acc)
        for k in range(8): b.floorq(((k * 0.7) % 1.8) + 0.1, k * 0.25, ((k * 0.7) % 1.8) + 0.12, k * 0.25 + 0.25, acc)
    elif pat == 'tiles':
        for k in range(1, 4):
            b.floorq(k * 0.5 - 0.01, 0, k * 0.5 + 0.01, 2.0, acc)
            b.floorq(0, k * 0.5 - 0.01, 2.0, k * 0.5 + 0.01, acc)
    elif pat == 'mat':
        b.floorq(0.2, 0.2, 1.8, 1.8, acc, op=0.85)
        for k in range(7): b.floorq(0.3, 0.3 + k * 0.2, 1.7, 0.36 + k * 0.2, '#5C656C', op=0.8)
    elif pat == 'carpet':
        for k in range(10): b.floorq(0, k * 0.2, 2.0, k * 0.2 + 0.1, acc, op=0.6)
    elif pat == 'circle':
        b.ell(1.0, 1.0, 0, 0.75, acc, op=0.0, stroke=acc, sw=2.0)
    elif pat == 'edge':
        for (u0, v0, u1, v1) in ((0, 0, 2, 0.08), (0, 1.92, 2, 2), (0, 0, 0.08, 2), (1.92, 0, 2, 2)):
            b.floorq(u0, v0, u1, v1, acc, op=0.9)
    elif pat == 'hatch':
        for k in range(8): b.floorq(k * 0.25, 0, k * 0.25 + 0.1, 2.0, acc, op=0.45)
    elif pat == 'speck':
        import random
        r = random.Random(name)
        for _ in range(26):
            u, v = r.uniform(0.1, 1.9), r.uniform(0.1, 1.9)
            b.ell(u, v, 0, 0.025, acc, op=0.7)
