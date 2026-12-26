"""Path trace the project's own 3D models from the angle the game is played from, for the realistic floor.

Each machine gets a picture for each way it can stand (a: length along the view's x, b: along y) and for each condition
(0 clean, 1 used, 2 service overdue, 3 neglected). The game only shows the pictures, so a slow computer or a browser can too.
Same projection as render_sprites.py: 31 px per metre of its 2x sheet along a floor axis; SHARP sets how much finer these are.

usage: blender -b --factory-startup -P render_real.py -- OUT_DIR HDRI IDS LEVELS [SAMPLES]
   IDS: m10,m24 or "machines"; LEVELS: 0123
Vehicles and dock doors have four sides (REAL_SIDES=abcd: they head right-down, right-up, left-up, left-down) and their own middle as the anchor.
Writes OUT_DIR/<id>_<a|b><level>.webp and its size and anchor in OUT_DIR/pictures.json.
"""
import bpy, json, math, os, random, sys
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.dirname(os.path.dirname(HERE)); sys.path.insert(0, HERE)
from real_machines import GLOWS, Kit, MODELS, STEPS, STUFF, VEHICLES, WORK
SHARP = float(os.environ.get('REAL_SHARP', 4))          # picture pixels per pixel of the 2x sheet
K = 31.0 / math.cos(math.radians(45)) * SHARP      # picture pixels per metre seen head on
MARGIN = 0.6        # metres of room for the shadow
TILE = 2.0
rgb = lambda h: tuple((int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)) + (1,)


