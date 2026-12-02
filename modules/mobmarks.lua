--[[
* goomui: per-mob marks for the target panel, read from 0x028 (modules/action.lua) alone, so they work the same with or
* without GoomSwap.
*
* Treasure Hunter
*   tag ...... your melee, ranged, weapon skill or ability on the mob (cmd_no 1 2 3 6), or your spell, step or Effusion
*              that landed on it (4 14 15: first result not missed, its message not a resist / no effect / miss / out
*              of range one). GoomSwap's TH tag rule (gcruntime.lua TAGCAT / NOLAND).
*   level .... the value of a TH proc, anyone's (proc message 603, 'Treasure Hunter effectiveness against <mob>
*              increases to <n>'; AAEV reads it the same way). BG-Wiki: a mob's starting TH caps at 8; procs raise it
*              to 12, 14 with THF job point gifts.
* Skillchain
*   a result whose proc message is a skillchain (modules/aaev_data.lua: 288-301, 385-398, 767-770) opens a 10 s burst
*   window on that mob; another weapon skill on it without one ends it (BG-Wiki Magic Burst; GoomSwap's MBWindow).
*   A chain inside an open window counts as the next step (2, 3, ...). Burst elements: GoomSwap's MBELEM.
* Both clear on zone (0x00A) and when the mob dies or despawns (0x00E, as ring.lua reads it).
--]]

local parse_action = require('modules/action');
local dupes = require('modules/dupes');
local SC_MSG = require('modules/aaev_data').skillchain_messages;

local M = {};

local TH_PROC, MB_WINDOW = 603, 10;
M.WINDOW = MB_WINDOW;
local TAGCAT = { [1] = 'any', [2] = 'any', [3] = 'any', [6] = 'any', [4] = 'landed', [14] = 'landed', [15] = 'landed' };
local NOLAND = {};
for _, m in ipairs({ 4, 75, 78, 85, 114, 154, 156, 158, 198, 217, 219, 283, 284, 313, 323, 324, 328, 423, 653, 654,
                     655, 656, 658, 659 }) do NOLAND[m] = true; end

M.ELEMENTS = {
    Liquefaction = { 'Fire' }, Induration = { 'Ice' }, Detonation = { 'Wind' }, Scission = { 'Earth' },
    Impaction = { 'Thunder' }, Reverberation = { 'Water' }, Transfixion = { 'Light' }, Compression = { 'Dark' },
    Fusion = { 'Fire', 'Light' }, Fragmentation = { 'Wind', 'Thunder' }, Distortion = { 'Ice', 'Water' },
    Gravitation = { 'Earth', 'Dark' },
    Light = { 'Fire', 'Wind', 'Thunder', 'Light' }, Darkness = { 'Ice', 'Earth', 'Water', 'Dark' },
    Radiance = { 'Fire', 'Wind', 'Thunder', 'Light' }, Umbra = { 'Ice', 'Earth', 'Water', 'Dark' },
};

local tag, lvl, procAt = {}, {}, {}; -- server id -> true / TH level / os.clock() of that proc
local win = {};                      -- server id -> { prop, step, t (os.clock() it opened) }

function M.clear()
    tag, lvl, procAt, win = {}, {}, {}, {};
end

local function forget(id)
    tag[id], lvl[id], procAt[id], win[id] = nil, nil, nil, nil;
end

-- want_th / want_sc: the Target bar page's switches; off = nothing kept for it.
function M.packet_in(e, want_th, want_sc)
    local id = e.id;
    if (id == 0x00A) then M.clear(); return; end
    if (id == 0x00E) then -- HP / status only when the update mask has 0x04
        local d = e.data;
        if (bit.band(d:byte(11) or 0, 0x04) ~= 0) then
            local hpp, st = d:byte(31) or 0, d:byte(32) or 0;
            if (hpp == 0 or st == 2 or st == 3) then forget(struct.unpack('I4', d, 0x04 + 1)); end
        end
        return;
    end
    if (id ~= 0x028 or not (want_th or want_sc) or dupes.repeated(e)) then return; end
    local ok, a = pcall(parse_action, e);
    if (not ok or a == nil) then return; end
    local now = os.clock();
    local tagcat = want_th and TAGCAT[a.category] or nil;
    if (tagcat ~= nil and a.actor ~= AshitaCore:GetMemoryManager():GetParty():GetMemberServerId(0)) then tagcat = nil; end
    for t = 1, #a.targets do
        local tg = a.targets[t];
        local r1 = tg.results[1];
        if (tagcat ~= nil and (tagcat == 'any' or (r1 ~= nil and r1.miss == 0 and not NOLAND[r1.message]))) then
            tag[tg.id] = true;
        end
        if (want_th) then
            for r = 1, #tg.results do
                local p = tg.results[r].proc;
                if (p ~= nil and p.message == TH_PROC) then lvl[tg.id], procAt[tg.id] = p.value, now; end
            end
        end
        if (want_sc) then
            local sc = (r1 ~= nil and r1.proc ~= nil) and SC_MSG[r1.proc.message] or nil;
            if (sc ~= nil) then
                local old = win[tg.id];
                local step = (old ~= nil and now - old.t <= MB_WINDOW) and (old.step + 1) or 2;
                win[tg.id] = { prop = sc.name, step = step, t = now };
            elseif (a.category == 3) then
                win[tg.id] = nil;
            end
        end
    end
end

-- Treasure Hunter on sid: tagged by you (bool), level from the last proc (nil: none seen), s since that proc.
function M.th(sid)
    local at = procAt[sid];
    return tag[sid] == true, lvl[sid], at and (os.clock() - at) or nil;
end

-- Open burst window on sid: property, step, s left; nil when none.
function M.sc(sid)
    local w = win[sid];
    if (w == nil) then return nil; end
    local left = MB_WINDOW - (os.clock() - w.t);
    if (left <= 0) then win[sid] = nil; return nil; end
    return w.prop, w.step, left;
end

return M;
