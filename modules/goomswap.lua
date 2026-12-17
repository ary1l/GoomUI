--[[
* MeebUI: a character's MeebSwap modes, when MeebSwap runs there. Nothing here is needed: without MeebSwap (no file,
* or a stale one) read() returns nil and MeebUI works as it does alone.
*
* MeebSwap's HUD file, config/addons/luashitacast/meebswap/hud/<Name>.txt (older MeebSwap: luashitacast/hud/) (gchud.lua write_state), is rewritten by every box
* running it when a mode changes and at least every 3 s. Tab-separated: name, job, toggles, cycles, os.time() stamp;
* 'Key=value' pairs, comma-separated; a value starting with '~' is still at its load default. Older than 15 s
* (MeebSwap's own STALE) counts as gone.
--]]

local M = {};
local imgui = require('imgui');
local bit = require('bit');
local theme = require('modules/theme');

local STALE = 15;
local cache = {}; -- name -> { at = next read (os.clock), v = last result or false }

local function pairs_of(s, val, dflt)
    for k, v in s:gmatch('([^,=]+)=([^,]*)') do
        local d = (v:sub(1, 1) == '~');
        val[k], dflt[k] = d and v:sub(2) or v, d;
    end
end

-- { tog = { key -> value }, togd = { key -> at load default }, cyc = ..., cycd = ... } or nil.
-- Read from disk at most once a second per name.
function M.read(name)
    if (name == nil or name == '') then return nil; end
    local now = os.clock();
    local c = cache[name];
    if (c ~= nil and now < c.at) then return c.v or nil; end
    c = c or {};
    cache[name] = c;
    c.at, c.v = now + 1, false;
    local lac = AshitaCore:GetInstallPath() .. 'config\\addons\\luashitacast\\';
    local f = io.open(('%smeebswap\\hud\\%s.txt'):format(lac, name), 'r') or io.open(('%shud\\%s.txt'):format(lac, name), 'r');
    if (f == nil) then return nil; end
    local line = f:read('*l') or '';
    f:close();
    local who, _, tog, cyc, stamp = line:match('^([^\t]*)\t([^\t]*)\t([^\t]*)\t([^\t]*)\t(%d+)');
    if (who == nil or who:lower() ~= name:lower() or os.time() - tonumber(stamp) > STALE) then return nil; end
    local v = { tog = {}, togd = {}, cyc = {}, cycd = {} };
    pairs_of(tog, v.tog, v.togd);
    pairs_of(cyc, v.cyc, v.cycd);
    c.v = v;
    return v;
end

--[[
* MeebSwap's gear grid (/meeb grid) in Move windows. MeebSwap writes the grid window's rect to meebswap\hud\<Name>.grid
* (gcgear.lua gl.rect): "x\ty\tw\th\tstamp\tmoved" (os.time(); moved: when it was last moved in MeebSwap itself) while
* it is drawn, on a move and every second; older than 3 s: not drawn. Its rect is a snap target here ('gsgrid'). In
* Move windows an outline over it is dragged like MeebUI's own windows (snaps, attaches); the place it is let go, or the
* place an attached edge puts it, goes to meebswap\hud\<Name>.gridpos ("x\ty\tstamp"), which MeebSwap reads every
* 0.25 s and moves the grid to. Moved in MeebSwap itself (a drag, /meeb grid pos or reset): detached.
--]]
local G = { at = 0, ok = false, moved = nil, sx = nil, sy = nil, till = 0, px = nil, py = nil, shown = false,
    V = { 0, 0 }, S = { 0, 0 }, open = { true }, flags = nil };

function G.path(name, ext)
    return ('%sconfig\\addons\\luashitacast\\meebswap\\hud\\%s%s'):format(AshitaCore:GetInstallPath(), name, ext);
end