class Nodes:
    """Short names for the shader nodes used below."""
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.t = s.m.node_tree; s.t.nodes.clear()
        out = s.add('ShaderNodeOutputMaterial'); s.b = s.add('ShaderNodeBsdfPrincipled'); s.link(s.b.outputs[0], out.inputs[0])
        s.geometry = s.add('ShaderNodeNewGeometry'); s.pos = s.geometry.outputs['Position']

    def add(s, kind, **settings):
        n = s.t.nodes.new(kind)
        for k, v in settings.items(): setattr(n, k, v)
        return n

    def link(s, a, b): s.t.links.new(a, b)

    def put(s, value, socket):
        if hasattr(value, 'links'): s.link(value, socket)
        else: socket.default_value = value

    def noise(s, scale, detail, low, high, stretch=None):
        n = s.add('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail
        at = s.pos
        if stretch:
            m = s.add('ShaderNodeMapping'); m.inputs['Scale'].default_value = stretch; s.link(at, m.inputs[0]); at = m.outputs[0]
        s.link(at, n.inputs['Vector'])
        r = s.add('ShaderNodeMapRange'); r.inputs[1].default_value = low; r.inputs[2].default_value = high; s.link(n.outputs[0], r.inputs[0])
        return r.outputs[0]

    def math(s, op, a, b=0.0):
        n = s.add('ShaderNodeMath', operation=op); s.put(a, n.inputs[0]); s.put(b, n.inputs[1]); return n.outputs[0]

    def mix(s, amount, a, b):
        n = s.add('ShaderNodeMix', data_type='RGBA'); s.put(amount, n.inputs[0]); s.put(a, n.inputs[6]); s.put(b, n.inputs[7]); return n.outputs[2]

    def height(s, low, high):  # 1 at the floor, 0 from `high` up
        x = s.add('ShaderNodeSeparateXYZ'); s.link(s.pos, x.inputs[0]); r = s.add('ShaderNodeMapRange')
        r.inputs[1].default_value = low; r.inputs[2].default_value = high; r.inputs[3].default_value = 1; r.inputs[4].default_value = 0; s.link(x.outputs[2], r.inputs[0]); return r.outputs[0]


def aged(old, level):
    """One of the models' plain paints with rounded edges, chips, dust and grime, by condition."""
    p = next((x for x in old.node_tree.nodes if x.type == 'BSDF_PRINCIPLED'), None) if old and old.node_tree else None
    glows = p and p.inputs['Emission Strength'].default_value > 0 and max(p.inputs['Emission Color'].default_value[:3]) > 0.05
    if p is None or glows or p.inputs['Alpha'].default_value < 1: return old
    base = p.inputs['Roughness'].default_value; col = tuple(p.inputs['Base Color'].default_value); metal = p.inputs['Metallic'].default_value; n = Nodes('aged ' + old.name)
    bevel = n.add('ShaderNodeBevel', samples=4); bevel.inputs[0].default_value = 0.012
    d = n.add('ShaderNodeVectorMath', operation='DOT_PRODUCT'); n.link(bevel.outputs[0], d.inputs[0]); n.link(n.geometry.outputs['Normal'], d.inputs[1])
    edge = n.math('LESS_THAN', d.outputs['Value'], 0.97)
    ao = n.add('ShaderNodeAmbientOcclusion', samples=4); ao.inputs['Distance'].default_value = 0.16
    corner = n.math('SUBTRACT', 1.0, ao.outputs['AO'])
    chips = n.math('MULTIPLY', edge, n.noise(24, 10, (0.72, 0.56, 0.48, 0.42)[level], (0.78, 0.64, 0.56, 0.5)[level]))
    grime = n.math('MULTIPLY', corner, n.math('MULTIPLY', n.noise(7, 8, 0.25, 0.7), (0.35, 0.8, 1.2, 1.6)[level]))
    smear = n.math('MULTIPLY', n.noise(9, 14, 0.5, 0.8), (0.05, 0.16, 0.28, 0.4)[level])
    c = n.mix(smear, col, tuple(x * 0.45 + 0.012 for x in col[:3]) + (1,)); c = n.mix(n.math('MINIMUM', grime, 1.0), c, rgb('2a2119')); c = n.mix(chips, c, rgb('8e8b85'))
    up = n.add('ShaderNodeSeparateXYZ'); n.link(n.geometry.outputs['Normal'], up.inputs[0])
    dust = n.math('MULTIPLY', n.math('MULTIPLY', n.math('MAXIMUM', up.outputs[2], 0.0), n.noise(13, 12, 0.35, 0.75)), (0.04, 0.16, 0.34, 0.5)[level]); c = n.mix(dust, c, rgb('8a8275'))
    rough = n.math('ADD', n.math('ADD', n.math('MULTIPLY', n.noise(18, 12, 0.3, 0.75), 0.2), n.math('MULTIPLY', dust, 0.6)), base * 0.75 + (0.0, 0.06, 0.14, 0.2)[level]); shine = n.math('MAXIMUM', chips, metal * 0.95)
    if level >= 2:
        runs = n.math('MULTIPLY', n.noise(1.4, 11, 0.45, 0.78, (7, 7, 0.7)), (0, 0, 0.45, 0.62)[level]); c = n.mix(runs, c, rgb('2b251c'))  # dirty oil that ran down
        splash = n.math('MULTIPLY', n.height(0.0, 0.7), n.noise(5, 10, 0.35, 0.7)); c = n.mix(n.math('MULTIPLY', splash, (0, 0, 0.5, 0.75)[level]), c, rgb('3a332a'))
        near = n.math('MAXIMUM', n.math('MULTIPLY', corner, 1.6), n.math('MULTIPLY', edge, 0.8))  # rust starts at corners and edges, then spreads
        spread = n.noise(5.5, 14, (0, 0, 0.60, 0.50)[level], (0, 0, 0.66, 0.60)[level])
        rust = n.math('MINIMUM', n.math('MULTIPLY', spread, n.math('ADD', near, (0, 0, 0.05, 0.38)[level])), 0.92)
        c = n.mix(rust, c, n.mix(n.noise(34, 8, 0.35, 0.65), rgb('33231a'), rgb('5f4331'))); rough = n.math('MAXIMUM', rough, n.math('MULTIPLY', rust, 0.9)); shine = n.math('MULTIPLY', shine, n.math('SUBTRACT', 1.0, rust))
    n.link(c, n.b.inputs['Base Color']); n.link(shine, n.b.inputs['Metallic']); n.link(rough, n.b.inputs['Roughness'])
    h = n.add('ShaderNodeBump'); h.inputs['Strength'].default_value = 0.05; h.inputs['Distance'].default_value = 0.002; n.link(n.noise(160, 3, 0.2, 0.8), h.inputs['Height']); n.link(bevel.outputs[0], h.inputs['Normal'])
    n.link(h.outputs[0], n.b.inputs['Normal']); return n.m


def oil(level, x0, y0, x1, y1):
    """What leaked and was not wiped up: a soft-edged film under and before the machine."""
    n = Nodes('oil'); n.b.inputs['Base Color'].default_value = rgb('19140e'); n.b.inputs['Roughness'].default_value = 0.12
    c = n.add('ShaderNodeTexCoord'); g = n.add('ShaderNodeTexGradient', gradient_type='QUADRATIC_SPHERE'); m = n.add('ShaderNodeMapping'); m.inputs['Location'].default_value = (-1, -1, 0); m.inputs['Scale'].default_value = (2, 2, 1)
    n.link(c.outputs['UV'], m.inputs[0]); n.link(m.outputs[0], g.inputs[0])
    cover = n.math('MULTIPLY', n.math('SMOOTH_MAX', n.math('SUBTRACT', n.math('ADD', g.outputs['Fac'], n.math('MULTIPLY', n.noise(3.2, 9, 0.3, 0.7), 0.55)), 0.62), 0.0), 2.2)
    n.link(n.math('MINIMUM', cover, (0, 0, 0.5, 0.78)[level]), n.b.inputs['Alpha'])
    me = bpy.data.meshes.new('oil'); me.from_pydata([(x0, y0, .001), (x1, y0, .001), (x1, y1, .001), (x0, y1, .001)], [], [(0, 1, 2, 3)]); me.materials.append(n.m)
    uv = me.uv_layers.new()
    for k, at in enumerate(((0, 0), (1, 0), (1, 1), (0, 1))): uv.data[k].uv = at
    o = bpy.data.objects.new('oil', me); bpy.context.scene.collection.objects.link(o)


def scene(hdri, samples):
    bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
    w = bpy.data.worlds.new('w'); sc.world = w; w.use_nodes = True; e = w.node_tree.nodes.new('ShaderNodeTexEnvironment'); e.image = bpy.data.images.load(hdri)
    b = w.node_tree.nodes['Background']; w.node_tree.links.new(e.outputs[0], b.inputs[0]); b.inputs[1].default_value = 0.6
    s = bpy.data.lights.new('sun', 'SUN'); s.energy = 3.6; s.angle = 0.12; s.color = (1, 0.93, 0.83); o = bpy.data.objects.new('sun', s); o.rotation_euler = (math.radians(26), 0, math.radians(20)); sc.collection.objects.link(o)
    bpy.ops.mesh.primitive_plane_add(size=80); bpy.context.object.is_shadow_catcher = True
    c = bpy.data.cameras.new('c'); c.type = 'ORTHO'; c.clip_end = 300; o = bpy.data.objects.new('c', c); o.rotation_euler = (math.radians(60), 0, math.radians(45)); sc.collection.objects.link(o); sc.camera = o
    r = sc.render; r.engine = 'CYCLES'; r.film_transparent = True; r.image_settings.file_format = 'PNG'; r.image_settings.color_mode = 'RGBA'
    y = sc.cycles; y.samples = samples; y.use_adaptive_sampling = True; y.use_denoising = True; y.max_bounces = 5
    r.threads_mode = 'FIXED'; r.threads = int(os.environ.get('REAL_THREADS', max(1, (os.cpu_count() or 4) - 2)))
    v = sc.view_settings; v.view_transform = 'AgX'; v.look = 'AgX - High Contrast'; v.exposure = 0.35
    return sc


def note(out, name, record):
    """The game reads each picture's size and anchor from pictures.json."""
    path = os.path.join(out, 'pictures.json'); known = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    known[name] = record
    with open(path, 'w', encoding='utf-8', newline='\n') as f: json.dump(known, f, indent=0, sort_keys=True); f.write('\n')
    print('REAL', name, record, flush=True)


def finish(sc, w, h, path, fade=True):
    """Render, then let the shadow fade out before the edge of the picture and drop the haze the catcher leaves."""
    sc.render.resolution_x, sc.render.resolution_y = w, h; sc.render.filepath = path + '.png'; bpy.ops.render.render(write_still=True)
    i = bpy.data.images.load(path + '.png'); a = np.empty(w * h * 4, np.float32); i.pixels.foreach_get(a); a = a.reshape(h, w, 4); alpha = a[:, :, 3]
    x, y = np.minimum(np.arange(w), np.arange(w)[::-1]), np.minimum(np.arange(h), np.arange(h)[::-1])
    edge = np.clip(np.minimum(x[None, :], y[:, None]) / (0.3 * K), 0, 1) if fade else 1.0; soft = np.clip((alpha - 0.1) / 0.9, 0, 1) * edge
    a[:, :, 3] = np.where(alpha > 0.93, alpha, soft); i.pixels.foreach_set(a.ravel()); i.file_format = 'WEBP'; i.filepath_raw = path + '.webp'; i.save(quality=88); os.remove(path + '.png')


def shoot(sc, sid, footprint, side, level, out):
    along, deep = (footprint if side == 'a' else footprint[::-1])
    paints = {}; made = sid in MODELS
    if made:
        def stuff(name):
            if name not in paints:
                n = Nodes(name); c, metal, rough = STUFF[name]; n.b.inputs['Base Color'].default_value = rgb(c); n.b.inputs['Metallic'].default_value = metal; n.b.inputs['Roughness'].default_value = rough
                if name in GLOWS: n.b.inputs['Emission Color'].default_value = rgb(GLOWS[name][0]); n.b.inputs['Emission Strength'].default_value = GLOWS[name][1]
                paints[name] = aged(n.m, level)
            return paints[name]
        kit = Kit(stuff); MODELS[sid](kit); steps = []
        if sid in WORK:   # the moving parts at rest, then at each step of the work
            for t in [None, *range(STEPS.get(sid, 4))]: moving = Kit(stuff); WORK[sid](moving, t); steps.append(moving.made)
        new = kit.made + [o for made in steps for o in made]
    else: steps = []; bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, 'Art/Foundry/models', sid + '.glb')); new = list(bpy.context.selected_objects)
    top = bpy.data.objects.new('at', None); sc.collection.objects.link(top)
    for o in new:
        if o.animation_data: o.animation_data_clear()
        if o.parent is None: o.parent = top
        for slot in o.material_slots:
            if slot.material and not made:
                key = slot.material.name
                if key not in paints: paints[key] = aged(slot.material, level)
                slot.material = paints[key]
    free = sid in VEHICLES; top.rotation_euler.z = 'abcd'.index(side) * math.pi / 2; bpy.context.view_layer.update()
    still = [o for o in new if not any(o in made for made in steps[1:])]; pts = [o.matrix_world @ Vector(c) for o in still if made or o.type == 'MESH' for c in o.bound_box]
    low, high = (Vector([f(p[i] for p in pts) for i in range(3)]) for f in (min, max))
    fit = 1.0 if free else min(1.0, along * TILE / (high.x - low.x), deep * TILE / (high.y - low.y)); top.scale = (fit,) * 3   # as the 3D floor does
    mid = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, 0)) if free else Vector((along * TILE / 2, -deep * TILE / 2, 0)); top.location = Vector() if free else mid - Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z)) * fit
    bpy.context.view_layer.update(); half = (high - low) * fit / 2; tall = high.z if free else half.z * 2
    if free and sid[4:].split('_')[0] in ('carriage', 'over', 'front', 'floor', 'panel'): next(o for o in sc.objects if o.is_shadow_catcher).hide_render = True   # layers of a vehicle whose body has the shadow
    if level >= 2:
        w = min(half.x, 1.0); r = 0.55 if level == 2 else 0.95
        if side == 'a': oil(level, mid.x - w * r - .3, max(mid.y - half.y - r * .8, -deep * TILE), mid.x + w * r, mid.y - half.y + r)
        else: oil(level, mid.x + half.x - r, mid.y - w * r - .3, min(mid.x + half.x + r * .8, along * TILE), mid.y + w * r)
    s2, sin, cos = math.sqrt(0.5), 0.5, math.sqrt(0.75)
    flat = lambda p: ((p[0] + p[1]) * s2 * K, -((p[1] - p[0]) * s2 * sin + p[2] * cos) * K)   # picture pixels right and down of the origin
    box = [(mid.x + i * (half.x + MARGIN), mid.y + j * (half.y + MARGIN), z) for i in (-1, 1) for j in (-1, 1) for z in (0, tall)]
    xs, ys = zip(*map(flat, box)); x0, y0 = math.floor(min(xs)), math.floor(min(ys)); w, h = math.ceil(max(xs)) - x0, math.ceil(max(ys)) - y0
    c = sc.camera; c.data.ortho_scale = max(w, h) / K; right, up, back = (c.matrix_world.to_3x3() @ Vector(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1)))
    c.location = right * (x0 + w / 2) / K - up * (y0 + h / 2) / K + back * 100
    name = '%s_%s%d' % (sid, side, level); record = {'w': round(w / SHARP, 1), 'h': round(h / SHARP, 1), 'ax': round(-x0 / SHARP, 1), 'ay': round(-y0 / SHARP, 1)}

    def only(n):
        for i, objects in enumerate(steps):
            for o in objects: o.hide_render = i != n
    only(0); finish(sc, w, h, os.path.join(out, name))
    if steps:   # only the part of the picture where something moves, one step beside the other
        spots = [flat(o.matrix_world @ Vector(c)) for made in steps for o in made for c in o.bound_box]; gap = .06 * K; xs, ys = zip(*spots)
        a, b = max(0, int(min(xs) - gap) - x0), max(0, int(min(ys) - gap) - y0); c, d = min(w, int(max(xs) + gap) - x0), min(h, int(max(ys) + gap) - y0); strip = np.zeros((d - b, (c - a) * (len(steps) - 1), 4), np.float32)
        q = sc.render; q.use_border = True; q.use_crop_to_border = False; q.border_min_x, q.border_max_x, q.border_min_y, q.border_max_y = a / w, c / w, 1 - d / h, 1 - b / h
        for n in range(1, len(steps)):
            only(n); finish(sc, w, h, os.path.join(out, '_step')); i = bpy.data.images.load(os.path.join(out, '_step.webp'), check_existing=False); px = np.empty(w * h * 4, np.float32); i.pixels.foreach_get(px)
            strip[:, (n - 1) * (c - a):n * (c - a)] = px.reshape(h, w, 4)[h - d:h - b, a:c]; bpy.data.images.remove(i)
        i = bpy.data.images.new('strip', strip.shape[1], strip.shape[0], alpha=True); i.pixels.foreach_set(strip.ravel()); i.file_format = 'WEBP'; i.filepath_raw = os.path.join(out, name + '_work.webp'); i.save(quality=88); os.remove(os.path.join(out, '_step.webp'))
        record['work'] = [round(v / SHARP, 2) for v in (a, b, c - a, d - b)] + [len(steps) - 1]
    note(out, name, record)


def main():
    out, hdri, ids, levels, *rest = sys.argv[sys.argv.index('--') + 1:]
    sheet = {**json.load(open(os.path.join(ROOT, 'Art/Floor/sprites.json'), encoding='utf-8'))['sprites'], **json.load(open(os.path.join(ROOT, 'Art/Machines/sprites.json'), encoding='utf-8'))['machines']}; os.makedirs(out, exist_ok=True)
    for sid in (sorted(k for k in sheet if k[0] == 'm') if ids == 'machines' else ids.split(',')):
        for side in os.environ.get('REAL_SIDES', 'ab'):
            for level in map(int, levels):
                random.seed(sid); shoot(scene(hdri, int(rest[0]) if rest else 48), sid, sheet.get(sid, {}).get('footprint', [1, 1]), side, level, out)


main()
