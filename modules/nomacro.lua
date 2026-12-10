--[[
* goomui: hide the game's own macro bars (Ctrl / Alt palettes, and the controller trigger palettes).
*
* Code patches in FFXiMain.dll, as the Ashita Development Team's macros lib (libs/ffxi/macros.lua, atom0s; 'hide' mode,
* from nomacrobars / macrofix) and XIUI ship them:
*   keyboard palettes ..... '2B46103BC3????????????68????????B9' and '2B46103BC3????68????????B9', +3: 3B C3 -> F9 90
*   controller palettes ... '83C41084C074??8BCEE8????????84C074??8A460CB9????????3AC3' +5 and
*                           '83C41084C074??8BCEE8????????84C074??807E0C02' +5: 74 -> EB;
*                           '83C41084C0????8BCEE8????????84C0????8A460C84C0????8B461485C0' +7, 1st and 2nd match:
*                           E9 9B 00 00 00 CC CC / E9 CD 00 00 00 CC CC (bytes there saved first)
* Every address is found before anything is written (a written patch would change the next match). A patch is
* written only over the bytes it expects, and put back only while it still reads as goomui wrote it, so another
* addon doing the same is left alone (status says so).
*
* Hiding the bars does not stop a native macro from running: modules/hotbar.lua binds the Ctrl / Alt 1-0 keys goomui
* does not use to nothing while this is on.
--]]

local M = {};

local KB_ORIG, KB_PATCH = { 0x3B, 0xC3 }, { 0xF9, 0x90 };
local LIST = {
    { pat = '2B46103BC3????????????68????????B9', off = 3, n = 0, orig = KB_ORIG, patch = KB_PATCH },
    { pat = '2B46103BC3????68????????B9',         off = 3, n = 0, orig = KB_ORIG, patch = KB_PATCH },
    { pat = '83C41084C074??8BCEE8????????84C074??8A460CB9????????3AC3', off = 5, n = 0, orig = { 0x74 }, patch = { 0xEB }, pad = true },
    { pat = '83C41084C074??8BCEE8????????84C074??807E0C02',             off = 5, n = 0, orig = { 0x74 }, patch = { 0xEB }, pad = true },
    { pat = '83C41084C0????8BCEE8????????84C0????8A460C84C0????8B461485C0', off = 7, n = 0, patch = { 0xE9, 0x9B, 0x00, 0x00, 0x00, 0xCC, 0xCC }, pad = true },
    { pat = '83C41084C0????8BCEE8????????84C0????8A460C84C0????8B461485C0', off = 7, n = 1, patch = { 0xE9, 0xCD, 0x00, 0x00, 0x00, 0xCC, 0xCC }, pad = true },
};

local found = nil;   -- true once every address was looked up
local on = false;
M.status = 'off';

local function read(a, n) local t = {}; for i = 1, n do t[i] = ashita.memory.read_uint8(a + i - 1); end return t; end
local function same(a, b) if (#a ~= #b) then return false; end for i = 1, #a do if (a[i] ~= b[i]) then return false; end end return true; end
local function write(a, t) for i = 1, #t do ashita.memory.write_uint8(a + i - 1, t[i]); end end

local function find_all()
    if (found) then return; end
    for _, p in ipairs(LIST) do
        p.addr = ashita.memory.find('FFXiMain.dll', 0, p.pat, p.off, p.n) or 0;
        if (p.addr ~= 0) then p.saved = read(p.addr, #p.patch); end
    end
    found = true;
end

-- Hide (true) or show (false) the native macro bars.
function M.set(v)
    v = v == true;
    if (v == on) then return; end
    find_all();
    local done, skipped, missing = 0, 0, 0;
    for _, p in ipairs(LIST) do
        if (p.addr == 0) then
            missing = missing + 1;
        elseif (v) then
            local now = read(p.addr, #p.patch);
            if (same(now, p.patch)) then
                skipped = skipped + 1;   -- already patched (another addon)
            elseif (p.orig == nil or same(now, p.orig)) then
                p.saved = now; write(p.addr, p.patch); p.mine = true; done = done + 1;
            else
                skipped = skipped + 1;
            end
        elseif (p.mine) then
            if (same(read(p.addr, #p.patch), p.patch)) then write(p.addr, p.saved); end
            p.mine = nil;
        end
    end
    on = v;
    if (v) then
        M.status = ('hidden (%d patched%s%s)'):fmt(done,
            (skipped > 0) and (', %d already changed by another addon'):fmt(skipped) or '',
            (missing > 0) and (', %d not found'):fmt(missing) or '');
    else
        M.status = 'off';
    end
end

function M.unload() M.set(false); end

return M;
