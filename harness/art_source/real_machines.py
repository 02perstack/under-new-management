"""Detailed models for the realistic floor, built from machine parts (see render_real.py, which ages, lights and renders them).

A model is a function that takes a Kit and builds in metres around the middle of its footprint: x along the machine, the
operator stands at -y, z up. `k.on(face, x, y, z)` gives a kit that builds on a panel: x right, y up, z out of the panel.
"""
import math, random
import bmesh, bpy
from mathutils import Matrix, Vector

FACES = {'top': Matrix(), 'front': Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))), 'right': Matrix(((0, 0, 1), (1, 0, 0), (0, 1, 0))), 'left': Matrix(((0, 0, -1), (-1, 0, 0), (0, 1, 0))), 'back': Matrix(((-1, 0, 0), (0, 0, 1), (0, 1, 0)))}
# name: colour, metallic, roughness
STUFF = {'orange': ('b03f0b', 0, .38), 'green': ('24523f', 0, .4), 'blue': ('183f6b', 0, .38), 'cream': ('cfc9b4', 0, .42), 'grey': ('4b5257', 0, .45), 'light': ('9aa1a3', 0, .45), 'dark': ('1d2023', 0, .5), 'cast': ('5b6063', .55, .55),
         'steel': ('b4b6b6', 1, .28), 'bright': ('d9dad8', 1, .14), 'black': ('141516', 0, .5), 'rubber': ('0e0e0f', 0, .85), 'brass': ('b8903c', 1, .3), 'copper': ('b5653a', 1, .3), 'red': ('b01812', 0, .35), 'yellow': ('d39a08', 0, .4),
         'white': ('e6e6e0', 0, .4), 'wood': ('a77b4a', 0, .6), 'coolant': ('3f78a8', 0, .45), 'go': ('1d8a3c', 0, .35), 'carton': ('9a7547', 0, .85), 'tape': ('c7a873', 0, .3), 'strap': ('1c5fa8', 0, .4), 'card': ('a98556', 0, .85), 'screen': ('0a2630', 0, .1), 'mat': ('1c464e', 0, .8), 'shine': ('5f9fae', 0, .2), 'glow': ('fff6e4', 0, .5), 'stone': ('191b1d', 0, .16), 'board': ('0c5a35', 0, .3), 'leaf': ('256b3a', 0, .45), 'violet': ('4a3a78', 0, .4), 'spark': ('ffb347', 0, .5), 'arc': ('eaf4ff', 0, .5), 'foam': ('d8dcd9', 0, .9), 'film': ('b9cdd4', 0, .15)}
GLOWS = {'go': ('39e06a', .5), 'shine': ('8fd4e6', .18), 'glow': ('fff6e4', 3.0), 'spark': ('ffa030', 14.0), 'arc': ('dcecff', 40.0)}


class Kit:
    def __init__(s, material, matrix=None, made=None): s.material, s.m, s.made = material, matrix or Matrix(), made if made is not None else []

    def on(s, face, x=0, y=0, z=0, turn=0, tilt=0):
        return Kit(s.material, s.m @ Matrix.Translation((x, y, z)) @ FACES[face].to_4x4() @ Matrix.Rotation(math.radians(tilt), 4, 'X') @ Matrix.Rotation(math.radians(turn), 4, 'Z'), s.made)

    def swing(s, p, degrees):
        """The same place turned around a line along x through p, as a hinged part moves."""
        p = Vector(p); return Kit(s.material, s.m @ Matrix.Translation(p) @ Matrix.Rotation(math.radians(degrees), 4, 'X') @ Matrix.Translation(-p), s.made)

    def shift(s, x, y, z): return Kit(s.material, s.m @ Matrix.Translation((x, y, z)), s.made)

    def keep(s, bm, mat, bevel=0.0, segments=3):
        if bevel:
            sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > .6]
            bmesh.ops.bevel(bm, geom=sharp, offset=bevel, segments=segments, profile=.5, affect='EDGES', clamp_overlap=True)
        for f in bm.faces: f.smooth = True
        for e in bm.edges: e.smooth = not (len(e.link_faces) == 2 and e.calc_face_angle(0) > .55)
        me = bpy.data.meshes.new('part'); bm.to_mesh(me); bm.free(); me.materials.append(s.material(mat)); o = bpy.data.objects.new('part', me); o.matrix_world = s.m; bpy.context.scene.collection.objects.link(o); s.made.append(o); return o

    def box(s, x, y, z, X, Y, Z, mat, r=.004):
        bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts: v.co = ((x + X) / 2 + v.co.x * (X - x), (y + Y) / 2 + v.co.y * (Y - y), (z + Z) / 2 + v.co.z * (Z - z))
        return s.keep(bm, mat, r)

    def cyl(s, a, b, r, mat, r2=None, bevel=.0025, n=40):
        a, b = Vector(a), Vector(b); d = b - a; bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, segments=n, radius1=r, radius2=r if r2 is None else r2, depth=d.length)
        bm.transform(Matrix.Translation((a + b) / 2) @ d.to_track_quat('Z', 'Y').to_matrix().to_4x4()); return s.keep(bm, mat, bevel, 2)

    def spin(s, profile, a, d, mat, n=48):
        """Turned part: (radius, distance along d from a) pairs."""
        bm = bmesh.new(); vs = [bm.verts.new((r, 0, z)) for r, z in profile]; es = [bm.edges.new(p) for p in zip(vs, vs[1:])]
        bmesh.ops.spin(bm, geom=vs + es, cent=(0, 0, 0), axis=(0, 0, 1), dvec=(0, 0, 0), angle=math.tau, steps=n); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        bm.transform(Matrix.Translation(a) @ Vector(d).to_track_quat('Z', 'Y').to_matrix().to_4x4()); return s.keep(bm, mat)

    def slab(s, outline, z, Z, mat, r=.004):
        """An outline in x and y, from z to Z: cut plate, castings, guards."""
        bm = bmesh.new(); low, high = ([bm.verts.new((x, y, h)) for x, y in outline] for h in (z, Z)); k = len(outline); bm.faces.new(low[::-1]); bm.faces.new(high)
        for i in range(k): bm.faces.new((low[i], low[(i + 1) % k], high[(i + 1) % k], high[i]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:]); return s.keep(bm, mat, r)

    def tube(s, points, r, mat, bend=True):
        c = bpy.data.curves.new('tube', 'CURVE'); c.dimensions = '3D'; c.bevel_depth = r; c.bevel_resolution = 5; c.resolution_u = 14; c.use_fill_caps = True; p = c.splines.new('BEZIER'); p.bezier_points.add(len(points) - 1)
        for q, at in zip(p.bezier_points, points): q.co = at; q.handle_left_type = q.handle_right_type = 'AUTO' if bend else 'VECTOR'
        c.materials.append(s.material(mat)); o = bpy.data.objects.new('tube', c); o.matrix_world = s.m; bpy.context.scene.collection.objects.link(o); s.made.append(o); return o

    def text(s, words, x, y, size, mat='black', z=.0008):
        c = bpy.data.curves.new('text', 'FONT'); c.body = words; c.size = size; c.extrude = .0002; c.align_x = 'CENTER'; c.align_y = 'CENTER'; c.materials.append(s.material(mat)); o = bpy.data.objects.new('text', c); o.matrix_world = s.m @ Matrix.Translation((x, y, z)); bpy.context.scene.collection.objects.link(o); s.made.append(o)

    # --- parts that sit on a panel ---
    def bolt(s, x, y, r=.009, mat='steel'):
        s.cyl((x, y, 0), (x, y, .002), r * 1.45, mat, n=24, bevel=.0006); s.cyl((x, y, .002), (x, y, .002 + r * .9), r, mat, n=6, bevel=.0012)

    def cap(s, x, y, r=.008):  # socket head
        s.cyl((x, y, 0), (x, y, r * 1.1), r, 'dark', n=20, bevel=.001); s.cyl((x, y, r * .9), (x, y, r * 1.12), r * .5, 'black', n=6, bevel=0)

    def bolts(s, x, y, X, Y, nx=2, ny=2, r=.007, kind='cap'):
        for i in range(nx):
            for j in range(ny): getattr(s, kind)(x + (X - x) * i / max(1, nx - 1), y + (Y - y) * j / max(1, ny - 1), r)

    def door(s, x, y, X, Y, mat, handle='right'):
        s.box(x - .004, y - .004, -.002, X + .004, Y + .004, .001, 'black', 0); s.box(x, y, 0, X, Y, .014, mat, .004); s.box(x + .022, y + .022, .012, X - .022, Y - .022, .0165, mat, .004)
        hx, lx = (x + .001, X - .035) if handle == 'right' else (X - .001, x + .035)
        for h in (y + (Y - y) * .16, y + (Y - y) * .84): s.cyl((hx, h - .024, .013), (hx, h + .024, .013), .0075, 'steel', n=16); s.cyl((hx, h - .002, .013), (hx, h + .002, .013), .0083, 'black', n=16, bevel=0)
        m = (y + Y) / 2; s.box(lx - .013, m - .04, .014, lx + .013, m + .04, .02, 'black', .003); s.box(lx - .007, m - .03, .02, lx + .007, m + .012, .03, 'bright', .003); s.cyl((lx, m + .025, .02), (lx, m + .025, .024), .006, 'bright', n=16)

    def vent(s, x, y, X, Y, n):
        step = (Y - y) / n; s.box(x - .012, y - .012, 0, X + .012, Y + .012, .003, 'dark', .002)
        for i in range(n): s.on('top', 0, y + step * (i + .5), .004, tilt=-32).box(x, -step * .36, -.0015, X, step * .36, .0015, 'light', .001)

    def plate(s, x, y, w, h, title, lines=3, back='bright'):
        s.box(x, y, 0, x + w, y + h, .0015, back, .0006); s.box(x + w * .06, y + h * .68, .0014, x + w * .94, y + h * .93, .0019, 'dark', 0); s.text(title, x + w / 2, y + h * .8, h * .22, 'white', .0021)
        for i in range(lines): s.box(x + w * .08, y + h * (.12 + .5 * i / lines), .0014, x + w * (.9 if i % 2 else .7), y + h * (.17 + .5 * i / lines), .0018, 'black', 0)
        for a in (.03, .97):
            for b in (.06, .94): s.cyl((x + w * a, y + h * b, .001), (x + w * a, y + h * b, .003), .0022, 'steel', n=10, bevel=0)

    def warn(s, x, y, size=.05, sign='!'):
        t = lambda f: [(x + size * f * math.sin(a), y + size * f * math.cos(a)) for a in (0, math.tau / 3, 2 * math.tau / 3)]
        s.slab(t(.66), 0, .0011, 'black', 0); s.slab(t(.54), .001, .0016, 'yellow', 0); s.text(sign, x, y, size * .62, 'black', .0018)

    def button(s, x, y, mat, r=.011):
        s.cyl((x, y, 0), (x, y, .006), r * 1.35, 'bright', n=28, bevel=.001); s.cyl((x, y, .006), (x, y, .013), r, mat, n=28, bevel=.002)

    def stop(s, x, y, r=.02):
        s.cyl((x, y, 0), (x, y, .002), r * 1.6, 'yellow', n=40, bevel=.0005); s.cyl((x, y, .002), (x, y, .02), r * .62, 'dark', n=24); s.spin([(0, .038), (r * .8, .036), (r, .03), (r, .022), (r * .7, .018)], (x, y, 0), (0, 0, 1), 'red', 32)

    def dial(s, x, y, r=.035):
        s.spin([(0, .012), (r * .86, .012), (r * .88, .018), (r, .018), (r, 0)], (x, y, 0), (0, 0, 1), 'bright'); s.cyl((x, y, .011), (x, y, .0125), r * .86, 'white', bevel=0)
        for i in range(11): a = math.radians(225 - 27 * i); s.slab([(x + math.cos(a) * r * f + math.sin(a) * e, y + math.sin(a) * r * f - math.cos(a) * e) for f, e in ((.62, .0008), (.8, .0008), (.8, -.0008), (.62, -.0008))], .0124, .0129, 'black', 0)
        s.slab([(x - .002, y - .002), (x + r * .55, y + r * .42), (x + .002, y + .003)], .0128, .0136, 'red', 0); s.cyl((x, y, .012), (x, y, .015), .003, 'black', n=12, bevel=0)

    def wheel(s, x, y, r, z=.05, spokes=3, mat='bright'):
        s.cyl((x, y, 0), (x, y, z + .012), r * .2, 'steel'); s.spin([(r + math.cos(a) * r * .085, z + math.sin(a) * r * .085) for a in [math.tau * i / 14 for i in range(15)]], (x, y, 0), (0, 0, 1), mat, 56)
        for i in range(spokes): a = math.tau * (i / spokes + .06); s.cyl((x + math.cos(a) * r * .15, y + math.sin(a) * r * .15, z - .004), (x + math.cos(a) * r * .95, y + math.sin(a) * r * .95, z), r * .065, mat, n=16)
        s.cyl((x + r * .93, y + r * .2, z), (x + r * .93, y + r * .2, z + .062), .0105, 'black', r2=.013)

    # --- parts that stand by themselves ---
    def foot(s, x, y, z=.07):
        s.spin([(0, .016), (.03, .016), (.042, .006), (.042, 0), (0, 0)], (x, y, 0), (0, 0, 1), 'rubber', 28); s.cyl((x, y, .014), (x, y, z + .01), .009, 'steel', n=18); s.cyl((x, y, z - .022), (x, y, z - .01), .017, 'steel', n=6)

    def motor(s, a, d, r, length, mat='grey'):
        """Finned motor from a along d, with its fan cover and terminal box."""
        a, d = Vector(a), Vector(d).normalized(); at = lambda t: a + d * t; s.cyl(at(0), at(.025), r * 1.12, mat); s.cyl(at(.025), at(length * .76), r * .88, mat); s.cyl(at(length * .76), at(length), r * 1.05, 'dark', bevel=.012)
        side = d.orthogonal().normalized(); up = d.cross(side); k = 26
        for i in range(k):
            e = side * math.cos(math.tau * i / k) + up * math.sin(math.tau * i / k); q = d.cross(e); m = Matrix((d, q, e)).transposed().to_4x4(); m.translation = at(.03); Kit(s.material, s.m @ m, s.made).box(0, -.0022, r * .8, length * .71, .0022, r * 1.04, mat, .001)

    def screws(s, a, b, r, mat='steel', turns=16):
        a, b = Vector(a), Vector(b); s.cyl(a, b, r * .86, mat); n = max(6, int((b - a).length / (r * .5)))
        for i in range(n): p = a.lerp(b, (i + .5) / n); q = (b - a).normalized() * r * .13; s.cyl(p - q, p + q, r, mat, n=24, bevel=0)

    def swarf(s, x, y, X, Y, z, n, seed=1):
        """Curled chips where the cut throws them."""
        g = random.Random(seed)
        for i in range(n):
            px, py, a, r = min(X, max(x, g.gauss((x + X) / 2, (X - x) / 4))), min(Y, max(y, g.gauss((y + Y) / 2, (Y - y) / 4))), g.uniform(0, 6.3), g.uniform(.003, .007); ax = Vector((math.cos(a), math.sin(a), g.uniform(-.1, .3)))
            s.tube([Vector((px, py, z + r)) + ax * .004 * t + Vector((-math.sin(a) * math.cos(t * 1.6), math.cos(a) * math.cos(t * 1.6), math.sin(t * 1.6))) * r for t in range(g.randint(4, 9))], .0011, g.choice(('bright', 'bright', 'steel', 'copper')))

    def sparks(s, a, d, n, reach, seed):
        """Bright streaks thrown from a along d, falling as they go."""
        g = random.Random(seed); a, d = Vector(a), Vector(d).normalized()
        for i in range(n):
            v = (d + Vector((g.gauss(0, .28), g.gauss(0, .28), g.gauss(0, .28)))).normalized(); u = g.uniform(.05, 1) * reach; l = g.uniform(.02, .07); at = lambda q: a + v * q - Vector((0, 0, q * q * .9))
            s.tube([at(u), at(u + l * .5), at(u + l)], g.uniform(.0008, .0018), 'spark')

    def dots(s, x, y, X, Y, step, r, mat='black', z=.0006):
        """A field of small round holes, as one part."""
        bm = bmesh.new()
        for i in range(int((X - x) / step) + 1):
            for j in range(int((Y - y) / step) + 1): bmesh.ops.create_circle(bm, cap_ends=True, segments=10, radius=r, matrix=Matrix.Translation((x + i * step, y + j * step, z)))
        return s.keep(bm, mat)

    def bin(s, x, y, w, d, h, mat, fill=None, seed=0):
        """Open-fronted stacking bin standing at x, y (its front left corner), with small parts in it."""
        side = [(0, 0), (d, 0), (d, h), (d * .3, h), (0, h * .55)]; r = s.on('right', x, y, 0)
        for a in (0, w - .004): r.slab(side, a, a + .004, mat, .0015)
        s.box(x, y, 0, x + w, y + d, .005, mat, .001); s.box(x, y + d - .004, 0, x + w, y + d, h, mat, .001); s.box(x, y, 0, x + w, y + .004, h * .55, mat, .001); s.box(x + w * .2, y - .0012, h * .12, x + w * .8, y, h * .42, 'white', 0)
        g = random.Random(seed + x * 97)
        for i in range(26 if fill else 0):
            a, q = g.uniform(0, 6.3), Vector((x + g.uniform(.2, .8) * w, y + g.uniform(.22, .85) * d, h * g.uniform(.3, .52))); e = Vector((math.cos(a), math.sin(a), g.uniform(-.3, .3))) * w * .16; s.cyl(q - e, q + e, w * .04, fill, n=10, bevel=0); s.cyl(q + e, q + e * 1.3, w * .075, fill, n=6, bevel=0)

    def leg(s, x, y, h, mat, r=.022):
        s.box(x - r, y - r, .05, x + r, y + r, h, mat, .004); s.foot(x, y, .055)

    def drawers(s, x, y, X, Y, z, Z, n, mat):
        """Drawer cabinet that opens to the front."""
        s.box(x, y, z, X, Y, Z, mat, .006); f = s.on('front', 0, y, 0); h = (Z - z - .02) / n
        for i in range(n): a = z + .01 + i * h; f.box(x + .008, a, -.001, X - .008, a + h, .001, 'black', 0); f.box(x + .011, a + .003, 0, X - .011, a + h - .003, .014, 'light', .004); f.box((x + X) / 2 - .07, a + h * .62, .013, (x + X) / 2 + .07, a + h * .8, .024, 'black', .003); f.box(x + .03, a + h * .2, .0135, x + .09, a + h * .5, .0145, 'white', 0)

    def lamp(s, x, X, y, z, back):
        s.box(x, y - .06, z, X, y + .06, z + .045, 'light', .008); s.box(x + .02, y - .045, z - .004, X - .02, y + .045, z + .001, 'glow', 0)
        for a, b in ((x + .02, x - .15), (X - .02, X + .15)): s.box(min(a, b), y - .01, z + .012, max(a, b), y + .02, z + .03, 'grey', .002); s.box(b - .012, y - .01, z + .008, b + .012, back, z + .034, 'grey', .002)

    def monitor(s, x, y, z, w=.36, h=.22, lines=5):
        f = s.on('front', x, y, z, tilt=-8); f.box(-w / 2, -h / 2, -.03, w / 2, h / 2, 0, 'black', .006); f.box(-w / 2 + .01, -h / 2 + .012, -.001, w / 2 - .01, h / 2 - .01, .0008, 'screen', 0)
        for i in range(lines): f.box(-w * .42, h * (.32 - .15 * i), .001, -w * .42 + w * (.4 if i % 2 else .3), h * (.36 - .15 * i), .0014, 'go' if i == 0 else 'shine', 0)
        f.box(w * .06, -h * .3, .001, w * .4, h * .34, .0013, 'shine', 0); f.box(w * .12, -h * .2, .0013, w * .33, h * .2, .0018, 'blue', 0)

    def spanner(s, x, y, l, mat='bright'):
        """Combination spanner that hangs on a panel from x, y."""
        w = l * .055; s.slab([(x - w, y - l * .1), (x + w, y - l * .1), (x + w * .8, y - l * .85), (x - w * .8, y - l * .85)], .008, .014, mat, .002); s.cyl((x, y - l * .05, .007), (x, y - l * .05, .015), w * 2.1, mat, n=24, bevel=.002); s.cyl((x, y - l * .05, .0152), (x, y - l * .05, .0155), w * 1.2, 'black', n=12, bevel=0)
        s.slab([(x - w * 2.2, y - l), (x - w * 1.1, y - l), (x - w, y - l * .92), (x + w, y - l * .92), (x + w * 1.1, y - l), (x + w * 2.2, y - l), (x + w * 2, y - l * .85), (x - w * 2, y - l * .85)], .007, .015, mat, .002)

    def driver(s, x, y, l, mat):
        s.cyl((x, y, .02), (x, y - l * .42, .02), l * .06, mat, r2=l * .05, bevel=.004, n=12); s.cyl((x, y - l * .42, .02), (x, y - l, .02), l * .018, 'bright', n=14)

    def vice(s, x, y, z, w=.13, mat='blue'):
        s.box(x - w * .5, y - .02, z, x + w * .5, y + .13, z + .03, 'cast', .008); s.box(x - w * .32, y, z + .03, x + w * .32, y + .11, z + .10, mat, .014); s.box(x - w * .5, y + .02, z + .085, x + w * .5, y + .06, z + .15, mat, .012); s.box(x - w * .5, y - .075, z + .085, x + w * .5, y - .035, z + .15, mat, .012)
        for a in (.018, -.036): s.box(x - w * .5, y + a, z + .115, x + w * .5, y + a + .004, z + .153, 'steel', .001)
        s.box(x - .022, y - .15, z + .05, x + .022, y + .02, z + .088, 'steel', .003); s.cyl((x, y - .20, z + .068), (x, y - .14, z + .068), .013, 'bright'); s.cyl((x - .075, y - .19, z + .068), (x + .075, y - .19, z + .068), .006, 'bright', n=16); [s.cyl((x + a, y - .19, z + .068), (x + a * 1.12, y - .19, z + .068), .009, 'bright', n=16) for a in (-.075, .075)]


