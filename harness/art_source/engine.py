"""Tiny isometric renderer: real-world metres -> SVG, with topological painter's sort."""
import math

A = 20.0   # px per metre along an iso axis (horizontal component)
V = 24.0   # px per metre of height
OX, OY = 1000.0, 230.0
INK = '#3A332D'
SQ2 = math.sqrt(2)


def set_origin(ox, oy, a=None, v=None):
    global OX, OY, A, V
    OX, OY = ox, oy
    if a: A = a
    if v: V = v


def P(x, y, z=0.0):
    return (OX + (x - y) * A, OY + (x + y) * A / 2 - z * V)


def fmt(ps):
    return ' '.join(f'{x:.1f},{y:.1f}' for x, y in ps)


def rgb(c):
    c = c.lstrip('#'); return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4))


def hexc(t):
    return '#%02X%02X%02X' % tuple(max(0, min(255, int(round(v)))) for v in t)


def shade(c, f):
    r = rgb(c)
    if f >= 1: return hexc(tuple(v + (255 - v) * (f - 1) for v in r))
    return hexc(tuple(v * f for v in r))


def poly(ps, fill, stroke=INK, sw=0.8, op=None, extra=''):
    o = f' fill-opacity="{op}"' if op is not None else ''
    s = f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round"' if stroke else ''
    return f'<polygon points="{fmt(ps)}" fill="{fill}"{o}{s}{extra}/>'


def line(ps, stroke=INK, sw=1.0, op=None, cap='round', dash=None):
    o = f' stroke-opacity="{op}"' if op is not None else ''
    d = f' stroke-dasharray="{dash}"' if dash else ''
    return f'<polyline points="{fmt(ps)}" fill="none" stroke="{stroke}" stroke-width="{sw}" stroke-linecap="{cap}" stroke-linejoin="round"{o}{d}/>'


class Item:
    def __init__(self, x0, x1, y0, y1, z0, z1, svg, key=None):
        self.x0, self.x1, self.y0, self.y1, self.z0, self.z1 = x0, x1, y0, y1, z0, z1
        self.svg = svg
        self.key = key if key is not None else (x0 + x1) / 2 + (y0 + y1) / 2 + z0 * 0.01
        cs = [P(x, y, z) for x in (x0, x1) for y in (y0, y1) for z in (z0, z1)]
        self.sx0 = min(c[0] for c in cs); self.sx1 = max(c[0] for c in cs)
        self.sy0 = min(c[1] for c in cs); self.sy1 = max(c[1] for c in cs)


