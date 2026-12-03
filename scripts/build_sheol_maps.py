"""Builds assets/sheol: sheolhelper's floor pictures of Odyssey's Sheol A / B / C, placed on the zone's world
coordinates for gooMinimap (modules/sheolmap.lua).

    python -I scripts/build_sheol_maps.py <sheolhelper clone> <ximeshes clone> <out dir>

Reads the clones' HEAD (git show, so a blobless clone works):
  sheolhelper (github.com/MarianArlt/sheolhelper) maps/<sheol>-<floor>.png: 17 pictures, 512 x 512, sheol 1-3 = A-C.
  ximeshes (github.com/InoUno/ximeshes, the zone meshes LandSandBoat loads) Walk_of_Echoes_[P1].ximesh: the collision
  mesh of zone 298; Walk_of_Echoes_[P2].ximesh (zone 279) is the same file, byte for byte.

floors ..... ximesh after LandSandBoat src/map/ximesh/ximesh_impl.cpp (XiMeshImpl::load): zlib; header u16 grid w, h,
             u32 x2, u16 x2, u32; u32 cell offsets; a cell: u32, u16 count, (u32 block, u32 placement) offsets; a
             block: u16 vertices, u16 triangles, u16 x2, xyz floats, u16 indices (4-byte aligned); a placement: u32
             flags, 9 floats rotation (column-major), 3 translation; vertex order reversed when the rotation's
             determinant is above 0. The mesh is in the server's coordinates (CLuaZone::getFloorId(player:getPos()):
             x, y height (negative up), z), so Ashita X = x and Ashita Y = z (modules/zonemesh.lua). Up-facing
             triangles (normal y below -0.6) drawn into a 1-yalm grid; walkable floor: a top surface with another
             floor more than 2 yalms below it (the floors stand on square blocks whose own tops have none). Areas
             with AREA_MIN yalms^2 of it or more: 17 floors, 92 yalms apart or more (the zone's two other, small
             areas have less and no picture).
pictures ... the parchment is the same in all 17: at each pixel, the darkest colour found in two pictures or more
             there, but not more than 54 (R+G+B) darker than the commonest (outlines are 36 darker). A picture's floor:
             more than 6 (RGB mean) lighter than the parchment, closed 3x3, pieces of 40 px or more below the
             title (row 110), holes filled.
fit ........ x = a * column + bx, y = bz - a * row (no rotation or mirror: every mirrored fit scores lower). Each
             picture against each floor: a from the areas, centres matched, then a, bx, bz refined for the best
             overlap (intersection over union); the best floor of each picture, each floor once, overlap OVERLAP_MIN or
             more. Map record: scale 5 / a, offsets bx / a and -bz / a (gooMinimap's to_uv).
look ....... the pictures' floors are only about 12 lighter than the parchment: floors 60% toward white (by how much
             lighter each pixel is, so outlines, leader lines and their dots stay as drawn), the rest x 0.78.

Writes <out>/<A-1 .. C-4>.jpg (quality 92, 4:4:4, baseline: D3DX reads them), index.lua (modules/sheolmap.lua reads
it) and NOTICES.txt (sheolhelper's BSD 3-Clause licence).
"""
import sys, os, io, zlib, struct, subprocess, datetime
import numpy as np
from PIL import Image
from scipy import ndimage

SH, XM, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
AREA_MIN, OVERLAP_MIN, MARGIN, QUALITY = 3000, 0.70, 16, 92
LETTER = {1: 'A', 2: 'B', 3: 'C'}


def git(repo, *args):
    return subprocess.run(['git', '-C', repo, '-c', 'gc.auto=0', *args], check=True, capture_output=True).stdout


def head(repo):
    return git(repo, 'rev-parse', 'HEAD').decode().strip()


