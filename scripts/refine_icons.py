#!/usr/bin/env python3
"""
goomui: turn a tHotBar-style icon pack (96 px tiles with a name strip baked in) into square art-only icons for
goomui's hotbars, which draw their own name, key and cost.

Per 96 px tile:
  * the name strip is found (the translucent white line across the tile) and dropped, with the tile's frame
  * the art above it is cropped to a square around its centre
  * the tier chip (II, I, G, ...: a box with a white outline, right side of the art) is moved into the
    bottom-right corner, so Haste and Haste II still differ
  * a coloured frame (relic / mythic / SP / skillchain level) is kept as a thin border
  * written as 80 x 80 PNG under the same folder and name (goomui reads 96 px icons as tiles with a strip;
    80 px are drawn whole)
Other sizes (64 px vector tiles, misc pictures) are copied as they are; a 96 px tile without a strip is resized whole.
Skillchain tiles keep their full width (the element pips span it): fitted into the square, not cropped.

usage: python3 refine_icons.py <pack resources folder> <out folder>
       then copy the out folder's abilities, spells, weaponskills, misc, skillchains into
       Ashita/config/addons/goomui/icons/
Needs Pillow.
"""
import os
import shutil
import sys

from PIL import Image, ImageDraw

OUT = 80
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


def refine(src, folder):
    im = Image.open(src).convert('RGBA')
    w, h = im.size
    if w != 96 or h != 96:
        return None
    s = strip_top(im)
    if s is None:
        # a 96 px tile with no strip (its label is part of the picture): kept whole, at 80 px
        return im.resize((OUT, OUT), Image.LANCZOS)
    border = border_colour(im, s)
    inset = 8
    top, bot = inset, s - 1
    side = bot - top
    if folder == 'skillchains':
        art = im.crop((3, 2, w - 3, bot))
        sq = Image.new('RGBA', (art.width, art.width), (16, 18, 22, 255))
        sq.paste(art, (0, (art.width - art.height) // 2), art)
        out = sq.resize((OUT, OUT), Image.LANCZOS)
    else:
        chip = find_chip(im, s)
        c = None
        if chip is not None:
            # lift the chip out, blank where it was (the crop would keep half of it), put it back flush right
            c = im.crop(chip)
            im = im.copy()
            ImageDraw.Draw(im).rectangle((chip[0], chip[1], chip[2] - 1, chip[3] - 1), fill=(5, 7, 11, 255))
        x0 = (w - side) // 2
        out = im.crop((x0, top, x0 + side, bot)).resize((OUT, OUT), Image.LANCZOS)
        if c is not None:
            k = min(OUT / side, (OUT - 2) / c.width)   # wide chips (LGHT, WATRAoE) fit the tile
            c = c.resize((max(1, round(c.width * k)), max(1, round(c.height * k))), Image.LANCZOS)
            cy = max(0, min(OUT - c.height, round((chip[1] - top) * OUT / side)))
            # cover the blanked strip fully: right-aligned, as wide as what is left of the blank inside the crop
            bx = max(0, round((chip[0] - x0) * OUT / side))
            out.paste(Image.new('RGBA', (OUT - bx, c.height), (5, 7, 11, 255)), (bx, cy))
            out.alpha_composite(c, (OUT - c.width, cy))
    r = OUT // 9
    if border is not None:
        d = ImageDraw.Draw(out)
        d.rounded_rectangle((0, 0, OUT - 1, OUT - 1), r, outline=border + (255,), width=max(2, OUT // 26))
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
