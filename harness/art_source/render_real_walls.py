"""Path trace the walls of the realistic floor (see render_real.py): one stretch of 8 m that repeats, for each wall and side.

The picture is one period wide on screen, so the game lays it side by side, each a period further along the wall.
usage: blender -b --factory-startup -P render_real_walls.py -- OUT_DIR HDRI [SAMPLES] [NAMES]
Writes OUT_DIR/wall_<name>_<x|y>.webp and its size and foot line in OUT_DIR/pictures.json.
"""
import json, math, os, random, sys
sys.argv, argv = ['x', '--', '', '', 'none', ''], sys.argv[sys.argv.index('--') + 1:]
here = os.path.dirname(os.path.abspath(__file__)); source = open(os.path.join(here, 'render_real.py'), encoding='utf-8').read()
exec(compile(source[:source.index('def main()')].replace('__file__', repr(os.path.join(here, 'render_real.py'))), 'render_real.py', 'exec'))
PERIOD = 8.0


def block(hexa, soil):
    n = Nodes('block'); j = n.add('ShaderNodeTexBrick'); u = n.add('ShaderNodeTexCoord'); n.link(u.outputs['UV'], j.inputs[0])
    for name, value in (('Scale', 1), ('Brick Width', .4), ('Row Height', .2), ('Mortar Size', .005), ('Mortar Smooth', .5)): j.inputs[name].default_value = value
    c = rgb(hexa); j.inputs['Color1'].default_value = c; j.inputs['Color2'].default_value = tuple(x * .88 for x in c[:3]) + (1,); j.inputs['Mortar'].default_value = tuple(x * .55 for x in c[:3]) + (1,)
    dirt = n.math('MULTIPLY', n.height(0, .7), n.math('MULTIPLY', n.noise(3, 10, .3, .65), soil)); n.link(n.mix(dirt, n.mix(n.math('MULTIPLY', n.noise(2.2, 10, .5, .75), .25), j.outputs[0], rgb('6b6a62')), rgb('38322a')), n.b.inputs['Base Color'])
    n.b.inputs['Roughness'].default_value = .7; b = n.add('ShaderNodeBump'); b.inputs['Strength'].default_value = .6; b.inputs['Distance'].default_value = .008
    n.link(n.math('SUBTRACT', n.math('MULTIPLY', n.noise(70, 6, .2, .8), .25), j.outputs['Fac']), b.inputs['Height']); n.link(b.outputs[0], n.b.inputs['Normal']); return n.m


def sheet(hexa):
    n = Nodes('sheet'); c = n.mix(n.math('MULTIPLY', n.noise(1.2, 9, .5, .8, (5, 5, .35)), .4), rgb(hexa), rgb('6a6457')); n.link(c, n.b.inputs['Base Color'])
    n.b.inputs['Metallic'].default_value = .25; n.b.inputs['Roughness'].default_value = .45; return n.m


def plain(hexa, rough=.45, metal=0.0, glow=0.0):
    n = Nodes('plain ' + hexa); n.b.inputs['Base Color'].default_value = rgb(hexa); n.b.inputs['Roughness'].default_value = rough; n.b.inputs['Metallic'].default_value = metal
    if glow: n.b.inputs['Emission Color'].default_value = rgb(hexa); n.b.inputs['Emission Strength'].default_value = glow
    return n.m


