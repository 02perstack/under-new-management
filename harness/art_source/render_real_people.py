"""Path trace the crew of the realistic floor (see render_real.py) from MakeHuman bodies and clothes (CC0 output; Art/PROVENANCE.md).

A worker is drawn from layers, so the game keeps every look it can give one: the body in its department's clothes, the skin
again as a near-white layer that takes the worker's skin tone, the hair the same way, and what they wear on their head.
Needs the MPFB extension with its system assets in the Blender profile that BLENDER_USER_RESOURCES names.
usage: blender -b -P render_real_people.py -- OUT_DIR HDRI WHAT [SAMPLES] [FRAMES]
   WHAT: bodies such as fabrication_m,quality_f, or "bodies", or "heads"
Writes one sheet per layer (crew_<name>.webp) and where each frame is on it in OUT_DIR/pictures.json.
"""
import addon_utils, importlib, json, math, os, sys
sys.argv, argv = ['x', '--', '', '', 'none', ''], sys.argv[sys.argv.index('--') + 1:]
os.environ.setdefault('REAL_SHARP', '3')
here = os.path.dirname(os.path.abspath(__file__)); source = open(os.path.join(here, 'render_real.py'), encoding='utf-8').read()
exec(compile(source[:source.index('def main()')], 'render_real.py', 'exec'))
from mathutils import Matrix

SUIT, BIB, COAT = 'male_casualsuit01', 'male_worksuit01', 'male_elegantsuit01'
# clothes, shirt, trousers, gloves, extra; the colours are those of game/sim/crew_profile.gd
DRESS = {'fabrication': (SUIT, 'c9562b', '2f3b4c', '2b2e31', ''), 'welding': (SUIT, 'c9562b', '2f3b4c', '6e4a2c', 'apron'), 'assembly': (SUIT, '23877d', '3b4250', '', ''), 'esd': (COAT, '73c3b8', '2e333a', '', ''),
         'quality': (COAT, 'f3f4f1', '3b4250', '', ''), 'logistics': (SUIT, '4c525a', '2e333a', '2b2e31', 'vest'), 'maintenance': (BIB, '8b949c', '2c4770', '2b2e31', ''), 'office': (SUIT, '7e8f55', '3e3a35', '', '')}
HAIR = {'m': ('short01', 'short02', 'short03', 'short04', 'afro01'), 'f': ('bob01', 'bob02', 'braid01', 'long01', 'ponytail01')}
W, H, FOOT = round(1.36 * K), round(2.05 * K), round(.42 * K)   # one frame, and its floor line above the bottom edge
TURN = {'toward': 90, 'away': 180, 'front': 45}                     # which way they look; the game mirrors the other two


def tools():
    """The MakeHuman services; scene() clears the add-ons, so this comes after it."""
    global Human, DATA
    pack = next(m for m in (a.__name__ for a in addon_utils.modules()) if m.endswith('.mpfb')); addon_utils.enable(pack); part = lambda n: getattr(importlib.import_module(pack + '.services.' + n.lower()), n)
    Human = part('HumanService'); DATA = part('LocationService').get_user_data()


def points(o, every=False):
    """An object's points as they are now; `every` counts the hidden ones too and leaves out the smoothing."""
    held = [m for m in o.modifiers if m.type in ('MASK', 'SUBSURF') and m.show_viewport] if every else []
    for m in held: m.show_viewport = False
    e = o.evaluated_get(bpy.context.evaluated_depsgraph_get()); m = e.to_mesh(); v = np.empty(len(m.vertices) * 3, np.float32); m.vertices.foreach_get('co', v); e.to_mesh_clear(); w = np.array(o.matrix_world)
    for m in held: m.show_viewport = True
    return (v.reshape(-1, 3) @ w[:3, :3].T + w[:3, 3]).astype(np.float32)


def remember(o):
    """Keep where each point was before the pose, so paint by height stays on the cloth."""
    a = o.data.attributes.new('rest', 'FLOAT_VECTOR', 'POINT'); a.data.foreach_set('vector', points(o, True).ravel())


def rest(n):
    a = n.add('ShaderNodeAttribute', attribute_name='rest'); x = n.add('ShaderNodeSeparateXYZ'); n.link(a.outputs['Vector'], x.inputs[0]); return x.outputs


