--[[
    goomui: the client's map images, read from a map DAT (the game's own or an XIPivot overlay such as Remapster).

    Format (XIUI+ minimap_maps.cpp DecodeNativeMap / DecodeMenuTexture, GPL-3.0-or-later; checked against Remapster's
    1024 and 2048 map DATs, which the game loads in place of its own):
      chunks ....... 16-byte header: name[4], u32 meta (type = meta & 0x7F, length = ((meta >> 7) & 0xFFFFF) * 16,
                     header included). The map is the first type 0x20 (image) chunk.
      image ........ data = chunk + 16. data[0] 0xA1 = DXT1 / DXT3, 0xB1 = 8-bit palette.
                     u32 width at 0x15, u32 height at 0x19, u16 bits at 0x1F.
      0xA1 ......... u32 at 0x39: 0x44585431 DXT1, 0x44585433 DXT3 (bytes '1TXD' / '3TXD'), blocks from 0x45, rows top-down.
      0xB1 ......... 256 x u32 BGRA palette at 0x39, then width * height indices, rows bottom-up.
      alpha ........ doubled, capped at 255: the client treats 0x80 as opaque.
    Map images are square; width up to 2048 (Remapster ships 1024 and 2048).
--]]

local ffi = require('ffi');
local clock = require('modules/clock').now; -- os.clock counts whole milliseconds in the game
local bit = require('bit');
local band, bor, rshift, lshift = bit.band, bit.bor, bit.rshift, bit.lshift;

local M = {};

local MAX_W = 2048;
local FOURCC_DXT1, FOURCC_DXT3 = 0x44585431, 0x44585433; -- stored as the bytes '1TXD' / '3TXD'

local function u16(p, o) return p[o] + p[o + 1] * 0x100; end
local function u32(p, o) return p[o] + p[o + 1] * 0x100 + p[o + 2] * 0x10000 + p[o + 3] * 0x1000000; end

-- First map image in the DAT bytes s: { kind = 'p8' | 'dxt1' | 'dxt3', w, h, data = offset of the image data }.
-- nil, reason when there is none or it is not a map image this reads.
function M.parse(s)
    local n = #s;
    local p = ffi.cast('const uint8_t*', s);
    local off = 0;
    while (off + 16 <= n) do
        local meta = u32(p, off + 4);
        local len = band(rshift(meta, 7), 0xFFFFF) * 16;
        if (len < 16 or len > n - off) then return nil, 'bad chunk'; end
        if (band(meta, 0x7F) == 0x20 and len >= 16 + 0x45) then
            local d = off + 16;
            local w, h = u32(p, d + 0x15), u32(p, d + 0x19);
            if (w == 0 or w ~= h or w > MAX_W) then return nil, ('image %dx%d'):format(w, h); end
            local room = len - 16;
            if (p[d] == 0xB1) then
                if (u16(p, d + 0x1F) ~= 8) then return nil, 'palette image not 8-bit'; end
                if (0x39 + 1024 + w * h > room) then return nil, 'palette image cut short'; end
                return { kind = 'p8', w = w, h = h, data = d };
            elseif (p[d] == 0xA1) then
                local cc = u32(p, d + 0x39);
                local bs = (cc == FOURCC_DXT3) and 16 or ((cc == FOURCC_DXT1) and 8 or nil);
                if (bs == nil) then return nil, 'unknown texture format'; end
                if (0x45 + math.ceil(w / 4) * math.ceil(h / 4) * bs > room) then return nil, 'DXT image cut short'; end
                return { kind = (bs == 16) and 'dxt3' or 'dxt1', w = w, h = h, data = d };
            end
            return nil, ('image flag 0x%02X'):format(p[d]);
        end
        off = off + len;
    end
    return nil, 'no image';
end

-- ARGB (as int32: bit-op results) with the alpha doubled.
local function dbl(c)
    local a = rshift(c, 24) * 2;
    if (a > 255) then a = 255; end
    return bor(band(c, 0x00FFFFFF), lshift(a, 24));
end

