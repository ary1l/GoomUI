--[[
* goomui settings: hover preview. Hovering a page's name in the settings window's list outlines that part of goomui
* on screen (party list, target bar, hotbars, timers, minimap, Sortie / pool windows, AAEV).
*
*   gui (nav) ........ H.hover(key) while the mouse is on that page's name
*   parts ............ if (H.want('bar')) then H.add(x, y, w, h) end   (one rect per window / list, this frame)
*   gui (end) ........ H.draw(): the outlines, on the foreground list; next frame's key
*
* The key a part checks is last frame's hover (gui draws after the parts), so nothing is measured unless asked.
]]--

require('common');
local imgui = require('imgui');
local theme = require('modules/theme');

local H = { };
-- snap.lua through here too, for party.lua (its main chunk is at LuaJIT's 200 locals: no room for its own require)
H.snap = require('modules/snap');
local DL = theme.DL;
local cur, nxt = nil, nil;
local n = 0;
local RX, RY, RW, RH = { }, { }, { }, { };
local V1, V2 = { 0, 0 }, { 0, 0 };

function H.hover(key) nxt = key; end
function H.want(key) return cur ~= nil and cur == key; end

function H.add(x, y, w, h)
    if (cur == nil or x == nil or w == nil or w <= 0 or h <= 0) then return; end
    n = n + 1;
    RX[n], RY[n], RW[n], RH[n] = x, y, w, h;
end

-- an ImGui window's rect, right after its Begin
function H.add_window()
    local x, y = imgui.GetWindowPos();
    local w, h = imgui.GetWindowSize();
    H.add(x, y, w, h);
end

function H.draw()
    if (n > 0) then
        local dl = imgui.GetForegroundDrawList();
        local a = 0.55 + 0.45 * math.abs(math.sin(os.clock() * 4));
        local col = theme.u32(255, 210, 60, math.floor(255 * a));
        for i = 1, n do
            V1[1], V1[2], V2[1], V2[2] = RX[i] - 3, RY[i] - 3, RX[i] + RW[i] + 3, RY[i] + RH[i] + 3;
            DL.AddRect(dl, V1, V2, col, 4, 0, 2.5);
        end
    end
    n = 0;
    cur, nxt = nxt, nil;
end

return H;
