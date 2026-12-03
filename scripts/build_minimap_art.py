"""Builds assets/minimap: Remapster's full colour art for the maps its DATs keep at 8 bits (256 colours, dithered).

    python -I scripts/build_minimap_art.py <Remapster clone> <out dir>

Reads the clone's HEAD (git show, so a blobless clone works): scripts/dats.json (zone, floor -> the map DATs it
replaces, type 2 = 8-bit palette) and minimaps/ffxidb/<zone>_<floor>.png (2048 x 2048, RGB or RGBA).

For every 8-bit map with an ffxidb picture it writes:
  <zone>_<floor>.jpgs the picture moved SHIFT px right, as JPEG strips STRIP rows high (quality 70, 4:2:0, baseline:
                      D3DX reads them): goomui reads a strip or two per frame, so a map loads over a few frames with
                      no long one.
  <mask>.msk          a picture's alpha (its torn paper edge), moved the same; pictures sharing one share the file.
  index.lua           DAT path -> { picture, mask or nil }, read by modules/minimap.lua.
  NOTICES.txt, LICENSE.txt (Remapster's CC BY-SA 4.0).

SHIFT: the ffxidb pictures sit 4 px left of the same art in Remapster's 2048 DATs, the image the game's own map window
draws on the map table's frame (phase correlation on all 99 pairs: 4 px at 2048, 0 down; after the move the residual
is at most 0.01 px either way, on all 99). The DATs have 7 dark columns at the left and none at the
right, the pictures 3 and 4. Moved columns are filled with a copy of the first one.

.jpgs: 'GJPS', u16 width, u16 height, u16 strips, u16 strip height; strips x u32 length; then the strips' JPEG files,
top to bottom.
.msk: 'GMSK', u16 width, u16 height, u32 spans; spans x (u16 y, u16 x, u16 length); then the alpha bytes of every
span in order. Pixels outside the spans are opaque.
"""
import sys, os, io, json, subprocess, hashlib, datetime, textwrap
import numpy as np
from PIL import Image

SHIFT, QUALITY, SIZE, STRIP = 4, 70, 2048, 128
RM, OUT = sys.argv[1], sys.argv[2]


def show(path):
    r = subprocess.run(['git', '-C', RM, 'show', 'HEAD:' + path], capture_output=True)
    if r.returncode != 0:
        raise SystemExit('cannot read %s: %s' % (path, r.stderr.decode(errors='replace')))
    return r.stdout


def shift(a):
    o = np.empty_like(a)
    o[:, SHIFT:] = a[:, :a.shape[1] - SHIFT]
    o[:, :SHIFT] = a[:, :1]
    return o


def msk(alpha):
    h, w = alpha.shape
    spans, data = [], []
    for y in range(h):
        row = alpha[y]
        idx = np.nonzero(row < 255)[0]
        if len(idx) == 0:
            continue
        cuts = np.nonzero(np.diff(idx) > 1)[0]
        starts = np.concatenate(([idx[0]], idx[cuts + 1]))
        ends = np.concatenate((idx[cuts], [idx[-1]]))
        for s, e in zip(starts, ends):
            spans.append((y, int(s), int(e - s + 1)))
            data.append(row[s:e + 1].tobytes())
    head = b'GMSK' + np.array([w, h], '<u2').tobytes() + np.array([len(spans)], '<u4').tobytes()
    return head + np.array(spans, '<u2').tobytes() + b''.join(data)


def jpgs(rgb):
    h, w = rgb.shape[:2]
    parts = []
    for y in range(0, h, STRIP):
        b = io.BytesIO()
        Image.fromarray(rgb[y:y + STRIP]).save(b, 'JPEG', quality=QUALITY, subsampling=2, optimize=True,
                                               progressive=False)
        parts.append(b.getvalue())
    head = b'GJPS' + np.array([w, h, len(parts), STRIP], '<u2').tobytes() + np.array([len(x) for x in parts], '<u4').tobytes()
    return head + b''.join(parts)


