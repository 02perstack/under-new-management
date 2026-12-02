"""Department-dressed people at 1.75 m, posed mid-task. Drawn as sprites at a ground point."""
import math
import engine as E

SKIN = ['#F1C7A1', '#E3AE86', '#C68B63', '#A06A47', '#7A4B31', '#F6D8C0']
HAIRC = ['#2A2420', '#5A3A22', '#8B5A2B', '#C9A063', '#B5651D', '#7A7F85', '#3B2618', '#D8C08A']
INK = '#2F2A26'

DEPT = {
    'fab':  dict(shirt='#C9562B', pants='#2F3B4C', glove='#454A50'),
    'weld': dict(shirt='#C9562B', pants='#2F3B4C', glove='#6E4A2C'),
    'asm':  dict(shirt='#23877D', pants='#3B4250', glove=None),
    'esd':  dict(shirt='#73C3B8', pants='#2E333A', glove=None),
    'log':  dict(shirt='#4C525A', pants='#2E333A', glove='#454A50'),
    'mnt':  dict(shirt='#2C4770', pants='#2C4770', glove='#454A50'),
    'qc':   dict(shirt='#F3F4F1', pants='#3B4250', glove=None),
    'off':  dict(shirt='#7E8F55', pants='#3E3A35', glove=None),
}

ARMS = {  # (left elbow, left hand, right elbow, right hand) in px, origin at feet, y up negative
    'stand': ((-8.5, -26), (-8, -18.5), (8.5, -26), (8, -18.5)),
    'work': ((-9, -27), (-3.5, -23), (9, -27), (3.5, -23)),
    'walk': ((-8.5, -26), (-6, -18), (8.5, -26), (10.5, -20)),
    'carry': ((-9, -28), (-5.5, -25), (9, -28), (5.5, -25)),
    'push': ((-6, -29), (5, -27.5), (8, -29), (12, -27.5)),
    'tablet': ((-8, -27), (-2, -26.5), (8, -27), (4, -28)),
    'caliper': ((-8, -28), (0, -30.5), (8, -28), (6, -31.5)),
    'weld': ((-6, -27), (4, -23.5), (10, -27), (14, -24.5)),
    'spray': ((-7, -28), (2, -27), (11, -30), (16, -31)),
    'pendant': ((-8.5, -26), (-8, -18.5), (8, -27), (9, -24)),
    'reach': ((-7, -40), (-5.5, -49), (7, -40), (6, -50)),
    'point': ((-8.5, -26), (-8, -18.5), (11, -33), (17, -37)),
    'sit': ((-8, -21), (-3, -16), (8, -21), (4, -16)),
    'drive': ((-7, -22), (4, -21), (7, -22), (8, -21)),
    'pick': ((-8.5, -26), (-8, -18.5), (7, -34), (8, -42)),
    'phone': ((-8.5, -26), (-8, -18.5), (8, -30), (5, -40)),
}


def hair_front(style, c):
    if style == 0: return f'<path d="M-6.6 -42 Q-6.2 -50.5 0 -50.4 Q6.2 -50.5 6.6 -42 Q4 -47 0 -46.6 Q-4 -47 -6.6 -42Z" fill="{c}"/>'
    if style == 1: return f'<path d="M-6.4 -43 Q-5.8 -49.5 0 -49.6 Q5.8 -49.5 6.4 -43 Q3 -46.5 0 -46.4 Q-3 -46.5 -6.4 -43Z" fill="{c}"/>'
    if style == 2: return hair_front(0, c) + f'<circle cx="0" cy="-51" r="3.2" fill="{c}"/>'
    if style == 3: return hair_front(0, c) + f'<ellipse cx="6.3" cy="-43" rx="2.4" ry="4.6" fill="{c}"/>'
    if style == 4: return ''.join(f'<circle cx="{x}" cy="{y}" r="{r}" fill="{c}"/>' for x, y, r in ((-4.2, -47.5, 3.6), (0, -49.3, 3.8), (4.2, -47.5, 3.6), (-6.2, -43.5, 2.6), (6.2, -43.5, 2.6)))
    if style == 5: return f'<path d="M-6.9 -41 Q-6.6 -51 0 -50.6 Q6.6 -51 6.9 -41 L7.6 -33 L4.6 -37 Q4 -46.5 0 -46.4 Q-4 -46.5 -4.6 -37 L-7.6 -33Z" fill="{c}"/>'
    if style == 6: return f'<path d="M-5.6 -40 Q0 -31.5 5.6 -40 Q3 -37.5 0 -37.8 Q-3 -37.5 -5.6 -40Z" fill="{c}"/><path d="M-6.4 -44 Q0 -48 6.4 -44" fill="none" stroke="{c}" stroke-width="1.2" opacity="0.6"/>'
    if style == 7: return f'<path d="M-6.9 -39 Q-6.7 -51 0 -50.6 Q6.7 -51 6.9 -39 L6.9 -37 L4.2 -40.5 Q3.8 -46.5 0 -46.4 Q-3.8 -46.5 -4.2 -40.5 L-6.9 -37Z" fill="{c}"/>'
    return ''