local pal = ffi.new('int32_t[256]');
local quad = ffi.new('int32_t[4]');

-- RGB565 -> ARGB, opaque.
local function rgb565(v)
    local r, g, b = band(rshift(v, 11), 31), band(rshift(v, 5), 63), band(v, 31);
    return bor(lshift(0xFF, 24), lshift(bor(lshift(r, 3), rshift(r, 2)), 16), lshift(bor(lshift(g, 2), rshift(g, 4)), 8),
        bor(lshift(b, 3), rshift(b, 2)));
end

-- (2a + b) / 3 or (a + b) / 2 per 8-bit channel, alpha 0xFF.
local function mix(a, b, third)
    local out = 0;
    for sh = 0, 16, 8 do
        local x, y = band(rshift(a, sh), 0xFF), band(rshift(b, sh), 0xFF);
        local v = third and math.floor((2 * x + y) / 3) or math.floor((x + y) / 2);
        out = bor(out, lshift(v, sh));
    end
    return bor(out, lshift(0xFF, 24));
end

-- Writes rows y0 .. y1 - 1 (default all; DXT: multiples of 4) into dst: uint32 ARGB rows `stride` pixels apart.
function M.decode(s, info, dst, stride, y0, y1)
    local p = ffi.cast('const uint8_t*', s);
    local out = ffi.cast('int32_t*', dst);
    local w, h, d = info.w, info.h, info.data;
    y0, y1 = y0 or 0, math.min(y1 or h, h);
    if (info.kind == 'p8') then
        for i = 0, 255 do pal[i] = dbl(u32(p, d + 0x39 + i * 4)); end
        local idx = p + d + 0x39 + 1024;
        for y = y0, y1 - 1 do
            local src, row = idx + (h - 1 - y) * w, out + y * stride; -- bottom-up rows
            for x = 0, w - 1 do row[x] = pal[src[x]]; end
        end
        return true;
    end
    local dxt3 = (info.kind == 'dxt3');
    local bs = dxt3 and 16 or 8;
    local cols, rows = math.ceil(w / 4), math.ceil(h / 4);
    local blk = d + 0x45;
    for by = math.floor(y0 / 4), math.min(rows, math.ceil(y1 / 4)) - 1 do
        for bx = 0, cols - 1 do
            local b = blk + (by * cols + bx) * bs;
            local c = dxt3 and (b + 8) or b;
            local c0, c1 = u16(p, c), u16(p, c + 2);
            quad[0], quad[1] = rgb565(c0), rgb565(c1);
            if (c0 > c1 or dxt3) then
                quad[2], quad[3] = mix(quad[0], quad[1], true), mix(quad[1], quad[0], true);
            else
                quad[2], quad[3] = mix(quad[0], quad[1], false), 0; -- DXT1 1-bit alpha: index 3 transparent
            end
            local bits = u32(p, c + 4);
            for k = 0, 15 do
                local x, y = bx * 4 + k % 4, by * 4 + math.floor(k / 4);
                if (x < w and y < h) then
                    local v = quad[band(rshift(bits, k * 2), 3)];
                    if (dxt3) then
                        local a4 = band(rshift(p[b + math.floor(k / 2)], (k % 2) * 4), 15);
                        v = bor(band(v, 0x00FFFFFF), lshift(a4 * 17, 24));
                    end
                    out[y * stride + x] = dbl(v);
                end
            end
        end
    end
    return true;
end

