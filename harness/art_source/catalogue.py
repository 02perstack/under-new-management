"""Paints the build catalogue's paper, desk, leather and desk-clutter textures.

Run from the project root: python harness/art_source/catalogue.py (needs Pillow and NumPy).
Everything is drawn from numbers with a fixed seed, so the outputs are reproducible.
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = Path('Art/Catalogue')
RNG = np.random.default_rng(1924)


def noise(width, height, cell_x, cell_y=None):
    """Smooth value noise in -1..1."""
    cell_y = cell_y or cell_x
    small = RNG.random((max(2, height // cell_y + 2), max(2, width // cell_x + 2))).astype(np.float32)
    image = Image.fromarray(small, 'F').resize((width, height), Image.BICUBIC)
    return np.asarray(image) * 2.0 - 1.0


def rgb(base, width, height):
    return np.ones((height, width, 3), np.float32) * np.array(base, np.float32)


def save(array, name, quality=88):
    image = Image.fromarray(np.clip(array, 0, 255).astype(np.uint8))
    if name.endswith('.jpg'):
        image.save(OUT / name, quality=quality, optimize=True)
    else:
        image.save(OUT / name, optimize=True)


def paper(width, height, base):
    page = rgb(base, width, height)
    grain = noise(width, height, 2) * 4 + noise(width, height, 7) * 2.5 + noise(width, height, 1) * 2
    page += grain[..., None]
    # Uneven yellowing: broad warm patches that take more blue than red.
    age = np.clip(noise(width, height, 190) * 0.6 + noise(width, height, 60) * 0.4, 0, 1)
    page -= age[..., None] * np.array([3, 7, 15], np.float32)
    # Short fibres.
    fibres = Image.new('L', (width, height), 0)
    pen = ImageDraw.Draw(fibres)
    for _ in range(width * height // 900):
        x, y = RNG.random() * width, RNG.random() * height
        angle, length = RNG.random() * 6.283, 3 + RNG.random() * 9
        pen.line([x, y, x + np.cos(angle) * length, y + np.sin(angle) * length], fill=int(40 + RNG.random() * 80))
    page -= np.asarray(fibres, np.float32)[..., None] / 255 * np.array([26, 30, 34], np.float32)
    return page


def browned_edges(page, strength=1.0, reach=70.0):
    height, width = page.shape[:2]
    x = np.arange(width, dtype=np.float32)
    y = np.arange(height, dtype=np.float32)
    edge = np.minimum.outer(np.minimum(y, height - 1 - y), np.minimum(x, width - 1 - x))
    edge = edge + noise(width, height, 23) * 9
    burn = np.clip(1 - edge / reach, 0, 1) ** 2 * strength
    page -= burn[..., None] * np.array([38, 58, 82], np.float32)
    return page


def foxing(page, count):
    height, width = page.shape[:2]
    spots = Image.new('L', (width, height), 0)
    pen = ImageDraw.Draw(spots)
    for _ in range(count):
        x, y, r = RNG.random() * width, RNG.random() * height, 0.6 + RNG.random() ** 3 * 4
        pen.ellipse([x - r, y - r, x + r, y + r], fill=int(60 + RNG.random() * 120))
    soft = np.asarray(spots.filter(ImageFilter.GaussianBlur(0.9)), np.float32) / 255
    page -= soft[..., None] * np.array([70, 105, 130], np.float32)
    return page


def spread():
    width, height = 1600, 1200
    page = foxing(browned_edges(paper(width, height, (246, 238, 218)), 0.9), 420)
    x = np.arange(width, dtype=np.float32) - width / 2
    # Each leaf rolls down into the binding, with a lit crown beside the fold.
    valley = np.exp(-(x / 46.0) ** 2) * 0.34 + np.exp(-(x / 9.0) ** 2) * 0.28
    crown = np.exp(-((np.abs(x) - 120) / 60.0) ** 2) * 9
    outer = np.clip((np.abs(x) - width * 0.40) / (width * 0.10), 0, 1) ** 2 * 10
    page = page * (1 - valley[None, :, None]) + (crown - outer)[None, :, None]
    save(page, 'spread.jpg', 86)


def slip():
    page = foxing(browned_edges(paper(560, 1200, (236, 219, 180)), 0.8, 46), 90)
    save(page, 'slip.jpg', 86)


def desk():
    width, height = 1600, 1000
    board_h = 190
    wood = rgb((72, 46, 31), width, height)
    for top in range(0, height, board_h):
        rows = slice(top, min(height, top + board_h))
        tall = rows.stop - rows.start
        grain = noise(width, tall, 260, 3) * 13 + noise(width, tall, 90, 9) * 7 + noise(width, tall, 7, 2) * 3
        warp = noise(width, tall, 300, 60)
        ys = np.arange(tall, dtype=np.float32)[:, None]
        rings = np.sin((ys + warp * 34) / 6.0) ** 8 * 11
        wood[rows] += (grain - rings + RNG.random() * 14 - 7)[..., None] * np.array([1.0, 0.75, 0.55], np.float32)
        wood[top:top + 3] *= 0.45
        wood[top + 3:top + 5] += 14
    xs = np.linspace(-1, 1, width)[None, :]
    ys = np.linspace(-1, 1, height)[:, None]
    lamp = 1.16 - 0.55 * np.clip((xs + 0.15) ** 2 * 0.6 + (ys + 0.3) ** 2 * 0.7, 0, 1)
    save(wood * lamp[..., None], 'desk.jpg', 84)


def leather():
    """Teal book cloth: a plain weave with slubs, in the game's teal."""
    size = 256
    cloth = rgb((31, 90, 85), size, size)
    x = np.arange(size, dtype=np.float32)
    warp = np.sin(x[None, :] * 2.0 * np.pi / 4.0) * 7
    weft = np.sin(x[:, None] * 2.0 * np.pi / 4.0) * 7
    cloth += (warp + weft + noise(size, size, 3) * 6 + noise(size, size, 40) * 7)[..., None] * np.array([0.7, 1.0, 1.0], np.float32)
    save(cloth, 'leather.jpg', 90)


