--[[
* MeebUI: keep a meeb menu window off meebChat's windows.
*
* meebChat asks to be in front each frame (goomchat.lua SetNextWindowFocus), so a meeb menu window that sits over a
* chat window is drawn under it (dev 12-15 / 12-16: meeb Commands, and the meeb Magic list at the game's list place,
* which is the native log's top-left: the game stacks its lists there and meebChat hides that log). Being asked to
* the front as well wasn't enough (de35d20), so the window is moved instead: up above the chat window it overlaps,
* or, when that leaves no room above, to its right. Not while windows are being moved (snap.all), so it can still be
* dragged anywhere.
--]]

local imgui = require('imgui');
local theme = require('modules/theme');
local snap  = require('modules/snap');

local M = {};

local function hit(x, y, w, h, r)
    return x < r[1] + r[3] and x + w > r[1] and y < r[2] + r[4] and y + h > r[2];
end

-- x, y: where the window would go; w, h: its size last frame (0 the first frame: left as is). Returns x, y.
function M.place(x, y, w, h)
    if (snap.all or w == nil or w <= 0 or h == nil or h <= 0) then return x, y; end
    local okc, rs = pcall(function () return require('modules/goomchat').rects(); end);
    if (not okc or type(rs) ~= 'table' or #rs == 0) then return x, y; end
    local gap = theme.px(6);
    local nx, ny = x, y;
    for _ = 1, 4 do
        local moved = false;
        for _, r in ipairs(rs) do
            if (hit(nx, ny, w, h, r)) then ny, moved = math.max(0, r[2] - h - gap), true; end
        end
        if (not moved or ny == 0) then break; end
    end
    -- no room above (a chat window near the top): right of the chat window instead, at the first place asked
    for _, r in ipairs(rs) do
        if (hit(nx, ny, w, h, r)) then nx, ny = r[1] + r[3] + gap, y; break; end
    end
    local d = imgui.GetIO().DisplaySize;
    nx = math.max(0, math.min(nx, d.x - w));
    ny = math.max(0, math.min(ny, d.y - h));
    return nx, ny;
end

return M;