function G.read(snap)
    local party = AshitaCore:GetMemoryManager():GetParty();
    local name = party and party:GetMemberName(0);
    G.ok = false;
    if (type(name) ~= 'string' or name == '') then return; end
    G.name = name;
    local f = io.open(G.path(name, '.grid'), 'r');
    if (f == nil) then return; end
    local line = f:read('*l') or '';
    f:close();
    local x, y, w, h, stamp, moved = line:match('^(%-?%d+)\t(%-?%d+)\t(%d+)\t(%d+)\t(%d+)\t(%d+)');
    if (x == nil or os.time() - tonumber(stamp) > 3) then return; end
    moved = tonumber(moved);
    if (G.moved ~= nil and moved > G.moved) then snap.detach('gsgrid'); G.sx, G.sy = nil, nil; end
    G.moved = moved;
    G.x, G.y, G.w, G.h, G.ok = tonumber(x), tonumber(y), tonumber(w), tonumber(h), true;
end

-- ask MeebSwap to put the grid at x, y (once per place; shown there here until it has moved, 2 s at most)
-- The same spot is sent again only if the grid has reported another place since (aryl 12-17: a window attached above
-- the grid bounced every ~2 s: when MeebSwap put the grid a few px off the sent spot (kept on screen, rounding), the
-- spot was resent each time the 2 s hold ran out, and the grid's noted place flipped between the two).
function G.send(x, y)
    if (x == G.sx and y == G.sy and (os.clock() < G.till or (G.x ~= nil and G.x == G.fx and G.y == G.fy))) then return; end
    local f = io.open(G.path(G.name, '.gridpos'), 'w');
    if (f == nil) then return; end
    f:write(('%d\t%d\t%d'):format(x, y, os.time()));
    f:close();
    G.sx, G.sy, G.till, G.fx, G.fy = x, y, os.clock() + 2, G.x, G.y;
end

-- every frame (meebui.lua, with the Move windows bar): snap is modules/snap
function M.grid(snap)
    if (not snap.all and not snap.wanted()) then G.shown = false; return; end
    local now = os.clock();
    if (now >= G.at) then G.at = now + 0.25; G.read(snap); end
    if (not G.ok) then G.shown = false; return; end
    local x, y, w, h = G.x, G.y, G.w, G.h;
    if (G.sx ~= nil and now < G.till and (x ~= G.sx or y ~= G.sy)) then x, y = G.sx, G.sy; end
    if (not snap.all) then
        G.shown = false;
        snap.note('gsgrid', nil, x, y, w, h);
        local ax, ay = snap.attached_at('gsgrid');
        if (ax ~= nil and (ax ~= x or ay ~= y)) then G.send(ax, ay); end
        return;
    end
    if (not G.shown or x ~= G.px or y ~= G.py) then
        G.V[1], G.V[2] = x, y;
        imgui.SetNextWindowPos(G.V, ImGuiCond_Always);
        G.px, G.py, G.shown = x, y, true;
    end
    snap.pre('gsgrid', true);
    G.S[1], G.S[2] = w, h;
    imgui.SetNextWindowSize(G.S, ImGuiCond_Always);
    if (snap.front_ok()) then imgui.SetNextWindowFocus(); end
    G.flags = G.flags or bit.bor(ImGuiWindowFlags_NoDecoration, ImGuiWindowFlags_NoSavedSettings,
        ImGuiWindowFlags_NoNav, ImGuiWindowFlags_NoFocusOnAppearing, ImGuiWindowFlags_NoMove,
        ImGuiWindowFlags_NoBackground);
    G.open[1] = true;
    if (imgui.Begin('##meebui_gsgrid', G.open, G.flags)) then
        snap.post('gsgrid', true);
        local wx, wy = imgui.GetWindowPos();
        wx, wy = math.floor(wx + 0.5), math.floor(wy + 0.5);
        G.V[1], G.V[2] = wx, wy;
        G.S[1], G.S[2] = wx + w, wy + h;
        G.fill = G.fill or theme.u32(255, 210, 60, 30);
        theme.DL.AddRectFilled(imgui.GetWindowDrawList(), G.V, G.S, G.fill, 4);
        snap.label(wx, wy, 'MeebSwap gear grid', w, h);
        if (not snap.dragging('gsgrid') and (wx ~= G.x or wy ~= G.y)) then G.send(wx, wy); end
    end
    imgui.End();
end

return M;
