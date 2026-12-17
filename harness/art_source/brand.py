"""Original brand art for Under New Management: app icon, wordmark, boot splash and menu backdrop.

Everything is drawn here with Pillow from shapes and numbers; no photos and no copied art. The art was made
with AI tools (ChatGPT and Claude); see Art/PROVENANCE.md. Only the project's two OFL fonts (Art/Fonts) are used, for the wordmark lettering.
Run from the project root:  python harness/art_source/brand.py
Writes Art/Brand/icon.png, icon.ico, wordmark.png, splash.png and Art/Menu/backdrop.webp.
"""
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
# The game's own palette (game/ui/ui_theme.gd).
TEAL, TEAL_DARK, TANGERINE, BUTTER, CREAM = '2e9c90', '1f5a55', 'e8743b', 'f2c14e', 'fffbf4'
CORAL, STONE, LEAF, PANEL = 'f27c5c', 'd5dadd', '7bc96f', '142b32'


def rgb(h):
    if not isinstance(h, str): return tuple(h)
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def shade(h, k):
    """Darken (k<1) or lighten (k>1) a hex colour."""
    c = rgb(h)
    return tuple(min(255, int(v * k)) if k <= 1 else min(255, int(v + (255 - v) * (k - 1))) for v in c)


class Iso:
    """A scene of boxes on a diamond grid, drawn back to front."""
    def __init__(self):
        self.items = []

    def box(self, x, y, w, d, h, color, z=0.0, top=None, on=None):
        """on= is the key a box rests on (returned by an earlier box): it then draws just after it."""
        key = x + w + y + d if on is None else on + .01
        self.items.append((key, 'box', (x, y, w, d, h, z, color, top)))
        return key

    def draw(self, dr, project, light=1.0):
        for _, kind, a in sorted(self.items, key=lambda t: t[0]):
            x, y, w, d, h, z, color, top = a
            p = lambda px, py, pz: project(px, py, pz)
            top_c = top or shade(color, 1.18)
            dr.polygon([p(x, y, z + h), p(x + w, y, z + h), p(x + w, y + d, z + h), p(x, y + d, z + h)], fill=top_c)
            dr.polygon([p(x, y + d, z + h), p(x + w, y + d, z + h), p(x + w, y + d, z), p(x, y + d, z)], fill=shade(color, 0.78))
            dr.polygon([p(x + w, y, z + h), p(x + w, y + d, z + h), p(x + w, y + d, z), p(x + w, y, z)], fill=shade(color, 0.58))


def mark_scene():
    """The mark: a copper conveyor bend carrying a teal cube."""
    s = Iso()
    a = s.box(0, 0, 3.2, 1.2, .3, TANGERINE)
    b = s.box(2.0, 1.2, 1.2, 2.8, .3, TANGERINE)
    s.box(0, 0, 3.2, .14, .16, shade(TANGERINE, .75), z=.3, on=a)
    s.box(3.06, 0, .14, 1.2, .16, shade(TANGERINE, .75), z=.3, on=a)
    s.box(2.0, 1.2, .14, 2.8, .16, shade(TANGERINE, .75), z=.3, on=b)
    s.box(2.2, 0.2, 0.8, 0.8, 0.9, TEAL, z=.3, top=shade(TEAL, 1.45), on=b)
    return s


def draw_mark(img, box, scale=4):
    """Draw the mark fitted inside box (x0,y0,x1,y1) of img."""
    x0, y0, x1, y1 = box
    f = lambda px, py, pz: ((px - py) * .866, (px + py) * .5 - pz)
    pts = []
    sc = mark_scene()
    for _, _, (x, y, w, d, h, z, *_r) in sc.items:
        for cx in (x, x + w):
            for cy in (y, y + d):
                for cz in (z, z + h):
                    pts.append(f(cx, cy, cz))
    minx, maxx = min(p[0] for p in pts), max(p[0] for p in pts)
    miny, maxy = min(p[1] for p in pts), max(p[1] for p in pts)
    k = min((x1 - x0) / (maxx - minx), (y1 - y0) / (maxy - miny))
    ox = x0 + ((x1 - x0) - (maxx - minx) * k) / 2 - minx * k
    oy = y0 + ((y1 - y0) - (maxy - miny) * k) / 2 - miny * k
    sc.draw(ImageDraw.Draw(img), lambda px, py, pz: (ox + f(px, py, pz)[0] * k, oy + f(px, py, pz)[1] * k))


def rounded_tile(size, radius, top_c, bottom_c):
    grad = Image.new('RGB', (size, size))
    gd = ImageDraw.Draw(grad)
    for y in range(size):
        t = y / (size - 1)
        gd.line([(0, y), (size, y)], fill=tuple(int(a + (b - a) * t) for a, b in zip(rgb(top_c), rgb(bottom_c))))
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, size - 1, size - 1], radius, fill=255)
    out = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    out.paste(grad, (0, 0), mask)
    return out


def make_icon():
    S = 1024
    img = rounded_tile(S, 200, '1d4a50', '0c1d22')
    draw_mark(img, (110, 130, S - 110, S - 130))
    return img.resize((512, 512), Image.LANCZOS)


