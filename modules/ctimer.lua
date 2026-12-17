--[[
* MeebUI - content timer (Odyssey, Delve, Domain Invasion, Skirmish ...): the game's own time-left count, which shows
* with its command menu. Shown in its own small movable meeb panel while a count runs (dev 12-17: it sat in the meeb
* Commands title line before). /mui timer turns it on or off (on by default).
*
* Source: server packet 0x0075 (atom0s XiPackets world/server/0x0075: Mode +0x04, Timestamp +0x08 = seconds since
* the Vana'diel epoch 1009810800, Duration +0x0C, DurationWarn +0x10, Flags +0x24, bit 0x01 = the timer fields are
* used; Mode 0 clears). Windower's packets fields.lua 0x075 names its bars "Bar 1 for mask/izzat": Odyssey sends it.
* Time left = 1009810800 + Timestamp + Duration - os.time() (the PC's clock: off by however far it is from the server's).
* Missed if MeebUI loads after the packet came (zone or reload inside the content): no count until the next one.
]]--

require('common');
local imgui    = require('imgui');
local settings = require('settings');
local bit      = require('bit');
local theme    = require('modules/theme');
local snap     = require('modules/snap');

local M = {};
local EPOCH = 1009810800;
local t_end, t_warn = nil, 60;

local function u32(s, off) local a, b, c, d = s:byte(off + 1, off + 4); return a + b * 256 + c * 65536 + d * 16777216; end

function M.packet_in(e)
    if (e.id == 0x00A) then t_end = nil; return; end           -- zoning: the content's next 0x0075 sets it again
    if (e.id ~= 0x075) then return; end
    local d = e.data;
    if (#d < 0x25) then return; end
    local mode, flags = u32(d, 0x04), d:byte(0x24 + 1);
    if (mode == 0) then t_end = nil; return; end
    if (bit.band(flags, 0x01) == 0) then return; end            -- bars only (Izzat): the timer stands as it was
    local ts, dur, warn = u32(d, 0x08), u32(d, 0x0C), u32(d, 0x10);
    if (dur == 0) then t_end = nil; return; end
    t_end, t_warn = EPOCH + ts + dur, (warn > 0) and warn or 60;
end

-- seconds left (0 at the end) and whether it is in the game's warning time; nil when no content timer runs
function M.left()
    if (t_end == nil) then return nil; end
    local s = t_end - os.time();
    if (s < -5) then t_end = nil; return nil; end
    s = math.max(0, s);
    return s, s <= t_warn;
end

function M.text()
    local s, warn = M.left();
    if (s == nil) then return nil; end
    local h, m, x = math.floor(s / 3600), math.floor(s / 60) % 60, s % 60;
    return (h > 0) and ('%d:%02d:%02d'):format(h, m, x) or ('%d:%02d'):format(m, x), warn;
end

local cfg = nil;
local placed, moved = false, false;
local p_open = { true };
local FLAGS = bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_AlwaysAutoResize,
    ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoBackground);
local PANEL_BG = theme.u32(14, 12, 6, 150);

local function place()
    if (placed) then return; end
    local x, y = cfg.ctimer_x, cfg.ctimer_y;
    if (x == nil or x < 0) then
        local io = imgui.GetIO();
        x, y = math.floor(io.DisplaySize.x * 0.5 - theme.px(60)), theme.px(90);
    end
    imgui.SetNextWindowPos({ x, y }, ImGuiCond_Always);
    placed = true;
end

-- The game's own count (window 'cnttime ', dev's /mui cmd probe 12-17: top left, 16,47 to 144,71 at 2560x1080; under
-- 'gaugewin', the Izzat gauge, while that shows) is hidden while this panel shows, shown again when it goes. The gauge
-- is left as it is: this panel doesn't show its bars yet.
local GAME = { ['cnttime '] = true };
local game_hidden = false;
local function game_vis(v)
    local okU, U = pcall(require, 'modules/ui');
    if (not okU or U.game_windows_vis == nil) then return; end
    if (v == 0 or game_hidden) then pcall(U.game_windows_vis, GAME, v); end
    game_hidden = (v == 0);
end
function M.restore() if (game_hidden) then game_vis(1); end end

function M.render()
    if (cfg == nil or cfg.ctimer_on == false) then placed = false; M.restore(); return; end
    local tt, warn = M.text();
    if (tt == nil) then M.restore(); return; end
    game_vis(0);
    place();
    snap.pre('ctimer', true);
    local flags = snap.held() and bit.bor(FLAGS, ImGuiWindowFlags_NoMove) or FLAGS;
    p_open[1] = true;
    if (imgui.Begin('##meebui_ctimer', p_open, flags)) then
        snap.post('ctimer', true);
        -- the meeb menus' look (dev 12-17: "could prob be meebified"): their plate and border, mascot and title
        local wx, wy = imgui.GetWindowPos();
        local ww, wh = imgui.GetWindowSize();
        local okL, ML = pcall(require, 'modules/menulook');
        theme.plate(imgui.GetWindowDrawList(), wx, wy, wx + ww, wy + wh, okL and ML.bg() or PANEL_BG, 'cmd');
        if (okL) then ML.title('Time left'); else imgui.Text('Time left'); end
        imgui.SameLine();
        local blink = warn and (math.floor(os.clock() * 2) % 2 == 0);
        imgui.TextColored(blink and { 1, 0.35, 0.35, 1 } or (warn and { 1, 0.6, 0.6, 1 } or { 0.92, 0.92, 0.92, 1 }), tt);
        if (imgui.IsWindowHovered()) then
            imgui.SetTooltip('Time left in this content, from the game\'s own timer.\nDrag it where you like. /mui timer to hide.');
        end
        local nx, ny = math.floor(wx + 0.5), math.floor(wy + 0.5);
        if (nx ~= cfg.ctimer_x or ny ~= cfg.ctimer_y) then cfg.ctimer_x, cfg.ctimer_y, moved = nx, ny, true; end
        if (moved and imgui.IsMouseReleased(0)) then moved = false; pcall(settings.save, 'bar'); end
    end
    imgui.End();
end

function M.set_cfg(t) cfg = t; placed = false; end

function M.command()
    if (cfg == nil) then return nil; end
    cfg.ctimer_on = (cfg.ctimer_on == false);
    pcall(settings.save, 'bar');
    return 'meeb content timer ' .. (cfg.ctimer_on and 'on.' or 'off.');
end

return M;
