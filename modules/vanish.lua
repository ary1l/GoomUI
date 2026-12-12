--[[
* goomui Vanish: hides other players' models on your screen (the Vanish addon, Copyright (c) 2026 Broguypal,
* BSD 3-Clause, github.com/Broguypal/Addons; its notice is at the end of this header), inside goomui.
* Off until turned on (Settings > Vanish; key vanish_on in bar.lua). /vanish (or /van) and its commands as before.
*
*   settings ..... config/addons/goomui/<Name>_<id>/vanish.lua (alias 'vanish'): mode, blacklist, whitelist.
*   how .......... as the addon's native module: on every player entity (Type 0, not you), bit 0x1000 of
*                  Render.Flags1 (entity +0x124; Ashita SDK ffxi/entity.h) hides the model. Only that bit, and only on
*                  entities this module set it on, is ever cleared again. Nothing is sent and no packet is read.
*   modes ........ vanish: the blacklist is hidden. vanishga: only the whitelist, your party and alliance are drawn.
*
* Copyright © 2026 Broguypal
*
* Redistribution and use in source and binary forms, with or without
* modification, are permitted provided that the following conditions are met:
*
* 1. Redistributions of source code must retain the above copyright notice, this
*    list of conditions and the following disclaimer.
*
* 2. Redistributions in binary form must reproduce the above copyright notice,
*    this list of conditions and the following disclaimer in the documentation
*    and/or other materials provided with the distribution.
*
* 3. Neither the name of the copyright holder nor the names of its contributors
*    may be used to endorse or promote products derived from this software
*    without specific prior written permission.
*
* THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS" AND
* ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE IMPLIED
* WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
* DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE FOR
* ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL DAMAGES
* (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES;
* LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON
* ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT
* (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
* SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
]]--

require('common');
local bit      = require('bit');
local chat     = require('chat');
local imgui    = require('imgui');
local settings = require('settings');
local W        = require('modules/widgets');

local V = { };

V.defaults = T{
    mode      = 'vanish',     -- vanish or vanishga
    blacklist = T{ },         -- lower-case names: hidden in Vanish mode
    whitelist = T{ },         -- lower-case names: drawn in Vanishga mode (with your party and alliance)
};

local HIDE_BIT = 0x1000;      -- Render.Flags1 (as the addon)
local MAX_INDEX = 0x900;      -- entity indices swept (as the addon)
local REFRESH = 0.25;         -- seconds between full sweeps (the addon's list refresh); listed players each frame
local cfg, bar_cfg = nil, nil;
local on = false;
local hidden = { };           -- index -> true: this module set the bit
local players = { };          -- { index }: player entities found by the last full sweep
local exempt = { };           -- index -> true: you, your party and alliance
local last = 0;

local function say(m) print(chat.header('vanish'):append(chat.message(m))); end

local function set_of(list)
    local s = { };
    for _, n in ipairs(list or { }) do s[n] = true; end
    return s;
end
local function has(list, name)
    for _, n in ipairs(list or { }) do if (n == name) then return true; end end
    return false;
end
local function list_key(which)
    if (which == 'blacklist' or which == 'whitelist') then return which; end
    return (cfg and cfg.mode == 'vanishga') and 'whitelist' or 'blacklist';
end

----------------------------------------------------------------------------------------------------
-- hiding
----------------------------------------------------------------------------------------------------
local function apply(ent, i, hide)
    local f = ent:GetRenderFlags1(i) or 0;
    if (hide) then
        if (bit.band(f, HIDE_BIT) == 0) then ent:SetRenderFlags1(i, bit.bor(f, HIDE_BIT)); end
        hidden[i] = true;
    elseif (hidden[i]) then
        if (bit.band(f, HIDE_BIT) ~= 0) then ent:SetRenderFlags1(i, bit.band(f, bit.bnot(HIDE_BIT))); end
        hidden[i] = nil;
    end
end

local function restore_all()
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    for i in pairs(hidden) do
        if (ent:GetRawEntity(i) ~= nil) then apply(ent, i, false); end
        hidden[i] = nil;
    end
end

local function refresh_exempt()
    exempt = { };
    local party = AshitaCore:GetMemoryManager():GetParty();
    for m = 0, 17 do
        if (party:GetMemberIsActive(m) ~= 0) then
            local idx = party:GetMemberTargetIndex(m) or 0;
            if (idx > 0) then exempt[idx] = true; end
        end
    end
end

local function hide_of(ent, i, black, white)
    if (exempt[i]) then return false; end
    local name = (ent:GetName(i) or ''):lower();
    if (cfg.mode == 'vanishga') then return name == '' or not white[name]; end
    return name ~= '' and black[name] == true;
end

-- every frame: the players found by the last sweep; every REFRESH s: a full sweep (new players, zone, party)
local function tick()
    if (cfg == nil) then return; end
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    local black, white = set_of(cfg.blacklist), set_of(cfg.whitelist);
    local now = os.clock();
    if (now - last >= REFRESH) then
        last = now;
        refresh_exempt();
        players = { };
        for i = 1, MAX_INDEX - 1 do
            if (ent:GetRawEntity(i) == nil) then
                hidden[i] = nil;
            elseif (ent:GetType(i) == 0) then
                players[#players + 1] = i;
            elseif (hidden[i]) then
                apply(ent, i, false);
            end
        end
    end
    for _, i in ipairs(players) do
        if (ent:GetRawEntity(i) ~= nil) then apply(ent, i, hide_of(ent, i, black, white)); end
    end
end

function V.hidden_count()
    local n = 0;
    for _ in pairs(hidden) do n = n + 1; end
    return n;
end

----------------------------------------------------------------------------------------------------
-- lists, mode
----------------------------------------------------------------------------------------------------
function V.set_mode(m)
    if (cfg == nil or (m ~= 'vanish' and m ~= 'vanishga')) then return; end
    cfg.mode = m;
    settings.save('vanish');
end
function V.add(which, name)
    local key = list_key(which);
    name = (name or ''):gsub('^%s+', ''):gsub('%s+$', ''):lower();
    if (cfg == nil or name == '' or has(cfg[key], name)) then return false; end
    cfg[key][#cfg[key] + 1] = name;
    table.sort(cfg[key]);
    settings.save('vanish');
    return true;
end
function V.remove(which, name)
    local key = list_key(which);
    if (cfg == nil) then return false; end
    for i, n in ipairs(cfg[key]) do
        if (n == (name or ''):lower()) then
            table.remove(cfg[key], i);
            settings.save('vanish');
            return true;
        end
    end
    return false;
end
function V.clear(which)
    local key = list_key(which);
    if (cfg == nil) then return; end
    cfg[key] = T{ };
    settings.save('vanish');
end

-- the name of your current target when it is another player, else nil
function V.target_name()
    local t = AshitaCore:GetMemoryManager():GetTarget();
    local i = t and t:GetTargetIndex(0) or 0;
    if (i == 0 or exempt[i]) then return nil; end
    local ent = AshitaCore:GetMemoryManager():GetEntity();
    if (ent:GetRawEntity(i) == nil or ent:GetType(i) ~= 0) then return nil; end
    local n = ent:GetName(i);
    return (n ~= nil and n ~= '') and n or nil;
end

----------------------------------------------------------------------------------------------------
-- /vanish, /van (the addon's commands)
----------------------------------------------------------------------------------------------------
local HELP = {
    '/vanish (or /van): open the Vanish page.  vanish | vanishga | cycle: the mode.',
    'add <name> | remove <name>: the active mode\'s list.  blacklist add|remove <name>, whitelist add|remove <name>.',
    'list: both lists.  clear: empty the active mode\'s list.  To bind a key: /bind <key> /vanish cycle',
};
local function mode_line()
    return (cfg.mode == 'vanishga') and 'Vanishga mode: only the whitelist, your party and your alliance are drawn.'
        or 'Vanish mode: everyone on the blacklist is hidden.';
end
local function command(e)
    local a = e.command:args();
    if (#a == 0 or (a[1]:lower() ~= '/vanish' and a[1]:lower() ~= '/van')) then return; end
    e.blocked = true;
    if (cfg == nil) then return; end
    local sub = a[2] and a[2]:lower() or nil;
    if (sub == nil) then if (V.on_open ~= nil) then V.on_open(); end
    elseif (sub == 'vanish' or sub == 'vanishga') then V.set_mode(sub); say(mode_line());
    elseif (sub == 'cycle') then V.set_mode((cfg.mode == 'vanish') and 'vanishga' or 'vanish'); say(mode_line());
    elseif ((sub == 'add' or sub == 'remove') and a[3]) then
        local key = list_key(nil);
        local ok = (sub == 'add') and V.add(key, a[3]) or V.remove(key, a[3]);
        say(('%s %s the %s.'):fmt(a[3], ok and ((sub == 'add') and 'added to' or 'removed from')
            or ((sub == 'add') and 'is already on' or 'is not on'), key));
    elseif ((sub == 'blacklist' or sub == 'whitelist') and a[3] and a[4]) then
        local add = a[3]:lower() == 'add';
        local ok = add and V.add(sub, a[4]) or V.remove(sub, a[4]);
        say(('%s %s the %s.'):fmt(a[4], ok and (add and 'added to' or 'removed from')
            or (add and 'is already on' or 'is not on'), sub));
    elseif (sub == 'list') then
        say('Blacklist: ' .. ((#cfg.blacklist > 0) and table.concat(cfg.blacklist, ', ') or '(empty)'));
        say('Whitelist: ' .. ((#cfg.whitelist > 0) and table.concat(cfg.whitelist, ', ') or '(empty)'));
    elseif (sub == 'clear') then V.clear(nil); say(('The %s is empty.'):fmt(list_key(nil)));
    else
        for _, l in ipairs(HELP) do say(l); end
    end
end

----------------------------------------------------------------------------------------------------
-- on / off, settings
----------------------------------------------------------------------------------------------------
function V.start()
    if (on) then return; end
    local report = require('modules/report');
    ashita.events.register('d3d_present', 'goomui_vanish', report.wrap('Vanish', tick));
    ashita.events.register('command', 'goomui_vanish_cmd', report.wrap('Vanish command', command));
    on, last = true, 0;
end
function V.stop()
    if (not on) then return; end
    ashita.events.unregister('d3d_present', 'goomui_vanish');
    ashita.events.unregister('command', 'goomui_vanish_cmd');
    on = false;
    pcall(restore_all);
end
function V.running() return on; end
V.unload = V.stop;

-- the vanish settings table (load and character switch); bar: goomui's bar table (vanish_on)
function V.set_cfg(s)
    cfg = s;
    if (on) then pcall(restore_all); last = 0; end
end
function V.set_bar(b)
    bar_cfg = b;
    if (b ~= nil and b.vanish_on) then V.start(); else V.stop(); end
end

----------------------------------------------------------------------------------------------------
-- Settings > Vanish
----------------------------------------------------------------------------------------------------
local ui = { black = { '' }, white = { '' } };

-- one list: its names with Remove, then a name box with Add and Add target
local function list_box(key, title, tip, buf)
    local fs = imgui.GetFontSize();
    W.section(title, tip);
    if (#cfg[key] == 0) then imgui.TextDisabled('Nobody yet.'); end
    local gone = nil;
    for _, n in ipairs(cfg[key]) do
        if (imgui.SmallButton('Remove##van_rm_' .. key .. n)) then gone = n; end
        imgui.SameLine();
        imgui.Text((n:gsub('^%l', string.upper)));
    end
    if (gone ~= nil) then V.remove(key, gone); end
    imgui.PushItemWidth(fs * 10);
    if (imgui.InputTextWithHint ~= nil) then imgui.InputTextWithHint('##van_in_' .. key, 'name', buf, 24);
    else imgui.InputText('##van_in_' .. key, buf, 24); end
    imgui.PopItemWidth();
    imgui.SameLine();
    if (imgui.Button('Add##van_add_' .. key) and V.add(key, buf[1])) then buf[1] = ''; end
    imgui.SameLine();
    local t = V.target_name();
    if (t ~= nil) then
        if (imgui.Button('Add ' .. t .. '##van_tg_' .. key)) then V.add(key, t); end
        W.hover('Your target.');
    else
        imgui.TextDisabled('or target a player');
        W.hover('Target another player (not you or your party), and a button to add them shows here.');
    end
end

function V.page()
    local fs = imgui.GetFontSize();
    W.section('Vanish', 'Vanish (Broguypal\'s addon) inside goomui: hides other players\' models on your screen only. '
        .. 'Nothing is sent to the server. Unload the vanish addon when this is on, or /vanish runs twice.');
    local v = { bar_cfg ~= nil and bar_cfg.vanish_on == true };
    if (imgui.Checkbox('Use Vanish##van_on', v) and bar_cfg ~= nil) then
        bar_cfg.vanish_on = v[1];
        V.set_bar(bar_cfg);
        settings.save('bar');
    end
    W.hover('This character. Also /vanish (or /van); /vanish help lists its commands.');
    if (not on or cfg == nil) then return; end
    imgui.SameLine();
    imgui.TextDisabled(('Hiding %d now'):fmt(V.hidden_count()));
    local pick = W.choice_row('Mode', { { 'vanish', 'Hide the blacklist' }, { 'vanishga', 'Show only the whitelist' } },
        cfg.mode, 'van_mode', fs * 4);
    W.hover('Hide the blacklist: Vanish mode. Show only the whitelist: Vanishga mode, which also draws your party and '
        .. 'alliance. /vanish cycle swaps them; to bind a key: /bind <key> /vanish cycle');
    if (pick ~= nil) then V.set_mode(pick); end
    list_box('blacklist', 'Blacklist', 'Hidden in Vanish mode (Hide the blacklist).', ui.black);
    list_box('whitelist', 'Whitelist', 'Drawn in Vanishga mode (Show only the whitelist), with your party and alliance.',
        ui.white);
end

return V;
