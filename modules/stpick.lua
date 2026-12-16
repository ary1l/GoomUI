--[[
* MeebUI: meeb Switch Target pick (off by default, /meebui stpick). While the game's own Switch Target arrow is up
* after meeb Commands' Switch Target row, a small panel shows the enemy the arrow is on: name, HP % and distance
* (dev 12-16: just the selected enemy, not a list). Read only: the game's arrow, keys and packet do the switching.
*
* Sources:
*   arrow ......... Ashita v4 ITarget (plugins/sdk/Ashita.h): GetIsSubTargetActive, GetTargetIndex(0 / 1).
*                   Ashita addons/libs/ffxi/targets.lua get_st / get_t: while sub-targeting, slot 0 is the arrow's
*                   pick (<st>) and slot 1 the held target (<t>).
*   enemies ....... the arrow cycles enemies only in this mode (dev 12-16). Spawn flag 0x10 = monster (ring.lua).
*   distance ...... IEntity GetDistance is squared (einherjar.lua, Ashita's own use); shown as its square root.
* The panel closes when the arrow closes, you disengage, or the picked mob dies; the game handles the rest.
* Untested in game.
--]]

require('common');
local imgui    = require('imgui');
local settings = require('settings');
local bit      = require('bit');
local theme    = require('modules/theme');

local M = {};

local cfg = nil;
local armed_at, opened = nil, false;
local ARM_WAIT = 1.5;     -- seconds the game's arrow may take to open after the row is picked

local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground,
    ImGuiWindowFlags_NoInputs);
local PANEL_BG = theme.u32(14, 12, 6, 170);
local WHITE    = theme.u32(255, 255, 255);
local DIM      = theme.u32(170, 170, 180);
local GOLD     = theme.u32(240, 210, 120);
local RED      = theme.u32(235, 90, 90);

local function mm() return AshitaCore:GetMemoryManager(); end

local function engaged()
    local ok, st = pcall(function ()
        local idx = mm():GetParty():GetMemberTargetIndex(0);
        return mm():GetEntity():GetStatus(idx);
    end);
    return ok and st == 1;
end

-- the enemy the arrow is on, or nil
local function picked()
    local ok, r = pcall(function ()
        local tg = mm():GetTarget();
        if (tg:GetIsSubTargetActive() == 0) then return nil; end
        local idx = tg:GetTargetIndex(0);
        if ((idx or 0) == 0 or idx >= 0x400) then return nil; end
        local ent = mm():GetEntity();
        if (bit.band(ent:GetSpawnFlags(idx) or 0, 0x10) == 0) then return nil; end
        local hp = ent:GetHPPercent(idx) or 0;
        if (hp == 0) then return nil; end
        return { name = ent:GetName(idx) or '?', hp = hp, dist = math.sqrt(ent:GetDistance(idx) or 0),
            held = (tg:GetTargetIndex(1) == idx) };
    end);
    if (ok) then return r; end
    return nil;
end

-- meeb Commands' Switch Target row was picked: show the panel once the game's arrow is up
function M.arm()
    if (cfg == nil or cfg.stpick_on ~= true) then return; end
    armed_at, opened = os.clock(), false;
end

local function arrow_up()
    local ok, a = pcall(function () return mm():GetTarget():GetIsSubTargetActive(); end);
    return ok and a ~= 0;
end

function M.render()
    if (armed_at == nil) then return; end
    if (cfg == nil or cfg.stpick_on ~= true or not engaged()) then armed_at = nil; return; end
    if (not arrow_up()) then
        if (opened) then armed_at = nil; return; end                     -- the arrow closed: done
        if (os.clock() - armed_at > ARM_WAIT) then                       -- it never opened: say so once
            print('meeb Switch Target: the game\'s target arrow did not open; use the game\'s menu and tell the dev.');
            armed_at = nil;
        end
        return;
    end
    opened = true;
    local p = picked();
    if (p == nil) then return; end
    local io = imgui.GetIO();
    local x = (cfg.stpick_x ~= nil and cfg.stpick_x >= 0) and cfg.stpick_x or math.floor(io.DisplaySize.x / 2 - theme.px(110));
    local y = (cfg.stpick_y ~= nil and cfg.stpick_y >= 0) and cfg.stpick_y or math.floor(io.DisplaySize.y * 0.22);
    imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always);
    if (imgui.Begin('##meebui_stpick', { true }, FLAGS)) then
        local pad = theme.px(6);
        local lh = imgui.GetTextLineHeight();
        local l1 = 'Switch to ' .. p.name;
        local l2 = ('HP %d%%   %.1f yalms'):format(p.hp, p.dist);
        if (p.held) then l2 = l2 .. '   (fighting now)'; end
        local w = math.max((imgui.CalcTextSize(l1)), (imgui.CalcTextSize(l2)));
        imgui.Dummy({ w + pad * 2, lh * 2 + pad * 2 });
        local wx, wy = imgui.GetWindowPos();
        local ww, wh = imgui.GetWindowSize();
        local dl = imgui.GetWindowDrawList();
        theme.plate(dl, wx, wy, wx + ww, wy + wh, PANEL_BG, 'stpick');
        theme.text_outlined(dl, wx + pad, wy + pad, GOLD, l1);
        theme.text_outlined(dl, wx + pad, wy + pad + lh, (p.hp <= 25) and RED or (p.held and DIM or WHITE), l2);
    end
    imgui.End();
end

function M.set_cfg(t) cfg = t; end

function M.command()
    if (cfg == nil) then return nil; end
    cfg.stpick_on = (cfg.stpick_on ~= true);
    pcall(settings.save, 'bar');
    return ('meeb Switch Target pick %s.'):format(cfg.stpick_on and 'on' or 'off');
end

return M;