def cloth(o, shirt, trousers, waist, extra):
    """The garment's own weave and folds in the department's colours, with a vest or an apron painted on."""
    old = o.material_slots[0].material; pic = next(x.image for x in old.node_tree.nodes if x.type == 'TEX_IMAGE' and 'diffuse' in x.image.name.lower()); normal = next((x.image for x in old.node_tree.nodes if x.type == 'TEX_IMAGE' and 'normal' in x.image.name.lower()), None)
    a = np.empty(len(pic.pixels), np.float32); pic.pixels.foreach_get(a); a = a.reshape(-1, 4); a = a[a[:, 3] > .5][:, :3]; bright = float((a @ np.array([.2126, .7152, .0722], np.float32)).mean())
    n = Nodes('cloth ' + shirt); t = n.add('ShaderNodeTexImage'); t.image = pic; x, y, z = rest(n); grey = n.add('ShaderNodeRGBToBW'); n.link(t.outputs[0], grey.inputs[0])
    if o.name.lower().find('worksuit') >= 0:  # the bib is blue on the picture and the shirt white
        s = n.add('ShaderNodeSeparateColor', mode='HSV'); n.link(t.outputs[0], s.inputs[0]); low = n.math('GREATER_THAN', s.outputs[1], .25)
    else: low = n.math('LESS_THAN', z, waist)
    fold = n.math('MINIMUM', n.math('ADD', n.math('MULTIPLY', grey.outputs[0], .7 / max(bright, .02)), .35), 1.7); c = n.mix(low, rgb(shirt), rgb(trousers)); rough = .85
    if extra == 'vest':
        inside = n.math('MULTIPLY', n.math('GREATER_THAN', z, waist - .02), n.math('LESS_THAN', n.math('ABSOLUTE', x), .235)); c = n.mix(inside, c, rgb('c9e01c'))
        band = lambda at: n.math('LESS_THAN', n.math('ABSOLUTE', n.math('SUBTRACT', z, at)), .026); c = n.mix(n.math('MULTIPLY', inside, n.math('MAXIMUM', band(1.10), band(1.23))), c, rgb('d5d9da'))
    if extra == 'apron':
        inside = n.math('MULTIPLY', n.math('MULTIPLY', n.math('GREATER_THAN', z, .55), n.math('LESS_THAN', z, 1.36)), n.math('MULTIPLY', n.math('LESS_THAN', n.math('ABSOLUTE', x), .19), n.math('LESS_THAN', y, -.02))); c = n.mix(inside, c, rgb('7a4e2d'))
    m = n.add('ShaderNodeVectorMath', operation='SCALE'); n.link(c, m.inputs[0]); n.link(fold, m.inputs['Scale']); n.link(m.outputs[0], n.b.inputs['Base Color']); n.b.inputs['Roughness'].default_value = rough; n.b.inputs['Sheen Weight'].default_value = .15
    if normal: q = n.add('ShaderNodeTexImage'); normal.colorspace_settings.name = 'Non-Color'; q.image = normal; u = n.add('ShaderNodeNormalMap'); n.link(q.outputs[0], u.inputs['Color']); n.link(u.outputs[0], n.b.inputs['Normal'])
    o.material_slots[0].material = n.m


def skin(body, gloves, bare=False):
    """`bare` cuts the gloves out, for the layer that takes the skin tone."""
    pic = body['skin']; n = Nodes('skin'); t = n.add('ShaderNodeTexImage'); t.image = pic; c = t.outputs[0]; n.b.inputs['Roughness'].default_value = .5; n.b.inputs['Subsurface Weight'].default_value = .08; n.b.inputs['Subsurface Scale'].default_value = .02
    if gloves: x, y, z = rest(n); on = n.math('MULTIPLY', n.math('GREATER_THAN', n.math('ABSOLUTE', x), wrist), n.math('GREATER_THAN', z, .75)); c = n.mix(on, c, rgb(gloves))
    if gloves and bare: out = next(q for q in n.t.nodes if q.type == 'OUTPUT_MATERIAL'); cut = n.add('ShaderNodeMixShader'); n.link(on, cut.inputs[0]); n.link(n.b.outputs[0], cut.inputs[1]); n.link(n.add('ShaderNodeHoldout').outputs[0], cut.inputs[2]); n.link(cut.outputs[0], out.inputs[0])
    n.link(c, n.b.inputs['Base Color'])
    return n.m


def paint(o, material):
    for s in o.material_slots: s.material = material