def fittings(kit, name, at):
    """What hangs on a stretch of wall. `at` turns metres along the wall into the kit's x; everything stays inside the stretch."""
    f = lambda a, z=0: kit.on('front', at(a), 0, z)
    if name == 'back':     # fire point beside the window, and a clock
        q = f(1.2); q.box(-.14, 1.75, 0, .14, 2.03, .006, 'red', .002); q.text('FIRE', 0, 1.92, .07, 'white', .007); q.box(-.05, .95, 0, .05, 1.0, .06, 'dark', .004); q.on('top', 0, 0, .10).cyl((0, .45, 0), (0, .95, 0), .075, 'red', bevel=.02); q.on('top', 0, 0, .10).cyl((0, .95, 0), (0, 1.03, 0), .022, 'black'); q.tube([(0, 1.02, .10), (.11, .96, .12), (.10, .66, .13)], .012, 'rubber'); q.box(-.045, .62, .172, .045, .80, .176, 'white', 0)
        q = f(6.9); q.cyl((0, 2.55, 0), (0, 2.55, .05), .19, 'dark', n=64); q.cyl((0, 2.55, .05), (0, 2.55, .052), .172, 'white', bevel=0, n=64); [q.box(-.004 + .15 * math.sin(math.tau * i / 12), 2.546 + .15 * math.cos(math.tau * i / 12), .052, .004 + .15 * math.sin(math.tau * i / 12), 2.554 + .15 * math.cos(math.tau * i / 12), .054, 'black', 0) for i in range(12)]
    if name == 'back2':    # switchgear with its conduits, and a compressed air drop
        for i, (w, h) in enumerate(((.62, 1.25), (.62, 1.25), (.42, .85))):
            q = f(.85 + .72 * i + (.0 if i < 2 else -.08), .75 if i < 2 else 1.15); q.box(-w / 2, 0, 0, w / 2, h, .22, 'light', .010); d = q.on('top', 0, 0, .22); d.door(-w / 2 + .03, .04, w / 2 - .03, h - .04, 'light'); d.warn(0, h * .74, .10, '!'); d.plate(-.11, h * .50, .16, .09, 'DB %d' % (i + 1)); [q.tube([(x, h, .10), (x, 3.32 - (.75 if i < 2 else 1.15), .10)], .016, 'steel', False) for x in (-.12, 0, .12)]
        q = f(6.6); q.tube([(0, 3.3, .12), (0, 1.35, .12)], .022, 'coolant', False); q.cyl((0, 1.15, .12), (0, 1.35, .12), .045, 'shine'); q.cyl((0, 1.37, .12), (0, 1.47, .12), .05, 'dark'); q.on('top', 0, 1.42, .17).dial(0, 0, .035); q.tube([(.02, 1.25, .14), (.25, .9, .2), (.42, 1.2, .16), (.60, .85, .2), (.75, 1.28, .10)], .011, 'yellow'); q.box(.70, 1.27, 0, .80, 1.33, .12, 'steel', .006)
    if name == 'back3':    # notice boards and a tool shadow board
        q = f(1.5, 1.35); q.box(-.95, 0, 0, .95, 1.05, .025, 'light', .006); q.box(-.91, .04, .024, .91, 1.01, .027, 'blue', 0); g = random.Random(8)
        for i in range(6):
            for j in range(2): x, y = -.86 + .30 * i, .09 + .47 * j; q.box(x, y, .027, x + .22, y + .32, .029, 'white', 0); q.box(x + .02, y + .26, .029, x + .20, y + .29, .030, g.choice(('red', 'leaf', 'dark', 'orange')), 0); [q.box(x + .02 + .035 * n, y + .04, .029, x + .045 + .035 * n, y + .06 + g.uniform(.02, .16), .030, g.choice(('leaf', 'coolant', 'yellow')), 0) for n in range(5)]
        q = f(6.75, 1.2); q.box(-.85, 0, 0, .85, 1.25, .03, 'yellow', .006); t = q.on('top', 0, 0, .03); [t.spanner(-.75 + .085 * i, 1.12, .36 - .025 * i) for i in range(8)]; [t.driver(.05 + .08 * i, 1.12, .30 - .02 * i, ('red', 'blue', 'dark')[i % 3]) for i in range(6)]; t.cyl((.66, .70, .03), (.66, 1.12, .03), .016, 'wood'); t.box(.58, 1.08, .01, .74, 1.15, .06, 'steel', .01); t.box(-.75, .12, 0, .75, .16, .12, 'steel', .003); [t.cyl((-.6 + .2 * i, .16, .06), (-.6 + .2 * i, .34, .06), .045, ('red', 'light', 'blue', 'yellow')[i % 4], bevel=.006) for i in range(7)]
    if name == 'back4':    # eyewash, first aid, sign and a hose reel
        q = f(1.1); q.box(-.16, 1.9, 0, .16, 2.22, .006, 'leaf', .002); q.box(-.10, 2.03, .006, .10, 2.09, .008, 'white', 0); q.box(-.03, 1.96, .006, .03, 2.16, .008, 'white', 0); q.box(-.17, 1.35, 0, .17, 1.72, .12, 'leaf', .012); q.box(-.09, 1.51, .12, .09, 1.56, .122, 'white', 0); q.box(-.025, 1.445, .12, .025, 1.625, .122, 'white', 0)
        q.on('top', 0, 0, .22).spin([(0, 0), (.13, .03), (.17, .09), (.16, .09), (.12, .045), (0, .02)], (0, .86, 0), (0, 1, 0), 'steel'); q.box(-.03, .5, 0, .03, .9, .08, 'leaf', .006)
        q = f(6.7, 1.75); q.cyl((0, 0, .05), (0, 0, .08), .30, 'red', n=64); [q.spin([(.19 + .032 * i, -.015), (.205 + .032 * i, 0), (.19 + .032 * i, .015), (.175 + .032 * i, 0), (.19 + .032 * i, -.015)], (0, 0, .11), (0, 0, 1), 'rubber', 56) for i in range(3)]; q.cyl((0, 0, .14), (0, 0, .17), .30, 'red', n=64); q.cyl((0, 0, 0), (0, 0, .2), .05, 'steel'); q.tube([(.24, -.1, .11), (.25, -.5, .12), (.18, -.75, .14)], .016, 'rubber')