-- Half size by 2x2 average, in place: output row y (w / 2 pixels; output rows w / 2 apart from the buffer's start) from
-- input rows 2y and 2y + 1 (w pixels each, all four channels). Rows y0 .. y1 - 1, top to bottom in order: the output
-- never overtakes input still to be read. w even.
function M.halve(dst, w, y0, y1)
    local p = ffi.cast('uint8_t*', dst);
    local hw = w / 2;
    for y = y0, y1 - 1 do
        local o = p + y * hw * 4;
        local a = p + 2 * y * w * 4;
        local b = a + w * 4;
        for x = 0, hw - 1 do
            local i, j = x * 4, x * 8;
            for c = 0, 3 do
                o[i + c] = rshift(a[j + c] + a[j + 4 + c] + b[j + c] + b[j + 4 + c] + 2, 2);
            end
        end
    end
end

-- Remapster's 1024 8-bit maps are dithered all over, lines included (dotted): drawn small, the dither shows as dark
-- specks and dotted lines. Each pixel becomes the average of itself and its right, lower and lower-right neighbours
-- (2x2 box, all four channels), which evens the dither out and softens lines by a pixel. The last row and column stay.
-- Rows y0 .. y1 - 1 of dst (w x h, rows `stride` pixels apart), called top to bottom in order: each row reads the next
-- one before it changes. (Their 2048 maps: M.clean.)
function M.smooth(dst, w, h, stride, y0, y1)
    local px = ffi.cast('uint8_t*', dst);
    for y = y0, math.min(y1, h - 1) - 1 do
        local r0 = px + y * stride * 4;
        local r1 = r0 + stride * 4;
        for i = 0, (w - 1) * 4 - 1 do
            r0[i] = rshift(r0[i] + r0[i + 4] + r1[i] + r1[i + 4] + 2, 2);
        end
    end
end

------------------------------------------------------------
-- Enlarging the game's own maps
------------------------------------------------------------
-- The game's own maps are 512 wide (Remapster's 2048): zoomed in, the view spreads each texel over several screen
-- pixels and Direct3D's bilinear filter blurs it. M.upscale enlarges a map by a whole factor with the Catmull-Rom
-- cubic (a = -0.5), which keeps edges sharper at the same size. Separable: rows into a buffer, then columns from it;
-- each pass rounds and clamps every channel (all four) to 0-255. Pixels past the edge repeat the outer ones.

-- For n pixels enlarged s times: per output pixel the 4 source indices (clamped to the image) and their weights.
local function cubic_taps(n, s)
    local N = n * s;
    local I, W = ffi.new('int32_t[?]', N * 4), ffi.new('double[?]', N * 4);
    for X = 0, N - 1 do
        local u = (X + 0.5) / s - 0.5; -- the output pixel's centre in source pixels
        local x0 = math.floor(u);
        local t = u - x0;
        local t2 = t * t;
        local t3 = t2 * t;
        local k = X * 4;
        W[k], W[k + 1] = -0.5 * t3 + t2 - 0.5 * t, 1.5 * t3 - 2.5 * t2 + 1;
        W[k + 2], W[k + 3] = -1.5 * t3 + 2 * t2 + 0.5 * t, 0.5 * t3 - 0.5 * t2;
        for j = 0, 3 do I[k + j] = math.min(n - 1, math.max(0, x0 - 1 + j)); end
    end
    return I, W;
end

-- State for M.upscale: src (w x h, ARGB as M.decode writes it) enlarged s times into dst (w * s x h * s).
function M.upscaler(src, w, h, s, dst)
    local ix, wx = cubic_taps(w, s);
    local iy, wy = cubic_taps(h, s);
    return { src = ffi.cast('const uint8_t*', src), dst = dst, d = ffi.cast('uint8_t*', dst), w = w, h = h,
             W = w * s, H = h * s, mid = ffi.new('uint8_t[?]', w * s * h * 4), ix = ix, wx = wx, iy = iy, wy = wy,
             step = 1, y = 0 };
end