# ---- the zone's floors ------------------------------------------------------------------------------------------
def mesh_triangles(buf):
    gw, gh = struct.unpack_from('<HH', buf, 0)
    blocks, places, pairs = {}, {}, set()
    for ci in range(gw * gh):
        off = struct.unpack_from('<I', buf, 20 + ci * 4)[0]
        if off == 0: continue
        cnt = struct.unpack_from('<H', buf, off + 4)[0]
        for e in range(cnt):
            bo, po = struct.unpack_from('<II', buf, off + 6 + e * 8)
            if bo not in blocks:
                nv, nt = struct.unpack_from('<HH', buf, bo)
                vo = bo + 8
                io_ = (vo + nv * 12 + 3) & ~3
                v = np.frombuffer(buf, '<f4', nv * 3, vo).reshape(nv, 3).astype(np.float64)
                blocks[bo] = (v, np.frombuffer(buf, '<u2', nt * 3, io_).reshape(nt, 3).astype(np.int64))
            if po not in places:
                f = struct.unpack_from('<12f', buf, po + 4)
                r = f[:9]
                places[po] = (np.array([[r[0], r[3], r[6]], [r[1], r[4], r[7]], [r[2], r[5], r[8]]]), np.array(f[9:]))
            pairs.add((bo, po))
    out = []
    for bo, po in sorted(pairs):
        (v, ix), (R, t) = blocks[bo], places[po]
        tri = (v @ R.T + t)[ix]
        out.append(tri[:, ::-1] if np.linalg.det(R) > 0 else tri)
    return np.concatenate(out)


def walkable(W):
    n = np.cross(W[:, 1] - W[:, 0], W[:, 2] - W[:, 0])
    ln = np.linalg.norm(n, axis=1)
    up = (ln > 1e-9) & (n[:, 1] < -0.6 * np.maximum(ln, 1e-9))
    T = W[up]
    x0, z1 = np.floor(T[:, :, 0].min()) - 8, np.ceil(T[:, :, 2].max()) + 8
    w, h = int(np.ceil(T[:, :, 0].max() + 8 - x0)), int(np.ceil(z1 - (T[:, :, 2].min() - 8)))
    lo, hi = np.full((h, w), np.inf), np.full((h, w), -np.inf)
    for t in T:
        ax, az, bx, bz, cx, cz = t[0, 0] - x0, z1 - t[0, 2], t[1, 0] - x0, z1 - t[1, 2], t[2, 0] - x0, z1 - t[2, 2]
        c0, c1 = int(np.floor(min(ax, bx, cx))), int(np.floor(max(ax, bx, cx)))
        r0, r1 = int(np.floor(min(az, bz, cz))), int(np.floor(max(az, bz, cz)))
        d = (bz - cz) * (ax - cx) + (cx - bx) * (az - cz)
        if abs(d) < 1e-12: continue
        rr, cc = np.mgrid[r0:r1 + 1, c0:c1 + 1]
        l1 = ((bz - cz) * (cc + 0.5 - cx) + (cx - bx) * (rr + 0.5 - cz)) / d
        l2 = ((cz - az) * (cc + 0.5 - cx) + (ax - cx) * (rr + 0.5 - cz)) / d
        l3 = 1 - l1 - l2
        ins = (l1 >= -1e-6) & (l2 >= -1e-6) & (l3 >= -1e-6)
        if not ins.any(): continue
        y = l1 * t[0, 1] + l2 * t[1, 1] + l3 * t[2, 1]
        sl = (slice(r0, r1 + 1), slice(c0, c1 + 1))
        np.minimum(lo[sl], np.where(ins, y, np.inf), out=lo[sl])
        np.maximum(hi[sl], np.where(ins, y, -np.inf), out=hi[sl])
    has = np.isfinite(lo)
    walk = has & (hi - lo > 2)
    lab, k = ndimage.label(ndimage.binary_closing(has, np.ones((5, 5)))) # areas: all floor, blocks included
    floors = []
    for j, sl in enumerate(ndimage.find_objects(lab), 1):
        m = (lab == j) & walk
        if m.sum() < AREA_MIN: continue
        floors.append(ndimage.binary_fill_holes(ndimage.binary_closing(m, np.ones((3, 3)))))
    return floors, x0, z1