def person(sex, dress):
    """A dressed worker without hair, in the rest pose; returns the rig, the body and everything else they wear."""
    global wrist
    m = {'gender': 1.0 if sex == 'm' else 0.0, 'age': .5, 'muscle': .6, 'weight': .55, 'proportions': .6, 'height': .52 if sex == 'm' else .55, 'cupsize': .45, 'firmness': .5, 'race': {'asian': .3, 'caucasian': .4, 'african': .3}}
    body = Human.create_human(macro_detail_dict=m); rig = Human.add_builtin_rig(body, 'game_engine'); file = lambda kind, name, end: os.path.join(DATA, kind, name, name + end); add = lambda kind, name, sort: Human.add_mhclo_asset(file(kind, name, '.mhclo'), body, asset_type=sort, subdiv_levels=1)
    Human.set_character_skin(file('skins', 'young_caucasian_male' if sex == 'm' else 'young_caucasian_female', '.mhmat'), body, skin_type='MAKESKIN'); suit, shirt, trousers, gloves, extra = DRESS[dress]; body['skin'] = next(x.image for s in body.material_slots if s.material for x in s.material.node_tree.nodes if x.type == 'TEX_IMAGE')
    wears = [add('clothes', suit, 'Clothes'), add('clothes', 'shoes03', 'Clothes'), add('eyes', 'high-poly', 'Eyes'), add('eyebrows', 'eyebrow001', 'Eyebrows')]
    for o in (body, wears[0]): remember(o)
    b = rig.data.bones; wrist = abs(b['hand_l'].head_local.x) - .05; cloth(wears[0], shirt, trousers, b['pelvis'].head_local.z + (.06 if suit == SUIT else -.14), extra); paint(body, skin(body, gloves)); return rig, body, wears


def swing(rig, bone, axis, degrees):
    if not degrees: return
    p = rig.pose.bones[bone]; at = Matrix.Translation(p.head); p.matrix = at @ Matrix.Rotation(math.radians(degrees), 4, axis) @ at.inverted() @ p.matrix; bpy.context.view_layer.update()


def pose(rig, kind, t):
    """Forward is -y, so a positive turn about x swings a hanging limb backwards... and a negative one forwards."""
    for p in rig.pose.bones: p.matrix_basis = Matrix()
    bpy.context.view_layer.update(); a = math.tau * t; walk = kind in ('walk', 'carry')
    for s, side in ((1, 'l'), (-1, 'r')):
        swing(rig, 'upperarm_' + side, 'Y', s * 33)      # from the arms-out rest pose to hanging
        swing(rig, 'thigh_' + side, 'Y', s * 5)
        f = a if side == 'l' else a + math.pi
        if walk:
            hip = 19 * math.sin(f) + 3; knee = 6 + 42 * max(0.0, math.cos(f + .35)) ** 1.5; swing(rig, 'thigh_' + side, 'X', -hip); swing(rig, 'calf_' + side, 'X', knee); swing(rig, 'foot_' + side, 'X', -max(-8, min(20, knee - hip - 4)) * .6)
        if kind == 'walk': swing(rig, 'upperarm_' + side, 'X', 17 * math.sin(f)); swing(rig, 'lowerarm_' + side, 'X', -14 - 8 * max(0, -math.sin(f)))
        elif kind == 'carry': swing(rig, 'upperarm_' + side, 'X', -14); swing(rig, 'lowerarm_' + side, 'X', -52); swing(rig, 'lowerarm_' + side, 'Z', s * -6)
        elif kind == 'sit': swing(rig, 'thigh_' + side, 'X', -84); swing(rig, 'calf_' + side, 'X', 70); swing(rig, 'upperarm_' + side, 'X', -22); swing(rig, 'lowerarm_' + side, 'X', -34); swing(rig, 'lowerarm_' + side, 'Z', s * -30)
        elif kind == 'ride': swing(rig, 'upperarm_' + side, 'X', -14); swing(rig, 'lowerarm_' + side, 'X', -40); swing(rig, 'lowerarm_' + side, 'Z', s * -30)
        elif kind == 'work': reach = math.sin(a + (0 if side == 'l' else 2.2)); swing(rig, 'upperarm_' + side, 'X', -30 - 9 * reach); swing(rig, 'lowerarm_' + side, 'X', -38 + 10 * reach); swing(rig, 'lowerarm_' + side, 'Z', s * -14)
        elif kind == 'sweep': reach = math.sin(a); swing(rig, 'upperarm_' + side, 'X', (-46 if s > 0 else -24) - 6 * reach); swing(rig, 'lowerarm_' + side, 'X', -48 if s > 0 else -30); swing(rig, 'lowerarm_' + side, 'Z', s * -30); swing(rig, 'upperarm_' + side, 'Z', 10 * reach)
        else: swing(rig, 'lowerarm_' + side, 'X', -10 if kind == 'stand' else -4)
    if kind == 'tired': swing(rig, 'spine_01', 'X', 9); swing(rig, 'neck_01', 'X', 16)
    if kind == 'sweep': swing(rig, 'spine_01', 'Z', 12 * math.sin(a))
    if kind in ('work', 'sweep'): swing(rig, 'spine_01', 'X', 7); swing(rig, 'neck_01', 'X', 12)
    if walk: swing(rig, 'spine_01', 'X', 3)


