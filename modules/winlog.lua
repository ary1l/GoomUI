--[[
* MeebUI: game window log (/meebui winlog), off until turned on, for this session only. For finding which of the
* game's windows really open in play, and where, so meeb menus can be planned from what was seen (dev 12-17: meeb
* menus for almost every game window; docs/native-window-ids.md lists ids that may never open).
*
* While on, twice a second: every open game window's id (modules/ui.lua game_window_ids). The first time an id shows
* this session, a line goes to config\addons\meebui\winlog.txt: time, zone, id, its frame (+0x3A..+0x40, the game's
* own coordinates, as U.game_windows reads them), cursor and row count (+0x4C, +0x58, as U.game_windows' dump), and
* whether it holds focus. Each later opening of the same id only counts. /meebui winlog off writes the counts and
* closes the log; the file is kept, a new session adds to its end.
--]]

local chat = require('chat');
local U    = require('modules/ui');

local M = {};

local on = false;
local seen, opens, open_now = {}, {}, {};
local next_t = 0;
local f = nil;
local rd16 = ashita.memory.read_int16;

local function path() return AshitaCore:GetInstallPath() .. 'config\\addons\\meebui\\winlog.txt'; end

local function zone()
    local p = AshitaCore:GetMemoryManager():GetParty();
    local z = p and p:GetMemberZone(0) or 0;
    return z, (AshitaCore:GetResourceManager():GetString('zones.names', z) or '');
end

local function line(s) if (f ~= nil) then f:write(s, '\n'); f:flush(); end end

function M.update()
    if (not on) then return; end
    local now = os.clock();
    if (now < next_t) then return; end
    next_t = now + 0.5;
    local ids = {};
    local ok = pcall(U.game_window_ids, ids);
    if (not ok) then return; end
    local okf, focus = pcall(U.focus_id);
    for id in pairs(ids) do
        if (not open_now[id]) then
            opens[id] = (opens[id] or 0) + 1;
            if (not seen[id]) then
                seen[id] = true;
                local frame = '?';
                local okw, win = pcall(U.game_window_addr, id);
                if (okw and win ~= nil and win ~= 0) then
                    frame = ('%d,%d to %d,%d | cursor %d of %d'):format(rd16(win + 0x3A), rd16(win + 0x3C),
                        rd16(win + 0x3E), rd16(win + 0x40), rd16(win + 0x4C), rd16(win + 0x58));
                end
                local z, zn = zone();
                line(('%s | zone %d %s | %q | %s%s'):format(os.date('%H:%M:%S'), z, zn, id, frame,
                    (okf and focus == id) and ' | focus' or ''));
            end
        end
    end
    open_now = ids;
end

function M.command(arg)
    if (arg == 'off' or (arg == nil and on)) then
        if (not on) then return 'Window log is off.'; end
        on = false;
        local t = {};
        for id, n in pairs(opens) do t[#t + 1] = ('%q x%d'):format(id, n); end
        table.sort(t);
        line('-- opened this session: ' .. table.concat(t, ', '));
        if (f ~= nil) then f:close(); f = nil; end
        return ('Window log off: %d windows seen, in config\\addons\\meebui\\winlog.txt.'):format(#t);
    end
    if (on) then return 'Window log is on. /meebui winlog off to stop.'; end
    f = io.open(path(), 'a');
    if (f == nil) then return 'Window log: could not open ' .. path() .. '.'; end
    on, next_t, open_now = true, 0, {};
    line(('== %s MeebUI %s'):format(os.date('%Y-%m-%d %H:%M:%S'), tostring(addon and addon.version or '?')));
    return 'Window log on: the first time each game window opens goes to config\\addons\\meebui\\winlog.txt. '
        .. 'Play as usual, then /meebui winlog off.';
end

function M.stop() if (on) then pcall(M.command, 'off'); end end

return M;
