#!/usr/bin/env python3
"""
goomui: turn a tHotBar-style icon pack (96 px tiles with a name strip baked in) into square art-only icons for
goomui's hotbars, which draw their own name, tier (II, G, ...), key and cost in its own font.

Per 96 px tile:
  * the name strip is found (the translucent white line across the tile) and dropped, with the tile's frame
  * the tier chip (II, I, G, ...: a dark box with a white outline) is painted out (filled from the art around it);
    goomui draws the tier itself, readable at any size
  * the whole width of the art is kept (no zoom): it is centred in the square, a blurred, darker copy of the
    art fills above and below it
  * a coloured frame (relic / mythic / SP / skillchain level) is kept as a thin border
  * written at 64 x 64 (downscaled here with Lanczos, lightly sharpened: crisper than the game scaling it)
goomui reads 96 px icons as tiles with a strip; these are drawn whole.
64 px pictures in spells / abilities with a tier numeral in a dark corner box: the box is painted out.
Other sizes (64 px vector tiles, misc pictures) are copied as they are; a 96 px tile without a strip is resized whole.

usage: python3 refine_icons.py <pack resources folder> <out folder>
       then copy the out folder's abilities, spells, weaponskills, misc, skillchains into
       Ashita/config/addons/goomui/icons/ (or zip them under goomui/icons/ and extract into Ashita/config/addons/)
Needs Pillow and numpy.
"""
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = 64
FEATHER = 3   # px (at 80) of soft edge between the art and the blurred fill
FOLDERS = ('abilities', 'spells', 'weaponskills', 'misc', 'skillchains')


def lum(p):
    return (p[0] + p[1] + p[2]) / 3


def strip_top(im):
    """First row of the translucent white line on top of the name strip (None if the tile has none)."""
    w, h = im.size
    best, best_y = 0, None
    for y in range(int(h * 0.55), int(h * 0.88)):
        n = 0
        for x in range(w):
            r, g, b, a = im.getpixel((x, y))
            if 90 < a < 180 and r > 240 and g > 240 and b > 240:   # the strip's top line: translucent white
                n += 1
        if n > best:
            best, best_y = n, y
        if best >= w * 0.6:
            break
    return best_y if best >= w * 0.6 else None


def border_colour(im, s):
    """The frame's colour when it is a drawn border (opaque and bright), else None."""
    pts = [(3, s // 2), (4, s // 2), (im.size[0] - 4, s // 2), (im.size[0] // 2, 3), (im.size[0] // 2, 4)]
    cols = []
    for p in pts:
        r, g, b, a = im.getpixel(p)
        if a > 200 and lum((r, g, b)) > 110:
            cols.append((r, g, b))
    if len(cols) < 4:
        return None
    cols.sort(key=lum)
    return cols[len(cols) // 2]


def find_chip(im, s):
    """Bounding box of the tier chip (II, I, G, LGHT2, ...). Its fill is one exact colour, (5, 7, 11) at alpha 235,
    which the opaque art never has; the box is that fill plus the white outline (3 px) around it."""
    w = im.size[0]
    fill = set()
    for y in range(s):
        for x in range(w):
            r, g, b, a = im.getpixel((x, y))
            if 228 <= a <= 242 and r < 16 and g < 16 and b < 20:
                fill.add((x, y))
    # the largest connected patch of fill (the chip; the digits inside it are holes, not breaks)
    best, seen = [], set()
    for p in fill:
        if p in seen:
            continue
        comp, stack = [], [p]
        seen.add(p)
        while stack:
            q = stack.pop()
            comp.append(q)
            for d in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                nb = (q[0] + d[0], q[1] + d[1])
                if nb in fill and nb not in seen:
                    seen.add(nb)
                    stack.append(nb)
        if len(comp) > len(best):
            best = comp
    if len(best) < 40:
        return None
    x0, x1 = min(p[0] for p in best), max(p[0] for p in best)
    y0, y1 = min(p[1] for p in best), max(p[1] for p in best)
    if x1 - x0 < 8 or y1 - y0 < 6 or x1 < w * 0.6 or y1 - y0 > 28 or x1 - x0 > 72:   # a chip, not dark art
        return None
    return (max(0, x0 - 3), max(0, y0 - 3), min(w, x1 + 4), min(s, y1 + 4))


def rounded_mask(size, r):
    m = Image.new('L', (size, size), 0)
    ImageDraw.Draw(m).rounded_rectangle((0, 0, size - 1, size - 1), r, fill=255)
    return m


def inpaint(art, box):
    """Fill box (x0, y0, x1, y1, art coordinates) from the pixels around it: repeated neighbour averaging."""
    a = np.asarray(art.convert('RGB'), dtype=np.float64).copy()
    h, w = a.shape[:2]
    x0, y0, x1, y1 = max(0, box[0]), max(0, box[1]), min(w, box[2]), min(h, box[3])
    if x1 <= x0 or y1 <= y0:
        return art
    m = np.zeros((h, w), dtype=bool)
    m[y0:y1, x0:x1] = True
    # start: a blend from the row above the box to the row below it (or the nearest of them), then smooth
    above = a[y0 - 1, x0:x1] if y0 > 0 else None
    below = a[y1, x0:x1] if y1 < h else None
    for y in range(y0, y1):
        if above is not None and below is not None:
            f = (y - y0 + 1) / (y1 - y0 + 1)
            a[y, x0:x1] = above * (1 - f) + below * f
        else:
            a[y, x0:x1] = above if above is not None else below
    for _ in range(150):
        p = np.pad(a, ((1, 1), (1, 1), (0, 0)), mode='edge')
        avg = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:]) / 4
        a[m] = avg[m]
    out = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), 'RGB').convert('RGBA')
    al = np.asarray(art.getchannel('A')).copy()
    al[m] = 255   # the chip was translucent: the filled art is not
    out.putalpha(Image.fromarray(al, 'L'))
    return out