def wall(name, axis):
    """`along` runs with the wall, `into` is towards the viewer: the room for a back wall, the yard for a near one."""
    place = (lambda a, i, z: (a, -i, z)) if axis == 'x' else (lambda a, i, z: (i, -a, z))
    link = bpy.context.scene.collection.objects.link

    def mesh(verts, faces, mat, uv=None):
        m = bpy.data.meshes.new('m'); m.from_pydata([place(*v) for v in verts], [], faces); m.materials.append(mat)
        if uv:
            l = m.uv_layers.new()
            for p in m.polygons:
                for k in p.loop_indices: l.data[k].uv = uv(verts[m.loops[k].vertex_index])
        m.update(); o = bpy.data.objects.new('o', m); link(o); return o

    def box(a, b, mat, bevel=0.0, uv=None):
        (x, y, z), (X, Y, Z) = a, b
        o = mesh([(x,y,z),(X,y,z),(X,Y,z),(x,Y,z),(x,y,Z),(X,y,Z),(X,Y,Z),(x,Y,Z)], [(3,2,1,0),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)], mat, uv)
        if bevel: q = o.modifiers.new('b', 'BEVEL'); q.width = bevel; q.segments = 2
    look, name = name, name.rstrip('234')
    long, brick = 3 * PERIOD, lambda v: (v[0], v[2])
    if name in ('room', 'roomstub'):
        top = 2.6 if name == 'room' else .55; paint = Nodes('paint'); paint.b.inputs['Roughness'].default_value = .6
        paint.link(paint.mix(paint.math('MULTIPLY', paint.height(0, .5), paint.noise(4, 9, .35, .7)), rgb('dfe0da'), rgb('9c978b')), paint.b.inputs['Base Color'])
        box((0, -.12, 0), (long, 0, top), paint.m); box((0, 0, 0), (long, .015, .12), plain('59605f'), .003); box((0, -.13, top), (long, .01, top + .03), plain('7d8886', .4, .6), .004); return top + .05
    base, green = block('a9aca4', .8), aged(plain('355652'), 1); cap = plain('d9d8d0', .5)
    if name == 'stub': box((0, -.2, 0), (long, 0, .6), base, 0, brick); box((0, -.22, .6), (long, .02, .65), cap, .006); return .7
    H = 3.7; box((0, -.2, 0), (long, 0, 1.1), base, 0, brick); box((0, -.22, 1.1), (long, .06, 1.15), cap, .006); clad = sheet('b7c2bd' if name == 'back' else '7f9aa3')
    glass, bar = plain('dcebfa', .2, 0, .85) if name == 'back' else plain('24343c', .08, .3), plain('e6e5dd', .4); wins = [] if look == 'back3' else [(p * PERIOD + 2.6, p * PERIOD + 5.4) for p in range(3)]; low, high = 1.6, 3.1
    profile = [(0, 0), (.09, 0), (.12, .045), (.17, .045)]; pitch = .2       # whole pitches in a period, so the pattern repeats

    def strip(a, c, z0, z1):  # corrugated sheet; it starts and ends on a pitch line, so no gap shows beside a window
        pts = [(a + k * pitch + p, o) for k in range(round((c - a) / pitch)) for p, o in profile] + [(c, 0)]; k = len(pts)
        mesh([(p, -.1 + o, z) for z in (z0, z1) for p, o in pts], [(i, i + 1, k + i + 1, k + i) for i in range(k - 1)], clad)
    snap = lambda v: round(v / pitch) * pitch; strip(0, long, 1.15, low); strip(0, long, high, H); at = 0
    for a, c in wins + [(long, long)]: strip(at, snap(a), low, high); at = snap(c)
    box((0, -.2, 1.1), (long, -.12, H), green)
    for a, c in wins:
        a, c = snap(a), snap(c); box((a, -.115, low), (c, -.11, high), glass)
        for x in (a, (a + c) / 2, c): box((x - .035, -.11, low), (x + .035, 0, high), bar, .006)
        for z in (low, (low + high) / 2, high): box((a, -.11, z - .03), (c, -.01, z + .03), bar, .006)
        box((a - .1, -.11, low - .07), (c + .1, .08, low - .03), bar, .008)
    for x in range(0, int(long), 4):
        x += 2.0
        if name == 'back': box((x - .09, 0, 0), (x + .09, .014, H), green, .003); box((x - .006, 0, 0), (x + .006, .18, H), green); box((x - .09, .166, 0), (x + .09, .18, H), green, .003); box((x - .15, 0, 0), (x + .15, .24, .02), green, .004)
    if name == 'back':
        for z, r in ((3.35, .035), (3.46, .02)): box((0, .05, z - r), (long, .05 + 2 * r, z + r), plain('8b9091', .35, .8), r * .9)
    box((0, -.24, H), (long, .1, H + .07), green, .01)
    if name == 'back':
        paints = {}

        def stuff(n):
            if n not in paints: q = Nodes(n); c, metal, rough = STUFF[n]; q.b.inputs['Base Color'].default_value = rgb(c); q.b.inputs['Metallic'].default_value = metal; q.b.inputs['Roughness'].default_value = rough; paints[n] = aged(q.m, 1)
            return paints[n]
        for p in range(3):   # a kit's front looks to -y, which is the room side of the x wall; the y wall is the same turned by a quarter
            fittings(Kit(stuff, Matrix.Rotation(0 if axis == 'x' else math.pi / 2, 4, 'Z') @ Matrix.Translation((0, -.02, 0))), look, (lambda a, p=p: p * PERIOD + a) if axis == 'x' else (lambda a, p=p: -p * PERIOD - a))
    return H + .1


