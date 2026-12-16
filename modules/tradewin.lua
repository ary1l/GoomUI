--[[
* MeebUI: meeb Trade frame (alpha builds only, on by default, /meebui tradeframe). A meeb frame and title round the
* game's own trade windows while they are open; keys, clicks and every trade step stay the game's (draw only: no packet,
* nothing written to the game).
*
* Sources:
*   windows ...... 'handover' (Item Handover: trade to an NPC) and 'trade   ' (Trade: with a player), labels from
*                  Team-XIUI/XIUIplus native_menu_windows.hpp (GPL-3.0, docs/native-window-ids.md). Both have 8 item
*                  slots, two larger cells and a gil box (ROM/119/51.DAT menu layout, docs/native-window-ids.md).
*   gil box ...... 'money   ' (Gil), open beside the trade window (dev's 12-16 probe: handover 16,48 to 198,142,
*                  money 16,240 to 128,296 at 2560x1080).
*   position ..... U.game_windows: each window's frame as fractions of the screen.
*   partner ...... the current target's name (the game trades with the target).
* Untested in game.
--]]

local imgui = require('imgui');
local settings = require('settings');
local theme = require('modules/theme');
local U     = require('modules/ui');
local DL    = theme.DL;

local M = {};
local cfg = nil;
function M.set_cfg(t) cfg = t; end

local WANT = { ['handover'] = true, ['trade   '] = true, ['money   '] = true };
local out = {};
local V1, V2, V3, V4 = { 0, 0 }, { 0, 0 }, { 0, 0 }, { 0, 0 };
local UV0, UV1 = { 0, 0 }, { 1, 1 };
local TITLE = { ['handover'] = 'Trade', ['trade   '] = 'Trade' };

local function on() return cfg ~= nil and cfg.trade_frame ~= false; end

local function partner()
    local ok, nm = pcall(function ()
        local mm = AshitaCore:GetMemoryManager();
        local tg = mm:GetTarget();
        local idx = tg:GetTargetIndex(tg:GetIsSubTargetActive());
        if ((idx or 0) == 0) then return nil; end
        return mm:GetEntity():GetName(idx);
    end);
    return (ok and nm ~= nil and nm ~= '') and nm or nil;
end

local function frame(dl, l, t, r, b, col, w)
    local p = theme.px(3);
    V1[1], V1[2], V2[1], V2[2] = l - p, t - p, r + p, b + p;
    DL.AddRect(dl, V1, V2, col, theme.px(5), 0, w);
end

function M.render()
    if (not on()) then return; end
    local ok, n = pcall(U.game_windows, WANT, out);
    if (not ok or n == 0) then return; end
    local main, gil = nil, nil;
    for i = 0, n - 1 do
        local id = out[i * 5 + 1];
        if (TITLE[id]) then main = i * 5; elseif (id == 'money   ') then gil = i * 5; end
    end
    if (main == nil) then return; end
    local d = imgui.GetIO().DisplaySize;
    local dl = imgui.GetBackgroundDrawList();
    local acc = theme.u32(theme.P.tp_rdy[1], theme.P.tp_rdy[2], theme.P.tp_rdy[3], 220);
    local l, t = math.floor(out[main + 2] * d.x), math.floor(out[main + 3] * d.y);
    local r, b = math.ceil(out[main + 4] * d.x), math.ceil(out[main + 5] * d.y);
    frame(dl, l, t, r, b, acc, theme.px(2));
    if (gil ~= nil) then
        frame(dl, math.floor(out[gil + 2] * d.x), math.floor(out[gil + 3] * d.y),
            math.ceil(out[gil + 4] * d.x), math.ceil(out[gil + 5] * d.y),
            theme.u32(theme.P.tp_rdy[1], theme.P.tp_rdy[2], theme.P.tp_rdy[3], 140), theme.px(1));
    end
    -- title tab on the frame's top edge: mascot, "Trade", the partner's name
    local text = TITLE[out[main + 1]];
    local who = partner();
    if (who ~= nil) then text = text .. '  ' .. who; end
    local fs = imgui.GetFontSize();
    local tw = imgui.CalcTextSize(text);
    local ih, iw, id = 0, 0, nil;
    local G = package.loaded['modules/gui'];
    if (cfg.menu_mascot ~= false and G ~= nil and G.mascot_tex ~= nil) then
        local okm, a, pw, ph = pcall(G.mascot_tex);
        if (okm and a ~= nil and ph ~= nil and ph > 0) then
            id, ih = a, math.floor(fs * 1.2 + 0.5);
            iw = math.floor(ih * pw / ph + 0.5);
        end
    end
    local pad = theme.px(5);
    local h = math.max(fs, ih) + theme.px(4);
    local w = pad * 2 + tw + ((id ~= nil) and (iw + theme.px(4)) or 0);
    local x0 = l;
    local y0 = t - theme.px(3) - h;
    if (y0 < 0) then y0 = b + theme.px(4); end
    V3[1], V3[2], V4[1], V4[2] = x0, y0, x0 + w, y0 + h;
    local okb, ML = pcall(require, 'modules/menulook');
    DL.AddRectFilled(dl, V3, V4, (okb and ML.bg) and ML.bg() or theme.u32(14, 12, 6, 160), theme.px(4));
    DL.AddRect(dl, V3, V4, acc, theme.px(4), 0, 1);
    local x = x0 + pad;
    if (id ~= nil) then
        V1[1], V1[2] = x, y0 + math.floor((h - ih) / 2);
        V2[1], V2[2] = x + iw, V1[2] + ih;
        DL.AddImage(dl, id, V1, V2, UV0, UV1, 0xFFFFFFFF);
        x = x + iw + theme.px(4);
    end
    V1[1], V1[2] = x, y0 + math.floor((h - fs) / 2);
    DL.AddText(dl, V1, acc, text);
end

function M.command()
    if (cfg == nil) then return nil; end
    cfg.trade_frame = not on();
    pcall(settings.save, 'bar');
    return 'meeb Trade frame ' .. (cfg.trade_frame and 'on.' or 'off.');
end

return M;
