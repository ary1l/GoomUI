--[[
* goomui Job Change: changes main and sub job at a moogle without its menu (the Windower JobChange addon by Sammeh
* and Akaden, Copyright (c) 2017 Sammeh of Quetzalcoatl, BSD; its notice is at the end of this header), for Ashita.
* Always available (no switch); does nothing while an Ashita jobchange addon is loaded. /jc, and Settings > Job Change.
*
*   where ........ your Mog House (0x000A LoginState 1 on zone-in, else ZoneLines' client read), or Selbina, Mhaura,
*                  Tavnazian Safehold, Nashmau, Rabao, Kazham, Norg, Walk of Echoes [P1]/[P2], with a Moogle, Nomad
*                  Moogle, Green Thumb Moogle or Pilgrim Moogle within 6 yalms (entity distance is squared: <= 36).
*   packets ...... (atom0s XiPackets) out 0x0100 GP_CLI_COMMAND_MYROOM_JOB, 6 bytes sent as 8: MainJobIndex at 0x04,
*                  SupportJobIndex at 0x05 (the other 0). Nomad and Pilgrim Moogles are talked to first: out 0x001A
*                  GP_CLI_COMMAND_ACTION, 28 bytes: UniqueNo 0x04, ActIndex 0x08, ActionID 0x0A = 0 (talk); the
*                  mog menu it opens (in 0x002E GP_SERV_COMMAND_OPENMOGMENU) is blocked once, as the addon.
*   steps ........ the addon's fewest-changes plan (a temporary job, NIN DNC WAR MNK WHM BLM RDM THF, when the job
*                  wanted is the other slot's). Each step waits for the change to land, 6 s at most, instead of a
*                  fixed sleep: the server's in 0x001B (mjob_no at 0x08, sjob_no at 0x0B; Thorny) is seen first, then
*                  the client's own jobs (player memory, updated after the packet is handled) are waited for too.
*
* Copyright © 2017, Sammeh of Quetzalcoatl
* All rights reserved.
*
* Redistribution and use in source and binary forms, with or without
* modification, are permitted provided that the following conditions are met:
*
*     * Redistributions of source code must retain the above copyright
*       notice, this list of conditions and the following disclaimer.
*     * Redistributions in binary form must reproduce the above copyright
*       notice, this list of conditions and the following disclaimer in the
*       documentation and/or other materials provided with the distribution.
*     * Neither the name of JobChange nor the
*       names of its contributors may be used to endorse or promote products
*       derived from this software without specific prior written permission.
*
* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
* ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
* WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
* DISCLAIMED. IN NO EVENT SHALL Sammeh BE LIABLE FOR ANY
* DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
* (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
* LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND
* ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
* (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]--

require('common');
local bit   = require('bit');
local chat  = require('chat');
local imgui = require('imgui');
local W     = require('modules/widgets');

local J = { };

local TEMP = { 'NIN', 'DNC', 'WAR', 'MNK', 'WHM', 'BLM', 'RDM', 'THF' };
local ZONES = { ['selbina'] = true, ['mhaura'] = true, ['tavnazian safehold'] = true, ['nashmau'] = true,
    ['rabao'] = true, ['kazham'] = true, ['norg'] = true, ['walk of echoes [p1]'] = true, ['walk of echoes [p2]'] = true };
local MOOGLES = { ['Moogle'] = true, ['Nomad Moogle'] = true, ['Green Thumb Moogle'] = true, ['Pilgrim Moogle'] = true };
local POKE = { ['Nomad Moogle'] = true, ['Pilgrim Moogle'] = true };   -- talked to first (no menu packet otherwise)
local STEP_WAIT, POKE_WAIT, GAP = 6, 1, 0.3;   -- seconds

local mog = nil;             -- in a Mog House, from the last zone-in (nil: no zone-in seen since load)
local run = nil;             -- { steps, i, at, want_main, want_sub, poked }
local seen = { };            -- jobs from the last 0x001B: { main, sub }
local last = '';             -- the last line said (shown on the page)
local ids = nil;             -- 'war' -> 1 ...

local function say(m) last = m; print(chat.header('goomui'):append(chat.message('Job Change: ' .. m))); end
local function oops(m) last = m; print(chat.header('goomui'):append(chat.error('Job Change: ' .. m))); end

local function res() return AshitaCore:GetResourceManager(); end
local function abbr(id) return res():GetString('jobs.names_abbr', id) or ('#' .. tostring(id)); end
local function job_ids()
    if (ids == nil) then
        ids = { };
        for id = 1, 22 do
            local a = res():GetString('jobs.names_abbr', id);
            if (a ~= nil and a ~= '') then ids[a:lower()] = id; end
        end
    end
    return ids;
end

local function player() return AshitaCore:GetMemoryManager():GetPlayer(); end
local function jobs_now() local p = player(); return p:GetMainJob(), p:GetSubJob(); end
local function level(id) return player():GetJobLevel(id) or 0; end

local function standalone()
    local ok, r = pcall(function () return AddonManager:IsLoaded('jobchange'); end);
    return ok and r == true;
end

local function in_mog()
    if (mog ~= nil) then return mog; end
    local ok, r = pcall(function () return require('modules/zl/client').in_mog(); end);
    return ok and r == true;
end

local function zone_ok()
    if (in_mog()) then return true; end
    local party = AshitaCore:GetMemoryManager():GetParty();
    local name = res():GetString('zones.names', party:GetMemberZone(0)) or '';
    return ZONES[name:lower()] == true;
end

local function find_moogle()
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    for i = 1, 0x3FF do
        if ((ent:GetServerId(i) or 0) ~= 0 and MOOGLES[ent:GetName(i) or ''] and (ent:GetDistance(i) or 99) <= 36) then
            return { id = ent:GetServerId(i), index = i, name = ent:GetName(i) };
        end
    end
    return nil;
end

local function send_job(job, main)
    local head = bit.bor(0x100, bit.lshift(8 / 4, 9));
    AshitaCore:GetPacketManager():AddOutgoingPacket(0x100, {
        bit.band(head, 0xFF), bit.rshift(head, 8), 0x00, 0x00, main and job or 0, main and 0 or job, 0x00, 0x00 });
end

local function send_talk(npc)
    local head = bit.bor(0x1A, bit.lshift(28 / 4, 9));
    local b = { bit.band(head, 0xFF), bit.rshift(head, 8), 0x00, 0x00 };
    for k = 0, 3 do b[#b + 1] = bit.band(bit.rshift(npc.id, 8 * k), 0xFF); end
    b[#b + 1], b[#b + 2] = bit.band(npc.index, 0xFF), bit.rshift(npc.index, 8);
    for _ = 1, 18 do b[#b + 1] = 0x00; end   -- ActionID 0 (talk), ActionBuf zeros
    AshitaCore:GetPacketManager():AddOutgoingPacket(0x1A, b);
end

-- a temporary job: unlocked, and neither of the two jobs held while it is used
local function temp_job(main_id, sub_id)
    for _, a in ipairs(TEMP) do
        local id = job_ids()[a:lower()];
        if (id ~= nil and id ~= main_id and id ~= sub_id and level(id) > 0) then return id; end
    end
    return nil;
end

-- the addon's plan: { { job id, main?, temp? } ... } from the job ids wanted (nil: leave that slot)
local function plan(main_id, sub_id, reset)
    local cm, cs = jobs_now();
    local out = { };
    local function add(id, is_main, temp) out[#out + 1] = { id, is_main, temp }; end
    if (main_id ~= nil and main_id == cs) then
        if (sub_id ~= nil and sub_id == cm) then
            add(temp_job(cm, cs), false, true);
            add(main_id, true);
            add(sub_id, false);
        else
            if (sub_id ~= nil) then add(sub_id, false); else add(temp_job(cm, cs), false, true); end
            add(main_id, true);
        end
    elseif (sub_id ~= nil and sub_id == cm) then
        if (main_id ~= nil) then add(main_id, true); else add(temp_job(cm, cs), true, true); end
        add(sub_id, false);
    else
        if (main_id ~= nil) then add(main_id, true); end
        if (sub_id ~= nil) then
            if (reset) then add(temp_job(cm, cs), false, true); end
            add(sub_id, false);
        end
    end
    for _, s in ipairs(out) do if (s[1] == nil) then return nil; end end
    return out;
end

-- Change to main / sub (abbreviations, or nil to leave that slot). reset: the sub job off and back on.
function J.change(main, sub, reset)
    if (standalone()) then oops('The jobchange addon is loaded: /addon unload jobchange'); return; end
    if (run ~= nil) then oops('Still changing jobs.'); return; end
    local cm, cs = jobs_now();
    if (cm == nil or cm == 0) then oops('Not in game yet.'); return; end
    local main_id = main and job_ids()[main:lower()] or nil;
    local sub_id = sub and job_ids()[sub:lower()] or nil;
    if (main ~= nil and (main_id == nil or level(main_id) == 0)) then oops(main:upper() .. ' is not a job you have.'); return; end
    if (sub ~= nil and (sub_id == nil or level(sub_id) == 0)) then oops(sub:upper() .. ' is not a job you have.'); return; end
    if (reset) then sub_id = cs; end
    if (main_id == cm) then main_id = nil; end
    if (sub_id == cs and not reset) then sub_id = nil; end
    if (main_id == nil and sub_id == nil) then say('No change needed.'); return; end
    if (not zone_ok()) then
        oops('Job change works in your Mog House, and at the moogles in Selbina, Mhaura, Tavnazian Safehold, Nashmau, '
            .. 'Rabao, Kazham, Norg and the Walk of Echoes.');
        return;
    end
    local npc = find_moogle();
    if (npc == nil) then oops('Stand closer to a moogle (6 yalms).'); return; end
    local steps = plan(main_id, sub_id, reset);
    if (steps == nil) then oops('No temporary job to swap through (NIN, DNC, WAR, MNK, WHM, BLM, RDM or THF).'); return; end
    run = { steps = steps, i = 0, at = os.clock(), poked = false };
    if (POKE[npc.name]) then
        run.poked = true;
        run.at = os.clock() + POKE_WAIT;
        send_talk(npc);
    end
end

-- done once the client shows it (memory is written after the packet event, so the packet alone is too early);
-- if the server said so but the client still shows the old job a second later, that counts too
local function step_done(s, now)
    local m, sb = jobs_now();
    local mem = s[2] and (m == s[1]) or ((not s[2]) and sb == s[1]);
    if (mem) then return true; end
    local pkt = s[2] and (seen.main == s[1]) or ((not s[2]) and seen.sub == s[1]);
    if (pkt and seen.at ~= nil and now - seen.at > 1) then return true; end
    return false;
end

local function tick()
    if (run == nil) then return; end
    local now = os.clock();
    if (now < run.at) then return; end
    local s = run.steps[run.i];
    if (s ~= nil and not s.sent_at) then return; end
    if (s ~= nil and not step_done(s, now)) then
        if (now - s.sent_at > STEP_WAIT) then
            oops(('The %s job change to %s did not go through.'):fmt(s[2] and 'main' or 'sub', abbr(s[1])));
            run = nil;
        end
        return;
    end
    run.i = run.i + 1;
    s = run.steps[run.i];
    if (s == nil) then
        local m, sb = jobs_now();
        for _, st in ipairs(run.steps) do   -- (the last step for each slot is what it ends on)
            if (st[2]) then m = st[1]; else sb = st[1]; end
        end
        say(('Now %s/%s.'):fmt(abbr(m), abbr(sb)));
        run = nil;
        return;
    end
    seen = { };
    if (s[3]) then
        say(('%s job to %s for a moment.'):fmt(s[2] and 'Main' or 'Sub', abbr(s[1])));
    end
    send_job(s[1], s[2]);
    s.sent_at = now;
    run.at = now + GAP;
end

local function packet_in(e)
    if (e.id == 0x000A) then
        mog = (struct.unpack('I', e.data, 0x80 + 1) == 1);   -- LoginState 1: SAVE_LOGIN_STATE_MYROOM
    elseif (e.id == 0x001B) then
        seen = { main = struct.unpack('B', e.data, 0x08 + 1), sub = struct.unpack('B', e.data, 0x0B + 1), at = os.clock() };
    elseif (e.id == 0x002E and run ~= nil and run.poked) then
        run.poked = false;
        e.blocked = true;   -- the moogle's menu: not opened (the addon does the same)
    end
end

local HELP = {
    '/jc <job>: main job.  /jc main <job>, /jc sub <job>.  /jc <main>/<sub> (either may be left out, as /jc /nin).',
    '/jc reset: sub job off and back on.  At a moogle: your Mog House, or the nomad moogles in outpost towns.',
};
local function command(e)
    local a = e.command:args();
    if (#a == 0 or a[1]:lower() ~= '/jc') then return; end
    if (standalone()) then return; end
    e.blocked = true;
    local c = a[2] and a[2]:lower() or nil;
    if (c == nil) then
        if (J.on_open ~= nil) then J.on_open(); end
    elseif (c == 'help') then
        for _, l in ipairs(HELP) do say(l); end
    elseif (c == 'reset') then
        J.change(nil, nil, true);
    elseif ((c == 'main' or c == 'sub') and a[3]) then
        if (c == 'main') then J.change(a[3], nil); else J.change(nil, a[3]); end
    elseif (c:find('[/\\]')) then
        local m, s = c:gsub('\\', '/'):match('^([^/]*)/([^/]*)$');
        if (m == nil) then for _, l in ipairs(HELP) do say(l); end return; end
        J.change((m ~= '') and m or nil, (s ~= '') and s or nil);
    else
        J.change(c, nil);
    end
end

local report = require('modules/report');
local function always() return true; end
report.hook('d3d_present', 'goomui_jc_tick', 'Job Change', tick, always);
report.hook('packet_in', 'goomui_jc_in', 'Job Change packets', packet_in, always);
report.hook('command', 'goomui_jc_cmd', 'Job Change command', command, always);

----------------------------------------------------------------------------------------------------
-- Settings > Job Change
----------------------------------------------------------------------------------------------------
local pick = { main = { 0 }, sub = { 0 } };
local function job_combo(id, buf, list)
    local names = { 'Keep' };
    for _, j in ipairs(list) do names[#names + 1] = abbr(j) .. ' ' .. tostring(level(j)); end
    imgui.PushItemWidth(imgui.GetFontSize() * 6);
    imgui.Combo(id, buf, table.concat(names, '\0') .. '\0');
    imgui.PopItemWidth();
end

function J.page()
    W.section('Job Change', 'Changes your jobs at a moogle without its menu (Sammeh and Akaden\'s JobChange). Also /jc; '
        .. '/jc help lists its commands.');
    if (standalone()) then
        W.warn('The jobchange addon is loaded: /addon unload jobchange');
        return;
    end
    local cm, cs = jobs_now();
    if (cm == nil or cm == 0) then imgui.TextDisabled('Not in game.'); return; end
    imgui.Text(('Now %s %d / %s %d'):fmt(abbr(cm), level(cm), abbr(cs), level(cs)));
    local list = { };
    for id = 1, 22 do if (level(id) > 0) then list[#list + 1] = id; end end
    W.row_label('Main', imgui.GetFontSize() * 4);
    job_combo('##jc_main', pick.main, list);
    imgui.SameLine();
    W.row_label('Sub', imgui.GetCursorPosX() + imgui.GetFontSize() * 2.5);
    job_combo('##jc_sub', pick.sub, list);
    imgui.SameLine();
    local m, s = list[pick.main[1]], list[pick.sub[1]];
    if (imgui.Button('Change##jc_go')) then
        J.change(m and abbr(m) or nil, s and abbr(s) or nil);
    end
    W.hover('Stand by a moogle: your Mog House, or the nomad moogles in Selbina, Mhaura, Tavnazian Safehold, Nashmau, '
        .. 'Rabao, Kazham, Norg and the Walk of Echoes.');
    imgui.SameLine();
    if (imgui.Button('Reset sub##jc_reset')) then J.change(nil, nil, true); end
    W.hover('Your sub job off and back on (/jc reset).');
    if (last ~= '') then W.warn(last, true); end
    if (m ~= nil or s ~= nil) then
        imgui.TextDisabled(('On a hotbar or macro: /jc %s/%s'):fmt(m and abbr(m):lower() or '', s and abbr(s):lower() or ''));
    else
        imgui.TextDisabled('On a hotbar or macro: /jc war/nin, /jc sub sam, /jc reset');
    end
end

return J;