# ---- the pictures -----------------------------------------------------------------------------------------------
def parchment(A):
    code = (A[..., 0].astype(np.int64) << 24) | (A[..., 1].astype(np.int64) << 16) | (A[..., 2].astype(np.int64) << 8) | A[..., 3]
    lum = A[..., :3].astype(np.int64).sum(-1)
    cnt = np.stack([(code == code[i][None]).sum(0) for i in range(len(A))])
    mode_lum = np.take_along_axis(lum, cnt.argmax(0)[None], 0)[0]
    pick = np.where((cnt >= 2) & (lum >= mode_lum[None] - 54), lum, 1 << 40).argmin(0)
    return np.take_along_axis(A, pick[None, ..., None], 0)[0].astype(np.float64)


def floor_mask(L):
    m = ndimage.binary_closing(L > 6, np.ones((3, 3)))
    lab, k = ndimage.label(m, np.ones((3, 3)))
    keep = np.zeros_like(m)
    for j, sl in enumerate(ndimage.find_objects(lab), 1):
        comp = lab[sl] == j
        if comp.sum() >= 40 and sl[0].start > 110:
            keep[sl] |= comp
    return keep


# ---- the fit ----------------------------------------------------------------------------------------------------
def iou(mask, fl, a, bx, bz, x0, z1, box):
    r0, r1, c0, c1 = box
    rr, cc = np.mgrid[r0:r1, c0:c1]
    u = np.floor((cc + x0 + 0.5 - bx) / a).astype(int)
    v = np.floor((bz - (z1 - (rr + 0.5))) / a).astype(int)
    ok = (u >= 0) & (u < mask.shape[1]) & (v >= 0) & (v < mask.shape[0])
    pm = np.zeros(rr.shape, bool)
    pm[ok] = mask[v[ok], u[ok]]
    im = fl[r0:r1, c0:c1]
    return (pm & im).sum() / (pm | im).sum()


def fit(mask, fl, x0, z1):
    ys, xs = np.nonzero(fl)
    box = (max(0, ys.min() - 40), min(fl.shape[0], ys.max() + 41), max(0, xs.min() - 40), min(fl.shape[1], xs.max() + 41))
    vs, us = np.nonzero(mask)
    uc, vc = us.mean() + 0.5, vs.mean() + 0.5
    a = np.sqrt(fl.sum() / mask.sum())
    cx, cz = xs.mean() + x0 + 0.5, z1 - (ys.mean() + 0.5)          # world point under the mask's centre
    score = lambda a, cx, cz: iou(mask, fl, a, cx - a * uc, cz + a * vc, x0, z1, box)
    best = (score(a, cx, cz), a, cx, cz)
    for da, dt in ((0.02, 4.0), (0.005, 1.0), (0.002, 0.5)):
        moved = True
        while moved:
            moved = False
            s0, a0, cx0, cz0 = best
            for ka in (-1, 0, 1):
                for kx in (-1, 0, 1):
                    for kz in (-1, 0, 1):
                        if ka == kx == kz == 0: continue
                        c = (a0 * (1 + ka * da), cx0 + kx * dt, cz0 + kz * dt)
                        s = score(*c)
                        if s > best[0] + 1e-9: best, moved = (s, *c), True
    s, a, cx, cz = best
    return s, a, cx - a * uc, cz + a * vc