def ground(rig, wears):
    """Stand the lower shoe on the floor."""
    rig.location.z = 0; bpy.context.view_layer.update(); rig.location.z = -float(points(wears[1])[:, 2].min()); bpy.context.view_layer.update()


def aim(sc):
    c = sc.camera; c.data.ortho_scale = max(W, H) / K; bpy.context.view_layer.update(); r, u, b = (c.matrix_world.to_3x3() @ Vector(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1))); c.location = u * ((H / 2 - FOOT) / K) + b * 60; sc.render.resolution_x, sc.render.resolution_y = W, H; return r, u


def shot(sc, floor):
    """One render as an array, top row first; the floor only catches the shadow."""
    plane = next(o for o in sc.objects if o.is_shadow_catcher); plane.hide_render = plane.hide_viewport = not floor; plane.visible_camera = floor; path = os.path.join(argv[0], '_shot.png'); sc.render.filepath = path; bpy.ops.render.render(write_still=True)
    i = bpy.data.images.load(path); a = np.empty(W * H * 4, np.float32); i.pixels.foreach_get(a); bpy.data.images.remove(i); a = a.reshape(H, W, 4)[::-1].copy()
    if not floor: a[:, :, 3] = np.clip((a[:, :, 3] - .25) / .75, 0, 1)   # what was cut out leaves a faint shadow
    return a


def only(keep, others):
    """Hide the others but let them still cover what is behind them."""
    for o in others: o.is_holdout = True
    for o in keep: o.is_holdout = False


def pale(a, reference):
    """A layer the game multiplies with a colour: light where the skin or hair was as bright as the reference."""
    a[:, :, :3] = np.clip(a[:, :, :3] / np.array(reference), 0, 1); return a


