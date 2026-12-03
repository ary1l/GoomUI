--[[
* goomui: Absorb-TP row on the target bar. Thorny's AbsorbMonitor, read from 0x028 (modules/action.lua, XiPackets
* GP_SERV_COMMAND_BATTLE2); resends skipped (modules/dupes.lua).
*   absorb ... cmd_no 4 (magic finish), cmd_arg 275 (Absorb-TP), the first target's first result message 454
*              ('<actor> casts <spell>. <n> TP drained from <target>.', Windower resources action_messages): anyone's.
*              Keeps the TP drained (result value), the time and the mob; the weapon skill count restarts at 0.
*   ws ....... cmd_no 3 (weapon skill finish) with that mob among its targets: + 1 per action.
* Cleared on zone (0x00A), when the mob dies or despawns (0x00E HP 0 / status 2 or 3, as mobmarks reads it) and when
* its entity reads 0 HP (as AbsorbMonitor checks).
--]]

local parse_action = require('modules/action');
local dupes = require('modules/dupes');

local M = {};

local ABSORB_TP, MSG_DRAINED, CMD_MAGIC, CMD_WS = 275, 454, 4, 3;

local cur = nil; -- { id = mob server id, amount = TP drained, at = os.clock(), ws = count, name = cached }

function M.clear() cur = nil; end

-- want: the Target bar page's switch; off = nothing kept.
function M.packet_in(e, want)
    local id = e.id;
    if (id == 0x00A or not want) then cur = nil; return; end
    if (id == 0x00E) then -- HP / status only when the update mask has 0x04
        if (cur == nil) then return; end
        local d = e.data;
        if (bit.band(d:byte(11) or 0, 0x04) ~= 0 and struct.unpack('I4', d, 0x04 + 1) == cur.id) then
            local hpp, st = d:byte(31) or 0, d:byte(32) or 0;
            if (hpp == 0 or st == 2 or st == 3) then cur = nil; end
        end
        return;
    end
    if (id ~= 0x028 or dupes.repeated(e)) then return; end
    local ok, a = pcall(parse_action, e);
    if (not ok or a == nil) then return; end
    if (a.category == CMD_MAGIC and a.param == ABSORB_TP) then
        local tg = a.targets[1];
        local r = tg and tg.results[1];
        if (r ~= nil and r.message == MSG_DRAINED) then
            cur = { id = tg.id, amount = r.value, at = os.clock(), ws = 0 };
        end
    elseif (a.category == CMD_WS and cur ~= nil) then
        for t = 1, #a.targets do
            if (a.targets[t].id == cur.id) then cur.ws = cur.ws + 1; end
        end
    end
end

-- The last absorb: TP drained, seconds since, weapon skills on that mob since, its name (nil: not loaded yet), its
-- server id. nil when there is none.
function M.get()
    local c = cur;
    if (c == nil) then return nil; end
    local idx = bit.band(c.id, 0xFFF);
    if (idx < 0x900) then
        local ent = AshitaCore:GetMemoryManager():GetEntity();
        if (ent:GetServerId(idx) == c.id) then
            if (ent:GetHPPercent(idx) == 0) then cur = nil; return nil; end
            if (c.name == nil) then c.name = ent:GetName(idx); end
        end
    end
    return c.amount, os.clock() - c.at, c.ws, c.name, c.id;
end

return M;