def font(name, size, weight):
    f = ImageFont.truetype(str(ROOT / 'Art/Fonts' / name), size)
    f.set_variation_by_axes([weight])
    return f


def tracked(dr, xy, text, f, fill, gap):
    x, y = xy
    for ch in text:
        dr.text((x, y), ch, font=f, fill=rgb(fill))
        x += f.getlength(ch) + gap
    return x


def make_wordmark():
    S = 2
    big = font('Baloo2-Variable.ttf', 170 * S, 800)
    tx = 480
    W, H = tx + int(big.getlength('Management:') / S) + 40, 520
    img = Image.new('RGBA', (W * S, H * S), (0, 0, 0, 0))
    draw_mark(img, (10 * S, 40 * S, 450 * S, 480 * S))
    dr = ImageDraw.Draw(img)
    dr.text((tx * S, 20 * S), 'Under New', font=big, fill=rgb(CREAM))
    dr.text((tx * S, 165 * S), 'Management:', font=big, fill=rgb(CREAM))
    dr.rounded_rectangle([(tx + 8) * S, 395 * S, (W - 32) * S, 403 * S], 4 * S, fill=rgb(TANGERINE))
    tracked(dr, ((tx + 8) * S, 418 * S), 'A MATTER OF PROCESS', font('Nunito-Variable.ttf', 54 * S, 800), BUTTER, 11 * S)
    return img.resize((W, H), Image.LANCZOS)