-- Steps on until done (true) or clock() (modules/clock.now) passes t_end (false: call again).
function M.upscale(u, t_end)
    local floor = math.floor;
    if (u.step == 1) then -- each source row to the full width
        local src, mid, w, W, I, Wt = u.src, u.mid, u.w, u.W, u.ix, u.wx;
        while (u.y < u.h) do
            local so, mo = u.y * w * 4, u.y * W * 4;
            for X = 0, W - 1 do
                local k = X * 4;
                local a0, a1, a2, a3 = so + I[k] * 4, so + I[k + 1] * 4, so + I[k + 2] * 4, so + I[k + 3] * 4;
                local w0, w1, w2, w3 = Wt[k], Wt[k + 1], Wt[k + 2], Wt[k + 3];
                for c = 0, 3 do
                    local v = floor(w0 * src[a0 + c] + w1 * src[a1 + c] + w2 * src[a2 + c] + w3 * src[a3 + c] + 0.5);
                    mid[mo + k + c] = (v < 0) and 0 or ((v > 255) and 255 or v);
                end
            end
            u.y = u.y + 1;
            if (clock() > t_end) then return false; end
        end
        u.step, u.y = 2, 0;
    end
    if (u.step == 2) then -- each output row from four of those
        local mid, d, W4, I, Wt = u.mid, u.d, u.W * 4, u.iy, u.wy;
        while (u.y < u.H) do
            local k = u.y * 4;
            local r0, r1, r2, r3 = I[k] * W4, I[k + 1] * W4, I[k + 2] * W4, I[k + 3] * W4;
            local w0, w1, w2, w3 = Wt[k], Wt[k + 1], Wt[k + 2], Wt[k + 3];
            local o = u.y * W4;
            for i = 0, W4 - 1 do
                local v = floor(w0 * mid[r0 + i] + w1 * mid[r1 + i] + w2 * mid[r2 + i] + w3 * mid[r3 + i] + 0.5);
                d[o + i] = (v < 0) and 0 or ((v > 255) and 255 or v);
            end
            u.y = u.y + 1;
            if (clock() > t_end) then return false; end
        end
        u.step, u.mid = 3, nil;
    end
    return true;
end

------------------------------------------------------------
-- Cleaning Remapster's 2048 8-bit maps
------------------------------------------------------------
-- Their conversion to the game's 256 colours left dark specks (single pixels and clumps of a few, near black or just
-- darker than the paper: 2-4% of the pixels) and a fine dither in flat areas; lines stayed solid. Checked against
-- Remapster's own source PNGs (wiki/2048) for Lower Jeuno (ROM\18\77.DAT) and West Ronfaure (ROM\17\24.DAT), 2026-12.
-- Averaging (M.smooth, or halving the image) only smeared the specks into smudges. M.clean takes both out and keeps
-- lines sharp:
--   specks ... a pixel darker than the median of its 3x3 by more than SPECK_T is a dark outlier; outliers in
--              8-connected clumps of at most SPECK_N pixels take the mean of the pixels around them (larger clumps
--              are lines and lettering: kept);
--   dither ... then each pixel becomes the mean of the pixels of its 3x3 within SIGMA_R of its own luminance (a sigma
--              filter: flat areas even out, edges stay where they are).
-- Not for their 1024 maps: lines there are dotted by the dither, and the clumps rule would take the dots out.
-- Luminance: (77 R + 150 G + 29 B) / 256. The outer row and column of pixels are left as they are.
local SPECK_T, SPECK_N, SIGMA_R = 40, 6, 40;

local min, max = math.min, math.max;

-- Median of nine (sorting network: N. Devillard, "Fast median search", opt_med9).
local function med9(p0, p1, p2, p3, p4, p5, p6, p7, p8)
    p1, p2 = min(p1, p2), max(p1, p2); p4, p5 = min(p4, p5), max(p4, p5); p7, p8 = min(p7, p8), max(p7, p8);
    p0, p1 = min(p0, p1), max(p0, p1); p3, p4 = min(p3, p4), max(p3, p4); p6, p7 = min(p6, p7), max(p6, p7);
    p1, p2 = min(p1, p2), max(p1, p2); p4, p5 = min(p4, p5), max(p4, p5); p7, p8 = min(p7, p8), max(p7, p8);
    p0, p3 = min(p0, p3), max(p0, p3); p5, p8 = min(p5, p8), max(p5, p8); p4, p7 = min(p4, p7), max(p4, p7);
    p3, p6 = min(p3, p6), max(p3, p6); p1, p4 = min(p1, p4), max(p1, p4); p2, p5 = min(p2, p5), max(p2, p5);
    p4, p7 = min(p4, p7), max(p4, p7); p4, p2 = min(p4, p2), max(p4, p2); p6, p4 = min(p6, p4), max(p6, p4);
    p4, p2 = min(p4, p2), max(p4, p2);
    return p4;
