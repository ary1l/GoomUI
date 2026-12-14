--[[
* goomui: goom Key items list, in place of the game's key item window (Home > Game UI, /goomui ki).
*
* While the game's key item window is open (opened from the game's main menu as always), it is hidden and this list
* is drawn where it was: every key item you have, by name, with a Find box; a click shows its description. It only
* reads: nothing is sent. Escape closes the game's window, and this list with it. /goomui ki open shows it without
* the game's window (again: close it).
*
* Sources:
*   window id ..... 'evitem  ' from onimitch/ffxi-ashita-minimapcontrol defines.lua (key_items = 'evitem'), not read
*                   in game yet: /goomui cmd probe with the game's key item window open shows its id.
*   owned ......... Ashita IPlayer:HasKeyItem(id) (Ashita v4 SDK); ids 0 - 3583: the server fills the client's key
*                   items in tables 0 - 6 of 512 bits (atom0s XiPackets 0x0055 GP_SERV_COMMAND_SCENARIOITEM,
*                   GetItemFlag[16] x 32 bits, TableIndex 0 - 6).
*   names ......... IResourceManager:GetString('keyitems.names' / 'keyitems.descriptions', id) (Ashita's own
*                   itemwatch addon listmanager.lua; tables in config/ashita/ashita.datmap.ini).
*   hiding ........ modules/ui.lua game_windows_vis / game_windows_cursor, as goom Commands.
--]]

require('common');
local imgui = require('imgui');
local bit   = require('bit');
local settings = require('settings');
local theme = require('modules/theme');
local U     = require('modules/ui');
local snap  = require('modules/snap');

local M = { free = false };

local WANT = { ['evitem  '] = true };
local MAX_ID = 3583;
local out, names = {}, {};
local cfg = nil;
local was_open = false;
local moved = false;
local filter = { '' };
local pick = nil;            -- the key item clicked: its description shows
local have = { t = -10, list = {}, key = nil, shown = {} };
local P_OPEN = { true };

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground,
    ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoSavedSettings);
local PANEL_BG = theme.u32(14, 12, 6, 200);
local BORDER = ((ashita.interface_version or 0) >= 4.3) and ImGuiChildFlags_Borders or true;

local mm = AshitaCore:GetMemoryManager();
local rm = AshitaCore:GetResourceManager();

local function kname(id)
    local n = names[id];
    if (n == nil) then
        local s = rm:GetString('keyitems.names', id);
        n = (s ~= nil and s ~= '' and s ~= '.') and s or false;
        names[id] = n;
    end
    return n or nil;
end

-- the key items you have, by name (read again each second while shown: one arrives, one is used up)
local function owned()
    local now = os.clock();
    if (now - have.t < 1) then return have.list; end
    have.t = now;
    local pl = mm:GetPlayer();
    local list = have.list;
    for i = #list, 1, -1 do list[i] = nil; end
    if (pl == nil) then return list; end
    for id = 0, MAX_ID do
        if (pl:HasKeyItem(id)) then
            local n = kname(id);
            if (n ~= nil) then list[#list + 1] = { id = id, name = n, low = n:lower() }; end
        end
    end
    table.sort(list, function (a, b) return a.low < b.low; end);
    have.key = nil;
    return list;
end

local function shown()
    local list = owned();
    local q = filter[1]:lower();
    if (have.key == q) then return have.shown; end
    have.key = q;
    local s = have.shown;
    for i = #s, 1, -1 do s[i] = nil; end
    for _, e in ipairs(list) do
        if (q == '' or e.low:find(q, 1, true) ~= nil) then s[#s + 1] = e; end
    end
    return s;
end

local function draw(native)
    local d = imgui.GetIO().DisplaySize;
    local ex, ey = tonumber(cfg.ki_x), tonumber(cfg.ki_y);
    if (ex == nil or ey == nil) then
        if (native) then ex, ey = math.floor(out[2] * d.x), math.floor(out[3] * d.y);
        else ex, ey = math.floor(d.x * 0.30), math.floor(d.y * 0.25); end
    end
    local w = theme.px(300);
    imgui.SetNextWindowPos({ ex, ey }, ImGuiCond_Always);
    snap.pre('ki', true);
    local fp = theme.font_push((tonumber(cfg.ki_fs) or 100) / 100);
    if (imgui.Begin('##goomui_ki', P_OPEN, FLAGS)) then
        snap.post('ki', snap.all);
        snap.grab('ki');
        local wx, wy = imgui.GetWindowPos();
        if (snap.dragging('ki')) then
            if (wx ~= cfg.ki_x or wy ~= cfg.ki_y) then cfg.ki_x, cfg.ki_y, moved = wx, wy, true; end
        elseif (moved) then
            moved = false;
            pcall(settings.save, 'bar');
        end
        local ww, wh = imgui.GetWindowSize();
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, PANEL_BG, 'cmd');   -- goom Commands' look
        local list = shown();
        imgui.TextColored({ 0.85, 0.75, 0.45, 1 }, ('Key Items  (%d)'):format(#have.list));
        imgui.SetNextItemWidth(w);
        imgui.InputTextWithHint('##gki_find', 'Find...', filter, 64);
        imgui.BeginChild('##gki_list', { w, theme.px(260) }, BORDER);
        if (#list == 0) then imgui.TextDisabled('Nothing here.'); end
        for n, e in ipairs(list) do
            if (imgui.Selectable(e.name .. '##gki_' .. n, pick == e.id) and not snap.all) then
                pick = (pick == e.id) and nil or e.id;
            end
        end
        imgui.EndChild();
        if (pick ~= nil) then
            local s = rm:GetString('keyitems.descriptions', pick);
            imgui.PushTextWrapPos(imgui.GetCursorPosX() + w);
            imgui.Text((s ~= nil and s ~= '') and s or '(no description)');
            imgui.PopTextWrapPos();
        end
        if (not native) then
            if (imgui.SmallButton('Close##gki_close')) then M.free = false; end
        end
    end
    imgui.End();
    theme.font_pop(fp);
end

function M.render()
    if (cfg == nil) then return; end
    if (cfg.ki_replace ~= true) then
        if (was_open) then M.restore(); end
        if (M.free) then draw(false); end
        return;
    end
    local ok, n = pcall(U.game_windows, WANT, out, false, true);   -- true: still open while we hide it
    if (not ok or n == 0) then
        if (was_open) then M.restore(); end
        if (M.free) then draw(false); end
        return;
    end
    was_open = true;
    pcall(U.game_windows_vis, WANT, 0);
    pcall(U.game_windows_cursor, WANT, 0);
    M.free = false;
    draw(true);
end

-- Unload, switched off or the window closed: give the game its window back.
function M.restore()
    if (was_open) then pcall(U.game_windows_vis, WANT, 1); pcall(U.game_windows_cursor, WANT, 1); was_open = false; end
end

function M.set_cfg(t) cfg = t; end

function M.command(arg)
    if (cfg == nil) then return nil; end
    if (arg == 'open') then
        M.free = not M.free;
        have.t = -10;
        return nil;
    end
    if (arg == 'reset') then
        cfg.ki_x, cfg.ki_y = nil, nil;
        pcall(snap.detach, 'ki');
        pcall(settings.save, 'bar');
        return 'goom Key items: back where the game\'s key item window opens.';
    end
    cfg.ki_replace = (cfg.ki_replace ~= true);
    pcall(settings.save, 'bar');
    return 'goom Key items ' .. (cfg.ki_replace and 'on: it takes the place of the game\'s key item window.' or 'off.');
end

return M;
