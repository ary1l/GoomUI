--[[
* MeebUI: hide the game's own macro bars (Ctrl / Alt palettes, and the controller trigger palettes).
*
* Code patches in FFXiMain.dll, as XIUI ships them (libs/ffxi/macros.lua 'hide' mode; from atom0s' nomacrobars /
* macrofix):
*   keyboard palettes ..... '2B46103BC3????????????68????????B9' and '2B46103BC3????68????????B9', +3: 3B C3 -> F9 90
*   controller palettes ... '83C41084C074??8BCEE8????????84C074??8A460CB9????????3AC3' +5 and
*                           '83C41084C074??8BCEE8????????84C074??807E0C02' +5: 74 -> EB;
*                           '83C41084C0????8BCEE8????????84C0????8A460C84C0????8B461485C0' +7, 1st and 2nd match:
*                           E9 9B 00 00 00 CC CC / E9 CD 00 00 00 CC CC (bytes there saved first)
* Every address is found before anything is written (a written patch would change the next match). A patch is
* written only over the bytes it expects, and put back only while it still reads as MeebUI wrote it, so another
* addon doing the same is left alone (status says so); code already patched (alt patterns) is found, left as it is
* and never put back by MeebUI. Turn one of MeebUI / XIUI's hiding off: an addon that patches after the other and
* unloads first can put back bytes the other still wants changed.
*
* Hiding the bars does not stop a native macro from running: modules/hotbar.lua binds the Ctrl / Alt 1-0 keys MeebUI
* does not use to nothing while this is on.
--]]

local chat = require('chat');

local M = {};

local KB_ORIG, KB_PATCH = { 0x3B, 0xC3 }, { 0xF9, 0x90 };
-- alt: the same code with the patch already in it (another addon's, or a MeebUI that did not unload): found that
-- way it is left alone (XIUI libs/ffxi/macros.lua altPattern; the controller ones made the same way).
local J5 = '83C41084C0????E99B000000CCCC84C0????8A460C84C0????8B461485C0';
local J6 = '83C41084C0????E9CD000000CCCC84C0????8A460C84C0????8B461485C0';
local LIST = {
    { pat = '2B46103BC3????????????68????????B9', alt = '2B4610F990????????????68????????B9', off = 3, n = 0, orig = KB_ORIG, patch = KB_PATCH },
    { pat = '2B46103BC3????68????????B9',         alt = '2B4610F990????68????????B9',         off = 3, n = 0, orig = KB_ORIG, patch = KB_PATCH },
    { pat = '83C41084C074??8BCEE8????????84C074??8A460CB9????????3AC3', alt = '83C41084C0EB??8BCEE8????????84C074??8A460CB9????????3AC3',
        off = 5, n = 0, orig = { 0x74 }, patch = { 0xEB }, pad = true },
    { pat = '83C41084C074??8BCEE8????????84C074??807E0C02',             alt = '83C41084C0EB??8BCEE8????????84C074??807E0C02',
        off = 5, n = 0, orig = { 0x74 }, patch = { 0xEB }, pad = true },
    { pat = '83C41084C0????8BCEE8????????84C0????8A460C84C0????8B461485C0', alt = J5, off = 7, n = 0, pair = 1,
        patch = { 0xE9, 0x9B, 0x00, 0x00, 0x00, 0xCC, 0xCC }, pad = true },
    { pat = '83C41084C0????8BCEE8????????84C0????8A460C84C0????8B461485C0', alt = J6, off = 7, n = 1, pair = 2,
        patch = { 0xE9, 0xCD, 0x00, 0x00, 0x00, 0xCC, 0xCC }, pad = true },
};

local found = nil;   -- true once every address was looked up
local on = false;
M.status = 'off';

local function read(a, n) local t = {}; for i = 1, n do t[i] = ashita.memory.read_uint8(a + i - 1); end return t; end
local function same(a, b) if (#a ~= #b) then return false; end for i = 1, #a do if (a[i] ~= b[i]) then return false; end end return true; end
local function write(a, t) for i = 1, #t do ashita.memory.write_uint8(a + i - 1, t[i]); end end

local function find(pat, off, n) return ashita.memory.find('FFXiMain.dll', 0, pat, off, n) or 0; end

local function find_all()
    if (found) then return; end
    -- the jump pair (5, 6) shares one pattern: the 1st and 2nd match. One already patched no longer matches it, so
    -- the other is then the only (1st) match.
    local done = {};
    for _, p in ipairs(LIST) do
        if (p.pair ~= nil) then done[p.pair] = find(p.alt, p.off, 0) ~= 0; end
    end
    for _, p in ipairs(LIST) do
        local n = p.n;
        if (p.pair == 2 and done[1]) then n = 0; end
        p.addr = 0;
        if (p.pair == nil or not done[p.pair]) then p.addr = find(p.pat, p.off, n); end
        if (p.addr == 0) then p.addr = find(p.alt, p.off, 0); end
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

-- The other code patch here: movement during job ability animations and while engaging (/meebui ja0 [on|off], not
-- listed). Off on every load, never saved; the bytes put back when turned off or on unload. From ButterFeet
-- (banggugyangu), whose idea and patches are zechs6437's, both under the MIT License:
--
-- Copyright (c) 2021 banggugyangu
-- Copyright (c) 2017 zechs6437 [github.com/zechs6437]
--
-- Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated
-- documentation files (the "Software"), to deal in the Software without restriction, including without limitation the
-- rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to
-- permit persons to whom the Software is furnished to do so, subject to the following conditions:
--
-- The above copyright notice and this permission notice shall be included in all copies or substantial portions of
-- the Software.
--
-- THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO
-- THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
-- AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
-- TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
-- SOFTWARE.

local MOVE_PATCHES = {   -- { pattern, the 7 bytes written there }
    { '8B81FC00000040', { 0x8B, 0x81, 0xFC, 0x00, 0x00, 0x00, 0x90 } },                -- job ability lock
    { '66FF81????????66C781????????0807C3', { 0x90, 0x90, 0x90, 0x90, 0x90, 0x90, 0x90 } }, -- engage lock
};
local moving = nil; -- while on: { { at, the 7 bytes that were there } } per patch

local function move_say(text) print(chat.header('meebSwap'):append(chat.message(text))); end

local function move_on()
    if (moving ~= nil) then move_say('ja0 ON'); return; end
    local at = { };
    for i, p in ipairs(MOVE_PATCHES) do
        at[i] = find(p[1], 0, 0);
        if (at[i] == 0) then move_say('ja0 is not available on this client.'); return; end
    end
    moving = { };
    for i, p in ipairs(MOVE_PATCHES) do
        moving[i] = { at[i], ashita.memory.read_array(at[i], 7) };
        ashita.memory.write_array(at[i], p[2]);
    end
    move_say('ja0 ON');
end

-- quiet: on unload, no chat line
function M.move_off(quiet)
    if (moving ~= nil) then
        for _, b in ipairs(moving) do ashita.memory.write_array(b[1], b[2]); end
        moving = nil;
    end
    if (not quiet) then move_say('ja0 OFF'); end
end

-- /meebui ja0 [on|off]: no word toggles
function M.move_command(arg)
    arg = arg and arg:lower() or nil;
    if (arg == 'on') then move_on();
    elseif (arg == 'off') then M.move_off();
    elseif (moving ~= nil) then M.move_off();
    else move_on(); end
end

return M;
