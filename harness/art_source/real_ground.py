"""Make the repeating ground pictures of the realistic floor from two Poly Haven scans (CC0; see Art/PROVENANCE.md).

One picture covers 8 x 8 m seen from above; the game lays it on the floor's diamond.
usage: python real_ground.py CONCRETE_JPG ASPHALT_JPG OUT_DIR
"""
import os, sys
import numpy as np
from PIL import Image

N = 1024


def soft(cells, seed):
    """Smooth noise from 0 to 1 that repeats across the picture."""
    r = np.random.default_rng(seed); out, total, size = 0, 0, 1.0
    for octave in range(4):
        n = cells * 2 ** octave; g = np.pad(r.random((n, n)), 2, mode='wrap')
        i = Image.fromarray((g * 255).astype('uint8')).resize(((n + 4) * N // n,) * 2, Image.BICUBIC); k = 2 * N // n
        out = out + np.asarray(i, float)[k:k + N, k:k + N] / 255 * size; total += size; size *= .5
    return (out / total)[..., None]


def scan(path, times):
    s = N // times; i = Image.open(path).convert('RGB').resize((s, s), Image.LANCZOS)
    return np.tile(np.asarray(i, float) / 255, (times, times, 1))


def save(a, path): Image.fromarray((np.clip(a, 0, 1) * 255).astype('uint8')).save(path, quality=88)


def main(concrete, asphalt, out):
    c = scan(concrete, 2); c = np.clip((c - c.mean()) * 1.25 + c.mean(), 0, 1); grey = c.mean(2, keepdims=True); c = grey + (c - grey) * .6
    c = c / c.mean() * np.array([.545, .535, .51]) * (1.06 - .12 * soft(3, 1))
    # Stains and traffic wear are a second, much larger picture over the first, so no mark comes back every few steps.
    dark = np.clip((soft(5, 2) - .56) * 4, 0, 1) * soft(9, 5) * .55 + np.clip((soft(3, 11) - .5) * 2.2, 0, 1) * .16; wear = np.zeros((N, N, 4)); wear[..., :3] = (.10, .085, .07); wear[..., 3:] = dark; Image.fromarray((np.clip(wear, 0, 1) * 255).astype('uint8')).save(os.path.join(out, 'ground_wear.webp'), quality=80, exact=True)
    # A tile people walk on: a darker, smoother middle with a ragged edge, so tiles side by side make one line.
    n = 256; g = np.linspace(-1, 1, n); r = np.hypot(*np.meshgrid(g, g)); rough = soft(6, 21)[:n, :n].squeeze(); body = np.clip((1 - r) * 1.5 + (rough - .5) * .5, 0, 1) * np.clip((1 - r) * 5, 0, 1); q = np.zeros((n, n, 4)); q[..., :3] = (.17, .155, .135); q[..., 3] = body * np.clip(.10 + 1.5 * (soft(18, 33)[:n, :n].squeeze() - .34), .05, .5); Image.fromarray((np.clip(q, 0, 1) * 255).astype('uint8')).save(os.path.join(out, 'ground_path.webp'), quality=80, exact=True)
    # Sun through a window of two by two panes, soft at the edges.
    n = 128; g = np.linspace(0, 1, n); f = np.clip(np.minimum(g, 1 - g) / .10, 0, 1) * (1 - .75 * np.exp(-((g - .5) / .035) ** 2)); q = np.ones((n, n, 4)); q[..., 3] = np.outer(f, f); Image.fromarray((q * 255).astype('uint8')).save(os.path.join(out, 'light_pane.webp'), quality=85, exact=True)
    joint = np.ones((N, N))
    for k in (0, N // 2):  # a sawn joint every 4 m
        for d, v in ((-2, .82), (-1, .5), (0, .42), (1, .55), (2, .86)):
            joint[(k + d) % N, :] = np.minimum(joint[(k + d) % N, :], v); joint[:, (k + d) % N] = np.minimum(joint[:, (k + d) % N], v)
    save(c * joint[..., None], os.path.join(out, 'ground_concrete.webp'))
    # The scan has a long crack that would repeat in rows: take the clean strip between the cracks and mirror it into a square.
    i = Image.open(asphalt).convert('RGB'); w = i.width; strip = np.asarray(i.crop((int(w * .17), int(w * .06), int(w * .47), int(w * .36))).resize((N // 4, N // 4), Image.LANCZOS), float) / 255
    a = np.concatenate([strip, strip[:, ::-1]], 1); a = np.tile(np.concatenate([a, a[::-1]], 0), (2, 2, 1)); a = a.mean() + (a - a.mean()) * .8
    save(a / a.mean() * np.array([.30, .305, .31]) * (1.15 - .32 * soft(3, 7)), os.path.join(out, 'ground_asphalt.webp'))


main(*sys.argv[1:4])