def m01(k):
    """Cold saw: pedestal, vice, geared head with a slow-turning blade, infeed rollers and a bar in the cut."""
    # pedestal and coolant tank
    k.box(-.44, -.33, .085, .44, .33, .74, 'orange', .012); k.box(-.45, -.34, .07, .45, .34, .125, 'dark', .008)
    for x in (-.39, .39):
        for y in (-.28, .28): k.foot(x, y, .075)
    f = k.on('front', 0, -.33, 0); f.door(-.40, .17, .06, .70, 'orange'); f.door(.10, .40, .40, .70, 'orange', 'left'); f.plate(.125, .285, .13, .085, 'COLD SAW 350'); f.warn(.335, .33, .07, '!')
    f.box(.10, .15, 0, .40, .26, .016, 'dark', .006); f.box(.19, .19, .014, .31, .215, .03, 'black', .008); f.cyl((.365, .205, .014), (.365, .205, .02), .016, 'coolant'); f.warn(-.33, .62, .055, '!')
    r = k.on('right', .44, 0, 0); r.vent(-.22, .42, .22, .64, 9); r.plate(-.22, .28, .10, .07, 'PUMP'); r.bolts(-.29, .16, .29, .70, 2, 4, .006); r.cyl((.18, .22, 0), (.18, .22, .03), .017, 'brass'); r.cyl((.18, .22, .03), (.18, .22, .05), .022, 'brass', n=6)
    # chip tray and cast table
    k.box(-.56, -.42, .74, .56, .42, .762, 'grey', .006)
    for a in ((-.56, -.42, .56, -.405), (-.56, .405, .56, .42), (-.56, -.42, -.545, .42), (.545, -.42, .56, .42)): k.box(a[0], a[1], .75, a[2], a[3], .80, 'grey', .005)
    k.box(-.33, -.26, .76, .33, .30, .835, 'cast', .02); k.box(-.30, -.235, .83, .30, .26, .846, 'steel', .003)
    for y in (-.17, -.08, .03, .12): k.box(-.301, y, .838, .301, y + .014, .8475, 'black', 0)
    k.swarf(-.10, -.36, .26, .20, .846, 150, 3); k.swarf(-.40, -.40, .5, -.27, .762, 120, 4)
    # vice: fixed jaw behind, moving jaw on a screw in front
    for x, X in ((-.29, -.02), (.10, .27)):
        k.box(x, .055, .845, X, .135, .965, 'cast', .012); k.box(x + .008, .040, .872, X - .008, .056, .968, 'steel', .002); k.box(x, -.165, .845, X, -.085, .960, 'cast', .012); k.box(x + .008, -.086, .872, X - .008, -.070, .964, 'steel', .002)
        for i in range(12): k.box(x + .012 + (X - x - .03) * i / 12, -.0705, .876, x + .015 + (X - x - .03) * i / 12, -.0692, .960, 'black', 0)
        k.on('top', 0, 0, .9595).bolts(x + .03, -.125, X - .03, -.125, 2, 1, .009); k.on('top', 0, 0, .9645).bolts(x + .03, .095, X - .03, .095, 2, 1, .009)
    k.screws((-.155, -.40, .895), (-.155, -.16, .895), .015); k.box(-.215, -.31, .845, -.095, -.255, .935, 'cast', .012); k.on('front', -.155, -.385, .895).wheel(0, 0, .085, .035)
    # the bar, the infeed rollers and a stop rod
    k.cyl((-1.0, -.015, .902), (.062, -.015, .902), .055, 'bright', bevel=.003, n=64); k.cyl((.071, -.015, .902), (.25, -.015, .902), .055, 'bright', bevel=.003, n=64)
    for y in (-.20, .17): k.box(-1.0, y, .72, -.56, y + .035, .80, 'orange', .005); k.on('front', -.78, y, .76).bolts(-.16, 0, .16, 0, 4, 1, .006)
    for x in (-.94, -.80, -.66): k.cyl((x, -.165, .820), (x, .17, .820), .027, 'steel'); k.cyl((x, -.19, .820), (x, .195, .820), .009, 'dark'); [k.box(x - .02, y, .78, x + .02, y + .012, .845, 'grey', .004) for y in (-.182, .172)]
    for y in (-.185, .185): k.box(-.965, y - .02, .06, -.925, y + .02, .74, 'orange', .005); k.foot(-.945, y, .065)
    k.box(-.96, -.17, .25, -.93, .17, .285, 'orange', .005); k.cyl((.30, .20, .93), (.54, .20, .93), .010, 'bright'); k.box(.40, -.03, .915, .425, .22, .945, 'cast', .006)
    # pivot, geared head, guard and blade; the blade turns in the y-z plane
    k.box(.02, .20, .835, .34, .34, .95, 'cast', .02); k.box(.03, .22, .93, .085, .33, 1.16, 'cast', .016); k.box(.275, .22, .93, .33, .33, 1.16, 'cast', .016); k.cyl((.0, .275, 1.105), (.36, .275, 1.105), .032, 'steel'); k.on('right', .36, .275, 1.105).cap(0, 0, .018)
    # control box on its arm
    k.tube([(.50, .30, .80), (.50, .30, 1.10), (.50, .16, 1.22), (.50, -.02, 1.24)], .021, 'grey'); k.box(.455, .255, .76, .545, .345, .785, 'grey', .004); k.on('top', .5, .3, .785).bolts(-.032, -.032, .032, .032, 2, 2, .006, 'bolt')
    c = k.on('front', .50, -.03, 1.26, tilt=-22); c.box(-.115, -.15, -.09, .115, .15, 0, 'light', .01); c.box(-.103, -.138, -.001, .103, .138, .003, 'dark', .003); c.box(-.075, .035, .002, .075, .118, .006, 'black', .003); c.box(-.066, .043, .005, .066, .110, .0066, 'screen', 0)
    c.text('52', -.03, .083, .042, 'go', .0072); c.text('RPM', .035, .092, .016, 'go', .0072); c.text('FEED 38', .012, .056, .014, 'go', .0072)
    for x, m in ((-.07, 'go'), (-.025, 'white'), (.02, 'blue')): c.button(x, 0, m); c.box(x - .013, -.028, .002, x + .013, -.02, .0035, 'white', 0)
    c.stop(.062, -.075, .023); c.cyl((-.05, -.08, .002), (-.05, -.08, .016), .019, 'black', n=28); c.box(-.052, -.08, .015, -.048, -.063, .018, 'white', 0); c.bolts(-.094, -.129, .094, .129, 2, 2, .004)
    # hoses, cable and coolant nozzles
    k.tube([(.30, .33, .76), (.34, .41, .95), (.30, .42, 1.20), (.27, .31, 1.38)], .010, 'rubber'); k.tube([(.38, .33, .76), (.42, .39, .98), (.47, .33, 1.05)], .008, 'rubber'); k.tube([(.24, .33, .76), (.20, .43, 1.0), (.10, .38, 1.28), (.09, .12, 1.32)], .007, 'coolant')
    k.tube([(-.42, .335, .20), (-.47, .42, .10), (-.52, .46, .012), (-.62, .47, .010)], .011, 'rubber'); k.cyl((-.42, .325, .20), (-.42, .355, .20), .018, 'black', n=20)
    # finished pieces in a tray and a rag over the edge
    k.box(.36, -.40, .802, .55, -.08, .808, 'coolant', .003); [k.box(*a, 'coolant', .003) for a in ((.36, -.40, .802, .365, -.08, .86), (.545, -.40, .802, .55, -.08, .86), (.36, -.40, .802, .55, -.395, .86), (.36, -.085, .802, .55, -.08, .86))]
    for i, (x, y) in enumerate(((.41, -.33), (.50, -.32), (.43, -.20), (.505, -.17))): k.cyl((x, y, .808), (x, y, .868 + .004 * i), .038, 'bright', bevel=.002, n=48); k.cyl((x, y, .868 + .004 * i), (x, y, .8685 + .004 * i), .006, 'dark', bevel=0)