def fit_square(art):
    """The whole art centred in a square, a blurred darker copy of it filling the rest."""
    side = max(art.size)
    k = side / min(art.size)
    bg = art.resize((round(art.width * k), round(art.height * k)), Image.LANCZOS)
    bg = bg.crop(((bg.width - side) // 2, (bg.height - side) // 2, (bg.width - side) // 2 + side,
                  (bg.height - side) // 2 + side))
    bg = bg.filter(ImageFilter.GaussianBlur(side / 14))
    bg = Image.blend(Image.new('RGBA', bg.size, (8, 10, 14, 255)), bg, 0.55)
    fg = art.copy()
    # feathered edges where the art meets the fill
    alpha = np.asarray(fg.getchannel('A'), dtype=np.float64).copy()
    if art.height < side:
        for i in range(FEATHER):
            f = (i + 1) / (FEATHER + 1)
            alpha[i, :] *= f
            alpha[-1 - i, :] *= f
    if art.width < side:
        for i in range(FEATHER):
            f = (i + 1) / (FEATHER + 1)
            alpha[:, i] *= f
            alpha[:, -1 - i] *= f
    fg.putalpha(Image.fromarray(alpha.astype(np.uint8), 'L'))
    bg.alpha_composite(fg, ((side - art.width) // 2, (side - art.height) // 2))
    return bg


def find_corner_chip(im):
    """64 px pictures with a tier numeral (white, dark outline) in the bottom right corner: its box (x0, y0, x1, y1)
    padded by its outline, or None. The white pixels there count as a numeral when at least 10 and the ring round
    them is mostly dark (art highlights sit on bright art)."""
    a = np.asarray(im, dtype=np.int16)
    h, w = a.shape[:2]
    op = a[..., 3] > 100
    dark = op & (a[..., :3].max(axis=2) < 60)
    white = op & (a[..., :3].min(axis=2) > 170)
    white[: int(h * 0.6), :] = False
    white[:, : int(w * 0.6)] = False
    if white.sum() < 10:
        return None
    grow = white.copy()
    for _ in range(2):
        p = np.pad(grow, 1)
        grow = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
    ring = grow & ~white & op
    if ring.sum() == 0 or (dark & ring).sum() / ring.sum() < 0.45:
        return None
    ys, xs = np.nonzero(white)
    return max(0, int(xs.min()) - 3), max(0, int(ys.min()) - 3), min(w, int(xs.max()) + 4), min(h, int(ys.max()) + 4)


def refine(src, folder):
    im = Image.open(src).convert('RGBA')
    w, h = im.size
    if w == 64 and h == 64 and folder in ('spells', 'abilities'):
        # legacy picture with its tier numeral baked in a corner box: painted out (goomui draws the tier)
        chip = find_corner_chip(im)
        return inpaint(im, chip) if chip is not None else None
    if w != 96 or h != 96:
        return None
    s = strip_top(im)
    if s is None:
        # a 96 px tile with no strip (its label is part of the picture): kept whole
        return im.resize((OUT, OUT), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.0, 60, 2))
    border = border_colour(im, s)
    if folder == 'skillchains':
        box = (3, 2, w - 3, s - 1)          # the element pips sit near the top edge
        chip = None
    else:
        box = (8, 8, w - 8, s - 1)
        chip = find_chip(im, s)
    art = im.crop(box)
    if chip is not None:
        art = inpaint(art, (chip[0] - box[0], chip[1] - box[1], chip[2] - box[0], chip[3] - box[1]))
    sq = fit_square(art)
    out = sq.resize((OUT, OUT), Image.LANCZOS).filter(ImageFilter.UnsharpMask(1.0, 60, 2))
    r = OUT // 9
    if border is not None:
        d = ImageDraw.Draw(out)
        d.rounded_rectangle((0, 0, OUT - 1, OUT - 1), r, outline=border + (255,), width=2)
    out.putalpha(Image.composite(out.getchannel('A'), Image.new('L', out.size, 0), rounded_mask(OUT, r)))
    return out


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(1)
    src_root, out_root = sys.argv[1], sys.argv[2]
    stats = {}
    for folder in FOLDERS:
        sd = os.path.join(src_root, folder)
        if not os.path.isdir(sd):
            continue
        od = os.path.join(out_root, folder)
        os.makedirs(od, exist_ok=True)
        n = c = 0
        for f in sorted(os.listdir(sd)):
            if not f.lower().endswith('.png'):
                continue
            src, dst = os.path.join(sd, f), os.path.join(od, f)
            r = refine(src, folder)
            if r is None:
                shutil.copyfile(src, dst)
                c += 1
            else:
                r.save(dst, optimize=True)
                n += 1
        stats[folder] = (n, c)
    for k, (n, c) in stats.items():
        print('%-13s refined %4d  copied %4d' % (k, n, c))


if __name__ == '__main__':
    main()
