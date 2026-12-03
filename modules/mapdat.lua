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

-- Remapster's 8-bit maps (1024 and 2048 wide) are dithered: drawn small, the dither shows as dark specks and dotted
-- lines (Lower Jeuno, ROM\18\77.DAT, in game 2026-12). Each pixel becomes the average of itself and its right, lower and
-- lower-right neighbours (2x2 box, all four channels), which evens the dither out and softens lines by a pixel. The last
-- row and column stay. Rows y0 .. y1 - 1 of dst (w x h, rows `stride` pixels apart), called top to bottom in order:
-- each row reads the next one before it changes.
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

return M;