def make_splash(wordmark):
    img = Image.new('RGBA', (1280, 720), rgb(PANEL) + (255,))
    w = wordmark.resize((960, round(960 * wordmark.height / wordmark.width)), Image.LANCZOS)
    img.alpha_composite(w, (160, (720 - w.height) // 2))
    return img


def make_backdrop():
    W, H, S = 1672, 941, 2
    rnd = random.Random(7)
    base = Image.new('RGB', (W * S, H * S))
    bd = ImageDraw.Draw(base)
    for x in range(0, W * S, 4):  # dark teal at the left for the menu card, lifting to the right
        t = min(1.0, max(0.0, (x / (W * S) - .15) / .7))
        bd.rectangle([x, 0, x + 4, H * S], fill=tuple(int(a + (b - a) * t) for a, b in zip(rgb('0a171c'), rgb('1d4148'))))
    img = base.convert('RGBA')
    ox, oy, tw = 1000 * S, 230 * S, 112 * S  # origin of the grid and the width of one tile
    th = tw * .5
    proj = lambda x, y, z=0: (ox + (x - y) * tw / 2, oy + (x + y) * th / 2 - z * th * .9)
    N, M = 12, 9
    # Soft ground shadow under the slab.
    sh = Image.new('RGBA', img.size, (0, 0, 0, 0))
    ImageDraw.Draw(sh).polygon([proj(-.6, -.6, -.5), proj(N + .6, -.6, -.5), proj(N + .6, M + .6, -.5), proj(-.6, M + .6, -.5)], fill=(0, 0, 0, 150))
    img.alpha_composite(sh.filter(ImageFilter.GaussianBlur(40 * S)))
    dr = ImageDraw.Draw(img)
    # Slab edge, then the floor tiles with a faint checker.
    dr.polygon([proj(0, M, 0), proj(N, M, 0), proj(N, M, -.5), proj(0, M, -.5)], fill=rgb('153038'))
    dr.polygon([proj(N, 0, 0), proj(N, M, 0), proj(N, M, -.5), proj(N, 0, -.5)], fill=rgb('0e2328'))
    for i in range(N):
        for j in range(M):
            c = '2c5559' if (i + j) % 2 else '2f5b60'
            dr.polygon([proj(i, j), proj(i + 1, j), proj(i + 1, j + 1), proj(i, j + 1)], fill=rgb(c))
    # Painted aisle lines and a hatched walkway.
    line = lambda a, b, c, w=.07: dr.polygon([proj(a[0], a[1]), proj(b[0], b[1]), proj(b[0] + w * (b[1] == a[1]) * 0 + (0 if b[0] != a[0] else w), b[1] + (w if b[0] != a[0] else 0)), proj(a[0] + (0 if b[0] != a[0] else w), a[1] + (w if b[0] != a[0] else 0))], fill=rgb(c))
    line((0.4, 4.5), (N - .4, 4.5), BUTTER)
    line((6.5, 0.4), (6.5, M - .4), BUTTER)
    for k in range(10):
        a = 7.0 + k * .45
        dr.polygon([proj(a, 5.3), proj(a + .2, 5.3), proj(a + .2 + .2, 6.3), proj(a + .2, 6.3)], fill=rgb(TANGERINE))
    # Back walls: a cutaway with window slots.
    wall = Iso()
    wall.box(-.35, -.35, N + .35, .35, 3.0, '244a50', z=0, top=rgb('34666b'))
    wall.box(-.35, -.35, .35, M + .35, 3.0, '1c3b41', z=0, top=rgb('2b565b'))
    wall.draw(dr, proj)
    for i in range(1, N - 1, 3):  # lit windows on the long wall
        dr.polygon([proj(i + .2, 0, 2.2), proj(i + 1.8, 0, 2.2), proj(i + 1.8, 0, 1.2), proj(i + .2, 0, 1.2)], fill=rgb('86d8c8'))
    # Scene objects, painter-sorted.
    s = Iso()
    # Conveyor: three belts with copper rails and teal products riding on them.
    for (x, y, w, d) in [(1, 2, 8, 1), (8, 3, 1, 4), (4, 6, 4, 1)]:
        k = s.box(x, y, w, d, .35, '3a4a50')
        if w > d:
            s.box(x, y, w, .1, .18, TANGERINE, z=.35, on=k); s.box(x, y + d - .1, w, .1, .18, TANGERINE, z=.35, on=k)
        else:
            s.box(x, y, .1, d, .18, TANGERINE, z=.35, on=k); s.box(x + w - .1, y, .1, d, .18, TANGERINE, z=.35, on=k)
    belts = [(2, 2.2, 0), (4.4, 2.2, 0), (6.8, 2.2, 0), (8.2, 3.6, 1), (8.2, 5.4, 1), (6.0, 6.2, 2)]
    keys = [s.items[i][0] for i in (0, 0, 0, 3, 3, 6)]
    for (x, y, _), k in zip(belts, keys):
        s.box(x, y, .6, .6, .6, TEAL, z=.35, top=shade(TEAL, 1.45), on=k + 1)
    # Machines: a press with a stack light, a bench, a packer, a coral cell and a tall cabinet.
    k = s.box(3.5, 0.3, 1.9, 1.3, 1.6, TEAL_DARK)
    s.box(3.7, 0.5, 1.5, .9, .3, TANGERINE, z=1.6, on=k)
    s.box(4.4, 0.7, .14, .14, .9, '20363b', z=1.9, on=k)
    s.box(4.34, 0.64, .26, .26, .26, LEAF, z=2.8, top=shade(LEAF, 1.4), on=k)
    s.box(6.0, 0.4, 1.5, 1.1, 1.1, STONE)
    k = s.box(9.8, 0.8, 1.8, 2.2, 1.9, CORAL)
    s.box(10.0, 1.0, 1.3, .5, .25, CREAM, z=1.9, on=k)
    s.box(11.3, 1.2, .14, .14, .8, '20363b', z=1.9, on=k)
    s.box(11.24, 1.14, .26, .26, .26, BUTTER, z=2.7, top=shade(BUTTER, 1.4), on=k)
    s.box(9.6, 5.0, 2.0, 1.6, 1.2, BUTTER)
    s.box(1.0, 4.4, 1.6, 1.5, 2.3, '3e8f86')
    # Pallets with crates.
    for (x, y) in [(5.0, 7.5), (6.3, 7.5), (10.2, 7.4)]:
        k = s.box(x, y, 1.0, 1.0, .18, '9b7b4f')
        s.box(x + .1, y + .1, .8, .8, .6, 'c99a5e', z=.18, on=k)
    s.draw(dr, proj)
    # A figure or two: capsule body and round head, in the game's crew colours.
    for (x, y, c) in [(4.0, 4.0, TANGERINE), (7.2, 3.6, TEAL)]:
        px, py = proj(x, y)
        dr.ellipse([px - 14 * S, py - 8 * S, px + 14 * S, py + 8 * S], fill=(0, 0, 0, 90))
        dr.rounded_rectangle([px - 10 * S, py - 52 * S, px + 10 * S, py - 4 * S], 9 * S, fill=rgb(c))
        dr.ellipse([px - 9 * S, py - 72 * S, px + 9 * S, py - 54 * S], fill=rgb('f3d3b5'))
    # Fine grain, then a vignette so the left stays calm behind the menu card.
    grain = Image.effect_noise(img.size, 12).convert('RGBA')
    img = Image.blend(img, Image.composite(grain, img, Image.new('L', img.size, 255)), .03)
    vig = Image.new('L', img.size, 0)
    vd = ImageDraw.Draw(vig)
    for x in range(0, int(W * S * .45), 4):
        vd.rectangle([x, 0, x + 4, H * S], fill=int(200 * (1 - x / (W * S * .45)) ** 1.5))
    img.paste(Image.new('RGBA', img.size, rgb('0a171c') + (255,)), (0, 0), vig)
    return img.convert('RGB').resize((W, H), Image.LANCZOS)


def main():
    out = ROOT / 'Art'
    (out / 'Brand').mkdir(exist_ok=True)
    icon = make_icon()
    icon.save(out / 'Brand/icon.png')
    icon.save(out / 'Brand/icon.ico', sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    wm = make_wordmark()
    wm.save(out / 'Brand/wordmark.png')
    make_splash(wm).save(out / 'Brand/splash.png')
    make_backdrop().save(out / 'Menu/backdrop.webp', quality=88, method=6)


if __name__ == '__main__':
    main()