end
M.med9 = med9;

local INV = ffi.new('int32_t[10]'); -- 65536 / n, rounded: x / n = (x * INV[n] + 32768) >> 16 for x up to 9 * 255
for n = 1, 9 do INV[n] = math.floor(65536 / n + 0.5); end
local Q = ffi.new('int32_t[?]', SPECK_N + 1);

-- State for M.clean on an ARGB buffer (as M.decode writes it, rows w pixels apart).
function M.cleaner(buf, w, h)
    local ofs = ffi.new('int32_t[8]', -w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1);
    return { buf = buf, p = ffi.cast('uint8_t*', buf), w = w, h = h, ofs = ofs, step = 1, y = 0,
             L = ffi.new('uint8_t[?]', w * h), S = ffi.new('uint8_t[?]', w * h), sp = {}, nsp = 0, k = 1,
             prev = ffi.new('uint8_t[?]', w * 4), cur = ffi.new('uint8_t[?]', w * 4), specks = 0 };
end

-- S: 0 plain, 1 dark outlier, 2 speck, 3 outlier kept (larger clump), 4 being looked at, 5 speck filled.
local function clump(c, i0)
    local S, ofs = c.S, c.ofs;
    local n, head, big = 1, 0, false;
    Q[0] = i0; S[i0] = 4;
    while (head < n and not big) do
        local i = Q[head];
        head = head + 1;
        for k = 0, 7 do
            local j = i + ofs[k];
            local s = S[j];
            if (s == 1) then
                if (n >= SPECK_N) then big = true; break; end
                S[j] = 4; Q[n] = j; n = n + 1;
            elseif (s == 3) then
                big = true; break;
            end
        end
    end
    local mark = big and 3 or 2;
    for k = 0, n - 1 do S[Q[k]] = mark; end
    if (not big) then
        local sp, m = c.sp, c.nsp;
        for k = 0, n - 1 do m = m + 1; sp[m] = Q[k]; end
        c.nsp = m;
    end
end

-- The sums (b, g, r, a, count) with pixel q of row rp added when its luminance v is within SIGMA_R of lc.
local function near(rp, q, v, lc, b, g, r, a, n)
    if (v - lc <= SIGMA_R and lc - v <= SIGMA_R) then
        return b + rp[q], g + rp[q + 1], r + rp[q + 2], a + rp[q + 3], n + 1;
    end
    return b, g, r, a, n;
end

