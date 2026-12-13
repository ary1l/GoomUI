--[[
* goomui: windows snap together while dragged, and one switch unlocks every goomui window (Move windows).
*
* Each part notes its rect every frame it draws; a window being dragged snaps its rect's edges to the edges of the
* others near it and to the screen's edges, within SNAP px, with a guide line where it snapped. Shift held: no snap.
* Only goomui's own windows: Ashita's ImGui (one GuiManager for every addon, libs/imgui.lua) has no call that reads
* another window's position, so other addons' windows are not seen.
*
*   before Begin ..... S.pre(id)                    sets the window's place while it is dragged (after the part's own
*                                                   SetNextWindowPos, so it wins)
*   after Begin ...... S.post(id, movable, group,   notes the part's rect (default: this window's) and starts a drag
*                      x, y, w, h)                  on a click in the window; group: rects that move with it, not
*                                                   snapped to (the target bar's stacked panels, the party lists)
*   S.note(id, group, x, y, w, h) ................. a rect only (parts not drawn as an ImGui window)
*   S.all ............................................ Move windows on: modules treat their lock as off
*
* The drag follows the mouse itself (offset kept from the click), so the window shows where it will land; ImGui's own
* move is overridden each frame by the SetNextWindowPos here.
]]--

require('common');
local imgui = require('imgui');
local theme = require('modules/theme');

local S = { all = false };
local DL = theme.DL;
local floor, abs = math.floor, math.abs;

local rects = { };      -- id -> { x, y, w, h, at = os.clock(), g = group }
local drag = nil;       -- { id, ox, oy (mouse - part), dx, dy (window - part), w, h, g, x, y (snapped part) }
local STALE = 0.3;      -- a rect not noted for this long is gone (part hidden)
local V1, V2 = { 0, 0 }, { 0, 0 };

local function note(id, g, x, y, w, h)
    if (x == nil or w == nil or w <= 0 or h == nil or h <= 0) then return; end
    local r = rects[id];
    if (r == nil) then r = { }; rects[id] = r; end
    r.x, r.y, r.w, r.h, r.g, r.at = x, y, w, h, g, os.clock();
end
S.note = note;

-- best move on one axis: a (start), b (end) against the other rects' starts / ends and the screen's 0 / size
local function best(a, b, cands, n, lim)
    local d, at = nil, nil;
    for i = 1, n do
        local c = cands[i];
        local e = c - a;
        if (abs(e) <= lim and (d == nil or abs(e) < abs(d))) then d, at = e, c; end
        e = c - b;
        if (abs(e) <= lim and (d == nil or abs(e) < abs(d))) then d, at = e, c; end
    end
    return d, at;
end

local CX, CY = { }, { };
-- the part's rect (x, y, w, h) moved to the nearest edges; returns x, y and the guide lines' positions (or nil)
local function solve(x, y, w, h)
    local lim = theme.px(8);
    local near = theme.px(48);  -- another rect counts for an axis when it is this close on the other axis
    local now = os.clock();
    local nx, ny = 0, 0;
    local d = imgui.GetIO().DisplaySize;
    if (d ~= nil and d.x ~= nil and d.x > 0) then
        nx, ny = 2, 2;
        CX[1], CX[2], CY[1], CY[2] = 0, d.x, 0, d.y;
    end
    for id, r in pairs(rects) do
        if (id ~= drag.id and now - r.at <= STALE and (drag.g == nil or r.g ~= drag.g)) then
            -- vertical gap / overlap: x edges count when the rects are near each other up and down, and so on
            local gy = math.max(r.y - (y + h), y - (r.y + r.h));
            local gx = math.max(r.x - (x + w), x - (r.x + r.w));
            if (gy <= near) then CX[nx + 1], CX[nx + 2] = r.x, r.x + r.w; nx = nx + 2; end
            if (gx <= near) then CY[ny + 1], CY[ny + 2] = r.y, r.y + r.h; ny = ny + 2; end
        end
    end
    local dx, ax = best(x, x + w, CX, nx, lim);
    local dy, ay = best(y, y + h, CY, ny, lim);
    return x + (dx or 0), y + (dy or 0), ax, ay;
end

local function guides(x, y, w, h, ax, ay)
    local dl = imgui.GetForegroundDrawList();
    local now = os.clock();
    local dim = theme.u32(255, 255, 255, 60);
    for id, r in pairs(rects) do   -- what it can snap to
        if (id ~= drag.id and now - r.at <= STALE and (drag.g == nil or r.g ~= drag.g)) then
            V1[1], V1[2], V2[1], V2[2] = r.x, r.y, r.x + r.w, r.y + r.h;
            DL.AddRect(dl, V1, V2, dim, 0, 0, 1);
        end
    end
    local col = theme.u32(255, 210, 60, 230);
    local d = imgui.GetIO().DisplaySize;
    if (ax ~= nil) then
        V1[1], V1[2], V2[1], V2[2] = ax, 0, ax, (d and d.y) or (y + h);
        DL.AddLine(dl, V1, V2, col, 1.5);
    end
    if (ay ~= nil) then
        V1[1], V1[2], V2[1], V2[2] = 0, ay, (d and d.x) or (x + w), ay;
        DL.AddLine(dl, V1, V2, col, 1.5);
    end
end

-- before Begin: while this window is dragged, put it where its snapped part goes. True when it set the place.
function S.pre(id)
    if (drag == nil or drag.id ~= id) then return false; end
    if (not imgui.IsMouseDown(0)) then
        drag = nil;     -- released: the window stays where it was put last frame
        return false;
    end
    local mx, my = imgui.GetMousePos();
    local x, y = mx - drag.ox, my - drag.oy;
    local ax, ay = nil, nil;
    if (not imgui.GetIO().KeyShift) then x, y, ax, ay = solve(x, y, drag.w, drag.h); end
    x, y = floor(x + 0.5), floor(y + 0.5);
    drag.x, drag.y = x, y;
    guides(x, y, drag.w, drag.h, ax, ay);
    V1[1], V1[2] = x + drag.dx, y + drag.dy;
    imgui.SetNextWindowPos(V1, ImGuiCond_Always);
    return true;
end

-- after Begin (the window is current): note the part's rect, and start a drag on a click in the window
function S.post(id, movable, g, x, y, w, h)
    local wx, wy = imgui.GetWindowPos();
    if (x == nil) then
        x, y = wx, wy;
        w, h = imgui.GetWindowSize();
    end
    note(id, g, x, y, w, h);
    if (not movable or drag ~= nil) then return; end
    if (imgui.IsMouseClicked(0) and imgui.IsWindowHovered() and not imgui.IsAnyItemHovered()) then
        local mx, my = imgui.GetMousePos();
        drag = { id = id, g = g, ox = mx - x, oy = my - y, dx = wx - x, dy = wy - y, w = w, h = h };
    end
end

function S.dragging(id) return drag ~= nil and (id == nil or drag.id == id); end

-- Move windows: on / off (session only; each part's own lock is kept and comes back when it is turned off)
function S.toggle()
    S.all = not S.all;
    if (S.on_toggle ~= nil) then S.on_toggle(S.all); end
    return S.all;
end

return S;