def main():
    os.makedirs(OUT, exist_ok=True)
    head = subprocess.run(['git', '-C', RM, 'rev-parse', 'HEAD'], capture_output=True, text=True).stdout.strip()
    dats = json.loads(show('scripts/dats.json'))
    names = set(subprocess.run(['git', '-C', RM, 'ls-tree', '-r', '--name-only', 'HEAD', 'minimaps/ffxidb'],
                               capture_output=True, text=True).stdout.split())
    masks, index, made = {}, [], []
    for z in sorted(dats, key=int):
        for f in sorted(dats[z], key=int):
            p8 = [e['dat'] for e in dats[z][f] if e.get('type') == 2]
            key = '%s_%s' % (z, f)
            if not p8 or 'minimaps/ffxidb/%s.png' % key not in names:
                continue
            im = Image.open(io.BytesIO(show('minimaps/ffxidb/%s.png' % key)))
            if im.size != (SIZE, SIZE):
                raise SystemExit('%s is %s, not %d wide' % (key, im.size, SIZE))
            rgba = np.asarray(im.convert('RGBA'))
            rgb, alpha = shift(rgba[..., :3]), shift(rgba[..., 3])
            open(os.path.join(OUT, key + '.jpgs'), 'wb').write(jpgs(rgb))
            mname = None
            if (alpha < 255).any():
                b = msk(alpha)
                hsh = hashlib.sha256(b).hexdigest()
                if hsh not in masks:
                    masks[hsh] = 'edge' if not masks else 'edge%d' % (len(masks) + 1)
                    open(os.path.join(OUT, masks[hsh] + '.msk'), 'wb').write(b)
                mname = masks[hsh]
            for d in p8:
                index.append((d.upper().replace('/', '\\'), key, mname))
            made.append(key)
            print(key, mname or '-', os.path.getsize(os.path.join(OUT, key + '.jpgs')), flush=True)
    with open(os.path.join(OUT, 'index.lua'), 'w', newline='\n') as fo:
        fo.write('-- goomui gooMinimap: Remapster\'s full colour art for the maps its DATs keep at 8 bits. Written by\n')
        fo.write('-- scripts/build_minimap_art.py from Remapster %s: DAT path -> { picture, alpha mask or nil }.\n' % head)
        fo.write('-- CC BY-SA 4.0: NOTICES.txt.\nreturn {\n')
        for d, key, m in sorted(index, key=lambda t: t[0]):
            fo.write("    ['%s'] = { '%s'%s },\n" % (d.replace('\\', '\\\\'), key, ", '%s'" % m if m else ''))
        fo.write('};\n')
    open(os.path.join(OUT, 'LICENSE.txt'), 'wb').write(show('LICENSE'))
    with open(os.path.join(OUT, 'NOTICES.txt'), 'w', newline='\n') as fo:
        fo.write(NOTICE.format(head=head, n=len(made), date=datetime.date.today().isoformat(), shift=SHIFT,
                               q=QUALITY, keys=textwrap.fill(' '.join(made), 116)))
    print(len(made), 'pictures,', len(masks), 'masks,', len(index), 'DATs')


NOTICE = """The map pictures in this folder (*.jpgs, *.msk) are from Remapster's map packs:

  Remapster, by AkadenTK and the Remapster project
  https://github.com/AkadenTK/remapster_maps (commit {head})
  minimaps/ffxidb/<zone>_<floor>.png
  Licence: Creative Commons Attribution-ShareAlike 4.0 International (LICENSE.txt,
  https://creativecommons.org/licenses/by-sa/4.0/)

Changes made by goomui (scripts/build_minimap_art.py, {date}): each picture moved {shift} px to the right (onto the
frame of Remapster's own 2048 map DATs) and saved as JPEG strips (quality {q}, 4:2:0) in one .jpgs file; its alpha
channel saved apart as a .msk file. These pictures are shared under the same licence, CC BY-SA 4.0.

{n} maps:
{keys}
"""

if __name__ == '__main__':
    main()
