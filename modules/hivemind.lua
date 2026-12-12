--[[
* goomui Hivemind: relays tells and linkshell chat between your characters on this PC (the Hivemind addon,
* Copyright (c) 2026 Broguypal, BSD 3-Clause, github.com/Broguypal/Addons; Ashita v4 port by Tyler; its notice is at
* the end of this header), inside goomui. Off until turned on (Settings > Hivemind; key hivemind_on in bar.lua).
*
*   settings ..... config/addons/goomui/<Name>_<id>/hivemind.lua (alias 'hivemind'). The first time, the character's
*                  config/addons/hivemind/<Name>_<id>/settings.lua is brought over.
*   sharing ...... as the port: Win32 shared memory 'Local\HivemindV1_Shm' (128 slots) and mutex
*                  'Local\HivemindV1_Mtx', lines 'kind|from|arg|body'. Same names and format as the addon, so a
*                  character running the addon and one running this hear each other.
*   packets ...... (atom0s XiPackets) in 0x0017 GP_SERV_CHAT_STD: Kind 0x04 (tell 3, linkshell 5, linkshell 2 27),
*                  sName[15] 0x08, Mes 0x17. out 0x00B5 GP_CLI_CHAT_STD: Kind 0x04 (linkshell 5, linkshell 2 27),
*                  Str 0x06: your own linkshell lines, which the server does not send back.
*   colours ...... numbered as the battle log's (modules/chatlog.lua colour_text), picked on the Colours page's picker.
*   addon ........ while the standalone hivemind addon is loaded, this does nothing (/addon unload hivemind).
*
* BSD 3-Clause License
*
* Copyright (c) 2026 Broguypal
* All rights reserved.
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
* 3. Neither the name of Broguypal nor the names of its contributors may be used
*    to endorse or promote products derived from this software without specific
*    prior written permission.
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
local chat     = require('chat');
local ffi      = require('ffi');
local imgui    = require('imgui');
local settings = require('settings');
local W        = require('modules/widgets');

local H = { };

H.defaults = T{
    relay_tells     = true,
    relay_linkshell = true,
    relay_own       = true,    -- linkshell lines you type yourself
    plain_output    = false,   -- as goomui messages, not as tell / linkshell lines
    online_timeout  = 20,      -- seconds without a heartbeat before a character counts as gone
    heartbeat       = 5,
    poll_interval   = 0.2,
    dedupe_window   = 6,       -- seconds the same sender and text is shown once (one linkshell on two characters)
    in_mode   = T{ tell = 3, ls1 = 5, ls2 = 27 },   -- 0x0017 Kind
    send_mode = T{ ls1 = 5, ls2 = 27 },             -- 0x00B5 Kind
    out_mode  = T{ tell = 3, ls1 = 5, ls2 = 5 },    -- chat log type the relayed line is added as
    colour    = T{ tell = 0, ls1 = 0, ls2 = 0 },    -- battle log numbering; 0 = the line's own colour
    imported  = false,
};

local KINDS = { { 'tell', 'Tells' }, { 'ls1', 'Linkshell' }, { 'ls2', 'Linkshell 2' } };
local cfg, bar_cfg = nil, nil;
local on = false;
local addon_on, addon_at = false, -10;
local function say(m) print(chat.header('hivemind'):append(chat.message(m))); end
local function oops(m) print(chat.header('hivemind'):append(chat.error(m))); end

local function standalone()
    local now = os.clock();
    if (now - addon_at >= 1) then
        addon_at = now;
        local ok, r = pcall(function () return AddonManager:IsLoaded('hivemind'); end);
        addon_on = ok and r == true;
    end
    return addon_on;
end
function H.addon_loaded() return addon_on; end

----------------------------------------------------------------------------------------------------
-- shared memory (one declaration each: report.lua declares some of these too)
----------------------------------------------------------------------------------------------------
for _, d in ipairs({
    'void* CreateFileMappingA(void* f, void* attr, uint32_t protect, uint32_t hi, uint32_t lo, const char* name);',
    'void* MapViewOfFile(void* map, uint32_t access, uint32_t hi, uint32_t lo, size_t bytes);',
    'int UnmapViewOfFile(const void* base);',
    'void* CreateMutexA(void* attr, int owner, const char* name);',
    'uint32_t WaitForSingleObject(void* h, uint32_t ms);',
    'int ReleaseMutex(void* h);',
    'int CloseHandle(void* h);',
    'uint32_t GetLastError(void);',
    'typedef struct { uint32_t seq; uint32_t len; char data[504]; } goom_hm_slot;',
    'typedef struct { uint32_t magic; uint32_t seq; goom_hm_slot slots[128]; } goom_hm_shm;',
}) do pcall(ffi.cdef, d); end

local C = ffi.C;
local SHM, MTX = 'Local\\HivemindV1_Shm', 'Local\\HivemindV1_Mtx';
local SLOTS, SLOT_MAX, MAGIC = 128, 503, 0x484D5631;
local ipc = { map = nil, view = nil, shm = nil, mtx = nil, last = 0, ok = false, err = nil };

local function ipc_close()
    if (ipc.view ~= nil) then C.UnmapViewOfFile(ipc.view); end
    if (ipc.map ~= nil) then C.CloseHandle(ipc.map); end
    if (ipc.mtx ~= nil) then C.CloseHandle(ipc.mtx); end
    ipc.view, ipc.map, ipc.mtx, ipc.shm, ipc.ok = nil, nil, nil, nil, false;
end
local function ipc_open()
    local size = ffi.sizeof('goom_hm_shm');
    ipc.map = C.CreateFileMappingA(ffi.cast('void*', -1), nil, 0x04, 0, size, SHM);   -- PAGE_READWRITE
    if (ipc.map ~= nil) then ipc.view = C.MapViewOfFile(ipc.map, 0xF001F, 0, 0, size); end   -- FILE_MAP_ALL_ACCESS
    if (ipc.view ~= nil) then ipc.mtx = C.CreateMutexA(nil, 0, MTX); end
    if (ipc.mtx == nil) then
        ipc.err = tonumber(C.GetLastError());
        ipc_close();
        return false;
    end
    ipc.shm = ffi.cast('goom_hm_shm*', ipc.view);
    if (ipc.shm.magic ~= MAGIC) then ipc.shm.magic, ipc.shm.seq = MAGIC, 0; end
    ipc.last, ipc.ok, ipc.err = ipc.shm.seq, true, nil;
    return true;
end
local function lock()
    local r = C.WaitForSingleObject(ipc.mtx, 200);
    return r == 0 or r == 0x80;   -- WAIT_OBJECT_0, WAIT_ABANDONED
end
local function ipc_write(s)
    if (not ipc.ok) then return; end
    if (#s > SLOT_MAX) then s = s:sub(1, SLOT_MAX); end
    if (not lock()) then return; end
    local seq = ipc.shm.seq + 1;
    ipc.shm.seq = seq;
    local slot = ipc.shm.slots[(seq - 1) % SLOTS];
    slot.len = #s;
    ffi.copy(slot.data, s, #s);
    slot.seq = seq;
    C.ReleaseMutex(ipc.mtx);
end
local rx = { };
local function ipc_read()
    if (not ipc.ok or ipc.shm.seq == ipc.last or not lock()) then return 0; end
    local head, last, n = ipc.shm.seq, ipc.last, 0;
    if (head < last) then last = 0; end
    if (head - last > SLOTS) then last = head - SLOTS; end
    for s = last + 1, head do
        local slot = ipc.shm.slots[(s - 1) % SLOTS];
        if (slot.seq == s and slot.len > 0) then n = n + 1; rx[n] = ffi.string(slot.data, slot.len); end
    end
    ipc.last = head;
    C.ReleaseMutex(ipc.mtx);
    return n;
end

----------------------------------------------------------------------------------------------------
-- relay
----------------------------------------------------------------------------------------------------
local st = { me = nil, me_l = nil, hb = nil, roster = { }, seen = { }, last_poll = 0, last_beat = 0 };
-- packet trace and counters (Advanced; not saved)
local diag = { on = false, p017 = 0, p0b5 = 0, imodes = { }, omodes = { }, cap = 0, own = 0, tx = 0, rx = 0,
    shown = 0, dedup = 0 };

local function cstr(s)
    return (s:gsub('%z.*$', ''):gsub('^%s+', ''):gsub('%s+$', ''));
end
-- auto-translate decoded before colour codes are stripped (the other order eats a character after each phrase)
local function clean(s)
    local cm = AshitaCore:GetChatManager();
    local ok, p = pcall(cm.ParseAutoTranslate, cm, s, true);
    if (ok and type(p) == 'string' and p ~= '') then s = p; end
    s = s:gsub('[\30\31].', ''):gsub('[%z\1-\8\11\12\14-\29\127]', '');
    return (s:gsub('^%s+', ''):gsub('%s+$', ''));
end

local function add_line(kind, text)
    if (cfg.plain_output) then say(text); return; end
    local cl = require('modules/chatlog');
    AshitaCore:GetChatManager():AddChatMessage(cfg.out_mode[kind], false, cl.colour_text(cfg.colour[kind], text));
end

local ESC, UNESC = { ['\\'] = '\\\\', ['|'] = '\\p', ['\r'] = '', ['\n'] = '\\n' }, { ['\\'] = '\\', p = '|', n = '\n' };
local function esc(s) return (tostring(s or ''):gsub('[\\|\r\n]', ESC)); end
local function unesc(s) return (s:gsub('\\(.)', UNESC)); end
local function pack(kind, arg, body) return esc(kind) .. '|' .. esc(st.me) .. '|' .. esc(arg) .. '|' .. esc(body); end
local function send(kind, arg, body) if (st.me ~= nil) then ipc_write(pack(kind, arg, body)); end end

local function set_me(n)
    if (st.me ~= nil) then send('bye', '', ''); end   -- character switch
    st.me, st.me_l = n, n:lower();
    st.hb = pack('hb', '', '');
    ipc_write(st.hb);
end

-- sender|text, no kind: one linkshell can be slot 1 on one character and slot 2 on another
local function duplicate(key)
    local t = os.clock();
    for k, v in pairs(st.seen) do if (t - v > cfg.dedupe_window) then st.seen[k] = nil; end end
    if (st.seen[key] ~= nil) then return true; end
    st.seen[key] = t;
    return false;
end

local function handle(kind, from, arg, body)
    if (from == '' or from == st.me) then return; end
    if (kind == 'bye') then st.roster[from] = nil; return; end
    st.roster[from] = os.time();
    if (kind == 'tell') then
        diag.rx = diag.rx + 1;
        if (not cfg.relay_tells) then return; end
        diag.shown = diag.shown + 1;
        add_line('tell', ('[%s] %s >> %s'):fmt(from, arg, body));
    elseif (kind == 'ls1' or kind == 'ls2') then
        diag.rx = diag.rx + 1;
        if (not cfg.relay_linkshell) then return; end
        if (duplicate(arg .. '|' .. body)) then
            diag.dedup = diag.dedup + 1;
            if (diag.on) then say(('rx %s from %s dropped (duplicate)'):fmt(kind, from)); end
            return;
        end
        diag.shown = diag.shown + 1;
        add_line(kind, ('[%s][%s] %s: %s'):fmt(from, (kind == 'ls1') and 'LS1' or 'LS2', arg, body));
    end
end

local function player_name()
    local mm = AshitaCore:GetMemoryManager();
    local p = mm:GetPlayer();
    if (p == nil or p:GetLoginStatus() ~= 2) then return nil; end
    local n = mm:GetParty():GetMemberName(0);
    return (n ~= nil and n ~= '') and n or nil;
end

local function tick()
    if (cfg == nil or not ipc.ok) then return; end
    local t = os.clock();
    if (t - st.last_poll < cfg.poll_interval) then return; end
    st.last_poll = t;
    if (standalone()) then ipc.last = ipc.shm.seq; return; end   -- the addon relays; skip what it has seen
    local n = player_name();
    if (n == nil) then return; end
    if (n ~= st.me) then set_me(n); st.last_beat = t; end
    if (t - st.last_beat >= cfg.heartbeat) then st.last_beat = t; ipc_write(st.hb); end
    for i = 1, ipc_read() do
        local a, b, c, d = rx[i]:match('^([^|]*)|([^|]*)|([^|]*)|([^|]*)');
        rx[i] = nil;
        if (a ~= nil) then handle(unesc(a), unesc(b), unesc(c), unesc(d)); end
    end
end

local function packet_in(e)
    if (e.id ~= 0x0017) then return; end
    diag.p017 = diag.p017 + 1;
    if (e.injected or st.me == nil or e.size < 0x18 or standalone()) then return; end
    local mode = e.data:byte(0x04 + 1);
    diag.imodes[mode] = (diag.imodes[mode] or 0) + 1;
    local im = cfg.in_mode;
    local kind = (mode == im.tell) and 'tell' or (mode == im.ls1) and 'ls1' or (mode == im.ls2) and 'ls2' or nil;
    if (kind == nil and not diag.on) then return; end
    local sender = cstr(e.data:sub(0x08 + 1, 0x08 + 15));
    local body = clean(cstr(e.data:sub(0x17 + 1)));
    if (diag.on) then say(('IN  mode=%d from=%s | %s'):fmt(mode, sender, body:sub(1, 50))); end
    if (kind == nil or sender == '' or body == '') then return; end
    diag.cap = diag.cap + 1;
    if (kind == 'tell') then
        if (not cfg.relay_tells or sender:lower() == st.me_l) then return; end
    elseif (not cfg.relay_linkshell) then return;
    else duplicate(sender .. '|' .. body); end
    diag.tx = diag.tx + 1;
    send(kind, sender, body);
end

local function packet_out(e)
    if (e.id ~= 0x00B5) then return; end
    diag.p0b5 = diag.p0b5 + 1;
    if (e.injected or st.me == nil or e.size < 0x08 or standalone()) then return; end
    local mode = e.data:byte(0x04 + 1);
    diag.omodes[mode] = (diag.omodes[mode] or 0) + 1;
    local sm = cfg.send_mode;
    local kind = (mode == sm.ls1) and 'ls1' or (mode == sm.ls2) and 'ls2' or nil;
    local relay = kind ~= nil and cfg.relay_own and cfg.relay_linkshell;
    if (not relay and not diag.on) then return; end
    local body = clean(cstr(e.data:sub(0x06 + 1)));
    if (diag.on) then say(('OUT mode=%d | %s'):fmt(mode, body:sub(1, 50))); end
    if (not relay or body == '') then return; end
    diag.own, diag.tx = diag.own + 1, diag.tx + 1;
    duplicate(st.me .. '|' .. body);
    send(kind, st.me, body);
end

-- characters heard from (and you), sorted
function H.online()
    local l, t = { }, os.time();
    for c, seen in pairs(st.roster) do
        if (t - seen > cfg.online_timeout) then st.roster[c] = nil; else l[#l + 1] = c; end
    end
    if (st.me ~= nil) then l[#l + 1] = st.me; end
    table.sort(l);
    return l;
end

----------------------------------------------------------------------------------------------------
-- the hivemind addon's settings, the first time per character (its colours were 0x1E n: here 254 + n)
----------------------------------------------------------------------------------------------------
local function import()
    if (cfg == nil or cfg.imported) then return; end
    local folder = settings.settings_path():match('([^\\]+)\\+$');
    if (folder == nil or folder == 'defaults') then return; end
    cfg.imported = true;
    local path = ('%sconfig\\addons\\hivemind\\%s\\settings.lua'):fmt(AshitaCore:GetInstallPath(), folder);
    local fn = ashita.fs.exists(path) and loadfile(path) or nil;
    local ok, old = false, nil;
    if (fn ~= nil) then ok, old = pcall(fn); end
    if (ok and type(old) == 'table') then
        for _, k in ipairs({ 'relay_tells', 'relay_linkshell', 'relay_own', 'plain_output' }) do
            if (type(old[k]) == 'boolean') then cfg[k] = old[k]; end
        end
        for _, k in ipairs({ 'online_timeout', 'heartbeat', 'poll_interval', 'dedupe_window' }) do
            if (type(old[k]) == 'number' and old[k] > 0) then cfg[k] = old[k]; end
        end
        for _, k in ipairs({ 'in_mode', 'send_mode', 'out_mode' }) do
            for kk in pairs(cfg[k]) do
                local v = type(old[k]) == 'table' and tonumber(old[k][kk]) or nil;
                if (v ~= nil and v >= 0 and v <= 255) then cfg[k][kk] = math.floor(v); end
            end
        end
        local lost = 0;
        for kk in pairs(cfg.colour) do
            local v = type(old.out_color) == 'table' and tonumber(old.out_color[kk]) or 0;
            if (v >= 2 and v <= 254 and v ~= 4) then cfg.colour[kk] = 254 + v;
            elseif (v ~= 0) then lost = lost + 1; end
        end
        say('Settings brought over from the hivemind addon.'
            .. ((lost > 0) and (' %d colour(s) could not be: pick them on the Hivemind page.'):fmt(lost) or ''));
    end
    settings.save('hivemind');
end

----------------------------------------------------------------------------------------------------
-- /hivemind (or /hm)
----------------------------------------------------------------------------------------------------
local function onoff(v, cur)
    v = (v or ''):lower();
    if (v == 'on') then return true; elseif (v == 'off') then return false; end
    return not cur;
end
local function seen_modes(t)
    local l = { };
    for m, n in pairs(t) do l[#l + 1] = { m, n }; end
    table.sort(l, function (a, b) return a[1] < b[1]; end);
    for i, v in ipairs(l) do l[i] = ('%d (x%d)'):fmt(v[1], v[2]); end
    return (#l > 0) and table.concat(l, ', ') or 'none yet';
end
local function status()
    if (not ipc.ok) then oops(('Shared memory could not be opened (error %d): nothing is relayed.'):fmt(ipc.err or 0)); end
    local l = H.online();
    say(('Online (%d): %s'):fmt(#l, table.concat(l, ', ')));
end
local TOGGLE = { tells = 'relay_tells', linkshell = 'relay_linkshell', own = 'relay_own', plain = 'plain_output' };
local function command(e)
    local a = e.command:args();
    if (#a == 0 or (a[1]:lower() ~= '/hivemind' and a[1]:lower() ~= '/hm')) then return; end
    e.blocked = true;
    if (cfg == nil) then return; end
    local sub = a[2] and a[2]:lower() or nil;
    if (sub == nil) then if (H.on_open ~= nil) then H.on_open(); end
    elseif (TOGGLE[sub] ~= nil) then
        cfg[TOGGLE[sub]] = onoff(a[3], cfg[TOGGLE[sub]]);
        settings.save('hivemind');
        say(('%s: %s.'):fmt(sub, cfg[TOGGLE[sub]] and 'on' or 'off'));
    elseif (sub == 'status') then status();
    elseif (sub == 'diag') then
        if (a[3] ~= nil) then diag.on = onoff(a[3], diag.on); say('Packet trace ' .. (diag.on and 'on.' or 'off.'));
        else
            say(('0x017=%d 0x0B5=%d  captured=%d own=%d sent=%d received=%d shown=%d duplicates=%d'):fmt(diag.p017,
                diag.p0b5, diag.cap, diag.own, diag.tx, diag.rx, diag.shown, diag.dedup));
            say('Incoming kinds: ' .. seen_modes(diag.imodes));
            say('Outgoing kinds: ' .. seen_modes(diag.omodes));
        end
    else
        say('/hivemind (or /hm): open the Hivemind page.  tells|linkshell|own|plain [on|off].  status: who is online.');
        say('diag [on|off]: counters, or a trace of every chat line in and out.');
    end
end

----------------------------------------------------------------------------------------------------
-- on / off, settings
----------------------------------------------------------------------------------------------------
function H.start()
    if (on) then return; end
    local report = require('modules/report');
    if (not ipc_open()) then oops(('Shared memory could not be opened (error %d): nothing is relayed.'):fmt(ipc.err or 0)); end
    ashita.events.register('d3d_present', 'goomui_hm_tick', report.wrap('Hivemind', tick));
    ashita.events.register('packet_in', 'goomui_hm_in', report.wrap('Hivemind packets', packet_in));
    ashita.events.register('packet_out', 'goomui_hm_out', report.wrap('Hivemind packets', packet_out));
    ashita.events.register('command', 'goomui_hm_cmd', report.wrap('Hivemind command', command));
    on, addon_at = true, -10;
    import();
    if (standalone()) then say('The hivemind addon is loaded: /addon unload hivemind, and this takes over.'); end
end
function H.stop()
    if (not on) then return; end
    for _, ev in ipairs({ { 'd3d_present', 'goomui_hm_tick' }, { 'packet_in', 'goomui_hm_in' },
        { 'packet_out', 'goomui_hm_out' }, { 'command', 'goomui_hm_cmd' } }) do
        ashita.events.unregister(ev[1], ev[2]);
    end
    if (st.me ~= nil and ipc.ok and not standalone()) then send('bye', '', ''); end
    ipc_close();
    st.me, st.roster = nil, { };
    on = false;
end
function H.running() return on; end
function H.unload() H.stop(); end

-- the hivemind settings table (load and character switch); bar: goomui's bar table (hivemind_on)
function H.set_cfg(s)
    cfg = s;
    if (on) then import(); end
end
function H.set_bar(b)
    bar_cfg = b;
    if (b ~= nil and b.hivemind_on) then H.start(); else H.stop(); end
end

----------------------------------------------------------------------------------------------------
-- Settings > Hivemind
----------------------------------------------------------------------------------------------------
local function check(label, key, tip)
    local v = { cfg[key] == true };
    if (imgui.Checkbox(label, v)) then cfg[key] = v[1]; settings.save('hivemind'); end
    W.hover(tip);
end
local function num(label, t, k, lo, hi, def, tip)
    local n = W.number(label, t[k], lo, hi, { int = true, def = def });
    W.hover(tip);
    if (n ~= nil) then t[k] = n; settings.save('hivemind'); end
end

function H.page()
    local fs = imgui.GetFontSize();
    W.section('Hivemind', 'Shows each of your characters the tells and linkshell lines your other characters get. '
        .. 'Each character on this PC needs it on (here or the hivemind addon).');
    local v = { bar_cfg ~= nil and bar_cfg.hivemind_on == true };
    if (imgui.Checkbox('Use Hivemind##hm_on', v) and bar_cfg ~= nil) then
        bar_cfg.hivemind_on = v[1];
        H.set_bar(bar_cfg);
        settings.save('bar');
    end
    W.hover('This character. Also /hivemind (or /hm); /hm help lists its commands. The first time, the hivemind '
        .. 'addon\'s settings for this character are brought over.');
    if (not on or cfg == nil) then return; end
    if (H.addon_loaded()) then
        imgui.SameLine();
        imgui.TextColored(W.accent(), 'The hivemind addon is loaded: /addon unload hivemind');
        W.hover('While it is loaded this does nothing, so a line is never relayed twice.');
    elseif (not ipc.ok) then
        imgui.TextColored(W.accent(), ('Could not open the shared memory (error %d): nothing is relayed.'):fmt(ipc.err or 0));
    else
        local l = H.online();
        imgui.TextDisabled(('Online: %s'):fmt(table.concat(l, ', ')));
        W.hover('Characters heard from in the last ' .. cfg.online_timeout .. ' seconds, and this one.');
    end

    W.section('Relay');
    check('Tells##hm_t', 'relay_tells', 'Tells to any of your characters show on the others.');
    check('Linkshell##hm_l', 'relay_linkshell', 'Linkshell and linkshell 2 lines show on your other characters. '
        .. 'A line two of them both hear shows once.');
    if (cfg.relay_linkshell) then
        imgui.Indent(fs);
        check('Your own lines##hm_o', 'relay_own', 'What this character says in a linkshell shows on the others too.');
        imgui.Unindent(fs);
    end
    check('As goomui messages##hm_p', 'plain_output', 'Relayed lines show as goomui messages, not as tells and '
        .. 'linkshell lines (so not in their chat windows or colours).');

    if (not cfg.plain_output) then
        W.section('Colours', 'Click a colour to change it. Show: a sample line in your chat log.');
        local cp = require('modules/chatpage');
        for _, k in ipairs(KINDS) do
            W.row_label(k[2], fs * 7);
            cp.colour_button('hm_' .. k[1], cfg.colour[k[1]], fs * 9, function (n)
                cfg.colour[k[1]] = n;
                settings.save('hivemind');
                add_line(k[1], ('[%s] Sample %s line in its new colour'):fmt(st.me or 'You', k[2]:lower()));
            end);
            imgui.SameLine();
            if (imgui.SmallButton('Show##hm_show_' .. k[1])) then
                add_line(k[1], ('[%s] Sample %s line'):fmt(st.me or 'You', k[2]:lower()));
            end
        end
    end

    if (W.advanced('hm')) then
        imgui.TextDisabled('Chat log type each relayed line is added as (where it shows and its filter):');
        for _, k in ipairs(KINDS) do
            num(k[2] .. '##hm_slot_' .. k[1], cfg.out_mode, k[1], 1, 255, H.defaults.out_mode[k[1]],
                'Show (above) adds a sample line with it.');
        end
        imgui.TextDisabled('Chat kinds read from the game (atom0s XiPackets 0x0017 and 0x00B5):');
        for _, k in ipairs(KINDS) do
            num(k[2] .. ' in##hm_in_' .. k[1], cfg.in_mode, k[1], 0, 255, H.defaults.in_mode[k[1]],
                'The kind of an incoming ' .. k[2]:lower() .. ' line.');
        end
        for _, k in ipairs({ KINDS[2], KINDS[3] }) do
            num(k[2] .. ' you say##hm_out_' .. k[1], cfg.send_mode, k[1], 0, 255, H.defaults.send_mode[k[1]],
                'The kind of a ' .. k[2]:lower() .. ' line you send.');
        end
        local d = { diag.on };
        if (imgui.Checkbox('Trace chat lines##hm_diag', d)) then diag.on = d[1]; end
        W.hover('Every chat line in and out, with its kind, in your chat log until turned off. Not saved.');
        imgui.TextDisabled(('Captured %d, yours %d, sent %d, received %d, shown %d, duplicates %d'):fmt(diag.cap,
            diag.own, diag.tx, diag.rx, diag.shown, diag.dedup));
        imgui.TextDisabled('Kinds seen in: ' .. seen_modes(diag.imodes));
        imgui.TextDisabled('Kinds seen out: ' .. seen_modes(diag.omodes));
        W.advanced_end();
    end
end

return H;