class B:
    """Model builder in local coords: u = length axis, v = depth axis (front face at v=max), z up.
    front='y': u->x, v->y ; front='x': u->y, v->x. Visible faces: top, front (v=v+D), side (u=u+L)."""

    def __init__(self, ox, oy, front='y', z0=0.0):
        self.ox, self.oy, self.front, self.z0 = ox, oy, front, z0
        self.out = []
        self.bb = [1e9, -1e9, 1e9, -1e9, 1e9, -1e9]

    def W(self, u, v):
        return (self.ox + u, self.oy + v) if self.front == 'y' else (self.ox + v, self.oy + u)

    def p(self, u, v, z):
        x, y = self.W(u, v); return P(x, y, self.z0 + z)

    def ext(self, u0, v0, z0, u1, v1, z1):
        for u in (u0, u1):
            for v in (v0, v1):
                x, y = self.W(u, v)
                self.bb[0] = min(self.bb[0], x); self.bb[1] = max(self.bb[1], x)
                self.bb[2] = min(self.bb[2], y); self.bb[3] = max(self.bb[3], y)
        self.bb[4] = min(self.bb[4], self.z0 + z0); self.bb[5] = max(self.bb[5], self.z0 + z1)

    # world-face aware tint: +x faces are darker
    def ft(self, c):  # front face tint
        return c if self.front == 'y' else shade(c, 0.82)

    def st(self, c):  # side face tint
        return shade(c, 0.82) if self.front == 'y' else c

    def box(self, u, v, z, L, D, H, col, sw=0.8, stroke=INK, op=None, top=True, front=True, side=True, topcol=None):
        self.ext(u, v, z, u + L, v + D, z + H)
        if top:
            self.out.append(poly([self.p(u, v, z + H), self.p(u + L, v, z + H), self.p(u + L, v + D, z + H), self.p(u, v + D, z + H)],
                                 topcol or shade(col, 1.14), stroke, sw, op))
        if front and H > 0:
            self.out.append(poly([self.p(u, v + D, z), self.p(u + L, v + D, z), self.p(u + L, v + D, z + H), self.p(u, v + D, z + H)],
                                 self.ft(col), stroke, sw, op))
        if side and H > 0:
            self.out.append(poly([self.p(u + L, v, z), self.p(u + L, v + D, z), self.p(u + L, v + D, z + H), self.p(u + L, v, z + H)],
                                 self.st(col), stroke, sw, op))
        return (u, v, z, L, D, H)

    def fq(self, b, u0, z0, u1, z1, col, stroke=None, sw=0.5, op=None, raw=False):
        u, v, z, L, D, H = b; vv = v + D
        self.out.append(poly([self.p(u + u0, vv, z + z0), self.p(u + u1, vv, z + z0), self.p(u + u1, vv, z + z1), self.p(u + u0, vv, z + z1)],
                             col if raw else self.ft(col), stroke, sw, op))

    def sq(self, b, v0, z0, v1, z1, col, stroke=None, sw=0.5, op=None, raw=False):
        u, v, z, L, D, H = b; uu = u + L
        self.out.append(poly([self.p(uu, v + v0, z + z0), self.p(uu, v + v1, z + z0), self.p(uu, v + v1, z + z1), self.p(uu, v + v0, z + z1)],
                             col if raw else self.st(col), stroke, sw, op))

    def tq(self, b, u0, v0, u1, v1, col, stroke=None, sw=0.5, op=None):
        u, v, z, L, D, H = b; zz = z + H
        self.out.append(poly([self.p(u + u0, v + v0, zz), self.p(u + u1, v + v0, zz), self.p(u + u1, v + v1, zz), self.p(u + u0, v + v1, zz)],
                             col, stroke, sw, op))

    def ln(self, pts, stroke=INK, sw=1.0, op=None, dash=None):
        self.out.append(line([self.p(*q) for q in pts], stroke, sw, op, dash=dash))

    def floorq(self, u0, v0, u1, v1, col, z=0.0, stroke=None, sw=0.5, op=None):
        self.ext(u0, v0, z, u1, v1, z)
        self.out.append(poly([self.p(u0, v0, z), self.p(u1, v0, z), self.p(u1, v1, z), self.p(u0, v1, z)], col, stroke, sw, op))

    def cyl(self, u, v, z, r, H, col, sw=0.8, stroke=INK, topcol=None):
        self.ext(u - r, v - r, z, u + r, v + r, z + H)
        cx, cy0 = self.p(u, v, z); _, cy1 = self.p(u, v, z + H)
        rx, ry = SQ2 * A * r, SQ2 * A * r / 2
        body = (f'<path d="M{cx - rx:.1f} {cy1:.1f} L{cx - rx:.1f} {cy0:.1f} A{rx:.1f} {ry:.1f} 0 0 0 {cx + rx:.1f} {cy0:.1f} '
                f'L{cx + rx:.1f} {cy1:.1f} Z" fill="{col}" stroke="{stroke}" stroke-width="{sw}"/>')
        sheen = f'<rect x="{cx - rx * 0.55:.1f}" y="{cy1:.1f}" width="{rx * 0.25:.1f}" height="{max(0.0, cy0 - cy1):.1f}" fill="#FFFFFF" opacity="0.18"/>'
        top = f'<ellipse cx="{cx:.1f}" cy="{cy1:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{topcol or shade(col, 1.15)}" stroke="{stroke}" stroke-width="{sw}"/>'
        self.out.append(body + sheen + top)

    def ell(self, u, v, z, r, col, op=None, stroke=None, sw=0.6):
        self.ext(u - r, v - r, z, u + r, v + r, z)
        cx, cy = self.p(u, v, z); rx, ry = SQ2 * A * r, SQ2 * A * r / 2
        o = f' fill-opacity="{op}"' if op is not None else ''
        s = f' stroke="{stroke}" stroke-width="{sw}"' if stroke else ''
        self.out.append(f'<ellipse cx="{cx:.1f}" cy="{cy:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="{col}"{o}{s}/>')

    def wheel(self, u, v, z, r, onside=False):
        # wheel seen on the front face (v plane) or side face (u plane)
        c = self.p(u, v, z + r)
        rx = r * A * (0.75 if not onside else 0.75); ry = r * V
        self.out.append(f'<ellipse cx="{c[0]:.1f}" cy="{c[1]:.1f}" rx="{rx:.1f}" ry="{ry:.1f}" fill="#24211F" stroke="{INK}" stroke-width="0.6"/>'
                        f'<ellipse cx="{c[0]:.1f}" cy="{c[1]:.1f}" rx="{rx * 0.45:.1f}" ry="{ry * 0.45:.1f}" fill="#8C939A"/>')

    def raw(self, s):
        self.out.append(s)

    def item(self, key=None):
        b = self.bb
        return Item(b[0], b[1], b[2], b[3], b[4], b[5], ''.join(self.out), key)


def sort_items(items):
    n = len(items)
    after = [[] for _ in range(n)]
    indeg = [0] * n
    eps = 1e-6
    for i in range(n):
        a = items[i]
        for j in range(i + 1, n):
            b = items[j]
            if a.sx1 <= b.sx0 or b.sx1 <= a.sx0 or a.sy1 <= b.sy0 or b.sy1 <= a.sy0:
                continue
            if a.x1 <= b.x0 + eps: first = i
            elif b.x1 <= a.x0 + eps: first = j
            elif a.y1 <= b.y0 + eps: first = i
            elif b.y1 <= a.y0 + eps: first = j
            elif a.z1 <= b.z0 + eps: first = i
            elif b.z1 <= a.z0 + eps: first = j
            else: first = i if a.key <= b.key else j
            second = j if first == i else i
            after[first].append(second); indeg[second] += 1
    import heapq
    heap = [(items[i].key, i) for i in range(n) if indeg[i] == 0]
    heapq.heapify(heap)
    order = []; done = [False] * n
    while len(order) < n:
        if not heap:
            # break a cycle: lowest key remaining
            k = min((items[i].key, i) for i in range(n) if not done[i])
            indeg[k[1]] = 0; heapq.heappush(heap, k)
        _, i = heapq.heappop(heap)
        if done[i]: continue
        done[i] = True; order.append(i)
        for j in after[i]:
            indeg[j] -= 1
            if indeg[j] <= 0 and not done[j]: heapq.heappush(heap, (items[j].key, j))
    return [items[i] for i in order]
