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
         'white': ('e6e6e0', 0, .4), 'wood': ('a77b4a', 0, .6), 'coolant': ('3f78a8', 0, .45), 'go': ('1d8a3c', 0, .35), 'carton': ('9a7547', 0, .85), 'tape': ('c7a873', 0, .3), 'strap': ('1c5fa8', 0, .4), 'card': ('a98556', 0, .85), 'screen': ('0a2630', 0, .1), 'mat': ('1c464e', 0, .8), 'shine': ('5f9fae', 0, .2), 'glow': ('fff6e4', 0, .5), 'stone': ('191b1d', 0, .16), 'board': ('0c5a35', 0, .3), 'leaf': ('256b3a', 0, .45), 'violet': ('4a3a78', 0, .4), 'spark': ('ffb347', 0, .5), 'arc': ('eaf4ff', 0, .5), 'foam': ('d8dcd9', 0, .9), 'curtain': ('7d2410', 0, .25), 'film': ('b9cdd4', 0, .15)}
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


def m51(k):
    """Kitting station: gravity rack with pick lights over a bench where the kit trays are filled and weighed."""
    b = k.shift(0, -.40, 0); bench(b, 1.86, .64, .90, 'blue', 'light', .04); b.box(-.84, -.24, .25, .84, .26, .266, 'light', .003)
    for i, m in enumerate(('blue', 'grey', 'blue')): tote(k.shift(0, 0, .266), -.80 + .55 * i, -.62, .48, .42, .26, m)
    for i in range(3): cartons(k, -.77 + .55 * i, -.59, .28, .42, .36, .16, 2, 2, 30 + i)
    for x in (-.93, .93):
        for y, h in ((.0, 1.86), (.74, 2.02)): k.box(x - .022, y - .022, .05, x + .022, y + .022, h, 'light', .004); k.foot(x, y, .055); [k.on('front', x, y - .022, z).cap(0, 0, .006) for z in (.30, 1.02, 1.36, 1.70)]
        for z in (.30, 1.0, 1.34, 1.68): k.on('top', x, 0, z, tilt=10).box(-.018, 0, -.03, .018, .75, .01, 'light', .003)
    for n, z in enumerate((1.02, 1.36, 1.70)):
        t = k.on('top', 0, 0, z, tilt=10); t.box(-.91, -.02, -.006, .91, .74, .004, 'light', .002); t.box(-.91, -.03, -.03, .91, -.018, .035, 'blue', .003); w = (.29, .225, .29)[n]; many = (6, 8, 6)[n]
        for i in range(many):
            for y in (.0, .37): t.shift(0, 0, .006).bin(-.89 + i * (1.78 / many), y, w, .33, .15 if n != 1 else .12, ('red', 'blue', 'yellow', 'blue', 'grey', 'green', 'blue', 'red')[(i + 3 * n) % 8], ('steel', 'brass', 'bright', 'copper')[(i + n) % 4], i + 10 * n)
        f = t.on('front', 0, -.03, 0); [(f.box(-.85 + i * (1.78 / many), -.022, 0, -.72 + i * (1.78 / many), .026, .010, 'dark', .003), f.box(-.84 + i * (1.78 / many), -.012, .010, -.79 + i * (1.78 / many), .016, .0112, 'screen', 0)) for i in range(many)]
    # header sign, lamp, scale, label printer, tablet
    k.box(-.93, -.02, 1.90, .93, .0, 2.02, 'blue', .004); k.on('front', 0, -.02, 1.96).text('KITTING', 0, 0, .085, 'white', .001); [k.box(x - .02, -.022, 1.84, x + .02, .022, 2.0, 'light', .003) for x in (-.93, .93)]; k.lamp(-.72, .72, -.30, 1.84, .0)
    k.box(.42, -.62, .90, .80, -.28, .945, 'dark', .008); k.box(.43, -.61, .945, .79, -.29, .955, 'bright', .003); k.box(.52, -.26, .90, .70, -.20, 1.02, 'grey', .006); q = k.on('front', .61, -.26, .99, tilt=-10); q.box(-.075, -.02, 0, .075, .028, .002, 'screen', 0); q.text('4.18 kg', 0, .004, .030, 'go', .0026)
    k.box(-.86, -.30, .90, -.62, -.10, 1.05, 'dark', .014); k.on('front', -.74, -.30, .97).box(-.07, -.005, 0, .07, .004, .001, 'black', 0); k.box(-.80, -.36, .955, -.68, -.295, .957, 'white', 0); k.on('top', -.74, -.20, 1.05).button(.07, .05, 'go', .008); k.monitor(.0, -.14, 1.02, .30, .20); k.box(-.04, -.15, .90, .04, -.10, .96, 'dark', .003)
    k.on('top', -.75, -.52, .90, turn=24).box(-.10, -.07, 0, .10, .07, .006, 'wood', .003); k.on('top', -.75, -.52, .906, turn=24).box(-.09, -.06, 0, .09, .055, .0012, 'white', 0)


def m65(k):
    """Cable labeller: cable from a reel stand through the printer and the wrapping jaws into a coil pan."""
    bench(k, 1.86, .72, .84, 'light', 'cream', .04); k.box(-.80, -.26, .25, .80, .28, .268, 'light', .003); k.drawers(.42, -.32, .84, .26, .28, .78, 3, 'grey')
    # cable reel on its stand, dancer arm
    for y in (-.13, .23): k.slab([(-.88, y - .012), (-.52, y - .012), (-.52, y + .012), (-.88, y + .012)], .84, .855, 'grey', .002); k.box(-.72, y - .010, .85, -.68, y + .010, 1.20, 'grey', .003)
    k.cyl((-.70, -.15, 1.17), (-.70, .25, 1.17), .012, 'bright')
    for i in range(16): k.cyl((-.70, -.06 + .0145 * i, 1.17), (-.70, -.047 + .0145 * i, 1.17), .165, 'coolant', n=48, bevel=.005)
    for y in (-.066, .168): k.cyl((-.70, y, 1.17), (-.70, y + .008, 1.17), .205, 'wood', n=64); k.cyl((-.70, y - .003, 1.17), (-.70, y + .011, 1.17), .045, 'steel')
    # the machine: cast body, face plate, control panel, stack light
    k.box(-.30, -.02, .84, .34, .30, 1.36, 'cream', .016); k.box(-.34, -.05, .84, .38, .0, 1.40, 'light', .008); f = k.on('front', 0, -.05, 0); f.bolts(-.31, .87, .35, 1.37, 3, 3, .006); f.plate(-.30, 1.31, .16, .06, 'LABELLER', 2)
    f.cyl((-.16, 1.20, 0), (-.16, 1.20, .055), .012, 'bright'); f.cyl((.19, 1.23, 0), (.19, 1.23, .05), .012, 'bright'); f.box(-.07, 1.075, 0, .06, 1.17, .075, 'dark', .008); f.box(-.055, 1.12, .075, .045, 1.155, .0765, 'red', .001); f.tube([(-.10, 1.27, .03), (-.02, 1.19, .03), (.0, 1.08, .03)], .0014, 'white'); f.tube([(.05, 1.10, .03), (.12, 1.17, .03), (.12, 1.21, .03)], .0010, 'cream')
    f.box(-.33, .955, .0, -.24, 1.02, .10, 'dark', .006); f.cyl((-.285, 1.012, .05), (-.285, 1.03, .05), .03, 'bright'); f.box(.24, .955, 0, .33, 1.02, .10, 'dark', .006); f.cyl((.285, 1.012, .05), (.285, 1.03, .05), .03, 'bright')
    k.box(.20, .04, 1.36, .56, .12, 1.40, 'grey', .004); k.monitor(.46, .02, 1.50, .30, .22, 4); q = k.on('front', .46, -.015, 1.34); q.box(-.12, -.03, -.02, .12, .03, 0, 'grey', .006); q.button(-.07, 0, 'go', .012); q.button(-.02, 0, 'white', .012); q.stop(.06, 0, .017)
    k.cyl((-.20, .15, 1.36), (-.20, .15, 1.42), .02, 'dark'); [k.cyl((-.20, .15, 1.42 + .055 * i), (-.20, .15, 1.47 + .055 * i), .026, m) for i, m in enumerate(('go', 'yellow', 'red'))]
    # coil pan, finished cables, spare rolls
    k.spin([(0, .006), (.19, .006), (.20, .10), (.207, .10), (.197, 0), (0, 0)], (.68, -.10, .84), (0, 0, 1), 'steel', 56); [k.tube([(.68 + (.15 - .008 * j) * math.cos(a * .5236), -.10 + (.15 - .008 * j) * math.sin(a * .5236), .856 + .010 * j) for a in range(13)], .0055, 'coolant') for j in range(6)]
    for i in range(3): k.spin([(.035, 0), (.075, 0), (.075, .05), (.035, .05), (.035, 0)], (-.42 + .02 * i, -.24, .842 + .052 * i), (0, 0, 1), 'white')
    [k.shift(0, 0, .268).bin(-.78 + .28 * i, -.24, .25, .30, .16, ('blue', 'yellow', 'blue', 'red')[i], ('copper', 'brass', 'steel', 'copper')[i], i) for i in range(4)]
    for i in range(4): x = -.76 + .055 * i; k.tube([(x, -.33, .845), (x + .03, -.22, .846), (x + .01, -.10, .845)], .004, ('coolant', 'red', 'black', 'yellow')[i]); k.cyl((x + .004, -.316, .845), (x + .014, -.285, .8455), .0065, 'white', n=16, bevel=0)


def m79(k):
    """Final audit table: the finished unit under a light arch, limit samples, checklist, stamps and the release and hold trays."""
    bench(k, 1.90, .90, .86, 'grey', 'light', .045); k.box(-.85, -.34, .25, .85, .36, .268, 'light', .003); k.box(-.92, -.42, .86, .92, .42, .864, 'foam', .001); k.drawers(.44, -.40, .88, .32, .28, .80, 3, 'grey')
    for x in (-.90, .90): k.box(x - .02, .38, .86, x + .02, .42, 1.92, 'grey', .004); [k.on('front', x, .38, z).cap(0, 0, .006) for z in (.92, 1.2, 1.6, 1.88)]
    k.lamp(-.75, .75, .02, 1.86, .40); k.box(-.88, .40, 1.18, .88, .415, 1.72, 'white', .003); p = k.on('front', 0, .40, 0); p.box(-.86, 1.64, 0, .86, 1.71, .002, 'green', 0); p.text('FINAL AUDIT', 0, 1.674, .05, 'white', .0026)
    for i in range(4):   # standards, limit samples and the day's chart
        x = -.80 + i * .30; p.box(x, 1.24, 0, x + .25, 1.60, .0012, 'cream' if i % 2 else 'white', 0); p.box(x + .02, 1.44, .0012, x + .23, 1.57, .0018, ('shine', 'coolant', 'shine', 'wood')[i], 0); [p.box(x + .02, 1.27 + j * .026, .0012, x + .23 - .05 * (j % 3), 1.278 + j * .026, .0017, 'dark', 0) for j in range(5)]
    for i in range(6): p.box(.44 + i * .065, 1.28, 0, .485 + i * .065, 1.33 + .035 * ((i * 5) % 7), .0015, 'red' if i == 4 else 'go', 0)
    p.box(.42, 1.272, 0, .84, 1.276, .0015, 'dark', 0)
    # the unit under audit: a powder-coated enclosure with its door, on a turntable
    k.cyl((-.10, -.04, .864), (-.10, -.04, .884), .24, 'dark', n=64); k.box(-.32, -.19, .886, .12, .13, 1.20, 'blue', .010); q = k.on('front', -.10, -.19, 0); q.door(-.20, .90, .20, 1.185, 'blue'); q.warn(.04, 1.10, .05); q.plate(-.16, 1.08, .10, .06, 'UNIT 48'); q.button(-.14, .96, 'go', .012); q.button(-.09, .96, 'red', .012)
    r = k.on('right', .12, 0, 0); r.vent(-.14, 1.04, .08, 1.14, 5); [r.cyl((x, .93, 0), (x, .93, .022), .017, 'black', n=24) for x in (-.12, -.06, .0)]; l = k.on('left', -.32, 0, 0); l.vent(-.08, 1.04, .14, 1.14, 5); k.box(-.24, -.10, 1.20, .04, .05, 1.203, 'white', 0)
    # release and hold trays, stamps, gauge, lamp magnifier
    for x, m, s in ((-.90, 'green', 'RELEASED'), (.60, 'red', 'HOLD')): tote(k.shift(0, 0, .864), x, .06, .30, .24, .09, m); [k.on('top', x + .15, .18, .88 + .006 * i, turn=3 * i - 5).box(-.11, -.08, 0, .11, .08, .003, 'white' if i % 2 else 'cream', 0) for i in range(5)]; k.on('front', x + .15, .04, .905).text(s, 0, 0, .030, 'white', .006)
    k.box(.34, -.12, .864, .52, .0, .882, 'dark', .004); [(k.cyl((.375 + .055 * i, -.06, .882), (.375 + .055 * i, -.06, .905), .018, 'steel'), k.spin([(0, .06), (.012, .058), (.016, .046), (.009, .026), (.009, 0), (0, 0)], (.375 + .055 * i, -.06, .905), (0, 0, 1), 'wood', 28)) for i in range(1, 3)]; k.box(.36, -.24, .864, .46, -.16, .876, 'black', .003); k.box(.37, -.23, .876, .45, -.17, .8775, 'violet', 0)
    k.tube([(-.62, .36, .87), (-.62, .34, 1.15), (-.56, .15, 1.36), (-.46, -.08, 1.24)], .011, 'light'); k.spin([(.052, 0), (.085, 0), (.085, .028), (.052, .028), (.052, 0)], (-.46, -.10, 1.20), (.1, -.3, 1), 'white'); k.spin([(.056, 0), (.080, 0)], (-.46, -.10, 1.199), (.1, -.3, 1), 'glow')
    for i, (l, m) in enumerate(((.20, 'bright'), (.15, 'steel'))): y = -.30 + .05 * i; k.box(-.84, y, .864, -.84 + l, y + .014, .868, m, .0006); k.box(-.80, y - .022, .864, -.76, y + .02, .872, 'dark', .002)
    k.box(-.80, -.22, .864, -.66, -.12, .90, 'dark', .008); k.on('front', -.73, -.22, .882).box(-.05, -.010, 0, .05, .012, .001, 'go', 0)
    for i in range(2): tote(k.shift(0, 0, .268), -.80 + .60 * i, -.28, .52, .52, .30, 'grey')


def m18(k):
    """Hydraulic press: H-frame with a guided platen, power pack at its side, tool pair and part, light curtain and two-hand control."""
    k.box(-.62, -.34, .0, .62, .40, .06, 'dark', .008); [k.on('top', x, y, .06).bolt(0, 0, .016) for x in (-.56, .56) for y in (-.28, .34)]
    for x in (-.55, .41): k.box(x, -.26, .06, x + .14, .32, 2.26, 'blue', .012); f = k.on('front', x + .07, -.26, 0); [f.bolt(0, z, .012) for z in (.16, .66, .84, 1.86, 2.02, 2.18)]
    k.box(-.41, -.30, .62, .41, .34, .86, 'blue', .012); k.box(-.40, -.36, .86, .40, .34, .93, 'cast', .006); [k.box(-.401, y, .92, .401, y + .018, .9315, 'black', 0) for y in (-.26, -.02, .20)]; k.box(-.60, -.30, 1.84, .60, .36, 2.24, 'blue', .016); f = k.on('front', 0, -.30, 0); f.plate(-.17, 1.96, .34, .16, '60 TONNE', 2); f.warn(.32, 2.04, .08); f.warn(-.34, 2.04, .08)
    k.cyl((0, .02, 2.24), (0, .02, 2.56), .15, 'blue', bevel=.012, n=56); k.cyl((0, .02, 2.56), (0, .02, 2.60), .165, 'cast', bevel=.006, n=56); [k.on('top', .135 * math.cos(a), .02 + .135 * math.sin(a), 2.60).bolt(0, 0, .010) for a in [math.tau * i / 8 for i in range(8)]]; k.cyl((0, .02, 1.84), (0, .02, 1.80), .11, 'steel')
    for x in (-.34, .34): k.cyl((x, .02, .93), (x, .02, 1.84), .030, 'bright')
    # lower tool, columns, pressed parts on a side table
    k.box(-.22, -.18, .93, .22, .20, 1.03, 'steel', .005); k.box(-.15, -.12, 1.03, .15, .14, 1.05, 'dark', .003); [k.on('top', x, y, .93).bolt(0, 0, .013) for x in (-.27, .27) for y in (-.10, .12)]
    k.box(-.96, -.46, .74, -.64, .10, .77, 'light', .004); [k.leg(x, y, .74, 'grey', .014) for x in (-.93, -.67) for y in (-.42, .06)]; [k.spin([(0, .01), (.05, .01), (.06, .035), (.075, .035), (.065, 0), (0, 0)], (-.86 + .13 * (i % 2), -.36 + .16 * (i // 2 % 3), .77 + .012 * (i // 6)), (0, 0, 1), 'bright', 36) for i in range(12)]
    # power pack: tank, motor, valves, gauge, hoses
    k.box(.64, -.16, .04, 1.0, .44, .56, 'grey', .012); q = k.on('right', 1.0, 0, 0); q.plate(.10, .36, .22, .12, 'HLP 46'); q.box(-.10, .18, 0, -.06, .48, .006, 'white', .001); q.box(-.095, .19, .006, -.065, .36, .007, 'wood', 0); k.motor((.82, .16, .58), (0, 0, 1), .11, .42, 'blue'); k.box(.68, -.13, .56, .96, .02, .70, 'cast', .006); [k.box(.70 + .09 * i, -.14, .70, .76 + .09 * i, .0, .80, 'steel', .004) for i in range(3)]; [k.cyl((.73 + .09 * i, -.07, .80), (.73 + .09 * i, -.07, .86), .02, 'black') for i in range(3)]
    k.on('front', .82, -.16, .30).dial(0, 0, .055); k.tube([(.73, -.10, .84), (.74, -.06, 1.5), (.70, .02, 2.36), (.16, .02, 2.48)], .016, 'rubber'); k.tube([(.91, -.10, .84), (.90, -.02, 1.4), (.80, .10, 2.20), (.40, .12, 2.34), (.14, .08, 2.30)], .016, 'rubber'); k.cyl((.13, .02, 2.48), (.20, .02, 2.48), .024, 'brass', n=6)
    # guard light curtain, controls
    for x in (-.48, .48): k.box(x - .022, -.40, .90, x + .022, -.35, 1.62, 'yellow', .005); k.on('front', x, -.40, 0).box(-.010, .92, 0, .010, 1.60, .001, 'black', 0); [k.box(x - .014, -.35, z, x + .014, -.25, z + .03, 'grey', .003) for z in (.98, 1.50)]
    k.box(-.06, -.80, .0, .26, -.54, .02, 'dark', .005); k.box(.07, -.68, .02, .13, -.62, .86, 'grey', .004); c = k.on('top', .10, -.68, .90, tilt=18); c.box(-.24, -.08, -.05, .24, .08, .03, 'yellow', .014); [(c.cyl((x, 0, .03), (x, 0, .045), .030, 'black'), c.spin([(0, .062), (.02, .060), (.026, .052), (.026, .040), (0, .040)], (x, 0, 0), (0, 0, 1), 'go', 32)) for x in (-.17, .17)]; c.on('top', 0, 0, .03).stop(0, 0, .024)
    k.box(-.80, .16, 1.10, -.56, .30, 1.72, 'light', .010); d = k.on('front', -.68, .16, 0); d.door(-.11, 1.12, .11, 1.70, 'light'); d.box(-.08, 1.50, .016, .06, 1.62, .018, 'screen', 0); d.text('41.2 t', -.01, 1.56, .035, 'go', .019); d.button(-.05, 1.42, 'go'); d.button(.0, 1.42, 'white'); k.tube([(-.68, .24, 1.10), (-.68, .30, .6), (-.62, .30, .10)], .014, 'rubber')


def m77(k):
    """Electrical test station: instrument rack, closed test fixture, leads, screen and a warning light."""
    bench(k, 1.86, .76, .80, 'grey', 'light', .04); k.box(-.90, -.37, .80, .90, .10, .804, 'mat', .002); k.box(-.80, -.28, .25, .80, .30, .266, 'light', .003); k.on('front', 0, -.38, .78).plate(-.12, -.016, .24, .032, 'DANGER HIGH VOLTAGE', 0, 'yellow')
    # rack of instruments
    k.box(.24, -.02, .80, .86, .36, 1.62, 'dark', .008); f = k.on('front', .55, -.02, 0); zs = [.82, .98, 1.12, 1.30, 1.46]
    for i, (z, h) in enumerate(zip(zs, (.15, .13, .17, .15, .14))): f.box(-.29, z, 0, .29, z + h - .008, .012, 'light' if i != 2 else 'grey', .003); g = f.shift(0, 0, .012); g.bolts(-.277, z + .02, .277, z + h - .03, 2, 2, .004); [f.box(e - .006, z + .03, .012, e + .006, z + h - .04, .034, 'dark', .002) for e in (-.25, .25)]
    g = f.shift(0, 0, .012)
    for i in range(2): g.box(-.21 + .20 * i, .885, 0, -.07 + .20 * i, .94, .001, 'screen', 0); g.text(('24.0V', '3.2A')[i], -.14 + .20 * i, .912, .035, 'go', .0014); g.cyl((-.03 + .2 * i, .86, 0), (-.03 + .2 * i, .86, .016), .012, 'black', n=24)
    for i in range(6): g.cyl((-.20 + .075 * i, 1.04, 0), (-.20 + .075 * i, 1.04, .010), .011, ('red', 'black', 'red', 'black', 'go', 'yellow')[i], n=24)
    g.box(-.21, 1.135, 0, .02, 1.27, .001, 'screen', 0); [g.cyl((.07 + .055 * (i % 3), 1.25 - .042 * (i // 3), 0), (.07 + .055 * (i % 3), 1.25 - .042 * (i // 3), .012), .012, 'dark', n=24) for i in range(9)]
    g.box(-.21, 1.33, 0, .04, 1.42, .001, 'screen', 0); g.text('1500 V', -.085, 1.375, .05, 'red', .0014); g.warn(.10, 1.375, .06); g.stop(.19, 1.375, .018); g.vent(-.20, 1.49, .20, 1.57, 6); k.box(.22, -.03, 1.62, .88, .37, 1.635, 'grey', .004)
    k.cyl((.76, .22, 1.635), (.76, .22, 1.70), .02, 'dark'); [k.cyl((.76, .22, 1.70 + .06 * i), (.76, .22, 1.755 + .06 * i), .032, m) for i, m in enumerate(('go', 'yellow', 'red'))]
    # test fixture: interlocked box with a grid of probes, the unit inside
    k.box(-.50, -.26, .804, .06, .16, .90, 'cream', .008); k.box(-.47, -.23, .90, .03, .13, .906, 'black', .002); [k.on('top', 0, 0, .906).cyl((-.44 + .036 * i, .10, 0), (-.44 + .036 * i, .10, .02), .004, 'brass', n=10) for i in range(13)]; q = k.on('front', -.22, -.26, .852); q.button(-.20, 0, 'go', .013); q.button(-.15, 0, 'red', .013); q.box(-.06, -.02, 0, .20, .022, .001, 'dark', 0); q.text('FIXTURE 3', .07, .001, .026, 'white', .0016)
    k.box(-.38, -.14, .906, -.10, .06, .912, 'board', .001); t = k.on('top', -.38, -.14, .912); rnd = random.Random(8); [t.box(a, b, 0, a + rnd.uniform(.012, .04), b + rnd.uniform(.01, .03), rnd.uniform(.004, .018), rnd.choice(('black', 'black', 'steel', 'blue', 'wood')), .001) for a, b in [(rnd.uniform(.01, .23), rnd.uniform(.01, .16)) for _ in range(26)]]; k.box(-.09, -.12, .906, -.04, .04, .94, 'white', .003)
    for i, m in enumerate(('red', 'black', 'yellow', 'blue')): k.tube([(-.04, -.10 + .04 * i, .93), (.10, -.12 + .03 * i, .95 + .02 * i), (.20, -.16 + .02 * i, .92), (.345 + .075 * i, -.06, 1.04)], .0045, m)
    k.monitor(-.62, .22, 1.24, .42, .27); k.box(-.65, .20, .80, -.59, .25, 1.14, 'dark', .004); k.box(-.74, .12, .80, -.50, .32, .812, 'dark', .004); k.box(-.86, -.30, .804, -.56, -.16, .82, 'dark', .004); [k.box(-.85 + .022 * i, -.292 + .03 * j, .82, -.832 + .022 * i, -.268 + .03 * j, .826, 'grey', .001) for i in range(13) for j in range(4)]
    for i, m in enumerate(('blue', 'grey')): tote(k.shift(0, 0, .266), -.76 + .62 * i, -.26, .50, .48, .22, m)
    [k.tube([(.86, .30, 1.4 - .1 * i), (.95, .34, 1.0), (.90, .34, .4 + .1 * i), (.70, .34, .3)], .008, 'rubber') for i in range(2)]


def m10(k):
    """Press brake: side frames, two cylinders, punch and die, back gauge, sheet on its arms, control on a swinging arm."""
    side = [(-.34, 0), (.62, 0), (.62, 2.14), (.50, 2.30), (-.22, 2.30), (-.34, 2.18), (-.34, 1.46), (-.02, 1.38), (.06, 1.28), (.06, 1.06), (-.02, .96), (-.34, .90)]
    for x in (-1.52, 1.44): k.on('right', x, 0, 0).slab(side, 0, .08, 'blue', .008)
    k.box(-1.44, -.24, .0, 1.44, -.12, .86, 'blue', .010); k.box(-1.44, -.26, .82, 1.44, -.08, .90, 'cast', .006); k.box(-1.44, .46, .10, 1.44, .60, 2.10, 'blue', .010); k.box(-1.62, -.40, .0, 1.62, .70, .035, 'dark', .006); f = k.on('front', 0, -.24, 0); f.box(-1.40, .10, 0, 1.40, .13, .004, 'yellow', 0); f.plate(-.22, .44, .44, .22, 'PRESS BRAKE 100-30'); [f.warn(x, .56, .10) for x in (-1.1, 1.1)]
    [k.on('top', x, y, .035).bolt(0, 0, .018) for x in (-1.57, 1.57) for y in (-.33, .62)]
    # die: rail and V block in sections
    k.box(-1.36, -.21, .90, 1.36, -.13, .945, 'steel', .003)
    for i in range(8): x = -1.34 + .335 * i; k.on('right', x, 0, 0).slab([(-.205, .945), (-.135, .945), (-.135, 1.005), (-.158, 1.005), (-.170, .985), (-.182, 1.005), (-.205, 1.005)], 0, .331, 'bright', .001)
    # cylinders, hoses, tank and motor on top
    for x in (-1.12, 1.12): k.cyl((x, -.14, 1.94), (x, -.14, 2.36), .125, 'blue', bevel=.010, n=56); k.cyl((x, -.14, 2.36), (x, -.14, 2.40), .14, 'cast', bevel=.006, n=56); [k.on('top', x + .115 * math.cos(a), -.14 + .115 * math.sin(a), 2.40).bolt(0, 0, .009) for a in [math.tau * i / 8 for i in range(8)]]; k.tube([(x, -.02, 2.30), (x * .85, .20, 2.44), (x * .4, .34, 2.42)], .018, 'rubber'); k.box(x - .10, -.02, 1.98, x + .10, .06, 2.16, 'steel', .005)
    k.box(-1.50, -.30, 1.90, -1.26, .10, 2.30, 'blue', .010); k.box(1.26, -.30, 1.90, 1.50, .10, 2.30, 'blue', .010); k.box(-.50, .14, 2.10, .50, .58, 2.34, 'grey', .012); k.motor((-.44, .34, 2.46), (1, 0, 0), .11, .46, 'grey'); k.box(.14, .22, 2.34, .38, .46, 2.52, 'cast', .008); [k.cyl((.20 + .06 * i, .34, 2.52), (.20 + .06 * i, .34, 2.60), .018, 'steel') for i in range(3)]
    # back gauge seen through the gap, sheet support arms, foot switch
    k.cyl((-1.40, .22, .98), (1.40, .22, .98), .022, 'bright'); [(k.box(x - .05, .02, .96, x + .05, .28, 1.02, 'orange', .004), k.box(x - .03, -.04, 1.005, x + .03, .04, 1.05, 'steel', .002)) for x in (-.6, .6)]
    for x in (-.85, .55): k.box(x - .03, -.66, .90, x + .03, -.24, .955, 'light', .004); k.box(x - .02, -.64, .955, x + .02, -.28, .965, 'black', .002); k.tube([(x, -.60, .90), (x, -.25, .62)], .014, 'light', False)
    k.box(.10, -.84, 0, .40, -.60, .025, 'dark', .005); k.on('top', .25, -.72, .03, tilt=10).box(-.10, -.07, 0, .10, .07, .035, 'yellow', .008); k.box(.12, -.62, .02, .38, -.60, .16, 'yellow', .004); k.tube([(.25, -.60, .03), (.40, -.45, .02), (.80, -.35, .03)], .009, 'rubber')
    # control on its arm, cabinet at the right, guards, tooling rack
    k.tube([(1.48, .20, 2.30), (1.48, .10, 2.44), (1.50, -.40, 2.44), (1.50, -.52, 2.36), (1.50, -.52, 1.72)], .028, 'light'); k.box(1.32, -.56, 1.24, 1.72, -.44, 1.72, 'grey', .014); q = k.on('front', 1.52, -.56, 0); q.box(-.16, 1.44, 0, .16, 1.68, .002, 'screen', 0); q.box(-.13, 1.60, .002, .02, 1.655, .003, 'go', 0); q.tube([(-.10, 1.50, .003), (.0, 1.50, .003), (.07, 1.585, .003)], .004, 'shine', False); [q.button(-.13 + .06 * i, 1.39, m, .012) for i, m in enumerate(('go', 'white', 'white', 'yellow'))]; q.stop(.12, 1.33, .022); [q.box(-.15 + .04 * i, 1.28 + .035 * j, 0, -.12 + .04 * i, 1.305 + .035 * j, .005, 'dark', .001) for i in range(5) for j in range(2)]
    r = k.on('right', 1.52, 0, 0); r.box(.10, .30, 0, .56, 1.30, .22, 'light', .010); k.on('right', 1.74, 0, 0).door(.12, .32, .54, 1.28, 'light'); k.on('right', 1.74, 0, 0).warn(.33, 1.12, .09); l = k.on('left', -1.52, 0, 0); l.box(-.56, .30, 0, -.06, 1.24, .012, 'grey', .004)
    for j in range(3): l.box(-.52, .42 + .28 * j, .012, -.10, .45 + .28 * j, .08, 'steel', .003); [l.box(-.50 + .13 * i, .45 + .28 * j, .03, -.40 + .13 * i, .56 + .28 * j, .05, 'bright', .002) for i in range(3)]
    for x in (-1.42, 1.42): k.box(x - .02, -.44, 1.08, x + .02, -.40, 1.30, 'black', .004); k.box(x - .015, -.42, 1.28, x + .015, -.20, 1.31, 'grey', .003); k.on('front', x, -.44, 1.19).cyl((0, 0, 0), (0, 0, .006), .012, 'red', n=20)
    # blanks and bent parts on a trolley at the left front
    pallet(k, -1.46, -.98, .72, .46); [k.box(-1.42 + .003 * (i % 3), -.94 + .002 * (i % 4), .144 + .006 * i, -.80 + .003 * (i % 3), -.56 + .002 * (i % 4), .149 + .006 * i, 'steel', 0) for i in range(16)]


def m30(k):
    """MIG weld booth: curtains, welding table with clamps and a frame on it, power source with wire feeder and gas, fume arm."""
    # frame and curtains: full at the back, half at the sides so the work stays in sight
    for x, y in ((-1.62, 1.50), (0, 1.50), (1.62, 1.50), (-1.62, .10), (1.62, .10)): k.box(x - .025, y - .025, 0, x + .025, y + .025, 2.06, 'grey', .004); k.box(x - .09, y - .09, 0, x + .09, y + .09, .012, 'grey', .003); [k.on('top', x + a, y + b, .012).bolt(0, 0, .009) for a in (-.06, .06) for b in (-.06, .06)]
    k.box(-1.64, 1.48, 2.02, 1.64, 1.52, 2.06, 'grey', .004); [k.box(x - .02, .10, 2.02, x + .02, 1.50, 2.06, 'grey', .004) for x in (-1.62, 1.62)]
    def curtain(at, X):
        n = int(X / .30); w = X / n
        for i in range(n): c = at.shift(i * w, 0, i % 2 * .014); c.box(0, .16, -.002, w + .03, 1.98, .002, 'curtain', .001); [c.box(w * q - .012, .16, .002, w * q + .012, 1.98, .010, 'curtain', .004) for q in (.2, .5, .8)]; [c.cyl((e, 1.985, -.012), (e, 1.985, .012), .012, 'bright', n=16) for e in (.05, w - .04)]
    curtain(k.on('front', -1.58, 1.46, 0), 3.16); curtain(k.on('right', -1.60, .14, 0), 1.32); curtain(k.on('left', 1.60, 1.46, 0), 1.32)
    # table with slots, clamps, squares
    k.box(-.80, -.45, .78, .80, .45, .83, 'cast', .006); t = k.on('top', 0, 0, .83); t.dots(-.75, -.40, .76, .41, .10, .013)
    for x in (-.72, .72):
        for y in (-.37, .37): k.leg(x, y, .78, 'grey', .035)
        k.box(x - .02, -.35, .24, x + .02, .35, .28, 'grey', .004)
    k.box(-.72, -.35, .26, .72, .35, .275, 'light', .003); k.box(-.60, -.26, .275, -.10, .20, .46, 'steel', .004); [k.cyl((.05 + .09 * i, -.24, .31), (.05 + .09 * i, .26, .31), .03, 'steel') for i in range(6)]
    # the frame in work: square tubes in a rectangle, one brace
    for a in ((-.46, -.24, .83, .46, -.19, .88), (-.46, .19, .83, .46, .24, .88), (-.46, -.19, .83, -.41, .19, .88), (.41, -.19, .83, .46, .19, .88), (-.025, -.19, .83, .025, .19, .88)): k.box(*a, 'steel', .004)
    for x, y, d in ((-.58, -.215, 1), (.58, -.215, -1), (-.58, .215, 1), (.58, .215, -1)): k.box(x - .03, y - .03, .83, x + .03, y + .03, .87, 'red', .005); k.box(min(x, x + d * .16), y - .012, .90, max(x, x + d * .16), y + .012, .915, 'dark', .003); k.cyl((x, y, .87), (x, y, .96), .010, 'bright'); k.cyl((x + d * .14, y, .905), (x + d * .14, y, .88), .012, 'steel'); k.cyl((x - .05, y, .96), (x + .05, y, .96), .008, 'orange')
    [k.slab([(x, .30), (x + .14, .30), (x + .14, .33), (x + .03, .33), (x + .03, .42), (x, .42)], .83, .85, 'orange', .002) for x in (-.70, .52)]; k.box(-.76, -.40, .83, -.62, -.30, .84, 'wood', .002)
    # power source on its trolley with wire feeder, gas bottle and leads
    k.box(.98, -.10, .12, 1.42, .66, .16, 'dark', .006); [k.cyl((x, y, .06), (x + .03, y, .06), .06, 'rubber') for x in (.98, 1.39) for y in (.0, .52)]; k.box(1.0, -.08, .16, 1.40, .42, .80, 'red', .016); f = k.on('front', 1.20, -.08, 0); f.box(-.17, .56, 0, .17, .77, .006, 'dark', .003); f.box(-.13, .67, .006, .0, .74, .008, 'screen', 0); f.text('185 A', -.065, .705, .035, 'go', .009); f.cyl((.08, .69, .006), (.08, .69, .024), .026, 'black'); f.button(.08, .60, 'go', .009); [f.cyl((x, .25, 0), (x, .25, .03), .028, 'black') for x in (-.09, .09)]; f.text('MIG 250', 0, .45, .06, 'white', .001); [k.on('right', 1.40, 0, 0).vent(.0, .30, .34, .62, 9), k.on('left', 1.0, 0, 0).vent(-.34, .30, .0, .62, 9)]
    k.box(1.04, -.04, .80, 1.36, .38, 1.12, 'light', .012); f = k.on('front', 1.20, -.04, 0); f.box(-.14, .84, 0, .14, 1.08, .006, 'dark', .003); f.cyl((-.06, 1.0, .006), (-.06, 1.0, .026), .026, 'black'); f.cyl((.06, 1.0, .006), (.06, 1.0, .026), .026, 'black'); f.text('WIRE 1.0', 0, .90, .045, 'white', .007); k.on('right', 1.36, .17, .96).spin([(0, 0), (.14, 0), (.14, .006), (.05, .006), (.05, .05), (.14, .05), (.14, .056), (0, .056)], (0, 0, 0), (0, 0, 1), 'black', 48); k.on('right', 1.36, .17, .96).cyl((0, 0, .008), (0, 0, .048), .115, 'copper'); k.cyl((1.20, .56, .16), (1.20, .56, 1.42), .11, 'green', n=56, bevel=.02); k.spin([(.11, 0), (.09, .06), (.04, .10), (.03, .13), (0, .13)], (1.20, .56, 1.41), (0, 0, 1), 'dark'); k.cyl((1.20, .56, 1.54), (1.20, .56, 1.62), .022, 'brass'); k.on('front', 1.20, .52, 1.60).dial(-.05, .02, .034); k.on('front', 1.20, .52, 1.60).dial(.05, .02, .034); k.box(1.06, .43, 1.0, 1.34, .46, 1.03, 'steel', .003); k.tube([(1.20, .54, 1.58), (1.32, .46, 1.40), (1.30, .38, 1.05)], .008, 'red')
    k.tube([(1.11, -.10, .25), (1.0, -.40, .05), (.88, -.30, .3), (.78, -.30, .77)], .014, 'black'); k.box(.72, -.34, .765, .84, -.26, .79, 'brass', .003)
    # fume arm from the back post, helmet, gloves, extinguisher, grinder
    k.box(-.62, 1.30, 1.30, -.30, 1.47, 1.80, 'light', .012); k.on('front', -.46, 1.30, 1.55).vent(-.11, -.15, .11, .10, 7); k.tube([(-.46, 1.36, 1.80), (-.46, 1.20, 2.02), (-.40, .80, 2.10), (-.30, .42, 1.86), (-.22, .24, 1.56)], .065, 'dark'); k.spin([(.065, .12), (.17, 0), (.178, 0), (.07, .125)], (-.21, .20, 1.42), (.05, .25, 1), 'dark'); [k.spin([(.066, 0), (.073, 0), (.073, .02), (.066, .02)], (-.46 + .05 * i, 1.10 - .28 * i, 2.055), (0, 1, -.1), 'light') for i in range(2)]
    k.spin([(0, .15), (.07, .14), (.11, .08), (.115, 0), (.105, -.08)], (-.62, .32, .92), (0, 0, 1), 'blue', 40); k.on('front', -.62, .206, .94).box(-.055, -.03, 0, .055, .025, .012, 'screen', .003); k.box(1.50, .18, .0, 1.56, .24, .02, 'grey', 0); k.cyl((1.44, -.02, .02), (1.44, -.02, .50), .07, 'red', bevel=.02, n=40); k.cyl((1.44, -.02, .50), (1.44, -.02, .56), .025, 'black'); k.tube([(1.44, -.04, .54), (1.38, -.10, .45), (1.38, -.09, .25)], .012, 'rubber')
    k.cyl((.30, .33, .865), (.52, .33, .865), .032, 'orange', bevel=.006); k.cyl((.28, .33, .865), (.24, .33, .865), .026, 'steel'); k.cyl((.255, .33, .845), (.255, .33, .851), .055, 'dark', n=40); k.swarf(-.7, -.7, .7, -.4, .002, 24, 5)
    k.box(-1.50, .62, 0, -1.06, 1.34, .78, 'grey', .010); [k.on('front', -1.28, .62, 0).box(-.20, .06 + .23 * i, 0, .20, .26 + .23 * i, .014, 'blue', .004) for i in range(3)]; [k.on('front', -1.28, .634, 0).box(-.08, .20 + .23 * i, 0, .08, .225 + .23 * i, .02, 'black', .003) for i in range(3)]; k.box(-1.51, .60, .78, -1.05, 1.36, .81, 'wood', .004); [k.spin([(.05, 0), (.10, 0), (.10, .09), (.05, .09), (.05, 0)], (-1.30, .78 + .24 * i, .81), (0, 0, 1), 'copper' if i else 'steel', 40) for i in range(2)]


def m20(k):
    """Vertical CNC mill: closed enclosure with large windows, lit inside, control on an arm, chip conveyor and bin, coolant tank."""
    k.box(-1.18, -.62, .04, 1.18, .74, .16, 'dark', .008); [k.foot(x, y, .05) for x in (-1.1, 0, 1.1) for y in (-.55, .66)]
    k.box(-1.14, -.58, .16, 1.14, .70, .74, 'cream', .012); k.box(-1.14, .10, .74, 1.14, .70, 2.06, 'cream', .012); k.box(-.44, .06, 2.06, .44, .66, 2.52, 'cream', .016); k.box(-1.14, -.58, 1.98, 1.14, .14, 2.06, 'cream', .010)
    for x in (-1.14, 1.06): k.box(x, -.58, .74, x + .08, -.50, 1.98, 'cream', .008); k.box(x, .0, .74, x + .08, .12, 1.98, 'cream', .008); k.box(x, -.52, .74, x + .08, .02, 1.0, 'cream', .006); k.box(x, -.52, 1.72, x + .08, .02, 1.98, 'cream', .006)
    k.box(-1.06, .06, .74, 1.06, .10, 1.98, 'light', .002); k.box(-1.06, -.48, .72, 1.06, .08, .76, 'steel', .004); k.box(-.90, .02, 1.88, .90, .06, 1.92, 'glow', .002)
    # sliding doors: a frame around each window, so you look into the work space
    for s in (-1, 1):
        a, b = sorted((s * .008, s * 1.05)); d = k.on('front', 0, -.585, 0); m = 'blue'
        d.box(a, .76, 0, b, .92, .035, m, .006); d.box(a, 1.78, 0, b, 1.96, .035, m, .006); d.box(a, .92, 0, a + .11, 1.78, .035, m, .006); d.box(b - .11, .92, 0, b, 1.78, .035, m, .006); d.box(a + .10, .915, .004, b - .10, .925, .03, 'black', 0); d.box(a + .10, 1.775, .004, b - .10, 1.785, .03, 'black', 0); d.box(s * .06 - .012, 1.16, .035, s * .06 + .012, 1.52, .07, 'steel', .005)
    d = k.on('front', 0, -.62, 0); d.text('VMC 1000', -.56, 1.87, .085, 'white', .001); d.warn(.86, .85, .07); [d.warn(.74, .85, .07, '!')]; e = k.on('front', 0, -.58, 0); e.box(-1.0, .30, 0, -.30, .62, .004, 'light', .003); e.vent(.30, .30, .95, .60, 8); e.box(-1.10, .20, 0, 1.10, .23, .003, 'blue', 0)
    # table, vices and part in the work space
    k.box(-.62, -.42, .84, .62, -.10, .92, 'cast', .005); [k.box(-.621, y, .912, .621, y + .014, .9215, 'black', 0) for y in (-.36, -.27, -.18)]; k.box(-.40, -.40, .76, .40, -.06, .84, 'grey', .006)
    for x in (-.42, 0, .42): k.box(x - .11, -.38, .92, x + .11, -.12, .955, 'steel', .004); k.box(x - .10, -.37, .955, x + .10, -.33, 1.01, 'steel', .003); k.box(x - .10, -.18, .955, x + .10, -.14, 1.01, 'steel', .003); k.box(x - .085, -.33, .965, x + .085, -.18, 1.03, 'bright', .002)
    k.box(-.20, -.04, 1.0, .20, .08, 1.92, 'dark', .008)
    # control panel, stack light, side cabinet, chip conveyor and bin
    k.tube([(1.10, -.40, 2.06), (1.10, -.40, 2.20), (1.24, -.62, 2.20), (1.32, -.76, 2.14), (1.32, -.76, 1.78)], .030, 'light'); k.box(1.10, -.82, 1.14, 1.54, -.70, 1.78, 'dark', .016); q = k.on('front', 1.32, -.82, 0); q.box(-.17, 1.48, 0, .17, 1.73, .002, 'screen', 0); [q.box(-.15, 1.69 - .028 * i, .002, -.15 + .12 + .03 * (i * 7 % 4), 1.70 - .028 * i, .003, 'go' if i == 2 else 'shine', 0) for i in range(7)]; q.box(.05, 1.52, .002, .15, 1.66, .003, 'blue', 0); [q.box(-.17 + .036 * i, 1.32 + .036 * j, 0, -.142 + .036 * i, 1.348 + .036 * j, .006, 'light' if (i + j) % 5 else 'yellow', .002) for i in range(10) for j in range(4)]; q.stop(-.12, 1.23, .024); q.cyl((.0, 1.23, 0), (.0, 1.23, .02), .028, 'bright'); q.button(.09, 1.23, 'go', .014); q.button(.14, 1.23, 'red', .014)
    k.cyl((-.95, .40, 2.06), (-.95, .40, 2.14), .02, 'dark'); [k.cyl((-.95, .40, 2.14 + .07 * i), (-.95, .40, 2.205 + .07 * i), .035, m) for i, m in enumerate(('go', 'yellow', 'red'))]; k.motor((0, .34, 2.52), (0, 0, 1), .13, .26, 'grey')
    r = k.on('right', 1.14, 0, 0); r.door(.18, .22, .66, 1.90, 'cream'); r.plate(.30, 1.60, .22, .14, 'VMC 1000'); l = k.on('left', -1.14, 0, 0); l.door(-.66, .84, -.18, 1.90, 'cream')
    c = k.on('front', 0, .0, 0); c.slab([(-1.14, .20), (-1.42, .20), (-1.74, .86), (-1.94, .86), (-1.94, 1.02), (-1.68, 1.02), (-1.36, .40), (-1.14, .40)], -.16, .16, 'grey', .008)
    k.box(-1.98, -.24, .10, -1.60, .24, .13, 'green', .004); [k.box(*a, 'green', .005) for a in ((-1.98, -.24, .13, -1.96, .24, .62), (-1.62, -.24, .13, -1.60, .24, .62), (-1.98, -.24, .13, -1.60, -.22, .62), (-1.98, .22, .13, -1.60, .24, .62))]; k.box(-1.96, -.22, .13, -1.62, .22, .52, 'dark', 0); k.swarf(-1.95, -.20, -1.63, .20, .53, 130, 6); [k.cyl((x, y - .02, .05), (x, y + .02, .05), .05, 'rubber') for x in (-1.92, -1.66) for y in (-.18, .18)]
    k.box(1.20, .10, .04, 1.62, .66, .50, 'light', .010); k.cyl((1.42, .30, .50), (1.42, .30, .74), .06, 'blue'); k.cyl((1.42, .30, .74), (1.42, .30, .78), .065, 'dark'); k.tube([(1.42, .36, .56), (1.42, .60, .80), (1.16, .60, 1.0)], .018, 'rubber'); k.on('front', 1.41, .10, .30).plate(-.12, -.05, .16, .09, 'COOLANT')


def m00(k):
    """Horizontal band saw: long bars on the infeed rollers, vice, swinging bow with its guides, outfeed with cut lengths."""
    k.box(-.62, -.52, .06, .62, .60, .10, 'dark', .008); [k.foot(x, y, .06) for x in (-.55, .55) for y in (-.45, .53)]; k.box(-.58, -.46, .10, .58, .54, .66, 'green', .014); k.box(-.60, -.48, .66, .60, .56, .72, 'cast', .008); f = k.on('front', 0, -.46, 0); f.door(-.50, .16, .0, .60, 'green'); f.vent(.12, .20, .48, .40, 6); f.plate(.14, .48, .30, .12, 'BAND SAW 320')
    # fixed vice, movable jaw, blade slot, chip tray
    k.box(-.30, .22, .72, -.06, .30, 1.0, 'cast', .008); k.box(.06, .22, .72, .30, .30, 1.0, 'cast', .008); k.box(-.28, -.32, .72, -.06, -.23, .96, 'cast', .008); k.cyl((-.17, -.34, .84), (-.17, -.60, .84), .022, 'bright'); k.on('front', -.17, -.58, .84).wheel(0, 0, .10, .02); k.box(-.012, -.44, .715, .012, .50, .7215, 'black', 0); k.swarf(-.10, -.40, .20, .10, .722, 60, 3)
    # roller tables on both sides
    for a, b, n in ((-1.92, -.64, 7), (.64, 1.72, 6)):
        for y in (-.24, .24): k.box(a, y - .02, .60, b, y + .02, .68, 'grey', .005)
        for i in range(n): x = a + .08 + i * (b - a - .16) / (n - 1); k.cyl((x, -.22, .70), (x, .22, .70), .030, 'bright'); k.cyl((x, -.255, .70), (x, .255, .70), .011, 'dark', n=6)
        for x in (a + .10, b - .16): [k.leg(x, y, .60, 'grey', .022) for y in (-.24, .24)]; k.box(x - .015, -.24, .24, x + .015, .24, .27, 'grey', .003)
    for i, (y, z) in enumerate(((-.15, .77), (-.05, .77), (.05, .77), (-.10, .855), (.0, .855))): k.on('right', -1.86 + .05 * (i % 3), 0, 0).slab([(y - .037, z - .037), (y + .037, z - .037), (y + .037, z + .037), (y - .037, z + .037)], 0, 1.78 - .05 * (i % 3), 'steel', .006); k.on('left', -1.86 + .05 * (i % 3), -y, z).box(-.030, -.030, .0, .030, .030, .001, 'black', 0)
    [k.box(.80 + .30 * (i // 2), -.19 + .13 * (i % 2), .732, 1.0 + .30 * (i // 2), -.10 + .13 * (i % 2), .80, 'steel', .005) for i in range(4)]; k.box(.62, .18, .74, 1.60, .21, .77, 'bright', .003); k.box(1.22, .06, .74, 1.27, .21, .86, 'orange', .005)
    # control desk, stack light, coolant tank and pump
    k.box(.42, -.56, .72, .60, -.42, 1.18, 'light', .010); q = k.on('front', .51, -.56, 0); q.box(-.07, 1.06, 0, .07, 1.15, .0015, 'screen', 0); q.text('45 m/min', 0, 1.105, .026, 'go', .002); q.button(-.04, 1.0, 'go'); q.button(.04, 1.0, 'red'); q.dial(0, .92, .035); q.stop(0, .81, .022)
    k.cyl((-.50, .46, .72), (-.50, .46, 1.40), .012, 'dark'); [k.cyl((-.50, .46, 1.40 + .06 * i), (-.50, .46, 1.455 + .06 * i), .03, m) for i, m in enumerate(('go', 'yellow', 'red'))]
    for x in (-1.72, -1.10): k.box(x - .03, .50, 0, x + .03, .56, 1.0, 'yellow', .005); [k.box(x - .02, .34, z, x + .02, .56, z + .03, 'yellow', .003) for z in (.30, .62, .92)]
    [k.cyl((-1.86, .40 + .04 * (i % 2), z + .05 + .022), (-.86, .40 + .04 * (i % 2), z + .05 + .022), .020, 'steel', n=20) for z in (.30, .62, .92) for i in range(2)]


def m06(k):
    """Plasma table: water bed with slats, plate with cut parts, gantry on rails, power source, control desk and hose chain."""
    k.box(-2.60, -1.15, .10, 2.10, 1.15, .72, 'grey', .014); k.box(-2.52, -1.07, .66, 2.02, 1.07, .722, 'dark', 0); f = k.on('front', 0, -1.15, 0); [f.box(-2.5 + .92 * i, .16, 0, -1.70 + .92 * i, .62, .010, 'light', .006) for i in range(5)]; f.text('PLASMA 2040', .66, .39, .11, 'dark', .012); [k.foot(x, y, .10) for x in (-2.5, -1, .5, 2.0) for y in (-1.05, 1.05)]
    r = k.on('right', 2.10, 0, 0); r.box(-1.0, .16, 0, 1.0, .62, .008, 'light', .005); l = k.on('left', -2.60, 0, 0); l.box(-1.0, .16, 0, 1.0, .62, .008, 'light', .005); [q.warn(x, .5, .10) for q in (r, l) for x in (-.8, .8)]
    for i in range(44): x = -2.46 + .102 * i; k.box(x, -1.06, .68, x + .006, 1.06, .775 - .006 * (i % 3), 'cast', 0)
    k.box(-2.52, -1.02, .690, 2.02, 1.02, .694, 'coolant', 0)
    for y in (-1.24, 1.24): k.box(-2.66, y - .06, .70, 2.16, y + .06, .80, 'blue', .008); k.box(-2.64, y - .018, .80, 2.14, y + .018, .835, 'bright', .003); [k.box(x - .05, y - .05, 0, x + .05, y + .05, .70, 'blue', .006) for x in (-2.55, -.25, 2.05)]; k.box(-2.66, y - .06, .80, -2.62, y + .06, .90, 'yellow', .004); k.box(2.12, y - .06, .80, 2.16, y + .06, .90, 'yellow', .004)
    # plate with its cut shapes: rings, brackets, holes
    k.box(-2.36, -.95, .778, 1.80, .93, .790, 'steel', .001); t = k.on('top', 0, 0, .790)
    for i in range(5):
        for j in range(3):
            x, y = -2.0 + .55 * i, -.62 + .60 * j
            if (i + j) % 2: t.spin([(.205, 0), (.211, 0), (.211, .0012), (.205, .0012)], (x, y, 0), (0, 0, 1), 'black', 48); t.cyl((x, y, 0), (x, y, .0012), .085, 'black', n=40, bevel=0)
            else: o = [(x - .22, y - .22), (x + .22, y - .22), (x + .22, y - .02), (x - .02, y - .02), (x - .02, y + .22), (x - .22, y + .22)]; t.tube([(a, b, .0004) for a, b in o + o[:1]], .0032, 'black', False); [t.cyl((x + a, y + b, 0), (x + a, y + b, .0012), .03, 'black', n=24, bevel=0) for a, b in ((-.13, -.13), (.13, -.13), (-.13, .13))]
    # power source, control desk, gas, extraction
    k.box(2.40, .20, .06, 2.96, 1.10, 1.06, 'orange', .016); g = k.on('right', 2.96, 0, 0); g.vent(.32, .24, .98, .60, 10); g.plate(.50, .78, .32, .16, 'PLASMA 200 A'); q = k.on('front', 2.68, .20, 0); q.box(-.20, .72, 0, .20, .98, .006, 'dark', .004); q.box(-.15, .85, .006, .04, .95, .008, 'screen', 0); q.text('200 A', -.055, .90, .05, 'go', .009); q.button(.12, .90, 'go', .014); q.button(.12, .80, 'red', .014); [k.cyl((x, y, 0), (x, y, .06), .04, 'rubber') for x in (2.48, 2.88) for y in (.30, 1.0)]
    k.box(2.46, -1.0, .0, 2.92, -.60, .98, 'grey', .012); k.on('top', 2.69, -.82, .98, tilt=16).box(-.24, -.20, 0, .24, .18, .06, 'dark', .008); q = k.on('top', 2.69, -.82, 1.04, tilt=16); [q.box(-.20 + .055 * i, -.14 + .05 * j, 0, -.16 + .055 * i, -.10 + .05 * j, .008, 'light', .002) for i in range(6) for j in range(3)]; q.stop(.17, .10, .026); k.box(2.66, -.66, .98, 2.72, -.60, 1.30, 'dark', .004); k.monitor(2.69, -.66, 1.42, .52, .34)
    k.tube([(2.40, .80, .30), (2.30, .90, .10), (2.10, 1.20, .30), (1.4, 1.34, .74)], .030, 'rubber'); k.tube([(-2.60, .40, .40), (-2.86, .40, .44), (-2.90, .80, .8), (-2.90, 1.10, 1.9), (-2.90, 1.10, 2.4)], .14, 'light'); [k.spin([(.142, 0), (.155, 0), (.155, .03), (.142, .03)], (-2.90, 1.08, z), (0, 0, 1), 'steel', 40) for z in (1.4, 2.0)]
    for i in range(24): k.box(-2.4 + .17 * i, 1.32, .72, -2.26 + .17 * i, 1.42, .80, 'black', .008)
    pallet(k, -2.5, -1.86, 1.2, .56); [k.box(-2.44, -1.82, .144 + .012 * i, -1.36, -1.34, .154 + .012 * i, 'steel', .001) for i in range(7)]


def m08(k):
    """CNC router: slotted bed with a board under the gantry, dust hose on its arm, vacuum pump and control stand."""
    k.box(-1.30, -.68, .10, 1.30, .68, .62, 'light', .012); [k.foot(x, y, .10) for x in (-1.2, 0, 1.2) for y in (-.6, .6)]; k.box(-1.26, -.66, .62, 1.26, .66, .72, 'dark', .006); k.box(-1.22, -.56, .72, 1.22, .56, .745, 'wood', .003); [k.box(-1.22, y, .744, 1.22, y + .012, .7455, 'black', 0) for y in (-.42, -.21, 0, .21, .42)]
    f = k.on('front', 0, -.68, 0); f.box(-1.24, .20, 0, -.10, .54, .010, 'blue', .006); f.box(.10, .20, 0, 1.24, .54, .010, 'blue', .006); f.text('ROUTER 2513', -.67, .37, .12, 'white', .011); f.warn(1.10, .37, .10); f.stop(0, .40, .028)
    for y in (-.62, .62): k.box(-1.28, y - .03, .72, 1.28, y + .03, .77, 'cast', .004); k.cyl((-1.26, y, .785), (1.26, y, .785), .016, 'bright')
    # the board: birch ply with finished parts
    k.box(-1.05, -.50, .745, 1.02, .48, .770, 'cream', .001); t = k.on('top', 0, 0, .770)
    for i in range(3):
        x = -.88 + .42 * i; o = [(x, -.38), (x + .30, -.38), (x + .30, .30), (x + .22, .36), (x + .08, .36), (x, .30)]; t.tube([(a, b, 0) for a, b in o + o[:1]], .0045, 'carton', False); t.box(x + .06, -.28, -.0005, x + .24, -.10, .0008, 'carton', 0); [t.cyl((x + .15, .06 + .14 * j, 0), (x + .15, .06 + .14 * j, .0009), .035, 'carton', n=28, bevel=0) for j in range(2)]
    [k.box(x, y, .77, x + .06, y + .04, .80, 'orange', .004) for x in (-1.0, .93) for y in (-.49, .43)]; g = random.Random(3); [t.box(x, y, 0, x + .012, y + .006, .004, 'wood', 0) for x, y in [(g.uniform(-1, 1), g.uniform(-.5, .47)) for _ in range(90)]]
    # control stand, vacuum pump, dust collector with its bag
    k.box(1.44, -.66, .0, 1.74, -.36, .02, 'dark', .004); k.box(1.56, -.54, .02, 1.62, -.48, .96, 'grey', .004); k.box(1.38, -.60, .96, 1.80, -.44, 1.34, 'dark', .012); q = k.on('front', 1.59, -.60, 0); q.box(-.17, 1.13, 0, .17, 1.31, .002, 'screen', 0); [q.box(-.15, 1.285 - .025 * i, .002, -.02, 1.295 - .025 * i, .003, 'go' if i == 1 else 'shine', 0) for i in range(6)]; q.box(.03, 1.16, .002, .15, 1.29, .003, 'wood', 0); [q.button(-.14 + .06 * i, 1.04, m, .013) for i, m in enumerate(('go', 'yellow', 'white', 'white'))]; q.stop(.14, 1.04, .022)
    k.cyl((1.58, .30, .10), (1.58, .30, .86), .20, 'film', n=48, bevel=.03); k.cyl((1.58, .30, .86), (1.58, .30, 1.04), .22, 'blue', n=48); k.spin([(.21, 0), (.24, .10), (.23, .45), (.12, .60), (0, .62)], (1.58, .30, 1.04), (0, 0, 1), 'cream', 48); k.motor((1.58, .08, .95), (0, -1, 0), .09, .22, 'grey'); [k.cyl((1.58 + .2 * a, .30 + .2 * b, 0), (1.58 + .2 * a, .30 + .2 * b, .10), .03, 'rubber') for a in (-1, 1) for b in (-1, 1)]
    k.box(-1.78, -.30, .04, -1.42, .30, .10, 'dark', .005); k.motor((-1.60, -.22, .26), (0, 1, 0), .13, .44, 'blue'); k.tube([(-1.60, -.24, .26), (-1.60, -.40, .30), (-1.44, -.44, .40), (-1.30, -.40, .42)], .030, 'dark')


def m43(k):
    """Shot-blast cabinet: glove ports, lit window, side door, hopper, pressure pot and dust collector."""
    for x in (-.62, .30):
        for y in (-.40, .34): k.leg(x, y, .72, 'grey', .024)
    k.box(-.68, -.46, .82, .36, .40, 1.40, 'blue', .014); k.on('right', -.68, 0, 0).slab([(-.46, 1.38), (.40, 1.38), (.40, 1.78), (-.20, 1.78), (-.46, 1.46)], 0, 1.04, 'blue', .010)
    for a, b in ((0, .13), (.13, .26), (.26, .39)): k.box(-.66 + a * 1.18, -.44 + a, .82 - b * 1.05, .34 - a * 1.18, .38 - a, .84 - a * 1.05, 'blue', .008)
    k.cyl((-.16, -.03, .20), (-.16, -.03, .44), .075, 'cast'); k.tube([(-.16, -.03, .24), (-.05, .10, .16), (.40, .30, .24), (.62, .22, .34)], .028, 'rubber')
    f = k.on('front', -.16, -.46, 0)
    for x in (-.24, .24): f.spin([(.085, 0), (.115, 0), (.115, .024), (.085, .024), (.085, 0)], (x, 1.06, 0), (0, 0, 1), 'steel', 40); f.cyl((x, 1.06, 0), (x, 1.06, .006), .088, 'black', bevel=0); f.spin([(.080, .0), (.070, .05), (.060, .10), (.045, .13), (0, .14)], (x, 1.06, 0), (0, .1, 1), 'rubber', 28)
    f.plate(-.10, 1.27, .20, .09, 'SHOT BLAST'); f.button(-.42, 1.30, 'go', .013); f.button(-.42, 1.23, 'red', .013); f.dial(.42, 1.27, .045); w = Kit(k.material, k.m @ Matrix.Translation((-.16, -.332, 1.62)) @ Matrix.Rotation(math.radians(-39), 4, 'X'), k.made); w = w.on('front', 0, 0, 0); w.box(-.34, -.15, .0, .34, .15, .016, 'rubber', .006); w.box(-.30, -.115, .016, .30, .115, .018, 'shine', 0); w.box(-.26, .02, .018, -.05, .05, .0185, 'white', 0)
    r = k.on('right', .36, 0, 0); r.door(-.36, .90, .30, 1.36, 'blue'); l = k.on('left', -.68, 0, 0); l.door(-.30, .90, .36, 1.36, 'blue'); k.box(-.50, .05, 1.78, .18, .20, 1.84, 'light', .008)
    # foot pedal, pressure pot, dust collector with its duct
    k.box(-.30, -.78, 0, -.02, -.58, .02, 'dark', .004); k.on('top', -.16, -.68, .02, tilt=12).box(-.08, -.06, 0, .08, .06, .03, 'yellow', .006); k.spin([(0, 0), (.12, .02), (.16, .08), (.16, .40), (.12, .48), (.04, .52), (0, .52)], (.66, -.30, .14), (0, 0, 1), 'orange', 44); [k.cyl((.66 + .12 * math.cos(a), -.30 + .12 * math.sin(a), 0), (.66 + .12 * math.cos(a), -.30 + .12 * math.sin(a), .24), .014, 'dark') for a in (.5, 2.6, 4.7)]; k.on('front', .66, -.46, .44).dial(0, 0, .04); k.tube([(.66, -.30, .66), (.62, -.28, .80), (.46, -.10, .9), (.37, .0, .86)], .018, 'rubber')
    k.box(.50, .06, .06, .92, .46, 1.30, 'light', .012); k.on('right', .92, 0, 0).vent(.12, .30, .40, .62, 8); k.on('front', .71, .06, 0).door(-.16, .66, .16, 1.24, 'light'); k.motor((.71, .26, 1.30), (0, 0, 1), .12, .22, 'grey'); k.tube([(.10, .26, 1.78), (.12, .28, 1.98), (.40, .30, 2.02), (.58, .30, 1.90), (.58, .30, 1.30)], .055, 'dark'); [k.cyl((x, y, 0), (x, y, .06), .03, 'rubber') for x in (.56, .86) for y in (.12, .40)]


def m45(k):
    """Powder-coat booth: lit cabin with parts on the hanging rail, cartridge filters, powder centre and gun."""
    k.box(-1.70, -.50, .0, 1.30, 1.20, .10, 'light', .008); k.box(-1.70, 1.10, .10, 1.30, 1.20, 2.36, 'white', .005); k.box(-1.70, -.50, .10, -1.62, 1.10, 2.36, 'white', .005); k.box(1.22, .20, .10, 1.30, 1.10, 2.36, 'white', .005); k.box(1.22, -.50, .10, 1.30, -.42, 2.36, 'white', .005); k.box(1.22, -.42, .10, 1.30, .20, .60, 'white', .005); k.box(1.22, -.42, 2.10, 1.30, .20, 2.36, 'white', .005)
    k.box(-1.70, .42, 2.36, 1.30, 1.20, 2.44, 'white', .008); k.box(-1.70, -.50, 2.36, 1.30, .10, 2.44, 'white', .008); f = k.on('front', 0, -.50, 0); f.box(-1.70, 2.20, 0, 1.30, 2.44, .02, 'blue', .006); f.text('POWDER COAT', -.20, 2.32, .15, 'white', .022); k.box(-1.70, -.52, 0, -1.60, -.44, 2.24, 'blue', .006); k.box(1.20, -.52, 0, 1.30, -.44, 2.24, 'blue', .006)
    k.box(-1.55, 1.07, 2.10, 1.15, 1.10, 2.22, 'glow', 0); b = k.on('front', -.20, 1.10, 0)
    for i in range(6): b.cyl((-1.10 + .44 * i, .82, 0), (-1.10 + .44 * i, .82, .10), .17, 'dark', n=40); [b.cyl((-1.10 + .44 * i, .82, .10), (-1.10 + .44 * i, .82, .102 + .001 * q), .15 - .04 * q, ('cream', 'dark', 'cream')[q], n=40, bevel=0) for q in range(3)]
    k.box(-1.60, -.42, .10, 1.20, 1.08, .112, 'grey', 0); g = random.Random(5); [k.cyl((x, y, .112), (x, y, .1125), g.uniform(.004, .014), 'coolant', n=10, bevel=0) for x, y in [(g.gauss(-.4, .45), g.gauss(.25, .30)) for _ in range(160)] if -1.55 < x < 1.15 and -.38 < y < 1.04]
    # rail with its posts
    k.box(-2.50, .22, 2.52, 2.0, .30, 2.62, 'grey', .006)
    for x in (-2.44, 1.94): k.box(x - .04, .22, 0, x + .04, .30, 2.52, 'grey', .006); k.box(x - .12, .14, 0, x + .12, .38, .014, 'grey', .003)
    # filter house, powder centre, control cabinet, hopper
    k.box(-1.50, 1.20, .10, .90, 1.62, 1.70, 'light', .014); [k.motor((x, 1.42, 1.70), (0, 0, 1), .16, .34, 'blue') for x in (-1.0, .4)]
    k.box(1.52, -.60, .06, 2.10, .0, .12, 'dark', .005); k.cyl((1.80, -.28, .12), (1.80, -.28, .66), .19, 'steel', n=48, bevel=.02); k.cyl((1.80, -.28, .66), (1.80, -.28, .69), .205, 'bright', n=48); k.cyl((1.72, -.28, .69), (1.72, -.28, .92), .02, 'dark'); k.cyl((1.86, -.24, .69), (1.86, -.24, .84), .03, 'orange'); k.box(1.56, -.06, .12, 2.06, .0, 1.30, 'grey', .006); q = k.on('front', 1.81, -.06, 0); q.box(-.20, .98, 0, .20, 1.26, .08, 'dark', .008); q.box(-.16, 1.12, .08, .02, 1.23, .082, 'screen', 0); q.text('80 kV', -.07, 1.175, .05, 'go', .083); [q.cyl((.07 + .08 * i, 1.17, .08), (.07 + .08 * i, 1.17, .10), .026, 'bright') for i in range(2)]; q.button(-.12, 1.04, 'go', .014); q.button(-.05, 1.04, 'red', .014); q.stop(.13, 1.05, .024)
    k.box(1.50, .56, .0, 2.10, .96, 1.80, 'light', .012); d = k.on('front', 1.80, .56, 0); d.door(-.26, .10, .26, 1.74, 'light'); d.warn(0, 1.45, .10); [k.cyl((x, y, .0), (x, y, .06), .04, 'rubber') for x in (1.58, 2.04) for y in (-.54, -.06)]
    for i, m in enumerate(('blue', 'yellow', 'red')): k.box(-2.30, -.60 + .32 * i, 0, -1.94, -.32 + .32 * i, .36, 'card', .006); k.on('front', -2.12, -.60 + .32 * i, .18).box(-.09, -.07, 0, .09, .07, .001, m, 0); k.on('left', -2.30, -.46 + .32 * i, .18).box(-.08, -.07, 0, .08, .07, .001, m, 0)


def m60(k):
    """Wire cut, strip and crimp: reels on their rack, straightener, cutter head, crimp press with its terminal reel, finished leads."""
    bench(k, 1.50, .74, .80, 'grey', 'light', .04); k.box(-.65, -.28, .25, .65, .30, .268, 'light', .003); [k.shift(0, 0, .268).bin(-.60 + .30 * i, -.26, .27, .34, .18, ('blue', 'yellow', 'red', 'blue')[i], ('copper', 'bright', 'brass', 'copper')[i], i) for i in range(4)]
    for y in (-.28, .28): k.box(-.99, y - .02, .0, -.95, y + .02, 1.62, 'grey', .004); k.box(-.99, y - .02, 0, -.80, y + .02, .03, 'grey', .004)
    for i, (z, m) in enumerate(((.42, 'coolant'), (.86, 'red'), (1.30, 'yellow'))):
        k.cyl((-.97, -.30, z), (-.97, .30, z), .012, 'bright')
        for y in (-.20, .02): k.cyl((-.97, y, z), (-.97, y + .16, z), .13, m, n=40, bevel=.004); [k.cyl((-.97, b, z), (-.97, b + .008, z), .175, 'cream', n=48) for b in (y - .008, y + .16)]
    # machine body, straightening rollers, cutter head, cover
    k.box(-.52, -.10, .80, .24, .26, 1.20, 'cream', .014); f = k.on('front', 0, -.10, 0); f.plate(-.50, 1.11, .20, .07, 'CUT + STRIP'); f.box(-.52, .94, 0, -.26, 1.06, .02, 'dark', .003); [f.cyl((-.49 + .045 * i, 1.0 + (.022 if i % 2 else -.022), .02), (-.49 + .045 * i, 1.0 + (.022 if i % 2 else -.022), .045), .018, 'bright', n=28) for i in range(5)]; f.box(-.20, .90, 0, .06, 1.10, .014, 'steel', .004); f.box(.10, .92, 0, .20, 1.10, .003, 'dark', .002)
    k.box(-.12, .06, 1.20, .16, .14, 1.24, 'grey', .003); k.monitor(.02, .02, 1.37, .30, .22); q = k.on('front', -.36, -.10, 1.14); q.button(.16, 0, 'go'); q.button(.22, 0, 'white'); q.stop(.30, 0, .017)
    # crimp press and terminal reel
    k.box(.34, -.08, .80, .68, .24, .88, 'cast', .006); k.box(.36, .0, .88, .66, .22, 1.40, 'blue', .012); k.box(.42, -.10, .88, .60, .0, .93, 'steel', .003); k.on('front', .51, .0, 1.33).plate(-.09, -.04, .18, .08, '20 kN'); k.motor((.51, .22, 1.20), (0, 1, 0), .08, .14, 'grey')
    k.on('right', .70, .06, 1.62).spin([(0, 0), (.20, 0), (.20, .006), (.05, .006), (.05, .045), (.20, .045), (.20, .051), (0, .051)], (0, 0, 0), (0, 0, 1), 'card', 56); k.box(.66, .04, 1.38, .70, .08, 1.62, 'grey', .003); k.tube([(.725, -.13, 1.62), (.70, -.16, 1.30), (.62, -.10, .96), (.54, -.08, .945)], .006, 'brass')
    k.box(.14, -.35, .80, .70, -.18, .815, 'bright', .004); g = random.Random(2); [k.tube([(.20 + g.uniform(0, .03), -.33 + .012 * i, .822 + .004 * (i % 3)), (.42, -.33 + .012 * i + g.uniform(-.005, .005), .824 + .004 * (i % 3)), (.62 + g.uniform(0, .03), -.33 + .012 * i, .822)], .0035, ('coolant', 'red', 'yellow')[i // 4]) for i in range(12)]
    k.spin([(0, 0), (.04, 0), (.05, .08), (.046, .08), (.036, .004), (0, .004)], (-.60, -.26, .80), (0, 0, 1), 'dark'); k.on('front', .05, -.37, .78).plate(-.10, -.016, .20, .032, 'KEEP COVER CLOSED', 0, 'yellow')


def m61(k):
    """Harness board: tilted board with the drawing, pegs and holders, the loom in work, wire reels and connectors."""
    for x in (-1.30, 1.30): k.box(x - .03, -.52, .06, x + .03, .46, .12, 'blue', .006); k.box(x - .03, .10, .12, x + .03, .16, 1.24, 'blue', .006); k.tube([(x, -.44, .12), (x, -.40, .78)], .022, 'blue', False); [k.foot(x, y, .06) for y in (-.46, .40)]
    k.box(-1.30, .11, .30, 1.30, .15, .36, 'blue', .005); k.box(-1.26, -.40, .20, 1.26, .08, .225, 'light', .004)
    b = Kit(k.material, k.m @ Matrix.Translation((0, -.46, .80)) @ Matrix.Rotation(math.radians(48), 4, 'X'), k.made); b.box(-1.56, 0, -.03, 1.56, 1.16, 0, 'wood', .004); b.box(-1.52, .03, 0, 1.52, 1.13, .002, 'white', 0); [b.box(x, 0, -.034, x + .05, 1.16, -.03, 'blue', 0) for x in (-1.32, 1.27)]; b.box(-1.56, -.03, -.035, 1.56, 0, .05, 'blue', .004)
    [b.box(-1.52, .03 + .11 * i, .002, 1.52, .032 + .11 * i, .0024, 'shine', 0) for i in range(11)]; [b.box(-1.52 + .16 * i, .03, .002, -1.518 + .16 * i, 1.13, .0024, 'shine', 0) for i in range(20)]; b.box(1.10, .06, .002, 1.48, .26, .003, 'cream', 0); b.text('LOOM 12', 1.29, .20, .07, 'dark', .0035); b.text('REV C', 1.29, .11, .05, 'dark', .0035)
    # pegs along the trunk and branches
    trunk = [(-1.20, .56), (-.70, .58), (-.20, .56), (.30, .60), (.86, .58)]; ends = [((-.70, .58), (-.86, .98)), ((-.20, .56), (-.10, 1.0)), ((-.20, .56), (-.36, .20)), ((.30, .60), (.52, 1.0)), ((.30, .60), (.42, .18)), ((.86, .58), (1.26, .80)), ((.86, .58), (.96, .28)), ((-1.20, .56), (-1.36, .86))]
    for x, y in [(x + d, y + e) for x, y in trunk for d, e in ((.10, .03), (.10, -.035))] + [((a[0] + c[0]) / 2 + d, (a[1] + c[1]) / 2 + .01) for a, c in ends for d in (-.03, .03)]: b.cyl((x, y, 0), (x, y, .05), .0055, 'bright', n=14); b.cyl((x, y, 0), (x, y, .006), .012, 'dark', n=16)
    for i, (a, c) in enumerate(ends): x, y = c; b.box(x - .06, y - .035, .002, x + .06, y + .035, .010, 'dark', .002); b.box(x - .045, y - .024, .010, x + .045, y + .024, .042, ('white', 'black', 'red', 'white', 'coolant', 'black', 'yellow', 'white')[i], .004); b.text('X%d' % (i + 1), x, y + (.055 if y > .5 else -.055), .034, 'dark', .0035)
    # reels below, tray, lamp
    for i, m in enumerate(('coolant', 'red', 'black', 'yellow', 'violet', 'green', 'coolant', 'red')): x = -1.12 + .30 * i; k.cyl((x, -.16, .37), (x + .14, -.16, .37), .105, m, n=36); [k.cyl((q, -.16, .37), (q + .006, -.16, .37), .14, 'cream', n=44) for q in (x - .006, x + .14)]
    k.cyl((-1.24, -.16, .37), (1.26, -.16, .37), .010, 'bright'); [k.box(x - .01, -.18, .22, x + .01, -.14, .38, 'steel', .002) for x in (-1.22, 0, 1.24)]; k.lamp(-1.1, 1.1, -.02, 2.06, .30); [(k.box(x - .02, .10, 1.2, x + .02, .32, 1.24, 'blue', .003), k.box(x - .02, .28, 1.2, x + .02, .32, 2.10, 'blue', .003)) for x in (-1.25, 1.25)]
    [k.shift(0, 0, .775).bin(-1.50 + .17 * i, -.66, .155, .15, .08, ('blue', 'red')[i % 2], ('brass', 'bright')[i % 2], i) for i in range(5)]; k.box(-1.52, -.66, .755, -.62, -.47, .775, 'light', .003); [k.box(x, -.62, .70, x + .03, -.44, .755, 'blue', .002) for x in (-1.46, -.72)]


def m72(k):
    """Vision inspection station: belt through a lit camera tunnel, screen with the verdict, reject chute and bin."""
    for x in (-.78, .78):
        for y in (-.20, .20): k.leg(x, y, .74, 'light', .022)
        k.box(x - .014, -.20, .30, x + .014, .20, .33, 'light', .003)
    k.box(-.94, -.25, .74, .94, -.21, .86, 'light', .006); k.box(-.94, .21, .74, .94, .25, .86, 'light', .006); k.on('right', -.94, 0, 0).slab([(-.20, .775), (.20, .775), (.20, .85), (-.20, .85)], .01, 1.87, 'rubber', .004); [k.cyl((x, -.20, .812), (x, .20, .812), .037, 'dark') for x in (-.93, .93)]; k.motor((.62, -.25, .70), (0, -1, 0), .055, .16, 'blue'); f = k.on('front', 0, -.25, 0); [f.cap(x, .80, .007) for x in (-.88, -.60, .40, .88)]
    # tunnel: four posts, roof with camera, half-open sides
    for x in (-.36, .32):
        for y in (-.31, .27): k.box(x, y, .74, x + .04, y + .04, 1.66, 'cream', .005)
    k.box(-.38, -.33, 1.62, .38, .33, 1.70, 'cream', .010); k.box(-.36, .28, .88, .36, .30, 1.62, 'dark', .002); k.box(-.34, -.32, 1.40, .34, -.30, 1.62, 'cream', .004); k.on('front', 0, -.32, 1.51).text('VISION CHECK', 0, 0, .070, 'blue', .001); k.box(-.09, -.09, 1.70, .09, .09, 1.86, 'dark', .010); k.cyl((0, 0, 1.46), (0, 0, 1.62), .045, 'black'); k.spin([(.10, 0), (.16, 0), (.16, .03), (.10, .03), (.10, 0)], (0, 0, 1.34), (0, 0, 1), 'white'); k.spin([(.105, 0), (.155, 0)], (0, 0, 1.339), (0, 0, 1), 'glow'); [k.cyl((.13 * a, .0, 1.37), (.13 * a, .0, 1.62), .006, 'steel', n=12) for a in (-1, 1)]
    k.tube([(0, .09, 1.80), (.0, .20, 1.86), (.10, .30, 1.72), (.12, .32, 1.2), (.12, .30, .5)], .010, 'rubber'); k.box(-.05, .27, .20, .40, .46, .66, 'light', .010)
    [k.cyl((-.28, .20, 1.70 + .06 * i), (-.28, .20, 1.755 + .06 * i), .03, m) for i, m in enumerate(('go', 'yellow', 'red'))]
    # screen on its arm, reject pusher, chute and bin
    k.tube([(-.36, -.30, 1.54), (-.52, -.40, 1.50), (-.60, -.44, 1.44)], .018, 'light'); k.box(-.80, -.47, 1.20, -.36, -.43, 1.52, 'black', .008); k.box(-.80, -.48, 1.12, -.36, -.42, 1.17, 'grey', .005); q = k.on('front', -.58, -.48, 1.145); q.button(-.16, 0, 'go', .010); q.button(-.11, 0, 'white', .010); q.stop(.14, 0, .014)
    k.box(.50, .25, .84, .62, .50, .92, 'cast', .005); k.on('right', .46, 0, 0).slab([(-.25, .80), (-.52, .56), (-.52, .54), (-.25, .78)], 0, .22, 'bright', .002); k.box(.44, -.76, .02, .72, -.48, .04, 'red', .004); [k.box(*a, 'red', .004) for a in ((.44, -.76, .04, .452, -.48, .42), (.708, -.76, .04, .72, -.48, .42), (.44, -.76, .04, .72, -.748, .42), (.44, -.492, .04, .72, -.48, .42))]; k.on('front', .58, -.76, .24).text('REJECT', 0, 0, .06, 'white', .001); [k.box(.50 + .08 * i, -.70 + .06 * i, .30, .57 + .08 * i, -.62 + .06 * i, .36, 'cast', .006) for i in range(2)]


def m02(k):
    """Panel saw: cast table with the guarded blade, sliding carriage with its fence, rip fence, extraction and a stack of boards."""
    k.box(-.62, -.55, .08, .62, .60, .82, 'cream', .014); k.box(-.56, -.50, 0, .56, .55, .08, 'dark', .006); k.box(-.44, -.62, .82, .70, .66, .88, 'cast', .006); k.box(.70, -.60, .83, 1.55, .64, .87, 'light', .005); k.box(-.44, .66, .83, .70, 1.45, .87, 'light', .005); [k.leg(x, y, .83, 'grey', .022) for x, y in ((1.48, -.52), (1.48, .56), (-.36, 1.36), (.62, 1.36))]
    f = k.on('front', 0, -.55, 0); f.door(-.50, .16, .05, .74, 'cream'); f.plate(.16, .62, .36, .12, 'PANEL SAW 3200'); f.vent(.16, .18, .52, .44, 7); k.box(-.105, -.40, .8795, -.090, .30, .8812, 'black', 0); k.box(-.13, -.60, .879, -.07, .64, .8805, 'steel', 0)
    # sliding carriage on its beam, outrigger and crosscut fence with stops
    k.box(-.86, -1.62, .70, -.50, 1.62, .82, 'light', .006); k.box(-.52, -1.60, .80, -.48, 1.60, .86, 'bright', .003); [k.box(-.80, y - .05, 0, -.56, y + .05, .70, 'cream', .008) for y in (-1.1, 1.1)]
    # rip fence, dust arm with guard, control on the arm
    k.box(.30, -.58, .88, .36, .40, .98, 'light', .004); k.box(.22, -.72, .84, .46, -.58, .94, 'dark', .008); k.cyl((-.42, -.68, .86), (1.55, -.68, .86), .022, 'bright'); k.box(-.40, -.645, .872, 1.50, -.625, .8815, 'yellow', 0)
    k.box(.60, .60, .88, .70, .70, 1.72, 'grey', .006); k.box(-.14, .60, 1.66, .70, .68, 1.74, 'grey', .006); k.tube([(-.08, .10, 1.24), (-.08, .30, 1.50), (.0, .62, 1.62), (.30, .80, 1.90), (.90, 1.10, 1.96), (1.62, 1.10, 1.80), (1.80, 1.10, 1.20)], .055, 'dark')
    k.box(.56, .52, 1.34, .84, .60, 1.62, 'dark', .010); q = k.on('front', .70, .52, 1.48); q.box(-.11, -.02, 0, .11, .11, .002, 'screen', 0); q.text('612.0', 0, .05, .055, 'go', .003); [q.button(-.09 + .05 * i, -.08, m, .012) for i, m in enumerate(('go', 'red', 'white'))]; q.stop(.09, -.08, .018)
    # dust collector, boards on their trolley, cut panels
    k.box(1.62, .84, .0, 2.02, 1.36, .30, 'blue', .010); k.cyl((1.80, 1.10, .30), (1.80, 1.10, .80), .17, 'film', n=40, bevel=.03); k.cyl((1.80, 1.10, .80), (1.80, 1.10, 1.20), .19, 'blue', n=48); k.spin([(.19, 0), (.21, .1), (.20, .6), (.10, .78), (0, .80)], (1.80, 1.10, 1.20), (0, 0, 1), 'cream', 44)
    k.box(-2.10, -.90, .10, -1.34, .90, .16, 'orange', .006); [k.cyl((x, y - .03, .06), (x, y + .03, .06), .06, 'rubber') for x in (-2.0, -1.44) for y in (-.8, .8)]; k.box(-2.10, -.86, .16, -2.06, .86, 1.30, 'orange', .005); [k.on('top', 0, 0, 0).slab([(-2.03 + .032 * i, -.80 + .02 * (i % 3)), (-2.012 + .032 * i, -.80 + .02 * (i % 3)), (-2.012 + .032 * i, .78), (-2.03 + .032 * i, .78)], .17, 1.34 - .05 * (i % 3), ('cream', 'wood', 'white', 'cream', 'card')[i % 5], .001) for i in range(11)]
    pallet(k, .80, -1.60, .9, .62); [k.box(.86 + .006 * (i % 3), -1.55 + .005 * (i % 2), .144 + .018 * i, 1.62, -1.04, .161 + .018 * i, ('cream', 'wood')[i % 2], .001) for i in range(12)]


def m05(k):
    """Fibre laser cutter: lit cabin with laser-safe windows, shuttle table with a cut nest, chiller, filter and control desk."""
    k.box(-2.30, -1.05, .06, .90, 1.05, .82, 'grey', .014); k.box(-2.34, -1.09, 0, .94, 1.09, .07, 'dark', .008)
    k.box(-2.30, .95, .82, .90, 1.05, 2.02, 'white', .008); k.box(-2.30, -1.05, 2.0, .90, 1.05, 2.12, 'blue', .014); [k.box(a, -1.05, .98, b, -.98, 1.76, 'white', .004) for a, b in ((-2.30, -2.08), (-.86, -.66), (.68, .90))]; k.box(-2.30, -1.05, .82, .90, -.98, .98, 'white', .006); k.box(-2.30, -1.05, 1.76, .90, -.98, 2.0, 'white', .006); k.box(-2.30, -.98, .82, -2.22, .95, 2.0, 'white', .004)
    for a, b in ((-2.08, -.86), (-.66, .68)): k.box(a, -1.03, .98, b, -1.02, 1.0, 'dark', 0); [k.box(x, -1.045, .98, x + .03, -1.01, 1.76, 'dark', .003) for x in (a, b - .03)]
    f = k.on('front', 0, -1.05, 0); f.text('FIBRE LASER 6 kW', -.70, 1.88, .16, 'blue', .001); f.box(-2.28, .16, 0, .88, .74, .006, 'light', .004); f.box(-2.28, .66, .006, .88, .70, .009, 'blue', 0); f.warn(.79, 1.50, .11); f.warn(-.76, 1.50, .11); [f.vent(x, .24, x + .60, .54, 7) for x in (-2.0, -.2)]
    k.box(-2.10, .92, 1.90, .80, .95, 1.96, 'glow', 0); k.box(.82, -.90, .82, .895, .90, 1.0, 'white', .005); k.box(.82, -.98, 1.30, .90, .95, 2.0, 'white', .004); r = k.on('right', .90, 0, 0); r.text('KEEP CLEAR', 0, 1.60, .16, 'red', .001); r.box(-.90, 1.30, 0, .90, 1.36, .003, 'yellow', 0)
    # slat bed inside, shuttle table outside with the last nest on it
    for a, b in ((-2.16, .78), (1.02, 3.50)): k.box(a, -.86, .80, b, .86, .82, 'dark', 0); [k.box(a + .09 * i, -.84, .82, a + .09 * i + .006, .84, .90, 'cast', 0) for i in range(int((b - a) / .09))]
    k.box(-2.12, -.80, .902, .70, .80, .908, 'steel', 0); k.box(.98, -.98, .06, 3.58, -.86, .92, 'grey', .010); k.box(.98, .86, .06, 3.58, .98, .92, 'grey', .010); k.box(3.46, -.98, .06, 3.58, .98, .92, 'grey', .010); [k.box(x, -.985, .30, x + .9, -.979, .70, 'blue', .004) for x in (1.12, 2.36)]; k.box(1.06, -.80, .902, 3.42, .80, .908, 'steel', 0); t = k.on('top', 0, 0, .908); g = random.Random(12)
    for i in range(7):
        for j in range(5):
            x, y = 1.24 + .335 * i, -.64 + .32 * j; kind = (i * 2 + j) % 4
            if kind == 0: [t.spin([(e, 0), (e + .005, 0), (e + .005, .001), (e, .001)], (x, y, 0), (0, 0, 1), 'black', 40) for e in (.125, .06)]
            elif kind == 3: t.box(x - .13, y - .12, 0, x + .13, y + .12, .0012, 'black', 0)
            else: o = [(x - .13, y - .12), (x + .13, y - .12), (x + .13, y - .02 * kind), (x + .03, y + .12), (x - .13, y + .12)]; t.tube([(a, b, 0) for a, b in o + o[:1]], .0026, 'black', False); t.cyl((x - .06, y - .05, 0), (x - .06, y - .05, .001), .028, 'black', n=24, bevel=0)
    # control desk, chiller, filter unit with its duct, stack light, light barriers
    k.box(1.18, -1.62, 0, 1.74, -1.26, .96, 'light', .012); q = k.on('front', 1.46, -1.62, 0); q.door(-.24, .08, .24, .86, 'light'); k.box(1.18, -1.40, .96, 1.74, -1.30, 1.52, 'dark', .012); q = k.on('front', 1.46, -1.40, 0); q.box(-.25, 1.10, 0, .25, 1.48, .002, 'screen', 0); [q.box(-.22 + .062 * i, 1.16 + .10 * j, .002, -.175 + .062 * i, 1.23 + .10 * j, .003, 'shine' if (i + j) % 3 else 'go', 0) for i in range(7) for j in range(3)]; c = k.on('top', 1.46, -1.51, .96); [c.box(-.22 + .04 * i, -.08 + .04 * j, 0, -.19 + .04 * i, -.05 + .04 * j, .006, 'dark', .001) for i in range(8) for j in range(3)]; c.stop(.19, -.02, .026)
    k.box(-3.30, -.90, .06, -2.56, -.10, 1.40, 'white', .014); l = k.on('left', -3.30, 0, 0); l.vent(.18, .30, .82, 1.0, 11); q = k.on('front', -2.93, -.90, 0); q.plate(-.16, 1.18, .32, .14, 'CHILLER'); q.box(-.10, 1.02, 0, .10, 1.10, .002, 'screen', 0); q.text('21.4 C', 0, 1.06, .045, 'go', .003); k.cyl((-2.93, -.50, 1.40), (-2.93, -.50, 1.44), .28, 'dark', n=48); k.tube([(-2.56, -.40, .40), (-2.42, -.40, .30), (-2.30, -.40, .40)], .035, 'coolant')
    k.box(-3.40, .10, .06, -2.56, 1.0, 1.90, 'blue', .014); [k.on('left', -3.40, .32 + .42 * i, 0).door(-.17, .20, .17, 1.20, 'blue') for i in range(2)]; k.motor((-2.98, .55, 1.90), (0, 0, 1), .16, .34, 'grey'); k.tube([(-2.98, .20, 1.80), (-2.80, .20, 2.34), (-2.30, .30, 2.40), (-2.0, .30, 2.12)], .11, 'light')
    k.cyl((.50, -.60, 2.12), (.50, -.60, 2.22), .02, 'dark'); [k.cyl((.50, -.60, 2.22 + .08 * i), (.50, -.60, 2.295 + .08 * i), .042, m) for i, m in enumerate(('go', 'yellow', 'red'))]; [k.box(x - .03, y - .03, 0, x + .03, y + .03, 1.10, 'yellow', .005) for x, y in ((3.66, -1.20), (3.66, 1.10))]


def m12(k):
    """Turret punch press: bridge frame, turret pair with its tools, brush table with a punched sheet in the clamps, control desk."""
    k.box(-.70, .30, .06, .70, 1.62, 2.10, 'blue', .016); k.box(-.52, -.80, 1.36, .52, .32, 2.10, 'blue', .016); k.box(-.52, -.80, .06, .52, .32, .62, 'blue', .016); f = k.on('front', 0, -.80, 0); f.text('TURRET 30 T', 0, 1.86, .13, 'white', .001); f.box(-.50, 1.44, 0, .50, 1.50, .003, 'yellow', 0); f.door(-.40, .12, .40, .56, 'blue'); f.warn(.40, 1.66, .11); r = k.on('right', .70, 0, 0); r.door(.44, .50, .92, 1.90, 'blue'); r.vent(1.02, 1.30, 1.50, 1.80, 9); l = k.on('left', -.70, 0, 0); l.vent(-1.50, 1.30, -1.02, 1.80, 9)
    # turret: lower and upper disc
    k.cyl((0, -.30, .62), (0, -.30, .80), .46, 'cast', n=72, bevel=.008); [k.cyl((.38 * math.cos(a), -.30 + .38 * math.sin(a), .80), (.38 * math.cos(a), -.30 + .38 * math.sin(a), .805), .045, 'bright', n=24, bevel=0) for a in [math.tau * i / 16 for i in range(16)]]
    # tables with brushes, legs
    for a, b in ((-1.86, -.56), (.56, 1.86)):
        k.box(a, -1.10, .74, b, .22, .82, 'light', .006); t = k.on('top', 0, 0, .82); t.dots(a + .06, -1.04, b - .04, .18, .075, .016, 'dark', .001); [k.leg(x, y, .74, 'grey', .03) for x in (a + .08, b - .08) for y in (-1.0, .12)]
    k.box(-.56, -1.40, .74, .56, -.82, .82, 'light', .006); k.on('top', 0, 0, .82).dots(-.50, -1.34, .52, -.86, .075, .016, 'dark', .001); [k.leg(x, -1.32, .74, 'grey', .03) for x in (-.48, .48)]
    # control desk, hydraulic pack, finished sheets, slug bin
    k.box(1.30, -1.72, .0, 1.76, -1.40, .92, 'light', .012); k.on('top', 1.53, -1.56, .92, tilt=14).box(-.23, -.15, 0, .23, .15, .05, 'dark', .008); c = k.on('top', 1.53, -1.56, .97, tilt=14); [c.box(-.19 + .05 * i, -.11 + .05 * j, 0, -.155 + .05 * i, -.075 + .05 * j, .008, 'light' if (i + j) % 4 else 'go', .002) for i in range(6) for j in range(3)]; c.stop(.17, .08, .024); k.box(1.51, -1.44, .94, 1.55, -1.40, 1.16, 'dark', .003); k.monitor(1.53, -1.44, 1.28, .46, .30)
    k.box(.94, .72, .04, 1.62, 1.46, .62, 'grey', .012); k.motor((1.06, 1.10, .80), (1, 0, 0), .14, .50, 'blue'); k.box(1.02, .80, .62, 1.30, .96, .82, 'cast', .006); k.tube([(1.16, .88, .82), (1.10, .80, 1.6), (.90, .70, 2.0), (.68, .70, 1.96)], .022, 'rubber')
    pallet(k, -1.80, .62, 1.0, .80); [k.box(-1.76 + .004 * (i % 3), .66, .144 + .005 * i, -.84, 1.38, .148 + .005 * i, 'steel', 0) for i in range(22)]; s = k.on('top', 0, 0, .2545); [s.cyl((-1.64 + .12 * i, .76 + .13 * j, 0), (-1.64 + .12 * i, .76 + .13 * j, .001), .035, 'black', n=20, bevel=0) for i in range(7) for j in range(5)]
    k.box(-.30, -.98, .02, .30, -.84, .05, 'dark', .003); tote(k, -.28, -1.22, .56, .36, .24, 'grey'); [k.cyl((x, y, .20), (x, y, .206), .03, 'bright', n=18, bevel=0) for x, y in [(-.2 + .07 * i, -1.14 + .06 * (i * 3 % 4)) for i in range(7)]]


def m23(k):
    """CNC lathe: slanted cabin with a window on the chuck and turret, control panel, bar feeder and chip conveyor."""
    k.box(-1.02, -.52, .04, 1.02, .66, .14, 'dark', .008); k.box(-1.0, -.50, .14, 1.0, .64, .80, 'light', .012); k.box(-1.0, .24, .80, 1.0, .64, 1.74, 'light', .006); k.box(-.70, -.20, 1.62, .62, .24, 1.74, 'light', .004)
    side = [(-.50, .80), (.24, .80), (.24, 1.74), (-.20, 1.74), (-.50, 1.28)]; k.on('right', -1.0, 0, 0).slab(side, 0, .30, 'light', .010); k.on('right', .62, 0, 0).slab(side, 0, .38, 'light', .010)
    # sloping front: a fixed frame round the window
    s = Kit(k.material, k.m @ Matrix.Translation((0, -.50, 1.28)) @ Matrix.Rotation(math.radians(57), 4, 'X'), k.made); s.box(-.70, .40, -.05, .62, .56, .0, 'light', .006); f = k.on('front', 0, -.50, 0); f.box(-.70, .80, -.05, .62, .92, 0, 'blue', .006); f.box(-.70, .92, -.05, -.58, 1.28, 0, 'blue', .006); f.box(.50, .92, -.05, .62, 1.28, 0, 'blue', .006); s.box(-.70, 0, -.05, -.58, .42, 0, 'blue', .006); s.box(.50, 0, -.05, .62, .42, 0, 'blue', .006); f.box(-.70, 1.255, -.02, .62, 1.295, .014, 'blue', .008); f.box(.43, 1.0, .0, .47, 1.22, .05, 'steel', .005)
    f.text('TL 250', -.80, .62, .12, 'blue', .001); f.vent(-.20, .28, .40, .56, 8); f.box(-.98, .20, 0, .98, .23, .003, 'blue', 0); f.plate(.62, .44, .28, .14, 'CNC LATHE')
    # inside: spindle nose, bed, light
    k.box(-.70, .20, .80, .62, .24, 1.62, 'light', 0); k.box(-.70, -.45, .80, .62, .20, .83, 'steel', 0); k.on('right', -.30, 0, 0).slab([(-.30, .83), (.20, .83), (.20, 1.20)], 0, .92, 'cast', .006); k.box(-.66, .17, 1.56, .58, .20, 1.60, 'glow', 0); k.cyl((-.70, -.06, 1.16), (-.56, -.06, 1.16), .17, 'cast', n=56)
    # panel, stack light, bar feeder, conveyor and bin
    p = k.on('front', .81, -.50, 0); p.box(-.17, .86, 0, .17, 1.50, .05, 'dark', .010); p = p.shift(0, 0, .05); p.box(-.14, 1.26, 0, .14, 1.46, .002, 'screen', 0); [p.box(-.12, 1.43 - .026 * i, .002, -.02 + .03 * (i * 5 % 4), 1.44 - .026 * i, .003, 'go' if i == 3 else 'shine', 0) for i in range(6)]; [p.box(-.14 + .036 * i, 1.10 + .036 * j, 0, -.112 + .036 * i, 1.128 + .036 * j, .006, 'light' if (i * j) % 3 else 'yellow', .002) for i in range(8) for j in range(4)]; p.stop(-.09, .97, .024); p.cyl((.02, .97, 0), (.02, .97, .02), .026, 'bright'); p.button(.09, .99, 'go', .013); p.button(.09, .94, 'red', .013)
    k.cyl((.86, .44, 1.74), (.86, .44, 1.82), .02, 'dark'); [k.cyl((.86, .44, 1.82 + .07 * i), (.86, .44, 1.885 + .07 * i), .035, m) for i, m in enumerate(('go', 'yellow', 'red'))]
    k.box(-1.90, -.24, 1.02, -1.04, .12, 1.28, 'blue', .012); [k.box(x - .05, -.12, .04, x + .05, .0, 1.02, 'blue', .008) for x in (-1.74, -1.20)]; [k.box(x - .12, -.22, 0, x + .12, .10, .04, 'dark', .005) for x in (-1.74, -1.20)]; k.on('front', -1.47, -.24, 0).box(-.36, 1.06, 0, .36, 1.12, .004, 'yellow', 0); k.on('left', -1.90, .06, 1.15).cyl((0, 0, 0), (0, 0, .03), .05, 'dark'); [k.cyl((-1.92, -.18 + .05 * i, 1.30), (-1.06, -.18 + .05 * i, 1.30), .018, 'bright', n=24) for i in range(5)]
    c = k.on('front', 0, .30, 0); c.slab([(1.0, .16), (1.22, .16), (1.52, .78), (1.70, .78), (1.70, .92), (1.46, .92), (1.16, .34), (1.0, .34)], -.14, .14, 'grey', .008); tote(k, 1.44, .02, .40, .50, .46, 'green'); k.swarf(1.48, .08, 1.80, .48, .42, 110, 9); k.box(1.46, .04, .10, 1.82, .50, .41, 'dark', 0)


def m25(k):
    """Radial drill: base plate, column, arm with the drill head, box table with a flange clamped on it."""
    k.box(-.78, -.86, .0, .72, .84, .16, 'green', .020); [k.box(-.70, y, .150, .64, y + .035, .1615, 'black', 0) for y in (-.74, -.50, -.26, -.02)]; k.cyl((-.30, .48, .16), (-.30, .48, .34), .26, 'green', n=64, bevel=.02); k.cyl((-.30, .48, .34), (-.30, .48, 2.30), .15, 'bright', n=64); k.cyl((-.30, .48, 2.30), (-.30, .48, 2.36), .17, 'green', n=64); [k.on('top', -.30 + .22 * math.cos(a), .48 + .22 * math.sin(a), .34).bolt(0, 0, .014) for a in [math.tau * i / 8 for i in range(8)]]; k.cyl((-.08, .52, .30), (-.08, .52, 2.28), .022, 'bright')
    # box table with T slots and the flange
    k.box(-.40, -.78, .16, .22, -.22, .70, 'cast', .010); f = k.on('front', -.09, -.78, 0); [f.box(-.29, z, 0, .29, z + .02, .001, 'black', 0) for z in (.30, .46, .62)]; [k.box(x, -.785, .69, x + .022, -.215, .7015, 'black', 0) for x in (-.30, -.10, .10)]; k.on('right', .22, -.50, 0).box(-.26, .44, 0, .26, .46, .001, 'black', 0)
    k.cyl((-.09, -.50, .70), (-.09, -.50, .76), .21, 'steel', n=64, bevel=.004); k.cyl((-.09, -.50, .76), (-.09, -.50, .82), .11, 'steel', n=56); k.cyl((-.09, -.50, .82), (-.09, -.50, .8205), .07, 'black', n=40, bevel=0); [k.cyl((-.09 + .165 * math.cos(a), -.50 + .165 * math.sin(a), .76), (-.09 + .165 * math.cos(a), -.50 + .165 * math.sin(a), .7605), .018, 'black', n=20, bevel=0) for a in [math.tau * i / 8 + .39 for i in range(5)]]
    for x in (-.36, .17): k.box(x - .03, -.53, .70, x + .03, -.47, .79, 'dark', .004); k.box(min(x, x + (.12 if x < 0 else -.12)), -.52, .79, max(x, x + (.12 if x < 0 else -.12)), -.48, .81, 'orange', .003); k.on('top', x + (.04 if x < 0 else -.04), -.50, .81).bolt(0, 0, .013)
    # tool stand, coolant, electrics
    k.box(.42, -.80, .16, .70, -.46, .84, 'blue', .008); k.on('front', .56, -.80, 0).door(-.11, .20, .11, .78, 'blue'); k.box(.41, -.81, .84, .71, -.45, .855, 'rubber', .004); [k.cyl((.47 + .05 * i, -.70, .855), (.47 + .05 * i, -.70, .98 + .03 * i), .008 + .003 * i, 'bright', n=16) for i in range(5)]; [k.cyl((.47 + .05 * i, -.55, .855), (.47 + .05 * i, -.55, .92), .014, 'steel', r2=.020, n=20) for i in range(4)]
    k.box(-.70, .50, .16, -.50, .80, .96, 'light', .010); k.on('left', -.70, .65, 0).door(-.13, .20, .13, .92, 'light'); k.box(-.76, -.10, .16, -.52, .24, .42, 'grey', .010); k.tube([(-.64, .06, .42), (-.62, .0, .60), (-.40, -.20, .64)], .014, 'rubber'); k.swarf(-.38, -.76, .20, -.24, .702, 60, 14)


def m32(k):
    """Robot weld cell: fenced cell with a six-axis robot, tilting table with a frame on it, controller, power source and light barrier."""
    k.box(-1.86, -1.60, 0, 1.86, 1.70, .02, 'dark', .004); [k.box(*a, 'yellow', 0) for a in ((-1.82, -1.56, .02, 1.82, -1.50, .0215), (-1.82, -1.56, .02, -1.76, 1.66, .0215), (1.76, -1.56, .02, 1.82, 1.66, .0215))]
    def fence(at, n, posts):
        w = .90
        for i in posts: at.box(i * w - .03, .02, -.03, i * w + .03, 1.92, .03, 'yellow', .004)
        for i in range(n): a = i * w + .05; b = a + w - .10; [at.box(a, z, -.012, b, z + .025, .012, 'yellow', .002) for z in (.16, 1.86)]; [at.box(a, .18 + .11 * j, -.003, b, .186 + .11 * j, .003, 'black', 0) for j in range(1, 16)]; [at.box(a + (b - a) * j / 9, .18, -.003, a + (b - a) * j / 9 + .006, 1.88, .003, 'black', 0) for j in range(10)]
    fence(k.on('front', -1.80, 1.64, 0), 4, range(5)); fence(k.on('right', -1.80, .74, 0), 1, (0,)); fence(k.on('left', 1.80, 1.64, 0), 1, (1,))   # they share the corner posts
    # robot foot, wire drum, controller, power source
    k.cyl((-.10, .74, .02), (-.10, .74, .30), .26, 'orange', n=56, bevel=.014); k.box(-.42, .42, .02, .22, 1.06, .05, 'steel', .004); [k.on('top', x, y, .05).bolt(0, 0, .015) for x in (-.36, .16) for y in (.48, 1.0)]
    k.box(.86, .92, .02, 1.56, 1.46, 1.10, 'light', .014); q = k.on('front', 1.21, .92, 0); q.door(-.30, .14, .30, .98, 'light'); q.warn(-.14, .80, .09); k.box(.90, 1.0, 1.10, 1.50, 1.40, 1.50, 'red', .012); q = k.on('front', 1.20, 1.0, 0); q.box(-.24, 1.28, 0, .24, 1.46, .006, 'dark', .003); q.text('CMT 320', -.05, 1.37, .07, 'go', .008); k.cyl((-1.36, 1.22, .02), (-1.36, 1.22, .74), .26, 'blue', n=56, bevel=.01); k.spin([(.26, 0), (.20, .12), (.03, .20), (0, .20)], (-1.36, 1.22, .74), (0, 0, 1), 'film', 48); k.tube([(-1.36, 1.22, .94), (-1.20, 1.10, 1.7), (-.70, .90, 1.9), (-.30, .78, 1.62)], .016, 'black')
    # tilting table: two posts, cradle, frame clamped on it
    for x in (-1.02, 1.02): k.box(x - .14, -.80, .02, x + .14, -.40, .72, 'blue', .014); k.on('right' if x < 0 else 'left', x + (.14 if x < 0 else -.14), -.60, .80).cyl((0, 0, -.06), (0, 0, .05), .14, 'cast', n=48); k.box(x - .13, -.76, .70, x + .13, -.44, .98, 'blue', .014)
    k.box(-.86, -.92, .76, .86, -.28, .82, 'cast', .006); k.on('top', 0, 0, .82).dots(-.80, -.86, .82, -.32, .09, .011)
    for a in ((-.58, -.80, .82, .58, -.74, .88), (-.58, -.46, .82, .58, -.40, .88), (-.58, -.74, .82, -.52, -.46, .88), (.52, -.74, .82, .58, -.46, .88), (-.20, -.74, .82, -.14, -.46, .88), (.14, -.74, .82, .20, -.46, .88)): k.box(*a, 'steel', .004)
    for x in (-.70, .70): [(k.box(x - .04, y - .03, .82, x + .04, y + .03, .90, 'red', .005), k.cyl((x, y, .90), (x + (.10 if x < 0 else -.10), y, .97), .012, 'bright')) for y in (-.77, -.43)]
    # light barrier, start box, fume hood
    for x in (-1.80, 1.80): k.box(x - .05, -1.60, .02, x + .05, -1.50, 1.70, 'yellow', .008); k.on('front', x, -1.60, 0).box(-.018, .40, 0, .018, 1.60, .001, 'black', 0)
    k.box(1.30, -1.50, .02, 1.42, -1.38, .96, 'grey', .006); c = k.on('top', 1.36, -1.46, .98, tilt=20); c.box(-.16, -.09, -.04, .16, .09, .03, 'yellow', .012); c.on('top', 0, 0, .03).button(-.09, 0, 'go', .024); c.on('top', 0, 0, .03).stop(.07, 0, .026); k.cyl((1.80, 1.50, 1.92), (1.80, 1.50, 1.98), .02, 'dark'); [k.cyl((1.80, 1.50, 1.98 + .07 * i), (1.80, 1.50, 2.045 + .07 * i), .036, m) for i, m in enumerate(('go', 'yellow', 'red'))]


def m42(k):
    """Parts washer: steel cabinet with a window door, basket on the loading table, tank, pump, exhaust and control."""
    k.box(-.62, -.30, .06, .46, .62, 1.72, 'steel', .014); [k.foot(x, y, .06) for x in (-.55, .39) for y in (-.22, .54)]; f = k.on('front', -.08, -.30, 0); f.box(-.47, .74, 0, .47, 1.56, .04, 'light', .012); f.box(-.33, .92, .040, .33, 1.42, .046, 'rubber', .008); f.box(-.31, .94, .046, .31, 1.40, .047, 'dark', 0); [f.cyl((-.46, z, .02), (-.46, z + .10, .02), .022, 'steel', n=20) for z in (.86, 1.34)]; f.box(.37, 1.02, .040, .42, 1.30, .09, 'black', .008)
    f.door(-.46, .14, .0, .68, 'light'); f.door(.04, .14, .46, .68, 'light'); f.box(-.50, 1.60, 0, .50, 1.70, .004, 'blue', 0); f.text('PARTS WASHER', 0, 1.65, .066, 'white', .005)
    r = k.on('right', .46, 0, 0); r.vent(.10, .24, .50, .56, 8); r.dial(-.10, 1.30, .06); r.dial(.08, 1.30, .06); r.plate(-.18, 1.0, .32, .14, 'ALKALI 60 C'); r.tube([(.40, .70, .04), (.40, 1.20, .06), (.30, 1.50, .04)], .024, 'copper'); l = k.on('left', -.62, 0, 0); l.vent(-.50, .30, -.10, .60, 8)
    k.box(.50, .10, .06, .80, .60, .70, 'blue', .012); k.motor((.65, .34, .70), (0, 0, 1), .10, .32, 'grey'); k.tube([(.65, .10, .40), (.65, -.06, .40), (.56, -.10, .50), (.46, -.02, .56)], .034, 'copper'); k.cyl((-.10, .30, 1.72), (-.10, .30, 2.16), .09, 'light', n=40); k.spin([(.0, .10), (.15, .04), (.15, 0), (.09, 0)], (-.10, .30, 2.20), (0, 0, 1), 'light', 40)
    # loading table with basket and cleaned parts
    for x in (-.50, .34):
        for y in (-.90, -.40): k.leg(x, y, .74, 'grey', .018)
    k.box(-.54, -.94, .74, -.48, -.36, .78, 'light', .003); k.box(.32, -.94, .74, .38, -.36, .78, 'light', .003); [k.cyl((-.48, -.88 + .10 * i, .765), (.32, -.88 + .10 * i, .765), .022, 'bright', n=24) for i in range(6)]
    c = (-.40, -.86, .24, -.40); k.box(c[0], c[1], .79, c[2], c[3], .796, 'steel', .001)
    for z in (.80, .86, .92, .98): k.tube([(c[0], c[1], z), (c[2], c[1], z), (c[2], c[3], z), (c[0], c[3], z), (c[0], c[1], z)], .0045, 'bright', False)
    [k.cyl((x, y, .79), (x, y, .985), .004, 'bright', n=8, bevel=0) for x in [c[0] + .064 * i for i in range(11)] for y in (c[1], c[3])]; [k.cyl((x, y, .79), (x, y, .985), .004, 'bright', n=8, bevel=0) for x in (c[0], c[2]) for y in [c[1] + .0575 * i for i in range(9)]]
    for i in range(6): x, y = -.29 + .20 * (i % 3), -.75 + .22 * (i // 3); k.cyl((x, y, .80), (x, y, .90), .075, 'cast', n=36); k.cyl((x, y, .90), (x, y, .94), .045, 'bright', n=30)
    k.box(.52, -.52, .0, .74, -.32, .02, 'dark', .003); k.box(.60, -.44, .02, .66, -.38, 1.14, 'grey', .004); k.box(.50, -.50, 1.14, .76, -.40, 1.48, 'dark', .010); q = k.on('front', .63, -.50, 0); q.box(-.10, 1.32, 0, .10, 1.45, .002, 'screen', 0); q.button(-.06, 1.22, 'go', .013); q.button(-.01, 1.22, 'red', .013); q.stop(.06, 1.22, .018)


def m46(k):
    """Cure oven: insulated chamber, one door open on the glowing inside, coated parts on a trolley, burner and stack."""
    k.box(-1.70, -.70, .0, 1.50, 1.60, .10, 'dark', .008); k.box(-1.70, 1.44, .10, 1.50, 1.60, 2.24, 'light', .006); k.box(-1.70, -.70, .10, -1.54, 1.44, 2.24, 'light', .006); k.box(1.34, -.70, .10, 1.50, 1.44, 2.24, 'light', .006); k.box(-1.70, -.70, 2.24, 1.50, 1.60, 2.42, 'light', .010); [k.box(x, -.712, .10, x + .012, -.70, 2.40, 'dark', 0) for x in (-1.62, 1.41)]
    k.box(-1.54, 1.40, .10, 1.34, 1.44, 2.24, 'steel', 0); k.box(-1.54, -.66, .10, -1.52, 1.44, 2.24, 'steel', 0); [k.box(-1.40 + .56 * i, 1.37, .40, -1.10 + .56 * i, 1.40, 2.0, 'copper', .003) for i in range(5)]; f = k.on('front', 0, -.70, 0); f.box(-1.70, 2.26, 0, 1.50, 2.42, .012, 'orange', .006); f.text('CURE OVEN', -.10, 2.34, .12, 'white', .0135)
    # right door; the left one moves (w46)
    f.box(-.09, .14, 0, 1.44, 2.22, .10, 'light', .012); f.box(.06, .30, .10, 1.28, 2.06, .108, 'steel', .006); [f.cyl((1.47, z, .06), (1.47, z + .16, .06), .035, 'dark', n=20) for z in (.40, 1.10, 1.80)]; f.box(-.02, .96, .10, .03, 1.44, .17, 'black', .010); f.warn(.66, 1.60, .20); f.text('200 C', .66, 1.36, .13, 'red', .109); f.box(.48, .70, .108, .84, .90, .112, 'dark', .003)
    # burner, fan, stack and control cabinet on the right side
    k.box(1.50, .30, .30, 2.02, 1.20, 1.40, 'orange', .014); r = k.on('right', 2.02, 0, 0); r.vent(.42, .44, 1.08, .92, 10); r.plate(.52, 1.08, .40, .16, 'BURNER 90 kW'); k.motor((1.76, .74, 1.40), (0, 0, 1), .15, .30, 'grey'); [k.box(x, y, 0, x + .06, y + .06, .30, 'dark', .004) for x in (1.54, 1.92) for y in (.34, 1.10)]; k.tube([(1.50, -.10, .16), (1.70, -.10, .16), (1.76, .10, .30), (1.76, .30, .56)], .030, 'yellow'); k.cyl((.60, .80, 2.42), (.60, .80, 3.0), .14, 'steel', n=48); k.spin([(0, .14), (.24, .05), (.24, 0), (.14, 0)], (.60, .80, 3.04), (0, 0, 1), 'steel', 44); k.box(-.40, .50, 2.42, .16, 1.10, 2.72, 'light', .012); k.motor((-.12, .80, 2.72), (0, 0, 1), .13, .24, 'blue')
    k.box(1.62, -.66, .0, 2.10, -.30, 1.66, 'light', .012); q = k.on('front', 1.86, -.66, 0); q.door(-.21, .10, .21, 1.02, 'light'); q.box(-.17, 1.26, 0, .17, 1.56, .004, 'dark', .003); q.stop(.13, 1.14, .024); q.button(-.13, 1.14, 'go', .015); q.button(-.06, 1.14, 'red', .015)
    # rail out of the oven for the trolley
    k.box(-1.36, -1.62, 0, -1.30, 1.36, .115, 'steel', .003); k.box(-.40, -1.62, 0, -.34, 1.36, .115, 'steel', .003)


def m31(k):
    """TIG weld booth: small stainless table with a turntable, inverter with cooler, two gas bottles, stool and a screen at the back."""
    for x in (-1.50, 0, 1.50): k.box(x - .025, 1.32, 0, x + .025, 1.37, 2.02, 'light', .004); k.box(x - .10, 1.24, 0, x + .10, 1.45, .012, 'grey', .003)
    k.box(-1.52, 1.325, 1.98, 1.52, 1.365, 2.02, 'light', .004); c = k.on('front', -1.48, 1.33, 0); [(c.box(i * .296, .14, -.002 + i % 2 * .014, i * .296 + .32, 1.95, .002 + i % 2 * .014, 'green', .001), c.box(i * .296 + .10, .14, .002 + i % 2 * .014, i * .296 + .125, 1.95, .012 + i % 2 * .014, 'green', .004)) for i in range(10)]
    # table, turntable, purge line, filler rods, rack
    k.box(-.62, -.36, .80, .62, .40, .84, 'steel', .005); [k.leg(x, y, .80, 'light', .024) for x in (-.55, .55) for y in (-.29, .33)]; k.box(-.56, -.30, .30, .56, .34, .316, 'steel', .003); k.box(-.62, .36, .84, .62, .40, 1.02, 'steel', .003); k.cyl((0, -.05, .84), (0, -.05, .90), .06, 'cast'); k.cyl((0, -.05, .90), (0, -.05, .92), .16, 'cast', n=56); [k.box(.10 * math.cos(a) - .012, -.05 + .10 * math.sin(a) - .012, .92, .10 * math.cos(a) + .012, -.05 + .10 * math.sin(a) + .012, .95, 'dark', .002) for a in (0, 2.09, 4.19)]
    k.tube([(.40, .30, .34), (.50, .38, .7), (.40, .30, .90), (.18, .10, .90), (.05, .02, .905)], .006, 'coolant'); [k.cyl((-.52 + .014 * i, -.26, .846), (-.40 + .014 * i, .18, .846), .0024, 'bright', n=8, bevel=0) for i in range(9)]; k.box(-.60, .22, .84, -.44, .34, .92, 'blue', .004); [k.cyl((-.57 + .03 * i, .28, .92), (-.57 + .03 * i, .28, 1.0), .006, ('red', 'yellow', 'white', 'green')[i], n=12) for i in range(4)]
    for i in range(3): x = .26 + .14 * i; k.cyl((x, .20, .84), (x, .20, .96), .055, 'steel', n=40); k.cyl((x, .20, .955), (x, .20, .961), .048, 'black', n=36, bevel=0); k.tube([(x + .056 * math.cos(a * .5236), .20 + .056 * math.sin(a * .5236), .90) for a in range(13)], .003, 'copper')
    [k.box(-.48 + .32 * i, -.24, .316, -.22 + .32 * i, .24, .46 + .03 * (i % 2), ('grey', 'card', 'blue')[i], .005) for i in range(3)]
    # inverter on its cart, cooler, bottles, pedal, stool
    k.box(.92, -.34, .10, 1.32, .62, .14, 'dark', .005); [k.cyl((x, y, .06), (x + .03, y, .06), .06, 'rubber') for x in (.90, 1.31) for y in (-.24, .52)]; k.box(.95, -.32, .14, 1.29, .22, .46, 'blue', .012); k.box(.95, -.32, .48, 1.29, .22, .92, 'yellow', .014); f = k.on('front', 1.12, -.32, 0); f.box(-.15, .66, 0, .15, .89, .006, 'dark', .003); f.box(-.12, .78, .006, .02, .86, .008, 'screen', 0); f.text('82 A', -.05, .82, .040, 'go', .009); f.cyl((.08, .82, .006), (.08, .82, .026), .026, 'black'); f.text('TIG 230', 0, .60, .05, 'dark', .001); [f.cyl((x, .53, 0), (x, .53, .03), .024, 'black') for x in (-.09, .09)]; f.vent(-.12, .20, .12, .40, 7); [k.on('right', 1.29, 0, 0).vent(-.24, .56, .14, .82, 9), k.on('left', .95, 0, 0).vent(-.14, .56, .24, .82, 9)]
    for x, m in ((1.02, 'grey'), (1.22, 'coolant')): k.cyl((x, .46, .14), (x, .46, 1.34), .095, m, n=52, bevel=.02); k.spin([(.095, 0), (.08, .06), (.035, .10), (.028, .13), (0, .13)], (x, .46, 1.33), (0, 0, 1), 'green' if m == 'grey' else 'white'); k.cyl((x, .46, 1.46), (x, .46, 1.54), .020, 'brass'); k.on('front', x, .43, 1.52).dial(-.045, .02, .030)
    k.box(.90, .35, .96, 1.34, .37, 1.0, 'steel', .003); k.box(.16, -.86, 0, .40, -.60, .03, 'dark', .006); k.on('top', .28, -.73, .03, tilt=12).box(-.09, -.10, 0, .09, .10, .035, 'black', .008); k.tube([(.40, -.70, .02), (.70, -.62, .02), (1.0, -.34, .20)], .010, 'rubber')
    k.cyl((-.10, -.80, .03), (-.10, -.80, .50), .025, 'bright'); k.cyl((-.10, -.80, .50), (-.10, -.80, .57), .17, 'black', n=48, bevel=.02); [k.on('top', -.10, -.80, .03, turn=a).box(.02, -.02, 0, .24, .02, .03, 'dark', .005) for a in (0, 72, 144, 216, 288)]
    # small extraction unit with its arm, tool cabinet with helmet on it
    k.box(-1.40, .74, .06, -.92, 1.22, .92, 'light', .014); q = k.on('front', -1.16, .74, 0); q.door(-.20, .12, .20, .66, 'light'); q.button(-.12, .80, 'go'); q.vent(-.02, .74, .18, .88, 4); k.tube([(-1.16, .98, .92), (-1.16, .98, 1.60), (-.90, .70, 1.90), (-.50, .36, 1.62), (-.26, .16, 1.30)], .055, 'dark'); k.spin([(.055, .10), (.14, 0), (.148, 0), (.060, .105)], (-.25, .14, 1.20), (.15, .15, 1), 'dark')
    k.box(-1.42, -.40, .06, -.94, .44, .84, 'red', .010); r = k.on('left', -1.42, 0, 0); f = k.on('front', -1.18, -.40, 0); [(f.box(-.21, .10 + .145 * i, 0, .21, .235 + .145 * i, .012, 'red', .004), f.box(-.16, .20 + .145 * i, .012, .16, .218 + .145 * i, .024, 'bright', .003)) for i in range(5)]; k.box(-1.43, -.41, .84, -.93, .45, .86, 'rubber', .004); k.spin([(0, .15), (.07, .14), (.11, .08), (.115, 0), (.105, -.08)], (-1.18, -.12, .95), (0, 0, 1), 'black', 40); k.on('front', -1.18, -.235, .97).box(-.055, -.03, 0, .055, .025, .012, 'shine', .003)


def m52(k):
    """Torque-tool station: fixture with a pump housing, spindle on a reaction arm, controller with the readings, bolt feeder."""
    bench(k, 1.70, .78, .84, 'grey', 'light', .05); k.box(-.74, -.28, .25, .74, .30, .268, 'light', .003); k.drawers(-.78, -.34, -.34, .28, .28, .78, 3, 'orange'); [k.shift(0, 0, .268).bin(-.24 + .32 * i, -.24, .29, .40, .22, ('blue', 'grey', 'blue')[i], ('steel', 'cast', 'bright')[i], i) for i in range(3)]
    for x in (-.80, .80): k.box(x - .02, .31, .84, x + .02, .35, 1.94, 'grey', .004)
    k.box(-.82, .31, 1.90, .82, .35, 1.94, 'grey', .004); k.box(-.78, .325, 1.20, .78, .34, 1.80, 'light', .003); p = k.on('front', 0, .325, 0); p.dots(-.75, 1.23, .76, 1.78, .03, .005); k.lamp(-.62, .62, .02, 1.84, .31)
    p.box(-.74, 1.34, 0, -.30, 1.76, .10, 'dark', .012); q = p.shift(0, 0, .10); q.box(-.71, 1.50, 0, -.33, 1.73, .002, 'screen', 0); [q.button(-.68 + .07 * i, 1.41, m, .013) for i, m in enumerate(('go', 'yellow', 'red'))]; q.plate(-.46, 1.37, .13, .08, 'NM', 1); p.box(.16, 1.32, 0, .70, 1.74, .002, 'white', 0); p.text('CROSS PATTERN', .43, 1.69, .040, 'dark', .003); [(p.spin([(.040, 0), (.046, 0), (.046, .002), (.040, .002)], (.43 + .13 * a, 1.50 + .11 * b, .002), (0, 0, 1), 'blue', 30), p.text(str(n), .43 + .13 * a, 1.50 + .11 * b, .045, 'dark', .004)) for a, b, n in ((-1, 1, 1), (1, -1, 2), (1, 1, 3), (-1, -1, 4))]
    # fixture and housing with its studs
    k.box(-.26, -.32, .84, .26, .10, .87, 'cast', .005); [k.on('top', x, y, .87).bolt(0, 0, .012) for x in (-.22, .22) for y in (-.28, .06)]; k.box(-.17, -.26, .87, .17, .04, .98, 'cast', .014); k.cyl((0, -.11, .98), (0, -.11, 1.02), .10, 'steel', n=48); k.cyl((.17, -.11, .93), (.24, -.11, .93), .045, 'cast'); k.cyl((.24, -.11, .93), (.255, -.11, .93), .065, 'steel', n=36)
    # arm on its column, bolt feeder, calibration block
    k.cyl((-.42, .16, .84), (-.42, .16, .90), .08, 'cast'); k.cyl((-.42, .16, .90), (-.42, .16, 1.50), .035, 'bright'); k.cyl((.56, -.02, .84), (.56, -.02, .92), .12, 'light', n=48); k.spin([(.0, .01), (.13, .01), (.14, .08), (.147, .08), (.137, 0), (0, 0)], (.56, -.02, .92), (0, 0, 1), 'steel', 48); g = random.Random(4); [k.cyl(p0, p0 + Vector((g.uniform(-.03, .03), g.uniform(-.03, .03), .008)), .006, 'bright', n=6) for p0 in [Vector((.56 + g.uniform(-.09, .09), -.02 + g.uniform(-.09, .09), .945)) for _ in range(34)]]
    k.box(.36, -.33, .84, .60, -.22, .90, 'blue', .006); k.on('front', .48, -.33, .87).text('CAL 24', 0, 0, .030, 'white', .001); k.box(-.70, -.32, .84, -.40, -.12, .843, 'mat', .001); [k.cyl((-.68 + .06 * i, -.26, .855), (-.68 + .06 * i, -.18, .855), .014, 'bright', n=6) for i in range(5)]


def m53(k):
    """Press-fit station: C-frame servo press over a bearing housing, guard, force curve on the screen, bearing magazine."""
    k.box(-.62, -.36, .06, .62, .46, .78, 'grey', .012); [k.foot(x, y, .06) for x in (-.54, .54) for y in (-.28, .38)]; k.box(-.66, -.42, .78, .66, .48, .84, 'cast', .006); f = k.on('front', 0, -.36, 0); f.door(-.56, .14, -.04, .72, 'grey'); f.door(.04, .14, .56, .72, 'grey'); [k.box(-.661, y, .832, .661, y + .016, .8415, 'black', 0) for y in (-.32, .10)]
    side = [(.44, .84), (.44, 1.96), (-.34, 1.96), (-.34, 1.56), (.06, 1.50), (.12, 1.44), (.12, .84)]; k.on('right', -.15, 0, 0).slab(side, 0, .30, 'blue', .012); f = k.on('front', 0, -.34, 0); f.plate(-.10, 1.80, .20, .10, 'SERVO 30 kN'); f.warn(0, 1.68, .08); k.box(-.09, -.28, 1.96, .09, -.06, 2.22, 'dark', .010); k.motor((0, -.17, 2.22), (0, 0, 1), .07, .20, 'grey')
    k.box(-.16, -.32, .84, .16, -.02, .88, 'steel', .005); k.cyl((0, -.17, .88), (0, -.17, 1.0), .11, 'cast', n=56, bevel=.006); k.cyl((0, -.17, 1.0), (0, -.17, 1.0006), .070, 'black', n=48, bevel=0); [k.cyl((.09 * math.cos(a), -.17 + .09 * math.sin(a), 1.0), (.09 * math.cos(a), -.17 + .09 * math.sin(a), 1.0008), .009, 'black', n=14, bevel=0) for a in [math.tau * i / 6 for i in range(6)]]
    # guard posts, two-hand control, bearing magazine, finished housings, screen
    for x in (-.30, .30): k.box(x - .02, -.42, .84, x + .02, -.38, 1.48, 'yellow', .005); k.on('front', x, -.42, 0).box(-.009, .88, 0, .009, 1.46, .001, 'black', 0)
    c = k.on('front', 0, -.42, .81); [k.box(x - .06, -.52, .76, x + .06, -.42, .83, 'yellow', .010) for x in (-.50, .50)]; [k.on('top', x, -.47, .83).cyl((0, 0, 0), (0, 0, .018), .034, 'go', n=32, bevel=.006) for x in (-.50, .50)]; k.on('front', 0, -.42, .81).stop(0, 0, .017)
    [k.cyl((-.46 + dx, dy, .84), (-.46 + dx, dy, 1.26), .006, 'bright', n=12) for dx, dy in ((-.075, .16), (.075, .16), (0, .085), (0, .235))]; [k.spin([(.028, 0), (.066, 0), (.066, .026), (.028, .026), (.028, 0)], (-.46, .16, .842 + .030 * i), (0, 0, 1), 'bright', 44) for i in range(11)]; [k.cyl((-.46, .16, .842 + .030 * i + .0262), (-.46, .16, .842 + .030 * i + .0268), .052, 'dark', n=36, bevel=0) for i in (10,)]
    for i in range(4): x, y = .40 + .16 * (i % 2), -.10 + .24 * (i // 2); k.cyl((x, y, .84), (x, y, .95), .068, 'cast', n=44, bevel=.005); k.spin([(.018, 0), (.044, 0), (.044, .004), (.018, .004)], (x, y, .95), (0, 0, 1), 'bright', 36)
    k.box(.24, .34, 1.30, .66, .40, 1.36, 'grey', .004); k.box(.34, .20, 1.24, .74, .30, 1.56, 'black', .010); k.box(.15, .30, 1.31, .30, .38, 1.35, 'grey', .003); k.tube([(0, .02, 2.10), (.10, .30, 2.10), (.30, .44, 1.7), (.40, .40, 1.36)], .014, 'rubber')


def m63(k):
    """Soldering station: two irons, fume hood, magnifier lamp, boards in a holder, solder reels, brass cleaner and ESD mat."""
    bench(k, 1.60, .72, .78, 'light', 'cream', .035); k.box(-.72, -.35, .78, .72, .16, .784, 'mat', .002); k.drawers(.30, -.32, .72, .28, .28, .74, 4, 'light'); k.box(-.70, -.26, .25, .70, .28, .266, 'light', .003); k.on('front', 0, -.36, .765).plate(-.09, -.016, .18, .03, 'ESD PROTECTED AREA', 0, 'yellow')
    for x in (-.74, .74): k.box(x - .016, .28, .78, x + .016, .32, 1.62, 'light', .003)
    k.box(-.76, .10, 1.24, .76, .33, 1.26, 'light', .003); k.lamp(-.60, .60, .04, 1.52, .30); [k.on('left', -.66 + .10 * i, .20, 1.34).spin([(0, 0), (.072, 0), (.072, .003), (.03, .003), (.03, .045), (.072, .045), (.072, .048), (0, .048)], (0, 0, 0), (0, 0, 1), 'dark' if i % 2 else 'violet', 40) for i in range(5)]; [k.cyl((-.704 + .10 * i, .20, 1.34), (-.664 + .10 * i, .20, 1.34), .058, 'bright', n=36, bevel=0) for i in range(5)]; [k.on('top', 0, 0, 1.26).bin(.02 + .14 * i, .11, .125, .19, .085, ('black', 'blue')[i % 2], ('brass', 'bright')[i % 2], i) for i in range(5)]
    # twin station, irons in their stands
    k.box(.34, .0, .784, .70, .20, .96, 'dark', .012); q = k.on('front', .52, .0, .87)
    for s, n in ((-1, '350'), (1, '380')): q.box(s * .085 - .065, .005, 0, s * .085 + .065, .065, .001, 'screen', 0); q.text(n, s * .085, .035, .045, 'red', .0014); q.cyl((s * .085, -.035, 0), (s * .085, -.035, .016), .020, 'light', n=28)
    for x in (.28, .60): k.spin([(0, 0), (.045, 0), (.045, .012), (.03, .014), (.018, .07), (.014, .07), (.024, .012), (0, .012)], (x, -.14, .784), (0, 0, 1), 'dark')
    k.cyl((.60, -.14, .82), (.57, -.22, .93), .010, 'yellow'); k.tube([(.57, -.22, .93), (.56, -.30, .84), (.62, -.10, .80), (.62, .0, .82)], .004, 'rubber'); k.cyl((.44, -.22, .784), (.44, -.22, .82), .036, 'bright'); k.cyl((.44, -.22, .816), (.44, -.22, .822), .031, 'brass', bevel=0); k.swarf(.42, -.24, .46, -.20, .821, 16, 3)
    # board holder with a board, waiting boards, fume hood, magnifier
    k.box(-.30, -.24, .784, .14, -.21, .80, 'steel', .003); k.box(-.30, -.02, .784, .14, .01, .80, 'steel', .003); [k.box(x, -.24, .80, x + .02, .01, .85, 'cast', .003) for x in (-.25, .09)]
    def board(x, y, z, w, d, seed):
        g = random.Random(seed); k.box(x, y, z, x + w, y + d, z + .003, 'board', .0004); t = k.on('top', x, y, z + .003); [t.box(a, b, 0, a + e, b + c, h, m, .0004) for a, b, e, c, h, m in [(g.uniform(.02, w - .04), g.uniform(.015, d - .035), g.uniform(.006, .026), g.uniform(.006, .020), g.uniform(.004, .012), g.choice(('black', 'black', 'steel', 'wood', 'blue'))) for _ in range(26)]]; [t.cyl((w * .8, d * (.2 + .2 * i), 0), (w * .8, d * (.2 + .2 * i), .018), .007, 'blue' if i else 'black', n=18, bevel=.001) for i in range(4)]; [t.cyl((a, b, 0), (a, b, .0005), .004, 'brass', n=12, bevel=0) for a in (.008, w - .008) for b in (.008, d - .008)]
    board(-.23, -.21, .845, .32, .18, 1); [board(-.68, -.32 + .15 * i, .786, .20, .13, 5 + i) for i in range(3)]
    k.tube([(-.36, .30, 1.24), (-.36, .24, 1.12), (-.30, .10, 1.10), (-.26, .04, 1.02)], .030, 'dark'); k.box(-.40, -.03, .93, -.14, .05, 1.05, 'film', .010); k.on('front', -.27, -.03, .99).box(-.11, -.045, 0, .11, .045, .001, 'black', 0)
    k.tube([(.10, .30, 1.24), (.16, .22, 1.10), (.16, .06, 1.18), (.12, -.02, 1.13)], .010, 'light'); k.spin([(.048, 0), (.078, 0), (.078, .024), (.048, .024), (.048, 0)], (.10, -.04, 1.10), (-.1, -.2, 1), 'light'); k.spin([(.050, 0), (.074, 0)], (.10, -.04, 1.099), (-.1, -.2, 1), 'glow'); [k.box(-.62 + .44 * i, -.2, .27, -.24 + .44 * i, .18, .46, ('black', 'blue')[i], .005) for i in range(2)]


def m64(k):
    """Connector insertion fixture: pin block under a hand press, housings in trays, wire bundles, screen with the pin map."""
    bench(k, 1.64, .74, .82, 'blue', 'light', .04); k.box(-.70, -.27, .25, .70, .29, .268, 'light', .003); tote(k.shift(0, 0, .268), -.66, -.24, .56, .46, .24, 'black'); tote(k.shift(0, 0, .268), .06, -.24, .56, .46, .24, 'blue')
    # press with its lever frame and nest
    k.box(-.20, -.26, .82, .20, .16, .86, 'cast', .006); k.box(-.07, .04, .86, .07, .14, 1.42, 'light', .010); k.box(-.07, -.18, 1.28, .07, .06, 1.44, 'light', .010); k.box(-.12, -.22, .86, .12, .0, .90, 'dark', .004); [k.box(x, -.20, .90, x + .02, -.02, .925, 'orange', .003) for x in (-.10, .08)]; k.box(-.07, -.17, .90, .07, -.05, .935, 'white', .004); t = k.on('top', 0, 0, .935); t.dots(-.055, -.155, .056, -.060, .0155, .0040, 'black', .0004); k.on('front', 0, -.18, 1.38).plate(-.055, -.03, .11, .06, 'INSERT', 1)
    # housings in a tray, inserted ones, wire bundles
    k.box(-.72, -.32, .82, -.30, -.02, .834, 'black', .003); [(k.box(-.70 + .10 * i, -.30 + .095 * j, .834, -.63 + .10 * i, -.235 + .095 * j, .868, ('white', 'white', 'coolant')[j], .003), k.on('top', 0, 0, .868).dots(-.69 + .10 * i, -.29 + .095 * j, -.635 + .10 * i, -.24 + .095 * j, .015, .0035, 'black', .0004)) for i in range(4) for j in range(3)]
    k.box(.30, -.32, .82, .74, -.02, .834, 'light', .003)
    for i in range(3): x = .36 + .14 * i; k.box(x, -.30, .834, x + .08, -.23, .87, 'white', .003); [k.tube([(x + .012 + .014 * j, -.232, .85), (x + .012 + .014 * j, -.14, .856 + .004 * (j % 2)), (x + .02 + .010 * j, -.04, .84)], .0036, ('red', 'coolant', 'yellow', 'black', 'green')[j]) for j in range(5)]
    for x in (-.78, .78): k.box(x - .016, .30, .82, x + .016, .335, 1.78, 'blue', .003)
    k.box(-.79, .31, 1.74, .79, .33, 1.78, 'blue', .003); k.lamp(-.62, .62, .0, 1.68, .31); k.box(-.76, .16, 1.20, -.16, .325, 1.214, 'blue', .003); [k.on('top', 0, 0, 1.214).bin(-.75 + .148 * i, .15, .135, .16, .085, ('yellow', 'red', 'blue', 'green')[i], ('brass', 'bright', 'copper', 'brass')[i], i) for i in range(4)]
    k.box(.20, .24, 1.10, .68, .30, 1.50, 'black', .010); k.box(.42, .28, 1.24, .46, .33, 1.34, 'dark', .003); [k.tube([(-.76 + .02 * i, .28, 1.60), (-.70 + .02 * i, .24, 1.45), (-.68 + .025 * i, .22, 1.30)], .0036, m) for i, m in enumerate(('red', 'coolant', 'yellow', 'black', 'green', 'violet'))]


def m66(k):
    """Panel wiring bay: open control cabinet on a stand with rails, relays and ducts, wire trolley, printer and steps."""
    k.box(-1.0, .02, .0, .64, .52, .10, 'dark', .006); k.box(-1.0, .44, .10, .64, .50, 2.06, 'light', .008); k.box(-1.0, .04, .10, -.96, .44, 2.02, 'light', .004); k.box(.60, .04, .10, .64, .44, 2.02, 'light', .004); k.box(-1.0, .04, 2.02, .64, .44, 2.06, 'light', .004); k.box(-.96, .04, .10, .60, .44, .14, 'light', .004); k.box(-.92, .41, .20, .56, .44, 1.96, 'orange', .003)
    p = k.on('front', 0, .41, 0); [p.box(-.88, z, 0, .52, z + .06, .06, 'light', .003) for z in (.24, .62, 1.0, 1.38, 1.76)]; [[p.box(-.86 + .025 * i, z + .008, .06, -.848 + .025 * i, z + .052, .0605, 'dark', 0) for i in range(55)] for z in (.24, .62, 1.0, 1.38, 1.76)]; [p.box(x, .24, 0, x + .05, 1.82, .06, 'light', .003) for x in (-.90, .49)]; [p.box(-.80, z, 0, .46, z + .035, .010, 'bright', .001) for z in (.46, .84, 1.22, 1.60)]
    g = random.Random(6); x = -.80
    for z, kinds in ((1.60, 'pppbbbbbb'), (1.22, 'rrrrrrrrcc'), (.84, 'ccccrrrr'), (.46, 'tttttttttttttttttttttttt')):
        x = -.79
        for q in kinds:
            w, h, d, m = {'p': (.13, .20, .14, 'grey'), 'b': (.07, .16, .09, 'white'), 'r': (.085, .13, .10, 'black'), 'c': (.12, .18, .13, 'cream'), 't': (.045, .11, .07, g.choice(('grey', 'grey', 'blue', 'yellow')))}[q]; p.box(x, z + .017 - h / 2, .010, x + w - .008, z + .017 + h / 2, d, m, .004)
            if q in 'pc': p.box(x + .02, z + .03, d, x + w - .03, z + .07, d + .001, 'screen', 0); p.cyl((x + .03, z - .03, d), (x + .03, z - .03, d + .004), .006, 'go', n=12)
            if q in 'br': p.box(x + .02, z + .005, d, x + w - .03, z + .035, d + .012, 'dark' if q == 'b' else 'orange', .002)
            [p.cyl((x + w * e, z + .017 + s * (h / 2 - .014), d), (x + w * e, z + .017 + s * (h / 2 - .014), d + .001), .005, 'steel', n=10, bevel=0) for e in (.28, .62) for s in (-1, 1)]; x += w
    # open door on the right with its drawing pocket
    d = k.on('left', .66, .02, 0); d.box(0, .10, -.03, 1.0, 2.04, .0, 'light', .008); r = k.on('right', .69, 0, 0); r.warn(-.50, 1.72, .12); r.box(-.98, .98, 0, -.90, 1.16, .02, 'black', .005); d.box(.14, .60, .0, .80, 1.10, .04, 'cream', .004); d.box(.20, .70, .04, .74, 1.24, .044, 'white', 0)
    # wire trolley with reels, tool tray, steps
    for x in (-1.84, -1.22):
        for y in (-.60, -.10): k.box(x - .015, y - .015, .10, x + .015, y + .015, 1.36, 'blue', .003); k.cyl((x, y - .015, .05), (x, y + .015, .05), .05, 'rubber')
    k.box(-1.86, -.62, .10, -1.20, -.08, .13, 'blue', .004); k.box(-1.86, -.62, .84, -1.20, -.08, .87, 'blue', .004)
    for z in (.36, .66, 1.12): k.cyl((-1.84, -.35, z), (-1.22, -.35, z), .010, 'bright'); [(k.cyl((x, -.35, z), (x + .08, -.35, z), .085, m, n=32), k.cyl((x - .006, -.35, z), (x, -.35, z), .115, 'cream', n=40), k.cyl((x + .08, -.35, z), (x + .086, -.35, z), .115, 'cream', n=40)) for x, m in zip((-1.80, -1.66, -1.52, -1.38), ('coolant', 'red', 'black', 'yellow') if z != .66 else ('green', 'coolant', 'violet', 'red'))]
    k.box(1.0, -.42, .06, 1.60, .10, .86, 'grey', .010); f = k.on('front', 1.30, -.42, 0); [(f.box(-.27, .10 + .15 * i, 0, .27, .24 + .15 * i, .012, 'blue', .004), f.box(-.18, .20 + .15 * i, .012, .18, .218 + .15 * i, .024, 'bright', .003)) for i in range(5)]; k.box(.98, -.44, .86, 1.62, .12, .885, 'wood', .004); k.box(1.04, -.18, .885, 1.28, .04, 1.06, 'dark', .012); k.on('front', 1.16, -.18, .96).box(-.07, 0, 0, .07, .008, .001, 'white', 0); [k.cyl((1.38 + .05 * i, -.34, .895), (1.38 + .05 * i, -.14, .895), .010, m, n=14) for i, m in enumerate(('red', 'yellow', 'blue', 'red'))]
    k.box(-.62, -.62, .0, -.12, -.10, .02, 'dark', .003); [k.box(-.60, -.60 + .22 * i, .20 + .20 * i, -.14, -.36 + .22 * i, .23 + .20 * i, 'light', .004) for i in range(2)]; [(k.box(x, -.60, .0, x + .025, -.12, .20, 'light', .003), k.box(x, -.38, .20, x + .025, -.12, .40, 'light', .003)) for x in (-.60, -.165)]


def m71(k):
    """Coordinate measuring machine: granite table on a stand, bridge with the probe, casting in the fixture, reference sphere, desk."""
    for x in (-.62, .44):
        for y in (-.42, .46): k.box(x - .06, y - .06, .05, x + .06, y + .06, .50, 'light', .008); k.foot(x, y, .055)
    k.box(-.70, -.50, .44, .52, .54, .52, 'light', .010); k.box(-.76, -.56, .56, .58, .60, .80, 'stone', .010); [k.cyl((x, y, .52), (x, y, .56), .05, 'rubber') for x in (-.60, .42) for y in (-.42, .46)]; k.on('front', -.09, -.56, .68).plate(-.14, -.05, .28, .10, 'CMM 7.10.7'); k.on('top', 0, 0, .80).dots(-.55, -.40, .40, .45, .19, .010, 'bright')
    # casting on three stands with its clamp, reference sphere, stylus rack
    [k.cyl((x, y, .80), (x, y, .86), .016, 'bright') for x, y in ((-.24, -.20), (.06, -.20), (-.09, .06))]; k.box(-.30, -.26, .86, .12, .10, .92, 'cast', .010); k.cyl((-.09, -.08, .92), (-.09, -.08, 1.02), .11, 'cast', n=52, bevel=.008); k.cyl((-.09, -.08, 1.02), (-.09, -.08, 1.0206), .075, 'black', n=44, bevel=0); [k.cyl((x, y, .92), (x, y, .9206), .020, 'black', n=24, bevel=0) for x in (-.26, .08) for y in (-.22, .06)]; k.box(-.32, -.10, .92, -.24, -.06, .94, 'orange', .004)
    k.cyl((.36, -.36, .80), (.36, -.36, .92), .010, 'steel'); k.spin([(.022 * math.sin(a), -.022 * math.cos(a)) for a in [math.pi * i / 12 for i in range(13)]], (.36, -.36, .94), (0, 0, 1), 'bright', 28); k.box(-.70, .40, .80, -.42, .48, 1.02, 'light', .004); [k.cyl((-.66 + .07 * i, .39, .90), (-.66 + .07 * i, .39, 1.0), .012, 'dark') for i in range(4)]; [k.cyl((-.66 + .07 * i, .39, .86), (-.66 + .07 * i, .39, .90), .002, 'red', n=8) for i in range(4)]
    # desk with screen and joystick
    k.box(.62, -.72, .70, .98, .10, .73, 'light', .004); [k.box(x, y, 0, x + .03, y + .03, .70, 'grey', .003) for x in (.63, .94) for y in (-.71, .06)]; k.box(.74, -.10, .73, .90, .02, .745, 'dark', .004); k.box(.80, -.06, .74, .84, -.02, .92, 'dark', .003); k.monitor(.80, -.08, 1.06, .32, .24); k.box(.68, -.68, .73, .86, -.50, .77, 'dark', .008); k.cyl((.77, -.59, .77), (.77, -.59, .83), .010, 'black'); k.cyl((.77, -.59, .83), (.77, -.59, .85), .018, 'black'); k.on('top', .83, -.54, .77).stop(0, 0, .013); k.box(.66, -.34, .73, .92, -.22, .742, 'dark', .003); k.box(.66, .12, .0, .92, .52, .56, 'light', .010)


def m75(k):
    """Leak test rig: bell chamber over the part, water-clear tank, gauges and valves, reference leak, screen."""
    k.box(-.80, -.36, .06, .66, .42, .82, 'light', .012); [k.foot(x, y, .06) for x in (-.72, .58) for y in (-.28, .34)]; k.box(-.84, -.40, .82, .70, .46, .86, 'steel', .006); f = k.on('front', 0, -.36, 0); f.door(-.74, .14, -.28, .76, 'light'); f.door(-.22, .14, .24, .76, 'light'); f.vent(.32, .20, .60, .50, 8); f.plate(.32, .60, .28, .12, 'LEAK TEST')
    k.box(-.62, -.28, .86, -.02, .24, .90, 'cast', .006); k.spin([(.20, 0), (.235, 0), (.235, .008), (.20, .008), (.20, 0)], (-.32, -.02, .90), (0, 0, 1), 'red', 56); k.cyl((-.32, -.02, .90), (-.32, -.02, 1.02), .10, 'cast', n=44, bevel=.008); k.cyl((-.32, -.02, 1.02), (-.32, -.02, 1.05), .13, 'cast', n=48); [k.cyl((-.32 + .11 * math.cos(a), -.02 + .11 * math.sin(a), 1.05), (-.32 + .11 * math.cos(a), -.02 + .11 * math.sin(a), 1.06), .010, 'steel', n=6) for a in [math.tau * i / 8 for i in range(8)]]; k.cyl((-.32, -.02, 1.05), (-.32, -.02, 1.09), .03, 'brass', n=6)
    for x in (-.60, -.04): k.cyl((x, .20, .90), (x, .20, 1.90), .022, 'bright')
    k.box(-.66, .14, 1.86, .02, .26, 1.94, 'blue', .010); k.cyl((-.32, .10, 1.94), (-.32, .10, 2.10), .05, 'steel'); k.box(-.38, -.06, 1.86, -.26, .20, 1.94, 'blue', .008)
    # gauge panel with valves and lines
    k.box(.12, .26, .86, .68, .34, 1.62, 'light', .008); p = k.on('front', .40, .26, 0); [p.dial(-.16 + .16 * i, 1.48, .062) for i in range(3)]; [(p.cyl((-.16 + .16 * i, 1.22, 0), (-.16 + .16 * i, 1.22, .05), .018, 'brass', n=6), p.box(-.16 + .16 * i - .045, 1.212, .05, -.16 + .16 * i + .045, 1.228, .062, ('red', 'blue', 'yellow')[i], .003)) for i in range(3)]; [p.tube([(-.16 + .16 * i, 1.42, .02), (-.16 + .16 * i, 1.22, .02), (-.16 + .16 * i, 1.04, .02), (0, .96, .02)], .009, 'copper', False) for i in range(3)]; p.tube([(0, .96, .02), (-.16, .92, .10), (-.36, .93, .24)], .010, 'copper')
    k.cyl((.56, -.12, .86), (.56, -.12, 1.10), .06, 'green', n=40, bevel=.012); k.cyl((.56, -.12, 1.10), (.56, -.12, 1.15), .016, 'brass'); k.on('front', .56, -.18, .98).box(-.04, -.05, 0, .04, .05, .001, 'white', 0); k.on('front', .22, -.20, .86).box(-.12, 0, -.10, .12, .16, 0, 'dark', .008); q = k.on('front', .22, -.20, .94); q.box(-.10, -.01, 0, .10, .065, .002, 'screen', 0); [q.button(-.07 + .05 * i, -.045, m, .011) for i, m in enumerate(('go', 'white', 'red'))]
    k.cyl((.60, .30, 1.62), (.60, .30, 1.68), .02, 'dark'); [k.cyl((.60, .30, 1.68 + .06 * i), (.60, .30, 1.735 + .06 * i), .03, m) for i, m in enumerate(('go', 'yellow', 'red'))]; k.cyl((.84, .20, .0), (.84, .20, 1.10), .10, 'grey', n=48, bevel=.02); k.spin([(.10, 0), (.08, .06), (.03, .10), (0, .12)], (.84, .20, 1.09), (0, 0, 1), 'brass'); k.tube([(.84, .20, 1.20), (.80, .28, 1.32), (.68, .32, 1.30)], .010, 'red')


def m03(k):
    """Bench shear: lever shear on a heavy bench, hold-down and stop, strips cut from a sheet, offcuts in a box."""
    bench(k, 1.50, .74, .82, 'green', 'wood', .06); k.box(-.66, -.28, .25, .66, .30, .27, 'light', .003); k.drawers(-.70, -.32, -.24, .28, .27, .74, 3, 'green'); tote(k.shift(0, 0, .27), .0, -.26, .54, .48, .28, 'grey'); g = random.Random(8); [k.on('top', .06 + g.uniform(0, .38), -.20 + g.uniform(0, .32), .45 + .004 * i, turn=g.uniform(0, 180)).box(-.09, -.02, 0, .09, .02, .002, 'bright', 0) for i in range(22)]
    k.box(-.34, -.10, .82, .30, .16, .85, 'cast', .006); [k.on('top', x, y, .85).bolt(0, 0, .012) for x in (-.30, .26) for y in (-.06, .12)]; r = k.on('front', 0, .02, 0); r.slab([(-.30, .85), (.26, .85), (.26, .90), (.14, 1.0), (-.10, 1.0), (-.18, 1.24), (-.30, 1.26)], -.05, .0, 'blue', .008); k.box(-.16, -.03, 1.0, .24, .0, 1.02, 'bright', .002); k.box(-.16, -.30, .975, .26, -.03, .99, 'cast', .003); [k.box(x, -.28, .85, x + .03, -.05, .975, 'cast', .003) for x in (-.14, .22)]
    k.box(-.10, -.34, .99, .66, -.02, .9925, 'steel', 0); k.box(.38, -.40, .82, .42, .06, .985, 'grey', .004); k.box(.60, -.40, .82, .64, .06, .985, 'grey', .004); k.box(-.12, -.36, .992, -.09, -.02, 1.02, 'orange', .003)
    [k.box(-.70 + .012 * (i % 3), -.32 + .066 * i, .822, -.38 + .012 * (i % 3), -.262 + .066 * i, .825, 'steel', 0) for i in range(4)]; k.box(-.70, .10, .82, -.44, .30, .84, 'blue', .003); [k.cyl((-.67 + .05 * i, .13, .845), (-.67 + .05 * i, .27, .845), .009, ('red', 'yellow', 'black', 'red')[i], n=14) for i in range(4)]; k.box(.44, .20, .8225, .72, .32, .826, 'yellow', 0); k.on('top', .58, .26, .826).text('GLOVES ON', 0, 0, .035, 'black', .001)


def m09(k):
    """Tube laser: bundle loader, long bed with three chucks, lit cutting cabin, extraction, unloading table with finished tubes."""
    k.box(-5.2, -.42, .10, 1.0, .42, .74, 'white', .014); [k.box(x, -.46, 0, x + .5, .46, .10, 'dark', .006) for x in (-5.1, -3.3, -1.5, .3)]; f = k.on('front', 0, -.42, 0); f.box(-5.18, .56, 0, .98, .64, .004, 'blue', 0); f.text('TUBE LASER 6500', -2.6, .36, .22, 'blue', .001); [f.warn(x, .34, .12) for x in (-4.8, -.4)]
    for y in (-.32, .32): k.box(-5.15, y - .03, .74, .95, y + .03, .79, 'bright', .003)
    # loader behind: arms with a bundle of tubes
    for x in (-4.6, -3.2, -1.8, -.6): k.box(x - .05, .42, .10, x + .05, .92, .80, 'blue', .008); k.box(x - .04, .40, .80, x + .04, .94, .86, 'orange', .004); k.box(x - .04, .90, .86, x + .04, .94, 1.10, 'orange', .004)
    for i in range(9): y, z = .47 + .078 * (i % 5) + .039 * (i // 5), .893 + .067 * (i // 5); k.box(-5.0 + .04 * (i % 3), y, z - .033, -.20, y + .066, z + .033, 'steel', .008); k.box(-5.0 + .04 * (i % 3) - .001, y + .008, z - .025, -4.99, y + .058, z + .025, 'black', 0)
    # cutting cabin with windows, lit
    k.box(1.0, -.72, .06, 2.70, .80, .84, 'white', .014); k.box(1.0, .72, .84, 2.70, .80, 2.06, 'white', .006); k.box(1.0, -.72, 2.02, 2.70, .80, 2.16, 'blue', .012); [k.box(a, -.72, .98, b, -.66, 1.74, 'white', .004) for a, b in ((1.0, 1.16), (1.80, 1.92), (2.56, 2.70))]; [k.box(1.0, -.72, a, 2.70, -.66, b, 'white', .005) for a, b in ((.84, .98), (1.74, 2.02))]; k.box(2.62, -.66, 1.30, 2.70, .72, 2.02, 'white', .004); k.box(1.0, -.66, 1.34, 1.06, .72, 2.02, 'white', .004); k.box(1.10, .69, 1.90, 2.60, .72, 1.96, 'glow', 0); q = k.on('front', 0, -.72, 0); q.text('6 kW', 1.86, 1.88, .15, 'blue', .001); q.warn(2.52, 1.88, .11); q.door(1.10, .14, 1.78, .78, 'white'); q.door(1.90, .14, 2.58, .78, 'white')
    k.cyl((1.10, -.50, 2.16), (1.10, -.50, 2.24), .02, 'dark'); [k.cyl((1.10, -.50, 2.24 + .08 * i), (1.10, -.50, 2.315 + .08 * i), .04, m) for i, m in enumerate(('go', 'yellow', 'red'))]; k.tube([(1.9, .30, 2.16), (1.9, .34, 2.46), (2.4, .50, 2.52), (3.0, .60, 2.30), (3.0, .62, 1.70)], .10, 'light'); k.box(2.80, .30, .0, 3.40, .92, 1.70, 'blue', .014); k.on('front', 3.10, .30, 0).door(-.24, .14, .24, 1.30, 'blue')
    # unloading table with cut tubes, control desk
    for y in (-.62, .12): k.box(2.76, y - .03, .62, 5.3, y + .03, .70, 'grey', .005); [k.leg(x, y, .62, 'grey', .03) for x in (2.9, 4.1, 5.2)]
    [k.cyl((2.9 + .26 * i, -.62, .715), (2.9 + .26 * i, .12, .715), .026, 'bright', n=24) for i in range(10)]
    for i in range(4): y = -.54 + .14 * i; k.box(3.0 + .1 * (i % 2), y, .741, 4.7 + .15 * (i % 2), y + .066, .807, 'steel', .008); t = k.on('top', 0, 0, .807); [t.cyl((3.25 + .28 * j, y + .033, 0), (3.25 + .28 * j, y + .033, .001), .016 + .006 * (j % 2), 'black', n=20, bevel=0) for j in range(5)]; q = k.on('front', 0, y, 0); [q.box(3.2 + .5 * j, .760, 0, 3.3 + .5 * j, .788, .001, 'black', 0) for j in range(3)]
    k.box(1.52, -1.0 + .02, .0, 1.56, -.94, .02, 'dark', 0); k.box(4.4, .30, .0, 4.9, .66, .92, 'light', .012); k.on('front', 4.65, .30, 0).door(-.21, .08, .21, .84, 'light'); k.box(4.62, .50, .92, 4.68, .56, 1.12, 'dark', .003); k.monitor(4.65, .50, 1.26, .50, .32); k.box(4.46, .33, .92, 4.84, .46, .935, 'dark', .003)


def m15(k):
    """Roll former: coil on the decoiler, guided strip, eight pairs of rolls, cut-off, run-out table with finished channel."""
    k.box(-3.75, -.50, .0, -2.65, .56, .08, 'dark', .008); k.box(-3.62, .16, .08, -2.78, .50, 1.10, 'blue', .014); k.cyl((-3.20, -.36, .96), (-3.20, .20, .96), .16, 'cast', n=48); [k.box(-3.20 + .30 * math.cos(a) - .05, -.40, .96 + .30 * math.sin(a) - .05, -3.20 + .30 * math.cos(a) + .05, -.36, .96 + .30 * math.sin(a) + .05, 'orange', .006) for a in (0.6, 2.7, 4.8)]; r = k.on('front', -3.20, -.30, .96)
    r.spin([(.30, 0), (.70, 0), (.70, -.40), (.30, -.40), (.30, 0)], (0, 0, 0), (0, 0, 1), 'steel', 96); [r.spin([(e, .0005), (e + .006, .0005)], (0, 0, 0), (0, 0, 1), 'dark', 90) for e in (.36, .43, .50, .57, .64)]; r.box(.30, -.015, .001, .705, .015, .004, 'strap', 0); r.box(-.705, -.015, .001, -.30, .015, .004, 'strap', 0)
    # bed with stands
    k.box(-2.20, -.52, .06, 1.75, .56, .72, 'blue', .014); k.box(-2.24, -.56, 0, 1.79, .60, .07, 'dark', .006); f = k.on('front', 0, -.52, 0); f.text('ROLL FORMER 12', -.25, .52, .16, 'white', .001); [f.door(-2.05 + .95 * i, .12, -1.25 + .95 * i, .38, 'blue') for i in range(4)]; f.box(-2.18, .64, 0, 1.73, .68, .004, 'yellow', 0); k.box(-2.16, -.48, .72, 1.71, .52, .75, 'cast', .004)
    for i in range(8):
        x = -1.92 + .45 * i
        for y in (-.34, .34): k.box(x - .07, y - .05, .75, x + .07, y + .05, 1.36, 'cast', .008); k.cyl((x, y, 1.36), (x, y, 1.44), .022, 'bright'); k.on('top', x, y, 1.36).bolt(0, 0, .024); k.box(x - .045, y - .055, .86, x + .045, y + .055, .94, 'dark', .004)
        k.cyl((x, .34, .90), (x, .50, .90), .040, 'steel')
    # drive at the back, cut-off press, controls
    k.box(-2.0, .56, .20, 1.5, .84, .66, 'grey', .012); k.motor((-.6, .72, .80), (1, 0, 0), .13, .46, 'blue'); k.box(1.86, -.46, .06, 2.24, .52, .80, 'orange', .012); [k.box(1.90, y - .06, .80, 2.20, y + .06, 1.66, 'orange', .010) for y in (-.40, .46)]; k.box(1.86, -.46, 1.62, 2.24, .52, 1.94, 'orange', .014); k.cyl((2.05, .03, 1.94), (2.05, .03, 2.20), .10, 'blue', n=44); k.on('front', 2.05, -.46, 1.78).warn(0, 0, .11)
    k.box(1.42, -.92, .0, 1.80, -.66, 1.02, 'light', .012); q = k.on('front', 1.61, -.92, 0); q.box(-.14, .80, 0, .14, .97, .002, 'screen', 0); q.text('18 m/min', 0, .885, .05, 'go', .003); [q.button(-.10 + .06 * i, .70, m, .014) for i, m in enumerate(('go', 'white', 'yellow'))]; q.stop(.10, .69, .024)
    for y in (-.28, .34): k.box(2.34, y - .025, .72, 3.85, y + .025, .80, 'grey', .004); [k.leg(x, y, .72, 'grey', .026) for x in (2.45, 3.75)]
    [k.cyl((2.46 + .22 * i, -.28, .815), (2.46 + .22 * i, .34, .815), .024, 'bright', n=22) for i in range(7)]


def m29(k):
    """Boring mill: tall column on its bed, headstock with the bar, rotary table with a gear housing, pendant and steps."""
    k.box(-2.60, .10, .0, 2.20, 1.30, .34, 'green', .016); [k.box(-2.56, y, .34, 2.16, y + .12, .40, 'bright', .004) for y in (.24, 1.02)]; k.box(-1.30, -1.55, .0, .70, .10, .30, 'green', .014); [k.box(x, -1.50, .30, x + .12, .10, .35, 'bright', .004) for x in (-1.10, .38)]
    # table with T slots and the housing on it
    k.box(-1.05, -1.30, .35, .45, -.10, .52, 'green', .012); k.box(-1.15, -1.36, .52, .55, -.04, .72, 'cast', .010); [k.box(x, -1.361, .70, x + .028, -.039, .7215, 'black', 0) for x in (-1.0, -.72, -.44, -.16, .12, .40)]
    k.box(-.86, -1.10, .72, .26, -.40, .82, 'cast', .012); k.box(-.76, -1.02, .82, .16, -.48, 1.50, 'cast', .030); f = k.on('front', -.30, -1.02, 1.16); f.cyl((0, 0, 0), (0, 0, .06), .24, 'cast', n=64); f.cyl((0, 0, .06), (0, 0, .061), .18, 'black', n=56, bevel=0); [f.on('top', .21 * math.cos(a), .21 * math.sin(a), .06).bolt(0, 0, .012) for a in [math.tau * i / 10 for i in range(10)]]; k.box(-.60, -.92, 1.50, .0, -.58, 1.54, 'steel', .004); [k.on('top', x, y, 1.54).bolt(0, 0, .014) for x in (-.54, -.06) for y in (-.86, -.64)]; r = k.on('right', .16, -.75, 1.16); r.cyl((0, 0, 0), (0, 0, .05), .17, 'cast', n=52); r.cyl((0, 0, .05), (0, 0, .051), .12, 'black', n=44, bevel=0)
    for x in (-.96, .36): k.box(x - .04, -.80, .72, x + .04, -.72, .86, 'dark', .004); k.box(min(x, x + (.16 if x < 0 else -.16)), -.79, .86, max(x, x + (.16 if x < 0 else -.16)), -.73, .90, 'orange', .004)
    # electrics, coolant tank, steps, tool rack
    k.box(1.30, 1.30, .0, 2.60, 1.75, 1.90, 'light', .014); [k.on('right', 2.60, 0, 0).door(1.34, .12, 1.71, 1.80, 'light')]; k.box(1.10, -1.20, .0, 1.80, -.50, .46, 'grey', .012); k.motor((1.30, -.80, .46), (0, 0, 1), .09, .28, 'blue'); k.on('front', 1.45, -1.20, .24).plate(-.14, -.06, .28, .12, 'COOLANT'); k.box(-2.56, -.90, .0, -1.90, -.36, .86, 'blue', .010); q = k.on('front', -2.23, -.90, 0); [(q.box(-.29, .10 + .18 * i, 0, .29, .26 + .18 * i, .014, 'blue', .004), q.box(-.16, .20 + .18 * i, .014, .16, .222 + .18 * i, .028, 'bright', .003)) for i in range(4)]; k.box(-2.58, -.92, .86, -1.88, -.34, .885, 'rubber', .004)
    [(k.cyl((-2.44 + .17 * i, -.62, .885), (-2.44 + .17 * i, -.62, .95), .05, 'steel', r2=.035), k.cyl((-2.44 + .17 * i, -.62, .95), (-2.44 + .17 * i, -.62, 1.14 + .05 * (i % 2)), .020 + .006 * (i % 3), 'bright')) for i in range(4)]; k.swarf(-.9, -1.34, .3, -1.05, .722, 90, 17)


def m59(k):
    """Final assembly bay: marked floor, a machine half built, gantry hoist, tool cart, part shelf and platform steps."""
    [k.box(*a, 'yellow', 0) for a in ((-1.92, -1.92, .001, 1.92, -1.85, .003), (-1.92, 1.85, .001, 1.92, 1.92, .003), (-1.92, -1.85, .001, -1.85, 1.85, .003), (1.85, -1.85, .001, 1.92, 1.85, .003))]
    # the product: frame, motor, gearbox, half its panels
    k.box(-.90, -.42, .12, .90, .62, .22, 'blue', .010); [k.foot(x, y, .12) for x in (-.8, .8) for y in (-.34, .54)]
    for x in (-.86, .0, .86):
        for y in (-.38, .58): k.box(x - .04, y - .04, .22, x + .04, y + .04, 1.30, 'blue', .006)
    [k.box(-.90, y - .04, 1.24, .90, y + .04, 1.32, 'blue', .006) for y in (-.38, .58)]; [k.box(x - .04, -.38, 1.24, x + .04, .58, 1.32, 'blue', .006) for x in (-.86, .86)]; k.box(-.82, .60, .24, .82, .625, 1.24, 'cream', .004); k.box(-.90, -.34, .24, -.885, .54, 1.24, 'cream', .004)
    k.motor((-.62, .16, .52), (1, 0, 0), .19, .56, 'grey'); k.box(-.70, -.06, .22, -.10, .38, .33, 'cast', .006); k.box(.02, -.12, .22, .54, .42, .86, 'cast', .024); k.cyl((-.06, .16, .52), (.03, .16, .52), .06, 'steel'); r = k.on('front', .28, -.12, .56); r.cyl((0, 0, 0), (0, 0, .03), .15, 'steel', n=48); [r.on('top', .12 * math.cos(a), .12 * math.sin(a), .03).bolt(0, 0, .010) for a in [math.tau * i / 8 for i in range(8)]]; [k.tube([(.60, .1 * i, .30), (.70, .1 * i, .70), (.72, .05 + .1 * i, 1.10), (.30, .30 + .05 * i, 1.16)], .010, m) for i, m in enumerate(('black', 'coolant', 'orange'))]
    # gantry hoist
    for x in (-1.55, 1.55): k.box(x - .06, -.02, .16, x + .06, .10, 2.60, 'yellow', .008); k.box(x - .06, -.72, .08, x + .06, .80, .16, 'yellow', .008); [k.cyl((x - .03, y, .06), (x + .03, y, .06), .06, 'rubber') for y in (-.62, .70)]; [k.tube([(x, .04 + s * .60, .16), (x, .04 + s * .06, 1.20)], .028, 'yellow', False) for s in (-1, 1)]
    k.box(-1.75, -.03, 2.58, 1.75, .11, 2.78, 'yellow', .008); f = k.on('front', 0, -.03, 2.68); f.text('1000 KG', -.9, 0, .13, 'black', .001)
    # tool cart, shelf with parts, steps
    k.box(1.05, -1.62, .10, 1.65, -1.20, .88, 'red', .010); f = k.on('front', 1.35, -1.62, 0); [(f.box(-.27, .13 + .145 * i, 0, .27, .265 + .145 * i, .012, 'red', .004), f.box(-.20, .232 + .145 * i, .012, .20, .250 + .145 * i, .026, 'bright', .003)) for i in range(5)]; [k.cyl((x, y - .02, .05), (x, y + .02, .05), .05, 'rubber') for x in (1.12, 1.58) for y in (-1.55, -1.27)]; k.box(1.04, -1.63, .88, 1.66, -1.19, .90, 'rubber', .004); [k.cyl((1.12 + .07 * i, -1.50, .91), (1.12 + .07 * i, -1.28, .91), .009, 'bright', n=14) for i in range(6)]
    for x in (-1.70, -.72): [k.box(x - .02, y - .02, 0, x + .02, y + .02, 1.50, 'grey', .003) for y in (1.22, 1.66)]
    for z in (.20, .66, 1.12): k.box(-1.72, 1.20, z, -.70, 1.68, z + .03, 'light', .003); [k.shift(0, 0, z + .03).bin(-1.68 + .25 * i, 1.22, .23, .40, .20, ('blue', 'yellow', 'blue', 'red')[(i + int(z * 5)) % 4], ('steel', 'bright', 'cast', 'brass')[i], i + int(z * 9)) for i in range(4)]
    [k.box(-1.50, -1.55 + .24 * i, .24 + .24 * i, -.90, -1.29 + .24 * i, .27 + .24 * i, 'light', .004) for i in range(3)]; [k.box(x, -1.55, 0, x + .03, -.81, .03, 'grey', .003) for x in (-1.52, -.91)]; [k.tube([(x, -1.55 + .03, .02), (x, -.84, .74)], .018, 'grey', False) for x in (-1.51, -.89)]; [k.tube([(x, -.82, .02), (x, -.82, 1.60), (x, -1.20, 1.30)], .018, 'yellow', False) for x in (-1.51, -.89)]; [k.box(.10 + .36 * i, -1.30, 0, .40 + .36 * i, -1.02, .012 + .004 * i, 'cream', .003) for i in range(2)]


def m67(k):
    """Pick-and-place machine: cabin with a large window over the gantry, feeder bank with tape reels, board rail, screens."""
    k.box(-.80, -.56, .08, .80, .62, .84, 'white', .014); [k.foot(x, y, .08) for x in (-.7, .7) for y in (-.46, .52)]; k.box(-.80, .30, .84, .80, .62, 1.50, 'white', .006); k.box(-.80, -.36, 1.50, .80, .62, 1.62, 'white', .012); [k.box(x, -.28, .84, x + .07, .30, 1.02, 'white', .004) for x in (-.80, .73)]; [k.box(x, -.28, 1.38, x + .07, .30, 1.50, 'white', .004) for x in (-.80, .73)]; [k.box(x, -.36, .84, x + .07, -.28, 1.50, 'white', .004) for x in (-.80, .73)]
    k.box(-.73, -.345, 1.40, .73, -.33, 1.50, 'blue', .003); k.on('front', 0, -.345, 1.45).text('PICK + PLACE', 0, 0, .06, 'white', .001); k.box(-.70, .27, 1.44, .70, .30, 1.48, 'glow', 0); k.box(-.73, -.34, .84, .73, .30, .86, 'dark', 0)
    [k.box(-.95, y, .92, .95, y + .02, .95, 'bright', .002) for y in (-.02, .20)]; [k.box(x, -.02, .60, x + .04, .22, .92, 'light', .003) for x in (-.93, .89)]
    # feeder bank with reels
    for i in range(14): x = -.66 + .098 * i; k.box(x - .018, -.52, .84, x + .018, -.30, .90, 'bright', .002); k.box(x - .016, -.62, .70, x + .016, -.52, .88, 'light', .003); k.on('right', x - .010, -.70, .60).spin([(0, 0), (.12, 0), (.12, .003), (.04, .003), (.04, .016), (.12, .016), (.12, .019), (0, .019)], (0, 0, 0), (0, 0, 1), ('blue', 'white', 'black', 'white', 'blue')[i % 5], 40)
    k.box(-.74, -.72, .16, .74, -.56, .20, 'grey', .004); f = k.on('front', 0, -.56, 0); f.vent(.36, .22, .70, .40, 6)
    k.box(.56, -.44, 1.62, .60, -.40, 1.72, 'dark', .003); k.monitor(.52, -.44, 1.84, .40, .26); k.cyl((-.66, .40, 1.62), (-.66, .40, 1.70), .02, 'dark'); [k.cyl((-.66, .40, 1.70 + .06 * i), (-.66, .40, 1.755 + .06 * i), .032, m) for i, m in enumerate(('go', 'yellow', 'red'))]; r = k.on('right', .80, 0, 0); r.stop(-.44, .72, .024); r.button(-.34, .72, 'go', .016); r.vent(-.10, .24, .44, .56, 9)


def m68(k):
    """Reflow oven: long tunnel in zones with a hood, exhausts, boards on the chain in and out, temperature curve on the screen."""
    k.box(-1.55, -.50, .08, 1.55, .56, .80, 'white', .014); [k.foot(x, y, .08) for x in (-1.45, 0, 1.45) for y in (-.42, .48)]; k.on('right', -1.55, 0, 0).slab([(-.50, .98), (.56, .98), (.56, 1.34), (.40, 1.48), (-.34, 1.48), (-.50, 1.34)], 0, 3.10, 'light', .012); k.box(-1.50, .40, .80, 1.50, .56, .98, 'white', .004); k.box(-1.55, -.50, .80, -1.10, -.42, .98, 'white', .004); k.box(-1.10, -.50, .80, 1.55, -.42, .98, 'white', .004)
    f = k.on('front', 0, -.50, 0); [f.door(-1.50 + .76 * i, .14, -.78 + .76 * i, .74, 'white') for i in range(4)]; f.box(-1.55, .92, 0, 1.55, .97, .004, 'blue', 0)
    for i in range(7): x = -1.42 + .405 * i; k.box(x, -.505, 1.0, x + .38, -.500, 1.30, 'white', .003); f.box(x + .06, 1.10, .005, x + .32, 1.22, .008, 'screen', 0); f.text(('150', '165', '180', '200', '230', '245', '120')[i], x + .19, 1.16, .075, ('yellow', 'yellow', 'yellow', 'orange', 'red', 'red', 'go')[i], .009)
    for x in (-.80, .90): k.cyl((x, .16, 1.48), (x, .16, 1.94), .10, 'steel', n=44); k.spin([(.10, 0), (.16, .0), (.16, .03), (.10, .03)], (x, .16, 1.48), (0, 0, 1), 'steel', 44)
    # chain rails that stick out, small tables
    [k.box(-1.98, y, .88, 1.98, y + .02, .91, 'bright', .002) for y in (-.16, .12)]; [k.box(x, -.18, .10, x + .05, .16, .88, 'light', .004) for x in (-1.95, 1.90)]
    k.box(.30, -.30, 1.48, .34, -.26, 1.58, 'dark', .003); k.box(.02, -.34, 1.56, .62, -.28, 1.94, 'black', .010); k.cyl((-1.40, .30, 1.44), (-1.40, .30, 1.54), .02, 'dark'); [k.cyl((-1.40, .30, 1.54 + .06 * i), (-1.40, .30, 1.595 + .06 * i), .032, m) for i, m in enumerate(('go', 'yellow', 'red'))]; f.stop(-1.32, .86, .024); f.stop(1.36, .86, .024)


def m76(k):
    """Pressure test bay: barrier with thick windows, vessel on its saddle, high-pressure pump, big gauge and the control desk outside."""
    k.box(-1.90, -.52, .0, 1.10, .92, .05, 'dark', .008); k.box(-1.90, .82, .05, 1.10, .92, 2.10, 'yellow', .010); k.box(-1.90, -.42, .05, -1.80, .82, 2.10, 'yellow', .006); k.box(1.00, -.10, .05, 1.10, .82, 2.10, 'yellow', .006)
    k.box(-1.90, -.52, .05, 1.10, -.42, .72, 'yellow', .010); k.box(-1.90, -.52, 1.52, 1.10, -.42, 1.74, 'yellow', .010); [k.box(x, -.52, .72, x + .10, -.42, 1.52, 'yellow', .008) for x in (-1.90, -.92, .06, 1.0)]; f = k.on('front', 0, -.52, 0); f.text('PRESSURE TEST  KEEP OUT', -.40, 1.63, .13, 'black', .001); [f.slab([(-1.88 + .16 * i, .56), (-1.80 + .16 * i, .56), (-1.72 + .16 * i, .68), (-1.80 + .16 * i, .68)], 0, .002, 'black', 0) for i in range(18)]; [f.warn(x, .32, .14) for x in (-1.4, .6)]; [f.bolts(x, .78, x, 1.46, 1, 4, .010) for x in (-1.85, -.87, .11, 1.05)]
    # vessel with flanges on saddles
    k.cyl((-1.30, .22, .92), (.30, .22, .92), .27, 'coolant', n=72, bevel=.02); [k.spin([(0, .13), (.12, .115), (.21, .07), (.27, 0)], (x, .22, .92), (d, 0, 0), 'coolant', 56) for x, d in ((.30, 1), (-1.30, -1))]; [k.spin([(.27, 0), (.33, 0), (.33, .05), (.27, .05)], (x, .22, .92), (1, 0, 0), 'steel', 64) for x in (-.92, -.02)]; [k.on('right', x + .05, .22 + .30 * math.cos(a), .92 + .30 * math.sin(a)).bolt(0, 0, .011) for x in (-.92, -.02) for a in [math.tau * i / 14 for i in range(14)]]
    for x in (-1.10, .14): k.box(x - .06, -.04, .05, x + .06, .48, .70, 'cast', .010)
    k.cyl((-.48, .22, 1.18), (-.48, .22, 1.36), .05, 'steel'); k.cyl((-.48, .22, 1.36), (-.48, .22, 1.40), .10, 'steel', n=40); k.on('front', -.48, .12, 1.54).dial(0, 0, .10); k.cyl((-.48, .20, 1.40), (-.48, .20, 1.46), .018, 'brass'); k.tube([(-.38, .22, 1.38), (.20, .26, 1.50), (.80, .30, 1.10), (1.05, .30, .60), (1.40, .30, .50)], .016, 'black')
    # pump unit outside, desk with a chart recorder
    k.box(1.26, .10, .06, 1.90, .80, .50, 'grey', .012); k.motor((1.40, .34, .62), (1, 0, 0), .11, .40, 'blue'); k.box(1.30, .52, .50, 1.70, .74, .74, 'cast', .010); k.on('front', 1.78, .10, .36).dial(-.10, 0, .06); k.box(1.28, -.84, .0, 1.88, -.46, .98, 'light', .012); q = k.on('front', 1.58, -.84, 0); q.door(-.26, .08, .02, .90, 'light'); q.vent(.08, .14, .26, .44, 6); k.on('top', 1.58, -.65, .98, tilt=18).box(-.30, -.17, 0, .30, .17, .07, 'dark', .008); c = k.on('top', 1.58, -.65, 1.05, tilt=18); [c.button(-.05 + .07 * i, -.10, m, .017) for i, m in enumerate(('go', 'yellow', 'red'))]; c.stop(.22, -.08, .028)
    k.cyl((1.05, .40, 2.10), (1.05, .40, 2.18), .02, 'dark'); [k.cyl((1.05, .40, 2.18 + .08 * i), (1.05, .40, 2.255 + .08 * i), .042, m) for i, m in enumerate(('go', 'red'))]


def m04(k):
    """Hydraulic guillotine: side frames, hold-downs in a row, blade beam behind the finger guard, ball table, squaring arm, sheets."""
    side = [(-.30, 0), (.74, 0), (.74, 1.50), (.56, 1.72), (-.06, 1.72), (-.30, 1.46), (-.30, 1.10), (-.12, 1.02), (-.12, .92), (-.30, .84)]
    for x in (-1.62, 1.52): k.on('right', x, 0, 0).slab(side, 0, .10, 'cream', .010)
    k.box(-1.52, -.24, .06, 1.52, -.06, .82, 'cream', .008); k.box(-1.52, -.34, .82, 1.52, .0, .90, 'cast', .006); k.box(-1.52, .50, .20, 1.52, .66, 1.40, 'cream', .008); k.box(-1.70, -.40, .0, 1.70, .80, .05, 'dark', .006); f = k.on('front', 0, -.24, 0); f.box(-1.48, .10, 0, 1.48, .16, .004, 'blue', 0); f.plate(-.24, .40, .48, .20, 'GUILLOTINE 3 M'); [f.warn(x, .50, .11) for x in (-1.2, 1.2)]
    k.box(-1.52, -.10, 1.18, 1.52, .20, 1.66, 'cream', .012); f = k.on('front', 0, -.10, 0); f.box(-1.50, 1.20, 0, 1.50, 1.25, .004, 'yellow', 0); f.text('6 MM MAX', 0, 1.46, .13, 'blue', .001)
    [(k.cyl((-1.38 + .23 * i, -.17, 1.06), (-1.38 + .23 * i, -.17, 1.34), .042, 'steel', n=32), k.cyl((-1.38 + .23 * i, -.17, 1.34), (-1.38 + .23 * i, -.17, 1.38), .052, 'blue', n=32)) for i in range(13)]; k.box(-1.50, -.21, 1.16, 1.50, -.13, 1.20, 'cast', .003)
    # finger guard of bars, ball table, arms with stops
    [k.cyl((-1.46 + .0915 * i, -.27, .985), (-1.46 + .0915 * i, -.27, 1.18), .006, 'yellow', n=10) for i in range(33)]; k.box(-1.50, -.285, 1.17, 1.50, -.255, 1.20, 'yellow', .003); k.box(-1.50, -.280, .965, 1.50, -.260, .985, 'yellow', .002)
    for x in (-1.40, -.45, .50): k.box(x - .04, -1.0, .80, x + .04, -.34, .885, 'light', .005); [k.spin([(0, .018), (.013, .012), (.018, 0), (0, 0)], (x, -.95 + .12 * i, .885), (0, 0, 1), 'bright', 18) for i in range(5)]; k.tube([(x, -.92, .80), (x, -.26, .44)], .018, 'light', False)
    k.box(1.30, -1.30, .80, 1.42, -.34, .895, 'light', .005); k.box(1.42, -1.30, .84, 1.45, -.34, .93, 'orange', .003); [k.box(1.31, -1.26 + .10 * i, .895, 1.36, -1.258 + .10 * i, .8955, 'black', 0) for i in range(9)]; k.leg(1.36, -1.22, .80, 'grey', .024)
    # control, foot switch, cut sheets behind and blanks in front
    k.box(1.62, -.20, .90, 1.78, .16, 1.44, 'dark', .012); q = k.on('front', 1.70, -.20, 0); q.box(-.06, 1.28, 0, .06, 1.38, .002, 'screen', 0); q.text('850', 0, 1.33, .045, 'go', .003); q.button(-.03, 1.18, 'go', .012); q.button(.03, 1.18, 'white', .012); q.stop(0, 1.04, .022); k.box(.70, -1.10, 0, .96, -.86, .025, 'dark', .004); k.on('top', .83, -.98, .03, tilt=10).box(-.09, -.07, 0, .09, .07, .035, 'yellow', .008); k.box(-1.0, .20, 1.66, .0, .60, 1.90, 'grey', .010); k.motor((.02, .40, 1.80), (1, 0, 0), .12, .40, 'blue')
    k.tube([(-1.0, .30, 1.80), (-1.30, .20, 1.86), (-1.40, .05, 1.70)], .018, 'rubber'); pallet(k, -1.62, -1.42, .9, .44); [k.box(-1.58 + .004 * (i % 3), -1.39, .144 + .006 * i, -.76, -1.01, .149 + .006 * i, 'steel', 0) for i in range(12)]


def m07(k):
    """Waterjet cutter: open tank with slats, plate with cut parts, abrasive hopper, high-pressure pump and control."""
    k.box(-1.50, -.95, .08, 1.10, 1.05, .74, 'light', .012); k.box(-1.44, -.89, .72, 1.04, .99, .742, 'coolant', 0); [k.foot(x, y, .08) for x in (-1.4, 0, 1.0) for y in (-.85, .95)]; f = k.on('front', 0, -.95, 0); f.box(-1.46, .14, 0, 1.06, .20, .004, 'blue', 0); f.text('WATERJET', -.20, .44, .20, 'blue', .001); f.warn(.90, .48, .12); f.warn(-1.30, .48, .12)
    [k.box(-1.40 + .084 * i, -.87, .70, -1.396 + .084 * i, .97, .775, 'cast', 0) for i in range(29)]; [k.box(a, b, .70, c, d, .80, 'steel', .004) for a, b, c, d in ((-1.50, -.95, 1.10, -.89), (-1.50, .99, 1.10, 1.05), (-1.50, -.89, -1.44, .99), (1.04, -.89, 1.10, .99))]
    k.box(-1.28, -.72, .776, .86, .82, .800, 'stone', .001); t = k.on('top', 0, 0, .800)
    for i in range(4):
        for j in range(3):
            x, y = -1.02 + .50 * i, -.44 + .50 * j; g = 7 + 2 * ((i + j) % 2); o = [((.18 if n % 4 in (1, 2) else .145) * math.cos(math.tau * n / (4 * g)) + x, (.18 if n % 4 in (1, 2) else .145) * math.sin(math.tau * n / (4 * g)) + y, 0) for n in range(4 * g)]; t.tube(o + o[:1], .0035, 'light', False); t.tube([(x + .06 * math.cos(math.tau * n / 16), y + .06 * math.sin(math.tau * n / 16), 0) for n in range(17)], .0035, 'light')
    for y in (-1.02, 1.12): k.box(-1.50, y - .05, .70, 1.10, y + .05, .84, 'blue', .008); k.box(-1.48, y - .016, .84, 1.08, y + .016, .87, 'bright', .003)
    # pump unit, hopper, control
    k.box(1.30, .10, .06, 1.86, 1.40, 1.12, 'blue', .014); r = k.on('right', 1.86, 0, 0); r.vent(.24, .24, .68, .80, 10); r.door(.76, .16, 1.32, 1.04, 'blue'); q = k.on('front', 1.58, .10, 0); q.plate(-.18, .80, .36, .18, 'PUMP 3800 BAR'); q.dial(-.10, .60, .06); q.dial(.10, .60, .06); k.tube([(1.50, .80, 1.12), (1.40, .90, 1.70), (1.0, 1.10, 1.90), (.40, 1.14, 1.60)], .012, 'bright')
    k.spin([(0, .0), (.04, .0), (.17, .24), (.17, .60), (0, .60)], (-1.68, .70, .70), (0, 0, 1), 'yellow', 48); [k.box(-1.68 + .13 * a - .015, .70 + .13 * b - .015, 0, -1.68 + .13 * a + .015, .70 + .13 * b + .015, .98, 'grey', .003) for a in (-1, 1) for b in (-1, 1)]; k.on('front', -1.68, .53, 1.12).text('GARNET', 0, 0, .06, 'black', .001)
    k.box(1.36, -1.30, .0, 1.66, -1.0, .02, 'dark', .004); k.box(1.48, -1.18, .02, 1.54, -1.12, 1.0, 'grey', .004); k.box(1.28, -1.24, 1.0, 1.74, -1.10, 1.42, 'dark', .012); q = k.on('front', 1.51, -1.24, 0); q.box(-.19, 1.18, 0, .19, 1.39, .002, 'screen', 0); [q.cyl((-.10 + .12 * i, 1.285, .002), (-.10 + .12 * i, 1.285, .003), .04, 'shine', n=28, bevel=0) for i in range(2)]; [q.button(-.15 + .06 * i, 1.08, m, .013) for i, m in enumerate(('go', 'yellow', 'white'))]; q.stop(.14, 1.08, .024)
    k.box(-1.86, -.60, .0, -1.56, -.10, .50, 'grey', .008); k.box(-1.84, -.58, .46, -1.58, -.12, .505, 'wood', 0)


def m11(k):
    """Folding machine: clamping beam in segments, swinging apron, back table with a panel, foot rail and control on its arm."""
    side = [(-.24, 0), (.66, 0), (.66, 1.02), (.40, 1.52), (-.04, 1.52), (-.24, 1.28), (-.24, 1.06), (-.02, 1.0), (-.02, .92), (-.24, .84)]
    for x in (-1.60, 1.50): k.on('right', x, 0, 0).slab(side, 0, .10, 'green', .010)
    k.box(-1.50, -.06, .10, 1.50, .16, .86, 'green', .010); k.box(-1.50, -.10, .86, 1.50, .14, .93, 'cast', .005); k.box(-1.68, -.34, .0, 1.68, .74, .05, 'dark', .006); k.box(-1.50, .16, .86, 1.50, .98, .90, 'light', .005); [k.leg(x, .90, .86, 'grey', .024) for x in (-1.4, 0, 1.4)]; [k.box(x, .18, .899, x + .02, .96, .9012, 'black', 0) for x in (-1.0, -.5, 0, .5, 1.0)]
    k.box(-1.50, .02, 1.22, 1.50, .30, 1.48, 'green', .012); f = k.on('front', 0, .02, 0); f.text('FOLDER 3 M', 0, 1.37, .11, 'white', .001); f.box(-1.48, 1.24, 0, 1.48, 1.27, .004, 'yellow', 0)
    [k.motor((x, .16, 1.48), (0, 0, 1), .08, .22, 'grey') for x in (-1.3, 1.3)]; k.cyl((-1.50, -.44, .14), (1.50, -.44, .14), .025, 'yellow'); [k.box(x - .02, -.46, .10, x + .02, -.10, .13, 'yellow', .003) for x in (-1.4, 0, 1.4)]
    # control on its arm, profiles on a trolley, angle gauge
    k.tube([(1.55, .20, 1.50), (1.55, .10, 1.80), (1.60, -.30, 1.84), (1.60, -.44, 1.70)], .024, 'light'); k.box(1.40, -.50, 1.28, 1.80, -.40, 1.70, 'dark', .012); q = k.on('front', 1.60, -.50, 0); q.box(-.16, 1.44, 0, .16, 1.66, .002, 'screen', 0); q.tube([(-.10, 1.50, .003), (.02, 1.50, .003), (.02, 1.60, .003), (.10, 1.60, .003)], .004, 'go', False); [q.button(-.12 + .06 * i, 1.36, m, .013) for i, m in enumerate(('go', 'white', 'red'))]; q.stop(.12, 1.36, .020)
    k.box(-1.50, -.98, .12, -.30, -.60, .16, 'orange', .005); [k.cyl((x, y - .02, .06), (x, y + .02, .06), .055, 'rubber') for x in (-1.40, -.40) for y in (-.92, -.66)]
    for i in range(5): x, z = -1.44 + .012 * i, .165 + .05 * i; r = k.on('right', x, 0, 0); r.slab([(-.92, z), (-.66, z), (-.66, z + .12), (-.664, z + .12), (-.664, z + .004), (-.916, z + .004), (-.916, z + .12), (-.92, z + .12)], 0, 1.08, 'steel', 0)


def m14(k):
    """Stamping press: tall frame with four columns, slide, bolster with a progressive die, strip feed, scrap chute, parts belt, cabinet."""
    k.box(-1.05, -.62, .0, 1.05, .76, .12, 'dark', .012); k.box(-.95, -.52, .12, .95, .66, .70, 'blue', .016); k.box(-.90, -.48, .70, .90, .62, .86, 'cast', .010); [k.box(x, -.485, .845, x + .026, .625, .8615, 'black', 0) for x in (-.7, -.42, .39, .67)]
    for x in (-.95, .69):
        for y in (-.52, .40): k.box(x, y, .70, x + .26, y + .26, 2.10, 'blue', .014)
    k.box(-1.0, -.58, 2.10, 1.0, .72, 2.90, 'blue', .022); f = k.on('front', 0, -.58, 0); f.text('250 T', -.45, 2.56, .26, 'white', .001); f.vent(.20, 2.34, .84, 2.74, 9); f.box(-.98, 2.14, 0, .98, 2.20, .004, 'yellow', 0); f.warn(-.86, 2.36, .13); r = k.on('right', 1.0, .10, 2.50); r.cyl((0, 0, 0), (0, 0, .10), .42, 'yellow', n=72, bevel=.012); r.vent(-.2, -.2, .2, .2, 6); k.box(-.40, -.30, 2.90, .40, .40, 3.06, 'grey', .014); k.motor((-.70, .20, 3.02), (1, 0, 0), .11, .34, 'grey')
    # lower die, strip and its feeder at the left
    k.box(-.60, -.26, .86, .60, .34, .98, 'steel', .005); k.box(-.52, -.18, .98, .52, .26, 1.03, 'dark', .003); [k.cyl((x, y, .98), (x, y, 1.40), .026, 'bright') for x in (-.54, .54) for y in (-.18, .26)]; k.box(-1.90, -.08, 1.034, .72, .16, 1.038, 'bright', 0); t = k.on('top', 0, 0, 1.038); [t.cyl((-.45 + .15 * i, .04, 0), (-.45 + .15 * i, .04, .0008), .02 + .007 * i, 'black', n=26, bevel=0) for i in range(6)]
    k.box(-1.70, -.26, .06, -1.16, .34, .92, 'light', .012); k.box(-1.66, -.22, .92, -1.20, .30, .97, 'cast', .005); [k.cyl((x, -.18, z), (x, .26, z), .05, 'bright') for x in (-1.55, -1.32) for z in (.98, 1.092)]; k.box(-1.68, -.24, 1.15, -1.18, .32, 1.24, 'light', .008); k.on('front', -1.43, -.26, .60).plate(-.14, 0, .28, .14, 'FEED 80 MM')
    # parts belt out at the right with stamped cups, bin, light curtain, two-hand post, cabinet
    k.box(1.06, -.16, .74, 1.90, .22, .80, 'rubber', .010); [k.box(1.06, y, .72, 1.90, y + .025, .83, 'light', .003) for y in (-.185, .22)]; [k.leg(1.82, y, .74, 'grey', .020) for y in (-.15, .22)]; tote(k, 1.56, -.80, .40, .46, .34, 'blue'); g = random.Random(3); [k.spin([(0, .02), (.03, .02), (.036, 0), (.05, 0)], (g.uniform(1.62, 1.90), g.uniform(-.74, -.42), g.uniform(.24, .31)), (g.uniform(-.6, .6), g.uniform(-.6, .6), 1), 'bright', 24) for i in range(34)]
    for x in (-.88, .88): k.box(x - .025, -.68, .86, x + .025, -.63, 1.90, 'yellow', .005); k.on('front', x, -.68, 0).box(-.011, .90, 0, .011, 1.86, .001, 'black', 0)
    k.box(-.16, -.96, .0, .16, -.74, .02, 'dark', .004); k.box(-.03, -.88, .02, .03, -.82, .90, 'grey', .004); c = k.on('top', 0, -.88, .94, tilt=18); c.box(-.26, -.08, -.05, .26, .08, .03, 'yellow', .014); [(c.cyl((x, 0, .03), (x, 0, .045), .030, 'black'), c.spin([(0, .062), (.02, .060), (.026, .052), (.026, .040), (0, .040)], (x, 0, 0), (0, 0, 1), 'go', 32)) for x in (-.18, .18)]; c.on('top', 0, 0, .03).stop(0, 0, .024)
    k.box(1.20, .44, .0, 1.80, .80, 1.80, 'light', .012); d = k.on('front', 1.50, .44, 0); d.door(-.26, .10, .26, 1.74, 'light'); d.box(-.16, 1.34, .016, .10, 1.52, .018, 'screen', 0); d.text('45/MIN', -.03, 1.43, .06, 'go', .019)


def m16(k):
    """Tube bender: long bed with the carriage, bend head with its die, tubes on a rack, bent tubes on a stand, control."""
    k.box(-1.60, -.26, .10, 1.10, .26, .78, 'orange', .014); [k.box(x, -.32, 0, x + .34, .32, .10, 'dark', .006) for x in (-1.56, -.40, .70)]; [k.box(-1.56, y - .025, .78, .70, y + .025, .82, 'bright', .003) for y in (-.17, .17)]; f = k.on('front', 0, -.26, 0); f.text('TUBE BENDER 65', -.55, .48, .16, 'white', .001); f.door(.30, .16, .72, .70, 'orange'); f.box(-1.58, .70, 0, 1.08, .74, .004, 'dark', 0)
    k.box(.70, -.34, .78, 1.24, .30, .94, 'grey', .012); k.cyl((.98, -.10, .94), (.98, -.10, 1.0), .19, 'cast', n=60); k.box(.62, .02, .94, .92, .16, 1.10, 'steel', .006); k.box(.60, .16, .94, .94, .24, 1.06, 'blue', .008); k.cyl((.60, .20, 1.0), (.40, .20, 1.0), .035, 'bright')
    # rack behind with straight tubes, stand in front with bent ones
    for x in (-1.40, .30): k.box(x - .03, .50, 0, x + .03, .56, 1.24, 'grey', .004); k.box(x - .03, .40, 0, x + .03, .88, .04, 'grey', .004); [k.box(x - .02, .54, z, x + .02, .84, z + .035, 'grey', .003) for z in (.44, .80, 1.12)]
    [k.cyl((-1.62 + .03 * (i % 4), .60 + .052 * (i % 5), z + .060 + .046 * (i // 5)), (.62 + .03 * (i % 4), .60 + .052 * (i % 5), z + .060 + .046 * (i // 5)), .024, m, n=22) for z, m in ((.44, 'steel'), (.80, 'bright'), (1.12, 'copper')) for i in range(9)]
    k.box(-1.30, -.92, 0, .10, -.52, .03, 'dark', .004); [k.box(x, -.90, .03, x + .04, -.54, .62, 'grey', .004) for x in (-1.26, .02)]; k.box(-1.26, -.74, .60, .06, -.70, .64, 'grey', .004); [k.tube([(-1.16 + .13 * i, -.96, .30), (-1.16 + .13 * i, -.90, .62), (-1.16 + .13 * i, -.72, .675), (-1.16 + .13 * i, -.54, .62), (-1.16 + .13 * i, -.48, .30)], .022, 'bright') for i in range(9)]
    k.box(1.42, -.66, .0, 1.78, -.40, .94, 'light', .012); k.box(1.42, -.56, .94, 1.78, -.46, 1.34, 'dark', .012); q = k.on('front', 1.60, -.56, 0); q.box(-.15, 1.10, 0, .15, 1.31, .002, 'screen', 0); q.tube([(-.10, 1.15, .003), (.0, 1.15, .003), (.05, 1.20, .003), (.05, 1.28, .003)], .005, 'go'); c = k.on('top', 1.60, -.61, .94); [c.button(-.12 + .06 * i, 0, m, .012) for i, m in enumerate(('go', 'white', 'yellow'))]; c.stop(.12, 0, .020)


def m17(k):
    """Section bender: three rolls on an upright body, a curved channel in them, side rollers, pedals and control stand."""
    k.box(-.52, -.06, .06, .52, .62, 1.36, 'blue', .018); k.box(-.62, -.30, .0, .62, .70, .06, 'dark', .008); f = k.on('front', 0, -.06, 0); f.plate(-.16, .16, .32, .14, 'SECTION BENDER'); f.warn(-.40, .24, .10); f.warn(.40, .24, .10); f.box(-.14, .96, 0, .14, 1.34, .02, 'cast', .006); k.box(-.18, .02, 1.36, .18, .40, 1.46, 'grey', .010); k.cyl((0, .20, 1.46), (0, .20, 1.66), .09, 'grey', n=44); r = k.on('right', .52, 0, 0); r.vent(.10, .20, .50, .60, 9); r.door(.08, .70, .54, 1.26, 'blue')
    for x in (-.32, .32): k.on('front', x, -.06, .74).cyl((0, 0, 0), (0, 0, .05), .17, 'cast', n=52); k.box(x + (.16 if x > 0 else -.24), -.24, .80, x + (.24 if x > 0 else -.16), -.06, .98, 'grey', .006); k.cyl((x + (.20 if x > 0 else -.20), -.20, .98), (x + (.20 if x > 0 else -.20), -.20, 1.06), .045, 'bright', n=30)
    # bent rings leaning on the side, straight bars, pedals, control
    [k.on('left', -.62 - .05 * i, .20, .42).tube([(.38 * math.cos(a), .38 * math.sin(a), 0) for a in [math.tau * j / 28 for j in range(29)]], .022, ('steel', 'bright', 'steel')[i]) for i in range(3)]; k.box(-.86, .06, 0, -.54, .34, .06, 'wood', .004)
    k.box(.10, -.72, .0, .56, -.46, .02, 'dark', .004); [k.on('top', x, -.59, .02, tilt=12).box(-.07, -.08, 0, .07, .08, .03, m, .006) for x, m in ((.22, 'yellow'), (.44, 'black'))]; k.box(.70, -.40, .0, .92, -.18, .02, 'dark', .003); k.box(.78, -.32, .02, .84, -.26, 1.0, 'grey', .004); k.box(.66, -.36, 1.0, .96, -.24, 1.32, 'dark', .012); q = k.on('front', .81, -.36, 0); q.box(-.11, 1.19, 0, .11, 1.30, .002, 'screen', 0); q.text('R 750', 0, 1.245, .05, 'go', .003); [q.button(-.08 + .055 * i, 1.10, m, .012) for i, m in enumerate(('go', 'white', 'yellow'))]; q.stop(.09, 1.10, .018)


def m19(k):
    """Swaging machine: round head with its dies, feed slide with a tube, oil pan, tubes before and after."""
    k.box(-.70, -.24, .08, .60, .34, .72, 'green', .014); [k.foot(x, y, .08) for x in (-.6, .5) for y in (-.16, .26)]; k.box(-.76, -.32, .72, .66, .42, .77, 'cast', .010); f = k.on('front', 0, -.24, 0); f.door(-.62, .14, -.10, .66, 'green'); f.vent(.06, .20, .46, .46, 7); f.plate(.10, .54, .32, .12, 'SWAGER 40')
    k.cyl((.14, .06, 1.08), (.52, .06, 1.08), .32, 'green', n=72, bevel=.014); k.cyl((.10, .06, 1.08), (.14, .06, 1.08), .26, 'steel', n=64); l = k.on('left', .10, .06, 1.08); [l.bolt(-.22 * math.cos(a), .22 * math.sin(a), .013) for a in [math.tau * i / 8 for i in range(8)]]; k.box(.18, -.16, .77, .48, .28, .84, 'cast', .008); k.cyl((.52, .06, 1.08), (.60, .06, 1.08), .12, 'dark', n=44); k.box(.30, .30, .77, .60, .42, 1.30, 'grey', .010); k.motor((.34, .36, 1.40), (1, 0, 0), .09, .32, 'blue')
    [k.box(-.66, y - .02, .77, .06, y + .02, .81, 'bright', .003) for y in (-.06, .18)]
    # trays: plain tubes left, swaged ends right; control post
    k.box(-.72, -.76, .56, .02, -.40, .58, 'light', .003); [k.leg(x, y, .56, 'grey', .014) for x in (-.68, -.02) for y in (-.72, -.44)]; [k.cyl((-.66, -.72 + .046 * i, .602), (-.10, -.72 + .046 * i, .602), .020, 'bright', n=20) for i in range(7)]; tote(k, .14, -.78, .48, .36, .34, 'blue'); [(k.cyl((.20 + .055 * (i % 7), -.72 + .10 * (i // 7), .10), (.20 + .055 * (i % 7), -.72 + .10 * (i // 7), .40), .020, 'bright', n=18), k.cyl((.20 + .055 * (i % 7), -.72 + .10 * (i // 7), .40), (.20 + .055 * (i % 7), -.72 + .10 * (i // 7), .48), .020, 'bright', r2=.011, n=18)) for i in range(21)]
    k.box(.72, -.30, .0, .92, -.10, .02, 'dark', .003); k.box(.79, -.23, .02, .85, -.17, .98, 'grey', .004); k.box(.70, -.28, .98, .94, -.12, 1.28, 'dark', .012); q = k.on('front', .82, -.28, 0); q.box(-.09, 1.18, 0, .09, 1.26, .002, 'screen', 0); q.text('12.0', 0, 1.22, .045, 'go', .003); q.button(-.05, 1.08, 'go', .013); q.button(.0, 1.08, 'white', .013); q.stop(.06, 1.08, .017)


def m21(k):
    """Horizontal machining centre: tall cabin with a window, pallet changer with a loaded tombstone, tool magazine, chip conveyor."""
    k.box(-1.70, -.40, .06, 1.10, 1.70, .20, 'dark', .008); k.box(-1.66, -.36, .20, 1.06, 1.66, .80, 'white', .012); k.box(-1.66, .60, .80, 1.06, 1.66, 2.36, 'white', .010); k.box(-1.66, -.36, 2.20, 1.06, .60, 2.36, 'white', .008); [k.box(x, -.28, .80, x + .08, .60, 2.20, 'white', .004) for x in (-1.66, .98)]; [k.box(a, -.36, .80, b, -.28, 2.20, 'white', .004) for a, b in ((-1.66, -1.40), (-.30, -.10), (.86, 1.06))]; [k.box(-1.40, -.36, a, -.30, -.28, b, 'blue', .004) for a, b in ((.80, 1.0), (1.86, 2.20))]; [k.box(-.10, -.36, a, .86, -.28, b, 'blue', .004) for a, b in ((.80, 1.0), (1.86, 2.20))]
    f = k.on('front', 0, -.36, 0); f.text('HMC 500', -.85, 2.03, .16, 'white', .001); f.box(-1.64, .30, 0, 1.04, .35, .004, 'blue', 0); f.warn(.70, 2.03, .13); f.vent(.20, .42, .90, .70, 7); k.box(-1.56, .56, 2.08, .96, .60, 2.16, 'glow', 0); k.box(-1.58, -.28, .80, .98, .60, .82, 'steel', 0)
    # pallet changer in front: guard ring, tombstone with parts
    k.cyl((-.85, -1.05, .0), (-.85, -1.05, .56), .56, 'grey', n=80, bevel=.012); k.cyl((-.85, -1.05, .56), (-.85, -1.05, .60), .60, 'cast', n=80); k.box(-1.15, -1.35, .60, -.55, -.75, .68, 'steel', .005)
    k.box(-1.03, -1.23, .68, -.67, -.87, 1.34, 'cast', .008); [[k.box(-1.0 + .19 * i, -1.32, .74 + .20 * j, -.86 + .19 * i, -1.23, .88 + .20 * j, 'bright', .005) for i in range(2)] for j in range(3)]; r = k.on('right', -.67, 0, 0); [[r.box(-1.20 + .19 * i, .74 + .20 * j, 0, -1.06 + .19 * i, .88 + .20 * j, .09, 'bright', .005) for i in range(2)] for j in range(3)]; l = k.on('left', -1.03, 0, 0); [[l.box(.90 + .19 * i, .74 + .20 * j, 0, 1.04 + .19 * i, .88 + .20 * j, .09, 'bright', .005) for i in range(2)] for j in range(3)]
    for x in (-1.55, -.15): k.box(x - .025, -1.72, 0, x + .025, -1.67, 1.10, 'yellow', .005); [k.box(x - .015, -1.70, z, x + .015, -.40, z + .04, 'yellow', .003) for z in (.52, 1.04)]
    # control, magazine on the right, conveyor and bin, stack light
    k.box(.20, -.52, 1.0, .72, -.40, 1.76, 'dark', .014); q = k.on('front', .46, -.52, 0); q.box(-.20, 1.46, 0, .20, 1.72, .002, 'screen', 0); [q.box(-.18, 1.68 - .03 * i, .002, -.04 + .04 * (i * 5 % 4), 1.69 - .03 * i, .003, 'go' if i == 2 else 'shine', 0) for i in range(7)]; [q.box(-.20 + .042 * i, 1.24 + .042 * j, 0, -.168 + .042 * i, 1.272 + .042 * j, .006, 'light' if (i * j) % 4 else 'yellow', .002) for i in range(10) for j in range(4)]; q.stop(-.14, 1.11, .026); q.button(.04, 1.11, 'go', .016); q.button(.12, 1.11, 'red', .016)
    k.box(1.06, .60, .20, 1.56, 1.60, 2.10, 'white', .012); r = k.on('right', 1.56, 1.10, 1.30); r.cyl((0, 0, 0), (0, 0, .02), .42, 'dark', n=72); [r.cyl((.34 * math.cos(a), .34 * math.sin(a), .02), (.34 * math.cos(a), .34 * math.sin(a), .05), .035, ('bright', 'orange')[i % 5 == 0], n=20) for i, a in enumerate([math.tau * i / 18 for i in range(18)])]; r.cyl((0, 0, .02), (0, 0, .06), .12, 'steel', n=40)
    c = k.on('front', 0, 1.20, 0); c.slab([(-1.66, .24), (-1.72, .24), (-1.86, .90), (-1.98, .90), (-1.98, 1.04), (-1.78, 1.04), (-1.70, .46), (-1.66, .46)], -.18, .18, 'grey', .006); tote(k, -2.0, .30, .32, .60, .50, 'green'); k.box(-1.98, .32, .10, -1.70, .88, .44, 'dark', 0); k.swarf(-1.97, .34, -1.71, .86, .45, 80, 7)
    k.cyl((.90, .50, 2.36), (.90, .50, 2.44), .02, 'dark'); [k.cyl((.90, .50, 2.44 + .08 * i), (.90, .50, 2.515 + .08 * i), .042, m) for i, m in enumerate(('go', 'yellow', 'red'))]


def m24(k):
    """Manual lathe: headstock with levers, chuck guard, bed with its gap, tailstock, drip tray, tool board behind."""
    k.box(-.92, -.26, .06, -.42, .34, .74, 'green', .012); k.box(.42, -.26, .06, .90, .34, .74, 'green', .012); k.box(-.96, -.34, .70, .94, .42, .76, 'dark', .008); k.box(-.40, -.10, .76, .92, .24, .92, 'cast', .010); [k.box(-.40, y, .92, .92, y + .035, .945, 'bright', .003) for y in (-.08, .185)]; f = k.on('front', 0, -.26, 0); f.door(-.88, .12, -.46, .66, 'green'); f.door(.46, .12, .86, .66, 'green')
    k.box(-.92, -.16, .76, -.42, .32, 1.34, 'green', .020); f = k.on('front', -.67, -.16, 0); f.plate(-.20, 1.18, .24, .11, 'LATHE 400'); [(f.cyl((x, 1.06, 0), (x, 1.06, .03), .032, 'cast', n=30), f.cyl((x, 1.06, .02), (x + .05, 1.13, .05), .007, 'bright', n=12), f.cyl((x + .05, 1.13, .05), (x + .056, 1.138, .053), .014, 'black', n=16)) for x in (-.15, .0, .14)]; [f.button(-.18 + .06 * i, .92, m, .012) for i, m in enumerate(('go', 'red'))]; f.stop(.15, .92, .020)
    [k.cyl((-.40, y, z), (.90, y, z), .011, 'bright', n=20) for y, z in ((-.14, .84), (-.145, .80))]; k.box(.62, -.04, .945, .88, .18, 1.12, 'green', .012); k.cyl((.56, .07, 1.12), (.90, .07, 1.12), .05, 'green', n=36); k.cyl((.50, .07, 1.12), (.56, .07, 1.12), .024, 'bright'); k.on('right', .90, .07, 1.12).wheel(0, 0, .085, .03)
    # board behind with tools, lamp, bars
    [k.box(x - .02, .40, .74, x + .02, .44, 1.86, 'grey', .003) for x in (-.80, .80)]; k.box(-.84, .385, 1.36, .84, .40, 1.86, 'light', .003); p = k.on('front', 0, .385, 0); p.dots(-.81, 1.39, .82, 1.84, .03, .005); [p.spanner(-.74 + .06 * i, 1.80, .30 - .025 * i) for i in range(6)]; [p.cyl((-.30 + .10 * i, 1.62, 0), (-.30 + .10 * i, 1.62, .10), .032, 'steel', n=24) for i in range(5)]; [p.driver(.32 + .05 * i, 1.80, .22 - .015 * i, m) for i, m in enumerate(('red', 'yellow', 'blue', 'red'))]
    k.tube([(-.50, .30, 1.34), (-.48, .26, 1.66), (-.30, .0, 1.62), (-.22, -.06, 1.50)], .010, 'dark'); k.spin([(.012, .05), (.05, 0), (.055, 0), (.016, .055)], (-.22, -.07, 1.45), (0, .2, 1), 'cream', 32); k.swarf(-.36, -.30, .40, -.12, .762, 70, 5); k.box(-.90, -.84, 0, -.40, -.60, .10, 'wood', .006); k.box(-.38, -.62, .0, .60, -.40, .03, 'wood', .004)


def m27(k):
    """Surface grinder: column with the wheel head, long table with a magnetic chuck, splash guards, coolant with its paper filter."""
    k.box(-.56, -.36, .06, .56, .60, .72, 'cream', .016); [k.foot(x, y, .06) for x in (-.48, .48) for y in (-.28, .52)]; k.box(-.26, .22, .72, .26, .62, 1.86, 'cream', .018); f = k.on('front', 0, -.36, 0); f.wheel(-.24, .52, .10, .04); f.wheel(.18, .52, .10, .04); f.plate(-.10, .20, .22, .10, 'GRINDER 450'); k.box(-.24, .20, 1.84, .24, .60, 1.92, 'grey', .010)
    k.box(.56, .10, .06, .92, .56, .52, 'blue', .012); k.motor((.74, .24, .52), (0, 0, 1), .07, .22, 'grey'); k.box(.58, .30, .56, .90, .54, .62, 'light', .004); k.cyl((.58, .42, .70), (.90, .42, .70), .06, 'white', n=36); k.tube([(.70, .16, .60), (.62, .10, 1.0), (.40, .20, 1.40), (.24, .10, 1.36)], .014, 'dark')
    k.box(-.92, .16, .06, -.60, .56, 1.24, 'light', .012); q = k.on('front', -.76, .16, 0); q.door(-.13, .10, .13, .82, 'light'); q.box(-.10, 1.08, 0, .10, 1.18, .002, 'screen', 0); q.text('0.005', 0, 1.13, .045, 'go', .003); [q.button(-.07 + .055 * i, .98, m, .012) for i, m in enumerate(('go', 'white', 'red'))]; q.stop(.09, .98, .017)
    k.box(-.90, -.78, .56, -.42, -.44, .59, 'light', .003); [k.leg(x, y, .56, 'grey', .014) for x in (-.86, -.46) for y in (-.74, -.48)]; [k.box(-.86 + .14 * (i % 3), -.74 + .15 * (i // 3), .59, -.75 + .14 * (i % 3), -.62 + .15 * (i // 3), .63, 'bright', .002) for i in range(6)]


def m28(k):
    """Wire EDM: dielectric tank with its window, upper arm with the guide, wire spool, filters and a tall control."""
    k.box(-.72, -.36, .06, .40, .56, .66, 'white', .014); [k.foot(x, y, .06) for x in (-.62, .30) for y in (-.28, .48)]; k.box(-.72, .30, .66, .40, .56, 1.76, 'white', .012); k.box(-.40, -.06, 1.46, .10, .30, 1.76, 'white', .014); f = k.on('front', 0, -.36, 0); f.vent(.10, .16, .34, .40, 6); f.box(-.70, .52, 0, .38, .58, .004, 'blue', 0); f.text('WIRE EDM', -.36, .34, .11, 'blue', .001)
    # tank: frame of low walls, water, clamp frame with the work
    [k.box(*a, 'steel', .003) for a in ((-.70, -.34, .66, .38, -.32, .98), (-.70, -.32, .66, -.68, .28, .98), (.36, -.32, .66, .38, .28, .98))]; k.box(-.68, -.32, .66, .36, .30, .90, 'coolant', 0); [k.box(-.62, y, .92, .30, y + .06, .96, 'steel', .003) for y in (-.26, .20)]; k.box(-.42, -.22, .955, .10, .22, .985, 'dark', .002); [k.box(x, y, .96, x + .08, y + .05, 1.0, 'brass', .003) for x in (-.40, .0) for y in (-.255, .205)]
    t = k.on('top', 0, 0, .985); o = [((.155 if n % 4 in (1, 2) else .125) * math.cos(math.tau * n / 48) - .16, (.155 if n % 4 in (1, 2) else .125) * math.sin(math.tau * n / 48), 0) for n in range(48)]; t.tube(o + o[:1], .0022, 'bright', False); t.cyl((-.16, 0, 0), (-.16, 0, .0008), .045, 'black', n=30, bevel=0)
    r = k.on('left', -.72, .43, 1.42); r.spin([(0, 0), (.13, 0), (.13, .006), (.10, .006), (.10, .05), (.13, .05), (.13, .056), (0, .056)], (0, 0, 0), (0, 0, 1), 'dark', 48); r.cyl((0, 0, .008), (0, 0, .048), .108, 'brass', n=44)
    k.box(.50, -.28, .06, .92, .12, 1.62, 'white', .014); q = k.on('front', .71, -.28, 0); q.box(-.17, 1.18, 0, .17, 1.52, .002, 'screen', 0); [q.box(-.14, 1.46 - .03 * i, .002, -.02 + .03 * (i * 3 % 4), 1.47 - .03 * i, .003, 'go' if i == 1 else 'shine', 0) for i in range(8)]; [q.box(-.16 + .034 * i, .98 + .034 * j, 0, -.134 + .034 * i, 1.006 + .034 * j, .006, 'dark', .001) for i in range(9) for j in range(4)]; q.stop(.12, .88, .022); q.button(-.12, .88, 'go', .014); q.door(-.17, .14, .17, .78, 'white')
    k.box(.50, .22, .06, .92, .62, .50, 'grey', .010); [k.cyl((.61 + .20 * i, .42, .50), (.61 + .20 * i, .42, .94), .085, 'white', n=40, bevel=.012) for i in range(2)]; [k.cyl((.61 + .20 * i, .42, .94), (.61 + .20 * i, .42, .97), .09, 'blue', n=40) for i in range(2)]; k.tube([(.61, .42, .97), (.56, .44, 1.14), (.42, .44, 1.10)], .016, 'coolant')


def m34(k):
    """Seam welder: two copper wheels on heavy arms, a can body between them, transformer, water lines and pedal."""
    k.box(-.40, .0, .06, .40, .74, 1.72, 'orange', .018); k.box(-.48, -.08, .0, .48, .80, .06, 'dark', .008); f = k.on('front', 0, .0, 0); f.box(-.38, 1.52, 0, .38, 1.68, .004, 'dark', 0); f.text('SEAM WELDER', 0, 1.60, .070, 'white', .005); f.vent(-.26, .14, .26, .36, 6); r = k.on('right', .40, 0, 0); r.door(.08, .14, .66, 1.46, 'orange'); r.warn(.37, 1.10, .12)
    k.box(-.13, -.62, .62, .13, .04, .78, 'cast', .012); k.box(-.05, -.62, .56, .05, .0, .64, 'copper', .004); [k.tube([(x, .02, .52), (x, -.20, .46), (x, -.44, .52), (x * .6, -.56, .60)], .010, m) for x, m in ((-.08, 'coolant'), (.08, 'red'))]
    k.box(.50, -.06, .06, .86, .56, 1.12, 'light', .012); q = k.on('front', .68, -.06, 0); q.door(-.15, .12, .15, .72, 'light'); q.box(-.13, .92, 0, .13, 1.06, .002, 'screen', 0); q.text('9.5 kA', 0, .99, .055, 'go', .003); [q.button(-.09 + .06 * i, .82, m, .013) for i, m in enumerate(('go', 'white', 'red'))]; q.stop(.10, .82, .018)
    tote(k, -.92, -.10, .42, .60, .26, 'grey'); [k.on('top', -.81 + .19 * (i % 2), .06 + .19 * (i // 2), .02).spin([(.080, 0), (.083, 0), (.083, .44), (.080, .44), (.080, 0)], (0, 0, 0), (0, 0, 1), 'steel', 36) for i in range(6)]
    k.box(-.36, -.92, .0, -.06, -.70, .02, 'dark', .004); k.on('top', -.21, -.81, .02, tilt=12).box(-.09, -.07, 0, .09, .07, .035, 'yellow', .007); k.tube([(-.21, -.70, .02), (-.18, -.40, .02), (-.10, -.08, .04)], .009, 'rubber')


def m35(k):
    """Stud welder: slotted table with a panel and rows of studs, gun on its stand, power unit, feeder bowl."""
    bench(k, 1.50, .92, .82, 'blue', 'cast', .05); k.on('top', 0, 0, .82).dots(-.68, -.40, .70, .42, .10, .012); k.box(-.68, -.36, .25, .68, .38, .268, 'light', .003); [k.box(-.62 + .44 * i, -.28, .268, -.24 + .44 * i, .28, .44 + .05 * (i % 2), ('card', 'grey', 'card')[i], .005) for i in range(3)]
    k.box(-.56, -.36, .822, .40, .22, .828, 'steel', .0006); [(k.box(x - .03, y - .03, .82, x + .03, y + .03, .85, 'red', .004), k.cyl((x, y, .85), (x, y, .90), .010, 'bright', n=16)) for x, y in ((-.60, -.30), (-.60, .16), (.44, -.30), (.44, .16))]; [k.box(-.52 + .12 * i, .215, .828, -.518 + .12 * i, .22, .829, 'black', 0) for i in range(8)]
    k.box(.78, -.40, .06, 1.0, .30, .10, 'dark', .004); k.box(.76, -.36, .10, 1.0, .26, .72, 'yellow', .014); q = k.on('front', .88, -.36, 0); q.box(-.09, .52, 0, .09, .68, .005, 'dark', .003); q.text('M8', 0, .60, .06, 'go', .006); [q.cyl((x, .22, 0), (x, .22, .03), .024, 'black') for x in (-.05, .05)]; r = k.on('right', 1.0, 0, 0); r.vent(-.24, .20, .16, .50, 9); r.text('STUD 1200', -.05, .60, .07, 'dark', .001)
    k.spin([(0, .01), (.14, .01), (.16, .10), (.167, .10), (.147, 0), (0, 0)], (.60, .28, .84), (0, 0, 1), 'steel', 48); g = random.Random(9); [k.cyl(Vector((x, y, .862)), Vector((x + g.uniform(-.03, .03), y + g.uniform(-.03, .03), .875)), .005, 'copper', n=8) for x, y in [(.60 + g.uniform(-.09, .09), .28 + g.uniform(-.09, .09)) for _ in range(40)]]
    k.box(-.70, .34, .82, -.66, .38, 1.62, 'grey', .003); k.box(.40, .34, .82, .44, .38, 1.62, 'grey', .003); k.box(-.70, .34, 1.58, .44, .38, 1.62, 'grey', .003); k.box(-.66, .35, 1.16, .40, .362, 1.56, 'light', .003); p = k.on('front', 0, .35, 0); p.box(-.58, 1.22, 0, -.10, 1.50, .0015, 'white', 0); [p.cyl((-.52 + .09 * i, 1.28 + .08 * j, .0015), (-.52 + .09 * i, 1.28 + .08 * j, .002), .012, 'blue', n=16, bevel=0) for i in range(5) for j in range(3)]; p.warn(.05, 1.36, .10); p.warn(.24, 1.36, .10)


def m37(k):
    """Brazing station: firebrick hearth with a copper manifold, torch, two bottles on a cart, flux and rods, hood above."""
    bench(k, 1.50, .74, .80, 'grey', 'steel', .04); k.box(-.68, -.28, .25, .68, .30, .268, 'light', .003); [k.box(-.42 + .23 * i, -.24 + .115 * j, .80, -.195 + .23 * i, -.13 + .115 * j, .862, 'card', .004) for i in range(3) for j in range(4)]; [k.box(-.42 + .23 * i, .22, .80, -.195 + .23 * i, .28, .975, 'card', .004) for i in range(3)]; [k.box(-.42 + .23 * i, .22, .98, -.195 + .23 * i, .28, 1.09, 'card', .004) for i in range(3)]
    # copper manifold on the bricks
    k.cyl((-.34, .02, .905), (.20, .02, .905), .026, 'copper', n=36); [k.cyl((-.28 + .14 * i, .02, .905), (-.28 + .14 * i, -.17, .905), .014, 'copper', n=26) for i in range(4)]; [k.cyl((-.28 + .14 * i, -.012, .905), (-.28 + .14 * i, -.020, .905), .018, 'brass', n=24, bevel=0) for i in range(4)]; [k.cyl((-.28 + .14 * i, -.17, .905), (-.28 + .14 * i, -.21, .905), .019, 'brass', n=6) for i in range(4)]
    k.box(.36, -.30, .80, .70, -.02, .803, 'mat', .001); k.cyl((.44, -.08, .80), (.44, -.08, .87), .04, 'white', n=36); k.cyl((.44, -.08, .87), (.44, -.08, .885), .042, 'blue', n=36); k.cyl((.55, -.07, .80), (.55, -.07, .83), .05, 'steel', n=36); k.cyl((.55, -.07, .828), (.55, -.07, .831), .044, 'white', n=36, bevel=0); [k.cyl((.40 + .02 * i, -.26, .806), (.62 + .02 * i, -.20, .806), .0022, 'brass' if i % 2 else 'copper', n=8, bevel=0) for i in range(6)]
    k.box(-.70, -.30, .80, -.50, .24, .83, 'grey', .003); [k.cyl((-.60, -.22 + .15 * i, .83), (-.60, -.22 + .15 * i, .89), .055, 'copper', n=36) for i in range(3)]; tote(k.shift(0, 0, .268), -.62, -.24, .56, .46, .26, 'red'); tote(k.shift(0, 0, .268), .08, -.24, .52, .46, .26, 'grey')
    # hood and duct, bottles on the cart
    [k.box(x - .016, .30, .80, x + .016, .33, 1.86, 'grey', .003) for x in (-.70, .70)]; k.spin([(.09, .34), (.11, .26), (.50, .02), (.50, 0), (.48, 0), (.10, .24), (.08, .34)], (-.08, .0, 1.62), (0, 0, 1), 'light', 4); k.cyl((-.08, .0, 1.94), (-.08, .0, 2.30), .10, 'light', n=40)
    k.box(.80, -.06, .08, 1.0, .46, .11, 'dark', .004); [k.cyl((.82, y, .05), (.86, y, .05), .05, 'rubber') for y in (.0, .40)]
    for y, m in ((.06, 'coolant'), (.32, 'red')): k.cyl((.90, y, .11), (.90, y, 1.12), .10, m, n=48, bevel=.02); k.spin([(.10, 0), (.08, .06), (.034, .10), (0, .12)], (.90, y, 1.11), (0, 0, 1), m); k.cyl((.90, y, 1.22), (.90, y, 1.30), .020, 'brass'); k.on('front', .90, y - .03, 1.28).dial(-.04, .03, .030); k.tube([(.90, y - .04, 1.26), (.78, y - .14, 1.10), (.74, -.20, .92), (.66, -.26, .82)], .008, m)


def m48(k):
    """Polishing station: double-ended buffing motor on a pedestal, soft wheels, hoods to the dust collector, compound bars, shining parts."""
    k.box(-.24, -.20, .0, .24, .28, .04, 'dark', .006); k.box(-.15, -.10, .04, .15, .20, .86, 'grey', .014); k.box(-.22, -.14, .86, .22, .24, .92, 'cast', .006); k.motor((-.24, .05, 1.10), (1, 0, 0), .15, .48, 'blue'); k.box(-.12, -.06, .90, .12, .16, .98, 'cast', .006); k.cyl((-.62, .05, 1.10), (.62, .05, 1.10), .020, 'bright'); f = k.on('front', 0, -.10, 0); f.box(-.10, .60, 0, .10, .80, .03, 'dark', .006); f.button(-.04, .73, 'go'); f.button(.04, .73, 'red'); f.stop(0, .65, .017)
    for x in (-.46, .46): r = k.on('right', x - .075, .05, 1.10); r.slab([(.24 * math.cos(a), .24 * math.sin(a)) for a in [-.4 + i * .19 for i in range(18)]] + [(.21 * math.cos(a), .21 * math.sin(a)) for a in [-.4 + i * .19 for i in range(18)][::-1]], 0, .15, 'orange', .002); k.tube([(x, .26, 1.06), (x, .38, .96), (x * .8, .46, .70), (x * .5, .50, .44)], .055, 'dark')
    k.box(-.40, .42, .04, .40, .90, .92, 'light', .014); k.motor((0, .66, .92), (0, 0, 1), .11, .20, 'grey'); r = k.on('right', .40, 0, 0); r.vent(.50, .44, .82, .74, 8); [k.cyl((x, y, .0), (x, y, .04), .035, 'rubber') for x in (-.32, .32) for y in (.50, .82)]
    # side table with compound and polished parts
    k.box(.42, -.80, .70, .92, -.36, .73, 'wood', .004); [k.leg(x, y, .70, 'grey', .016) for x in (.46, .88) for y in (-.76, -.40)]; [k.box(.46, -.76 + .07 * i, .73, .58, -.71 + .07 * i, .765, m, .005) for i, m in enumerate(('white', 'green', 'brass'))]; [k.spin([(0, .0), (.03, .0), (.036, .02), (.022, .05), (.040, .09), (0, .10)], (.67 + .10 * (i % 3), -.70 + .12 * (i // 3), .73), (0, 0, 1), 'bright', 32) for i in range(9)]
    k.box(-.92, -.76, .0, -.48, -.36, .50, 'grey', .010); k.box(-.90, -.74, .46, -.50, -.38, .505, 'dark', 0); g = random.Random(6); [k.spin([(0, .0), (.03, .0), (.036, .02), (.022, .05), (.040, .09), (0, .10)], (g.uniform(-.84, -.56), g.uniform(-.68, -.44), .50), (g.uniform(-1, 1), g.uniform(-1, 1), g.uniform(.2, 1)), 'cast', 24) for i in range(12)]


def m22(k):
    """5-axis machining centre: cabin with a big sliding window, trunnion table inside, tool chain at the side, chip conveyor, swinging control."""
    k.box(-1.40, -.60, .06, 1.20, 1.50, .18, 'dark', .008); k.box(-1.36, -.56, .18, 1.16, 1.46, .78, 'light', .014); k.box(-1.36, .70, .78, 1.16, 1.46, 2.30, 'white', .012); k.box(-1.36, -.10, 2.14, 1.16, .70, 2.30, 'white', .008); [k.box(x, -.10, .78, x + .08, .70, 2.14, 'white', .004) for x in (-1.36, 1.08)]
    [k.box(a, -.56, .78, b, -.10, 1.92, 'white', .006) for a, b in ((-1.36, -1.02), (.70, 1.16))]; k.box(-1.02, -.56, .78, .70, -.48, .92, 'orange', .005); k.box(-1.02, -.56, 1.74, .70, -.48, 1.92, 'orange', .005); [k.box(x, -.56, .92, x + .06, -.48, 1.74, 'dark', .003) for x in (-1.02, -.19, .64)]; k.box(-.10, -.60, 1.16, -.07, -.56, 1.50, 'black', .006)
    k.slab([(-1.34, -.54), (1.14, -.54), (1.14, -.12), (-1.34, -.12)], 1.925, 1.95, 'white', .004); f = k.on('front', 0, -.56, 0); f.text('5-AXIS 650', -.16, 1.83, .12, 'white', .001); f.box(-1.34, .26, 0, 1.14, .31, .004, 'orange', 0); f.vent(.40, .40, .96, .68, 7); f.plate(-1.24, .46, .30, .14, 'MILL-TURN 5X'); f.warn(-1.19, 1.60, .13)
    k.box(-1.26, .64, 1.98, 1.06, .68, 2.08, 'glow', 0); k.box(-1.26, -.46, .782, 1.06, .68, .80, 'steel', 0); [k.box(x, -.02, .80, x + .16, .40, 1.14, 'cast', .010) for x in (-.80, .52)]; [k.on('left' if x < 0 else 'right', x + (.0 if x < 0 else .16), .19, 1.06).cyl((0, 0, 0), (0, 0, .03), .11, 'steel', n=40) for x in (-.80, .52)]
    # tool chain on the right, conveyor on the left, coolant tank, stack light
    k.box(1.16, .30, .18, 1.52, 1.40, 2.06, 'light', .012); r = k.on('right', 1.52, .85, 1.12); r.box(-.44, -.72, 0, .44, .80, .012, 'dark', .004); [r.cyl((x, y, .012), (x, y, .06), .036, ('bright', 'orange', 'bright', 'blue')[i % 4], n=22) for i, (x, y) in enumerate([(-.32, -.56 + .15 * j) for j in range(9)] + [(-.16 + .16 * j, .68) for j in range(3)] + [(.32, .64 - .15 * j) for j in range(9)] + [(.16 - .16 * j, -.60) for j in range(3)])]; r.text('60 TOOLS', 0, .04, .13, 'white', .013)
    c = k.on('front', 0, 1.10, 0); c.slab([(-1.36, .22), (-1.44, .22), (-1.60, .92), (-1.72, .92), (-1.72, 1.06), (-1.52, 1.06), (-1.40, .44), (-1.36, .44)], -.18, .18, 'grey', .006); tote(k, -1.80, .20, .36, .60, .50, 'green'); k.swarf(-1.77, .24, -1.47, .76, .46, 90, 8)
    k.box(-.90, 1.50, .06, .60, 1.80, .52, 'grey', .010); k.motor((-.50, 1.66, .52), (0, 0, 1), .08, .30, 'blue'); k.cyl((1.0, 1.0, 2.30), (1.0, 1.0, 2.38), .02, 'dark'); [k.cyl((1.0, 1.0, 2.38 + .08 * i), (1.0, 1.0, 2.455 + .08 * i), .042, m) for i, m in enumerate(('go', 'yellow', 'red'))]
    # control on its arm, tool cart in front
    k.tube([(1.0, -.40, 1.95), (1.0, -.50, 2.10), (.98, -.78, 2.12), (.98, -.86, 1.92)], .026, 'light'); k.box(.72, -.92, 1.12, 1.24, -.80, 1.92, 'dark', .014); q = k.on('front', .98, -.92, 0); q.box(-.22, 1.52, 0, .22, 1.88, .002, 'screen', 0); [q.box(-.19, 1.83 - .035 * i, .002, -.04 + .04 * (i * 5 % 4), 1.842 - .035 * i, .003, 'go' if i == 3 else 'shine', 0) for i in range(8)]; q.tube([(.08, 1.58, .003), (.18, 1.62, .003), (.18, 1.76, .003), (.08, 1.80, .003), (.08, 1.58, .003)], .003, 'go', False); [q.box(-.21 + .042 * i, 1.28 + .042 * j, 0, -.178 + .042 * i, 1.312 + .042 * j, .006, 'light' if (i * j) % 3 else 'orange', .002) for i in range(10) for j in range(5)]; q.stop(-.15, 1.19, .026); q.button(.04, 1.19, 'go', .016); q.button(.12, 1.19, 'red', .016)
    k.box(-1.10, -1.36, .12, -.40, -.96, .80, 'blue', .010); [k.box(-1.07, -1.372, .16 + .155 * i, -.43, -1.36, .30 + .155 * i, 'blue', .003) for i in range(4)]; [k.box(-.90, -1.386, .25 + .155 * i, -.60, -1.372, .27 + .155 * i, 'bright', .002) for i in range(4)]; k.box(-1.12, -1.38, .80, -.38, -.94, .83, 'wood', .004); [k.cyl((x, y, 0), (x, y, .12), .04, 'rubber') for x in (-1.02, -.48) for y in (-1.28, -1.04)]; [(k.cyl((-1.0 + .17 * i, -1.08, .83), (-1.0 + .17 * i, -1.08, .90), .045, 'steel', r2=.030), k.cyl((-1.0 + .17 * i, -1.08, .90), (-1.0 + .17 * i, -1.08, 1.0 + .03 * (i % 2)), .014 + .006 * (i % 3), 'bright')) for i in range(4)]


def m36(k):
    """Laser welder: closed safety cabin with a filtered window, gantry head, laser source and chiller, fixture table, warning light."""
    k.box(-1.30, -.50, .06, .70, .64, .16, 'dark', .008); k.box(-1.26, -.46, .16, .66, .60, .74, 'light', .012); k.box(-1.26, .54, .74, .66, .60, 2.0, 'light', .005); [k.box(a, -.40, .74, a + .06, .54, 1.94, 'light', .004) for a in (-1.26, .60)]; k.box(-1.26, -.40, 1.94, .66, .54, 2.0, 'light', .005)
    [k.box(a, -.46, .74, b, -.40, 2.0, 'light', .004) for a, b in ((-1.26, -1.0), (.40, .66))]; k.box(-1.0, -.46, 1.70, .40, -.40, 2.0, 'yellow', .004); k.box(-1.0, -.46, .74, .40, -.40, .84, 'light', .004); f = k.on('front', 0, -.46, 0); f.text('LASER WELDER 3 KW', -.30, 1.85, .10, 'dark', .001); f.warn(-1.13, 1.50, .15); f.warn(.53, 1.50, .15); f.door(-1.16, .22, -.36, .68, 'light'); f.door(-.30, .22, .50, .68, 'light')
    k.box(-1.18, .48, 1.80, .58, .52, 1.88, 'glow', 0); k.box(-1.18, -.36, .742, .58, .52, .80, 'cast', .003); k.on('top', 0, 0, .80).dots(-1.12, -.30, .54, .48, .12, .011); [k.box(-1.18, y, 1.62, .58, y + .05, 1.68, 'bright', .003) for y in [.38]]
    # source with its chiller at the right, fibre, gas
    k.box(.84, -.10, .06, 1.44, .62, 1.30, 'blue', .014); q = k.on('front', 1.14, -.10, 0); q.box(-.20, .98, 0, .20, 1.20, .002, 'screen', 0); q.text('3.0 kW', 0, 1.09, .08, 'go', .003); [q.button(-.16 + .07 * i, .88, m, .014) for i, m in enumerate(('go', 'white', 'yellow'))]; q.stop(.15, .88, .022); q.vent(-.22, .18, .22, .62, 10); r = k.on('right', 1.44, 0, 0); r.warn(.26, 1.02, .16); r.door(-.02, .14, .54, .84, 'blue'); k.tube([(1.10, .30, 1.30), (1.0, .34, 1.72), (.72, .36, 2.12), (.10, .30, 2.16), (-.10, .28, 2.0)], .018, 'yellow'); k.tube([(1.26, .30, 1.30), (1.16, .40, 1.62), (.80, .44, 1.76), (.66, .44, 1.70)], .014, 'coolant')
    k.cyl((1.66, .42, .0), (1.66, .42, 1.20), .11, 'green', n=48, bevel=.02); k.spin([(.11, 0), (.09, .06), (.036, .10), (0, .12)], (1.66, .42, 1.19), (0, 0, 1), 'dark'); k.cyl((1.66, .42, 1.30), (1.66, .42, 1.38), .020, 'brass'); k.on('front', 1.66, .39, 1.36).dial(-.04, .03, .034)
    k.cyl((-1.12, .40, 2.0), (-1.12, .40, 2.08), .02, 'dark'); [k.cyl((-1.12, .40, 2.08 + .08 * i), (-1.12, .40, 2.155 + .08 * i), .042, m) for i, m in enumerate(('go', 'yellow', 'red'))]
    # trolley with finished housings
    k.box(-1.0, -.96, .60, -.20, -.60, .63, 'steel', .004); [k.leg(x, y, .60, 'grey', .016) for x in (-.96, -.24) for y in (-.92, -.64)]; k.box(-.96, -.92, .20, -.24, -.64, .22, 'steel', .003); [(k.box(-.94 + .19 * i, -.90, .63, -.79 + .19 * i, -.68, .72, 'steel', .008), k.tube([(-.93 + .19 * i, -.901, .705), (-.80 + .19 * i, -.901, .705)], .003, 'bright', False)) for i in range(4)]


def m38(k):
    """Riveting station: C-frame squeezer on a pedestal, hinge plates on the anvil, rivet bowl, light guard, foot pedal."""
    k.box(-.40, -.20, .0, .40, .56, .05, 'dark', .008); k.box(-.30, .02, .05, .30, .50, .76, 'green', .014); k.box(-.86, -.50, .76, .86, .54, .81, 'steel', .006); [k.leg(x, y, .76, 'grey', .022) for x in (-.80, .80) for y in (-.44, .48)]; f = k.on('front', 0, .02, 0); f.door(-.24, .12, .24, .68, 'green')
    k.on('right', -.10, 0, 0).slab([(-.16, .81), (.40, .81), (.40, 1.74), (.30, 1.82), (-.16, 1.82), (-.24, 1.74), (-.24, 1.44), (.08, 1.36), (.10, 1.22), (.10, .98), (.0, .92), (-.16, .92)], 0, .20, 'green', .014); k.cyl((0, -.14, .92), (0, -.14, .985), .035, 'bright'); k.cyl((0, -.12, 1.82), (0, -.12, 2.06), .085, 'blue', n=48); k.cyl((0, -.12, 2.06), (0, -.12, 2.09), .092, 'dark', n=48); k.tube([(.05, -.12, 2.0), (.20, .10, 2.10), (.22, .34, 1.80), (.12, .40, 1.40)], .010, 'coolant'); r = k.on('right', .10, 0, 0); r.text('RIVET 50 KN', .12, 1.64, .062, 'white', .001); r.warn(.24, 1.42, .10)
    # rivet bowl with its track, trays of plates and finished hinges
    k.cyl((-.52, .26, .81), (-.52, .26, .92), .13, 'grey', n=48); k.spin([(0, .01), (.16, .01), (.19, .10), (.198, .10), (.168, 0), (0, 0)], (-.52, .26, .93), (0, 0, 1), 'steel', 56); g = random.Random(4); [k.spin([(0, 0), (.010, 0), (.010, .005), (.005, .005), (.005, .02), (0, .02)], (-.52 + .13 * g.uniform(-1, 1) * .8, .26 + .13 * g.uniform(-1, 1) * .8, .945), (g.uniform(-1, 1), g.uniform(-1, 1), .3), 'copper', 14) for _ in range(46)]; k.tube([(-.36, .20, 1.03), (-.26, .06, 1.03), (-.10, -.06, 1.02)], .012, 'bright')
    [k.box(-.80, -.42, .81 + .008 * i, -.56, -.22, .816 + .008 * i, 'steel', .001) for i in range(9)]; k.box(.42, -.44, .81, .80, -.08, .83, 'blue', .004); [(k.box(.45 + .12 * (i % 3), -.40 + .16 * (i // 3), .83, .54 + .12 * (i % 3), -.28 + .16 * (i // 3), .84, 'steel', .001), k.cyl((.545 + .12 * (i % 3), -.40 + .16 * (i // 3), .845), (.545 + .12 * (i % 3), -.28 + .16 * (i // 3), .845), .009, 'bright', n=14)) for i in range(6)]
    k.box(.40, .16, .81, .78, .44, 1.14, 'dark', .012); q = k.on('front', .59, .16, 0); q.box(-.15, .96, 0, .15, 1.10, .002, 'screen', 0); q.text('48.6 kN', 0, 1.03, .056, 'go', .003); [q.button(-.12 + .06 * i, .88, m, .013) for i, m in enumerate(('go', 'white', 'red'))]; q.stop(.12, .88, .018)
    k.box(-.16, -.86, .0, .16, -.62, .02, 'dark', .004); k.on('top', 0, -.74, .02, tilt=12).box(-.09, -.07, 0, .09, .07, .035, 'yellow', .007); tote(k, -.80, -.30, .40, .60, .30, 'blue')


def m39(k):
    """Adhesive bench: cartridge gun on a balancer, bonding jig with clamps, curing lamp, primer, nitrile gloves, extraction slot."""
    bench(k, 1.70, .86, .88, 'light', 'white', .04); k.box(-.78, -.34, .25, .78, .36, .268, 'light', .003); [k.box(-.72 + .50 * i, -.28, .268, -.28 + .50 * i, .28, .50 + .05 * (i % 2), ('blue', 'grey', 'blue')[i], .006) for i in range(3)]; [k.on('front', -.50 + .50 * i, -.28, 0).plate(-.10, .34, .20, .09, ('EPOXY A', 'EPOXY B', 'PRIMER')[i]) for i in range(3)]
    k.box(-.78, .30, .88, .78, .42, 1.30, 'light', .010); f = k.on('front', 0, .30, 0); [f.box(-.72, .96 + .09 * i, 0, .72, .995 + .09 * i, .002, 'black', 0) for i in range(4)]; k.cyl((.50, .36, 1.30), (.50, .36, 2.10), .075, 'light', n=44)
    # jig: two halves of a carbon panel with a bead, clamps
    k.box(-.36, -.30, .88, .22, .14, .905, 'cast', .004); k.box(-.32, -.26, .905, .18, .10, .925, 'black', .003); [(k.box(x - .03, y - .02, .905, x + .03, y + .02, .96, 'red', .004), k.cyl((x, y, .96), (x, y - .04 if y < 0 else y + .04, 1.02), .008, 'bright')) for x, y in ((-.30, -.29), (.16, -.29), (-.30, .13), (.16, .13))]
    [(k.cyl((.40 + .09 * i, .16, .88), (.40 + .09 * i, .16, 1.06), .026, 'white', n=30), k.cyl((.40 + .09 * i, .16, 1.06), (.40 + .09 * i, .16, 1.10), .010, 'orange', n=20)) for i in range(4)]; k.box(-.76, .04, .88, -.54, .20, .97, 'coolant', .006); k.on('top', -.65, .12, .97).box(-.05, -.02, 0, .05, .02, .004, 'white', .001); k.cyl((-.64, -.12, .88), (-.64, -.12, .98), .045, 'steel', n=36); k.cyl((-.64, -.12, .98), (-.64, -.12, 1.0), .047, 'red', n=36); k.box(-.78, -.38, .88, -.48, -.22, .884, 'mat', .001); [k.box(-.76 + .05 * i, -.36, .884, -.735 + .05 * i, -.24, .888, 'wood', .001) for i in range(5)]
    # balancer beam and lamp
    [k.box(x - .02, .34, 1.30, x + .02, .38, 1.98, 'light', .003) for x in (-.74, .30)]; k.box(-.74, .335, 1.94, .30, .385, 1.98, 'light', .003); k.box(-.27, -.30, 1.945, -.23, .335, 1.975, 'light', .003); k.cyl((-.25, -.22, 1.82), (-.25, -.16, 1.82), .075, 'yellow', n=40); k.cyl((-.25, -.19, 1.89), (-.25, -.19, 1.945), .008, 'dark')
    k.box(.60, -.34, .88, .80, -.16, .92, 'dark', .008); k.on('top', .70, -.25, .92).text('24:00', 0, 0, .06, 'go', .001); k.tube([(.74, .10, .88), (.76, .06, 1.30), (.60, -.06, 1.46), (.40, -.10, 1.40)], .011, 'dark'); k.box(.24, -.18, 1.35, .46, -.02, 1.40, 'dark', .008); k.box(.26, -.16, 1.347, .44, -.04, 1.351, 'glow', 0)


def m41(k):
    """Vibratory finisher: round bowl on springs full of ceramic stones and parts, unloading chute, water dosing, control."""
    k.cyl((0, .10, .0), (0, .10, .10), .62, 'dark', n=72, bevel=.012); k.cyl((0, .10, .10), (0, .10, .40), .46, 'blue', n=72, bevel=.012); [k.screws((.54 * math.cos(a), .10 + .54 * math.sin(a), .10), (.54 * math.cos(a), .10 + .54 * math.sin(a), .46), .040, 'yellow', 7) for a in [math.tau * i / 8 for i in range(8)]]; k.cyl((0, .10, .46), (0, .10, .50), .62, 'blue', n=72, bevel=.008)
    k.spin([(0, .02), (.12, .02), (.16, .44), (.20, .44), (.24, .16), (.42, .06), (.62, .16), (.70, .44), (.76, .44), (.76, .40), (.68, .0), (0, 0)], (0, .10, .50), (0, 0, 1), 'blue', 88); k.spin([(.225, .30), (.40, .315), (.655, .30)], (0, .10, .50), (0, 0, 1), 'dark', 72); k.cyl((0, .10, .93), (0, .10, .99), .15, 'yellow', n=52, bevel=.01); f = k.on('front', 0, -.36, .27); f.plate(-.14, -.06, .28, .13, 'FINISHER 200 L')
    # chute, box, water dosing, control
    k.on('right', .62, 0, 0).slab([(-.26, .74), (-.80, .54), (-.80, .56), (-.26, .76)], 0, .22, 'steel', .001); [k.on('right', x, 0, 0).slab([(-.26, .74), (-.80, .54), (-.80, .62), (-.26, .84)], 0, .008, 'steel', .001) for x in (.612, .84)]; tote(k, .54, -.98, .40, .26, .44, 'green')
    k.cyl((-.78, .66, .0), (-.78, .66, .62), .15, 'coolant', n=44, bevel=.02); k.cyl((-.78, .66, .62), (-.78, .66, .66), .05, 'black', n=28); k.motor((-.78, .66, .74), (0, 0, 1), .05, .10, 'grey'); k.tube([(-.74, .62, .80), (-.60, .50, 1.24), (-.48, .30, 1.16), (-.46, .22, .92)], .010, 'coolant')
    k.box(-.94, -.60, .0, -.70, -.38, .02, 'dark', .004); k.box(-.85, -.52, .02, -.79, -.46, .98, 'grey', .004); k.box(-.97, -.58, .98, -.67, -.44, 1.36, 'light', .012); q = k.on('front', -.82, -.58, 0); q.box(-.11, 1.22, 0, .11, 1.33, .002, 'screen', 0); q.text('45 MIN', 0, 1.275, .05, 'go', .003); [q.button(-.09 + .055 * i, 1.12, m, .012) for i, m in enumerate(('go', 'white', 'red'))]; q.stop(.09, 1.12, .018); q.dial(0, 1.04, .03)


def m44(k):
    """Masking bench: tape rolls on a dispenser bar, housings half masked in blue, silicone plugs by size, knife and film."""
    bench(k, 1.70, .84, .90, 'blue', 'wood', .05); k.box(-.78, -.32, .25, .78, .34, .268, 'light', .003); [tote(k.shift(0, 0, .268), -.74 + .52 * i, -.26, .46, .54, .24, ('grey', 'blue', 'grey')[i]) for i in range(3)]; k.box(-.40, -.36, .90, .34, .16, .904, 'mat', .001); k.on('top', 0, 0, .904).dots(-.36, -.32, .32, .14, .06, .0015, 'white')
    [k.box(x - .02, .36, .90, x + .02, .40, 1.86, 'grey', .003) for x in (-.80, .80)]; k.cyl((-.78, .30, 1.40), (.78, .30, 1.40), .014, 'bright'); [k.box(x - .012, .29, 1.36, x + .012, .40, 1.44, 'grey', .003) for x in (-.79, .79)]; g = random.Random(5); x = -.72
    for i in range(12): w = (.05, .08, .03, .10)[i % 4]; r = .085 + .012 * (i % 3); k.on('right', x, .30, 1.40).spin([(.038, 0), (r, 0), (r, w), (.038, w), (.038, 0)], (0, 0, 0), (0, 0, 1), ('coolant', 'tape', 'green', 'coolant', 'red')[i % 5], 44); x += w + .045
    k.box(-.80, .36, 1.56, .80, .40, 1.74, 'light', .003); p = k.on('front', 0, .36, 0); p.box(-.70, 1.58, 0, -.40, 1.72, .001, 'white', 0); p.text('MASK MAP', -.55, 1.68, .034, 'dark', .002); p.box(-.62, 1.60, .001, -.48, 1.65, .002, 'coolant', 0); p.warn(.10, 1.65, .09)
    # masked housings and plugs
    for i, (x, y) in enumerate(((-.62, -.18), (-.62, .10), (.52, -.24))): k.box(x - .11, y - .09, .90, x + .11, y + .09, 1.0, 'steel', .008); k.box(x - .112, y - .092, .955, x + .112, y + .092, .985, 'coolant', .001); [k.cyl((x - .05 + .10 * j, y, 1.0), (x - .05 + .10 * j, y, 1.022), .020, 'red', r2=.024, n=24) for j in range(2)]
    [[k.cyl((.42 + .055 * i, .04 + .055 * j, .90), (.42 + .055 * i, .04 + .055 * j, .93 + .006 * j), .010 + .0035 * j, ('red', 'orange', 'green', 'yellow')[j], r2=.007 + .003 * j, n=20) for i in range(7)] for j in range(4)]; k.box(-.36, .20, .90, .30, .28, .93, 'bright', .002); k.box(.30, -.34, .905, .34, -.18, .918, 'yellow', .003); k.box(.308, -.18, .908, .332, -.12, .911, 'bright', .001); k.lamp(-.70, .70, .10, 1.80, .38)


def m47(k):
    """Wet-paint booth: open front with a filter wall, ceiling light, exhaust stack, turntable with a machine cover, gun, pots and mixing bench."""
    k.box(-1.80, -.90, .0, 1.30, 1.56, .06, 'grey', .006); k.box(-1.80, 1.46, .06, 1.30, 1.56, 2.40, 'light', .006); [k.box(x, -.40, .06, x + .06, 1.46, 2.40, 'light', .006) for x in (-1.80, 1.24)]; k.box(-1.74, -.40, 2.34, 1.24, 1.46, 2.40, 'light', .006); k.box(-1.80, -.46, 2.16, 1.30, -.40, 2.40, 'blue', .008); f = k.on('front', -.25, -.46, 0); f.text('PAINT BOOTH', -.60, 2.28, .15, 'white', .001); [f.warn(x, 2.28, .13) for x in (.60, .86)]
    [k.box(-1.60 + .70 * i, 1.40, .30, -.96 + .70 * i, 1.46, 1.90, 'white', .010) for i in range(4)]; f = k.on('front', 0, 1.40, 0); [[f.box(-1.58 + .70 * i + .075 * j, .32, 0, -1.55 + .70 * i + .075 * j, 1.88, .003, 'light', 0) for j in range(8)] for i in range(4)]; g = random.Random(2); [f.cyl((x, z, .003), (x, z, .0035), g.uniform(.01, .05), 'orange', n=16, bevel=0) for x, z in [(g.gauss(-.3, .45), g.gauss(1.05, .28)) for _ in range(46)]]; [k.box(-1.50 + 1.30 * i, .20, 2.30, -.50 + 1.30 * i, .60, 2.335, 'glow', 0) for i in range(2)]
    k.cyl((-.25, 1.10, 2.40), (-.25, 1.10, 2.90), .20, 'light', n=56); k.cyl((-.25, 1.10, 2.90), (-.25, 1.10, 2.93), .23, 'grey', n=56); k.box(.40, .80, 2.40, .90, 1.30, 2.66, 'blue', .012); k.motor((.66, 1.05, 2.66), (0, 0, 1), .11, .22, 'grey')
    # stand for the work, pots, mixing bench at the right
    k.cyl((-.30, .40, .06), (-.30, .40, .10), .42, 'dark', n=64); k.cyl((-.30, .40, .10), (-.30, .40, .56), .05, 'grey'); [k.cyl((-1.50 + .18 * i, .90, .06), (-1.50 + .18 * i, .90, .30), .075, ('red', 'white', 'blue')[i], n=36) for i in range(3)]; k.box(-1.60, -.24, .06, -1.24, .10, .56, 'red', .010); k.on('front', -1.42, -.24, 0).warn(0, .34, .16)
    k.box(1.42, -.70, .82, 1.94, .70, .86, 'steel', .005); [k.leg(x, y, .82, 'grey', .020) for x in (1.48, 1.88) for y in (-.62, .62)]; k.box(1.46, -.64, .30, 1.90, .64, .32, 'steel', .003); [k.cyl((1.56 + .20 * (i % 2), -.50 + .21 * (i // 2), .86), (1.56 + .20 * (i % 2), -.50 + .21 * (i // 2), 1.02), .07, ('steel', 'orange', 'steel', 'white', 'steel', 'blue')[i], n=36) for i in range(6)]; [k.cyl((1.56 + .20 * (i % 2), -.50 + .21 * (i // 2), 1.018), (1.56 + .20 * (i % 2), -.50 + .21 * (i // 2), 1.022), .062, ('orange', 'dark', 'white', 'dark', 'blue', 'dark')[i], n=32, bevel=0) for i in range(6)]; [k.cyl((1.66, -.45 + .24 * i, .32), (1.66, -.45 + .24 * i, .58), .10, ('steel', 'steel', 'grey', 'steel')[i], n=40) for i in range(4)]; k.box(1.67, .47, .86, 1.73, .53, 1.0, 'grey', .003); k.monitor(1.70, .46, 1.08, .30, .20)
    k.tube([(1.22, .30, 1.60), (.90, .30, .60), (.60, .10, .08), (.30, -.10, .08)], .012, 'red'); k.box(1.16, .22, 1.50, 1.24, .38, 1.80, 'dark', .006); k.on('front', 1.20, .22, 1.70).dial(0, 0, .036)


def m49(k):
    """Drying rack: tall trolley with wire shelves full of painted covers, fan heater, clock and wet-paint sign."""
    for x in (-.78, .78):
        for y in (-.30, .42): k.box(x - .02, y - .02, .12, x + .02, y + .02, 1.94, 'light', .004); k.cyl((x - .02, y, .06), (x + .02, y, .06), .058, 'rubber'); k.box(x - .03, y - .03, .10, x + .03, y + .03, .13, 'dark', .003)
    for n, z in enumerate((.30, .70, 1.10, 1.50, 1.90)): [k.box(-.76, y - .010, z, .76, y + .010, z + .020, 'light', .002) for y in (-.30, .42)]; [k.box(x - .010, -.29, z, x + .010, .41, z + .020, 'light', .002) for x in (-.78, .78)]; [k.cyl((-.72 + .08 * i, -.30, z + .022), (-.72 + .08 * i, .42, z + .022), .004, 'light', n=8, bevel=0) for i in range(19)]
    for n, (z, m) in enumerate(((.325, 'orange'), (.725, 'blue'), (1.125, 'orange'), (1.525, 'cream'))):
        for i in range(3 if n != 2 else 2): x = -.52 + .52 * i; k.box(x - .19, -.22, z + .02, x + .19, .32, z + .17, m, .020); k.box(x - .13, -.225, z + .06, x + .13, -.21, z + .12, 'dark', .004); [k.cyl((x + a * .15, b, z), (x + a * .15, b, z + .02), .012, 'grey', n=14) for a in (-1, 1) for b in (-.16, .26)]
    k.box(-.30, -.345, 1.62, .30, -.33, 1.86, 'yellow', .003); f = k.on('front', 0, -.345, 0); f.text('WET PAINT', 0, 1.78, .090, 'black', .001); f.text('TOUCH DRY 14:30', 0, 1.67, .048, 'black', .001)
    # fan heater at the side
    k.box(.40, -.92, .0, .86, -.60, .05, 'dark', .006); k.box(.60, -.80, .05, .66, -.72, .34, 'grey', .004); h = k.on('front', .63, -.76, .56); h.spin([(.22, -.20), (.24, -.20), (.24, .02), (.22, .02), (.22, -.20)], (0, 0, 0), (0, 0, 1), 'orange', 56); [h.tube([(r * math.cos(a), r * math.sin(a), .03) for a in [math.tau * i / 24 for i in range(25)]], .004, 'bright') for r in (.06, .12, .18)]; [h.box(-.21, -.004, .026, .21, .004, .034, 'bright', .001), h.box(-.004, -.21, .026, .004, .21, .034, 'bright', .001)]


def m54(k):
    """Bearing heater: induction yoke with a bearing on the crossbar, probe, display, gloves, warm bearings under a cover, oil."""
    bench(k, 1.50, .80, .86, 'grey', 'steel', .04); k.box(-.68, -.30, .25, .68, .32, .268, 'light', .003); [k.box(-.62 + .44 * i, -.26, .268, -.24 + .44 * i, .26, .50, ('blue', 'carton', 'blue')[i], .006) for i in range(3)]
    k.box(-.42, -.16, .86, .22, .26, 1.08, 'orange', .016); f = k.on('front', -.10, -.16, 0); f.box(-.14, .94, 0, .14, 1.04, .002, 'screen', 0); [f.button(-.26 + .05 * i, .92, m, .013) for i, m in enumerate(('go', 'red'))]; f.stop(.24, .96, .020); f.text('110 MAX', .0, .90, .034, 'white', .001); k.on('right', .22, 0, 0).vent(-.10, .90, .20, 1.03, 5)
    for x in (-.32, .12): k.box(x - .06, -.03, 1.08, x + .06, .11, 1.42, 'cast', .004); [k.box(x - .0605, -.031, 1.10 + .04 * i, x + .0605, .111, 1.102 + .04 * i, 'dark', 0) for i in range(8)]
    # bearings warm on the right, gloves, housing with a shaft
    for i, (x, y, r) in enumerate(((.42, -.16, .10), (.62, -.10, .08), (.44, .12, .085), (.62, .14, .07))): k.spin([(r * .55, 0), (r * .72, 0), (r * .72, .006), (r * .82, .006), (r * .82, 0), (r, 0), (r, .05), (r * .82, .05), (r * .82, .044), (r * .72, .044), (r * .72, .05), (r * .55, .05), (r * .55, 0)], (x, y, .86), (0, 0, 1), 'bright', 52); [k.spin([(0, -.013), (.010, -.008), (.013, 0), (.010, .008), (0, .013)], (x + r * .77 * math.cos(a), y + r * .77 * math.sin(a), .895), (0, 0, 1), 'steel', 14) for a in [math.tau * j / 12 for j in range(12)]]
    k.box(-.70, -.34, .86, -.50, -.14, .89, 'wood', .010); k.box(-.69, -.32, .885, -.60, -.16, .92, 'orange', .014); k.box(-.59, -.32, .885, -.50, -.16, .92, 'orange', .014); k.box(-.72, .02, .86, -.50, .26, .98, 'green', .010); k.cyl((-.61, .14, .98), (-.61, .14, 1.26), .034, 'bright'); k.cyl((-.61, .14, 1.16), (-.61, .14, 1.262), .026, 'bright')
    [k.box(x - .016, .34, .86, x + .016, .37, 1.86, 'grey', .003) for x in (-.70, .70)]; k.box(-.70, .345, 1.50, .70, .365, 1.84, 'light', .003); p = k.on('front', 0, .345, 0); p.dots(-.68, 1.52, .68, 1.82, .03, .005); p.warn(.50, 1.70, .13); p.box(-.60, 1.54, 0, -.20, 1.80, .001, 'white', 0); p.tube([(-.56, 1.58, .002), (-.44, 1.74, .002), (-.24, 1.76, .002)], .003, 'red'); [p.spanner(-.08 + .08 * i, 1.80, .24 - .02 * i) for i in range(5)]; k.lamp(-.62, .62, .16, 1.86, .36)


def m55(k):
    """Lift-assist station: jib crane with a vacuum lifter over an assembly table, heavy covers on a pallet, hose, weight sign."""
    k.box(.50, .44, .0, .90, .84, .03, 'dark', .004); f = k.on('top', .70, .64, .03); [f.bolt(a, b, .016) for a in (-.15, .15) for b in (-.15, .15)]; k.cyl((.70, .64, .03), (.70, .64, 2.30), .075, 'yellow', n=48); k.cyl((.70, .64, 2.30), (.70, .64, 2.40), .10, 'dark', n=48); [k.on('front', .70, .565, z).box(-.03, -.03, 0, .03, .03, .002, 'black', 0) for z in (.5, .62)]
    k.box(.02, -.44, .74, .92, .24, .80, 'steel', .006); [k.leg(x, y, .74, 'blue', .028) for x in (.08, .86) for y in (-.38, .18)]; k.box(.06, -.40, .24, .88, .20, .27, 'blue', .004); [tote(k.shift(0, 0, .27), .10 + .38 * i, -.34, .34, .48, .24, ('grey', 'red')[i]) for i in range(2)]; k.box(.20, -.30, .80, .72, .12, .90, 'cast', .012); [k.cyl((x, y, .90), (x, y, .94), .016, 'bright', n=20) for x in (.25, .67) for y in (-.25, .07)]; k.box(.28, -.22, .90, .64, .04, .903, 'dark', 0); k.cyl((.46, -.09, .90), (.46, -.09, .97), .07, 'bright', n=40)
    pallet(k, -.96, -.62, .80, .80); [k.box(-.90, -.54, .144 + .13 * i, -.24, .10, .262 + .13 * i, 'cast', .016) for i in range(3)]; [[k.box(-.80 + .22 * j, -.545, .17 + .13 * i, -.68 + .22 * j, -.535, .235 + .13 * i, 'dark', .004) for j in range(3)] for i in range(3)]
    k.box(.36, .46, .0, .48, .80, .60, 'blue', .008); k.motor((.42, .63, .60), (0, 0, 1), .06, .16, 'grey'); k.box(.56, .52, 1.30, .84, .555, 1.62, 'white', .003); p = k.on('front', .70, .52, 0); p.text('35 KG', 0, 1.52, .080, 'red', .001); p.text('USE LIFTER', 0, 1.40, .042, 'black', .001)


def m56(k):
    """Gearbox assembly cell: U of benches round a fixture with an open gearbox, press, parts shadow tray, hoist on a rail."""
    # rail on four posts, back bench with tools, side bench with the press
    [k.box(x - .04, y - .04, .0, x + .04, y + .04, 2.50, 'grey', .005) for x in (-1.70, 1.70) for y in (-.30, 1.50)]; [k.box(x - .05, -.38, 2.50, x + .05, 1.58, 2.62, 'yellow', .006) for x in (-1.70, 1.70)]
    k.box(-1.40, 1.04, .84, 1.40, 1.64, .89, 'wood', .006); [k.leg(x, y, .84, 'blue', .028) for x in (-1.32, 0, 1.32) for y in (1.12, 1.56)]; k.box(-1.36, 1.10, .24, 1.36, 1.58, .27, 'light', .004); [k.box(-1.28 + .44 * i, 1.14, .27, -.90 + .44 * i, 1.54, .52 + .06 * (i % 2), ('blue', 'grey', 'carton')[i % 3], .006) for i in range(6)]
    k.box(-1.40, 1.60, .89, 1.40, 1.64, 1.80, 'light', .003); p = k.on('front', 0, 1.60, 0); p.dots(-1.36, .94, 1.36, 1.76, .04, .005); [p.spanner(-1.24 + .08 * i, 1.72, .36 - .024 * i) for i in range(9)]; [p.driver(-.40 + .06 * i, 1.70, .26 - .014 * i, m) for i, m in enumerate(('red', 'yellow', 'blue', 'red', 'green'))]; p.box(.10, 1.18, 0, .66, 1.72, .002, 'white', 0); p.text('GEARBOX 2-STAGE', .38, 1.66, .042, 'dark', .003); [p.tube([(.26 + .22 * i + r * math.cos(a), 1.42 + r * math.sin(a), .003) for a in [math.tau * j / 20 for j in range(21)]], .002, 'blue') for i, r in enumerate((.10, .12))]; k.monitor(1.0, 1.48, 1.18, .44, .28); k.box(.97, 1.50, .89, 1.03, 1.55, 1.06, 'dark', .003)
    g = lambda x, y, z, r, m, w=.04: (k.cyl((x, y, z), (x, y, z + w), r * .88, m, n=48), k.on('top', x, y, z).slab([(r * (1.0 if n % 4 in (1, 2) else .87) * math.cos(math.tau * n / 96), r * (1.0 if n % 4 in (1, 2) else .87) * math.sin(math.tau * n / 96)) for n in range(96)], 0, w, m, 0), k.cyl((x, y, z + w), (x, y, z + w + .02), r * .34, 'steel', n=30), k.cyl((x, y, z + w + .02), (x, y, z + w + .0204), r * .2, 'black', n=24, bevel=0))
    k.box(-1.30, 1.12, .89, -.10, 1.50, .91, 'mat', .003); g(-1.12, 1.32, .91, .13, 'bright'); g(-.80, 1.32, .91, .10, 'steel'); g(-.54, 1.32, .91, .08, 'bright'); g(-.30, 1.32, .91, .11, 'steel'); [k.cyl((.20 + .13 * i, 1.16, .92), (.20 + .13 * i, 1.46, .92), .022 + .004 * i, 'bright', n=28) for i in range(4)]
    k.box(1.02, -.20, .0, 1.56, .74, .80, 'green', .012); k.box(.98, -.24, .80, 1.60, .78, .85, 'steel', .005); r = k.on('left', 1.02, 0, 0); r.box(-.70, .10, 0, .16, .74, .012, 'green', .004); [k.cyl((x, .30, .85), (x, .30, 1.62), .032, 'bright') for x in (1.10, 1.48)]; k.box(1.02, .16, 1.62, 1.56, .44, 1.76, 'green', .010); k.cyl((1.29, .30, 1.76), (1.29, .30, 2.02), .08, 'blue', n=44); k.cyl((1.29, .30, 1.24), (1.29, .30, 1.62), .035, 'bright'); k.spin([(.05, 0), (.09, 0), (.09, .05), (.05, .05), (.05, 0)], (1.29, .30, .85), (0, 0, 1), 'bright', 48); k.on('front', 1.29, .16, 1.69).dial(.16, 0, .045)
    tote(k, -1.62, -.20, .50, .70, .46, 'grey'); k.box(-1.60, .56, .0, -1.12, .98, .72, 'red', .010); [k.box(-1.58, .548, .06 + .16 * i, -1.14, .56, .20 + .16 * i, 'red', .003) for i in range(4)]; [k.box(-1.46, .536, .15 + .16 * i, -1.26, .548, .17 + .16 * i, 'bright', .002) for i in range(4)]
    # turning fixture in the middle
    k.cyl((0, .02, .0), (0, .02, .05), .42, 'dark', n=64); k.cyl((0, .02, .05), (0, .02, .62), .12, 'blue', n=48); k.cyl((0, .02, .62), (0, .02, .68), .34, 'steel', n=64)


def m57(k):
    """Paced assembly line: long belt with five stations, light bridges, parts racks behind, takt display, tools on spirals."""
    k.box(-4.70, -.32, .62, 4.70, .24, .78, 'light', .008); k.box(-4.66, -.26, .78, 4.66, .18, .80, 'rubber', .002); [k.box(-4.70, y, .78, 4.70, y + .03, .82, 'bright', .003) for y in (-.32, .21)]; [k.leg(x, y, .62, 'grey', .030) for x in (-4.5, -3.0, -1.5, 0, 1.5, 3.0, 4.5) for y in (-.26, .18)]; f = k.on('front', 0, -.32, 0); f.box(-4.68, .66, 0, 4.68, .70, .003, 'blue', 0); k.cyl((-4.70, -.30, .70), (-4.70, .22, .70), .08, 'grey', n=36); k.cyl((4.70, -.30, .70), (4.70, .22, .70), .08, 'grey', n=36); k.motor((4.30, -.04, .50), (1, 0, 0), .09, .30, 'blue')
    k.box(-4.70, .72, 2.20, 4.70, .80, 2.28, 'light', .004); [k.box(x - .03, .73, .0, x + .03, .79, 2.20, 'light', .004) for x in (-4.6, -2.76, -.92, .92, 2.76, 4.6)]; g = random.Random(8)
    for i in range(5):
        x = -3.68 + 1.84 * i; k.box(x - .70, .10, 2.10, x + .70, .22, 2.15, 'light', .006); k.box(x - .68, .115, 2.096, x + .68, .205, 2.101, 'glow', 0); [k.box(x + a - .012, .16, 2.15, x + a + .012, .76, 2.18, 'light', .002) for a in (-.6, .6)]
        for j, z in enumerate((.92, 1.26)):
            k.box(x - .76, .40, z, x + .76, .74, z + .016, 'light', .003); [(k.box(x - .73 + .30 * n, .42, z + .016, x - .46 + .30 * n, .72, z + .15, ('blue', 'yellow', 'red', 'green', 'blue')[(n + i + j) % 5], .006), k.box(x - .715 + .30 * n, .435, z + .13, x - .475 + .30 * n, .705, z + .152, 'dark', 0), [k.cyl(Vector((x - .60 + .30 * n + g.uniform(-.09, .09), .55 + g.uniform(-.10, .10), z + .150)), Vector((x - .60 + .30 * n + g.uniform(-.09, .09), .55 + g.uniform(-.10, .10), z + .165)), .013, ('steel', 'brass', 'copper', 'bright')[(n * 3 + i) % 4], n=8, bevel=.001) for _ in range(9)]) for n in range(5)]
        s = k.on('front', x, .72, 0); s.box(-.17, 1.66, 0, .17, 1.90, .012, 'blue', .004); s.text('%d' % (i + 1), 0, 1.78, .19, 'white', .013); s.box(.30, 1.62, 0, .66, 1.94, .010, 'white', .002); [s.box(.33, 1.88 - .05 * n, .010, .46 + .03 * (n * 3 % 5), 1.892 - .05 * n, .011, 'grey', 0) for n in range(5)]; k.cyl((x - .74, .76, 2.28), (x - .74, .76, 2.34), .016, 'dark'); [k.cyl((x - .74, .76, 2.34 + .07 * n), (x - .74, .76, 2.405 + .07 * n), .034, m) for n, m in enumerate(('go', 'yellow', 'red'))]
        k.box(x - .62, -.94, .0, x + .62, -.44, .016, 'mat', .006); k.box(x - .60, -.92, .016, x + .60, -.90, .017, 'yellow', 0)
    k.box(-.62, .66, 2.42, .62, .74, 2.78, 'black', .010); k.box(-.40, .69, 2.28, -.36, .73, 2.42, 'grey', .002); k.box(.36, .69, 2.28, .40, .73, 2.42, 'grey', .002)


def m58(k):
    """Fastening robot: small arm on a table with a screwdriver, screw feeder, round table with two nests, light guard."""
    k.box(-.80, -.46, .06, .80, .60, .80, 'light', .014); k.box(-.84, -.50, .80, .84, .64, .84, 'steel', .005); [k.foot(x, y, .06) for x in (-.7, .7) for y in (-.36, .5)]; f = k.on('front', 0, -.46, 0); f.door(-.74, .14, -.04, .72, 'light'); f.door(.04, .14, .74, .72, 'light'); f.text('SCREW CELL', -.40, .62, .06, 'blue', .016)
    [k.box(x - .02, y - .02, .84, x + .02, y + .02, 1.76, 'blue', .003) for x in (-.80, .80) for y in (-.44, .58)]; [k.box(-.80, y - .02, 1.76, .80, y + .02, 1.80, 'blue', .003) for y in (-.44, .58)]; [k.box(x - .02, -.42, 1.76, x + .02, .56, 1.80, 'blue', .003) for x in (-.80, .80)]; [k.box(x - .03, -.50, .86, x + .03, -.465, 1.74, 'yellow', .005) for x in (-.80, .80)]; [k.on('front', x, -.50, 0).box(-.012, .90, 0, .012, 1.70, .001, 'black', 0) for x in (-.80, .80)]; k.box(-.70, .52, 1.70, .70, .57, 1.75, 'glow', 0)
    k.cyl((-.02, -.10, .84), (-.02, -.10, .88), .35, 'cast', n=72); k.box(.44, .20, .84, .76, .54, 1.10, 'orange', .012); k.spin([(0, .01), (.10, .01), (.13, .08), (.137, .08), (.107, 0), (0, 0)], (.60, .37, 1.10), (0, 0, 1), 'steel', 48); g = random.Random(3); [k.cyl(Vector((x, y, 1.118)), Vector((x + g.uniform(-.02, .02), y + g.uniform(-.02, .02), 1.13)), .006, 'bright', n=8, bevel=0) for x, y in [(.60 + g.uniform(-.07, .07), .37 + g.uniform(-.07, .07)) for _ in range(34)]]; k.on('front', .60, .20, 0).text('M4 x 12', 0, .98, .050, 'dark', .001)
    k.cyl((-.30, .38, .84), (-.30, .38, .96), .10, 'dark', n=44); k.box(-.78, -.96, .0, -.40, -.58, .40, 'blue', .008); k.box(-.76, -.94, .37, -.42, -.60, .405, 'dark', 0); [k.box(-.74 + .11 * i, -.92 + .16 * j, .38, -.65 + .11 * i, -.79 + .16 * j, .46, 'white', .008) for i in range(3) for j in range(2)]
    k.cyl((.80, .58, 1.80), (.80, .58, 1.86), .016, 'dark'); [k.cyl((.80, .58, 1.86 + .07 * i), (.80, .58, 1.925 + .07 * i), .034, m) for i, m in enumerate(('go', 'yellow', 'red'))]; k.box(.86, -.40, .94, .98, -.08, 1.30, 'dark', .010); q = k.on('front', .92, -.40, 0); q.stop(0, 1.22, .024); q.button(0, 1.12, 'go', .016); q.button(0, 1.04, 'white', .016)


def m69(k):
    """Potting station: two heated tanks over a mixing head, three-axis table, trays of modules, vacuum bell, scales."""
    k.box(-.72, -.40, .06, .72, .50, .82, 'blue', .014); k.box(-.76, -.46, .82, .76, .54, .87, 'light', .006); [k.foot(x, y, .06) for x in (-.62, .62) for y in (-.32, .42)]; f = k.on('front', 0, -.40, 0); f.door(-.66, .14, -.02, .74, 'blue'); f.door(.02, .14, .66, .74, 'blue')
    k.box(-.62, .34, .87, .62, .48, 1.72, 'light', .010); k.box(-.62, .26, 1.34, .62, .34, 1.42, 'bright', .004)
    for x, m, n in ((-.36, 'cream', 'RESIN'), (.10, 'brass', 'HARDENER')): k.cyl((x, .40, 1.72), (x, .40, 1.76), .15, 'dark', n=52); k.cyl((x, .40, 1.76), (x, .40, 2.08), .14, 'steel', n=56); k.spin([(.14, 0), (.12, .05), (.03, .08), (0, .08)], (x, .40, 2.08), (0, 0, 1), 'steel', 52); k.cyl((x, .40, 2.16), (x, .40, 2.24), .035, 'blue'); q = k.on('front', x, .262, 1.92); q.box(-.09, -.05, 0, .09, .05, .004, m, 0); q.text(n, 0, 0, .036, 'black', .005)
    k.box(.36, .22, 1.46, .62, .34, 1.72, 'dark', .010); q = k.on('front', .49, .22, 0); q.box(-.10, 1.58, 0, .10, 1.69, .002, 'screen', 0); q.text('60 C', 0, 1.635, .05, 'go', .003); [q.button(-.07 + .05 * i, 1.51, m, .011) for i, m in enumerate(('go', 'white', 'red'))]; q.stop(.085, 1.51, .015)
    # bell for degassing, scales, finished tray on a stand
    k.cyl((.90, .10, .0), (.90, .10, .70), .05, 'grey'); k.cyl((.90, .10, .0), (.90, .10, .02), .16, 'dark', n=44); k.box(.74, -.10, .70, 1.0, .30, .73, 'steel', .004); k.cyl((.87, .10, .73), (.87, .10, .75), .12, 'dark', n=48); k.cyl((.87, .10, .75), (.87, .10, .82), .055, 'white', n=30); k.spin([(.112, 0), (.112, .14), (.08, .20), (0, .22)], (.87, .10, .75), (0, 0, 1), 'film', 48); k.cyl((.87, .10, .97), (.87, .10, 1.0), .018, 'black')
    k.box(-.94, -.86, .60, -.36, -.52, .62, 'light', .003); [k.leg(x, y, .60, 'grey', .015) for x in (-.90, -.40) for y in (-.82, -.56)]; [(k.box(-.92 + .135 * i, -.84 + .15 * j, .62, -.81 + .135 * i, -.72 + .15 * j, .68, 'black', .004), k.box(-.91 + .135 * i, -.83 + .15 * j, .68, -.82 + .135 * i, -.73 + .15 * j, .6805, 'brass', 0)) for i in range(4) for j in range(2)]


def m73(k):
    """Roughness tester: granite plate with a column and stylus drive, ground part on a V-block, trace on the screen, printer."""
    bench(k, 1.50, .80, .82, 'light', 'white', .04); k.box(-.68, -.30, .25, .68, .32, .268, 'light', .003); k.box(-.60, -.24, .268, -.10, .26, .54, 'blue', .008); k.on('front', -.35, -.24, 0).plate(-.14, .38, .28, .12, 'REFERENCES'); k.box(.10, -.24, .268, .60, .26, .48, 'grey', .008)
    [k.cyl((x, y, .82), (x, y, .85), .03, 'rubber') for x in (-.54, .10) for y in (-.22, .22)]; k.box(-.60, -.28, .85, .16, .28, .97, 'black', .006); g = random.Random(7); t = k.on('top', 0, 0, .97); [t.cyl((x, y, 0), (x, y, .0004), g.uniform(.001, .003), 'grey', n=6, bevel=0) for x, y in [(g.uniform(-.59, .15), g.uniform(-.27, .27)) for _ in range(160)]]
    k.box(-.02, .06, .97, .12, .22, 1.0, 'steel', .005); k.box(.02, .10, 1.0, .08, .18, 1.52, 'light', .005); f = k.on('front', .05, .10, 0); [f.box(-.024, 1.02 + .02 * i, 0, -.010 if i % 5 else .0, 1.022 + .02 * i, .0006, 'black', 0) for i in range(24)]; k.cyl((.05, .14, 1.52), (.05, .14, 1.55), .035, 'black', n=30); k.on('right', .08, .14, 1.30).wheel(0, 0, .05, .03)
    k.on('front', 0, .0, 0).slab([(-.46, .97), (-.18, .97), (-.18, 1.05), (-.27, 1.05), (-.32, 1.0), (-.37, 1.05), (-.46, 1.05)], -.06, .06, 'cast', .004); k.cyl((-.32, -.20, 1.062), (-.32, .20, 1.062), .055, 'bright', n=56); k.cyl((-.32, -.22, 1.062), (-.32, -.20, 1.062), .030, 'steel', n=40)
    k.monitor(.50, .20, 1.14, .40, .27, 0); k.box(.47, .22, .82, .53, .28, 1.02, 'dark', .003); k.box(.38, .16, .82, .62, .32, .835, 'dark', .004); k.box(.32, -.18, .82, .66, -.04, .838, 'dark', .004); [k.box(.335 + .032 * i, -.17 + .030 * j, .838, .360 + .032 * i, -.146 + .030 * j, .843, 'light', .001) for i in range(10) for j in range(4)]
    k.box(.24, -.36, .82, .44, -.24, .88, 'light', .008); k.box(.27, -.40, .876, .41, -.30, .882, 'white', .001); k.box(-.72, -.34, .82, -.62, -.10, .845, 'wood', .003); [k.box(-.71, -.33 + .055 * i, .845, -.63, -.29 + .055 * i, .857, 'bright', .002) for i in range(4)]; k.lamp(-.60, .60, .20, 1.74, .36); [k.box(x - .016, .345, .82, x + .016, .375, 1.79, 'light', .003) for x in (-.70, .70)]; k.box(-.70, .35, 1.50, .70, .368, 1.70, 'light', .003); p = k.on('front', 0, .35, 0); p.text('Ra  Rz  Rmax', -.36, 1.60, .070, 'blue', .001); [p.box(.10 + .13 * i, 1.53, 0, .21 + .13 * i, 1.67, .002, ('steel', 'bright', 'cast', 'bright')[i], 0) for i in range(4)]


def m74(k):
    """Hardness tester: heavy frame with a dial head, raising screw with a hand wheel, test blocks, load weights, microscope and log."""
    bench(k, 1.50, .80, .80, 'grey', 'wood', .05); k.box(-.68, -.30, .25, .68, .32, .268, 'light', .003); [k.box(-.60 + .62 * i, -.24, .268, -.10 + .62 * i, .26, .52, ('grey', 'blue')[i], .008) for i in range(2)]
    k.box(-.46, -.24, .80, -.02, .32, .90, 'green', .016); k.on('right', -.36, 0, 0).slab([(-.16, .90), (.30, .90), (.30, 1.66), (.24, 1.72), (-.22, 1.72), (-.26, 1.66), (-.26, 1.44), (-.04, 1.40), (.04, 1.32), (.04, 1.02), (-.04, .96), (-.16, .94)], 0, .24, 'green', .018); k.cyl((-.24, -.14, .90), (-.24, -.14, .98), .07, 'steel', n=44); f = k.on('front', -.24, -.26, 0); f.cyl((0, 1.57, 0), (0, 1.57, .03), .105, 'bright', n=64); f.cyl((0, 1.57, .030), (0, 1.57, .031), .094, 'white', n=60, bevel=0); [f.box(.084 * math.cos(a) - .002, 1.57 + .084 * math.sin(a) - .002, .031, .084 * math.cos(a) + .002, 1.57 + .084 * math.sin(a) + .002, .032, 'black', 0) for a in [math.tau * i / 40 for i in range(40)]]; f.text('HRC', 0, 1.525, .030, 'red', .032)
    r = k.on('right', -.12, 0, 0); r.plate(.06, 1.50, .16, .10, 'ROCKWELL'); r.cyl((.20, 1.28, 0), (.20, 1.28, .04), .03, 'dark'); r.cyl((.20, 1.28, .03), (.04, 1.18, .05), .009, 'bright'); r.cyl((.04, 1.18, .05), (.02, 1.168, .052), .018, 'black')
    # blocks in a case, sample tray, microscope, log
    k.box(.10, .06, .80, .48, .28, .83, 'dark', .005); [k.cyl((.16 + .085 * i, .17, .83), (.16 + .085 * i, .17, .85), .034, 'bright', n=40) for i in range(4)]; k.box(.08, -.32, .80, .40, -.06, .812, 'blue', .004); [k.cyl((.14 + .10 * (i % 3), -.25 + .12 * (i // 3), .812), (.14 + .10 * (i % 3), -.25 + .12 * (i // 3), .85), .036, ('steel', 'bright')[i % 2], n=36) for i in range(6)]
    k.box(.52, -.02, .80, .70, .22, .83, 'black', .008); k.box(.57, .14, .83, .65, .22, 1.16, 'light', .010); k.box(.56, .0, 1.08, .66, .18, 1.18, 'light', .012); k.cyl((.61, .05, .94), (.61, .05, 1.08), .025, 'black', r2=.034); k.cyl((.61, .08, 1.18), (.61, -.0, 1.32), .022, 'black'); k.cyl((.61, .05, .83), (.61, .05, .86), .03, 'bright'); k.box(.46, -.34, .80, .70, -.10, .806, 'white', .001); [k.on('top', 0, 0, .806).box(.48, -.32 + .03 * i, 0, .60 + .02 * (i * 3 % 5), -.314 + .03 * i, .0004, 'dark', 0) for i in range(7)]
    [k.box(x - .016, .34, .80, x + .016, .37, 1.84, 'grey', .003) for x in (-.70, .70)]; k.lamp(-.60, .60, .10, 1.82, .355); k.box(.0, .345, 1.36, .70, .36, 1.74, 'white', .003); p = k.on('front', 0, .345, 0); p.text('HARDNESS', .35, 1.68, .060, 'blue', .001); [p.box(.08, 1.60 - .045 * i, 0, .60, 1.602 - .045 * i, .001, 'grey', 0) for i in range(6)]; p.tube([(.10, 1.40, .002), (.24, 1.44, .002), (.38, 1.52, .002), (.56, 1.56, .002)], .004, 'red')


def m78(k):
    """Run-in stand: gearbox on a slotted bed between a motor and a brake, guards, torque shaft, cooling lines, data desk."""
    k.box(-1.60, -.44, .08, 1.0, .50, .56, 'grey', .014); k.box(-1.64, -.48, .56, 1.04, .54, .64, 'cast', .008); [k.foot(x, y, .08) for x in (-1.5, -.3, .9) for y in (-.36, .42)]; [k.box(-1.62, y, .632, 1.02, y + .03, .6405, 'black', 0) for y in (-.34, -.12, .14, .36)]; f = k.on('front', 0, -.44, 0); f.text('RUN-IN STAND', -.96, .32, .13, 'white', .001); f.warn(.10, .32, .14); f.plate(.44, .24, .34, .16, 'MAX 3000 RPM')
    k.box(-1.44, -.22, .64, -.86, .26, .70, 'dark', .006); k.motor((-1.44, .02, .96), (1, 0, 0), .21, .54, 'blue'); k.box(-1.30, -.10, 1.15, -1.06, .14, 1.27, 'blue', .010); k.box(.40, -.22, .64, .92, .26, .70, 'dark', .006); k.cyl((.44, .02, .96), (.86, .02, .96), .20, 'orange', n=60, bevel=.012); [k.cyl((.52 + .08 * i, .02, .96), (.55 + .08 * i, .02, .96), .215, 'dark', n=60) for i in range(4)]; k.box(.52, -.10, .70, .78, .14, .80, 'grey', .006)
    # gearbox in the middle, cooling lines and sensors
    k.box(-.46, -.20, .64, .06, .24, .70, 'steel', .005); k.box(-.44, -.17, .70, .04, .21, 1.18, 'green', .020); k.box(-.48, -.20, 1.0, .08, .24, 1.03, 'green', .004); f = k.on('front', -.20, -.17, 0); [f.bolt(-.20 + .08 * i, 1.10, .010) for i in range(6)]; f.plate(-.10, .78, .20, .10, 'GEARBOX'); k.cyl((-.20, .02, 1.18), (-.20, .02, 1.22), .03, 'bright', n=6); [k.tube([(x, .24, .84), (x, .36, .80), (x + .2, .46, .60), (x + .4, .52, .30)], .014, m) for x, m in ((-.34, 'coolant'), (-.10, 'red'))]; [k.tube([(x, -.175, .92), (x, -.30, .86), (x + .3, -.38, .66), (1.20, -.42, .30)], .005, 'black') for x in (-.38, -.02)]
    [k.on('right', x, 0, 0).slab([(.02 + .16 * math.cos(a), .96 + .16 * math.sin(a)) for a in [math.pi * i / 14 for i in range(15)]] + [(.02 + .15 * math.cos(a), .96 + .15 * math.sin(a)) for a in [math.pi * i / 14 for i in range(15)][::-1]], 0, w, 'yellow', .001) for x, w in ((-.84, .10), (.30, .10))]
    # data desk at the right, oil unit behind, light
    k.box(1.24, -.40, .70, 1.84, .20, .74, 'light', .005); [k.leg(x, y, .70, 'grey', .018) for x in (1.28, 1.80) for y in (-.34, .14)]; k.monitor(1.54, .06, 1.02, .48, .32, 0); k.box(1.51, .08, .74, 1.57, .14, .88, 'dark', .003); k.box(1.36, -.30, .74, 1.72, -.16, .758, 'dark', .004); k.on('top', 1.76, -.24, .74).stop(0, 0, .024); k.box(1.30, -.10, .06, 1.78, .16, .60, 'dark', .008)
    k.box(-.90, .62, .06, -.20, .96, .56, 'light', .010); k.motor((-.70, .80, .64), (1, 0, 0), .08, .30, 'grey'); k.cyl((-.30, .80, .56), (-.30, .80, .78), .06, 'orange', n=36); k.cyl((.96, .44, .64), (.96, .44, 1.30), .016, 'dark'); [k.cyl((.96, .44, 1.30 + .07 * i), (.96, .44, 1.365 + .07 * i), .036, m) for i, m in enumerate(('go', 'yellow', 'red'))]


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

def w10(k, t):
    """The beam presses the sheet into the die, and the bent sheet stays bent."""
    up, a = (.20, 0) if t is None else ((.14, 0), (.03, 14), (-.004, 44), (.14, 44))[t]; r = k.shift(0, 0, up)
    r.box(-1.42, -.23, 1.22, 1.42, -.12, 1.92, 'blue', .008); f = r.on('front', 0, -.23, 0); f.box(-1.40, 1.23, 0, 1.40, 1.27, .004, 'yellow', 0); f.plate(-.20, 1.50, .40, .18, '100 TONNE'); [f.warn(x, 1.60, .09) for x in (-.8, .8)]; [r.cyl((x, -.17, 1.90), (x, -.17, 2.02 - up), .05, 'bright') for x in (-1.12, 1.12)]
    for i in range(8): x = -1.34 + .335 * i; r.on('right', x, 0, 0).slab([(-.205, 1.22), (-.135, 1.22), (-.135, 1.14), (-.150, 1.12), (-.168, 1.008), (-.172, 1.008), (-.190, 1.12), (-.205, 1.14)], 0, .331, 'bright', .001); r.on('front', x + .165, -.205, 1.185).cap(0, 0, .010)
    s = k.shift(0, 0, -.012 if a else 0); s.swing((0, -.17, 1.006), -a).box(-.95, -.64, 1.006, .66, -.17, 1.010, 'steel', 0); s.swing((0, -.17, 1.006), a).box(-.95, -.17, 1.006, .66, .02, 1.010, 'steel', 0)


def w18(k, t):
    """The platen closes on the blank and opens on a drawn part."""
    z = 1.50 if t is None else (1.42, 1.20, 1.085, 1.30)[t]; k.box(-.42, -.22, z + .14, .42, .26, z + .26, 'cast', .010); [k.cyl((x, .02, z + .10), (x, .02, z + .30), .052, 'brass') for x in (-.34, .34)]; k.cyl((0, .02, z + .26), (0, .02, 1.86), .080, 'bright', n=56); k.box(-.20, -.16, z + .02, .20, .18, z + .14, 'steel', .005); k.box(-.12, -.10, z - .02, .12, .12, z + .02, 'dark', .003); [k.on('front', x, -.22, z + .20).cap(0, 0, .010) for x in (-.36, -.12, .12, .36)]
    if t in (0, 1): k.cyl((0, .01, 1.05), (0, .01, 1.054), .11, 'bright', n=56, bevel=0)
    elif t == 3: k.spin([(0, .035), (.06, .035), (.07, .006), (.11, .006), (.11, 0), (.066, 0), (.056, .029), (0, .029)], (0, .01, 1.05), (0, 0, 1), 'bright', 56)


def w20(k, t):
    """The spindle goes over the part in the middle vice and cuts under coolant."""
    x, z = (0, .20) if t is None else ((-.10, 0), (-.03, 0), (.04, 0), (.11, 0))[t]; k = k.shift(x, 0, z)
    k.box(-.17, -.40, 1.38, .17, .02, 1.74, 'grey', .014); k.cyl((0, -.25, 1.38), (0, -.25, 1.30), .085, 'cast'); k.cyl((0, -.25, 1.30), (0, -.25, 1.24), .055, 'steel'); k.cyl((0, -.25, 1.24), (0, -.25, 1.15), .032, 'steel', r2=.026); k.screws((0, -.25, 1.15), (0, -.25, 1.028), .013, 'bright', 9); f = k.on('front', 0, -.40, 1.58); f.plate(-.10, -.06, .20, .11, 'BT40', 1)
    for a in (-.075, .075): k.tube([(a, -.32, 1.36), (a * 1.05, -.31, 1.29), (a * .85, -.29, 1.24)], .010, 'orange')
    if t is not None: [k.tube([(a * .85, -.29, 1.24), (a * .4, -.27, 1.13), (0, -.255, 1.03)], .005, 'shine') for a in (-.075, .075)]; k.swarf(-.12, -.40, .12, -.12, 1.031, 40, 90 + t)


def w30(k, t):
    """The torch goes from joint to joint of the frame."""
    if t is None:
        k.cyl((.78, -.30, .79), (.80, -.36, .90), .014, 'brass'); k.tube([(.80, -.36, .90), (.86, -.42, .84), (.96, -.36, .55), (1.18, -.10, .86)], .013, 'black'); return
    x, y = ((-.41, -.19), (-.03, -.19), (.03, -.24), (.41, -.24))[t]
    for i in range(t + 1): a, b = ((-.41, -.19), (-.03, -.19), (.03, -.24), (.41, -.24))[i]; k.cyl((a - .02, b, .881), (a + .02, b, .881), .006, 'copper', n=12)
    e = Vector((.10, -.10, .10)); p = Vector((x, y, .884)); k.cyl(p, p + e * .12, .0016, 'copper', n=8); k.cyl(p + e * .12, p + e * .62, .011, 'copper', r2=.015); k.tube([p + e * .6, p + e * 1.1, p + Vector((.17, -.17, .13))], .010, 'brass'); q = p + Vector((.17, -.17, .13)); k.cyl(q, q + Vector((.12, -.10, .0)), .017, 'black')
    k.tube([q + Vector((.12, -.10, 0)), q + Vector((.26, -.14, -.12)), Vector((.98, -.44, .55)), Vector((1.18, -.10, .86))], .013, 'black'); k.spin([(0, -.013), (.012, -.007), (.016, 0), (.012, .007), (0, .013)], p, (0, 0, 1), 'arc', 20); k.sparks(p, (-.2, -1, .45), 46, .42, 100 + t)


def w51(k, t):
    """One part after the other goes into the kit tray, and the light shows where the next one lies."""
    n = 2 if t is None else t + 1; k.box(-.44, -.66, .90, .10, -.30, .93, 'blue', .006); k.box(-.425, -.645, .93, .085, -.315, .934, 'foam', .002); s = k.on('top', 0, 0, .934)
    for i, (x, y) in enumerate(((-.34, -.42), (-.16, -.42), (-.34, -.56), (-.16, -.56))): s.box(x - .07, y - .05, 0, x + .07, y + .05, .0006, 'dark', 0)
    [s.box(.0, y - .03, 0, .07, y + .03, .0006, 'dark', 0) for y in (-.60, -.48, -.36)]
    if n > 0: s.cyl((-.34, -.42, 0), (-.34, -.42, .045), .042, 'bright'); s.cyl((-.34, -.42, .045), (-.34, -.42, .046), .022, 'black', bevel=0)
    if n > 1: s.box(-.215, -.455, 0, -.105, -.385, .05, 'cast', .006); s.on('top', 0, 0, .05).bolts(-.20, -.44, -.12, -.40, 2, 2, .005)
    if n > 2: s.cyl((-.395, -.56, .018), (-.285, -.56, .018), .017, 'brass')
    if n > 3: s.cyl((-.19, -.56, 0), (-.19, -.56, .03), .026, 'red'); s.cyl((-.13, -.56, 0), (-.13, -.56, .03), .026, 'red')
    if t is not None: z, x = ((1.02, -.79), (1.36, .16), (1.02, .10), (1.70, .40))[t]; k.on('top', 0, 0, z, tilt=10).on('front', 0, -.03, 0).box(x - .045, -.030, .010, x + .045, .034, .018, 'go', .003)


def w65(k, t):
    """The label roll turns, the jaws close, and marked cable moves on."""
    n = t or 0; f = k.on('front', 0, -.05, 0)
    for x, y, r, m in ((-.16, 1.20, .098, 'white'), (.19, 1.23, .055, 'cream')): f.spin([(.016, .012), (r, .012), (r, .045), (.016, .045)], (x, y, 0), (0, 0, 1), m, 56); f.cyl((x, y, .044), (x, y, .047), r * .42, 'wood', bevel=0); [f.cyl((x + r * .7 * math.cos(a), y + r * .7 * math.sin(a), .045), (x + r * .7 * math.cos(a), y + r * .7 * math.sin(a), .0465), r * .10, 'coolant', n=16, bevel=0) for a in [math.tau * i / 3 - n * .5 for i in range(3)]]
    k.tube([(-.70, -.05, 1.01), (-.48, -.085, 1.01), (-.285, -.10, 1.036), (.0, -.10, 1.036), (.285, -.10, 1.036), (.50, -.10, 1.0), (.64, -.16, .90)], .0060, 'coolant'); [k.cyl((x, -.10, 1.036), (x + .038, -.10, 1.036), .0095, 'white', n=20, bevel=.001) for x in [.045 + .11 * i + .0275 * n for i in range(3)]]
    d = .012 if t == 1 else (.024 if t in (0, 2) else .040); [k.box(-.045, -.135, 1.036 + s * d + min(0, s) * .035, .035, -.065, 1.036 + s * d + max(0, s) * .035, 'steel', .003) for s in (-1, 1)]


def w77(k, t):
    """The probe goes from point to point and the meter shows each reading."""
    g = k.on('front', .55, -.032, 0); g.text(('- - -', '24.02', '5.01', '3.30', 'PASS')[0 if t is None else t + 1], -.095, 1.205, .058, 'go', .0016)
    if t is None: k.cyl((.10, -.28, .812), (.22, -.30, .812), .008, 'red'); k.tube([(.22, -.30, .812), (.34, -.26, .82), (.32, -.10, .95), (.35, -.06, 1.04)], .004, 'red'); return
    x, y = ((-.33, -.10), (-.26, -.02), (-.18, -.09), (-.14, .02))[t]; p = Vector((x, y, .926)); e = Vector((.5, -.5, .75)).normalized(); k.cyl(p, p + e * .05, .002, 'bright', r2=.004); k.cyl(p + e * .05, p + e * .19, .0085, 'red'); k.cyl(p + e * .05, p + e * .058, .014, 'red'); k.tube([p + e * .19, p + e * .30, Vector((.24, -.22, .95)), Vector((.35, -.06, 1.04))], .004, 'red')
    for i in range(t + 1): k.on('front', -.62, .205, 1.24, tilt=-8).box(-.17, .06 - .04 * i, .004, -.13, .085 - .04 * i, .005, 'go', 0)


def w79(k, t):
    """The checklist fills up, then the release stamp comes down."""
    n = 2 if t is None else t + 1; c = k.on('top', -.50, -.28, .864, turn=6); c.box(-.12, -.13, 0, .12, .11, .006, 'wood', .003); c.box(-.105, -.12, .006, .105, .09, .0072, 'white', 0); c.box(-.04, .08, .006, .04, .11, .016, 'bright', .003)
    for i in range(5): y = .06 - .036 * i; c.box(-.05, y, .0072, .09 - .02 * (i % 2), y + .006, .0077, 'dark', 0); c.box(-.092, y - .008, .0072, -.070, y + .014, .0077, 'dark', 0); c.box(-.0895, y - .0055, .0077, -.0725, y + .0115, .0080, 'go' if i <= n else 'white', 0)
    p = k.on('top', .22, -.30, .864, turn=-4); p.box(-.10, -.075, 0, .10, .075, .0012, 'cream', 0); [p.box(-.085, .045 - .022 * i, .0012, .03 + .02 * (i % 2), .050 - .022 * i, .0017, 'dark', 0) for i in range(4)]
    if t == 3: p.box(.0, -.060, .0012, .085, -.02, .0018, 'go', 0); p.text('OK', .042, -.040, .032, 'white', .002)
    x, y, z = (.375, -.06, .882) if t is None else ((.41, -.20, .878), (.32, -.27, .97), (.262, -.342, .866), (.30, -.26, .98))[t]; k.cyl((x, y, z), (x, y, z + .023), .022, 'steel'); k.spin([(0, .06), (.012, .058), (.016, .046), (.009, .026), (.009, 0), (0, 0)], (x, y, z + .023), (0, 0, 1), 'wood', 28)


def w00(k, t):
    """The bow comes down through the bars and lifts again; the blade marks run on."""
    a, n = (22, 0) if t is None else ((15, 0), (10, 1), (5, 2), (1, 3))[t]; b = k.swing((0, .74, .96), -a); r = b.on('right', -.055, 0, 0)
    for y in (-.50, .56): r.cyl((y, .98, 0), (y, .98, .11), .25, 'green', n=64, bevel=.010); r.cyl((y, .98, .11), (y, .98, .118), .19, 'light', n=56); r.cyl((y, .98, .118), (y, .98, .130), .035, 'steel')
    r.slab([(-.50, 1.10), (.56, 1.10), (.56, 1.24), (-.50, 1.24)], -.01, .12, 'green', .010); r.box(-.30, .728, .054, .36, .756, .0555, 'bright', 0); [r.box(-.30 + .055 * i + .0137 * n, .728, .0540, -.294 + .055 * i + .0137 * n, .736, .0562, 'dark', 0) for i in range(12)]
    for y in (-.23, .16): r.box(y - .035, .75, .02, y + .035, 1.12, .09, 'cast', .006); r.cyl((y, .785, .02), (y, .785, .10), .022, 'brass', n=24)
    r.plate(-.12, 1.13, .28, .08, 'BLADE 34 MM', 0, 'yellow'); b.motor((.07, .62, 1.12), (1, 0, 0), .09, .28, 'blue'); b.box(-.05, -.80, 1.08, .05, -.72, 1.12, 'black', .010); k.cyl((.12, .40, .74), (.12, .40 + .10 * math.sin(math.radians(a)), 1.05 + .30 * math.sin(math.radians(a))), .024, 'bright')
    if t is not None: k.tube([(.07, -.20, .86 + .004 * a), (.03, -.16, .84), (.0, -.12, .80)], .005, 'shine'); k.swarf(.0, -.30, .10, .10, .723, 30, 200 + t)


def w06(k, t):
    """The gantry travels and the torch cuts the next shape."""
    x, y = (1.98, .80) if t is None else ((-1.78, -.62), (-1.23, -.02), (-.68, .58), (-.13, -.02))[t]; g = k.shift(x, 0, 0)
    for e in (-1.24, 1.24): g.box(-.17, e - .09, .84, .17, e + .09, 1.02, 'orange', .010); g.box(-.10, e - .07, 1.02, .10, e + .07, 1.12, 'orange', .008)
    g.box(-.09, -1.32, 1.10, .09, 1.32, 1.32, 'orange', .012); q = g.on('right', .09, 0, 0); [q.box(-1.15, z, 0, 1.15, z + .025, .016, 'bright', .003) for z in (1.14, 1.255)]; q.text('2040', .85, 1.21, .07, 'white', .001); g.box(-.05, -1.25, 1.33, .05, 1.0, 1.37, 'black', .006); g.box(-.06, y - .10, 1.32, .06, y + .10, 1.42, 'dark', .008)
    h = g.shift(0, y, 0); h.box(.10, -.11, 1.02, .20, .11, 1.44, 'dark', .010); h.motor((.15, 0, 1.44), (0, 0, 1), .045, .12, 'grey'); down = 0 if t is not None else .10; h.cyl((.24, 0, .90 + down), (.24, 0, 1.24 + down), .035, 'steel'); h.cyl((.24, 0, .815 + down), (.24, 0, .90 + down), .024, 'copper', r2=.034); h.tube([(.24, 0, 1.24 + down), (.24, .0, 1.52), (.10, .10, 1.62), (0, .20, 1.40)], .016, 'rubber')
    if t is not None: h.spin([(0, -.020), (.016, -.010), (.022, 0), (.016, .010), (0, .020)], (.24, 0, .800), (0, 0, 1), 'arc', 20); h.sparks((.24, 0, .795), (.35, -.5, .25), 60, .50, 300 + t)


def w08(k, t):
    """The gantry cuts along the board, with the dust hose behind it."""
    x, y = (1.12, .30) if t is None else ((-.73, -.19), (-.31, -.19), (-.31, .06), (.11, .20))[t]; g = k.shift(x, 0, 0)
    for e in (-.62, .62): g.box(-.13, e - .05, .80, .13, e + .05, 1.30, 'blue', .010)
    g.box(-.04, -.70, 1.12, .10, .70, 1.34, 'light', .010); q = g.on('left', -.04, 0, 0); [q.box(-.56, z, 0, .56, z + .022, .014, 'bright', .003) for z in (1.15, 1.28)]; h = g.shift(0, y, 0); h.box(-.12, -.10, 1.02, -.05, .10, 1.42, 'dark', .008); down = .0 if t is not None else .10; h.cyl((-.19, 0, .97 + down), (-.19, 0, 1.36 + down), .062, 'bright', n=40); h.cyl((-.19, 0, 1.36 + down), (-.19, 0, 1.44 + down), .055, 'black'); h.cyl((-.19, 0, .85 + down), (-.19, 0, .97 + down), .035, 'steel', r2=.05); h.cyl((-.19, 0, .772 + down), (-.19, 0, .85 + down), .008, 'bright', n=16); h.cyl((-.19, 0, .775 + down), (-.19, 0, .83 + down), .085, 'black', n=48); h.cyl((-.19, 0, .83 + down), (-.19, 0, .846 + down), .088, 'yellow', n=48)
    p = Vector((x - .13, y + .05, .85 + down)); k.tube([p, p + Vector((.02, .10, .55)), Vector(((x + 1.5) / 2, .30, 1.98)), Vector((1.40, .32, 1.62)), Vector((1.42, .30, .98))], .048, 'dark')
    if t is not None: c = random.Random(400 + t); [k.box(a, b, .770, a + .010, b + .006, .776, 'cream', 0) for a, b in [(x - .19 + c.gauss(0, .10), y + c.gauss(0, .10)) for _ in range(70)]]


def w43(k, t):
    """Behind the lit window the nozzle sweeps over the part."""
    w = Kit(k.material, k.m @ Matrix.Translation((-.16, -.332, 1.62)) @ Matrix.Rotation(math.radians(-39), 4, 'X'), k.made).on('front', 0, 0, .0182); x = -.14 if t is None else (-.16, -.05, .06, -.05)[t]
    w.box(-.10, -.075, 0, .12, -.03, .0008, 'cast', 0); w.box(-.04, -.03, 0, .06, .01, .0008, 'cast', 0); w.tube([(x + .20, .11, .001), (x + .12, .085, .001), (x + .055, .05, .001)], .010, 'dark'); w.tube([(x + .055, .05, .001), (x + .025, .034, .001)], .006, 'brass')
    if t is not None: g = random.Random(500 + t); [w.cyl((x + .02 - .05 * u + v, .028 - .055 * u, 0), (x + .02 - .05 * u + v, .028 - .055 * u, .0012), g.uniform(.001, .003), 'glow', n=8, bevel=0) for u, v in [(g.uniform(0, 1), g.gauss(0, .014)) for _ in range(60)]]; k.on('front', .66, -.46, .44).slab([(-.003, 0), (.003, 0), (.02 + .004 * t, .026)], .0136, .0146, 'red', 0)


def w45(k, t):
    """Parts ride through on the rail: bare on the right of the gun, coated on its left."""
    n = t or 0
    for i in range(6):
        x = 1.62 - .70 * i - .175 * n
        if x < -2.3: continue
        coat = 'blue' if x < -.25 else 'steel'; k.box(x - .04, .20, 2.46, x + .04, .32, 2.52, 'dark', .004); [k.cyl((x + a, .26, 1.86), (x + a, .26, 2.47), .006, 'steel', n=10) for a in (-.16, .16)]; k.cyl((x - .20, .26, 1.86), (x + .20, .26, 1.86), .008, 'steel', n=12)
        k.box(x - .21, .20, 1.12, x + .21, .30, 1.82, coat, .010); f = k.on('front', x, .20, 0); f.box(-.16, 1.18, 0, .16, 1.76, .010, coat, .006); [f.cyl((a, z, .010), (a, z, .0108), .018, 'black', n=20, bevel=0) for a in (-.11, .11) for z in (1.23, 1.71)]
    y = -.02 if t is None else 0; z = (1.45, 1.70, 1.45, 1.22)[n]; k.box(.02, -.44, .10, .30, -.20, .14, 'dark', .006); k.cyl((.16, -.32, .14), (.16, -.32, 1.90), .025, 'grey'); k.box(.10, -.38, z - .06, .22, -.26, z + .06, 'orange', .006); k.cyl((.12, -.28, z), (-.12, -.06 + y, z), .028, 'black', bevel=.006); k.tube([(.16, -.34, z), (.60, -.60, z - .30), (1.30, -.72, .60), (1.72, -.50, .98), (1.72, -.28, .92)], .016, 'orange')
    if t is not None: g = random.Random(600 + t); e = Vector((-.24, .22, 0)).normalized(); [k.cyl(p, p + Vector((0, 0, .006)), .0035, 'coolant', n=6, bevel=0) for p in [Vector((-.12, -.06, z)) + e * u * .30 + Vector((g.gauss(0, .30 * u), g.gauss(0, .06), g.gauss(0, .42 * u))) * .42 for u in [g.uniform(.1, 1) for _ in range(240)]]]


def w60(k, t):
    """Wire feeds, the ram comes down on the terminal, and the lead drops in the tray."""
    n = 0 if t is None else t; up = .045 if t in (None, 0, 1) else (0 if t == 2 else .045); k.box(.45, -.09, 1.0 + up, .57, .01, 1.24 + up, 'steel', .005); k.box(.485, -.085, .965 + up, .535, -.02, 1.0 + up, 'bright', .003); k.on('front', .51, -.09, 1.12 + up).bolts(-.035, -.05, .035, .05, 2, 2, .007)
    f = k.on('front', 0, -.10, 0); [(f.cyl((-.10, z, .014), (-.10, z, .050), .045, 'bright', n=40), f.cyl((-.10 + .028 * math.cos(n * .8 * s), z + .028 * math.sin(n * .8 * s), .050), (-.10 + .028 * math.cos(n * .8 * s), z + .028 * math.sin(n * .8 * s), .052), .007, 'black', n=14, bevel=0)) for z, s in ((1.052, -1), (.948, 1))]
    end = (.10, .28, .50, .50)[n]; k.tube([(-.80, -.12, 1.0), (-.52, -.135, 1.0), (end, -.135, 1.0 if end < .3 else .965)], .005, ('coolant', 'coolant', 'coolant', 'red')[n], False)
    if t == 3: k.tube([(.24, -.26, .86), (.42, -.27, .90), (.60, -.26, .85)], .0045, 'coolant'); k.cyl((.60, -.26, .85), (.63, -.26, .845), .007, 'brass', n=12)


def w61(k, t):
    """Lead after lead is laid along the pegs until the loom is whole."""
    b = Kit(k.material, k.m @ Matrix.Translation((0, -.46, .80)) @ Matrix.Rotation(math.radians(48), 4, 'X'), k.made); n = 5 if t is None else 2 + 2 * t
    trunk = [(-1.20, .56), (-.70, .58), (-.20, .56), (.30, .60), (.86, .58)]; ends = [(1, (-.86, .98)), (3, (.42, .18)), (2, (-.36, .20)), (4, (1.26, .80)), (2, (-.10, 1.0)), (3, (.52, 1.0)), (0, (-1.36, .86)), (4, (.96, .28))]
    for i, (at, c) in enumerate(ends[:n]):
        d = (i - 3.5) * .009; z = .018 + .008 * (i % 3); m = ('red', 'coolant', 'yellow', 'black', 'violet', 'green', 'red', 'coolant')[i]; start = 0 if at else 4; path = trunk[min(start, at):max(start, at) + 1]; path = path if start < at else path[::-1]; x, y = path[-1]
        b.tube([(p, q + d, z) for p, q in path] + [((x + c[0]) / 2, (y + c[1]) / 2, z), (c[0], c[1] + (-.03 if c[1] > y else .03), .026)], .0075, m)
    if t is None or t == 3: [b.cyl((x - .008, y - .002, .024), (x + .008, y - .002, .024), .036, 'black', n=24) for x, y in ((-.95, .57), (-.45, .57), (.05, .58), (.58, .59))]
    if t is not None: x, y = ends[n - 1][1]; b.cyl((x + .06, y - .10, .05), (x + .02, y - .03, .035), .010, 'orange', n=14)


def w72(k, t):
    """Parts ride under the camera; the screen shows the one that was just checked."""
    n = t or 0
    for i in range(6):
        x = -.80 + .36 * i + .09 * n - (.0 if t is not None else .08)
        if x > .84: continue
        k.box(x - .075, -.085, .85, x + .075, .085, .885, 'cast', .008); k.cyl((x, 0, .885), (x, 0, .925), .050, 'bright', n=40); k.cyl((x, 0, .925), (x, 0, .9255), .028, 'black', n=28, bevel=0); s = k.on('top', x, 0, .885); s.bolts(-.055, -.065, .055, .065, 2, 2, .006)
    q = k.on('front', -.58, -.47, 1.36); q.box(-.205, -.145, 0, .205, .145, .001, 'screen', 0); q.box(-.19, -.10, .001, .04, .10, .0014, 'cast', 0); q.cyl((-.075, 0, .0014), (-.075, 0, .0018), .06, 'bright', n=40, bevel=0); q.cyl((-.075, 0, .0018), (-.075, 0, .0021), .032, 'black', n=30, bevel=0); q.tube([(-.15 + .15 * a, -.07 + .14 * b, .002) for a, b in ((0, 0), (1, 0), (1, 1), (0, 1), (0, 0))], .002, 'go', False)
    q.text('OK' if n != 2 else 'WAIT', .12, .06, .055, 'go' if n != 2 else 'yellow', .0014); [q.box(.06, -.02 - .03 * i, .001, .10 + .022 * ((i * 3 + n) % 4), -.008 - .03 * i, .0014, 'shine', 0) for i in range(4)]
    if t in (1, 3): k.cyl((0, 0, .9262), (0, 0, .9268), .046, 'shine', n=36, bevel=0)


def w02(k, t):
    """The carriage takes a board past the blade; what is cut off lies apart."""
    y = -1.50 if t is None else (-1.45, -1.0, -.55, .0)[t]; k.box(-.86, y - .10, .82, -.50, y + 1.40, .872, 'light', .004); k.box(-.88, y + 1.12, .872, -.16, y + 1.18, .96, 'bright', .004); [k.box(x, y + 1.10, .96, x + .05, y + 1.20, .99, 'yellow', .003) for x in (-.80, -.42)]
    gap = .0 if t in (None, 0) else .010; k.box(-.84, y, .8825, -.103, y + 1.12, .901, 'cream', .001); k.box(-.095 + gap, y, .8825, .295 + gap, y + 1.12, .901, 'cream', .001)
    k.on('right', -.120, 0, 0).slab([(-.34, .955), (.34, .955), (.34, 1.02), (.18, 1.10), (-.16, 1.10), (-.34, 1.02)], 0, .044, 'orange', .008); k.box(-.115, .28, .90, -.082, .36, 1.0, 'steel', .002); r = k.on('right', -.101, 0, 0); a0 = 0 if t is None else t * .05
    r.slab([((.17 if j % 2 else .155) * math.cos(math.tau * j / 72 + a0), .82 + (.17 if j % 2 else .155) * math.sin(math.tau * j / 72 + a0)) for j in range(72)], 0, .004, 'bright', 0)
    if t in (1, 2): g = random.Random(700 + t); [k.box(a, b, .902, a + .006, b + .004, .905, 'wood', 0) for a, b in [(-.10 + g.gauss(0, .05), g.uniform(-.45, .05)) for _ in range(50)]]


def w05(k, t):
    """The cutting head travels over the plate behind the windows."""
    x, y = (.40, .30) if t is None else ((-1.75, -.50), (-1.25, -.10), (-.35, -.50), (.15, -.10))[t]; g = k.shift(x, 0, 0); g.box(-.09, -.92, 1.32, .09, .92, 1.50, 'orange', .010); g.box(.09, -.86, 1.36, .10, .86, 1.39, 'bright', .002); h = g.shift(0, y, 0); h.box(-.16, -.08, 1.20, -.09, .08, 1.62, 'dark', .008); h.cyl((-.20, 0, 1.02), (-.20, 0, 1.44), .045, 'white', n=36); h.cyl((-.20, 0, .93), (-.20, 0, 1.02), .014, 'copper', r2=.040); h.tube([(-.20, 0, 1.44), (-.20, .05, 1.70), (-.05, .30, 1.74), (0, .60, 1.52)], .018, 'yellow')
    if t is not None: h.spin([(0, -.016), (.013, -.008), (.018, 0), (.013, .008), (0, .016)], (-.20, 0, .914), (0, 0, 1), 'arc', 20); h.sparks((-.20, 0, .914), (0, -.4, .5), 60, .40, 800 + t)


def w12(k, t):
    """The clamps move the sheet and the turret puts in hole after hole."""
    n = 0 if t is None else t; dx, dy = ((-.42, .10), (-.14, .10), (.14, -.02), (.42, -.02))[n] if t is not None else (.0, .0); k.box(-1.80, -1.44, .84, 1.80, -1.36, .92, 'grey', .006); q = k.shift(dx, dy, 0); q.box(-.95, -1.30, .828, .95, -.20, .832, 'steel', 0); [q.box(x - .06, -1.40 - dy, .82, x + .06, -1.24, .87, 'orange', .006) for x in (-.6, 0, .6)]
    s = q.on('top', 0, 0, .832); [s.cyl((.80 - .20 * i, -1.10 + .20 * j, 0), (.80 - .20 * i, -1.10 + .20 * j, .0008), .045 if j % 2 else .028, 'black', n=22, bevel=0) for i in range(3 + 2 * n if t is not None else 6) for j in range(4)]
    k.cyl((0, -.30, .98), (0, -.30, 1.16), .46, 'cast', n=72, bevel=.008); [k.cyl((.39 * math.cos(a), -.30 + .39 * math.sin(a), 1.16), (.39 * math.cos(a), -.30 + .39 * math.sin(a), 1.22), .042, ('bright', 'brass')[i % 2], n=24) for i, a in enumerate([math.tau * i / 16 + n * .13 for i in range(16)])]; [k.cyl((.39 * math.cos(a), -.30 + .39 * math.sin(a), .94), (.39 * math.cos(a), -.30 + .39 * math.sin(a), .98), .030, 'bright', n=20) for a in [math.tau * i / 16 + n * .13 for i in range(16)]]; k.cyl((0, -.68, 1.16), (0, -.68, 1.36), .055, 'bright')


def w23(k, t):
    """The chuck turns and the turret tool goes along the shaft under coolant."""
    a0 = 0 if t is None else t * .5; x = .30 if t is None else (.16, .06, -.06, -.16)[t]; k.cyl((-.56, -.06, 1.16), (-.42, -.06, 1.16), .15, 'steel', n=56); r = k.on('right', -.42, -.06, 1.16)
    for i in range(3): a = math.tau * i / 3 + a0; q = r.on('top', 0, 0, 0, turn=math.degrees(a)); q.box(.045, -.025, 0, .135, .025, .035, 'dark', .003); q.box(.045, -.020, .035, .085, .020, .075, 'steel', .003)
    k.cyl((-.40, -.06, 1.16), (.20, -.06, 1.16), .046, 'bright', n=40); k.cyl((-.40, -.06, 1.16), (.20 if t is None else x, -.06, 1.16), .058, 'steel', n=40)
    b = k.shift(x, 0, 0 if t is not None else .08); b.cyl((.10, .10, 1.10), (.24, .10, 1.10), .17, 'cast', n=8, bevel=.006); b.box(.12, -.10, 1.12, .20, .02, 1.17, 'dark', .003); b.box(-.01, -.10, 1.135, .13, -.075, 1.155, 'steel', .002); b.box(.24, .06, 1.02, .50, .20, 1.20, 'grey', .008)
    if t is not None: k.tube([(x + .13, -.06, 1.26), (x + .06, -.08, 1.23), (x, -.07, 1.17)], .006, 'shine'); k.swarf(x - .14, -.36, x + .16, -.05, .832, 40, 900 + t)


def w25(k, t):
    """The head feeds the big drill into the flange and back."""
    down = -.03 if t is None else (.0, .05, .10, .05)[t]; k.box(-.46, .26, 1.36, -.14, .70, 1.80, 'green', .020); k.box(-.40, -.84, 1.44, -.20, .30, 1.72, 'green', .014); r = k.on('right', -.20, 0, 0); [r.box(-.82, z, 0, .24, z + .03, .014, 'bright', .003) for z in (1.47, 1.66)]; r.plate(.02, 1.53, .18, .09, 'RD 1250')
    k.box(-.186, -.64, 1.36, .03, -.36, 1.84, 'green', .014); k.motor((-.09, -.50, 1.84), (0, 0, 1), .095, .26, 'grey'); f = k.on('right', .03, -.50, 1.60); f.box(-.10, -.02, 0, .10, .16, .004, 'dark', .003); f.dial(-.05, .10, .032); f.button(.05, .11, 'go'); f.button(.05, .05, 'red'); f.cyl((0, -.10, 0), (0, -.10, .05), .04, 'bright')
    for a in [math.tau * i / 3 + down * 14 for i in range(3)]: e = Vector((math.cos(a), math.sin(a), 0)); f.cyl(Vector((0, -.10, .03)) + e * .02, Vector((0, -.10, .06)) + e * .17, .007, 'bright', n=14); f.spin([(0, -.02), (.014, -.012), (.018, 0), (.014, .012), (0, .02)], Vector((0, -.10, .06)) + e * .175, (0, 0, 1), 'black', 20)
    q = k.shift(0, 0, -down); q.cyl((-.09, -.50, 1.14), (-.09, -.50, 1.42), .042, 'bright'); q.cyl((-.09, -.50, 1.08), (-.09, -.50, 1.14), .034, 'steel', r2=.040); q.screws((-.09, -.50, .88), (-.09, -.50, 1.08), .026, 'bright', 9)
    if t is not None: k.tube([(.0, -.62, 1.36), (.02, -.62, 1.10), (-.06, -.52, .86)], .007, 'coolant'); k.swarf(-.24, -.66, .06, -.34, .822, 26, 950 + t)


def w32(k, t):
    """The robot goes along the frame with its torch."""
    tip = Vector((.05, -.10, 1.35) if t is None else ((-.55, -.60, .885), (-.17, -.60, .885), (.17, -.60, .885), (.55, -.60, .885))[t]); base = Vector((-.10, .74, .30)); s = base + Vector((0, 0, .46)); wrist = tip + Vector((0, .16, .40)); flat = Vector((wrist.x - s.x, wrist.y - s.y, 0)); out = flat.normalized(); reach = flat.length; h = wrist.z - s.z; A, B = .72, .74; d = min(math.hypot(reach, h), A + B - .01); up = math.atan2(h, reach) + math.acos((A * A + d * d - B * B) / (2 * A * d)); elbow = s + out * A * math.cos(up) + Vector((0, 0, A * math.sin(up))); side = Vector((-out.y, out.x, 0))
    k.cyl(base, base + Vector((0, 0, .12)), .22, 'dark', n=56); k.cyl(base + Vector((0, 0, .12)), base + Vector((0, 0, .42)), .19, 'orange', n=56, bevel=.03); k.cyl(s - side * .20, s + side * .20, .15, 'orange', n=48, bevel=.02); k.cyl(s + side * .20, s + side * .23, .11, 'dark', n=40)
    k.cyl(s + side * .11, elbow + side * .11, .105, 'orange', r2=.080, n=40, bevel=.02); k.cyl(elbow - side * .10, elbow + side * .20, .115, 'orange', n=44, bevel=.02); k.cyl(elbow + side * .20, elbow + side * .225, .08, 'dark', n=36); k.cyl(elbow, wrist, .085, 'orange', r2=.055, n=40, bevel=.015); k.motor(elbow - out * .02, -out, .06, .20, 'dark'); k.cyl(wrist - side * .07, wrist + side * .07, .062, 'dark', n=36)
    a = (tip - wrist).normalized(); k.cyl(wrist, wrist + a * .14, .045, 'steel'); k.cyl(wrist + a * .14, wrist + a * .30, .020, 'black'); k.cyl(wrist + a * .30, tip - a * .02, .017, 'copper', r2=.011); k.tube([wrist + a * .12, wrist - a * .06 + side * .10 + Vector((0, 0, .10)), elbow + Vector((0, 0, .20)), base + Vector((-.12, .16, 1.10)), base + Vector((-.24, .06, .02))], .020, 'black')
    if t is not None: k.spin([(0, -.018), (.015, -.009), (.020, 0), (.015, .009), (0, .018)], tip, (0, 0, 1), 'arc', 20); k.sparks(tip, (0, -1, .5), 60, .55, 1000 + t)


def w42(k, t):
    """Behind the window the jets go round; at rest it is dark."""
    f = k.on('front', -.08, -.347, 0); f.box(-.22, .96, 0, .22, 1.10, .0006, 'steel', 0); [f.box(-.22, z, .0006, .22, z + .006, .0010, 'dark', 0) for z in (.99, 1.03, 1.07)]; [f.cyl((x, 1.13, 0), (x, 1.13, .0007), .050, 'cast', n=28, bevel=0) for x in (-.13, 0, .13)]
    q = k.on('front', .63, -.50, 0); q.text('60 C' if t is None else ('4:00', '3:00', '2:00', '1:00')[t], 0, 1.385, .05, 'go', .003)
    if t is None: return
    g = random.Random(1100 + t); s = (-.24, -.08, .08, .24)[t]; f.box(-.28, 1.365, .0008, .28, 1.385, .0012, 'bright', 0)
    for i in range(6): x = -.25 + .10 * i; f.slab([(x - .003, 1.365), (x + .003, 1.365), (x + s * .35 + .022, 1.0), (x + s * .35 + .010, 1.0)], .0010, .0014, 'shine', 0)
    [f.on('top', g.uniform(-.29, .29), g.uniform(.95, 1.36), .0012).cyl((0, 0, 0), (0, 0, .0006), g.uniform(.002, .005), 'shine', n=8, bevel=0) for _ in range(70)]


def w46(k, t):
    """At rest the door stands open and the trolley waits in it; at work both doors are shut, the window glows and the heat rises."""
    q = k.on('front', 1.86, -.664, 0); q.text('READY' if t is None else ('140', '170', '195', '200')[t], 0, 1.45, .10 if t is not None else .07, 'go' if t in (None, 3) else 'yellow', .001); [q.box(-.14 + .07 * i, 1.29, 0, -.09 + .07 * i, 1.35, .001, 'go' if t is not None and i <= t else 'dark', 0) for i in range(4)]
    if t is not None:
        f = k.on('front', 0, -.70, 0); f.box(-1.66, .14, 0, -.11, 2.22, .10, 'light', .012); f.box(-1.50, .30, .10, -.27, 2.06, .108, 'steel', .006); f.box(-1.20, 1.10, .108, -.56, 1.80, .125, 'dark', .008); f.box(-1.16, 1.14, .125, -.60, 1.76, .127, 'orange', 0); [f.box(-1.10 + .17 * i, 1.24, .127, -.98 + .17 * i, 1.70, .1275, 'dark', 0) for i in range(3)]; f.box(-.19, .96, .10, -.14, 1.44, .17, 'black', .010); return
    d = k.on('left', -1.66, -.70, 0); d.box(.0, .14, -.02, 1.44, 2.22, .08, 'light', .012); d.box(.14, .30, .08, 1.30, 2.06, .088, 'steel', .006); k.on('right', -1.64, 0, 0).box(-2.06, .26, 0, -.80, 2.10, .008, 'steel', .004)
    k.box(-1.40, -1.40, .20, -.30, .40, .26, 'grey', .006); [k.cyl((x - .02, y, .16), (x + .02, y, .16), .055, 'dark') for x in (-1.33, -.37) for y in (-1.26, .26)]
    for y in (-1.36, .36): [k.box(x - .02, y - .02, .26, x + .02, y + .02, 2.02, 'grey', .004) for x in (-1.36, -.34)]; k.box(-1.38, y - .02, 1.98, -.32, y + .02, 2.02, 'grey', .004)
    for x in (-1.20, -.85, -.50): k.cyl((x, -1.36, 1.96), (x, .36, 1.96), .012, 'steel'); [(k.cyl((x, y, 1.72), (x, y, 1.96), .005, 'steel', n=10), k.box(x - .02, y - .17, 1.10, x + .02, y + .17, 1.72, 'blue', .006), k.box(x - .02, y - .17, .42, x + .02, y + .17, 1.02, 'blue', .006)) for y in (-1.10, -.70, -.30, .10)]


def w31(k, t):
    """The tube turns under the torch and the bead closes behind it."""
    k.cyl((0, -.05, .925), (0, -.05, .945), .085, 'steel', n=48); k.cyl((0, -.05, .945), (0, -.05, 1.12), .055, 'bright', n=48); k.cyl((0, -.05, 1.12), (0, -.05, 1.1206), .045, 'black', n=40, bevel=0); n = 9 if t is None else 3 + 3 * t; b = 2.2 + .55 * (t or 0); d = Vector((math.cos(b), math.sin(b), 0)); c = Vector((0, -.05, 1.045)); k.cyl(c + d * .04, c + d * .15, .032, 'bright', n=36); k.cyl(c + d * .15, c + d * .165, .046, 'steel', n=36); k.cyl(c + d * .165, c + d * .1655, .026, 'black', n=30, bevel=0)
    [k.cyl((.058 * math.cos(a), -.05 + .058 * math.sin(a), .947), (.058 * math.cos(a), -.05 + .058 * math.sin(a), .952), .007, 'copper', n=10, bevel=0) for a in [-1.0 + .30 * i for i in range(n)]]
    if t is None: k.cyl((.42, -.22, .85), (.34, -.30, .86), .010, 'black'); k.tube([(.42, -.22, .85), (.56, -.20, .85), (.74, -.34, .60), (1.02, -.36, .53)], .009, 'rubber'); return
    p = Vector((.045, -.105, .951)); q = p + Vector((.05, -.05, .07)); k.cyl(p + (q - p) * .08, q, .0014, 'bright', r2=.012, n=20); k.cyl(q, q + Vector((.015, -.015, .025)), .013, 'red'); k.cyl(q, q + Vector((.12, -.08, .01)), .011, 'black'); k.tube([q + Vector((.12, -.08, .01)), (.50, -.44, .86), (.74, -.46, .60), (1.02, -.36, .53)], .009, 'rubber'); w = .012 * t; k.cyl(p + Vector((-.006, 0, .002)), p + Vector((-.20, -.10, .06 + w)), .0022, 'bright', n=8); k.spin([(0, -.013), (.011, -.007), (.015, 0), (.011, .007), (0, .013)], p, (0, 0, 1), 'arc', 20)


def w52(k, t):
    """The spindle goes to the four bolts in the order on the board and shows what each one took."""
    p = k.on('front', 0, .225, 0); done = 4 if t is None else t; at = ((-.13, .0), (.13, -.22), (.13, .0), (-.13, -.22)); p.text('- -' if t is None else ('23.9', '24.1', '24.0', '24.0')[t], -.52, 1.645, .11, 'go', .003); [p.box(-.68 + .085 * i, 1.525, .002, -.62 + .085 * i, 1.56, .003, 'go' if i < done else 'grey', 0) for i in range(4)]
    k.box(-.16, -.25, .98, .16, .03, .995, 'steel', .003); [k.on('top', x, y, .995 if i < done or i == t else 1.02).bolt(0, 0, .013) for i, (x, y) in enumerate(at)]
    x, y, z = (-.30, -.02, 1.16) if t is None else (*at[t], 1.012); e = Vector((x, y, z + .28)); a = Vector((-.42, .16, z + .28)); m = (a + e) / 2 + Vector((.10, .10, 0)); [k.cyl(b, c, .018, 'orange') for b, c in ((a, m), (m, e))]; [k.cyl(q - Vector((0, 0, .03)), q + Vector((0, 0, .03)), .034, 'dark') for q in (a, m, e)]
    k.cyl((x, y, z), (x, y, z + .06), .016, 'bright', n=24); k.cyl((x, y, z + .06), (x, y, z + .14), .024, 'steel'); k.cyl((x, y, z + .14), (x, y, z + .42), .032, 'blue', bevel=.006); k.on('front', x, y - .031, z + .33).box(-.012, -.03, 0, .012, .03, .003, 'go' if t is not None else 'dark', 0); k.tube([(x, y, z + .42), (x - .02, y + .14, z + .60), (-.20, .28, 1.62), (-.34, .24, 1.50)], .009, 'black')


def w53(k, t):
    """The ram presses the bearing home while its force curve grows on the screen."""
    z = 1.20 if t is None else (1.12, 1.035, .998, 1.10)[t]; k.cyl((0, -.17, z + .06), (0, -.17, 1.58), .045, 'bright', n=40); k.cyl((0, -.17, z + .028), (0, -.17, z + .06), .060, 'steel', n=40)
    if t != 3: k.spin([(.028, 0), (.066, 0), (.066, .026), (.028, .026), (.028, 0)], (0, -.17, z), (0, 0, 1), 'bright', 44)
    else: k.spin([(.028, 0), (.066, 0), (.066, .004), (.028, .004)], (0, -.17, 1.0), (0, 0, 1), 'bright', 44)
    s = k.on('front', .54, .20, 1.40); s.box(-.18, -.14, 0, .18, .14, .001, 'screen', 0); s.tube([(-.15, .11, .0015), (-.15, -.10, .0015), (.15, -.10, .0015)], .002, 'white', False); [s.tube([(-.14 + .09 * i, y, .0015) for i in range(4)], .0012, 'grey', False) for y in (-.03, .05)]; pts = [(-.14, -.09), (-.08, -.07), (.0, -.045), (.06, -.02), (.09, .07), (.11, .08)][:{None: 6, 0: 2, 1: 4, 2: 6, 3: 6}[t]]; s.tube([(x, y, .0022) for x, y in pts], .0032, 'go', False)
    if t in (2, 3, None): s.text('OK', .12, .11, .045, 'go', .002)


def w63(k, t):
    """The iron and the solder go from joint to joint."""
    if t is None: k.cyl((.28, -.14, .82), (.25, -.22, .93), .010, 'blue'); k.tube([(.25, -.22, .93), (.24, -.30, .84), (.36, -.12, .80), (.42, .0, .82)], .004, 'rubber'); return
    x, y = ((-.02, -.16), (-.08, -.13), (.02, -.10), (-.15, -.17))[t]; z = .856; k.cyl((x, y, z), (x + .035, y - .05, z + .045), .0022, 'bright', r2=.0045); k.cyl((x + .035, y - .05, z + .045), (x + .10, y - .14, z + .13), .010, 'blue'); k.tube([(x + .10, y - .14, z + .13), (x + .22, y - .13, z + .10), (.30, -.24, .80), (.42, .0, .82)], .004, 'rubber'); k.tube([(x, y, z + .001), (x - .08, y - .04, z + .03), (x - .16, y - .08, z + .08)], .0014, 'bright'); k.cyl((x, y, z), (x, y, z + .004), .005, 'arc', n=12, bevel=0)


def w64(k, t):
    """The lever comes down and one more row of pins sits; the screen fills in the map."""
    n = 2 if t is None else t; down = .0 if t is None else (.0, .06, .115, .05)[t]; k.cyl((0, -.11, 1.10 - down), (0, -.11, 1.32), .020, 'bright'); k.box(-.05, -.15, 1.06 - down, .05, -.07, 1.10 - down, 'steel', .004); [k.cyl((-.036 + .018 * i, -.11, 1.03 - down), (-.036 + .018 * i, -.11, 1.06 - down), .003, 'brass', n=10) for i in range(5)]
    a = math.radians(40 - down * 700); r = k.on('right', .07, 0, 1.36); r.cyl((-.10, 0, 0), (-.10, 0, .04), .030, 'dark'); e = Vector((-math.cos(a), math.sin(a), 0)); c = Vector((-.10, 0, .03)); r.cyl(c, c + e * .34, .010, 'bright'); r.spin([(0, -.024), (.018, -.014), (.024, 0), (.018, .014), (0, .024)], c + e * .35, (0, 0, 1), 'black', 24)
    s = k.on('front', .44, .24, 1.30); s.box(-.22, -.18, 0, .22, .18, .001, 'screen', 0); s.text('J4  %d/32' % (8 * (n + 1)), 0, .13, .045, 'go', .0014); [s.cyl((-.155 + .044 * i, .05 - .055 * j, .001), (-.155 + .044 * i, .05 - .055 * j, .0016), .015, 'go' if j <= n else 'grey', n=18, bevel=0) for i in range(8) for j in range(4)]


def w66(k, t):
    """Wire after wire goes from the terminals up to its relay."""
    p = k.on('front', 0, .41, 0); n = 6 if t is None else 3 + 3 * t
    for i in range(n): x, u = -.76 + .10 * i, -.72 + .083 * (i * 5 % 12); m = ('coolant', 'red', 'black', 'coolant', 'green', 'red')[i % 6]; p.tube([(x, .535, .075), (x, .60, .10), (x + .01, .65, .075), ((x + u) / 2, .655, .078), (u, .66, .080), (u, .73, .115), (u, .775, .11)], .0048, m)
    if t is not None: u = -.72 + .083 * ((n - 1) * 5 % 12); q = p.shift(u, .79, .14); q.cyl((0, 0, -.02), (0, -.01, .08), .004, 'bright', n=12); q.cyl((0, -.01, .08), (0, -.03, .20), .014, 'orange', n=14, bevel=.003)


def w71(k, t):
    """The probe touches the casting at one point after the other."""
    x, y, z, d = (-.40, .30, 1.10, 0) if t is None else ((-.09, -.20, 1.025, 0), (.03, -.08, 1.025, 1), (-.09, .04, 1.025, 2), (-.26, -.22, .925, 3))[t]; b = k.shift(0, y, 0)
    for e in (-.70, .50): b.box(e - .05, .05, .80, e + .05, .25, 1.62, 'white', .010)
    b.box(-.78, .04, 1.56, .58, .26, 1.78, 'white', .014); b.on('front', -.10, .04, 1.67).text('CMM', .30, 0, .10, 'blue', .001); q = b.shift(x, 0, 0); q.box(-.10, -.06, 1.50, .10, .30, 1.84, 'grey', .010); q.box(-.045, -.035, z + .26, .045, .035, 2.16 - (1.10 - z), 'steel', .004); q.cyl((0, 0, z + .16), (0, 0, z + .26), .024, 'dark'); q.cyl((0, 0, z + .10), (0, 0, z + .16), .012, 'dark'); q.cyl((0, 0, z + .008), (0, 0, z + .10), .0022, 'bright', n=10); q.spin([(.007 * math.sin(a), -.007 * math.cos(a)) for a in [math.pi * i / 8 for i in range(9)]], (0, 0, z + .007), (0, 0, 1), 'red', 16)
    if t is not None: q.cyl((0, 0, z + .165), (0, 0, z + .180), .0255, 'go', n=28, bevel=0)


def w75(k, t):
    """The bell comes down over the part, holds the pressure and lifts with the verdict."""
    z = 1.36 if t is None else (1.20, .908, .908, 1.24)[t]; k.spin([(.205, 0), (.225, 0), (.225, .03), (.212, .03), (.212, .30), (.19, .37), (.10, .40), (0, .405)], (-.32, -.02, z), (0, 0, 1), 'light', 60); k.spin([(.226, .002), (.232, .002), (.232, .028), (.226, .028)], (-.32, -.02, z), (0, 0, 1), 'dark', 60); k.cyl((-.32, -.02, z + .40), (-.32, -.02, z + .46), .035, 'dark'); k.cyl((-.32, .0, z + .46), (-.32, .0, 1.90), .022, 'bright'); [k.box(x - .035, .16, z + .30, x + .035, .24, z + .40, 'dark', .006) for x in (-.60, -.04)]; k.box(-.62, .15, z + .33, -.02, .17, z + .37, 'steel', .003); k.box(-.36, -.02, z + .405, -.28, .17, z + .43, 'steel', .003)
    q = k.on('front', .22, -.20, .94); q.text('READY' if t is None else ('FILL', '6.0 BAR', '6.0 BAR', 'TIGHT')[t], 0, .028, .036, 'go' if t in (None, 3) else 'yellow', .003); p = k.on('front', .40, .26, 0)
    for i, turn in enumerate((0, .6, .3)): a = math.radians(215 - (0 if t is None else (90, 190, 190, 40)[t]) * (1 - turn * .5)); p.slab([(-.16 + .16 * i + math.cos(a + e) * r, 1.48 + math.sin(a + e) * r) for r, e in ((.045, 0), (.006, 1.6), (.006, -1.6))], .0136, .0146, 'blue', 0)


def w03(k, t):
    """The lever comes down and a strip drops off the sheet."""
    a = 58 if t is None else (52, 30, 8, 30)[t]; r = k.on('front', -.24, -.035, 1.17); e = Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)); n = Vector((-e.y, e.x, 0)); q = lambda u, v: tuple((e * u + n * v)[:2])
    r.cyl((0, 0, -.02), (0, 0, .05), .045, 'steel', n=36); r.slab([q(-.03, -.03), q(.50, -.12), q(.52, -.05), q(.20, .04), q(-.03, .04)], .0, .022, 'steel', .003); r.cyl(e * .40 + Vector((0, 0, .012)), e * .95 + Vector((0, 0, .012)), .016, 'blue', n=24); r.cyl(e * .95 + Vector((0, 0, .012)), e * 1.12 + Vector((0, 0, .012)), .022, 'black', n=24)
    if t in (2, 3): k.on('top', .10, -.46, .823 if t == 3 else .90, turn=0 if t == 3 else 6).box(-.24, -.035, 0, .24, .035, .0025, 'steel', 0)


def w09(k, t):
    """The tube is fed through the chucks and turned while the laser cuts behind the windows."""
    x = .0 if t is None else (.0, .12, .24, .36)[t]; k.box(-4.4 + x, -.045, 1.02, 2.30 + x * .5, .045, 1.11, 'steel', .010)
    for c, m in ((-4.30 + x, 'orange'), (-1.90, 'blue'), (.55, 'blue')): k.box(c - .16, -.36, .79, c + .16, .36, .90, 'cast', .008); k.cyl((c - .11, 0, 1.065), (c + .11, 0, 1.065), .30, m, n=64, bevel=.012); [k.on('right', c + .11, 0, 1.065).on('top', 0, 0, 0, turn=90 * i + 45).box(.07, -.03, 0, .27, .03, .04, 'steel', .004) for i in range(4)]
    k.box(1.72, -.30, 1.60, 1.90, .60, 1.72, 'orange', .008); h = k.shift((0 if t is None else (-.36, -.18, .28, .46)[t]) + 1.80, 0, 0); h.box(-.06, -.10, 1.36, .06, .08, 1.68, 'dark', .008); h.cyl((0, 0, 1.13), (0, 0, 1.36), .030, 'white', r2=.045, n=30)
    if t is not None: h.spin([(0, -.018), (.014, -.009), (.020, 0), (.014, .009), (0, .018)], (0, 0, 1.118), (0, 0, 1), 'arc', 20); h.sparks((0, -.02, 1.11), (0, -.7, -.5), 46, .36, 1200 + t)


def w15(k, t):
    """The rolls turn, the strip runs through and gets its shape stand by stand; the cut-off comes down."""
    n = t or 0; band = [(-3.20, 1.66), (-2.90, 1.60), (-2.62, 1.42), (-2.40, 1.16), (-2.26, 1.02), (-2.14, .987)]; k.on('front', 0, 0, 0).slab(band + [(x, z - .006) for x, z in band[::-1]], -.20, .20, 'steel', 0)
    for i in range(8):
        x = -1.92 + .45 * i; w = .20 - .014 * i; h = .016 * i
        for z, r, s in ((1.115, .115, 1), (.862, .115, -1)): k.cyl((x, -.29, z), (x, .29, z), .045, 'steel', n=28); k.cyl((x, -w, z), (x, w, z), r, 'bright', n=48, bevel=.006); [k.on('front' if y < 0 else 'back', x, y, z).cyl((.07 * math.cos(n * .7 * s * (1 if y < 0 else -1)), .07 * math.sin(n * .7 * s * (1 if y < 0 else -1)), 0), (.07 * math.cos(n * .7 * s * (1 if y < 0 else -1)), .07 * math.sin(n * .7 * s * (1 if y < 0 else -1)), .0012), .018, 'dark', n=18, bevel=0) for y in (-w, w)]
        a, b = x - .225, x + .225; k.box(a, -w, .984, b, w, .990, 'steel', 0); [k.box(a, y, .984, b, y + .005, .990 + h, 'steel', 0) for y in (-w, w - .005)] if i else None
    L = 2.70 if t is None else 2.30 + .40 * t; y = .10; k.box(1.45, -y, .984, L, y, .990, 'steel', 0); [k.box(1.45, e, .984, L, e + .005, 1.10, 'steel', 0) for e in (-y, y - .005)]; [(k.box(2.75, .13 + .07 * j - .14, .842, 3.70, .13 + .07 * j - .08, .846, 'steel', 0), k.box(2.75, .13 + .07 * j - .14, .842, 3.70, .134 + .07 * j - .14, .93, 'steel', 0)) for j in range(3)]
    d = .0 if t != 3 else .17; k.cyl((2.05, .03, 1.50 - d), (2.05, .03, 1.64), .05, 'bright'); k.box(1.93, -.30, 1.30 - d, 2.17, .36, 1.50 - d, 'steel', .006); k.slab([(2.03, -.24), (2.07, -.24), (2.07, .30), (2.03, .30)], 1.16 - d, 1.30 - d, 'bright', .001)


def w29(k, t):
    """The bar turns its way through the housing until the tool shows at the front."""
    y = -.44 if t is None else (-.60, -.86, -1.10, -1.24)[t]; a0 = 0 if t is None else t * .9; k.box(-.95, .16, .40, .35, 1.20, .56, 'green', .014); k.box(-.72, .44, .56, .12, 1.12, 2.80, 'green', .020); [k.box(x, .40, .60, x + .10, .44, 2.74, 'bright', .003) for x in (-.68, -.02)]; k.box(-.74, .42, 2.78, .14, 1.14, 2.90, 'grey', .010); k.motor((-.30, .78, 2.90), (0, 0, 1), .13, .28, 'blue')
    k.box(-.84, -.06, .84, .24, .42, 1.62, 'green', .022); f = k.on('front', -.30, -.06, 1.16); f.cyl((0, 0, 0), (0, 0, .07), .20, 'cast', n=56); f.cyl((0, 0, .07), (0, 0, .11), .13, 'steel', n=48); f.plate(.28, .22, .20, .10, 'BORING 130'); [f.button(-.44, -.20 + .08 * i, m, .016) for i, m in enumerate(('red', 'white', 'go'))]
    k.cyl((-.30, -.10, 1.16), (-.30, y, 1.16), .075, 'bright', n=48); q = k.on('front', -.30, y, 1.16); q.on('top', 0, 0, 0, turn=math.degrees(a0)).box(-.16, -.03, -.09, .16, .03, -.02, 'steel', .004); q.on('top', 0, 0, 0, turn=math.degrees(a0)).box(.14, -.016, -.085, .175, .016, -.025, 'brass', .002); q.bolt(0, 0, .022)
    k.box(.70, -1.52, .30, .76, -1.46, 1.02, 'grey', .004); k.box(.58, -1.56, 1.02, .88, -1.44, 1.42, 'dark', .012); s = k.on('front', .73, -1.56, 0); s.box(-.12, 1.22, 0, .12, 1.38, .002, 'screen', 0); s.text('Z %d' % round((-.06 - y) * 1000), 0, 1.30, .06, 'go', .003); [s.button(-.08 + .06 * i, 1.11, m, .013) for i, m in enumerate(('go', 'red', 'white'))]
    if t is not None: k.swarf(-.42, -1.30, -.18, -1.04, .723, 40, 1300 + t)


def w59(k, t):
    """The hoist lowers the cover plate on the machine."""
    x = 1.10 if t is None else 0; k.box(x - .16, -.06, 2.50, x + .16, .14, 2.58, 'dark', .006); k.box(x - .13, -.10, 2.26, x + .13, .18, 2.52, 'orange', .014); z = 1.70 if t is None else (1.86, 1.68, 1.50, 1.38)[t]; k.tube([(x, .04, 2.26), (x, .04, z + .30)], .007, 'steel', False); k.box(x - .035, .0, z + .22, x + .035, .08, z + .32, 'yellow', .010); k.tube([(x, .04, z + .22), (x + .03, .04, z + .17), (x, .04, z + .13), (x - .03, .04, z + .16)], .010, 'steel'); k.tube([(x + .12, .0, 2.30), (x + .36, -.10, 1.8), (x + .36, -.14, 1.30)], .008, 'black'); k.box(x + .33, -.17, 1.12, x + .39, -.11, 1.30, 'yellow', .010)
    if t is None: k.box(-.92, .30, 1.32, .92, .64, 1.345, 'cream', .004); return
    p = z - .055; k.box(-.92, -.44, p, .92, .64, p + .025, 'cream', .004); [k.tube([(x, .04, z + .14), (a, b, p + .025)], .005, 'steel', False) for a in (-.70, .70) for b in (-.30, .46)]; [k.cyl((a, b, p + .025), (a, b, p + .045), .018, 'steel') for a in (-.70, .70) for b in (-.30, .46)]


def w67(k, t):
    """The head picks from the reels and sets part after part on the board."""
    n = 14 if t is None else 6 + 6 * t; k.box(-.22, .00, .955, .20, .20, .960, 'board', .0005); g = random.Random(21); spots = [(-.20 + .055 * (i % 7) + g.uniform(-.006, .006), .015 + .045 * (i // 7), g.uniform(.014, .034), g.uniform(.012, .026), g.choice(('black', 'black', 'steel', 'wood', 'blue'))) for i in range(28)]; [k.box(a, b, .960, a + w, b + d, .968, m, .0006) for a, b, w, d, m in spots[:n]]
    x, y, z = (.45, .08, .0) if t is None else ((-.30, -.27, -.05), (-.05, .06, -.05), (.24, -.27, -.05), (.06, .13, -.05))[t]; k.box(x - .05, -.30, 1.22, x + .05, .26, 1.30, 'orange', .006); q = k.shift(x, y, z); q.box(-.07, -.05, 1.10, .07, .05, 1.34 - z, 'dark', .008); [q.cyl((-.045 + .03 * i, -.02, 1.02 + .006 * (i % 2)), (-.045 + .03 * i, -.02, 1.10), .007, 'bright', n=16) for i in range(4)]; q.box(-.06, -.052, 1.16, .06, -.050, 1.24, 'go' if t is not None else 'grey', 0)
    [k.box(a, y0, z0, a + .26, y0 + .15, z0 + .004, 'board', .0005) for a, y0, z0 in ((-.94, .02, .955), (.70, .02, .955))]


def w68(k, t):
    """Boards ride in on the left and come out soldered on the right; the curve on the screen climbs."""
    n = 0 if t is None else t
    for x, done in ((-1.98 + .09 * n, 0), (1.58 + .09 * n, 1)): k.box(x, -.15, .905, x + .24, .13, .910, 'board', .0005); g = random.Random(5); [k.box(a, b, .910, a + .03, b + .022, .918, m, .0005) for a, b, m in [(x + g.uniform(.01, .19), g.uniform(-.14, .09), g.choice(('black', 'steel', 'blue'))) for _ in range(18)]]; [k.cyl((x + .02 + .05 * i, .115, .910), (x + .02 + .05 * i, .115, .9106), .008, 'bright' if done else 'grey', n=12, bevel=0) for i in range(5)]
    s = k.on('front', .32, -.34, 1.75); s.box(-.27, -.16, 0, .27, .16, .001, 'screen', 0); s.tube([(-.24, .13, .0015), (-.24, -.13, .0015), (.24, -.13, .0015)], .002, 'white', False); pts = [(-.24, -.12), (-.14, -.03), (-.04, .0), (.04, .03), (.10, .10), (.15, .02), (.23, -.10)]; s.tube([(x, y, .002) for x, y in pts], .0022, 'grey'); s.tube([(x, y, .003) for x, y in pts[:(7 if t is None else 3 + t)]], .0042, 'go'); x, y = pts[-1 if t is None else 2 + t]; s.cyl((x, y, .002), (x, y, .005), .011, 'yellow', n=18, bevel=0)


def w76(k, t):
    """The pressure climbs, is held and let off again; the red lamp stays on as long as there is any."""
    a = math.radians(215 - (0 if t is None else (90, 180, 180, 60)[t])); g = k.on('front', -.48, .12, 1.54); g.slab([(math.cos(a + e) * r, math.sin(a + e) * r) for r, e in ((.076, 0), (.010, 1.6), (.010, -1.6))], .0137, .0150, 'blue', 0); live = t is not None
    k.cyl((1.05, .40, 2.258), (1.05, .40, 2.34), .0425, 'spark' if live else 'red', n=36); d = k.on('top', 1.58, -.65, 1.05, tilt=18); d.box(-.26, -.02, 0, .10, .14, .003, 'screen', 0); d.text('0 BAR' if t is None else ('180 BAR', '350 BAR', '350 BAR', '90 BAR')[t], -.08, .06, .065, 'go' if t is None else 'yellow', .004)
    if t == 2: d.text('HOLD', -.08, .0, .035, 'go', .004)


def w04(k, t):
    """The hold-downs grip, the blade drops and the strip falls behind."""
    d = 0 if t is None else (0, .05, .12, .05)[t]; g = 0 if t in (None, 0) else .055; [k.cyl((-1.38 + .23 * i, -.17, .965 - g), (-1.38 + .23 * i, -.17, 1.08), .026, 'bright', n=24) for i in range(13)]; k.box(-1.50, -.02, 1.02 - d, 1.50, .03, 1.24, 'steel', .003); k.on('front', 0, -.02, 0).box(-1.50, 1.02 - d, 0, 1.50, 1.05 - d, .003, 'bright', 0)
    y = -.96; e = .22 if t in (None, 0, 1) else .0; k.box(-1.25, y, .903, .95, e, .909, 'steel', 0)
    if t == 3: k.box(-1.25, .06, .60, .95, .28, .606, 'steel', 0)


def w07(k, t):
    """The head follows the gears in the plate, and the water boils where the jet goes in."""
    x, y = (.80, .80) if t is None else ((-1.02, -.28), (-.36, -.44), (-.02, .20), (.30, .56))[t]; g = k.shift(x, 0, 0)
    for e in (-1.02, 1.12): g.box(-.12, e - .07, .87, .12, e + .07, 1.10, 'blue', .008)
    g.box(-.07, -1.08, 1.10, .07, 1.18, 1.30, 'light', .010); h = g.shift(0, y, 0); h.box(.07, -.09, 1.04, .15, .09, 1.44, 'dark', .008); h.cyl((.19, 0, 1.0), (.19, 0, 1.36), .030, 'bright'); h.cyl((.19, 0, .86), (.19, 0, 1.0), .016, 'steel', r2=.026); h.cyl((.19, 0, .815), (.19, 0, .86), .008, 'brass'); h.tube([(.19, 0, 1.36), (.19, .06, 1.62), (.0, .24, 1.70), (0, .50, 1.34)], .010, 'bright'); h.tube([(.19, .02, .98), (.30, .10, 1.2), (.10, .22, 1.46)], .009, 'yellow')
    if t is not None: h.cyl((.19, 0, .800), (.19, 0, .815), .003, 'shine', n=10); r = random.Random(1400 + t); [h.on('top', .19 + r.gauss(0, .06), r.gauss(0, .06), .801).cyl((0, 0, 0), (0, 0, .002), r.uniform(.003, .009), 'white', n=10, bevel=0) for _ in range(46)]


def w11(k, t):
    """The beam clamps the panel and the apron swings its edge up."""
    a = 0 if t is None else (0, 30, 88, 20)[t]; up = .05 if t is None else 0; [k.box(-1.48 + .37 * i, -.08, .936 + up, -1.115 + .37 * i, .10, 1.22 if not up else 1.24, 'steel', .004) for i in range(8)]; [k.slab([(-1.48 + .37 * i, -.10), (-1.115 + .37 * i, -.10), (-1.115 + .37 * i, -.08), (-1.48 + .37 * i, -.08)], .936 + up, .97 + up, 'bright', 0) for i in range(8)]
    p = (0, -.10, .930); q = k.swing(p, -a); q.box(-1.50, -.36, .80, 1.50, -.105, .928, 'green', .008); q.box(-1.50, -.135, .928, 1.50, -.105, .934, 'bright', .001); q.on('front', 0, -.36, 0).box(-1.48, .85, 0, 1.48, .88, .003, 'yellow', 0)
    b = 0 if t in (None, 0) else (a if t != 3 else 88); k.box(-1.20, -.10, .935, 1.10, .80, .938, 'steel', 0); k.swing((0, -.10, .936), -b).box(-1.20, -.30, .935, 1.10, -.10, .938, 'steel', 0)


def w14(k, t):
    """The slide strokes, the strip moves on by one step and the belt carries cups away."""
    z = 1.44 if t is None else (1.42, 1.26, 1.10, 1.26)[t]; k.box(-.62, -.36, z + .16, .62, .44, z + .70, 'blue', .014); f = k.on('front', 0, -.36, 0); f.box(-.60, z + .18, 0, .60, z + .22, .004, 'yellow', 0); f.plate(-.18, z + .36, .36, .18, 'SLIDE 160 MM'); f.bolts(-.54, z + .30, .54, z + .60, 2, 3, .012); k.box(-.56, -.22, z + .02, .56, .30, z + .16, 'steel', .005); [k.cyl((-.45 + .15 * i, .04, z - .04), (-.45 + .15 * i, .04, z + .02), .03, 'bright', n=26) for i in range(7)]; [k.cyl((x, y, z + .04), (x, y, z + .10), .045, 'brass', n=30) for x in (-.54, .54) for y in (-.18, .26)]
    n = 0 if t is None else t; [k.spin([(0, .026), (.036, .026), (.042, 0), (.058, 0)], (1.14 + .20 * i + .05 * n, .02, .802), (0, 0, 1), 'bright', 28) for i in range(4 if n < 3 else 3)]; r = k.on('right', 1.0, .10, 2.50); a = n * .8; r.cyl((.30 * math.cos(a), .30 * math.sin(a), .10), (.30 * math.cos(a), .30 * math.sin(a), .104), .05, 'black', n=28, bevel=0)


def w16(k, t):
    """The arm draws the tube round the die, and the carriage follows."""
    a = 0 if t is None else (0, 40, 90, 90)[t]; x = -1.30 if t is None else (-1.20, -1.08, -.94, -.94)[t]; k.box(x - .16, -.22, .82, x + .16, .22, 1.02, 'dark', .010); k.cyl((x + .10, .115, 1.06), (x + .24, .115, 1.06), .07, 'blue', n=40); k.box(x - .12, .02, 1.0, x + .12, .20, 1.14, 'dark', .008)
    c = Vector((.98, -.10, 1.06)); k.spin([(.0, .06), (.18, .06), (.185, .024), (.205, 0), (.185, -.024), (.18, -.06), (0, -.06)][::-1], c, (0, 0, 1), 'steel', 64); k.cyl(c + Vector((0, 0, .06)), c + Vector((0, 0, .12)), .05, 'bright', n=6)
    ang = lambda d: c + Vector((.215 * math.sin(math.radians(d)), .215 * math.cos(math.radians(d)), 0)); e = Vector((math.cos(math.radians(a)), -math.sin(math.radians(a)), 0)); pts = [Vector((x + .2, .115, 1.06))] + [ang(d) for d in range(0, int(a) + 1, 10)]; k.tube(pts + [pts[-1] + e * (.62 - .004 * a)], .024, 'bright', False)
    q = k.on('top', c.x, c.y, .96, turn=-a); q.box(-.06, .0, -.10, .44, .10, -.03, 'orange', .010); q.box(.02, .245, -.03, .34, .34, .17, 'steel', .006); q.box(.06, .06, -.10, .30, .34, -.03, 'orange', .008)


def w17(k, t):
    """The rolls pull the channel through, back and forth, and it curves a little more each time."""
    n = 0 if t is None else t; s = (1.05, 1.0, .92, .86)[n]; R = .62 * s; m = Vector((.05 * (n % 2), 0, 0)); lo = .74; c = Vector((0, 0, lo + .13 + R - .035)); f = k.on('front', 0, -.10, 0)
    for x, z, r in ((-.32, .74, .13), (.32, .74, .13), (0, 1.14, .13)): f.spin([(0, .10), (r, .10), (r, .065), (r * .62, .06), (r * .62, .01), (r, .005), (r, -.03), (0, -.03)], (x, z, .04), (0, 0, 1), 'steel', 56); f.cyl((x, z, .14), (x, z, .17), .045, 'bright', n=6); a = n * .9 * (1 if z > 1 else -1); f.cyl((x + .09 * math.cos(a), z + .09 * math.sin(a), .1405), (x + .09 * math.cos(a), z + .09 * math.sin(a), .142), .014, 'dark', n=16, bevel=0)
    b = [(math.sin(u) * R, c.z - math.cos(u) * R + .02) for u in [-1.15 + 2.3 * i / 30 + .08 * (n % 2) for i in range(31)]]; g = [(x * (R + .05) / R, c.z + .02 + (z - c.z - .02) * (R + .05) / R) for x, z in b]; f.slab(b + g[::-1], .055, .095, 'orange', .001)


def w19(k, t):
    """The slide pushes the tube into the hammering dies and draws it back with a narrow end."""
    x = -.10 if t is None else (-.10, .02, .12, .02)[t]; k.box(x - .34, -.10, .81, x - .06, .22, .96, 'dark', .010); k.box(x - .28, -.02, .96, x - .12, .14, 1.16, 'blue', .008); k.cyl((x - .20, -.14, .88), (x - .20, -.30, .88), .014, 'bright'); k.on('front', x - .20, -.28, .88).wheel(0, 0, .09, .02); k.cyl((x - .52, .06, 1.08), (.02 if t in (None, 3) and x < .05 else min(x + .10, .10), .06, 1.08), .024, 'bright', n=26)
    if t in (None, 3): k.cyl((.02, .06, 1.08), (.10, .06, 1.08), .024, 'bright', r2=.013, n=26)
    a0 = 0 if t is None else t * .5; l = k.on('left', .10, .06, 1.08); l.cyl((0, 0, 0), (0, 0, .012), .15, 'dark', n=52); [l.on('top', 0, 0, .012, turn=90 * i + math.degrees(a0)).box(.030, -.045, 0, .135, .045, .016, 'bright', .003) for i in range(4)]
    if t is not None: k.tube([(.06, -.16, 1.36), (.04, -.06, 1.26), (.04, .04, 1.13)], .008, 'coolant')


def w21(k, t):
    """Inside, the spindle goes from hole to hole of the second tombstone; outside, the finished one waits."""
    x, z = (.28, 1.55) if t is None else ((-.98, 1.52), (-.79, 1.52), (-.98, 1.30), (-.79, 1.30))[t]; k.box(-1.08, .02, .82, -.72, .34, 1.62, 'cast', .008); [[k.box(-1.05 + .19 * i, -.06, 1.24 + .22 * j - .07, -.91 + .19 * i, .02, 1.24 + .22 * j + .07, 'bright', .004) for i in range(2)] for j in range(2)]
    k.box(x + .06, .10, z - .16, x + .40, .50, z + .16, 'grey', .012); k.cyl((x + .06, .30, z), (x - .02, .30, z), .09, 'steel', n=40) if t is None else k.cyl((x, -.17, z - .02), (x, -.09, z - .02), .012, 'bright', n=16)
    if t is not None: k.box(x - .10, -.27, z + .08, x + .10, -.10, z + .26, 'dark', .010); k.cyl((x, -.19, z + .08), (x, -.19, z + .02), .045, 'steel', r2=.030); [k.tube([(x + a, -.18, z + .08), (x + a * .5, -.14, z + .02), (x, -.08, z - .03)], .006, 'shine') for a in (-.07, .07)]


def w24(k, t):
    """The chuck turns and the carriage takes its tool along the bar."""
    x = .30 if t is None else (.34, .24, .14, .04)[t]; a0 = 0 if t is None else t * .5; k.cyl((-.42, .07, 1.12), (-.30, .07, 1.12), .13, 'steel', n=52); r = k.on('right', -.30, .07, 1.12); [r.on('top', 0, 0, 0, turn=120 * i + math.degrees(a0)).box(.035, -.022, 0, .12, .022, .045, 'dark', .003) for i in range(3)]; k.cyl((-.30, .07, 1.12), (.50, .07, 1.12), .040, 'steel', n=36); k.cyl((x, .07, 1.12), (.50, .07, 1.12), .030, 'bright', n=36) if t is None else k.cyl((-.28, .07, 1.12), (x - .02, .07, 1.12), .0405, 'dark', n=36)
    k.box(x - .10, -.20, .945, x + .10, .22, .985, 'green', .006); k.box(x - .10, -.24, .74, x + .10, -.14, .96, 'green', .010); k.box(x - .05, -.16, .985, x + .05, .02, 1.05, 'cast', .005); k.box(x - .045, -.10, 1.05, x + .045, -.02, 1.12, 'dark', .004); k.box(x - .012, -.06, 1.105, x + .004, .035, 1.122, 'steel', .002); f = k.on('front', x, -.24, .86); f.wheel(-.05, 0, .055, .02); f.cyl((.05, .03, 0), (.05, .03, .05), .010, 'bright'); f.cyl((.05, .03, .05), (.09, .0, .06), .006, 'black', n=12)
    if t is not None: k.swarf(x - .08, -.10, x + .06, .16, .95, 24, 1500 + t); k.tube([(x, .035, 1.12), (x + .03, -.02, 1.17), (x + .05, -.03, 1.13), (x + .07, -.05, 1.06)], .003, 'copper')


def w27(k, t):
    """The table runs to and fro under the spinning wheel and throws a tail of sparks."""
    x = 0 if t is None else (-.20, -.06, .20, .06)[t]; k.box(x - .62, -.24, .72, x + .62, .12, .80, 'cast', .006); k.box(x - .34, -.18, .80, x + .34, .06, .87, 'steel', .004); [k.box(x - .33 + .045 * i, -.18, .8695, x - .325 + .045 * i, .06, .8705, 'brass', 0) for i in range(15)]; [k.box(x - .24 + .17 * i, -.13, .87, x - .13 + .17 * i, .01, .905, 'bright', .002) for i in range(3)]; [k.box(x + e, -.22, .80, x + e + .015, .10, 1.02, 'film', .002) for e in (-.60, .585)]
    k.box(-.15, -.02, 1.16, .15, .30, 1.46, 'cream', .014); k.cyl((0, -.14, 1.075), (0, -.02, 1.075), .06, 'steel'); k.cyl((0, -.10, 1.075), (0, -.05, 1.075), .165, 'white', n=64); f = k.on('front', 0, -.145, 1.075); f.slab([(.19 * math.cos(a), .19 * math.sin(a)) for a in [.0 + i * math.pi / 14 for i in range(15)]], -.12, .0, 'cream', .006); f.text('GRIND', 0, .10, .05, 'dark', .001)
    if t is not None: k.sparks((-.06, -.08, .912), (-1, -.15, .10), 44, .42, 1600 + t)


def w28(k, t):
    """The wire moves along the gear's outline, in the spray."""
    a = 0 if t is None else t * 1.45; x, y = -.16 + .14 * math.cos(a), .14 * math.sin(a); k.box(x - .06, y - .06, 1.24, x + .06, max(y + .06, .02), 1.48, 'grey', .008); k.cyl((x, y, 1.05), (x, y, 1.24), .034, 'steel', r2=.045); k.cyl((x, y, 1.01), (x, y, 1.05), .014, 'brass', r2=.030); k.cyl((x, y, .90), (x, y, 1.01), .0016, 'brass', n=8); k.tube([(-.74, .43, 1.53), (-.40, .20, 1.80), (x, y, 1.50)], .002, 'brass', False)
    if t is not None: g = random.Random(1700 + t); [k.on('top', x + g.gauss(0, .035), y + g.gauss(0, .035), .986).cyl((0, 0, 0), (0, 0, .002), g.uniform(.002, .006), 'white', n=8, bevel=0) for _ in range(34)]; k.cyl((x, y, .986), (x, y, .992), .006, 'arc', n=12, bevel=0)


def w34(k, t):
    """The wheels roll the can body through and close its seam."""
    y = -.52 if t is None else (-.62, -.52, -.42, -.32)[t] - .10; n = 0 if t is None else t; k.box(-.11, -.62, 1.16, .11, .04, 1.32, 'cast', .012); k.cyl((0, -.40, 1.32), (0, -.40, 1.50), .06, 'blue', n=36); k.box(-.05, -.60, 1.06, .05, -.50, 1.18, 'copper', .004)
    for z, s in ((.985, 1), (.728 + .06, -1)): k.cyl((-.022, -.56, z), (.022, -.56, z), .085 if s > 0 else .10, 'copper', n=56); r = k.on('right', .022, -.56, z); r.cyl((0, 0, 0), (0, 0, .02), .03, 'brass', n=6); r.cyl((.055 * math.cos(n * .8 * s), .055 * math.sin(n * .8 * s), 0), (.055 * math.cos(n * .8 * s), .055 * math.sin(n * .8 * s), .001), .010, 'black', n=14, bevel=0)
    k.box(-.34, y - .10, .888, .34, y + .46, .8925, 'steel', .0006); k.box(-.02, y - .10, .8925, .02, y + .46, .8935, 'dark', 0); k.box(-.018, -.56, .8935, .018, y + .46, .8945, 'copper', 0)
    if t is not None: k.spin([(0, -.010), (.010, -.005), (.013, 0), (.010, .005), (0, .010)], (.024, -.565, .897), (0, 0, 1), 'arc', 18); k.sparks((.02, -.58, .897), (.3, -1, .3), 26, .24, 1800 + t)


def w35(k, t):
    """Stud after stud is shot on the panel."""
    n = 14 if t is None else 8 + 3 * t; spots = [(-.44 + .15 * (i % 6), .10 - .17 * (i // 6)) for i in range(18)]; [(k.cyl((x, y, .828), (x, y, .872), .007, 'copper', n=14), k.cyl((x, y, .828), (x, y, .8292), .013, 'dark', n=16, bevel=0)) for x, y in spots[:n]]
    if t is None: k.cyl((.60, -.26, .83), (.60, -.10, .87), .028, 'dark', n=28); k.tube([(.60, -.10, .87), (.66, .0, .86), (.74, -.10, .80), (.86, -.34, .34)], .012, 'black'); return
    x, y = spots[n]; k.cyl((x, y, .830), (x, y, .885), .007, 'copper', n=14); k.cyl((x, y, .880), (x, y, .93), .018, 'brass', n=24); k.cyl((x, y, .93), (x, y, 1.10), .034, 'dark', n=30, bevel=.006); k.box(x - .016, y - .13, 1.02, x + .016, y - .02, 1.06, 'black', .006); [k.cyl((x + a, y, .829), (x + a, y, .96), .005, 'bright', n=12) for a in (-.045, .045)]; k.box(x - .055, y - .012, .95, x + .055, y + .012, .965, 'steel', .002); k.tube([(x, y, 1.10), (x + .06, y + .04, 1.28), (.60, .0, 1.04), (.74, -.20, .80), (.86, -.34, .34)], .012, 'black')
    k.spin([(0, -.009), (.009, -.004), (.012, 0), (.009, .004), (0, .009)], (x, y - .008, .834), (0, 0, 1), 'arc', 16); k.sparks((x, y, .834), (0, -1, .5), 24, .20, 1900 + t)


def w37(k, t):
    """The flame goes from joint to joint and each one is left bright."""
    done = 4 if t is None else t; [k.cyl((-.28 + .14 * i, -.012, .905), (-.28 + .14 * i, -.028, .905), .0186, 'bright', n=24, bevel=0) for i in range(done)]
    if t is None: k.cyl((.50, -.30, .82), (.66, -.26, .82), .012, 'brass'); return
    x = -.28 + .14 * t; p = Vector((x, -.02, .925)); d = Vector((.45, -.75, .62)).normalized(); k.cyl(p + d * .02, p + d * .10, .004, 'arc', r2=.008, n=16, bevel=0); k.cyl(p, p + d * .16, .005, 'shine', r2=.014, n=18, bevel=0); k.cyl(p + d * .16, p + d * .28, .008, 'copper', r2=.007); k.cyl(p + d * .28, p + d * .46, .014, 'brass'); k.tube([p + d * .46, p + d * .60 + Vector((.05, 0, -.08)), (.62, -.40, .90), (.66, -.26, .82)], .009, 'red'); k.cyl((x, -.024, .905), (x, -.032, .905), .0188, 'spark', n=24, bevel=0); k.cyl(p + Vector((-.004, 0, 0)), p + Vector((-.16, -.12, .10)), .0022, 'copper', n=8)


def w48(k, t):
    """The wheels spin and a part is turned against the right one."""
    n = 0 if t is None else t
    for x in (-.46, .46): k.cyl((x - .05, .05, 1.10), (x + .05, .05, 1.10), .185, 'cream', n=64, bevel=.02); r = k.on('right', x + .05, .05, 1.10); r.cyl((0, 0, 0), (0, 0, .012), .06, 'steel', n=36); r.bolt(0, 0, .018); [r.cyl((.12 * math.cos(a), .12 * math.sin(a), 0), (.12 * math.cos(a), .12 * math.sin(a), .0012), .012, 'carton', n=14, bevel=0) for a in [math.tau * i / 5 + n * .45 for i in range(5)]]
    if t is not None: d = (Vector((1, 0, .1)), Vector((1, 0, .4)), Vector((1, .1, .7)), Vector((1, 0, .3)))[t]; k.spin([(0, -.05), (.03, -.05), (.036, -.03), (.022, 0), (.040, .04), (0, .05)], (.46, -.165, 1.06), d, 'bright', 32); g = random.Random(2000 + t); [k.cyl(p, p + Vector((0, .004, .004)), .0014, 'cream', n=6, bevel=0) for p in [Vector((.46 + g.gauss(0, .06), -.17 - g.uniform(0, .10), 1.0 - g.uniform(0, .22))) for _ in range(50)]]


def w22(k, t):
    """The cradle tilts and the table turns under the spindle: a pump wheel gets its blades."""
    a, turn = (0, 0) if t is None else ((-18, 0), (-34, 40), (-46, 80), (-28, 120))[t]; q = k.swing((0, .19, 1.06), a); [q.box(x, .10, .98, x + .06, .28, 1.12, 'grey', .008) for x in (-.62, .44)]; q.box(-.62, .02, .90, .50, .36, .98, 'grey', .010); q.cyl((-.06, .19, .98), (-.06, .19, 1.04), .24, 'steel', n=64)
    c = q.on('top', -.06, .19, 1.04, turn=turn); c.cyl((0, 0, 0), (0, 0, .05), .17, 'bright', n=56); c.spin([(0, .20), (.05, .20), (.07, .12), (.16, .05), (0, .05)], (0, 0, 0), (0, 0, 1), 'bright', 48); [c.on('top', 0, 0, 0, turn=36 * i).slab([(.05, -.004), (.155, .030), (.155, .040), (.05, .006)], .05, .16, 'bright', .001) for i in range(10)]
    x, y, z = (.34, .40, 1.62) if t is None else ((.02, .10, 1.36), (-.12, .06, 1.38), (-.02, .02, 1.36), (-.14, .12, 1.36))[t]; k.box(x - .16, y + .02, z + .20, x + .16, .69, 2.10, 'grey', .014); k.cyl((x, y + .16, z + .06), (x, y + .16, z + .20), .075, 'steel', n=40); k.cyl((x, y + .16, z), (x, y + .16, z + .06), .045, 'orange', r2=.060); k.cyl((x, y + .16, z - .10), (x, y + .16, z), .012, 'bright')
    if t is not None: [k.tube([(x + e, y + .12, z + .18), (x + e * .5, y + .13, z + .05), (x, y + .155, z - .09)], .006, 'shine') for e in (-.08, .08)]


def w36(k, t):
    """The head follows the seam of one housing after another; the seam glows where the light is."""
    x = .30 if t is None else (-.86, -.76, -.36, -.26)[t]; k.box(x - .10, .28, 1.50, x + .10, .46, 1.80, 'blue', .010); k.box(x - .06, .0, 1.56, x + .06, .30, 1.68, 'light', .008); k.box(x - .05, -.08, 1.34, x + .05, .02, 1.70, 'dark', .008); k.cyl((x, -.03, 1.22), (x, -.03, 1.34), .020, 'brass', r2=.040); k.tube([(x, -.02, 1.70), (x + .06, .16, 1.86), (x + .02, .36, 1.88)], .014, 'yellow')
    [(k.box(c - .15, -.18, .80, c + .15, .12, .86, 'cast', .004), k.box(c - .13, -.15, .86, c + .13, .09, .98, 'steel', .010), [k.box(c + a - .02, -.20, .86, c + a + .02, -.15, .93, 'red', .003) for a in (-.09, .09)]) for c in (-.81, -.31, .19)]
    done = 3 if t is None else t / 2; [k.box(c - .11, -.032, .98, min(c + .11, c - .11 + .22 * max(0, done - i)), -.026, .983, 'copper', 0) for i, c in enumerate((-.81, -.31, .19)) if done > i]
    if t is not None: k.cyl((x, -.029, .982), (x, -.029, 1.22), .0025, 'shine', n=10, bevel=0); k.spin([(0, -.014), (.012, -.007), (.016, 0), (.012, .007), (0, .014)], (x, -.029, .986), (0, 0, 1), 'arc', 20); k.sparks((x, -.029, .99), (.2, -.6, .8), 26, .26, 2100 + t)


def w38(k, t):
    """The ram squeezes a rivet, lifts, and the hinge moves on to the next hole."""
    n = 0 if t is None else t; z = 1.12 if t is None else (1.10, 1.022, 1.10, 1.022)[t]; k.cyl((0, -.14, z + .03), (0, -.14, 1.46), .045, 'bright', n=36); k.cyl((0, -.14, z), (0, -.14, z + .03), .022, 'dark', r2=.040); done = 4 if t is None else (1, 1, 2, 2)[t]; x = .09 - .06 * done
    k.box(x - .12, -.23, .985, x + .12, -.05, .992, 'steel', .001); k.box(x - .12, -.16, .992, x + .12, .02, .999, 'steel', .001); k.cyl((x - .12, .03, .996), (x + .12, .03, .996), .014, 'bright', n=18); [k.spin([(0, .010), (.007, .008), (.011, 0), (0, 0)], (x - .09 + .06 * i, -.14, .999), (0, 0, 1), 'copper' if i < done else 'black', 18) for i in range(4)]; [k.box(e, -.52, .90, e + .03, -.49, 1.36, 'yellow', .004) for e in (-.32, .29)]


def w39(k, t):
    """The gun draws an even bead round the panel on its jig."""
    p = [(-.26, -.20), (.12, -.20), (.12, .04), (-.26, .04), (-.26, -.20)]; n = 4 if t is None else t + .55
    pts = [Vector((*p[0], .929))] + [Vector((*q, .929)) for q in p[1:int(n) + 1]]
    if n % 1: a, b = Vector((*p[int(n)], .929)), Vector((*p[int(n) + 1], .929)); pts.append(a + (b - a) * (n % 1))
    k.tube(pts, .0065, 'white', False); e = pts[-1] if t is not None else Vector((-.46, .0, 1.04)); d = Vector((.10, -.18, .95)).normalized(); m = lambda s: e + d * s
    k.cyl(m(.004), m(.09), .004, 'orange', r2=.012, n=18); k.cyl(m(.09), m(.33), .030, 'white', n=30); k.cyl(m(.33), m(.36), .034, 'dark', n=30); k.cyl(m(.36), m(.52), .009, 'bright'); g = m(.34); k.box(g.x - .018, g.y - .15, g.z - .12, g.x + .018, g.y - .02, g.z - .02, 'blue', .008); k.tube([m(.34), (e.x * .5 - .12, -.18, 1.52), (-.25, -.19, 1.75)], .004, 'dark')


def w41(k, t):
    """Stones and parts roll round the bowl."""
    n = 0 if t is None else t; g = random.Random(12)
    for i in range(330):
        r, a, tilt = g.uniform(.245, .635), g.uniform(0, math.tau), g.uniform(0, 3); a += n * .16 * (1.2 - r); p = Vector((r * math.cos(a), .10 + r * math.sin(a), .50 + .322 + .022 * math.sin((r - .24) * 8) + g.uniform(-.006, .012)))
        d = Vector((math.cos(tilt + n * .7), math.sin(tilt + n * .7), g.uniform(-.5, .9)))
        if i % 9 == 0: k.spin([(.020, 0), (.038, 0), (.038, .022), (.020, .022), (.020, 0)], p + Vector((0, 0, .008)), d, 'bright' if n % 2 or i % 2 else 'steel', 24)
        else: k.cyl(p - d * .012, p + d * .016, .020, ('stone', 'grey', 'cream')[i % 3], n=3, bevel=.002)
    if t is not None: k.tube([(-.46, .22, .92), (-.44, .22, .87), (-.44, .22, .83)], .006, 'shine')


def w44(k, t):
    """The housing on the mat gets its tape strip by strip, then its plugs."""
    n = 4 if t is None else t; x, y = -.04, -.10; k.box(x - .20, y - .13, .904, x + .20, y + .13, 1.03, 'steel', .010); k.cyl((x, y, 1.03), (x, y, 1.05), .07, 'bright', n=44); k.cyl((x, y, 1.05), (x, y, 1.0504), .045, 'black', n=36, bevel=0)
    strips = ((x - .202, y - .132, x + .202, y - .085), (x - .202, y + .085, x + .202, y + .132), (x - .202, y - .085, x - .12, y + .085)); [k.box(a, b, .985, c, d, 1.0315, 'coolant', .0006) for a, b, c, d in strips[:n]]
    if n > 2: k.cyl((x, y, 1.05), (x, y, 1.085), .044, 'red', r2=.052, n=36)
    if t is not None and t < 3: a, b, c, d = strips[t]; e = (.14, -.02, .06)[t]; k.box(a, b, 1.0315, a + (c - a) * .6, d, 1.0325, 'coolant', 0); q = k.on('front', x + e, b, 1.09); q.spin([(.038, 0), (.062, 0), (.062, -(d - b if t < 2 else .06)), (.038, -(d - b if t < 2 else .06)), (.038, 0)], (0, 0, 0), (0, 0, 1), 'coolant', 40)


def w47(k, t):
    """The cover turns on its stand while the gun sweeps up and down and colours it."""
    n = 0 if t is None else t; q = k.on('top', -.30, .40, .56, turn=n * 24 - 20); q.cyl((0, 0, 0), (0, 0, .04), .30, 'grey', n=48); done = 4 if t is None else n + 1; [q.box(-.38, -.24, .04 + .16 * i, .38, .24, .20 + .16 * i, 'orange' if 3 - i < done else 'grey', .004) for i in range(4)]; [q.on('front', -.20 + .20 * i, -.241, .36).cyl((0, 0, 0), (0, 0, .001), .055, 'dark', n=30, bevel=0) for i in range(3)]
    z = .90 if t is None else 1.14 - .16 * n; x, y = (.66, -.10) if t is None else (.42, .10); k.box(x - .10, y - .10, .06, x + .10, y + .10, .10, 'dark', .004); k.box(x - .025, y - .025, .10, x + .025, y + .025, 1.50, 'light', .004); k.box(x - .05, y - .05, z - .06, x + .05, y + .05, z + .06, 'blue', .008); d = Vector((-.80, .42, 0)).normalized(); a = Vector((x, y, z)); k.cyl(a, a + d * .20, .018, 'dark'); k.cyl(a + d * .20, a + d * .24, .024, 'bright', r2=.014); k.cyl(a + d * .10 - Vector((0, 0, .10)), a + d * .10, .030, 'steel', n=30); k.tube([a, a + Vector((.10, -.06, -.20)), (x + .12, y - .04, .30), (.60, .0, .08)], .011, 'red')
    if t is not None: g = random.Random(2200 + t); s = Vector((-d.y, d.x, 0)); [k.cyl(p, p + d * .012, .0028, 'orange', n=6, bevel=0) for p in [a + d * (.26 + u * .26) + s * g.gauss(0, .07) * u + Vector((0, 0, g.gauss(0, .07) * u)) for u in [g.random() for _ in range(110)]]]


def w49(k, t):
    """The fan turns."""
    n = 0 if t is None else t; h = k.on('front', .63, -.76, .56); h.cyl((0, 0, -.12), (0, 0, -.02), .045, 'dark', n=30)
    for i in range(4): q = h.on('top', 0, 0, -.06, turn=90 * i + 23 * n); q.slab([(.04, -.02), (.19, -.07), (.20, .03), (.04, .03)], -.006, .006, 'grey', .003)


def w54(k, t):
    """A bearing hangs on the crossbar and the display counts up to the fitting temperature."""
    k.box(-.40, -.02, 1.425, .20, .10, 1.52, 'cast', .004); f = k.on('front', -.10, -.16, 0); f.text('- - -' if t is None else ('45 C', '70 C', '95 C', '110 C')[t], 0, .99, .070, 'go', .003)
    if t is None: return
    r, c = .20, Vector((-.13, .04, 1.385)); d = (1, 0, 0); ring = lambda a, b, m: k.spin([(a, 0), (b, 0), (b, .06), (a, .06), (a, 0)], c, d, m, 60); ring(.105, .135, 'bright'); ring(.168, r, 'bright'); ring(.136, .167, 'brass'); q = k.on('right', c.x + .062, c.y, c.z); [q.spin([(0, -.012), (.011, -.006), (.014, 0), (.011, .006), (0, .012)], (.1515 * math.cos(a), .1515 * math.sin(a), 0), (0, 0, 1), 'steel', 14) for a in [math.tau * i / 14 for i in range(14)]]
    k.tube([(c.x + .06, c.y - .185, c.z), (.06, -.26, 1.20), (.12, -.24, 1.0), (.10, -.17, .94)], .004, 'red'); k.box(c.x + .058, c.y - .20, c.z - .015, c.x + .075, c.y - .165, c.z + .015, 'dark', .003)
    if t > 1: [k.tube([(-.10 + e, .04, 1.60), (-.12 + e, .04, 1.66), (-.08 + e, .04, 1.72), (-.10 + e, .04, 1.78 + .02 * t)], .0035, 'white') for e in (-.10, 0, .10)]


def w55(k, t):
    """The lifter takes a cover from the pallet, carries it over and lowers it on the housing."""
    p = Vector((.10, .10, 1.60)) if t is None else Vector(((-.57, -.22, .66), (-.30, -.30, 1.22), (.40, -.12, 1.22), (.46, -.09, 1.085))[t]); c = Vector((.70, .64, 2.20)); e = Vector((p.x, p.y, 2.20)); d = (e - c).normalized(); a = math.degrees(math.atan2(d.y, d.x)); q = k.on('top', c.x, c.y, 2.20, turn=a); q.box(.06, -.05, -.07, 1.62, .05, .07, 'yellow', .008); q.box(-.10, -.10, -.09, .10, .10, .09, 'dark', .010); L = (e - c).length; q.box(L - .09, -.07, -.14, L + .09, .07, -.07, 'dark', .006)
    k.tube([Vector((p.x, p.y, 2.06)), Vector((p.x, p.y, p.z + .30))], .045, 'grey', False); [k.cyl((p.x, p.y, z), (p.x, p.y, z + .012), .054, 'dark', n=30) for z in [p.z + .32 + .06 * i for i in range(max(1, int((1.70 - p.z) / .06) + 1))] if z < 2.04]; k.box(p.x - .10, p.y - .06, p.z + .18, p.x + .10, p.y + .06, p.z + .30, 'blue', .012); [k.tube([(p.x + s * .10, p.y, p.z + .24), (p.x + s * .24, p.y - .04, p.z + .24), (p.x + s * .30, p.y - .16, p.z + .24)], .013, 'black') for s in (-1, 1)]
    k.box(p.x - .24, p.y - .03, p.z + .10, p.x + .24, p.y + .03, p.z + .14, 'light', .005); k.cyl((p.x, p.y, p.z + .14), (p.x, p.y, p.z + .18), .03, 'bright'); [(k.cyl((p.x + x, p.y, p.z + .03), (p.x + x, p.y, p.z + .10), .014, 'bright'), k.cyl((p.x + x, p.y, p.z), (p.x + x, p.y, p.z + .03), .060, 'orange', r2=.024, n=36)) for x in (-.19, .19)]
    if t is not None: k.box(p.x - .28, p.y - .23, p.z - .115, p.x + .28, p.y + .23, p.z, 'cast', .016)


def w56(k, t):
    """The first shaft goes in, then the second, and the hoist lowers the cover."""
    turn = 0 if t is None else 12 * t; q = k.on('top', 0, .02, .68, turn=turn); q.box(-.36, -.24, 0, .36, .24, .05, 'cast', .010); [q.box(a, b, .05, c, d, .30, 'green', .010) for a, b, c, d in ((-.36, -.24, .36, -.20), (-.36, .20, .36, .24), (-.36, -.20, -.32, .20), (.32, -.20, .36, .20))]; q.box(-.32, -.20, .05, .32, .20, .07, 'dark', 0); n = 2 if t is None else min(2, t)
    for i, (x, r, w) in enumerate(((-.17, .135, .07), (.12, .155, .06))[:n]): g = q.on('front', x, 0, .26); g.slab([(r * (1.0 if m % 4 in (1, 2) else .89) * math.cos(math.tau * m / 88), r * (1.0 if m % 4 in (1, 2) else .89) * math.sin(math.tau * m / 88)) for m in range(88)], -w / 2 + .03 * i, w / 2 + .03 * i, 'bright', 0); g.cyl((0, 0, -.27), (0, 0, .30), .026, 'steel', n=30); [g.cyl((0, 0, e), (0, 0, e + .035), .062, 'brass', n=36) for e in (-.235, .20)]
    y = .02 if t in (2, 3) else 1.0; k.box(-1.78, y - .05, 2.62, 1.78, y + .05, 2.74, 'yellow', .006); k.box(-.12, y - .09, 2.46, .12, y + .09, 2.62, 'orange', .012); z = 1.90 if t is None or t < 2 else (1.62 if t == 2 else 1.22); k.cyl((0, y, z), (0, y, 2.46), .006, 'dark', n=10); k.spin([(0, -.03), (.03, -.02), (.034, .02), (0, .04)], (0, y, z), (0, 0, 1), 'orange', 26)
    if t in (2, 3): c = q.shift(0, 0, z - .68 - .32); c.box(-.36, -.24, .0, .36, .24, .04, 'green', .010); c.box(-.30, -.18, .04, .30, .18, .16, 'green', .040); [k.tube([(0, y, z - .02), (s * .22, y, z - .17)], .005, 'bright', False) for s in (-1, 1)]


def w57(k, t):
    """The belt carries the drives on and each station adds its part; the clock counts the takt."""
    dx = 0 if t is None else .46 * t; f = k.on('front', 0, .66, 0); f.text('TAKT 90 s' if t is None else ('TAKT 72 s', 'TAKT 48 s', 'TAKT 24 s', 'TAKT 0 s')[t], 0, 2.66, .15, 'go', .001); f.text('41 / 60', 0, 2.51, .11, 'yellow', .001)
    for i in range(6):
        x = -4.60 + 1.84 * i + dx - .46
        if not -4.5 < x < 4.5: continue
        n = i; k.box(x - .26, -.20, .80, x + .26, .12, .83, 'wood', .004); k.box(x - .20, -.14, .83, x + .20, .06, .86, 'dark', .004); q = k.shift(x, -.04, .86); q.box(-.16, -.08, 0, .02, .08, .17, 'green', .010)
        if n > 1: q.cyl((.02, 0, .09), (.20, 0, .09), .070, 'blue', n=36); [q.cyl((.05 + .03 * j, 0, .09), (.06 + .03 * j, 0, .09), .076, 'blue', n=36, bevel=0) for j in range(5)]
        if n > 2: q.cyl((.20, 0, .09), (.23, 0, .09), .072, 'black', n=36)
        if n > 3: q.box(.06, -.04, .15, .16, .04, .21, 'light', .006)
        if n > 4: q.box(-.12, -.081, .05, -.04, -.080, .11, 'white', 0)
        q.cyl((-.07, -.11, .08), (-.07, -.08, .08), .022, 'bright', n=24)
    for i in range(5): x = -3.68 + 1.84 * i + .30; z = 1.50 if t is None or (t + i) % 2 else 1.22; k.tube([(x, .0, 2.16), (x + .02, .0, (z + 2.1) / 2), (x, .0, z + .20)], .006, 'orange'); k.cyl((x, .0, z), (x, .0, z + .20), .024, ('blue', 'red', 'blue', 'yellow', 'blue')[i], n=26); k.cyl((x, .0, z - .06), (x, .0, z), .007, 'bright')


def w58(k, t):
    """The arm drives four screws into the cover, corner after corner."""
    at = ((-.09, -.16), (.05, -.16), (.05, -.06), (-.09, -.06)); n = 4 if t is None else t
    for x0 in (-.20, .16): k.box(x0 - .13, -.21, .88, x0 + .13, .0, .90, 'steel', .003); k.box(x0 - .11, -.19, .90, x0 + .11, -.02, .97, 'white', .010); [k.cyl((x0 + a + .02, b + .005, .97), (x0 + a + .02, b + .005, .974), .010, 'bright' if x0 > 0 or i < n else 'black', n=16, bevel=0) for i, (a, b) in enumerate(at)]
    x, y, z = (-.30, .06, 1.30) if t is None else (-.18 + at[t][0], at[t][1] + .005, .976); s = Vector((-.30, .38, 1.12)); w = Vector((x, y, z + .34)); m = (s + w) / 2; m = Vector((m.x - .06, m.y + .08, max(s.z, w.z) + .24))
    k.cyl((-.30, .38, .96), (-.30, .38, 1.10), .075, 'white', n=44); [k.spin([(0, -.07), (.055, -.06), (.066, 0), (.055, .06), (0, .07)], c, (1, 0, 0), 'blue', 40) for c in (s, m, w)]; [k.cyl(a, b, .048, 'white', r2=.040, n=40) for a, b in ((s, m), (m, w))]
    k.cyl((x, y, z + .18), (x, y, z + .32), .034, 'dark', n=32); k.cyl((x, y, z + .05), (x, y, z + .18), .020, 'orange', n=28); k.cyl((x, y, z), (x, y, z + .05), .006, 'bright', n=14); k.tube([(x, y + .03, z + .24), (x + .16, y + .16, z + .50), (.42, .34, 1.48), (.60, .37, 1.20)], .009, 'coolant')


def w69(k, t):
    """The nozzle fills the modules on the tray one after another with resin."""
    n = 8 if t is None else 2 * t + 1; k.box(-.52, -.38, .87, .52, .22, .90, 'cast', .005); k.box(-.40, -.34, .90, .24, .10, .915, 'blue', .004); at = [(-.32 + .16 * (i % 4), -.24 + .20 * (i // 4)) for i in range(8)]
    for i, (x, y) in enumerate(at): k.box(x - .065, y - .075, .915, x + .065, y + .075, .99, 'black', .005); k.box(x - .055, y - .065, .9895, x + .055, y + .065, .9905, 'brass' if i < n else 'go', 0); [k.box(x - .04 + .03 * j, y - .03, .9905, x - .025 + .03 * j, y + .02, .9915, 'dark', 0) for j in range(3)] if i >= n else None
    x, y, z = (.40, .10, 1.10) if t is None else (*at[2 * t + 1], 1.0); k.box(x - .07, .20, 1.30, x + .07, .27, 1.46, 'dark', .008); k.box(x - .035, y - .02, 1.36, x + .035, .20, 1.42, 'light', .006); k.box(x - .045, y - .045, z + .24, x + .045, y + .045, 1.44, 'steel', .008); k.cyl((x, y, z + .06), (x, y, z + .24), .013, 'white', n=20); k.screws((x, y, z + .07), (x, y, z + .22), .012, 'green', 7); k.cyl((x, y, z), (x, y, z + .06), .004, 'white', r2=.012, n=16); [k.tube([(x + s * .03, y, 1.44), (x + s * .08, .16, 1.62), (a, .24, 1.70), (a, .30, 1.74)], .011, m) for s, a, m in ((-1, -.36, 'cream'), (1, .10, 'orange'))]
    if t is not None: k.cyl((x, y, .990), (x, y, z), .003, 'brass', n=10, bevel=0); k.box(x - .055, y - .065, .9905, x + (-.01, .02, .03, .05)[t], y + .065, .9910, 'brass', 0)


def w73(k, t):
    """The stylus creeps along the shaft and the trace grows on the screen."""
    y = -.02 if t is None else (-.12, -.06, .0, .06)[t]; z = 1.24 if t is None else 1.17; k.box(-.02, .06, z - .05, .12, .10, z + .06, 'dark', .006); k.box(-.24, .0, z - .035, .10, .07, z + .035, 'blue', .008); k.on('front', -.08, .0, z).text('SURF', 0, 0, .036, 'white', .001); k.box(-.36, y - .012, z - .008, -.22, y + .012, z + .010, 'steel', .003); k.box(-.36, y - .012, z - .008, -.24, .05, z + .006, 'steel', .002); k.cyl((-.32, y, z - .052), (-.32, y, z - .008), .003, 'red', r2=.009, n=14)
    f = k.on('front', .50, .20, 1.14, tilt=-8); f.text('Ra 0.8' if t in (None, 3) else 'Ra . . .', -.06, .085, .042, 'go', .002); g = random.Random(5); m = 60 if t is None else 15 * (t + 1); f.tube([(-.17 + .0057 * i, -.03 + g.uniform(-.034, .034), .002) for i in range(m)], .0012, 'shine', False)


def w74(k, t):
    """The screw lifts the sample to the diamond, the load comes on and the needle shows the hardness."""
    up = 0 if t is None else (.0, .05, .058, .058)[t]; n = 0 if t is None else t; k.screws((-.24, -.14, .97), (-.24, -.14, 1.16 + up), .032, 'steel', 12); w = k.on('top', -.24, -.14, 1.0); w.spin([(.10, 0), (.115, .0), (.115, .02), (.10, .02), (.10, 0)], (0, 0, 0), (0, 0, 1), 'dark', 48); [w.on('top', 0, 0, .004, turn=120 * i + 40 * min(n, 2)).box(.03, -.010, 0, .105, .010, .012, 'dark', .003) for i in range(3)]; k.cyl((-.24, -.14, 1.16 + up), (-.24, -.14, 1.19 + up), .065, 'steel', n=44)
    if t is not None: k.cyl((-.24, -.14, 1.19 + up), (-.24, -.14, 1.255 + up), .048, 'bright', n=44)
    k.cyl((-.24, -.14, 1.36), (-.24, -.14, 1.44), .028, 'steel', n=30); k.cyl((-.24, -.14, 1.313), (-.24, -.14, 1.36), .004, 'bright', r2=.018, n=22); a = math.radians((90, 90, 200, -20)[n]); f = k.on('front', -.24, -.26, 1.57); f.slab([(.006 * math.sin(a), -.006 * math.cos(a)), (.080 * math.cos(a), .080 * math.sin(a)), (-.006 * math.sin(a), .006 * math.cos(a)), (-.02 * math.cos(a), -.02 * math.sin(a))], .032, .034, 'red', 0); f.cyl((0, 0, .032), (0, 0, .038), .010, 'black', n=20)


def w78(k, t):
    """Both shafts turn, the brake's torque curve grows on the screen."""
    a = 0 if t is None else 1.1 * t
    for x, X in ((-.90, -.44), (.04, .44)):
        k.cyl((x, .02, .96), (X, .02, .96), .030, 'bright', n=32); m = (x + X) / 2; k.cyl((m - .07, .02, .96), (m - .005, .02, .96), .080, 'steel', n=44); k.cyl((m + .005, .02, .96), (m + .07, .02, .96), .080, 'steel', n=44); k.cyl((m - .005, .02, .96), (m + .005, .02, .96), .074, 'orange', n=40, bevel=0); [k.cyl((m - .074, .02 + .055 * math.cos(b), .96 + .055 * math.sin(b)), (m + .074, .02 + .055 * math.cos(b), .96 + .055 * math.sin(b)), .010, 'dark', n=12) for b in [a + math.tau * i / 6 for i in range(6)]]; k.box(m - .068, .02 + .078 * math.cos(a) - .012, .96 + .078 * math.sin(a) - .012, m - .01, .02 + .078 * math.cos(a) + .012, .96 + .078 * math.sin(a) + .012, 'yellow', .002)
    f = k.on('front', 1.54, .06, 1.02, tilt=-8); f.text('READY' if t is None else ('600 rpm', '1200 rpm', '1800 rpm', '2400 rpm')[t], -.06, .11, .050, 'go', .002); n = 1 if t is None else t + 1; f.tube([(-.20, -.12, .002), (.20, -.12, .002)], .0012, 'light', False)
    if t is not None: f.tube([(-.20 + .1 * i, -.12 + .16 * (1 - math.exp(-.7 * i)), .002) for i in range(n + 1)], .0026, 'orange'); f.tube([(-.20 + .1 * i, -.10 + .03 * i, .002) for i in range(n + 1)], .0022, 'shine')


# --- storage and shipping: nothing moves, so one picture for each way they stand --------------------------------------
def load(k, x, y, z, seed):
    """A pallet with one of four loads, its low corner at x, y, z."""
    q = k.shift(x + .60, y + .50, z); pallet(q, -.60, -.50); n = seed % 4
    if n == 0: [cartons(q, -.58, -.48, .146 + .36 * i, 1.16, .96, .36, 3, 2, seed + i) for i in range(2)]
    elif n == 1: q.box(-.56, -.46, .146, .56, .46, .96, 'white', .03); q.box(-.565, -.465, .50, .565, .465, .56, 'strap', .001)
    elif n == 2: q.box(-.56, -.46, .146, .56, .46, .80, 'wood', .006); [q.box(-.57, -.47, z, .57, .47, z + .08, 'carton', .003) for z in (.16, .43, .71)]; [q.box(x - .04, -.475, .146, x + .04, .475, .80, 'carton', .003) for x in (-.5, .5)]
    else: [tote(q.shift(0, 0, .146 + .31 * i), -.58 + .59 * j, -.46, .56, .92, .30, ('blue', 'grey', 'green')[(seed + i + j) % 3]) for i in range(2) for j in range(2)]


def uprights(k, xs, y, Y, h, mat='blue'):
    """Rack frames: two perforated posts with zigzag braces, foot plates and a yellow guard in front."""
    for x in xs:
        for b in (y, Y - .08): k.box(x - .045, b, .01, x + .045, b + .08, h, mat, .004); k.box(x - .08, b - .03, 0, x + .08, b + .11, .012, 'steel', .002); f = k.on('front', x, b, 0); [f.box(-.012, .12 + .10 * i, 0, .012, .16 + .10 * i, .001, 'black', 0) for i in range(int((h - .2) / .10))]
        n = max(2, int(h / .9)); s = (h - .3) / n; [k.cyl((x, y + .06 if i % 2 else Y - .06, .15 + s * i), (x, Y - .06 if i % 2 else y + .06, .15 + s * (i + 1)), .014, mat, n=10) for i in range(n)]; k.box(x - .07, y - .10, 0, x + .07, y - .05, .40, 'yellow', .010)


def s00(k):
    """Selective pallet rack: one bay with four levels of mixed loads."""
    uprights(k, (-1.30, 1.30), -.50, .50, 5.6)
    for n, z in enumerate((1.50, 2.95, 4.40)): [k.box(-1.26, y, z - .13, 1.26, y + .05, z, 'orange', .004) for y in (-.50, .45)]; f = k.on('front', 0, -.50, 0); [f.box(x - .09, z - .10, 0, x + .09, z - .03, .002, 'white', 0) for x in (-.62, .62)]; [f.text('A-%d%d' % (n + 2, j + 1), x, z - .065, .045, 'black', .003) for j, x in enumerate((-.62, .62))]
    for n, z in enumerate((.0, 1.50, 2.95, 4.40)): [load(k, x, -.50, z, n * 2 + j) for j, x in enumerate((-1.23, .03)) if (n, j) != (3, 1)]
    f = k.on('front', 0, -.51, 0); f.box(-.40, 1.38, .0, .0, 1.49, .004, 'yellow', 0); f.text('MAX 2 T', -.20, 1.435, .06, 'black', .005)


def s01(k):
    """Drive-in rack: three lanes with rails, pallets behind each other."""
    xs = (-2.90, -.97, .97, 2.90); uprights(k, xs, -1.35, .0, 5.6, 'green'); [(k.box(x - .045, 1.27, .01, x + .045, 1.35, 5.6, 'green', .004), k.box(x - .02, -.05, 5.50, x + .02, 1.30, 5.56, 'green', .003)) for x in xs]
    for z in (1.60, 3.40): [k.box(x + s, -1.35, z - .07, x + s + .10, 1.35, z, 'orange', .004) for x in xs for s in (-.13, .03) if -2.95 < x + s < 2.95]
    [k.box(-2.94, y, 5.56, 2.94, y + .06, 5.64, 'green', .004) for y in (-1.35, 1.29)]; [k.box(x - .16, -1.35, .0, x - .10, 1.30, .14, 'yellow', .010) for x in xs[1:]]; [k.box(x + .10, -1.35, .0, x + .16, 1.30, .14, 'yellow', .010) for x in xs[:-1]]
    for i in range(3): x = -1.94 + 1.94 * i; [load(k.shift(x, 0, 0), -.60, y, z, (1, 2, 0)[i]) for z in (0, 1.60, 3.40) for y in ((-1.25, .10) if (i, z) != (1, 0) else (.10,))]


def s02(k):
    """Cantilever rack: arms with bar, tube and angle by length."""
    for x in (-2.1, -.7, .7, 2.1): k.box(x - .07, .30, .0, x + .07, .52, 2.95, 'blue', .008); k.box(x - .07, -.60, .0, x + .07, .30, .16, 'blue', .008); [k.on('right', x - .04, 0, 0).slab([(-.55, z), (.30, z - .02), (.30, z - .16), (-.55, z - .06)], 0, .08, 'orange', .006) for z in (.95, 1.65, 2.35)]; [k.box(x - .04, -.58, z, x + .04, -.54, z + .08, 'yellow', .004) for z in (.16, .95, 1.65, 2.35)]
    [k.box(-2.1, .46, z, 2.1, .50, z + .06, 'blue', .004) for z in (.5, 1.4, 2.6)]
    [k.cyl((-2.44 + .02 * (i % 3), -.46 + .10 * (i % 7) + .05 * (i // 7), .205 + .086 * (i // 7)), (2.36 + .02 * (i % 4), -.46 + .10 * (i % 7) + .05 * (i // 7), .205 + .086 * (i // 7)), .048, 'steel', n=26) for i in range(14)]
    for z, r, m, n in ((.95, .035, 'bright', 18), (1.65, .024, 'copper', 22)): [k.tube([(-2.36 + .02 * (i % 3), -.48 + r * 2.1 * (i % 9), z + r + r * 1.8 * (i // 9)), (2.30 + .02 * (i % 4), -.48 + r * 2.1 * (i % 9), z + r + r * 1.8 * (i // 9))], r, m, False) for i in range(n)]
    [k.box(-2.3, -.50 + .13 * i, 2.35, 2.3, -.40 + .13 * i, 2.42, 'steel', .004) for i in range(5)]; [k.box(-2.0, -.44 + .13 * i, 2.42, 2.0, -.36 + .13 * i, 2.48, 'cast', .004) for i in range(3)]; f = k.on('front', 0, .30, 0); [f.box(-1.55 + 1.4 * i, .60, 0, -1.25 + 1.4 * i, .78, .003, 'white', 0) for i in range(3)]; [f.text(w, -1.40 + 1.4 * i, .69, .080, 'black', .004) for i, w in enumerate(('BAR', 'TUBE', 'ANGLE'))]


def s03(k):
    """Sheet rack: drawers with sheet, one pulled out, offcuts standing beside it."""
    for x in (-1.46, 1.10): [k.box(x - .05, y - .05, 0, x + .05, y + .05, 1.90, 'grey', .006) for y in (-.62, .70)]; k.box(x - .04, -.60, 1.82, x + .04, .68, 1.90, 'grey', .005)
    [k.box(-1.44, y, 1.82, 1.08, y + .08, 1.90, 'grey', .005) for y in (-.66, .66)]
    for i, m in enumerate(('steel', 'bright', 'copper', 'steel', 'bright', 'cast')): z = .18 + .28 * i; y = -.20 if i == 3 else 0; k.box(-1.40, -.64 + y, z, 1.04, .66 + y, z + .05, 'orange', .005); [k.box(-1.36, -.58 + y, z + .052 + .009 * j, .98 - .02 * j, .60 + y, z + .059 + .009 * j, m, 0) for j in range(4 + i % 3 * 3)]; f = k.on('front', 0, -.64 + y, 0); [f.box(a, z + .012, 0, a + .16, z + .034, .02, 'black', .004) for a in (-1.0, .5)]; f.box(-.30, z + .006, 0, .0, z + .044, .003, 'white', 0); f.text('%d MM' % (i + 1), -.15, z + .025, .030, 'black', .004)
    k.box(1.20, -.60, .0, 1.56, .66, .06, 'grey', .006); [k.box(1.22 + .10 * i, -.58, .06, 1.24 + .10 * i, .62, .70, 'grey', .003) for i in range(4)]; [k.on('right', 1.255 + .025 * i + .012 * (i // 3), 0, 0).slab([(-.52 + .04 * (i % 4), .06), (.40 + .03 * (i % 5), .06), (.40 + .03 * (i % 5), .80 + .12 * (i % 3)), (-.52 + .04 * (i % 4), 1.0 - .06 * (i % 4))], 0, .006, ('steel', 'bright', 'copper')[i % 3], 0) for i in range(9)]


def s04(k):
    """Bin shelving: six shelves of open bins with parts and labels."""
    [k.box(x - .015, y, .0, x + .015, y + .03, 1.96, 'grey', .003) for x in (-.485, .485) for y in (-.25, .22)]; k.box(-.48, .238, .06, .48, .244, 1.94, 'light', 0)
    for i in range(6): z = .08 + .31 * i; k.box(-.48, -.25, z, .48, .245, z + .02, 'light', .003); [bin_at(k, -.455 + .232 * j, -.24, z + .02, ('blue', 'red', 'yellow', 'blue')[(i + j // 2) % 4], ('steel', 'brass', 'copper', 'bright')[(i * 3 + j) % 4], i * 5 + j) for j in range(4)]


def bin_at(k, x, y, z, mat, fill, seed):
    """A picking bin with a cut-away front, .21 by .42, heaped with small parts."""
    g = random.Random(seed); k.box(x, y, z, x + .21, y + .42, z + .008, mat, .002); [k.on('right', a, 0, 0).slab([(y, z), (y + .42, z), (y + .42, z + .19), (y + .12, z + .19), (y, z + .09)], 0, .006, mat, .001) for a in (x, x + .204)]; k.box(x, y, z, x + .21, y + .006, z + .09, mat, .002); k.box(x, y + .414, z, x + .21, y + .42, z + .19, mat, .002); k.box(x + .05, y - .003, z + .025, x + .16, y, z + .065, 'white', 0)
    k.box(x + .008, y + .008, z + .008, x + .202, y + .41, z + .07, 'dark', 0); [k.cyl(p, p + Vector((g.uniform(-.02, .02), g.uniform(-.02, .02), g.uniform(-.004, .014))), g.uniform(.009, .014), fill, n=8, bevel=0) for p in [Vector((x + g.uniform(.03, .18), y + g.uniform(.03, .38), z + g.uniform(.07, .10))) for _ in range(34)]]


def s05(k):
    """Carton flow rack: sloping roller lanes, cartons slide to the front."""
    [k.box(x - .03, y - .03, .0, x + .03, y + .03, 1.96 if y > 0 else 1.84, 'green', .004) for x in (-1.16, 0, 1.16) for y in (-.56, .56)]; [k.box(-1.16, y - .02, 1.80 + (.10 if y > 0 else 0), 1.16, y + .02, 1.85 + (.10 if y > 0 else 0), 'green', .003) for y in (-.56, .56)]; g = random.Random(4)
    for i in range(4):
        q = k.swing((0, -.56, .22 + .44 * i), 6); z = .22 + .44 * i; q.box(-1.13, -.60, z - .06, 1.13, -.56, z + .06, 'green', .004); q.box(-1.13, .54, z - .06, 1.13, .58, z, 'green', .004); [q.box(-1.13 + .565 * j, -.56, z - .04, -1.11 + .565 * j, .54, z + .02, 'yellow', .003) for j in range(5)]; [q.cyl((-1.11, -.52 + .07 * j, z), (1.11, -.52 + .07 * j, z), .014, 'bright', n=12, bevel=0) for j in range(16)]; f = q.on('front', 0, -.60, 0)
        for j in range(4): x = -1.08 + .565 * j; h = g.uniform(.20, .28); [q.box(x, -.54 + .37 * n, z + .016, x + .46, -.20 + .37 * n, z + .016 + h, 'carton', .006) for n in range(3 - (i * 3 + j) % 3)]; q.box(x + .21, -.541, z + .02, x + .25, -.20, z + .018 + h, 'tape', 0); f.box(x + .14, z - .035, 0, x + .32, z + .035, .002, 'white', 0); [f.box(x + .16 + .016 * n, z - .02, .002, x + .167 + .016 * n, z + .02, .003, 'black', 0) for n in range(8)]


def s06(k):
    """Mezzanine: steel platform with stairs, rail and shelving below and above."""
    [k.box(x - .08, y - .08, 0, x + .08, y + .08, 2.60, 'blue', .008) for x in (-2.7, 0, 2.7) for y in (-1.75, 1.75)]; k.box(-2.86, -1.90, 2.60, 2.86, 1.90, 2.80, 'orange', .008); k.box(-2.88, -1.92, 2.80, 2.88, 1.92, 2.84, 'light', .003); f = k.on('front', 0, -1.90, 0); f.text('MAX 500 KG / M2', -.4, 2.70, .13, 'black', .001)
    def shelf(x, y, z, w, n):
        [k.box(a - .02, b - .02, z, a + .02, b + .02, z + .10 + .55 * n, 'light', .003) for a in (x, x + w) for b in (y, y + .60)]; g = random.Random(int(x * 10 + z))
        for i in range(n): h = z + .12 + .55 * i; k.box(x, y, h, x + w, y + .60, h + .025, 'light', .003); c = int(w / .46); [k.box(x + .05 + .46 * j, y + .04, h + .025, x + .44 + .46 * j, y + .54, h + .025 + g.uniform(.24, .42), g.choice(('carton', 'carton', 'blue', 'grey')), .008) for j in range(c) if g.random() > .12]
    [shelf(x, y, 0, w, 4) for x, y, w in ((-2.60, -1.60, 2.45), (-2.60, -.35, 2.45), (-2.60, .95, 2.45), (.12, -.35, 2.45), (.12, .95, 2.45))]; [shelf(x, y, 2.84, 2.45, 3) for x in (-2.60, .12) for y in (-.10, 1.05)]
    # rail with toe board, stairs at the right front
    for a, b in (((-2.84, -1.88), (1.60, -1.88)), ((-2.84, -1.88), (-2.84, 1.88)), ((2.84, -1.88), (2.84, 1.88))): a, b = Vector((*a, 0)), Vector((*b, 0)); [k.cyl(a + Vector((0, 0, z)), b + Vector((0, 0, z)), .022, 'yellow', n=16) for z in (3.35, 3.88)]; n = int((b - a).length / 1.1); [k.cyl(a + (b - a) * i / n + Vector((0, 0, 2.84)), a + (b - a) * i / n + Vector((0, 0, 3.90)), .022, 'yellow', n=16) for i in range(n + 1)]
    for i in range(11): k.box(2.84 - .118 * i - .26, -1.88, .14 + .236 * i, 2.84 - .118 * i, -1.20, .17 + .236 * i, 'light', .002)   # steep stairs under the gap in the rail
    [k.on('front', 0, y, 0).slab([(2.84, .0), (2.62, .0), (1.32, 2.60), (1.54, 2.60)], 0, .04, 'yellow', .004) for y in (-1.88, -1.18)]


def s07(k):
    """Floor stack lane: painted lane with five loads one behind the other."""
    [k.box(-2.98, y, .0, 2.98, y + .06, .003, 'yellow', 0) for y in (-.62, .56)]; [k.box(x, -.62, .0, x + .06, .62, .003, 'yellow', 0) for x in (-2.98, 2.92)]; [load(k, -2.85 + 1.32 * i, -.50, 0, (0, 1, 0, 3)[i]) for i in range(4)]; k.on('top', 2.62, 0, .003).text('07', 0, 0, .30, 'yellow', .001)


def s08(k):
    """Tool cabinet: drawers with labels, top tray with sockets, vice and a box."""
    k.drawers(-.58, -.28, -.01, .28, .10, .92, 6, 'red'); k.drawers(.01, -.28, .58, .28, .10, .92, 4, 'red'); k.box(-.60, -.30, .92, .60, .30, .96, 'wood', .006); k.box(-.56, -.24, .0, .56, .24, .10, 'dark', .004); k.box(-.60, .27, .96, .60, .30, 1.28, 'light', .003); p = k.on('front', 0, .27, 0); p.dots(-.56, 1.0, .56, 1.24, .04, .005); [p.spanner(-.50 + .065 * i, 1.25, .22 - .014 * i) for i in range(8)]; [p.driver(.10 + .055 * i, 1.24, .20 - .01 * i, m) for i, m in enumerate(('red', 'yellow', 'blue', 'green', 'red', 'yellow'))]
    k.vice(.40, -.10, .96); k.box(-.52, -.20, .96, -.12, .12, 1.0, 'dark', .006); [k.cyl((-.48 + .06 * (i % 6), -.15 + .09 * (i // 6), 1.0), (-.48 + .06 * (i % 6), -.15 + .09 * (i // 6), 1.03 + .008 * (i % 3)), .014 + .002 * (i % 4), 'bright', n=18) for i in range(18)]


def s09(k):
    """Quarantine cage: mesh walls, locked gate, red sign, held goods with tags."""
    k.box(-1.48, -.98, .0, 1.48, .98, .004, 'red', 0); k.box(-1.42, -.92, .004, 1.42, .92, .006, 'grey', 0); X, Y = 1.46, .96; ps = [(-X, -Y), (-.40, -Y), (.50, -Y), (X, -Y), (X, Y), (0, Y), (-X, Y)]; [k.box(x - .03, y - .03, 0, x + .03, y + .03, 2.18, 'red', .004) for x, y in ps]
    for a, b in zip(ps, ps[1:] + ps[:1]):
        a, b = Vector((*a, 0)), Vector((*b, 0)); d = (b - a); n = int(d.length / .10); [k.cyl(a + Vector((0, 0, z)), b + Vector((0, 0, z)), .014, 'red', n=12) for z in (.10, 1.10, 2.14)]; [k.cyl(a + d * i / n + Vector((0, 0, .10)), a + d * i / n + Vector((0, 0, 2.14)), .0035, 'dark', n=6, bevel=0) for i in range(1, n)]; [k.cyl(a + Vector((0, 0, .10 + .10 * i)), b + Vector((0, 0, .10 + .10 * i)), .0035, 'dark', n=6, bevel=0) for i in range(1, 20)]
    f = k.on('front', 0, -Y - .035, 0); f.box(-1.30, 1.36, 0, -.56, 1.80, .01, 'white', .003); f.box(-1.30, 1.64, .010, -.56, 1.80, .012, 'red', 0); f.text('QUARANTINE', -.93, 1.72, .090, 'white', .013); f.text('DO NOT USE', -.93, 1.50, .085, 'black', .011); f.box(.38, 1.0, -.01, .48, 1.16, .03, 'dark', .006); f.cyl((.43, .96, .03), (.43, .96, .045), .026, 'brass', n=24)
    load(k, -1.25, -.45, 0, 0); load(k, .05, -.40, 0, 2); tote(k, .90, .50, .44, .36, .30, 'red'); [k.box(x, y, z, x + .12, y + .004, z + .16, 'red', 0) for x, y, z in ((-.70, -.435, .50), (.55, -.372, .40))]


def s10(k):
    """Hazmat cabinet: yellow double doors, one open on shelves of cans and bottles, warning plates, sump."""
    k.box(-.60, .24, .06, .60, .30, 1.78, 'yellow', .004); [k.box(a, -.26, .06, a + .04, .24, 1.78, 'yellow', .004) for a in (-.60, .56)]; k.box(-.56, -.26, 1.72, .56, .24, 1.78, 'yellow', .004); k.box(-.56, -.26, .06, .56, .24, .14, 'yellow', .004); [k.foot(x, y, .06) for x in (-.52, .52) for y in (-.20, .24)]; k.box(.0, -.30, .15, .59, -.262, 1.71, 'yellow', .006); f = k.on('front', .30, -.30, 0); f.warn(0, 1.38, .24); f.box(-.22, .98, 0, .22, 1.14, .002, 'red', 0); f.text('FLAMMABLE', 0, 1.06, .062, 'white', .003); f.box(-.25, .84, 0, -.21, 1.0, .022, 'black', .005); f.vent(-.18, .24, .18, .36, 4)
    k.box(-.63, -.86, .15, -.595, -.27, 1.71, 'yellow', .006); g = random.Random(3)
    for i, z in enumerate((.50, .90, 1.30)): k.box(-.55, -.22, z, .55, .235, z + .02, 'light', .003)
    for z in (.14, .52, .92, 1.32): [k.cyl((-.46 + .16 * j, -.08 + .16 * (j % 2), z), (-.46 + .16 * j, -.08 + .16 * (j % 2), z + g.uniform(.16, .26)), .062, g.choice(('red', 'coolant', 'white', 'steel', 'orange')), n=28, bevel=.008) for j in range(4)]


def s11(k):
    """Finished-goods bay: marked floor with six wrapped loads, rail and sign."""
    [k.box(-1.98, y, .0, 1.98, y + .07, .003, 'go', 0) for y in (-1.48, 1.41)]; [k.box(x, -1.41, .0, x + .07, 1.41, .003, 'go', 0) for x in (-1.98, 1.91)]; [load(k, -1.86 + 1.27 * i, -1.32 + 1.36 * j, 0, 1 if (i + j) % 3 == 1 else 0) for i in range(3) for j in range(2) if (i, j) != (2, 0)]; k.on('top', 1.28, -.80, .003).text('OUT', 0, 0, .34, 'go', .001)


def h08(k):
    """Jib crane on its own post: long arm, trolley, chain hoist with a hook and control."""
    k.cyl((-1.55, 0, 0), (-1.55, 0, .04), .42, 'dark', n=56); [k.on('top', -1.55, 0, .04).bolt(.33 * math.cos(a), .33 * math.sin(a), .022) for a in [math.tau * i / 8 for i in range(8)]]; k.cyl((-1.55, 0, .04), (-1.55, 0, 3.30), .15, 'yellow', n=56); k.cyl((-1.55, 0, 3.30), (-1.55, 0, 3.85), .19, 'yellow', n=56, bevel=.01); k.box(-1.60, -.05, 3.34, 1.94, .05, 3.60, 'yellow', .004); [k.box(-1.60, -.10, z, 1.94, .10, z + .02, 'yellow', .003) for z in (3.33, 3.59)]; k.tube([(-1.45, 0, 3.80), (.2, 0, 3.62)], .035, 'yellow', False); f = k.on('front', 0, -.05, 0); f.text('SWL 500 KG', .1, 3.47, .16, 'black', .001)
    k.box(.92, -.13, 3.20, 1.28, .13, 3.33, 'dark', .008); k.box(.94, -.14, 2.86, 1.26, .14, 3.20, 'orange', .02); k.motor((1.26, 0, 3.03), (1, 0, 0), .09, .18, 'grey'); [k.tube([(1.10 + a, 0, 2.86), (1.10 + a * .4, 0, 1.78)], .010, 'steel', False) for a in (-.05, .05)]; k.box(1.04, -.05, 1.62, 1.16, .05, 1.80, 'yellow', .012); k.tube([(1.10, 0, 1.62), (1.10, 0, 1.54), (1.16, 0, 1.46), (1.10, 0, 1.39), (1.03, 0, 1.45)], .018, 'steel'); k.tube([(.98, -.10, 2.86), (.90, -.14, 2.2), (.90, -.14, 1.55)], .010, 'black'); k.box(.86, -.18, 1.26, .94, -.10, 1.55, 'yellow', .012); q = k.on('front', .90, -.18, 0); q.stop(0, 1.50, .020); q.button(0, 1.42, 'white', .014); q.button(0, 1.35, 'dark', .014)
    [k.cyl((-1.55, 0, .30 + .24 * i), (-1.55, 0, .42 + .24 * i), .1515, 'black', n=56, bevel=0) for i in range(5)]


def h09(k):
    """Roller conveyor: side frames, rollers, stands and two cartons on their way."""
    [k.box(-.99, y, .66, .99, y + .05, .80, 'blue', .005) for y in (-.35, .30)]; [k.cyl((-.95 + .1 * i, -.30, .765), (-.95 + .1 * i, .30, .765), .032, 'bright', n=24) for i in range(20)]; [(k.leg(x, y, .68, 'grey', .024), k.box(x - .02, -.33, .30, x + .02, .33, .34, 'grey', .003)) for x in (-.80, .80) for y in (-.325, .325)]; [k.on('front', -.95 + .1 * i, -.35, .765).cyl((0, 0, 0), (0, 0, .008), .010, 'dark', n=6) for i in range(20)]
    [k.cyl((-.99, y, .92), (.99, y, .92), .012, 'yellow', n=14) for y in (-.33, .33)]; [k.cyl((x, y, .80), (x, y, .92), .010, 'yellow', n=12) for x in (-.9, 0, .9) for y in (-.33, .33)]; [(k.box(x, -.22, .798, x + .46, .20, .798 + h, 'carton', .006), k.box(x + .20, -.221, .80, x + .26, .201, .7985 + h, 'tape', 0), k.on('front', x + .10, -.2205, .90).box(-.06, -.04, 0, .06, .05, .001, 'white', 0)) for x, h in ((-.80, .28), (.18, .22))]


def p00(k):
    """Packing bench: card and filler under it, paper roll, tape, scale, screen, open carton with a part."""
    bench(k, 1.96, .88, .90, 'blue', 'wood', .05); k.box(-.90, -.36, .25, .90, .36, .268, 'light', .003); [k.box(-.86 + .035 * i, -.30, .268, -.84 + .035 * i, .30, .74 - .02 * (i % 4), 'carton', .001) for i in range(20)]; tote(k.shift(0, 0, .268), .10, -.30, .70, .56, .34, 'grey'); [k.box(x - .02, .38, .90, x + .02, .42, 1.80, 'grey', .003) for x in (-.94, .94)]; k.box(-.94, .20, 1.50, .94, .42, 1.525, 'light', .004); [k.box(-.88 + .32 * i, .22, 1.525, -.60 + .32 * i, .40, 1.66 + .03 * (i % 3), 'carton', .006) for i in range(5)]; k.lamp(-.80, .80, .06, 1.76, .40)
    k.cyl((-.88, .26, 1.16), (-.36, .26, 1.16), .10, 'card', n=48); k.cyl((-.92, .26, 1.16), (-.32, .26, 1.16), .02, 'bright'); k.box(.56, .30, .90, .62, .36, 1.14, 'dark', .003); k.monitor(.59, .28, 1.22, .36, .24)
    [k.box(*a, 'carton', .003) for a in ((-.26, -.30, .90, .26, .12, .908), (-.26, -.30, .90, -.252, .12, 1.18), (.252, -.30, .90, .26, .12, 1.18), (-.26, -.30, .90, .26, -.292, 1.18), (-.26, .112, .90, .26, .12, 1.18))]; [k.on('top', 0, y, 1.18, tilt=t).box(-.25, min(0, s * .20), 0, .25, max(0, s * .20), .006, 'carton', .001) for y, s, t in ((-.30, -1, 28), (.12, 1, -28))]; k.box(-.22, -.26, .908, .22, .08, 1.0, 'white', .02); k.cyl((0, -.09, 1.0), (0, -.09, 1.09), .10, 'steel', n=48)
    k.box(.42, -.34, .90, .82, -.02, .94, 'dark', .006); k.box(.43, -.33, .94, .81, -.03, .952, 'steel', .003); k.on('right', -.56, -.24, .96).spin([(.032, 0), (.055, 0), (.055, .05), (.032, .05), (.032, 0)], (0, 0, 0), (0, 0, 1), 'tape', 36); k.box(-.80, -.34, .90, -.62, -.10, .94, 'red', .008)


def p01(k):
    """Crating station: crate half built on trestles, timber rack, saw, nail gun with its hose, compressor."""
    [k.box(x - .05, -.70, .0, x + .05, .50, .50, 'wood', .006) for x in (-.95, .35)]; q = k.shift(-.30, -.10, .50); q.box(-1.0, -.62, 0, 1.0, .62, .10, 'wood', .005); [q.box(-1.0, y, .10, 1.0, y + .03, .80, 'wood', .004) for y in (-.62, .59)]; q.box(-1.0, -.59, .10, -.97, .59, .80, 'wood', .004); [q.box(x, -.65, .06, x + .09, -.62, .80, 'carton', .004) for x in (-.98, -.05, .88)]; q.box(-1.0, -.65, .70, 1.0, -.622, .80, 'carton', .004); q.on('front', .42, -.621, .40).text('FRAGILE', 0, 0, .14, 'red', .001); q.box(-.60, -.36, .10, .50, .30, .52, 'steel', .02); q.cyl((-.05, -.02, .52), (-.05, -.02, .74), .16, 'blue', n=48)
    [k.box(x, 1.10, .0, x + .06, 1.48, 1.30, 'grey', .004) for x in (-1.90, .10)]; [k.box(-1.90, 1.10, z, .16, 1.48, z + .05, 'grey', .004) for z in (.20, .62, 1.04)]; [k.box(-1.88 + .02 * (i % 3), 1.12 + .09 * (i % 4), z + .05 + .035 * (i // 4), .10 + .03 * (i % 2), 1.20 + .09 * (i % 4), z + .083 + .035 * (i // 4), 'wood', .002) for z in (.20, .62, 1.04) for i in range(10)]
    bench(k.shift(1.40, .90, 0), 1.10, .90, .84, 'blue', 'steel', .04); r = k.shift(1.40, .90, .84); r.box(-.30, -.20, 0, .30, .24, .05, 'orange', .008); r.on('right', -.02, .02, .14).cyl((0, 0, 0), (0, 0, .004), .16, 'bright', n=60, bevel=0); r.box(-.10, -.06, .16, .10, .22, .30, 'orange', .02); k.cyl((1.10, -1.10, .36), (1.74, -1.10, .36), .20, 'red', n=52, bevel=.03); k.motor((1.28, -1.10, .64), (1, 0, 0), .09, .30, 'dark'); [k.cyl((x, -1.24, .08), (x + .04, -1.24, .08), .08, 'rubber') for x in (1.18, 1.60)]; k.tube([(1.12, -1.10, .40), (.9, -1.2, .05), (.6, -1.0, .03), (.45, -.85, .30), (.40, -.72, .62)], .010, 'coolant'); k.box(.30, -.86, .60, .46, -.76, .78, 'dark', .012)


def p02(k):
    """Pallet wrapper: turntable with a wrapped load, mast with the film carriage, ramp and control."""
    k.cyl((-.25, 0, .0), (-.25, 0, .07), .84, 'grey', n=88, bevel=.006); k.cyl((-.25, 0, .07), (-.25, 0, .085), .80, 'steel', n=88); k.box(-.55, -1.08, .0, .05, -.80, .03, 'steel', .004); load(k.shift(0, 0, .085), -.85, -.50, 0, 0); k.box(-.84, -.49, .24, .34, .49, .70, 'film', .02); k.box(.62, -.22, .0, 1.16, .30, .16, 'blue', .008); k.box(.76, -.14, .16, 1.06, .22, 2.56, 'blue', .012); l = k.on('left', .76, .04, 0); l.box(-.05, .24, 0, .05, 2.46, .004, 'dark', 0)
    k.box(.52, -.26, .62, .76, .20, 1.22, 'light', .010); k.cyl((.60, -.32, .66), (.60, -.32, 1.18), .075, 'white', n=44); k.cyl((.60, -.32, .62), (.60, -.32, 1.22), .025, 'dark'); k.box(.40, -.325, .68, .60, -.322, 1.16, 'film', 0); f = k.on('front', .91, -.14, 0); f.box(-.11, 1.36, 0, .11, 1.52, .002, 'screen', 0); [f.button(-.07 + .07 * i, 1.28, m, .014) for i, m in enumerate(('go', 'white', 'red'))]; f.stop(0, 1.16, .024); f.warn(0, 1.96, .13)


def p03(k):
    """Weigh and label station: floor scale with a carton, desk with screen, label printer and roll."""
    k.box(-.78, -.66, .0, .16, .26, .08, 'steel', .006); k.on('top', 0, 0, .08).dots(-.74, -.62, .12, .22, .06, .006, 'grey'); k.box(-.60, -.50, .08, -.02, .08, .56, 'carton', .008); k.box(-.34, -.501, .09, -.28, .081, .561, 'tape', 0); f = k.on('front', -.16, -.50, 0); f.box(-.10, .30, 0, .08, .46, .001, 'white', 0); [f.box(-.08 + .018 * i, .32, .001, -.072 + .018 * i, .38, .002, 'black', 0) for i in range(8)]
    k.box(-.72, .30, .0, -.64, .38, 1.10, 'grey', .004); k.box(-.82, .24, 1.02, -.52, .30, 1.24, 'dark', .008); k.on('front', -.67, .24, 0).text('12.4 KG', 0, 1.13, .062, 'go', .001); k.box(.26, -.20, .80, .80, .66, .84, 'wood', .005); [k.leg(x, y, .80, 'blue', .020) for x in (.30, .76) for y in (-.15, .60)]; k.box(.34, .28, .84, .62, .56, 1.06, 'light', .014); k.box(.38, .24, .92, .58, .28, .94, 'white', 0); k.cyl((.38, .42, 1.12), (.58, .42, 1.12), .07, 'white', n=40); k.box(.54, .06, .84, .60, .12, 1.0, 'dark', .003); k.monitor(.57, .02, 1.10, .32, .22); k.box(.40, -.16, .84, .70, -.04, .856, 'dark', .004)


def p04(k):
    """Strapping station: arch over a roller table with a strapped load, coil, control."""
    [k.box(-1.22, y, .40, 1.22, y + .06, .54, 'blue', .005) for y in (-.62, .56)]; [k.cyl((-1.14 + .12 * i, -.56, .50), (-1.14 + .12 * i, .56, .50), .038, 'bright', n=24) for i in range(20)]; [k.leg(x, y, .42, 'grey', .030) for x in (-1.1, 0, 1.1) for y in (-.59, .59)]
    q = k.shift(.10, 0, .54); pallet(q, -.60, -.50); [cartons(q, -.58, -.48, .146 + .36 * i, 1.16, .96, .36, 3, 2, 5 + i) for i in range(2)]; [q.box(x, -.487, .06, x + .016, .487, .872, 'strap', .001) for x in (-.30, .30)]
    [k.box(-.16, y, .10, .14, y + .14, 2.06, 'yellow', .010) for y in (-.86, .72)]; k.box(-.16, -.86, 2.06, .14, .86, 2.20, 'yellow', .010); f = k.on('front', 0, -.86, 0); f.warn(0, 1.56, .14); f.box(-.09, 1.18, 0, .10, 1.36, .002, 'screen', 0); [f.button(-.06 + .06 * i, 1.08, m, .013) for i, m in enumerate(('go', 'white', 'red'))]; f.stop(0, .96, .022); k.on('front', .62, -.74, .42).spin([(.05, -.14), (.30, -.14), (.30, -.12), (.24, -.12), (.24, -.02), (.30, -.02), (.30, 0), (.05, 0), (.05, -.14)], (0, 0, 0), (0, 0, 1), 'strap', 56); k.box(.58, -.72, .0, .66, -.62, .42, 'grey', .004)


def p05(k):
    """Outbound staging lane: three marked places, two with wrapped and labelled loads, sign on its post."""
    for i in range(3): x = -2.94 + 1.98 * i; [k.box(x, y, .0, x + 1.92, y + .06, .003, 'white', 0) for y in (-.58, .52)]; [k.box(a, -.52, .0, a + .06, .52, .003, 'white', 0) for a in (x, x + 1.86)]; k.on('top', x + 1.66, -.30, .003).text(str(i + 1), 0, 0, .26, 'white', .001)
    load(k, -2.76, -.50, 0, 0); load(k, -.78, -.50, 0, 1); [k.on('front', x, -.485, .55).box(-.10, -.08, 0, .10, .10, .002, 'white', 0) for x in (-2.0, -.10)]; k.cyl((2.86, .46, 0), (2.86, .46, 1.92), .025, 'grey'); k.box(2.50, .43, 1.46, 2.96, .45, 1.92, 'blue', .004); f = k.on('front', 2.73, .43, 0); f.text('DOCK', 0, 1.80, .11, 'white', .001); f.text('OUT', 0, 1.62, .14, 'white', .001)


def y05(k):
    """Gatehouse: small cabin with windows round, roof, barrier, lamp and a sign."""
    k.box(-1.30, -1.05, .0, 1.10, 1.05, .14, 'stone', .008); k.box(-1.20, -.95, .14, 1.0, .95, 1.02, 'cream', .010); [k.box(x, y, 1.02, x + .10, y + .10, 2.46, 'blue', .005) for x in (-1.20, .90) for y in (-.95, .85)]; k.box(-1.10, -.92, 1.02, .90, -.90, 2.46, 'screen', 0); k.box(.955, -.85, 1.02, .975, .85, 2.46, 'screen', 0); k.box(-1.175, -.85, 1.02, -1.155, .85, 2.46, 'screen', 0); k.box(-1.10, .88, 1.02, .90, .93, 2.46, 'cream', 0); [k.box(x, -.945, 1.02, x + .05, -.89, 2.46, 'blue', .003) for x in (-.36, .30)]; k.box(-1.20, -.99, .98, 1.04, -.90, 1.05, 'blue', .005)
    k.box(-1.42, -1.17, 2.46, 1.22, 1.17, 2.62, 'grey', .012); k.box(-1.36, -1.11, 2.62, 1.16, 1.11, 2.66, 'dark', .006); f = k.on('front', -.10, -1.17, 0); f.text('GATE', 0, 2.54, .12, 'white', .001); r = k.on('right', 1.0, 0, 0); r.door(-.30, .16, .50, 1.0, 'blue'); k.box(-.80, -.99, 1.055, -.44, -.97, 1.30, 'white', 0)
    k.box(1.22, -1.12, .0, 1.46, -.88, 1.0, 'yellow', .012); k.on('front', 1.34, -1.12, 0).warn(0, .60, .14); b = k.on('right', 1.46, -1.0, .88, turn=78); b.box(-.10, -.05, 0, 1.90, .05, .05, 'white', .006); [b.box(.20 + .36 * i, -.051, -.001, .38 + .36 * i, .051, .051, 'red', .006) for i in range(5)]


# --- what drives, and the doors it drives to: x runs forward, the middle of the vehicle stands on 0, 0 ---------------------
def tyre(k, x, y, r, w, hub='light'):
    """A wheel that rolls along x, its middle at y."""
    k.cyl((x, y - w / 2, r), (x, y + w / 2, r), r, 'rubber', n=56, bevel=min(.02, w / 5)); k.cyl((x, y - w / 2 - .004, r), (x, y + w / 2 + .004, r), r * .58, hub, n=40, bevel=.004); k.cyl((x, y - w / 2 - .012, r), (x, y + w / 2 + .012, r), r * .2, 'dark', n=20)


def side(k, W, outline, mat, r=.02):
    """An outline seen from the side (x, z), as wide as W around the middle."""
    k.on('front', 0, W / 2, 0).slab(outline, 0, W, mat, r)


def forks(k, x, X, z, gap, w=.12, mat='dark'):
    for s in (-1, 1): y = s * gap; k.box(x, y - w / 2, z, X - .18, y + w / 2, z + .045, mat, .004); k.on('front', 0, y + w / 2, 0).slab([(X - .18, z), (X, z), (X, z + .012), (X - .18, z + .045)], 0, w, mat, .002); k.box(x - .03, y - w / 2, z, x + .02, y + w / 2, z + .55, mat, .004)


def v00(k, loaded):
    """Hand cart: deck on four castors, bent handle, two or three cartons."""
    k.box(-.37, -.29, .16, .57, .29, .195, 'blue', .008); k.box(-.36, -.28, .195, .56, .28, .20, 'rubber', 0); [(tyre(k, x, y, .07, .04), k.box(x - .03, y - .035, .13, x + .03, y + .035, .165, 'steel', .003)) for x in (-.27, .46) for y in (-.22, .22)]; k.tube([(-.36, -.25, .17), (-.42, -.25, .95), (-.46, -.25, 1.06), (-.46, .25, 1.06), (-.42, .25, .95), (-.36, .25, .17)], .017, 'red'); k.cyl((-.39, -.25, .55), (-.39, .25, .55), .012, 'red')
    if loaded: [(k.box(x, y, z, X, Y, Z, 'carton', .006), k.box((x + X) / 2 - .03, y - .001, z + .002, (x + X) / 2 + .03, Y + .001, Z + .001, 'tape', 0)) for x, y, z, X, Y, Z in ((-.32, -.25, .20, .08, .24, .52), (.11, -.25, .20, .53, .22, .50), (-.24, -.20, .52, .40, .20, .76))]


def v01(k, loaded):
    """Pallet jack: hydraulic head, two forks with rollers, handle."""
    k.box(-.42, -.30, .06, -.16, .30, .24, 'red', .02); k.cyl((-.32, 0, .20), (-.32, 0, .46), .06, 'red', n=36); k.cyl((-.32, 0, .46), (-.32, 0, .50), .035, 'bright'); [tyre(k, -.38, s * .07, .09, .05, 'cream') for s in (-1, 1)]; [k.box(-.18, s * .27 - .08, .05, .97, s * .27 + .08, .10, 'red', .010) for s in (-1, 1)]; [tyre(k, .84, s * .27, .04, .09, 'cream') for s in (-1, 1)]
    k.tube([(-.36, 0, .44), (-.52, 0, .70), (-.82, 0, 1.06)], .020, 'red', False); k.tube([(-.82, 0, 1.06), (-.86, -.15, 1.12), (-.96, -.15, 1.18), (-.99, 0, 1.19), (-.96, .15, 1.18), (-.86, .15, 1.12), (-.82, 0, 1.06)], .015, 'black'); k.box(-.90, -.02, 1.09, -.84, .02, 1.17, 'yellow', .006)
    if loaded: load(k, -.16, -.50, .09, 0)


def v02(k, loaded):
    """Electric pallet truck: motor hood with a display, tiller, forks."""
    side(k, .72, [(-.62, .06), (-.08, .06), (-.08, .78), (-.16, .92), (-.52, .92), (-.62, .74)], 'yellow', .03); k.box(-.64, -.38, .05, -.06, .38, .16, 'dark', .015); k.box(-.50, -.30, .915, -.16, .30, .935, 'dark', .008); k.on('top', -.34, .10, .935).box(-.07, -.07, 0, .07, .07, .004, 'screen', 0); k.on('top', -.34, -.16, .935).stop(0, 0, .03); f = k.on('front', -.35, -.36, 0); f.text('EPT 20', 0, .56, .11, 'black', .001); f.vent(-.18, .24, .18, .40, 4); [tyre(k, -.46, s * .34, .08, .06) for s in (-1, 1)]
    [k.box(-.08, s * .27 - .08, .05, 1.10, s * .27 + .08, .11, 'dark', .010) for s in (-1, 1)]; [tyre(k, .98, s * .27, .045, .09, 'cream') for s in (-1, 1)]; k.tube([(-.56, 0, .30), (-.72, 0, .62), (-1.0, 0, 1.06)], .026, 'dark', False); k.box(-1.10, -.11, 1.03, -.96, .11, 1.12, 'dark', .02); k.box(-1.12, -.05, 1.05, -1.09, .05, 1.10, 'red', .006); [k.tube([(-1.0, s * .10, 1.08), (-1.06, s * .22, 1.11), (-1.12, s * .22, 1.12), (-1.13, s * .08, 1.10)], .013, 'black') for s in (-1, 1)]
    if loaded: load(k, -.04, -.50, .10, 1)


def v03(k):
    """Counterbalance forklift: counterweight, hood with the seat, dash, wheels, mast."""
    side(k, 1.02, [(-1.70, .42), (-1.60, .22), (-1.16, .16), (-1.16, 1.04), (-1.50, 1.06), (-1.68, .92)], 'dark', .05); side(k, 1.06, [(-1.16, .22), (.34, .22), (.34, .42), (.26, .52), (-.24, .52), (-.30, .86), (-1.16, .98)], 'orange', .03); k.box(-1.02, -.34, .94, -.42, .34, 1.0, 'dark', .02); f = k.on('front', 0, -.53, 0); f.text('2.5 T', -.72, .70, .16, 'white', .001); f.box(-.20, .30, 0, .22, .40, .03, 'dark', .006); f.vent(-1.10, .40, -.92, .60, 5); b = k.on('front', 0, .53, 0)
    for x, r, w in ((-1.18, .26, .20), (.10, .32, .24)): [tyre(k, x, s * .50, r, w, 'cream') for s in (-1, 1)]
    # seat, dash, wheel, levers
    k.box(-.98, -.25, 1.0, -.48, .25, 1.10, 'black', .03); k.on('front', 0, .24, 0).slab([(-1.04, 1.06), (-.92, 1.06), (-1.0, 1.58), (-1.10, 1.58)], 0, .48, 'black', .03)
    r = k.on('left', -1.70, 0, 0); [r.box(y - .07, .74, -.03, y + .07, .82, .012, 'red', .006) for y in (-.38, .38)]; r.text('UNM', 0, .62, .15, 'white', .006)


def v03_front(k):
    """What stands before the driver: dash with wheel and levers, the outer mast."""
    side(k, .90, [(.10, .50), (.30, .50), (.34, 1.02), (.16, 1.10)], 'dark', .02); k.tube([(.16, 0, 1.0), (-.10, 0, 1.24)], .022, 'black', False); w = k.on('top', -.12, 0, 1.25); w.spin([(.13, 0), (.145, .012), (.16, 0), (.145, -.012), (.13, 0)], (0, 0, 0), (-.68, 0, .74), 'black', 44); [k.cyl((.20, -.18 - .06 * i, 1.08), (.16, -.18 - .06 * i, 1.22), .007, 'bright', n=10) for i in range(3)]; [k.cyl((.16, -.18 - .06 * i, 1.22), (.155, -.18 - .06 * i, 1.245), .015, ('red', 'black', 'yellow')[i], n=16) for i in range(3)]
    # outer mast with its chains, hoses and tilt rams
    for s in (-1, 1): k.box(.42, s * .36 - .045, .10, .56, s * .36 + .045, 2.26, 'dark', .006); k.cyl((.30, s * .44, .46), (.46, s * .44, .62), .03, 'bright'); k.cyl((.46, s * .20, .20), (.46, s * .20, 2.10), .032, 'bright', n=24)
    [k.box(.42, -.36, z, .50, .36, z + .08, 'dark', .005) for z in (.24, 2.18)]; [k.box(.52, y - .012, .30, .53, y + .012, 2.18, 'steel', .001) for y in (-.09, .09)]


def v03_over(k):
    """The overhead guard, drawn over the driver: posts, bars, lamp."""
    for s in (-1, 1): k.tube([(-1.02, s * .48, .98), (-1.0, s * .48, 1.9), (-.86, s * .48, 2.14), (.0, s * .48, 2.16), (.14, s * .48, 2.06), (.32, s * .48, 1.0)], .030, 'dark')
    [k.box(-.88 + .125 * i, -.47, 2.13, -.85 + .125 * i, .47, 2.18, 'dark', .004) for i in range(8)]; k.cyl((-.86, .36, 2.18), (-.86, .36, 2.27), .05, 'orange', n=30, bevel=.01); [k.box(.12, s * .40 - .05, 1.96, .20, s * .40 + .05, 2.05, 'bright', .01) for s in (-1, 1)]


def carriage(k, x, W, X, loaded, kind):
    """What the mast lifts: inner rails, plate with the guard, two forks and the load. It rides at .10 when it is down."""
    for s in (-1, 1): k.box(x - .10, s * (W * .26) - .03, .60, x - .03, s * (W * .26) + .03, 1.80, 'steel', .004)
    [k.box(x, -W * .43, z, x + .05, W * .43, z + .10, 'dark', .005) for z in (.18, .52)]; [k.box(x + .01, y - .014, .28, x + .04, y + .014, 1.12, 'dark', .003) for y in [W * (-.42 + .14 * i) for i in range(7)]]; k.box(x, -W * .43, 1.10, x + .05, W * .43, 1.14, 'dark', .004); forks(k, x + .08, X, .10, .25)
    if loaded: load(k, x + .12, -.50, .145, kind)


def v04(k):
    """Reach truck: cabin body with a side entrance, two straddle legs, tall mast."""
    side(k, 1.14, [(-1.475, .14), (-.18, .14), (-.18, .92), (-.50, 1.18), (-1.30, 1.18), (-1.475, .96)], 'blue', .03); k.box(-1.20, -.34, 1.17, -.60, .34, 1.186, 'black', .003); [k.box(*q, 'dark', .008) for q in ((-1.24, -.38, 1.17, -1.18, .38, 1.21), (-.62, -.38, 1.17, -.57, .38, 1.21), (-1.18, -.38, 1.17, -.62, -.33, 1.21), (-1.18, .33, 1.17, -.62, .38, 1.21))]; f = k.on('front', 0, -.57, 0); f.text('REACH', -.40, .74, .12, 'white', .001); f.box(-1.44, .20, 0, -.20, .27, .004, 'yellow', 0); k.box(-.56, -.44, 1.10, -.26, .40, 1.24, 'dark', .02); k.on('top', -.42, -.20, 1.24).box(-.08, -.10, 0, .08, .10, .006, 'screen', 0); w = k.on('top', -.44, .10, 1.24); w.wheel(0, 0, .13, .03); [tyre(k, -1.18, s * .46, .17, .12) for s in (-1, 1)]
    for s in (-1, 1): k.box(-.20, s * .53 - .07, .06, 1.10, s * .53 + .07, .22, 'blue', .012); tyre(k, .98, s * .53, .10, .10, 'cream')


def v04_front(k):
    for s in (-1, 1): k.box(.00, s * .32 - .05, .12, .13, s * .32 + .05, 2.62, 'dark', .006); k.cyl((.04, s * .18, .22), (.04, s * .18, 2.40), .028, 'bright', n=24)
    [k.box(.0, -.33, z, .08, .33, z + .08, 'dark', .005) for z in (.30, 2.54)]; [k.box(.10, y - .012, .30, .11, y + .012, 2.50, 'steel', .001) for y in (-.08, .08)]


def v04_over(k):
    for x, y in ((-1.34, -.50), (-1.34, .50), (-.36, .50), (-.36, -.50)): k.box(x - .03, y - .03, 1.14, x + .03, y + .03, 2.24, 'dark', .008)
    [k.box(-1.40, -.56 + .148 * i, 2.22, -.30, -.52 + .148 * i, 2.27, 'dark', .004) for i in range(8)]; [k.box(x, -.56, 2.21, x + .05, .56, 2.275, 'dark', .005) for x in (-1.40, -.35)]; k.cyl((-1.26, .40, 2.27), (-1.26, .40, 2.35), .045, 'orange', n=30, bevel=.01)


def v05(k):
    """Order picker: battery body, legs and the tall mast."""
    side(k, .96, [(-1.525, .10), (-.48, .10), (-.48, 1.0), (-.60, 1.08), (-1.44, 1.08), (-1.525, .98)], 'orange', .03); f = k.on('front', 0, -.48, 0); f.vent(-1.36, .56, -.94, .86, 7); f.text('PICKER', -.80, .40, .11, 'white', .001); f.warn(-.66, .74, .12); r = k.on('left', -1.525, 0, 0); r.vent(-.30, .30, .30, .80, 9); [r.box(y - .06, .88, 0, y + .06, .94, .010, 'red', .004) for y in (-.36, .36)]
    for s in (-1, 1): k.box(-.48, s * .43 - .06, .06, .98, s * .43 + .06, .20, 'orange', .012); tyre(k, .84, s * .43, .09, .09, 'cream'); k.box(-.46, s * .33 - .05, .10, -.34, s * .33 + .05, 3.48, 'dark', .006); k.cyl((-.42, s * .20, .20), (-.42, s * .20, 3.20), .028, 'bright', n=24)
    [k.box(-.46, -.34, z, -.38, .34, z + .08, 'dark', .005) for z in (.9, 2.1, 3.42)]; [k.box(-.36, y - .012, .30, -.35, y + .012, 3.40, 'steel', .001) for y in (-.08, .08)]; k.cyl((-1.32, .30, 1.08), (-1.32, .30, 1.17), .045, 'orange', n=30, bevel=.01); tyre(k, -1.10, 0, .13, .12)


def v05_floor(k): k.box(-.34, -.45, .12, .42, .45, .18, 'dark', .010); k.box(-.32, -.43, .18, .40, .43, .19, 'rubber', .002)


def v05_panel(k):
    k.box(-.34, -.45, .19, -.29, .45, 1.10, 'orange', .012); k.box(-.29, -.24, .76, -.06, .24, 1.04, 'dark', .02); t = k.on('top', -.17, 0, 1.04); t.box(-.06, -.05, 0, .06, .08, .006, 'screen', 0); t.stop(.0, -.15, .028); t.button(.0, .16, 'go', .016)


def v05_carriage(k, loaded):
    """The rail before the driver, the forks and the load."""
    for y in (-.43, .43): k.tube([(-.30, y, 1.12), (.34, y, 1.12), (.39, y, 1.06), (.39, y, .19)], .019, 'yellow'); k.cyl((-.30, y, .66), (.39, y, .66), .014, 'yellow', n=16)
    [k.cyl((.39, -.43, z), (.39, .43, z), .016, 'yellow', n=16) for z in (.66, 1.08)]; forks(k, .44, 1.50, .12, .24)
    if loaded: load(k, .46, -.50, .165, 3)


def v06_front(k):
    side(k, .70, [(2.34, .66), (2.62, .66), (2.50, 1.02), (2.36, 1.02)], 'dark', .02); w = k.on('top', 2.28, 0, 1.06); w.spin([(.12, 0), (.134, .011), (.148, 0), (.134, -.011), (.12, 0)], (0, 0, 0), (-.6, 0, .8), 'black', 40); k.tube([(2.38, 0, .94), (2.28, 0, 1.06)], .018, 'black', False)


def v06(k, loaded):
    """Tugger train: tractor with a seat and two shelf trolleys."""
    side(k, .92, [(1.42, .14), (2.86, .14), (2.90, .46), (2.72, .66), (2.34, .70), (2.28, .40), (1.98, .40), (1.94, .68), (1.42, .68)], 'green', .03); k.box(1.46, -.28, .68, 1.94, .28, .78, 'black', .025); k.on('front', 0, .27, 0).slab([(1.40, .74), (1.50, .74), (1.44, 1.20), (1.35, 1.20)], 0, .54, 'black', .025); v06_front(k)
    [tyre(k, x, s * .41, .19, .13, 'cream') for x in (1.70, 2.58) for s in (-1, 1)]; r = k.on('right', 2.88, 0, 0); [r.cyl((y, .42, -.02), (y, .42, .02), .05, 'bright', n=30) for y in (-.32, .32)]; k.cyl((2.62, .28, .69), (2.62, .28, .94), .010, 'dark'); k.cyl((2.62, .28, .94), (2.62, .28, 1.02), .04, 'orange', n=28, bevel=.01); f = k.on('front', 0, -.46, 0); f.text('T-1', 1.68, .56, .12, 'white', .001)
    for n, x in enumerate((-2.75, -.75)):
        k.box(x, -.48, .24, x + 1.6, .48, .29, 'light', .006); [tyre(k, a, s * .40, .10, .05) for a in (x + .22, x + 1.38) for s in (-1, 1)]; [k.box(a, b, .29, a + .04, b + .04, 1.24, 'light', .004) for a in (x, x + 1.56) for b in (-.48, .44)]; [k.box(x, -.48, z, x + 1.6, .48, z + .03, 'light', .004) for z in (.76, 1.20)]; k.tube([(x + 1.6, 0, .27), (x + 2.0 if n == 0 else 1.44, 0, .27)], .020, 'dark', False); k.on('front', x + .8, -.482, .78).box(-.12, -.05, 0, .12, .03, .003, 'white', 0)
        if loaded: g = random.Random(n + 2); [tote(k.shift(0, 0, z), x + .07 + .50 * i, -.42 + .43 * j, .46, .38, .28, g.choice(('blue', 'blue', 'red', 'yellow', 'grey'))) for z in (.29, .79) for i in range(3) for j in range(2)]


def v07(k, loaded):
    """Rigid box truck, 7.5 m: cab, box body, chassis, roller door and tail lift at the back."""
    W = 2.36; k.box(-3.70, -.45, .62, 3.30, .45, .84, 'dark', .02); k.box(-3.75, -W / 2, 1.0, 1.55, W / 2, 3.46, 'white', .03); k.box(-3.75, -W / 2 - .01, .90, 1.55, W / 2 + .01, 1.02, 'light', .008); [k.box(-3.76, s * (W / 2) - .012, 3.38, 1.56, s * (W / 2) + .012, 3.47, 'light', .004) for s in (-1, 1)]
    for s, face in ((-1, 'front'), (1, 'back')): f = k.on(face, -1.1, s * W / 2, 0); f.box(-2.55, 1.30, 0, 2.55, 1.62, .003, 'blue', 0); f.text('UNDER NEW MANAGEMENT', 0, 2.30, .34, 'blue', .002)
    side(k, 2.26, [(1.72, .50), (3.70, .50), (3.75, .72), (3.75, 1.30), (3.68, 1.52), (3.42, 2.56), (3.26, 2.68), (1.72, 2.68)], 'blue', .06); k.on('front', 0, 1.02, 0).slab([(3.70, 1.56), (3.725, 1.57), (3.475, 2.52), (3.45, 2.51)], 0, 2.04, 'screen', .008)
    for y in (-1.135, 1.127): k.on('front', 0, y + .008, 0).slab([(2.50, 1.58), (3.52, 1.58), (3.30, 2.42), (2.50, 2.42)], 0, .012, 'screen', .004); k.on('front', 0, y + .008, 0).tube([(2.42, .80, .012 if y < 0 else -.004), (2.42, 2.5, .012 if y < 0 else -.004), (3.36, 2.5, .012 if y < 0 else -.004), (3.60, 1.5, .012 if y < 0 else -.004), (3.56, 1.2, .012 if y < 0 else -.004)], .006, 'black', False)
    [k.box(3.40, s * 1.26 - .08, 1.70, 3.50, s * 1.26 + .08, 2.16, 'black', .02) for s in (-1, 1)]; r = k.on('right', 3.75, 0, 0); r.box(-1.12, .42, -.06, 1.12, .74, .06, 'dark', .03); [r.box(y - .17, .84, -.02, y + .17, 1.02, .016, 'bright', .02) for y in (-.86, .86)]; [r.box(-.55, 1.02 + .06 * i, -.01, .55, 1.05 + .06 * i, .012, 'black', .003) for i in range(5)]; r.box(-.26, .50, .06, .26, .62, .066, 'white', .002); r.text('UNM 075', 0, .56, .10, 'black', .068)
    for x in (2.70, -1.95): [tyre(k, x, s * 1.0, .46, .28, 'light') for s in (-1, 1)]; [k.box(x - .55, s * 1.05 - .14, .94, x + .55, s * 1.05 + .14, .985, 'black', .01) for s in (-1, 1)]
    k.box(-.90, -1.10, .50, .10, -.70, .84, 'bright', .06); b = k.on('left', -3.75, 0, 0); b.box(-1.08, 1.06, 0, 1.08, 3.34, .02, 'steel', .004); [b.box(-1.06, 1.10 + .11 * i, .02, 1.06, 1.20 + .11 * i, .032, 'light', .006) for i in range(20)]; b.box(-1.10, .56, .02, 1.10, 1.02, .08, 'grey', .010); [b.box(y - .10, .60, .08, y + .10, .74, .095, 'red', .008) for y in (-.92, .92)]


def v08(k, loaded):
    """Articulated truck: 13.6 m curtain-side trailer, rear doors at the dock, tractor in front."""
    W = 2.50; k.box(-8.80, -W / 2, 1.24, 4.80, W / 2, 1.38, 'dark', .01); k.box(-8.78, -W / 2 + .02, 1.38, 4.78, W / 2 - .02, 3.86, 'white', .02); k.box(-8.80, -W / 2, 3.86, 4.80, W / 2, 3.98, 'light', .015); [k.box(a, -W / 2, 1.38, b, W / 2, 3.90, 'light', .01) for a, b in ((-8.80, -8.70), (4.70, 4.80))]
    for s, face in ((-1, 'front'), (1, 'back')):
        f = k.on(face, -2.0, s * (W / 2 - .02), 0); [f.box(-6.6 + .66 * i, 1.42, 0, -6.57 + .66 * i, 3.84, .012, 'light', .004) for i in range(21)]; [f.box(-6.45 + .66 * i, 1.24, .012, -6.40 + .66 * i, 1.52, .026, 'strap', .003) for i in range(20)]; f.box(-6.66, 3.0, .001, 6.66, 3.12, .004, 'strap', 0); f.text('NORTHLINE FREIGHT', 0, 2.36, .62, 'strap', .013)
    [k.box(-7.4, s * .45 - .06, .86, 4.0, s * .45 + .06, 1.24, 'dark', .01) for s in (-1, 1)]; [[tyre(k, x, s * 1.02, .50, .34, 'light') for s in (-1, 1)] for x in (-6.7, -5.4, -4.1)]; [k.box(1.9, s * .95 - .05, .10, 2.05, s * .95 + .05, 1.24, 'steel', .01) for s in (-1, 1)]; [k.box(-3.2, s * 1.18 - .02, z, 1.5, s * 1.18 + .02, z + .12, 'light', .006) for s in (-1, 1) for z in (.55, .85)]
    b = k.on('left', -8.80, 0, 0); [b.box(a, 1.42, 0, c, 3.84, .03, 'white', .008) for a, c in ((-1.22, -.01), (.01, 1.22))]; [b.cyl((y, 1.46, .05), (y, 3.80, .05), .018, 'bright', n=16) for y in (-.85, -.30, .30, .85)]; b.box(-1.24, .86, 0, 1.24, 1.22, .06, 'dark', .01); [b.box(y - .20, .96, .06, y + .20, 1.10, .075, 'red', .01) for y in (-.92, .92)]; b.box(-.30, .97, .06, .30, 1.09, .066, 'white', .002)
    # tractor
    k.box(3.2, -.45, .70, 8.6, .45, .98, 'dark', .02); side(k, 2.44, [(6.55, .50), (8.70, .50), (8.80, .80), (8.78, 1.70), (8.66, 2.0), (8.52, 3.10), (8.30, 3.36), (7.30, 3.74), (6.55, 3.74)], 'strap', .07); k.on('front', 0, 1.10, 0).slab([(8.68, 1.98), (8.705, 1.99), (8.565, 3.02), (8.54, 3.01)], 0, 2.20, 'screen', .008); [k.on('front', 0, y + .008, 0).slab([(7.55, 1.96), (8.52, 1.96), (8.42, 2.90), (7.55, 2.90)], 0, .012, 'screen', .004) for y in (-1.225, 1.217)]; [k.box(8.42, s * 1.36 - .09, 2.0, 8.54, s * 1.36 + .09, 2.70, 'black', .03) for s in (-1, 1)]
    r = k.on('right', 8.80, 0, 0); r.box(-1.20, .36, -.08, 1.20, .78, .05, 'dark', .04); [r.box(y - .22, .86, -.03, y + .22, 1.06, .012, 'bright', .02) for y in (-.92, .92)]; [r.box(-.66, 1.12 + .08 * i, -.02, .66, 1.16 + .08 * i, .006, 'black', .003) for i in range(7)]; [[tyre(k, x, s * 1.02, .50, w, 'light') for s in (-1, 1)] for x, w in ((8.0, .32), (4.9, .44))]; [k.cyl((5.4, s * .98, .72), (6.4, s * .98, .72), .30, 'bright', n=44, bevel=.03) for s in (-1, 1)]; k.cyl((6.40, .9, 1.0), (6.40, .9, 3.5), .08, 'bright', n=30)


def dock_inside(k):
    """Leveller with its side stripes, and guard posts."""
    k.box(-1.98, -1.50, .0, .02, 1.50, .012, 'grey', .003); t = k.on('top', 0, 0, .012); [t.box(-1.90 + .10 * i, -1.36 + .24 * j + .06 * (i % 2), 0, -1.86 + .10 * i, -1.26 + .24 * j + .06 * (i % 2), .003, 'steel', 0) for i in range(18) for j in range(11)]; [[t.box(-1.98 + .25 * i, y, 0, -1.86 + .25 * i, y + .09, .002, 'yellow', 0) for i in range(8)] for y in (-1.50, 1.41)]; [(k.cyl((-.55, s * 2.0, 0), (-.55, s * 2.0, 1.05), .085, 'yellow', n=40, bevel=.03), [k.cyl((-.55, s * 2.0, z), (-.55, s * 2.0, z + .10), .087, 'black', n=40, bevel=0) for z in (.50, .78)]) for s in (-1, 1)]


def dock(k, way, outside):
    """Dock door in a wall that stands on x 0 to .3: with leveller and lamps, or from outside with shelter, bumpers and wheel guides.
    The other side is left out, because it would show beside the wall that the game draws on."""
    word, mat = {'in': ('IN', 'carton'), 'out': ('OUT', 'go'), 'both': ('IN / OUT', 'strap')}[way]
    [k.box(.0, a, .0, .30, b, 4.60, 'light', .010) for a, b in ((-2.60, -1.70), (1.70, 2.60))]; k.box(.0, -1.70, 4.10, .30, 1.70, 4.60, 'light', .010); [k.box(.10 + .012 * (i % 2), -1.70, .46 * i, .16 + .012 * (i % 2), 1.70, .46 * i + .45, 'white', .008) for i in range(9)]; [k.box(.05, s * 1.66 - .05, .0, .22, s * 1.66 + .05, 4.10, 'grey', .006) for s in (-1, 1)]
    n = k.on('left', .10, 0, 0); [n.box(-1.30 + .90 * i, 1.98, 0, -.60 + .90 * i, 2.24, .008, 'screen', .003) for i in range(3)]; n.box(-1.68, .02, 0, 1.68, .16, .01, 'black', .003); [n.box(-1.68 + .28 * i, .02, .010, -1.54 + .28 * i, .16, .011, 'yellow', 0) for i in range(12)]; n = k.on('left', .0, 0, 0); [n.box(a, 0, 0, b, .90, .006, 'yellow', .002) for a, b in ((-2.60, -1.72), (1.72, 2.60))]
    n.box(-.85, 4.14, 0, .85, 4.54, .05, mat, .008); n.text(word, 0, 4.33, .30, 'white', .052); n.box(-2.10, 2.10, 0, -1.85, 2.72, .06, 'dark', .012); [n.cyl((-1.975, z, .06), (-1.975, z, .085), .075, m, n=36) for z, m in ((2.55, 'red'), (2.28, 'go'))]; n.box(1.92, 1.02, 0, 2.24, 1.50, .12, 'light', .012); q = n.shift(2.08, 0, .12); q.button(-.06, 1.38, 'go', .022); q.button(.06, 1.38, 'white', .022); q.stop(0, 1.18, .034)
    if not outside: return dock_inside(k)
    # outside: foam shelter, bumpers, number, wheel guides
    [k.box(.30, s * 1.75 - .22, .80, .86, s * 1.75 + .22, 4.36, 'black', .05) for s in (-1, 1)]; k.box(.30, -1.97, 3.86, .88, 1.97, 4.42, 'black', .05); o = k.on('right', .86, 0, 0); [[o.box(s * 1.75 - .03, 1.1 + .45 * i, 0, s * 1.75 + .03, 1.38 + .45 * i, .002, 'yellow', 0) for i in range(6)] for s in (-1, 1)]; o = k.on('right', .88, 0, 0); o.box(-.75, 3.96, 0, .75, 4.32, .012, mat, .004); o.text(word, 0, 4.13, .28, 'white', .014)
    [k.box(.30, s * 1.05 - .16, .55, .52, s * 1.05 + .16, 1.02, 'rubber', .03) for s in (-1, 1)]; k.box(.30, -1.45, 1.04, .50, 1.45, 1.12, 'steel', .005); [k.tube([(1.0, s * 1.62, .10), (4.0, s * 1.62, .10), (4.4, s * 1.80, .10)], .08, 'yellow') for s in (-1, 1)]


VEHICLES = {**{'%s_%s' % (n, w): (lambda k, f=f, w=w: f(k, w == 'loaded')) for n, f in (('h00', v00), ('h01', v01), ('h02', v02), ('h06', v06), ('p06', v07), ('p07', v08)) for w in ('empty', 'loaded')},
            'h03_body': v03, 'h03_front': v03_front, 'h03_over': v03_over, 'h04_body': v04, 'h04_front': v04_front, 'h04_over': v04_over, 'h05_body': v05, 'h05_floor': v05_floor, 'h05_panel': v05_panel, 'h06_front': v06_front, **{'h03_carriage_' + w: (lambda k, w=w: carriage(k, .58, 1.10, 1.70, w == 'loaded', 0)) for w in ('empty', 'loaded')},
            **{'h04_carriage_' + w: (lambda k, w=w: carriage(k, .20, 1.04, 1.44, w == 'loaded', 1)) for w in ('empty', 'loaded')}, **{'h05_carriage_' + w: (lambda k, w=w: v05_carriage(k, w == 'loaded')) for w in ('empty', 'loaded')},
            **{n + o: (lambda k, way=way, o=o: dock(k, way, bool(o))) for n, way in (('y00', 'in'), ('y01', 'out'), ('y02', 'both')) for o in ('', '_outside')}}
# --- room furniture: two sets of 2 x 2 m for each kind of room; high things stand at the back (+y) or the left (-x) ----------
def chair(k, x, y, turn, mat, office=False):
    """A chair whose back is at +y before it is turned."""
    q = k.on('top', x, y, 0, turn)
    if office:
        [q.on('top', 0, 0, 0, a).box(-.02, 0, .06, .02, .27, .09, 'dark', .008) for a in (0, 72, 144, 216, 288)]; [q.on('top', 0, 0, 0, a).cyl((-.02, .26, .03), (.02, .26, .03), .03, 'black', n=20) for a in (0, 72, 144, 216, 288)]
        q.cyl((0, 0, .08), (0, 0, .44), .026, 'bright', n=24); q.box(-.24, -.23, .43, .24, .24, .51, mat, .03); q.box(-.03, .20, .44, .03, .27, .70, 'dark', .01); q.box(-.22, .22, .58, .22, .27, 1.05, mat, .025); [(q.box(s * .27 - .03, -.10, .66, s * .27 + .03, .14, .69, 'black', .01), q.box(s * .27 - .012, .0, .46, s * .27 + .012, .05, .66, 'dark', .004)) for s in (-1, 1)]
        return
    [q.tube([(s * .20, -.20, .01), (s * .19, -.18, .44), (s * .19, .18, .44), (s * .20, .22, .01)], .011, 'bright', False) for s in (-1, 1)]; [q.tube([(s * .19, .16, .43), (s * .19, .23, .82)], .011, 'bright') for s in (-1, 1)]; q.box(-.215, -.21, .44, .215, .20, .468, mat, .012); q.on('front', 0, .205, 0, tilt=-9).box(-.205, .58, -.02, .205, .84, .0, mat, .010)


def table(k, x, y, w, d, h, top='cream', frame='grey'):
    k.box(x - w / 2, y - d / 2, h - .03, x + w / 2, y + d / 2, h, top, .008); [k.box(x + s * (w / 2 - .05) - .018, y + t * (d / 2 - .05) - .018, 0, x + s * (w / 2 - .05) + .018, y + t * (d / 2 - .05) + .018, h - .03, frame, .004) for s in (-1, 1) for t in (-1, 1)]; [k.box(x - w / 2 + .05, y + t * (d / 2 - .05) - .01, h - .08, x + w / 2 - .05, y + t * (d / 2 - .05) + .01, h - .03, frame, .002) for t in (-1, 1)]


def mug(k, x, y, z, mat='white'): k.spin([(0, .004), (.032, .004), (.036, .09), (.040, .09), (.035, 0), (0, 0)], (x, y, z), (0, 0, 1), mat, 32); k.cyl((x, y, z + .07), (x, y, z + .072), .035, 'wood', bevel=0, n=24)


def plant(k, x, y, seed=1):
    g = random.Random(seed); k.spin([(0, 0), (.13, 0), (.17, .32), (.15, .32), (.14, .28), (0, .28)], (x, y, 0), (0, 0, 1), 'white')
    for i in range(34): a, r, h = g.uniform(0, 6.3), g.uniform(.10, .30), g.uniform(.45, 1.05); e = Vector((math.cos(a), math.sin(a), 0)); w = Vector((-math.sin(a), math.cos(a), 0)) * .035; p = [Vector((x, y, .28)) + e * r * f + Vector((0, 0, h * u)) for f, u in ((.05, .0), (.35, .55), (1.0, .85))]; k.tube(p, .004, 'leaf'); q = p[2]; bm = bmesh.new(); bm.faces.new([bm.verts.new(v) for v in (q - e * .10 - Vector((0, 0, .02)), q - w, q + e * .10 - Vector((0, 0, .05)), q + w)]); k.keep(bm, 'leaf')


def laptop(k, x, y, z): k.box(x - .16, y - .11, z, x + .16, y + .11, z + .014, 'dark', .004); k.box(x - .14, y - .02, z + .014, x + .14, y + .09, z + .016, 'black', 0); f = k.on('front', x, y + .11, z + .014, tilt=-14); f.box(-.16, 0, -.008, .16, .21, 0, 'dark', .004); f.box(-.15, .012, 0, .15, .20, .001, 'shine', 0); f.box(-.13, .12, .001, .02, .18, .0015, 'white', 0)


def paper(k, x, y, z, turn=0, n=1): q = k.on('top', x, y, z, turn); q.box(-.105, -.148, 0, .105, .148, .002 * n, 'white', 0); [q.box(-.08, .10 - .035 * i, .002 * n, .08 - .05 * (i % 3 == 2), .108 - .035 * i, .002 * n + .0005, 'grey', 0) for i in range(6)]


def r00_a(k):
    """Break room: table with four chairs, cups, fruit and a paper."""
    table(k, 0, 0, 1.25, .78, .74, 'wood'); [chair(k, x, y, t, m) for x, y, t, m in ((-.32, .60, 0, 'coolant'), (.32, .62, 6, 'coolant'), (-.30, -.60, 180, 'coolant'), (.36, -.66, 196, 'coolant'))]; mug(k, -.30, .16, .74); mug(k, .34, -.20, .74, 'red'); paper(k, -.28, -.14, .74, 14, 3); k.spin([(0, .01), (.10, .01), (.15, .07), (.16, .07), (.11, 0), (0, 0)], (.10, .06, .74), (0, 0, 1), 'white'); [k.spin([(0, 0), (.028, .010), (.036, .035), (.026, .062), (0, .066)], (.10 + a, .06 + b, .755 + c), (0, 0, 1), m, 24) for a, b, c, m in ((-.05, 0, 0, 'red'), (.04, .03, 0, 'go'), (.03, -.05, 0, 'red'), (0, 0, .045, 'yellow'))]


def r00_b(k):
    """Break room: kitchen block with sink, coffee machine and kettle, snack machine, bins."""
    k.box(-.95, .38, .10, .30, .94, .88, 'white', .004); k.box(-.93, .42, 0, .28, .92, .10, 'dark', .002); k.box(-.97, .35, .88, .32, .96, .92, 'stone', .006); f = k.on('front', 0, .38, 0); [f.door(-.94 + .415 * i, .12, -.94 + .415 * i + .405, .86, 'cream') for i in range(3)]; k.box(-.18, .46, .915, .22, .84, .924, 'bright', .003); k.box(-.15, .49, .92, .19, .81, .926, 'dark', 0); k.tube([(.02, .87, .92), (.02, .87, 1.16), (.02, .76, 1.20), (.02, .70, 1.13)], .012, 'bright')
    k.box(-.90, .52, .92, -.62, .86, 1.28, 'black', .014); c = k.on('front', -.76, .52, 0); c.box(-.10, 1.17, 0, .10, 1.24, .002, 'screen', 0); c.button(-.05, 1.12, 'go', .009); c.button(.05, 1.12, 'white', .009); c.box(-.09, .95, 0, .09, 1.07, .001, 'dark', 0); k.box(-.88, .42, .92, -.64, .53, .945, 'steel', .003); mug(k, -.76, .47, .945); k.spin([(0, .22), (.05, .21), (.08, .02), (.085, 0), (0, 0)], (-.42, .66, .92), (0, 0, 1), 'bright'); k.tube([(-.42, .58, 1.10), (-.42, .53, 1.06), (-.42, .57, .96)], .008, 'black'); [mug(k, -.54 + .09 * i, .88, .92, m) for i, m in enumerate(('white', 'blue', 'yellow'))]
    k.box(.40, .30, .04, .98, .96, 1.84, 'red', .012); v = k.on('front', .69, .30, 0); v.box(-.26, .56, 0, .14, 1.76, .004, 'black', .002); [[v.box(-.24 + .062 * j, .64 + .22 * i, .004, -.19 + .062 * j, .78 + .22 * i, .022, ('red', 'yellow', 'strap', 'go', 'orange')[(i * 2 + j) % 5], .004) for j in range(6)] for i in range(5)]; [v.box(-.25, .62 + .22 * i, .004, .13, .635 + .22 * i, .024, 'steel', 0) for i in range(5)]; v.box(.17, 1.30, 0, .26, 1.44, .003, 'screen', 0); [v.button(.185 + .03 * (i % 3), 1.24 - .035 * (i // 3), 'white', .008) for i in range(9)]; v.box(-.24, .20, 0, .14, .42, .003, 'black', .002)
    [(k.box(-.92 + .42 * i, -.70, .02, -.58 + .42 * i, -.36, .66, m, .02), k.box(-.93 + .42 * i, -.71, .66, -.57 + .42 * i, -.35, .71, 'dark', .012)) for i, m in enumerate(('go', 'blue', 'grey'))]


def r01_a(k):
    """Changing room: six lockers with vents and padlocks, bench in front."""
    for i in range(5): x = -.98 + .392 * i; k.box(x, .46, .08, x + .39, .96, 1.90, 'light', .004); f = k.on('front', 0, .46, 0); f.door(x + .012, .10, x + .378, 1.88, ('strap', 'light')[i % 2]); [f.box(x + .10, z + .03 * j, .0165, x + .29, z + .012 + .03 * j, .018, 'black', 0) for z in (1.62, .22) for j in range(4)]; f.box(x + .13, 1.44, .0165, x + .26, 1.50, .019, 'white', 0); f.text(str(21 + i), x + .195, 1.47, .045, 'black', .0195)
    k.box(-.98, .48, 0, .98, .94, .08, 'dark', .002); [k.box(-.80, -.46 + .105 * i, .43, .80, -.37 + .105 * i, .46, 'wood', .006) for i in range(4)]; [k.tube([(x, -.40, .01), (x, -.38, .42), (x, -.12, .42), (x, -.10, .01)], .016, 'dark', False) for x in (-.62, .62)]; [k.box(x, -.33, .0, x + .09, -.06, .09, 'black', .02) for x in (-.25, -.12)]; k.box(.25, -.42, .46, .56, -.14, .60, 'blue', .05)


def r01_b(k):
    """Changing room: protective gear on hooks and shelves, boots, glove dispenser."""
    k.box(-.96, .84, .30, .72, .88, 1.90, 'light', .004); [k.box(x, .82, 0, x + .05, .92, 1.94, 'grey', .004) for x in (-.98, .70)]; k.box(-.96, .52, 1.60, .72, .86, 1.625, 'light', .003); k.box(-.96, .50, .22, .72, .86, .245, 'light', .003)
    for i, m in enumerate(('yellow', 'yellow', 'white', 'blue', 'yellow')): x = -.78 + .32 * i; k.spin([(0, .15), (.05, .145), (.10, .10), (.115, .03), (.15, .0), (.12, .0), (0, .02)], (x, .68, 1.625), (0, 0, 1), m, 36); k.spin([(0, .15), (.05, .145), (.10, .10), (.115, .03), (0, .03)], (x, .68, 1.63), (0, 0, 1), m, 36)
    for i, m in enumerate(('orange', 'yellow', 'orange', 'yellow')): x = -.72 + .40 * i; f = k.on('front', x, .80, 0); f.slab([(-.13, .72), (.13, .72), (.15, 1.36), (.08, 1.46), (.03, 1.36), (-.03, 1.36), (-.08, 1.46), (-.15, 1.36)], 0, .07, m, .02); [f.box(-.142, z, .068, .142, z + .045, .073, 'bright', 0) for z in (.86, 1.04)]; f.cyl((0, 1.46, .0), (0, 1.46, .09), .008, 'bright', n=14)
    for i in range(4): [(k.box(x, .44, .245, x + .10, .74, .32, 'black', .03), k.box(x + .005, .60, .30, x + .095, .74, .48, 'dark', .03)) for x in (-.88 + .40 * i, -.75 + .40 * i)]
    k.box(-.80, -.62, 0, -.30, -.26, .86, 'cream', .006); f = k.on('front', -.55, -.62, 0); f.door(-.22, .08, .22, .78, 'cream'); [(k.box(-.76 + .16 * i, -.54, .86, -.63 + .16 * i, -.32, .98, m, .004), k.box(-.73 + .16 * i, -.50, .98, -.66 + .16 * i, -.36, 1.0, 'white', .01)) for i, m in enumerate(('strap', 'go', 'strap'))]


def r02_a(k):
    """Entrance: time clock on its post, notice board, mat and a plant."""
    k.box(-.70, -.74, 0, .56, .10, .012, 'rubber', .004); [k.box(-.66 + .06 * i, -.70, .012, -.63 + .06 * i, .06, .016, 'dark', 0) for i in range(20)]; [k.box(x, .84, 0, x + .05, .90, 1.96, 'grey', .004) for x in (-.96, .62)]; k.box(-.96, .85, .92, .66, .89, 1.94, 'wood', .006); f = k.on('front', 0, .85, 0); f.box(-.90, .97, 0, .60, 1.89, .003, 'cream', 0)
    [(f.box(x, z, .003, x + .22, z + .30, .005, m, 0), f.cyl((x + .11, z + .28, .005), (x + .11, z + .28, .014), .010, 'red', n=14)) for x, z, m in ((-.84, 1.50, 'white'), (-.56, 1.46, 'yellow'), (-.26, 1.52, 'white'), (.06, 1.48, 'shine'), (.34, 1.52, 'white'), (-.80, 1.06, 'shine'), (-.50, 1.08, 'white'), (-.18, 1.06, 'white'), (.12, 1.10, 'yellow'), (.36, 1.04, 'white'))]; [f.box(x + .02, z + .04 + .035 * i, .005, x + .19 - .04 * (i % 2), z + .048 + .035 * i, .0055, 'grey', 0) for x, z in ((-.84, 1.50), (-.26, 1.52), (.34, 1.52), (-.50, 1.08), (-.18, 1.06), (.36, 1.04)) for i in range(5)]
    k.cyl((.76, -.10, 0), (.76, -.10, .02), .16, 'dark', n=48); k.cyl((.76, -.10, .02), (.76, -.10, 1.10), .03, 'grey'); k.box(.62, -.16, 1.10, .90, -.02, 1.46, 'light', .02); c = k.on('front', .76, -.16, 0); c.box(-.11, 1.30, 0, .11, 1.43, .002, 'screen', 0); c.text('06:58', 0, 1.365, .07, 'go', .0025); [c.button(-.06 + .06 * (i % 3), 1.25 - .045 * (i // 3), 'white', .010) for i in range(6)]; plant(k, -.72, .52, 3)


def r02_b(k):
    """Entrance: waiting bench, coat stand with jackets, umbrella bin."""
    [k.box(-.92, .52 + .09 * i, .42, .30, .60 + .09 * i, .45, 'wood', .006) for i in range(4)]; f = k.on('front', 0, .92, 0); [f.box(-.92, .58 + .11 * i, 0, .30, .67 + .11 * i, .03, 'wood', .006) for i in range(3)]; [(k.tube([(x, .54, .01), (x, .56, .41), (x, .88, .41), (x, .93, .90)], .018, 'dark', False), k.tube([(x, .86, .41), (x, .90, .01)], .018, 'dark', False)) for x in (-.76, .14)]; k.box(-.70, .56, .45, -.36, .80, .53, 'card', .03)
    k.cyl((.62, .30, 0), (.62, .30, .03), .22, 'dark', n=48); k.cyl((.62, .30, .03), (.62, .30, 1.80), .022, 'wood'); [k.tube([(.62, .30, 1.70), (.62 + .12 * math.cos(a), .30 + .12 * math.sin(a), 1.66), (.62 + .17 * math.cos(a), .30 + .17 * math.sin(a), 1.74)], .010, 'wood') for a in (.3, 1.9, 3.5, 5.0)]
    for a, m, h in ((5.0, 'blue', .62), (3.5, 'orange', .58), (.3, 'green', .66)): q = k.on('top', .62 + .15 * math.cos(a), .30 + .15 * math.sin(a), 0, math.degrees(a) + 90); g = q.on('front', 0, .05, 0); g.slab([(-.16, 1.62 - h), (.16, 1.62 - h), (.19, 1.42), (.06, 1.64), (-.06, 1.64), (-.19, 1.42)], 0, .10, m, .035); [g.slab([(s * .15, 1.45), (s * .20, 1.40), (s * .23, 1.05), (s * .15, 1.05)], .01, .09, m, .03) for s in (-1, 1)]
    k.spin([(.12, 0), (.13, .50), (.12, .50), (.11, .02), (0, .02), (0, 0), (.12, 0)], (.30, -.40, 0), (0, 0, 1), 'grey'); [k.tube([(.30 + a, -.40 + b, .04), (.30 - a, -.40 - b, .82), (.30 - a, -.44 - b, .88), (.30 - a, -.48 - b, .82)], .010, 'dark') for a, b in ((.05, .02), (-.05, .04))]


def r03_a(k):
    """First-aid room: couch with paper roll and pillow, medicine cupboard, stool and trolley."""
    k.box(-.92, .18, .56, .92, .82, .66, 'coolant', .035); k.box(-.90, .22, .655, .90, .78, .665, 'white', .003); k.box(-.88, .26, .665, -.48, .74, .76, 'white', .04); [k.box(x - .02, y - .02, 0, x + .02, y + .02, .56, 'white', .004) for x in (-.82, .82) for y in (.24, .76)]; [k.box(-.82, y - .015, .16, .82, y + .015, .19, 'white', .003) for y in (.24, .76)]; k.cyl((.86, .24, .72), (.86, .76, .72), .05, 'white')
    k.box(.36, -.72, .10, .86, -.32, .78, 'white', .01); k.box(.34, -.74, .78, .88, -.30, .80, 'bright', .004); f = k.on('front', .61, -.72, 0); [f.box(-.23, .14 + .16 * i, 0, .23, .28 + .16 * i, .012, 'cream', .004) for i in range(4)]; [k.cyl((x - .015, y, .04), (x + .015, y, .04), .04, 'dark', n=20) for x in (.42, .80) for y in (-.66, -.38)]; k.box(.42, -.62, .80, .66, -.42, .94, 'go', .012); g = k.on('front', .54, -.62, 0); g.box(-.05, .85, 0, .05, .88, .002, 'white', 0); g.box(-.015, .815, 0, .015, .915, .002, 'white', 0); [k.cyl((.74 + .06 * i, -.46, .80), (.74 + .06 * i, -.46, .92), .02, 'white', n=20) for i in range(2)]
    k.cyl((-.30, -.40, .44), (-.30, -.40, .50), .18, 'dark', n=48, bevel=.015); k.cyl((-.30, -.40, .06), (-.30, -.40, .44), .022, 'bright'); [k.tube([(-.30, -.40, .07), (-.30 + .20 * math.cos(a), -.40 + .20 * math.sin(a), .04)], .012, 'bright') for a in [math.tau * i / 5 for i in range(5)]]


def r03_b(k):
    """First-aid room: sink, eye wash with its green sign, cupboard with a cross, defibrillator, chair."""
    k.box(-.96, .86, 0, .60, .92, 2.02, 'white', .004); k.box(-.92, .42, .10, -.30, .86, .86, 'white', .006); k.box(-.94, .40, .86, -.28, .86, .90, 'bright', .008); k.box(-.84, .47, .897, -.38, .78, .902, 'steel', .003); k.box(-.80, .50, .90, -.42, .75, .903, 'dark', 0); k.on('front', 0, .42, 0).door(-.90, .12, -.32, .84, 'cream'); k.tube([(-.61, .83, .90), (-.61, .83, 1.10), (-.61, .70, 1.13), (-.61, .66, 1.06)], .012, 'bright')
    k.tube([(-.08, .84, .92), (-.08, .66, .96)], .018, 'go'); k.spin([(0, 0), (.06, .01), (.15, .07), (.155, .07), (.07, -.01), (0, -.01)], (-.08, .62, .96), (0, 0, 1), 'yellow'); [k.cyl((x, .62, .98), (x, .62, 1.06), .012, 'go') for x in (-.13, -.03)]; f = k.on('front', 0, .86, 0)
    def cross(x, y, r, m): f.box(x - r, y - r * .33, .030, x + r, y + r * .33, .032, m, 0); f.box(x - r * .33, y - r, .030, x + r * .33, y + r, .0321, m, 0)
    f.box(-.24, 1.24, 0, .08, 1.56, .03, 'go', .002); f.cyl((-.08, 1.42, .03), (-.08, 1.42, .032), .07, 'white', bevel=0); f.box(-.19, 1.28, .03, .03, 1.31, .032, 'white', 0); k.box(-.90, .66, 1.24, -.36, .86, 1.84, 'white', .01); f = k.on('front', 0, .63, 0); cross(-.63, 1.54, .13, 'go'); f = k.on('front', 0, .84, 0); k.box(.22, .72, 1.16, .52, .86, 1.50, 'go', .02); f = k.on('front', 0, .69, 0); f.box(.27, 1.24, .030, .47, 1.42, .032, 'white', 0); f.text('AED', .37, 1.33, .08, 'go', .033)
    chair(k, .56, -.02, -20, 'coolant'); k.spin([(0, 0), (.13, 0), (.14, .34), (.10, .38), (0, .38)], (-.60, -.18, 0), (0, 0, 1), 'yellow')


def desk(k, x, y, w=1.6, d=.74, top='cream', frame='light'):
    table(k, x, y, w, d, .74, top, frame); k.box(x - w / 2 + .06, y + d / 2 - .07, .30, x + w / 2 - .06, y + d / 2 - .055, .70, frame, .002)


def r04_a(k):
    """Office desk: two screens, keyboard, papers, lamp, drawer unit and office chair."""
    desk(k, 0, .42); [(k.monitor(x, .62, 1.04, .52, .31, 7), k.box(x - .02, .62, .74, x + .02, .65, .92, 'dark', .004), k.box(x - .12, .54, .74, x + .12, .70, .75, 'dark', .004)) for x in (-.36, .20)]; k.box(-.32, .22, .74, .10, .35, .757, 'black', .004); [k.box(-.31 + .031 * i, .23 + .029 * j, .757, -.283 + .031 * i, .254 + .029 * j, .761, 'grey', 0) for i in range(13) for j in range(4)]; k.box(.17, .25, .74, .23, .35, .765, 'black', .012); paper(k, .56, .28, .74, -12, 6); mug(k, -.62, .32, .74, 'blue'); k.box(.48, .56, .74, .74, .70, .86, 'grey', .004)
    k.drawers(.38, .14, .76, .66, .04, .60, 3, 'light'); chair(k, -.10, -.30, 168, 'dark', True); k.box(-.70, .16, .02, -.52, .60, .46, 'black', .01); k.spin([(0, 0), (.12, 0), (.14, .30), (.13, .30), (.115, .015), (0, .015)], (.62, -.40, 0), (0, 0, 1), 'grey')


def r04_b(k):
    """Office: whiteboard on wheels with a plan and notes, round table with two chairs."""
    [k.box(x - .025, .74, .06, x + .025, .79, 1.92, 'grey', .004) for x in (-.80, .80)]; [k.box(x - .025, .52, .05, x + .025, .98, .09, 'grey', .004) for x in (-.80, .80)]; [k.cyl((x - .015, y, .03), (x + .015, y, .03), .03, 'black', n=18) for x in (-.80, .80) for y in (.55, .95)]; k.box(-.86, .72, .84, .86, .75, 1.90, 'bright', .004); f = k.on('front', 0, .72, 0); f.box(-.83, .87, 0, .83, 1.87, .002, 'white', 0); f.box(-.5, .82, 0, .5, .84, .05, 'bright', .002)
    [f.box(-.76, 1.02 + .16 * i, .002, .30, 1.024 + .16 * i, .003, 'grey', 0) for i in range(5)]; [f.box(-.72 + a, 1.05 + .16 * i, .003, -.72 + b, 1.13 + .16 * i, .005, m, 0) for i, a, b, m in ((0, .0, .3, 'strap'), (0, .55, .9, 'go'), (1, .15, .60, 'orange'), (2, .30, .75, 'strap'), (2, .8, 1.0, 'red'), (3, .0, .45, 'go'), (3, .6, .95, 'yellow'))]; [f.box(.40 + .19 * (i % 2), 1.60 - .20 * (i // 2), .003, .55 + .19 * (i % 2), 1.75 - .20 * (i // 2), .005, m, .0) for i, m in enumerate(('yellow', 'shine', 'yellow', 'orange', 'shine', 'yellow'))]
    k.cyl((0, -.18, .71), (0, -.18, .74), .42, 'cream', n=72, bevel=.008); k.cyl((0, -.18, .03), (0, -.18, .71), .035, 'grey'); k.cyl((0, -.18, 0), (0, -.18, .03), .24, 'grey', n=56); chair(k, -.60, -.20, 80, 'blue'); chair(k, .58, -.34, -108, 'blue'); laptop(k, .08, -.10, .74); mug(k, -.22, -.14, .74); paper(k, -.12, -.34, .74, 24, 2)


def r05_a(k):
    """Manager's office: wooden desk with drawers, leather pad, lamp, screen, two visitor chairs."""
    k.box(-.92, .06, .72, .92, .84, .78, 'wood', .012); k.drawers(-.86, .14, -.44, .78, .03, .72, 3, 'wood'); k.drawers(.44, .14, .86, .78, .03, .72, 3, 'wood'); k.box(-.44, .20, .10, .44, .225, .72, 'wood', .004); k.box(-.40, .32, .78, .30, .68, .784, 'green', .004); k.on('top', 0, .30, 0, 180).monitor(0, 0, 1.04, .50, .30, 6); k.box(-.02, .30, .78, .02, .33, .92, 'dark', .004); k.box(-.12, .24, .78, .12, .40, .79, 'dark', .004)
    k.cyl((.72, .62, .78), (.72, .62, .80), .08, 'brass'); k.cyl((.72, .62, .80), (.72, .62, 1.08), .010, 'brass'); k.spin([(.13, 0), (.08, .13), (.075, .13), (.12, 0), (.13, 0)], (.72, .62, 1.04), (0, 0, 1), 'green'); paper(k, -.66, .40, .78, 8, 9); k.box(.40, .16, .78, .62, .22, .83, 'brass', .004); k.on('front', .51, .16, 0).text('MANAGER', 0, .805, .034, 'black', .001)
    [(chair(k, x, -.52, t, 'violet')) for x, t in ((-.42, 172), (.42, 190))]


def r05_b(k):
    """Manager's office: bookcase with folders and a cup, filing cabinet, two easy chairs, plant."""
    k.box(-.96, .60, .0, .24, .96, 1.90, 'wood', .006); f = k.on('front', 0, .60, 0); g = random.Random(5)
    for i in range(5):
        z = .08 + .365 * i; k.box(-.92, .595, z, .20, .61, z + .33, 'dark', 0); x = -.90
        while x < .12:
            w = g.uniform(.035, .07); h = g.uniform(.22, .31); f.box(x, z, -.005, x + w, z + h, g.uniform(.008, .02), g.choice(('strap', 'red', 'cream', 'green', 'grey', 'blue', 'white')), .003); f.box(x + w * .2, z + h * .6, .0205, x + w * .8, z + h * .8, .021, 'white', 0) if w > .055 else None; x += w + .004 + (.16 if g.random() < .12 else 0)
    k.drawers(.34, .44, .80, .94, .02, 1.32, 4, 'grey'); k.spin([(0, 0), (.06, 0), (.06, .02), (.015, .05), (.015, .10), (.07, .18), (.075, .28), (.065, .28), (0, .14)], (.56, .68, 1.32), (0, 0, 1), 'brass')
    for x, t in ((-.50, 160), (.24, 200)): q = k.on('top', x, -.22, 0, t); q.box(-.30, -.28, .16, .30, .28, .42, 'violet', .06); q.box(-.30, .16, .30, .30, .32, .84, 'violet', .06); [q.box(s * .31 - .06, -.28, .16, s * .31 + .06, .28, .58, 'violet', .05) for s in (-1, 1)]; [q.cyl((a, b, 0), (a, b, .17), .018, 'wood', n=18) for a in (-.24, .24) for b in (-.22, .22)]
    plant(k, .78, -.62, 8)


def r06_a(k):
    """Training room: two rows of desks with laptops and chairs that face the screen at the back."""
    for r, y in enumerate((.58, -.34)): table(k, 0, y, 1.80, .46, .74, 'cream'); [laptop(k, x, y + .02, .74) for x in (-.52, .42)]; [paper(k, x, y - .04, .74, t, 2) for x, t in ((-.18, 6), (.74, -8))]; [chair(k, x, y - .42, 180 + t, 'orange') for x, t in ((-.50, 5), (.42, -7))]


def r06_b(k):
    """Training room: big screen on its stand, lectern, cut-open demonstration gear on a plinth."""
    [(k.box(x - .03, .70, .04, x + .03, .76, 1.10, 'dark', .006), k.box(x - .03, .44, .0, x + .03, .98, .05, 'dark', .008)) for x in (-.55, .35)]; k.box(-.98, .66, .98, .78, .72, 1.98, 'black', .010); f = k.on('front', -.10, .66, 0); f.box(-.86, 1.01, 0, .86, 1.95, .001, 'blue', 0); f.box(-.78, 1.74, .001, .10, 1.86, .002, 'white', 0); [f.box(-.78, 1.58 - .11 * i, .001, -.10 - .10 * (i % 3), 1.62 - .11 * i, .002, 'shine', 0) for i in range(5)]; [f.box(.16 + .16 * i, 1.10, .001, .28 + .16 * i, 1.24 + .11 * h, .002, m, 0) for i, (h, m) in enumerate(((1, 'go'), (2.4, 'go'), (3.6, 'yellow'), (5, 'orange')))]
    k.box(.40, -.56, 0, .80, -.20, 1.02, 'wood', .008); k.on('right', .60, -.38, 1.06, tilt=0).slab([(-.22, -.05), (.22, .07), (.22, .09), (-.22, -.03)], -.25, .25, 'wood', .004); k.box(-.80, -.62, 0, -.24, -.14, .62, 'light', .01)
    for x, r, n in ((-.62, .13, 18), (-.40, .085, 12)): y, z = -.38, .80; k.on('front', x, y, z).slab([(r * (1.0 if i % 4 in (0, 1) else 1.16) * math.cos(math.tau * i / (4 * n)), r * (1.0 if i % 4 in (0, 1) else 1.16) * math.sin(math.tau * i / (4 * n))) for i in range(4 * n)], -.04, .04, ('bright', 'brass')[n == 12], .002); k.cyl((x, y - .10, z), (x, y + .10, z), .022, 'steel'); [k.box(x - .03, y + t - .012, .62, x + .03, y + t + .012, z, 'cast', .004) for t in (-.09, .09)]


def r07_a(k):
    """Team board: rows of green, yellow and red cards for safety, quality, delivery and cost; standing table."""
    [(k.box(x - .03, .72, 0, x + .03, .78, 2.04, 'dark', .004), k.box(x - .03, .50, 0, x + .03, .98, .05, 'dark', .006)) for x in (-.86, .86)]; k.box(-.95, .69, .86, .95, .73, 1.98, 'white', .006); f = k.on('front', 0, .69, 0); f.box(-.95, 1.83, 0, .95, 1.98, .004, 'strap', .001); f.text('TEAM BOARD', 0, 1.905, .10, 'white', .0045)
    for r, t in enumerate('SQDC'):
        z = 1.64 - .235 * r; f.cyl((-.83, z + .07, 0), (-.83, z + .07, .003), .075, 'blue', bevel=0); f.text(t, -.83, z + .07, .10, 'white', .0035); [f.box(-.68 + .20 * c, z, 0, -.51 + .20 * c, z + .15, .006, 'go' if (r * 5 + c * 3) % 7 < 4 else 'yellow' if (r + c) % 3 else 'red', .001) for c in range(5)]; [f.box(-.66 + .20 * c, z + .05, .006, -.53 + .20 * c, z + .10, .0065, 'white', 0) for c in range(5)]; f.box(.36, z - .01, 0, .90, z + .17, .003, 'cream', 0); f.tube([(.40 + .09 * i, z + .02 + .11 * ((i * (r + 2)) % 5) / 5, .004) for i in range(6)], .004, 'red' if r == 1 else 'strap', False)
    k.cyl((.0, -.28, 1.04), (.0, -.28, 1.07), .36, 'wood', n=72, bevel=.008); k.cyl((.0, -.28, .03), (.0, -.28, 1.04), .035, 'grey'); k.cyl((.0, -.28, 0), (.0, -.28, .03), .24, 'grey', n=56); paper(k, -.10, -.24, 1.07, 12, 2); mug(k, .18, -.34, 1.07, 'yellow'); laptop(k, .10, -.12, 1.07); [k.on('top', 0, -.28, 0).box(a, b, 0, c, d, .003, 'yellow', 0) for a, b, c, d in ((-.86, -.62, .86, -.57), (-.86, .52, .86, .57), (-.86, -.62, -.81, .57), (.81, -.62, .86, .57))]


def r07_b(k):
    """Meeting place: standing table with stools, a flip chart."""
    k.cyl((.10, -.10, 1.04), (.10, -.10, 1.07), .40, 'wood', n=72, bevel=.008); k.cyl((.10, -.10, .03), (.10, -.10, 1.04), .035, 'grey'); k.cyl((.10, -.10, 0), (.10, -.10, .03), .26, 'grey', n=56)
    for x, y in ((-.52, -.20), (.70, -.28), (.10, -.76)): k.cyl((x, y, .70), (x, y, .75), .17, 'blue', n=48, bevel=.014); [k.tube([(x + .10 * c, y + .10 * s, .70), (x + .20 * c, y + .20 * s, .01)], .012, 'bright', False) for c, s in ((.7, .7), (-.7, .7), (.7, -.7), (-.7, -.7))]; k.spin([(.165, 0), (.175, .008), (.165, .016), (.155, .008), (.165, 0)], (x, y, .26), (0, 0, 1), 'bright')
    [k.tube([(-.30 + a, .74 + b, 1.86), (-.30 + 3.2 * a, .74 + 3.0 * b, .01)], .013, 'dark', False) for a, b in ((-.12, -.05), (.12, -.05), (0, .07))]; f = k.on('front', -.30, .66, 0, tilt=-6); f.box(-.36, .92, -.02, .36, 1.88, 0, 'white', .004); f.box(-.36, 1.84, 0, .36, 1.90, .012, 'dark', .003); f.text('5 WHY', 0, 1.74, .10, 'strap', .001); [f.box(-.28, 1.56 - .12 * i, 0, .12 + .06 * (i % 3), 1.575 - .12 * i, .001, 'grey', 0) for i in range(5)]; mug(k, .26, -.02, 1.07); paper(k, .0, -.18, 1.07, -16, 3); k.box(.12, -.30, 1.07, .30, -.18, 1.082, 'dark', .004)


def r08_a(k):
    """Quality room: granite plate on its stand with a height gauge, gauge blocks and a part; drawer cabinet."""
    [k.box(x - .04, y - .04, .04, x + .04, y + .04, .66, 'grey', .006) for x in (-.78, .50) for y in (-.18, .54)]; [k.box(-.80, y - .02, .20, .52, y + .02, .26, 'grey', .004) for y in (-.18, .54)]; k.box(-.92, -.30, .66, .64, .66, .86, 'stone', .008); k.box(-.52, .22, .86, -.32, .42, .92, 'cast', .01); k.box(-.44, .31, .92, -.41, .34, 1.52, 'bright', .002); k.box(-.485, .28, 1.16, -.365, .36, 1.27, 'dark', .01); k.box(-.44, .10, 1.18, -.415, .30, 1.20, 'bright', .002); k.on('front', -.425, .28, 0).box(-.045, 1.19, 0, .045, 1.24, .002, 'screen', 0)
    k.box(-.02, -.06, .86, .30, .20, .94, 'steel', .008); k.cyl((.14, .07, .94), (.14, .07, 1.04), .08, 'steel'); k.cyl((.14, .07, 1.04), (.14, .07, 1.042), .05, 'dark', bevel=0); k.box(.34, .36, .86, .58, .56, .90, 'wood', .004); [k.box(.36 + .035 * i, .39, .90, .385 + .035 * i, .53, .93, 'bright', .001) for i in range(6)]; k.tube([(-.80, -.10, .87), (-.74, -.04, .87), (-.66, -.06, .87)], .010, 'dark')
    k.drawers(-.60, -.92, .30, -.48, .03, .50, 3, 'strap'); d = k.on('top', -.30, -.70, .50); d.box(-.16, -.05, 0, .16, .05, .02, 'dark', .004); d.dial(.0, .0, .035); k.box(.02, -.80, .50, .22, -.62, .56, 'dark', .006)


def r08_b(k):
    """Quality room: bench with microscope, hardness tester, screen, light and stool."""
    bench(k.shift(0, .46, 0), 1.90, .78, .88, 'white', 'white', .035); k.box(-.78, .36, .88, -.44, .66, .915, 'cream', .008); k.box(-.65, .56, .915, -.57, .63, 1.26, 'cream', .012); k.box(-.70, .32, 1.10, -.52, .60, 1.18, 'cream', .02); k.cyl((-.61, .42, 1.10), (-.61, .42, .99), .028, 'dark'); [k.tube([(x, .40, 1.17), (x, .34, 1.24), (x, .28, 1.29)], .018, 'black', False) for x in (-.64, -.58)]; [k.cyl((x, .59, 1.0), (x + d, .59, 1.0), .03, 'black', n=28) for x, d in ((-.57, .03), (-.65, -.03))]; k.cyl((-.61, .42, .915), (-.61, .42, .93), .045, 'bright')
    k.box(.40, .36, .88, .78, .70, .96, 'strap', .012); k.box(.48, .54, .96, .70, .70, 1.36, 'strap', .014); k.box(.46, .34, 1.22, .72, .66, 1.42, 'strap', .02); k.cyl((.59, .44, 1.22), (.59, .44, 1.12), .025, 'bright'); k.cyl((.59, .44, .96), (.59, .44, 1.04), .045, 'steel'); k.on('front', .59, .34, 1.32).dial(0, 0, .06); k.monitor(.0, .66, 1.14, .46, .28); k.box(-.02, .66, .88, .02, .69, 1.02, 'dark', .003); k.lamp(-.70, .70, .40, 1.74, .84); [k.box(x - .015, .82, .88, x + .015, .85, 1.80, 'light', .003) for x in (-.85, .85)]; [k.cyl((-.24 + .07 * i, .28, .88), (-.24 + .07 * i, .28, .91), .022, 'bright', n=28) for i in range(5)]
    chair(k, -.40, -.40, 172, 'dark', True); k.drawers(.34, -.66, .78, -.22, .03, .60, 3, 'white')


def r09_a(k):
    """Rework area: bench with tool wall, vice, a part in repair and three red boxes with held parts."""
    bench(k.shift(0, .46, 0), 1.90, .80, .90, 'grey', 'wood', .045); k.box(-.92, .84, .90, .92, .86, 1.80, 'light', .003); f = k.on('front', 0, .84, 0); f.dots(-.88, .95, .90, 1.76, .04, .005); [f.spanner(-.80 + .07 * i, 1.68, .26 - .015 * i) for i in range(8)]; [f.driver(-.16 + .06 * i, 1.68, .24 - .01 * i, m) for i, m in enumerate(('red', 'yellow', 'red', 'yellow', 'red'))]; f.box(.30, 1.36, 0, .70, 1.70, .004, 'red', .001); f.text('REWORK', .50, 1.53, .08, 'white', .0045); k.lamp(-.70, .70, .50, 1.90, .86); [k.box(x - .02, .84, .90, x + .02, .88, 1.96, 'grey', .003) for x in (-.88, .88)]
    k.vice(-.62, .26, .90, .16, 'red'); k.cyl((.06, .40, .90), (.06, .40, 1.02), .13, 'cast', n=56); k.cyl((.06, .40, 1.02), (.06, .40, 1.05), .08, 'steel'); k.tube([(.30, .60, .92), (.42, .44, .93), (.56, .46, .95)], .010, 'orange'); k.box(.52, .40, .91, .74, .46, .97, 'orange', .02)
    [(tote(k.shift(0, 0, 0), -.92 + .62 * i, -.62, .54, .40, .26, 'red'), [k.cyl((-.80 + .62 * i + .11 * j, -.42 + .04 * (j % 2), .02), (-.78 + .62 * i + .11 * j, -.42 + .04 * (j % 2), .20 + .02 * (j % 3)), .035, 'steel', n=24) for j in range(4)]) for i in range(3)]


def r09_b(k):
    """Rework area: rack with red and yellow boxes, sign, a trolley with tags."""
    [k.box(x - .02, y, 0, x + .02, y + .04, 1.80, 'grey', .003) for x in (-.88, .88) for y in (.34, .88)]; [k.box(-.90, .34, z - .03, .90, .92, z, 'light', .003) for z in (.20, .74, 1.28)]; [tote(k.shift(0, 0, z), -.84 + .575 * j, .38, .52, .50, .28, m) for z, m in ((.20, 'red'), (.74, 'yellow'), (1.28, 'yellow')) for j in range(3)]; f = k.on('front', 0, .34, 0); f.box(-.50, 1.70, .0, .50, 1.94, .01, 'red', .002); f.text('HOLD', 0, 1.82, .15, 'white', .011)
    k.box(-.52, -.66, .18, .42, -.12, .21, 'grey', .004); [k.cyl((x - .015, y, .07), (x + .015, y, .07), .07, 'black', n=28) for x in (-.42, .32) for y in (-.58, -.20)]; [k.box(x - .02, y - .02, .10, x + .02, y + .02, .18, 'steel', .003) for x in (-.42, .32) for y in (-.58, -.20)]; k.tube([(-.50, -.62, .20), (-.56, -.62, .90), (-.56, -.16, .90), (-.50, -.16, .20)], .016, 'grey', False); tote(k.shift(0, 0, .21), -.44, -.60, .54, .42, .26, 'yellow'); [k.cyl((-.32 + .10 * j, -.40, .24), (-.32 + .10 * j, -.40, .46), .035, 'brass', n=24) for j in range(4)]; k.box(.16, -.56, .21, .36, -.24, .40, 'carton', .005)


def r10_a(k):
    """Workshop of maintenance: heavy bench, tool wall, vice, motor in repair, bench grinder and a floor drill."""
    bench(k.shift(0, .48, 0), 1.90, .78, .90, 'dark', 'steel', .05); k.box(-.93, .85, .90, .93, .87, 1.86, 'light', .003); f = k.on('front', 0, .85, 0); f.dots(-.90, .95, .90, 1.82, .04, .005); [f.spanner(-.84 + .072 * i, 1.76, .30 - .016 * i) for i in range(10)]; [f.driver(.0 + .06 * i, 1.76, .26 - .012 * i, m) for i, m in enumerate(('red', 'red', 'yellow', 'yellow', 'red', 'blue'))]; f.cyl((.50, 1.42, .02), (.50, 1.76, .02), .013, 'wood', n=16); f.box(.42, 1.72, .004, .58, 1.79, .04, 'steel', .008); f.tube([(.70 + .09 * math.cos(a), 1.64 + .09 * math.sin(a), .02) for a in [i * .7 for i in range(18)]], .008, 'orange')
    k.vice(-.66, .22, .90, .17); k.motor((-.24, .46, 1.04), (1, 0, 0), .11, .36, 'blue'); k.box(-.18, .36, .90, .04, .56, .94, 'cast', .004); k.cyl((-.34, .46, 1.04), (-.24, .46, 1.04), .018, 'bright'); k.box(.46, .40, .90, .72, .56, .95, 'cast', .006); k.motor((.50, .48, 1.05), (1, 0, 0), .07, .18, 'green'); [k.cyl((x, .48, 1.05), (x + .03, .48, 1.05), .09, 'light', n=44) for x in (.44, .72)]
    k.box(-.34, -.86, 0, .10, -.40, .05, 'cast', .01); k.cyl((-.12, -.52, .05), (-.12, -.52, 1.56), .04, 'bright'); k.box(-.24, -.80, .72, .0, -.50, .77, 'cast', .008); k.box(-.23, -.84, 1.28, -.01, -.44, 1.54, 'green', .03); k.cyl((-.12, -.72, 1.28), (-.12, -.72, 1.14), .03, 'steel'); k.cyl((-.12, -.72, 1.14), (-.12, -.72, 1.0), .010, 'bright'); [k.cyl((-.01, -.62, 1.38), (.13, -.62 + .16 * math.cos(a), 1.38 + .16 * math.sin(a)), .009, 'bright', n=12) for a in (.5, 2.6, 4.7)]; k.motor((-.12, -.46, 1.36), (0, 1, 0), .08, .20, 'grey')


def r10_b(k):
    """Workshop of maintenance: red tool trolley, gas bottles in their cart, spare motors and oil."""
    k.drawers(-.90, .38, .20, .90, .12, 1.0, 6, 'red'); k.box(-.92, .36, 1.0, .22, .92, 1.03, 'dark', .008); [k.cyl((x - .02, y, .06), (x + .02, y, .06), .06, 'black', n=28) for x in (-.78, .08) for y in (.46, .82)]; k.box(-.80, .52, 1.03, -.44, .76, 1.20, 'red', .012); k.tube([(-.72, .64, 1.20), (-.72, .64, 1.25), (-.52, .64, 1.25), (-.52, .64, 1.20)], .009, 'bright', False); [k.cyl((-.28 + .05 * i, .50, 1.03), (-.28 + .05 * i, .50, 1.07 + .006 * i), .014 + .002 * i, 'bright', n=20) for i in range(7)]
    k.box(.42, .44, .0, .96, .86, .05, 'dark', .006); [(k.cyl((x, .64, .05), (x, .64, 1.36), .115, m, n=48, bevel=.03), k.spin([(.115, 0), (.09, .08), (.04, .12), (.04, .16), (0, .16)], (x, .64, 1.35), (0, 0, 1), m), k.cyl((x, .64, 1.50), (x, .64, 1.58), .022, 'brass'), k.on('front', x, .60, 1.56).dial(0, 0, .035)) for x, m in ((.55, 'green'), (.81, 'red'))]; k.box(.42, .50, .84, .96, .52, .88, 'dark', .003); k.tube([(.55, .60, 1.54), (.44, .40, 1.2), (.62, .38, .7), (.80, .42, 1.1), (.81, .60, 1.54)], .009, 'red')
    pallet(k, -.80, -.92, 1.0, .80); [(k.motor((x, -.50, .28), (0, -1, 0), .12, .34, m), k.box(x - .11, -.78, .122, x + .11, -.56, .17, 'cast', .004)) for x, m in ((-.58, 'grey'), (-.28, 'blue'))]; [k.box(-.10, y, .122, .12, y + .28, .50, m, .02) for y, m in ((-.84, 'yellow'), (-.50, 'coolant'))]; [k.cyl((.01, y + .14, .50), (.01, y + .14, .53), .025, 'black') for y in (-.84, -.50)]


def r11_a(k):
    """Stores: two shelves of picking bins and a drawer cabinet in front."""
    [k.box(x - .015, y, 0, x + .015, y + .03, 1.98, 'grey', .003) for x in (-.96, 0, .96) for y in (.46, .93)]; [k.box(-.96, .46, z, .96, .96, z + .02, 'light', .003) for z in [.08 + .37 * i for i in range(6)]]; [bin_at(k, -.95 + .238 * j, .48, .10 + .37 * i, ('blue', 'blue', 'yellow', 'red', 'blue')[(i + j // 2) % 5], ('steel', 'brass', 'copper', 'bright')[(i * 3 + j) % 4], i * 9 + j) for i in range(5) for j in range(8)]
    k.drawers(-.50, -.80, .56, -.26, .05, .96, 6, 'strap'); k.box(-.52, -.82, .96, .58, -.24, .99, 'wood', .006); k.monitor(-.24, -.46, 1.24, .34, .22); k.box(-.26, -.46, .99, -.22, -.43, 1.14, 'dark', .003); k.box(.16, -.62, .99, .34, -.44, 1.10, 'light', .01); paper(k, .42, -.60, .99, -10, 4)


def r11_b(k):
    """Stores: issue counter with a roller shutter, screen, bell, two drawer blocks behind it."""
    [k.box(a, .10, 0, b, .22, 2.10, 'cream', .004) for a, b in ((-.98, -.68), (.68, .98))]; k.box(-.68, .10, 0, .68, .22, .92, 'cream', .004); k.box(-.68, .10, 1.72, .68, .22, 2.10, 'cream', .004); k.cyl((-.68, .28, 1.80), (.68, .28, 1.80), .09, 'steel'); [k.box(-.68, .15, 1.50 + .045 * i, .68, .17, 1.54 + .045 * i, 'light', .004) for i in range(5)]; k.box(-.80, -.16, .92, .80, .40, .97, 'wood', .010); f = k.on('front', 0, .10, 0); f.text('STORES', 0, 1.92, .20, 'blue', .001); [f.box(-.64 + .33 * i, .10, 0, -.36 + .33 * i, .84, .01, 'light', .004) for i in range(4)]
    k.monitor(.36, .10, 1.22, .36, .24); k.box(.34, .10, .97, .38, .13, 1.10, 'dark', .003); k.spin([(0, .05), (.03, .045), (.05, .01), (.055, 0), (0, 0)], (-.10, -.04, .97), (0, 0, 1), 'brass'); k.box(-.62, -.10, .97, -.30, .14, 1.08, 'carton', .005); paper(k, .08, .06, .97, 18, 3)
    [k.drawers(x, .52, x + .84, .94, .03, 1.24, 6, 'grey') for x in (-.92, .06)]; k.box(-.60, -.82, 0, .60, -.78, .004, 'yellow', 0)


def r12_a(k):
    """Goods-in check: bench with an open carton, tablet, scanner and scale; stand with a hand terminal."""
    bench(k.shift(0, .44, 0), 1.90, .80, .90, 'blue', 'white', .04); q = k.shift(-.52, .44, .90); [q.box(*a, 'carton', .003) for a in ((-.24, -.20, 0, .24, .20, .01), (-.24, -.20, 0, -.23, .20, .30), (.23, -.20, 0, .24, .20, .30), (-.24, -.20, 0, .24, -.19, .30), (-.24, .19, 0, .24, .20, .30))]; q.on('front', 0, -.20, .30, tilt=55).box(-.24, 0, -.006, .24, .17, 0, 'carton', .002); q.on('right', .24, 0, .30, tilt=50).box(-.20, 0, -.006, .20, .17, 0, 'carton', .002); [q.cyl((-.15 + .10 * i, .08 - .15 * (i % 2), .02), (-.15 + .10 * i, .08 - .15 * (i % 2), .26), .04, 'steel') for i in range(4)]
    k.box(.10, .28, .90, .50, .62, .95, 'dark', .008); k.box(.12, .30, .95, .48, .60, .96, 'steel', .003); k.box(.52, .56, .90, .60, .62, 1.20, 'dark', .004); k.box(.44, .54, 1.18, .72, .60, 1.34, 'light', .01); k.on('front', .58, .54, 0).text('8.42', 0, 1.26, .07, 'black', .001); k.box(.20, .38, .96, .40, .54, 1.06, 'carton', .004); k.box(.66, .20, .90, .74, .34, .94, 'yellow', .01); k.box(.67, .30, .92, .73, .36, 1.02, 'black', .01); paper(k, -.06, .22, .90, 14, 3)
    k.box(-.70, -.80, .0, -.02, -.22, .07, 'steel', .006); k.on('top', -.36, -.51, .07).dots(-.30, -.25, .30, .25, .06, .006, 'grey'); k.cyl((.08, -.28, 0), (.08, -.28, 1.10), .022, 'grey'); k.cyl((.08, -.28, 0), (.08, -.28, .02), .12, 'dark'); k.box(-.04, -.34, 1.10, .20, -.24, 1.28, 'dark', .01); k.on('front', .08, -.34, 0).text('246', 0, 1.19, .08, 'go', .001); tote(k.shift(0, 0, .07), -.62, -.72, .50, .38, .26, 'blue')


def r12_b(k):
    """Goods-in check: marked place with a pallet that waits for its check, sign on a post."""
    [k.box(a, b, 0, c, d, .003, 'yellow', 0) for a, b, c, d in ((-.96, -.96, .96, -.90), (-.96, .90, .96, .96), (-.96, -.90, -.90, .90), (.90, -.90, .96, .90))]; load(k, -.72, -.44, 0, 0); k.on('front', -.12, -.42, 0).box(-.18, .42, .0, .18, .66, .004, 'yellow', 0); k.on('front', -.12, -.42, 0).text('WAIT', 0, .54, .10, 'black', .005); k.cyl((.72, .74, 0), (.72, .74, .03), .16, 'dark'); k.cyl((.72, .74, .03), (.72, .74, 1.70), .022, 'grey'); k.box(.42, .72, 1.28, 1.0 - .02, .74, 1.72, 'yellow', .004); f = k.on('front', .70, .72, 0); f.text('TO', 0, 1.60, .10, 'black', .001); f.text('CHECK', 0, 1.42, .12, 'black', .001)


def r13_a(k):
    """Kitting: two shelf trolleys with sorted boxes and an order card each."""
    for n, x in enumerate((-.92, .08)):
        [k.box(a, b, .14, a + .03, b + .03, 1.62, 'bright', .003) for a in (x, x + .81) for b in (-.30, .56)]; [k.box(x, -.30, z, x + .84, .59, z + .025, 'light', .004) for z in (.16, .64, 1.12)]; [k.cyl((a - .015, b, .07), (a + .015, b, .07), .07, 'black', n=28) for a in (x + .06, x + .78) for b in (-.24, .53)]; [tote(k.shift(0, 0, z), x + .045 + .39 * j, -.24, .36, .76, .24, ('blue', 'go', 'yellow')[(i + j + n) % 3]) for i, z in enumerate((.185, .665, 1.145)) for j in range(2)]
        f = k.on('front', x + .42, -.31, 0); f.box(-.12, 1.42, 0, .12, 1.60, .004, 'white', 0); f.text('KIT %d' % (n + 4), 0, 1.53, .06, 'black', .0045); [f.box(-.09, 1.45 + .02 * i, .004, .07, 1.455 + .02 * i, .0045, 'grey', 0) for i in range(2)]; k.tube([(x, -.28, 1.0), (x - .05, -.28, 1.02), (x - .05, .56, 1.02), (x, .56, 1.0)], .012, 'bright', False)


def r13_b(k):
    """Kitting: table with four trays in the making, bins above, list on a screen, stool."""
    bench(k.shift(0, .46, 0), 1.90, .78, .90, 'blue', 'wood', .04); [k.box(x - .02, .82, .90, x + .02, .86, 1.72, 'blue', .003) for x in (-.90, .90)]; [k.box(-.90, .62, z, .90, .84, z + .015, 'light', .002) for z in (1.20, 1.50)]; [k.on('top', 0, 0, z).bin(-.89 + .222 * i, .60, .21, .20, .13, ('coolant', 'yellow', 'red', 'coolant')[(i + r) % 4], ('steel', 'brass', 'copper', 'bright')[(i + r) % 4], i + 9 * r) for r, z in enumerate((1.215, 1.515)) for i in range(8)]
    for j, m in enumerate(('blue', 'go', 'blue', 'orange')): x = -.86 + .40 * j; tote(k.shift(0, 0, .90), x, .16, .36, .34, .07, m); [k.cyl((x + .08 + .10 * i, .24 + .14 * t, .91), (x + .08 + .10 * i, .24 + .14 * t, .96), .030, ('bright', 'brass', 'dark')[(i + t) % 3], n=6 + 18 * (i % 2)) for i in range(3) for t in range(2) if (i + t * 3) < 7 - j]
    k.monitor(.80, .30, 1.12, .22, .30, 7); k.box(.785, .30, .90, .815, .33, .98, 'dark', .003); x, y = -.20, -.44; k.cyl((x, y, .58), (x, y, .64), .18, 'dark', n=48, bevel=.015); k.cyl((x, y, .06), (x, y, .58), .022, 'bright'); [k.tube([(x, y, .08), (x + .22 * math.cos(a), y + .22 * math.sin(a), .03)], .013, 'dark') for a in [math.tau * i / 5 for i in range(5)]]; tote(k, .30, -.72, .52, .38, .26, 'grey')


def r14_a(k):
    """Waste area: two open skips with offcuts and mixed waste, hazard stripe on the floor."""
    for n, (x, m, t) in enumerate(((-.94, 'blue', 'METAL'), (.06, 'green', 'MIXED'))):
        w, y, Y = .88, -.44, .84; s = k.on('right', x, 0, 0); out = [(y + .14, .10), (Y, .10), (Y, .86), (y, .86), (y, .44)]; [s.slab(out, a, a + .02, m, .003) for a in (0, w - .02)]; k.box(x, y + .13, .10, x + w, Y, .12, m, .003); k.box(x, Y - .02, .10, x + w, Y, .86, m, .003); k.box(x, y, .44, x + w, y + .02, .86, m, .003); k.on('front', x + w / 2, y + .13, .10, tilt=22).box(-w / 2, 0, -.02, w / 2, .37, 0, m, .003)
        [k.box(a, b, .83, c, d, .88, m, .008) for a, b, c, d in ((x - .02, y - .02, x + w + .02, y + .03), (x - .02, Y - .03, x + w + .02, Y + .02), (x - .02, y, x + .03, Y), (x + w - .03, y, x + w + .02, Y))]; f = k.on('front', x + w / 2, y, 0); f.box(-.30, .54, 0, .30, .74, .003, 'white', 0); f.text(t, 0, .64, .13, 'black', .0035); g = random.Random(n + 3); k.box(x + .03, y + .03, .60, x + w - .03, Y - .03, .62, 'dark', 0); [k.box(a, .0 + b, .02, a + .10, .10 + b, .10, 'dark', .004) for a in (x + .06, x + w - .16) for b in (-.20, .66)]
        for i in range(46):
            a, b, z, r = x + g.uniform(.14, w - .14), g.uniform(y + .15, Y - .15), g.uniform(.62, .78), g.uniform(0, 180); q = k.on('top', a, b, z, r, g.uniform(-28, 28)); l = g.uniform(.05, .13)
            if n == 0: (q.box(-l, -.02, 0, l, .02, g.uniform(.01, .04), g.choice(('steel', 'bright', 'cast')), .002) if i % 3 else q.cyl((-l, 0, 0), (l, 0, 0), .018, 'bright', n=20))
            else: q.box(-l, -l * .7, 0, l, l * .7, g.uniform(.01, .09), g.choice(('carton', 'white', 'film', 'carton', 'blue')), .003)
    [k.on('top', -.90 + .20 * i, -.80, 0).slab([(0, 0), (.10, 0), (.18, .16), (.08, .16)], 0, .003, 'yellow', 0) for i in range(9)]; k.box(-.96, -.82, 0, .96, -.80, .003, 'yellow', 0); k.box(-.96, -.64, 0, .96, -.62, .003, 'yellow', 0)


def r14_b(k):
    """Waste area: three wheeled bins and a mesh cage with flattened card."""
    for i, (m, t) in enumerate((('green', 'PAPER'), ('dark', 'WASTE'), ('orange', 'OILY'))):
        x = -.96 + .64 * i; s = k.on('right', x, 0, 0); s.slab([(.36, .10), (.84, .10), (.92, 1.0), (.26, 1.0)], .02, .56, m, .02); k.box(x, .22, 1.0, x + .58, .94, 1.05, m, .02); k.cyl((x + .02, .96, .96), (x + .56, .96, .96), .018, m); [k.cyl((a - .02, .80, .10), (a + .02, .80, .10), .10, 'black', n=36) for a in (x + .06, x + .52)]; f = k.on('front', x + .29, .305, .0, tilt=6); f.box(-.20, .56, 0, .20, .74, .003, 'white', 0); f.text(t, 0, .65, .085, 'black', .0035)
    ps = [(-.94, -.90), (.94, -.90), (.94, -.04), (-.94, -.04)]; [k.box(x - .02, y - .02, 0, x + .02, y + .02, .96, 'grey', .003) for x, y in ps]
    for y in (-.90, -.04): [k.cyl((-.94, y, z), (.94, y, z), .008, 'light', n=10) for z in (.06, .36, .66, .94)]; [k.cyl((-.94 + .094 * i, y, .06), (-.94 + .094 * i, y, .94), .0035, 'light', n=8, bevel=0) for i in range(21)]
    for x in (-.94, .94): [k.cyl((x, -.90, z), (x, -.04, z), .008, 'light', n=10) for z in (.06, .36, .66, .94)]; [k.cyl((x, -.90 + .086 * i, .06), (x, -.90 + .086 * i, .94), .0035, 'light', n=8, bevel=0) for i in range(11)]
    g = random.Random(7); [k.on('top', g.uniform(-.40, .40), -.47, .03 + .026 * i, g.uniform(-5, 5)).box(-.46, -.33, 0, .46, .33, .02, g.choice(('carton', 'card', 'carton')), .002) for i in range(22)]


def r15_a(k):
    """Static-safe place: blue mat bench, soldering station, fume arm, magnifier lamp, screen, wrist strap point, sign."""
    bench(k.shift(0, .46, 0), 1.90, .78, .88, 'grey', 'cream', .035); k.box(-.80, .12, .88, .56, .70, .884, 'strap', .003); [k.box(x - .02, .82, .88, x + .02, .86, 1.90, 'light', .003) for x in (-.90, .90)]; k.box(-.90, .56, 1.36, .90, .86, 1.38, 'light', .003); k.lamp(-.70, .70, .44, 1.84, .84); k.box(-.72, .46, .884, -.50, .66, 1.0, 'blue', .008); f = k.on('front', -.61, .46, 0); f.text('350', 0, .95, .05, 'go', .001); f.button(.07, .915, 'white', .010); k.spin([(.03, 0), (.05, .06), (.045, .06), (.02, 0), (.03, 0)], (-.40, .52, .884), (0, 0, 1), 'dark'); k.tube([(-.50, .50, .92), (-.42, .34, .90), (-.40, .50, 1.0)], .006, 'black'); k.cyl((-.40, .52, .94), (-.34, .40, 1.06), .012, 'blue')
    k.box(-.20, .24, .884, .16, .48, .888, 'board', .001); g = random.Random(2); [k.box(x, y, .888, x + g.uniform(.02, .05), y + g.uniform(.015, .04), .888 + g.uniform(.006, .02), g.choice(('black', 'black', 'dark', 'bright')), .001) for x, y in [(-.19 + .05 * i, .26 + .052 * j) for i in range(6) for j in range(4)]]; k.tube([(.34, .80, .90), (.34, .74, 1.24), (.20, .52, 1.30), (.10, .42, 1.18)], .022, 'light'); k.spin([(.02, 0), (.08, .08), (.075, .08), (.015, 0), (.02, 0)], (.10, .42, 1.18), (-.2, -.2, -1), 'dark'); k.monitor(.66, .56, 1.14, .38, .26); k.box(.64, .56, .88, .68, .59, 1.02, 'dark', .003)
    [k.on('top', 0, 0, 1.38).bin(-.86 + .16 * i, .58, .15, .22, .11, 'dark', ('copper', 'bright')[i % 2], i) for i in range(6)]; k.box(.24, .60, 1.38, .84, .62, 1.66, 'yellow', .003); s = k.on('front', .54, .60, 0); s.text('ESD AREA', 0, 1.55, .09, 'black', .001); s.warn(-.0, 1.44, .05, '!'); chair(k, -.14, -.36, 176, 'blue', True); k.box(-.66, -.82, 0, .52, -.02, .003, 'strap', .001)


def r15_b(k):
    """Static-safe place: rack with black boxes, entry tester with a gate line, clean mat."""
    [k.box(x - .015, y, .0, x + .015, y + .03, 1.90, 'bright', .003) for x in (-.92, .72) for y in (.36, .90)]; [k.box(-.92, .36, z, .72, .93, z + .02, 'bright', .003) for z in (.12, .58, 1.04, 1.50)]; [(tote(k.shift(0, 0, z + .02), -.88 + .535 * j, .40, .49, .48, .26, 'dark'), k.on('front', -.88 + .535 * j + .245, .386, z + .20).box(-.05, -.03, 0, .05, .03, .002, 'yellow', 0)) for z in (.12, .58, 1.04, 1.50) for j in range(3)]
    k.cyl((.60, -.22, 0), (.60, -.22, .02), .17, 'dark', n=48); k.cyl((.60, -.22, .02), (.60, -.22, 1.10), .028, 'light'); k.box(.46, -.28, 1.10, .74, -.18, 1.48, 'cream', .014); f = k.on('front', .60, -.28, 0); f.box(-.09, 1.34, 0, .09, 1.44, .002, 'screen', 0); f.text('PASS', 0, 1.39, .05, 'go', .0025); f.cyl((-.05, 1.24, 0), (-.05, 1.24, .008), .024, 'go', n=28); f.cyl((.05, 1.24, 0), (.05, 1.24, .008), .024, 'red', n=28); f.cyl((0, 1.15, 0), (0, 1.15, .012), .03, 'steel', n=32); k.box(.40, -.80, 0, .80, -.42, .02, 'steel', .004); [k.box(a, -.76, .02, a + .15, -.46, .024, 'dark', .001) for a in (.43, .62)]; k.box(-.86, -.84, 0, .30, -.16, .004, 'strap', .001); [k.box(-.92, y, 0, .92, y + .04, .003, 'yellow', 0) for y in (-.93, .02)]


ROOMS = {name: f for name, f in globals().items() if name[0] == 'r' and name[1:3].isdigit() and name[3:] in ('_a', '_b')}


MODELS = {name: f for name, f in globals().items() if name.rstrip('0123456789') in ('m', 's', 'p', 'h', 'y', 'stack', 'work', 'litter', 'van') and name[-1].isdigit()} | VEHICLES | ROOMS
WORK = {'m' + name[1:]: f for name, f in globals().items() if name[0] == 'w' and name[1:].isdigit()}   # what moves: f(kit, step 0 to 3, None at rest)
STEPS = {'m40': 3}