def main():
    sh_rev, xm_rev = head(SH), head(XM)
    p1 = git(XM, 'show', 'HEAD:Walk_of_Echoes_[P1].ximesh')
    if p1 != git(XM, 'show', 'HEAD:Walk_of_Echoes_[P2].ximesh'):
        sys.exit('zones 298 and 279 have different meshes: one placement does not fit both')
    floors, x0, z1 = walkable(mesh_triangles(zlib.decompress(p1)))
    names = sorted((f[5:-4] for f in git(SH, 'ls-tree', '--name-only', 'HEAD', 'maps/').decode().split()),
                   key=lambda n: tuple(int(x) for x in n.split('-')))
    A = np.stack([np.asarray(Image.open(io.BytesIO(git(SH, 'show', 'HEAD:maps/%s.png' % n))).convert('RGBA')) for n in names])
    T = parchment(A)
    print('%d pictures, %d floors' % (len(names), len(floors)))
    rows, used = [], set()
    for i, n in enumerate(names):
        L = (A[i, ..., :3] - T[..., :3]).mean(-1)
        keep = floor_mask(L)
        mask = ndimage.binary_fill_holes(keep)
        tries = sorted((fit(mask, fl, x0, z1) + (j,) for j, fl in enumerate(floors)), reverse=True)
        s, a, bx, bz, j = tries[0]
        print('%s: floor %d overlap %.3f (next %.3f), %.3f yalms per px' % (n, j, s, tries[1][0], a))
        if s < OVERLAP_MIN or j in used: sys.exit('%s: no clear floor' % n)
        used.add(j)
        ys, xs = np.nonzero(floors[j])
        sheol, fl = (int(x) for x in n.split('-'))
        name = '%s-%d' % (LETTER[sheol], fl)
        rows.append((name, xs.min() + x0 - MARGIN, xs.max() + 1 + x0 + MARGIN, z1 - ys.max() - 1 - MARGIN,
                     z1 - ys.min() + MARGIN, 5 / a, bx / a, -bz / a, s))
        # look: floors toward white by how much lighter than the parchment, the rest darker
        w = np.clip((L - 3) / 7, 0, 1) * ndimage.binary_dilation(keep, iterations=3)
        p = A[i, ..., :3].astype(np.float64)
        out = (1 - w[..., None]) * (p * 0.78) + w[..., None] * (p + 0.6 * (255 - p))
        Image.fromarray(np.clip(out + 0.5, 0, 255).astype(np.uint8)).save(
            os.path.join(OUT, name + '.jpg'), 'JPEG', quality=QUALITY, subsampling=0, optimize=True, progressive=False)
    today = datetime.date.today().isoformat()
    with open(os.path.join(OUT, 'index.lua'), 'w', newline='\n') as f:
        f.write('-- Built by scripts/build_sheol_maps.py (%s) from sheolhelper %s and ximeshes %s.\n' % (today, sh_rev[:7], xm_rev[:7]))
        f.write('-- { picture, x0, x1, y0, y1, scale, ox, oy, overlap }: the floor\'s area (Ashita X / Y: its walkable floor and %d\n' % MARGIN)
        f.write('-- yalms round it), the map record placing the picture (gooMinimap\'s to_uv), the fit\'s overlap.\n')
        f.write('return {\n')
        for r in rows:
            f.write("    { '%s', %d, %d, %d, %d, %.6f, %.4f, %.4f, %.3f },\n" % r)
        f.write('};\n')
    lic = git(SH, 'show', 'HEAD:LICENSE').decode().replace('\r\n', '\n').strip()
    with open(os.path.join(OUT, 'NOTICES.txt'), 'w', newline='\n') as f:
        f.write('The floor pictures in this folder (A-1.jpg .. C-4.jpg) are from sheolhelper:\n\n'
                '  sheolhelper, by Marian Arlt\n'
                '  https://github.com/MarianArlt/sheolhelper (commit %s)\n'
                '  maps/<sheol>-<floor>.png (1-1 .. 3-4; sheol 1 = Sheol A, 2 = B, 3 = C)\n\n'
                'Changes made by goomui (scripts/build_sheol_maps.py, %s): named by Sheol letter; floors lightened\n'
                '(60%% toward white) and the rest darkened (x 0.78) so the floors stand out on the minimap; saved as JPEG\n'
                '(quality %d).\n\n'
                'Their places on the zone (index.lua) were measured on the zone\'s collision mesh as LandSandBoat loads it\n'
                '(https://github.com/InoUno/ximeshes, commit %s, Walk_of_Echoes_[P1].ximesh).\n\n'
                'sheolhelper\'s licence:\n\n%s\n' % (sh_rev, today, QUALITY, xm_rev, lic))


main()
