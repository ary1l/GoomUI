--[[
* MeebUI: meeb Conquest (off by default, /meebui conquest; shows only while the game's Region Info > Conquest is open). Who holds each conquest region, days to the tally, your
* conquest points and the nations' standing, read only. Nothing is sent: it shows what the game's own conquest packet
* last said.
*
* Sources:
*   packet ........ 0x05E GP_SERV_COMMAND_CONQUEST (atom0s XiPackets lists the id, layout "Todo"). Layout from two
*                   sources that agree: LandSandBoat src/map/packets/s2c/0x05e_conquest.h (GPL-3.0) and Windower Lua
*                   addons/libs/packets/fields.lua incoming[0x05E]. Offsets with the 4-byte header:
*                   0x04 Balance (rank 1-3 per nation: San d'Oria bits 0-1, Bastok 2-3, Windurst 4-5; LSB GetBalance),
*                   0x05 Alliance, 0x1A + 4 * region: { ranking with beastmen, ranking without, graphics, owner },
*                   0x86 / 0x87 / 0x88 this region's bar % San d'Oria / Bastok / Windurst (with beastmen),
*                   0x8C days to tally, 0x90 conquest points (int32), 0x94 beastmen bar %.
*   owner ......... 0 none, else nation + 1 (LSB 0x05e_conquest.cpp; nations data/enums/nation.yaml: 0 San d'Oria,
*                   1 Bastok, 2 Windurst, 3 Beastmen): 1 San d'Oria, 2 Bastok, 3 Windurst, 4 Beastmen.
*   regions ....... 0-18 in LSB data/enums/region.yaml order (= Windower's field order), Ronfaure .. Tavnazian Arch.
*   when sent ..... LSB: on the client's conquest request (0x05A), at the tally, and on some influence gains. When the
*                   client asks is not checked in game here.
* Untested in game.
--]]

require('common');
local imgui    = require('imgui');
local settings = require('settings');
local bit      = require('bit');
local theme    = require('modules/theme');
local snap     = require('modules/snap');
local okU, U   = pcall(require, 'modules/ui');

-- Shown only while the game's own Conquest view is open (Menu > Region Info > Conquest; aryl 12-17: it stayed up
-- over Status > Job Points). Its windows, from the client's window table (docs/native-window-ids.md, XIUI+):
-- 'conquer1' Conquest Map, 'conq6sta' Conquest Status, 'conq3pts' Conquest Points. Any of them open counts, hidden
-- by MeebUI too (any_vis), so hiding the game's boxes later keeps this one up. Which of the three the game opens
-- first is not checked in game.
local CONQ_WINS = { conquer1 = true, conq6sta = true, conq3pts = true };
local conq_out = {};
local function game_conquest_open()
    if (not okU or U.game_windows == nil) then return false; end
    local ok, n = pcall(U.game_windows, CONQ_WINS, conq_out, false, true);
    return ok and (n or 0) > 0;
end

local M = {};

local REGIONS = { 'Ronfaure', 'Zulkheim', 'Norvallen', 'Gustaberg', 'Derfland', 'Sarutabaruta', 'Kolshushu',
    'Aragoneu', 'Fauregandi', 'Valdeaunia', 'Qufim Island', 'Li\'Telor', 'Kuzotz', 'Vollbow', 'Elshimo Lowlands',
    'Elshimo Uplands', 'Tu\'Lia', 'Movalpolos', 'Tavnazian Arch.' };
local NATIONS = { 'San d\'Oria', 'Bastok', 'Windurst', 'Beastmen' };
local SHORT = { 'S', 'B', 'W', 'Bm' };   -- "Here" line (dev's screenshot 12-17: Bastok and Beastmen both read B)

local cfg = nil;
local data = nil;     -- the last 0x05E: { owner = { [1..19] }, bars = { s, b, w, bm }, days, cp, rank = { s, b, w } }
local placed, moved = false, false;
local p_open = { true };

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground);
local PANEL_BG = theme.u32(14, 12, 6, 150);
local WHITE    = theme.u32(255, 255, 255);
local DIM      = theme.u32(170, 170, 180);
local GOLD     = theme.u32(240, 210, 120);
-- the nations' colours as meeb Status (dev 12-15: red San d'Oria, blue Bastok, green Windurst)
local COL = { theme.u32(235, 90, 90), theme.u32(100, 150, 245), theme.u32(110, 205, 110), theme.u32(190, 150, 100) };

local function u16(d, o) return d:byte(o + 1) + d:byte(o + 2) * 256; end
local function u32(d, o) return u16(d, o) + u16(d, o + 2) * 65536; end

function M.packet_in(e)
    if (e.id ~= 0x05E) then return; end
    local d = e.data;
    if (d == nil or #d < 0x98) then return; end
    local t = { owner = {}, rank = {} };
    for i = 1, #REGIONS do t.owner[i] = d:byte(0x1A + 4 * (i - 1) + 3 + 1); end
    t.bars = { d:byte(0x86 + 1), d:byte(0x87 + 1), d:byte(0x88 + 1), d:byte(0x94 + 1) };
    t.days = d:byte(0x8C + 1);
    t.cp = u32(d, 0x90);
    local bal = d:byte(0x04 + 1);
    for n = 1, 3 do t.rank[n] = bit.band(bit.rshift(bal, 2 * (n - 1)), 3); end
    data = t;
end

local function place()
    if (placed) then return; end
    local x, y = cfg.conq_x, cfg.conq_y;
    if (x == nil or x < 0) then
        local io = imgui.GetIO();
        x, y = math.floor(io.DisplaySize.x - theme.px(260)), theme.px(140);
    end
    imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always);
    placed = true;
end

-- { text, colour } pieces per line
local function lines()
    local out = {};
    if (data == nil) then
        out[1] = { { 'Conquest', GOLD } };
        out[2] = { { 'Not read yet: open the game\'s Region Info > Conquest once.', DIM } };
        return out;
    end
    local head = { { 'Conquest', GOLD }, { ('  tally in %d day%s'):format(data.days, data.days == 1 and '' or 's'), DIM } };
    out[#out + 1] = head;
    local order = {};
    for n = 1, 3 do if (data.rank[n] >= 1 and data.rank[n] <= 3) then order[#order + 1] = n; end end
    table.sort(order, function (a, b) return data.rank[a] < data.rank[b]; end);
    if (#order > 0) then
        local l = { { 'Standing ', DIM } };
        for i, n in ipairs(order) do
            l[#l + 1] = { ('%d %s'):format(data.rank[n], NATIONS[n]), COL[n] };
            if (i < #order) then l[#l + 1] = { ', ', DIM }; end
        end
        out[#out + 1] = l;
    end
    local b = data.bars;
    if ((b[1] or 0) + (b[2] or 0) + (b[3] or 0) + (b[4] or 0) > 0) then
        local l = { { 'Here ', DIM } };
        for n = 1, 4 do
            l[#l + 1] = { ('%s %d%%'):format(SHORT[n], b[n] or 0), COL[n] };
            if (n < 4) then l[#l + 1] = { '  ', DIM }; end
        end
        out[#out + 1] = l;
    end
    for i, nm in ipairs(REGIONS) do
        local o = data.owner[i] or 0;
        out[#out + 1] = { { nm, WHITE }, { '\t', DIM }, { NATIONS[o] or 'none', COL[o] or DIM } };
    end
    out[#out + 1] = { { ('Conquest points %d'):format(data.cp), DIM } };
    return out;
end

-- The game's Conquest Status ('Regional Control / Next tally / Regional Influence', top right) and Conquest Points
-- boxes say what this panel says: hidden while it shows with data (kept open, only invisible, so the check above
-- still sees them), shown again when it goes. (dev's screenshot 12-17) The map ('conquer1') too (dev 12-17 22:54:
-- "region info is fine to block it showing its map and just show the meebmenu"); whether the map heeds the
-- visibility bytes is not checked in game yet.
local DUP = { conq6sta = true, conq3pts = true, conquer1 = true };
local dup_hidden = false;
local function dup_vis(v)
    if (not okU or U.game_windows_vis == nil) then return; end
    if (v == 0 or dup_hidden) then pcall(U.game_windows_vis, DUP, v); end
    dup_hidden = (v == 0);
end

function M.render()
    if (cfg == nil or cfg.conq_on ~= true) then placed = false; if (dup_hidden) then dup_vis(1); end return; end
    local pl = AshitaCore:GetMemoryManager():GetPlayer();
    if (pl == nil or pl:GetLoginStatus() ~= 2) then placed = false; return; end
    if (not game_conquest_open()) then dup_hidden = false; return; end
    if (data ~= nil) then dup_vis(0); elseif (dup_hidden) then dup_vis(1); end
    local ls = lines();
    place();
    snap.pre('conq', true);
    local flags = snap.held() and bit.bor(FLAGS, ImGuiWindowFlags_NoMove) or FLAGS;
    p_open[1] = true;
    if (imgui.Begin('##meebui_conq', p_open, flags)) then
        snap.post('conq', true);
        local wx, wy = imgui.GetWindowPos();
        local pad, gap = theme.px(6), theme.px(12);
        local lh = imgui.GetTextLineHeight();
        -- a tab ('\t') puts what follows in a second column
        local c1, w = 0, 0;
        for _, l in ipairs(ls) do
            if (#l == 3 and l[2][1] == '\t') then c1 = math.max(c1, (imgui.CalcTextSize(l[1][1]))); end
        end
        for _, l in ipairs(ls) do
            local lw = 0;
            for _, p in ipairs(l) do
                if (p[1] == '\t') then lw = c1 + gap; else lw = lw + (imgui.CalcTextSize(p[1])); end
            end
            w = math.max(w, lw);
        end
        imgui.Dummy({ w + pad * 2, #ls * lh + pad * 2 });
        local dl = imgui.GetWindowDrawList();
        local ww, wh = imgui.GetWindowSize();
        theme.plate(dl, wx, wy, wx + ww, wy + wh, PANEL_BG, 'conq');
        local y = wy + pad;
        for _, l in ipairs(ls) do
            local x = wx + pad;
            for _, p in ipairs(l) do
                if (p[1] == '\t') then
                    x = wx + pad + c1 + gap;
                else
                    theme.text_outlined(dl, x, y, p[2], p[1]);
                    x = x + (imgui.CalcTextSize(p[1]));
                end
            end
            y = y + lh;
        end
        -- the help on the title line only, so it never covers the rows (dev 12-17)
        local mp = imgui.GetIO().MousePos;
        if (imgui.IsWindowHovered() and mp ~= nil and mp.y ~= nil and mp.y < wy + pad + lh) then
            imgui.SetTooltip('Who holds each region, from the game\'s last conquest update.\nStanding: 1 is first.'
                .. ' Here: the bars of the region you are in.\nThe game\'s Conquest Status and Points boxes hide while this shows.\n/mui conquest to close.');
        end
        local nx, ny = math.floor(wx + 0.5), math.floor(wy + 0.5);
        if (nx ~= cfg.conq_x or ny ~= cfg.conq_y) then cfg.conq_x, cfg.conq_y, moved = nx, ny, true; end
        if (moved and imgui.IsMouseReleased(0)) then moved = false; pcall(settings.save, 'bar'); end
    end
    imgui.End();
end

function M.restore() if (dup_hidden) then dup_vis(1); end end

function M.set_cfg(t) cfg = t; placed = false; end

function M.command(arg)
    if (cfg == nil) then return nil; end
    cfg.conq_on = (cfg.conq_on ~= true);
    pcall(settings.save, 'bar');
    return 'meeb Conquest ' .. (cfg.conq_on and 'on.' or 'off.');
end

return M;
