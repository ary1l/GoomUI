--[[
* goomui: goom Status, a read-only page of your character (/goomui status). Its own window, opened and closed by
* command; the game's Status window is left alone (its id isn't read in game yet). Nothing is sent.
*
* Sources:
*   values ........ Ashita v4 IPlayer (plugins/sdk/Ashita.h): GetHPMax, GetMPMax, Get(Main|Sub)Job(Level),
*                   GetJobMasterLevel, GetItemLevel, GetExpCurrent / GetExpNeeded, GetLimitPoints, GetMeritPoints /
*                   GetMeritPointsMax, GetJobPoints / GetJobPointsSpent / GetCapacityPoints (by job), GetStat /
*                   GetStatModifier, GetAttack, GetDefense, GetResist, GetNation, GetRank, GetJobLevel.
*   orders ........ stats STR DEX VIT AGI INT MND CHR, resists Fire Ice Wind Earth Lightning Water Light Dark, nation
*                   0 San d'Oria / 1 Bastok / 2 Windurst: atom0s XiPackets world/server/0x0061.
*   names ......... IResourceManager:GetString('jobs.names_abbr', id), as modules/jobchange.lua.
--]]

require('common');
local imgui = require('imgui');
local bit   = require('bit');
local settings = require('settings');
local theme = require('modules/theme');
local snap  = require('modules/snap');

local M = { open = false };

local STATS = { 'STR', 'DEX', 'VIT', 'AGI', 'INT', 'MND', 'CHR' };
local RESIST = { 'Fire', 'Ice', 'Wind', 'Earth', 'Thunder', 'Water', 'Light', 'Dark' };
local NATION = { [0] = 'San d\'Oria', [1] = 'Bastok', [2] = 'Windurst' };
local GOLD = { 0.85, 0.75, 0.45, 1 };

local cfg = nil;
local moved = false;
local P_OPEN = { true };

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground,
    ImGuiWindowFlags_NoMove, ImGuiWindowFlags_NoSavedSettings);
local PANEL_BG = theme.u32(14, 12, 6, 200);

local mm = AshitaCore:GetMemoryManager();
local rm = AshitaCore:GetResourceManager();

local function abbr(id) return rm:GetString('jobs.names_abbr', id) or ('#' .. tostring(id)); end

local function call(o, f, ...)
    local ok, v = pcall(o[f], o, ...);
    return ok and v or nil;
end