for axis in 'xy':
    for name in (argv[3].split(',') if len(argv) > 3 else ('back', 'back2', 'back3', 'back4', 'out', 'stub', 'room', 'roomstub')):
        sc = scene(argv[1], int(argv[2]) if len(argv) > 2 else 64); top = wall(name, axis)
        # One period on screen, from the start of the middle one. Room is left above for the wall and below for its shadow.
        flat = 31.0 * SHARP; w, h = round(PERIOD * flat), round(PERIOD * flat / 2 + top * K * math.cos(math.radians(30)) + 1.2 * flat)
        start = Vector((PERIOD, 0, 0) if axis == 'x' else (0, -PERIOD, 0)); above = top * K * math.cos(math.radians(30)) + .1 * flat
        c = sc.camera; c.data.ortho_scale = max(w, h) / K; bpy.context.view_layer.update(); right, up, back = (c.matrix_world.to_3x3() @ Vector(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
        c.location = start + right * ((w / 2 if axis == 'x' else -w / 2) / K) - up * ((h / 2 - above) / K) + back * 100
        path = os.path.join(argv[0], 'wall_%s_%s' % (name, axis)); finish(sc, w, h, path, False)
        note(argv[0], os.path.basename(path), {'w': w / SHARP, 'h': h / SHARP, 'above': round(above / SHARP, 1)})