def stain():
    size = 640
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    dx, dy = x - size / 2, y - size / 2
    radius = np.hypot(dx, dy)
    angle = np.arctan2(dy, dx)
    wobble = sum(np.sin(angle * k + RNG.random() * 6) * a for k, a in ((2, 4.0), (5, 2.2), (11, 1.0)))
    ring = radius - (230 + wobble) + noise(size, size, 14) * 4
    weight = 0.55 + 0.45 * np.sin(angle * 1.0 + 2.2) + noise(size, size, 40) * 0.25
    alpha = np.exp(-((ring + 3) / 4.0) ** 2) * 0.75 * weight          # dried rim
    alpha += np.exp(-((ring + 16) / 17.0) ** 2) * 0.22 * weight       # body of the ring
    alpha += (ring < 0) * (0.05 + np.clip(noise(size, size, 50), 0, 1) * 0.07)
    for _ in range(26):
        a, d = RNG.random() * 6.283, 250 + RNG.random() * 60
        r = 1.5 + RNG.random() ** 3 * 11
        drop = np.hypot(dx - np.cos(a) * d, dy - np.sin(a) * d)
        alpha += np.clip(1 - (drop - r), 0, 1) * 0.35
    rgba = np.zeros((size, size, 4), np.float32)
    rgba[..., :3] = (112, 68, 28)
    rgba[..., 3] = np.clip(alpha, 0, 0.8) * 255
    save(rgba, 'stain.png')