def bench(k, w, d, h, frame, top, thick=.04):
    """Welded frame, worktop and lower shelf: the start of every bench here."""
    x, y = w / 2, d / 2; k.box(-x, -y, h - thick, x, y, h, top, .005)
    for a in (-x + .05, x - .05):
        for b in (-y + .06, y - .05): k.leg(a, b, h - thick, frame)
        k.box(a - .015, -y + .08, .22, a + .015, y - .07, .25, frame, .003); k.box(a - .015, -y + .08, h - thick - .06, a + .015, y - .07, h - thick, frame, .003); k.on('left' if a < 0 else 'right', a * 1.0 + (.022 if a > 0 else -.022), 0, h - thick - .03).bolts(-y + .06, 0, y - .05, 0, 2, 1, .006, 'bolt')
    k.box(-x + .06, -y + .045, h - thick - .06, x - .06, -y + .075, h - thick, frame, .003); k.box(-x + .06, y - .065, .22, x - .06, y - .035, .25, frame, .003)


def m50(k):
    """Assembly bench: maple top, tool panel, parts bins, torque driver on a balancer and a gearbox half built."""
    bench(k, 2.0, .80, .90, 'blue', 'wood', .045); k.box(-.90, -.28, .25, .30, .30, .268, 'light', .003); k.drawers(.42, -.36, .90, .30, .27, .84, 4, 'blue')
    for i, m in enumerate(('card', 'card', 'coolant')): k.box(-.82 + i * .36, -.22, .27, -.54 + i * .36, .18, .43 + .04 * (i % 2), m, .004); k.box(-.70 + i * .36, -.2205, .30, -.60 + i * .36, -.219, .36, 'white', 0); k.box(-.69 + i * .36, -.22, .43 + .04 * (i % 2), -.66 + i * .36, .18, .4305 + .04 * (i % 2), 'cream', 0)
    for x in (-.95, .95): k.box(x - .02, .33, .90, x + .02, .37, 1.96, 'blue', .004); [k.on('front', x, .33, z).cap(0, 0, .005) for z in (1.0, 1.2, 1.5, 1.8)]
    k.box(-.93, .345, 1.16, .93, .36, 1.74, 'light', .002); p = k.on('front', 0, .345, 0); p.dots(-.90, 1.19, .91, 1.72, .025, .0042); k.lamp(-.80, .80, .06, 1.90, .35)
    for i, l in enumerate((.26, .235, .21, .19, .17, .15, .13)): p.spanner(-.86 + i * .052, 1.68, l)
    for i, (l, m) in enumerate(((.24, 'red'), (.22, 'red'), (.20, 'yellow'), (.18, 'yellow'), (.16, 'red'))): p.driver(-.44 + i * .045, 1.68, l, m)
    p.cyl((-.17, 1.38, .02), (-.17, 1.66, .02), .011, 'wood', n=16); p.box(-.225, 1.63, .006, -.115, 1.675, .034, 'steel', .008); p.cyl((-.10, 1.655, .02), (-.115, 1.655, .02), .017, 'black', n=20)
    p.tube([(-.05, 1.68, .01), (-.03, 1.60, .02), (-.035, 1.50, .022)], .006, 'red'); p.tube([(-.01, 1.68, .01), (-.03, 1.60, .02), (-.022, 1.50, .022)], .006, 'red'); p.box(-.045, 1.66, .006, -.015, 1.70, .022, 'steel', .004)
    p.box(.52, 1.42, 0, .74, 1.71, .001, 'white', 0); p.box(.54, 1.55, .001, .72, 1.68, .0014, 'shine', 0); [p.box(.54, 1.44 + i * .022, .001, .70 - .03 * (i % 2), 1.446 + i * .022, .0014, 'dark', 0) for i in range(4)]; p.box(.78, 1.50, 0, .89, 1.70, .001, 'yellow', 0); p.text('5S', .835, 1.62, .05, 'black', .0014)
    k.box(-.92, .20, 1.10, .92, .345, 1.112, 'blue', .003)
    for i in range(12): k.on('top', 0, 0, 1.112).bin(-.90 + i * .151, .19, .138, .15, .085, ('coolant', 'coolant', 'yellow', 'red')[i // 3 % 4], ('steel', 'brass', 'bright', 'copper')[i % 4], i)
    k.vice(-.76, -.30, .90, .14); k.box(-.50, -.36, .90, .24, .06, .906, 'mat', .003)
    # gearbox half built, its cover and the fasteners laid out
    k.on('top', 0, 0, .906).box(-.46, -.33, 0, -.34, -.24, .004, 'black', .002); [k.cyl((-.44 + .022 * i, -.31 + .028 * j, .910), (-.44 + .022 * i, -.31 + .028 * j, .924), .0055, 'bright', n=6) for i in range(5) for j in range(3)]
    # torque driver on its balancer, tablet and coffee
    k.cyl((.12, .02, 1.90), (.12, .02, 1.83), .006, 'steel'); k.cyl((.10, .02, 1.78), (.14, .02, 1.78), .05, 'yellow')
    k.monitor(.55, .16, 1.10, .34, .21); k.box(.53, .15, .90, .57, .19, 1.02, 'dark', .004); k.box(.44, .08, .90, .66, .24, .908, 'dark', .004)
    k.spin([(0, .004), (.032, .004), (.036, .09), (.040, .09), (.035, 0), (0, 0)], (.84, -.20, .90), (0, 0, 1), 'white'); k.cyl((.84, -.20, .97), (.84, -.20, .972), .036, 'wood', bevel=0)


def m70(k):
    """Gauge bench: granite plate, height gauge, dial stand, boxed micrometers and a tray for what passed and what did not."""
    bench(k, 1.6, .74, .80, 'light', 'cream', .03); k.drawers(-.74, -.33, -.30, .28, .20, .77, 5, 'cream'); k.box(.0, -.24, .25, .72, .28, .268, 'light', .003); k.box(.10, -.18, .27, .36, .12, .42, 'dark', .008); k.box(.42, -.16, .27, .66, .14, .46, 'wood', .006); k.on('front', .54, -.16, .37).box(-.05, -.01, 0, .05, .02, .012, 'bright', .004)
    k.box(-.40, -.31, .80, .36, .19, .815, 'rubber', .004); k.box(-.42, -.33, .815, .38, .21, .925, 'stone', .006); t = k.on('top', 0, 0, .925)
    # height gauge
    k.box(.02, .00, .925, .14, .12, .955, 'bright', .008); k.box(.065, .055, .955, .095, .068, 1.42, 'bright', .002); k.on('front', .08, .055, 0).dots(.0, .97, .001, 1.40, .010, .0016, 'black', .0008); k.box(.055, .045, 1.42, .105, .08, 1.435, 'dark', .003)
    # the part under test on two vee blocks
    for x in (-.30, -.12): k.on('right', x, -.02, .925).slab([(-.035, 0), (.035, 0), (.035, .05), (.022, .05), (0, .025), (-.022, .05), (-.035, .05)], 0, .035, 'steel', .002)
    k.cyl((-.34, -.02, .972), (-.04, -.02, .972), .017, 'bright'); k.cyl((-.25, -.02, .972), (-.13, -.02, .972), .026, 'bright'); k.cyl((-.235, -.02, .972), (-.225, -.02, .972), .0268, 'black', bevel=0)
    # dial gauge on a magnetic stand
    k.box(-.36, .08, .925, -.29, .14, .975, 'red', .004); k.cyl((-.325, .11, .975), (-.325, .11, 1.22), .006, 'bright'); k.cyl((-.325, .11, 1.19), (-.20, .02, 1.12), .005, 'bright'); k.cyl((-.337, .11, 1.19), (-.313, .11, 1.19), .013, 'black'); k.on('front', -.19, .0, 1.075).dial(0, 0, .036); k.cyl((-.19, .01, 1.04), (-.19, .01, 1.0), .004, 'bright')
    # micrometers in their case, callipers, ring gauges, gauge blocks
    k.box(.42, -.30, .80, .74, -.10, .822, 'wood', .005); k.box(.43, -.29, .820, .73, -.11, .8225, 'violet', 0); k.box(.42, -.10, .80, .74, -.085, .98, 'wood', .005)
    for i in range(3): x, r = .49 + i * .095, .026 + .004 * i; k.tube([(x - r, -.17, .832), (x - r, -.17 - r * 1.3, .832), (x + r, -.17 - r * 1.3, .832), (x + r, -.17, .832)], .005, 'grey'); k.cyl((x + r * .2, -.168, .832), (x + r + .034, -.168, .832), .008, 'bright', n=24); k.cyl((x - r, -.168, .832), (x - r * .4, -.168, .832), .004, 'bright', n=16)
    k.box(-.10, -.30, .925, .20, -.284, .931, 'bright', .001); k.slab([(-.10, -.284), (-.085, -.284), (-.10, -.235)], .925, .931, 'bright', .0005); k.box(-.03, -.312, .925, .04, -.268, .937, 'dark', .003); k.box(-.018, -.30, .937, .028, -.278, .9378, 'screen', 0); k.slab([(-.03, -.27), (-.015, -.27), (-.03, -.235)], .925, .931, 'bright', .0005)
    for i, x in enumerate((.22, .27, .32)): t.spin([(.012 + .001 * i, 0), (.012 + .001 * i, .016), (.021, .016), (.021, 0), (.012 + .001 * i, 0)], (x, -.27, 0), (0, 0, 1), 'steel', 32)
    k.box(.22, -.20, .925, .35, -.12, .940, 'wood', .003); [k.box(.228 + i * .0125, -.19, .940, .238 + i * .0125, -.13, .948 + .0025 * i, 'bright', .0006) for i in range(9)]
    # screen, sorted parts and the lens
    k.monitor(.56, .24, 1.13, .38, .24); k.box(.54, .23, .80, .58, .27, 1.02, 'dark', .004); k.box(.44, .15, .80, .68, .32, .808, 'dark', .004); k.box(.44, .02, .80, .70, .12, .812, 'black', .003); k.on('top', 0, 0, .812).dots(.452, .034, .692, .11, .0165, .0062, 'light')
    for x, m in ((-.76, 'leaf'), (-.60, 'red')): k.on('top', 0, 0, .80).bin(x, -.30, .14, .20, .06, m, 'bright', 5)
    k.cyl((-.66, .28, .80), (-.66, .28, .83), .03, 'dark'); k.tube([(-.66, .28, .83), (-.70, .28, 1.12), (-.56, .10, 1.32), (-.44, -.10, 1.24)], .009, 'light'); k.spin([(.052, -.008), (.075, -.012), (.078, .012), (.052, .010), (.052, -.008)], (-.42, -.13, 1.22), (.15, .25, 1), 'light'); k.cyl((-.42, -.13, 1.218), (-.4195, -.129, 1.222), .052, 'shine', bevel=0)


def m13(k):
    """Punch press: C-frame, flywheel and clutch, ram and die set, strip in the die, light curtain and two-hand control."""
    side = [(-.42, .10), (.52, .10), (.52, 2.06), (.40, 2.24), (-.40, 2.24), (-.46, 2.10), (-.46, 1.52), (-.36, 1.42), (-.02, 1.38), (.04, 1.30), (.04, 1.02), (-.02, .94), (-.42, .90)]
    for x in (-.40, .33): k.on('right', x, 0, 0).slab(side, 0, .07, 'green', .010)
    k.box(-.34, .30, .12, .34, .50, 2.20, 'green', .01); k.box(-.35, -.42, .74, .35, .06, .92, 'green', .012); k.box(-.34, -.40, 2.10, .34, .46, 2.23, 'green', .012); k.box(-.52, -.50, .0, .52, .60, .10, 'dark', .010)
    for x in (-.47, .47):
        for y in (-.44, .54): k.on('top', x, y, .10).bolt(0, 0, .016)
    k.box(-.36, -.44, .92, .36, .05, .985, 'cast', .006); [k.box(-.361, y, .974, .361, y + .018, .9865, 'black', 0) for y in (-.36, -.20, -.04)]
    # crank, ram and slide
    k.box(-.33, -.47, 1.56, -.20, -.30, 2.08, 'cast', .012); k.box(.20, -.47, 1.56, .33, -.30, 2.08, 'cast', .012)
    f = k.on('front', 0, -.50, 0); f.cyl((0, 1.98, -.06), (0, 1.98, .02), .115, 'cast', bevel=.01); f.cyl((0, 1.98, .02), (0, 1.98, .05), .055, 'steel'); f.bolts(-.075, 1.905, .075, 2.055, 2, 2, .009)
    for x in (-.265, .265): f.on('top', 0, 0, .03).bolts(x, 1.62, x, 2.02, 1, 5, .009)
    # die set and strip
    k.box(-.22, -.38, .985, .22, -.06, 1.025, 'steel', .004); k.box(-.13, -.30, 1.025, .13, -.12, 1.07, 'dark', .003);
    for x in (-.18, .18): k.cyl((x, -.10, 1.02), (x, -.10, 1.30), .017, 'bright'); k.cyl((x, -.10, 1.20), (x, -.10, 1.29), .027, 'brass'); k.on('top', x, -.33, 1.025).bolt(0, 0, .013)
    k.box(-.88, -.255, 1.072, .52, -.165, 1.0745, 'bright', 0); s = k.on('top', 0, 0, 1.0745); [s.cyl((.12 + .075 * i, -.21, 0), (.12 + .075 * i, -.21, .0006), .025, 'black', bevel=0) for i in range(6)]
    # roll feed on the left with the coil end
    k.box(-.80, -.34, .70, -.52, -.08, .98, 'grey', .010); k.box(-.80, -.34, 1.16, -.52, -.08, 1.24, 'grey', .010); [k.box(a, b, .98, a + .03, b + .03, 1.16, 'grey', .003) for a in (-.80, -.55) for b in (-.34, -.11)]; [k.cyl((x, -.30, z), (x, -.12, z), .036, 'steel') for x in (-.72, -.61) for z in (1.035, 1.112)]; k.box(-.74, -.28, .10, -.58, -.14, .70, 'grey', .008); k.box(-.80, -.36, .0, -.52, -.06, .10, 'dark', .008); q = k.on('front', -.66, -.34, .84); q.box(-.10, -.09, 0, .10, .09, .012, 'dark', .004); q.box(-.07, .02, .011, .07, .07, .013, 'screen', 0); q.text('FEED 60', 0, .045, .024, 'go', .0138); [q.button(-.05 + .05 * i, -.04, m, .010) for i, m in enumerate(('go', 'white', 'red'))]
    # flywheel, belt, motor, guard
    r = k.on('right', .40, 0, 0); r.tube([(.10, 2.145, .075), (.30, 2.36, .075), (.37, 2.36, .075)], .013, 'rubber', False); k.motor((.34, .34, 2.32), (-1, 0, 0), .11, .46, 'blue'); k.cyl((.36, .34, 2.32), (.52, .34, 2.32), .06, 'cast'); k.box(-.10, .22, 2.22, .30, .46, 2.25, 'grey', .004)
    # electrics, light curtain, two-hand control, chute and bin
    e = k.on('right', .40, 0, 0); e.box(.06, .46, 0, .46, 1.16, .17, 'light', .010); d = k.on('right', .57, 0, 0); d.door(.08, .48, .44, 1.14, 'light'); d.warn(.26, .98, .07, '!'); d.plate(.12, .54, .16, .09, 'CLUTCH')
    for x in (-.385, .385): k.box(x - .02, -.60, .98, x + .02, -.55, 1.44, 'yellow', .005); k.on('front', x, -.60, 0).box(-.010, 1.0, 0, .010, 1.42, .001, 'black', 0); k.box(x - .015, -.56, 1.05, x + .015, -.42, 1.08, 'grey', .003)
    k.box(-.03, -.78, .0, .29, -.52, .02, 'dark', .005); k.box(.10, -.66, .02, .16, -.60, .86, 'grey', .004); c = k.on('top', .13, -.66, .90, tilt=18); c.box(-.24, -.08, -.05, .24, .08, .03, 'yellow', .014); [c.cyl((x, 0, .03), (x, 0, .045), .030, 'black') for x in (-.17, .17)]; [c.spin([(0, .062), (.02, .060), (.026, .052), (.026, .040), (0, .040)], (x, 0, 0), (0, 0, 1), 'go', 32) for x in (-.17, .17)]; c.on('top', 0, 0, .03).stop(0, 0, .024)
    k.on('right', .38, 0, 0).slab([(-.30, .99), (-.12, .99), (-.12, 1.0), (-.30, 1.0)], 0, .01, 'steel', 0); k.tube([(.40, .10, 2.05), (.62, .30, 1.6), (.56, .30, 1.16)], .012, 'rubber')
    g = random.Random(4); k.box(.56, -.42, .02, .88, -.06, .03, 'blue', .004); [k.box(*a, 'blue', .004) for a in ((.56, -.42, .03, .572, -.06, .30), (.868, -.42, .03, .88, -.06, .30), (.56, -.42, .03, .88, -.408, .30), (.56, -.072, .03, .88, -.06, .30))]
    for i in range(70): x, y, z = g.uniform(.60, .84), g.uniform(-.38, -.10), g.uniform(.18, .27); v = Vector((g.uniform(-.7, .7), g.uniform(-.7, .7), 1)).normalized() * .0025; k.cyl(Vector((x, y, z)) - v, Vector((x, y, z)) + v, .026, 'bright', n=24, bevel=0)


def m26(k):
    """Drill and tap station: column drill with a tilting table, vice, tapping head and coolant."""
    k.box(-.30, -.32, 0, .30, .30, .075, 'cast', .016); [k.box(-.29, y, .064, .29, y + .02, .0765, 'black', 0) for y in (-.24, -.12)]; [k.on('top', x, y, .075).bolt(0, 0, .013) for x in (-.26, .26) for y in (-.28, .26)]
    k.cyl((0, .16, .07), (0, .16, .16), .095, 'cast', bevel=.012); k.cyl((0, .16, .1), (0, .16, 1.62), .056, 'bright', n=64); [k.on('top', .078 * math.cos(a), .16 + .078 * math.sin(a), .16).cap(0, 0, .007) for a in (.8, 2.4, 3.9, 5.5)]
    k.box(-.052, .10, .30, -.030, .118, 1.10, 'steel', .001); k.on('front', -.041, .10, 0).dots(0, .32, .001, 1.08, .018, .0045, 'black', .0008)
    # table on its arm, vice, part and chips
    k.box(-.08, -.02, .78, .08, .25, .90, 'cast', .02); k.box(-.24, -.36, .90, .24, .08, .945, 'cast', .008); [k.box(-.241, y, .936, .241, y + .016, .9465, 'black', 0) for y in (-.29, -.15, -.01)]; k.on('right', .08, .14, .84).wheel(0, 0, .07, .04); k.on('left', -.08, .16, .84).bolt(0, 0, .014)
    k.box(-.10, -.26, .945, .10, -.02, .975, 'cast', .006); k.box(-.09, -.075, .975, .09, -.04, 1.03, 'cast', .006); k.box(-.09, -.20, .975, .09, -.165, 1.03, 'cast', .006); k.box(-.06, -.165, .985, .06, -.075, 1.045, 'bright', .003); [k.on('top', x, -.12, 1.045).cyl((0, 0, 0), (0, 0, .0006), .009, 'black', bevel=0) for x in (-.038, .038)]; k.screws((0, -.40, .998), (0, -.20, .998), .010); k.cyl((-.06, -.40, .998), (.06, -.40, .998), .005, 'bright'); k.swarf(-.20, -.34, .20, .02, .947, 110, 8); k.swarf(-.08, -.18, .08, -.05, 1.046, 22, 9)
    # head: casting, belt cover, motor, quill, chuck and drill
    k.on('right', -.135, 0, 0).slab([(-.27, 1.36), (-.10, 1.32), (.24, 1.36), (.26, 1.44), (.26, 1.66), (.20, 1.70), (-.24, 1.70), (-.29, 1.64)], 0, .27, 'blue', .022); k.slab([(-.13, -.30), (.13, -.30), (.17, -.20), (.15, .22), (.09, .36), (-.09, .36), (-.15, .22), (-.17, -.20)], 1.70, 1.80, 'cream', .018); k.on('top', 0, 0, 1.80).bolts(-.08, -.20, .08, .24, 2, 2, .008); k.motor((0, .31, 1.68), (0, 0, -1), .082, .28, 'grey')
    f = k.on('front', 0, -.285, 0); f.plate(-.10, 1.55, .12, .07, 'DRILL + TAP'); f.button(.055, 1.60, 'go'); f.button(.095, 1.60, 'red'); f.cyl((.075, 1.54, 0), (.075, 1.54, .014), .015, 'black', n=24); f.warn(-.08, 1.47, .045, '!'); f.box(-.01, 1.41, 0, .10, 1.50, .004, 'white', .001); [f.box(0, 1.42 + i * .018, .004, .09, 1.424 + i * .018, .0045, 'dark', 0) for i in range(4)]
    k.on('left', -.135, -.02, 1.52).stop(0, 0, .024); k.on('left', -.135, .12, 1.52).plate(-.06, -.05, .12, .09, 'SPEEDS'); k.tube([(.06, .22, 1.40), (.13, .0, 1.30), (.09, -.08, 1.20), (.02, -.10, 1.10)], .007, 'coolant'); k.cyl((.03, -.095, 1.115), (.012, -.105, 1.085), .008, 'brass', r2=.003)
    k.tube([(-.05, .33, 1.42), (-.16, .37, 1.0), (-.18, .36, .3), (-.24, .38, .012), (-.40, .38, .012)], .009, 'rubber')
    # tapping arm folded on the column and a small stand of taps
    k.cyl((0, .16, 1.18), (0, .16, 1.25), .072, 'dark'); k.box(.05, .12, 1.195, .34, .18, 1.235, 'orange', .008); k.box(.30, -.10, 1.20, .355, .17, 1.23, 'orange', .008); k.cyl((.328, -.09, 1.30), (.328, -.09, 1.12), .024, 'orange'); k.cyl((.328, -.09, 1.12), (.328, -.09, 1.08), .015, 'steel'); k.screws((.328, -.09, 1.08), (.328, -.09, 1.02), .006, 'bright', 10)
    k.box(.33, -.30, .0, .47, -.08, .70, 'blue', .008); k.on('front', .40, -.30, 0).door(-.06, .08, .06, .66, 'blue'); k.box(.32, -.31, .70, .48, -.07, .715, 'rubber', .004); [k.screws((.35 + .035 * i, -.27 + .05 * j, .715), (.35 + .035 * i, -.27 + .05 * j, .765 + .006 * i), .005 + .001 * i, 'bright') for i in range(4) for j in range(4)]


def m33(k):
    """Spot welder: transformer cabinet, copper arms and tips, water hoses, air cylinder, foot switch and pressed parts."""
    k.box(-.26, -.10, .06, .26, .40, 1.62, 'blue', .016); k.box(-.29, -.13, 0, .29, .43, .07, 'dark', .008); [k.on('top', x, y, .07).bolt(0, 0, .011) for x in (-.27, .27) for y in (-.11, .41)]
    r = k.on('right', .26, 0, 0); r.door(-.06, .74, .36, 1.54, 'blue'); r.vent(-.03, .18, .33, .60, 13); r.warn(.15, 1.40, .09, '!'); r.plate(.05, .86, .20, .12, '75 kVA'); f = k.on('front', 0, -.10, 0); f.vent(-.18, .16, .18, .46, 9)
    # arms, holders, tips and cylinder
    k.box(-.10, -.18, .80, .10, -.09, .98, 'cast', .012); k.cyl((0, -.16, .89), (0, -.44, .89), .036, 'copper'); k.cyl((0, -.41, .86), (0, -.41, 1.00), .024, 'copper'); k.cyl((0, -.41, 1.00), (0, -.41, 1.035), .016, 'copper', r2=.007); k.box(-.045, -.445, .855, .045, -.375, .925, 'copper', .008); [k.on('front', x, -.445, .89).cap(0, 0, .007) for x in (-.028, .028)]
    k.box(-.12, -.46, 1.30, .12, -.09, 1.42, 'blue', .016); k.cyl((0, -.41, 1.42), (0, -.41, 1.68), .062, 'light', bevel=.006); [k.cyl((.052 * a, -.41 + .052 * b, 1.42), (.052 * a, -.41 + .052 * b, 1.70), .007, 'bright', n=14) for a in (-1, 1) for b in (-1, 1)]; k.box(-.068, -.478, 1.68, .068, -.342, 1.71, 'dark', .005)
    for x, z, m in ((-.05, .86, 'coolant'), (.05, .86, 'red'), (-.05, 1.12, 'coolant'), (.05, 1.12, 'red')): k.tube([(x, -.40, z), (x * 2.6, -.36, z - .06), (x * 3.2, -.22, z - .03), (x * 3, -.10, z - .12)], .0065, m); k.cyl((x * .4, -.405, z), (x, -.40, z), .0085, 'brass', n=6)
    # weld timer
    p = k.on('front', .0, -.10, 1.525); p.box(-.21, -.075, 0, .21, .075, .012, 'dark', .005); p.box(-.19, -.02, .011, -.05, .055, .013, 'screen', 0); p.text('8.4 kA', -.12, .032, .026, 'go', .0138); p.text('12 CYC', -.12, 0, .020, 'go', .0138); [p.button(-.01 + .042 * i, .03, m, .011) for i, m in enumerate(('go', 'white', 'yellow'))]; p.stop(.165, -.005, .024); [p.cyl((-.01 + .045 * i, -.035, .012), (-.01 + .045 * i, -.035, .024), .013, 'black', n=24) for i in range(3)]
    k.cyl((.16, .10, 1.62), (.16, .10, 1.66), .02, 'brass'); k.tube([(.16, .10, 1.66), (.17, -.10, 1.80), (.06, -.38, 1.79), (0, -.41, 1.71)], .007, 'coolant'); k.cyl((-.16, .20, 1.62), (-.16, .20, 1.74), .034, 'bright'); k.on('front', -.16, .165, 1.69).dial(0, 0, .03)
    # foot switch, tables with parts, screen for the sparks
    k.box(-.09, -.44, 0, .09, -.24, .012, 'dark', .003); k.box(-.075, -.43, .012, .075, -.27, .045, 'yellow', .010); k.on('right', -.085, 0, 0).slab([(-.44, .05), (-.24, .11), (-.24, .118), (-.44, .058)], 0, .17, 'yellow', .003); k.tube([(0, -.24, .03), (.10, -.18, .012), (.20, -.14, .05)], .008, 'rubber')
    for s in (-1, 1):
        a, b = sorted((s * .36, s * .78)); k.box(a, -.40, .72, b, .10, .745, 'steel', .004); [k.leg(x, y, .72, 'grey', .016) for x in (a + .04, b - .04) for y in (-.36, .06)]; k.box(a + .02, -.36, .24, b - .02, .06, .255, 'grey', .003)
    for i in range(9): k.box(-.72, -.30, .745 + i * .0085, -.46, -.02, .750 + i * .0085, 'steel', .0015)
    k.on('top', 0, 0, .8185).bolts(-.69, -.27, -.49, -.05, 2, 2, .008)
    for i in range(5): x = .42 + .066 * i; k.on('right', x, 0, 0).slab([(-.32, .746), (-.04, .746), (-.04, .752), (-.314, .752), (-.314, .85), (-.32, .85)], 0, .05, 'steel', .0008); [k.on('top', x + .025, y, .752).cyl((0, 0, 0), (0, 0, .0006), .006, 'grey', bevel=0) for y in (-.26, -.18, -.10)]
    k.box(-.70, -.30, .255, -.44, -.04, .40, 'card', .003); k.box(.44, -.28, .255, .70, -.04, .36, 'coolant', .004)


def m40(k):
    """Deburr station: twin-wheel grinder, belt linisher, downdraught bench and extraction."""
    bench(k, 1.5, .78, .84, 'grey', 'steel', .035); k.box(-.71, -.33, .28, .20, .32, .78, 'grey', .010); f = k.on('front', 0, -.33, 0); f.door(-.68, .31, -.26, .75, 'grey'); f.door(-.24, .31, .17, .75, 'grey', 'left'); t = k.on('top', 0, 0, .84)
    t.box(-.70, -.36, 0, .02, .02, .004, 'dark', .002); t.dots(-.685, -.345, .012, .012, .021, .0072, 'black', .0046)
    # grinder
    g = k.on('top', .42, .02, .84); g.box(-.10, -.10, 0, .10, .10, .03, 'cast', .008); g.box(-.05, -.05, .03, .05, .05, .12, 'cast', .012); [g.on('top', x, y, .03).bolt(0, 0, .009) for x in (-.08, .08) for y in (-.08, .08)]; k.cyl((.30, .02, 1.06), (.54, .02, 1.06), .085, 'green', bevel=.014); [k.cyl((.33 + .03 * i, .02, 1.06), (.337 + .03 * i, .02, 1.06), .089, 'green', bevel=.002) for i in range(7)]; q = k.on('front', .42, -.065, 1.05); q.box(-.04, -.03, -.01, .04, .03, .012, 'black', .004); q.button(-.018, 0, 'go', .009); q.button(.018, 0, 'red', .009)
    for x, s in ((.225, -1), (.615, 1)):
        k.cyl((x - .02, .02, 1.06), (x + .02, .02, 1.06), .100, 'cream' if s < 0 else 'light', bevel=.004, n=64); k.cyl((x + s * .021, .02, 1.06), (x + s * .027, .02, 1.06), .034, 'steel'); k.cyl((x + s * .027, .02, 1.06), (x + s * .04, .02, 1.06), .013, 'steel', n=6)
        c = [(.02 + .118 * math.cos(math.radians(a)), 1.06 + .118 * math.sin(math.radians(a))) for a in range(-70, 146, 8)]; h = [(.02 + .104 * math.cos(math.radians(a)), 1.06 + .104 * math.sin(math.radians(a))) for a in range(145, -71, -8)]; k.on('right', x - .032, 0, 0).slab(c + h, 0, .064, 'green', .002); k.box(x - .035, -.16, 1.035, x + .035, -.085, 1.045, 'steel', .002); k.box(x - .008, -.13, .96, x + .008, -.09, 1.036, 'steel', .002); k.on('front', x, -.12, 1.17, tilt=-35).box(-.05, -.05, 0, .05, .05, .005, 'shine', .001); k.cyl((x, -.09, 1.15), (x, -.05, 1.17), .005, 'bright')
    # belt linisher
    l = k.on('front', -.34, .20, .84); l.box(-.12, 0, -.10, .12, .05, .10, 'cast', .010); l.box(-.045, .05, -.04, .045, .42, .0, 'blue', .008); l.box(-.055, .10, .005, .055, .40, .012, 'copper', .001); [l.cyl((-.056, y, -.018), (.056, y, -.018), .030, 'copper') for y in (.10, .40)]; l.box(-.09, .13, .012, .09, .145, .10, 'steel', .003); k.motor((-.30, .235, .95), (1, 0, 0), .055, .20, 'blue')
    # extraction hood and duct
    k.tube([(.62, .20, 1.10), (.62, .33, 1.30), (.42, .35, 1.55), (.10, .35, 1.62), (.10, .35, 1.88)], .058, 'light'); [k.cyl((.10, .35, 1.64 + .03 * i), (.10, .35, 1.645 + .03 * i), .061, 'light', bevel=.002) for i in range(8)]; k.tube([(.225, .13, 1.06), (.23, .28, 1.20), (.16, .34, 1.45), (.10, .35, 1.60)], .038, 'dark'); k.box(.0, .30, 1.70, .20, .312, 1.76, 'light', .003)
    # work: castings before and after, files, brushes, gloves
    g = random.Random(6); [k.box(-.62 + .15 * i, -.28, .846, -.51 + .15 * i, -.17, .876, 'bright' if i > 1 else 'steel', .008 if i > 1 else .0015) for i in range(4)]; [k.on('top', -.565 + .15 * i, -.225, .876).cyl((0, 0, 0), (0, 0, .0006), .022, 'black', bevel=0) for i in range(4)]
    for i, m in enumerate(('red', 'yellow', 'wood')): k.cyl((-.10, -.31 + .05 * i, .858), (-.20, -.31 + .05 * i, .858), .013, m, n=20, bevel=.004); k.box(-.38 + .02 * i, -.32 + .05 * i, .853, -.20, -.30 + .05 * i, .858, 'steel', .001)
    k.swarf(.10, -.36, .72, -.10, .841, 170, 5); k.box(.24, -.28, .27, .70, .28, .285, 'grey', .003); k.on('top', 0, 0, .285).bin(.28, -.24, .18, .30, .15, 'coolant', 'steel', 3); k.on('top', 0, 0, .285).bin(.49, -.24, .18, .30, .15, 'leaf', 'bright', 4); k.on('front', .60, -.335, .72).plate(-.09, -.03, .18, .06, 'EYE PROTECTION', 1)


def m62(k):
    """ESD bench: dissipative mat, soldering station, microscope, boards in work, reels and a wrist strap point."""
    bench(k, 1.8, .72, .78, 'cream', 'light', .035); k.drawers(-.82, -.32, -.42, .28, .20, .74, 4, 'cream'); k.box(-.80, -.35, .78, .80, .12, .784, 'mat', .002); k.box(-.36, -.26, .25, .80, .28, .266, 'light', .003); k.on('front', .10, -.36, .765).plate(-.09, -.016, .18, .03, 'ESD PROTECTED AREA', 0, 'yellow')
    for x in (-.86, .86): k.box(x - .016, .29, .78, x + .016, .325, 1.36, 'cream', .003)
    k.box(-.88, .12, 1.08, .88, .34, 1.10, 'light', .004); k.lamp(-.71, .71, .03, 1.31, .31)
    for i in range(7): x = -.80 + .1 * i; k.on('left', x, .22, 1.19).spin([(0, 0), (.085, 0), (.085, .003), (.03, .003), (.03, .014), (.085, .014), (.085, .017), (0, .017)], (0, 0, 0), (0, 0, 1), ('blue', 'white', 'black', 'blue', 'white', 'violet', 'black')[i], 48); k.cyl((x - .013, .22, 1.19), (x - .004, .22, 1.19), .066, 'cream', bevel=0)
    for i in range(6): k.on('top', 0, 0, 1.10).bin(.0 + .14 * i, .13, .125, .18, .08, 'black' if i % 2 else 'blue', 'brass' if i % 2 else 'bright', i)
    # microscope on its arm, board under it
    k.box(-.10, -.02, .784, .10, .10, .80, 'white', .008); k.cyl((0, .06, .80), (0, .06, 1.06), .013, 'bright'); k.box(-.03, -.12, .96, .03, .08, 1.0, 'white', .010); k.cyl((0, -.13, .91), (0, -.13, 1.02), .032, 'white', bevel=.006); k.cyl((0, -.13, .88), (0, -.13, .91), .025, 'black'); [k.cyl((x, -.15, 1.02), (x * 1.3, -.21, 1.085), .015, 'black') for x in (-.026, .026)]; [k.on('right' if s > 0 else 'left', s * .03, -.03, .98).cyl((0, 0, 0), (0, 0, .025), .017, 'black') for s in (-1, 1)]; k.spin([(.026, 0), (.036, 0), (.036, .009), (.026, .009), (.026, 0)], (0, -.13, .872), (0, 0, 1), 'glow')
    def board(x, y, w, d, seed):
        g = random.Random(seed); k.box(x, y, .786, x + w, y + d, .789, 'board', .0004); t = k.on('top', x, y, .789); [t.cyl((a, b, 0), (a, b, .0005), .004, 'brass', n=16, bevel=0) for a in (.008, w - .008) for b in (.008, d - .008)]
        for i in range(24): a, b, e, c = g.uniform(.02, w - .03), g.uniform(.015, d - .025), g.uniform(.004, .02), g.uniform(.004, .014); t.box(a, b, 0, a + e, b + c, g.uniform(.002, .006), g.choice(('black', 'black', 'steel', 'wood', 'blue')), .0004)
        t.box(w * .35, d * .35, 0, w * .62, d * .72, .004, 'black', .0006); [t.box(w * .35 + i * w * .027, d * .32, 0, w * .35 + i * w * .027 + .0014, d * .75, .0014, 'bright', 0) for i in range(11)]; [t.cyl((w * .8, d * (.25 + .2 * i), 0), (w * .8, d * (.25 + .2 * i), .014), .006, 'blue' if i else 'black', n=20, bevel=.001) for i in range(3)]; t.box(.004, d * .3, 0, .018, d * .7, .012, 'white', .001)
    board(-.08, -.19, .16, .12, 1); [board(-.68 + .19 * i, -.30, .15, .11, 2 + i) for i in range(2)]; board(.22, -.31, .15, .11, 9)
    # soldering station, iron, tip cleaner, fume arm, tools, scope
    k.box(.36, -.02, .784, .52, .11, .90, 'dark', .008); q = k.on('front', .44, -.02, .85); q.box(-.06, -.005, 0, .02, .035, .001, 'screen', 0); q.text('350', -.02, .015, .028, 'red', .0014); q.cyl((.05, .015, 0), (.05, .015, .014), .015, 'light', n=24); q.button(-.04, -.035, 'go', .007); k.spin([(0, 0), (.045, 0), (.045, .012), (.03, .014), (.018, .06), (.014, .06), (.024, .012), (0, .012)], (.62, -.06, .784), (0, 0, 1), 'dark'); k.cyl((.70, .02, .784), (.70, .02, .81), .032, 'bright'); k.cyl((.70, .02, .806), (.70, .02, .812), .027, 'brass', bevel=0); k.swarf(.68, .0, .72, .04, .811, 14, 2)
    k.tube([(.78, .30, 1.10), (.74, .22, 1.30), (.60, .02, 1.26), (.52, -.12, 1.08)], .024, 'dark'); k.spin([(.024, .04), (.065, 0), (.069, 0), (.027, .045)], (.51, -.135, 1.045), (.1, .15, 1), 'dark'); k.box(-.40, -.02, .784, -.14, .13, .93, 'light', .008); s = k.on('front', -.27, -.02, .857); s.box(-.12, -.055, 0, .02, .06, .001, 'screen', 0); [s.cyl((.05 + .035 * (i % 2), .04 - .03 * (i // 2), 0), (.05 + .035 * (i % 2), .04 - .03 * (i // 2), .010), .009, 'dark', n=18) for i in range(6)]
    for i, (m, l) in enumerate((('red', .13), ('yellow', .12), ('blue', .11))): k.cyl((-.32 + .03 * i, -.18, .791), (-.32 + .03 * i, -.18 - l * .45, .791), .007, m, n=14); k.cyl((-.32 + .03 * i, -.18, .791), (-.32 + .03 * i, -.18 + l * .5, .791), .002, 'bright', n=10)
    k.on('front', .60, -.36, .765).button(0, 0, 'yellow', .010); k.tube([(.60, -.375, .765), (.62, -.40, .70), (.68, -.37, .74), (.70, -.30, .786), (.74, -.24, .788)], .003, 'blue'); k.box(.0, -.2, .27, .30, .16, .44, 'black', .005); k.box(.36, -.2, .27, .66, .16, .40, 'blue', .005)


def pallet(k, x, y, w=1.2, d=1.0):
    """Four-way wooden pallet with nailed boards."""
    g = random.Random(int(x * 31 + y * 17))
    for j in range(3): b = y + (d - .10) * j / 2; k.box(x, b, 0, x + w, b + .10, .022, 'wood', .003); k.box(x, b, .100, x + w, b + .10, .122, 'wood', .003); [k.box(x + (w - .145) * i / 2, b, .022, x + (w - .145) * i / 2 + .145, b + .10, .100, 'wood', .004) for i in range(3)]
    for i in range(7):
        a = x + (w - .11) * i / 6 + (g.uniform(-.004, .004) if 0 < i < 6 else 0); k.box(a, y, .122, a + .11, y + d, .144, 'wood', .003); t = k.on('top', 0, 0, .144); [t.cyl((a + q, y + .05 + (d - .10) * j / 2, 0), (a + q, y + .05 + (d - .10) * j / 2, .001), .004, 'steel', n=8, bevel=0) for q in (.03, .08) for j in range(3)]


def cartons(k, x, y, z, w, d, h, nx, ny, seed):
    """One layer of cartons: tape, labels, print and small gaps, as people stack them."""
    g = random.Random(seed); a, b = w / nx, d / ny
    for i in range(nx):
        for j in range(ny):
            q = g.uniform(-.006, .006); X, Y = x + i * a + .004 + q, y + j * b + .004 + g.uniform(-.006, .006); E, F, Z = X + a - .010, Y + b - .010, z + h - g.uniform(0, .006); k.box(X, Y, z, E, F, Z, g.choice(('card', 'card', 'carton')), .006)
            m = (X + E) / 2; k.box(m - .025, Y - .0006, z + h * .62, m + .025, F + .0006, Z + .0006, 'tape', 0); f = k.on('front', 0, Y, 0); f.box(E - .15, z + .05, 0, E - .04, z + .13, .0008, 'white', 0); [f.box(E - .14 + .012 * n, z + .06, .0007, E - .134 + .012 * n, z + .10, .0011, 'black', 0) for n in range(8)]
            r = k.on('right', E, 0, 0); r.box(Y + .05, z + .05, 0, Y + .17, z + .13, .0008, 'white', 0); [r.box(Y + .06 + .012 * n, z + .06, .0007, Y + .066 + .012 * n, z + .10, .0011, 'black', 0) for n in range(8)]; r.slab([(F - .09, z + .06), (F - .06, z + .06), (F - .06, z + .11), (F - .045, z + .11), (F - .075, z + .15), (F - .105, z + .11), (F - .09, z + .11)], 0, .0006, 'dark', 0)


def stack(k, layers):
    """A pallet with one to four layers of cartons, strapped once it is high."""
    pallet(k, -.60, -.50); cuts = ((3, 2), (2, 2), (3, 2), (4, 2)); h = .36
    for n in range(layers): c = cuts[n]; cartons(k, -.58, -.48, .146 + n * h, 1.16, .96, h, *(c if n % 2 == 0 else c[::-1]), n + layers)
    if layers > 2:
        z = .146 + layers * h + .002
        for x in (-.28, .28): k.box(x - .008, -.484, .10, x + .008, .484, z, 'strap', .001)
        for x in (-.585, .575): [k.box(x, y, .146, x + .010, y + .05, z, 'card', 0) for y in (-.485, .435)]


def stack0(k): pallet(k, -.60, -.50)   # nothing left on it
def stack1(k): stack(k, 1)
def stack2(k): stack(k, 2)
def stack3(k): stack(k, 3)
def stack4(k): stack(k, 4)


def tote(k, x, y, w, d, h, mat):
    """Open stacking box with a rim, ribs and a label holder."""
    k.box(x, y, 0, x + w, y + d, .008, mat, .003)
    for a in ((x, y, x + w, y + .008), (x, y + d - .008, x + w, y + d), (x, y, x + .008, y + d), (x + w - .008, y, x + w, y + d)): k.box(a[0], a[1], 0, a[2], a[3], h, mat, .002)
    for a in ((x - .012, y - .012, x + w + .012, y + .004), (x - .012, y + d - .004, x + w + .012, y + d + .012), (x - .012, y, x + .004, y + d), (x + w - .004, y, x + w + .012, y + d)): k.box(a[0], a[1], h - .022, a[2], a[3], h, mat, .004)
    for i in range(1, 6): k.box(x + w * i / 6 - .004, y - .007, .02, x + w * i / 6 + .004, y, h - .02, mat, .001)
    k.box(x + w * .3, y - .010, h * .3, x + w * .7, y - .006, h * .7, 'white', 0); [k.box(x + w * .33 + i * .014, y - .0106, h * .38, x + w * .33 + i * .014 + .005, y - .0099, h * .6, 'black', 0) for i in range(int(w * .3 / .014))]


def dolly(k):
    """The low trolley under a batch, so that every batch stands on the floor in the same way."""
    k.box(-.46, -.34, .115, .46, .34, .14, 'grey', .006)
    for x in (-.38, .38):
        for y in (-.26, .26): k.cyl((x, y - .014, .05), (x, y + .014, .05), .05, 'rubber', bevel=.006); k.box(x - .03, y - .022, .05, x + .03, y + .022, .117, 'steel', .003)
    return k.shift(0, 0, .14)


def unit(k, x, y, stage):
    """One enclosure: 0 folded case, 1 with its plate and parts, 2 closed with door, label and lamp."""
    w, d, h = .24, .17, .20; m = 'light' if stage < 2 else 'cream'
    k.box(x, y + d - .004, 0, x + w, y + d, h, m, .001); k.box(x, y, 0, x + w, y + d, .004, m, .001); [k.box(a, y, 0, a + .004, y + d, h, m, .001) for a in (x, x + w - .004)]; k.box(x, y, h - .004, x + w, y + d, h, m, .001)
    f = k.on('front', x, y + d - .01, 0)
    if stage == 1: f.box(.02, .02, 0, w - .02, h - .02, .004, 'board', .001); [f.box(.035 + .032 * i, .11, .004, .06 + .032 * i, .16, .05, 'dark' if i % 2 else 'blue', .002) for i in range(5)]; [k.tube([(x + .05 + .04 * i, y + .12, .11), (x + .06 + .04 * i, y + .07, .07), (x + .07 + .03 * i, y + .12, .03)], .003, c) for i, c in enumerate(('red', 'yellow', 'coolant'))]
    if stage == 2: f = k.on('front', x, y, 0); f.box(.004, .004, 0, w - .004, h - .004, .010, 'cream', .003); f.plate(.03, .125, .09, .045, 'UNIT', 2); f.button(.185, .15, 'go', .009); f.button(.155, .15, 'white', .007); f.cyl((w - .025, .08, .010), (w - .025, .08, .022), .010, 'steel'); f.warn(.06, .06, .035)


def work0(k):
    """Raw material: bar, tube and sheet with their protective paper, strapped."""
    k = dolly(k); g = random.Random(2)
    for i in range(7): k.cyl((-.55 + g.uniform(-.02, .02), -.28 + .047 * i, .024), (.55, -.28 + .047 * i, .024), .022, 'bright' if i % 3 else 'steel', n=28, bevel=.001)
    for i in range(5): k.cyl((-.52 + g.uniform(-.02, .02), -.255 + .047 * i, .064), (.54, -.255 + .047 * i, .064), .022, 'steel', n=28, bevel=.001)
    for i in range(9): k.box(-.42 + g.uniform(-.004, .004), .07, .001 + .0065 * i, .42, .32, .0055 + .0065 * i, 'steel' if i < 8 else 'film', .0008)
    for x in (-.3, .3): k.box(x - .008, -.31, .085, x + .008, .05, .088, 'strap', .001); k.box(x - .008, .06, .058, x + .008, .33, .061, 'strap', .001)
    k.box(.05, .13, .0601, .2, .23, .0606, 'white', 0); k.box(.07, .15, .0605, .18, .155, .061, 'black', 0); k.box(.07, .19, .0605, .15, .195, .061, 'black', 0)


def work1(k):
    """Cut blanks in two boxes, swarf still on them."""
    k = dolly(k); g = random.Random(5); tote(k, -.44, -.30, .42, .60, .20, 'blue'); tote(k, .02, -.30, .42, .60, .20, 'blue')
    for i in range(34): x, y, z = g.uniform(-.38, -.08), g.uniform(-.24, .24), g.uniform(.09, .18); v = Vector((g.uniform(-1, 1), g.uniform(-1, 1), g.uniform(-.25, .4))).normalized() * .034; p = Vector((x, y, z)); k.cyl(p - v, p + v, .023, 'bright', n=28, bevel=.0015)
    for j in range(3): [k.box(.05, -.27 + .19 * j, .06 + .010 * i, .41, -.10 + .19 * j, .066 + .010 * i, 'steel', .001) for i in range(12)]
    k.swarf(-.40, -.26, .40, .26, .185, 30, 7)


def work2(k):
    """Units half built on a foam tray, with a box of parts beside them."""
    k = dolly(k); k.box(-.45, -.33, 0, .45, .33, .03, 'foam', .006); k = k.shift(0, 0, .03)
    for i in range(3): unit(k, -.43 + .29 * i, .10, 1)
    for i in range(2): unit(k, -.43 + .29 * i, -.16, 1 if i else 0)
    k.bin(.16, -.30, .24, .26, .11, 'yellow', 'brass', 3); k.box(-.40, -.31, 0, -.16, -.19, .003, 'white', 0); k.box(-.38, -.29, .003, -.22, -.285, .0035, 'dark', 0)


def work3(k):
    """Finished units in their foam, checked and tagged."""
    k = dolly(k); k.box(-.45, -.33, 0, .45, .33, .03, 'foam', .006); k = k.shift(0, 0, .03)
    for i in range(3):
        for j in range(2): unit(k, -.42 + .29 * i, .08 - .25 * j, 2); k.on('top', -.42 + .29 * i, .08 - .25 * j, .2).box(.15, .05, 0, .21, .11, .001, 'go', 0)


def work4(k):
    """Packed: labelled cartons, taped and strapped."""
    k = dolly(k); cartons(k, -.45, -.33, 0, .90, .66, .24, 3, 2, 11); cartons(k, -.45, -.33, .24, .60, .66, .24, 2, 2, 12)
    k.box(-.158, -.334, -.01, -.142, .334, .482, 'strap', .001)


def van0(k):
    """Box-bodied delivery van that heads for +x: cab, glass, wheels, lamps, roller door, load bed rail."""
    z = .34; k.box(-2.1, -.62, z, 1.95, .62, z + .14, 'dark', .02); k.box(-2.12, -.88, z + .14, .72, .88, 2.32, 'white', .03)
    for x, X in ((-2.14, -2.08), (.68, .74)): k.box(x, -.90, z + .12, X, .90, 2.34, 'light', .012)
    for y in (-.895, .875): k.box(-2.12, y, z + .12, .72, y + .02, z + .20, 'light', .004); k.box(-2.12, y, 2.26, .72, y + .02, 2.34, 'light', .004)
    k.on('left', -2.14, 0, 0).box(-.78, z + .20, 0, .78, 2.22, .02, 'steel', .004); [k.on('left', -2.14, 0, 0).box(-.77, z + .24 + i * .105, .02, .77, z + .33 + i * .105, .032, 'light', .008) for i in range(18)]; k.on('left', -2.14, 0, 0).box(-.10, z + .30, .03, .10, z + .34, .07, 'dark', .006)
    # cab: side outline from the box to the bumper, with its glass set in
    side = [(.76, z + .02), (1.98, z + .02), (2.06, z + .14), (2.06, .86), (1.98, 1.02), (1.66, 1.14), (1.30, 1.98), (1.18, 2.06), (.76, 2.06)]; f = k.on('front', 0, .80, 0); f.slab(side, 0, 1.60, 'blue', .05)
    glass = [(.92, 1.20), (1.56, 1.20), (1.26, 1.90), (.92, 1.90)]
    for y in (-.803, .797): k.on('front', 0, y + .006, 0).slab(glass, 0, .008, 'screen', .012)
    k.on('front', 0, .70, 0).slab([(1.675, 1.165), (1.700, 1.175), (1.345, 1.955), (1.320, 1.945)], 0, 1.40, 'screen', .008)
    d = k.on('front', 0, -.80, 0); d.tube([(.86, z + .22, .002), (.86, 1.96, .002), (1.27, 1.96, .002), (1.62, 1.16, .002), (1.60, .74, .002), (1.42, z + .30, .002), (.86, z + .22, .002)], .005, 'black', False); d.box(.92, 1.02, 0, 1.08, 1.06, .022, 'black', .006)
    for y, s in ((-.80, -1), (.80, 1)): k.box(1.46, y + (s * .02 if s > 0 else -.20), 1.16, 1.54, y + (.20 if s > 0 else -.02), 1.50, 'black', .02)
    r = k.on('right', 2.06, 0, 0); r.box(-.78, z, -.04, .78, z + .24, .05, 'dark', .03); r.box(-.42, .66, -.01, .42, .82, .012, 'black', .01); [r.box(-.40, .675 + .034 * i, .01, .40, .69 + .034 * i, .02, 'light', .002) for i in range(4)]; r.box(-.22, z + .06, .05, .22, z + .16, .056, 'white', .002); r.text('UNM 001', 0, z + .11, .09, 'black', .058)
    for y in (-.60, .60): r.box(y - .15, .66, -.02, y + .15, .84, .014, 'bright', .02); r.cyl((y, .75, .012), (y, .75, .020), .062, 'white'); r.box(y - .13, z + .06, .045, y + .13, z + .12, .058, 'tape', .006)
    for x in (1.42, -1.35):
        for y, s in ((-.74, -1), (.74, 1)):
            k.cyl((x, y - .11, .345), (x, y + .11, .345), .345, 'rubber', bevel=.04, n=56); k.cyl((x, y + s * .085, .345), (x, y + s * .114, .345), .215, 'light', bevel=.01); k.cyl((x, y + s * .11, .345), (x, y + s * .125, .345), .075, 'dark')
            [k.cyl((x + .13 * math.cos(q), y + s * .112, .345 + .13 * math.sin(q)), (x + .13 * math.cos(q), y + s * .124, .345 + .13 * math.sin(q)), .013, 'steel', n=6) for q in [math.tau * i / 6 for i in range(6)]]
            k.on('front', x, y + (-.115 if s < 0 else .13), 0).slab([(.44 * math.cos(math.radians(q)), .36 + .42 * math.sin(math.radians(q))) for q in range(0, 181, 12)] + [(.37 * math.cos(math.radians(q)), .35 + .37 * math.sin(math.radians(q))) for q in range(180, -1, -12)], 0, .02, 'black', .002)
    # what is painted on the box
    p = k.on('front', -.70, -.88, 0); p.box(-1.40, 1.16, 0, 1.40, 1.30, .002, 'orange', 0); p.box(-1.40, 1.34, 0, 1.40, 1.38, .002, 'dark', 0); p.text('DISTRICT FREIGHT', 0, 1.72, .27, 'dark', .002); p.box(-.62, z + .24, 0, .62, z + .30, .03, 'steel', .004)
    k.box(.10, -.60, 2.32, .50, -.20, 2.42, 'light', .02); [k.box(1.0 + .0, y - .05, 2.05, 1.08, y + .05, 2.085, 'yellow', .01) for y in (-.5, .5)]


def litter0(k): k.swarf(-.11, -.08, .11, .08, .001, 60, 21)
def litter1(k): k.swarf(-.07, -.10, .07, .10, .001, 34, 22); [k.cyl((-.05 + .04 * i, .03 * i - .02, .008), (-.03 + .04 * i, .03 * i, .008), .007, 'bright', n=20, bevel=.001) for i in range(3)]
def litter2(k): k.box(-.07, -.02, 0, .05, .01, .004, 'card', .001); k.on('top', .02, .05, .002, turn=40).box(-.04, -.012, 0, .05, .012, .003, 'card', .001); k.on('top', -.05, .06, 0, turn=-25).box(-.03, -.02, 0, .03, .02, .0008, 'white', 0)
def litter3(k): [k.tube([(x, y, .003), (x + .03, y + .02 * s, .010), (x + .07, y - .01 * s, .003)], .0014, m) for x, y, s, m in ((-.06, .03, 1, 'black'), (-.02, -.04, -1, 'white'), (.0, .06, 1, 'black'), (-.08, -.03, 1, 'coolant'))]
def litter4(k): k.on('top', 0, 0, 0, turn=20).box(-.06, -.05, 0, .06, .05, .006, 'coolant', .003); k.on('top', .02, .02, .004, turn=-15).box(-.05, -.03, 0, .04, .03, .008, 'coolant', .004)
def litter5(k): [k.on('top', x, y, .006).cyl((0, 0, -.006), (0, 0, .004), .010, m, n=6) for x, y, m in ((-.05, .0, 'steel'), (.03, .05, 'brass'), (.06, -.04, 'steel'))]; k.cyl((-.02, -.05, .006), (.03, -.07, .006), .005, 'bright', n=16); k.cyl((.03, -.07, .006), (.036, -.0724, .006), .010, 'bright', n=6)


def w01(k, t):
    """The head comes down through the bar as the cut goes on; t is None while the saw waits."""
    k = k.swing((0, .275, 1.105), -24 if t is None else (-10, -4, 2, 8)[t]); turn = 0 if t is None else t * .37
    h = k.on('right', .10, 0, 0)  # x is y, y is z, z is x
    h.slab([(-.13, 1.10), (-.09, 1.02), (.06, 1.00), (.30, 1.04), (.33, 1.12), (.29, 1.23), (.14, 1.30), (-.06, 1.29), (-.13, 1.21)], .0, .15, 'orange', .02); h.slab([(-.09, 1.12), (-.06, 1.05), (.05, 1.035), (.20, 1.06), (.22, 1.14), (.12, 1.25), (-.04, 1.25), (-.09, 1.19)], .148, .166, 'grey', .008)
    e = k.on('right', .266, 0, 0); [e.cap(y, z, .008) for y, z in ((-.07, 1.13), (-.045, 1.067), (.05, 1.052), (.185, 1.075), (.2, 1.14), (.11, 1.232), (-.03, 1.232))]; e.plate(.02, 1.10, .11, .07, '26 / 52 RPM', 2); e.cyl((-.03, 1.15, 0), (-.03, 1.15, .012), .02, 'brass'); e.cyl((-.03, 1.15, .012), (-.03, 1.15, .014), .013, 'screen')
    cy, cz, n = -.015, 1.085, 80; b = k.on('right', .063, 0, 0); teeth = []
    for i in range(n):
        for t, q in ((0, .168), (.32, .181), (.42, .181), (.5, .168)): a = -math.tau * (i + t + turn) / n; teeth.append((cy + q * math.cos(a), cz + q * math.sin(a)))
    b.slab(teeth, 0, .004, 'steel', 0); b.cyl((cy, cz, -.012), (cy, cz, .036), .05, 'steel'); b.cyl((cy, cz, -.022), (cy, cz, -.010), .022, 'dark', n=6)
    g = [(cy + .202 * math.cos(math.radians(a)), cz + .202 * math.sin(math.radians(a))) for a in range(-8, 199, 6)]; guard = k.on('right', .04, 0, 0); inner = [(cy + .15 * math.cos(math.radians(a)), cz + .15 * math.sin(math.radians(a))) for a in range(198, -9, -6)]
    guard.slab(g + inner, -.004, .001, 'orange', .001); guard.slab(g + [(cy + .195 * (x - cy) / .202, cz + .195 * (y - cz) / .202) for x, y in g[::-1]], -.004, .06, 'orange', .001); 
    left = k.on('left', .036, 0, 0); [left.cap(-(cy + .176 * math.cos(math.radians(a))), cz + .176 * math.sin(math.radians(a)), .006) for a in (10, 50, 90, 130, 170)]; left.warn(.015, 1.255, .032, '!')
    k.motor((.18, .16, 1.275), (0, .5, .86), .088, .30, 'grey'); k.box(.262, .20, 1.36, .325, .30, 1.46, 'grey', .008); k.on('right', .325, .25, 1.41).bolts(-.036, -.036, .036, .036, 2, 2, .004)
    # pull-down arm with its trigger grip
    k.tube([(.17, -.09, 1.25), (.17, -.20, 1.33), (.17, -.36, 1.40), (.17, -.47, 1.41)], .013, 'bright'); k.cyl((.17, -.40, 1.405), (.17, -.53, 1.413), .020, 'black'); [k.cyl((.17, -.415 - i * .013, 1.406 + i * .0008), (.17, -.419 - i * .013, 1.406 + i * .0008), .0218, 'black', n=24, bevel=.0008) for i in range(8)]; k.cyl((.17, -.532, 1.413), (.17, -.545, 1.414), .012, 'go')
    for y in (.10, -.10): p = [(.09, y * .9, 1.31), (.02, y * 1.25, 1.27), (.005, y * 1.35, 1.12), (.04, y * .95, 1.00)]; k.tube(p, .0075, 'coolant'); [k.cyl(Vector(p[1]).lerp(p[2], i / 6) - Vector((0, 0, .002)), Vector(p[1]).lerp(p[2], i / 6) + Vector((0, 0, .002)), .0105, 'coolant', n=20, bevel=.001) for i in range(7)]; k.cyl(p[3], Vector(p[3]) + Vector((.012, -y * .12, -.022)), .008, 'brass', r2=.004, n=16)


def w13(k, t):
    """The slide strokes and the flywheel turns."""
    up, turn = (.085, 0) if t is None else ((.085, .04, -.012, .04)[t], t * .26); q = k; k = k.shift(0, 0, up)
    k.box(-.19, -.50, 1.36, .19, -.30, 1.86, 'steel', .008); f = k.on('front', 0, -.50, 0); f.bolts(-.16, 1.40, .16, 1.60, 3, 2, .010); f.plate(-.10, 1.68, .20, .12, '40 TONNE')
    k.box(-.21, -.37, 1.29, .21, -.07, 1.33, 'steel', .004); k.box(-.05, -.27, 1.14, .05, -.15, 1.29, 'dark', .003); k.cyl((0, -.21, 1.33), (0, -.21, 1.37), .03, 'steel'); k.cyl((0, -.21, 1.09), (0, -.21, 1.14), .026, 'bright')
    r = q.on('right', .40, 0, 0); r.spin([(0, .05), (.07, .05), (.07, .02), (.26, .02), (.26, 0), (.34, 0), (.34, .11), (.26, .11), (.26, .09), (.07, .09), (.07, .12), (0, .12)], (.10, 1.80, .02), (0, 0, 1), 'cast', 64); [r.cyl((.10 + .165 * math.cos(a), 1.80 + .165 * math.sin(a), .105), (.10 + .165 * math.cos(a), 1.80 + .165 * math.sin(a), .112), .045, 'black', bevel=0) for a in [math.tau * i / 6 + turn for i in range(6)]]; r.cyl((.10, 1.80, .13), (.10, 1.80, .17), .035, 'red', bevel=.006)


def w26(k, t):
    """The quill feeds the turning drill down while the handle comes round."""
    down = 0 if t is None else (.012, .03, .05, .03)[t]; q = k; k = k.shift(0, 0, -down); q.cyl((0, -.12, 1.33), (0, -.12, 1.24), .034, 'bright')
    k.cyl((0, -.12, 1.33), (0, -.12, 1.25), .036, 'bright'); k.cyl((0, -.12, 1.26), (0, -.12, 1.235), .028, 'dark'); k.spin([(0, 0), (.027, 0), (.030, -.02), (.030, -.045), (.016, -.072), (0, -.072)], (0, -.12, 1.235), (0, 0, 1), 'steel'); [k.on('front', .030 * math.sin(a), -.12 - .030 * math.cos(a), 1.205).cyl((0, 0, -.004), (0, 0, .002), .004, 'black', n=10, bevel=0) for a in (0, 1.0, -1.0)]; k.screws((0, -.12, 1.165), (0, -.12, 1.055), .0075, 'bright', 12)
    r = q.on('right', .135, -.09, 1.46); r.cyl((0, 0, 0), (0, 0, .05), .045, 'bright')
    for a in [.5 - down * 26 + math.tau * i / 3 for i in range(3)]: e = Vector((math.cos(a), math.sin(a), 0)); r.cyl(e * .03 + Vector((0, 0, .035)), e * .20 + Vector((0, 0, .065)), .008, 'bright'); r.spin([(0, -.022), (.013, -.016), (.018, 0), (.013, .016), (0, .022)], e * .205 + Vector((0, 0, .066)), (0, 0, 1), 'black', 24)
    if t is not None: q.swarf(-.05, -.17, .05, -.07, 1.047, 26, 40 + t)


def w33(k, t):
    """The upper tip closes on the part, and the weld throws sparks."""
    up = .06 if t in (None, 0) else 0; q = k; k = k.shift(0, 0, up)
    k.cyl((0, -.41, 1.30), (0, -.41, 1.15), .025, 'bright'); k.cyl((0, -.41, 1.17), (0, -.41, 1.07), .024, 'copper'); k.cyl((0, -.41, 1.07), (0, -.41, 1.04), .016, 'copper', r2=.007)
    for i in range(6): q.tube([(-.03 + .012 * i, -.12, 1.08), (-.03 + .012 * i, -.22, 1.02 - .01 * (i % 2)), (-.03 + .012 * i, -.30, 1.10), (-.03 + .012 * i, -.385, 1.12 + up)], .005, 'copper')
    if t is not None: q.box(-.09, -.50, 1.0355, .09, -.34, 1.0385, 'steel', .0005)
    if t in (1, 2): q.spin([(0, -.012), (.011, -.006), (.014, 0), (.011, .006), (0, .012)], (0, -.41, 1.038), (0, 0, 1), 'arc', 20); q.sparks((0, -.41, 1.038), (0, -1, .35), 34 if t == 1 else 16, .30, 60 + t)


def w40(k, t):
    """A casting on the rest of the right wheel, with its stream of sparks."""
    if t is None: return
    k.box(.575, -.185, 1.046, .655, -.088, 1.082, 'steel', .006); k.sparks((.615, -.085, 1.05), (0, -.55, -1), 60, .42, 80 + t)


def w50(k, t):
    """The gearbox goes together: housing, first gear, second gear, cover. The driver comes down for each."""
    done = 2 if t is None else t; dx, dz = (0, 0) if t is None else ((-.17, -.06), (-.335, -.115), (-.245, -.10), (-.36, -.135))[t]
    k.box(-.30, -.21, .906, -.04, -.03, .922, 'cast', .004); k.box(-.28, -.195, .922, -.06, -.045, 1.02, 'cast', .012); t = k.on('top', 0, 0, 1.02); t.box(-.268, -.183, -.001, -.072, -.057, .0008, 'black', 0); t.bolts(-.271, -.186, -.069, -.054, 3, 2, .005)
    for x, r, m in ((-.215, .046, 'bright'), (-.125, .040, 'brass'))[:done]:
        n = 26; t.slab([(x + (r if j % 4 in (1, 2) else r * .88) * math.cos(math.tau * j / (4 * n)), -.12 + (r if j % 4 in (1, 2) else r * .88) * math.sin(math.tau * j / (4 * n))) for j in range(4 * n)], .002, .014, m, 0); t.cyl((x, -.12, .0), (x, -.12, .05), .011, 'bright')
    if done < 3:
        k.box(.02, -.22, .906, .20, -.06, .916, 'cast', .004); c = k.on('top', 0, 0, .916); c.bolts(.032, -.208, .188, -.072, 3, 2, .004); c.cyl((.075, -.14, 0), (.075, -.14, .008), .024, 'steel'); c.cyl((.15, -.14, 0), (.15, -.14, .008), .020, 'steel')
    else: t = k.on('top', 0, 0, 1.0225); t.box(-.285, -.20, 0, -.055, -.04, .014, 'cast', .005); t.on('top', 0, 0, .014).bolts(-.271, -.186, -.069, -.054, 3, 2, .006, 'bolt'); t.cyl((-.215, -.12, .013), (-.215, -.12, .055), .012, 'bright')
    k.tube([(.12, .02, 1.73), (.12 + dx, .02 + (-.14 if dx else 0), 1.45 + dz)], .0022, 'steel', False); k.tube([(.12 + dx, .02 + (-.14 if dx else 0), 1.45 + dz), (.16 + dx * .5, .06, 1.55), (.17, .20, 1.75), (.14, .25, 1.92)], .005, 'red'); k = k.shift(dx, -.14 if dx else 0, dz)
    k.cyl((.12, .02, 1.45), (.12, .02, 1.28), .021, 'blue', bevel=.005); k.cyl((.12, .02, 1.28), (.12, .02, 1.23), .015, 'dark'); k.cyl((.12, .02, 1.23), (.12, .02, 1.19), .006, 'bright')


def w62(k, t):
    """The iron goes from joint to joint and the scope follows the signal."""
    s = k.on('front', -.27, -.02, .857); n = t or 0; s.tube([(-.115 + .0065 * i, .005 + (.035 - .007 * n) * math.sin(i * (.9 + .25 * n) + n), .0016) for i in range(20)], .0012, 'go')
    if t is None:
        k.cyl((.62, -.06, .80), (.60, -.13, .90), .010, 'blue'); k.tube([(.60, -.13, .90), (.60, -.22, .86), (.52, -.14, .79), (.46, -.03, .80)], .004, 'rubber');
        return
    x, y = ((.05, -.14), (.02, -.17), (-.03, -.15), (-.05, -.11))[t]; k.cyl((x, y, .794), (x + .03, y - .05, .83), .0025, 'bright', r2=.004); k.cyl((x + .03, y - .05, .83), (x + .085, y - .14, .925), .010, 'blue'); k.tube([(x + .085, y - .14, .925), (x + .20, y - .10, .93), (.40, -.18, .80), (.46, -.03, .80)], .004, 'rubber'); k.cyl((x - .004, y + .004, .7945), (x - .0041, y + .0041, .7995), .004, 'arc', n=12, bevel=0)


def w70(k, t):
    """The height gauge goes to each size on the shaft and shows what it reads."""
    z, read = (0, '48.02') if t is None else ((.10, '58.41'), (-.02, '47.96'), (-.105, '39.98'), (-.075, '42.01'))[t]; k = k.shift(0, 0, z)
    k.box(.045, .035, 1.10, .115, .085, 1.19, 'dark', .006); q = k.on('front', .08, .035, 1.145); q.box(-.028, -.012, 0, .028, .026, .003, 'screen', 0); q.text(read, 0, .008, .017, 'go', .0036); [q.button(x, -.03, 'yellow', .005) for x in (-.018, .0, .018)]; k.box(-.05, .04, 1.105, .046, .055, 1.122, 'bright', .002); k.slab([(-.05, .04), (-.085, .047), (-.05, .055)], 1.105, 1.112, 'brass', .001)

MODELS = {name: f for name, f in globals().items() if name.rstrip('0123456789') in ('m', 'stack', 'work', 'litter', 'van') and name[-1].isdigit()}
WORK = {'m' + name[1:]: f for name, f in globals().items() if name[0] == 'w' and name[1:].isdigit()}   # what moves: f(kit, step 0 to 3, None at rest)
STEPS = {'m40': 3}