local function body(pl)
    local party = mm:GetParty();
    local name = party and party:GetMemberName(0) or '';
    local mj, sj = call(pl, 'GetMainJob') or 0, call(pl, 'GetSubJob') or 0;
    local ml, sl = call(pl, 'GetMainJobLevel') or 0, call(pl, 'GetSubJobLevel') or 0;
    imgui.TextColored(GOLD, name);
    local job = ('%s%d'):format(abbr(mj), ml) .. ((sj ~= 0) and ('/%s%d'):format(abbr(sj), sl) or '');
    local master = call(pl, 'GetJobMasterLevel', mj) or 0;
    local il = call(pl, 'GetItemLevel') or 0;
    imgui.Text(job .. ((master > 0) and ('   Master %d'):format(master) or '') .. ((il > 0) and ('   iLv %d'):format(il) or ''));
    imgui.Text(('HP %d   MP %d'):format(call(pl, 'GetHPMax') or 0, call(pl, 'GetMPMax') or 0));
    if (ml < 99 or call(pl, 'GetIsLimitModeEnabled') ~= true) then
        imgui.Text(('EXP %d / %d'):format(call(pl, 'GetExpCurrent') or 0, call(pl, 'GetExpNeeded') or 0));
    end
    if (ml >= 75) then
        imgui.Text(('Merits %d / %d   Limit %d'):format(call(pl, 'GetMeritPoints') or 0, call(pl, 'GetMeritPointsMax') or 0,
            call(pl, 'GetLimitPoints') or 0));
    end
    if (ml >= 99) then
        imgui.Text(('Job points %d   spent %d   CP %d'):format(call(pl, 'GetJobPoints', mj) or 0,
            call(pl, 'GetJobPointsSpent', mj) or 0, call(pl, 'GetCapacityPoints', mj) or 0));
    end
    imgui.Separator();
    for i, s in ipairs(STATS) do
        local b, m = call(pl, 'GetStat', i - 1) or 0, call(pl, 'GetStatModifier', i - 1) or 0;
        imgui.Text(('%s %d%s'):format(s, b, (m ~= 0) and ((m > 0 and ' +' or ' ') .. m) or ''));
        if (i % 4 ~= 0 and i ~= #STATS) then imgui.SameLine(0, theme.px(14)); end
    end
    imgui.Text(('Attack %d   Defense %d'):format(call(pl, 'GetAttack') or 0, call(pl, 'GetDefense') or 0));
    for i, r in ipairs(RESIST) do
        imgui.Text(('%s %d'):format(r, call(pl, 'GetResist', i - 1) or 0));
        if (i % 4 ~= 0) then imgui.SameLine(0, theme.px(14)); end
    end
    imgui.Separator();
    local nat = call(pl, 'GetNation');
    imgui.Text(('%s   Rank %d'):format(NATION[nat] or '?', call(pl, 'GetRank') or 0));
    -- every job's level (and master level where one is set), four to a line
    local shown = 0;
    for id = 1, 22 do
        local lv = call(pl, 'GetJobLevel', id) or 0;
        if (lv > 0) then
            local m = call(pl, 'GetJobMasterLevel', id) or 0;
            if (shown % 4 ~= 0) then imgui.SameLine(0, theme.px(14)); end
            local t = ('%s %d%s'):format(abbr(id), lv, (m > 0) and ('+' .. m) or '');
            if (id == mj) then imgui.TextColored(GOLD, t); else imgui.Text(t); end
            shown = shown + 1;
        end
    end
end

local function draw()
    local d = imgui.GetIO().DisplaySize;
    local ex, ey = tonumber(cfg.stat_x), tonumber(cfg.stat_y);
    if (ex == nil or ey == nil) then ex, ey = math.floor(d.x * 0.30), math.floor(d.y * 0.20); end
    imgui.SetNextWindowPos({ ex, ey }, ImGuiCond_Always);
    snap.pre('stat', true);
    local fp = theme.font_push((tonumber(cfg.stat_fs) or 100) / 100);
    if (imgui.Begin('##goomui_stat', P_OPEN, FLAGS)) then
        snap.post('stat', snap.all);
        snap.grab('stat');
        local wx, wy = imgui.GetWindowPos();
        if (snap.dragging('stat')) then
            if (wx ~= cfg.stat_x or wy ~= cfg.stat_y) then cfg.stat_x, cfg.stat_y, moved = wx, wy, true; end
        elseif (moved) then
            moved = false;
            pcall(settings.save, 'bar');
        end
        local ww, wh = imgui.GetWindowSize();
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, PANEL_BG, 'cmd');   -- goom Commands' look
        imgui.TextColored(GOLD, 'Status');
        local pl = mm:GetPlayer();
        if (pl == nil) then imgui.TextDisabled('Not loaded yet.'); else body(pl); end
        if (imgui.SmallButton('Close##gstat_close')) then M.open = false; end
    end
    imgui.End();
    theme.font_pop(fp);
end

function M.render()
    if (cfg == nil or not M.open) then return; end
    draw();
end

function M.set_cfg(t) cfg = t; end

function M.command(arg)
    if (cfg == nil) then return nil; end
    if (arg == 'reset') then
        cfg.stat_x, cfg.stat_y = nil, nil;
        pcall(snap.detach, 'stat');
        pcall(settings.save, 'bar');
        return 'goom Status: back to its first place.';
    end
    M.open = not M.open;
    return nil;
end

return M;