-- Steps on until done (true) or clock() (modules/clock.now) passes t_end (false: call again).
function M.clean(c, t_end)
    local p, w, h, L, S = c.p, c.w, c.h, c.L, c.S;
    if (c.step == 1) then -- luminance
        while (c.y < h) do
            local o = c.y * w;
            for x = 0, w - 1 do
                local q = (o + x) * 4;
                L[o + x] = rshift(p[q + 2] * 77 + p[q + 1] * 150 + p[q] * 29, 8);
            end
            c.y = c.y + 1;
            if (clock() > t_end) then return false; end
        end
        c.step, c.y = 2, 1;
    end
    if (c.step == 2) then -- dark outliers
        -- the median only where a cross neighbour is brighter by more than SPECK_T: where none is, five of the nine
        -- (the pixel and its cross) are at most SPECK_T above it, so the median is too
        while (c.y < h - 1) do
            local o = c.y * w;
            for i = o + 1, o + w - 2 do
                local v = L[i];
                local t = v + SPECK_T;
                if (L[i - 1] > t or L[i + 1] > t or L[i - w] > t or L[i + w] > t) then
                    if (t < med9(L[i - w - 1], L[i - w], L[i - w + 1], L[i - 1], v, L[i + 1], L[i + w - 1], L[i + w],
                        L[i + w + 1])) then
                        S[i] = 1;
                    end
                end
            end
            c.y = c.y + 1;
            if (clock() > t_end) then return false; end
        end
        c.step, c.y = 3, 1;
    end
    if (c.step == 3) then -- clumps
        while (c.y < h - 1) do
            local o = c.y * w;
            for i = o + 1, o + w - 2 do
                if (S[i] == 1) then clump(c, i); end
            end
            c.y = c.y + 1;
            if (clock() > t_end) then return false; end
        end
        c.step, c.k, c.specks = 4, 1, c.nsp;
    end
    if (c.step == 4) then -- fill specks from the pixels around them (clumps fill from their edge in)
        local sp, ofs = c.sp, c.ofs;
        while (true) do
            local left, done = 0, 0;
            for k = c.k, c.nsp do
                local i = sp[k];
                if (S[i] == 2) then
                    local b, g, r, a, n = 0, 0, 0, 0, 0;
                    for d = 0, 7 do
                        local j = i + ofs[d];
                        if (S[j] ~= 2) then
                            local q = j * 4;
                            b, g, r, a, n = b + p[q], g + p[q + 1], r + p[q + 2], a + p[q + 3], n + 1;
                        end
                    end
                    if (n > 0) then
                        local q, f = i * 4, INV[n];
                        p[q] = rshift(b * f + 32768, 16);
                        p[q + 1] = rshift(g * f + 32768, 16);
                        p[q + 2] = rshift(r * f + 32768, 16);
                        p[q + 3] = rshift(a * f + 32768, 16);
                        L[i] = rshift(p[q + 2] * 77 + p[q + 1] * 150 + p[q] * 29, 8);
                        S[i] = 5;
                        done = done + 1;
                    else
                        left = left + 1;
                    end
                end
                if (k % 4096 == 0 and clock() > t_end) then c.k = k + 1; return false; end
            end
            c.k = 1;
            if (left == 0 or done == 0) then break; end
        end
        c.step, c.y = 5, 1;
        ffi.copy(c.prev, p, w * 4);
    end
    if (c.step == 5) then -- sigma filter, in place: prev / cur hold the rows above and here as they were
        local w4 = w * 4;
        while (c.y < h - 1) do
            local y = c.y;
            local prev, cur = c.prev, c.cur;
            ffi.copy(cur, p + y * w4, w4);
            local nxt, out = p + (y + 1) * w4, p + y * w4;
            local l0, l1, l2 = L + (y - 1) * w, L + y * w, L + (y + 1) * w;
            for x = 1, w - 2 do
                local lc = l1[x];
                local o = x * 4;
                local b, g, r, a, n = cur[o], cur[o + 1], cur[o + 2], cur[o + 3], 1;
                b, g, r, a, n = near(prev, o - 4, l0[x - 1], lc, b, g, r, a, n);
                b, g, r, a, n = near(prev, o, l0[x], lc, b, g, r, a, n);
                b, g, r, a, n = near(prev, o + 4, l0[x + 1], lc, b, g, r, a, n);
                b, g, r, a, n = near(cur, o - 4, l1[x - 1], lc, b, g, r, a, n);
                b, g, r, a, n = near(cur, o + 4, l1[x + 1], lc, b, g, r, a, n);
                b, g, r, a, n = near(nxt, o - 4, l2[x - 1], lc, b, g, r, a, n);
                b, g, r, a, n = near(nxt, o, l2[x], lc, b, g, r, a, n);
                b, g, r, a, n = near(nxt, o + 4, l2[x + 1], lc, b, g, r, a, n);
                local f = INV[n];
                out[o] = rshift(b * f + 32768, 16);
                out[o + 1] = rshift(g * f + 32768, 16);
                out[o + 2] = rshift(r * f + 32768, 16);
                out[o + 3] = rshift(a * f + 32768, 16);
            end
            c.prev, c.cur = cur, prev;
            c.y = y + 1;
            if (clock() > t_end) then return false; end
        end
        c.step = 6;
    end
    return true;
end

return M;