def curl():
    """Bottom-right corner lifted and folded over; drawn mirrored for the left page."""
    s = 4
    size = 120 * s
    shadow = Image.new('L', (size, size), 0)
    ImageDraw.Draw(shadow).polygon([(10 * s, size), (size, 8 * s), (size, size)], fill=150)
    shadow = shadow.filter(ImageFilter.GaussianBlur(6 * s))
    image = Image.new('RGBA', (size, size), (70, 45, 28, 0))
    image.putalpha(shadow)
    # What shows underneath the lifted corner: the next leaf, in shade.
    under = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    ImageDraw.Draw(under).polygon([(22 * s, size), (size, 20 * s), (size, size)], fill=(188, 169, 134, 255))
    image.alpha_composite(under)
    # The back of the leaf, lit along the fold.
    edge = [(22 * s, size)]
    for step in range(1, 24):
        t = step / 24
        edge.append(((22 * (1 - t) ** 2 + 2 * t * (1 - t) * 24 + t * t * 34) * s,
                     (120 * (1 - t) ** 2 + 2 * t * (1 - t) * 56 + t * t * 34) * s))
    for step in range(1, 25):
        t = step / 24
        edge.append(((34 * (1 - t) ** 2 + 2 * t * (1 - t) * 58 + t * t * 120) * s,
                     (34 * (1 - t) ** 2 + 2 * t * (1 - t) * 30 + t * t * 20) * s))
    mask = Image.new('L', (size, size), 0)
    ImageDraw.Draw(mask).polygon(edge, fill=255)
    cast = mask.filter(ImageFilter.GaussianBlur(4 * s)).point(lambda v: v * 0.45)
    dark = Image.new('RGBA', (size, size), (60, 38, 22, 0))
    dark.putalpha(cast)
    image.alpha_composite(dark, (-3 * s, -1 * s))
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    along = np.clip((x + y - 140 * s) / (80 * s), -1, 1)
    flap = np.zeros((size, size, 4), np.float32)
    flap[..., :3] = np.array([250, 242, 220], np.float32) - np.clip(along, 0, 1)[..., None] * np.array([52, 56, 62], np.float32)
    flap[..., 3] = np.asarray(mask, np.float32)
    image.alpha_composite(Image.fromarray(np.clip(flap, 0, 255).astype(np.uint8), 'RGBA'))
    ImageDraw.Draw(image).line(edge + [edge[0]], fill=(110, 82, 52, 190), width=s)
    image.resize((120, 120), Image.LANCZOS).save(OUT / 'curl.png', optimize=True)


def paperclip():
    s = 6
    width, height = 44 * s, 110 * s
    mask = Image.new('L', (width, height), 0)
    pen = ImageDraw.Draw(mask)
    wire = 5 * s

    def loop(left, right, top, bottom):
        r = (right - left) / 2
        pen.arc([left, top, right, top + 2 * r], 180, 360, fill=255, width=wire)
        pen.arc([left, bottom - 2 * r, right, bottom], 0, 180, fill=255, width=wire)
        pen.line([left + wire / 2, top + r, left + wire / 2, bottom - r], fill=255, width=wire)
        pen.line([right - wire / 2, top + r, right - wire / 2, bottom - r], fill=255, width=wire)

    loop(6 * s, 38 * s, 4 * s, 104 * s)
    loop(14 * s, 32 * s, 22 * s, 90 * s)
    x = np.linspace(0, 1, width)[None, :]
    y = np.linspace(0, 1, height)[:, None]
    shine = 130 + 80 * np.sin((x * 3.4 + y * 1.3) * 3.14159) ** 2
    steel = np.dstack([shine, shine + 3, shine + 10, np.ones_like(shine) * 255]).astype(np.uint8)
    clip = Image.fromarray(steel, 'RGBA')
    clip.putalpha(mask)
    shadow = Image.new('RGBA', (width, height), (40, 26, 14, 0))
    shadow.putalpha(mask.filter(ImageFilter.GaussianBlur(2 * s)).point(lambda v: v * 0.45))
    canvas = Image.new('RGBA', (width, height), (0, 0, 0, 0))
    canvas.alpha_composite(shadow, (2 * s, 3 * s))
    canvas.alpha_composite(clip)
    canvas.resize((44, 110), Image.LANCZOS).save(OUT / 'paperclip.png', optimize=True)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (spread, slip, desk, leather, stain, curl, paperclip):
        make()
    print('painted', ', '.join(sorted(p.name for p in OUT.iterdir() if p.suffix != '.import')))