def hair_back(style, c):
    base = f'<path d="M-6.5 -40.5 A6.5 6.5 0 1 1 6.5 -40.5 Q0 -37.5 -6.5 -40.5Z" fill="{c}"/>'
    if style == 6: return f'<path d="M-6.4 -44 Q0 -48 6.4 -44" fill="none" stroke="{c}" stroke-width="1.2" opacity="0.6"/>'
    if style == 2: return base + f'<circle cx="0" cy="-48" r="3.4" fill="{c}"/>'
    if style == 3: return base + f'<ellipse cx="0" cy="-36" rx="2.3" ry="4.6" fill="{c}"/>'
    if style == 5: return base + f'<path d="M-6.4 -41 L-6 -33 L6 -33 L6.4 -41Z" fill="{c}"/>'
    if style == 4: return hair_front(4, c) + base
    return base


def sprite(dept, pose='stand', face='front', hair=0, skin=0, hat=None, glasses=False, ear=False, prop=None, flip=False, scale=1.0, extra=''):
    d = DEPT[dept]; sk = SKIN[skin % len(SKIN)]; hc = HAIRC[hair % len(HAIRC)]
    shirt, pants = d['shirt'], d['pants']
    hand = d['glove'] if d['glove'] and pose not in ('tablet', 'sit', 'phone') else sk
    o = []
    seated = pose in ('sit', 'drive')
    dy = 6 if pose == 'sit' else 0
    if pose != 'drive':
        o.append('<ellipse cx="0" cy="0.5" rx="9.5" ry="4.2" fill="#000" opacity="0.17"/>')
    # legs
    if pose == 'walk' or pose == 'push':
        legs = [((-2.4, -19), (-5.5, -1.5)), ((2.4, -19), (5.5, -1.5))]
    elif pose == 'sit':
        legs = [((-2.6, -13), (-2.6, -10), (-7, -10), (-7, -1.5)), ((2.6, -13), (2.6, -10), (-2, -10), (-2, -1.5))]
    elif pose in ('weld',):
        legs = [((-2.6, -19), (-4, -1.5)), ((2.6, -19), (5, -1.5))]
    elif pose == 'drive':
        legs = []
    else:
        legs = [((-2.6, -19), (-2.8, -1.5)), ((2.6, -19), (2.8, -1.5))]
    for lg in legs:
        o.append(E.line(lg, INK, 5.6)); o.append(E.line(lg, pants, 4.2))
        fx, fy = lg[-1]
        o.append(f'<ellipse cx="{fx + 0.8:.1f}" cy="{fy + 0.6:.1f}" rx="3" ry="1.7" fill="#2A2622"/>')
    if dept == 'mnt' and legs:
        for lg in legs:
            (x0, y0), (x1, y1) = lg[0], lg[-1]
            o.append(E.line([(x0 + (x1 - x0) * 0.62, -8.5 - dy), (x0 + (x1 - x0) * 0.62 + 0.2, -7)], '#E8E8E8', 3.6, cap='butt'))
    # torso
    top, bot = -34 + dy, -18 + dy
    if dept in ('qc',): bot = -11
    if dept == 'esd': bot = -14
    o.append(f'<rect x="-7.2" y="{top}" width="14.4" height="{bot - top}" rx="4.2" fill="{shirt}" stroke="{INK}" stroke-width="1"/>')
    if dept == 'qc':
        o.append(f'<path d="M-3.4 {top} L0 {top + 6} L3.4 {top}" fill="#6A4FB0" stroke="{INK}" stroke-width="0.6"/><line x1="0" y1="{top + 6}" x2="0" y2="{bot - 1}" stroke="#C9CCCF" stroke-width="0.8"/>')
    if dept == 'esd':
        o.append(f'<line x1="0" y1="{top + 1}" x2="0" y2="{bot - 1}" stroke="#2E8C80" stroke-width="1"/>')
    if dept == 'log':
        o.append(f'<path d="M-7.2 {top + 2} Q-7.2 {top} -4 {top} L-1.5 {top} L-1.5 {bot} L-7.2 {bot}Z M7.2 {top + 2} Q7.2 {top} 4 {top} L1.5 {top} L1.5 {bot} L7.2 {bot}Z" fill="#D6E83A" stroke="{INK}" stroke-width="0.7"/>')
        for yy in (top + 8, top + 12): o.append(f'<rect x="-7.2" y="{yy}" width="14.4" height="1.6" fill="#E9ECEE" opacity="0.95"/>')
    if dept == 'weld':
        o.append(f'<rect x="-6.2" y="{top + 3}" width="12.4" height="{bot - top + 4}" rx="2" fill="#7A4E2D" stroke="{INK}" stroke-width="0.7"/>')
    if dept == 'mnt':
        o.append(f'<line x1="-4" y1="{top}" x2="-4" y2="{top + 7}" stroke="#20365A" stroke-width="1.4"/><line x1="4" y1="{top}" x2="4" y2="{top + 7}" stroke="#20365A" stroke-width="1.4"/>'
                 f'<rect x="-7.2" y="{bot - 3.2}" width="14.4" height="2.6" fill="#7A4E2D"/><rect x="3" y="{bot - 3.2}" width="3.6" height="4.4" rx="1" fill="#6A4126"/>')
    if dept == 'off':
        o.append(f'<path d="M-2.4 {top} L0 {top + 9}" stroke="#2F4A7A" stroke-width="0.8"/><path d="M2.4 {top} L0 {top + 9}" stroke="#2F4A7A" stroke-width="0.8"/><rect x="-1.7" y="{top + 8.6}" width="3.4" height="4.4" rx="0.8" fill="#FFFFFF" stroke="{INK}" stroke-width="0.5"/>')
    if dept in ('fab', 'asm') and face == 'front':
        o.append(f'<rect x="2.2" y="{top + 3.5}" width="3.2" height="2.6" rx="0.5" fill="{E.shade(shirt, 0.75)}"/>')
    # arms
    le, lh, re, rh = ARMS.get(pose, ARMS['stand'])
    sh_l, sh_r = (-6.4, top + 2.5), (6.4, top + 2.5)
    def adj(p): return (p[0], p[1] + dy) if pose == 'sit' else p
    sleeve = '#7A4E2D' if dept == 'weld' else shirt
    for sh, el, hd in ((sh_l, adj(le), adj(lh)), (sh_r, adj(re), adj(rh))):
        o.append(E.line([sh, el, hd], INK, 5.4)); o.append(E.line([sh, el, hd], sleeve, 4.0))
        o.append(f'<circle cx="{hd[0]:.1f}" cy="{hd[1]:.1f}" r="2.1" fill="{hand}" stroke="{INK}" stroke-width="0.7"/>')
    # head
    hy = -42 + dy
    o.append(f'<rect x="-2" y="{hy + 4}" width="4" height="3.4" fill="{sk}"/>')
    o.append(f'<circle cx="0" cy="{hy}" r="6.4" fill="{sk}" stroke="{INK}" stroke-width="1"/>')
    hd = (hair_front if face == 'front' else hair_back)(hair, hc)
    if dy: hd = f'<g transform="translate(0,{dy})">{hd}</g>'
    if face == 'front':
        o.append(f'<circle cx="-2.2" cy="{hy - 0.3}" r="0.85" fill="#2A2622"/><circle cx="2.2" cy="{hy - 0.3}" r="0.85" fill="#2A2622"/>'
                 f'<path d="M-1.6 {hy + 2.6} Q0 {hy + 3.6} 1.6 {hy + 2.6}" fill="none" stroke="#7A4B31" stroke-width="0.7"/>'
                 f'<circle cx="-3.6" cy="{hy + 1.6}" r="1.3" fill="#E06C5A" opacity="0.18"/><circle cx="3.6" cy="{hy + 1.6}" r="1.3" fill="#E06C5A" opacity="0.18"/>')
    if hat != 'weld': o.append(hd)
    if glasses and face == 'front':
        o.append(f'<rect x="-5.2" y="{hy - 1.6}" width="10.4" height="2.4" rx="1.1" fill="#A6D8E6" fill-opacity="0.75" stroke="{INK}" stroke-width="0.6"/>')
    if ear:
        o.append(f'<path d="M-6.6 {hy - 1} Q0 {hy - 11} 6.6 {hy - 1}" fill="none" stroke="#3A3F44" stroke-width="1.3"/>'
                 f'<ellipse cx="-6.7" cy="{hy}" rx="2" ry="3" fill="#D9412E" stroke="{INK}" stroke-width="0.6"/><ellipse cx="6.7" cy="{hy}" rx="2" ry="3" fill="#D9412E" stroke="{INK}" stroke-width="0.6"/>')
    if hat == 'hard':
        o.append(f'<path d="M-7.6 {hy - 1.6} Q-7.2 {hy - 10.6} 0 {hy - 10.6} Q7.2 {hy - 10.6} 7.6 {hy - 1.6}Z" fill="#F4F4F0" stroke="{INK}" stroke-width="0.9"/><line x1="-8.8" y1="{hy - 1.6}" x2="8.8" y2="{hy - 1.6}" stroke="{INK}" stroke-width="1.6"/>')
    if hat == 'hardy':
        o.append(f'<path d="M-7.6 {hy - 1.6} Q-7.2 {hy - 10.6} 0 {hy - 10.6} Q7.2 {hy - 10.6} 7.6 {hy - 1.6}Z" fill="#F2C21B" stroke="{INK}" stroke-width="0.9"/><line x1="-8.8" y1="{hy - 1.6}" x2="8.8" y2="{hy - 1.6}" stroke="{INK}" stroke-width="1.6"/>')
    if hat == 'cap':
        o.append(f'<path d="M-6.8 {hy - 2.2} Q0 {hy - 10.4} 6.8 {hy - 2.2}Z" fill="#20365A" stroke="{INK}" stroke-width="0.8"/>' + (f'<path d="M3 {hy - 3} L10 {hy - 2.2}" stroke="{INK}" stroke-width="2"/>' if face == 'front' else ''))
    if hat == 'weld':
        o.append(f'<rect x="-7.6" y="{hy - 8.6}" width="15.2" height="14" rx="4" fill="#2B2F33" stroke="{INK}" stroke-width="0.9"/>' + (f'<rect x="-4.6" y="{hy - 4}" width="9.2" height="3.6" rx="0.8" fill="#1F7A64"/>' if face == 'front' else ''))
    if hat == 'mask':
        o.append(f'<path d="M-6.8 {hy - 1} Q0 {hy + 7} 6.8 {hy - 1}" fill="#E9ECEE" stroke="{INK}" stroke-width="0.8"/><rect x="-7" y="{hy - 3.4}" width="14" height="3" rx="1.2" fill="#A6D8E6" fill-opacity="0.8" stroke="{INK}" stroke-width="0.5"/>')
    # props
    if pose == 'carry' or prop == 'box':
        o.append(f'<rect x="-8" y="{-31}" width="16" height="9.5" rx="1" fill="#C79A63" stroke="{INK}" stroke-width="0.8"/><line x1="-8" y1="-27" x2="8" y2="-27" stroke="#A87A44" stroke-width="1.6"/>')
    if pose == 'tablet':
        o.append(f'<rect x="-3.5" y="-31" width="9" height="6.4" rx="1" fill="#2A2E33" stroke="{INK}" stroke-width="0.5"/><rect x="-2.7" y="-30.3" width="7.4" height="5" fill="#6BB8D8"/>')
    if pose == 'caliper':
        o.append(E.line([(1, -31), (7, -33)], '#C3CACF', 1.6) + E.line([(3, -31.5), (3.4, -29)], '#C3CACF', 1.2))
    if pose == 'weld':
        o.append(E.line([(14, -24.5), (19, -19)], '#3A3F44', 2.4))
        o.append('<circle cx="20" cy="-18" r="9" fill="#FFF3A6" opacity="0.4"/><circle cx="20" cy="-18" r="2.6" fill="#FFFFFF"/>')
        for a in range(0, 360, 40):
            r = math.radians(a)
            o.append(E.line([(20, -18), (20 + 7.5 * math.cos(r), -18 + 7.5 * math.sin(r))], '#FFD34D', 0.9))
    if pose == 'spray':
        o.append(E.line([(16, -31), (21, -32)], '#3A3F44', 2.6))
        o.append('<ellipse cx="29" cy="-33" rx="9" ry="5" fill="#E6F2F4" opacity="0.6"/><ellipse cx="35" cy="-34" rx="6" ry="4" fill="#E6F2F4" opacity="0.4"/>')
    if pose == 'pendant':
        o.append(f'<rect x="6.6" y="-29" width="5" height="9" rx="1.2" fill="#F2C21B" stroke="{INK}" stroke-width="0.7"/><circle cx="9.1" cy="-26" r="0.9" fill="#2A2622"/><circle cx="9.1" cy="-23" r="0.9" fill="#2A2622"/>')
    if pose == 'phone':
        o.append(f'<rect x="3.6" y="-43" width="2.6" height="4.6" rx="0.6" fill="#2A2E33"/>')
    if pose == 'push' and prop == 'cart':
        pass
    g = ''.join(o) + extra
    t = f'scale({scale})' + (' scale(-1,1)' if flip else '')
    return f'<g transform="{t}">{g}</g>'


def person_at(x, y, z=0.0, **kw):
    sx, sy = E.P(x, y, z)
    s = sprite(scale=E.V / 24.0, **kw)
    svg = f'<g transform="translate({sx:.1f},{sy:.1f})">{s}</g>'
    return E.Item(x - 0.28, x + 0.28, y - 0.28, y + 0.28, z, z + 1.8, svg)


def driver_fn(**kw):
    def f(pt):
        return f'<g transform="translate({pt[0]:.1f},{pt[1]:.1f})">{sprite(pose="drive", scale=E.V / 24.0, **kw)}</g>'
    return f