def sheet(name, frames):
    """Trim the frames, pack them on shelves and note where each one is: [x, y, w, h, left, up from the foot point, head x, head y]."""
    cut = {}
    for key, (a, head) in frames.items():
        on = a[:, :, 3] > .02; ys, xs = np.where(on.any(1))[0], np.where(on.any(0))[0]
        if len(ys): cut[key] = (a[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1], int(xs[0]) - W // 2, int(ys[0]) - (H - FOOT), head)
    width, x, y, tall, places = 2048, 0, 0, 0, {}
    for key in sorted(cut, key=lambda k: -cut[k][0].shape[0]):
        h, w = cut[key][0].shape[:2]
        if x + w > width: x, y, tall = 0, y + tall + 2, 0
        places[key] = (x, y); x += w + 2; tall = max(tall, h)
    used = max(places[k][0] + cut[k][0].shape[1] for k in cut); full = np.zeros((y + tall, used, 4), np.float32); note_ = {}
    for key, (a, left, up, head) in cut.items(): x, y = places[key]; h, w = a.shape[:2]; full[y:y + h, x:x + w] = a; note_[key] = [x, y, w, h, left, up] + [round(v) for v in head]
    i = bpy.data.images.new(name, used, full.shape[0], alpha=True); i.pixels.foreach_set(full[::-1].ravel()); i.file_format = 'WEBP'; i.filepath_raw = os.path.join(argv[0], name + '.webp'); i.save(quality=86); note(argv[0], name, {'sharp': SHARP, 'frames': note_})


def head_at(rig, r, u):
    """Where the head's own middle is on the picture, from the foot point: headwear follows it from frame to frame."""
    p = rig.matrix_world @ rig.pose.bones['head'].tail; return p.dot(r) * K, -p.dot(u) * K


DRIVES, DRIVER = (('sit', 1), ('ride', 1)), False   # in a seat (the foot point is .25 under it) and in the hole of a cab, which hides the legs; only the logistics clothes have them


def frames():
    out = [(v + '_' + kind + str(i), v, kind, i / n) for v in ('toward', 'away') for kind, n in (('walk', 8), ('carry', 8), ('work', 4), ('stand', 1), ('sweep', 4), ('tired', 1), *(DRIVES if DRIVER else ())) for i in range(n)] + [('front_stand0', 'front', 'stand', 0)]
    want = argv[4].split(',') if len(argv) > 4 else None; return [f for f in out if want is None or f[0] in want]


def stuff():
    mats = {}
    def get(name):
        if name not in mats: n = Nodes(name); c, metal, rough = STUFF[name]; n.b.inputs['Base Color'].default_value = rgb(c); n.b.inputs['Metallic'].default_value = metal; n.b.inputs['Roughness'].default_value = rough; mats[name] = n.m; name == 'shine' and n.b.inputs['Alpha'].__setattr__('default_value', .4)
        return mats[name]
    return get


def box():
    """What a carrying worker holds: a carton with tape and a label."""
    k = Kit(stuff()); k.box(-.19, -.14, -.12, .19, .14, .12, 'card', .004); k.box(-.03, -.1405, -.1205, .03, .1405, .1205, 'cream', 0); k.on('front', .11, -.14, .02).box(-.045, -.03, 0, .045, .03, .001, 'white', 0); return k.made


def headwear(name, size, eye):
    """Built on the head in the rest pose: `size` is its middle and half widths, the last number its top."""
    cx, cy, hx, hy, top = size; k = Kit(stuff()); h = Kit(k.material, Matrix.Translation((cx, cy, top)) @ Matrix.Diagonal((hx, hy, 1, 1)), k.made); front = cy - hy
    band = lambda r, m, up=.012: k.tube([(cx + (hx + .012) * math.cos(a), cy, top - hx + (hx + up) * math.sin(a)) for a in [math.pi * i / 8 for i in range(9)]], r, m)
    if name in ('hard_hat', 'hi_vis_hat'):
        m = 'white' if name == 'hard_hat' else 'yellow'; h.spin([(0, .042), (.45, .036), (.8, .008), (1.04, -.036), (1.12, -.082), (1.30, -.090), (1.31, -.094), (1.10, -.092), (0, -.092)], (0, 0, 0), (0, 0, 1), m)
        k.slab([(cx + (hx + .012) * math.cos(a) , cy + (hy + (.052 if math.sin(a) < -.3 else .012)) * math.sin(a)) for a in [math.pi * (1.08 + .84 * i / 12) for i in range(13)]], top - .097, top - .090, m, .002); [k.tube([(cx + x, front - .002, top - .055), (cx + x, cy - hy * .6, top + .022), (cx + x, cy, top + .044 - abs(x) * .3), (cx + x, cy + hy * .6, top + .022), (cx + x, cy + hy + .002, top - .055)], .006, m) for x in (-.022, 0, .022)]
    elif name == 'cap':
        h.spin([(0, .022), (.5, .017), (.85, -.006), (1.06, -.045), (1.09, -.09), (0, -.09)], (0, 0, 0), (0, 0, 1), 'blue'); k.on('top', cx, front + .005, top - .082, tilt=10).slab([(-.062, .02), (-.066, -.03), (-.045, -.062), (0, -.072), (.045, -.062), (.066, -.03), (.062, .02)], 0, .005, 'blue', .002); k.cyl((cx, cy, top + .021), (cx, cy, top + .027), .007, 'blue')
    elif name == 'welding_helmet':
        k.box(cx - hx - .025, front - .075, top - .245, cx + hx + .025, cy + .01, top + .022, 'dark', .045); f = k.on('front', cx, front - .075, eye); f.box(-.058, -.03, -.002, .058, .03, .008, 'black', .004); f.box(-.05, -.023, .007, .05, .023, .009, 'screen', 0); [k.on(q, cx + e * (hx + .025), cy - .03, top - .09).cyl((0, 0, 0), (0, 0, .014), .017, 'black') for q, e in (('right', 1), ('left', -1))]; band(.009, 'black', .02)
    elif name == 'face_shield':
        k.slab([(cx + (hx + .02) * math.cos(a), cy + (hy + .045) * math.sin(a)) for a in [math.pi * (1 + i / 14) for i in range(15)]] + [(cx + (hx + .016) * math.cos(a), cy + (hy + .041) * math.sin(a)) for a in [math.pi * (2 - i / 14) for i in range(15)]], top - .24, top - .035, 'shine', 0); k.slab([(cx + (hx + .024) * math.cos(a), cy + (hy + .05) * math.sin(a)) for a in [math.pi * (1 + i / 14) for i in range(15)]], top - .045, top - .01, 'blue', .003); band(.007, 'dark')
    elif name == 'ear_defenders':
        band(.007, 'dark'); [k.cyl((cx + e * (hx - .008), cy + .012, eye - .012), (cx + e * (hx + .034), cy + .012, eye - .012), .036, 'blue', bevel=.010) for e in (-1, 1)]; [k.cyl((cx + e * (hx - .012), cy + .012, eye - .012), (cx + e * (hx + .004), cy + .012, eye - .012), .038, 'black', bevel=.005) for e in (-1, 1)]
    else:
        m = 'yellow' if name == 'safety_glasses' else 'black'; y = front + .012
        for e in (-1, 1): k.box(cx + e * .033 - .026, y - .010, eye - .019, cx + e * .033 + .026, y - .006, eye + .017, 'shine', .003); k.box(cx + e * .033 - .028, y - .0115, eye + .014, cx + e * .033 + .028, y - .005, eye + .020, m, .001); k.tube([(cx + e * .06, y - .005, eye + .016), (cx + e * (hx + .003), y + .03, eye + .014), (cx + e * (hx + .004), cy + .02, eye + .006)], .0028, m)
        k.box(cx - .008, y - .012, eye + .008, cx + .008, y - .007, eye + .013, m, 0)
    return k.made


def heads(samples):
    """Hair and headwear, each seen the ways a head is held, with the body cut out of the picture; placed by the head's middle."""
    hair, gear = {}, {}
    for sex in 'mf':
        sc = scene(argv[1], samples); tools(); rig, flesh, wears = person(sex, 'office'); r, u = aim(sc); sc.render.use_border = True; sc.render.border_min_x, sc.render.border_max_x, sc.render.border_min_y, sc.render.border_max_y = .1, .9, .5, 1; bpy.context.view_layer.update(); p = points(flesh); eye = float(points(wears[2])[:, 2].mean()); q = p[(p[:, 2] > eye - .02) & (abs(p[:, 0]) < .12)]; low, high = q.min(0), q.max(0); brow = q[abs(q[:, 2] - eye - .03) < .02]
        size = (0.0, float(brow[:, 1].min() + brow[:, 1].max()) / 2, float(brow[:, 0].max() - .002), float(brow[:, 1].max() - brow[:, 1].min()) / 2, float(high[2])); print('HEAD', sex, [round(v, 3) for v in size], round(eye, 3)); solid = [flesh] + wears
        put = {}
        for name in HAIR[sex]:
            o = Human.add_mhclo_asset(os.path.join(DATA, 'hair', name, name + '.mhclo'), flesh, asset_type='Hair', subdiv_levels=1); put[name] = [o]
        for name in ('hard_hat', 'hi_vis_hat', 'cap', 'welding_helmet', 'face_shield', 'ear_defenders', 'safety_glasses', 'glasses'):
            put[name] = headwear(name, size, eye); [o.__setitem__('at', [v for row in o.matrix_world for v in row]) for o in put[name]]
        for view, kind in [(v, k) for v in ('toward', 'away') for k in ('stand', 'work')] + [('front', 'stand')]:
            rig.rotation_euler.z = math.radians(TURN[view]); pose(rig, kind, 0); ground(rig, wears); head = head_at(rig, r, u); follow = rig.matrix_world @ rig.pose.bones['head'].matrix @ rig.data.bones['head'].matrix_local.inverted()
            for name, parts in put.items():
                for q, others in put.items():
                    for o in others: o.hide_render = q != name
                if name not in HAIR[sex]:
                    for o in parts: m = list(o['at']); o.matrix_world = follow @ Matrix([m[i:i + 4] for i in range(0, 16, 4)])
                only(parts, solid); a = shot(sc, False); (hair if name in HAIR[sex] else gear)['%s_%s_%s%s' % (name, view, kind, '' if name in HAIR[sex] else '_' + sex)] = (a, head)
    for key, (a, head) in hair.items():
        some = a[a[:, :, 3] > .8][:, :3]; bright = some.sum(1)
        if len(some): pale(a, some[bright >= np.quantile(bright, .9)].mean(0))
    sheet('crew_hair', hair); sheet('crew_headwear', gear)


def broom():
    """Along its own z: the brush at 0, the handle up from it."""
    k = Kit(stuff()); k.cyl((0, 0, .05), (0, 0, 1.38), .013, 'wood'); k.box(-.19, -.03, .015, .19, .03, .06, 'wood', .006); [k.box(-.185 + .031 * i, -.026, -.05, -.16 + .031 * i, .026, .016, 'dark', .002) for i in range(12)]; return k.made


def body(name, samples):
    global DRIVER; dress, sex = name.rsplit('_', 1); DRIVER = dress == 'logistics'; sc = scene(argv[1], samples); tools(); rig, flesh, wears = person(sex, dress); r, u = aim(sc); worn = flesh.material_slots[0].material; bare = skin(flesh, DRESS[dress][3], True); held = box(); carton = bpy.data.objects.new('carton', None); sc.collection.objects.link(carton); full, tone = {}, {}
    for o in held: o.parent = carton; o.matrix_parent_inverse = Matrix()
    bpy.ops.mesh.primitive_cube_add(size=1); cab = bpy.context.object; cab.scale = (.60, .60, .76); cab.location.z = .38; cab.is_holdout = True; cab.visible_shadow = False
    brush = broom(); stick = bpy.data.objects.new('stick', None); sc.collection.objects.link(stick)
    for o in brush: o.parent = stick; o.matrix_parent_inverse = Matrix()
    for key, view, kind, t in frames():
        rig.rotation_euler.z = math.radians(TURN[view]); pose(rig, kind, t); ground(rig, wears); cab.hide_render = kind != 'ride'
        if kind == 'sit': rig.location.z -= (rig.matrix_world @ rig.pose.bones['pelvis'].head).z - .35; bpy.context.view_layer.update()
        for o in held: o.hide_render = kind != 'carry'
        for o in brush: o.hide_render = kind != 'sweep'
        if kind == 'sweep':
            hands = [rig.matrix_world @ rig.pose.bones['hand_' + s].tail for s in 'lr']; turn = rig.matrix_world.to_3x3(); tip = rig.location + turn @ Vector((.28 * math.sin(math.tau * t), -.66, 0)); tip.z = .05
            stick.location = tip; stick.rotation_mode = 'QUATERNION'; stick.rotation_quaternion = ((hands[0] + hands[1]) / 2 - tip).to_track_quat('Z', 'Y')
        if kind == 'carry': hands = [rig.matrix_world @ rig.pose.bones['hand_' + s].tail for s in 'lr']; f = rig.matrix_world.to_3x3() @ Vector((0, -1, 0)); carton.location = (hands[0] + hands[1]) / 2 + f * .07 + Vector((0, 0, .07)); carton.rotation_euler.z = math.radians(TURN[view])
        paint(flesh, worn); head = head_at(rig, r, u); only([flesh] + wears + held + brush, []); a = shot(sc, kind not in ('sit', 'ride')); solid = a[:, :, 3] > .93; a[:, :, 3] = np.where(solid, a[:, :, 3], np.clip((a[:, :, 3] - .1) / .9, 0, 1)); full[key] = (a, head)
        paint(flesh, bare); only([flesh], wears + held + brush); tone[key] = (shot(sc, False), head)
    some = np.concatenate([a[a[:, :, 3] > .9][:, :3] for a, _ in tone.values()]); bright = some.sum(1); ref = some[bright >= np.quantile(bright, .8)].mean(0); print('SKIN', ref)
    sheet('crew_' + name, full); sheet('crew_' + name + '_skin', {k: (pale(a, ref), h) for k, (a, h) in tone.items()})


if __name__ == '__main__':
    samples = int(argv[3]) if len(argv) > 3 else 20; what = argv[2]
    if what == 'heads': heads(samples)
    else:
      for name in ([d + '_' + s for d in DRESS for s in 'mf'] if what == 'bodies' else what.split(',')): body(name, samples)
